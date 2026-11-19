import SwiftUI

enum ItemKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case lost, found

    var id: String { rawValue }
    var title: String { rawValue.capitalized }
    var icon: String { self == .lost ? "magnifyingglass" : "hand.raised.fill" }
    var color: Color { self == .lost ? .ccDanger : .ccSuccess }
}

enum ItemStatus: String, Codable, Sendable {
    case open, resolved
}

enum ItemCategory: String, Codable, CaseIterable, Identifiable, Sendable {
    case electronics, keys, idCard = "id_card", wallet, clothing, books, bottle, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .idCard: return "ID Card"
        default: return rawValue.capitalized
        }
    }

    var icon: String {
        switch self {
        case .electronics: return "headphones"
        case .keys: return "key.fill"
        case .idCard: return "person.text.rectangle.fill"
        case .wallet: return "wallet.bifold.fill"
        case .clothing: return "tshirt.fill"
        case .books: return "books.vertical.fill"
        case .bottle: return "waterbottle.fill"
        case .other: return "shippingbox.fill"
        }
    }
}

/// A Lost & Found listing, decoded from the `lost_found_feed` VIEW
/// (items joined with the owner's name and avatar).
struct LostFoundItem: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    let ownerId: UUID
    var kind: ItemKind
    var title: String
    var description: String
    var location: String
    var category: ItemCategory
    var imageUrl: String?
    var status: ItemStatus
    let createdAt: Date
    var ownerName: String
    var ownerAvatarUrl: String?

    var isResolved: Bool { status == .resolved }
}

struct NewLostFoundItem: Encodable, Sendable {
    let id: UUID
    let ownerId: UUID
    let kind: ItemKind
    let title: String
    let description: String
    let location: String
    let category: ItemCategory
    let imageUrl: String?
}
