///|
/// A color as a platform resolves it: sRGB and its opacity, 0 to 1.
#derive(Eq, Debug)
pub struct Rgba {
  rgb : Rgb
  alpha : Double
}

///|
/// `self` drawn over the opaque `below`: each channel mixed by its opacity,
/// rounded.
pub fn Rgba::over(self : Rgba, below : Rgb) -> Rgb {
  let mix = (top : Int32, under : Int32) => {
    (self.alpha * top.to_double() + (1.0 - self.alpha) * under.to_double())
    .round()
    .to_int()
  }
  {
    r: mix(self.rgb.r, below.r),
    g: mix(self.rgb.g, below.g),
    b: mix(self.rgb.b, below.b),
  }
}

///|
/// What an appearance's window is drawn on, under every translucent color:
/// white in light, black in dark.
pub fn base(appearance : String) -> Rgb {
  if appearance == "dark" {
    { r: 0, g: 0, b: 0, }
  } else {
    { r: 255, g: 255, b: 255, }
  }
}

///|
/// One of Apple's semantic system colors: its name in UIKit, which a design
/// system writes, its name in AppKit, and its value in light and dark on
/// iOS and iPadOS, then on macOS.
priv struct SystemColor {
  name : String
  appkit : String
  ios : (Rgba, Rgba)
  macos : (Rgba, Rgba)
}

///|
fn rgba(r : Int32, g : Int32, b : Int32, alpha : Double) -> Rgba {
  { rgb: { r, g, b, }, alpha, }
}

///|
/// The system colors a token may name. Their values were read from UIKit
/// on the iOS 27.2 simulator and from AppKit on macOS 27.2.1, each resolved
/// in light and dark and converted to sRGB (`tide-xcode help design`); a
/// release may move them, and the app draws what its system resolves.
/// `tint` is the app's tint, the system's blue until an accent is set; on
/// the Mac, the user's accent, blue by default. A UIKit background without
/// an AppKit twin takes the AppKit background the Mac draws there.
let system_colors : FixedArray[SystemColor] = [
  {
    name: "label",
    appkit: "labelColor",
    ios: (rgba(0, 0, 0, 1.0), rgba(255, 255, 255, 1.0)),
    macos: (rgba(0, 0, 0, 0.847), rgba(255, 255, 255, 0.847)),
  },
  {
    name: "secondaryLabel",
    appkit: "secondaryLabelColor",
    ios: (rgba(60, 60, 67, 0.6), rgba(235, 235, 245, 0.6)),
    macos: (rgba(0, 0, 0, 0.498), rgba(255, 255, 255, 0.549)),
  },
  {
    name: "tertiaryLabel",
    appkit: "tertiaryLabelColor",
    ios: (rgba(60, 60, 67, 0.298), rgba(235, 235, 245, 0.298)),
    macos: (rgba(0, 0, 0, 0.259), rgba(255, 255, 255, 0.247)),
  },
  {
    name: "placeholderText",
    appkit: "placeholderTextColor",
    ios: (rgba(60, 60, 67, 0.298), rgba(235, 235, 245, 0.298)),
    macos: (rgba(0, 0, 0, 0.498), rgba(255, 255, 255, 0.549)),
  },
  {
    name: "link",
    appkit: "linkColor",
    ios: (rgba(0, 122, 255, 1.0), rgba(9, 132, 255, 1.0)),
    macos: (rgba(0, 104, 218, 1.0), rgba(65, 156, 255, 1.0)),
  },
  {
    name: "separator",
    appkit: "separatorColor",
    ios: (rgba(60, 60, 67, 0.12), rgba(84, 84, 88, 0.5)),
    macos: (rgba(0, 0, 0, 0.1), rgba(255, 255, 255, 0.12)),
  },
  {
    name: "tint",
    appkit: "controlAccentColor",
    ios: (rgba(0, 136, 255, 1.0), rgba(0, 145, 255, 1.0)),
    macos: (rgba(0, 122, 255, 1.0), rgba(0, 122, 255, 1.0)),
  },
  {
    name: "systemBackground",
    appkit: "textBackgroundColor",
    ios: (rgba(255, 255, 255, 1.0), rgba(0, 0, 0, 1.0)),
    macos: (rgba(255, 255, 255, 1.0), rgba(30, 30, 30, 1.0)),
  },
  {
    name: "secondarySystemBackground",
    appkit: "windowBackgroundColor",
    ios: (rgba(242, 242, 247, 1.0), rgba(28, 28, 30, 1.0)),
    macos: (rgba(255, 255, 255, 1.0), rgba(30, 30, 30, 1.0)),
  },
  {
    name: "systemGroupedBackground",
    appkit: "windowBackgroundColor",
    ios: (rgba(242, 242, 247, 1.0), rgba(0, 0, 0, 1.0)),
    macos: (rgba(255, 255, 255, 1.0), rgba(30, 30, 30, 1.0)),
  },
  {
    name: "secondarySystemGroupedBackground",
    appkit: "controlBackgroundColor",
    ios: (rgba(255, 255, 255, 1.0), rgba(28, 28, 30, 1.0)),
    macos: (rgba(255, 255, 255, 1.0), rgba(30, 30, 30, 1.0)),
  },
  {
    name: "systemBlue",
    appkit: "systemBlue",
    ios: (rgba(0, 136, 255, 1.0), rgba(0, 145, 255, 1.0)),
    macos: (rgba(0, 136, 255, 1.0), rgba(0, 145, 255, 1.0)),
  },
  {
    name: "systemRed",
    appkit: "systemRed",
    ios: (rgba(255, 56, 60, 1.0), rgba(255, 66, 69, 1.0)),
    macos: (rgba(255, 56, 60, 1.0), rgba(255, 66, 69, 1.0)),
  },
  {
    name: "systemGreen",
    appkit: "systemGreen",
    ios: (rgba(52, 199, 89, 1.0), rgba(48, 209, 88, 1.0)),
    macos: (rgba(52, 199, 89, 1.0), rgba(48, 209, 88, 1.0)),
  },
  {
    name: "systemOrange",
    appkit: "systemOrange",
    ios: (rgba(255, 141, 40, 1.0), rgba(255, 146, 48, 1.0)),
    macos: (rgba(255, 141, 40, 1.0), rgba(255, 146, 48, 1.0)),
  },
  {
    name: "systemGray",
    appkit: "systemGray",
    ios: (rgba(142, 142, 147, 1.0), rgba(142, 142, 147, 1.0)),
    macos: (rgba(142, 142, 147, 1.0), rgba(152, 152, 157, 1.0)),
  },
]

///|
/// The names of the system colors a token may name, as the manual lists
/// them.
pub fn system_color_names() -> Array[String] {
  system_colors.iter().map(c => c.name).collect()
}

///|
fn system_color(name : String) -> SystemColor? {
  system_colors.iter().find_first(c => c.name == name)
}

///|
/// The UIKit expression of a system color: `.label`; `tint` is the view's
/// `.tintColor`.
fn SystemColor::uikit(self : SystemColor) -> String {
  if self.name == "tint" {
    ".tintColor"
  } else {
    ".\{self.name}"
  }
}

///|
/// Its value on `platform` in `appearance`.
fn SystemColor::on(
  self : SystemColor,
  platform : @design.Platform,
  appearance : String,
) -> Rgba {
  let (light, dark) = match platform.host() {
    MacOS => self.macos
    _ => self.ios
  }
  if appearance == "dark" {
    dark
  } else {
    light
  }
}

///|
/// A color token's value in one appearance: a fixed `#RRGGBB`, or a system
/// color the platform resolves.
#derive(Eq, Debug)
pub enum ColorValue {
  Hex(Rgb)
  System(String)
}

///|
/// `#RRGGBB`, or the name of a system color; `None` for anything else.
pub fn ColorValue::parse(text : String) -> ColorValue? {
  match Rgb::parse(text) {
    Some(rgb) => Some(Hex(rgb))
    None => system_color(text).map(c => System(c.name))
  }
}

///|
/// The fixed color, `None` for a system color.
pub fn ColorValue::hex(self : ColorValue) -> Rgb? {
  match self {
    Hex(rgb) => Some(rgb)
    System(_) => None
  }
}

///|
/// The value on `platform` in `appearance`.
pub fn ColorValue::resolve(
  self : ColorValue,
  platform : @design.Platform,
  appearance : String,
) -> Rgba {
  match self {
    Hex(rgb) => { rgb, alpha: 1.0, }
    System(name) =>
      match system_color(name) {
        Some(c) => c.on(platform, appearance)
        None => { rgb: base(appearance), alpha: 1.0, }
      }
  }
}

///|
/// The UIKit color expression of the value, and the AppKit one.
fn ColorValue::platform_colors(self : ColorValue) -> (String, String) {
  match self {
    Hex(rgb) => {
      let literal = "PlatformColor(rgb: \{hex_literal(rgb)})"
      (literal, literal)
    }
    System(name) =>
      match system_color(name) {
        Some(c) => (c.uikit(), ".\{c.appkit}")
        None => (".clear", ".clear")
      }
  }
}

///|
/// Whether a color drawn as `rgb` is `value` on `platform` in
/// `appearance`: a translucent value as drawn over `background`, or over
/// the window's base when that is unknown.
fn drawn(
  rgb : Rgb,
  value : Rgba,
  appearance : String,
  background : Rgb?,
) -> Bool {
  if value.alpha >= 1.0 {
    value.rgb == rgb
  } else {
    value.over(background.unwrap_or(base(appearance))) == rgb
  }
}

///|
/// The system color drawn as `rgb` on `platform` in `appearance`, if any.
pub fn system_color_of(
  rgb : Rgb,
  platform : @design.Platform,
  appearance : String,
  background? : Rgb,
) -> String? {
  for c in system_colors {
    if drawn(rgb, c.on(platform, appearance), appearance, background) {
      return Some(c.name)
    }
  }
  None
}
