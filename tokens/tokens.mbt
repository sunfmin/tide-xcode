///|
/// The kind a design system file names, and the version this reads.
pub let kind : String = "tide-xcode.design-system"

///|
/// The version of the design system format this reads.
pub let version : Int32 = 1

///|
/// Each rule a design system is checked by.
#derive(Eq, Debug)
pub(all) enum Rule {
  /// A value that does not read: a color, a name, a number.
  Malformed
  /// A color lacking its light or dark value.
  Appearance
  /// A declared text and background pair below the contrast it needs.
  Contrast
  /// Type that does not follow Dynamic Type.
  Scaling
  /// Variants every screen's evidence must cover, missing from the system.
  Variants
  /// Custom type below the platform's minimum size.
  TypeSize
  /// A thin weight, hard to read at small sizes.
  Weight
  /// A minimum control size below the platform's.
  Target
}

///|
/// Every rule, in the order the manual lists them.
pub fn Rule::all() -> Array[Rule] {
  [Malformed, Appearance, Contrast, Scaling, Variants, TypeSize, Weight, Target]
}

///|
/// The severity the rule's findings take.
pub fn Rule::severity(self : Rule) -> @design.Severity {
  match self {
    Malformed | Appearance | Contrast | Scaling | Variants => Error
    TypeSize | Weight | Target => Warning
  }
}

///|
/// The catalog entries the rule rests on.
fn Rule::guidance(self : Rule) -> FixedArray[String] {
  match self {
    Malformed => []
    Appearance => ["AD-022", "AD-024"]
    Contrast => ["AD-075"]
    Scaling => ["AD-029", "AD-121"]
    Variants => ["AD-024", "AD-074", "AD-122"]
    TypeSize => ["AD-072", "AD-073"]
    Weight => ["AD-027"]
    Target => ["AD-068", "AD-069", "AD-070", "AD-175"]
  }
}

///|
pub impl @help.Table for Rule with fn code(self) {
  match self {
    Malformed => "token_malformed"
    Appearance => "token_appearance"
    Contrast => "token_contrast"
    Scaling => "token_scaling"
    Variants => "token_variants"
    TypeSize => "token_type_size"
    Weight => "token_weight"
    Target => "token_target"
  }
}

///|
pub impl @help.Table for Rule with fn help(self) {
  match self {
    Malformed =>
      "Error. A token whose value does not read: a color neither `#RRGGBB` nor a system color, a control size none of SwiftUI's, a name that is no Swift identifier once its dots join, a number not positive."
    Appearance =>
      "Error. A color without both its `light` and `dark` value, or a system whose `variants.appearances` lacks `light` or `dark` (AD-022, AD-024)."
    Contrast =>
      "Error. A `contrast` pair below 4.5:1 in either appearance, or below 3:1 for text 18 pt and above or bold, at the style's default size (AD-075). A system color is judged at its value on each declared platform, a translucent one over its background."
    Scaling =>
      "Error. A type token that does not scale with Dynamic Type: a `style` that is no text style, or a `size` without `relative_to` (AD-029, AD-121)."
    Variants =>
      "Error. `variants` lacking a locale, the default text size `large`, or an accessibility size `accessibility1` to `accessibility5` (AD-024, AD-074, AD-122)."
    TypeSize =>
      "Warning. A custom `size` below the platform's minimum: 11 pt on iOS and iPadOS, 10 pt on macOS (AD-072, AD-073)."
    Weight => "Warning. A `weight` of `ultraLight`, `thin` or `light` (AD-027)."
    Target =>
      "Warning. `controls.minimum_target` below 44 pt where iOS or iPadOS is declared; `controls.mac_control_size` `mini`, below the Mac's 20 pt, where macOS is (AD-068, AD-069, AD-070, AD-175)."
  }
}

///|
/// A finding of `rule` at `at`.
fn Rule::finding(
  self : Rule,
  at : String,
  message : String,
  fix : String,
) -> @design.Finding {
  @design.Finding::new(
    @help.Table::code(self),
    self.severity(),
    at~,
    message~,
    fix~,
    guidance=self.guidance(),
  )
}

///|
/// The Dynamic Type text styles, by SwiftUI's names, with their default
/// sizes in points on iOS and on macOS, and whether the style is bold: the
/// one bold style, `headline`, is `semibold`.
let text_styles : FixedArray[(String, Double, Double, Bool)] = [
  ("largeTitle", 34.0, 26.0, false),
  ("title", 28.0, 22.0, false),
  ("title2", 22.0, 17.0, false),
  ("title3", 20.0, 15.0, false),
  ("headline", 17.0, 13.0, true),
  ("subheadline", 15.0, 11.0, false),
  ("body", 17.0, 13.0, false),
  ("callout", 16.0, 12.0, false),
  ("footnote", 13.0, 10.0, false),
  ("caption", 12.0, 10.0, false),
  ("caption2", 11.0, 10.0, false),
]

///|
/// The default size in points of the text style `style`, by SwiftUI's name,
/// on macOS where `mac`, else on iOS.
pub fn style_points(style : String, mac~ : Bool) -> Double? {
  text_styles
  .iter()
  .find_first(s => s.0 == style)
  .map(s => if mac { s.2 } else { s.1 })
}

///|
/// The weights SwiftUI names, lightest first.
let weights : FixedArray[String] = [
  "ultraLight", "thin", "light", "regular", "medium", "semibold", "bold", "heavy",
  "black",
]

///|
/// Whether `weight` counts as bold for contrast.
pub fn bold(weight : String) -> Bool {
  weight == "bold" || weight == "heavy" || weight == "black"
}

///|
/// The text sizes, by SwiftUI's `DynamicTypeSize` names.
let text_sizes : FixedArray[String] = [
  "xSmall", "small", "medium", "large", "xLarge", "xxLarge", "xxxLarge", "accessibility1",
  "accessibility2", "accessibility3", "accessibility4", "accessibility5",
]

///|
/// A color token: its name and its value in each appearance.
#derive(Eq, Debug)
pub struct ColorToken {
  name : String
  light : ColorValue?
  dark : ColorValue?
}

///|
/// The token's value in `appearance`, as read.
fn ColorToken::value(self : ColorToken, appearance : String) -> ColorValue? {
  if appearance == "dark" {
    self.dark
  } else {
    self.light
  }
}

///|
/// The color token of the app's tint: its interactive text and symbols, the
/// asset catalog's accent color, but a Mac's, and the app icon's fill.
pub let accent_token : String = "accent"

///|
/// The color token under white text: a prominent button's fill, a selected
/// row's, and so the asset catalog's accent color on a Mac, where AppKit
/// fills both with it. The accent itself when the system declares none, so a project
/// older than the token builds with the views that name it.
pub let accent_fill_token : String = "accent.fill"

///|
/// The type token of a small label over what it names, a starter field's
/// name over it: the system's own caption when the system declares none, so a
/// project older than the starter views that name it builds with them.
pub let caption_token : String = "caption"

///|
/// A type token: a text style, or a custom size relative to one.
#derive(Eq, Debug)
pub struct TypeToken {
  name : String
  style : String?
  family : String?
  size : Double?
  relative_to : String?
  weight : String
}

///|
/// A text color and the background it is read on, in the type it is set in.
#derive(Eq, Debug)
pub struct Pair {
  foreground : String
  background : String
  text : String?
}

///|
/// A named number: a spacing, a duration.
#derive(Eq, Debug)
pub struct Measure {
  name : String
  value : Double
}

///|
/// A project's design system, as read.
#derive(Eq, Debug)
pub struct DesignSystem {
  platforms : FixedArray[@design.Platform]
  locales : FixedArray[String]
  appearances : FixedArray[String]
  text_sizes : FixedArray[String]
  colors : FixedArray[ColorToken]
  pairs : FixedArray[Pair]
  types : FixedArray[TypeToken]
  spacing : FixedArray[Measure]
  /// The least target of a control on iOS and iPadOS, in points.
  minimum_target : Double
  /// The size every Mac control takes, by SwiftUI's `ControlSize` names.
  mac_control_size : String
  /// The size the app's Mac window opens at, width and height in points.
  window : (Int32, Int32)
  motion : FixedArray[Measure]
  /// What reading found wrong in values it could still hold.
  read_findings : FixedArray[@design.Finding]
}

///|
/// The locales every screen's evidence covers.
pub fn DesignSystem::locales(self : DesignSystem) -> Array[String] {
  Array::from_fixed_array(self.locales)
}

///|
/// The appearances every screen's evidence covers.
pub fn DesignSystem::appearances(self : DesignSystem) -> Array[String] {
  Array::from_fixed_array(self.appearances)
}

///|
/// The text sizes every screen's evidence covers.
pub fn DesignSystem::text_sizes(self : DesignSystem) -> Array[String] {
  Array::from_fixed_array(self.text_sizes)
}

///|
/// The size the app's Mac window opens at, width and height in points: what
/// `DesignTokens.Window.size` says, and what evidence draws the Mac at.
pub fn DesignSystem::window(self : DesignSystem) -> (Int32, Int32) {
  self.window
}

///|
/// The window of a system that declares none: the App Store's Mac display,
/// in points.
let undeclared_window : (Int32, Int32) = (1440, 900)

///|
/// The Mac's control sizes, by SwiftUI's `ControlSize` names, each with the
/// height in points of a push button drawn at it, read from AppKit on macOS
/// 27.2.1.
let control_sizes : FixedArray[(String, Double)] = [
  ("mini", 16.0),
  ("small", 20.0),
  ("regular", 24.0),
  ("large", 28.0),
  ("extraLarge", 36.0),
]

///|
/// The Mac's control sizes, smallest first.
pub fn control_size_names() -> Array[String] {
  control_sizes.iter().map(s => s.0).collect()
}

///|
/// The least target the Mac recommends, in points: a `small` control
/// (AD-069).
let mac_least_target : Double = 20.0

///|
/// The height in points of a Mac control at the control size `name`, if it
/// is one.
fn control_height(name : String) -> Double? {
  control_sizes.iter().find_first(s => s.0 == name).map(s => s.1)
}

///|
/// The height in points of a Mac control at the system's control size.
fn DesignSystem::mac_control_height(self : DesignSystem) -> Double {
  control_height(self.mac_control_size).unwrap_or(mac_least_target)
}

///|
/// The least size, in points, of a control's target on `platform`: the
/// system's `minimum_target` on iOS and iPadOS; on macOS, where a control's
/// size is its `.controlSize`, the Mac's least, 20 pt, or a `mini`
/// control's height when the system declares it.
pub fn DesignSystem::minimum_target(
  self : DesignSystem,
  platform : @design.Platform,
) -> Double {
  match platform.host() {
    MacOS => @cmp.minimum(self.mac_control_height(), mac_least_target)
    _ => self.minimum_target
  }
}

///|
/// The color token drawn as `color` on `platform` in `appearance`, if any: a
/// system color as the platform resolves it, a translucent value drawn over
/// `background`, or the window's base when it is unknown. A frame's pixels
/// round a color by one level in a channel, so one that near is the token.
pub fn DesignSystem::token_of(
  self : DesignSystem,
  color : Rgb,
  appearance : String,
  platform : @design.Platform,
  background? : Rgb,
) -> String? {
  for token in self.colors {
    if token.value(appearance) is Some(value) &&
      value
      .resolve(platform, appearance)
      .over(background.unwrap_or(base(appearance)))
      .near(color) {
      return Some(token.name)
    }
  }
  None
}

///|
/// The names of the tokens the starter draws a screen's own ground in.
let window_tokens : FixedArray[String] = ["surface.base", "surface.grouped"]

///|
/// The colors a window's own ground is drawn in on `platform` in
/// `appearance`, before a screen draws anything of its subject: the system's
/// background and grouped background, and `surface.base` and
/// `surface.grouped` where the system declares them its own.
pub fn DesignSystem::window_grounds(
  self : DesignSystem,
  platform : @design.Platform,
  appearance : String,
) -> Array[Rgb] {
  let declared = self.colors
    .iter()
    .filter(c => window_tokens.contains(c.name))
    .filter_map(c => c.value(appearance))
  let system = ["systemBackground", "systemGroupedBackground"]
    .iter()
    .filter_map(name => ColorValue::parse(name))
  system
  .concat(declared)
  .flat_map(v => v.drawn_as(platform, appearance).iter())
  .map(v => v.over(base(appearance)))
  .collect()
}

///|
/// Whether the token `name` is declared a background: a `contrast` pair's
/// `background`, or a `surface.*`.
fn DesignSystem::background_token(self : DesignSystem, name : String) -> Bool {
  name.has_prefix("surface.") ||
  self.pairs.iter().any(p => p.background == name)
}

///|
/// The names of the color tokens that draw `color` on `platform` in
/// `appearance` in one role, to name a measured color by: as a ground,
/// `on` absent, those declared a background, drawn over the window's base;
/// as text on the ground `on`, every other one and a pair's `foreground`.
/// Each that shares the value, in the system's order; none when no token of
/// the role draws it, whatever a token of the other draws.
pub fn DesignSystem::names_of(
  self : DesignSystem,
  color : Rgb,
  appearance : String,
  platform : @design.Platform,
  on? : Rgb,
) -> Array[String] {
  self.colors
  .iter()
  .filter(token => {
    let role = match on {
      None => self.background_token(token.name)
      Some(_) =>
        !self.background_token(token.name) ||
        self.pairs.iter().any(p => p.foreground == token.name)
    }
    role &&
    token.value(appearance) is Some(value) &&
    value
    .drawn_as(platform, appearance)
    .iter()
    .any(v => drawn(color, v, appearance, on))
  })
  .map(token => token.name)
  .collect()
}

///|
/// Whether `name` is letters and digits in parts joined by `.`, the first a
/// lowercase letter: it becomes a Swift identifier.
fn token_name(name : String) -> Bool {
  let parts = name.split(".").to_array()
  parts
  .iter()
  .all(p => {
    p.length() > 0 &&
    p
    .iter()
    .all(c => {
      (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9')
    })
  }) &&
  name.length() > 0 &&
  name.to_array()[0] >= 'a' &&
  name.to_array()[0] <= 'z'
}

///|
/// The Swift identifier of a token name: its parts joined, each after the
/// first capitalized. `text.primary` is `textPrimary`.
pub fn swift_name(name : String) -> String {
  let buf = StringBuilder()
  for i, part in name.split(".").to_array() {
    for j, c in part.to_array() {
      if i > 0 && j == 0 && c >= 'a' && c <= 'z' {
        buf.write_char((c.to_int() - 32).unsafe_to_char())
      } else {
        buf.write_char(c)
      }
    }
  }
  buf.to_string()
}

///|
/// The fields of the design system file.
let fields : Array[String] = [
  "platforms", "variants", "colors", "contrast", "typography", "spacing", "controls",
  "window", "motion",
]

///|
/// A design system file's JSON read: refused when its shape is wrong, its
/// values' faults kept as findings for `check`.
pub fn read(json : Json) -> DesignSystem raise @input.InputError {
  let o = @input.Obj::stamped(json, "the design system", kind, version, fields)
  let found : Array[@design.Finding] = []
  let platforms = o
    .strings("platforms")
    .map(name => {
      match @design.Platform::parse(name) {
        Some(p) => p
        None =>
          raise @input.BadInput(
            "the design system's platform `\{name}` is none of iOS, iPadOS, macOS",
          )
      }
    })
  guard platforms.length() > 0 else {
    raise @input.BadInput(
      "the design system names no `platforms`: list those it is built for, of iOS, iPadOS, macOS",
    )
  }
  let variants = match o.get("variants") {
    Some(v) =>
      @input.Obj::new(v, "the design system's variants", [
        "locales", "appearances", "text_sizes",
      ])
    None => @input.Obj::new({}, "the design system's variants", [])
  }
  let colors = o
    .entries("colors")
    .map(entry => {
      let (name, value) = entry
      let at = "colors.\{name}"
      if !token_name(name) {
        found.push(
          Malformed.finding(
            at,
            "`\{name}` is no token name",
            "name it in lowercase-led parts of letters and digits joined by `.`, such as `text.primary`",
          ),
        )
      }
      let c = @input.Obj::new(value, "the design system's \{at}", [
        "light", "dark",
      ])
      let read = appearance => {
        match c.string_or_none(appearance) {
          None => {
            found.push(
              Appearance.finding(
                at,
                "`\{name}` has no \{appearance} value",
                "give `\{name}` both `light` and `dark`, each `#RRGGBB` or a system color",
              ),
            )
            None
          }
          Some(text) =>
            match ColorValue::parse(text) {
              Some(value) => Some(value)
              None => {
                found.push(
                  Malformed.finding(
                    at,
                    "`\{name}`'s \{appearance} value `\{text}` is neither `#RRGGBB` nor a system color",
                    "write it as `#` and six hex digits, or name one of \{system_color_names().join(", ")}",
                  ),
                )
                None
              }
            }
        }
      }
      let light = read("light")
      let dark = read("dark")
      { name, light, dark, }
    })
  let pairs = o
    .items("contrast")
    .mapi((i, item) => {
      let p = @input.Obj::new(item, "the design system's contrast[\{i}]", [
        "foreground", "background", "text",
      ])
      {
        foreground: p.string("foreground"),
        background: p.string("background"),
        text: p.string_or_none("text"),
      }
    })
  let types = o
    .entries("typography")
    .map(entry => {
      let (name, value) = entry
      let t = @input.Obj::new(value, "the design system's typography.\{name}", [
        "style", "family", "size", "relative_to", "weight",
      ])
      {
        name,
        style: t.string_or_none("style"),
        family: t.string_or_none("family"),
        size: t.number_or_none("size"),
        relative_to: t.string_or_none("relative_to"),
        // A text style keeps its own weight unless the token names one.
        weight: t
        .string_or_none("weight")
        .unwrap_or_else(() => {
          let style = t.string_or_none("style")
          if text_styles.iter().any(s => Some(s.0) == style && s.3) {
            "semibold"
          } else {
            "regular"
          }
        }),
      }
    })
  let measures = (key : String, field : String) => {
    o
    .entries(key)
    .map(entry => {
      let (name, value) = entry
      let at = "\{key}.\{name}"
      let number = match value {
        Number(n, ..) => n
        Object(_) =>
          @input.Obj::new(value, "the design system's \{at}", [field]).number(
            field,
          )
        _ => raise @input.BadInput("the design system's \{at} is not a number")
      }
      if !token_name(name) || number <= 0.0 {
        found.push(
          Malformed.finding(
            at,
            "`\{at}` is not a token name with a positive value",
            "name it as a color token is named, and give it a value above 0",
          ),
        )
      }
      { name, value: number, }
    })
  }
  let spacing = measures("spacing", "points")
  let motion = measures("motion", "duration_ms")
  let controls = match o.get("controls") {
    Some(c) =>
      @input.Obj::new(c, "the design system's controls", [
        "minimum_target", "mac_control_size",
      ])
    None => @input.Obj::new({}, "the design system's controls", [])
  }
  let minimum_target = controls.number_or_none("minimum_target").unwrap_or(0.0)
  let mac_control_size = controls
    .string_or_none("mac_control_size")
    .unwrap_or("regular")
  if control_height(mac_control_size) is None {
    found.push(
      Malformed.finding(
        "controls.mac_control_size",
        "`\{mac_control_size}` is no control size",
        "use one of \{control_sizes.iter().map(s => s.0).collect().join(", ")}",
      ),
    )
  }
  let window = match o.get("window") {
    Some(w) => {
      let w = @input.Obj::new(w, "the design system's window", [
        "width", "height",
      ])
      let side = (name : String) => {
        let points = w.number(name)
        if points < 1.0 || points != points.floor() {
          found.push(
            Malformed.finding(
              "window.\{name}",
              "the window's \{name}, \{points}, is no whole number of points above 0",
              "give `window` the `width` and `height` the Mac app opens at, in whole points",
            ),
          )
        }
        points.to_int()
      }
      (side("width"), side("height"))
    }
    None => undeclared_window
  }
  {
    platforms: FixedArray::from_array(platforms),
    locales: FixedArray::from_array(variants.strings("locales")),
    appearances: FixedArray::from_array(variants.strings("appearances")),
    text_sizes: FixedArray::from_array(variants.strings("text_sizes")),
    colors: FixedArray::from_array(colors),
    pairs: FixedArray::from_array(pairs),
    types: FixedArray::from_array(types),
    spacing: FixedArray::from_array(spacing),
    minimum_target,
    mac_control_size,
    window,
    motion: FixedArray::from_array(motion),
    read_findings: FixedArray::from_array(found),
  }
}

///|
/// Whether the system is built for `platform`.
pub fn DesignSystem::targets(
  self : DesignSystem,
  platform : @design.Platform,
) -> Bool {
  self.platforms.iter().any(p => p == platform)
}

///|
/// The default size, in points, and boldness of a type token, on the
/// system's smallest platform: macOS's sizes when it is declared.
fn DesignSystem::type_size(
  self : DesignSystem,
  t : TypeToken,
) -> (Double, Bool) {
  let mac = self.targets(MacOS)
  let style = if t.style is None { t.relative_to } else { t.style }
  let mut points = 17.0
  let mut bold_style = false
  for s in text_styles {
    if Some(s.0) == style {
      points = if mac { s.2 } else { s.1 }
      bold_style = s.3
    }
  }
  if t.size is Some(size) {
    points = size
  }
  (points, bold_style || bold(t.weight))
}

///|
/// Everything wrong with the design system, each a finding; none when it may
/// be built on.
pub fn DesignSystem::check(self : DesignSystem) -> Array[@design.Finding] {
  let found = Array::from_fixed_array(self.read_findings)
  // The variants every screen's evidence must cover.
  for appearance in ["light", "dark"] {
    if !self.appearances.iter().any(a => a == appearance) {
      found.push(
        Appearance.finding(
          "variants.appearances",
          "the variants lack the \{appearance} appearance",
          "add `\{appearance}` to `variants.appearances`",
        ),
      )
    }
  }
  if self.locales.length() == 0 {
    found.push(
      Variants.finding(
        "variants.locales", "the variants name no locale", "list every locale the app ships in `variants.locales`, its development locale first",
      ),
    )
  }
  for size in self.text_sizes {
    if !text_sizes.iter().any(s => s == size) {
      found.push(
        Malformed.finding(
          "variants.text_sizes",
          "`\{size}` is no Dynamic Type size",
          "use SwiftUI's `DynamicTypeSize` names, `large` the default",
        ),
      )
    }
  }
  if !self.text_sizes.iter().any(s => s == "large") ||
    !self.text_sizes.iter().any(s => s.has_prefix("accessibility")) {
    found.push(
      Variants.finding(
        "variants.text_sizes", "the variants lack the default text size `large` or an accessibility size",
        "list `large` and the largest accessibility size the app supports, such as `accessibility3`",
      ),
    )
  }
  // Type.
  for t in self.types {
    let at = "typography.\{t.name}"
    let style_ok = s => text_styles.iter().any(ts => ts.0 == s)
    match (t.style, t.size, t.relative_to) {
      (Some(style), None, None) if style_ok(style) && t.family is None => ()
      (None, Some(_), Some(relative)) if style_ok(relative) &&
        t.family is Some(_) => ()
      (Some(style), None, None) if t.family is None =>
        found.push(
          Scaling.finding(
            at,
            "`\{style}` is no Dynamic Type text style",
            "use one of \{text_styles.iter().map(s => s.0).collect().join(", ")}",
          ),
        )
      (None, Some(_), _) =>
        found.push(
          Scaling.finding(
            at,
            "`\{t.name}` has a fixed size that does not follow Dynamic Type",
            "give it a `family` and `relative_to`, the text style it scales with, or use a `style` alone",
          ),
        )
      _ =>
        found.push(
          Scaling.finding(
            at,
            "`\{t.name}` is neither a `style` alone nor a `family` and `size` with `relative_to`",
            "give it `style` alone, or `family`, `size` and `relative_to`",
          ),
        )
    }
    if t.size is Some(size) {
      let floor = if self.targets(IOS) || self.targets(IPadOS) {
        11.0
      } else {
        10.0
      }
      if size < floor {
        found.push(
          TypeSize.finding(
            at,
            "`\{t.name}` is \{size} pt, below the \{floor} pt minimum",
            "raise it to \{floor} pt or more, or explain why it may stay",
          ),
        )
      }
    }
    if !weights.iter().any(w => w == t.weight) {
      found.push(
        Malformed.finding(
          at,
          "`\{t.weight}` is no font weight",
          "use one of \{weights.iter().collect().join(", ")}",
        ),
      )
    } else if t.weight == "ultraLight" ||
      t.weight == "thin" ||
      t.weight == "light" {
      found.push(
        Weight.finding(
          at,
          "`\{t.name}` is set in `\{t.weight}`, hard to read at small sizes",
          "use `regular` or heavier, or explain why it may stay",
        ),
      )
    }
  }
  // Contrast, in each appearance.
  for pair in self.pairs {
    let at = "contrast.\{pair.foreground}/\{pair.background}"
    let fg = self.colors.iter().find_first(c => c.name == pair.foreground)
    let bg = self.colors.iter().find_first(c => c.name == pair.background)
    let text = match pair.text {
      Some(name) => self.types.iter().find_first(t => t.name == name)
      None => None
    }
    match (fg, bg) {
      (Some(fg), Some(bg)) => {
        let (points, is_bold) = match text {
          Some(t) => self.type_size(t)
          None => (17.0, false)
        }
        if pair.text is Some(name) && text is None {
          found.push(
            Malformed.finding(
              at,
              "`\{name}` is no typography token",
              "name a token of `typography`",
            ),
          )
        }
        let need = minimum_contrast(large_text(points, is_bold))
        for appearance in ["light", "dark"] {
          guard fg.value(appearance) is Some(f) &&
            bg.value(appearance) is Some(b) else {
            continue
          }
          // Each platform's value, the first below the need reported: a
          // fixed pair reads the same on every one.
          for platform in self.hosts() {
            let have = drawn_contrast(f, b, platform, appearance)
            if have < need {
              let on = if f is System(_) || b is System(_) {
                " on \{platform.name()}"
              } else {
                ""
              }
              found.push(
                Contrast.finding(
                  "\{at}@\{appearance}",
                  "`\{fg.name}` on `\{bg.name}` is \{ratio(have)} in \{appearance}\{on}, below \{ratio(need)}",
                  self
                  .system_fix(fg, bg, need)
                  .unwrap_or(
                    "change `\{fg.name}` or `\{bg.name}` in \{appearance} until the pair reaches \{ratio(need)}",
                  ),
                ),
              )
              break
            }
          }
        }
      }
      _ =>
        found.push(
          Malformed.finding(
            at, "the pair names a color that is no token", "name two tokens of `colors`",
          ),
        )
    }
  }
  // Controls, each platform's.
  if (self.targets(IOS) || self.targets(IPadOS)) && self.minimum_target < 44.0 {
    found.push(
      Target.finding(
        "controls.minimum_target",
        "the minimum target is \{self.minimum_target} pt, below the 44 pt of iOS and iPadOS",
        "set `controls.minimum_target` to 44 or more, or explain why it may stay",
      ),
    )
  }
  if self.targets(MacOS) && self.mac_control_height() < mac_least_target {
    found.push(
      Target.finding(
        "controls.mac_control_size",
        "a `\{self.mac_control_size}` Mac control is \{self.mac_control_height()} pt, below the Mac's \{mac_least_target} pt",
        "set `controls.mac_control_size` to `small` or larger, or explain why it may stay",
      ),
    )
  }
  found
}

///|
/// The hosts of the declared platforms, each once: iOS for iOS and iPadOS,
/// whose system colors are the same, and macOS.
fn DesignSystem::hosts(self : DesignSystem) -> Array[@design.Platform] {
  let found : Array[@design.Platform] = []
  for p in self.platforms {
    if !found.contains(p.host()) {
      found.push(p.host())
    }
  }
  found
}

///|
/// The contrast of `fg` drawn over `bg` on `platform` in `appearance`, a
/// translucent `bg` over the window's base: on a system color drawn on
/// several grounds, the least.
fn drawn_contrast(
  fg : ColorValue,
  bg : ColorValue,
  platform : @design.Platform,
  appearance : String,
) -> Double {
  bg
  .drawn_as(platform, appearance)
  .iter()
  .map(b => {
    let back = b.over(base(appearance))
    contrast(fg.resolve(platform, appearance).over(back), back)
  })
  .fold(init=1.0e300, @cmp.minimum)
}

///|
/// The system colors meant for text, most prominent first.
let text_colors : FixedArray[String] = [
  "label", "secondaryLabel", "tertiaryLabel",
]

///|
/// Whether `fg`, drawn on the token `bg`, reaches `need` in light and in
/// dark on every declared platform.
fn DesignSystem::reaches(
  self : DesignSystem,
  fg : ColorValue,
  bg : ColorToken,
  need : Double,
) -> Bool {
  ["light", "dark"]
  .iter()
  .all(appearance => {
    match bg.value(appearance) {
      None => true
      Some(b) =>
        self
        .hosts()
        .iter()
        .all(platform => drawn_contrast(fg, b, platform, appearance) >= need)
    }
  })
}

///|
/// The advice for a pair whose text is a system color and falls short of
/// `need`: the least prominent text color that reaches `need` on `bg`, and
/// which of the token's own reach 3:1, for large text alone. `None` when
/// the text is no system color, or none reaches it.
fn DesignSystem::system_fix(
  self : DesignSystem,
  fg : ColorToken,
  bg : ColorToken,
  need : Double,
) -> String? {
  let reaches = (name : String, need : Double) => {
    ColorValue::parse(name) is Some(value) && self.reaches(value, bg, need)
  }
  let named = ["light", "dark"].filter_map(a => {
    guard fg.value(a) is Some(System(c)) else { None }
    Some(c.name)
  })
  guard named.length() > 0 &&
    text_colors.iter().filter(c => reaches(c, need)).last() is Some(color) else {
    return None
  }
  let large = minimum_contrast(true)
  let only_large = if need > large && reaches(named[0], large) {
    "; `\{named[0]}` reaches only 3:1, for text 18 pt and above or bold: give the pair such a `text`"
  } else {
    ""
  }
  Some(
    "set `\{fg.name}` to `\{color}` in light and dark, which reaches \{ratio(need)} on `\{bg.name}` on every declared platform\{only_large}",
  )
}
