import BSSImageOptimizer
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

/// Writes the Crop section's results (Save and Save All). Two Settings decide how:
///
/// - **Format** (`CropWriter.Format`): lossless PNG (the default, as BestImage has always saved crops), the smallest
///   JPEG or PNG that still matches the crop, or the smallest PNG. "Optimized" uses BSSImageOptimizer (vendored in
///   Packages/Gadgets), which checks every lossy result against the crop with SSIM and Apple Vision.
/// - **Location** (`CropWriter.Location`): next to the original image (the default) or one folder the person picks.
///
/// The source image is never touched, and a saved crop never replaces an existing file.
enum CropWriter {
    enum Format: String, CaseIterable, Identifiable, Sendable {
        /// Lossless PNG: exact pixels, the safest choice before further editing. The default.
        case png
        /// The optimizer's pick: JPEG for photos, PNG for transparency and flat graphics.
        case optimized
        /// Always PNG, but as small as the optimizer can make it (a palette where that still matches, else lossless).
        case optimizedPNG

        var id: String { rawValue }

        var title: String {
            switch self {
            case .png: "PNG (lossless)"
            case .optimized: "Optimized JPEG or PNG"
            case .optimizedPNG: "Optimized PNG"
            }
        }

        var explanation: String {
            switch self {
            case .png: "Exact pixels, the safest choice if you'll edit the crop further."
            case .optimized: "The smallest JPEG or PNG that still matches each crop, checked by SSIM and Apple Vision. Cutouts with transparency stay PNG. Takes a second or two per image."
            case .optimizedPNG: "Every crop is a PNG, made as small as it can be while still matching: a reduced palette where that passes the SSIM and Apple Vision checks, otherwise lossless."
            }
        }

        /// Whether saving runs the optimizer (slower; the status line says "Optimizing…").
        var optimizes: Bool { self != .png }
    }

    enum Location: String, CaseIterable, Identifiable, Sendable {
        /// The original image's folder. The default.
        case nextToOriginal
        /// The folder in `folderKey`.
        case folder

        var id: String { rawValue }
    }

    static let formatKey = "cropSaveFormat"
    static let locationKey = "cropSaveLocation"
    static let folderKey = "cropSaveFolder"

    static var format: Format {
        UserDefaults.standard.string(forKey: formatKey).flatMap(Format.init) ?? .png
    }

    static var location: Location {
        UserDefaults.standard.string(forKey: locationKey).flatMap(Location.init) ?? .nextToOriginal
    }

    /// The chosen folder, if one has been set.
    static var folder: URL? {
        UserDefaults.standard.string(forKey: folderKey).map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    enum DestinationError: LocalizedError {
        case noFolderChosen
        case folderMissing(String)

        var errorDescription: String? {
            switch self {
            case .noFolderChosen: "Choose a save folder in Settings, or save next to the original."
            case .folderMissing(let path): "The save folder \(path) isn't there. Choose another in Settings."
            }
        }
    }

    /// Where a crop of `original` goes, per Settings. A chosen folder must already exist (it may be on a drive
    /// that isn't connected); it is never created silently.
    static func directory(for original: URL, location: Location = location, folder: URL? = folder) throws -> URL {
        switch location {
        case .nextToOriginal:
            return original.deletingLastPathComponent()
        case .folder:
            guard let folder else { throw DestinationError.noFolderChosen }
            var isDirectory: ObjCBool = false
            guard FileManager.default.fileExists(atPath: folder.path, isDirectory: &isDirectory), isDirectory.boolValue else {
                throw DestinationError.folderMissing(folder.path)
            }
            return folder
        }
    }

    struct Encoded: Sendable {
        var data: Data
        var fileExtension: String
    }

    /// Encodes one crop in `format`. Optimized formats run the optimizer, so call this off the main actor.
    static func encode(_ image: CGImage, format: Format) throws -> Encoded {
        switch format {
        case .optimized, .optimizedPNG:
            let policy: ImageOptimizer.FormatPolicy = format == .optimizedPNG ? .png : .automatic
            let result = try ImageOptimizer(options: .init(format: policy)).optimize(image: image)
            return Encoded(data: result.data, fileExtension: result.format.fileExtension)
        case .png:
            let out = NSMutableData()
            guard let destination = CGImageDestinationCreateWithData(out, UTType.png.identifier as CFString, 1, nil) else {
                throw ImageOptimizerError.encodingFailed
            }
            CGImageDestinationAddImage(destination, image, nil)
            guard CGImageDestinationFinalize(destination) else { throw ImageOptimizerError.encodingFailed }
            return Encoded(data: out as Data, fileExtension: "png")
        }
    }

    /// Writes each image into `directory` as `<stem>.<ext>`. The extension is only known after encoding, so names
    /// are made unique (`name__2.png`…) against the folder at that point, never replacing an existing file.
    /// Returns one entry per item, in order: the written file, or nil if that one failed.
    static func write(_ items: [(image: CGImage, stem: String)], into directory: URL, format: Format) -> [URL?] {
        var usedNames = Set(((try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? [])
            .map { $0.precomposedStringWithCanonicalMapping.lowercased() })
        return items.map { item in
            autoreleasepool {
                guard let encoded = try? encode(item.image, format: format) else { return nil }
                let name = ScoreFilename.uniqueName(preferred: item.stem + "." + encoded.fileExtension, usedNames: &usedNames)
                let url = directory.appendingPathComponent(name)
                // Write a hidden temporary file, then move it into place: the move is atomic, and it fails
                // (rather than replacing) if something appeared under this name since the folder was read.
                let partial = directory.appendingPathComponent(".\(name).partial-\(UUID().uuidString)")
                defer { try? FileManager.default.removeItem(at: partial) }
                guard (try? encoded.data.write(to: partial)) != nil,
                      (try? FileManager.default.moveItem(at: partial, to: url)) != nil else { return nil }
                return url
            }
        }
    }
}
