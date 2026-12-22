///|
/// A design system that passes every rule, for the tests below to vary.
fn system() -> Map[String, Json] {
  {
    "kind": "tide-xcode.design-system",
    "version": 1,
    "platforms": ["iOS"],
    "variants": {
      "locales": ["en", "zh-Hans"],
      "appearances": ["light", "dark"],
      "text_sizes": ["large", "accessibility3"],
    },
    "colors": {
      "text.primary": { "light": "#1C1C1E", "dark": "#F2F2F7" },
      "surface.base": { "light": "#FFFFFF", "dark": "#000000" },
    },
    "contrast": [
      {
        "foreground": "text.primary",
        "background": "surface.base",
        "text": "body",
      },
    ],
    "typography": {
      "body": { "style": "body" },
      "title": { "style": "largeTitle", "weight": "bold" },
      "badge": {
        "family": "Avenir Next",
        "size": 13,
        "relative_to": "caption",
        "weight": "medium",
      },
    },
    "spacing": { "s": 8, "m": 16 },
    "controls": { "minimum_target": 44 },
    "motion": { "standard": { "duration_ms": 250 } },
  }
}

///|
/// The keys of what `check` finds in `json`, each with its severity.
fn found(json : Map[String, Json]) -> Array[(String, String)] raise {
  @tokens.read(Json::object(json))
  .check()
  .map(f => {
    guard ToJson::to_json(f) is Object(o) &&
      o.get("severity") is Some(String(s)) else {
      ("", "")
    }
    (f.key(), s)
  })
}

///|
test "a design system on every rule finds nothing" {
  assert_eq(found(system()), [])
}

///|
test "light/dark: a color without its dark value, or no dark variant, is an error" {
  let s = system()
  s["colors"] = {
    "text.primary": { "light": "#1C1C1E" },
    "surface.base": { "light": "#FFFFFF", "dark": "#000000" },
  }
  assert_eq(found(s), [("token_appearance:colors.text.primary", "error")])
  let s = system()
  s["variants"] = {
    "locales": ["en"],
    "appearances": ["light"],
    "text_sizes": ["large", "accessibility3"],
  }
  assert_eq(found(s), [("token_appearance:variants.appearances", "error")])
}

///|
test "contrast: #777777 on white is 4.48:1, an error for body text, not for a large title" {
  // WebAIM's checker: #777777 on #FFFFFF is 4.48:1, #767676 4.54:1.
  let gray = (hex : String, text : String) => {
    let s = system()
    s["colors"] = {
      "text.primary": { "light": hex, "dark": "#F2F2F7" },
      "surface.base": { "light": "#FFFFFF", "dark": "#000000" },
    }
    s["contrast"] = [
      {
        "foreground": "text.primary",
        "background": "surface.base",
        "text": text,
      },
    ]
    found(s)
  }
  assert_eq(gray("#777777", "body"), [
    ("token_contrast:contrast.text.primary/surface.base@light", "error"),
  ])
  assert_eq(gray("#767676", "body"), [])
  assert_eq(gray("#777777", "title"), [])
  let s = system()
  s["contrast"] = [
    { "foreground": "text.primary", "background": "surface.base" },
  ]
  s["colors"] = {
    "text.primary": { "light": "#1C1C1E", "dark": "#3A3A3C" },
    "surface.base": { "light": "#FFFFFF", "dark": "#000000" },
  }
  let keys = found(s)
  assert_eq(keys, [
    ("token_contrast:contrast.text.primary/surface.base@dark", "error"),
  ])
  // #3A3A3C: each channel linear ((58/255 + 0.055) / 1.055)^2.4 = 0.0423, so
  // (0.0425 + 0.05) / (0 + 0.05) = 1.85.
  let message = @tokens.read(Json::object(s)).check()[0]
  guard ToJson::to_json(message) is Object(o) &&
    o.get("message") is Some(String(m)) else {
    fail("no message")
  }
  assert_eq(
    m, "`text.primary` on `surface.base` is 1.85:1 in dark, below 4.50:1",
  )
}

///|
test "text scaling: a fixed size or a made-up style does not follow Dynamic Type" {
  let s = system()
  s["typography"] = {
    "fixed": { "size": 15 },
    "familyless": { "size": 15, "relative_to": "body" },
    "unknown": { "style": "giant" },
  }
  s["contrast"] = []
  assert_eq(found(s), [
    ("token_scaling:typography.fixed", "error"),
    ("token_scaling:typography.familyless", "error"),
    ("token_scaling:typography.unknown", "error"),
  ])
  let s = system()
  s["variants"] = {
    "locales": ["en"],
    "appearances": ["light", "dark"],
    "text_sizes": ["large"],
  }
  assert_eq(found(s), [("token_variants:variants.text_sizes", "error")])
}

///|
test "warnings: a small target, a thin weight and tiny type are corrected or explained" {
  let s = system()
  s["controls"] = { "minimum_target": 40 }
  s["typography"] = {
    "body": { "style": "body", "weight": "thin" },
    "tiny": { "family": "Avenir Next", "size": 9, "relative_to": "caption2" },
  }
  assert_eq(found(s), [
    ("token_weight:typography.body", "warning"),
    ("token_type_size:typography.tiny", "warning"),
    ("token_target:controls.minimum_target", "warning"),
  ])
  // A Mac-only system's floor is 20 pt.
  let s = system()
  s["platforms"] = ["macOS"]
  s["controls"] = { "minimum_target": 24 }
  assert_eq(found(s), [])
}

///|
test "a design system of another kind, version or with an unknown field is refused" {
  let refused = (s : Map[String, Json]) => {
    try {
      @tokens.read(Json::object(s)) |> ignore
      "read"
    } catch {
      @input.UnknownKind(_) => "unknown_kind"
      @input.UnknownVersion(_) => "unknown_version"
      @input.UnknownField(_) => "unknown_field"
      @input.BadInput(_) => "bad_input"
    }
  }
  let s = system()
  s["kind"] = "tide-xcode.evidence"
  assert_eq(refused(s), "unknown_kind")
  let s = system()
  s["version"] = 2
  assert_eq(refused(s), "unknown_version")
  let s = system()
  s["shadows"] = {}
  assert_eq(refused(s), "unknown_field")
  let s = system()
  s["platforms"] = ["watchOS"]
  assert_eq(refused(s), "bad_input")
}

///|
test "the system as SwiftUI: adaptive colors, Dynamic Type fonts, spacing, motion" {
  let swift = @tokens.read(Json::object(system())).swift()
  for
    line in [
      "    public static let textPrimary = adaptive(light: PlatformColor(rgb: 0x1C1C1E), dark: PlatformColor(rgb: 0xF2F2F7))",
      "    public static let surfaceBase = adaptive(light: PlatformColor(rgb: 0xFFFFFF), dark: PlatformColor(rgb: 0x000000))",
      "    public static let body = Font.system(.body, weight: .regular)", "    public static let title = Font.system(.largeTitle, weight: .bold)",
      "    public static let badge = Font.custom(\"Avenir Next\", size: 13, relativeTo: .caption).weight(.medium)",
      "    public static let s: CGFloat = 8", "    public static let minimumTarget: CGFloat = 44",
      "    public static let standard = Animation.easeInOut(duration: 0.25)",
    ] {
    assert_true(swift.contains(line + "\n"), msg=line)
  }
}

///|
test "the SwiftUI says to run `upgrade` when the system changes, as its test does" {
  let swift = @tokens.read(Json::object(system())).swift()
  assert_true(
    swift.has_prefix(
      "// Written by tide-xcode from the design system: change that file and run `upgrade`.\n",
    ),
    msg=swift,
  )
}

///|
test "contrast: a macOS system judges a style at its macOS size, smaller than iOS's" {
  // title2 is 22 pt on iOS, large text needing 3:1; on macOS it is 17 pt,
  // body text needing 4.5:1, which #777777 on white (4.48:1) misses.
  let pair = (platforms : Json) => {
    let s = system()
    s["platforms"] = platforms
    s["colors"] = {
      "text.primary": { "light": "#777777", "dark": "#F2F2F7" },
      "surface.base": { "light": "#FFFFFF", "dark": "#000000" },
    }
    s["typography"] = { "subtitle": { "style": "title2" } }
    s["contrast"] = [
      {
        "foreground": "text.primary",
        "background": "surface.base",
        "text": "subtitle",
      },
    ]
    found(s).filter(f => f.0.has_prefix("token_contrast"))
  }
  assert_eq(pair(["iOS"]), [])
  assert_eq(pair(["macOS"]), [
    ("token_contrast:contrast.text.primary/surface.base@light", "error"),
  ])
}

///|
/// The system with its text and surface the system's own colors.
fn system_colored() -> Map[String, Json] {
  let s = system()
  s["platforms"] = ["iOS", "macOS"]
  s["colors"] = {
    "text.primary": { "light": "label", "dark": "label" },
    "surface.base": {
      "light": "systemGroupedBackground",
      "dark": "systemGroupedBackground",
    },
    "surface.row": {
      "light": "secondarySystemGroupedBackground",
      "dark": "#1C1C1E",
    },
  }
  s
}

///|
test "system colors: `label` on `systemGroupedBackground` passes, and the Swift is the system's" {
  assert_eq(found(system_colored()), [])
  let swift = @tokens.read(Json::object(system_colored())).swift()
  for
    line in [
      "    #if canImport(UIKit)\n    public static let textPrimary = Color(uiColor: .label)",
      "    #else\n    public static let textPrimary = Color(nsColor: .labelColor)",
      "    public static let surfaceBase = Color(uiColor: .systemGroupedBackground)",
      "    public static let surfaceBase = Color(nsColor: .windowBackgroundColor)",
      "    public static let surfaceRow = adaptive(light: .secondarySystemGroupedBackground, dark: PlatformColor(rgb: 0x1C1C1E))",
      "    public static let surfaceRow = adaptive(light: .controlBackgroundColor, dark: PlatformColor(rgb: 0x1C1C1E))",
    ] {
    assert_true(swift.contains(line + "\n"), msg=line)
  }
}

///|
test "system colors: a name none of the system's is malformed" {
  let s = system()
  s["colors"] = {
    "text.primary": { "light": "labelColor", "dark": "#F2F2F7" },
    "surface.base": { "light": "#FFFFFF", "dark": "#000000" },
  }
  assert_eq(found(s), [("token_malformed:colors.text.primary", "error")])
}

///|
test "system colors: contrast is judged at each platform's value, a translucent one over its background" {
  // tertiaryLabel over white: iOS 60,60,67 at 0.298 is 197,197,199, whose
  // luminance 0.558 gives (1.05) / (0.608) = 1.72:1.
  let s = system()
  s["colors"] = {
    "text.primary": { "light": "tertiaryLabel", "dark": "label" },
    "surface.base": { "light": "systemBackground", "dark": "systemBackground" },
  }
  let checked = @tokens.read(Json::object(s)).check()
  assert_eq(checked.map(f => f.key()), [
    "token_contrast:contrast.text.primary/surface.base@light",
  ])
  guard ToJson::to_json(checked[0]) is Object(o) &&
    o.get("message") is Some(String(m)) else {
    fail("no message")
  }
  assert_eq(
    m, "`text.primary` on `surface.base` is 1.72:1 in light on iOS, below 4.50:1",
  )
  // On the Mac, `secondaryLabel` (black at 0.498) on white is #808080,
  // 3.94:1, short of 4.5:1 for body text; in dark (white at 0.549 on #1E1E1E)
  // it passes.
  s["colors"] = {
    "text.primary": { "light": "secondaryLabel", "dark": "secondaryLabel" },
    "surface.base": { "light": "systemBackground", "dark": "systemBackground" },
  }
  s["platforms"] = ["macOS"]
  assert_eq(found(s), [
    ("token_contrast:contrast.text.primary/surface.base@light", "error"),
  ])
}

///|
test "targets per platform: iOS's 44 pt, the Mac's control size" {
  let s = system()
  s["platforms"] = ["iOS", "macOS"]
  s["controls"] = { "minimum_target": 44, "mac_control_size": "small" }
  let system = @tokens.read(Json::object(s))
  assert_eq(found(s), [])
  assert_eq(system.minimum_target(IOS), 44.0)
  assert_eq(system.minimum_target(IPadOS), 44.0)
  assert_eq(system.minimum_target(MacOS), 20.0)
  let swift = system.swift()
  assert_true(
    swift.contains(
      "    #if os(macOS)\n    public static let size: ControlSize = .small\n    public static let minimumTarget: CGFloat = 20\n    #else\n    public static let size: ControlSize = .regular\n    public static let minimumTarget: CGFloat = 44\n    #endif\n",
    ),
  )
  s["controls"] = { "minimum_target": 44, "mac_control_size": "mini" }
  assert_eq(found(s), [("token_target:controls.mac_control_size", "warning")])
  assert_eq(@tokens.read(Json::object(s)).minimum_target(MacOS), 16.0)
  s["controls"] = { "minimum_target": 44, "mac_control_size": "huge" }
  assert_eq(found(s), [("token_malformed:controls.mac_control_size", "error")])
  // No size named: the Mac's regular controls.
  s["controls"] = { "minimum_target": 44 }
  assert_true(
    @tokens.read(Json::object(s))
    .swift()
    .contains(
      "    public static let size: ControlSize = .regular\n    public static let minimumTarget: CGFloat = 24\n",
    ),
  )
}

///|
test "the tokens' test is written from the system: each color in each appearance, a system color as AppKit resolves it" {
  let test_swift = @tokens.read(Json::object(system_colored())).swift_test(
    "TodoApp",
  )
  for
    line in [
      "@testable import TodoApp", "        XCTAssertEqual(rgba(DesignTokens.Colors.textPrimary, .aqua), rgba(Color(nsColor: .labelColor), .aqua), \"text.primary in light\")",
      "        XCTAssertEqual(rgba(DesignTokens.Colors.surfaceRow, .darkAqua), [28, 28, 30, 255], \"surface.row in dark\")",
    ] {
    assert_true(test_swift.contains(line + "\n"), msg=line)
  }
}

///|
/// The fix of the first finding of `s`, a contrast one.
fn contrast_fix(s : Map[String, Json]) -> String raise {
  let checked = @tokens.read(Json::object(s)).check()
  assert_true(checked[0].key().has_prefix("token_contrast:"))
  guard ToJson::to_json(checked[0]) is Object(o) &&
    o.get("fix") is Some(String(fix)) else {
    fail("no fix")
  }
  fix
}

///|
test "system colors: a failing pair names the system color that passes for its text" {
  // `secondaryLabel` on a row is 3.43:1 in light on iOS: body text needs
  // `label`, and `secondaryLabel` passes only where 3:1 applies.
  let s = system()
  s["platforms"] = ["iOS", "macOS"]
  let colors = (text : String, surface : String) => {
    s["colors"] = {
      "text.primary": { "light": text, "dark": text },
      "surface.base": { "light": surface, "dark": surface },
    }
  }
  colors("secondaryLabel", "secondarySystemGroupedBackground")
  assert_eq(
    contrast_fix(s),
    "set `text.primary` to `label` in light and dark, which reaches 4.50:1 on `surface.base` on every declared platform; `secondaryLabel` reaches only 3:1, for text 18 pt and above or bold: give the pair such a `text`",
  )
  // Following the advice passes.
  colors("label", "secondarySystemGroupedBackground")
  assert_eq(found(s), [])
  // `tertiaryLabel` falls short of 3:1 too: nothing is said of 3:1.
  colors("tertiaryLabel", "systemBackground")
  assert_eq(
    contrast_fix(s),
    "set `text.primary` to `label` in light and dark, which reaches 4.50:1 on `surface.base` on every declared platform",
  )
  // For large text, `secondaryLabel` is the least prominent that passes.
  s["contrast"] = [
    {
      "foreground": "text.primary",
      "background": "surface.base",
      "text": "title",
    },
  ]
  assert_eq(
    contrast_fix(s),
    "set `text.primary` to `secondaryLabel` in light and dark, which reaches 3.00:1 on `surface.base` on every declared platform",
  )
}

///|
test "a text style token keeps the style's own weight unless it names one" {
  let s = system()
  s["typography"] = {
    "body": { "style": "body" },
    "heading": { "style": "headline" },
    "plain": { "style": "headline", "weight": "regular" },
  }
  let swift = @tokens.read(Json::object(s)).swift()
  for
    line in [
      "    public static let heading = Font.system(.headline, weight: .semibold)",
      "    public static let plain = Font.system(.headline, weight: .regular)", "    public static let body = Font.system(.body, weight: .regular)",
    ] {
    assert_true(swift.contains(line + "\n"), msg=line)
  }
}

///|
test "an accent without a fill of its own fills with itself, so views that name the fill build" {
  let s = system()
  let colors : Map[String, Json] = {
    "text.primary": { "light": "#1C1C1E", "dark": "#F2F2F7" },
    "surface.base": { "light": "#FFFFFF", "dark": "#000000" },
  }
  s["colors"] = Json::object(colors)
  let fill = () => {
    @tokens.read(Json::object(s))
    .swift()
    .split("\n")
    .filter(l => l.contains(" accentFill "))
    .map(l => l.to_owned())
    .collect()
  }
  assert_eq(fill(), [])
  colors["accent"] = { "light": "#0A5FCC", "dark": "#409CFF" }
  assert_eq(fill(), ["    public static let accentFill = accent"])
  colors["accent.fill"] = { "light": "#0A5FCC", "dark": "#0A5FCC" }
  assert_eq(fill(), [
    "    public static let accentFill = adaptive(light: PlatformColor(rgb: 0x0A5FCC), dark: PlatformColor(rgb: 0x0A5FCC))",
  ])
}

///|
test "a system without a caption font names the system's caption, so views that name it build" {
  let s = system()
  let caption = () => {
    @tokens.read(Json::object(s))
    .swift()
    .split("\n")
    .filter(l => l.contains(" caption "))
    .map(l => l.to_owned())
    .collect()
  }
  s["typography"] = { "body": { "style": "body" } }
  assert_eq(caption(), [
    "    public static let caption = Font.system(.caption, weight: .regular)",
  ])
  s["typography"] = {
    "body": { "style": "body" },
    "caption": { "style": "caption", "weight": "medium" },
  }
  assert_eq(caption(), [
    "    public static let caption = Font.system(.caption, weight: .medium)",
  ])
}

///|
test "the Mac window's size is declared whole and positive; left out, the Mac display's" {
  let s = system()
  let at = () => {
    let system = @tokens.read(Json::object(s))
    (
      system.window(),
      system.swift().contains("CGSize(width: 880, height: 560)"),
    )
  }
  assert_eq(at(), ((1440, 900), false))
  s["window"] = { "width": 880, "height": 560 }
  assert_eq(found(s), [])
  assert_eq(at(), ((880, 560), true))
  for bad in [0.0, -880.0, 880.5] {
    s["window"] = { "width": Json::number(bad), "height": 560 }
    assert_eq(found(s), [("token_malformed:window.width", "error")])
  }
}

///|
test "list selection: the system's grey is iOS's, in its own appearance only" {
  fn grey(hex : String) -> @tokens.Rgb {
    @tokens.ColorValue::parse(hex).unwrap().hex().unwrap()
  }
  assert_true(@tokens.list_selection_fill(grey("#D1D1D6"), IOS, "light"))
  assert_true(@tokens.list_selection_fill(grey("#3A3A3C"), IOS, "dark"))
  // An app's own fill on a selected iPhone row is the app's.
  assert_false(@tokens.list_selection_fill(grey("#FF0000"), IOS, "light"))
  // The same grey on a Mac row is not the system's selection there.
  assert_false(@tokens.list_selection_fill(grey("#D1D1D6"), MacOS, "light"))
}

///|
test "system colors: a List's selection, `systemGray4`, is judged on each ground iOS draws it on, the Duo's sidebar glass among them" {
  // The trial Peal: on the unfolded iPhone Duo's sidebar,
  // `fault` (#FF7E71 as drawn) on the selected row's #4C5154 is 3.24:1,
  // though on the iPad List's #3A3A3C it is 4.58:1.
  let s = system()
  s["colors"] = {
    "text.primary": { "light": "#1C1C1E", "dark": "#F2F2F7" },
    "surface.base": { "light": "#FFFFFF", "dark": "#000000" },
    "fault": { "light": "#B3261E", "dark": "#FF7E71" },
    "surface.selection": { "light": "systemGray4", "dark": "systemGray4" },
  }
  s["contrast"] = [{ "foreground": "fault", "background": "surface.selection" }]
  let checked = @tokens.read(Json::object(s)).check()
  // In light, #B3261E on the iPad's #D1D1D6 is 4.30:1: no ground passes it.
  assert_eq(checked.map(f => f.key()), [
    "token_contrast:contrast.fault/surface.selection@light", "token_contrast:contrast.fault/surface.selection@dark",
  ])
  guard ToJson::to_json(checked[1]) is Object(o) &&
    o.get("message") is Some(String(m)) else {
    fail("no message")
  }
  assert_eq(
    m, "`fault` on `surface.selection` is 3.24:1 in dark on iOS, below 4.50:1",
  )
  // The measured ground is named the token, on the iPad and on the glass.
  let system = @tokens.read(Json::object(s))
  for ground in ["#3A3A3C", "#4C5154"] {
    assert_eq(
      system.names_of(@tokens.Rgb::parse(ground).unwrap(), "dark", IOS),
      ["surface.selection"],
    )
  }
  // A dark value that reads 4.5:1 on the glass's grey, and a light one on
  // the iPad's, pass.
  s["colors"] = {
    "text.primary": { "light": "#1C1C1E", "dark": "#F2F2F7" },
    "surface.base": { "light": "#FFFFFF", "dark": "#000000" },
    "fault": { "light": "#A0221B", "dark": "#FFB3AD" },
    "surface.selection": { "light": "systemGray4", "dark": "systemGray4" },
  }
  assert_eq(found(s), [])
  // The Swift names the system's colour, AppKit's unemphasized selection on
  // the Mac.
  s["platforms"] = ["iOS", "macOS"]
  let swift = @tokens.read(Json::object(s)).swift()
  for
    line in [
      "    public static let surfaceSelection = Color(uiColor: .systemGray4)", "    public static let surfaceSelection = Color(nsColor: .unemphasizedSelectedContentBackgroundColor)",
    ] {
    assert_true(swift.contains(line + "\n"), msg=line)
  }
}

///|
test "window_grounds: the system's backgrounds, and the app's own base and grouped surfaces, never a subject's" {
  let s = system_colored()
  s["colors"] = {
    "surface.base": { "light": "#FAF6EE", "dark": "systemBackground" },
    "surface.floor": { "light": "#EDE6DC", "dark": "#2B2622" },
  }
  let system = @tokens.read(Json::object(s))
  let grounds = (platform, appearance) => {
    system.window_grounds(platform, appearance).map(c => c.hex())
  }
  let pad = grounds(IPadOS, "light")
  for own in ["#FFFFFF", "#F2F2F7", "#FAF6EE"] {
    assert_true(pad.contains(own), msg=own)
  }
  assert_false(pad.contains("#EDE6DC"))
  assert_true(grounds(MacOS, "dark").contains("#1E1E1E"))
}
