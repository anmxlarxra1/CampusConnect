import SwiftUI
import UIKit

// MARK: - Design System
//
// Every color, spacing value and corner radius in the app comes from here.
// Changing the brand color in ONE place re-themes the whole app, and every
// color automatically adapts to Light and Dark Mode.

extension Color {
    /// Creates a color that resolves differently in light vs. dark mode.
    init(light: UIColor, dark: UIColor) {
        self.init(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        })
    }

    init(hex: UInt32, alpha: Double = 1) {
        self.init(uiColor: UIColor(hex: hex, alpha: alpha))
    }

    // Brand
    static let ccBrand = Color(light: UIColor(hex: 0x4F46E5), dark: UIColor(hex: 0x818CF8))        // Indigo
    static let ccBrandDeep = Color(light: UIColor(hex: 0x7C3AED), dark: UIColor(hex: 0xA78BFA))    // Violet
    static let ccAccent = Color(light: UIColor(hex: 0xF97362), dark: UIColor(hex: 0xFB8A7B))       // Coral

    // Semantic
    static let ccSuccess = Color(light: UIColor(hex: 0x059669), dark: UIColor(hex: 0x34D399))
    static let ccDanger = Color(light: UIColor(hex: 0xE11D48), dark: UIColor(hex: 0xFB7185))
    static let ccWarning = Color(light: UIColor(hex: 0xD97706), dark: UIColor(hex: 0xFBBF24))

    // Surfaces
    static let ccBackground = Color(light: UIColor(hex: 0xF5F6FB), dark: UIColor(hex: 0x0A0A12))
    static let ccCard = Color(light: .white, dark: UIColor(hex: 0x161622))
    static let ccElevated = Color(light: UIColor(hex: 0xEEF0F8), dark: UIColor(hex: 0x20202E))
    static let ccStroke = Color(light: UIColor(hex: 0x000000, alpha: 0.06), dark: UIColor(hex: 0xFFFFFF, alpha: 0.08))

    // Text
    static let ccTextPrimary = Color(light: UIColor(hex: 0x111827), dark: UIColor(hex: 0xF3F4F6))
    static let ccTextSecondary = Color(light: UIColor(hex: 0x6B7280), dark: UIColor(hex: 0x9CA3AF))
}

extension UIColor {
    convenience init(hex: UInt32, alpha: Double = 1) {
        self.init(
            red: CGFloat((hex >> 16) & 0xFF) / 255,
            green: CGFloat((hex >> 8) & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255,
            alpha: alpha
        )
    }
}

extension LinearGradient {
    /// Used behind white text, so the dark-mode variant stays saturated enough for contrast.
    static let ccBrand = LinearGradient(
        colors: [Color(light: UIColor(hex: 0x4F46E5), dark: UIColor(hex: 0x5B54E8)),
                 Color(light: UIColor(hex: 0x7C3AED), dark: UIColor(hex: 0x8B5CF6))],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    /// A two-color gradient derived from a single tint, used for event covers & placeholders.
    static func tinted(_ color: Color) -> LinearGradient {
        LinearGradient(colors: [color, color.opacity(0.65)], startPoint: .topLeading, endPoint: .bottomTrailing)
    }
}

enum Spacing {
    static let xxs: CGFloat = 4
    static let xs: CGFloat = 8
    static let sm: CGFloat = 12
    static let md: CGFloat = 16
    static let lg: CGFloat = 20
    static let xl: CGFloat = 28
    static let xxl: CGFloat = 40
}

enum Radius {
    static let sm: CGFloat = 10
    static let md: CGFloat = 16
    static let lg: CGFloat = 22
    static let xl: CGFloat = 28
}

// MARK: - Typography

extension Font {
    static let ccLargeTitle = Font.system(.largeTitle, design: .rounded, weight: .bold)
    static let ccTitle = Font.system(.title2, design: .rounded, weight: .bold)
    static let ccHeadline = Font.system(.headline, design: .rounded, weight: .semibold)
    static let ccBody = Font.system(.body)
    static let ccCaption = Font.system(.caption, weight: .medium)
}

// MARK: - Card style

struct CardStyle: ViewModifier {
    var padding: CGFloat = Spacing.md
    var radius: CGFloat = Radius.lg

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(Color.ccCard, in: RoundedRectangle(cornerRadius: radius, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .strokeBorder(Color.ccStroke, lineWidth: 1)
            )
            .shadow(color: .black.opacity(0.05), radius: 12, x: 0, y: 6)
    }
}

extension View {
    func ccCard(padding: CGFloat = Spacing.md, radius: CGFloat = Radius.lg) -> some View {
        modifier(CardStyle(padding: padding, radius: radius))
    }

    /// Standard screen background used by every tab.
    func ccScreenBackground() -> some View {
        background(Color.ccBackground.ignoresSafeArea())
    }
}
