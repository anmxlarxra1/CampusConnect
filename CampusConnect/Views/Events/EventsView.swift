import SwiftUI

struct EventsView: View {
    @Bindable var viewModel: EventsViewModel

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    categoryFilter
                    content
                }
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.xl)
            }
            .refreshable { await viewModel.load() }
            .ccScreenBackground()
            .navigationTitle("Events")
            .campusRoutes(events: viewModel)
            .errorToast($viewModel.actionError)
            .task { await viewModel.loadIfNeeded() }
        }
    }

    private var categoryFilter: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: Spacing.xs) {
                FilterChip(title: "All", isSelected: viewModel.selectedCategory == nil) {
                    viewModel.selectedCategory = nil
                }
                ForEach(EventCategory.allCases) { category in
                    FilterChip(title: category.title, icon: category.icon, tint: category.color,
                               isSelected: viewModel.selectedCategory == category) {
                        viewModel.selectedCategory = viewModel.selectedCategory == category ? nil : category
                    }
                }
            }
        }
        .scrollClipDisabled()
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle, .loading:
            ForEach(0..<4, id: \.self) { _ in
                RoundedRectangle(cornerRadius: Radius.lg).fill(Color.ccElevated).frame(height: 88).shimmering()
            }
        case .failed(let message):
            ErrorStateView(message: message) { Task { await viewModel.load() } }
        case .loaded:
            let events = viewModel.filteredEvents
            if events.isEmpty {
                EmptyStateView(icon: "calendar.badge.exclamationmark", title: "No upcoming events",
                               message: "Check back soon — new events are added all the time.")
            } else {
                if let featured = events.first {
                    NavigationLink(value: Route.event(featured.id)) {
                        FeaturedEventCard(event: featured)
                    }
                    .buttonStyle(PressableButtonStyle())
                }
                if events.count > 1 {
                    SectionHeader(title: "Upcoming")
                    ForEach(events.dropFirst()) { event in
                        NavigationLink(value: Route.event(event.id)) {
                            EventRowCard(event: event)
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
            }
        }
    }
}

/// Hero card for the next event.
private struct FeaturedEventCard: View {
    let event: CampusEvent

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                EventCover(event: event, symbolSize: 80)
                    .frame(height: 160)
                TagLabel(text: event.isToday ? "Today" : "Next up", icon: "sparkles", tint: .white.opacity(0.25), filled: true)
                    .padding(Spacing.md)
            }
            VStack(alignment: .leading, spacing: 6) {
                Text(event.title)
                    .font(.ccTitle)
                    .foregroundStyle(Color.ccTextPrimary)
                    .multilineTextAlignment(.leading)
                Label("\(event.startsAt.weekdayAndDate) · \(event.startsAt.timeShort)", systemImage: "calendar")
                Label(event.location, systemImage: "mappin.and.ellipse")
                HStack {
                    Label("\(event.attendeeCount) going", systemImage: "person.2.fill")
                    Spacer()
                    if event.isRegistered {
                        TagLabel(text: "You're going", icon: "checkmark", tint: .ccSuccess)
                    }
                }
            }
            .font(.subheadline)
            .foregroundStyle(Color.ccTextSecondary)
            .padding(Spacing.md)
        }
        .background(Color.ccCard)
        .clipShape(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous).strokeBorder(Color.ccStroke))
        .shadow(color: .black.opacity(0.06), radius: 14, y: 8)
    }
}
