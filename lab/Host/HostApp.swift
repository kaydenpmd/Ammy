import SwiftUI

// LAB (accessibility-lab-2, Dec 26, 2026): never merged. The UI tests belong to this app. Its one button opens iOS's share sheet for an album's link, for the test of Albums' share extension. With -voiceover FILE it turns on the simulator's VoiceOver with its caption panel, through iOS's private accessibility settings, which only a lab may touch, and writes what it found to FILE.
@main
struct HostApp: App {
    private let link = URL(string: UserDefaults.standard.string(forKey: "link") ?? "https://music.apple.com/us/album/1440881047")!

    init() {
        if let file = UserDefaults.standard.string(forKey: "voiceover") { VoiceOver.turnOn(writingTo: file) }
    }

    var body: some Scene {
        WindowGroup {
            if UserDefaults.standard.string(forKey: "page") == "switch" {
                SwitchPage()
            } else {
                ShareLink("Open Share Sheet", item: link)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .background(.black)
            }
        }
    }
}

/// The same switch four ways, to see which of them a double tap turns with VoiceOver on in a simulator.
private struct SwitchPage: View {
    @State private var plain = true
    @State private var animated = true
    @State private var button = true
    @State private var old = true

    var body: some View {
        NavigationStack {
            Form {
                Toggle("Plain", isOn: $plain)
                Toggle("Animated", isOn: Binding(get: { animated }, set: { on in withAnimation { animated = on } }))
                Toggle("Button", isOn: $button).toggleStyle(.button)
                LabeledContent("UIKit") { OldSwitch(isOn: $old).fixedSize() }
            }
            .navigationTitle("Switches")
        }
    }
}

private struct OldSwitch: UIViewRepresentable {
    @Binding var isOn: Bool
    func makeUIView(context: Context) -> UISwitch {
        let view = UISwitch(frame: .zero, primaryAction: UIAction { action in isOn = (action.sender as? UISwitch)?.isOn ?? false })
        view.accessibilityLabel = "UIKit"
        return view
    }
    func updateUIView(_ view: UISwitch, context: Context) { view.isOn = isOn }
}

private enum VoiceOver {
    static func turnOn(writingTo file: String) {
        var lines: [String] = []
        defer { try? lines.joined(separator: "\n").write(toFile: file, atomically: true, encoding: .utf8) }
        lines.append("AccessibilityUtilities loaded: \(dlopen("/System/Library/PrivateFrameworks/AccessibilityUtilities.framework/AccessibilityUtilities", RTLD_NOW) != nil)")
        guard let type = NSClassFromString("AXSettings") as? NSObject.Type,
              let settings = type.perform(NSSelectorFromString("sharedInstance"))?.takeUnretainedValue() as? NSObject else {
            lines.append("no AXSettings")
            return
        }
        var count: UInt32 = 0
        let methods = class_copyMethodList(type, &count)
        for index in 0..<Int(count) {
            guard let method = methods?[index] else { continue }
            let name = NSStringFromSelector(method_getName(method)), lower = name.lowercased()
            guard lower.contains("caption") || lower.contains("voiceovertouch") else { continue }
            lines.append(name)
            guard lower.hasPrefix("set"), lower.contains("voiceover"), lower.contains("caption"), method_getNumberOfArguments(method) == 3,
                  let kind = method_copyArgumentType(method, 2).map({ String(cString: $0) }), ["B", "c"].contains(kind) else { continue }
            typealias Setter = @convention(c) (NSObject, Selector, Bool) -> Void
            unsafeBitCast(method_getImplementation(method), to: Setter.self)(settings, method_getName(method), true)
            lines.append("  called with true")
        }
        free(methods)
        let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW)
        if let symbol = dlsym(library, "_AXSVoiceOverTouchSetEnabled") {
            typealias Switch = @convention(c) (Bool) -> Void
            // On a new simulator VoiceOver can be on without its cursor. Off and on again starts it.
            if UserDefaults.standard.bool(forKey: "again") {
                unsafeBitCast(symbol, to: Switch.self)(false)
                Thread.sleep(forTimeInterval: 2)
            }
            unsafeBitCast(symbol, to: Switch.self)(true)
            lines.append("VoiceOver turned on")
        } else {
            lines.append("no _AXSVoiceOverTouchSetEnabled")
        }
    }
}
