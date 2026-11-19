# CampusConnect

A university community app for iOS where students can share campus updates, discover events, and report lost or found items, all in one place.

Built with **SwiftUI**, **MVVM** and **Supabase** (PostgreSQL, Auth, Storage), with a fully offline **Demo Mode** for running the app without any backend.

<p align="center">
  <img src="docs/screenshots/home.png" width="260" alt="Home feed">
  <img src="docs/screenshots/events.png" width="260" alt="Events">
  <img src="docs/screenshots/profile.png" width="260" alt="Student profile">
</p>

---

## The problem

Campus information is scattered across group chats, notice boards and social media. Event announcements get buried, lost items are rarely reunited with their owners, and new students struggle to find out what's happening. CampusConnect gives a university one dedicated, student-only space for all three.

## Features

| Area | What students can do |
|---|---|
| **Authentication** | Register (name, email, password, department, year), sign in, sign out. The session persists across app launches. |
| **Home feed** | Read campus posts, filter by category, write posts with an optional photo, like/unlike, delete their own posts, share, pull to refresh. A "Happening soon" carousel highlights upcoming events. |
| **Profiles** | Avatar, name, department, year, bio and stats (posts, likes received, events joined). Edit your own profile and photo, and view other students' profiles. |
| **Events** | Browse upcoming events, filter by category, view details (date, time, location, host, capacity), and join or cancel. |
| **Lost & Found** | Grid of lost/found listings with filter and search. Report an item with a photo, and mark it resolved or delete it (owner only). |
| **Design** | Custom design system, light and dark mode, loading skeletons, empty and error states, haptics and animations. |

## Technology stack

| Layer | Technology |
|---|---|
| Language / UI | Swift, SwiftUI (iOS 18+) |
| Architecture | MVVM with `@Observable` view models and protocol-based services |
| Concurrency | `async/await`, `actor`, `async let` |
| Backend | Supabase: PostgreSQL, Auth (GoTrue), Storage, PostgREST |
| Networking | `URLSession`. No third-party dependencies. |
| Security | Row Level Security, column-level grants, Keychain session storage |
| Tests | Swift Testing |
| Tooling | Xcode, Supabase CLI (migrations) |

## Architecture

```
SwiftUI View  ──reads state / calls actions──▶  ViewModel (@Observable, @MainActor)
                                                    │  async calls
                                                    ▼
                                    Service protocols (CampusBackend)
                                       │                         │
                              SupabaseBackend               DemoBackend
                          (HTTPS → Supabase APIs)   (on-device JSON store, actor)
```

- **Views** only describe UI and forward user actions.
- **ViewModels** hold screen state, validation and optimistic updates (likes and registrations update instantly and roll back if the request fails).
- **Services** are protocols, so the app runs against Supabase *or* the offline demo backend without changing any screen.
- At launch, `BackendFactory` picks Supabase when credentials are configured, otherwise Demo Mode. The UI shows a "Demo Mode" badge, so it never pretends to be online.

```
CampusConnect/
├── App/            Entry point, root view, tabs, navigation routes
├── Models/         Profile, Post, CampusEvent, LostFoundItem, AppError
├── ViewModels/     AppSession, Auth, Feed, ComposePost, Profile, EditProfile, Events, LostFound
├── Views/          Auth, Feed, Profile, Events, LostFound screens
├── Components/     Buttons, chips, avatar, form fields, photo picker, state views
├── Services/       Protocols, Supabase client/backend, Demo backend, image loader
├── Utilities/      Design system (Theme), validators, formatting, Keychain, image processing
└── Resources/      Assets (app icon, accent color)
CampusConnectTests/ Unit tests (validators, models, demo backend, key safety checks)
supabase/           Supabase CLI project: config.toml + SQL migrations
scripts/            configure_supabase.sh, verify_supabase.sh
Config/             App.xcconfig + Secrets.example.xcconfig (template)
```

A detailed walkthrough of every layer, the Swift concepts used and the authentication flow is in **[PROJECT_GUIDE.md](PROJECT_GUIDE.md)**.

## Supabase integration

The app talks to Supabase's REST APIs directly with `URLSession`:

| Action | Request |
|---|---|
| Sign up / sign in | `POST /auth/v1/signup`, `POST /auth/v1/token` |
| Load feed | `GET /rest/v1/feed_posts` (a view joining posts, authors and like counts) |
| Like / unlike | `POST` / `DELETE /rest/v1/post_likes` |
| Upload photo | `POST /storage/v1/object/<bucket>/<user-id>/<uuid>.jpg` |

- Only the **public (anon / publishable) key** is used in the app. The app refuses to start with a secret / `service_role` key.
- Access tokens are stored in the **Keychain** and refreshed automatically.
- All permissions are enforced **server-side**:
  - anonymous visitors have no access
  - students can read campus data but only write their own rows
  - column-level grants block tampering with fields like `created_at` or `owner_id`
  - storage uploads are restricted to each user's own folder

## Database migrations

All schema changes live in [`supabase/migrations`](supabase/migrations) and are applied with the Supabase CLI:

| Migration | Purpose |
|---|---|
| `20261120000000_init_schema.sql` | Tables, constraints, indexes, sign-up and event-capacity triggers, views, privileges, RLS policies, storage buckets and policies |
| `20261120000100_sample_events.sql` | Sample campus events (only inserted if the table is empty) |
| `20261120000200_revoke_trigger_fn_execute.sql` | Removes the trigger functions from the public API surface (security advisor fix) |
| `20261120000300_sample_events_local_time.sql` | Shifts the sample events to sensible local times (Asia/Kolkata) |

**Tables:** `profiles`, `posts`, `post_likes`, `events`, `event_registrations`, `lost_found_items`. **Views:** `feed_posts`, `events_feed`, `lost_found_feed`.

## Getting started

### Requirements
- Xcode (developed and tested with Xcode 27.2 and the iOS 27.2 Simulator; older versions are untested)
- iOS 18.0+ deployment target

### Option A: run in Demo Mode (no setup)
1. Open `CampusConnect.xcodeproj` in Xcode.
2. Choose an iPhone simulator and press **⌘R**.
3. On the login screen, tap **"Use demo student account"**, then **Sign In**.

Demo Mode stores everything on the device and includes sample students, posts, events and listings. Profile → ⚙︎ → *Reset Demo Data* restores the sample content.

### Option B: connect your own Supabase project
1. Create a project at [supabase.com](https://supabase.com).
2. Apply the database migrations with the Supabase CLI:
   ```bash
   npx supabase login
   npx supabase link --project-ref <your-project-ref>
   npx supabase db push --remote --dry-run   # preview
   npx supabase db push --remote
   ```
   Alternatively, paste each file in `supabase/migrations/` into the Dashboard SQL Editor, in order.
3. *(For demos)* Dashboard → Authentication → Sign In / Providers → Email → turn off **Confirm email**.
4. Configure the app with your project URL and **publishable/anon** key:
   ```bash
   scripts/configure_supabase.sh https://<your-project-ref>.supabase.co <your-publishable-key>
   ```
   This writes `Config/Secrets.xcconfig` (git-ignored) in this format:
   ```
   SUPABASE_URL = https:/$()/<your-project-ref>.supabase.co
   SUPABASE_ANON_KEY = <your-publishable-key>
   ```
   The `$()` is required because `//` starts a comment in xcconfig files. You can also copy `Config/Secrets.example.xcconfig` and edit it by hand.
5. Verify the backend. These checks are read-only; add `--write-tests` to also check the access rules using 2 test accounts:
   ```bash
   scripts/verify_supabase.sh
   ```
6. Clean build (**⇧⌘K**) and run (**⌘R**). The Demo Mode badge disappears.

> ⚠️ Never put the `service_role` / secret key in the app or in this repository.

### Run the tests
Press **⌘U** in Xcode, or:
```bash
xcodebuild test -project CampusConnect.xcodeproj -scheme CampusConnect \
  -destination 'platform=iOS Simulator,name=<simulator name>'
```

## Known limitations
- No comments, direct messages, push notifications or realtime updates (new posts appear on pull to refresh).
- Events are created by admins (via SQL / dashboard); the app has no event-creation screen.
- The feed shows the 100 most recent posts (no pagination).
- Replaced images are not deleted from Storage.
- Sign-up is open to any email address (no university-domain restriction).
- iPhone only, portrait orientation.

## Documentation
- [PROJECT_GUIDE.md](PROJECT_GUIDE.md): architecture, database schema, auth flow, Swift concepts and setup in depth.
