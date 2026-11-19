import SwiftUI

/// App entry point.
///
/// 1. Picks a backend: Supabase if credentials are configured, otherwise Demo Mode.
/// 2. Creates the single `AppSession` and injects it into the SwiftUI environment,
///    so any view can read it with `@Environment(AppSession.self)`.
@main
struct CampusConnectApp: App {
    @State private var session = AppSession(backend: BackendFactory.make())

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(session)
                .tint(.ccBrand)
        }
    }
}
