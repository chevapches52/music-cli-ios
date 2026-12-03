import UIKit

final class ArtworkCache {
    static let shared = ArtworkCache()

    private let cache = NSCache<NSString, UIImage>()

    private init() {
        cache.countLimit = 160
    }

    func image(named name: String?) -> UIImage? {
        guard let name, !name.isEmpty else { return nil }
        let key = name as NSString
        if let cached = cache.object(forKey: key) {
            return cached
        }
        let url = AppPaths.artwork.appendingPathComponent(name)
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        cache.setObject(image, forKey: key)
        return image
    }

    func clear() {
        cache.removeAllObjects()
    }
}
