import Foundation
import os

/// Timing and memory logging for the crop window and Find Trims.
///
/// Logs appear only in Debug builds, or in Release when the hidden default is on:
/// `defaults write io.github.big-shame-software.BestImage debugLogging -bool YES`
/// Signposts are always emitted (they cost almost nothing) and show up against Hangs in Instruments.
///
/// Identity rules: file paths are never logged in Release. Arguments that look like paths are shown as `<path>`.
enum Diagnostics {
    static let subsystem = "io.github.big-shame-software.BestImage"

    static let crop = Logger(subsystem: subsystem, category: "crop")
    static let analysis = Logger(subsystem: subsystem, category: "analysis")
    static let trim = Logger(subsystem: subsystem, category: "trim")
    static let ui = Logger(subsystem: subsystem, category: "ui")
    static let signposter = OSSignposter(subsystem: subsystem, category: "timing")

    static var isEnabled: Bool {
        #if DEBUG
        true
        #else
        UserDefaults.standard.bool(forKey: "debugLogging")
        #endif
    }

    private static let runCounter = OSAllocatedUnfairLock(initialState: 0)

    /// A number for one analysis or trim scan, so overlapping runs can be told apart in the log.
    static func nextRunID() -> Int {
        runCounter.withLock { value in
            value += 1
            return value
        }
    }

    /// Physical footprint of this process in MB: the figure Activity Monitor and `footprint` report.
    static func footprintMB() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { reboundPointer in
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), reboundPointer, &count)
            }
        }
        guard result == KERN_SUCCESS else { return -1 }
        return Double(info.phys_footprint) / 1_048_576
    }

    /// Replaces anything that looks like a path, so command lines can be logged in Release without identity leaks.
    static func redact(_ arguments: [String]) -> String {
        #if DEBUG
        return arguments.joined(separator: " ")
        #else
        return arguments.map { argument in
            argument.contains("/") ? "<path>" : argument
        }.joined(separator: " ")
        #endif
    }

    /// Runs `body`, and when logging is on, logs how long it took and the footprint before and after.
    /// The same span is a signpost interval, so it shows against Hangs in Instruments.
    @discardableResult
    static func step<T>(
        _ name: StaticString,
        _ logger: Logger,
        _ detail: @autoclosure () -> String = "",
        _ body: () throws -> T
    ) rethrows -> T {
        let signpostID = signposter.makeSignpostID()
        let interval = signposter.beginInterval(name, id: signpostID)
        let enabled = isEnabled
        let label = enabled ? "\(name) \(detail())" : ""
        let before = enabled ? footprintMB() : 0
        if enabled { logger.notice("\(label, privacy: .public): start, footprint \(before, format: .fixed(precision: 1)) MB") }
        let start = DispatchTime.now().uptimeNanoseconds
        defer {
            signposter.endInterval(name, interval)
            if enabled {
                let ms = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
                let after = footprintMB()
                logger.notice("\(label, privacy: .public): \(ms, format: .fixed(precision: 1)) ms, footprint \(before, format: .fixed(precision: 1)) → \(after, format: .fixed(precision: 1)) MB")
            }
        }
        return try body()
    }

    /// `step` for async work.
    @discardableResult
    static func stepAsync<T>(
        _ name: StaticString,
        _ logger: Logger,
        _ detail: @autoclosure () -> String = "",
        _ body: () async throws -> T
    ) async rethrows -> T {
        let signpostID = signposter.makeSignpostID()
        let interval = signposter.beginInterval(name, id: signpostID)
        let enabled = isEnabled
        let label = enabled ? "\(name) \(detail())" : ""
        let before = enabled ? footprintMB() : 0
        if enabled { logger.notice("\(label, privacy: .public): start, footprint \(before, format: .fixed(precision: 1)) MB") }
        let start = DispatchTime.now().uptimeNanoseconds
        defer {
            signposter.endInterval(name, interval)
            if enabled {
                let ms = Double(DispatchTime.now().uptimeNanoseconds - start) / 1_000_000
                let after = footprintMB()
                logger.notice("\(label, privacy: .public): \(ms, format: .fixed(precision: 1)) ms, footprint \(before, format: .fixed(precision: 1)) → \(after, format: .fixed(precision: 1)) MB")
            }
        }
        return try await body()
    }

    /// Starts the main-thread stall watchdog (once), in Debug and `debugLogging` builds only.
    static func startWatchdog() {
        guard isEnabled else { return }
        MainThreadWatchdog.shared.start()
    }

    /// A plain log line, only when logging is on.
    static func log(_ logger: Logger, _ message: @autoclosure () -> String) {
        guard isEnabled else { return }
        let text = message()
        logger.notice("\(text, privacy: .public)")
    }
}

/// Pings the main queue every 250 ms from a background timer. When a reply is more than 500 ms late it logs
/// "main thread blocked N ms" at `.error`, so a freeze says when it happened even in code that isn't instrumented.
final class MainThreadWatchdog: @unchecked Sendable {
    static let shared = MainThreadWatchdog()

    private let queue = DispatchQueue(label: "watchdog", qos: .utility)
    private let lock = NSLock()
    private var timer: DispatchSourceTimer?
    private var pingSentAt: UInt64?
    private var reported = false

    func start() {
        lock.lock()
        defer { lock.unlock() }
        guard timer == nil else { return }
        let source = DispatchSource.makeTimerSource(queue: queue)
        source.schedule(deadline: .now() + 0.25, repeating: 0.25)
        source.setEventHandler { [weak self] in self?.tick() }
        timer = source
        source.resume()
    }

    private func tick() {
        let now = DispatchTime.now().uptimeNanoseconds
        lock.lock()
        let sent = pingSentAt
        if sent == nil { pingSentAt = now }
        let late = sent.map { Double(now - $0) / 1_000_000 }
        let shouldReport = (late ?? 0) > 500
        lock.unlock()

        if let late, shouldReport {
            let footprint = Diagnostics.footprintMB()
            Diagnostics.ui.error("main thread blocked \(Int(late)) ms, footprint \(footprint, format: .fixed(precision: 0)) MB")
        }
        if sent == nil {
            DispatchQueue.main.async { [weak self] in
                guard let self else { return }
                self.lock.lock()
                self.pingSentAt = nil
                self.lock.unlock()
            }
        }
    }
}
