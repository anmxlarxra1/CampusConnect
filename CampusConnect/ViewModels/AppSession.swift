import Foundation
import Observation

/// App-wide authentication state. There is exactly one instance, created in
/// `CampusConnectApp` and shared with every screen through `.environment(...)`.
///
/// `@Observable` makes SwiftUI re-render any view that reads a property of this
/// object when that property changes (e.g. `state` going from .signedOut to .signedIn).
@MainActor
@Observable
final class AppSession {
    enum State: Equatable {
        case launching
        case signedOut
        case signedIn(Profile)
    }

    private(set) var state: State = .launching
    let backend: any CampusBackend

    init(backend: any CampusBackend) {
        self.backend = backend
    }

    var currentProfile: Profile? {
        if case .signedIn(let profile) = state { return profile }
        return nil
    }

    var isDemo: Bool { backend.isDemo }

    /// Called once at launch: if a session was saved, go straight to the app.
    func restore() async {
        guard let user = await backend.restoreSession() else {
            state = .signedOut
            return
        }
        do {
            state = .signedIn(try await backend.fetchProfile(id: user.id))
        } catch {
            await backend.signOut()
            state = .signedOut
        }
    }

    func signIn(email: String, password: String) async throws {
        let user = try await backend.signIn(email: email.trimmed, password: password)
        state = .signedIn(try await backend.fetchProfile(id: user.id))
    }

    func signUp(_ request: SignUpRequest) async throws {
        let user = try await backend.signUp(request)
        state = .signedIn(try await backend.fetchProfile(id: user.id))
    }

    func signOut() async {
        await backend.signOut()
        state = .signedOut
    }

    /// Called after the user edits their profile so every screen sees the change.
    func updateCurrentProfile(_ profile: Profile) {
        state = .signedIn(profile)
    }

    func resetDemoData() async {
        guard let demo = backend as? DemoBackend else { return }
        await demo.resetDemoData()
        state = .signedOut
    }
}
