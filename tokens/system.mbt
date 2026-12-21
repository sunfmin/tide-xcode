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
/// system writes, its name in AppKit, its value in light and dark on iOS
/// and iPadOS, then on macOS, and each other value a platform draws it as
/// in an appearance, where a material under it shows through.
#derive(Eq, Debug)
struct SystemColor {
  name : String
  appkit : String
  ios : (Rgba, Rgba)
  macos : (Rgba, Rgba)
  also : FixedArray[(@design.Platform, String, Rgb)]
}

///|
/// A system color whose AppKit name is its UIKit one and whose Mac values
/// are iOS's, unless given.
fn sys(
  name : String,
  ios : (Rgba, Rgba),
  appkit~ : String = name,
  macos~ : (Rgba, Rgba) = ios,
  also~ : FixedArray[(@design.Platform, String, Rgb)] = [],
) -> SystemColor {
  { name, appkit, ios, macos, also, }
}

///|
fn rgba(r : Int32, g : Int32, b : Int32, alpha~ : Double = 1.0) -> Rgba {
  { rgb: { r, g, b, }, alpha, }
}

///|
/// The system colors a token may name. Their values were read from UIKit
/// on the iOS 27.2 simulator and from AppKit on macOS 27.2.1, each resolved
/// in light and dark and converted to sRGB; a release may move them, and
/// the app draws what its system resolves. `tint` is the app's tint, the
/// system's blue until an accent is set; on the Mac, the user's accent,
/// blue by default. A UIKit background without an AppKit twin takes the
/// AppKit background the Mac draws there.
let system_colors : FixedArray[SystemColor] = [
  sys(
    "label",
    (rgba(0, 0, 0), rgba(255, 255, 255)),
    appkit="labelColor",
    macos=(rgba(0, 0, 0, alpha=0.847), rgba(255, 255, 255, alpha=0.847)),
  ),
  sys(
    "secondaryLabel",
    (rgba(60, 60, 67, alpha=0.6), rgba(235, 235, 245, alpha=0.6)),
    appkit="secondaryLabelColor",
    macos=(rgba(0, 0, 0, alpha=0.498), rgba(255, 255, 255, alpha=0.549)),
  ),
  sys(
    "tertiaryLabel",
    (rgba(60, 60, 67, alpha=0.298), rgba(235, 235, 245, alpha=0.298)),
    appkit="tertiaryLabelColor",
    macos=(rgba(0, 0, 0, alpha=0.259), rgba(255, 255, 255, alpha=0.247)),
  ),
  sys(
    "placeholderText",
    (rgba(60, 60, 67, alpha=0.298), rgba(235, 235, 245, alpha=0.298)),
    appkit="placeholderTextColor",
    macos=(rgba(0, 0, 0, alpha=0.498), rgba(255, 255, 255, alpha=0.549)),
  ),
  sys(
    "link",
    (rgba(0, 122, 255), rgba(9, 132, 255)),
    appkit="linkColor",
    macos=(rgba(0, 104, 218), rgba(65, 156, 255)),
  ),
  sys(
    "separator",
    (rgba(60, 60, 67, alpha=0.12), rgba(84, 84, 88, alpha=0.5)),
    appkit="separatorColor",
    macos=(rgba(0, 0, 0, alpha=0.1), rgba(255, 255, 255, alpha=0.12)),
  ),
  sys(
    "tint",
    (rgba(0, 136, 255), rgba(0, 145, 255)),
    appkit="controlAccentColor",
    macos=(rgba(0, 122, 255), rgba(0, 122, 255)),
  ),
  sys(
    "systemBackground",
    (rgba(255, 255, 255), rgba(0, 0, 0)),
    appkit="textBackgroundColor",
    macos=(rgba(255, 255, 255), rgba(30, 30, 30)),
  ),
  sys(
    "secondarySystemBackground",
    (rgba(242, 242, 247), rgba(28, 28, 30)),
    appkit="windowBackgroundColor",
    macos=(rgba(255, 255, 255), rgba(30, 30, 30)),
  ),
  sys(
    "systemGroupedBackground",
    (rgba(242, 242, 247), rgba(0, 0, 0)),
    appkit="windowBackgroundColor",
    macos=(rgba(255, 255, 255), rgba(30, 30, 30)),
  ),
  sys(
    "secondarySystemGroupedBackground",
    (rgba(255, 255, 255), rgba(28, 28, 30)),
    appkit="controlBackgroundColor",
    macos=(rgba(255, 255, 255), rgba(30, 30, 30)),
  ),
  sys("systemBlue", (rgba(0, 136, 255), rgba(0, 145, 255))),
  sys("systemRed", (rgba(255, 56, 60), rgba(255, 66, 69))),
  sys("systemGreen", (rgba(52, 199, 89), rgba(48, 209, 88))),
  sys("systemOrange", (rgba(255, 141, 40), rgba(255, 146, 48))),
  sys(
    "systemGray",
    (rgba(142, 142, 147), rgba(142, 142, 147)),
    macos=(rgba(142, 142, 147), rgba(152, 152, 157)),
  ),
  // The grey iOS selects a List's row in (ADR 0076); on the unfolded iPhone
  // Duo's sidebar, at regular width, it is drawn over the sidebar's glass,
  // lighter in dark, read from the iOS 27.2 simulator's captures of the
  // trial Peal, 2026-12. On the Mac, AppKit's
  // unemphasized selection, read from macOS 27.3.
  sys(
    "systemGray4",
    (rgba(209, 209, 214), rgba(58, 58, 60)),
    appkit="unemphasizedSelectedContentBackgroundColor",
    macos=(rgba(220, 220, 220), rgba(70, 70, 70)),
    also=[
      (IOS, "light", { r: 235, g: 235, b: 235, }),
      (IOS, "dark", { r: 76, g: 81, b: 84, }),
    ],
  ),
]

///|
/// The names of the system colors a token may name, as the manual lists
/// them.
pub fn system_color_names() -> Array[String] {
  system_colors.iter().map(c => c.name).collect()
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
/// Every value it is drawn as on `platform` in `appearance`: its own, then
/// those over a material.
fn SystemColor::drawn_as(
  self : SystemColor,
  platform : @design.Platform,
  appearance : String,
) -> Array[Rgba] {
  [self.on(platform, appearance)] +
  self.also
  .iter()
  .filter(a => a.0 == platform.host() && a.1 == appearance)
  .map(a => { rgb: a.2, alpha: 1.0, })
  .collect()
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
  System(SystemColor)
}

///|
/// `#RRGGBB`, or the name of a system color; `None` for anything else.
pub fn ColorValue::parse(text : String) -> ColorValue? {
  match Rgb::parse(text) {
    Some(rgb) => Some(Hex(rgb))
    None =>
      system_colors.iter().find_first(c => c.name == text).map(c => System(c))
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
    System(c) => c.on(platform, appearance)
  }
}

///|
/// Every value it is drawn as on `platform` in `appearance`: a fixed color
/// its one, a system color its own and those over a material.
pub fn ColorValue::drawn_as(
  self : ColorValue,
  platform : @design.Platform,
  appearance : String,
) -> Array[Rgba] {
  match self {
    Hex(rgb) => [{ rgb, alpha: 1.0, }]
    System(c) => c.drawn_as(platform, appearance)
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
    System(c) => (c.uikit(), ".\{c.appkit}")
  }
}

///|
/// Whether a color drawn as `rgb` is `value`, drawn over `background`, or
/// over the window's base when that is unknown.
fn drawn(
  rgb : Rgb,
  value : Rgba,
  appearance : String,
  background : Rgb?,
) -> Bool {
  value.over(background.unwrap_or(base(appearance))) == rgb
}

///|
/// The system color drawn as `rgb` on `platform` in `appearance`, if any.
pub fn system_color_of(
  rgb : Rgb,
  platform : @design.Platform,
  appearance : String,
  background? : Rgb,
) -> String? {
  system_colors
  .iter()
  .find_first(c => {
    drawn(rgb, c.on(platform, appearance), appearance, background)
  })
  .map(c => c.name)
}

///|
/// The system background colors a stock container fills itself with: a
/// List's or a Form's grouped background and its sections, a sidebar, a
/// sheet, a split view's columns.
let stock_backgrounds : FixedArray[String] = [
  "systemBackground", "systemGroupedBackground", "secondarySystemGroupedBackground",
]

///|
/// What a stock container draws beyond those colors' own values, read from
/// the iOS 27.2 simulator and macOS 27.2.1 captures of the trials
/// split-bill and habit-streaks, 2026-12-14: UIKit's elevated grouped
/// backgrounds in dark (a sheet, a split view's column).
let stock_drawn : FixedArray[(@design.Platform, String, Rgb)] = [
  // systemGroupedBackground and secondarySystemGroupedBackground, elevated.
  (IOS, "dark", { r: 28, g: 28, b: 30, }),
  (IOS, "dark", { r: 44, g: 44, b: 46, }),
]

///|
/// Whether `rgb` is the fill iOS gives a List's selected row in
/// `appearance`, where the app keeps the system's selection (systemGray4's
/// own value, read from the iPadOS 27.2 simulator's captures of the trial
/// Phsar, 2026-12: on a regular-width iPad the row runs on under an
/// inspector's glass to the window's edge): a fill the app did not choose.
pub fn list_selection_fill(
  rgb : Rgb,
  platform : @design.Platform,
  appearance : String,
) -> Bool {
  platform.host() is IOS &&
  system_colors
  .iter()
  .any(c => c.name == "systemGray4" && c.on(platform, appearance).rgb == rgb)
}

///|
/// What macOS fills a grouped Form's section with, in each appearance: no
/// AppKit color names it. In light, a pane's and a sheet's, then an
/// inspector's, over its glass; in dark the three are one. The Mac host's
/// test of a Form's sections holds each as macOS 27.2 draws it.
let mac_form_section : FixedArray[(String, Rgb)] = [
  ("light", { r: 247, g: 247, b: 247, }),
  ("light", { r: 248, g: 248, b: 248, }),
  ("dark", { r: 37, g: 37, b: 37, }),
]

///|
/// Whether macOS fills a grouped Form's section with `rgb` in `appearance`.
pub fn mac_form_section_fill(rgb : Rgb, appearance : String) -> Bool {
  mac_form_section.iter().any(s => s.0 == appearance && s.1 == rgb)
}

///|
/// Whether a stock container draws `rgb` on `platform` in `appearance`: a
/// fill the app did not choose, so no finding of tokens or of cards.
pub fn stock_fill(
  rgb : Rgb,
  platform : @design.Platform,
  appearance : String,
) -> Bool {
  system_colors
  .iter()
  .any(c => {
    stock_backgrounds.contains(c.name) &&
    drawn(rgb, c.on(platform, appearance), appearance, None)
  }) ||
  stock_drawn
  .iter()
  .any(s => s.0 == platform.host() && s.1 == appearance && s.2 == rgb) ||
  (platform is MacOS && mac_form_section_fill(rgb, appearance))
}
