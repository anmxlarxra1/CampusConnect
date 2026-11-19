import Foundation

// MARK: - Service contracts
//
// ViewModels only ever talk to these protocols, never to Supabase directly.
// Two implementations exist:
//   • SupabaseBackend – real cloud backend (used when credentials are configured)
//   • DemoBackend     – local, on-device backend with sample data (Demo Mode)
// Because both conform to the same protocols, every screen works with either.

protocol AuthService: Sendable {
    /// Restores a previously saved session (persistent login). Returns nil if signed out.
    func restoreSession() async -> AuthUser?
    func signUp(_ request: SignUpRequest) async throws -> AuthUser
    func signIn(email: String, password: String) async throws -> AuthUser
    func signOut() async
}

protocol ProfileService: Sendable {
    func fetchProfile(id: UUID) async throws -> Profile
    func updateProfile(id: UUID, with update: ProfileUpdate) async throws -> Profile
}

protocol PostService: Sendable {
    func fetchFeed() async throws -> [Post]
    func fetchPosts(authorId: UUID) async throws -> [Post]
    func createPost(_ post: NewPost) async throws -> Post
    func setLike(postId: UUID, userId: UUID, liked: Bool) async throws
    func deletePost(id: UUID) async throws
}

protocol EventService: Sendable {
    func fetchUpcomingEvents() async throws -> [CampusEvent]
    func setRegistration(eventId: UUID, userId: UUID, registered: Bool) async throws
}

protocol LostFoundService: Sendable {
    func fetchItems() async throws -> [LostFoundItem]
    func createItem(_ item: NewLostFoundItem) async throws -> LostFoundItem
    func updateItemStatus(id: UUID, status: ItemStatus) async throws
    func deleteItem(id: UUID) async throws
}

enum StorageBucket: String, Sendable {
    case avatars, postImages = "post-images", itemImages = "item-images"
}

protocol ImageUploadService: Sendable {
    /// Uploads JPEG data and returns a URL string that can be stored in the database.
    func uploadImage(_ jpegData: Data, bucket: StorageBucket, userId: UUID) async throws -> String
}

/// The complete backend used by the app.
protocol CampusBackend: AuthService, ProfileService, PostService, EventService, LostFoundService, ImageUploadService {
    /// True for the local demo backend. The UI shows a "Demo Mode" badge when this is true.
    var isDemo: Bool { get }
}

// MARK: - Configuration

struct SupabaseConfig: Sendable {
    let url: URL
    let anonKey: String

    /// Reads `SupabaseURL` / `SupabaseAnonKey` from Info.plist, which Xcode fills
    /// in from Config/Secrets.xcconfig at build time. Returns nil if not configured.
    static func fromBundle(_ bundle: Bundle = .main) -> SupabaseConfig? {
        guard
            let rawURL = (bundle.object(forInfoDictionaryKey: "SupabaseURL") as? String)?.trimmed,
            let key = (bundle.object(forInfoDictionaryKey: "SupabaseAnonKey") as? String)?.trimmed,
            !rawURL.isEmpty, !key.isEmpty,
            !rawURL.contains("YOUR-PROJECT"), !key.contains("YOUR-ANON"),
            let url = URL(string: rawURL), url.scheme == "https", url.host != nil
        else { return nil }
        // Safety net: refuse to run with a secret key that was pasted by mistake.
        if SupabaseConfig.looksLikeSecretKey(key) {
            assertionFailure("A Supabase SECRET/service_role key was configured. Use the anon/publishable key.")
            return nil
        }
        return SupabaseConfig(url: url, anonKey: key)
    }
}

extension SupabaseConfig {
    /// True for `sb_secret_…` keys and legacy JWT keys whose role is `service_role`.
    static func looksLikeSecretKey(_ key: String) -> Bool {
        if key.hasPrefix("sb_secret_") { return true }
        let parts = key.split(separator: ".")
        guard parts.count == 3 else { return false }
        var payload = String(parts[1]).replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        payload += String(repeating: "=", count: (4 - payload.count % 4) % 4)
        guard let data = Data(base64Encoded: payload),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return false }
        return (json["role"] as? String) == "service_role"
    }
}

enum BackendFactory {
    static func make() -> any CampusBackend {
        if let config = SupabaseConfig.fromBundle() {
            return SupabaseBackend(config: config)
        }
        return DemoBackend.shared
    }
}
