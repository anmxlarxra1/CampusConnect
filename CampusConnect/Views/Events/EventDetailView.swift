import SwiftUI

/// Event details with a sticky "Join event" button.
/// It reads the event from the shared EventsViewModel by id, so the
/// registration state is always the single source of truth.
struct EventDetailView: View {
    let eventId: UUID
    @Bindable var viewModel: EventsViewModel

    var body: some View {
        Group {
            if let event = viewModel.event(withId: eventId) {
                content(event)
            } else {
                EmptyStateView(icon: "calendar.badge.exclamationmark", title: "Event unavailable",
                               message: "This event may have ended or been removed.")
            }
        }
        .ccScreenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .errorToast($viewModel.actionError)
    }

    private func content(_ event: CampusEvent) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                EventCover(event: event, symbolSize: 110)
                    .frame(height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    TagLabel(text: event.category.title, icon: event.category.icon, tint: event.category.color)
                    Text(event.title)
                        .font(.ccLargeTitle)
                        .foregroundStyle(Color.ccTextPrimary)
                    Text("Hosted by \(event.hostName)")
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(Color.ccTextSecondary)
                }

                VStack(spacing: 0) {
                    InfoRow(icon: "calendar", tint: .ccBrand, title: event.startsAt.weekdayAndDate, subtitle: event.timeRange)
                    Divider().padding(.leading, 56)
                    InfoRow(icon: "mappin.and.ellipse", tint: .ccAccent, title: event.location, subtitle: "Location")
                    Divider().padding(.leading, 56)
                    InfoRow(icon: "person.2.fill", tint: .ccSuccess,
                            title: "\(event.attendeeCount) going",
                            subtitle: capacityText(event))
                }
                .ccCard(padding: Spacing.xs)

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    Text("About").font(.ccHeadline).foregroundStyle(Color.ccTextPrimary)
                    Text(event.description)
                        .font(.body)
                        .foregroundStyle(Color.ccTextSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(Spacing.md)
            .padding(.bottom, 100)
        }
        .safeAreaInset(edge: .bottom) {
            registerBar(event)
        }
    }

    private func capacityText(_ event: CampusEvent) -> String {
        guard let spots = event.spotsLeft else { return "Open to everyone" }
        return spots == 0 ? "Event is full" : "\(spots) spots left"
    }

    private func registerBar(_ event: CampusEvent) -> some View {
        let isPending = viewModel.pendingEventIds.contains(event.id)
        return VStack {
            if event.isRegistered {
                PrimaryButton(title: "You're going · Cancel", icon: "checkmark.circle.fill",
                              isLoading: isPending, style: .subtle) {
                    Task { await viewModel.toggleRegistration(event) }
                }
            } else {
                PrimaryButton(title: event.isFull ? "Event Full" : "Join Event", icon: "plus.circle.fill",
                              isLoading: isPending, isEnabled: !event.isFull) {
                    Task { await viewModel.toggleRegistration(event) }
                }
            }
        }
        .padding(.horizontal, Spacing.md)
        .padding(.top, Spacing.lg)
        .padding(.bottom, Spacing.xs)
        // Short fade above, solid behind the button, so scrolled text never shows through.
        .background(alignment: .top) {
            VStack(spacing: 0) {
                LinearGradient(colors: [Color.ccBackground.opacity(0), Color.ccBackground], startPoint: .top, endPoint: .bottom)
                    .frame(height: Spacing.lg)
                Color.ccBackground
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .sensoryFeedback(.success, trigger: event.isRegistered) { _, new in new }
        .animation(.snappy, value: event.isRegistered)
    }
}

struct InfoRow: View {
    let icon: String
    let tint: Color
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: Spacing.sm) {
            Image(systemName: icon)
                .font(.body.weight(.semibold))
                .foregroundStyle(tint)
                .frame(width: 40, height: 40)
                .background(tint.opacity(0.12), in: RoundedRectangle(cornerRadius: Radius.sm, style: .continuous))
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.subheadline.weight(.semibold)).foregroundStyle(Color.ccTextPrimary)
                Text(subtitle).font(.caption).foregroundStyle(Color.ccTextSecondary)
            }
            Spacer()
        }
        .padding(Spacing.xs)
    }
}
