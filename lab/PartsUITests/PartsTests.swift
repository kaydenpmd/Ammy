import XCTest

/// LAB (accessibility-parts-lab, Dec 26, 2026): never merged. The accessibility tree and a picture of each way to place BlurStart's word, then Apple's own setup page and ours at iOS's large text sizes, scrolled to the end.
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
    private func keep(_ name: String, _ app: XCUIApplication) {
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: out.appending(path: name + suffix + ".png"))
        try? app.debugDescription.write(to: out.appending(path: name + suffix + "__tree.txt"), atomically: true, encoding: .utf8)
    }

    @MainActor
    private func open(_ arguments: [String]) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = arguments
        app.launch()
        Thread.sleep(forTimeInterval: 2.5)
        return app
    }

    @MainActor
    func testDots() {
        for variant in 0...12 {
            let app = open(["-page", "dots", "-variant", "\(variant)"])
            keep(String(format: "dots-%02d", variant), app)
            let odd = app.staticTexts.allElementsBoundByIndex.filter { !$0.label.hasPrefix("Row") }.map { "'\($0.label)' \($0.frame)" }
            var found: [String] = []
            try? app.performAccessibilityAudit(for: .all) { issue in
                found.append("\(issue.compactDescription) \(issue.element?.label ?? "no element")")
                return true
            }
            log("dots \(variant): other words \(odd), findings \(found.filter { !$0.contains("Row") })")
            app.terminate()
        }
    }

    @MainActor
    func testPages() {
        for page in ["apple", "ours"] {
            let app = open(["-page", page])
            Thread.sleep(forTimeInterval: 1.5)
            keep(page + "-1", app)
            var before = XCUIScreen.main.screenshot().pngRepresentation
            for part in 2...6 {
                app.swipeUp(velocity: .slow)
                Thread.sleep(forTimeInterval: 1.5)
                let after = XCUIScreen.main.screenshot().pngRepresentation
                if after == before { break }
                before = after
                keep(page + "-\(part)", app)
            }
            log("\(page): buttons \(app.buttons.allElementsBoundByIndex.map { "\($0.label) \($0.frame)" })")
            app.terminate()
        }
    }
}
