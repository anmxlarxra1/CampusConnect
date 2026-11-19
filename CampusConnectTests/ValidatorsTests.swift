import Testing
import Foundation
@testable import CampusConnect

struct ValidatorsTests {
    @Test(arguments: ["student@uni.edu", "a.b+tag@campus.ac.uk"])
    func acceptsValidEmails(_ email: String) {
        #expect(Validators.email(email) == nil)
    }

    @Test(arguments: ["", "not-an-email", "a@b", "@uni.edu"])
    func rejectsInvalidEmails(_ email: String) {
        #expect(Validators.email(email) != nil)
    }

    @Test func passwordRules() {
        #expect(Validators.password("short1") != nil)          // too short
        #expect(Validators.password("onlyletters") != nil)     // no digit
        #expect(Validators.password("12345678") != nil)        // no letter
        #expect(Validators.password("campus123") == nil)
    }

    @Test func fullNameRules() {
        #expect(Validators.fullName(" ") != nil)
        #expect(Validators.fullName("Aisha Rahman") == nil)
    }
}

struct ModelTests {
    @Test func togglingLikeUpdatesCount() {
        let post = Post(id: UUID(), authorId: UUID(), content: "Hi", imageUrl: nil, category: .general,
                        createdAt: .now, likeCount: 3, likedByMe: false, authorName: "A B",
                        authorDepartment: "CS", authorYear: 2, authorAvatarUrl: nil)
        let liked = post.togglingLike()
        #expect(liked.likedByMe && liked.likeCount == 4)
        let unliked = liked.togglingLike()
        #expect(!unliked.likedByMe && unliked.likeCount == 3)
    }

    @Test func parsesPostgresTimestamps() {
        // Postgres returns microseconds; Foundation only handles milliseconds natively.
        #expect(JSONCoding.parseISO8601("2026-11-20T10:15:30.123456+00:00") != nil)
        #expect(JSONCoding.parseISO8601("2026-11-20T10:15:30+00:00") != nil)
        #expect(JSONCoding.parseISO8601("2026-11-20T10:15:30.5Z") != nil)
        #expect(JSONCoding.parseISO8601("yesterday") == nil)
    }

    @Test func decodesSnakeCaseFeedRow() throws {
        let json = """
        [{"id":"8a3b9b52-7c34-4e4a-9a51-2f0b8f5a6c01","author_id":"0c0f5b2e-3d52-4b6e-8a1b-6a3c9d2e4f10",
          "content":"Hello campus","image_url":null,"category":"clubs","created_at":"2026-11-20T10:15:30.123456+00:00",
          "like_count":5,"liked_by_me":true,"author_name":"Aisha Rahman","author_department":"Computer Science",
          "author_year":3,"author_avatar_url":null}]
        """.data(using: .utf8)!
        let posts = try JSONCoding.decoder.decode([Post].self, from: json)
        #expect(posts.first?.authorName == "Aisha Rahman")
        #expect(posts.first?.category == .clubs)
        #expect(posts.first?.likeCount == 5)
    }
}
