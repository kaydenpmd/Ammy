import XCTest

/// Takes Ammy's pictures for its listing: the main screen while Ammy sends a song.
///
/// listing-pictures.yml installs Ammy as a release is built and runs a receiver on the Mac for https://example.com, which the simulator reaches through the Mac's /etc/hosts. It passes in LISTING_SONG, the catalog ID of the song Ammy shows (Ammy/DemoSong.swift), LISTING_TITLE, that song's title, and LISTING_OUT, the folder for the pictures, each picture's accessibility tree and a log of every step.
final class ListingTests: XCTestCase {
    private let environment = ProcessInfo.processInfo.environment
    private var outDir: String { environment["LISTING_OUT"] ?? NSTemporaryDirectory() }

    private static let ammy = "com.local.ammy"
    private static let endpoint = "https://example.com/now-playing"

    override func setUp() {
        continueAfterFailure = true
    }

    private func write(_ text: String, to name: String) {
        try? text.write(toFile: (outDir as NSString).appendingPathComponent(name), atomically: true, encoding: .utf8)
    }

    /// Adds a line to log.txt, which every try and every test of the run adds to.
    private func log(_ line: String) {
        print("[listing] \(line)")
        let text = String(format: "%.3f ", Date().timeIntervalSince1970) + line + "\n"
        let url = URL(fileURLWithPath: outDir).appendingPathComponent("log.txt")
        if let handle = try? FileHandle(forWritingTo: url) {
            handle.seekToEndOfFile()
            handle.write(Data(text.utf8))
            try? handle.close()
        } else {
            try? text.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    /// A picture of the screen and the app's accessibility tree, under one name.
    @MainActor
    private func capture(_ app: XCUIApplication, _ name: String) {
        let data = XCUIScreen.main.screenshot().pngRepresentation
        try? data.write(to: URL(fileURLWithPath: outDir).appendingPathComponent(name + ".png"))
        write(app.debugDescription, to: name + "__tree.txt")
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

    /// Waits up to `timeout` seconds for an element whose label matches `predicate`, answering the notifications question on the way.
    @MainActor
    private func waitFor(_ app: XCUIApplication, _ predicate: NSPredicate, _ what: String, timeout: TimeInterval) -> Bool {
        let element = app.descendants(matching: .any).matching(predicate).firstMatch
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if element.exists {
                log("\(what): '\(element.label)'")
                return true
            }
            allowNotifications(wait: 0.5)
        }
        log("no \(what) in \(Int(timeout)) s")
        return false
    }

    /// On an iPad, chooses Full Screen Apps in Settings' Multitasking & Gestures, so Ammy fills the screen without the grip that a window has in its corner. It photographs Settings as it leaves it.
    @MainActor
    func testFullScreenApps() {
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        let labeled = { (label: String) in settings.descendants(matching: .any).matching(NSPredicate(format: "label == %@", label)).firstMatch }
        // The row is in the sidebar, which a swipe in the middle of the screen doesn't scroll.
        let row = labeled("Multitasking & Gestures")
        let sidebar = [settings.collectionViews.firstMatch, settings.tables.firstMatch].first(where: \.exists) ?? settings
        var swipes = 0
        while !(row.exists && row.isHittable) && swipes < 6 {
            sidebar.swipeUp()
            swipes += 1
        }
        guard row.exists && row.isHittable else {
            capture(settings, "settings")
            XCTFail("Settings has no Multitasking & Gestures row after \(swipes) swipes")
            return
        }
        row.tap()
        let fullScreen = labeled("Full Screen Apps")
        guard fullScreen.waitForExistence(timeout: 5) else {
            capture(settings, "settings")
            XCTFail("Multitasking & Gestures has no Full Screen Apps")
            return
        }
        fullScreen.tap()
        Thread.sleep(forTimeInterval: 1)
        log("chose Full Screen Apps in Multitasking & Gestures")
        capture(settings, "settings")
        settings.terminate()
    }

    @MainActor
    func testMainScreen() {
        let song = environment["LISTING_SONG"] ?? ""
        let title = environment["LISTING_TITLE"] ?? ""
        guard !song.isEmpty, !title.isEmpty else {
            XCTFail("LISTING_SONG and LISTING_TITLE name the song to show")
            return
        }
        let app = XCUIApplication(bundleIdentifier: Self.ammy)
        // A saved address makes Ammy start sending by itself.
        app.launchArguments = ["-relay_endpoint", Self.endpoint, "-demoStoreID", song]
        app.launch()
        _ = app.wait(for: .runningForeground, timeout: 20)
        log("launched with \(app.launchArguments)")

        // VoiceOver reads the status row as one element, "Endpoint, Connected", and the song card as "Now Playing, <title>, <artist>".
        let connected = waitFor(app, NSPredicate(format: "label ENDSWITH %@", ", Connected"), "the status", timeout: 30)
        let playing = waitFor(app, NSPredicate(format: "label BEGINSWITH 'Now Playing' AND label CONTAINS %@", title), "the song card", timeout: 30)
        guard connected, playing else {
            capture(app, "unfinished")
            XCTFail("Ammy didn't show \(title) sending to \(Self.endpoint)")
            return
        }
        // The row draws the cover a moment after the card's text.
        Thread.sleep(forTimeInterval: 2)
        // On a short screen, such as the iPhone SE's, History starts under the bar's Stop button. The list is dragged up about as far as History is under Stop, with no fling, and iOS settles the large title folded into the bar, with the song card below the bar and History above Stop. A swipe scrolled the list to its end in run 49964679992, which put the song's title under the bar.
        let history = app.buttons["History"].firstMatch
        let stop = app.buttons["Stop"].firstMatch
        if history.exists, stop.exists, history.frame.maxY > stop.frame.minY {
            let distance = history.frame.maxY - stop.frame.minY + 8
            log("History at \(history.frame) is under Stop at \(stop.frame), so the list is dragged up \(distance) pt")
            let from = app.collectionViews.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            from.press(forDuration: 0.1, thenDragTo: from.withOffset(CGVector(dx: 0, dy: -distance)), withVelocity: .slow, thenHoldForDuration: 0.5)
            Thread.sleep(forTimeInterval: 2)
            let card = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Now Playing'")).firstMatch
            log("after the drag, History is at \(history.frame), the song card at \(card.frame) and the navigation bar at \(app.navigationBars.firstMatch.frame)")
        }
        capture(app, "main")
        app.terminate()
        log("done")
    }
}
