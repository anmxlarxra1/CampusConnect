import SwiftUI

enum PostCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case general, academics, clubs, sports, housing

    var id: String { rawValue }

    var title: String { rawValue.capitalized }

    var icon: String {
        switch self {
        case .general: return "bubble.left.and.bubble.right.fill"
        case .academics: return "book.fill"
        case .clubs: return "person.3.fill"
        case .sports: return "figure.run"
        case .housing: return "house.fill"
        }
    }

    var color: Color {
        switch self {
        case .general: return .ccBrand
        case .academics: return Color(hex: 0x0EA5E9)
        case .clubs: return Color(hex: 0xA855F7)
        case .sports: return Color(hex: 0x10B981)
        case .housing: return Color(hex: 0xF59E0B)
        }
    }
}

/// A feed post, decoded from the `feed_posts` database VIEW.
/// The view joins `posts` with the author's profile and counts likes,
/// so the app gets everything it needs to draw a card in a single request.
struct Post: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let authorId: UUID
    var content: String
    var imageUrl: String?
    var category: PostCategory
    let createdAt: Date
    var likeCount: Int
    var likedByMe: Bool
    var authorName: String
    var authorDepartment: String
    var authorYear: Int
    var authorAvatarUrl: String?

    /// Returns a copy with the like toggled. Used for optimistic UI updates.
    func togglingLike() -> Post {
        var copy = self
        copy.likedByMe.toggle()
        copy.likeCount = max(0, likeCount + (copy.likedByMe ? 1 : -1))
        return copy
    }
}

/// What we send to the `posts` table when creating a post.
/// The id is generated on the device so we can fetch the finished row right after.
struct NewPost: Encodable, Sendable {
    let id: UUID
    let authorId: UUID
    let content: String
    let imageUrl: String?
    let category: PostCategory
}
