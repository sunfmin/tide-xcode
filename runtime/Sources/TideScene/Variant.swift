import SwiftUI

/// A rendering environment (GLOSSARY.md): size, appearance, text scale and
/// locale. A variant on the macOS host approximates its platform; what it
/// cannot reproduce is named in `approximations`.
public struct Variant: Codable, Equatable, Hashable, Sendable {
    public var id: String
    /// The platform the size stands for: `iPhone`, `iPad` or `Mac`.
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

    /// The variants every prototype is captured in unless it names its own.
    public static let standard: [Variant] = [
        Variant("iphone-light", platform: "iPhone", width: 393, height: 852),
        Variant("iphone-dark-xxl", platform: "iPhone", width: 393, height: 852, dark: true, textSize: "xxxLarge"),
        Variant("ipad-light", platform: "iPad", width: 820, height: 1180),
        Variant("mac-light", platform: "Mac", width: 1024, height: 720),
    ]

    /// What the macOS host draws differently from the platform this
    /// variant stands for: a capture is evidence of layout and content, not
    /// of these. Physical-device checks stay pending for them (ADR 0002).
    public var approximations: [String] {
        switch platform {
        case "Mac":
            return []
        default:
            return [
                "rendered by AppKit's SwiftUI on macOS, not \(platform)'s UIKit",
                "no safe areas, status bar or home indicator",
                "macOS system fonts and control styles stand in for \(platform)'s",
                "no software keyboard",
                "no touch, haptics or device sensors",
            ]
        }
    }

    public var dynamicTypeSize: DynamicTypeSize {
        DynamicTypeSize.allCases.first { "\($0)" == textSize } ?? .large
    }
}

extension View {
    /// This view as `variant` asks: its size, appearance, text size and
    /// locale.
    public func variant(_ variant: Variant) -> some View {
        self
            .frame(width: variant.width, height: variant.height)
            .environment(\.colorScheme, variant.dark ? .dark : .light)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .environment(\.locale, Locale(identifier: variant.locale))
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
