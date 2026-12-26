import UIKit
import XCTest

/// LAB (accessibility-voiceover-lab, Dec 26, 2026): never merged. Turns on the simulator's VoiceOver with its caption panel, walks through each screen of the app with VoiceOver's own keys, Control and Option with an arrow, and then uses the app's controls with them. Each picture shows the cursor and, in the panel, what VoiceOver says.
final class VoiceOverTests: XCTestCase {
    private let environment = ProcessInfo.processInfo.environment
    private var out: URL { environment["LAB_OUT"].map { URL(filePath: $0) } ?? .temporaryDirectory }
    private var appName: String { environment["LAB_APP"] ?? "Ammy" }
    /// What the files' names start with, such as AmmyReleased for the version that people have.
    private var tag: String { environment["LAB_TAG"] ?? appName }
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    private var lines: [String] = []

    override func setUp() { continueAfterFailure = true }

    private func log(_ line: String) {
        print("[voiceover] \(line)")
        lines.append(Date.now.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)) + " " + line)
        try? lines.joined(separator: "\n").write(to: out.appending(path: "voiceover-\(tag).txt"), atomically: true, encoding: .utf8)
    }

    @MainActor
    @discardableResult
    private func picture(_ name: String) -> Data {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try? png.write(to: out.appending(path: "\(tag)-\(name).png"))
        return png
    }

    @MainActor
    private func open(_ arguments: [String], wait: TimeInterval) -> XCUIApplication {
        let app = XCUIApplication(bundleIdentifier: "com.local." + appName.lowercased())
        app.terminate()
        app.launchArguments = arguments
        app.launch()
        Thread.sleep(forTimeInterval: wait)
        answerSystem()
        return app
    }

    /// iOS's questions, such as the one about notifications, cover the app until they're answered.
    @MainActor
    private func answerSystem() {
        for _ in 0..<3 {
            let allow = springboard.alerts.firstMatch.buttons["Allow"].firstMatch
            guard allow.waitForExistence(timeout: 2) else { return }
            log("iOS asks: \(springboard.alerts.firstMatch.label)")
            allow.tap()
            Thread.sleep(forTimeInterval: 1)
            if allow.exists { allow.doubleTap() }
            Thread.sleep(forTimeInterval: 2)
        }
    }

    @MainActor
    private func key(_ key: XCUIKeyboardKey, _ more: XCUIElement.KeyModifierFlags = [], in app: XCUIApplication) {
        app.typeKey(key, modifierFlags: [.control, .option, more])
        Thread.sleep(forTimeInterval: 1.8)
    }

    /// VoiceOver can say that it runs and still have no cursor. Two moves in a row have to change the picture.
    @MainActor
    private func startVoiceOver() -> Bool {
        for attempt in 1...4 {
            let host = XCUIApplication()
            host.launchArguments = ["-voiceover", out.appending(path: "voiceover-settings.txt").path()] + (attempt > 1 ? ["-again", "YES"] : [])
            host.launch()
            Thread.sleep(forTimeInterval: 10)
            let app = open([], wait: 6)
            var pictures = [picture("start-\(attempt)-0")]
            for step in 1...2 { key(.rightArrow, in: app); pictures.append(picture("start-\(attempt)-\(step)")) }
            let works = pictures[0] != pictures[1] && pictures[1] != pictures[2]
            log("attempt \(attempt): VoiceOver runs \(UIAccessibility.isVoiceOverRunning), its cursor moves \(works)")
            if works { return true }
        }
        return false
    }

    @MainActor
    private func walk(_ app: XCUIApplication, _ screen: String, steps: Int) {
        try? app.debugDescription.write(to: out.appending(path: "\(tag)-\(screen)__tree.txt"), atomically: true, encoding: .utf8)
        var last = picture("\(screen)-00")
        for step in 1...steps {
            key(.rightArrow, in: app)
            let now = picture(String(format: "%@-%02d", screen, step))
            if now == last { log("\(screen): the cursor stayed at step \(step)"); break }
            last = now
        }
        log("\(screen): walked")
    }

    /// Puts the cursor on an element, as one tap does with VoiceOver on.
    @MainActor
    private func select(_ element: XCUIElement, _ name: String) -> Bool {
        guard element.waitForExistence(timeout: 5) else { log("no \(name)"); return false }
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        Thread.sleep(forTimeInterval: 1.6)
        return true
    }

    /// Presses the element that has the cursor with a double tap. The space bar with Control and Option scrolls the page here.
    @MainActor
    private func activate(_ element: XCUIElement, _ name: String, in app: XCUIApplication) {
        guard select(element, name) else { return }
        picture("use-\(name)-1")
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).doubleTap()
        Thread.sleep(forTimeInterval: 2)
        picture("use-\(name)-2")
        log("pressed \(name)")
    }

    @MainActor
    func testWalk() {
        guard startVoiceOver() else { log("VoiceOver has no cursor"); return }
        switch tag {
        case "Ammy": ammy()
        case "AmmyReleased": released()
        case "Nuzzle": nuzzle()
        default: albums()
        }
        log("done")
    }

    @MainActor
    private func ammy() {
        let app = open(["-relay_endpoint", "https://\(environment["LAB_HOST"] ?? "")/now-playing", "-demoStoreID", environment["LAB_SONG"] ?? "", "-ShareLog", "NO"], wait: 15)
        walk(app, "main", steps: 14)
        activate(app.buttons["History"].firstMatch, "History", in: app)
        walk(app, "history", steps: 5)
        activate(app.navigationBars.buttons.firstMatch, "Back", in: app)
        activate(app.buttons["Start"].firstMatch, "Start", in: app)
        Thread.sleep(forTimeInterval: 5)
        log("after Start: a Stop button \(app.buttons["Stop"].exists), a Start button \(app.buttons["Start"].exists)")
        walk(app, "running", steps: 14)
        activate(app.buttons["Stop"].firstMatch, "Stop", in: app)
        Thread.sleep(forTimeInterval: 3)
        log("after Stop: a Stop button \(app.buttons["Stop"].exists), a Start button \(app.buttons["Start"].exists)")
        activate(app.textFields["URL"].firstMatch, "URL", in: app)
        log("the keyboard is up: \(app.keyboards.firstMatch.exists)")
        walk(app, "editing", steps: 8)
    }

    /// The version that people have, for the invisible period beside the buttons.
    @MainActor
    private func released() {
        walk(open([], wait: 6), "analytics", steps: 7)
        walk(open(["-relay_endpoint", "https://\(environment["LAB_HOST"] ?? "")/now-playing", "-demoStoreID", environment["LAB_SONG"] ?? "", "-ShareLog", "NO"], wait: 12), "main", steps: 14)
    }

    @MainActor
    private func nuzzle() {
        let app = open(["-demo", "-ShareLog", "NO"], wait: 8)
        let slider = app.sliders.firstMatch
        if select(slider, "the slider") {
            picture("use-slider-0")
            log("slider: \(slider.value ?? "")")
            key(.upArrow, in: app)
            picture("use-slider-1")
            log("slider after Up: \(slider.value ?? "")")
            key(.upArrow, .command, in: app)
            picture("use-slider-2")
            log("slider after Command and Up: \(slider.value ?? "")")
        }
        let pulse = app.buttons["Pulse"].firstMatch
        activate(pulse, "Pulse", in: app)
        log("Pulse is selected: \(pulse.isSelected)")
        activate(app.buttons["Stop"].firstMatch, "Stop", in: app)
        log("slider after Stop: \(slider.exists ? slider.value ?? "" : "gone")")
        let linked = app.switches["Linked Motors"].firstMatch
        activate(linked, "Linked-Motors", in: app)
        log("Linked Motors: \(linked.value ?? "")")
        walk(app, "unlinked", steps: 18)
        activate(app.buttons["Log"].firstMatch, "Log", in: app)
        walk(app, "log", steps: 6)
    }

    @MainActor
    private func albums() {
        let app = open(["-demoAlbumIDs", environment["LAB_ALBUMS"] ?? "", "-ShareLog", "NO"], wait: 15)
        activate(app.buttons["Add Album"].firstMatch, "Add-Album", in: app)
        walk(app, "add-album", steps: 8)
        activate(app.buttons["Close"].firstMatch, "Close", in: app)
        activate(app.buttons["More"].firstMatch, "More", in: app)
        walk(app, "more", steps: 8)
        let again = open(["-demoAlbumIDs", environment["LAB_ALBUMS"] ?? "", "-ShareLog", "NO"], wait: 12)
        let album = again.buttons.matching(NSPredicate(format: "label CONTAINS 'OCTANE'")).firstMatch
        if select(album, "an album") {
            again.typeKey("m", modifierFlags: [.control, .option, .shift])
            Thread.sleep(forTimeInterval: 2.5)
            walk(again, "card", steps: 8)
        }
    }
}
