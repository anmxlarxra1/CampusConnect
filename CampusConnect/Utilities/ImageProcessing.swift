import UIKit

enum ImageProcessing {
    /// Downscales a picked photo and re-encodes it as JPEG so uploads stay small
    /// (a 12MP iPhone photo is ~4–8 MB; this typically produces 150–400 KB).
    static func preparedJPEG(from data: Data, maxDimension: CGFloat = 1280, quality: CGFloat = 0.75) -> Data? {
        guard let image = UIImage(data: data) else { return nil }
        let largest = max(image.size.width, image.size.height)
        let scale = min(1, maxDimension / largest)
        let target = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        let resized = UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
        return resized.jpegData(compressionQuality: quality)
    }
}
