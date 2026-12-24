///|
/// Where `evidence` writes a project's evidence, `evidence.json`, and each
/// host's captures under `<host>/`.
pub let evidence_dir : String = ".build/tide/evidence"

///|
/// Where `evidence --platform` writes partial evidence, laid out as
/// `evidence_dir` is: apart, so the last whole evidence stays.
pub let partial_evidence_dir : String = ".build/tide/evidence.partial"

///|
/// Where `evidence --scenario` or `--variant` writes a draft, laid out as
/// `evidence_dir` is: replaced by the next.
pub let draft_evidence_dir : String = ".build/tide/evidence.draft"

///|
/// Where `evidence` keeps the last whole evidence a `review check` passed
/// on, laid out as `evidence_dir` is, when it draws the next: the base
/// `review --base last` reads.
pub let reviewed_evidence_dir : String = ".build/tide/evidence.reviewed"

///|
/// The file `review check` writes beside an `evidence.json` it passed: the
/// mark that keeps that evidence as the last reviewed.
pub let reviewed_mark : String = "reviewed.json"

///|
/// Every variant `m`'s screens are captured in for review, each with the
/// display it is drawn on: each display its platforms require, in each
/// appearance, locale and text size `system` requires, crossed, the text
/// sizes only where text scales (a Mac keeps `large`, as macOS has no
/// Dynamic Type). A device's screen is its display's size; a Mac's window is
/// the size the app opens at, `system`'s `window`. What the review's coverage rule asks of each screen and
/// state, and the scaling rule's pairs. A variant's id is
/// `<display>-<appearance>-<locale>-<text size>`.
pub fn evidence_variants(
  m : Manifest,
  system : @tokens.DesignSystem,
) -> Array[(Display, @hostwire.Variant)] {
  let found = []
  for display in displays(m) {
    let (width, height) = if display.platform == MacOS {
      system.window()
    } else {
      (display.width, display.height)
    }
    let sizes = if display.platform.dynamic_type() {
      system.text_sizes()
    } else {
      ["large"]
    }
    for appearance in system.appearances() {
      for locale in system.locales() {
        for text_size in sizes {
          let v : @hostwire.Variant = {
            id: "\{display.id}-\{appearance}-\{locale}-\{text_size}",
            platform: display.device,
            width: width.to_double(),
            height: height.to_double(),
            dark: appearance == "dark",
            text_size,
            locale,
          }
          found.push((display, v))
        }
      }
    }
  }
  found
}

///|
/// The variant `v`, drawn on `display`, as the evidence names it.
pub fn evidence_variant(
  display : Display,
  v : @hostwire.Variant,
) -> @review.Variant {
  {
    platform: display.platform,
    size: "\{v.width.to_int()}x\{v.height.to_int()}",
    appearance: if v.dark {
      "dark"
    } else {
      "light"
    },
    locale: v.locale,
    text_size: v.text_size,
  }
}

///|
/// The evidence of `revision`, `{"kind": "tide-xcode.evidence", …}` as
/// `review request` reads it, from the manifests the hosts' `captures`
/// wrote in `variants`: each capture's screen, its scenario as the state,
/// its variant's platform, size, appearance, locale and text size, whether
/// the host laid it out right to left, the host that drew it, its image and digest, and each element the host read,
/// its text `localized: false` where `strings` says the variant's locale
/// lacks it, or, the window's or bar's title or an empty field's prompt, has it in other words, or
/// where it holds inside it the source words of a string the locale has in
/// other words, those its `passed_over`, as are the source words of a sample
/// text it draws or, with no text, its label says; and each scenario a host's drawing crashed in, uncovered with
/// the crash; each scenario a host drew `failing`, with the host's reasons;
/// each platform whose host `failed`, drawing none of it; and
/// each the run `left_out`.
/// An image under `under`, the directory the evidence is written into, is
/// named relative to it, so a copy of that directory names its own images.
/// A capture of a variant `variants` does not name, or with no elements, is
/// refused.
pub fn evidence(
  revision : String,
  manifests : Array[@hostwire.CapturesManifest],
  variants : Array[(Display, @hostwire.Variant)],
  strings~ : Strings,
  failed~ : Array[@review.Failed] = [],
  left_out~ : FixedArray[@design.Platform] = [],
  under~ : String = "",
) -> Json raise @input.InputError {
  let drawn : Array[@review.Drawn] = []
  let uncovered : Array[@review.Uncovered] = []
  let failing : Array[@review.Failing] = []
  for manifest in manifests {
    for state, why in manifest.crashed.unwrap_or({}) {
      uncovered.push({ state, host: manifest.host, why, })
    }
    for state, why in manifest.failing {
      failing.push({ state, host: manifest.host, why: why.join("; "), })
    }
    for c in manifest.captures {
      guard variants.iter().find_first(v => v.1.id == c.variant)
        is Some((display, v)) else {
        raise @input.BadInput(
          "the \{manifest.host} host captured `\{c.scenario}` in the variant `\{c.variant}`, none asked for",
        )
      }
      guard c.elements is Some(elements) else {
        raise @input.BadInput(
          "the \{manifest.host} host read no elements of `\{c.scenario}` in `\{c.variant}`: a host older than this tide-xcode drew it",
        )
      }
      drawn.push({
        screen: c.screen,
        state: c.scenario,
        variant: evidence_variant(display, v),
        right_to_left: c.right_to_left.unwrap_or(false),
        host: c.host,
        sha256: c.sha256,
        image: if under != "" && c.path.has_prefix("\{under}/") {
          c.path[under.length() + 1:].to_owned()
        } else {
          c.path
        },
        beyond: c.beyond.map(b => {
          above: b.above.to_double(),
          below: b.below.to_double(),
          left: b.left.unwrap_or(0).to_double(),
          right: b.right.unwrap_or(0).to_double(),
        }),
        mapless: c.mapless.unwrap_or(false),
        sideways: c.sideways.unwrap_or([]),
        scroll: c.presentation.scroll,
        bar_cleared: c.bar_cleared,
        bar_foot: c.bar_foot.map(foot => foot.to_double()),
        elements: elements.map(e => {
          let passed_over = match
            e.text.bind(t => strings.passed_over_within(v.locale, t)) {
            Some(words) => Some(words)
            // A row that is one button has its texts in its label alone.
            None =>
              (if e.text is None { e.label } else { e.text }).bind(t => {
                strings.sample_passed_over(v.locale, t)
              })
          }
          {
            id: e.id,
            role: e.role,
            label: e.label,
            text: e.text,
            prompt: e.prompt,
            value: e.value,
            localized: passed_over is None &&
            !(e.text is Some(t) &&
            (
              strings.lacks(v.locale, t) ||
              // A `ProgressView`'s or `Gauge`'s texts, its message and how far
              // it is, are read joined as one.
              (
                e.role == "progress" &&
                t
                .split(", ")
                .any(part => strings.lacks(v.locale, part.to_owned()))
              ) ||
              // A title alone: in the content the same words may be the
              // user's, and no explanation clears an Error.
              (e.id == "navigation-title" && strings.passes_over(v.locale, t))
            )) &&
            // A prompt is the app's own words, never the user's.
            !(e.prompt is Some(p) &&
            (strings.lacks(v.locale, p) || strings.passes_over(v.locale, p))),
            passed_over,
            frame: e.frame,
            enabled: e.enabled,
            prominent: e.prominent,
            heading: e.heading,
            selected: e.selected,
            part: e.part,
            multiline: e.multiline,
            truncated: e.truncated,
            cut: e.cut,
            broken: e.broken.unwrap_or(false),
            covered: e.covered.unwrap_or(false),
            overlaps: overlaps(e.overlaps),
            under: overlaps(e.under),
            hidden: e.hidden.unwrap_or(false),
            hit: e.hit,
            symbol: e.symbol,
            background: e.background,
            points: e.points,
            largest: e.largest,
            weight: e.weight,
            foreground: e.foreground,
          }
        }),
      })
    }
  }
  @review.drawn(revision, drawn, uncovered~, failing~, failed~, left_out~)
}

///|
/// The seconds of a host's run by what it was doing; they add up to the
/// run's.
#derive(Eq, Debug, ToJson)
pub(all) struct Phases {
  build : Double
  lease : Double
  wait : Double
  draw : Double
}

///|
/// How a run of `seconds` that left `marks` divides: each phase from its
/// mark to the next, what came before the first mark the first's. A run that
/// left none never got past its build. In tenths, as `seconds` is, so no
/// rounding loses any.
pub fn Phases::of(marks : Array[@hostwire.Mark], seconds : Double) -> Phases {
  let tenths = (s : Double) => (s * 10.0).round().to_int()
  let end = tenths(seconds)
  let spent : Map[@hostwire.Phase, Int32] = Map([])
  let mut phase = if marks is [first, ..] {
    first.phase
  } else {
    @hostwire.Build
  }
  let mut since = 0
  let spend = (until : Int32) => {
    let until = until.clamp(min=since, max=end)
    spent[phase] = spent.get_or_default(phase, 0) + until - since
    since = until
  }
  for mark in marks {
    spend(tenths(mark.at))
    phase = mark.phase
  }
  spend(end)
  let seconds = (phase : @hostwire.Phase) => {
    spent.get_or_default(phase, 0).to_double() / 10.0
  }
  {
    build: seconds(Build),
    lease: seconds(Lease),
    wait: seconds(Wait),
    draw: seconds(Draw),
  }
}

///|
/// The texts over texts, or under controls, a host tells, as a review reads
/// them: none where it tells none.
fn overlaps(told : Array[@hostwire.Overlap]?) -> Array[@review.Overlap] {
  told
  .unwrap_or([])
  .map(o => { words: o.words, over: o.over, element: o.element, })
}
