import CoreGraphics
import Testing
@testable import BestImage

/// The edge controls (− / +, the number fields, and later a click in an edge preview) all move one edge through
/// `ManualInsets.set`, which keeps the crop inside the image and at least 8 px on each axis.
struct ManualInsetsTests {
    private let size = CGSize(width: 100, height: 60)

    @Test func setMovesOnlyThatEdge() {
        var insets = ManualInsets(top: 5, left: 6, bottom: 7, right: 8)
        insets.set(.top, to: 20, in: size)
        #expect(insets == ManualInsets(top: 20, left: 6, bottom: 7, right: 8))
        insets.set(.right, to: 30, in: size)
        #expect(insets == ManualInsets(top: 20, left: 6, bottom: 7, right: 30))
    }

    @Test func negativeValuesClampToTheImageBorder() {
        var insets = ManualInsets(top: 5, left: 5, bottom: 5, right: 5)
        for side in ManualInsets.Side.allCases { insets.set(side, to: -3, in: size) }
        #expect(insets == .zero)
    }

    @Test func anEdgeStopsEightPixelsFromItsOpposite() {
        var insets = ManualInsets(top: 10, left: 20, bottom: 10, right: 30)
        insets.set(.top, to: 500, in: size)
        #expect(insets.top == 60 - 10 - 8)
        insets.set(.bottom, to: 500, in: size)
        #expect(insets.bottom == 10) // already at the minimum; can't move in further
        insets.set(.left, to: 500, in: size)
        #expect(insets.left == 100 - 30 - 8)

        let rect = insets.cropRect(in: size)
        #expect(rect == CGRect(x: 62, y: 42, width: 8, height: 8))
    }

    @Test func pressingPlusAtTheMinimumDoesNothing() {
        var insets = ManualInsets(top: 0, left: 46, bottom: 0, right: 46)
        insets.set(.left, to: 47, in: size)
        #expect(insets.left == 46)
        #expect(insets.cropRect(in: size).width == 8)
    }

    @Test func cropRectStaysInsideTheImageForOversizedInsets() {
        let rect = ManualInsets(top: 999, left: 999, bottom: 999, right: 999).cropRect(in: size)
        #expect(rect.minX >= 0 && rect.minY >= 0)
        #expect(rect.maxX <= size.width && rect.maxY <= size.height)
        #expect(rect.width == 8 && rect.height == 8)
    }

    @Test func imagesSmallerThanTheMinimumKeepTheWholeImage() {
        let tiny = CGSize(width: 5, height: 3)
        var insets = ManualInsets.zero
        insets.set(.top, to: 2, in: tiny)
        insets.set(.left, to: 2, in: tiny)
        #expect(insets == .zero)
        #expect(insets.cropRect(in: tiny) == CGRect(x: 0, y: 0, width: 5, height: 3))
    }

    @Test func roundTripsAWholePixelRect() {
        let rect = CGRect(x: 12, y: 4, width: 50, height: 30)
        #expect(ManualInsets(rect: rect, imageSize: size).cropRect(in: size) == rect)
    }
}

/// Clicks in the edge previews: which pixel a click lands on, which inset it gives, and which edges a pane moves.
struct LoupeClickTests {
    private let size = CGSize(width: 100, height: 60)
    private let pane = CGSize(width: 80, height: 80)

    @Test func centreClickReadsTheCropLinePixel() {
        let pixel = LoupeClick.pixel(at: CGPoint(x: 40, y: 40), paneSize: pane, zoom: 4, edge: CGPoint(x: 10, y: 4))
        #expect(pixel == ImagePixel(x: 10, y: 4))
    }

    @Test func aCropLineBetweenPixelsStillReadsTheCentrePixel() {
        // The line sits at 10.5: the pixel that contains it is column 10.
        let pixel = LoupeClick.pixel(at: CGPoint(x: 40, y: 40), paneSize: pane, zoom: 4, edge: CGPoint(x: 10.5, y: 4.25))
        #expect(pixel == ImagePixel(x: 10, y: 4))
    }

    @Test func clickOnTheBoundaryGoesToTheNextPixel() {
        // One pixel is 4 screen points at zoom 4: exactly on the boundary goes to the next pixel, just before stays.
        let on = LoupeClick.pixel(at: CGPoint(x: 44, y: 40), paneSize: pane, zoom: 4, edge: CGPoint(x: 10, y: 4))
        let before = LoupeClick.pixel(at: CGPoint(x: 43.9, y: 40), paneSize: pane, zoom: 4, edge: CGPoint(x: 10, y: 4))
        #expect(on.x == 11)
        #expect(before.x == 10)
    }

    @Test func pixelMathHoldsAtSeveralZoomLevels() {
        for zoom: CGFloat in [2, 6, 16] {
            // Two pixels right and one down from the crop line, at the centre of those pixels.
            let point = CGPoint(x: 40 + 2.5 * zoom, y: 40 + 1.5 * zoom)
            let pixel = LoupeClick.pixel(at: point, paneSize: pane, zoom: zoom, edge: CGPoint(x: 10, y: 4))
            #expect(pixel == ImagePixel(x: 12, y: 5), "zoom \(zoom)")
        }
    }

    @Test func insetsKeepTheClickedPixel() {
        let pixel = ImagePixel(x: 30, y: 20)
        #expect(LoupeClick.inset(for: .top, pixel: pixel, imageSize: size) == 20)
        #expect(LoupeClick.inset(for: .left, pixel: pixel, imageSize: size) == 30)
        #expect(LoupeClick.inset(for: .bottom, pixel: pixel, imageSize: size) == 60 - 20 - 1)
        #expect(LoupeClick.inset(for: .right, pixel: pixel, imageSize: size) == 100 - 30 - 1)

        // The crop from those insets still contains the pixel. (It may be wider than one pixel: the 8 px minimum applies.)
        var insets = ManualInsets.zero
        for side in ManualInsets.Side.allCases { insets.set(side, to: LoupeClick.inset(for: side, pixel: pixel, imageSize: size), in: size) }
        let rect = insets.cropRect(in: size)
        #expect(rect.minY <= 20 && rect.maxY > 20)
        #expect(rect.minX <= 30 && rect.maxX > 30)
    }

    /// The same loop the Edges panel runs: a pane moves only the sides it controls.
    private func apply(_ sides: [ManualInsets.Side], pixel: ImagePixel, to insets: ManualInsets) -> ManualInsets {
        var result = insets
        for side in sides {
            result.set(side, to: LoupeClick.inset(for: side, pixel: pixel, imageSize: size), in: size)
        }
        return result
    }

    @Test func eachPaneMovesOnlyItsOwnEdges() {
        let start = ManualInsets(top: 5, left: 6, bottom: 7, right: 8)
        let pixel = ImagePixel(x: 30, y: 20)
        #expect(apply([.top], pixel: pixel, to: start) == ManualInsets(top: 20, left: 6, bottom: 7, right: 8))
        #expect(apply([.bottom], pixel: pixel, to: start) == ManualInsets(top: 5, left: 6, bottom: 39, right: 8))
        #expect(apply([.left], pixel: pixel, to: start) == ManualInsets(top: 5, left: 30, bottom: 7, right: 8))
        #expect(apply([.right], pixel: pixel, to: start) == ManualInsets(top: 5, left: 6, bottom: 7, right: 69))
        #expect(apply([.top, .left], pixel: pixel, to: start) == ManualInsets(top: 20, left: 30, bottom: 7, right: 8))
    }

    @Test func clicksClampToTheImageAndTheEightPixelMinimum() {
        let start = ManualInsets(top: 5, left: 6, bottom: 7, right: 8)
        // The bottom row of the image: the top edge can't go past it, and stops 8 px above the bottom.
        let bottomRow = ImagePixel(x: 30, y: 59)
        #expect(apply([.top], pixel: bottomRow, to: start).top == 60 - 7 - 8)
        // A click past the right edge can't push the left edge beyond its own minimum.
        let farRight = ImagePixel(x: 99, y: 10)
        #expect(apply([.left], pixel: farRight, to: start).left == 100 - 8 - 8)
    }
}
