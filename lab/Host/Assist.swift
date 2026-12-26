import UIKit

/// LAB (accessibility-parts-lab, Dec 26, 2026): never merged. Turns the simulator's VoiceOver and Voice Control on and off through iOS's private accessibility settings, which only a lab may touch, and writes the settings it found to a file.
enum Assist {
    private static var lines: [String] = []

    static func start() {
        let defaults = UserDefaults.standard
        guard let file = defaults.string(forKey: "assist") else { return }
        dlopen("/System/Library/PrivateFrameworks/AccessibilityUtilities.framework/AccessibilityUtilities", RTLD_NOW)
        let settings = settings()
        if let settings { list(settings) }
        let library = dlopen("/usr/lib/libAccessibility.dylib", RTLD_NOW)
        func turn(_ name: String, _ on: Bool) {
            guard let symbol = dlsym(library, name) else { lines.append("no \(name)"); return }
            typealias Switch = @convention(c) (Bool) -> Void
            unsafeBitCast(symbol, to: Switch.self)(on)
            lines.append("\(name) \(on)")
        }
        turn("_AXSVoiceOverTouchSetEnabled", defaults.bool(forKey: "vo"))
        if defaults.object(forKey: "vc") != nil {
            if let settings, let overlay = defaults.object(forKey: "overlay") as? String, let value = Int(overlay) { setOverlay(settings, value) }
            turn("_AXSCommandAndControlSetEnabled", defaults.bool(forKey: "vc"))
        }
        try? lines.joined(separator: "\n").write(toFile: file, atomically: true, encoding: .utf8)
    }

    private static func settings() -> NSObject? {
        guard let type = NSClassFromString("AXSettings") as? NSObject.Type else { lines.append("no AXSettings"); return nil }
        return type.perform(NSSelectorFromString("sharedInstance"))?.takeUnretainedValue() as? NSObject
    }

    private static func list(_ settings: NSObject) {
        var kind: AnyClass? = type(of: settings)
        while let current = kind, current != NSObject.self {
            var count: UInt32 = 0
            let properties = class_copyPropertyList(current, &count)
            lines.append("\(NSStringFromClass(current)): \(count) properties")
            for index in 0..<Int(count) {
                guard let property = properties?[index] else { continue }
                let name = String(cString: property_getName(property)), lower = name.lowercased()
                guard lower.contains("caption") || lower.contains("voiceover") || lower.contains("commandandcontrol") else { continue }
                let attributes = property_getAttributes(property).map { String(cString: $0) } ?? ""
                lines.append("  \(name) \(attributes)")
                guard lower.contains("caption"), lower.contains("voiceover"), attributes.hasPrefix("TB") || attributes.hasPrefix("Tc"),
                      settings.responds(to: NSSelectorFromString("set" + name.prefix(1).uppercased() + name.dropFirst() + ":")) else { continue }
                settings.setValue(true, forKey: name)
                lines.append("    set to true, and reads \(String(describing: settings.value(forKey: name)))")
            }
            free(properties)
            kind = class_getSuperclass(current)
        }
    }

    private static func setOverlay(_ settings: NSObject, _ value: Int) {
        let name = "commandAndControlAlwaysShowOverlayType"
        guard settings.responds(to: NSSelectorFromString("setCommandAndControlAlwaysShowOverlayType:")) else { lines.append("no \(name)"); return }
        settings.setValue(value, forKey: name)
        lines.append("\(name) \(value)")
    }
}
