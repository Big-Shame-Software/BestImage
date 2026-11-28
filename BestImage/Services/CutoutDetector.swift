import CoreGraphics
import Foundation

/// Finds the subject of an image that sits on a transparent or near-white background and
/// cuts the background away.
///
/// Background and shadow pixels are only removed when they are connected to the image edge
/// through other background-like pixels. That keeps white areas enclosed by the subject
/// (eyes, highlights, a white dress) and stops soft gray drop shadows from being treated as
/// part of the subject, which is what usually makes cutouts look dirty.
///
/// Memory: the analysis keeps one byte per pixel (`flags`), and reads the image in strips of rows, so it never holds
/// a second full-size copy of the pixels. The cutout is drawn from the source image when it is needed.
enum CutoutDetector {
    enum Background: Sendable {
        case transparent
        case white
        case none
    }

    /// Whether a cutout is actually made: the person wants one and the analysis found a background to remove.
    /// Before the analysis finishes (`nil`) the wish stands, so the switch doesn't flicker off while it runs.
    static func cutoutApplies(wanted: Bool, background: Background?) -> Bool {
        wanted && background != Background.none
    }

    /// One byte per pixel, packed.
    enum Flag {
        /// Neutral and at least shadow-bright: the flood may pass through it.
        static let canFlood: UInt8 = 1
        /// Neutral and bright enough to start the flood from the image edge.
        static let isSeed: UInt8 = 2
        /// The automatic pass decided the pixel is background or shadow.
        static let removed: UInt8 = 4
        /// Alpha above 0: there is something to show.
        static let visible: UInt8 = 8
        /// Alpha below 128: counts as transparent when describing the border.
        static let lowAlpha: UInt8 = 16
        /// On a reduced grid only: a 4-neighbour differs in `removed`, so the cutout re-checks this cell's pixels at full size.
        static let boundary: UInt8 = 32
    }

    struct Analysis: Sendable {
        /// The size of the analysed image.
        let width: Int
        let height: Int
        /// Tight pixel bounds of the subject, in the image's pixels, origin at the top-left like `CGImage`.
        let subjectBounds: CGRect
        let background: Background
        /// The size of the grid `flags` covers. Smaller than the image for very large images, which are analysed
        /// at reduced size; the mask is scaled back up when the cutout is drawn.
        let maskWidth: Int
        let maskHeight: Int
        /// One byte per mask pixel; see `Flag`.
        let flags: [UInt8]
        /// The shadow level the analysis used, for re-checking boundary pixels at full size.
        let shadowLevel: Int

        /// A pixel in a boundary cell is removed when it looks like background at full size (neutral and bright,
        /// composited over white) and the cell or one of its 4-neighbours was removed.
        private func refinedRemoval(bytes: UnsafeMutablePointer<UInt8>, offset: Int, cell: Int, mx: Int, my: Int) -> Bool {
            var nearRemoved = flags[cell] & Flag.removed != 0
            if !nearRemoved {
                if mx > 0, flags[cell - 1] & Flag.removed != 0 { nearRemoved = true }
                else if mx < maskWidth - 1, flags[cell + 1] & Flag.removed != 0 { nearRemoved = true }
                else if my > 0, flags[cell - maskWidth] & Flag.removed != 0 { nearRemoved = true }
                else if my < maskHeight - 1, flags[cell + maskWidth] & Flag.removed != 0 { nearRemoved = true }
            }
            guard nearRemoved else { return false }
            let white = 255 - Int(bytes[offset + 3])
            let r = Int(bytes[offset]) + white
            let g = Int(bytes[offset + 1]) + white
            let b = Int(bytes[offset + 2]) + white
            let luminance = (r * 77 + g * 150 + b * 29) >> 8
            return max(r, g, b) - min(r, g, b) <= CutoutDetector.maxNeutralChroma && luminance >= shadowLevel
        }

        /// Whether the image pixel at (x, y) was removed by the automatic pass.
        func isRemoved(x: Int, y: Int) -> Bool {
            let mx = maskWidth == width ? x : x * maskWidth / width
            let my = maskHeight == height ? y : y * maskHeight / height
            return flags[my * maskWidth + mx] & Flag.removed != 0
        }

        /// Renders `image` (the one that was analysed) with background made transparent. `overrides` holds one byte
        /// per pixel: 0 = automatic, 1 = keep (restored with the brush), 2 = remove (erased).
        /// Returns nil if the task is cancelled part way.
        func cutout(from image: CGImage, overrides: [UInt8]) -> CGImage? {
            guard image.width == width, image.height == height else { return nil }
            let byteCount = width * height * 4
            guard let buffer = calloc(byteCount, 1) else { return nil }
            guard let context = CGContext(
                data: buffer,
                width: width,
                height: height,
                bitsPerComponent: 8,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else {
                free(buffer)
                return nil
            }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))

            let bytes = buffer.assumingMemoryBound(to: UInt8.self)
            let reduced = maskWidth != width || maskHeight != height
            for y in 0..<height {
                // Cancelled (a newer preview was requested, or the window closed): stop early.
                if y & 0x3F == 0, Task.isCancelled {
                    free(buffer)
                    return nil
                }
                let my = reduced ? y * maskHeight / height : y
                for x in 0..<width {
                    let index = y * width + x
                    let override = overrides.isEmpty ? 0 : overrides[index]
                    let remove: Bool
                    switch override {
                    case 1: remove = false
                    case 2: remove = true
                    default:
                        let mx = reduced ? x * maskWidth / width : x
                        let cell = my * maskWidth + mx
                        let flag = flags[cell]
                        if flag & Flag.boundary == 0 {
                            remove = flag & Flag.removed != 0
                        } else {
                            // A cell on the edge of the removed area covers several pixels, some of each kind.
                            // Decide this pixel by its own colour, if the removed area is next to it.
                            remove = refinedRemoval(bytes: bytes, offset: index * 4, cell: cell, mx: mx, my: my)
                        }
                    }
                    guard remove else { continue }
                    let o = index * 4
                    bytes[o] = 0
                    bytes[o + 1] = 0
                    bytes[o + 2] = 0
                    bytes[o + 3] = 0
                }
            }

            // The provider owns the buffer and frees it when the image goes away: no second copy.
            guard let provider = CGDataProvider(dataInfo: nil, data: buffer, size: byteCount, releaseData: { _, data, _ in
                free(UnsafeMutableRawPointer(mutating: data))
            }) else {
                free(buffer)
                return nil
            }
            return CGImage(
                width: width,
                height: height,
                bitsPerComponent: 8,
                bitsPerPixel: 32,
                bytesPerRow: width * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                provider: provider,
                decode: nil,
                shouldInterpolate: false,
                intent: .defaultIntent
            )
        }
    }

    /// Luminance (0–255) at or above which a neutral pixel is treated as shadow when it is
    /// connected to the background.
    static let defaultShadowLevel = 214
    static let shadowLevelRange = 150...246

    /// Pixels at or above this level seed the removal from the image edge.
    private static let seedLevel = 238
    /// Max channel spread for a pixel to count as neutral (white, gray or black, not colored).
    private static let maxNeutralChroma = 24
    /// Rows read from the image at a time.
    private static let stripRows = 256
    /// Images with more pixels than this are analysed at reduced size, so the analysis stays small.
    static let maxAnalysisPixels = 50_000_000

    /// The grid the analysis runs on: the image itself, or a reduced copy of it above `maxAnalysisPixels`.
    static func maskSize(width: Int, height: Int, maxPixels: Int = maxAnalysisPixels) -> (width: Int, height: Int) {
        let pixels = width * height
        guard pixels > maxPixels else { return (width, height) }
        let factor = (Double(maxPixels) / Double(pixels)).squareRoot()
        return (max(1, Int(Double(width) * factor)), max(1, Int(Double(height) * factor)))
    }

    /// Returns nil if the image can't be read, or if the calling task is cancelled part way.
    static func analyze(_ image: CGImage, shadowLevel: Int = defaultShadowLevel, maxPixels: Int = maxAnalysisPixels) -> Analysis? {
        let width = image.width
        let height = image.height
        guard width > 0, height > 0 else { return nil }
        // Work on a reduced grid for very large images; the results are scaled back up at the end.
        let mask = maskSize(width: width, height: height, maxPixels: maxPixels)
        let maskWidth = mask.width
        let maskHeight = mask.height
        let count = maskWidth * maskHeight

        // Classify every pixel as it looks when composited over white, so transparent pixels count as background.
        // The image is read in strips of rows, premultiplied RGBA as it is stored in the image so transparency is
        // kept, and only the packed flags are kept.
        var flags = [UInt8](repeating: 0, count: count)
        var strip = [UInt8](repeating: 0, count: maskWidth * min(stripRows, maskHeight) * 4)
        var firstRow = 0
        while firstRow < maskHeight {
            if Task.isCancelled { return nil }
            let rows = min(stripRows, maskHeight - firstRow)
            let drawn = strip.withUnsafeMutableBytes { raw -> Bool in
                guard let base = raw.baseAddress else { return false }
                memset(base, 0, maskWidth * rows * 4)
                guard let context = CGContext(
                    data: base,
                    width: maskWidth,
                    height: rows,
                    bitsPerComponent: 8,
                    bytesPerRow: maskWidth * 4,
                    space: CGColorSpaceCreateDeviceRGB(),
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ) else { return false }
                context.interpolationQuality = .medium
                // Scale the image to the mask grid and shift it so rows firstRow..<firstRow + rows land in this strip.
                context.draw(image, in: CGRect(x: 0, y: -(maskHeight - firstRow - rows), width: maskWidth, height: maskHeight))
                return true
            }
            guard drawn else { return nil }

            for row in 0..<rows {
                for x in 0..<maskWidth {
                    let o = (row * maskWidth + x) * 4
                    let alpha = Int(strip[o + 3])
                    var flag: UInt8 = 0
                    if alpha > 0 { flag |= Flag.visible }
                    if alpha < 128 { flag |= Flag.lowAlpha }
                    let whiteShowing = 255 - alpha
                    let r = Int(strip[o]) + whiteShowing
                    let g = Int(strip[o + 1]) + whiteShowing
                    let b = Int(strip[o + 2]) + whiteShowing
                    let luminance = (r * 77 + g * 150 + b * 29) >> 8
                    let chroma = max(r, g, b) - min(r, g, b)
                    if chroma <= maxNeutralChroma {
                        if luminance >= shadowLevel { flag |= Flag.canFlood }
                        if luminance >= seedLevel { flag |= Flag.isSeed }
                    }
                    flags[(firstRow + row) * maskWidth + x] = flag
                }
            }
            firstRow += rows
        }
        strip = []

        // Flood the background in from every edge pixel that is bright enough to be background.
        var queue = [Int32]()
        queue.reserveCapacity(1 << 16)

        func enqueueIfRemovable(_ index: Int) {
            let flag = flags[index]
            guard flag & Flag.removed == 0, flag & Flag.canFlood != 0 else { return }
            flags[index] = flag | Flag.removed
            queue.append(Int32(index))
        }

        for x in 0..<maskWidth {
            for index in [x, (maskHeight - 1) * maskWidth + x] where flags[index] & Flag.isSeed != 0 {
                enqueueIfRemovable(index)
            }
        }
        for y in 0..<maskHeight {
            for index in [y * maskWidth, y * maskWidth + maskWidth - 1] where flags[index] & Flag.isSeed != 0 {
                enqueueIfRemovable(index)
            }
        }

        var head = 0
        while head < queue.count {
            if head & 0xFFFFF == 0, Task.isCancelled { return nil }
            // The frontier is small next to the area it covers: drop what's been handled so the queue stays small.
            if head >= (1 << 20) {
                queue.removeSubrange(0..<head)
                head = 0
            }
            let index = Int(queue[head])
            head += 1
            let x = index % maskWidth
            if x > 0 { enqueueIfRemovable(index - 1) }
            if x < maskWidth - 1 { enqueueIfRemovable(index + 1) }
            if index >= maskWidth { enqueueIfRemovable(index - maskWidth) }
            if index + maskWidth < count { enqueueIfRemovable(index + maskWidth) }
        }
        queue = []
        guard !Task.isCancelled else { return nil }

        // Describe the background from the outer edge.
        var removedBorderPixels = 0
        var transparentBorderPixels = 0
        for index in borderIndices(width: maskWidth, height: maskHeight) {
            if flags[index] & Flag.lowAlpha != 0 { transparentBorderPixels += 1 }
            if flags[index] & Flag.removed != 0 { removedBorderPixels += 1 }
        }
        let background: Background
        if transparentBorderPixels > 0 {
            background = .transparent
        } else if removedBorderPixels > 0 {
            background = .white
        } else {
            background = .none
        }

        // On a reduced grid, mark the cells next to the removed area's edge so the cutout can re-check them at full size.
        if maskWidth != width || maskHeight != height {
            var marks = [Int]()
            for y in 0..<maskHeight {
                if y & 0x3F == 0, Task.isCancelled { return nil }
                for x in 0..<maskWidth {
                    let index = y * maskWidth + x
                    let removed = flags[index] & Flag.removed
                    if (x > 0 && flags[index - 1] & Flag.removed != removed)
                        || (x < maskWidth - 1 && flags[index + 1] & Flag.removed != removed)
                        || (y > 0 && flags[index - maskWidth] & Flag.removed != removed)
                        || (y < maskHeight - 1 && flags[index + maskWidth] & Flag.removed != removed) {
                        marks.append(index)
                    }
                }
            }
            for index in marks { flags[index] |= Flag.boundary }
        }

        // Tight bounds of what is left. Rows and columns with only a few stray pixels are
        // ignored so specks and compression noise do not stretch the box.
        guard !Task.isCancelled else { return nil }
        var rowCounts = [Int](repeating: 0, count: maskHeight)
        var columnCounts = [Int](repeating: 0, count: maskWidth)
        for y in 0..<maskHeight {
            for x in 0..<maskWidth {
                let flag = flags[y * maskWidth + x]
                if flag & Flag.removed == 0, flag & Flag.visible != 0 {
                    rowCounts[y] += 1
                    columnCounts[x] += 1
                }
            }
        }
        let minRowCount = max(3, maskWidth / 250)
        let minColumnCount = max(3, maskHeight / 250)
        let rows = rowCounts.indices.filter { rowCounts[$0] >= minRowCount }
        let columns = columnCounts.indices.filter { columnCounts[$0] >= minColumnCount }
        let subjectBounds: CGRect
        if let top = rows.first, let bottom = rows.last, let left = columns.first, let right = columns.last {
            // Back to the image's own pixels (a no-op unless the analysis ran on a reduced grid).
            let sx = Double(width) / Double(maskWidth)
            let sy = Double(height) / Double(maskHeight)
            let x0 = (Double(left) * sx).rounded(.down)
            let y0 = (Double(top) * sy).rounded(.down)
            let x1 = min(Double(width), (Double(right + 1) * sx).rounded(.up))
            let y1 = min(Double(height), (Double(bottom + 1) * sy).rounded(.up))
            subjectBounds = CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
        } else {
            subjectBounds = CGRect(x: 0, y: 0, width: width, height: height)
        }

        guard !Task.isCancelled else { return nil }
        return Analysis(
            width: width,
            height: height,
            subjectBounds: subjectBounds,
            background: background,
            maskWidth: maskWidth,
            maskHeight: maskHeight,
            flags: flags,
            shadowLevel: shadowLevel
        )
    }

    private static func borderIndices(width: Int, height: Int) -> [Int] {
        var indices: [Int] = []
        indices.reserveCapacity(2 * (width + height))
        for x in 0..<width {
            indices.append(x)
            indices.append((height - 1) * width + x)
        }
        for y in 0..<height {
            indices.append(y * width)
            indices.append(y * width + width - 1)
        }
        return indices
    }
}
