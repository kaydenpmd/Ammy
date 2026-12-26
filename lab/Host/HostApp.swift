import SwiftUI
import UIKit

/// LAB (apple-page-lab, Dec 26, 2026): never merged. Started with -page apple, apple-pushed or ours. It shows the page iOS's own setup is made of (OnBoardingKit's OBWelcomeController), alone or as the second page of a navigation stack, or Ammy's App Analytics page, all with the same words. Then it writes every view's place to Documents.
@main
struct HostApp: App {
    private let page = UserDefaults.standard.string(forKey: "page") ?? "ours"

    var body: some Scene {
        WindowGroup {
            Group {
                if page == "ours" {
                    AppAnalyticsPage { _ in }
                } else {
                    ApplePage(isPushed: page == "apple-pushed").ignoresSafeArea()
                }
            }
            .task {
                try? await Task.sleep(for: .seconds(3))
                Dump.write(page)
            }
        }
    }
}

enum LogSharing {
    struct Words { let question: String }
    static let app = Words(question: UserDefaults.standard.string(forKey: "words") == "apple"
        ? "Help app developers improve their apps by choosing to share app activity and crash data with them through Apple. You can change your decision later in Settings."
        : "Help Kayden improve Ammy by choosing to share app activity and errors with him. You can change your decision later in Settings.")
    static var answer: Bool?
    static func setAnswer(_ share: Bool) { answer = share }
}

enum LogFile {
    static func writeUnshared(_ line: String) { print(line) }
}

struct ApplePage: UIViewControllerRepresentable {
    let isPushed: Bool

    func makeUIViewController(context: Context) -> UIViewController {
        guard let page = Setup.page() else { return UIHostingController(rootView: Text("No page: \(Setup.problem)")) }
        guard isPushed else { return page }
        let first = UIViewController()
        first.view.backgroundColor = .systemBackground
        let stack = UINavigationController(rootViewController: first)
        stack.pushViewController(page, animated: false)
        return stack
    }

    func updateUIViewController(_ controller: UIViewController, context: Context) {}
}

/// OnBoardingKit's classes, which have no public headers, called by name.
enum Setup {
    static var problem = ""

    static func page() -> UIViewController? {
        dlopen("/System/Library/PrivateFrameworks/OnBoardingKit.framework/OnBoardingKit", RTLD_NOW)
        guard let type: AnyClass = NSClassFromString("OBWelcomeController") else { problem = "no OBWelcomeController"; return nil }
        let title = "App Analytics" as NSString, text = LogSharing.app.question as NSString, symbol = "chart.bar.xaxis" as NSString
        let made: AnyObject
        let four = NSSelectorFromString("initWithTitle:detailText:symbolName:contentLayout:")
        let three = NSSelectorFromString("initWithTitle:detailText:symbolName:")
        guard let blank = (type as AnyObject).perform(NSSelectorFromString("alloc"))?.takeUnretainedValue() else { return nil }
        if let method = class_getInstanceMethod(type, three) {
            typealias Make = @convention(c) (AnyObject, Selector, NSString, NSString, NSString) -> Unmanaged<AnyObject>
            made = unsafeBitCast(method_getImplementation(method), to: Make.self)(blank, three, title, text, symbol).takeUnretainedValue()
            problem = "made with three"
        } else if let method = class_getInstanceMethod(type, four) {
            typealias Make = @convention(c) (AnyObject, Selector, NSString, NSString, NSString, Int) -> Unmanaged<AnyObject>
            made = unsafeBitCast(method_getImplementation(method), to: Make.self)(blank, four, title, text, symbol, 2).takeUnretainedValue()
            problem = "made with four"
        } else {
            problem = "no initializer with a symbol"
            return nil
        }
        guard let page = made as? UIViewController else { problem = "not a view controller"; return nil }
        _ = page.view
        for (name, maker, words) in [("OBBoldTrayButton", "boldButton", "Share with Kayden"), ("OBLinkTrayButton", "linkButton", "Don’t Share")] {
            guard let type: AnyClass = NSClassFromString(name), (type as AnyObject).responds(to: NSSelectorFromString(maker)),
                  let button = (type as AnyObject).perform(NSSelectorFromString(maker))?.takeUnretainedValue() as? UIButton else { problem += ", no \(name)"; continue }
            button.setTitle(words, for: .normal)
            guard page.responds(to: NSSelectorFromString("buttonTray")),
                  let tray = page.perform(NSSelectorFromString("buttonTray"))?.takeUnretainedValue(),
                  tray.responds(to: NSSelectorFromString("addButton:")) else { problem += ", no tray"; continue }
            _ = tray.perform(NSSelectorFromString("addButton:"), with: button)
        }
        return page
    }
}

enum Dump {
    static func write(_ name: String) {
        var lines = ["\(name): \(Setup.problem)", "screen \(UIScreen.main.bounds.size), scale \(UIScreen.main.scale)"]
        for scene in UIApplication.shared.connectedScenes {
            for window in (scene as? UIWindowScene)?.windows ?? [] {
                lines.append("window \(window.frame) safe area \(window.safeAreaInsets)")
                add(window, depth: 1, to: &lines)
            }
        }
        if name != "ours" {
            for type in ["OBWelcomeController", "OBHeaderView", "OBButtonTray", "OBBoldTrayButton", "OBLinkTrayButton", "OBTrayButton"] {
                lines.append("--- \(type)")
                guard let type: AnyClass = NSClassFromString(type) else { continue }
                var count: UInt32 = 0
                if let methods = class_copyMethodList(type, &count) {
                    lines += (0..<Int(count)).map { NSStringFromSelector(method_getName(methods[$0])) }.sorted()
                    free(methods)
                }
            }
        }
        let url = URL.documentsDirectory.appending(path: "views-\(name).txt")
        try? lines.joined(separator: "\n").write(to: url, atomically: true, encoding: .utf8)
    }

    private static func add(_ view: UIView, depth: Int, to lines: inout [String]) {
        let frame = view.convert(view.bounds, to: nil)
        var line = String(repeating: "  ", count: depth) + "\(type(of: view)) x \(frame.minX) y \(frame.minY) w \(frame.width) h \(frame.height)"
        if view.isHidden || view.alpha < 1 { line += " hidden \(view.isHidden) alpha \(view.alpha)" }
        if let label = view as? UILabel { line += " font \(label.font.fontName) \(label.font.pointSize) color \(label.textColor.resolvedColor(with: view.traitCollection)) '\(label.text ?? "")'" }
        if let image = view as? UIImageView, let picture = image.image {
            line += " image \(picture.size) symbol \(picture.isSymbolImage) insets \(picture.alignmentRectInsets) mode \(image.contentMode.rawValue) config \(String(describing: image.preferredSymbolConfiguration)) own \(String(describing: picture.symbolConfiguration)) tint \(image.tintColor.resolvedColor(with: view.traitCollection))"
        }
        if let button = view as? UIButton { line += " button '\(button.configuration?.title ?? button.currentTitle ?? "")' size \(String(describing: button.configuration?.buttonSize))" }
        lines.append(line)
        for child in view.subviews { add(child, depth: depth + 1, to: &lines) }
    }
}
