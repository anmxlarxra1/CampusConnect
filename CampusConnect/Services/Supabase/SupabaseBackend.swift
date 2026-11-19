import Foundation

/// The real cloud backend. Each method is a thin translation of an app action
/// into a Supabase HTTP request. Security is enforced on the server by Row Level
/// Security policies (see Supabase/schema.sql), not by this code.
final class SupabaseBackend: CampusBackend {
    let isDemo = false
    private let client: SupabaseClient

    init(config: SupabaseConfig) {
        client = SupabaseClient(config: config)
    }

    private func eq(_ column: String, _ value: CustomStringConvertible) -> URLQueryItem {
        URLQueryItem(name: column, value: "eq.\(value)")
    }

    private static let returnRepresentation = ["Prefer": "return=representation"]
    private static let returnMinimal = ["Prefer": "return=minimal"]
}

// MARK: - Auth

extension SupabaseBackend {
    func restoreSession() async -> AuthUser? {
        guard let session = await client.session else { return nil }
        if session.expiresAt.timeIntervalSinceNow > 60 { return session.user }
        // Token expired while the app was closed → try to refresh silently.
        return try? await client.refreshSession(refreshToken: session.refreshToken).user
    }

    func signUp(_ request: SignUpRequest) async throws -> AuthUser {
        struct Metadata: Encodable { let fullName: String; let department: String; let academicYear: Int }
        struct Body: Encodable { let email: String; let password: String; let data: Metadata }

        // The `data` object becomes `raw_user_meta_data` in auth.users. A database
        // trigger (handle_new_user) copies it into a new row in `profiles`.
        let body = Body(
            email: request.email, password: request.password,
            data: Metadata(fullName: request.fullName, department: request.department, academicYear: request.academicYear)
        )
        let response: TokenResponse = try await client.send("POST", path: "/auth/v1/signup", body: body, authenticated: false)
        guard let session = response.session else {
            // Supabase has "Confirm email" turned on: the user must click the email link first.
            throw AppError.emailConfirmationRequired
        }
        await client.setSession(session)
        return session.user
    }

    func signIn(email: String, password: String) async throws -> AuthUser {
        let response: TokenResponse = try await client.send(
            "POST", path: "/auth/v1/token", query: [URLQueryItem(name: "grant_type", value: "password")],
            body: ["email": email, "password": password], authenticated: false
        )
        guard let session = response.session else { throw AppError.invalidCredentials }
        await client.setSession(session)
        return session.user
    }

    func signOut() async {
        _ = try? await client.sendRaw("POST", path: "/auth/v1/logout")
        await client.setSession(nil)
    }
}

// MARK: - Profiles

extension SupabaseBackend {
    func fetchProfile(id: UUID) async throws -> Profile {
        let rows: [Profile] = try await client.send(
            "GET", path: "/rest/v1/profiles", query: [URLQueryItem(name: "select", value: "*"), eq("id", id)]
        )
        guard let profile = rows.first else { throw AppError.notFound }
        return profile
    }

    func updateProfile(id: UUID, with update: ProfileUpdate) async throws -> Profile {
        let rows: [Profile] = try await client.send(
            "PATCH", path: "/rest/v1/profiles", query: [eq("id", id)],
            body: update, headers: Self.returnRepresentation
        )
        guard let profile = rows.first else { throw AppError.notFound }
        return profile
    }
}

// MARK: - Posts

extension SupabaseBackend {
    func fetchFeed() async throws -> [Post] {
        try await client.send("GET", path: "/rest/v1/feed_posts", query: [
            URLQueryItem(name: "select", value: "*"),
            URLQueryItem(name: "order", value: "created_at.desc"),
            URLQueryItem(name: "limit", value: "100")
        ])
    }

    func fetchPosts(authorId: UUID) async throws -> [Post] {
        try await client.send("GET", path: "/rest/v1/feed_posts", query: [
            URLQueryItem(name: "select", value: "*"),
            eq("author_id", authorId),
            URLQueryItem(name: "order", value: "created_at.desc")
        ])
    }

    func createPost(_ post: NewPost) async throws -> Post {
        try await client.sendRaw("POST", path: "/rest/v1/posts", body: post, headers: Self.returnMinimal)
        // Read the new row back through the view so it includes author info & counts.
        let rows: [Post] = try await client.send("GET", path: "/rest/v1/feed_posts", query: [
            URLQueryItem(name: "select", value: "*"), eq("id", post.id)
        ])
        guard let created = rows.first else { throw AppError.notFound }
        return created
    }

    func setLike(postId: UUID, userId: UUID, liked: Bool) async throws {
        if liked {
            struct Like: Encodable { let postId: UUID; let userId: UUID }
            try await client.sendRaw(
                "POST", path: "/rest/v1/post_likes", body: Like(postId: postId, userId: userId),
                headers: ["Prefer": "return=minimal,resolution=ignore-duplicates"]
            )
        } else {
            try await client.sendRaw("DELETE", path: "/rest/v1/post_likes", query: [eq("post_id", postId), eq("user_id", userId)])
        }
    }

    func deletePost(id: UUID) async throws {
        try await client.sendRaw("DELETE", path: "/rest/v1/posts", query: [eq("id", id)])
    }
}

// MARK: - Events

extension SupabaseBackend {
    func fetchUpcomingEvents() async throws -> [CampusEvent] {
        try await client.send("GET", path: "/rest/v1/events_feed", query: [
            URLQueryItem(name: "select", value: "*"),
            URLQueryItem(name: "ends_at", value: "gte.\(JSONCoding.formatISO8601(.now))"),
            URLQueryItem(name: "order", value: "starts_at.asc")
        ])
    }

    func setRegistration(eventId: UUID, userId: UUID, registered: Bool) async throws {
        if registered {
            struct Registration: Encodable { let eventId: UUID; let userId: UUID }
            try await client.sendRaw(
                "POST", path: "/rest/v1/event_registrations", body: Registration(eventId: eventId, userId: userId),
                headers: ["Prefer": "return=minimal,resolution=ignore-duplicates"]
            )
        } else {
            try await client.sendRaw("DELETE", path: "/rest/v1/event_registrations", query: [eq("event_id", eventId), eq("user_id", userId)])
        }
    }
}

// MARK: - Lost & Found

extension SupabaseBackend {
    func fetchItems() async throws -> [LostFoundItem] {
        try await client.send("GET", path: "/rest/v1/lost_found_feed", query: [
            URLQueryItem(name: "select", value: "*"),
            URLQueryItem(name: "order", value: "created_at.desc")
        ])
    }

    func createItem(_ item: NewLostFoundItem) async throws -> LostFoundItem {
        try await client.sendRaw("POST", path: "/rest/v1/lost_found_items", body: item, headers: Self.returnMinimal)
        let rows: [LostFoundItem] = try await client.send("GET", path: "/rest/v1/lost_found_feed", query: [
            URLQueryItem(name: "select", value: "*"), eq("id", item.id)
        ])
        guard let created = rows.first else { throw AppError.notFound }
        return created
    }

    func updateItemStatus(id: UUID, status: ItemStatus) async throws {
        try await client.sendRaw("PATCH", path: "/rest/v1/lost_found_items", query: [eq("id", id)], body: ["status": status.rawValue])
    }

    func deleteItem(id: UUID) async throws {
        try await client.sendRaw("DELETE", path: "/rest/v1/lost_found_items", query: [eq("id", id)])
    }
}

// MARK: - Storage

extension SupabaseBackend {
    func uploadImage(_ jpegData: Data, bucket: StorageBucket, userId: UUID) async throws -> String {
        // Files go in a folder named after the user's id; the storage policy only
        // allows uploading into *your own* folder.
        let path = "\(userId.uuidString.lowercased())/\(UUID().uuidString.lowercased()).jpg"
        try await client.sendRaw(
            "POST", path: "/storage/v1/object/\(bucket.rawValue)/\(path)",
            // Every upload gets a fresh UUID name, so we never overwrite (no x-upsert):
            // the storage policy only allows INSERT into your own folder.
            rawBody: jpegData, headers: ["Content-Type": "image/jpeg"]
        )
        return client.config.url
            .appendingPathComponent("storage/v1/object/public/\(bucket.rawValue)/\(path)")
            .absoluteString
    }
}
