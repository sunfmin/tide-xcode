#if os(macOS)
import AppKit

/// The accent AppKit draws an app in by itself: a focused list's selected
/// row, a sidebar's symbols, a default button, a focus ring. No `.tint`
/// reaches a sidebar's selection (macOS 27.2). An app's is the color its
/// Info.plist names, its asset catalog's `AccentColor`, while its user
/// keeps the Multicolor accent; a host is another process, which names
/// none, so AppKit is given the project's. One the user chose still wins,
/// as it does in the app.
@MainActor
enum AppAccent {
    /// Draws in the accent of the project in `package` from now on, the
    /// system's where its asset catalog holds none.
    static func use(_ package: URL) {
        let asset = package.appendingPathComponent("App/Assets.xcassets/AccentColor.colorset/Contents.json")
        let declared = try? Data(contentsOf: asset)
        let accent = declared.flatMap(color)
        let give = NSSelectorFromString("_setAccentColor:")
        let given = NSApplication.shared.responds(to: give)
        if given { NSApplication.shared.perform(give, with: accent) }
        approximations = declared == nil || (accent != nil && given) ? [] : [
            "what AppKit draws in the app's accent, such as a sidebar's selected row, is in the system's: "
                + (accent == nil ? "the host does not read the color of \(asset.path)" : "this macOS's AppKit takes no accent from the host"),
        ]
    }

    /// What a capture leaves in the system's accent.
    private(set) static var approximations: [String] = []

    private struct ColorSet: Decodable {
        struct Entry: Decodable {
            struct Color: Decodable {
                var space: String?
                var components: [String: String]?
                enum CodingKeys: String, CodingKey { case space = "color-space", components }
            }
            struct Appearance: Decodable { var value: String }
            var color: Color?
            var idiom: String
            var appearances: [Appearance]?
        }
        var colors: [Entry]
    }

    /// The color a Mac shows of a color set's `Contents.json`, in each
    /// appearance; nil when it is none this reads. As the asset catalog
    /// resolves it (macOS 27.2), an entry of the appearance comes before
    /// one of any, and among those the Mac's before the universal.
    static func color(_ contents: Data) -> NSColor? {
        guard let entries = try? JSONDecoder().decode(ColorSet.self, from: contents).colors else { return nil }
        func shown(dark: Bool) -> NSColor? {
            for appearance in [[dark ? "dark" : "light"], []] {
                for idiom in ["mac", "universal"] {
                    if let entry = entries.first(where: { $0.idiom == idiom && ($0.appearances ?? []).map(\.value) == appearance }) {
                        return entry.color.flatMap(fixed)
                    }
                }
            }
            return nil
        }
        guard let light = shown(dark: false), let dark = shown(dark: true) else { return nil }
        return NSColor(name: nil) { $0.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light }
    }

    /// The fixed color `color` writes, each channel as Xcode may: `0x2B`,
    /// `43` or `0.169`; nil for a system color or another color space.
    private static func fixed(_ color: ColorSet.Entry.Color) -> NSColor? {
        func channel(_ name: String) -> Double? {
            guard let text = color.components?[name] else { return nil }
            if text.hasPrefix("0x") { return Int(text.dropFirst(2), radix: 16).map { Double($0) / 255 } }
            return text.contains(".") ? Double(text) : Double(text).map { $0 / 255 }
        }
        guard let red = channel("red"), let green = channel("green"), let blue = channel("blue") else { return nil }
        switch color.space {
        case "srgb": return NSColor(srgbRed: red, green: green, blue: blue, alpha: 1)
        case "display-p3": return NSColor(displayP3Red: red, green: green, blue: blue, alpha: 1)
        default: return nil
        }
    }
}
#endif
