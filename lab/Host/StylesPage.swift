import SwiftUI
import UIKit

/// LAB (accessibility-parts-lab, Dec 26, 2026): never merged. The grays a list's rows can have, and the ways to draw a main button, to see which of them follow Increase Contrast.
struct StylesPage: View {
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        if #available(iOS 26.0, *) {
            List {
                Section("prominentWords()") {
                    states("Glass").buttonStyle(.glassProminent)
                    states("Bordered").buttonStyle(.borderedProminent)
                    UIKitButton(title: "UIKit", configuration: .prominentGlass()).frame(height: 36)
                    UIKitButton(title: "UIKit disabled", configuration: .prominentGlass(), isEnabled: false).frame(height: 36)
                }
                Section {
                    Button("Glass, as it is") {}.buttonStyle(.glassProminent)
                    Button("Glass disabled, as it is") {}.buttonStyle(.glassProminent).disabled(true)
                    Text("Contrast \(contrast == .increased ? "increased" : "standard")")
                    row(Text("Sample color").foregroundStyle(Color.secondary))
                    LabeledContent("Labeled", value: "Sample labeled")
                }
            }
        }
    }

    private func states(_ name: String) -> some View {
        HStack {
            Button {} label: { Text(name).prominentWords() }
            Button {} label: { Text("\(name) disabled").prominentWords() }.disabled(true)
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
    var isEnabled = true

    func makeUIView(context: Context) -> UIButton {
        var configuration = configuration
        configuration.title = title
        let button = UIButton(configuration: configuration)
        button.isEnabled = isEnabled
        return button
    }

    func updateUIView(_ button: UIButton, context: Context) {}
}
