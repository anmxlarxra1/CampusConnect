import Foundation
import Observation

@MainActor
@Observable
final class ComposePostViewModel {
    static let maxLength = 500

    var content = ""
    var category: PostCategory = .general
    var imageData: Data?
    private(set) var isPosting = false
    var errorMessage: String?

    private let backend: any CampusBackend
    private let session: AppSession

    init(backend: any CampusBackend, session: AppSession) {
        self.backend = backend
        self.session = session
    }

    var remainingCharacters: Int { Self.maxLength - content.count }

    var canPost: Bool {
        !content.trimmed.isEmpty && content.count <= Self.maxLength && !isPosting
    }

    /// Uploads the optional image, then creates the post. Returns the new post on success.
    func submit() async -> Post? {
        guard canPost, let userId = session.currentProfile?.id else { return nil }
        isPosting = true
        errorMessage = nil
        defer { isPosting = false }
        do {
            var imageUrl: String?
            if let imageData {
                guard let jpeg = ImageProcessing.preparedJPEG(from: imageData) else { throw AppError.invalidImage }
                imageUrl = try await backend.uploadImage(jpeg, bucket: .postImages, userId: userId)
            }
            return try await backend.createPost(NewPost(
                id: UUID(), authorId: userId, content: content.trimmed, imageUrl: imageUrl, category: category
            ))
        } catch {
            errorMessage = AppError.message(for: error)
            return nil
        }
    }
}
