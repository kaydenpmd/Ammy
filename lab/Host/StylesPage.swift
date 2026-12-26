import SwiftUI
import UIKit

/// LAB (accessibility-parts-lab, Dec 26, 2026): never merged. The grays a list's rows can have, and the ways to draw a main button, to see which of them follow Increase Contrast.
struct StylesPage: View {
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        if #available(iOS 26.0, *) {
            List {
                Section("Header") {
                    LabeledContent("Labeled", value: "Sample labeled")
                    row(Text("Sample secondary").foregroundStyle(.secondary))
                    row(Text("Sample color").foregroundStyle(Color.secondary))
                    row(Text("Sample uikit").foregroundStyle(Color(.secondaryLabel)))
                    row(Text("Sample tertiary").foregroundStyle(.tertiary))
                    Text("Contrast \(contrast == .increased ? "increased" : "standard")")
                }
                Section {
                    Button("Glass prominent") {}.buttonStyle(.glassProminent)
                    Button("Bordered prominent") {}.buttonStyle(.borderedProminent)
                    UIKitButton(title: "UIKit prominent glass", configuration: .prominentGlass()).frame(height: 36)
                    UIKitButton(title: "UIKit filled", configuration: .filled()).frame(height: 36)
                    Button { } label: { Text("Glass black words").foregroundStyle(.black) }.buttonStyle(.glassProminent)
                    Button { } label: { Text("Bordered black words").foregroundStyle(.black) }.buttonStyle(.borderedProminent)
                }
            }
        }
    }

    private func row(_ sample: some View) -> some View {
        VStack(alignment: .leading) {
            Text("Title").font(.headline)
            sample.font(.subheadline)
        }
    }
}

private struct UIKitButton: UIViewRepresentable {
    let title: String
    let configuration: UIButton.Configuration

    func makeUIView(context: Context) -> UIButton {
        var configuration = configuration
        configuration.title = title
        return UIButton(configuration: configuration)
    }

    func updateUIView(_ button: UIButton, context: Context) {}
}
