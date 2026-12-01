import UIKit

/// Covers from tapedeck's /api/cover, cached in memory. Callbacks on the main queue.
final class ImageLoader {
    static let shared = ImageLoader()
    private let cache = NSCache<NSURL, UIImage>()
    private var waiting: [URL: [(UIImage?) -> Void]] = [:]

    /// Ephemeral: cover URLs carry the owner token in ?t=, so they must not land in an on-disk cache.
    private let session = URLSession(configuration: .ephemeral)

    init() { cache.totalCostLimit = 24 << 20 }

    func load(_ url: URL?, _ done: @escaping (UIImage?) -> Void) {
        guard let url = url else { return done(nil) }
        if let img = cache.object(forKey: url as NSURL) { return done(img) }
        if waiting[url] != nil { waiting[url]!.append(done); return }
        waiting[url] = [done]
        session.dataTask(with: url) { [weak self] data, _, _ in
            let img = data.flatMap { UIImage(data: $0) }
            DispatchQueue.main.async {
                guard let self = self else { return }
                if let img = img { self.cache.setObject(img, forKey: url as NSURL, cost: Int(img.size.width * img.size.height * 4)) }
                self.waiting.removeValue(forKey: url)?.forEach { $0(img) }
            }
        }.resume()
    }
}

extension UIImage {
    /// YouTube thumbnails are 16:9; covers are shown square.
    func squareCropped() -> UIImage {
        let side = min(size.width, size.height)
        guard size.width != size.height, let cg = cgImage else { return self }
        let px = CGFloat(cg.width) / size.width
        let rect = CGRect(x: (size.width - side) / 2 * px, y: (size.height - side) / 2 * px, width: side * px, height: side * px)
        guard let cut = cg.cropping(to: rect) else { return self }
        return UIImage(cgImage: cut, scale: scale, orientation: imageOrientation)
    }
}
