import SwiftUI

/// Type-safe navigation destinations. Pushing a value onto a NavigationStack
/// (`NavigationLink(value: Route.profile(id))`) shows the matching screen.
enum Route: Hashable {
    case profile(UUID)
    case event(UUID)
}

extension View {
    /// Registers the screens that can be pushed from any tab.
    func campusRoutes(events: EventsViewModel) -> some View {
        navigationDestination(for: Route.self) { route in
            switch route {
            case .profile(let id):
                ProfileScreen(userId: id, events: events)
            case .event(let id):
                EventDetailView(eventId: id, viewModel: events)
            }
        }
    }
}
