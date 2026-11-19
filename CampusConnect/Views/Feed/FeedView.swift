import SwiftUI

/// Home tab: greeting header, "Happening soon" events carousel, a composer
/// shortcut, category filters and the list of campus posts.
struct FeedView: View {
    @Environment(AppSession.self) private var session
    @Bindable var viewModel: FeedViewModel
    let events: EventsViewModel
    @Binding var selectedTab: AppTab

    @State private var isComposing = false

    var body: some View {
        NavigationStack {
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Spacing.lg) {
                    header
                    if session.isDemo { DemoModeBadge() }
                    upcomingEvents
                    composerPrompt
                    categoryFilter
                    postsSection
                }
                .padding(.horizontal, Spacing.md)
                .padding(.bottom, Spacing.xl)
            }
            .refreshable {
                // Pull-to-refresh: reload posts and events in parallel.
                async let posts: Void = viewModel.load()
                async let upcoming: Void = events.load()
                _ = await (posts, upcoming)
            }
            .ccScreenBackground()
            .toolbar(.hidden, for: .navigationBar)
            .campusRoutes(events: events)
            .sheet(isPresented: $isComposing) {
                ComposePostView(session: session) { post in
                    withAnimation(.spring) { viewModel.insert(post) }
                }
            }
            .errorToast($viewModel.actionError)
            .task {
                await viewModel.loadIfNeeded()
            }
            .task {
                await events.loadIfNeeded()
            }
        }
    }

    // MARK: Header

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 4) {
                Text("\(Greeting.forNow()), \(session.currentProfile?.firstName ?? "there") 👋")
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(Color.ccTextSecondary)
                Text("CampusConnect")
                    .font(.system(size: 32, weight: .heavy, design: .rounded))
                    .foregroundStyle(LinearGradient.ccBrand)
            }
            Spacer()
            Button {
                selectedTab = .profile
            } label: {
                AvatarView(name: session.currentProfile?.fullName ?? "", imageUrl: session.currentProfile?.avatarUrl, size: 46)
            }
            .accessibilityLabel("My profile")
        }
        .padding(.top, Spacing.sm)
    }

    // MARK: Events carousel

    @ViewBuilder
    private var upcomingEvents: some View {
        let upcoming = Array(events.events.prefix(5))
        if !upcoming.isEmpty || events.state == .loading {
            VStack(alignment: .leading, spacing: Spacing.sm) {
                SectionHeader(title: "Happening soon", actionTitle: "See all") { selectedTab = .events }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: Spacing.sm) {
                        if upcoming.isEmpty {
                            ForEach(0..<2, id: \.self) { _ in
                                RoundedRectangle(cornerRadius: Radius.lg).fill(Color.ccElevated)
                                    .frame(width: 260, height: 150).shimmering()
                            }
                        }
                        ForEach(upcoming) { event in
                            NavigationLink(value: Route.event(event.id)) {
                                EventHighlightCard(event: event)
                            }
                            .buttonStyle(PressableButtonStyle())
                        }
                    }
                    .scrollTargetLayout()
                }
                .scrollTargetBehavior(.viewAligned)
                .scrollClipDisabled()
            }
        }
    }

    // MARK: Composer

    private var composerPrompt: some View {
        Button { isComposing = true } label: {
            HStack(spacing: Spacing.sm) {
                AvatarView(name: session.currentProfile?.fullName ?? "", imageUrl: session.currentProfile?.avatarUrl, size: 40)
                Text("Share something with campus…")
                    .foregroundStyle(Color.ccTextSecondary)
                Spacer()
                Image(systemName: "square.and.pencil")
                    .font(.headline)
                    .foregroundStyle(.white)
                    .frame(width: 36, height: 36)
                    .background(LinearGradient.ccBrand, in: Circle())
            }
            .ccCard(padding: Spacing.sm, radius: Radius.xl)
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityLabel("Create a new post")
    }

    // MARK: Filters

    private var categoryFilter: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            SectionHeader(title: "Campus feed")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Spacing.xs) {
                    FilterChip(title: "All", isSelected: viewModel.selectedCategory == nil) {
                        viewModel.selectedCategory = nil
                    }
                    ForEach(PostCategory.allCases) { category in
                        FilterChip(title: category.title, icon: category.icon, tint: category.color,
                                   isSelected: viewModel.selectedCategory == category) {
                            viewModel.selectedCategory = viewModel.selectedCategory == category ? nil : category
                        }
                    }
                }
            }
            .scrollClipDisabled()
        }
    }

    // MARK: Posts

    @ViewBuilder
    private var postsSection: some View {
        switch viewModel.state {
        case .idle, .loading:
            ForEach(0..<3, id: \.self) { _ in SkeletonPostCard() }
        case .failed(let message):
            ErrorStateView(message: message) { Task { await viewModel.load() } }
        case .loaded:
            if viewModel.visiblePosts.isEmpty {
                EmptyStateView(
                    icon: "text.bubble.fill",
                    title: viewModel.selectedCategory == nil ? "No posts yet" : "Nothing here yet",
                    message: "Be the first to share what's happening on campus.",
                    actionTitle: "Write a post"
                ) { isComposing = true }
            } else {
                ForEach(viewModel.visiblePosts) { post in
                    PostCard(
                        post: post,
                        isOwnPost: post.authorId == session.currentProfile?.id,
                        onLike: { Task { await viewModel.toggleLike(post) } },
                        onDelete: { Task { await viewModel.delete(post) } }
                    )
                    .transition(.asymmetric(insertion: .move(edge: .top).combined(with: .opacity), removal: .opacity))
                }
            }
        }
    }
}
