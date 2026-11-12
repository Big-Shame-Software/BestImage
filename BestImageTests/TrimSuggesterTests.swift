import CoreGraphics
import Testing
@testable import BestImage

/// Find Trims scans a downsampled copy and scales the rects it finds back up to the full-size image.
struct TrimSuggesterTests {
    @Test func smallImagesAreScannedAsTheyAre() {
        let size = CGSize(width: 1800, height: 1200)
        #expect(TrimSuggester.scanSize(for: size) == size)
    }

    @Test func largeImagesAreScannedWithTheLongSideAtTheLimit() {
        let scan = TrimSuggester.scanSize(for: CGSize(width: 14000, height: 10000))
        #expect(scan.width == CGFloat(TrimSuggester.scanLongSide))
        #expect(scan.height == 1429) // 10000 × 2000 / 14000, rounded
        let portrait = TrimSuggester.scanSize(for: CGSize(width: 3000, height: 6000))
        #expect(portrait.height == CGFloat(TrimSuggester.scanLongSide))
    }

    @Test func rectsScaleBackUpAndStayInsideTheImage() {
        let original = CGSize(width: 10000, height: 5000)
        let scan = CGSize(width: 2000, height: 1000)
        // 5x in both directions.
        let rect = TrimSuggester.scaleUp(CGRect(x: 10, y: 20, width: 1980, height: 960), from: scan, to: original)
        #expect(rect == CGRect(x: 50, y: 100, width: 9900, height: 4800))
        // A rect that reaches the scan copy's far edge reaches the original's, never past it.
        let full = TrimSuggester.scaleUp(CGRect(x: 0, y: 0, width: 2000, height: 1000), from: scan, to: original)
        #expect(full == CGRect(x: 0, y: 0, width: 10000, height: 5000))
    }

    @Test func rectsAreUnchangedWhenNothingWasScaled() {
        let size = CGSize(width: 800, height: 600)
        let rect = CGRect(x: 3, y: 4, width: 100, height: 200)
        #expect(TrimSuggester.scaleUp(rect, from: size, to: size) == rect)
    }

    @Test func fractionalScaledRectsRoundOutwardToWholePixels() {
        let original = CGSize(width: 3000, height: 2000)
        let scan = CGSize(width: 2000, height: 1333)
        let rect = TrimSuggester.scaleUp(CGRect(x: 7, y: 7, width: 100, height: 100), from: scan, to: original)
        #expect(rect.minX == rect.minX.rounded(.down) && rect.width == rect.width.rounded())
        #expect(rect.maxX <= original.width && rect.maxY <= original.height)
        #expect(rect.minX <= 7 * 1.5)
    }
}
