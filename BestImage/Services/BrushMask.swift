import Foundation

/// The cutout brush's per-pixel overrides: 0 = automatic, 1 = restored with the brush, 2 = erased.
///
/// This is a reference type on purpose. Held in SwiftUI `@State` as a plain array, every brushed pixel went through the
/// State setter, and SwiftUI compared the whole 50–150 MB array each time. Here SwiftUI only ever sees the reference.
/// The bytes are allocated on the first stroke, and `snapshot` hands the background cutout task a copy-on-write copy,
/// so painting during a preview build can't race it (the first paint after a snapshot copies once).
final class BrushMask {
    private(set) var width = 0
    private(set) var height = 0
    private var bytes: [UInt8] = []
    /// Set once any pixel has been painted since the last `clear`.
    private(set) var hasStrokes = false

    /// Totals for the stroke in progress, read and reset by `endStroke`.
    private var strokePixels = 0
    private var strokeEvents = 0
    private var strokeNanos: UInt64 = 0

    /// The overrides as a value, empty when nothing has been painted.
    var snapshot: [UInt8] { hasStrokes ? bytes : [] }

    /// Starts a fresh mask for an image of this size, dropping any painted pixels.
    func reset(width: Int, height: Int) {
        guard width != self.width || height != self.height || hasStrokes else { return }
        self.width = width
        self.height = height
        bytes = []
        hasStrokes = false
    }

    /// Ends the stroke: its totals (drag events, pixels written, milliseconds spent painting), then back to zero.
    func endStroke() -> (events: Int, pixels: Int, milliseconds: Double) {
        let totals = (strokeEvents, strokePixels, Double(strokeNanos) / 1_000_000)
        strokeEvents = 0
        strokePixels = 0
        strokeNanos = 0
        return totals
    }

    /// Forgets every stroke and frees the bytes.
    func clear() {
        bytes = []
        hasStrokes = false
    }

    /// Paints a filled circle of `radius` pixels centred on `(x, y)` with `value`. Returns the pixels written.
    @discardableResult
    func paint(x: CGFloat, y: CGFloat, radius: CGFloat, value: UInt8) -> Int {
        guard width > 0, height > 0 else { return 0 }
        let began = DispatchTime.now().uptimeNanoseconds
        defer {
            strokeEvents += 1
            strokeNanos += DispatchTime.now().uptimeNanoseconds - began
        }
        let minX = max(0, Int(floor(x - radius)))
        let maxX = min(width - 1, Int(ceil(x + radius)))
        let minY = max(0, Int(floor(y - radius)))
        let maxY = min(height - 1, Int(ceil(y + radius)))
        guard minX <= maxX, minY <= maxY else { return 0 }

        if bytes.count != width * height {
            bytes = [UInt8](repeating: 0, count: width * height)
        }
        hasStrokes = true
        let rowWidth = width
        let radiusSquared = radius * radius
        var touched = 0
        bytes.withUnsafeMutableBufferPointer { buffer in
            for row in minY...maxY {
                let dy = CGFloat(row) + 0.5 - y
                let remaining = radiusSquared - dy * dy
                guard remaining >= 0 else { continue }
                // Only the columns of this row inside the circle.
                let half = remaining.squareRoot()
                let first = max(minX, Int(ceil(x - half - 0.5)))
                let last = min(maxX, Int(floor(x + half - 0.5)))
                guard first <= last else { continue }
                let base = row * rowWidth
                for column in first...last { buffer[base + column] = value }
                touched += last - first + 1
            }
        }
        strokePixels += touched
        return touched
    }
}
