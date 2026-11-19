import Testing
import Foundation
@testable import CampusConnect

/// Exercises the real DemoBackend against a throwaway folder, so tests never
/// touch the simulator's demo data.
struct DemoBackendTests {
    private func makeBackend() -> DemoBackend {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        return DemoBackend(directory: folder, latency: .zero)
    }

    private func signUp(_ backend: DemoBackend, email: String = "new@uni.edu") async throws -> AuthUser {
        try await backend.signUp(SignUpRequest(email: email, password: "password1", fullName: "Test Student",
                                               department: "Computer Science", academicYear: 2))
    }

    @Test func signUpCreatesProfileAndSession() async throws {
        let backend = makeBackend()
        let user = try await signUp(backend)
        let profile = try await backend.fetchProfile(id: user.id)
        #expect(profile.fullName == "Test Student")
        #expect(await backend.restoreSession()?.id == user.id)
    }

    @Test func duplicateEmailIsRejected() async throws {
        let backend = makeBackend()
        _ = try await signUp(backend)
        await #expect(throws: AppError.emailAlreadyRegistered) { _ = try await signUp(backend) }
    }

    @Test func wrongPasswordIsRejected() async throws {
        let backend = makeBackend()
        await #expect(throws: AppError.invalidCredentials) {
            _ = try await backend.signIn(email: DemoSeed.demoEmail, password: "wrong-password1")
        }
        let user = try await backend.signIn(email: DemoSeed.demoEmail, password: DemoSeed.demoPassword)
        #expect(user.email == DemoSeed.demoEmail)
    }

    @Test func createLikeAndDeletePost() async throws {
        let backend = makeBackend()
        let user = try await signUp(backend)
        let post = try await backend.createPost(NewPost(id: UUID(), authorId: user.id, content: "Hello!", imageUrl: nil, category: .general))
        #expect(post.authorName == "Test Student")

        try await backend.setLike(postId: post.id, userId: user.id, liked: true)
        try await backend.setLike(postId: post.id, userId: user.id, liked: true) // liking twice must not double count
        var feed = try await backend.fetchFeed()
        #expect(feed.first { $0.id == post.id }?.likeCount == 1)
        #expect(feed.first { $0.id == post.id }?.likedByMe == true)

        try await backend.deletePost(id: post.id)
        feed = try await backend.fetchFeed()
        #expect(!feed.contains { $0.id == post.id })
    }

    @Test func cannotDeleteSomeoneElsesPost() async throws {
        let backend = makeBackend()
        _ = try await signUp(backend)
        let othersPost = try #require(try await backend.fetchFeed().first)
        await #expect(throws: AppError.self) { try await backend.deletePost(id: othersPost.id) }
    }

    @Test func eventRegistrationTogglesAttendance() async throws {
        let backend = makeBackend()
        let user = try await signUp(backend)
        let event = try #require(try await backend.fetchUpcomingEvents().first { !$0.isFull })

        try await backend.setRegistration(eventId: event.id, userId: user.id, registered: true)
        var updated = try #require(try await backend.fetchUpcomingEvents().first { $0.id == event.id })
        #expect(updated.isRegistered && updated.attendeeCount == event.attendeeCount + 1)

        try await backend.setRegistration(eventId: event.id, userId: user.id, registered: false)
        updated = try #require(try await backend.fetchUpcomingEvents().first { $0.id == event.id })
        #expect(!updated.isRegistered && updated.attendeeCount == event.attendeeCount)
    }

    @Test func fullEventRejectsRegistration() async throws {
        let backend = makeBackend()
        let user = try await signUp(backend)
        let full = try #require(try await backend.fetchUpcomingEvents().first { $0.isFull })
        await #expect(throws: AppError.self) {
            try await backend.setRegistration(eventId: full.id, userId: user.id, registered: true)
        }
    }

    @Test func lostAndFoundLifecycle() async throws {
        let backend = makeBackend()
        let user = try await signUp(backend)
        let item = try await backend.createItem(NewLostFoundItem(
            id: UUID(), ownerId: user.id, kind: .found, title: "Umbrella", description: "Black",
            location: "Library", category: .other, imageUrl: nil))
        #expect(item.status == .open)

        try await backend.updateItemStatus(id: item.id, status: .resolved)
        let items = try await backend.fetchItems()
        #expect(items.first { $0.id == item.id }?.status == .resolved)
    }

    @Test func dataPersistsAcrossLaunches() async throws {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let first = DemoBackend(directory: folder, latency: .zero)
        let user = try await first.signUp(SignUpRequest(email: "persist@uni.edu", password: "password1",
                                                        fullName: "Persisted", department: "Physics", academicYear: 1))
        _ = try await first.createPost(NewPost(id: UUID(), authorId: user.id, content: "Still here?", imageUrl: nil, category: .general))

        // A new instance reading the same folder = the app being relaunched.
        let relaunched = DemoBackend(directory: folder, latency: .zero)
        #expect(await relaunched.restoreSession()?.id == user.id)
        #expect(try await relaunched.fetchFeed().contains { $0.content == "Still here?" })
    }
}
