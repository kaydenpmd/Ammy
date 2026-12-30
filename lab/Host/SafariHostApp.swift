import SwiftUI
import WebKit

/// An app that XCUITest installs its test runner beside. The Safari tests never open it. The column test does, for a page in an app's web view.
@main
struct SafariHostApp: App {
    var body: some Scene {
        WindowGroup {
            if let kind = ProcessInfo.processInfo.environment["LAB_GLASS"] {
                GlassButton(kind: kind)
            } else {
                WebPage().ignoresSafeArea()
            }
        }
    }
}

/// One of iOS's own round glass buttons with a cross, on black, where the site has its X. testGlass pulls it. LAB_GLASS says which: UIKit's button, SwiftUI's button style, SwiftUI's glass on a plain view, or a close button in a navigation bar.
struct GlassButton: View {
    let kind: String

    private var cross: some View { Image(systemName: "xmark").font(.system(size: 17, weight: .medium)) }

    var body: some View {
        if kind == "bar" {
            NavigationStack {
                Color.black.ignoresSafeArea()
                    .toolbar { ToolbarItem(placement: .topBarTrailing) { Button(role: .close) {}.accessibilityIdentifier("glass") } }
            }
        } else {
            ZStack(alignment: .topTrailing) {
                Color.black.ignoresSafeArea()
                Group {
                    switch kind {
                    case "uikit": UIKitGlass()
                    case "style": Button {} label: { cross.frame(width: 30, height: 30) }.buttonStyle(.glass).buttonBorderShape(.circle)
                    default: Button {} label: { cross.frame(width: 44, height: 44).glassEffect(.regular.interactive(), in: .circle) }.buttonStyle(.plain)
                    }
                }
                .accessibilityIdentifier("glass")
                .padding(.trailing, 16)
                .padding(.top, 24)
            }
        }
    }
}

struct UIKitGlass: UIViewRepresentable {
    func makeUIView(context: Context) -> UIButton {
        var look = UIButton.Configuration.glass()
        look.image = UIImage(systemName: "xmark", withConfiguration: UIImage.SymbolConfiguration(pointSize: 17, weight: .medium))
        look.cornerStyle = .capsule
        let button = UIButton(configuration: look)
        button.accessibilityIdentifier = "glass"
        return button
    }

    func updateUIView(_ button: UIButton, context: Context) {}

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIButton, context: Context) -> CGSize? { CGSize(width: 44, height: 44) }
}

/// The page at LAB_PAGE from the top of the screen down, with 54 pt more of safe area under the status bar, as in an app with buttons of its own over the page.
struct WebPage: UIViewControllerRepresentable {
    func makeUIViewController(context: Context) -> WebPageController { WebPageController() }
    func updateUIViewController(_ controller: WebPageController, context: Context) {}
}

final class WebPageController: UIViewController {
    private let web = WKWebView()

    override func loadView() {
        web.scrollView.contentInsetAdjustmentBehavior = .never
        web.isOpaque = false
        web.backgroundColor = UIColor(white: 29 / 255, alpha: 1)
        view = web
        additionalSafeAreaInsets.top = 54
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        guard let page = ProcessInfo.processInfo.environment["LAB_PAGE"], let url = URL(string: page) else { return }
        web.load(URLRequest(url: url))
    }
}
