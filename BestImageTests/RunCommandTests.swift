import Foundation
import Testing
@testable import BestImage

/// `runCommand` reads stdout and stderr together, so a tool that fills a pipe can't hang it, and cancelling the task
/// terminates the process.
struct RunCommandTests {
    private func script(_ body: String) throws -> URL {
        let folder = FileManager.default.temporaryDirectory
            .appendingPathComponent("bestimage-command-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent("tool.sh")
        try ("#!/bin/sh\n" + body + "\n").write(to: url, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
        return url
    }

    /// Runs `body` but gives up after `seconds`, so a deadlock fails the test instead of hanging it.
    private func withinTime<T: Sendable>(_ seconds: Double, _ body: @escaping @Sendable () async throws -> T) async -> T? {
        await withTaskGroup(of: T?.self) { group in
            group.addTask { try? await body() }
            group.addTask {
                try? await Task.sleep(for: .seconds(seconds))
                return nil
            }
            let first = await group.next() ?? nil
            group.cancelAll()
            return first
        }
    }

    @Test func manyMegabytesOnStderrDoNotBlockTheTool() async throws {
        // 300 KB to stderr first (more than a 64 KB pipe holds), then a line to stdout.
        let tool = try script("head -c 300000 /dev/zero | tr '\\0' 'x' >&2\necho finished")
        let result = await withinTime(20) { try await runCommand(tool.path, []) }
        let unwrapped = try #require(result, "runCommand hung")
        #expect(unwrapped.exitCode == 0)
        #expect(unwrapped.stdout.contains("finished"))
        #expect(unwrapped.stderr.count == 300_000)
    }

    @Test func manyMegabytesOnStdoutAreCollected() async throws {
        let tool = try script("head -c 500000 /dev/zero | tr '\\0' 'y'")
        let result = await withinTime(20) { try await runCommand(tool.path, []) }
        let unwrapped = try #require(result, "runCommand hung")
        #expect(unwrapped.stdout.count == 500_000)
    }

    @Test func aFailingToolThrowsWithItsStderr() async throws {
        let tool = try script("echo boom >&2\nexit 3")
        do {
            _ = try await runCommand(tool.path, [])
            Issue.record("expected a failure")
        } catch let CommandError.failed(_, stderr, exitCode) {
            #expect(exitCode == 3)
            #expect(stderr.contains("boom"))
        }
    }

    @Test func cancellingTheTaskTerminatesTheProcess() async throws {
        let marker = FileManager.default.temporaryDirectory.appendingPathComponent("bestimage-marker-\(UUID().uuidString)")
        // Writes a marker as soon as it starts, then sleeps far longer than the test.
        let tool = try script("echo started > '\(marker.path)'\nexec sleep 60")
        let start = Date()
        let task = Task { try await runCommand(tool.path, []) }
        while !FileManager.default.fileExists(atPath: marker.path), Date().timeIntervalSince(start) < 10 {
            try await Task.sleep(for: .milliseconds(20))
        }
        task.cancel()
        do {
            _ = try await task.value
            Issue.record("expected cancellation")
        } catch is CancellationError {
            // expected
        }
        #expect(Date().timeIntervalSince(start) < 10, "cancelling took too long")
    }
}
