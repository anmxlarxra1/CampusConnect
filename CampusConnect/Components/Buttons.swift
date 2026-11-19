import SwiftUI

/// The main call-to-action button: brand gradient, full width, built-in spinner.
struct PrimaryButton: View {
    let title: String
    var icon: String?
    var isLoading = false
    var isEnabled = true
    var style: Style = .brand
    let action: () -> Void

    enum Style { case brand, subtle, destructive }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Spacing.xs) {
                if isLoading {
                    ProgressView().tint(style == .brand ? .white : .ccBrand)
                } else {
                    if let icon { Image(systemName: icon) }
                    Text(title)
                }
            }
            .font(.ccHeadline)
            .frame(maxWidth: .infinity)
            .frame(height: 54)
            .foregroundStyle(foreground)
            .background(background, in: RoundedRectangle(cornerRadius: Radius.md, style: .continuous))
            .opacity(isEnabled ? 1 : 0.5)
        }
        .buttonStyle(PressableButtonStyle())
        .disabled(!isEnabled || isLoading)
    }

    private var foreground: Color {
        switch style {
        case .brand: .white
        case .subtle: .ccBrand
        case .destructive: .ccDanger
        }
    }

    private var background: AnyShapeStyle {
        switch style {
        case .brand: AnyShapeStyle(LinearGradient.ccBrand)
        case .subtle: AnyShapeStyle(Color.ccBrand.opacity(0.12))
        case .destructive: AnyShapeStyle(Color.ccDanger.opacity(0.12))
        }
    }
}

/// Slight scale-down when pressed — makes taps feel physical.
struct PressableButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.25, dampingFraction: 0.7), value: configuration.isPressed)
    }
}

/// Selectable pill used for category filters.
struct FilterChip: View {
    let title: String
    var icon: String?
    var tint: Color = .ccBrand
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                if let icon { Image(systemName: icon).font(.caption.weight(.semibold)) }
                Text(title).font(.subheadline.weight(.semibold))
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .foregroundStyle(isSelected ? .white : Color.ccTextPrimary)
            .background {
                Capsule().fill(isSelected ? AnyShapeStyle(tint) : AnyShapeStyle(Color.ccCard))
            }
            .overlay(Capsule().strokeBorder(isSelected ? .clear : Color.ccStroke))
        }
        .buttonStyle(PressableButtonStyle())
        .animation(.snappy(duration: 0.2), value: isSelected)
    }
}

/// Small colored label, e.g. "Lost", "Academics", "Going".
struct TagLabel: View {
    let text: String
    var icon: String?
    var tint: Color = .ccBrand
    var filled = false

    var body: some View {
        HStack(spacing: 4) {
            if let icon { Image(systemName: icon) }
            Text(text)
        }
        .font(.caption2.weight(.bold))
        .textCase(.uppercase)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .foregroundStyle(filled ? .white : tint)
        .background(filled ? AnyShapeStyle(tint) : AnyShapeStyle(tint.opacity(0.14)), in: Capsule())
    }
}
