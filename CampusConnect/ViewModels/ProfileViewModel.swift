import Foundation
import Observation

/// Loads one student's profile and their posts. Used for both "my profile"
/// and viewing another student (tapping an author in the feed).
@MainActor
@Observable
final class ProfileViewModel {
    let userId: UUID
    private(set) var profile: Profile?
    private(set) var posts: [Post] = []
    private(set) var state: LoadState = .idle
    var actionError: String?

    private let backend: any CampusBackend
    private let session: AppSession

    init(userId: UUID, backend: any CampusBackend, session: AppSession) {
        self.userId = userId
        self.backend = backend
        self.session = session
        if session.currentProfile?.id == userId { profile = session.currentProfile }
    }

    var isCurrentUser: Bool { session.currentProfile?.id == userId }

    var totalLikes: Int { posts.reduce(0) { $0 + $1.likeCount } }

    func load() async {
        if profile == nil { state = .loading }
        do {
            // `async let` starts both requests at the same time instead of one after the other.
            async let profileRequest = backend.fetchProfile(id: userId)
            async let postsRequest = backend.fetchPosts(authorId: userId)
            let (loadedProfile, loadedPosts) = try await (profileRequest, postsRequest)
            profile = loadedProfile
            posts = loadedPosts
            state = .loaded
            if isCurrentUser { session.updateCurrentProfile(loadedProfile) }
        } catch {
            if profile == nil { state = .failed(AppError.message(for: error)) } else { actionError = AppError.message(for: error) }
        }
    }

    /// Keeps the header in sync after the user edits their own profile.
    func apply(_ updated: Profile) {
        profile = updated
        posts = posts.map { post in
            var copy = post
            copy.authorName = updated.fullName
            copy.authorDepartment = updated.department
            copy.authorYear = updated.academicYear
            copy.authorAvatarUrl = updated.avatarUrl
            return copy
        }
    }

    func toggleLike(_ post: Post) async {
        guard let me = session.currentProfile?.id,
              let index = posts.firstIndex(where: { $0.id == post.id }) else { return }
        let original = posts[index]
        posts[index] = original.togglingLike()
        do {
            try await backend.setLike(postId: post.id, userId: me, liked: posts[index].likedByMe)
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
}
