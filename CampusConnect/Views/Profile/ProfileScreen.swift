import SwiftUI

/// Shows any student's profile (yours or someone else's) plus their posts.
struct ProfileScreen: View {
    @Environment(AppSession.self) private var session
    let userId: UUID
    let events: EventsViewModel
    var onEdit: (() -> Void)?

    @State private var viewModel: ProfileViewModel?

    var body: some View {
        Group {
            if let viewModel {
                ProfileContent(viewModel: viewModel, events: events, onEdit: onEdit)
            } else {
                Color.ccBackground.ignoresSafeArea()
            }
        }
        .task {
            if viewModel == nil {
                viewModel = ProfileViewModel(userId: userId, backend: session.backend, session: session)
            }
        }
    }
}

private struct ProfileContent: View {
    @Environment(AppSession.self) private var session
    @Bindable var viewModel: ProfileViewModel
    let events: EventsViewModel
    var onEdit: (() -> Void)?

    var body: some View {
        ScrollView {
            switch viewModel.state {
            case .failed(let message) where viewModel.profile == nil:
                ErrorStateView(message: message) { Task { await viewModel.load() } }
                    .padding(.top, 80)
            default:
                if let profile = viewModel.profile {
                    VStack(spacing: Spacing.lg) {
                        ProfileHeader(profile: profile, isCurrentUser: viewModel.isCurrentUser, onEdit: onEdit)
                        statsRow
                        postsList
                    }
                    .padding(.bottom, Spacing.xl)
                } else {
                    ProgressView().padding(.top, 120)
                }
            }
        }
        .ccScreenBackground()
        .refreshable { await viewModel.load() }
        .task { await viewModel.load() }
        .onChange(of: session.currentProfile) { _, updated in
            if viewModel.isCurrentUser, let updated { viewModel.apply(updated) }
        }
        .errorToast($viewModel.actionError)
        .navigationTitle(viewModel.isCurrentUser ? "" : (viewModel.profile?.firstName ?? ""))
        .navigationBarTitleDisplayMode(.inline)
    }

    private var statsRow: some View {
        HStack(spacing: 0) {
            StatItem(value: viewModel.posts.count, label: "Posts")
            Divider().frame(height: 32)
            StatItem(value: viewModel.totalLikes, label: "Likes")
            if viewModel.isCurrentUser {
                Divider().frame(height: 32)
                StatItem(value: events.registeredCount, label: "Events")
            }
        }
        .ccCard(padding: Spacing.sm)
        .padding(.horizontal, Spacing.md)
    }

    @ViewBuilder
    private var postsList: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            SectionHeader(title: viewModel.isCurrentUser ? "My posts" : "Posts")
            if viewModel.state == .loading && viewModel.posts.isEmpty {
                SkeletonPostCard()
            } else if viewModel.posts.isEmpty {
                EmptyStateView(
                    icon: "square.and.pencil",
                    title: "No posts yet",
                    message: viewModel.isCurrentUser ? "Your posts will appear here." : "This student hasn't posted yet."
                )
            } else {
                ForEach(viewModel.posts) { post in
                    PostCard(
                        post: post,
                        isOwnPost: viewModel.isCurrentUser,
                        onLike: { Task { await viewModel.toggleLike(post) } },
                        onDelete: { Task { await viewModel.delete(post) } }
                    )
                }
            }
        }
        .padding(.horizontal, Spacing.md)
    }
}

private struct ProfileHeader: View {
    let profile: Profile
    let isCurrentUser: Bool
    var onEdit: (() -> Void)?

    var body: some View {
        VStack(spacing: Spacing.sm) {
            ZStack(alignment: .bottom) {
                LinearGradient.ccBrand
                    .frame(height: 150)
                    .overlay(alignment: .topTrailing) {
                        Circle().fill(.white.opacity(0.08)).frame(width: 180).offset(x: 50, y: -70)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: Radius.xl, style: .continuous))
                    .padding(.horizontal, Spacing.md)

                AvatarView(name: profile.fullName, imageUrl: profile.avatarUrl, size: 104)
                    .padding(4)
                    .background(Color.ccBackground, in: Circle())
                    .offset(y: 52)
            }
            .padding(.bottom, 52)

            VStack(spacing: 6) {
                Text(profile.fullName)
                    .font(.ccTitle)
                    .foregroundStyle(Color.ccTextPrimary)
                HStack(spacing: Spacing.xs) {
                    TagLabel(text: profile.department, icon: "building.columns.fill", tint: .ccBrand)
                    TagLabel(text: profile.yearLabel, icon: "graduationcap.fill", tint: .ccAccent)
                }
                if !profile.bio.isEmpty {
                    Text(profile.bio)
                        .font(.subheadline)
                        .foregroundStyle(Color.ccTextSecondary)
                        .multilineTextAlignment(.center)
                        .padding(.horizontal, Spacing.xl)
                        .padding(.top, 4)
                }
                Text("Joined \(profile.createdAt.formatted(.dateTime.month(.wide).year()))")
                    .font(.caption)
                    .foregroundStyle(Color.ccTextSecondary)
            }

            if isCurrentUser, let onEdit {
                Button(action: onEdit) {
                    Label("Edit Profile", systemImage: "pencil")
                        .font(.subheadline.weight(.semibold))
                        .padding(.horizontal, Spacing.lg)
                        .padding(.vertical, 10)
                        .background(Color.ccBrand.opacity(0.12), in: Capsule())
                        .foregroundStyle(Color.ccBrand)
                }
                .buttonStyle(PressableButtonStyle())
                .padding(.top, 4)
            }
        }
    }
}

private struct StatItem: View {
    let value: Int
    let label: String

    var body: some View {
        VStack(spacing: 2) {
            Text("\(value)")
                .font(.system(.title3, design: .rounded, weight: .bold))
                .foregroundStyle(Color.ccTextPrimary)
                .contentTransition(.numericText())
            Text(label)
                .font(.caption)
                .foregroundStyle(Color.ccTextSecondary)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }
}
