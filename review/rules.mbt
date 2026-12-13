///|
/// Each rule `tide-xcode` decides from the evidence alone.
#derive(Eq, Debug)
pub(all) enum Rule {
  /// Text below the contrast it needs against its background.
  Contrast
  /// An element a person acts on, with no name VoiceOver reads.
  Label
  /// Text the locale's strings lack.
  Localized
  /// A screen and state lacking a variant the design system requires.
  Coverage
  /// Text cut off.
  Truncated
  /// Text the same size at the default and an accessibility text size.
  Scaling
  /// A control smaller than the platform's minimum target.
  Target
  /// An image neither hidden from VoiceOver nor described.
  ImageLabel
  /// A rendered color that is no token of the design system.
  Token
}

///|
/// Every rule, in the order the manual lists them.
pub fn Rule::all() -> Array[Rule] {
  [
    Contrast,
    Label,
    Localized,
    Coverage,
    Truncated,
    Scaling,
    Target,
    ImageLabel,
    Token,
  ]
}

///|
/// The severity of the rule's findings.
pub fn Rule::severity(self : Rule) -> @design.Severity {
  match self {
    Contrast | Label | Localized | Coverage => Error
    Truncated | Scaling | Target | ImageLabel | Token => Warning
  }
}

///|
/// The catalog entries the rule rests on.
fn Rule::guidance(self : Rule) -> FixedArray[String] {
  match self {
    Contrast => ["AD-075"]
    Label => ["AD-082"]
    Localized => ["AD-097", "AD-122"]
    Coverage => ["AD-024", "AD-074", "AD-122"]
    Truncated => ["AD-074", "AD-124"]
    Scaling => ["AD-074", "AD-121"]
    Target => ["AD-068", "AD-069", "AD-070"]
    ImageLabel => ["AD-083", "AD-084"]
    Token => ["AD-021", "AD-022"]
  }
}

///|
pub impl @help.Table for Rule with fn code(self) {
  match self {
    Contrast => "contrast"
    Label => "label"
    Localized => "localized"
    Coverage => "coverage"
    Truncated => "truncated"
    Scaling => "text_scaling"
    Target => "target_size"
    ImageLabel => "image_label"
    Token => "off_token"
  }
}

///|
pub impl @help.Table for Rule with fn help(self) {
  match self {
    Contrast =>
      "Error. Visible, enabled text whose `foreground` on `background` is below 4.5:1, or 3:1 at 18 pt and above or bold (AD-075). Hidden and disabled elements are not judged."
    Label =>
      "Error. A visible `button`, `link`, `toggle`, `text_field`, `slider`, `tab`, `menu` or `picker` with no `label` (AD-082)."
    Localized =>
      "Error. Visible text the host marks `localized: false`: the locale's strings lack it. Text marked `verbatim` (a name, a number the user typed) is not judged, nor is text that reads the same in two locales."
    Coverage =>
      "Error. A screen and state in scope lacking a capture in `light` or `dark`, in one of the design system's locales, or at one of its text sizes (AD-024, AD-074, AD-122)."
    Truncated => "Warning. Text the host marks `truncated` (AD-074, AD-124)."
    Scaling =>
      "Warning. Text whose `points` are the same at `large` and at an accessibility size, the variant otherwise the same (AD-074, AD-121)."
    Target =>
      "Warning. A visible control narrower or shorter than 44 pt on iOS and iPadOS, 20 pt on macOS (AD-068, AD-069, AD-070)."
    ImageLabel =>
      "Warning. An `image` neither `hidden` from VoiceOver, as a decorative one is, nor given a `label` (AD-083, AD-084)."
    Token =>
      "Warning. A `foreground` or `background` that is no color token of the design system in that appearance (AD-021, AD-022)."
  }
}

///|
/// A finding of `rule` at `at`, in `captures`.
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
/// What the rules found, one finding per rule and place, with the captures
/// it fired in.
#derive(Eq, Debug)
pub struct Found {
  finding : @design.Finding
  captures : FixedArray[String]
}

///|
/// The finding.
pub fn Found::finding(self : Found) -> @design.Finding {
  self.finding
}

///|
/// The ids of the captures it fired in.
pub fn Found::captures(self : Found) -> Array[String] {
  Array::from_fixed_array(self.captures)
}

///|
pub impl ToJson for Found with fn to_json(self) {
  guard ToJson::to_json(self.finding) is Object(o) else { Json::null() }
  o["captures"] = ToJson::to_json(self.captures)
  Json::object(o)
}

///|
/// Findings gathered by key, each keeping the captures it fired in, in the
/// order first found.
priv struct Gather(Array[(@design.Finding, Array[String])])

///|
fn Gather::add(
  self : Gather,
  finding : @design.Finding,
  capture : String,
) -> Unit {
  for entry in self.0 {
    if entry.0.key() == finding.key() {
      if !entry.1.contains(capture) {
        entry.1.push(capture)
      }
      return
    }
  }
  self.0.push((finding, [capture]))
}

///|
fn Gather::found(self : Gather) -> Array[Found] {
  self.0.map(e => { finding: e.0, captures: FixedArray::from_array(e.1), })
}

///|
/// The least size of a control's target on `platform`, in points.
fn target(platform : @design.Platform) -> Double {
  match platform {
    IOS | IPadOS => 44.0
    MacOS => 20.0
  }
}

///|
/// What the rules find in `captures`, of which `scoped` are those in scope,
/// against the design system `system`.
pub fn run(
  captures : Array[Capture],
  scoped : Array[String],
  system : @tokens.DesignSystem,
) -> Array[Found] {
  let gather = Gather([])
  for c in captures {
    let id = c.id()
    let appearance = c.variant.appearance
    for e in c.elements {
      if e.hidden {
        continue
      }
      let at = c.at(e.id)
      // Contrast and tokens.
      let fg = e.foreground.bind(@tokens.Rgb::parse)
      let bg = e.background.bind(@tokens.Rgb::parse)
      if e.text is Some(_) && e.enabled && fg is Some(fg) && bg is Some(bg) {
        let large = @tokens.large_text(
          e.points.unwrap_or(17.0),
          @tokens.bold(e.weight),
        )
        let need = @tokens.minimum_contrast(large)
        let have = @tokens.contrast(fg, bg)
        if have < need {
          gather.add(
            Contrast.finding(
              at,
              "`\{e.id}` is \{@tokens.ratio(have)}, below \{@tokens.ratio(need)}",
              "use a foreground and background token pair the design system checks for contrast",
            ),
            id,
          )
        }
      }
      for color in [e.foreground, e.background] {
        match color {
          Some(text) =>
            match @tokens.Rgb::parse(text) {
              Some(rgb) if system.token_of(rgb, appearance) is None =>
                gather.add(
                  Token.finding(
                    at,
                    "`\{e.id}` renders \{rgb.hex()}, no color token in \{appearance}",
                    "use a color of `DesignTokens.Colors`, or add the color to the design system",
                  ),
                  id,
                )
              _ => ()
            }
          None => ()
        }
      }
      // VoiceOver.
      let named = e.label is Some(l) && l != ""
      if interactive_role(e.role) && !named {
        gather.add(
          Label.finding(
            at,
            "`\{e.id}` is a \{e.role} VoiceOver reads no name for",
            "give it an accessibility label saying what it does",
          ),
          id,
        )
      }
      if e.role == "image" && !named {
        gather.add(
          ImageLabel.finding(
            at,
            "the image `\{e.id}` is neither hidden from VoiceOver nor described",
            "describe what it conveys, or hide it from VoiceOver if it is decorative",
          ),
          id,
        )
      }
      // Text.
      if e.text is Some(_) && !e.localized && !e.verbatim {
        gather.add(
          Localized.finding(
            at,
            "`\{e.id}` has no string in `\{c.variant.locale}`",
            "add its string to the `\{c.variant.locale}` table, or mark it verbatim if it is not to be translated",
          ),
          id,
        )
      }
      if e.truncated {
        gather.add(
          Truncated.finding(
            at,
            "`\{e.id}` is cut off",
            "let it wrap or grow at large text sizes, or explain why it may stay",
          ),
          id,
        )
      }
      if interactive_role(e.role) &&
        (
          e.width.unwrap_or(1000.0) < target(c.variant.platform) ||
          e.height.unwrap_or(1000.0) < target(c.variant.platform)
        ) {
        gather.add(
          Target.finding(
            at,
            "`\{e.id}` is smaller than \{target(c.variant.platform)} pt on \{c.variant.platform.name()}",
            "enlarge its hit area to the platform's minimum, or explain why it may stay",
          ),
          id,
        )
      }
    }
  }
  // Text that does not scale: the same element, the same variant but the
  // text size, the same points at `large` and an accessibility size.
  for c in captures {
    guard c.variant.text_size == "large" else { continue }
    for d in captures {
      guard d.screen == c.screen &&
        d.state == c.state &&
        d.variant.platform == c.variant.platform &&
        d.variant.size == c.variant.size &&
        d.variant.appearance == c.variant.appearance &&
        d.variant.locale == c.variant.locale &&
        d.variant.text_size.has_prefix("accessibility") else {
        continue
      }
      for e in c.elements {
        guard e.text is Some(_) && !e.hidden && e.points is Some(p) else {
          continue
        }
        for f in d.elements {
          if f.id == e.id && f.points == Some(p) {
            gather.add(
              Scaling.finding(
                c.at(e.id),
                "`\{e.id}` stays \{p} pt at \{d.variant.text_size}",
                "set it in a text style, or a custom font relative to one, so it follows Dynamic Type",
              ),
              d.id(),
            )
          }
        }
      }
    }
  }
  // Coverage: each screen and state in scope, in every required variant.
  let states : Array[(String, String)] = []
  for c in captures {
    if scoped.contains(c.id()) && !states.contains((c.screen, c.state)) {
      states.push((c.screen, c.state))
    }
  }
  for state in states {
    let (screen, name) = state
    let mine = captures.filter(c => c.screen == screen && c.state == name)
    let lacking = []
    for a in system.appearances() {
      if !mine.iter().any(c => c.variant.appearance == a) {
        lacking.push("appearance `\{a}`")
      }
    }
    for l in system.locales() {
      if !mine.iter().any(c => c.variant.locale == l) {
        lacking.push("locale `\{l}`")
      }
    }
    for t in system.text_sizes() {
      if !mine.iter().any(c => c.variant.text_size == t) {
        lacking.push("text size `\{t}`")
      }
    }
    if !lacking.is_empty() {
      gather.add(
        Coverage.finding(
          "\{screen}/\{name}",
          "`\{screen}/\{name}` has no capture in \{lacking.join(", ")}",
          "capture `\{screen}/\{name}` in each, then run the review again",
        ),
        "\{screen}/\{name}",
      )
    }
  }
  gather.found()
}
