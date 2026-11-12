import CoreGraphics
import Testing
@testable import BestImage

/// The Edges panel caches edge readings and loupe patches per image, so a redraw doesn't recompute them.
struct ImageResultCacheTests {
    private func image(_ side: Int = 8) -> CGImage {
        let context = CGContext(
            data: nil, width: side, height: side, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        return context.makeImage()!
    }

    @Test func aSecondRequestForTheSameKeyDoesNotRecompute() {
        let cache = ImageResultCache<Int, Int>(limit: 10)
        let picture = image()
        var computed = 0
        let first = cache.value(for: picture, key: 1) { computed += 1; return 42 }
        let second = cache.value(for: picture, key: 1) { computed += 1; return 99 }
        #expect(first == 42 && second == 42)
        #expect(computed == 1)
    }

    @Test func aMissingResultIsRememberedToo() {
        let cache = ImageResultCache<Int, Int?>(limit: 10)
        let picture = image()
        var computed = 0
        _ = cache.value(for: picture, key: 1) { computed += 1; return nil }
        let again = cache.value(for: picture, key: 1) { computed += 1; return 5 }
        #expect(again == nil)
        #expect(computed == 1)
    }

    @Test func aDifferentImageForgetsEverything() {
        let cache = ImageResultCache<Int, Int>(limit: 10)
        let first = image()
        let second = image()
        _ = cache.value(for: first, key: 1) { 1 }
        #expect(cache.count == 1)
        var computed = 0
        let value = cache.value(for: second, key: 1) { computed += 1; return 2 }
        #expect(value == 2 && computed == 1)
        #expect(cache.count == 1)
    }

    @Test func theCacheStaysBounded() {
        let cache = ImageResultCache<Int, Int>(limit: 4)
        let picture = image()
        for key in 0..<20 { _ = cache.value(for: picture, key: key) { key } }
        #expect(cache.count <= 4)
    }
}
