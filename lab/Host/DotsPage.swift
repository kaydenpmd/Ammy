import SwiftUI

/// LAB (accessibility-parts-lab, Dec 26, 2026): never merged. Rows under a bar with a glass button, and one of several ways to put the clear word there that moves iOS's blur up (BlurStart). Apple's audit found that word although it has accessibilityHidden. Which way keeps the blur and leaves the word out?
struct DotsPage: View {
    private let variant = UserDefaults.standard.integer(forKey: "variant")

    var body: some View {
        if #available(iOS 26.0, *) {
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(0..<60, id: \.self) { row in
                        Text("Row \(row)").frame(maxWidth: .infinity).padding(.vertical, 2).background(.gray.opacity(row.isMultiple(of: 2) ? 0.5 : 0.2))
                    }
                }
            }
            .scrollEdgeEffectStyle(.soft, for: .bottom)
            .safeAreaBar(edge: .bottom) {
                GlassEffectContainer(spacing: 10) {
                    VStack(spacing: 10) {
                        Button {} label: { Text("Upper").fontWeight(.semibold).frame(maxWidth: .infinity) }.buttonStyle(.glassProminent)
                        Button {} label: { Text("Lower").fontWeight(.semibold).frame(maxWidth: .infinity) }.buttonStyle(.glass)
                    }
                }
                .controlSize(.large)
                .background(alignment: .top) { Dot(variant: variant) }
                .padding(38)
            }
        }
    }
}

private struct Dot: View {
    let variant: Int
    private static let depth: CGFloat = 20

    private func word(_ text: String) -> some View {
        Text(verbatim: text).font(.system(size: 1)).foregroundStyle(.clear).fixedSize()
    }

    var body: some View {
        switch variant {
        case 0: BlurStart()
        case 1: word(".").alignmentGuide(.top) { $0[.bottom] - Self.depth }.accessibilityHidden(true)
        case 2: word(" ").accessibilityHidden(true).alignmentGuide(.top) { $0[.bottom] - Self.depth }
        case 3: word("\u{2060}").accessibilityHidden(true).alignmentGuide(.top) { $0[.bottom] - Self.depth }
        case 4: word("\u{00A0}").accessibilityHidden(true).alignmentGuide(.top) { $0[.bottom] - Self.depth }
        case 5: word(".").accessibilityLabel(Text(verbatim: "")).accessibilityHidden(true).alignmentGuide(.top) { $0[.bottom] - Self.depth }
        case 6: word(".").accessibilityElement(children: .ignore).accessibilityHidden(true).alignmentGuide(.top) { $0[.bottom] - Self.depth }
        case 7: ZStack { word(".") }.accessibilityElement(children: .ignore).accessibilityHidden(true).alignmentGuide(.top) { $0[.bottom] - Self.depth }
        case 8: word(".").accessibilityRepresentation { EmptyView() }.alignmentGuide(.top) { $0[.bottom] - Self.depth }
        case 9: word(".").opacity(0).accessibilityHidden(true).alignmentGuide(.top) { $0[.bottom] - Self.depth }
        case 10: word(".").hidden().alignmentGuide(.top) { $0[.bottom] - Self.depth }
        case 11: word(".").accessibilityHidden(true).accessibilityRespondsToUserInteraction(false).alignmentGuide(.top) { $0[.bottom] - Self.depth }
        default: EmptyView()
        }
    }
}
