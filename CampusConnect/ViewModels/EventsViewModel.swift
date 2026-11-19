import Foundation
import Observation

/// Single source of truth for events. One instance is shared by the Home tab
/// ("Happening soon" carousel) and the Events tab, so joining an event in one
/// place is instantly reflected in the other.
@MainActor
@Observable
final class EventsViewModel {
    private(set) var events: [CampusEvent] = []
    private(set) var state: LoadState = .idle
    private(set) var pendingEventIds: Set<UUID> = []
    var selectedCategory: EventCategory?
    var actionError: String?

    private let backend: any CampusBackend
    private let session: AppSession

    init(backend: any CampusBackend, session: AppSession) {
        self.backend = backend
        self.session = session
    }

    var filteredEvents: [CampusEvent] {
        guard let selectedCategory else { return events }
        return events.filter { $0.category == selectedCategory }
    }

    var registeredCount: Int { events.filter(\.isRegistered).count }

    func event(withId id: UUID) -> CampusEvent? {
        events.first { $0.id == id }
    }

    func loadIfNeeded() async {
        guard state == .idle else { return }
        await load()
    }

    func load() async {
        if events.isEmpty { state = .loading }
        do {
            events = try await backend.fetchUpcomingEvents()
            state = .loaded
        } catch {
            if events.isEmpty { state = .failed(AppError.message(for: error)) } else { actionError = AppError.message(for: error) }
        }
    }

    func toggleRegistration(_ event: CampusEvent) async {
        guard let userId = session.currentProfile?.id,
              let index = events.firstIndex(where: { $0.id == event.id }),
              !pendingEventIds.contains(event.id) else { return }
        let original = events[index]
        if !original.isRegistered && original.isFull {
            actionError = "Sorry, this event is full."
            return
        }
        pendingEventIds.insert(event.id)
        defer { pendingEventIds.remove(event.id) }

        events[index] = original.togglingRegistration()
        do {
            try await backend.setRegistration(eventId: event.id, userId: userId, registered: !original.isRegistered)
        } catch {
            if let i = events.firstIndex(where: { $0.id == event.id }) { events[i] = original }
            actionError = AppError.message(for: error)
        }
    }
}
