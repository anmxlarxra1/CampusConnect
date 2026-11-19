import SwiftUI

/// Sheet for writing a new post. Calls `onPosted` with the created post so the
/// feed can show it immediately without reloading everything.
struct ComposePostView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: ComposePostViewModel
    @FocusState private var isEditorFocused: Bool
    private let author: Profile?
    private let onPosted: (Post) -> Void

    init(session: AppSession, onPosted: @escaping (Post) -> Void) {
        _viewModel = State(initialValue: ComposePostViewModel(backend: session.backend, session: session))
        author = session.currentProfile
        self.onPosted = onPosted
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    HStack(alignment: .top, spacing: Spacing.sm) {
                        AvatarView(name: author?.fullName ?? "", imageUrl: author?.avatarUrl, size: 44)
                        TextField("What's happening on campus?", text: $viewModel.content, axis: .vertical)
                            .font(.title3)
                            .lineLimit(5...14)
                            .focused($isEditorFocused)
                    }

                    HStack {
                        Spacer()
                        Text("\(viewModel.remainingCharacters)")
                            .font(.caption.monospacedDigit().weight(.semibold))
                            .foregroundStyle(viewModel.remainingCharacters < 0 ? Color.ccDanger : Color.ccTextSecondary)
                    }

                    PhotoPickerField(imageData: $viewModel.imageData, height: 220)

                    FormSection(title: "Category") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: Spacing.xs) {
                                ForEach(PostCategory.allCases) { category in
                                    FilterChip(title: category.title, icon: category.icon, tint: category.color,
                                               isSelected: viewModel.category == category) {
                                        viewModel.category = category
                                    }
                                }
                            }
                        }
                    }

                    if let error = viewModel.errorMessage {
                        MessageBanner(text: error, icon: "exclamationmark.circle.fill", tint: .ccDanger)
                    }
                }
                .padding(Spacing.md)
            }
            .ccScreenBackground()
            .navigationTitle("New Post")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    if viewModel.isPosting {
                        ProgressView()
                    } else {
                        Button("Post") {
                            Task {
                                if let post = await viewModel.submit() {
                                    onPosted(post)
                                    dismiss()
                                }
                            }
                        }
                        .fontWeight(.bold)
                        .disabled(!viewModel.canPost)
                    }
                }
            }
            .onAppear { isEditorFocused = true }
            .interactiveDismissDisabled(viewModel.isPosting)
        }
    }
}
