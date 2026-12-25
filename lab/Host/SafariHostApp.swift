import SwiftUI
import WebKit

/// An app that XCUITest installs its test runner beside. The Safari tests never open it. The column test does, for a page in an app's web view.
@main
struct SafariHostApp: App {
    var body: some Scene {
        WindowGroup {
            WebPage().ignoresSafeArea()
        }
    }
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
