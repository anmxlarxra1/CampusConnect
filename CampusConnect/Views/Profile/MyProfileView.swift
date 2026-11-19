import SwiftUI

/// Profile tab: the signed-in student's profile with edit + settings.
struct MyProfileView: View {
    @Environment(AppSession.self) private var session
    let events: EventsViewModel
    let feed: FeedViewModel

    @State private var isEditing = false
    @State private var confirmSignOut = false
    @State private var confirmReset = false

    var body: some View {
        NavigationStack {
            Group {
                if let profile = session.currentProfile {
                    ProfileScreen(userId: profile.id, events: events) { isEditing = true }
                }
            }
            .navigationTitle("Profile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { settingsMenu }
            }
            .campusRoutes(events: events)
            .sheet(isPresented: $isEditing) {
                if let profile = session.currentProfile {
                    EditProfileView(profile: profile, session: session) {
                        Task { await feed.load() } // refresh author names/avatars in the feed
                    }
                }
            }
            .confirmationDialog("Sign out of CampusConnect?", isPresented: $confirmSignOut, titleVisibility: .visible) {
                Button("Sign Out", role: .destructive) { Task { await session.signOut() } }
            }
            .confirmationDialog("Reset demo data?", isPresented: $confirmReset, titleVisibility: .visible) {
                Button("Reset Demo Data", role: .destructive) { Task { await session.resetDemoData() } }
            } message: {
                Text("All posts, accounts and listings created on this device will be replaced with the original sample data.")
            }
        }
    }

    private var settingsMenu: some View {
        Menu {
            Section(session.isDemo ? "Demo Mode – local data" : "Connected to Supabase") {
                Button("Edit Profile", systemImage: "pencil") { isEditing = true }
                if session.isDemo {
                    Button("Reset Demo Data", systemImage: "arrow.counterclockwise") { confirmReset = true }
                }
            }
            Button("Sign Out", systemImage: "rectangle.portrait.and.arrow.right", role: .destructive) {
                confirmSignOut = true
            }
        } label: {
            Image(systemName: "gearshape.fill")
        }
        .accessibilityLabel("Settings")
    }
}
