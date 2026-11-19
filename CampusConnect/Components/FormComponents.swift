import SwiftUI
import PhotosUI

/// Text field with a leading icon, rounded background and inline error message.
struct CCTextField: View {
    let icon: String
    let placeholder: String
    @Binding var text: String
    var isSecure = false
    var error: String?
    var keyboard: UIKeyboardType = .default
    var contentType: UITextContentType?
    var capitalization: TextInputAutocapitalization = .sentences

    @State private var isRevealed = false
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: Spacing.sm) {
                Image(systemName: icon)
                    .foregroundStyle(isFocused ? Color.ccBrand : Color.ccTextSecondary)
                    .frame(width: 20)
                Group {
                    if isSecure && !isRevealed {
                        SecureField(placeholder, text: $text)
                    } else {
                        TextField(placeholder, text: $text)
                    }
                }
                .focused($isFocused)
                .keyboardType(keyboard)
                .textContentType(contentType)
                .textInputAutocapitalization(capitalization)
                .autocorrectionDisabled(isSecure || keyboard == .emailAddress)

                if isSecure {
                    Button { isRevealed.toggle() } label: {
                        Image(systemName: isRevealed ? "eye.slash" : "eye")
                            .foregroundStyle(Color.ccTextSecondary)
                    }
                    .accessibilityLabel(isRevealed ? "Hide password" : "Show password")
                }
            }
            .padding(.horizontal, Spacing.md)
            .frame(height: 52)
            .background(Color.ccElevated, in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 1.5)
            )
            .animation(.easeOut(duration: 0.15), value: isFocused)

            if let error {
                Text(error)
                    .font(.caption)
                    .foregroundStyle(Color.ccDanger)
                    .padding(.leading, 4)
                    .transition(.opacity)
            }
        }
    }

    private var borderColor: Color {
        if error != nil { return .ccDanger }
        return isFocused ? .ccBrand : .clear
    }
}

/// Lets the user pick a photo from their library; shows a preview with a remove button.
struct PhotoPickerField: View {
    @Binding var imageData: Data?
    var title = "Add Photo"
    var height: CGFloat = 180

    @State private var selection: PhotosPickerItem?
    @State private var isLoading = false

    var body: some View {
        Group {
            if let imageData, let image = UIImage(data: imageData) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: height)
                    .frame(maxWidth: .infinity)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
                    .overlay(alignment: .topTrailing) {
                        Button {
                            withAnimation { self.imageData = nil; selection = nil }
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .font(.title2)
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, .black.opacity(0.55))
                        }
                        .padding(Spacing.xs)
                        .accessibilityLabel("Remove photo")
                    }
            } else {
                PhotosPicker(selection: $selection, matching: .images) {
                    VStack(spacing: Spacing.xs) {
                        if isLoading {
                            ProgressView()
                        } else {
                            Image(systemName: "photo.badge.plus").font(.title)
                            Text(title).font(.subheadline.weight(.semibold))
                        }
                    }
                    .foregroundStyle(Color.ccBrand)
                    .frame(maxWidth: .infinity)
                    .frame(height: 110)
                    .background(Color.ccBrand.opacity(0.07), in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
                    .overlay(
                        RoundedRectangle(cornerRadius: Radius.md, style: .continuous)
                            .strokeBorder(Color.ccBrand.opacity(0.35), style: StrokeStyle(lineWidth: 1.5, dash: [6]))
                    )
                }
            }
        }
        .onChange(of: selection) { _, item in
            guard let item else { return }
            isLoading = true
            Task {
                let data = try? await item.loadTransferable(type: Data.self)
                withAnimation { imageData = data }
                isLoading = false
            }
        }
    }
}

/// A labelled group used inside composer / editor forms.
struct FormSection<Content: View>: View {
    let title: String
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.xs) {
            Text(title)
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Color.ccTextSecondary)
                .textCase(.uppercase)
                .padding(.leading, 4)
            content()
        }
    }
}

/// Multi-line text input with placeholder and character counter.
struct CCTextEditor: View {
    let placeholder: String
    @Binding var text: String
    var limit: Int
    var minHeight: CGFloat = 120

    var body: some View {
        VStack(alignment: .trailing, spacing: 4) {
            TextField(placeholder, text: $text, axis: .vertical)
                .lineLimit(4...12)
                .padding(Spacing.md)
                .frame(minHeight: minHeight, alignment: .topLeading)
                .background(Color.ccElevated, in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            Text("\(text.count)/\(limit)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(text.count > limit ? Color.ccDanger : Color.ccTextSecondary)
        }
    }
}
