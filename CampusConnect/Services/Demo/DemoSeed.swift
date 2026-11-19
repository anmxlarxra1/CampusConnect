import Foundation

/// The demo "database": one array per table, mirroring Supabase/schema.sql.
struct DemoDatabase: Codable {
    struct Account: Codable { let userId: UUID; let email: String; let salt: String; let passwordHash: String }
    struct PostRow: Codable { let id: UUID; let authorId: UUID; var content: String; var imageUrl: String?; var category: PostCategory; let createdAt: Date }
    struct Like: Codable { let postId: UUID; let userId: UUID }
    struct EventRow: Codable {
        let id: UUID; var title: String; var description: String; var location: String
        var startsAt: Date; var endsAt: Date; var category: EventCategory; var hostName: String
        var capacity: Int?
        /// Pretend attendees from "other students" so seeded events don't look empty.
        var baseAttendees: Int
    }
    struct Registration: Codable { let eventId: UUID; let userId: UUID }
    struct ItemRow: Codable {
        let id: UUID; let ownerId: UUID; var kind: ItemKind; var title: String; var description: String
        var location: String; var category: ItemCategory; var imageUrl: String?; var status: ItemStatus; let createdAt: Date
    }

    var accounts: [Account] = []
    var profiles: [Profile] = []
    var posts: [PostRow] = []
    var likes: [Like] = []
    var events: [EventRow] = []
    var registrations: [Registration] = []
    var items: [ItemRow] = []
}

/// Realistic sample content. Dates are relative to "now" so the demo always looks fresh.
enum DemoSeed {
    static let demoEmail = "demo@campus.edu"
    static let demoPassword = "campus123"

    static func makeDatabase(now: Date = .now) -> DemoDatabase {
        var db = DemoDatabase()

        func ago(_ minutes: Double) -> Date { now.addingTimeInterval(-minutes * 60) }
        func dayAt(_ days: Int, _ hour: Int, _ minute: Int = 0) -> Date {
            let start = Calendar.current.startOfDay(for: now)
            let day = Calendar.current.date(byAdding: .day, value: days, to: start)!
            return Calendar.current.date(bySettingHour: hour, minute: minute, second: 0, of: day)!
        }

        // Students
        let you = UUID(), aisha = UUID(), marcus = UUID(), priya = UUID(), leo = UUID(), sofia = UUID()
        db.profiles = [
            Profile(id: you, fullName: "Alex Morgan", department: "AI & Machine Learning", academicYear: 2,
                    bio: "Building things with Swift & PyTorch. Coffee-powered. ☕️", avatarUrl: nil, createdAt: ago(60 * 24 * 40)),
            Profile(id: aisha, fullName: "Aisha Rahman", department: "Computer Science", academicYear: 3,
                    bio: "President of the Coding Club. Ask me about hackathons!", avatarUrl: nil, createdAt: ago(60 * 24 * 120)),
            Profile(id: marcus, fullName: "Marcus Chen", department: "Mechanical Engineering", academicYear: 4,
                    bio: "Formula Student team lead 🏎️", avatarUrl: nil, createdAt: ago(60 * 24 * 300)),
            Profile(id: priya, fullName: "Priya Patel", department: "Business", academicYear: 2,
                    bio: "Entrepreneurship society • Marketing nerd", avatarUrl: nil, createdAt: ago(60 * 24 * 90)),
            Profile(id: leo, fullName: "Leo Okafor", department: "Physics", academicYear: 1,
                    bio: "First year, figuring it all out. Astronomy club 🔭", avatarUrl: nil, createdAt: ago(60 * 24 * 20)),
            Profile(id: sofia, fullName: "Sofia García", department: "Design", academicYear: 3,
                    bio: "UI/UX + illustration. Portfolio reviews every Friday.", avatarUrl: nil, createdAt: ago(60 * 24 * 200))
        ]
        let salt = "demo-salt"
        db.accounts = [.init(userId: you, email: demoEmail, salt: salt, passwordHash: DemoBackend.hash(demoPassword, salt: salt))]

        // Posts
        let posts: [(UUID, String, PostCategory, Double)] = [
            (aisha, "🚀 HackCampus registrations are OPEN! 36 hours, free food, and mentors from local startups. Teams of 2–4, all skill levels welcome. Who's in?", .clubs, 25),
            (leo, "Does anyone have notes from today's Quantum Mechanics I lecture? I missed the second half because of a lab clash 😅", .academics, 70),
            (marcus, "Huge thanks to everyone who came to the Formula Student car reveal yesterday. 14 months of work — she's finally on wheels! 🏁", .clubs, 180),
            (priya, "Looking for a flatmate for next semester — 2-bed near the north gate, 10 min walk to the library. DM me!", .housing, 320),
            (sofia, "Library 3rd floor has the best sunset view on campus and I will not be taking questions 🌅", .general, 600),
            (you, "Just shipped my first SwiftUI app for the iOS team evaluation. MVVM + Supabase + async/await 🙌 Feedback welcome!", .academics, 900),
            (aisha, "Reminder: Intro to Git workshop moved to Lab B204 this Thursday. Bring your laptops!", .academics, 1500),
            (marcus, "5-a-side football this Saturday at the sports centre, 10am. We need two more players ⚽️", .sports, 2400)
        ]
        db.posts = posts.map { DemoDatabase.PostRow(id: UUID(), authorId: $0.0, content: $0.1, imageUrl: nil, category: $0.2, createdAt: ago($0.3)) }
        let likers = [aisha, marcus, priya, leo, sofia, you]
        for (index, post) in db.posts.enumerated() {
            for liker in likers.prefix((index * 3 + 2) % likers.count) where liker != post.authorId && liker != you {
                db.likes.append(.init(postId: post.id, userId: liker))
            }
        }

        // Events
        db.events = [
            .init(id: UUID(), title: "HackCampus 2026", description: "Our flagship 36-hour hackathon. Build anything — apps, AI models, hardware. Prizes for best overall, best design and best social impact. Meals and snacks provided throughout.\n\nBeginners are very welcome; mentors will be on hand all weekend.", location: "Innovation Hub, Main Hall", startsAt: dayAt(3, 9), endsAt: dayAt(4, 21), category: .tech, hostName: "Coding Club", capacity: 150, baseAttendees: 112),
            .init(id: UUID(), title: "Career Fair: Tech & Engineering", description: "Meet recruiters from 40+ companies offering internships and graduate roles. Bring printed CVs and dress smart-casual. Free CV review booth on site.", location: "Sports Centre Arena", startsAt: dayAt(1, 10), endsAt: dayAt(1, 16), category: .career, hostName: "Careers Service", capacity: nil, baseAttendees: 286),
            .init(id: UUID(), title: "Intro to Git & GitHub", description: "A hands-on workshop covering commits, branches, pull requests and resolving merge conflicts. Perfect before your first group project.", location: "Computer Lab B204", startsAt: dayAt(2, 17), endsAt: dayAt(2, 19), category: .academic, hostName: "Coding Club", capacity: 40, baseAttendees: 31),
            .init(id: UUID(), title: "Open Mic Night", description: "Music, poetry, comedy — the stage is yours. Sign up at the door for a 5-minute slot or just come for the vibes and free hot chocolate.", location: "Student Union Café", startsAt: dayAt(0, 19, 30), endsAt: dayAt(0, 22), category: .social, hostName: "Student Union", capacity: 120, baseAttendees: 64),
            .init(id: UUID(), title: "Inter-Department Football Cup", description: "Cheer on your department in the semi-finals! Engineering vs Business kicks off first, followed by CS vs Medicine.", location: "North Playing Fields", startsAt: dayAt(5, 14), endsAt: dayAt(5, 18), category: .sports, hostName: "Athletics Union", capacity: nil, baseAttendees: 140),
            .init(id: UUID(), title: "Life Drawing Session", description: "Relaxed, guided life drawing for all abilities. All materials provided.", location: "Art Studio 2", startsAt: dayAt(6, 18), endsAt: dayAt(6, 20), category: .arts, hostName: "Art Society", capacity: 20, baseAttendees: 20),
            .init(id: UUID(), title: "AI Ethics Panel", description: "Faculty and industry speakers discuss bias, transparency and regulation in modern AI systems, followed by audience Q&A.", location: "Lecture Theatre 1", startsAt: dayAt(8, 16), endsAt: dayAt(8, 18), category: .academic, hostName: "AI Society", capacity: 200, baseAttendees: 87)
        ]

        // Lost & Found
        db.items = [
            .init(id: UUID(), ownerId: leo, kind: .lost, title: "Black AirPods Pro case", description: "Lost somewhere between the physics building and the library. Has a small sticker of a planet on the back.", location: "Physics Building", category: .electronics, imageUrl: nil, status: .open, createdAt: ago(90)),
            .init(id: UUID(), ownerId: sofia, kind: .found, title: "Student ID card — J. Williams", description: "Found on a table in the café. Handed in to the Student Union reception.", location: "Student Union Café", category: .idCard, imageUrl: nil, status: .open, createdAt: ago(240)),
            .init(id: UUID(), ownerId: priya, kind: .lost, title: "Blue Hydro Flask", description: "Navy blue, dented at the bottom, lots of stickers. Sentimental value!", location: "Sports Centre", category: .bottle, imageUrl: nil, status: .open, createdAt: ago(60 * 26)),
            .init(id: UUID(), ownerId: marcus, kind: .found, title: "Set of keys with red lanyard", description: "Three keys and a bike lock key. Found near bike racks by Engineering.", location: "Engineering Bike Racks", category: .keys, imageUrl: nil, status: .open, createdAt: ago(60 * 30)),
            .init(id: UUID(), ownerId: aisha, kind: .found, title: "Calculus textbook", description: "Stewart, 8th edition, name written inside the cover. Left in Lecture Theatre 2.", location: "Lecture Theatre 2", category: .books, imageUrl: nil, status: .resolved, createdAt: ago(60 * 72)),
            .init(id: UUID(), ownerId: you, kind: .lost, title: "Grey hoodie", description: "Grey university hoodie, size M, left in the library study room.", location: "Library, Room 3.12", category: .clothing, imageUrl: nil, status: .open, createdAt: ago(60 * 50))
        ]
        return db
    }
}
