import UIKit

/// Loads and caches images for both backends:
///   • `https://...`      → downloaded from Supabase Storage
///   • `demo-image://...` → read from the app's sandbox (Demo Mode)
actor ImageLoader {
    static let shared = ImageLoader()

    private let cache = NSCache<NSString, UIImage>()

    func image(for reference: String) async -> UIImage? {
        let key = reference as NSString
        if let cached = cache.object(forKey: key) { return cached }

        let data: Data?
        if let localURL = DemoBackend.shared.localImageURL(for: reference) {
            data = try? Data(contentsOf: localURL)
        } else if let url = URL(string: reference) {
            data = try? await URLSession.shared.data(from: url).0
        } else {
            data = nil
        }

        guard let data, let image = UIImage(data: data) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }

    /// Lets a freshly uploaded image show instantly without re-downloading it.
    func store(_ image: UIImage, for reference: String) {
        cache.setObject(image, forKey: reference as NSString)
    }
}
