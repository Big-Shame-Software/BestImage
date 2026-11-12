import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

// Ported from BorderTrim. Uses the ImageMagick `magick` CLI for fuzz-based border trimming.
// Optional: when ImageMagick is missing, the crop sheet still works with Auto-Detect.

struct CommandResult {
    let stdout: String
    let stderr: String
    let exitCode: Int32
}

enum CommandError: Error, LocalizedError {
    case failed(command: String, stderr: String, exitCode: Int32)

    var errorDescription: String? {
        switch self {
        case .failed(let command, let stderr, let exitCode):
            "Command failed with exit code \(exitCode): \(command)\n\(stderr)"
        }
    }
}

/// Holds output read on a background thread.
private final class OutputBuffer: @unchecked Sendable {
    private let lock = NSLock()
    private var data = Data()

    func set(_ newData: Data) {
        lock.lock()
        data = newData
        lock.unlock()
    }

    var value: Data {
        lock.lock()
        defer { lock.unlock() }
        return data
    }
}

/// Runs a tool and collects its output. stdout and stderr are read at the same time, so a tool that writes more than
/// a pipe holds (64 KB) to either one can't block. Cancelling the calling task terminates the process and throws
/// `CancellationError`.
func runCommand(_ executable: String, _ arguments: [String]) async throws -> CommandResult {
    try Task.checkCancellation()
    let process = Process()
    process.executableURL = URL(fileURLWithPath: executable)
    process.arguments = arguments

    let stdoutPipe = Pipe()
    let stderrPipe = Pipe()
    process.standardOutput = stdoutPipe
    process.standardError = stderrPipe

    let stdoutBuffer = OutputBuffer()
    let stderrBuffer = OutputBuffer()
    let group = DispatchGroup()

    let start = DispatchTime.now().uptimeNanoseconds
    try await withTaskCancellationHandler {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            process.terminationHandler = { _ in continuation.resume() }
            do {
                try process.run()
            } catch {
                process.terminationHandler = nil
                continuation.resume(throwing: error)
                return
            }
            // Read both pipes from the moment the process starts, each on its own thread, so neither can fill up
            // and stall the tool while we wait for the other.
            for (pipe, buffer) in [(stdoutPipe, stdoutBuffer), (stderrPipe, stderrBuffer)] {
                group.enter()
                DispatchQueue.global().async {
                    buffer.set(pipe.fileHandleForReading.readDataToEndOfFile())
                    group.leave()
                }
            }
        }
    } onCancel: {
        if process.isRunning { process.terminate() }
    }

    // The process has exited; wait for the readers to reach the end of each pipe.
    await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
        group.notify(queue: .global()) { continuation.resume() }
    }
    try Task.checkCancellation()

    let stdoutData = stdoutBuffer.value
    let stderrData = stderrBuffer.value
    Diagnostics.log(Diagnostics.trim, "ran \((executable as NSString).lastPathComponent) \(Diagnostics.redact(arguments)): exit \(process.terminationStatus), \(Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000) ms, stdout \(stdoutData.count) B, stderr \(stderrData.count) B, footprint \(Diagnostics.footprintMB()) MB")

    let result = CommandResult(
        stdout: String(data: stdoutData, encoding: .utf8) ?? "",
        stderr: String(data: stderrData, encoding: .utf8) ?? "",
        exitCode: process.terminationStatus
    )

    guard result.exitCode == 0 else {
        let command = ([executable] + arguments).joined(separator: " ")
        throw CommandError.failed(command: command, stderr: result.stderr, exitCode: result.exitCode)
    }
    return result
}

enum ImageMagick {
    static let candidatePaths = [
        "/opt/homebrew/bin/magick",
        "/usr/local/bin/magick",
        "/usr/bin/magick",
    ]

    static func locate() -> String? {
        candidatePaths.first { FileManager.default.isExecutableFile(atPath: $0) }
    }
}

enum TrimBackground: String, CaseIterable, Identifiable {
    /// Let ImageMagick infer the background from the corner pixels.
    case auto = "Auto"
    /// Force the background by framing with 1px of the chosen color before trimming.
    case white = "White"
    case black = "Black"

    var id: String { rawValue }
}

struct ImageMagickTrimmer {
    let magickPath: String

    /// Keeps one magick run from taking more than this much memory. Larger work spills to disk instead.
    static let resourceLimits = ["-limit", "memory", "512MiB", "-limit", "map", "1GiB"]

    /// `-trim` only removes pixels matching the corner color, so multi-layer borders need
    /// repeated passes. Returns the crop rect in the input image's pixel coordinates.
    /// Working files go in `workDirectory` and are removed before returning.
    @discardableResult
    func trim(inputURL: URL, workDirectory: URL, fuzz: Int, background: TrimBackground = .auto, maxPasses: Int = 15) async throws -> CGRect {
        let workingURL = workDirectory.appendingPathComponent("working-\(UUID().uuidString).png")
        defer { try? FileManager.default.removeItem(at: workingURL) }

        let trimArgs = ["-fuzz", "\(fuzz)%", "-format", "%@", "-write", "info:", "-trim", "+repage"]

        var firstPass: [String] = Self.resourceLimits + [inputURL.path]
        if background != .auto {
            firstPass += ["-bordercolor", background.rawValue.lowercased(), "-border", "1"]
        }
        firstPass += trimArgs + [workingURL.path]
        let firstOut = try await runCommand(magickPath, firstPass)
        guard var rect = Self.parseGeometry(firstOut.stdout) else {
            throw NSError(domain: "BestImage", code: 5, userInfo: [
                NSLocalizedDescriptionKey: "Could not parse trim geometry: \(firstOut.stdout)",
            ])
        }
        if background != .auto {
            rect.origin.x = max(0, rect.origin.x - 1)
            rect.origin.y = max(0, rect.origin.y - 1)
        }
        if rect.width < 1 || rect.height < 1 {
            rect = CGRect(x: 0, y: 0, width: 1, height: 1)
        }

        let passURL = workingURL.deletingPathExtension().appendingPathExtension("pass.png")
        defer { try? FileManager.default.removeItem(at: passURL) }
        for _ in 1..<maxPasses {
            try Task.checkCancellation()
            guard let passOut = try? await runCommand(magickPath, Self.resourceLimits + [workingURL.path] + trimArgs + [passURL.path]),
                  let passRect = Self.parseGeometry(passOut.stdout),
                  passRect.width >= 1, passRect.height >= 1
            else { break }
            if passRect.size == rect.size { break }
            rect.origin.x += passRect.origin.x
            rect.origin.y += passRect.origin.y
            rect.size = passRect.size
            _ = try FileManager.default.replaceItemAt(workingURL, withItemAt: passURL)
        }
        return rect
    }

    /// Parse ImageMagick page geometry like "400x300+60+60".
    static func parseGeometry(_ string: String) -> CGRect? {
        let trimmed = string.trimmingCharacters(in: .whitespacesAndNewlines)
        let parts = trimmed.replacingOccurrences(of: "x", with: " ")
            .replacingOccurrences(of: "+", with: " ")
            .split(separator: " ")
            .compactMap { Double($0) }
        guard parts.count == 4 else { return nil }
        return CGRect(x: parts[2], y: parts[3], width: parts[0], height: parts[1])
    }
}

/// One fuzz level's trim result, shown as a suggestion card.
struct TrimSuggestion: Identifiable, Sendable {
    enum Danger: Sendable { case none, warning, severe }

    let id = UUID()
    let fuzz: Int
    let cropRect: CGRect
    let originalSize: CGSize

    var size: CGSize { cropRect.size }

    var removedPercent: Double {
        let removedW = max(0, originalSize.width - size.width) / originalSize.width * 100
        let removedH = max(0, originalSize.height - size.height) / originalSize.height * 100
        return Double(max(removedW, removedH))
    }

    var danger: Danger {
        if removedPercent > 40 { return .severe }
        if removedPercent > 25 { return .warning }
        return .none
    }
}

enum TrimSuggester {
    static let fuzzLevels = [0, 1, 2, 3, 4, 5, 6, 8, 10, 12, 15, 20, 25, 30]

    /// The scan works on a copy whose long side is at most this many pixels; the rects are scaled back up.
    static let scanLongSide = 2000

    /// Where a progress line like "Fuzz 6% (5 of 14)" is reported, one call per fuzz level.
    typealias Progress = @Sendable (_ fuzz: Int, _ index: Int, _ total: Int) -> Void

    /// Runs the fuzz scan and keeps one suggestion per distinct crop size.
    static func suggestions(
        for source: URL,
        background: TrimBackground,
        magickPath: String,
        workDirectory: URL,
        progress: Progress? = nil
    ) async throws -> [TrimSuggestion] {
        guard let imageSource = CGImageSourceCreateWithURL(source as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(imageSource, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? CGFloat,
              let height = properties[kCGImagePropertyPixelHeight] as? CGFloat
        else {
            throw NSError(domain: "BestImage", code: 1, userInfo: [
                NSLocalizedDescriptionKey: "Could not read image dimensions.",
            ])
        }
        let original = CGSize(width: width, height: height)

        // Scan a small copy: fuzz trimming is the same shape at 2000 px as at 14000, and about a hundred times faster.
        let scan = try scanCopy(of: imageSource, source: source, original: original, in: workDirectory)
        defer { if scan.isCopy { try? FileManager.default.removeItem(at: scan.url) } }
        let scanSize = scan.size

        let trimmer = ImageMagickTrimmer(magickPath: magickPath)
        var kept: [TrimSuggestion] = []
        let run = Diagnostics.nextRunID()
        Diagnostics.log(Diagnostics.trim, "trim scan run \(run) started, \(Int(width))×\(Int(height)), scanning \(Int(scanSize.width))×\(Int(scanSize.height)), \(fuzzLevels.count) fuzz levels")

        for (index, fuzz) in fuzzLevels.enumerated() {
            try Task.checkCancellation()
            progress?(fuzz, index + 1, fuzzLevels.count)
            let scaledRect: CGRect?
            do {
                scaledRect = try await Diagnostics.stepAsync("trim fuzz", Diagnostics.trim, "fuzz \(fuzz), run \(run)") {
                    try await trimmer.trim(inputURL: scan.url, workDirectory: workDirectory, fuzz: fuzz, background: background)
                }
            } catch is CancellationError {
                throw CancellationError()
            } catch {
                scaledRect = nil
            }
            guard let scaledRect else { continue }
            let rect = scaleUp(scaledRect, from: scanSize, to: original)

            // Two results are the same crop when both sides are within 1% (min 2px).
            let tolerance = CGSize(width: max(2, original.width * 0.01), height: max(2, original.height * 0.01))
            let isDuplicate = kept.contains {
                abs($0.size.width - rect.width) <= tolerance.width && abs($0.size.height - rect.height) <= tolerance.height
            }
            guard !isDuplicate else { continue }
            kept.append(TrimSuggestion(fuzz: fuzz, cropRect: rect, originalSize: original))
        }
        return kept
    }

    /// A rect found on the scan copy, in the full-size image's pixels: scaled, rounded outward to whole pixels and
    /// kept inside the image.
    static func scaleUp(_ rect: CGRect, from scanSize: CGSize, to original: CGSize) -> CGRect {
        guard scanSize.width > 0, scanSize.height > 0, scanSize != original else { return rect }
        let sx = original.width / scanSize.width
        let sy = original.height / scanSize.height
        let minX = max(0, (rect.minX * sx).rounded(.down))
        let minY = max(0, (rect.minY * sy).rounded(.down))
        let maxX = min(original.width, (rect.maxX * sx).rounded(.up))
        let maxY = min(original.height, (rect.maxY * sy).rounded(.up))
        return CGRect(x: minX, y: minY, width: max(1, maxX - minX), height: max(1, maxY - minY))
    }

    /// The size of the scan copy: the original if it already fits, else scaled so the long side is `scanLongSide`.
    static func scanSize(for original: CGSize) -> CGSize {
        let longSide = max(original.width, original.height)
        guard longSide > CGFloat(scanLongSide) else { return original }
        let factor = CGFloat(scanLongSide) / longSide
        return CGSize(width: max(1, (original.width * factor).rounded()), height: max(1, (original.height * factor).rounded()))
    }

    private struct ScanCopy {
        let url: URL
        let size: CGSize
        let isCopy: Bool
    }

    /// The file to scan: the original when it is already small, else a downsampled PNG in `directory`.
    private static func scanCopy(of imageSource: CGImageSource, source: URL, original: CGSize, in directory: URL) throws -> ScanCopy {
        let target = scanSize(for: original)
        guard target != original else {
            // Small enough to scan as it is.
            return ScanCopy(url: source, size: original, isCopy: false)
        }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceThumbnailMaxPixelSize: scanLongSide,
            kCGImageSourceShouldCacheImmediately: true,
        ]
        guard let thumbnail = CGImageSourceCreateThumbnailAtIndex(imageSource, 0, options as CFDictionary) else {
            throw NSError(domain: "BestImage", code: 2, userInfo: [
                NSLocalizedDescriptionKey: "Could not make a smaller copy to scan.",
            ])
        }
        let url = directory.appendingPathComponent("scan-\(UUID().uuidString).png")
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw NSError(domain: "BestImage", code: 3, userInfo: [NSLocalizedDescriptionKey: "Could not save the scan copy."])
        }
        CGImageDestinationAddImage(destination, thumbnail, nil)
        guard CGImageDestinationFinalize(destination) else {
            throw NSError(domain: "BestImage", code: 3, userInfo: [NSLocalizedDescriptionKey: "Could not save the scan copy."])
        }
        return ScanCopy(url: url, size: CGSize(width: thumbnail.width, height: thumbnail.height), isCopy: true)
    }
}
