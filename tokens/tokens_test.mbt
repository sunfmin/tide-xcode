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
      "    public static let textPrimary = adaptive(light: 0x1C1C1E, dark: 0xF2F2F7)",
      "    public static let surfaceBase = adaptive(light: 0xFFFFFF, dark: 0x000000)",
      "    public static let body = Font.system(.body, weight: .regular)", "    public static let title = Font.system(.largeTitle, weight: .bold)",
      "    public static let badge = Font.custom(\"Avenir Next\", size: 13, relativeTo: .caption).weight(.medium)",
      "    public static let s: CGFloat = 8", "    public static let minimumTarget: CGFloat = 44",
      "    public static let standard = Animation.easeInOut(duration: 0.25)",
    ] {
    assert_true(swift.contains(line + "\n"), msg=line)
  }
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
