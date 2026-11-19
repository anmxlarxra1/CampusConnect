import SwiftUI
import PhotosUI

struct EditProfileView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var viewModel: EditProfileViewModel
    @State private var photoSelection: PhotosPickerItem?
    private let onSaved: () -> Void

    init(profile: Profile, session: AppSession, onSaved: @escaping () -> Void) {
        _viewModel = State(initialValue: EditProfileViewModel(profile: profile, backend: session.backend, session: session))
        self.onSaved = onSaved
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: Spacing.lg) {
                    avatarPicker

                    FormSection(title: "Full name") {
                        CCTextField(icon: "person.fill", placeholder: "Full name", text: $viewModel.fullName,
                                    error: viewModel.nameError, contentType: .name, capitalization: .words)
                    }

                    FormSection(title: "Department") {
                        Picker("Department", selection: $viewModel.department) {
                            ForEach(Department.all, id: \.self) { Text($0).tag($0) }
                        }
                        .pickerStyle(.menu)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Spacing.xs)
                        .frame(height: 52)
                        .background(Color.ccElevated, in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
                    }

                    FormSection(title: "Academic year") {
                        Picker("Academic year", selection: $viewModel.academicYear) {
                            ForEach(AcademicYear.all, id: \.self) { Text(AcademicYear.label(for: $0)).tag($0) }
                        }
                        .pickerStyle(.menu)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.horizontal, Spacing.xs)
                        .frame(height: 52)
                        .background(Color.ccElevated, in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
                    }

                    FormSection(title: "Bio") {
                        CCTextEditor(placeholder: "Tell other students about yourself", text: $viewModel.bio,
                                     limit: EditProfileViewModel.bioLimit, minHeight: 100)
                    }

                    if let error = viewModel.errorMessage {
                        MessageBanner(text: error, icon: "exclamationmark.circle.fill", tint: .ccDanger)
                    }
                }
                .padding(Spacing.md)
            }
            .scrollDismissesKeyboard(.interactively)
            .ccScreenBackground()
            .navigationTitle("Edit Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) {
                    if viewModel.isSaving {
                        ProgressView()
                    } else {
                        Button("Save") {
                            Task {
                                if await viewModel.save() != nil {
                                    onSaved()
                                    dismiss()
                                }
                            }
                        }
                        .fontWeight(.bold)
                        .disabled(!viewModel.canSave)
                    }
                }
            }
            .interactiveDismissDisabled(viewModel.isSaving)
        }
    }

    private var avatarPicker: some View {
        // Capture plain values first: the PhotosPicker label closure isn't main-actor isolated.
        let newAvatarData = viewModel.newAvatarData
        let name = viewModel.fullName
        let currentAvatarUrl = viewModel.currentAvatarUrl
        return PhotosPicker(selection: $photoSelection, matching: .images) {
            ZStack(alignment: .bottomTrailing) {
                Group {
                    if let data = newAvatarData, let image = UIImage(data: data) {
                        Image(uiImage: image).resizable().scaledToFill()
                            .frame(width: 112, height: 112).clipShape(Circle())
                    } else {
                        AvatarView(name: name, imageUrl: currentAvatarUrl, size: 112)
                    }
                }
                Image(systemName: "camera.fill")
                    .font(.footnote.weight(.bold))
                    .foregroundStyle(.white)
                    .frame(width: 34, height: 34)
                    .background(LinearGradient.ccBrand, in: Circle())
                    .overlay(Circle().strokeBorder(Color.ccBackground, lineWidth: 3))
            }
        }
        .accessibilityLabel("Change profile photo")
        .onChange(of: photoSelection) { _, item in
            guard let item else { return }
            Task {
                if let data = try? await item.loadTransferable(type: Data.self) {
                    withAnimation { viewModel.newAvatarData = data }
                }
            }
        }
        .padding(.top, Spacing.sm)
    }
}
