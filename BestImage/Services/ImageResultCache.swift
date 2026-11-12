import CoreGraphics

/// Remembers results worked out from one image (an edge's colour, a zoomed patch), so a redraw doesn't crop and draw
/// them again. Hand it a different image and it forgets everything. Not thread-safe: use it from the main thread.
final class ImageResultCache<Key: Hashable, Value> {
    private var image: CGImage?
    private var entries: [Key: Value] = [:]
    private let limit: Int

    init(limit: Int) {
        self.limit = limit
    }

    func value(for image: CGImage, key: Key, compute: () -> Value) -> Value {
        if self.image !== image {
            self.image = image
            entries.removeAll()
        }
        if let cached = entries[key] { return cached }
        let value = compute()
        if entries.count >= limit { entries.removeAll() }
        entries[key] = value
        return value
    }

    /// Entries held now (for tests).
    var count: Int { entries.count }
}
