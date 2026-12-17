import XCTest

/// Takes Ammy's pictures for its listing: the main screen while Ammy sends a song.
///
/// listing-pictures.yml installs Ammy as a release is built and runs a receiver on the Mac for https://example.com, which the simulator reaches through the Mac's /etc/hosts. It passes in LISTING_SONG, the catalog ID of the song Ammy shows (Ammy/DemoSong.swift), LISTING_TITLE, that song's title, and LISTING_OUT, the folder for the pictures, each picture's accessibility tree and a log of every step.
final class ListingTests: XCTestCase {
    private let environment = ProcessInfo.processInfo.environment
    private var outDir: String { environment["LISTING_OUT"] ?? NSTemporaryDirectory() }
    private var lines: [String] = []

    private static let ammy = "com.local.ammy"
    private static let endpoint = "https://example.com/now-playing"

    override func setUp() {
        continueAfterFailure = true
    }

    private func write(_ text: String, to name: String) {
        try? text.write(toFile: (outDir as NSString).appendingPathComponent(name), atomically: true, encoding: .utf8)
    }

    private func log(_ line: String) {
        lines.append(String(format: "%.3f ", Date().timeIntervalSince1970) + line)
        print("[listing] \(line)")
        write(lines.joined(separator: "\n") + "\n", to: "log.txt")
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
        capture(app, "main")
        app.terminate()
        log("done")
    }
}
