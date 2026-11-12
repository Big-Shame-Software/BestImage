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
        let task = Task { analysis.cutout(overrides: []) }
        task.cancel()
        #expect(await task.value == nil)
    }
}
