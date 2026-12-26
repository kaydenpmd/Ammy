import UIKit
import XCTest

/// LAB (accessibility-lab-2, Dec 26, 2026): never merged. Turns on the simulator's VoiceOver with its caption panel, and goes through each screen one swipe to the right at a time, as a person using VoiceOver does. Each picture shows VoiceOver's cursor and, in the panel, what it says.
final class VoiceOverTests: XCTestCase {
    private let environment = ProcessInfo.processInfo.environment
    private var out: URL { environment["LAB_OUT"].map { URL(filePath: $0) } ?? .temporaryDirectory }
    private var appName: String { environment["LAB_APP"] ?? "Ammy" }
    private var lines: [String] = []

    override func setUp() { continueAfterFailure = true }

    private func log(_ line: String) {
        print("[voiceover] \(line)")
        lines.append(Date.now.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)) + " " + line)
        try? lines.joined(separator: "\n").write(to: out.appending(path: "voiceover-log.txt"), atomically: true, encoding: .utf8)
    }

    @MainActor
    private func walk(_ app: XCUIApplication, _ screen: String, steps: Int) {
        var last = Data()
        for step in 0...steps {
            let picture = XCUIScreen.main.screenshot().pngRepresentation
            try? picture.write(to: out.appending(path: String(format: "voiceover-%@-%02d.png", screen, step)))
            if picture == last { log("\(screen): the picture didn't change at step \(step)"); break }
            last = picture
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.3)).press(forDuration: 0.01, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.3)), withVelocity: .fast, thenHoldForDuration: 0)
            Thread.sleep(forTimeInterval: 1.2)
        }
        log("\(screen): done")
    }

    @MainActor
    func testWalk() {
        let host = XCUIApplication()
        host.launchArguments = ["-voiceover", out.appending(path: "voiceover-settings.txt").path()]
        host.launch()
        Thread.sleep(forTimeInterval: 6)
        log("VoiceOver runs: \(UIAccessibility.isVoiceOverRunning)")
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: out.appending(path: "voiceover-host.png"))
        let app = XCUIApplication(bundleIdentifier: "com.local." + appName.lowercased())
        app.launchArguments = []
        app.launch()
        Thread.sleep(forTimeInterval: 6)
        walk(app, "analytics", steps: 6)
        app.terminate()
        app.launchArguments = switch appName {
        case "Ammy": ["-relay_endpoint", "https://\(environment["LAB_HOST"] ?? "")/now-playing", "-demoStoreID", environment["LAB_SONG"] ?? "", "-ShareLog", "NO"]
        case "Albums": ["-demoAlbumIDs", environment["LAB_ALBUMS"] ?? "", "-ShareLog", "NO"]
        default: ["-demo", "-ShareLog", "NO"]
        }
        app.launch()
        Thread.sleep(forTimeInterval: 15)
        walk(app, "main", steps: 22)
        app.terminate()
        guard appName == "Albums" else { return }
        // A double tap anywhere presses what VoiceOver's cursor is on. Add Album is the bar's second button.
        app.launch()
        Thread.sleep(forTimeInterval: 6)
        for step in 1...3 {
            if app.textFields.firstMatch.exists { break }
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.3)).press(forDuration: 0.01, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.75, dy: 0.3)), withVelocity: .fast, thenHoldForDuration: 0)
            Thread.sleep(forTimeInterval: 1)
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).doubleTap()
            Thread.sleep(forTimeInterval: 2.5)
            log("after \(step) swipes and a double tap the sheet is open: \(app.textFields.firstMatch.exists)")
        }
        walk(app, "add-album", steps: 7)
    }
}
