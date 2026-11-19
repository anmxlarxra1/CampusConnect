import SwiftUI

struct ItemDetailView: View {
    @Environment(\.dismiss) private var dismiss
    let itemId: UUID
    @Bindable var viewModel: LostFoundViewModel
    @State private var confirmDelete = false
    @State private var isWorking = false

    var body: some View {
        Group {
            if let item = viewModel.item(withId: itemId) {
                content(item)
            } else {
                EmptyStateView(icon: "shippingbox", title: "Listing removed", message: "This listing is no longer available.")
            }
        }
        .ccScreenBackground()
        .navigationBarTitleDisplayMode(.inline)
        .errorToast($viewModel.actionError)
    }

    private func content(_ item: LostFoundItem) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Spacing.lg) {
                ItemThumbnail(item: item, iconSize: 72)
                    .frame(height: 260)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))

                VStack(alignment: .leading, spacing: Spacing.xs) {
                    HStack(spacing: Spacing.xs) {
                        TagLabel(text: item.kind.title, icon: item.kind.icon, tint: item.kind.color, filled: true)
                        TagLabel(text: item.category.title, icon: item.category.icon, tint: .ccBrand)
                        if item.isResolved {
                            TagLabel(text: "Resolved", icon: "checkmark.seal.fill", tint: .ccSuccess)
                        }
                    }
                    Text(item.title)
                        .font(.ccLargeTitle)
                        .foregroundStyle(Color.ccTextPrimary)
                }

                VStack(spacing: 0) {
                    InfoRow(icon: "mappin.and.ellipse", tint: .ccAccent, title: item.location,
                            subtitle: item.kind == .lost ? "Last seen" : "Found at")
                    Divider().padding(.leading, 56)
                    InfoRow(icon: "clock.fill", tint: .ccBrand,
                            title: item.createdAt.formatted(date: .abbreviated, time: .shortened), subtitle: "Posted")
                }
                .ccCard(padding: Spacing.xs)

                if !item.description.isEmpty {
                    VStack(alignment: .leading, spacing: Spacing.xs) {
                        Text("Details").font(.ccHeadline).foregroundStyle(Color.ccTextPrimary)
                        Text(item.description)
                            .foregroundStyle(Color.ccTextSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }

                NavigationLink(value: Route.profile(item.ownerId)) {
                    HStack(spacing: Spacing.sm) {
                        AvatarView(name: item.ownerName, imageUrl: item.ownerAvatarUrl, size: 44)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Posted by").font(.caption).foregroundStyle(Color.ccTextSecondary)
                            Text(item.ownerName).font(.ccHeadline).foregroundStyle(Color.ccTextPrimary)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundStyle(Color.ccTextSecondary)
                    }
                    .ccCard(padding: Spacing.sm)
                }
                .buttonStyle(PressableButtonStyle())

                if viewModel.isOwner(item) { ownerActions(item) }
            }
            .padding(Spacing.md)
        }
        .confirmationDialog("Delete this listing?", isPresented: $confirmDelete, titleVisibility: .visible) {
            Button("Delete Listing", role: .destructive) {
                Task {
                    if await viewModel.delete(item) { dismiss() }
                }
            }
        }
    }

    private func ownerActions(_ item: LostFoundItem) -> some View {
        VStack(spacing: Spacing.sm) {
            PrimaryButton(
                title: item.isResolved ? "Reopen Listing" : (item.kind == .lost ? "I Found It — Mark Resolved" : "Returned — Mark Resolved"),
                icon: item.isResolved ? "arrow.uturn.backward" : "checkmark.seal.fill",
                isLoading: isWorking,
                style: item.isResolved ? .subtle : .brand
            ) {
                Task {
                    isWorking = true
                    await viewModel.setResolved(item, resolved: !item.isResolved)
                    isWorking = false
                }
            }
            PrimaryButton(title: "Delete Listing", icon: "trash", style: .destructive) { confirmDelete = true }
        }
        .padding(.top, Spacing.xs)
    }
}

/// Profile destination for the Lost & Found stack (which doesn't share the events view model).
struct OwnerProfileRoute: View {
    @Environment(AppSession.self) private var session
    let userId: UUID
    @State private var events: EventsViewModel?

    var body: some View {
        Group {
            if let events {
                ProfileScreen(userId: userId, events: events)
            }
        }
        .task {
            if events == nil { events = EventsViewModel(backend: session.backend, session: session) }
        }
    }
}
