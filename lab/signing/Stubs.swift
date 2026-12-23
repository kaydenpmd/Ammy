import Foundation

/// Stands in for the apps' LogFile and keeps what was written.
enum LogFile {
    static var lines: [String] = []

    static func write(_ text: String, at date: Date = Date()) {
        lines.append(text)
        print("log: \(text)")
    }
}

/// The apps' own, from LogFile.swift.
extension DateFormatter {
    convenience init(fixedFormat: String) {
        self.init()
        locale = Locale(identifier: "en_US_POSIX")
        dateFormat = fixedFormat
    }
}
