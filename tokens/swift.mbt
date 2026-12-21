///|
/// A number as Swift writes a `CGFloat` or `Double` literal: whole numbers
/// without a fraction.
fn literal(value : Double) -> String {
  if value == value.floor() {
    value.to_int().to_string()
  } else {
    value.to_string()
  }
}

///|
/// The system as SwiftUI source: one `DesignTokens` namespace the app's
/// views read every color, font, spacing, control size and animation from.
/// Colors follow the appearance, a system color as the system resolves it;
/// fonts follow Dynamic Type; controls take each platform's size. Written
/// only for a system `check` finds no error in.
pub fn DesignSystem::swift(self : DesignSystem) -> String {
  let out = StringBuilder()
  let line = (text : String) => {
    out.write_string(text)
    out.write_char('\n')
  }
  line(
    "// Written by tide-xcode from the design system: change that file and run `upgrade`.",
  )
  line("import SwiftUI")
  line("#if canImport(UIKit)")
  line("import UIKit")
  line("#else")
  line("import AppKit")
  line("#endif")
  line("")
  line("public enum DesignTokens {")
  line("  public enum Colors {")
  // Fixed colors are the same on every platform; the rest, one block for
  // UIKit and one for AppKit.
  let (uikit, appkit) : (Array[String], Array[String]) = ([], [])
  let declares = (name : String) => self.colors.iter().any(c => c.name == name)
  if declares(accent_token) && !declares(accent_fill_token) {
    line(
      "    public static let \{swift_name(accent_fill_token)} = \{swift_name(accent_token)}",
    )
  }
  for c in self.colors {
    let name = swift_name(c.name)
    guard (c.light, c.dark) is (Some(light), Some(dark)) else { continue }
    let (ui_light, ns_light) = light.platform_colors()
    let (ui_dark, ns_dark) = dark.platform_colors()
    // A system color in both appearances is the system's own, which also
    // follows increased contrast; else each appearance its value.
    let color = (kind : String, light : String, dark : String) => {
      let value = if light == dark && kind != "" {
        "Color(\{kind}: \{light})"
      } else {
        "adaptive(light: \{light}, dark: \{dark})"
      }
      "    public static let \{name} = \{value}"
    }
    if (ui_light, ui_dark) == (ns_light, ns_dark) {
      line(color("", ui_light, ui_dark))
    } else {
      uikit.push(color("uiColor", ui_light, ui_dark))
      appkit.push(color("nsColor", ns_light, ns_dark))
    }
  }
  if uikit.length() > 0 {
    line("    #if canImport(UIKit)")
    uikit.each(line)
    line("    #else")
    appkit.each(line)
    line("    #endif")
  }
  line("  }")
  line("")
  line("  public enum Fonts {")
  if !self.types.iter().any(t => t.name == caption_token) {
    line(
      "    public static let \{swift_name(caption_token)} = Font.system(.caption, weight: .regular)",
    )
  }
  for t in self.types {
    let weight = ".\{t.weight}"
    match (t.style, t.family, t.size, t.relative_to) {
      (Some(style), _, None, None) =>
        line(
          "    public static let \{swift_name(t.name)} = Font.system(.\{style}, weight: \{weight})",
        )
      (None, Some(family), Some(size), Some(relative)) =>
        line(
          "    public static let \{swift_name(t.name)} = Font.custom(\{swift_string(family)}, size: \{literal(size)}, relativeTo: .\{relative}).weight(\{weight})",
        )
      _ => ()
    }
  }
  line("  }")
  line("")
  line("  public enum Spacing {")
  for s in self.spacing {
    line(
      "    public static let \{swift_name(s.name)}: CGFloat = \{literal(s.value)}",
    )
  }
  line("  }")
  line("")
  line("  public enum Controls {")
  line("    #if os(macOS)")
  line("    public static let size: ControlSize = .\{self.mac_control_size}")
  line(
    "    public static let minimumTarget: CGFloat = \{literal(self.mac_control_height())}",
  )
  line("    #else")
  line("    public static let size: ControlSize = .regular")
  line(
    "    public static let minimumTarget: CGFloat = \{literal(self.minimum_target)}",
  )
  line("    #endif")
  line("  }")
  line("")
  line("  public enum Window {")
  line(
    "    /// The size the Mac app's window opens at, and its captures' size.",
  )
  let (width, height) = self.window
  line(
    "    public static let size = CGSize(width: \{width}, height: \{height})",
  )
  line("  }")
  line("")
  line("  public enum Motion {")
  for m in self.motion {
    line(
      "    public static let \{swift_name(m.name)} = Animation.easeInOut(duration: \{literal(m.value / 1000.0)})",
    )
  }
  line("  }")
  line("}")
  line("")
  line("#if canImport(UIKit)")
  line("private typealias PlatformColor = UIColor")
  line("#else")
  line("private typealias PlatformColor = NSColor")
  line("#endif")
  line("")
  line(
    "/// A color that follows the appearance: `light` in light mode, `dark` in dark mode.",
  )
  line(
    "private func adaptive(light: PlatformColor, dark: PlatformColor) -> Color {",
  )
  line("  #if canImport(UIKit)")
  line(
    "  Color(uiColor: UIColor { $0.userInterfaceStyle == .dark ? dark : light })",
  )
  line("  #else")
  line(
    "  Color(nsColor: NSColor(name: nil) { $0.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? dark : light })",
  )
  line("  #endif")
  line("}")
  line("")
  line("private extension PlatformColor {")
  line("  convenience init(rgb: UInt32) {")
  line(
    "    self.init(red: CGFloat((rgb >> 16) & 0xFF) / 255, green: CGFloat((rgb >> 8) & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)",
  )
  line("  }")
  line("}")
  out.to_string()
}

///|
/// `0xRRGGBB`.
fn hex_literal(color : Rgb) -> String {
  let hex = color.hex()
  "0x\{hex[1:]}"
}

///|
/// A Swift string literal of `text`.
fn swift_string(text : String) -> String {
  let buf = StringBuilder()
  buf.write_char('"')
  for c in text {
    match c {
      '"' => buf.write_string("\\\"")
      '\\' => buf.write_string("\\\\")
      '\n' => buf.write_string("\\n")
      c => buf.write_char(c)
    }
  }
  buf.write_char('"')
  buf.to_string()
}

///|
/// The test that the colors `swift` writes are what the system names, for
/// the app library `library`: each token, resolved on the Mac in light and
/// in dark, is its `#RRGGBB` or the system color it names. Written from the
/// system as `swift` is, so a changed token changes the test with it.
pub fn DesignSystem::swift_test(
  self : DesignSystem,
  library : String,
) -> String {
  let out = StringBuilder()
  let line = (text : String) => {
    out.write_string(text)
    out.write_char('\n')
  }
  line(
    "// Generated by tide-xcode from the design system, as DesignTokens.swift is: change that file and run `upgrade`.",
  )
  line("#if canImport(AppKit) && !targetEnvironment(macCatalyst)")
  line("import AppKit")
  line("import SwiftUI")
  line("import XCTest")
  line("")
  line("@testable import \{library}")
  line("")
  line("final class DesignTokensTests: XCTestCase {")
  line(
    "    /// Each color token resolves, in light and in dark, to what the design system names: its `#RRGGBB`, or the system color.",
  )
  line("    func testEachColorIsWhatTheDesignSystemNames() {")
  for c in self.colors {
    for appearance in [("light", "aqua"), ("dark", "darkAqua")] {
      guard c.value(appearance.0) is Some(value) else { continue }
      let expected = match value {
        Hex(rgb) => "[\{rgb.r}, \{rgb.g}, \{rgb.b}, 255]"
        System(_) =>
          "rgba(Color(nsColor: \{value.platform_colors().1}), .\{appearance.1})"
      }
      line(
        "        XCTAssertEqual(rgba(DesignTokens.Colors.\{swift_name(c.name)}, .\{appearance.1}), \{expected}, \{swift_string("\{c.name} in \{appearance.0}")})",
      )
    }
  }
  line("    }")
  line("}")
  line("")
  line(
    "/// The color resolved in `appearance`, as sRGB channels and opacity, each 0 to 255.",
  )
  line(
    "private func rgba(_ color: Color, _ appearance: NSAppearance.Name) -> [Int] {",
  )
  line("    var resolved: NSColor?")
  line(
    "    NSAppearance(named: appearance)!.performAsCurrentDrawingAppearance {",
  )
  line("        resolved = NSColor(color).usingColorSpace(.sRGB)")
  line("    }")
  line(
    "    return [resolved!.redComponent, resolved!.greenComponent, resolved!.blueComponent, resolved!.alphaComponent].map { Int(($0 * 255).rounded()) }",
  )
  line("}")
  line("#endif")
  out.to_string()
}
