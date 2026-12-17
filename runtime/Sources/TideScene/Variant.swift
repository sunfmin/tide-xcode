import SwiftUI

/// A host: the process that renders one platform's screens natively.
public enum HostPlatform: String, Codable, Sendable {
    case iOS
    case macOS

    /// The host this code is built into: the macOS host on macOS, the iOS
    /// host's app on iOS.
    #if os(macOS)
    public static let here = HostPlatform.macOS
    #else
    public static let here = HostPlatform.iOS
    #endif
}

/// A rendering environment (GLOSSARY.md): platform, size, appearance, text
/// scale and locale. Its platform picks the one host that renders it.
public struct Variant: Codable, Equatable, Hashable, Sendable {
    public var id: String
    /// The device it is drawn for: `iPhone`, `iPhone Duo`, `iPad` or `Mac`
    /// (`devices`).
    public var platform: String
    public var width: Double
    public var height: Double
    public var dark: Bool
    /// A `DynamicTypeSize` name, such as `large` or `accessibility3`.
    public var textSize: String
    public var locale: String

    public init(
        _ id: String, platform: String, width: Double, height: Double,
        dark: Bool = false, textSize: String = "large", locale: String = "en_US"
    ) {
        self.id = id
        self.platform = platform
        self.width = width
        self.height = height
        self.dark = dark
        self.textSize = textSize
        self.locale = locale
    }

    /// The variants every prototype is captured in unless it names its own:
    /// each target's, of which a host draws only its own platform's. Each
    /// appearance at the base text size; the largest text size apart.
    public static let standard: [Variant] = [
        Variant("iphone-light", platform: "iPhone", width: 393, height: 852),
        Variant("iphone-dark", platform: "iPhone", width: 393, height: 852, dark: true),
        Variant("iphone-xxl", platform: "iPhone", width: 393, height: 852, textSize: "xxxLarge"),
        Variant("ipad-light", platform: "iPad", width: 820, height: 1180),
        Variant("ipad-dark", platform: "iPad", width: 820, height: 1180, dark: true),
        Variant("mac-light", platform: "Mac", width: 1024, height: 720),
        Variant("mac-dark", platform: "Mac", width: 1024, height: 720, dark: true),
    ]

    /// Each device a variant names, the target platform it runs and the
    /// host that alone renders it (ADR 0002): fixtures/platforms.json, which
    /// tide-xcode's test reads too. Nothing else, not a size, a name, a
    /// phase or which host is at hand, moves a variant to another host.
    public static let devices: [String: (target: String, host: HostPlatform)] = [
        "iPhone": ("iOS", .iOS),
        "iPhone Duo": ("iOS", .iOS),
        "iPad": ("iPadOS", .iOS),
        "Mac": ("macOS", .macOS),
    ]

    /// The target platform this variant's device runs; nil for a device
    /// none of `devices`.
    public var target: String? { Variant.devices[platform]?.target }

    /// The one host that may render this variant.
    public var host: HostPlatform? { Variant.devices[platform]?.host }

    /// Whether its device is a phone, the iPhone Duo too: the idiom its
    /// window takes.
    public var phone: Bool { target == "iOS" }

    /// Whether its window is of regular width, as its split view, `wide`
    /// and inspector take it: an iPad's and a Mac's, and the iPhone Duo's
    /// unfolded, its inner display 951 pt wide upright and 669 on its side;
    /// an iPhone's, and the Duo's folded, 466 pt, compact.
    public var regularWidth: Bool { !phone || (platform == "iPhone Duo" && width >= Variant.duoRegularFrom) }

    /// The narrowest iPhone Duo window of regular width: between its outer
    /// display's 466 pt and its inner display's 669, on its side.
    static let duoRegularFrom = 600.0

    /// Why `host` may not draw this variant, or nil when it may: another
    /// platform's, a device no table names, or a trait the platform would
    /// not take (macOS has no Dynamic Type).
    public func refusal(on host: HostPlatform) -> String? {
        guard let mine = self.host else {
            return "variant \(id) names the platform `\(platform)`, none of \(Variant.devices.keys.sorted().joined(separator: ", ")): its platform alone picks the host that renders it"
        }
        guard mine == host else {
            let elsewhere = mine == .iOS ? "on the iOS host (`tide-host serve --platform iOS`)" : "on the macOS host"
            return "variant \(id) is \(Variant.a(platform)) screen, and only \(Variant.a(mine.rawValue)) host renders \(mine.rawValue): the \(host.rawValue) host renders \(host.rawValue) alone. Select \(Variant.a(host == .macOS ? "Mac" : "iPhone or iPad")) variant here, or run this one \(elsewhere)"
        }
        if mine == .macOS, textSize != "large" {
            return "variant \(id) asks macOS for the text size \(textSize), which it would not take: macOS has no Dynamic Type, so a Mac variant keeps `large`"
        }
        return nil
    }

    private static func a(_ word: String) -> String { (word.first == "i" ? "an " : "a ") + word }

    /// The way its locale's language reads, which the system lays an app
    /// out in: right to left in Arabic or Hebrew. Derived here alone.
    public var layoutDirection: LayoutDirection {
        Locale(identifier: locale).language.characterDirection == .rightToLeft ? .rightToLeft : .leftToRight
    }

    /// The calendar its locale counts in, which the system writes an app's
    /// dates in: Buddhist years in Thai, Persian ones in Persian. SwiftUI
    /// takes it from `\.calendar`, not from `\.locale`. Derived here alone.
    public var calendar: Calendar { Locale(identifier: locale).calendar }

    public var dynamicTypeSize: DynamicTypeSize {
        DynamicTypeSize.allCases.first { "\($0)" == textSize } ?? .large
    }
}

extension View {
    /// This view as `variant` asks: its size, appearance, text size, locale,
    /// calendar and layout direction.
    public func variant(_ variant: Variant) -> some View {
        self
            // On iOS the window has the variant's size: a frame of it is
            // centred in the safe area, so one unevenly inset drew what is at
            // the bottom past the screen's edge.
            #if os(macOS)
            .frame(width: variant.width, height: variant.height)
            #endif
            .environment(\.colorScheme, variant.dark ? .dark : .light)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .environment(\.locale, Locale(identifier: variant.locale))
            .environment(\.calendar, variant.calendar)
            .environment(\.layoutDirection, variant.layoutDirection)
            .activeWindow()
    }
}

extension View {
    /// Draws as in the focused window: an offscreen host window never is.
    @ViewBuilder
    func activeWindow() -> some View {
        #if os(macOS)
        environment(\.controlActiveState, .key)
        #else
        self
        #endif
    }
}
