import SwiftUI

enum EventCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case academic, social, sports, career, arts, tech

    var id: String { rawValue }
    var title: String { rawValue.capitalized }

    var icon: String {
        switch self {
        case .academic: return "graduationcap.fill"
        case .social: return "party.popper.fill"
        case .sports: return "sportscourt.fill"
        case .career: return "briefcase.fill"
        case .arts: return "paintpalette.fill"
        case .tech: return "cpu.fill"
        }
    }

    var color: Color {
        switch self {
        case .academic: return Color(hex: 0x0EA5E9)
        case .social: return Color(hex: 0xEC4899)
        case .sports: return Color(hex: 0x10B981)
        case .career: return Color(hex: 0xF59E0B)
        case .arts: return Color(hex: 0xA855F7)
        case .tech: return Color(hex: 0x6366F1)
        }
    }
}

/// A campus event, decoded from the `events_feed` VIEW (events + attendee count
/// + whether the signed-in student is registered).
struct CampusEvent: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var title: String
    var description: String
    var location: String
    var startsAt: Date
    var endsAt: Date
    var category: EventCategory
    var hostName: String
    var capacity: Int?
    var coverImageUrl: String?
    var attendeeCount: Int
    var isRegistered: Bool

    var isFull: Bool {
        guard let capacity else { return false }
        return attendeeCount >= capacity
    }

    var spotsLeft: Int? {
        capacity.map { max(0, $0 - attendeeCount) }
    }

    var timeRange: String { "\(startsAt.timeShort) – \(endsAt.timeShort)" }

    var isToday: Bool { Calendar.current.isDateInToday(startsAt) }

    func togglingRegistration() -> CampusEvent {
        var copy = self
        copy.isRegistered.toggle()
        copy.attendeeCount = max(0, attendeeCount + (copy.isRegistered ? 1 : -1))
        return copy
    }
}
