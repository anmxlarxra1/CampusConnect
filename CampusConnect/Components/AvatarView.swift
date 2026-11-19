import SwiftUI

/// A circular profile picture. Falls back to colored initials when the student
/// has no photo; the color is derived from the name, so it is stable per person.
struct AvatarView: View {
    let name: String
    let imageUrl: String?
    var size: CGFloat = 44

    var body: some View {
        ZStack {
            Circle().fill(LinearGradient.tinted(tint))
            Text(initials)
                .font(.system(size: size * 0.38, weight: .bold, design: .rounded))
                .foregroundStyle(.white)
            if let imageUrl {
                RemoteImage(reference: imageUrl) { Color.clear }
                    .clipShape(Circle())
            }
        }
        .frame(width: size, height: size)
        .overlay(Circle().strokeBorder(Color.white.opacity(0.15), lineWidth: 1))
        .accessibilityLabel("\(name)'s profile picture")
    }

    private var initials: String {
        name.split(separator: " ").prefix(2).compactMap { $0.first.map(String.init) }.joined().uppercased()
    }

    private var tint: Color {
        let palette: [UInt32] = [0x6366F1, 0xEC4899, 0x10B981, 0xF59E0B, 0x0EA5E9, 0xA855F7, 0xF97362, 0x14B8A6]
        let hash = name.unicodeScalars.reduce(0) { ($0 &* 31 &+ Int($1.value)) & 0x7FFFFFFF }
        return Color(hex: palette[hash % palette.count])
    }
}

/// Loads an image through `ImageLoader` (works for Supabase URLs and Demo Mode files).
struct RemoteImage<Placeholder: View>: View {
    let reference: String
    var contentMode: ContentMode = .fill
    @ViewBuilder var placeholder: () -> Placeholder

    @State private var image: UIImage?
    @State private var didFail = false

    var body: some View {
        // `Color.clear` takes exactly the space offered; the image is drawn in an
        // overlay and clipped. Without this, a `.fill` image reports its natural
        // (wider) size and pushes the whole screen wider than the device.
        Color.clear
            .overlay {
                if let image {
                    Image(uiImage: image)
                        .resizable()
                        .aspectRatio(contentMode: contentMode)
                        .transition(.opacity)
                } else {
                    placeholder()
                }
            }
            .clipped()
        .task(id: reference) {
            image = await ImageLoader.shared.image(for: reference)
        }
        .animation(.easeOut(duration: 0.25), value: image != nil)
    }
}
