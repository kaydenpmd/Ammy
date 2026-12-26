import UIKit
import XCTest

/// LAB (accessibility-lab-2, Dec 26, 2026): never merged. Runs the contrast part of Apple's own accessibility audit (performAccessibilityAudit) on every screen of Ammy, Albums and Nuzzle, and keeps a picture and the accessibility tree of each. Every finding goes to audit.tsv, and none fails the test.
final class AuditTests: XCTestCase {
    private let environment = ProcessInfo.processInfo.environment
    private var out: URL { environment["LAB_OUT"].map { URL(filePath: $0) } ?? .temporaryDirectory }
    private var suffix: String { environment["LAB_SUFFIX"] ?? "" }
    private var appName: String { environment["LAB_APP"] ?? "Ammy" }
    private var app: XCUIApplication { XCUIApplication(bundleIdentifier: "com.local." + appName.lowercased()) }
    private let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")

    override func setUp() { continueAfterFailure = true }

    private func write(_ line: String, to name: String) {
        let url = out.appending(path: name)
        if let handle = try? FileHandle(forWritingTo: url) {
            _ = try? handle.seekToEnd()
            try? handle.write(contentsOf: Data((line + "\n").utf8))
            try? handle.close()
        } else {
            try? (line + "\n").write(to: url, atomically: true, encoding: .utf8)
        }
    }

    private func log(_ line: String) {
        print("[audit] \(line)")
        write(Date.now.formatted(Date.ISO8601FormatStyle(includingFractionalSeconds: true)) + " \(appName)\(suffix): " + line, to: "log.txt")
    }

    private static func name(_ type: XCUIAccessibilityAuditType) -> String {
        switch type {
        case .contrast: "contrast"
        case .elementDetection: "element detection"
        case .hitRegion: "hit region"
        case .sufficientElementDescription: "description"
        case .dynamicType: "Dynamic Type"
        case .textClipped: "text clipped"
        case .trait: "trait"
        default: "type \(type.rawValue)"
        }
    }

    @MainActor
    private func audit(_ app: XCUIApplication, _ screen: String) {
        let file = "\(appName.lowercased())-\(screen)\(suffix)"
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: out.appending(path: file + ".png"))
        try? app.debugDescription.write(to: out.appending(path: file + "__tree.txt"), atomically: true, encoding: .utf8)
        var found = 0
        do {
            try app.performAccessibilityAudit(for: .contrast) { issue in
                found += 1
                let element = issue.element.map { "type \($0.elementType.rawValue) '\($0.label)' value '\($0.value as? String ?? "")' \($0.frame)" } ?? "no element"
                self.write([self.appName + self.suffix, screen, Self.name(issue.auditType), issue.compactDescription, element, issue.detailedDescription.replacingOccurrences(of: "\n", with: " ")].joined(separator: "\t"), to: "audit.tsv")
                return true
            }
            log("\(screen): \(found) findings")
        } catch {
            log("\(screen): the audit stopped: \(error)")
        }
    }

    /// Scrolls down with a finger that starts above the buttons at the foot of the screen, which take the drags that start on them. At AX5 the first lab's swipes began on Nuzzle's Stop, and its page didn't move.
    @MainActor
    private func scroll(_ app: XCUIApplication) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.14)), withVelocity: .slow, thenHoldForDuration: 0.2)
    }

    /// Audits what's on screen, then the rest of the page, a swipe at a time.
    @MainActor
    private func auditAll(_ app: XCUIApplication, _ screen: String) {
        audit(app, screen)
        var before = XCUIScreen.main.screenshot().pngRepresentation
        for page in 2...7 {
            scroll(app)
            Thread.sleep(forTimeInterval: 1.5)
            let after = XCUIScreen.main.screenshot().pngRepresentation
            if after == before { break }
            before = after
            audit(app, "\(screen)-\(page)")
        }
        for _ in 0..<7 { app.swipeDown(velocity: .fast) }
        Thread.sleep(forTimeInterval: 1)
    }

    @MainActor
    private func answerSystem(wait: TimeInterval) {
        for _ in 0..<3 {
            let alert = springboard.alerts.firstMatch
            guard alert.waitForExistence(timeout: wait) else { return }
            log("iOS asks: \(alert.label)")
            for label in ["Allow", "OK", "Allow Full Access"] where alert.buttons[label].firstMatch.exists {
                alert.buttons[label].firstMatch.tap()
                break
            }
            Thread.sleep(forTimeInterval: 1.5)
        }
    }

    @MainActor
    private func open(_ arguments: [String]) -> XCUIApplication {
        let app = app
        app.launchArguments = arguments
        app.launch()
        _ = app.wait(for: .runningForeground, timeout: 40)
        return app
    }

    @MainActor
    private func back(_ app: XCUIApplication) {
        app.navigationBars.buttons.element(boundBy: 0).tap()
        Thread.sleep(forTimeInterval: 1.5)
    }

    @MainActor
    func testScreens() {
        log("iOS says: more contrast \(UIAccessibility.isDarkerSystemColorsEnabled), less transparency \(UIAccessibility.isReduceTransparencyEnabled), bold text \(UIAccessibility.isBoldTextEnabled), less motion \(UIAccessibility.isReduceMotionEnabled), no color alone \(UIAccessibility.shouldDifferentiateWithoutColor), VoiceOver \(UIAccessibility.isVoiceOverRunning)")
        var app = open([])
        if app.staticTexts["App Analytics"].firstMatch.waitForExistence(timeout: 40) {
            Thread.sleep(forTimeInterval: 3)
            auditAll(app, "analytics")
        } else {
            log("no App Analytics page")
        }
        app.terminate()
        // At the largest text sizes the second run saw every other screen already.
        guard environment["LAB_SCREENS"] != "analytics" else { log("done"); return }
        switch appName {
        case "Ammy":
            app = open(["-ShareLog", "NO"])
            answerSystem(wait: 6)
            auditAll(app, "main-empty")
            app.terminate()
            app = open(["-relay_endpoint", "https://\(environment["LAB_HOST"] ?? "")/now-playing", "-demoStoreID", environment["LAB_SONG"] ?? "", "-ShareLog", "NO"])
            answerSystem(wait: 4)
            let playing = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'Now Playing'")).firstMatch
            log("the song came: \(playing.waitForExistence(timeout: 40)), '\(playing.exists ? playing.label : "")'")
            answerSystem(wait: 3)
            Thread.sleep(forTimeInterval: 3)
            auditAll(app, "main-song")
            let history = app.buttons["History"].firstMatch
            for _ in 0..<5 where !(history.exists && history.isHittable) { scroll(app) }
            if history.exists { history.tap(); Thread.sleep(forTimeInterval: 2); auditAll(app, "history"); back(app) } else { log("no History") }
            let scan = app.buttons["Scan QR Code"].firstMatch
            for _ in 0..<5 where !(scan.exists && scan.isHittable) { scroll(app) }
            if scan.exists, scan.isHittable { scan.tap(); answerSystem(wait: 4); Thread.sleep(forTimeInterval: 1); audit(app, "scanner") } else { log("no Scan QR Code") }
        case "Albums":
            app = open(["-ShareLog", "NO"])
            answerSystem(wait: 4)
            audit(app, "library-empty")
            app.terminate()
            app = open(["-demoAlbumIDs", environment["LAB_ALBUMS"] ?? "", "-ShareLog", "NO"])
            let cover = app.descendants(matching: .any).matching(identifier: "album with cover").firstMatch
            log("a cover came: \(cover.waitForExistence(timeout: 90))")
            Thread.sleep(forTimeInterval: 6)
            audit(app, "library")
            if cover.exists {
                cover.press(forDuration: 1.2)
                Thread.sleep(forTimeInterval: 2)
                audit(app, "library-menu")
                app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.03)).tap()
                Thread.sleep(forTimeInterval: 1.5)
            }
            log("the bar's buttons: \(app.navigationBars.buttons.allElementsBoundByIndex.map(\.label))")
            let add = app.buttons["Add Album"].firstMatch
            guard add.waitForExistence(timeout: 5) else { log("no Add Album"); break }
            add.tap()
            Thread.sleep(forTimeInterval: 2.5)
            audit(app, "add-album")
            // With something in the field the checkmark is blue, and a link that isn't one shows the gray line under it.
            let field = app.textFields.firstMatch
            guard field.waitForExistence(timeout: 5) else { log("no Link field"); break }
            field.tap()
            field.typeText("music")
            Thread.sleep(forTimeInterval: 1.5)
            audit(app, "add-album-typed")
            app.navigationBars.buttons["Done"].firstMatch.tap()
            Thread.sleep(forTimeInterval: 1.5)
            audit(app, "add-album-problem")
        default:
            app = open(["-demo", "-ShareLog", "NO"])
            answerSystem(wait: 4)
            log("Stop came: \(app.buttons["Stop"].firstMatch.waitForExistence(timeout: 20))")
            Thread.sleep(forTimeInterval: 2)
            auditAll(app, "main")
            let page = app.buttons["Log"].firstMatch
            for _ in 0..<7 where !(page.exists && page.isHittable) { scroll(app) }
            if page.exists { page.tap(); Thread.sleep(forTimeInterval: 2); audit(app, "log"); back(app) } else { log("no Log") }
        }
        app.terminate()
        log("done")
    }
}
