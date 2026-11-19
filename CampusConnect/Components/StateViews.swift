import SwiftUI

/// Friendly empty / error / loading states, used consistently on every screen.

struct EmptyStateView: View {
    let icon: String
    let title: String
    let message: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        VStack(spacing: Spacing.md) {
            ZStack {
                Circle().fill(Color.ccBrand.opacity(0.12)).frame(width: 96, height: 96)
                Image(systemName: icon)
                    .font(.system(size: 38, weight: .semibold))
                    .foregroundStyle(LinearGradient.ccBrand)
            }
            VStack(spacing: Spacing.xs) {
                Text(title).font(.ccTitle).foregroundStyle(Color.ccTextPrimary)
                Text(message)
                    .font(.subheadline)
                    .foregroundStyle(Color.ccTextSecondary)
                    .multilineTextAlignment(.center)
            }
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.ccHeadline)
                    .padding(.horizontal, Spacing.lg)
                    .padding(.vertical, Spacing.sm)
                    .background(Color.ccBrand.opacity(0.12), in: Capsule())
                    .foregroundStyle(Color.ccBrand)
                    .buttonStyle(PressableButtonStyle())
            }
        }
        .padding(Spacing.xl)
        .frame(maxWidth: .infinity)
    }
}

struct ErrorStateView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        EmptyStateView(
            icon: "wifi.exclamationmark",
            title: "Something went wrong",
            message: message,
            actionTitle: "Try Again",
            action: retry
        )
    }
}

/// Pulsing placeholder shape for skeleton loading screens.
struct ShimmerModifier: ViewModifier {
    @State private var isAnimating = false

    func body(content: Content) -> some View {
        content
            .opacity(isAnimating ? 0.45 : 1)
            .animation(.easeInOut(duration: 0.9).repeatForever(autoreverses: true), value: isAnimating)
            .onAppear { isAnimating = true }
    }
}

extension View {
    func shimmering() -> some View { modifier(ShimmerModifier()) }
}

struct SkeletonPostCard: View {
    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.sm) {
            HStack(spacing: Spacing.sm) {
                Circle().fill(Color.ccElevated).frame(width: 44, height: 44)
                VStack(alignment: .leading, spacing: 6) {
                    RoundedRectangle(cornerRadius: 4).fill(Color.ccElevated).frame(width: 140, height: 12)
                    RoundedRectangle(cornerRadius: 4).fill(Color.ccElevated).frame(width: 90, height: 10)
                }
            }
            RoundedRectangle(cornerRadius: 4).fill(Color.ccElevated).frame(height: 12)
            RoundedRectangle(cornerRadius: 4).fill(Color.ccElevated).frame(height: 12)
            RoundedRectangle(cornerRadius: 4).fill(Color.ccElevated).frame(width: 200, height: 12)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .ccCard()
        .shimmering()
        .accessibilityLabel("Loading")
    }
}

/// Small banner that makes it obvious the app is NOT talking to Supabase.
struct DemoModeBadge: View {
    var body: some View {
        HStack(spacing: 6) {
            Image(systemName: "externaldrive.fill.badge.checkmark")
            Text("Demo Mode · data stored on this device")
        }
        .font(.caption.weight(.semibold))
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .foregroundStyle(Color.ccWarning)
        .background(Color.ccWarning.opacity(0.14), in: Capsule())
    }
}

/// Section title with an optional trailing action ("See all").
struct SectionHeader: View {
    let title: String
    var actionTitle: String?
    var action: (() -> Void)?

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title).font(.ccTitle).foregroundStyle(Color.ccTextPrimary)
            Spacer()
            if let actionTitle, let action {
                Button(actionTitle, action: action)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(Color.ccBrand)
            }
        }
    }
}

/// Error toast attached to the bottom of a screen.
struct ErrorToast: ViewModifier {
    @Binding var message: String?

    func body(content: Content) -> some View {
        content.overlay(alignment: .bottom) {
            if let message {
                HStack(spacing: Spacing.xs) {
                    Image(systemName: "exclamationmark.triangle.fill")
                    Text(message).font(.subheadline.weight(.medium)).lineLimit(2)
                }
                .foregroundStyle(.white)
                .padding(.horizontal, Spacing.md)
                .padding(.vertical, Spacing.sm)
                .background(Color.ccDanger, in: Capsule())
                .shadow(color: .black.opacity(0.2), radius: 10, y: 4)
                .padding(.bottom, Spacing.md)
                .padding(.horizontal, Spacing.md)
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .task(id: message) {
                    try? await Task.sleep(for: .seconds(3))
                    withAnimation { self.message = nil }
                }
                .onTapGesture { withAnimation { self.message = nil } }
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.8), value: message)
    }
}

extension View {
    func errorToast(_ message: Binding<String?>) -> some View { modifier(ErrorToast(message: message)) }
}
