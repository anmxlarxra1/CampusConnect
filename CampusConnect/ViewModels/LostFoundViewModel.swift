import Foundation
import Observation

@MainActor
@Observable
final class LostFoundViewModel {
    enum Filter: String, CaseIterable, Identifiable {
        case all = "All", lost = "Lost", found = "Found"
        var id: String { rawValue }
    }

    private(set) var items: [LostFoundItem] = []
    private(set) var state: LoadState = .idle
    var filter: Filter = .all
    var searchText = ""
    var actionError: String?

    private let backend: any CampusBackend
    private let session: AppSession

    init(backend: any CampusBackend, session: AppSession) {
        self.backend = backend
        self.session = session
    }

    var visibleItems: [LostFoundItem] {
        items.filter { item in
            switch filter {
            case .all: true
            case .lost: item.kind == .lost
            case .found: item.kind == .found
            }
        }
        .filter { item in
            let query = searchText.trimmed
            guard !query.isEmpty else { return true }
            return item.title.localizedCaseInsensitiveContains(query)
                || item.location.localizedCaseInsensitiveContains(query)
                || item.description.localizedCaseInsensitiveContains(query)
        }
        // Open listings first, resolved ones at the bottom.
        .sorted { lhs, rhs in
            if lhs.isResolved != rhs.isResolved { return !lhs.isResolved }
            return lhs.createdAt > rhs.createdAt
        }
    }

    func isOwner(_ item: LostFoundItem) -> Bool { item.ownerId == session.currentProfile?.id }

    func item(withId id: UUID) -> LostFoundItem? { items.first { $0.id == id } }

    func loadIfNeeded() async {
        guard state == .idle else { return }
        await load()
    }

    func load() async {
        if items.isEmpty { state = .loading }
        do {
            items = try await backend.fetchItems()
            state = .loaded
        } catch {
            if items.isEmpty { state = .failed(AppError.message(for: error)) } else { actionError = AppError.message(for: error) }
        }
    }

    func insert(_ item: LostFoundItem) {
        items.insert(item, at: 0)
        state = .loaded
    }

    func setResolved(_ item: LostFoundItem, resolved: Bool) async {
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        let newStatus: ItemStatus = resolved ? .resolved : .open
        let original = items[index]
        items[index].status = newStatus
        do {
            try await backend.updateItemStatus(id: item.id, status: newStatus)
        } catch {
            if let i = items.firstIndex(where: { $0.id == item.id }) { items[i] = original }
            actionError = AppError.message(for: error)
        }
    }

    func delete(_ item: LostFoundItem) async -> Bool {
        do {
            try await backend.deleteItem(id: item.id)
            items.removeAll { $0.id == item.id }
            return true
        } catch {
            actionError = AppError.message(for: error)
            return false
        }
    }
}

@MainActor
@Observable
final class CreateItemViewModel {
    var kind: ItemKind = .lost
    var title = ""
    var description = ""
    var location = ""
    var category: ItemCategory = .other
    var imageData: Data?
    private(set) var isSaving = false
    var errorMessage: String?
    private(set) var showErrors = false

    private let backend: any CampusBackend
    private let session: AppSession

    init(backend: any CampusBackend, session: AppSession) {
        self.backend = backend
        self.session = session
    }

    var titleError: String? { Validators.required(title, field: "Title", max: 80) }
    var locationError: String? { Validators.required(location, field: "Location", max: 80) }
    var descriptionError: String? { description.count > 500 ? "Description must be 500 characters or fewer." : nil }
    var isValid: Bool { titleError == nil && locationError == nil && descriptionError == nil }

    func submit() async -> LostFoundItem? {
        showErrors = true
        guard isValid, !isSaving, let userId = session.currentProfile?.id else { return nil }
        isSaving = true
        errorMessage = nil
        defer { isSaving = false }
        do {
            var imageUrl: String?
            if let imageData {
                guard let jpeg = ImageProcessing.preparedJPEG(from: imageData) else { throw AppError.invalidImage }
                imageUrl = try await backend.uploadImage(jpeg, bucket: .itemImages, userId: userId)
            }
            return try await backend.createItem(NewLostFoundItem(
                id: UUID(), ownerId: userId, kind: kind, title: title.trimmed, description: description.trimmed,
                location: location.trimmed, category: category, imageUrl: imageUrl
            ))
        } catch {
            errorMessage = AppError.message(for: error)
            return nil
        }
    }
}
