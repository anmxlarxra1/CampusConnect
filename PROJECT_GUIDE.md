# CampusConnect — Project Guide

> A university community app for iOS: campus feed, events, Lost & Found and student profiles.
> Built with **SwiftUI + MVVM + Supabase**, with a fully working offline **Demo Mode**.

This guide is written so you can explain every part of the project in a technical interview.

---

## 1. Project overview

| Feature | What the student can do |
|---|---|
| **Authentication** | Register (name, email, password, department, year), sign in, sign out. The session persists, so reopening the app skips the login screen. |
| **Home feed** | Read campus posts, filter by category, write posts with an optional photo, like/unlike, delete own posts, share, pull to refresh. A "Happening soon" carousel shows the next events. |
| **Profiles** | Avatar, name, department, year, bio, stats (posts, likes received, events joined), list of posts. Edit your own profile including the photo. Tap any author to view their profile. |
| **Events** | Browse upcoming events, filter by category, see details (date, time, place, host, capacity), join or cancel. |
| **Lost & Found** | Browse lost and found listings in a grid, filter (All/Lost/Found), search, report an item with a photo, mark it resolved or delete it (owner only). |

**Two backends, one app.** At launch the app checks whether Supabase credentials are configured:

- **Configured** → `SupabaseBackend`: real cloud database, auth and image storage.
- **Not configured** → `DemoBackend`: a local database stored on the device with realistic sample data. The UI shows a yellow **"Demo Mode · data stored on this device"** badge, so it never pretends to be connected to Supabase.

Demo login: **demo@campus.edu / campus123** (or tap *"Use demo student account"* on the login screen). You can also register new accounts in demo mode.

---

## 2. Technology stack

| Layer | Technology | Why |
|---|---|---|
| Language | Swift 5 language mode (Swift 6.x compiler) | Apple's modern, type-safe language |
| UI | SwiftUI (iOS 18+) | Declarative UI, light/dark mode, animations built in |
| Architecture | MVVM | Keeps UI, logic and data access separate and testable |
| State | `@Observable` (Observation framework) | Views re-render automatically when ViewModel data changes |
| Concurrency | `async/await`, `actor`, `async let` | Readable asynchronous code with no callback pyramids |
| Backend | Supabase (PostgreSQL, Auth, Storage) | Open-source Firebase alternative built on real SQL |
| Networking | `URLSession` (no third-party SDK) | Zero dependencies; every request is visible and explainable |
| Security | Row Level Security, Keychain | Server enforces permissions; tokens stored encrypted |
| Tests | Swift Testing (`@Test`, `#expect`) | Apple's modern testing framework |

**Why no Supabase SDK?** The official `supabase-swift` package would work too. We call Supabase's REST APIs
directly with `URLSession` (about 200 lines in `SupabaseClient.swift`), which means:
no package dependency to resolve, and you can explain exactly how data reaches the server.

---

## 3. Architecture (MVVM)

```
┌──────────────┐  reads state / calls methods  ┌────────────────┐   async calls   ┌──────────────────┐      HTTPS       ┌───────────┐
│    View      │ ────────────────────────────▶ │   ViewModel    │ ──────────────▶ │ Service protocol │ ───────────────▶ │ Supabase  │
│  (SwiftUI)   │ ◀──────────────────────────── │ (@Observable)  │ ◀────────────── │ SupabaseBackend  │ ◀─────────────── │ Postgres  │
└──────────────┘   auto re-render on change    └────────────────┘   Models        │   or DemoBackend │   JSON           └───────────┘
                                                                                  └──────────────────┘
```

- **Model**: plain data structs (`Post`, `Profile`, `CampusEvent`, `LostFoundItem`). No logic beyond small computed helpers.
- **View**: describes what the screen looks like for the current state. It contains no business logic and makes no network calls.
- **ViewModel**: holds screen state (`posts`, `state`, `errorMessage`) and actions (`load()`, `toggleLike()`). Marked `@MainActor`, so all UI state changes happen on the main thread.
- **Service**: the protocols in `CampusBackend.swift` (`AuthService`, `PostService`, …). ViewModels only know the *protocol*, never the concrete backend.

### How the View talks to the ViewModel

```swift
@Observable final class FeedViewModel {          // ViewModel
    private(set) var posts: [Post] = []
    func toggleLike(_ post: Post) async { ... }
}

struct FeedView: View {                           // View
    @Bindable var viewModel: FeedViewModel
    var body: some View {
        ForEach(viewModel.posts) { post in        // ① reads state
            PostCard(post: post, onLike: {
                Task { await viewModel.toggleLike(post) }   // ② calls an action
            })
        }
    }
}
```
1. The view **reads** `viewModel.posts`. `@Observable` records that this view depends on `posts`.
2. A tap **calls** `toggleLike`, which changes `posts`.
3. SwiftUI sees the change and **re-renders** only the views that read `posts`.

`@Bindable` lets the view create two-way bindings (`$viewModel.searchText`) for text fields and pickers.

### How the ViewModel talks to services

```swift
@MainActor @Observable final class FeedViewModel {
    private let backend: any CampusBackend        // injected: Supabase OR Demo
    func load() async {
        state = .loading
        do {
            posts = try await backend.fetchFeed()   // suspends here, UI stays responsive
            state = .loaded
        } catch {
            state = .failed(AppError.message(for: error))
        }
    }
}
```
The ViewModel never builds URLs or parses JSON; it asks the service and handles the result.

### Dependency injection

`CampusConnectApp` creates **one** `AppSession(backend: BackendFactory.make())` and puts it in the
SwiftUI environment. `MainTabView` creates the shared ViewModels for the signed-in user and passes
them down. Because everything depends on protocols, the unit tests use `DemoBackend` pointed at a
temporary folder.

### Optimistic updates (likes, event registration)

```swift
let original = posts[index]
posts[index] = original.togglingLike()        // 1. update the UI instantly
do {
    try await backend.setLike(...)            // 2. tell the server
} catch {
    posts[index] = original                   // 3. roll back if it failed
}
```
The heart fills immediately instead of waiting for the network, and if the request fails the UI goes back to the truth.

---

## 4. Folder structure

```
CampusConnect/
├── CampusConnect.xcodeproj          Xcode project (folders are auto-synced: new files are picked up)
├── Config/
│   ├── App.xcconfig                 Build settings; optionally includes Secrets.xcconfig
│   └── Secrets.example.xcconfig     Template for your Supabase URL + anon key
├── supabase/                        Supabase CLI project
│   ├── config.toml                  CLI settings (no secrets)
│   └── migrations/                  init_schema.sql (tables, RLS, views, triggers, storage) + sample_events.sql
├── scripts/
│   ├── configure_supabase.sh        Writes Secrets.xcconfig; refuses secret keys
│   └── verify_supabase.sh           Checks the live project (read-only by default)
├── CampusConnect/
│   ├── App/                         Entry point, root navigation, tabs, routes
│   │   ├── CampusConnectApp.swift   @main – creates AppSession, picks backend
│   │   ├── RootView.swift           Splash → Auth → Main switch, AppLogo
│   │   ├── MainTabView.swift        4 tabs, owns shared ViewModels
│   │   └── Routes.swift             Type-safe navigation destinations
│   ├── Models/                      Profile, Post, CampusEvent, LostFoundItem, AppError
│   ├── Services/
│   │   ├── CampusBackend.swift      Service protocols + config + BackendFactory
│   │   ├── ImageLoader.swift        Image cache for remote + demo images
│   │   ├── Supabase/                SupabaseClient (HTTP, tokens) + SupabaseBackend
│   │   └── Demo/                    DemoBackend (local DB actor) + DemoSeed (sample data)
│   ├── ViewModels/                  AppSession, Auth, Feed, ComposePost, Profile, EditProfile, Events, LostFound
│   ├── Views/                       Auth/, Feed/, Profile/, Events/, LostFound/
│   ├── Components/                  Buttons, chips, avatar, text fields, photo picker, state views
│   ├── Utilities/                   Theme (design system), validators, formatting, keychain, image processing
│   └── Resources/Assets.xcassets    App icon, accent color
└── CampusConnectTests/              Swift Testing unit tests (validators, models, demo backend)
```

---

## 5. Database schema

```
auth.users (managed by Supabase Auth)
     │ 1–1  (trigger creates profile on sign-up)
     ▼
profiles ──┬──< posts ──< post_likes >── profiles
           ├──< event_registrations >── events
           └──< lost_found_items
```
`──<` = one-to-many. `post_likes` and `event_registrations` are **join tables** (many-to-many).

| Table | Key columns | Notes |
|---|---|---|
| `profiles` | `id` (PK, FK → auth.users), full_name, department, academic_year, bio, avatar_url | Same UUID as the auth user |
| `posts` | `id`, `author_id` FK → profiles, content (≤500), image_url, category, created_at | `on delete cascade` |
| `post_likes` | PK (`post_id`, `user_id`) | Composite PK, so a post can't be liked twice |
| `events` | `id`, title, description, location, starts_at, ends_at, category, host_name, capacity | `check (ends_at > starts_at)` |
| `event_registrations` | PK (`event_id`, `user_id`) | Insert policy enforces capacity |
| `lost_found_items` | `id`, `owner_id` FK, kind (lost/found), title, location, category, image_url, status (open/resolved) | |

**Constraints** (`check (...)`) validate data in the database itself, so a buggy or malicious client still can't insert bad data.
**Indexes** exist on every column the app sorts or filters by (`created_at`, `author_id`, `starts_at`…).

**Views.** The app reads from three views instead of raw tables:
- `feed_posts`: posts + author name/department/avatar + `like_count` + `liked_by_me`
- `events_feed`: events + `attendee_count` + `is_registered`
- `lost_found_feed`: items + owner name/avatar

`liked_by_me` uses `auth.uid()`, which is the id of the user making the request, so the **same view gives different answers per user**.
Views are `security_invoker = true`, so RLS still applies.

**Row Level Security (RLS).** With RLS on, a table is closed by default. Each policy opens one kind of access:
```sql
create policy "posts: delete own" on posts
  for delete to authenticated using (author_id = auth.uid());
```
In words: a signed-in user may delete a row only if its `author_id` is their own id. This is enforced **by Postgres**, so it holds even if someone bypasses the app.

---

## 6. API & authentication flow

### How data reaches Supabase
Supabase exposes every table as a REST endpoint (via **PostgREST**). For example, liking a post:
```
POST https://<project>.supabase.co/rest/v1/post_likes
apikey: <anon key>                    ← identifies the project (safe to ship)
Authorization: Bearer <user JWT>      ← identifies the user → auth.uid()
Content-Type: application/json

{"post_id": "…", "user_id": "…"}
```
| App action | Request |
|---|---|
| Load feed | `GET /rest/v1/feed_posts?select=*&order=created_at.desc` |
| Create post | `POST /rest/v1/posts` |
| Unlike | `DELETE /rest/v1/post_likes?post_id=eq.X&user_id=eq.Y` |
| Edit profile | `PATCH /rest/v1/profiles?id=eq.X` |
| Upload photo | `POST /storage/v1/object/post-images/<user-id>/<uuid>.jpg` |

`JSONCoding` converts between Postgres `snake_case` and Swift `camelCase` automatically.

### Authentication step by step
1. **Sign up**: `POST /auth/v1/signup` with email, password and `data: {full_name, department, academic_year}`.
2. Supabase creates a row in `auth.users`, and our **trigger** `handle_new_user` copies the metadata into `profiles`.
3. Supabase returns an **access token** (a JWT, valid about 1 hour) and a **refresh token**.
4. `SupabaseClient` stores both in the **Keychain** (encrypted by iOS).
5. Every request sends `Authorization: Bearer <access token>`. Postgres reads the user id from it (`auth.uid()`).
6. Before each request, `validAccessToken()` checks expiry and refreshes it with `POST /auth/v1/token?grant_type=refresh_token` if needed.
7. **Persistent login**: on launch, `AppSession.restore()` loads the saved session and, if it's valid (or refreshable), skips the login screen.
8. **Sign out**: `POST /auth/v1/logout` and the Keychain entry is deleted.

If "Confirm email" is enabled in Supabase, sign-up returns no token. The app then shows
*"Check your inbox to confirm your email, then sign in."*

### Security rules followed
- Only the **anon** key is in the app (it is designed to be public). The **service_role** key is never used.
- Credentials live in `Config/Secrets.xcconfig`, which is **git-ignored**.
- All permission checks happen server-side in RLS. Storage uploads are limited to `bucket/<your-user-id>/…`.

---

## 7. Important Swift concepts used

| Concept | Where | Simple explanation |
|---|---|---|
| `struct` vs `class` | Models are structs; ViewModels are classes | Structs are copied (safe data); classes are shared (one ViewModel instance per screen) |
| `protocol` | `PostService`, `CampusBackend` | A contract: "anything that can fetch a feed". Lets us swap Supabase ↔ Demo |
| `@Observable` | All ViewModels | Makes properties observable; SwiftUI tracks which views read them |
| `@State` | Views owning a ViewModel, local UI flags | SwiftUI-managed storage that survives view re-renders |
| `@Bindable` / `$value` | Forms | Two-way binding: text field ↔ ViewModel property |
| `@Environment` | `AppSession` | Global dependency available to any view without passing it manually |
| `async/await` | All service calls | `try await backend.fetchFeed()` pauses without blocking the UI |
| `async let` | `ProfileViewModel.load()`, pull-to-refresh | Runs two requests **in parallel** |
| `actor` | `SupabaseClient`, `DemoBackend`, `ImageLoader` | A class whose state can only be touched by one task at a time, which prevents data races |
| `@MainActor` | ViewModels | Guarantees UI state updates happen on the main thread |
| `Codable` | Models | Automatic JSON ↔ struct conversion |
| `enum` with associated values | `LoadState.failed(String)`, `Route.profile(UUID)` | Models "one of several states" safely |
| `LocalizedError` | `AppError` | Turns technical failures into friendly messages |
| `NavigationStack` + `navigationDestination` | `Routes.swift` | Type-safe navigation by pushing values |
| `.task { }` | Every screen | Runs async work when a view appears and cancels it when it disappears |
| `.refreshable` | Feed, Events, Lost & Found | Native pull-to-refresh |

Small example: why an `actor`?
```swift
actor DemoBackend {
    private var db: DemoDatabase
    func setLike(...) { db.likes.append(...) }   // only one caller at a time, so no corruption
}
// Callers must `await` because they may have to wait their turn:
try await backend.setLike(...)
```

---

## 8. Design system

Everything visual comes from `Utilities/Theme.swift`:
- **Colors**: indigo→violet brand gradient, coral accent, semantic success/danger/warning. Each color has a light and a dark variant (`Color(light:dark:)`), so Dark Mode works automatically.
- **Spacing / Radius** scales (`Spacing.md`, `Radius.lg`) keep layouts consistent.
- **Typography**: SF Rounded for headings, system font for body text (Dynamic Type supported).
- **Components**: `PrimaryButton` (gradient, built-in spinner), `FilterChip`, `TagLabel`, `AvatarView` (photo or colored initials), `CCTextField` (icon, focus ring, inline error), `PhotoPickerField`, `EmptyStateView`, `ErrorStateView`, `SkeletonPostCard` (shimmer loading), `ErrorToast`.
- Every list has **loading** (skeletons), **empty** and **error/retry** states.
- Haptics (`.sensoryFeedback`) on likes, tab changes and event registration; spring animations on presses and insertions.

---

## 9. Setup instructions

### Run in Demo Mode (no setup)
1. Open `CampusConnect.xcodeproj` in Xcode.
2. Select an iPhone simulator and press **⌘R**.
3. Tap **"Use demo student account"** → **Sign In**.

### Connect to Supabase
1. Create a free project at [supabase.com](https://supabase.com).
2. Apply the database. Either:
   - **CLI** (recommended): `npx supabase login`, then `npx supabase link --project-ref <ref>`, then `npx supabase db push --dry-run` (preview) and `npx supabase db push`.
   - **Dashboard**: SQL Editor → paste `supabase/migrations/20261120000000_init_schema.sql` → Run, then the same for `…_sample_events.sql`.
3. *(For easy testing)* **Authentication → Sign In / Providers → Email** → turn **off** "Confirm email".
4. **Project Settings → API Keys**: copy the **Project URL** and the **publishable / anon** key (never the secret / service_role key).
5. Run `scripts/configure_supabase.sh https://<ref>.supabase.co <publishable-key>`. It writes the git-ignored `Config/Secrets.xcconfig` and refuses secret keys.
6. Run `scripts/verify_supabase.sh`. This is read-only: it checks every table, view and bucket exists and that anonymous visitors are locked out. `--write-tests` additionally signs up 2 test users and checks the access rules (no impersonation, no editing others' rows, no forged timestamps, storage folder rules).
7. Clean build (**⇧⌘K**) and run. The Demo Mode badge disappears, and Profile → ⚙︎ shows "Connected to Supabase".

### Security hardening in the schema
- `anon` has **no** privileges: the app requires sign-in for everything.
- **Column-level grants**: students can only write the columns the app sends, so they can't backdate/pin posts via `created_at`, change `owner_id`, or insert an already-"resolved" listing.
- Event capacity and "event already ended" are enforced by a **trigger that locks the event row**, which prevents two people taking the last spot at the same time.
- The sign-up trigger **sanitises user metadata**, so bad input can't break registration.
- Policies use `(select auth.uid())` (Supabase performance advisor rule).
- Image URLs must be `https://`. Buckets accept images only, up to 5 MB, and only into `<your-user-id>/…`.

### Run the tests
**⌘U** in Xcode, or:
```bash
xcodebuild test -project CampusConnect.xcodeproj -scheme CampusConnect -destination 'platform=iOS Simulator,name=iPhone 17'
```
(Use any simulator name listed by `xcrun simctl list devices`.)

---

## 10. Known limitations

- **Supabase mode has not been run against a live project** during development, because no credentials were available. The SQL and REST calls follow Supabase's documented APIs. Demo Mode, the UI and all flows were tested in the iOS Simulator, and the demo backend is covered by unit tests.
- Events are created by admins (SQL / dashboard); the app doesn't have an "create event" screen.
- No comments, direct messages or push notifications (out of MVP scope).
- No realtime updates: new posts from others appear on pull-to-refresh.
- Feed is limited to the 100 newest posts (no infinite scroll/pagination yet).
- Old images aren't deleted from Storage when a post/avatar is replaced.
- Demo Mode passwords are hashed with SHA-256 + salt. That's fine for local sample data, but real password security is handled by Supabase Auth (bcrypt).
- iPhone only, portrait orientation.

## 11. Ideas for next steps
Comments on posts · Supabase Realtime for a live feed · pagination · push notifications for events · event creation for club admins · university-email domain verification · sign in with Apple.
