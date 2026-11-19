import SwiftUI

/// Decides which top-level screen to show based on the authentication state.
/// When `session.state` changes, SwiftUI automatically swaps the screen.
struct RootView: View {
    @Environment(AppSession.self) private var session

    var body: some View {
        ZStack {
            switch session.state {
            case .launching:
                SplashView()
                    .transition(.opacity)
            case .signedOut:
                AuthView(session: session)
                    .transition(.opacity.combined(with: .scale(scale: 1.02)))
            case .signedIn(let profile):
                MainTabView(session: session)
                    .id(profile.id) // fresh view models for each signed-in user
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.35), value: stateKey)
        .task { await session.restore() }
    }

    /// Animate only when switching screens, not on every profile edit.
    private var stateKey: String {
        switch session.state {
        case .launching: "launching"
        case .signedOut: "signedOut"
        case .signedIn(let profile): profile.id.uuidString
        }
    }
}

struct SplashView: View {
    var body: some View {
        ZStack {
            LinearGradient.ccBrand.ignoresSafeArea()
            VStack(spacing: Spacing.md) {
                AppLogo(size: 88)
                Text("CampusConnect")
                    .font(.ccLargeTitle)
                    .foregroundStyle(.white)
                ProgressView().tint(.white).padding(.top, Spacing.md)
            }
        }
    }
}

/// The app mark: graduation cap inside a glassy rounded square.
struct AppLogo: View {
    var size: CGFloat = 72

    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                .fill(.white.opacity(0.18))
                .overlay(
                    RoundedRectangle(cornerRadius: size * 0.28, style: .continuous)
                        .strokeBorder(.white.opacity(0.35), lineWidth: 1)
                )
            Image(systemName: "graduationcap.fill")
                .font(.system(size: size * 0.46, weight: .bold))
                .foregroundStyle(.white)
        }
        .frame(width: size, height: size)
        .shadow(color: .black.opacity(0.15), radius: 16, y: 8)
    }
}
