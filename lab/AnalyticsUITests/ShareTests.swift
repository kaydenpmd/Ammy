import XCTest

/// LAB (accessibility-lab-2, Dec 26, 2026): never merged. Saves an album through iOS's share sheet, and photographs Albums' share extension from its first moment until it has closed by itself.
final class ShareTests: XCTestCase {
    private let environment = ProcessInfo.processInfo.environment
    private var out: URL { environment["LAB_OUT"].map { URL(filePath: $0) } ?? .temporaryDirectory }
    private var suffix: String { environment["LAB_SUFFIX"] ?? "" }
    private var lines: [String] = []

    override func setUp() { continueAfterFailure = true }

    private func log(_ line: String) {
        print("[share] \(line)")
        lines.append(Date.now.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)) + " " + line)
        try? lines.joined(separator: "\n").write(to: out.appending(path: "share\(suffix).txt"), atomically: true, encoding: .utf8)
    }

    @MainActor
    private func keep(_ name: String, _ app: XCUIApplication?) {
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: out.appending(path: "share-\(name)\(suffix).png"))
        if let app { try? app.debugDescription.write(to: out.appending(path: "share-\(name)\(suffix)__tree.txt"), atomically: true, encoding: .utf8) }
    }

    @MainActor
    func testShare() {
        let app = XCUIApplication()
        app.launch()
        app.buttons.firstMatch.tap()
        Thread.sleep(forTimeInterval: 4)
        keep("sheet", app)
        let label = NSPredicate(format: "label == 'Albums'")
        let target = { [app.cells.matching(label).firstMatch, app.buttons.matching(label).firstMatch].first { $0.exists && $0.isHittable } }
        for attempt in 1...8 where target() == nil {
            // A row of apps moves sideways, and a list of them up.
            let apps = app.cells.matching(NSPredicate(format: "label IN {'Messages', 'Mail', 'Notes', 'Reminders', 'News', 'Safari', 'More'}")).firstMatch
            if attempt <= 4, apps.exists { apps.swipeLeft() } else { app.swipeUp(velocity: .slow) }
            Thread.sleep(forTimeInterval: 1)
        }
        guard let albums = target() else { log("no Albums in the share sheet"); keep("no-albums", app); return }
        log("tapping Albums at \(albums.frame)")
        albums.tap()
        var last = Data()
        var treed = false
        let start = Date.now
        while Date.now.timeIntervalSince(start) < 14 {
            let picture = XCUIScreen.main.screenshot().pngRepresentation
            if picture != last {
                last = picture
                let at = String(format: "%05.2f", Date.now.timeIntervalSince(start))
                try? picture.write(to: out.appending(path: "share-at-\(at)\(suffix).png"))
                log("picture at \(at)")
            }
            if !treed, app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Added to' OR label BEGINSWITH 'Already in'")).firstMatch.exists {
                treed = true
                keep("result", app)
                log("the result shows")
            }
        }
        log("done, result \(treed)")
    }
}
