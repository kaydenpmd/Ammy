import UIKit
import XCTest

/// LAB (accessibility-voiceover-lab, Dec 26, 2026): never merged. Moves VoiceOver through each screen of the app with XCTest's own VoiceOver service, which is new in iOS 27, and writes down what VoiceOver says. It then uses the app's controls as a person does with VoiceOver on: one tap selects, and a double tap presses.
final class VoiceOverTests: XCTestCase {
    private let environment = ProcessInfo.processInfo.environment
    private var out: URL { environment["LAB_OUT"].map { URL(filePath: $0) } ?? .temporaryDirectory }
    private var appName: String { environment["LAB_APP"] ?? "Ammy" }
    /// What the files' names start with, such as AmmyReleased for the version that people have.
    private var tag: String { environment["LAB_TAG"] ?? appName }
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
    private var lines: [String] = []
    /// True when XCTest's service can't start VoiceOver. Then VoiceOver's own keys move the cursor, and only the caption panel in the pictures has the words.
    private var usesKeys = false

    @MainActor
    private var voice: XCUIVoiceOverService { XCUIDevice.shared.voiceOverService }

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

    /// The arguments that open the app's main screen without the App Analytics page and without the person's own data.
    private var mainScreen: [String] {
        let arguments: [String] = switch appName {
        case "Ammy": ["-relay_endpoint", "https://\(environment["LAB_HOST"] ?? "")/now-playing", "-demoStoreID", environment["LAB_SONG"] ?? ""]
        case "Albums": ["-demoAlbumIDs", environment["LAB_ALBUMS"] ?? ""]
        default: ["-demo"]
        }
        return arguments + ["-ShareLog", "NO"]
    }

    @MainActor
    private func open(_ arguments: [String], wait: TimeInterval) -> XCUIApplication {
        let app = XCUIApplication(bundleIdentifier: "com.local." + appName.lowercased())
        app.terminate()
        app.launchArguments = arguments
        app.launch()
        Thread.sleep(forTimeInterval: wait)
        if springboard.alerts.firstMatch.exists { log("iOS asks again: \(springboard.alerts.firstMatch.label)") }
        return app
    }

    /// iOS's questions, such as the one about notifications, cover every app until they're answered. They're answered before VoiceOver is on, because one tap only selects then. Ammy asks a while after it opens.
    @MainActor
    private func answerSystem() {
        try? voice.disable()
        let app = open(mainScreen, wait: 8)
        for number in 0..<4 {
            let alert = springboard.alerts.firstMatch
            guard alert.waitForExistence(timeout: appName == "Ammy" && number == 0 ? 45 : 4) else { break }
            log("iOS asks: \(alert.label)")
            let allow = alert.buttons["Allow"].firstMatch
            (allow.exists ? allow : alert.buttons.element(boundBy: alert.buttons.count - 1)).tap()
            Thread.sleep(forTimeInterval: 2)
        }
        picture("before")
        app.terminate()
    }

    @MainActor
    private func startVoiceOver() -> Bool {
        for attempt in 1...5 {
            do {
                try voice.enable()
                let app = open([], wait: 5)
                var words = ""
                for _ in 1...3 where words.isEmpty { words = said { try voice.moveForward() } }
                picture("start-\(attempt)")
                log("attempt \(attempt): VoiceOver is on, and says \"\(words)\"")
                app.terminate()
                if !words.isEmpty { return true }
            } catch {
                log("attempt \(attempt): \(error) \(voice.debugDescription)")
            }
            try? voice.disable()
            Thread.sleep(forTimeInterval: 20)
        }
        usesKeys = true
        for attempt in 6...9 {
            let host = XCUIApplication()
            host.launchArguments = ["-voiceover", out.appending(path: "voiceover-settings.txt").path()] + (attempt > 6 ? ["-again", "YES"] : [])
            host.launch()
            Thread.sleep(forTimeInterval: 10)
            let app = open([], wait: 6)
            var pictures = [picture("start-\(attempt)-0")]
            for step in 1...2 { key(.rightArrow, in: app); pictures.append(picture("start-\(attempt)-\(step)")) }
            let works = pictures[0] != pictures[1] && pictures[1] != pictures[2]
            log("attempt \(attempt), with the keys: its cursor moves \(works)")
            if works { return true }
        }
        return false
    }

    /// What VoiceOver says, or nothing when it's silent.
    @MainActor
    private func said(_ move: () throws -> XCUIVoiceOverService.Output) -> String {
        guard !usesKeys else { return "" }
        do { return try move().utterance } catch {
            log("silent: \(error)")
            return ""
        }
    }

    /// Moves to the first element of the screen, where VoiceOver stays.
    @MainActor
    private func goToTop() {
        var last = ""
        for _ in 1...40 {
            let words = said { try voice.moveBackward() }
            if words.isEmpty || words == last { return }
            last = words
        }
    }

    /// Reads on from the cursor, or from the top, to the end of the screen. VoiceOver stays at the last element.
    @MainActor
    private func walk(_ app: XCUIApplication, _ screen: String, steps: Int, fromTop: Bool = false) {
        if fromTop { goToTop() }
        try? app.debugDescription.write(to: out.appending(path: "\(tag)-\(screen)__tree.txt"), atomically: true, encoding: .utf8)
        var last = (words: said { try voice.currentSpeech() }, picture: picture("\(screen)-00"))
        log("\(screen) 0: \"\(last.words)\"")
        for step in 1...steps {
            if usesKeys { key(.rightArrow, in: app) }
            let now = (words: said { try voice.moveForward() }, picture: picture(String(format: "%@-%02d", screen, step)))
            log("\(screen) \(step): \"\(now.words)\"")
            if now.picture == last.picture || (!now.words.isEmpty && now.words == last.words) { break }
            last = now
        }
    }

    /// Puts the cursor on an element, as one tap does with VoiceOver on.
    @MainActor
    private func select(_ element: XCUIElement, _ name: String) -> Bool {
        guard element.waitForExistence(timeout: 5) else { log("no \(name)"); return false }
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
        Thread.sleep(forTimeInterval: 1.6)
        log("selected \(name): \"\(said { try voice.currentSpeech() })\"")
        return true
    }

    /// Presses the element that has the cursor with a double tap.
    @MainActor
    private func activate(_ element: XCUIElement, _ name: String) {
        guard select(element, name) else { return }
        picture("use-\(name)-1")
        element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).doubleTap()
        Thread.sleep(forTimeInterval: 2.5)
        picture("use-\(name)-2")
        log("pressed \(name)")
    }

    @MainActor
    private func key(_ key: XCUIKeyboardKey, _ more: XCUIElement.KeyModifierFlags = [], in app: XCUIApplication) {
        app.typeKey(key, modifierFlags: [.control, .option, more])
        Thread.sleep(forTimeInterval: 1.8)
    }

    @MainActor
    func testWalk() {
        guard tag != "Host" else { switches(); log("done"); return }
        answerSystem()
        guard startVoiceOver() else { log("VoiceOver has no cursor"); return }
        if tag != "NuzzleReleased" { analytics() }
        switch tag {
        case "Ammy": ammy()
        case "AmmyReleased", "NuzzleReleased": walk(open(mainScreen, wait: 12), "main", steps: 24, fromTop: true)
        case "Nuzzle": nuzzle()
        default: albums()
        }
        log("done")
    }

    /// Turns a switch with a double tap on the row's middle, on the switch itself, and with VoiceOver's keys.
    @MainActor
    private func turn(_ control: XCUIElement, _ name: String, in app: XCUIApplication) {
        func value() -> String { control.exists ? "\(control.value ?? "")" : "gone" }
        activate(control, name)
        log("\(name), after a double tap on the middle of its row: \(value())")
        control.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).tap()
        Thread.sleep(forTimeInterval: 1.6)
        control.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: 0.5)).doubleTap()
        Thread.sleep(forTimeInterval: 2)
        log("\(name), after a double tap on the switch: \(value())")
        app.typeKey(" ", modifierFlags: [.control, .option])
        Thread.sleep(forTimeInterval: 2)
        log("\(name), after Control, Option and the space bar: \(value())")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).doubleTap()
        Thread.sleep(forTimeInterval: 2)
        log("\(name), after a double tap elsewhere on the screen: \(value())")
    }

    @MainActor
    private func switches() {
        try? voice.disable()
        let app = XCUIApplication()
        app.launchArguments = ["-page", "switch"]
        app.launch()
        Thread.sleep(forTimeInterval: 4)
        let names = ["Plain", "Animated", "Button", "UIKit"]
        func control(_ name: String) -> XCUIElement { app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ AND elementType IN %@", name, [XCUIElement.ElementType.switch.rawValue, XCUIElement.ElementType.button.rawValue, XCUIElement.ElementType.toggle.rawValue])).firstMatch }
        for name in names { log("\(name): \(control(name).exists), \(control(name).value ?? "")") }
        for attempt in 1...6 {
            do { try voice.enable() } catch { log("attempt \(attempt): \(error)") }
            if !(said { try voice.moveForward() }).isEmpty { log("attempt \(attempt): VoiceOver moves"); break }
            try? voice.disable()
            Thread.sleep(forTimeInterval: 20)
        }
        walk(app, "switches", steps: 8, fromTop: true)
        for name in names { turn(control(name), name, in: app) }
    }

    /// The first open's page. No lab may share a log, so only Don't Share is pressed.
    @MainActor
    private func analytics() {
        let app = open([], wait: 6)
        walk(app, "analytics", steps: 8, fromTop: true)
        activate(app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Don'")).firstMatch, "Dont-Share")
        log("the page is still there: \(app.staticTexts["App Analytics"].exists)")
    }

    @MainActor
    private func ammy() {
        let app = open(mainScreen, wait: 15)
        walk(app, "main", steps: 20, fromTop: true)
        activate(app.buttons["History"].firstMatch, "History")
        walk(app, "history", steps: 6)
        activate(app.navigationBars.buttons.firstMatch, "Back")
        activate(app.buttons["Start"].firstMatch, "Start")
        Thread.sleep(forTimeInterval: 5)
        log("after Start: a Stop button \(app.buttons["Stop"].exists), a Start button \(app.buttons["Start"].exists)")
        walk(app, "running", steps: 20)
        activate(app.buttons["Stop"].firstMatch, "Stop")
        Thread.sleep(forTimeInterval: 3)
        log("after Stop: a Stop button \(app.buttons["Stop"].exists), a Start button \(app.buttons["Start"].exists)")
        activate(app.buttons["Start"].firstMatch, "Start-again")
        Thread.sleep(forTimeInterval: 5)
        log("after Start: a Stop button \(app.buttons["Stop"].exists)")
        activate(app.textFields["URL"].firstMatch, "URL")
        log("the keyboard is up: \(app.keyboards.firstMatch.exists)")
        walk(app, "editing", steps: 5)
    }

    @MainActor
    private func nuzzle() {
        let app = open(mainScreen, wait: 8)
        walk(app, "main", steps: 24, fromTop: true)
        let slider = app.sliders.firstMatch
        if select(slider, "the slider") {
            key(.upArrow, in: app)
            log("slider after Up: \(slider.value ?? "")")
            key(.upArrow, .command, in: app)
            log("slider after Command and Up: \(slider.value ?? "")")
        }
        let pulse = app.buttons["Pulse"].firstMatch
        activate(pulse, "Pulse")
        log("Pulse is selected: \(pulse.isSelected)")
        activate(app.buttons["Stop"].firstMatch, "Stop")
        log("slider after Stop: \(slider.exists ? slider.value ?? "" : "gone")")
        let linked = app.switches["Linked Motors"].firstMatch
        turn(linked, "Linked-Motors", in: app)
        walk(app, "unlinked", steps: 20)
        activate(app.buttons["Log"].firstMatch, "Log")
        walk(app, "log", steps: 6)
        activate(app.navigationBars.buttons.firstMatch, "Back")
        activate(app.buttons["Turn Off"].firstMatch, "Turn-Off")
        walk(app, "off", steps: 10)
    }

    @MainActor
    private func albums() {
        let app = open(mainScreen, wait: 15)
        walk(app, "library", steps: 8, fromTop: true)
        activate(app.buttons["Add Album"].firstMatch, "Add-Album")
        walk(app, "add-album", steps: 6)
        activate(app.textFields.firstMatch, "Link")
        app.typeText("https://music.apple.com/us/album/1441164426")
        Thread.sleep(forTimeInterval: 1)
        activate(app.navigationBars["Add Album"].buttons["Done"].firstMatch, "Done")
        Thread.sleep(forTimeInterval: 6)
        log("the sheet is still there: \(app.navigationBars["Add Album"].exists), the album is in the library: \(app.buttons.matching(NSPredicate(format: "label CONTAINS 'Abbey Road'")).firstMatch.exists)")
        activate(app.buttons["Add Album"].firstMatch, "Add-Album-again")
        activate(app.buttons["Close"].firstMatch, "Close")
        log("the sheet is still there: \(app.navigationBars["Add Album"].exists)")
        activate(app.buttons["More"].firstMatch, "More")
        walk(app, "more", steps: 8)
        activate(app.buttons["Title"].firstMatch, "Title")
        activate(app.searchFields.firstMatch, "Find")
        app.typeText("octane")
        Thread.sleep(forTimeInterval: 2)
        let album = app.buttons.matching(NSPredicate(format: "label CONTAINS 'OCTANE'")).firstMatch
        // The album's actions, each one swipe down away, which is Control, Option and the down arrow on a keyboard.
        if select(album, "an album") {
            for step in 1...4 {
                key(.downArrow, in: app)
                picture("actions-\(step)")
            }
        }
        if select(album, "the album again") {
            app.typeKey("m", modifierFlags: [.control, .option, .shift])
            Thread.sleep(forTimeInterval: 2.5)
            walk(app, "card", steps: 4, fromTop: true)
            activate(app.buttons["Copy Link"].firstMatch, "Copy-Link")
        }
    }
}
