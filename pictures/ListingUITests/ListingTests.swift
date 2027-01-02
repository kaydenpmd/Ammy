import XCTest

/// Takes Ammy's pictures for its listing: the main screen while Ammy sends a song.
///
/// listing-pictures.yml installs Ammy as a release is built and runs a receiver on the Mac for the address in its HOST, the PC in Issun's own pictures, which the simulator reaches through the Mac's /etc/hosts. It passes in LISTING_SONG, the catalog ID of the song Ammy shows (Ammy/DemoSong.swift), LISTING_TITLE, that song's title, and LISTING_OUT, the folder for the pictures, each picture's accessibility tree and a log of every step. On an iPad it also passes LISTING_CLOCK, for the date in the status bar (withDemoClock).
///
/// Albums' pictures/ListingUITests/ListingTests.swift has the same log, capture, withDemoClock and testFullScreenApps, and Nuzzle's the same log and capture. A fix to one of them goes to all three.
final class ListingTests: XCTestCase {
    private let environment = ProcessInfo.processInfo.environment
    private var outDir: URL { environment["LISTING_OUT"].map { URL(filePath: $0) } ?? .temporaryDirectory }

    private static let ammy = "com.local.ammy"

    override func setUp() {
        continueAfterFailure = true
    }

    /// Adds a line to log.txt, which every try and every test of the run adds to.
    private func log(_ line: String) {
        print("[listing] \(line)")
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

    /// Runs `body` while the Mac's clock, which the simulator shares, is at the date Apple stages in its pictures, 9:41 AM on Wednesday, April 1, 2026, when LISTING_CLOCK is set. An iPad's status bar shows that date. A test can't move the clock, so it makes clock-ready in LISTING_OUT, and pictures/demo_clock.sh moves the clock and makes clock-set, then puts the clock back when the test makes clock-done. The waits count on the monotonic clock, which the move doesn't change.
    @MainActor
    private func withDemoClock(_ body: () -> Void) {
        guard environment["LISTING_CLOCK"] != nil else { return body() }
        let files = FileManager.default
        let file = { (name: String) in self.outDir.appending(path: name).path }
        files.createFile(atPath: file("clock-ready"), contents: nil)
        let start = ProcessInfo.processInfo.systemUptime
        while !files.fileExists(atPath: file("clock-set")), ProcessInfo.processInfo.systemUptime - start < 30 {
            Thread.sleep(forTimeInterval: 0.2)
        }
        if files.fileExists(atPath: file("clock-set")) {
            // The status bar shows the new date within a second.
            Thread.sleep(forTimeInterval: 2)
            log("the clock is at the demo date")
        } else {
            log("the clock wasn't moved in 30 s")
        }
        body()
        files.createFile(atPath: file("clock-done"), contents: nil)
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
        let deadline = Date.now.addingTimeInterval(timeout)
        while Date.now < deadline {
            if element.exists {
                log("\(what): '\(element.label)'")
                return true
            }
            allowNotifications(wait: 0.5)
        }
        log("no \(what) in \(Int(timeout)) s")
        return false
    }

    /// On an iPad, chooses Full Screen Apps in Settings' Multitasking & Gestures, so Ammy fills the screen without the grip that a window has in its corner. It photographs Settings as it leaves it, and closes it whatever happened.
    @MainActor
    func testFullScreenApps() {
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.launch()
        defer {
            capture(settings, "settings")
            settings.terminate()
        }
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
            XCTFail("Settings has no Multitasking & Gestures row after \(swipes) swipes")
            return
        }
        row.tap()
        let fullScreen = labeled("Full Screen Apps")
        guard fullScreen.waitForExistence(timeout: 5) else {
            XCTFail("Multitasking & Gestures has no Full Screen Apps")
            return
        }
        fullScreen.tap()
        Thread.sleep(forTimeInterval: 1)
        log("chose Full Screen Apps in Multitasking & Gestures")
    }

    @MainActor
    func testMainScreen() {
        let song = environment["LISTING_SONG"] ?? ""
        let title = environment["LISTING_TITLE"] ?? ""
        let host = environment["LISTING_HOST"] ?? ""
        let device = environment["LISTING_DEVICE"] ?? ""
        guard !song.isEmpty, !title.isEmpty, !host.isEmpty, !device.isEmpty else {
            XCTFail("LISTING_SONG and LISTING_TITLE name the song to show, and LISTING_HOST and LISTING_DEVICE the receiver")
            return
        }
        // The path Issun answers on.
        let endpoint = "https://\(host)/now-playing"
        let app = XCUIApplication(bundleIdentifier: Self.ammy)
        // A saved address makes Ammy start sending by itself. -ShareLog NO
        // answers the App Analytics page, so the page stays away and the
        // simulator sends no log.
        app.launchArguments = ["-relay_endpoint", endpoint, "-demoStoreID", song, "-ShareLog", "NO"]
        app.launch()
        _ = app.wait(for: .runningForeground, timeout: 20)
        log("launched with \(app.launchArguments)")

        // VoiceOver reads the status row as one element, "Status, Connected", and the song card as "<title>, <artist>".
        // Ammy connects after the answer to iOS's first question about notifications, which a new iOS 27.2 simulator can take minutes to show.
        let connected = waitFor(app, NSPredicate(format: "label ENDSWITH %@", ", Connected"), "the status", timeout: 240)
        let listed = waitFor(app, NSPredicate(format: "label == %@", "Issun on \(device)"), "the list under Status", timeout: 30)
        let playing = waitFor(app, NSPredicate(format: "label CONTAINS %@", title), "the song card", timeout: 30)
        guard connected, listed, playing else {
            capture(app, "unfinished")
            XCTFail("Ammy didn't show \(title) sending to Issun on \(device) at \(endpoint)")
            return
        }
        // The row draws the cover a moment after the card's text.
        Thread.sleep(forTimeInterval: 2)
        // The picture shows the screen as Ammy opens it, with no scrolling, as the owner asked on Dec 17, 2026: "for ammy's se screenshot don't scroll down at all please". On the iPhone SE, History is then under the bar's Stop button.
        let history = app.buttons["History"].firstMatch
        let stop = app.buttons["Stop"].firstMatch
        log("History is at \(history.frame) and Stop at \(stop.frame)")
        withDemoClock { capture(app, "main") }
        app.terminate()
        log("done")
    }
}
