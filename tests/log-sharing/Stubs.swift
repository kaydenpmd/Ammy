import Foundation

// What LogSharing.swift needs from an app's own files, for the tests on Linux.

/// The app's own log. The tests keep its lines to check what each try wrote.
enum LogFile {
    nonisolated(unsafe) static var lines: [String] = []
    private static let lock = NSLock()

    static func writeUnshared(_ text: String) {
        lock.lock()
        lines.append(text)
        lock.unlock()
        print("    log: \(text)")
    }

    static var written: [String] {
        lock.lock()
        defer { lock.unlock() }
        return lines
    }
}

extension LogSharing {
    static let app = App(
        name: "Ammy",
        address: "ammy/ios",
        asksFirst: false,
        text: "To help improve Ammy, this version automatically shares its log with the developer.",
        numbersItsCopy: true,
        folder: { URL(fileURLWithPath: ProcessInfo.processInfo.environment["LOG_TEST_DIR"] ?? NSTemporaryDirectory()) },
        defaultsSuite: { nil }
    )
}

extension DateFormatter {
    /// Ammy's LogFile.swift has the same.
    convenience init(fixedFormat: String) {
        self.init()
        locale = Locale(identifier: "en_US_POSIX")
        dateFormat = fixedFormat
    }
}
