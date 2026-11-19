import Foundation

/// Pure validation functions. Because they have no UI or network dependencies,
/// they are easy to unit test (see CampusConnectTests/ValidatorsTests.swift).
enum Validators {
    static func email(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "Email is required." }
        let pattern = #"^[A-Z0-9a-z._%+\-]+@[A-Za-z0-9.\-]+\.[A-Za-z]{2,}$"#
        guard trimmed.range(of: pattern, options: .regularExpression) != nil else {
            return "Enter a valid email address."
        }
        return nil
    }

    static func password(_ value: String) -> String? {
        guard value.count >= 8 else { return "Password must be at least 8 characters." }
        guard value.rangeOfCharacter(from: .letters) != nil,
              value.rangeOfCharacter(from: .decimalDigits) != nil else {
            return "Password must contain letters and numbers."
        }
        return nil
    }

    static func fullName(_ value: String) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return "Enter your full name." }
        guard trimmed.count <= 60 else { return "Name is too long." }
        return nil
    }

    static func required(_ value: String, field: String, max: Int) -> String? {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "\(field) is required." }
        guard trimmed.count <= max else { return "\(field) must be \(max) characters or fewer." }
        return nil
    }
}

extension String {
    var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
