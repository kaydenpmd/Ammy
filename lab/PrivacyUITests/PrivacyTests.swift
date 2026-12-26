import XCTest

/// LAB (privacy-page-lab, Dec 26, 2026): never merged. What iOS 27 opens from a link such as "About Location Services & Privacy…", and the first page of Apple's apps that have such a link over their wide button, for the App Analytics page of Ammy, Albums and Nuzzle.
final class PrivacyTests: XCTestCase {
    private let environment = ProcessInfo.processInfo.environment
    private var out: URL { environment["LAB_OUT"].map { URL(filePath: $0) } ?? .temporaryDirectory }
    private var suffix: String { environment["LAB_SUFFIX"] ?? "" }

    override func setUp() { continueAfterFailure = true }

    private func log(_ line: String) {
        print("[privacy] \(line)")
        let text = Date.now.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)) + " " + line + "\n"
        let url = out.appending(path: "log.txt")
        if let handle = try? FileHandle(forWritingTo: url) {
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: Data(text.utf8))
            try? handle.close()
        } else {
            try? text.write(to: url, atomically: true, encoding: .utf8)
        }
    }

    @MainActor
    private func capture(_ app: XCUIApplication, _ name: String) {
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: out.appending(path: name + suffix + ".png"))
        try? app.debugDescription.write(to: out.appending(path: name + suffix + "__tree.txt"), atomically: true, encoding: .utf8)
        log("picture \(name)\(suffix)")
    }

    @MainActor
    private func privacyLink(_ app: XCUIApplication) -> XCUIElement? {
        let match = NSPredicate(format: "label CONTAINS '& Privacy' AND NOT label BEGINSWITH 'Analytics' AND label != 'Privacy & Security'")
        for query in [app.links, app.buttons, app.staticTexts, app.descendants(matching: .any)] {
            let element = query.matching(match).firstMatch
            if element.exists { return element }
        }
        return nil
    }

    /// Opens the rows of `route` one after another in Settings, then the page's link.
    @MainActor
    private func open(_ route: [String]) {
        let name = route.joined(separator: "-").lowercased().filter { $0.isLetter || $0 == "-" }
        let settings = XCUIApplication(bundleIdentifier: "com.apple.Preferences")
        settings.terminate()
        settings.launch()
        for row in route {
            let element = settings.descendants(matching: .any).matching(NSPredicate(format: "label == %@", row)).firstMatch
            var swipes = 0
            while !(element.exists && element.isHittable) && swipes < 6 {
                settings.swipeUp()
                swipes += 1
            }
            guard element.exists, element.isHittable else {
                log("\(name): no \(row) after \(swipes) swipes")
                capture(settings, "no-" + name)
                return
            }
            element.tap()
            Thread.sleep(forTimeInterval: 1.2)
        }
        capture(settings, "page-" + name)
        var found = privacyLink(settings)
        var swipes = 0
        while found == nil && swipes < 3 {
            settings.swipeUp()
            swipes += 1
            found = privacyLink(settings)
        }
        guard let link = found else { log("\(name): no link"); return }
        log("\(name): link '\(link.label.prefix(200))' \(link.elementType.rawValue) \(link.frame)")
        if link.isHittable { link.tap() } else { link.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap() }
        Thread.sleep(forTimeInterval: 2.5)
        capture(settings, "sheet-" + name)
        for button in settings.buttons.allElementsBoundByIndex.prefix(30) where button.isHittable {
            log("\(name): button '\(button.label)' \(button.frame)")
        }
        settings.swipeUp()
        Thread.sleep(forTimeInterval: 1)
        capture(settings, "sheet-scrolled-" + name)
    }

    @MainActor
    func testSettings() {
        for route in [["Privacy & Security", "Location Services"], ["Privacy & Security", "Tracking"], ["Privacy & Security", "Analytics & Improvements"], ["Privacy & Security", "Apple Advertising"], ["Apps", "Safari"], ["Apps", "Maps"], ["Siri"], ["Apple Intelligence & Siri"]] {
            open(route)
        }
    }

    /// The first page of each of Apple's apps, once, on a fresh simulator.
    @MainActor
    func testWelcome() {
        for (name, id) in [("maps", "com.apple.Maps"), ("news", "com.apple.news"), ("health", "com.apple.Health"), ("fitness", "com.apple.Fitness"), ("wallet", "com.apple.Passbook"), ("photos", "com.apple.mobileslideshow"), ("shortcuts", "com.apple.shortcuts"), ("translate", "com.apple.Translate"), ("journal", "com.apple.journal"), ("games", "com.apple.games"), ("freeform", "com.apple.freeform"), ("home", "com.apple.Home")] {
            let app = XCUIApplication(bundleIdentifier: id)
            app.launch()
            guard app.wait(for: .runningForeground, timeout: 8) else { log("\(name): didn't open"); continue }
            Thread.sleep(forTimeInterval: 4)
            capture(app, "first-" + name)
            if let link = privacyLink(app) {
                log("\(name): link '\(link.label.prefix(120))' \(link.frame)")
                link.tap()
                Thread.sleep(forTimeInterval: 2.5)
                capture(app, "first-sheet-" + name)
            }
            app.terminate()
        }
    }
}
