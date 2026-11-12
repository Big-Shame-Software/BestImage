import Darwin
import Foundation
import Testing
@testable import BestImage

private func makeFolder(in parent: URL = FileManager.default.temporaryDirectory) throws -> URL {
    let folder = parent.appendingPathComponent("bestimage-copy-tests-\(UUID().uuidString)", isDirectory: true)
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder
}

private func write(_ name: String, contents: String, in folder: URL) throws -> URL {
    let url = folder.appendingPathComponent(name)
    try contents.write(to: url, atomically: true, encoding: .utf8)
    return url
}

private func text(_ url: URL) throws -> String {
    try String(contentsOf: url, encoding: .utf8)
}

private func names(in folder: URL) throws -> [String] {
    try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
}

/// The file system type (for example "apfs") of the volume holding `url`.
private func filesystemType(of url: URL) -> String? {
    var info = statfs()
    guard statfs(url.path, &info) == 0 else { return nil }
    return withUnsafeBytes(of: info.f_fstypename) { raw in
        String(cString: raw.bindMemory(to: CChar.self).baseAddress!)
    }
}

private let tempIsAPFS: Bool = filesystemType(of: FileManager.default.temporaryDirectory) == "apfs"

/// A writable mounted volume that is not APFS (a USB stick, a disk image, a network share), if one is mounted.
private func nonAPFSVolume() -> URL? {
    let volumes = (try? FileManager.default.contentsOfDirectory(
        at: URL(fileURLWithPath: "/Volumes", isDirectory: true),
        includingPropertiesForKeys: nil
    )) ?? []
    return volumes.first { volume in
        guard let type = filesystemType(of: volume), type != "apfs" else { return false }
        return FileManager.default.isWritableFile(atPath: volume.path)
    }
}

struct ScoreCopierTests {
    @Test(.enabled(if: tempIsAPFS))
    func cloneOnAPFSLeavesOriginalAndCopyWithSameContents() throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let original = try write("photo.jpg", contents: "pixels", in: folder)
        let destination = folder.appendingPathComponent("copy.jpg")

        let cloned = try ScoreCopier.copyOnWrite(from: original, to: destination)

        #expect(cloned)
        #expect(try text(destination) == "pixels")
        #expect(try text(original) == "pixels")
        #expect(try names(in: folder) == ["copy.jpg", "photo.jpg"])
    }

    @Test func fallsBackToNormalCopyWhenCloningIsSkipped() throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let original = try write("photo.jpg", contents: "pixels", in: folder)
        let destination = folder.appendingPathComponent("copy.jpg")

        let cloned = try ScoreCopier.copyOnWrite(from: original, to: destination, tryClone: false)

        #expect(!cloned)
        #expect(try text(destination) == "pixels")
        #expect(try text(original) == "pixels")
    }

    @Test(.enabled(if: nonAPFSVolume() != nil))
    func fallsBackOnANonAPFSVolume() throws {
        let volume = try #require(nonAPFSVolume())
        let folder = try makeFolder(in: volume)
        defer { try? FileManager.default.removeItem(at: folder) }
        let original = try write("photo.jpg", contents: "pixels", in: FileManager.default.temporaryDirectory)
        defer { try? FileManager.default.removeItem(at: original) }
        let destination = folder.appendingPathComponent("copy.jpg")

        // Cloning across volumes is refused, so this must succeed through the ordinary copy.
        let cloned = try ScoreCopier.copyOnWrite(from: original, to: destination)

        #expect(!cloned)
        #expect(try text(destination) == "pixels")
        #expect(try text(original) == "pixels")
    }

    @Test func copyIsNamedWithScoreAndLeavesOriginalAlone() throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        let original = try write("photo.jpg", contents: "A", in: folder)

        let results = ScoreCopier.copy([
            ImageRenameRequest(id: UUID(), sourceURL: original, originalName: "photo.jpg", score: 0.5)
        ], location: .nextToOriginal, folder: nil)

        #expect(results[0].errorDescription == nil)
        #expect(try names(in: folder) == ["1.500_score+0.500__photo.jpg", "photo.jpg"])
        #expect(try text(original) == "A")
        #expect(try text(#require(results[0].destinationURL)) == "A")
    }

    @Test func copiesNeverCollideWithEachOtherOrExistingFiles() throws {
        let folder = try makeFolder()
        defer { try? FileManager.default.removeItem(at: folder) }
        _ = try write("1.500_score+0.500__photo.jpg", contents: "existing", in: folder)
        let first = try write("photo.jpg", contents: "first", in: folder)
        let second = try write("photo2.jpg", contents: "second", in: folder)

        let results = ScoreCopier.copy([
            ImageRenameRequest(id: UUID(), sourceURL: first, originalName: "photo.jpg", score: 0.5),
            ImageRenameRequest(id: UUID(), sourceURL: second, originalName: "photo.jpg", score: 0.5),
        ], location: .nextToOriginal, folder: nil)

        #expect(results.allSatisfy { $0.errorDescription == nil })
        let destinations = Set(results.compactMap { $0.destinationURL?.lastPathComponent })
        #expect(destinations == ["1.500_score+0.500__photo__2.jpg", "1.500_score+0.500__photo__3.jpg"])
        #expect(try text(folder.appendingPathComponent("1.500_score+0.500__photo.jpg")) == "existing")
        #expect(try text(first) == "first")
        #expect(try text(second) == "second")
    }

    @Test func copyIntoChosenFolderUsesThatFolder() throws {
        let source = try makeFolder()
        let chosen = try makeFolder()
        defer {
            try? FileManager.default.removeItem(at: source)
            try? FileManager.default.removeItem(at: chosen)
        }
        let original = try write("photo.jpg", contents: "A", in: source)

        let results = ScoreCopier.copy([
            ImageRenameRequest(id: UUID(), sourceURL: original, originalName: "photo.jpg", score: 0.25)
        ], location: .folder, folder: chosen)

        #expect(results[0].errorDescription == nil)
        #expect(try names(in: chosen) == ["1.250_score+0.250__photo.jpg"])
        #expect(try names(in: source) == ["photo.jpg"])
    }

    @Test func missingChosenFolderFailsWithoutCopying() throws {
        let source = try makeFolder()
        defer { try? FileManager.default.removeItem(at: source) }
        let original = try write("photo.jpg", contents: "A", in: source)
        let missing = source.appendingPathComponent("not-there", isDirectory: true)

        let results = ScoreCopier.copy([
            ImageRenameRequest(id: UUID(), sourceURL: original, originalName: "photo.jpg", score: 0.25)
        ], location: .folder, folder: missing)

        #expect(results[0].destinationURL == nil)
        #expect(results[0].errorDescription != nil)
        #expect(try names(in: source) == ["photo.jpg"])
    }
}
