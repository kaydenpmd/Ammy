import Darwin
import Foundation
import os
import UIKit

/// Everything the phone knows about its own condition at the moment of a push,
/// bundled into the `diag` object the relay records.
///
/// The relay sees only silence, and silence has two causes: iOS killed the app,
/// or the app was alive and could not reach the relay. It also cannot see *why*
/// a kill happened. These fields exist to answer both questions after the fact,
/// because by the time anyone notices the app is gone there is nothing left
/// running to ask.
///
/// The push counters below are what separate those two causes, and they only
/// help when the phone comes back. A push that fails never arrives, so the
/// evidence has to survive the outage and be sent in the first push that
/// gets through.
///
/// The two that decide it, most of the time:
///
///   - `engine_running` false while `running` is true means the keepalive is
///     dead and the app is about to be suspended. Expect death within the hour.
///   - `mem_mb` climbing before a death means iOS reclaimed the app under
///     memory pressure (jetsam), which is a different bug and is not
///     fixed by anything in `KeepAlive`.
///
/// `device_uptime_s` is here because it dates the last reboot precisely. This
/// bug was first blamed on a phone restart; that claim is now checkable rather
/// than remembered.
struct PushDiagnostics: Sendable {
    var keepAlive: KeepAliveDiagnostics
    var appState: String
    /// Seconds of background execution iOS says are left, or -1 when the app is
    /// in the foreground and the question is meaningless.
    var backgroundTimeRemaining: Double
    var memoryMB: Double
    /// Headroom before iOS kills the app, and the lowest that headroom has been
    /// since launch. The current reading can recover before a push goes out; the
    /// low-water mark is what survives to describe the memory pressure.
    var availableMemoryMB: Double
    var lowestAvailableMemoryMB: Double
    var memoryWarnings: Int
    var lowPowerMode: Bool
    var thermalState: String
    var appUptime: TimeInterval
    var deviceUptime: TimeInterval
    /// Pushes that have failed back to back, and the total this launch.
    ///
    /// A death line always shows zero, and that is not a bug. The last push to
    /// arrive is by definition one that worked. These are useful on the
    /// *recovering* push after a silence. If it reports forty minutes of
    /// consecutive failures, the app was alive and trying for those forty
    /// minutes, so the silence was the path, not a kill. Nothing else the
    /// phone can send distinguishes those two.
    var consecutivePushFailures: Int
    var totalPushFailures: Int
    /// Seconds since a push last got through, or 0 when the last one did.
    var secondsOffline: Double
    /// The previous process's last keepalive journal lines and its last health
    /// stamp (`KeepAliveJournal`). Sent until a push gets through, then
    /// dropped. They are one process's account of how the one before it ended, which
    /// nothing else can give, since a suspended or killed app reports nothing.
    var previousTail: [String]?
    var previousAlive: String?
    /// When iOS stops opening this copy, from its provisioning profile
    /// (`SigningExpiry`). Nil where there is none, as in the simulator, and
    /// then left out of the push. Issun logs each new date.
    var signingExpires: Date?

    var dictionary: [String: Any] {
        var d = keepAlive.dictionary
        d["app_state"] = appState
        d["mem_mb"] = Int(memoryMB.rounded())
        d["mem_avail_mb"] = Int(availableMemoryMB.rounded())
        d["mem_avail_min_mb"] = Int(lowestAvailableMemoryMB.rounded())
        d["mem_warnings"] = memoryWarnings
        d["low_power"] = lowPowerMode
        d["thermal"] = thermalState
        d["app_uptime_s"] = Int(appUptime)
        d["device_uptime_s"] = Int(deviceUptime)
        d["push_fails"] = consecutivePushFailures
        d["push_fails_total"] = totalPushFailures
        // Omitted entirely while healthy, so its presence in a log is itself
        // the signal rather than something to be read past.
        if secondsOffline > 0 {
            d["offline_s"] = Int(secondsOffline)
        }
        if backgroundTimeRemaining >= 0 {
            d["bg_secs_left"] = Int(backgroundTimeRemaining)
        }
        if let previousTail { d["prev_tail"] = previousTail }
        if let previousAlive { d["prev_alive"] = previousAlive }
        // In UTC, as "2026-12-30T01:53:12Z", the form of the journal's stamps.
        if let signingExpires { d["signing_expires"] = signingExpires.formatted(.iso8601) }
        return d
    }
}

enum DeviceDiagnostics {

    /// Process start. `ProcessInfo.systemUptime` measures the device; this
    /// measures the app, and the difference between them is how you tell a
    /// relaunch from a reboot.
    static let launchedAt = Date()

    /// Count of memory warnings this launch, and the observer that maintains
    /// it. Statics, so both reset when the process does, which is what makes
    /// them comparable with `appUptime` on a death line.
    private static var memoryWarnings = 0
    private static var lowestAvailable = Double.greatestFiniteMagnitude
    private static var warningObserver: NSObjectProtocol?

    /// Push outcomes, statics for the same reason as the warning count. They
    /// reset when the process does, which is what makes them comparable with
    /// `appUptime` on a death line.
    private static var consecutivePushFailures = 0
    private static var totalPushFailures = 0
    private static var lastPushSuccessAt: Date?

    /// The previous process's journal tail, until a push with it gets through.
    private static var previousRunPending = KeepAliveJournal.previousRun

    /// Starts the launch clock and the memory warning count, from AmmyApp's
    /// init. A static is set the first time something reads it, and before
    /// this the first read was the first push's snapshot. `appUptime` then
    /// counted from that push and not from the launch, and a memory warning
    /// before it went uncounted.
    @MainActor
    static func start() {
        _ = launchedAt
        observeMemoryWarningsIfNeeded()
    }

    /// Record what happened to a push. Called after every attempt, so the next
    /// snapshot describes what has actually been happening rather than what the
    /// app assumes.
    ///
    /// Deliberately not called for the goodbye push in `stop()`. Stopping on
    /// purpose is not a failure, and counting it as one would put a phantom
    /// outage in front of every clean shutdown.
    @MainActor
    static func recordPush(ok: Bool) {
        if ok {
            consecutivePushFailures = 0
            lastPushSuccessAt = Date()
            previousRunPending = nil
        } else {
            consecutivePushFailures += 1
            totalPushFailures += 1
        }
    }

    @MainActor
    private static func observeMemoryWarningsIfNeeded() {
        guard warningObserver == nil else { return }
        warningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil, queue: .main
        ) { _ in
            memoryWarnings += 1
            LogFile.write("[app] memory warning, \(memoryWarnings) this launch, \(Int(availableMemoryMB())) MB left")
        }
    }

    /// The app's state in ScenePhase's words, as each push sends it. The
    /// Shortcuts action in StartSendingIntent.swift logs it too.
    @MainActor
    static var appState: String {
        switch UIApplication.shared.applicationState {
        case .active:     return "active"
        case .inactive:   return "inactive"
        case .background: return "background"
        @unknown default: return "unknown"
        }
    }

    @MainActor
    static func snapshot(keepAlive: KeepAliveDiagnostics) -> PushDiagnostics {
        let available = availableMemoryMB()
        if available >= 0 {
            lowestAvailable = min(lowestAvailable, available)
        }

        // Measured from the last success, or from launch if there has never
        // been one. An app that has never reached the relay is offline for its
        // whole life, not for zero seconds.
        let offline: TimeInterval = consecutivePushFailures > 0
            ? Date().timeIntervalSince(lastPushSuccessAt ?? launchedAt)
            : 0

        // Returns .greatestFiniteMagnitude whenever the app is not actually
        // running down a background task, which is most of the time. Report
        // that as "not applicable" rather than as an absurd number.
        let remaining = UIApplication.shared.backgroundTimeRemaining
        let bg = (remaining.isFinite && remaining < 100_000) ? remaining : -1

        let thermal: String
        switch ProcessInfo.processInfo.thermalState {
        case .nominal:    thermal = "nominal"
        case .fair:       thermal = "fair"
        case .serious:    thermal = "serious"
        case .critical:   thermal = "critical"
        @unknown default: thermal = "unknown"
        }

        return PushDiagnostics(
            keepAlive: keepAlive,
            appState: appState,
            backgroundTimeRemaining: bg,
            memoryMB: memoryFootprintMB(),
            availableMemoryMB: available,
            lowestAvailableMemoryMB: lowestAvailable == .greatestFiniteMagnitude
                ? -1 : lowestAvailable,
            memoryWarnings: memoryWarnings,
            lowPowerMode: ProcessInfo.processInfo.isLowPowerModeEnabled,
            thermalState: thermal,
            appUptime: Date().timeIntervalSince(launchedAt),
            deviceUptime: ProcessInfo.processInfo.systemUptime,
            consecutivePushFailures: consecutivePushFailures,
            totalPushFailures: totalPushFailures,
            secondsOffline: offline,
            previousTail: previousRunPending?.tail,
            previousAlive: previousRunPending?.lastAlive,
            signingExpires: SigningExpiry.date
        )
    }

    /// How much more the app may allocate before iOS terminates it.
    ///
    /// This is the number the footprint alone cannot give you. Ammy using
    /// 19MB says nothing about whether it is about to be killed, because jetsam decides
    /// by system-wide pressure and priority band, not by how small the victim
    /// is. If this figure drops sharply in the minutes before a death, the cause is
    /// memory pressure from everything *else* running. If it stays comfortable,
    /// the app was killed for some other reason and we can stop guessing at
    /// memory.
    ///
    /// Returns -1 rather than 0 when unavailable, so "unknown" stays
    /// distinguishable from "nothing left".
    static func availableMemoryMB() -> Double {
        let bytes = os_proc_available_memory()
        guard bytes > 0 else { return -1 }
        return Double(bytes) / (1024 * 1024)
    }

    /// Physical footprint in MB, the number iOS actually uses when deciding
    /// what to reclaim. `phys_footprint`, not `resident_size`. The latter reads
    /// high and does not match what jetsam measures.
    ///
    /// Returns -1 rather than 0 on failure, so a broken read is distinguishable
    /// from an app using no memory.
    static func memoryFootprintMB() -> Double {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size
        )
        let result: kern_return_t = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), rebound, &count)
            }
        }
        guard result == KERN_SUCCESS else { return -1 }
        return Double(info.phys_footprint) / (1024 * 1024)
    }
}

extension Date {
    /// Whole milliseconds from this moment to now, for the timings in the log
    /// file.
    var millisecondsAgo: Int { Int(-timeIntervalSinceNow * 1000) }
}
