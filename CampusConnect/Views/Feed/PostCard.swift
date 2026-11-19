import SwiftUI

/// One post in the feed. It is a "dumb" view: it displays a `Post` and reports
/// taps through closures. The ViewModel decides what a like/delete actually does.
struct PostCard: View {
    let post: Post
    let isOwnPost: Bool
    var onLike: () -> Void
    var onDelete: () -> Void

    @State private var showDeleteConfirmation = false

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            header
            Text(post.content)
                .font(.ccBody)
                .foregroundStyle(Color.ccTextPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .textSelection(.enabled)

            if let imageUrl = post.imageUrl {
                RemoteImage(reference: imageUrl) {
                    Rectangle().fill(Color.ccElevated).shimmering()
                }
                .frame(height: 220)
                .frame(maxWidth: .infinity)
                .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            }
            footer
        }
        .ccCard()
        .confirmationDialog("Delete this post?", isPresented: $showDeleteConfirmation, titleVisibility: .visible) {
            Button("Delete Post", role: .destructive, action: onDelete)
        } message: {
            Text("This can't be undone.")
        }
    }

    private var header: some View {
        HStack(spacing: Spacing.sm) {
            NavigationLink(value: Route.profile(post.authorId)) {
                HStack(spacing: Spacing.sm) {
                    AvatarView(name: post.authorName, imageUrl: post.authorAvatarUrl, size: 44)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(post.authorName)
                            .font(.ccHeadline)
                            .foregroundStyle(Color.ccTextPrimary)
                        Text("\(post.authorDepartment) · \(AcademicYear.shortLabel(for: post.authorYear))")
                            .font(.caption)
                            .foregroundStyle(Color.ccTextSecondary)
                            .lineLimit(1)
                    }
                }
            }
            .buttonStyle(.plain)

            Spacer(minLength: 0)

            Text(post.createdAt.relativeShort())
                .font(.caption.weight(.medium))
                .foregroundStyle(Color.ccTextSecondary)

            if isOwnPost {
                Menu {
                    Button("Delete Post", systemImage: "trash", role: .destructive) { showDeleteConfirmation = true }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(.body.weight(.semibold))
                        .foregroundStyle(Color.ccTextSecondary)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .accessibilityLabel("Post options")
            }
        }
    }

    private var footer: some View {
        HStack(spacing: Spacing.lg) {
            Button(action: onLike) {
                HStack(spacing: 6) {
                    Image(systemName: post.likedByMe ? "heart.fill" : "heart")
                        .foregroundStyle(post.likedByMe ? Color.ccAccent : Color.ccTextSecondary)
                        .symbolEffect(.bounce, value: post.likedByMe)
                    Text("\(post.likeCount)")
                        .contentTransition(.numericText())
                        .foregroundStyle(post.likedByMe ? Color.ccAccent : Color.ccTextSecondary)
                }
                .font(.subheadline.weight(.semibold))
                .animation(.snappy, value: post.likeCount)
                .padding(.vertical, 6)
                .padding(.trailing, 8)
                .contentShape(Rectangle()) // whole area is tappable, not just the glyph
            }
            .buttonStyle(.plain)
            .sensoryFeedback(.impact(weight: .light), trigger: post.likedByMe)
            .accessibilityLabel(post.likedByMe ? "Unlike" : "Like")
            .accessibilityValue("\(post.likeCount) likes")

            ShareLink(item: "\(post.authorName) on CampusConnect: \(post.content)") {
                Image(systemName: "square.and.arrow.up")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ccTextSecondary)
            }
            .accessibilityLabel("Share")

            Spacer()

            TagLabel(text: post.category.title, icon: post.category.icon, tint: post.category.color)
        }
        .padding(.top, 2)
    }
}
