import Foundation
import Testing
@testable import BestImage

struct BrushMaskTests {
    @Test func paintsOnlyTheCircle() {
        let mask = BrushMask()
        mask.reset(width: 20, height: 20)
        #expect(mask.snapshot.isEmpty)
        let touched = mask.paint(x: 10, y: 10, radius: 3, value: 2)
        let bytes = mask.snapshot
        #expect(bytes.count == 400)
        #expect(bytes.filter { $0 == 2 }.count == touched)
        #expect(bytes[10 * 20 + 10] == 2)
        #expect(bytes[0] == 0)
        #expect(mask.hasStrokes)
    }

    @Test func dabsOffTheEdgeAreClipped() {
        let mask = BrushMask()
        mask.reset(width: 10, height: 10)
        #expect(mask.paint(x: -50, y: 5, radius: 3, value: 1) == 0)
        #expect(mask.paint(x: 0, y: 0, radius: 3, value: 1) > 0)
    }

    @Test func aSnapshotIsNotChangedByLaterPainting() {
        let mask = BrushMask()
        mask.reset(width: 10, height: 10)
        mask.paint(x: 2, y: 2, radius: 1.5, value: 1)
        let before = mask.snapshot
        mask.paint(x: 7, y: 7, radius: 1.5, value: 2)
        #expect(before.filter { $0 == 2 }.isEmpty)
        #expect(mask.snapshot.filter { $0 == 2 }.count > 0)
    }

    @Test func clearAndResetReuseTheObject() {
        let mask = BrushMask()
        mask.reset(width: 10, height: 10)
        mask.paint(x: 5, y: 5, radius: 2, value: 2)
        mask.clear()
        #expect(!mask.hasStrokes && mask.snapshot.isEmpty)
        mask.paint(x: 5, y: 5, radius: 2, value: 1)
        #expect(mask.hasStrokes)
        mask.reset(width: 12, height: 12)
        #expect(!mask.hasStrokes)
    }

    @Test func strokeTotalsResetAfterEndStroke() {
        let mask = BrushMask()
        mask.reset(width: 30, height: 30)
        let a = mask.paint(x: 10, y: 10, radius: 4, value: 2)
        let b = mask.paint(x: 20, y: 20, radius: 4, value: 2)
        let stroke = mask.endStroke()
        #expect(stroke.events == 2 && stroke.pixels == a + b)
        #expect(mask.endStroke().events == 0)
    }

    /// The freeze: thousands of full-array comparisons per drag. Painting must touch only the brush's own pixels.
    /// (Debug is 10–50× slower per pixel, so the time limit only applies to an optimised build.)
    @Test func twoHundredBigDabsAtOneHundredFiftyMegapixelsAreQuick() {
        let mask = BrushMask()
        mask.reset(width: 15_000, height: 10_000)
        let start = DispatchTime.now().uptimeNanoseconds
        var touched = 0
        for index in 0..<200 {
            touched += mask.paint(x: CGFloat(500 + index * 70), y: CGFloat(1000 + index * 40), radius: 100, value: 2)
        }
        let seconds = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000_000
        #expect(touched > 200 * 30_000)
        #if !DEBUG
        #expect(seconds < 1, "took \(seconds) s")
        #endif
        print("brush 200 dabs r=100 at 150 MP: \(seconds) s, \(touched) pixels")
    }
}
