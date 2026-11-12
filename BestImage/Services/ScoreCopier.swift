import Darwin
import Foundation

/// The non-destructive alternative to renaming: each scored image is copied to a new file named with its score,
/// and the original is never modified or renamed.
///
/// Copies use APFS copy-on-write cloning (`clonefile(2)`), so a copy takes no extra disk space until either file is
/// edited. On a volume that can't clone (or across volumes) the copy falls back to an ordinary file copy.
///
/// Settings (`SettingsView`, "Scored copies"):
/// - **Copy instead of rename** (`enabledKey`): on by default, so originals are never renamed unless the person turns this off.
/// - **Save to** (`locationKey`, `folderKey`): next to the original (the default) or one folder the person picks.
enum ScoreCopier {
    static let enabledKey = "scoreCopyEnabled"
    static let locationKey = "scoreCopyLocation"
    static let folderKey = "scoreCopyFolder"

    static var isEnabled: Bool {
        UserDefaults.standard.object(forKey: enabledKey) as? Bool ?? true
    }

    static var location: CropWriter.Location {
        UserDefaults.standard.string(forKey: locationKey).flatMap(CropWriter.Location.init) ?? .nextToOriginal
    }

    static var folder: URL? {
        UserDefaults.standard.string(forKey: folderKey).map { URL(fileURLWithPath: $0, isDirectory: true) }
    }

    /// Copies each request's source to a new file named with its score, following the same naming rules as the
    /// rename (`ScoreFilename`). Never overwrites: a name already taken, by a file on disk or earlier in this batch,
    /// gets a `__2`, `__3`… suffix.
    static func copy(
        _ requests: [ImageRenameRequest],
        location: CropWriter.Location,
        folder: URL?
    ) -> [ImageRenameResult] {
        var namesByDirectory: [URL: Set<String>] = [:]

        return requests.map { request in
            do {
                let directory = try CropWriter.directory(for: request.sourceURL, location: location, folder: folder)
                    .standardizedFileURL
                if namesByDirectory[directory] == nil {
                    let existing = (try? FileManager.default.contentsOfDirectory(atPath: directory.path)) ?? []
                    namesByDirectory[directory] = Set(existing.map(collisionKey))
                }

                let preferred = ScoreFilename.preferredName(originalName: request.originalName, score: request.score)
                var usedNames = namesByDirectory[directory] ?? []
                var attempts = 0

                // Normally the first name works. A file that appears after the folder was read makes the clone
                // fail with EEXIST, so pick the next name rather than replacing it.
                while true {
                    let name = ScoreFilename.uniqueName(preferred: preferred, usedNames: &usedNames)
                    let destination = directory.appendingPathComponent(name)
                    do {
                        _ = try copyOnWrite(from: request.sourceURL, to: destination)
                        namesByDirectory[directory] = usedNames
                        return ImageRenameResult(id: request.id, destinationURL: destination, errorDescription: nil)
                    } catch CopyError.destinationExists where attempts < 20 {
                        attempts += 1
                    }
                }
            } catch {
                return ImageRenameResult(id: request.id, destinationURL: nil, errorDescription: error.localizedDescription)
            }
        }
    }

    enum CopyError: LocalizedError {
        case destinationExists

        var errorDescription: String? {
            "A file with that name already exists, so the copy was not made."
        }
    }

    /// Copies `source` to `destination`, which must not exist. Returns `true` when the copy is a copy-on-write clone
    /// (no extra space used), `false` when it fell back to an ordinary copy. Pass `tryClone: false` to skip cloning.
    @discardableResult
    static func copyOnWrite(from source: URL, to destination: URL, tryClone: Bool = true) throws -> Bool {
        if tryClone {
            if clonefile(source.path, destination.path, 0) == 0 { return true }
            // clonefile never replaces an existing file; report that rather than falling back to a copy.
            if errno == EEXIST { throw CopyError.destinationExists }
            // Anything else (no APFS on this volume, or a different volume) means fall back to a normal copy.
        }

        // copyItem also refuses to overwrite, so a name taken in the meantime still fails safely.
        do {
            try FileManager.default.copyItem(at: source, to: destination)
        } catch let error as CocoaError where error.code == .fileWriteFileExists {
            throw CopyError.destinationExists
        }
        return false
    }

    private static func collisionKey(_ name: String) -> String {
        name.precomposedStringWithCanonicalMapping.lowercased()
    }
}
