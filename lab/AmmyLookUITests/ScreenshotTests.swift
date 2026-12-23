import UIKit
import XCTest

/// LAB (look-audit, Dec 16, 2026): never merged. Photographs Ammy's screens and Apple's for the look audit.
///
/// `testAccess` photographs a first launch: the system's question about Media & Apple Music, then Ammy's prompt after Don't Allow. The workflow installs Ammy afresh before it and grants the access after it.
///
/// `testScreens` photographs every other screen of Ammy, each from a fresh launch, in the states a person sees: nothing set up; a session sending a song, at the top of the page and at its end; stopped; the keyboard for the URL and for the key, and a changed key; the Use HTTPS? alert; a failure; History, its Failures filter, the question before Clear and the page once cleared; and a session at two larger text sizes.
///
/// `testReferences` photographs the Apple screens Ammy's are measured against: Settings' first page, also at the two larger text sizes, General, About, Add VPN Configuration, and Contacts' New Contact.
///
/// Five more tests photograph the Apple screens that settle what the Dec 6, 2026, recheck left for the audit: `testSafariHistory` (History, its Clear and its empty list), `testFiles` (an empty Recents and Browse's rows), `testAccountForm` (Calendar's Add CalDAV Account), `testScreenTime` (a Week and Day control at the top of a pushed page) and `testWelcome` (first-run pages with iOS's own wide button).
///
/// `testStopFrame` (stop-frame-lab, Dec 22 and 23, 2026) measures Stop's frame beside Restart in main's bar and in five other versions of it, of the twelve that Ammy builds on that branch.
///
/// The workflow runs each test once in dark mode and once in light, and says which in LAB_SUFFIX. It also runs a receiver on the Mac at https://localhost:8443 (lab/receiver.py) that answers as Issun does: 204 at /now-playing and 401 at /wrong-key/now-playing. Everything goes to LAB_OUT: a picture per step, each screen's accessibility tree, and a log of every step (seconds since 1970).
final class ScreenshotTests: XCTestCase {
    private var outDir: String { ProcessInfo.processInfo.environment["LAB_OUT"] ?? NSTemporaryDirectory() }
    private var suffix: String { ProcessInfo.processInfo.environment["LAB_SUFFIX"] ?? "" }
    private var installed: Set<String> {
        Set((ProcessInfo.processInfo.environment["LAB_APPS"] ?? "").split(separator: ",").map(String.init))
    }
    private var lines: [String] = []
    private var logName = "log.txt"

    private static let ammy = "com.local.ammy"
    private static let sending = "https://localhost:8443/now-playing"
    private static let refusing = "https://localhost:8443/wrong-key/now-playing"
    /// "Don't Chart" by Cardi B, one of the songs the owner offered for pictures, as in the listing's pictures. The catalog marks it explicit, so the E shows after its title. Ammy's DemoSong.swift fetches it from the catalog.
    private static let song = "6812477308"
    /// The largest of the five ordinary text sizes, and the third of the five larger accessibility sizes.
    private static let textSizes = [("UICTContentSizeCategoryXXXL", "xxxl"), ("UICTContentSizeCategoryAccessibilityXL", "ax3")]
    private static let refusals = ["Don’t Allow", "Don't Allow", "Not Now"]

    override func setUp() {
        continueAfterFailure = true
    }

    private func now() -> String { String(format: "%.3f", Date().timeIntervalSince1970) }

    private func write(_ text: String, to name: String) {
        try? text.write(toFile: (outDir as NSString).appendingPathComponent(name), atomically: true, encoding: .utf8)
    }

    private func log(_ line: String) {
        lines.append("\(now()) \(line)")
        print("[lab] \(line)")
        write(lines.joined(separator: "\n") + "\n", to: logName)
    }

    @MainActor
    private func shot(_ name: String) {
        let data = XCUIScreen.main.screenshot().pngRepresentation
        try? data.write(to: URL(fileURLWithPath: outDir).appendingPathComponent(name + suffix + ".png"))
        log("shot \(name)")
    }

    /// A picture of the screen and the app's accessibility tree, under one name.
    @MainActor
    private func capture(_ app: XCUIApplication, _ name: String) {
        shot(name)
        write(app.debugDescription, to: name + suffix + "__tree.txt")
    }

    /// One slow drag up the middle of the screen, so the page rests where the finger lifts.
    @MainActor
    private func scrollUp(_ app: XCUIApplication) {
        drag(app, from: 0.7, to: 0.25)
    }

    @MainActor
    private func scrollDown(_ app: XCUIApplication) {
        drag(app, from: 0.3, to: 0.75)
    }

    @MainActor
    private func drag(_ app: XCUIApplication, from: CGFloat, to: CGFloat) {
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: from))
            .press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: to)),
                   withVelocity: .slow, thenHoldForDuration: 0.3)
        Thread.sleep(forTimeInterval: 1.5)
    }

    /// Answers the system question on screen with the first of `answers` it offers, if one comes within `wait` seconds, and photographs it first when `name` is given. False when none came.
    @MainActor
    @discardableResult
    private func answerSystemQuestion(_ answers: [String], wait: TimeInterval, photograph name: String? = nil) -> Bool {
        let springboard = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        let alert = springboard.alerts.firstMatch
        guard alert.waitForExistence(timeout: wait) else { return false }
        log("system question '\(alert.label)'")
        if let name {
            Thread.sleep(forTimeInterval: 0.5)
            shot(name)
            write(springboard.debugDescription, to: name + suffix + "__tree.txt")
        }
        for answer in answers {
            let button = alert.buttons[answer].firstMatch
            if button.exists {
                button.tap()
                log("answered '\(answer)'")
                Thread.sleep(forTimeInterval: 1.5)
                return true
            }
        }
        log("the system question has none of \(answers)")
        return false
    }

    /// Taps the button with this label, scrolling the page up to find it. `left` taps the left end of a row, clear of the bar's buttons. False when it never turns up.
    @MainActor
    @discardableResult
    private func tapButton(_ label: String, in app: XCUIApplication, left: Bool = false) -> Bool {
        let button = app.buttons[label].firstMatch
        for _ in 0..<3 {
            if button.waitForExistence(timeout: 3) && button.isHittable {
                log("tapping '\(label)' at \(button.frame)")
                if left {
                    button.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.5)).tap()
                } else {
                    button.tap()
                }
                Thread.sleep(forTimeInterval: 2)
                return true
            }
            scrollUp(app)
        }
        log("no '\(label)' to tap")
        return false
    }

    // MARK: Ammy

    /// Launches Ammy with this saved address, which it starts sending to by itself when there is one, and waits for it to settle.
    @MainActor
    private func launch(endpoint: String, song: Bool = true, textSize: String? = nil) -> XCUIApplication {
        let app = XCUIApplication(bundleIdentifier: Self.ammy)
        app.launchArguments = ["-relay_endpoint", endpoint, "-demoStoreID", song ? Self.song : ""]
        if let textSize { app.launchArguments += ["-UIPreferredContentSizeCategoryName", textSize] }
        app.launch()
        _ = app.wait(for: .runningForeground, timeout: 20)
        log("launched with \(app.launchArguments)")
        Thread.sleep(forTimeInterval: 2.5)
        // The question about notifications comes with the first session.
        answerSystemQuestion(["Allow"], wait: 1, photograph: "alert-notifications")
        return app
    }

    /// Drags the page up until its scroll bar reads 100%, or five times, so the picture shows the end of the page (run 49926508884's AX3 end stopped at 58%).
    @MainActor
    private func scrollToEnd(_ app: XCUIApplication) {
        let bar = app.otherElements.matching(NSPredicate(format: "label BEGINSWITH 'Vertical scroll bar'")).firstMatch
        for _ in 0..<5 {
            scrollUp(app)
            let value = bar.exists ? (bar.value as? String ?? "") : ""
            log("scrolled, the scroll bar reads '\(value)'")
            if value.isEmpty || value == "100%" { return }
        }
    }

    /// Waits for the Endpoint row to read `status`, answering any system question on the way. VoiceOver reads the row as one element, "Endpoint, Connected" (run 49926508884).
    @MainActor
    @discardableResult
    private func waitForStatus(_ app: XCUIApplication, _ status: String, timeout: TimeInterval = 20) -> Bool {
        let row = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH %@", ", " + status)).firstMatch
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if row.exists {
                log("Endpoint reads '\(status)'")
                // The song's cover arrives after the song.
                Thread.sleep(forTimeInterval: 1.5)
                return true
            }
            answerSystemQuestion(["Allow"], wait: 0.5, photograph: "alert-notifications")
        }
        log("Endpoint didn't read '\(status)' in \(Int(timeout)) s")
        return false
    }

    /// LAB (stop-frame-lab, Dec 22, 2026): Stop's and Restart's frames as the accessibility tree has them, and whether each is hittable, which XCUITest decides by asking the app for the element at a point inside the frame.
    @MainActor
    private func logFrames(_ app: XCUIApplication, _ when: String) {
        for label in ["Stop", "Restart", "Start"] {
            let button = app.buttons[label].firstMatch
            if button.exists {
                log("\(when): \(label) \(button.frame) hittable \(button.isHittable) enabled \(button.isEnabled)")
            }
        }
    }

    /// LAB (stop-frame-lab, Dec 22 and 23, 2026): Stop's frame beside Restart in versions of the bar that Ammy builds for -labStopVariant (AmmyApp.swift, labVariant). Each launch sends a song and types into the Key field, which brings Restart beside Stop. Both frames are logged 0.5 and 2 seconds after the typing and 2 seconds after the keyboard goes down, with a picture and the tree at 2 seconds and after the keyboard goes down. Then the typing is deleted, which takes Restart away, and the frames are logged again, with the keyboard up and down. stop-frame-lab.yml records the screen meanwhile.
    @MainActor
    func testStopFrame() {
        logName = "stop-frame\(suffix).txt"
        // The second round, on Dec 23, 2026: main's bar, the two versions the first round found right frames in, and three new ones. On about one simulator in nine, iOS never asks about notifications and no session starts for minutes, which cost the first round its measurements of main's bar. So one launch first waits up to five minutes for a session, and the versions are measured after it.
        let warmUp = XCUIApplication(bundleIdentifier: Self.ammy)
        warmUp.launchArguments = ["-relay_endpoint", Self.sending, "-demoStoreID", Self.song, "-labStopVariant", "0"]
        warmUp.launch()
        _ = warmUp.wait(for: .runningForeground, timeout: 20)
        log("warm-up: launched")
        Thread.sleep(forTimeInterval: 2.5)
        answerSystemQuestion(["Allow"], wait: 1)
        waitForStatus(warmUp, "Connected", timeout: 300)
        warmUp.terminate()
        // The versions come from stop-frame-lab.yml, which runs any that went unmeasured once more.
        let variants = (ProcessInfo.processInfo.environment["LAB_VARIANTS"] ?? "0").split(separator: ",").compactMap { Int($0) }
        for variant in variants {
            let app = XCUIApplication(bundleIdentifier: Self.ammy)
            app.launchArguments = ["-relay_endpoint", Self.sending, "-demoStoreID", Self.song, "-labStopVariant", String(variant)]
            app.launch()
            _ = app.wait(for: .runningForeground, timeout: 20)
            log("variant \(variant): launched with \(app.launchArguments)")
            Thread.sleep(forTimeInterval: 2.5)
            answerSystemQuestion(["Allow"], wait: 1)
            waitForStatus(app, "Connected", timeout: 60)
            logFrames(app, "variant \(variant) alone")
            let key = app.secureTextFields["Key"]
            guard key.waitForExistence(timeout: 5) else {
                log("variant \(variant): no Key field")
                app.terminate()
                continue
            }
            key.tap()
            Thread.sleep(forTimeInterval: 2)
            // Typing into a field without the focus fails the whole test, and the variants after this one would go unmeasured.
            guard app.keyboards.firstMatch.exists else {
                log("variant \(variant): no keyboard after tapping the Key field")
                app.terminate()
                continue
            }
            logFrames(app, "variant \(variant) alone, keyboard up")
            // The recording is matched to these lines by their times.
            log("variant \(variant): typing, which splits the bar")
            key.typeText("lab")
            Thread.sleep(forTimeInterval: 0.5)
            logFrames(app, "variant \(variant) split +0.5 s")
            Thread.sleep(forTimeInterval: 1.5)
            logFrames(app, "variant \(variant) split +2 s")
            capture(app, "v\(variant)-split-keyboard")
            key.typeText("\n")
            Thread.sleep(forTimeInterval: 2)
            logFrames(app, "variant \(variant) split, keyboard down")
            capture(app, "v\(variant)-split")
            // Back to the saved key, which takes Restart away again.
            key.tap()
            Thread.sleep(forTimeInterval: 2)
            if app.keyboards.firstMatch.exists {
                log("variant \(variant): deleting, which joins the bar")
                key.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: 3))
                Thread.sleep(forTimeInterval: 2)
                logFrames(app, "variant \(variant) joined, keyboard up")
                key.typeText("\n")
                Thread.sleep(forTimeInterval: 2)
                logFrames(app, "variant \(variant) joined, keyboard down")
                // A tap on Stop's frame still reaches the glass button, which ammy.log says with "Stop pressed".
                let stop = app.buttons["Stop"].firstMatch
                if stop.exists, stop.isHittable {
                    log("variant \(variant): tapping Stop")
                    stop.tap()
                    Thread.sleep(forTimeInterval: 2)
                    logFrames(app, "variant \(variant) after tapping Stop")
                } else {
                    log("variant \(variant): Stop can't be tapped, exists \(stop.exists)")
                }
            } else {
                log("variant \(variant): no keyboard after tapping the Key field again")
            }
            app.terminate()
        }
        log("done")
    }

    @MainActor
    func testAccess() {
        logName = "access\(suffix).txt"
        let app = XCUIApplication(bundleIdentifier: Self.ammy)
        app.launchArguments = ["-relay_endpoint", "", "-demoStoreID", ""]
        app.launch()
        _ = app.wait(for: .runningForeground, timeout: 20)
        log("launched with \(app.launchArguments)")
        Thread.sleep(forTimeInterval: 1)
        // Ammy asks as it opens. If it waits instead, its own prompt and Continue come first.
        if !answerSystemQuestion(Self.refusals, wait: 8, photograph: "access-question") {
            log("no question about Media & Apple Music at launch")
            capture(app, "access-prompt")
            if tapButton("Continue", in: app) {
                answerSystemQuestion(Self.refusals, wait: 8, photograph: "access-question")
            }
        }
        Thread.sleep(forTimeInterval: 1.5)
        capture(app, "access-refused")
        app.terminate()
        log("done")
    }

    @MainActor
    func testScreens() {
        logName = "screens\(suffix).txt"

        // Nothing set up: no address and nothing playing.
        var app = launch(endpoint: "", song: false)
        capture(app, "empty")
        scrollUp(app)
        capture(app, "empty-end")
        app.terminate()

        // A session sending a song, at the top of the page and at its end, then stopped there.
        app = launch(endpoint: Self.sending)
        waitForStatus(app, "Connected")
        capture(app, "sending")
        scrollUp(app)
        capture(app, "sending-end")
        if tapButton("Stop", in: app) {
            capture(app, "stopped-end")
            scrollDown(app)
            capture(app, "stopped")
        }
        app.terminate()

        // The keyboard for the URL. Then, from a new launch, the keyboard for the key, then a changed key, which brings Restart beside Stop. On a phone the Key field is behind the bar while the URL's keyboard is up, because Status has been the first row above URL and Key since Dec 17, 2026. In run 50255664502 the tap meant for the Key field pressed Stop on the SE and the 17e, so the key is tapped from a page with no keyboard. iOS leaves the keyboard out of a picture while a secure field has the focus, so the trees have the key's frames.
        app = launch(endpoint: Self.sending)
        waitForStatus(app, "Connected")
        let url = app.textFields["URL"]
        if url.waitForExistence(timeout: 5) {
            url.tap()
            Thread.sleep(forTimeInterval: 2)
            capture(app, "keyboard-url")
        } else {
            log("no URL field")
        }
        app.terminate()

        app = launch(endpoint: Self.sending)
        waitForStatus(app, "Connected")
        let key = app.secureTextFields["Key"]
        if key.waitForExistence(timeout: 5) {
            key.tap()
            Thread.sleep(forTimeInterval: 2)
            capture(app, "keyboard-key")
            // Typing into a field without the focus fails the whole test, and the screens after this one would go unphotographed.
            if app.keyboards.firstMatch.exists {
                key.typeText("lab")
                Thread.sleep(forTimeInterval: 1.5)
                capture(app, "keyboard-key-changed")
                key.typeText("\n")
                Thread.sleep(forTimeInterval: 2)
                capture(app, "changed")
            } else {
                log("no keyboard after tapping the Key field")
            }
        } else {
            log("no Key field")
        }
        app.terminate()

        // An address typed without https://, then Start: the Use HTTPS? alert.
        app = launch(endpoint: "")
        let field = app.textFields["URL"]
        if field.waitForExistence(timeout: 5) {
            field.tap()
            field.typeText("localhost:8443/now-playing")
            Thread.sleep(forTimeInterval: 1.5)
            capture(app, "keyboard-url-typed")
            if tapButton("Start", in: app), app.alerts.firstMatch.waitForExistence(timeout: 5) {
                Thread.sleep(forTimeInterval: 1)
                capture(app, "alert-https")
                tapButton("Use HTTPS", in: app)
                waitForStatus(app, "Connected")
                capture(app, "after-https")
            } else {
                log("no Use HTTPS? alert")
            }
        } else {
            log("no URL field")
        }
        app.terminate()

        // A receiver that refuses the key: the failure alert, then the screen behind it.
        app = launch(endpoint: Self.refusing)
        if app.alerts.firstMatch.waitForExistence(timeout: 15) {
            Thread.sleep(forTimeInterval: 1)
            capture(app, "alert-failure")
            tapButton("OK", in: app)
        } else {
            log("no failure alert")
        }
        capture(app, "failed")
        app.terminate()

        // History, its Failures filter, the question before Clear, and the page once cleared.
        app = launch(endpoint: "", song: false)
        scrollUp(app)
        if tapButton("History", in: app, left: true) {
            capture(app, "history")
            if tapButton("Failures", in: app) {
                capture(app, "history-failures")
                tapButton("All", in: app)
            }
            if tapButton("Clear", in: app) {
                capture(app, "history-clear")
                if tapButton("Clear History", in: app) {
                    capture(app, "history-empty")
                }
            }
        }
        app.terminate()

        // A session at the two larger text sizes.
        for (size, name) in Self.textSizes {
            app = launch(endpoint: Self.sending, textSize: size)
            waitForStatus(app, "Connected")
            capture(app, "sending-" + name)
            scrollToEnd(app)
            capture(app, "sending-\(name)-end")
            app.terminate()
        }
        log("done")
    }

    // MARK: Apple's screens

    /// Opens one of Apple's apps. Nil when the simulator doesn't have it, because launching a missing app ends the test.
    @MainActor
    private func open(_ bundle: String, _ tag: String, textSize: String? = nil) -> XCUIApplication? {
        guard installed.isEmpty || installed.contains(bundle) else {
            log("\(tag): \(bundle) is not installed")
            return nil
        }
        let app = XCUIApplication(bundleIdentifier: bundle)
        if let textSize { app.launchArguments = ["-UIPreferredContentSizeCategoryName", textSize] }
        app.launch()
        _ = app.wait(for: .runningForeground, timeout: 20)
        log("\(tag): opened \(bundle) with \(app.launchArguments)")
        Thread.sleep(forTimeInterval: 3)
        answerSystemQuestion(Self.refusals, wait: 1)
        return app
    }

    /// Goes back until the page is titled `title`, because Settings opens on whatever page it showed last.
    @MainActor
    private func backTo(_ title: String, in app: XCUIApplication) {
        for _ in 0..<5 {
            let bar = app.navigationBars.firstMatch
            guard bar.exists, bar.identifier != title else { return }
            let back = bar.buttons.firstMatch
            guard back.exists else { return }
            log("back from '\(bar.identifier)'")
            back.tap()
            Thread.sleep(forTimeInterval: 1.5)
        }
    }

    /// Taps the first of these buttons on screen, by label or identifier, without scrolling. False when none comes within `wait` seconds.
    @MainActor
    @discardableResult
    private func tapFirst(_ names: [String], in app: XCUIApplication, wait: TimeInterval = 3) -> Bool {
        let deadline = Date().addingTimeInterval(wait)
        repeat {
            for name in names {
                let button = app.buttons.matching(NSPredicate(format: "label == %@ OR identifier == %@", name, name)).firstMatch
                if button.exists && button.isHittable {
                    log("tapping '\(name)' at \(button.frame)")
                    button.tap()
                    Thread.sleep(forTimeInterval: 2.5)
                    return true
                }
            }
            Thread.sleep(forTimeInterval: 0.5)
        } while Date() < deadline
        log("none of \(names) to tap")
        return false
    }

    /// Taps the first button, cell or text whose label starts with `label`, scrolling down the page to find it unless `scroll` is false, as in a menu that a drag would close. False when it never turns up.
    @MainActor
    @discardableResult
    private func tapLabel(_ label: String, in app: XCUIApplication, scroll: Bool = true) -> Bool {
        let predicate = NSPredicate(format: "label BEGINSWITH %@", label)
        for _ in 0..<(scroll ? 6 : 1) {
            for query in [app.buttons, app.cells, app.staticTexts] {
                let match = query.matching(predicate).firstMatch
                if match.exists && match.isHittable {
                    log("tapping '\(match.label)'")
                    match.tap()
                    Thread.sleep(forTimeInterval: 2.5)
                    return true
                }
            }
            if scroll { scrollUp(app) }
        }
        log("no '\(label)' to tap")
        return false
    }

    /// Presses a first-run page's own button a few times over.
    @MainActor
    private func walkWelcome(_ app: XCUIApplication, _ tag: String) {
        for step in 1...3 {
            let candidates = ["Continue", "Get Started", "Not Now", "Next", "OK", "Done"]
            guard let label = candidates.first(where: { app.buttons[$0].firstMatch.exists }) else { return }
            log("\(tag) welcome \(step): '\(label)'")
            app.buttons[label].firstMatch.tap()
            Thread.sleep(forTimeInterval: 2.5)
            answerSystemQuestion(Self.refusals, wait: 1)
        }
    }

    @MainActor
    func testReferences() {
        logName = "references\(suffix).txt"
        if let settings = open("com.apple.Preferences", "ref-settings") {
            backTo("Settings", in: settings)
            capture(settings, "ref-settings")
            scrollUp(settings)
            capture(settings, "ref-settings-scrolled")
            scrollDown(settings)
            scrollDown(settings)
            if tapLabel("General", in: settings) {
                capture(settings, "ref-general")
                if tapLabel("About", in: settings) {
                    capture(settings, "ref-about")
                    scrollUp(settings)
                    capture(settings, "ref-about-scrolled")
                    backTo("General", in: settings)
                }
                // Text fields in a grouped form, with Required in the empty ones.
                if tapLabel("VPN & Device Management", in: settings), tapLabel("VPN", in: settings),
                   tapLabel("Add VPN Configuration", in: settings) {
                    capture(settings, "ref-vpn-add")
                    let first = settings.textFields.firstMatch
                    if first.exists {
                        first.tap()
                        Thread.sleep(forTimeInterval: 2)
                        capture(settings, "ref-vpn-add-keyboard")
                    }
                    let cancel = settings.buttons["Cancel"].firstMatch
                    if cancel.exists { cancel.tap() }
                }
            }
            settings.terminate()
        }
        for (size, name) in Self.textSizes {
            if let settings = open("com.apple.Preferences", "ref-settings", textSize: size) {
                backTo("Settings", in: settings)
                capture(settings, "ref-settings-" + name)
                settings.terminate()
            }
        }
        if let contacts = open("com.apple.MobileAddressBook", "ref-contacts") {
            walkWelcome(contacts, "ref-contacts")
            capture(contacts, "ref-contacts")
            let add = contacts.buttons["Add"].firstMatch
            if add.waitForExistence(timeout: 5) {
                add.tap()
                Thread.sleep(forTimeInterval: 2.5)
                capture(contacts, "ref-contacts-new")
                let first = contacts.textFields.firstMatch
                if first.exists {
                    first.tap()
                    Thread.sleep(forTimeInterval: 2)
                    capture(contacts, "ref-contacts-new-keyboard")
                }
            } else {
                log("contacts: no Add button")
            }
            contacts.terminate()
        }
        log("done")
    }

    /// Safari's History, where Ammy's "Clear History" comes from: the list with one page in it, the question before Clear, and the list once cleared. The workflow opens https://localhost:8443/ in Safari first, so History has that page.
    @MainActor
    func testSafariHistory() {
        logName = "safari\(suffix).txt"
        guard let safari = open("com.apple.mobilesafari", "ref-safari") else { return }
        walkWelcome(safari, "ref-safari")
        capture(safari, "ref-safari")
        if !tapFirst(["Bookmarks", "Show Bookmarks", "BookmarksButton"], in: safari) {
            // The iPhone's compact layout keeps Bookmarks in the page menu.
            if tapFirst(["More", "Page Menu", "PageMenuButton", "Menu", "More options"], in: safari) {
                capture(safari, "ref-safari-menu")
                if !tapLabel("Bookmarks", in: safari, scroll: false) {
                    tapLabel("History", in: safari, scroll: false)
                }
            }
        }
        capture(safari, "ref-safari-bookmarks")
        if tapFirst(["History", "HistoryButton"], in: safari) || safari.navigationBars["History"].exists {
            capture(safari, "ref-safari-history")
            if tapFirst(["Clear", "ClearHistoryButton"], in: safari) {
                capture(safari, "ref-safari-clear")
                tapFirst(["All history", "All History", "All time"], in: safari, wait: 1)
                if tapFirst(["Clear History"], in: safari) {
                    capture(safari, "ref-safari-history-empty")
                }
            }
        }
        safari.terminate()
        log("done")
    }

    /// Files: its first page, Recents with nothing in it, and Browse, whose rows are a symbol and a name, as SwiftUI's Label draws them in a list.
    @MainActor
    func testFiles() {
        logName = "files\(suffix).txt"
        guard let files = open("com.apple.DocumentsApp", "ref-files") else { return }
        walkWelcome(files, "ref-files")
        capture(files, "ref-files")
        if tapFirst(["Recents"], in: files) {
            capture(files, "ref-files-recents")
        }
        if tapFirst(["Browse"], in: files) {
            // Browse opens on the folder it showed last, and its back button leads to the list of places.
            backTo("Browse", in: files)
            capture(files, "ref-files-browse")
        }
        files.terminate()
        log("done")
    }

    /// An account form in Settings, for the URL and Key rows: Calendar's Add CalDAV Account, a grouped form of text fields with Required in the empty ones.
    @MainActor
    func testAccountForm() {
        logName = "account\(suffix).txt"
        guard let settings = open("com.apple.Preferences", "ref-account") else { return }
        backTo("Settings", in: settings)
        if tapLabel("Apps", in: settings) {
            capture(settings, "ref-apps")
            if tapLabel("Calendar", in: settings) {
                capture(settings, "ref-calendar-settings")
                if tapLabel("Calendar Accounts", in: settings) || tapLabel("Accounts", in: settings) {
                    capture(settings, "ref-calendar-accounts")
                    if tapLabel("Add Account", in: settings), tapLabel("Other", in: settings) {
                        capture(settings, "ref-add-account-other")
                        if tapLabel("Add CalDAV Account", in: settings) {
                            capture(settings, "ref-caldav")
                            let first = settings.textFields.firstMatch
                            if first.exists {
                                first.tap()
                                Thread.sleep(forTimeInterval: 2)
                                capture(settings, "ref-caldav-keyboard")
                            }
                            tapFirst(["Cancel"], in: settings)
                        }
                    }
                }
            }
        }
        settings.terminate()
        log("done")
    }

    /// Screen Time's activity page, whose Week and Day control sits at the top of a pushed page, where History puts its filter. The simulator starts with App & Website Activity off, so the test turns it on first.
    @MainActor
    func testScreenTime() {
        logName = "screentime\(suffix).txt"
        guard let settings = open("com.apple.Preferences", "ref-screentime") else { return }
        backTo("Settings", in: settings)
        guard tapLabel("Screen Time", in: settings) else {
            settings.terminate()
            return
        }
        capture(settings, "ref-screentime")
        if !tapLabel("See All App & Website Activity", in: settings, scroll: false) {
            if tapLabel("App & Website Activity", in: settings) {
                capture(settings, "ref-screentime-activity")
                if tapLabel("Turn On App & Website Activity", in: settings) {
                    capture(settings, "ref-screentime-turned-on")
                    walkWelcome(settings, "ref-screentime")
                    tapFirst(["This is My iPhone", "This Is My iPhone", "This is My iPad", "This Is My iPad"], in: settings, wait: 1)
                }
                backTo("Screen Time", in: settings)
            }
            tapLabel("See All App & Website Activity", in: settings)
        }
        capture(settings, "ref-screentime-week")
        if tapFirst(["Day"], in: settings) {
            capture(settings, "ref-screentime-day")
        }
        settings.terminate()
        log("done")
    }

    /// First-run pages, which have iOS's own wide button at their foot, for the weight of Start's label and the button's place.
    @MainActor
    func testWelcome() {
        logName = "welcome\(suffix).txt"
        for (bundle, tag) in [("com.apple.Health", "ref-health"), ("com.apple.news", "ref-news")] {
            guard let app = open(bundle, tag) else { continue }
            capture(app, tag)
            app.terminate()
        }
        log("done")
    }
}
