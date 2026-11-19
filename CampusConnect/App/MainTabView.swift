import SwiftUI

enum AppTab: Hashable {
    case home, events, lostFound, profile
}

/// The signed-in experience: four tabs, each with its own NavigationStack.
/// Shared view models are created here (once per signed-in user) and handed down.
struct MainTabView: View {
    @State private var selectedTab: AppTab = .home
    @State private var feed: FeedViewModel
    @State private var events: EventsViewModel
    @State private var lostFound: LostFoundViewModel

    init(session: AppSession) {
        _feed = State(initialValue: FeedViewModel(backend: session.backend, session: session))
        _events = State(initialValue: EventsViewModel(backend: session.backend, session: session))
        _lostFound = State(initialValue: LostFoundViewModel(backend: session.backend, session: session))
    }

    var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Home", systemImage: "house.fill", value: AppTab.home) {
                FeedView(viewModel: feed, events: events, selectedTab: $selectedTab)
            }
            Tab("Events", systemImage: "calendar", value: AppTab.events) {
                EventsView(viewModel: events)
            }
            Tab("Lost & Found", systemImage: "magnifyingglass", value: AppTab.lostFound) {
                LostFoundView(viewModel: lostFound)
            }
            Tab("Profile", systemImage: "person.crop.circle.fill", value: AppTab.profile) {
                MyProfileView(events: events, feed: feed)
            }
        }
        .sensoryFeedback(.selection, trigger: selectedTab)
    }
}
