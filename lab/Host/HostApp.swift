import SwiftUI
import UIKit

/// LAB (accessibility-parts-lab, from apple-page-lab, Dec 26, 2026): never merged. Started with -page apple, apple-pushed, apple-drawn, ours or ours-pushed. It shows the page iOS's own setup is made of (OnBoardingKit's OBWelcomeController), alone or as the second page of a navigation stack, or Ammy's App Analytics page, all with the same words. Then it writes every view's place to Documents.
@main
struct HostApp: App {
    private let page = UserDefaults.standard.string(forKey: "page") ?? "ours"

    init() { Assist.start() }

    var body: some Scene {
        WindowGroup {
            Group {
                if page == "ours" {
                    AppAnalyticsPage { _ in }
                } else if page == "dots" {
                    DotsPage()
                } else if page == "styles" {
                    StylesPage()
                } else if page == "paste" {
                    PastePage()
                } else {
                    ApplePage(kind: page).ignoresSafeArea()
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
    let kind: String

    func makeUIViewController(context: Context) -> UIViewController {
        guard let page = kind == "ours-pushed" ? UIHostingController(rootView: AppAnalyticsPage { _ in }) : Setup.page(isDrawn: kind == "apple-drawn") else {
            return UIHostingController(rootView: Text("No page: \(Setup.problem)"))
        }
        guard kind != "apple" else { return page }
        let first = UIViewController()
        first.view.backgroundColor = .systemGray
        let stack = UINavigationController(rootViewController: first)
        if kind == "apple-pushed" {
            stack.pushViewController(page, animated: false)
        } else {
            // The recording shows how long after the push the icon draws itself.
            DispatchQueue.main.asyncAfter(deadline: .now() + 2) { stack.pushViewController(page, animated: true) }
        }
        return stack
    }

    func updateUIViewController(_ controller: UIViewController, context: Context) {}
}

/// OnBoardingKit's classes, which have no public headers, called by name.
enum Setup {
    static var problem = ""
    static var numbers: [String] = []

    private static func header(of page: UIViewController) -> UIView? {
        guard page.responds(to: NSSelectorFromString("headerView")) else { return nil }
        return page.perform(NSSelectorFromString("headerView"))?.takeUnretainedValue() as? UIView
    }

    static func page(isDrawn: Bool) -> UIViewController? {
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
        if let header = header(of: page) {
            numbers = Numbers.read(header, page)
            let draw = NSSelectorFromString("setSymbol:accessibilityLabel:animated:")
            if isDrawn, let method = class_getInstanceMethod(object_getClass(header), draw) {
                typealias Draw = @convention(c) (AnyObject, Selector, NSString, NSString?, Bool) -> Void
                unsafeBitCast(method_getImplementation(method), to: Draw.self)(header, draw, symbol, nil, true)
                problem += ", drawn"
            }
        }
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

/// The sizes the header and the page work with, for each kind of template.
enum Numbers {
    static func read(_ header: UIView, _ page: UIViewController) -> [String] {
        var lines: [String] = []
        let names = ["iconHeight", "_setupAssistantIconHeight", "iconToHeaderLabelPadding", "topPadding", "bottomPadding", "headerLabelToDetailAndSubtitleLabelPadding", "detailLabelToAccessoryButtonPadding", "customIconContainerHeight"]
        func all(_ title: String) { lines.append(title + ": " + names.map { "\($0) \(number(header, $0))" }.joined(separator: ", ")) }
        let type = NSSelectorFromString("templateType"), set = NSSelectorFromString("setTemplateType:")
        let was = integer(header, type)
        all("template \(was.map(String.init) ?? "?") (its own), style \(integer(header, NSSelectorFromString("headerStyle")).map(String.init) ?? "?")")
        if let was, let method = class_getInstanceMethod(object_getClass(header), set) {
            typealias Set = @convention(c) (AnyObject, Selector, Int) -> Void
            let call = unsafeBitCast(method_getImplementation(method), to: Set.self)
            for kind in 0...4 where kind != was { call(header, set, kind); all("template \(kind)") }
            call(header, set, was)
        }
        lines.append("page: " + ["_headerTopOffset", "_visibleWidth", "contentViewsTopPaddingFromBottomOfHeader"].map { "\($0) \(number(page, $0))" }.joined(separator: ", "))
        return lines
    }

    private static func encoding(_ object: AnyObject, _ name: Selector) -> (IMP, String)? {
        guard let method = class_getInstanceMethod(object_getClass(object), name), let types = method_getTypeEncoding(method) else { return nil }
        return (method_getImplementation(method), String(cString: types))
    }
    private static func number(_ object: AnyObject, _ name: String) -> String {
        guard let (code, types) = encoding(object, NSSelectorFromString(name)) else { return "none" }
        guard types.hasPrefix("d") else { return "(\(types.prefix(1)))" }
        typealias Get = @convention(c) (AnyObject, Selector) -> CGFloat
        return "\(unsafeBitCast(code, to: Get.self)(object, NSSelectorFromString(name)))"
    }
    private static func integer(_ object: AnyObject, _ name: Selector) -> Int? {
        guard let (code, types) = encoding(object, name), types.hasPrefix("q") || types.hasPrefix("Q") else { return nil }
        typealias Get = @convention(c) (AnyObject, Selector) -> Int
        return unsafeBitCast(code, to: Get.self)(object, name)
    }
}

enum Dump {
    static func write(_ name: String) {
        var lines = ["\(name): \(Setup.problem)"] + Setup.numbers + ["screen \(UIScreen.main.bounds.size), scale \(UIScreen.main.scale)"]
        for scene in UIApplication.shared.connectedScenes {
            for window in (scene as? UIWindowScene)?.windows ?? [] {
                lines.append("window \(window.frame) safe area \(window.safeAreaInsets)")
                add(window, depth: 1, to: &lines)
            }
        }
        if name == "apple" {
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
