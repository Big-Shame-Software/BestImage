import CoreGraphics

/// Per-side pixel insets for the edge controls. Positive values move that edge inward.
/// Ported from BorderTrim.
struct ManualInsets: Equatable {
    var top = 0
    var left = 0
    var bottom = 0
    var right = 0

    static let zero = ManualInsets()

    /// The smallest crop, in pixels on each axis, that any edge control can make (or the whole image, if it's smaller).
    /// Dragging a corner keeps the same minimum.
    static let minimumSize = 8

    enum Side: CaseIterable {
        case top, bottom, left, right
    }

    init(top: Int = 0, left: Int = 0, bottom: Int = 0, right: Int = 0) {
        self.top = top
        self.left = left
        self.bottom = bottom
        self.right = right
    }

    /// Insets that describe an existing crop rect inside an image of `imageSize`.
    init(rect: CGRect, imageSize: CGSize) {
        self.init(
            top: Int(rect.minY),
            left: Int(rect.minX),
            bottom: Int(imageSize.height - rect.maxY),
            right: Int(imageSize.width - rect.maxX)
        )
    }

    subscript(side: Side) -> Int {
        get {
            switch side {
            case .top: top
            case .bottom: bottom
            case .left: left
            case .right: right
            }
        }
        set {
            switch side {
            case .top: top = newValue
            case .bottom: bottom = newValue
            case .left: left = newValue
            case .right: right = newValue
            }
        }
    }

    /// Moves one edge to `value`, clamped so it stays inside the image and can't come closer than
    /// `minimumSize` to its opposite edge. The other three edges don't move.
    mutating func set(_ side: Side, to value: Int, in imageSize: CGSize) {
        let width = Int(imageSize.width)
        let height = Int(imageSize.height)
        let limit = switch side {
        case .top: height - max(0, bottom) - Self.minimum(height)
        case .bottom: height - max(0, top) - Self.minimum(height)
        case .left: width - max(0, right) - Self.minimum(width)
        case .right: width - max(0, left) - Self.minimum(width)
        }
        self[side] = min(max(0, value), max(0, limit))
    }

    /// The crop rect in top-left-origin pixel coordinates, inside the image and at least `minimumSize` on each axis.
    func cropRect(in imageSize: CGSize) -> CGRect {
        let minWidth = CGFloat(Self.minimum(Int(imageSize.width)))
        let minHeight = CGFloat(Self.minimum(Int(imageSize.height)))
        let x = min(CGFloat(max(0, left)), imageSize.width - minWidth)
        let y = min(CGFloat(max(0, top)), imageSize.height - minHeight)
        let maxX = max(imageSize.width - CGFloat(max(0, right)), x + minWidth)
        let maxY = max(imageSize.height - CGFloat(max(0, bottom)), y + minHeight)
        return CGRect(x: x, y: y, width: maxX - x, height: maxY - y)
    }

    private static func minimum(_ dimension: Int) -> Int {
        min(minimumSize, max(1, dimension))
    }
}

/// An image pixel, counted from the top-left: column `x`, row `y`.
struct ImagePixel: Equatable {
    var x: Int
    var y: Int
}

/// Clicks in an edge preview. The preview's crosshair, at its centre, is the crop line at `edge`, and each point
/// on screen is `1 / zoom` of an image pixel from it.
enum LoupeClick {
    /// The image pixel under `point`, for a preview of `paneSize` zoomed by `zoom` whose centre shows `edge`.
    static func pixel(at point: CGPoint, paneSize: CGSize, zoom: CGFloat, edge: CGPoint) -> ImagePixel {
        ImagePixel(
            x: wholePixel(edge.x + (point.x - paneSize.width / 2) / zoom),
            y: wholePixel(edge.y + (point.y - paneSize.height / 2) / zoom)
        )
    }

    /// The inset `side` gets when the clicked pixel is the outermost one kept. Top and left take the pixel's row
    /// or column; bottom and right count back from the far edge, so the clicked pixel stays in the crop.
    static func inset(for side: ManualInsets.Side, pixel: ImagePixel, imageSize: CGSize) -> Int {
        switch side {
        case .top: pixel.y
        case .left: pixel.x
        case .bottom: Int(imageSize.height) - pixel.y - 1
        case .right: Int(imageSize.width) - pixel.x - 1
        }
    }

    private static func wholePixel(_ value: CGFloat) -> Int {
        Int(max(-1e9, min(1e9, floor(value))))
    }
}
