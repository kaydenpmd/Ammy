import UIKit
import XCTest

/// LAB (accessibility-voiceover-lab, Dec 26, 2026): never merged. Turns on the simulator's VoiceOver with its caption panel, finds a way to move its cursor to the next element, and walks through each screen of the app with it. Each picture shows the cursor and, in the panel, what VoiceOver says. Where no way works, it taps each element instead, which moves the cursor there.
final class VoiceOverTests: XCTestCase {
    private typealias Move = (name: String, run: @MainActor (XCUIApplication) -> Void)

    private let environment = ProcessInfo.processInfo.environment
    private var out: URL { environment["LAB_OUT"].map { URL(filePath: $0) } ?? .temporaryDirectory }
    private var appName: String { environment["LAB_APP"] ?? "Ammy" }
    private var lines: [String] = []

    override func setUp() { continueAfterFailure = true }

    private func log(_ line: String) {
        print("[voiceover] \(line)")
        lines.append(Date.now.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)) + " " + line)
        try? lines.joined(separator: "\n").write(to: out.appending(path: "voiceover-\(appName).txt"), atomically: true, encoding: .utf8)
    }

    @MainActor
    @discardableResult
    private func picture(_ name: String) -> Data {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try? png.write(to: out.appending(path: "\(appName)-\(name).png"))
        return png
    }

    @MainActor
    private var moves: [Move] {
        func flick(_ from: CGFloat, _ to: CGFloat, _ speed: CGFloat) -> @MainActor (XCUIApplication) -> Void {
            { app in
                app.coordinate(withNormalizedOffset: CGVector(dx: from, dy: 0.4)).press(forDuration: 0, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: to, dy: 0.4)), withVelocity: XCUIGestureVelocity(speed), thenHoldForDuration: 0)
            }
        }
        return [
            ("keys", { $0.typeKey(.rightArrow, modifierFlags: [.control, .option]) }),
            ("swipe-fast", { $0.swipeRight(velocity: .fast) }),
            ("swipe-6000", { $0.swipeRight(velocity: XCUIGestureVelocity(6000)) }),
            ("flick-1500", flick(0.35, 0.65, 1500)),
            ("flick-4000", flick(0.3, 0.7, 4000)),
            ("flick-short", flick(0.45, 0.6, 1000)),
        ]
    }

    @MainActor
    private func open(_ arguments: [String], wait: TimeInterval) -> XCUIApplication {
        let app = XCUIApplication(bundleIdentifier: "com.local." + appName.lowercased())
        app.terminate()
        app.launchArguments = arguments
        app.launch()
        Thread.sleep(forTimeInterval: wait)
        return app
    }

    /// A way counts when two moves in a row each change the picture. A drag that VoiceOver takes for a finger exploring the screen changes it once.
    @MainActor
    private func findMove() -> Move? {
        for move in moves {
            let app = open([], wait: 6)
            var pictures = [picture("way-\(move.name)-0")]
            for step in 1...2 {
                move.run(app)
                Thread.sleep(forTimeInterval: 2)
                pictures.append(picture("way-\(move.name)-\(step)"))
            }
            let works = pictures[0] != pictures[1] && pictures[1] != pictures[2]
            log("\(move.name): the picture changed \(pictures[0] != pictures[1]), \(pictures[1] != pictures[2])")
            if works { return move }
        }
        return nil
    }

    @MainActor
    private func see(_ app: XCUIApplication, _ screen: String, with move: Move?, steps: Int) {
        try? app.debugDescription.write(to: out.appending(path: "\(appName)-\(screen)__tree.txt"), atomically: true, encoding: .utf8)
        var last = picture("\(screen)-00")
        if let move {
            for step in 1...steps {
                move.run(app)
                Thread.sleep(forTimeInterval: 1.8)
                let now = picture(String(format: "%@-%02d", screen, step))
                if now == last { log("\(screen): the cursor stayed at step \(step)"); break }
                last = now
            }
        }
        let kinds: [XCUIElement.ElementType] = [.staticText, .image, .button, .switch, .slider, .textField, .segmentedControl]
        var step = 0
        for kind in kinds {
            for element in app.descendants(matching: kind).allElementsBoundByIndex where step < 30 {
                guard element.exists, element.isHittable else { continue }
                step += 1
                log("\(screen) tap \(step): type \(kind.rawValue) '\(element.label)' value '\(element.value as? String ?? "")' \(element.frame)")
                element.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap()
                Thread.sleep(forTimeInterval: 1.6)
                picture(String(format: "%@-tap-%02d", screen, step))
            }
        }
        log("\(screen): done")
    }

    @MainActor
    func testWalk() {
        let host = XCUIApplication()
        host.launchArguments = ["-voiceover", out.appending(path: "voiceover-settings.txt").path()]
        host.launch()
        Thread.sleep(forTimeInterval: 8)
        log("VoiceOver runs: \(UIAccessibility.isVoiceOverRunning)")
        picture("host")
        let move = findMove()
        log("the way: \(move?.name ?? "none")")
        see(open([], wait: 6), "analytics", with: move, steps: 8)
        let arguments: [String] = switch appName {
        case "Ammy": ["-relay_endpoint", "https://\(environment["LAB_HOST"] ?? "")/now-playing", "-demoStoreID", environment["LAB_SONG"] ?? "", "-ShareLog", "NO"]
        case "Albums": ["-demoAlbumIDs", environment["LAB_ALBUMS"] ?? "", "-ShareLog", "NO"]
        default: ["-demo", "-ShareLog", "NO"]
        }
        let app = open(arguments, wait: 15)
        see(app, "main", with: move, steps: 26)
        // With VoiceOver on, a tap moves the cursor to a button and a double tap presses it.
        let name = appName == "Albums" ? "Add Album" : appName == "Ammy" ? "History" : "Log"
        let button = app.buttons[name].firstMatch
        guard button.exists, button.isHittable else { log("no \(name) on screen"); return }
        button.tap()
        Thread.sleep(forTimeInterval: 1.5)
        button.doubleTap()
        Thread.sleep(forTimeInterval: 3)
        see(app, name.lowercased().replacingOccurrences(of: " ", with: "-"), with: move, steps: 8)
    }
}
