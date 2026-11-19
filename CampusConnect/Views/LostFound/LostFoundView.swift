import SwiftUI

struct LostFoundView: View {
    @Environment(AppSession.self) private var session
    @Bindable var viewModel: LostFoundViewModel
    @State private var isCreating = false

    private let columns = [GridItem(.flexible(), spacing: Spacing.sm), GridItem(.flexible(), spacing: Spacing.sm)]

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.md) {
                    Picker("Filter", selection: $viewModel.filter) {
                        ForEach(LostFoundViewModel.Filter.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    content
                }
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.xl)
                .animation(.snappy, value: viewModel.filter)
            }
            .refreshable { await viewModel.load() }
            .searchable(text: $viewModel.searchText, prompt: "Search items or places")
            .ccScreenBackground()
            .navigationTitle("Lost & Found")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button { isCreating = true } label: {
                        Image(systemName: "plus.circle.fill").font(.title3)
                    }
                    .accessibilityLabel("Report an item")
                }
            }
            .navigationDestination(for: UUID.self) { id in
                ItemDetailView(itemId: id, viewModel: viewModel)
            }
            .navigationDestination(for: Route.self) { route in
                if case .profile(let id) = route {
                    OwnerProfileRoute(userId: id)
                }
            }
            .sheet(isPresented: $isCreating) {
                CreateItemView(session: session) { item in
                    withAnimation(.spring) { viewModel.insert(item) }
                }
            }
            .errorToast($viewModel.actionError)
            .task { await viewModel.loadIfNeeded() }
        }
    }

    @ViewBuilder
    private var content: some View {
        switch viewModel.state {
        case .idle, .loading:
            LazyVGrid(columns: columns, spacing: Spacing.sm) {
                ForEach(0..<4, id: \.self) { _ in
                    RoundedRectangle(cornerRadius: Radius.lg).fill(Color.ccElevated).frame(height: 210).shimmering()
                }
            }
        case .failed(let message):
            ErrorStateView(message: message) { Task { await viewModel.load() } }
        case .loaded:
            if viewModel.visibleItems.isEmpty {
                EmptyStateView(
                    icon: "magnifyingglass",
                    title: viewModel.searchText.isEmpty ? "No listings yet" : "No matches",
                    message: viewModel.searchText.isEmpty
                        ? "Lost something or found something? Help your campus by posting it."
                        : "Try a different search term.",
                    actionTitle: viewModel.searchText.isEmpty ? "Report an item" : nil
                ) { isCreating = true }
            } else {
                LazyVGrid(columns: columns, spacing: Spacing.sm) {
                    ForEach(viewModel.visibleItems) { item in
                        NavigationLink(value: item.id) {
                            ItemCard(item: item)
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
            }
        }
    }
}

/// Visual for an item: its photo, or a tinted category icon when there's no photo.
struct ItemThumbnail: View {
    let item: LostFoundItem
    var iconSize: CGFloat = 34

    var body: some View {
        ZStack {
            LinearGradient(colors: [item.kind.color.opacity(0.18), item.kind.color.opacity(0.06)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            Image(systemName: item.category.icon)
                .font(.system(size: iconSize, weight: .semibold))
                .foregroundStyle(item.kind.color.opacity(0.8))
            if let imageUrl = item.imageUrl {
                RemoteImage(reference: imageUrl) { Color.clear }
            }
        }
        .clipped()
    }
}

private struct ItemCard: View {
    let item: LostFoundItem

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ItemThumbnail(item: item)
                .frame(height: 118)
                .overlay(alignment: .topLeading) {
                    TagLabel(text: item.isResolved ? "Resolved" : item.kind.title,
                             icon: item.isResolved ? "checkmark" : item.kind.icon,
                             tint: item.isResolved ? .gray : item.kind.color, filled: true)
                        .padding(Spacing.xs)
                }

            VStack(alignment: .leading, spacing: 4) {
                Text(item.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ccTextPrimary)
                    .lineLimit(2, reservesSpace: true)
                    .multilineTextAlignment(.leading)
                Label(item.location, systemImage: "mappin")
                    .lineLimit(1)
                Text(item.createdAt.relativeShort())
            }
            .font(.caption)
            .foregroundStyle(Color.ccTextSecondary)
            .padding(Spacing.sm)
        }
        .background(Color.ccCard)
        .clipShape(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Radius.lg, style: .continuous).strokeBorder(Color.ccStroke))
        .shadow(color: .black.opacity(0.05), radius: 10, y: 5)
        .opacity(item.isResolved ? 0.6 : 1)
    }
}
