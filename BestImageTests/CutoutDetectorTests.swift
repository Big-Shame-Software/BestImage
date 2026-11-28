import CoreGraphics
import Foundation
import Testing
@testable import BestImage

/// A cancelled analysis stops early and returns nil, so a newer request (or a closing window) isn't left waiting.
struct CutoutDetectorTests {
    /// White paper with a coloured block, big enough that a full analysis takes a noticeable time.
    private func sheet(width: Int = 6000, height: Int = 4000) -> CGImage {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(CGColor(red: 0.8, green: 0.2, blue: 0.1, alpha: 1))
        context.fill(CGRect(x: width / 4, y: height / 4, width: width / 2, height: height / 2))
        return context.makeImage()!
    }

    @Test func anAnalysisThatIsNotCancelledFindsTheSubject() async {
        let image = sheet(width: 600, height: 400)
        let analysis = await Task { CutoutDetector.analyze(image) }.value
        #expect(analysis?.subjectBounds == CGRect(x: 150, y: 100, width: 300, height: 200))
    }

    @Test func theCutoutRemovesTheBackgroundAndKeepsTheSubject() throws {
        let image = sheet(width: 600, height: 400)
        let analysis = try #require(CutoutDetector.analyze(image))
        let cutout = try #require(analysis.cutout(from: image, overrides: []))
        #expect(cutout.width == 600 && cutout.height == 400)
        func alpha(_ x: Int, _ y: Int) -> UInt8 {
            let context = CGContext(
                data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )!
            context.draw(cutout, in: CGRect(x: -x, y: -(400 - 1 - y), width: 600, height: 400))
            return context.data!.assumingMemoryBound(to: UInt8.self)[3]
        }
        #expect(alpha(5, 5) == 0)       // paper: removed
        #expect(alpha(300, 200) == 255) // subject: kept
        #expect(analysis.background == .white)
    }

    @Test func overridesRestoreAndEraseAreHonoured() throws {
        let image = sheet(width: 600, height: 400)
        let analysis = try #require(CutoutDetector.analyze(image))
        var overrides = [UInt8](repeating: 0, count: 600 * 400)
        overrides[5 * 600 + 5] = 1        // keep the paper pixel
        overrides[200 * 600 + 300] = 2    // erase a subject pixel
        let cutout = try #require(analysis.cutout(from: image, overrides: overrides))
        func alpha(_ x: Int, _ y: Int) -> UInt8 {
            let context = CGContext(
                data: nil, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            )!
            context.draw(cutout, in: CGRect(x: -x, y: -(400 - 1 - y), width: 600, height: 400))
            return context.data!.assumingMemoryBound(to: UInt8.self)[3]
        }
        #expect(alpha(5, 5) == 255)
        #expect(alpha(300, 200) == 0)
    }

    @Test func aTransparentBorderIsDescribedAsTransparent() throws {
        let context = CGContext(
            data: nil, width: 300, height: 300, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.9, alpha: 1))
        context.fill(CGRect(x: 100, y: 100, width: 100, height: 100))
        let analysis = try #require(CutoutDetector.analyze(context.makeImage()!))
        #expect(analysis.background == .transparent)
        #expect(analysis.subjectBounds == CGRect(x: 100, y: 100, width: 100, height: 100))
    }

    @Test func maskSizeOnlyShrinksImagesAboveTheLimit() {
        let small = CutoutDetector.maskSize(width: 4000, height: 3000)
        #expect(small.width == 4000 && small.height == 3000)
        let big = CutoutDetector.maskSize(width: 14000, height: 10000)
        #expect(big.width * big.height <= CutoutDetector.maxAnalysisPixels)
        #expect(big.width * big.height > CutoutDetector.maxAnalysisPixels * 9 / 10)
        // The shape is kept.
        #expect(abs(Double(big.width) / Double(big.height) - 1.4) < 0.01)
    }

    @Test func aReducedAnalysisScalesBoundsAndMaskBackUp() throws {
        let image = sheet(width: 600, height: 400)
        // Force the reduced path: a limit well under the image's 240,000 pixels.
        let analysis = try #require(CutoutDetector.analyze(image, maxPixels: 60_000))
        #expect(analysis.maskWidth < analysis.width && analysis.maskHeight < analysis.height)
        #expect(analysis.width == 600 && analysis.height == 400)
        // Bounds are in the image's own pixels, within a couple of pixels of the exact block.
        let bounds = analysis.subjectBounds
        #expect(abs(bounds.minX - 150) <= 4 && abs(bounds.minY - 100) <= 4)
        #expect(abs(bounds.maxX - 450) <= 4 && abs(bounds.maxY - 300) <= 4)
        // The cutout is still full size, with the corner removed and the middle kept.
        let cutout = try #require(analysis.cutout(from: image, overrides: []))
        #expect(cutout.width == 600 && cutout.height == 400)
        #expect(analysis.isRemoved(x: 5, y: 5))
        #expect(!analysis.isRemoved(x: 300, y: 200))
    }

    /// On a reduced grid a mask cell covers two pixels (at 2:1), and the subject's edge can fall inside a cell. The
    /// cutout re-checks those boundary cells at full size, so it matches a full-size analysis to the pixel.
    @Test func aReducedCutoutKeepsTheEdgeToThePixel() throws {
        let width = 600, height = 400
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        context.setFillColor(CGColor(red: 1, green: 1, blue: 1, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        context.setFillColor(CGColor(red: 0.8, green: 0.2, blue: 0.1, alpha: 1))
        context.fill(CGRect(x: 151, y: 101, width: 297, height: 197)) // odd edges, inside 2-pixel cells
        let image = context.makeImage()!

        let full = try #require(CutoutDetector.analyze(image, maxPixels: Int.max))
        let reduced = try #require(CutoutDetector.analyze(image, maxPixels: 60_000))
        #expect(reduced.maskWidth == 300 && full.maskWidth == 600)
        func alphas(_ analysis: CutoutDetector.Analysis) throws -> [UInt8] {
            let cutout = try #require(analysis.cutout(from: image, overrides: []))
            let data = try #require(cutout.dataProvider?.data) as Data
            return stride(from: 3, to: data.count, by: 4).map { data[$0] }
        }
        let expected = try alphas(full)
        let actual = try alphas(reduced)
        let differing = zip(expected, actual).filter { ($0 == 0) != ($1 == 0) }.count
        #expect(differing == 0, "\(differing) pixels differ")
    }

    @Test func aCancelledAnalysisReturnsNil() async {
        let image = sheet()
        let task = Task { CutoutDetector.analyze(image) }
        task.cancel()
        let analysis = await task.value
        #expect(analysis == nil)
    }

    @Test func cancellingPartWayStopsMuchSoonerThanAFullRun() async {
        let image = sheet()
        let fullStart = Date()
        let full = await Task { CutoutDetector.analyze(image) }.value
        let fullTime = Date().timeIntervalSince(fullStart)
        #expect(full != nil)

        let start = Date()
        let task = Task { CutoutDetector.analyze(image) }
        try? await Task.sleep(for: .milliseconds(5))
        task.cancel()
        let cancelled = await task.value
        let cancelledTime = Date().timeIntervalSince(start)
        #expect(cancelled == nil)
        #expect(cancelledTime < fullTime, "cancelled run took \(cancelledTime) s, a full run \(fullTime) s")
    }

    @Test func aCancelledCutoutReturnsNil() async {
        let image = sheet(width: 3000, height: 2000)
        guard let analysis = CutoutDetector.analyze(image) else {
            Issue.record("analysis failed")
            return
        }
        let task = Task { analysis.cutout(from: image, overrides: []) }
        task.cancel()
        #expect(await task.value == nil)
    }
}

/// With no background found, the cutout is off, so a plain crop is never named "-cutout".
struct CutoutAppliesTests {
    @Test func noBackgroundMeansNoCutout() {
        #expect(!CutoutDetector.cutoutApplies(wanted: true, background: CutoutDetector.Background.none))
    }

    @Test func aFoundBackgroundIsCutWhenWanted() {
        #expect(CutoutDetector.cutoutApplies(wanted: true, background: .white))
        #expect(CutoutDetector.cutoutApplies(wanted: true, background: .transparent))
        #expect(!CutoutDetector.cutoutApplies(wanted: false, background: .white))
    }

    @Test func theWishStandsUntilTheAnalysisFinishes() {
        #expect(CutoutDetector.cutoutApplies(wanted: true, background: nil))
        #expect(!CutoutDetector.cutoutApplies(wanted: false, background: nil))
    }
}
