// Written by tide-xcode from the design system: change that file and run `upgrade`.
import SwiftUI
#if canImport(UIKit)
import UIKit
#else
import AppKit
#endif

public enum DesignTokens {
  public enum Colors {
    public static let textSecondary = adaptive(light: PlatformColor(rgb: 0x5C5C61), dark: PlatformColor(rgb: 0xAEAEB2))
    public static let textOnAccent = adaptive(light: PlatformColor(rgb: 0xFFFFFF), dark: PlatformColor(rgb: 0xFFFFFF))
    public static let accent = adaptive(light: PlatformColor(rgb: 0x0A5FCC), dark: PlatformColor(rgb: 0x64B0FF))
    public static let accentFill = adaptive(light: PlatformColor(rgb: 0x0A5FCC), dark: PlatformColor(rgb: 0x0A5FCC))
    #if canImport(UIKit)
    public static let textPrimary = Color(uiColor: .label)
    public static let surfaceBase = Color(uiColor: .systemBackground)
    public static let surfaceGrouped = Color(uiColor: .systemGroupedBackground)
    public static let surfaceRow = Color(uiColor: .secondarySystemGroupedBackground)
    #else
    public static let textPrimary = Color(nsColor: .labelColor)
    public static let surfaceBase = Color(nsColor: .textBackgroundColor)
    public static let surfaceGrouped = Color(nsColor: .windowBackgroundColor)
    public static let surfaceRow = Color(nsColor: .controlBackgroundColor)
    #endif
  }

  public enum Fonts {
    public static let title = Font.system(.largeTitle, weight: .bold)
    public static let body = Font.system(.body, weight: .regular)
    public static let subheadline = Font.system(.subheadline, weight: .regular)
    public static let footnote = Font.system(.footnote, weight: .regular)
    public static let caption = Font.system(.caption, weight: .regular)
    public static let button = Font.system(.headline, weight: .semibold)
  }

  public enum Spacing {
    public static let xs: CGFloat = 4
    public static let s: CGFloat = 8
    public static let m: CGFloat = 16
    public static let l: CGFloat = 24
  }

  public enum Controls {
    #if os(macOS)
    public static let size: ControlSize = .regular
    public static let minimumTarget: CGFloat = 24
    #else
    public static let size: ControlSize = .regular
    public static let minimumTarget: CGFloat = 44
    #endif
  }

  public enum Window {
    /// The size the Mac app's window opens at, and its captures' size.
    public static let size = CGSize(width: 880, height: 560)
  }

  public enum Motion {
    public static let standard = Animation.easeInOut(duration: 0.25)
  }
}

#if canImport(UIKit)
private typealias PlatformColor = UIColor
#else
private typealias PlatformColor = NSColor
#endif

/// A color that follows the appearance: `light` in light mode, `dark` in dark mode.
private func adaptive(light: PlatformColor, dark: PlatformColor) -> Color {
  #if canImport(UIKit)
  Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })
  #else
  Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light })
  #endif
}

private extension PlatformColor {
  convenience init(rgb: UInt32) {
    self.init(red: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
  }
}
