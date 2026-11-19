import Foundation
import Observation

/// Drives the Home feed: loading posts, filtering, likes and deletion.
@MainActor
@Observable
final class FeedViewModel {
    private(set) var posts: [Post] = []
    private(set) var state: LoadState = .idle
    var selectedCategory: PostCategory?
    var actionError: String?

    private let backend: any CampusBackend
    private let session: AppSession

    init(backend: any CampusBackend, session: AppSession) {
        self.backend = backend
        self.session = session
    }

    var visiblePosts: [Post] {
        guard let selectedCategory else { return posts }
        return posts.filter { $0.category == selectedCategory }
    }

    func loadIfNeeded() async {
        guard state == .idle else { return }
        await load()
    }

    func load() async {
        if posts.isEmpty { state = .loading }
        do {
            posts = try await backend.fetchFeed()
            state = .loaded
        } catch {
            // Keep showing old posts if a refresh fails; only show the error screen if we have nothing.
            if posts.isEmpty { state = .failed(AppError.message(for: error)) } else { actionError = AppError.message(for: error) }
        }
    }

    /// Optimistic update: flip the heart immediately, then tell the server.
    /// If the request fails, roll back so the UI never lies.
    func toggleLike(_ post: Post) async {
        guard let userId = session.currentProfile?.id,
              let index = posts.firstIndex(where: { $0.id == post.id }) else { return }
        let original = posts[index]
        let updated = original.togglingLike()
        posts[index] = updated
        do {
            try await backend.setLike(postId: post.id, userId: userId, liked: updated.likedByMe)
        } catch {
            if let i = posts.firstIndex(where: { $0.id == post.id }) { posts[i] = original }
            actionError = AppError.message(for: error)
        }
    }

    func delete(_ post: Post) async {
        do {
            try await backend.deletePost(id: post.id)
            posts.removeAll { $0.id == post.id }
        } catch {
            actionError = AppError.message(for: error)
        }
    }

    func insert(_ post: Post) {
        posts.insert(post, at: 0)
        state = .loaded
    }
}
