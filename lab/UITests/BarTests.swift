import XCTest

/// Uses an app's page in the simulator's Safari as a finger does, while the lab records the screen. lab.js tells the server where the page is and how far it's zoomed. testColumn uses the lab's own page in an app's web view.
final class BarTests: XCTestCase {
    private var outDir: String { ProcessInfo.processInfo.environment["LAB_OUT"] ?? NSTemporaryDirectory() }
    private var page: String { ProcessInfo.processInfo.environment["LAB_PAGE"] ?? "http://127.0.0.1:8873/ammy" }
    private var version: String { ProcessInfo.processInfo.environment["LAB_NAME"] ?? "bar" }
    private var questions = 0

    @MainActor private var safari: XCUIApplication { XCUIApplication(bundleIdentifier: "com.apple.mobilesafari") }

    private func log(_ line: String) {
        print("[lab] \(line)")
        guard let file = fopen((outDir as NSString).appendingPathComponent("touch.txt"), "a") else { return }
        fputs(String(format: "%.3f", Date().timeIntervalSince1970) + " \(version): \(line)\n", file)
        fclose(file)
    }

    @MainActor
    private func capture(_ step: String) {
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: outDir).appendingPathComponent("\(version)-\(step).png"))
        log("shot \(step)")
    }

    /// Taps through what a fresh simulator may show before a page: a question from iOS about opening the address, and Safari's first-launch sheets.
    @MainActor
    private func answerQuestions() {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let buttons = [
            springboard.buttons.matching(NSPredicate(format: "label IN %@", ["Open", "Allow"] as NSArray)).firstMatch,
            safari.buttons.matching(NSPredicate(format: "label IN %@", ["Continue", "Not Now", "OK", "Dismiss"] as NSArray)).firstMatch,
        ]
        for _ in 0..<4 {
            guard let button = buttons.first(where: { $0.exists && $0.isHittable }) else { break }
            questions += 1
            log("tapping \(button.label)")
            button.tap()
            Thread.sleep(forTimeInterval: 1)
        }
    }

    @MainActor
    private func open(_ address: String? = nil) {
        let page = address ?? self.page
        for attempt in 1...3 {
            log("open \(page)\(attempt > 1 ? ", again" : "")")
            XCUIDevice.shared.system.open(URL(string: page)!)
            if !safari.wait(for: .runningForeground, timeout: 20) { answerQuestions() }
            if safari.webViews.firstMatch.links.firstMatch.waitForExistence(timeout: 40) { return }
            answerQuestions()
        }
        log("the page isn't there")
    }

    @MainActor
    private func point(_ x: CGFloat, _ y: CGFloat) -> XCUICoordinate {
        safari.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: x, dy: y))
    }

    /// Drags from one point to another and holds the finger there for a moment, so that nothing is flung.
    @MainActor
    private func drag(_ what: String, _ x: CGFloat, _ y: CGFloat, by dy: CGFloat, _ velocity: XCUIGestureVelocity = 300, hold: TimeInterval = 0.4) {
        log("drag \(what)")
        point(x, y).press(forDuration: 0.03, thenDragTo: point(x, y + dy), withVelocity: velocity, thenHoldForDuration: hold)
        Thread.sleep(forTimeInterval: 0.9)
    }

    /// Opens each version of the page of colors as a tap does, and scrolls it a little, further, and back to its top. LAB_PAGE has the versions as name=address, with a space between two.
    @MainActor
    func testColumn() {
        for part in page.split(separator: " ") {
            let (name, address) = (part.prefix { $0 != "=" }, part.drop { $0 != "=" }.dropFirst())
            let app = XCUIApplication()
            app.launchEnvironment["LAB_PAGE"] = String(address)
            app.launch()
            let row = app.webViews.firstMatch.buttons["Open Tiles"].firstMatch
            guard row.waitForExistence(timeout: 60) else { capture("\(name)-missing"); XCTFail("\(name): the page isn't there"); continue }
            Thread.sleep(forTimeInterval: 0.5)
            row.tap()
            Thread.sleep(forTimeInterval: 1.5)
            capture("\(name)-1-top")
            let size = app.frame.size
            func pull(_ dy: CGFloat, _ step: String) {
                let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: size.width / 2, dy: size.height * (dy < 0 ? 0.8 : 0.4)))
                start.press(forDuration: 0.03, thenDragTo: start.withOffset(CGVector(dx: 0, dy: dy)), withVelocity: 300, thenHoldForDuration: 0.4)
                Thread.sleep(forTimeInterval: 1.5)
                capture("\(name)-\(step)")
            }
            pull(-150, "2-scrolled")
            pull(-230, "3-further")
            pull(420, "4-top")
        }
        log("done")
    }

    /// Flings each version of the page up under its bar and back to its top, eight times, and then past its end. LAB_PAGE has the versions as name=address, with a space between two.
    @MainActor
    func testTrips() {
        for part in page.split(separator: " ") {
            let (name, address) = (part.prefix { $0 != "=" }, part.drop { $0 != "=" }.dropFirst())
            open(String(address))
            Thread.sleep(forTimeInterval: 1.5)
            let size = safari.frame.size
            for trip in 0..<8 {
                let velocity = XCUIGestureVelocity(rawValue: [1500, 2500, 4000, 6000][trip % 4])
                drag("\(name) \(trip) up", size.width / 2, size.height * 0.75, by: -240, velocity, hold: 0)
                if trip == 0 { capture("\(name)-up") }
                drag("\(name) \(trip) down", size.width / 2, size.height * 0.35, by: 300, velocity, hold: 0)
                drag("\(name) \(trip) down again", size.width / 2, size.height * 0.35, by: 300, velocity, hold: 0)
            }
            // To the page's end and past it, with the finger held there.
            for _ in 0..<3 { drag("\(name) to the end", size.width / 2, size.height * 0.8, by: -320, 6000, hold: 0) }
            drag("\(name) past the end", size.width / 2, size.height * 0.8, by: -260, 500, hold: 0.8)
        }
        log("done")
    }

    /// Flings the page up under its bar at five speeds, and back to its top at the same one each time.
    @MainActor
    func testFlicks() {
        open()
        Thread.sleep(forTimeInterval: 2)
        let size = safari.frame.size
        for speed in [150, 500, 1000, 2000, 4000] as [CGFloat] {
            let velocity = XCUIGestureVelocity(rawValue: speed)
            drag("up at \(Int(speed))", size.width / 2, size.height * 0.75, by: -220, velocity, hold: 0)
            Thread.sleep(forTimeInterval: 1.5)
            capture("up-\(Int(speed))")
            for _ in 0..<(speed > 500 ? 2 : 1) { drag("down at \(Int(speed))", size.width / 2, size.height * 0.35, by: 260, velocity, hold: 0) }
            Thread.sleep(forTimeInterval: 1.5)
            drag("to the top", size.width / 2, size.height * 0.3, by: size.height * 0.5, 1500, hold: 0)
            Thread.sleep(forTimeInterval: 1.5)
            capture("top-\(Int(speed))")
        }
        log("done")
    }

    /// Pulls a round glass button down, to the left and slantwise, and then presses it, each held for seven seconds while the script outside photographs the screen. LAB_PAGE is "native" for iOS's own buttons in the lab's app, or the address of a page that opens a picture by itself.
    @MainActor
    func testGlass() {
        guard page != "native" else {
            for kind in ["uikit", "style", "effect", "bar"] {
                let app = XCUIApplication()
                app.launchEnvironment["LAB_GLASS"] = kind
                app.launch()
                let button = app.buttons["glass"].firstMatch
                if button.waitForExistence(timeout: 30) { pull(app, button.frame, kind) } else { capture("\(kind)-missing") }
                app.terminate()
            }
            return log("done")
        }
        XCUIDevice.shared.system.open(URL(string: page)!)
        let close = safari.webViews.firstMatch.buttons["Close"].firstMatch
        for _ in 0..<4 where !close.waitForExistence(timeout: 20) { answerQuestions() }
        guard close.exists else { return capture("missing") }
        // The glass comes once its library has loaded.
        Thread.sleep(forTimeInterval: 3)
        pull(safari, close.frame, "x")
        log("done")
    }

    /// Opens an app's page, scrolls to its pictures and taps the first one with a finger, and takes the X as it rests.
    @MainActor
    func testTap() {
        open()
        Thread.sleep(forTimeInterval: 2)
        let size = safari.frame.size
        drag("up the page", size.width / 2, size.height * 0.75, by: -260)
        let web = safari.webViews.firstMatch
        let shots = (web.buttons.allElementsBoundByIndex + web.links.allElementsBoundByIndex + web.images.allElementsBoundByIndex).filter { $0.frame.height > 200 && $0.frame.width > 100 && $0.frame.minX >= 0 }
        log("pictures \(shots.prefix(4).map { "\($0.label) \($0.frame)" })")
        guard let shot = shots.first else { return capture("no-picture") }
        let y = min(max(shot.frame.midY, 120), size.height - 140)
        point(min(shot.frame.midX, size.width - 40), y).tap()
        let close = web.buttons["Close"].firstMatch
        guard close.waitForExistence(timeout: 15) else { return capture("not-open") }
        Thread.sleep(forTimeInterval: 4)
        log("close at \(close.frame)")
        capture("tapped")
        log("done")
    }

    @MainActor
    private func pull(_ app: XCUIApplication, _ box: CGRect, _ name: String) {
        log("\(name) at \(box)")
        capture("\(name)-rest")
        let start = app.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: box.midX, dy: box.midY))
        // The press comes last, because letting go on the page's button closes the picture.
        for (way, dx, dy) in [("down", 0, 420), ("left", -300, 0), ("slant", -160, 120), ("press", 0, 0)] as [(String, CGFloat, CGFloat)] {
            log("pull \(name) \(way)")
            try? "\(version)-\(name)-\(way)\n".write(toFile: (outDir as NSString).appendingPathComponent("shoot"), atomically: true, encoding: .utf8)
            start.press(forDuration: 0.3, thenDragTo: start.withOffset(CGVector(dx: dx, dy: dy)), withVelocity: 600, thenHoldForDuration: 7)
            Thread.sleep(forTimeInterval: 2)
        }
    }

    @MainActor
    func testTouch() {
        open()
        Thread.sleep(forTimeInterval: 1.5)
        let size = safari.frame.size
        log("screen \(size.width) x \(size.height)")
        drag("up the page", size.width / 2, size.height * 0.75, by: -260)
        capture("1-scrolled")

        // The bar's own button is the highest of the links with its name.
        let buttons = safari.webViews.firstMatch.links.matching(NSPredicate(format: "label CONTAINS '.ipa'")).allElementsBoundByIndex.map(\.frame).sorted { $0.minY < $1.minY }
        log("buttons at \(buttons)")
        if let button = buttons.first(where: { $0.minY > 0 && $0.minY < 130 }) {
            drag("down from the bar's button", button.midX, button.midY, by: 200)
            drag("down from the bar beside it", 40, button.midY, by: 120)
        }
        log("pinch")
        safari.webViews.firstMatch.pinch(withScale: 3, velocity: 1.5)
        Thread.sleep(forTimeInterval: 1)
        capture("2-pinched")
        log("end of touch")
        drag("past the top", size.width / 2, size.height * 0.4, by: size.height * 0.5, 500, hold: 1)
        capture("3-top")

        // To the end of the page and past it, with the finger held there, and the same at the top.
        for _ in 0..<4 { drag("up fast", size.width / 2, size.height * 0.8, by: -size.height * 0.6, 3000, hold: 0) }
        drag("past the end", size.width / 2, size.height * 0.8, by: -size.height * 0.5, 500, hold: 1)
        capture("4-end")
        log("done")
    }
}
