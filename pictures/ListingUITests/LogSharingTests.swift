import XCTest

/// LAB (log-sharing-lab, Dec 23, 2026): never merged. Photographs Ammy's Log Sharing page as it comes up after an install, over the whole screen, and the switch Share Log with Developer above Version at the foot of Ammy's screen, in dark mode, for the owner. testShare presses Share with Developer, lets Ammy send for a while, and leaves Ammy for the Home Screen, which makes it send its log to the lab's receiver. testDontShare presses Don't Share, then turns the switch on, and leaves Ammy, which sends the log the switch started. log-sharing-lab.yml installs Ammy fresh for each and copies what Ammy kept afterward.
///
/// log, capture and allowNotifications are ListingTests' own.
final class LogSharingTests: XCTestCase {
    private let environment = ProcessInfo.processInfo.environment
    private var outDir: URL { environment["LISTING_OUT"].map { URL(filePath: $0) } ?? .temporaryDirectory }

    private static let ammy = "com.local.ammy"

    override func setUp() {
        continueAfterFailure = true
    }

    /// Adds a line to log.txt, which every test of the run adds to.
    private func log(_ line: String) {
        print("[log-sharing] \(line)")
        let text = Date.now.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)) + " " + line + "\n"
        let url = outDir.appending(path: "log.txt")
        if let handle = try? FileHandle(forWritingTo: url) {
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: Data(text.utf8))
            try? handle.close()
        } else {
            try? text.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    /// A picture of the screen and the app's accessibility tree, under one name.
    @MainActor
    private func capture(_ app: XCUIApplication, _ name: String) {
        let data = XCUIScreen.main.screenshot().pngRepresentation
        try? data.write(to: outDir.appending(path: name + ".png"))
        try? app.debugDescription.write(to: outDir.appending(path: name + "__tree.txt"), atomically: true, encoding: .utf8)
        log("picture \(name)")
    }

    /// Taps Allow on the system's question about notifications, which comes with Ammy's first session, if it comes within `wait` seconds.
    @MainActor
    private func allowNotifications(wait: TimeInterval) {
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        guard alert.waitForExistence(timeout: wait) else { return }
        log("system question '\(alert.label)'")
        let allow = alert.buttons["Allow"].firstMatch
        guard allow.exists else {
            log("the system question has no Allow")
            return
        }
        allow.tap()
        log("answered 'Allow'")
        Thread.sleep(forTimeInterval: 1.5)
    }

    /// Ammy with a saved address, which makes it start sending by itself, and the lab's receiver for its log.
    @MainActor
    private func launchAmmy() -> XCUIApplication {
        let host = environment["LISTING_HOST"] ?? "localhost"
        let song = environment["LISTING_SONG"] ?? "6812477308"
        let app = XCUIApplication(bundleIdentifier: Self.ammy)
        app.launchArguments = ["-relay_endpoint", "https://\(host)/now-playing", "-demoStoreID", song, "-labLogReceiver", "https://\(host)"]
        app.launch()
        _ = app.wait(for: .runningForeground, timeout: 20)
        log("launched with \(app.launchArguments)")
        return app
    }

    /// Waits for the page, answering the notifications question on the way, and logs where its parts are.
    @MainActor
    private func showsPage(_ app: XCUIApplication) -> Bool {
        let title = app.navigationBars["Log Sharing"].firstMatch
        let deadline = Date.now.addingTimeInterval(20)
        while !title.exists && Date.now < deadline {
            allowNotifications(wait: 0.5)
        }
        guard title.exists else {
            capture(app, "no-page")
            XCTFail("no Log Sharing page in 20 s")
            return false
        }
        // The question may come just after the page does. Then the page's rise and the large title settle.
        allowNotifications(wait: 3)
        Thread.sleep(forTimeInterval: 1.5)
        log("window \(app.windows.firstMatch.frame)")
        log("title \(title.frame)")
        for label in ["Share with Developer", "Don’t Share"] {
            let button = app.buttons[label].firstMatch
            log("\(label): " + (button.exists ? "\(button.frame) hittable \(button.isHittable)" : "missing"))
        }
        let text = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Help improve'")).firstMatch
        log("text: " + (text.exists ? "\(text.frame)" : "missing"))
        return true
    }

    @MainActor
    private func press(_ app: XCUIApplication, _ label: String) {
        let button = app.buttons[label].firstMatch
        guard button.waitForExistence(timeout: 5) else {
            XCTFail("no \(label) button")
            return
        }
        button.tap()
        log("pressed \(label)")
    }

    /// Scrolls Ammy's screen until the switch is above the bar's buttons, and returns it.
    @MainActor
    private func showSwitch(_ app: XCUIApplication) -> XCUIElement? {
        let toggle = app.switches["Share Log with Developer"].firstMatch
        // A list makes a row only when it comes on screen. On the SE the last
        // section starts below the bar, so swipe until the switch is made.
        var swipes = 0
        while !toggle.waitForExistence(timeout: swipes == 0 ? 10 : 2) && swipes < 6 {
            app.swipeUp()
            swipes += 1
        }
        guard toggle.exists else {
            capture(app, "no-switch")
            XCTFail("Ammy's screen has no Share Log with Developer after \(swipes) swipes")
            return nil
        }
        // The bar's top is Stop's, or Start's while nothing is sending.
        let barTop = { () -> CGFloat in
            let stop = app.buttons["Stop"].firstMatch
            let start = app.buttons["Start"].firstMatch
            return stop.exists ? stop.frame.minY : start.exists ? start.frame.minY : app.windows.firstMatch.frame.maxY
        }
        while toggle.frame.maxY > barTop() - 8 && swipes < 10 {
            app.swipeUp()
            swipes += 1
        }
        Thread.sleep(forTimeInterval: 1.5)
        let version = app.staticTexts["Version"].firstMatch
        log("after \(swipes) swipes, Share Log with Developer is \(toggle.value ?? "unknown") at \(toggle.frame), Version at \(version.exists ? "\(version.frame)" : "missing"), the bar's top at \(barTop())")
        return toggle
    }

    /// The page, Share with Developer, a while of sending, the switch, and a send of the log as Ammy leaves the screen.
    @MainActor
    func testShare() {
        let app = launchAmmy()
        guard showsPage(app) else { return }
        capture(app, "page")
        press(app, "Share with Developer")
        // A session's worth of lines in the outbox: pushes every 30 s or so, and the song.
        let deadline = Date.now.addingTimeInterval(40)
        while Date.now < deadline {
            allowNotifications(wait: 2)
        }
        capture(app, "after-share")
        if showSwitch(app) != nil {
            capture(app, "switch-on")
        }
        // Leaving the screen sends the log, in the few seconds iOS gives.
        XCUIDevice.shared.press(.home)
        log("pressed Home")
        Thread.sleep(forTimeInterval: 8)
    }

    /// The page and Don't Share, the switch it leaves off, the switch turned on, and the send as Ammy leaves the screen.
    @MainActor
    func testDontShare() {
        let app = launchAmmy()
        guard showsPage(app) else { return }
        press(app, "Don’t Share")
        Thread.sleep(forTimeInterval: 3)
        allowNotifications(wait: 2)
        capture(app, "after-dont-share")
        guard let toggle = showSwitch(app) else { return }
        capture(app, "switch-off")
        // The row's middle is its label, which doesn't turn a switch, so the tap goes to the switch itself.
        let control = toggle.switches.firstMatch
        if control.exists {
            control.tap()
        } else {
            toggle.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.5)).tap()
        }
        Thread.sleep(forTimeInterval: 1.5)
        log("after the tap, Share Log with Developer is \(toggle.value ?? "unknown")")
        capture(app, "switch-turned-on")
        // A few more pushes, so the outbox the switch started has more than its first line.
        let deadline = Date.now.addingTimeInterval(35)
        while Date.now < deadline {
            allowNotifications(wait: 2)
        }
        XCUIDevice.shared.press(.home)
        log("pressed Home")
        Thread.sleep(forTimeInterval: 8)
    }
}
