import SwiftUI

struct CreateItemView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: CreateItemViewModel
    private let onCreated: (LostFoundItem) -> Void

    init(session: AppSession, onCreated: @escaping (LostFoundItem) -> Void) {
        _viewModel = State(initialValue: CreateItemViewModel(backend: session.backend, session: session))
        self.onCreated = onCreated
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Spacing.lg) {
                    kindSelector

                    FormSection(title: "What is it?") {
                        CCTextField(icon: "tag.fill", placeholder: "e.g. Black AirPods case", text: $viewModel.title,
                                    error: viewModel.showErrors ? viewModel.titleError : nil)
                    }

                    FormSection(title: viewModel.kind == .lost ? "Where did you lose it?" : "Where did you find it?") {
                        CCTextField(icon: "mappin.and.ellipse", placeholder: "e.g. Library, 2nd floor", text: $viewModel.location,
                                    error: viewModel.showErrors ? viewModel.locationError : nil)
                    }

                    FormSection(title: "Category") {
                        ScrollView(.horizontal, showsIndicators: false) {
                            HStack(spacing: Spacing.xs) {
                                ForEach(ItemCategory.allCases) { category in
                                    FilterChip(title: category.title, icon: category.icon,
                                               isSelected: viewModel.category == category) {
                                        viewModel.category = category
                                    }
                                }
                            }
                        }
                        .scrollClipDisabled()
                    }

                    FormSection(title: "Description") {
                        CCTextEditor(placeholder: "Color, brand, distinguishing marks…", text: $viewModel.description, limit: 500)
                    }

                    FormSection(title: "Photo (optional)") {
                        PhotoPickerField(imageData: $viewModel.imageData, title: "Add a photo of the item")
                    }

                    if let error = viewModel.errorMessage {
                        MessageBanner(text: error, icon: "exclamationmark.circle.fill", tint: .ccDanger)
                    }

                    PrimaryButton(title: "Post Listing", icon: "paperplane.fill", isLoading: viewModel.isSaving) {
                        submit()
                    }
                }
                .padding(Spacing.md)
            }
            .scrollDismissesKeyboard(.interactively)
            .ccScreenBackground()
            .navigationTitle("Report an Item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Post") { submit() }
                        .fontWeight(.bold)
                        .disabled(viewModel.isSaving)
                }
            }
            .interactiveDismissDisabled(viewModel.isSaving)
        }
    }

    private func submit() {
        Task {
            if let item = await viewModel.submit() {
                onCreated(item)
                dismiss()
            }
        }
    }

    private var kindSelector: some View {
        HStack(spacing: Spacing.sm) {
            ForEach(ItemKind.allCases) { kind in
                let isSelected = viewModel.kind == kind
                Button {
                    withAnimation(.snappy) { viewModel.kind = kind }
                } label: {
                    VStack(spacing: Spacing.xs) {
                        Image(systemName: kind.icon).font(.title2)
                        Text(kind == .lost ? "I lost something" : "I found something")
                            .font(.subheadline.weight(.semibold))
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: 92)
                    .foregroundStyle(isSelected ? .white : kind.color)
                    .background(isSelected ? AnyShapeStyle(kind.color) : AnyShapeStyle(kind.color.opacity(0.1)),
                                in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
                }
                .buttonStyle(PressableButtonStyle())
            }
        }
    }
}
