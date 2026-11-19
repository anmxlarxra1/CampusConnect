import Foundation
import CryptoKit

/// A fully working, on-device backend used when Supabase is not configured.
///
/// It is NOT a mock that returns canned responses: it keeps real state in a
/// small "database" (structs that mirror the Supabase tables), enforces the same
/// rules (e.g. you can only delete your own posts), and persists everything to a
/// JSON file in Application Support, so data survives app restarts.
///
/// It is an `actor`, which guarantees only one task mutates the data at a time.
actor DemoBackend: CampusBackend {
    static let shared = DemoBackend()

    nonisolated let isDemo = true

    private let directory: URL
    private let latency: Duration
    private var db: DemoDatabase
    private var currentUserId: UUID?

    private var databaseURL: URL { directory.appendingPathComponent("demo-database.json") }
    private var sessionURL: URL { directory.appendingPathComponent("demo-session.json") }
    var imagesDirectory: URL { directory.appendingPathComponent("Images", isDirectory: true) }

    /// - Parameters:
    ///   - directory: where data is stored (tests pass a temporary folder).
    ///   - latency: small artificial delay so loading states are visible, like a real network.
    init(directory: URL = DemoBackend.defaultDirectory, latency: Duration = .milliseconds(350)) {
        self.directory = directory
        self.latency = latency
        try? FileManager.default.createDirectory(at: directory.appendingPathComponent("Images"), withIntermediateDirectories: true)

        let dbURL = directory.appendingPathComponent("demo-database.json")
        if let data = try? Data(contentsOf: dbURL),
           let saved = try? JSONCoding.decoder.decode(DemoDatabase.self, from: data) {
            db = saved
        } else {
            db = DemoSeed.makeDatabase()
        }
        if let data = try? Data(contentsOf: directory.appendingPathComponent("demo-session.json")) {
            currentUserId = try? JSONDecoder().decode(UUID.self, from: data)
        }
    }

    static var defaultDirectory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("CampusConnectDemo", isDirectory: true)
    }

    // MARK: Helpers

    private func simulateNetwork() async {
        try? await Task.sleep(for: latency)
    }

    private func persist() {
        guard let data = try? JSONCoding.encoder.encode(db) else { return }
        try? data.write(to: databaseURL, options: .atomic)
    }

    private func persistSession() {
        if let currentUserId, let data = try? JSONEncoder().encode(currentUserId) {
            try? data.write(to: sessionURL, options: .atomic)
        } else {
            try? FileManager.default.removeItem(at: sessionURL)
        }
    }

    private func requireUser() throws -> UUID {
        guard let currentUserId else { throw AppError.notAuthenticated }
        return currentUserId
    }

    static func hash(_ password: String, salt: String) -> String {
        SHA256.hash(data: Data((salt + password).utf8)).map { String(format: "%02x", $0) }.joined()
    }

    /// Wipes all local data and restores the sample content (Profile → Settings).
    func resetDemoData() {
        db = DemoSeed.makeDatabase()
        currentUserId = nil
        try? FileManager.default.removeItem(at: imagesDirectory)
        try? FileManager.default.createDirectory(at: imagesDirectory, withIntermediateDirectories: true)
        persist()
        persistSession()
    }

    // MARK: "Views" – the demo equivalent of the SQL views in schema.sql

    private func makePost(_ row: DemoDatabase.PostRow, viewer: UUID?) -> Post? {
        guard let author = db.profiles.first(where: { $0.id == row.authorId }) else { return nil }
        let likes = db.likes.filter { $0.postId == row.id }
        return Post(
            id: row.id, authorId: row.authorId, content: row.content, imageUrl: row.imageUrl,
            category: row.category, createdAt: row.createdAt, likeCount: likes.count,
            likedByMe: likes.contains { $0.userId == viewer },
            authorName: author.fullName, authorDepartment: author.department,
            authorYear: author.academicYear, authorAvatarUrl: author.avatarUrl
        )
    }

    private func makeEvent(_ row: DemoDatabase.EventRow, viewer: UUID?) -> CampusEvent {
        let registrations = db.registrations.filter { $0.eventId == row.id }
        return CampusEvent(
            id: row.id, title: row.title, description: row.description, location: row.location,
            startsAt: row.startsAt, endsAt: row.endsAt, category: row.category, hostName: row.hostName,
            capacity: row.capacity, coverImageUrl: nil,
            attendeeCount: registrations.count + row.baseAttendees,
            isRegistered: registrations.contains { $0.userId == viewer }
        )
    }

    private func makeItem(_ row: DemoDatabase.ItemRow) -> LostFoundItem? {
        guard let owner = db.profiles.first(where: { $0.id == row.ownerId }) else { return nil }
        return LostFoundItem(
            id: row.id, ownerId: row.ownerId, kind: row.kind, title: row.title, description: row.description,
            location: row.location, category: row.category, imageUrl: row.imageUrl, status: row.status,
            createdAt: row.createdAt, ownerName: owner.fullName, ownerAvatarUrl: owner.avatarUrl
        )
    }
}

// MARK: - Auth

extension DemoBackend {
    func restoreSession() async -> AuthUser? {
        guard let id = currentUserId, let account = db.accounts.first(where: { $0.userId == id }) else { return nil }
        return AuthUser(id: id, email: account.email)
    }

    func signUp(_ request: SignUpRequest) async throws -> AuthUser {
        await simulateNetwork()
        let email = request.email.trimmed.lowercased()
        guard !db.accounts.contains(where: { $0.email == email }) else { throw AppError.emailAlreadyRegistered }

        let id = UUID()
        let salt = UUID().uuidString
        db.accounts.append(.init(userId: id, email: email, salt: salt, passwordHash: Self.hash(request.password, salt: salt)))
        // Same job as the `handle_new_user` trigger in Supabase: create the profile row.
        db.profiles.append(Profile(
            id: id, fullName: request.fullName.trimmed, department: request.department,
            academicYear: request.academicYear, bio: "", avatarUrl: nil, createdAt: .now
        ))
        currentUserId = id
        persist()
        persistSession()
        return AuthUser(id: id, email: email)
    }

    func signIn(email: String, password: String) async throws -> AuthUser {
        await simulateNetwork()
        let email = email.trimmed.lowercased()
        guard let account = db.accounts.first(where: { $0.email == email }),
              account.passwordHash == Self.hash(password, salt: account.salt)
        else { throw AppError.invalidCredentials }
        currentUserId = account.userId
        persistSession()
        return AuthUser(id: account.userId, email: account.email)
    }

    func signOut() async {
        currentUserId = nil
        persistSession()
    }
}

// MARK: - Profiles

extension DemoBackend {
    func fetchProfile(id: UUID) async throws -> Profile {
        await simulateNetwork()
        guard let profile = db.profiles.first(where: { $0.id == id }) else { throw AppError.notFound }
        return profile
    }

    func updateProfile(id: UUID, with update: ProfileUpdate) async throws -> Profile {
        await simulateNetwork()
        guard try requireUser() == id else { throw AppError.server("You can only edit your own profile.") }
        guard let index = db.profiles.firstIndex(where: { $0.id == id }) else { throw AppError.notFound }
        db.profiles[index].fullName = update.fullName
        db.profiles[index].department = update.department
        db.profiles[index].academicYear = update.academicYear
        db.profiles[index].bio = update.bio
        if let avatar = update.avatarUrl { db.profiles[index].avatarUrl = avatar }
        persist()
        return db.profiles[index]
    }
}

// MARK: - Posts

extension DemoBackend {
    func fetchFeed() async throws -> [Post] {
        await simulateNetwork()
        return db.posts.sorted { $0.createdAt > $1.createdAt }.compactMap { makePost($0, viewer: currentUserId) }
    }

    func fetchPosts(authorId: UUID) async throws -> [Post] {
        await simulateNetwork()
        return db.posts.filter { $0.authorId == authorId }
            .sorted { $0.createdAt > $1.createdAt }
            .compactMap { makePost($0, viewer: currentUserId) }
    }

    func createPost(_ post: NewPost) async throws -> Post {
        await simulateNetwork()
        guard try requireUser() == post.authorId else { throw AppError.notAuthenticated }
        let row = DemoDatabase.PostRow(
            id: post.id, authorId: post.authorId, content: post.content,
            imageUrl: post.imageUrl, category: post.category, createdAt: .now
        )
        db.posts.append(row)
        persist()
        guard let created = makePost(row, viewer: currentUserId) else { throw AppError.notFound }
        return created
    }

    func setLike(postId: UUID, userId: UUID, liked: Bool) async throws {
        try? await Task.sleep(for: .milliseconds(120))
        guard try requireUser() == userId else { throw AppError.notAuthenticated }
        db.likes.removeAll { $0.postId == postId && $0.userId == userId }
        if liked { db.likes.append(.init(postId: postId, userId: userId)) }
        persist()
    }

    func deletePost(id: UUID) async throws {
        await simulateNetwork()
        let userId = try requireUser()
        guard let row = db.posts.first(where: { $0.id == id }) else { throw AppError.notFound }
        guard row.authorId == userId else { throw AppError.server("You can only delete your own posts.") }
        db.posts.removeAll { $0.id == id }
        db.likes.removeAll { $0.postId == id }
        persist()
    }
}

// MARK: - Events

extension DemoBackend {
    func fetchUpcomingEvents() async throws -> [CampusEvent] {
        await simulateNetwork()
        return db.events.filter { $0.endsAt >= .now }
            .sorted { $0.startsAt < $1.startsAt }
            .map { makeEvent($0, viewer: currentUserId) }
    }

    func setRegistration(eventId: UUID, userId: UUID, registered: Bool) async throws {
        await simulateNetwork()
        guard try requireUser() == userId else { throw AppError.notAuthenticated }
        guard let row = db.events.first(where: { $0.id == eventId }) else { throw AppError.notFound }
        let alreadyRegistered = db.registrations.contains { $0.eventId == eventId && $0.userId == userId }
        if registered && !alreadyRegistered {
            let event = makeEvent(row, viewer: userId)
            if event.isFull { throw AppError.server("Sorry, this event is full.") }
            db.registrations.append(.init(eventId: eventId, userId: userId))
        } else if !registered {
            db.registrations.removeAll { $0.eventId == eventId && $0.userId == userId }
        }
        persist()
    }
}

// MARK: - Lost & Found

extension DemoBackend {
    func fetchItems() async throws -> [LostFoundItem] {
        await simulateNetwork()
        return db.items.sorted { $0.createdAt > $1.createdAt }.compactMap(makeItem)
    }

    func createItem(_ item: NewLostFoundItem) async throws -> LostFoundItem {
        await simulateNetwork()
        guard try requireUser() == item.ownerId else { throw AppError.notAuthenticated }
        let row = DemoDatabase.ItemRow(
            id: item.id, ownerId: item.ownerId, kind: item.kind, title: item.title,
            description: item.description, location: item.location, category: item.category,
            imageUrl: item.imageUrl, status: .open, createdAt: .now
        )
        db.items.append(row)
        persist()
        guard let created = makeItem(row) else { throw AppError.notFound }
        return created
    }

    func updateItemStatus(id: UUID, status: ItemStatus) async throws {
        await simulateNetwork()
        let userId = try requireUser()
        guard let index = db.items.firstIndex(where: { $0.id == id }) else { throw AppError.notFound }
        guard db.items[index].ownerId == userId else { throw AppError.server("Only the owner can update this listing.") }
        db.items[index].status = status
        persist()
    }

    func deleteItem(id: UUID) async throws {
        await simulateNetwork()
        let userId = try requireUser()
        guard let row = db.items.first(where: { $0.id == id }) else { throw AppError.notFound }
        guard row.ownerId == userId else { throw AppError.server("Only the owner can delete this listing.") }
        db.items.removeAll { $0.id == id }
        persist()
    }
}

// MARK: - Images

extension DemoBackend {
    /// Saves the image into the app's sandbox and returns a `demo-image://<file>`
    /// reference (relative, so it keeps working if the simulator moves the app folder).
    func uploadImage(_ jpegData: Data, bucket: StorageBucket, userId: UUID) async throws -> String {
        await simulateNetwork()
        let fileName = "\(bucket.rawValue)-\(UUID().uuidString).jpg"
        try jpegData.write(to: imagesDirectory.appendingPathComponent(fileName), options: .atomic)
        return "\(DemoBackend.imageScheme)://\(fileName)"
    }

    static let imageScheme = "demo-image"

    nonisolated func localImageURL(for reference: String) -> URL? {
        guard let url = URL(string: reference), url.scheme == Self.imageScheme, let name = url.host else { return nil }
        return directory.appendingPathComponent("Images").appendingPathComponent(name)
    }
}
