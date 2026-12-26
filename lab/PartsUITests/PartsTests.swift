import UIKit
import XCTest

/// LAB (accessibility-parts-lab, Dec 26, 2026): never merged. Second run: Apple's own setup page, ours, and the grays and main buttons SwiftUI and UIKit offer, with and without Increase Contrast, and then the ways a test can move VoiceOver's cursor.
final class PartsTests: XCTestCase {
    private let environment = ProcessInfo.processInfo.environment
    private var out: URL { environment["LAB_OUT"].map { URL(filePath: $0) } ?? .temporaryDirectory }
    private var suffix: String { environment["LAB_SUFFIX"] ?? "" }

    override func setUp() { continueAfterFailure = true }

    private func log(_ line: String) {
        print("[parts] \(line)")
        let url = out.appending(path: "log.txt")
        let old = (try? String(contentsOf: url, encoding: .utf8)) ?? ""
        try? (old + Date.now.formatted(.iso8601) + " \(suffix) " + line + "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    @MainActor
    private func picture(_ name: String) {
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: out.appending(path: name + suffix + ".png"))
    }

    @MainActor
    private func open(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        Thread.sleep(forTimeInterval: 4)
        return app
    }

    @MainActor
    func testStyles() {
        for page in ["apple", "ours", "styles"] {
            let app = open(["-page", page])
            picture(page)
            try? app.debugDescription.write(to: out.appending(path: page + suffix + "__tree.txt"), atomically: true, encoding: .utf8)
            var found: [String] = []
            try? app.performAccessibilityAudit(for: .contrast) { issue in
                found.append("\(issue.compactDescription): \(issue.element?.label ?? "no element")")
                return true
            }
            log("\(page): \(found)")
            app.terminate()
        }
    }

    @MainActor
    func testVoiceOver() {
        _ = open(["-assist", out.appending(path: "assist-vo.txt").path(), "-vo", "YES"])
        Thread.sleep(forTimeInterval: 4)
        log("VoiceOver runs: \(UIAccessibility.isVoiceOverRunning)")
        func drag(_ app: XCUIApplication, from: CGFloat, to: CGFloat, _ speed: CGFloat) {
            app.coordinate(withNormalizedOffset: CGVector(dx: from, dy: 0.68)).press(forDuration: 0, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: to, dy: 0.68)), withVelocity: XCUIGestureVelocity(speed), thenHoldForDuration: 0)
        }
        let ways: [(String, (XCUIApplication) -> Void)] = [
            ("keys", { $0.typeKey(.rightArrow, modifierFlags: [.control, .option]) }),
            ("swipe-fast", { $0.swipeRight(velocity: .fast) }),
            ("swipe-6000", { $0.swipeRight(velocity: XCUIGestureVelocity(6000)) }),
            ("drag-3000", { drag($0, from: 0.3, to: 0.7, 3000) }),
            ("drag-10000", { drag($0, from: 0.3, to: 0.7, 10000) }),
            ("drag-short", { drag($0, from: 0.4, to: 0.6, 5000) }),
        ]
        for (name, move) in ways {
            let app = open(["-page", "ours"])
            Thread.sleep(forTimeInterval: 2)
            picture("vo-\(name)-0")
            for step in 1...4 {
                let start = Date.now
                move(app)
                let took = Date.now.timeIntervalSince(start)
                Thread.sleep(forTimeInterval: 1.2)
                picture("vo-\(name)-\(step)")
                log("\(name) \(step) took \(took)")
            }
            app.terminate()
        }
    }

    @MainActor
    func testVoiceControl() {
        for overlay in 1...3 {
            _ = open(["-assist", out.appending(path: "assist-vc-\(overlay).txt").path(), "-vo", "NO", "-vc", "YES", "-overlay", "\(overlay)"])
            Thread.sleep(forTimeInterval: 8)
            picture("vc-host-\(overlay)")
            let app = open(["-page", "ours"])
            Thread.sleep(forTimeInterval: 3)
            picture("vc-ours-\(overlay)")
            app.terminate()
        }
    }
}
