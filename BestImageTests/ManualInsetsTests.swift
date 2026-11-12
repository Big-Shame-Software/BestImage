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
