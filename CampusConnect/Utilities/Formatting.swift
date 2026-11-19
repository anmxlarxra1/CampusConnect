import Foundation

extension Date {
    /// "Just now", "5m", "3h", "2d", or "12 Nov" for older dates.
    func relativeShort(now: Date = .now) -> String {
        let seconds = Int(now.timeIntervalSince(self))
        switch seconds {
        case ..<60: return "Just now"
        case ..<3600: return "\(seconds / 60)m"
        case ..<86_400: return "\(seconds / 3600)h"
        case ..<604_800: return "\(seconds / 86_400)d"
        default: return formatted(.dateTime.day().month(.abbreviated))
        }
    }

    var monthShort: String { formatted(.dateTime.month(.abbreviated)).uppercased() }
    var dayNumber: String { formatted(.dateTime.day()) }
    var timeShort: String { formatted(date: .omitted, time: .shortened) }
    var weekdayAndDate: String { formatted(.dateTime.weekday(.wide).day().month(.wide)) }
}

enum Greeting {
    static func forNow(_ date: Date = .now) -> String {
        switch Calendar.current.component(.hour, from: date) {
        case 5..<12: return "Good morning"
        case 12..<17: return "Good afternoon"
        default: return "Good evening"
        }
    }
}

/// Shared JSON configuration. Supabase (PostgreSQL) uses snake_case column
/// names, Swift uses camelCase; these coders translate automatically:
/// `author_name` <-> `authorName`.
enum JSONCoding {
    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let container = try decoder.singleValueContainer()
            let string = try container.decode(String.self)
            if let date = parseISO8601(string) { return date }
            throw DecodingError.dataCorruptedError(in: container, debugDescription: "Invalid date: \(string)")
        }
        return decoder
    }()

    static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.keyEncodingStrategy = .convertToSnakeCase
        encoder.dateEncodingStrategy = .custom { date, encoder in
            var container = encoder.singleValueContainer()
            try container.encode(formatISO8601(date))
        }
        return encoder
    }()

    /// PostgreSQL returns timestamps like `2026-11-20T10:15:30.123456+00:00`
    /// (microseconds). We normalise the fractional part to milliseconds so
    /// Foundation's ISO-8601 parser can always read it.
    static func parseISO8601(_ string: String) -> Date? {
        var value = string
        if let dot = value.firstIndex(of: ".") {
            let afterDot = value[value.index(after: dot)...]
            let digits = afterDot.prefix(while: \.isNumber)
            let rest = afterDot.dropFirst(digits.count)
            let millis = String(digits.prefix(3)).padding(toLength: 3, withPad: "0", startingAt: 0)
            value = String(value[..<dot]) + "." + millis + rest
        }
        let withFraction = ISO8601DateFormatter()
        withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = withFraction.date(from: value) { return date }
        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: value)
    }

    static func formatISO8601(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter.string(from: date)
    }
}
