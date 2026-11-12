import CoreGraphics
import Foundation
import Testing
@testable import BestImage

/// Crop Save / Save All: lossless PNG by default, the optimizer's JPEG or PNG when Settings turns it on,
/// and never a file replaced. The setting is passed in, so these don't touch the real preferences.
struct CropWriterTests {
    private func makeFolder() throws -> URL {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("bestimage-crop-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// A textured 200 × 150 "photo" (far more colours than a palette holds), optionally with transparency.
    private func photo(transparentHalf: Bool = false) throws -> CGImage {
        let w = 200, h = 150
        var bytes = [UInt8](repeating: 255, count: w * h * 4)
        var seed: UInt64 = 11
        for y in 0..<h { for x in 0..<w {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            let n = Int((seed >> 33) % 20) - 10, i = (y * w + x) * 4
            let a = transparentHalf && x >= w / 2 ? 0 : 255
            // Premultiplied: colour channels never exceed alpha.
            func c(_ v: Int) -> UInt8 { UInt8(max(0, min(a, v + n))) }
            bytes[i] = c(x); bytes[i + 1] = c(y + 60); bytes[i + 2] = c(128 + Int(50 * sin(Double(x + y) / 9))); bytes[i + 3] = UInt8(a)
        } }
        let provider = try #require(CGDataProvider(data: Data(bytes) as CFData))
        return try #require(CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                                    provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent))
    }

    @Test func losslessPNGNextToTheOriginalByDefault() {
        let empty = UserDefaults(suiteName: "bestimage-empty-\(UUID().uuidString)")!
        #expect(empty.string(forKey: CropWriter.formatKey).flatMap(CropWriter.Format.init) ?? .png == .png)
        #expect(empty.string(forKey: CropWriter.locationKey).flatMap(CropWriter.Location.init) ?? .nextToOriginal == .nextToOriginal)
    }

    @Test func savesLosslessPNG() throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let written = CropWriter.write([(try photo(), "poster-crop")], into: folder, format: .png)
        #expect(written.first??.lastPathComponent == "poster-crop.png")
    }

    @Test func optimizedPicksJPEGForAPhoto() throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let png = try CropWriter.encode(try photo(), format: .png)
        let written = CropWriter.write([(try photo(), "poster-crop")], into: folder, format: .optimized)
        let url = try #require(written.first ?? nil)
        #expect(url.lastPathComponent == "poster-crop.jpg")
        #expect(try Data(contentsOf: url).count < png.data.count)
    }

    @Test func optimizedPNGIsAlwaysPNG() throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let written = CropWriter.write([(try photo(), "poster-crop")], into: folder, format: .optimizedPNG)
        #expect(written.first??.lastPathComponent == "poster-crop.png")
    }

    @Test func cutoutsWithTransparencyStayPNG() throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let written = CropWriter.write([(try photo(transparentHalf: true), "poster-cutout")], into: folder, format: .optimized)
        #expect(written.first??.pathExtension == "png")
    }

    @Test func neverReplacesAnExistingFile() throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let existing = folder.appendingPathComponent("poster-crop.png")
        try Data("keep me".utf8).write(to: existing)
        let written = CropWriter.write([(try photo(), "poster-crop")], into: folder, format: .png)
        #expect(written.first??.lastPathComponent == "poster-crop__2.png")
        #expect(try String(contentsOf: existing, encoding: .utf8) == "keep me")
    }

    @Test func savesNextToTheOriginalOrIntoTheChosenFolder() throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let original = folder.appendingPathComponent("scans/poster.tif")
        // Compare paths: a folder URL may or may not carry a trailing slash.
        #expect(try CropWriter.directory(for: original, location: .nextToOriginal, folder: nil).path
                == folder.appendingPathComponent("scans").path)
        #expect(try CropWriter.directory(for: original, location: .folder, folder: folder).path == folder.path)
    }

    @Test func aMissingChosenFolderIsAnErrorNotACreatedFolder() throws {
        let missing = FileManager.default.temporaryDirectory.appendingPathComponent("bestimage-gone-\(UUID().uuidString)")
        #expect(throws: CropWriter.DestinationError.self) {
            try CropWriter.directory(for: URL(fileURLWithPath: "/tmp/x.png"), location: .folder, folder: missing)
        }
        #expect(!FileManager.default.fileExists(atPath: missing.path))
        #expect(throws: CropWriter.DestinationError.self) {
            try CropWriter.directory(for: URL(fileURLWithPath: "/tmp/x.png"), location: .folder, folder: nil)
        }
    }
}
