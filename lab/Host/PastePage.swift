import SwiftUI
import UIKit
import UniformTypeIdentifiers

/// LAB (accessibility-parts-lab, Dec 26, 2026): never merged. iOS's Paste button in each way an app can color it, to see which of them give its word enough contrast with Increase Contrast on in dark mode.
struct PastePage: View {
    @Environment(\.colorSchemeContrast) private var contrast

    private let lightBlue = Color(uiColor: .systemBlue.resolvedColor(with: UITraitCollection {
        $0.userInterfaceStyle = .light
        $0.accessibilityContrast = .high
    }))

    var body: some View {
        List {
            Section("Contrast \(contrast == .increased ? "increased" : "standard")") {
                row("1 as it is") { paste }
                row("2 tint nil") { paste.tint(nil) }
                row("3 tint light mode's") { paste.tint(lightBlue) }
                row("4 tint 0040dd") { paste.tint(Color(red: 0, green: 64 / 255, blue: 221 / 255)) }
                row("5 tint gray 3") { paste.tint(Color(.systemGray3)) }
                row("6 black style") { paste.foregroundStyle(.black) }
                row("7 light scheme") { paste.environment(\.colorScheme, .light) }
                row("8 UIKit as it is") { UIKitPaste() }
                row("9 UIKit black on blue") { UIKitPaste(foreground: .black, background: .systemBlue) }
                row("10 UIKit label on fill") { UIKitPaste(foreground: .label, background: .tertiarySystemFill) }
                row("11 UIKit white on 0040dd") { UIKitPaste(foreground: .white, background: UIColor(red: 0, green: 64 / 255, blue: 221 / 255, alpha: 1)) }
            }
        }
        .environment(\.defaultMinListRowHeight, 40)
    }

    private var paste: some View {
        PasteButton(supportedContentTypes: [.url, .plainText]) { _ in }
            .labelStyle(.titleAndIcon)
            .buttonBorderShape(.capsule)
    }

    private func row(_ name: String, @ViewBuilder _ button: () -> some View) -> some View {
        HStack {
            Text(name).font(.footnote)
            Spacer()
            button()
        }
        .listRowInsets(.vertical, 4)
    }
}

private struct UIKitPaste: UIViewRepresentable {
    var foreground: UIColor?
    var background: UIColor?

    func makeCoordinator() -> Target { Target() }

    func makeUIView(context: Context) -> UIPasteControl {
        let configuration = UIPasteControl.Configuration()
        configuration.displayMode = .iconAndLabel
        configuration.cornerStyle = .capsule
        if let foreground { configuration.baseForegroundColor = foreground }
        if let background { configuration.baseBackgroundColor = background }
        let control = UIPasteControl(configuration: configuration)
        control.target = context.coordinator
        return control
    }

    func updateUIView(_ control: UIPasteControl, context: Context) {}

    func sizeThatFits(_ proposal: ProposedViewSize, uiView: UIPasteControl, context: Context) -> CGSize? { uiView.intrinsicContentSize }

    /// The control is on only while its target takes what's on the pasteboard.
    final class Target: UIResponder {
        override init() {
            super.init()
            pasteConfiguration = UIPasteConfiguration(acceptableTypeIdentifiers: [UTType.url.identifier, UTType.plainText.identifier])
        }
    }
}
