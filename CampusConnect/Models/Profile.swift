import Foundation

/// A student's public profile. Mirrors the `profiles` table in Supabase.
/// `id` is the same UUID as the user's row in `auth.users`.
struct Profile: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var fullName: String
    var department: String
    var academicYear: Int
    var bio: String
    var avatarUrl: String?
    var createdAt: Date

    var initials: String {
        let parts = fullName.split(separator: " ").prefix(2)
        return parts.compactMap { $0.first.map(String.init) }.joined().uppercased()
    }

    var firstName: String {
        fullName.split(separator: " ").first.map(String.init) ?? fullName
    }

    var yearLabel: String { AcademicYear.label(for: academicYear) }
}

/// Fields a user may change. Encoded as JSON for a PATCH request.
struct ProfileUpdate: Encodable, Sendable {
    var fullName: String
    var department: String
    var academicYear: Int
    var bio: String
    var avatarUrl: String?
}

enum AcademicYear {
    static let all = [1, 2, 3, 4, 5]

    static func shortLabel(for year: Int) -> String {
        year >= 5 ? "PG" : "Y\(year)"
    }

    static func label(for year: Int) -> String {
        switch year {
        case 1: return "1st Year"
        case 2: return "2nd Year"
        case 3: return "3rd Year"
        case 4: return "4th Year"
        default: return "Postgrad"
        }
    }
}

enum Department {
    static let all = [
        "Computer Science", "AI & Machine Learning", "Data Science", "Electrical Engineering",
        "Mechanical Engineering", "Civil Engineering", "Business", "Economics", "Design",
        "Mathematics", "Physics", "Biology", "Psychology", "Law", "Medicine", "Other"
    ]
}
