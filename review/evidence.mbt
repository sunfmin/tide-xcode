///|
/// The kind an evidence file names.
pub let evidence_kind : String = "tide-xcode.evidence"

///|
/// The kind a draft's file names, laid out as evidence is: a kind of its
/// own, so nothing that reads evidence takes a draft.
pub let draft_kind : String = "tide-xcode.evidence-draft"

///|
/// The rendering environment of one capture.
#derive(Eq, Debug)
pub(all) struct Variant {
  platform : @design.Platform
  size : String
  appearance : String
  locale : String
  text_size : String
}

///|
/// The variant as its capture's id writes it.
pub fn Variant::label(self : Variant) -> String {
  "\{self.platform.name()},\{self.size},\{self.appearance},\{self.locale},\{self.text_size}"
}

///|
/// One element of a capture, as the host read it from the rendered view and
/// its accessibility tree.
#derive(Eq, Debug)
pub struct Element {
  id : String
  role : String
  text : String?
  label : String?
  /// What an empty field shows in its text's place, as an iOS host reads
  /// it; none in evidence written before its host said so.
  prompt : String?
  /// Its accessibility value, as VoiceOver reads it after the label (a
  /// row's "Done"): its state in words.
  value : String?
  localized : Bool
  /// The source words of a string its locale has in other words, drawn as
  /// they are inside its text (a word looked up as a `String` in a
  /// translated sentence), or of a sample text, in its text or its label;
  /// none in evidence written before.
  passed_over : String?
  verbatim : Bool
  points : Double?
  /// The size of the largest of the texts it sets, where that is more than
  /// its `points`, as of a readout joined with its words for VoiceOver.
  largest : Double?
  weight : String
  foreground : String?
  background : String?
  /// Its `foreground` and `background` are read off the pixels of its text,
  /// smoothed at their edges: near the colors it is drawn in, not exact.
  measured : Bool
  x : Double?
  y : Double?
  width : Double?
  height : Double?
  /// Where a click or touch acts on it, when that is more than its frame:
  /// the row of a Mac's List that a click selects, for the button alone in
  /// it, or what UIKit gives a bar's own button (a plain `+`).
  hit : Box?
  /// Where a Mac's button whose label is one symbol draws it: a height far
  /// past it is its frame's. None for a drawing, an image or words, and in
  /// evidence written before its host said so.
  symbol : Box?
  /// Its words are cut short of the width it is drawn in: with an ellipsis
  /// (a menu `Picker`'s value, a one-line text, a bar's title, an empty
  /// field's prompt), or held to one line (a field of a vertical axis);
  /// `false` where its host does not read it.
  truncated : Bool
  /// The window's edge, `left`, `right`, `top` or `bottom`, past which a
  /// view that clips its words (`.clipped()`, a scroll view) cuts them in a
  /// direction none scrolls them into view; such an element is `truncated`.
  /// None where its host does not read it.
  cut : String?
  /// A text of it broken inside a word ("La/st/do/ne"), a fault of its own
  /// beside a cut (`truncated`); `false` where its host does not read it.
  broken : Bool
  /// More than half of one of its texts is under an opaque drawing of the
  /// app's; `false` where its host does not read it.
  covered : Bool
  /// Each of its texts drawn over another text, its own or another
  /// element's; none where its host does not read it.
  overlaps : Array[Overlap]
  /// Each of its texts a control hides part of, half or less, by the
  /// control's label and id; where the text is no element's, the control's
  /// own, naming no element. None where its host does not read it.
  under : Array[Overlap]
  hidden : Bool
  enabled : Bool
  /// Drawn as the screen's prominent action (`.borderedProminent`, the
  /// default action, on iOS and iPadOS the bar's confirmation placement).
  prominent : Bool
  /// Read as a heading (the accessibility header trait), as text or, on iOS,
  /// as the `container` of a List's or Form's section header.
  heading : Bool
  /// A choice drawn as chosen (the accessibility selected trait): a
  /// picker's chip, a segment; its state, not an action.
  selected : Bool
  /// A part the system draws of a stock control (a stepper's arrow, a
  /// scroller's, the switch of an iOS `Toggle`), named as its control is: sized by the system, never by
  /// the app. Of a `container`, what a Mac's `Table` lays out (`table_part`).
  part : Bool
  /// A Mac's field that holds several lines (a `TextField` of a vertical
  /// axis, a `TextEditor`): as tall as its lines, not as its control;
  /// `false` in evidence written before its host said so.
  multiline : Bool
  /// A `chart` whose plot draws nothing but its axes, grid and text: no
  /// mark of its data, read off its capture's picture by `review`
  /// (`Evidence::read_off`), never by its host; `false` until read.
  blank : Bool
  /// What it draws, read off its capture's picture by `review`
  /// (`Evidence::read_off`) for a row or a text of the first screen the
  /// plan's Reference is measured on; none until read.
  ink : Ink?
  /// The color an `image` leading a row is drawn in, its pixel furthest
  /// from the ground of its frame, read off its capture's picture by
  /// `review` (`Evidence::read_off`) where it is one of the marks
  /// `leading_marks` weighs; none until read.
  fill : (Int32, Int32, Int32)?
}

///|
/// The words it shows: its text, or a button's label where its words are
/// drawn, their color read off the capture. A label no pixel shows (a
/// drawing's for VoiceOver, "Cell 1") is none.
fn Element::words(self : Element) -> String? {
  match self.text {
    Some(_) => self.text
    None =>
      if self.role == "button" && self.foreground is Some(_) {
        self.label
      } else {
        None
      }
  }
}

///|
/// The size of its largest text, which a hierarchy of sizes is read by;
/// its `points`, the smallest's, are what contrast is asked by.
fn Element::largest_points(self : Element) -> Double? {
  match self.largest {
    Some(_) => self.largest
    None => self.points
  }
}

///|
/// Two texts drawn over each other, as their host read them: the words of
/// an element's own, of the other, and the element the other is of (the
/// same element's id where it is its own), none where it is no element's.
#derive(Eq, Debug)
pub(all) struct Overlap {
  words : String
  over : String
  element : String?
}

///|
pub impl ToJson for Overlap with fn to_json(self) {
  let o : Map[String, Json] = {
    "words": Json::string(self.words),
    "over": Json::string(self.over),
  }
  if self.element is Some(e) {
    o["element"] = Json::string(e)
  }
  Json::object(o)
}

///|
/// The overlap `json` holds, which `path` names.
fn overlap_of(json : Json, path : String) -> Overlap raise @input.InputError {
  let o = @input.Obj::new(json, path, ["words", "over", "element"])
  {
    words: o.string("words"),
    over: o.string("over"),
    element: o.string_or_none("element"),
  }
}

///|
/// Whether `self` has no semantic id, only the one its host gives it: its
/// role, numbered from the second on (`text`, `text-5`).
fn Element::anonymous(self : Element) -> Bool {
  match self.id.strip_prefix(self.role) {
    Some("") => true
    Some(n) =>
      n.strip_prefix("-") is Some(n) &&
      n != "" &&
      n.iter().all(c => c >= '0' && c <= '9')
    None => false
  }
}

///|
/// How a finding names `self`: its id, quoted, and with no semantic one its
/// words too, as that id stands for other elements in other captures.
fn Element::called(self : Element) -> String {
  match (self.text, self.label) {
    (Some(t), _) | (None, Some(t)) if self.anonymous() && t.trim() != "" =>
      "`\{self.id}` \"\{t.trim()}\""
    _ => "`\{self.id}`"
  }
}

///|
/// Whether `self` is a cell or the header of a Mac's `Table`: the system
/// places and fills it, and what it holds is the app's.
fn Element::table_part(self : Element) -> Bool {
  self.part && self.role == "container"
}

///|
/// How much of a screen's content its capture does not show, in points:
/// the height above what it shows and below, and the width a sideways
/// scroll leaves left of it and right (a row of pages past the edge).
#derive(Eq, Debug)
pub(all) struct Beyond {
  above : Double
  below : Double
  left : Double
  right : Double
}

///|
/// Its height always, its width only where a sideways scroll leaves some,
/// as the host writes it.
pub impl ToJson for Beyond with fn to_json(self) {
  let beyond : Map[String, Json] = {
    "above": Json::number(self.above),
    "below": Json::number(self.below),
  }
  if self.left > 0.0 || self.right > 0.0 {
    beyond["left"] = Json::number(self.left)
    beyond["right"] = Json::number(self.right)
  }
  Json::object(beyond)
}

///|
/// A state whose screen holds more than its capture shows, and the variants
/// it does in, each as its capture's id writes it.
#derive(Eq, Debug, ToJson)
pub(all) struct StateVariants {
  state : String
  variants : FixedArray[String]
}

///|
/// One capture: a screen in a state, rendered in a variant, its image's
/// digest and the elements read from it.
#derive(Eq, Debug)
pub struct Capture {
  screen : String
  state : String
  variant : Variant
  /// Laid out right to left, as its host says; `false` in evidence written
  /// before it said so.
  right_to_left : Bool
  /// The host that drew it, as the capture names it: its provenance.
  host : String?
  digest : String
  image : String?
  /// What its screen holds out of the capture, scrolled away: in neither
  /// its image nor its elements. None when it shows all, and in evidence
  /// written before its host said so.
  beyond : Beyond?
  /// A map its screen draws live got no tiles: a blank or a bare grid
  /// stands in its place, which is the capture's lack and not the app's.
  mapless : Bool
  /// Where each scroll view that scrolls sideways stands in the window: what
  /// it holds runs past the window's edge at rest and scrolls into view.
  /// None where no view does, and in evidence written before its host said
  /// where, whose `beyond` may still name the width one leaves out.
  sideways : Array[Box]
  /// The item its scenario scrolls it to, by semantic ID: where it rests is
  /// asked for. None where the scenario scrolls nothing, and in evidence
  /// written before it said so.
  scroll : String?
  /// Whether the content cleared its Mac window's title bar or gave it a color
  /// of its own; `false`, the bar is the system's. None where its host cannot
  /// tell, and in evidence written before it said so.
  bar_cleared : Bool?
  /// Where its Mac window's title bar ends, in points from the window's top.
  /// None on iOS, and in evidence written before its host said so.
  bar_foot : Double?
  /// Whether the system's title bar lies as a band over the app's own ground,
  /// read off its picture by `review` (`Evidence::read_off`); `false` until
  /// read.
  banded : Bool
  /// The ground each line of its picture shows, read off it by `review`
  /// (`Evidence::read_off`) where the plan's Reference is measured on a wide
  /// window; none until read.
  grounds : Grounds?
  elements : FixedArray[Element]
}

///|
/// The capture's id: `<screen>/<state>@<platform>,<size>,<appearance>,<locale>,<text size>`.
pub fn Capture::id(self : Capture) -> String {
  "\{self.screen}/\{self.state}@\{self.variant.label()}"
}

///|
/// Where a finding about `element` of this capture's screen and state is:
/// `<screen>/<state>#<element>`, the same in every variant.
fn Capture::at(self : Capture, element : String) -> String {
  "\{self.screen}/\{self.state}#\{element}"
}

///|
/// A scenario its host did not draw, as its drawing ended the host's app:
/// its state, the host, and the crash that ended it (ADR 0021).
#derive(Eq, Debug, ToJson)
pub(all) struct Uncovered {
  state : String
  host : String
  why : String
}

///|
/// A scenario its host drew whose capture does not show what the scenario
/// expects (a control it scrolls to, an alert it presents, an item it expects shown): the state, the
/// host, and the host's reasons. Its capture is no evidence of the screen
/// the scenario names, so no review passes with it.
#derive(Eq, Debug, ToJson)
pub(all) struct Failing {
  state : String
  host : String
  why : String
}

///|
/// A platform its host drew nothing of at this revision, as the host failed
/// before it captured: the platform, the host, and the failure naming its
/// log. Each other platform's captures are evidence as ever.
#derive(Eq, Debug)
pub(all) struct Failed {
  platform : @design.Platform
  host : String
  why : String
}

///|
pub impl ToJson for Failed with fn to_json(self) {
  {
    "platform": Json::string(self.platform.name()),
    "host": Json::string(self.host),
    "why": Json::string(self.why),
  }
}

///|
/// The evidence of one source revision: every capture its platform's own
/// host made of it. A capture another host drew, or naming none, is kept
/// apart as historical (ADR 0002): no rule, scope or review reads it.
#derive(Eq, Debug)
pub struct Evidence {
  revision : String
  captures : FixedArray[Capture]
  /// Each historical capture's id, and why it is no evidence.
  historical : FixedArray[(String, String)]
  /// Each scenario a host did not draw, and why.
  uncovered : FixedArray[Uncovered]
  /// Each scenario whose capture does not show what it expects, and why.
  failing : FixedArray[Failing]
  /// Each platform whose host failed, drawing none of it.
  failed : FixedArray[Failed]
  /// Each platform of the project the run was not asked to draw: with any,
  /// the evidence is partial, and passes no review.
  left_out : FixedArray[@design.Platform]
}

///|
/// The evidence without its captures of `platforms`: what partial evidence
/// that left them out is compared with, as it says nothing of them.
pub fn Evidence::without(
  self : Evidence,
  platforms : FixedArray[@design.Platform],
) -> Evidence {
  let kept = self.captures
    .iter()
    .filter(c => !platforms.contains(c.variant.platform))
  { ..self, captures: FixedArray::from_iter(kept), }
}

///|
/// `platforms` as JSON, each by its name.
pub fn platform_names(platforms : FixedArray[@design.Platform]) -> Json {
  ToJson::to_json(platforms.map(p => p.name()))
}

///|
/// The scenarios a host did not draw, and why.
pub fn Evidence::uncovered(self : Evidence) -> Array[Uncovered] {
  Array::from_fixed_array(self.uncovered)
}

///|
/// The scenarios whose captures do not show what they expect, and why.
pub fn Evidence::failing(self : Evidence) -> Array[Failing] {
  Array::from_fixed_array(self.failing)
}

///|
/// The evidence's historical captures: each id, and why it is no evidence.
pub fn Evidence::historical(self : Evidence) -> Array[(String, String)] {
  Array::from_fixed_array(self.historical)
}

///|
/// Each state whose screen runs past its capture, with the variants it does
/// in, in the captures' order.
pub fn Evidence::beyond(self : Evidence) -> Array[StateVariants] {
  self.states_where(c => c.beyond is Some(_))
}

///|
/// Each state a capture of which shows no tiles of its live map, with the
/// variants it does not in, in the captures' order.
pub fn Evidence::mapless(self : Evidence) -> Array[StateVariants] {
  self.states_where(c => c.mapless)
}

///|
/// An ID several elements of one capture carry, in a state: the ID, the
/// most elements of one capture that carry it, and the variants it is
/// shared in. SwiftUI gives a container's identifier to each element inside
/// it, over their own, so a finding about one of them names it no better
/// than the rest.
#derive(Eq, Debug, ToJson)
pub(all) struct Shared {
  state : String
  id : String
  elements : Int32
  variants : FixedArray[String]
}

///|
/// Each ID several elements of one capture share, by state, in the
/// captures' order. A stock control's parts are named as their control,
/// an image by the symbol it draws, and each column's navigation bar and
/// its title by the system: those are not counted.
pub fn Evidence::shared(self : Evidence) -> Array[Shared] {
  let found : Map[(String, String), (Int32, Array[String])] = Map([])
  for c in self.captures {
    let counts : Map[String, Int32] = Map([])
    for e in c.elements {
      if !e.part &&
        e.role != "image" &&
        !(e.id is ("navigation-title" | "navigation-bar")) {
        counts[e.id] = counts.get(e.id).unwrap_or(0) + 1
      }
    }
    for id, n in counts {
      if n > 1 {
        let (most, variants) = found.get_or_init((c.state, id), () => (0, []))
        variants.push(c.variant.label())
        found[(c.state, id)] = (if n > most { n } else { most }, variants)
      }
    }
  }
  found
  .iter()
  .map(f => {
    state: f.0.0,
    id: f.0.1,
    elements: f.1.0,
    variants: FixedArray::from_array(f.1.1),
  })
  .collect()
}

///|
fn Evidence::states_where(
  self : Evidence,
  holds : (Capture) -> Bool,
) -> Array[StateVariants] {
  let found : Map[String, Array[String]] = Map([])
  for c in self.captures {
    if holds(c) {
      found.get_or_init(c.state, () => []).push(c.variant.label())
    }
  }
  found
  .iter()
  .map(f => { state: f.0, variants: FixedArray::from_array(f.1), })
  .collect()
}

///|
/// The revision the evidence was captured at.
pub fn Evidence::revision(self : Evidence) -> String {
  self.revision
}

///|
/// The evidence's captures.
pub fn Evidence::captures(self : Evidence) -> Array[Capture] {
  Array::from_fixed_array(self.captures)
}

///|
/// The evidence with each capture whose id `digests` names holding that
/// digest, its version's, in place of its own.
pub fn Evidence::keeping(
  self : Evidence,
  digests : Map[String, String],
) -> Evidence {
  {
    ..self,
    captures: self.captures.map(c => {
      ..c,
      digest: digests.get(c.id()).unwrap_or(c.digest),
    }),
  }
}

///|
/// The roles a person acts on, each needing a name VoiceOver reads.
let interactive : FixedArray[String] = [
  "button", "link", "toggle", "text_field", "slider", "radio", "tab", "menu", "picker",
  "back",
]

///|
/// Whether `role` is acted on.
fn interactive_role(role : String) -> Bool {
  interactive.iter().any(r => r == role)
}

///|
/// The roles an element takes.
let roles : Array[String] = [
  "text",
  "image",
  "container",
  "toolbar",
  "sidebar",
  "progress",
  "chart",
  ..Array::from_fixed_array(interactive),
]

///|
/// The box `o` gives under `key` as `[x, y, width, height]`, if it does.
fn box_or_none(o : @input.Obj, key : String) -> Box? raise @input.InputError {
  match o.items(key) {
    [] => None
    items => Some(box_of(Json::array(items), o.at(key)))
  }
}

///|
/// The box `json`, `[x, y, width, height]`, gives, which `path` names.
fn box_of(json : Json, path : String) -> Box raise @input.InputError {
  guard json is [Number(x, ..), Number(y, ..), Number(w, ..), Number(h, ..)] else {
    raise @input.BadInput("\{path} is not `[x, y, width, height]`")
  }
  { x, y, w, h, }
}

///|
fn element(json : Json, path : String) -> Element raise @input.InputError {
  let o = @input.Obj::new(json, path, [
    "id", "role", "text", "label", "prompt", "value", "localized", "passed_over",
    "verbatim", "points", "largest", "weight", "foreground", "background", "frame",
    "truncated", "cut", "broken", "covered", "overlaps", "under", "hidden", "enabled",
    "prominent", "heading", "selected", "part", "multiline", "hit", "symbol", "measured",
  ])
  let role = o.string("role")
  guard roles.iter().any(r => r == role) else {
    raise @input.BadInput(
      "\{o.at("role")} `\{role}` is none of \{roles.iter().collect().join(", ")}",
    )
  }
  let frame = box_or_none(o, "frame")
  fn overlaps(name : String) -> Array[Overlap] raise @input.InputError {
    o.items(name).mapi((i, j) => overlap_of(j, "\{o.at(name)}[\{i}]"))
  }

  {
    id: o.string("id"),
    role,
    text: o.string_or_none("text"),
    label: o.string_or_none("label"),
    prompt: o.string_or_none("prompt"),
    value: o.string_or_none("value"),
    localized: o.flag("localized", true),
    passed_over: o.string_or_none("passed_over"),
    verbatim: o.flag("verbatim", false),
    points: o.number_or_none("points"),
    largest: o.number_or_none("largest"),
    weight: o.string_or_none("weight").unwrap_or("regular"),
    foreground: o.string_or_none("foreground"),
    background: o.string_or_none("background"),
    measured: o.flag("measured", false),
    x: frame.map(b => b.x),
    y: frame.map(b => b.y),
    width: frame.map(b => b.w),
    height: frame.map(b => b.h),
    hit: box_or_none(o, "hit"),
    symbol: box_or_none(o, "symbol"),
    truncated: o.flag("truncated", false),
    cut: o.string_or_none("cut"),
    broken: o.flag("broken", false),
    covered: o.flag("covered", false),
    overlaps: overlaps("overlaps"),
    under: overlaps("under"),
    hidden: o.flag("hidden", false),
    enabled: o.flag("enabled", true),
    prominent: o.flag("prominent", false),
    heading: o.flag("heading", false),
    selected: o.flag("selected", false),
    part: o.flag("part", false),
    multiline: o.flag("multiline", false),
    blank: false,
    ink: None,
    fill: None,
  }
}

///|
/// The platform named `name`, which `at` holds.
fn platform(
  name : String,
  at : String,
) -> @design.Platform raise @input.InputError {
  guard @design.Platform::parse(name) is Some(platform) else {
    raise @input.BadInput("\{at} `\{name}` is none of iOS, iPadOS, macOS")
  }
  platform
}

///|
fn capture(json : Json, path : String) -> Capture raise @input.InputError {
  let o = @input.Obj::new(json, path, [
    "screen", "state", "variant", "host", "digest", "image", "elements", "right_to_left",
    "beyond", "mapless", "sideways", "scroll", "bar_cleared", "bar_foot",
  ])
  let v = match o.get("variant") {
    Some(v) =>
      @input.Obj::new(v, o.at("variant"), [
        "platform", "size", "appearance", "locale", "text_size",
      ])
    None => raise @input.BadInput("\{path} lacks `variant`")
  }
  let platform = platform(v.string("platform"), v.at("platform"))
  {
    screen: o.string("screen"),
    state: o.string("state"),
    variant: {
      platform,
      size: v.string("size"),
      appearance: v.string("appearance"),
      locale: v.string("locale"),
      text_size: v.string("text_size"),
    },
    right_to_left: o.flag("right_to_left", false),
    host: o.string_or_none("host"),
    digest: o.string("digest"),
    image: o.string_or_none("image"),
    beyond: match o.get("beyond") {
      Some(b) => {
        let b = @input.Obj::new(b, o.at("beyond"), [
          "above", "below", "left", "right",
        ])
        Some({
          above: b.number_or_none("above").unwrap_or(0),
          below: b.number_or_none("below").unwrap_or(0),
          left: b.number_or_none("left").unwrap_or(0),
          right: b.number_or_none("right").unwrap_or(0),
        })
      }
      None => None
    },
    mapless: o.flag("mapless", false),
    sideways: o
    .items("sideways")
    .mapi((i, b) => box_of(b, "\{o.at("sideways")}[\{i}]")),
    scroll: o.string_or_none("scroll"),
    bar_cleared: o.get("bar_cleared").map(_ => o.flag("bar_cleared", false)),
    bar_foot: o.number_or_none("bar_foot"),
    banded: false,
    grounds: None,
    elements: FixedArray::from_array(
      o
      .items("elements")
      .mapi((i, e) => element(e, "\{o.at("elements")}[\{i}]")),
    ),
  }
}

///|
/// An evidence file's JSON read; `what` names it in a refusal. A relative
/// image is read against `at`, the directory of the file, as `evidence`
/// writes each image relative to it. Two captures of one id are refused: a
/// variant is captured once per revision.
pub fn Evidence::read(
  json : Json,
  what : String,
  at~ : String = "",
) -> Evidence raise @input.InputError {
  let o = @input.Obj::stamped(json, what, evidence_kind, 1, [
    "revision", "captures", "uncovered", "failing", "failed", "left_out",
  ])
  let captures = o
    .items("captures")
    .mapi((i, c) => {
      let c = capture(c, "\{what}'s captures[\{i}]")
      match c.image {
        Some(image) if at != "" && !image.has_prefix("/") =>
          { ..c, image: Some("\{at}/\{image}"), }
        _ => c
      }
    })
  let seen = []
  let trusted = []
  let historical = []
  for c in captures {
    if seen.contains(c.id()) {
      raise @input.BadInput("\{what} captures `\{c.id()}` twice")
    }
    seen.push(c.id())
    match c.variant.platform.provenance(c.host) {
      "" => trusted.push(c)
      why => historical.push((c.id(), why))
    }
  }
  let uncovered : Array[Uncovered] = o
    .items("uncovered")
    .mapi((i, u) => {
      let u = @input.Obj::new(u, "\{o.at("uncovered")}[\{i}]", [
        "state", "host", "why",
      ])
      {
        state: u.string("state"),
        host: u.string("host"),
        why: u.string("why"),
      }
    })
  let failing : Array[Failing] = o
    .items("failing")
    .mapi((i, f) => {
      let f = @input.Obj::new(f, "\{o.at("failing")}[\{i}]", [
        "state", "host", "why",
      ])
      {
        state: f.string("state"),
        host: f.string("host"),
        why: f.string("why"),
      }
    })
  let failed = o
    .items("failed")
    .mapi((i, f) => {
      let f = @input.Obj::new(f, "\{o.at("failed")}[\{i}]", [
        "platform", "host", "why",
      ])
      {
        platform: platform(f.string("platform"), f.at("platform")),
        host: f.string("host"),
        why: f.string("why"),
      }
    })
  let left_out = o
    .strings("left_out")
    .map(name => platform(name, o.at("left_out")))
  {
    revision: o.string("revision"),
    captures: FixedArray::from_array(trusted),
    historical: FixedArray::from_array(historical),
    uncovered: FixedArray::from_array(uncovered),
    failing: FixedArray::from_array(failing),
    failed: FixedArray::from_array(failed),
    left_out: FixedArray::from_array(left_out),
  }
}

///|
pub impl ToJson for Element with fn to_json(self) {
  let opt = (v : String?) => {
    match v {
      Some(s) => Json::string(s)
      None => Json::null()
    }
  }
  let num = (v : Double?) => {
    match v {
      Some(n) => Json::number(n)
      None => Json::null()
    }
  }
  let o : Map[String, Json] = {
    "id": Json::string(self.id),
    "role": Json::string(self.role),
    "text": opt(self.text),
    "label": opt(self.label),
    "prompt": opt(self.prompt),
    "value": opt(self.value),
    "localized": Json::boolean(self.localized),
    "passed_over": opt(self.passed_over),
    "verbatim": Json::boolean(self.verbatim),
    "points": num(self.points),
    "weight": Json::string(self.weight),
    "foreground": opt(self.foreground),
    "background": opt(self.background),
    "measured": Json::boolean(self.measured),
    "x": num(self.x),
    "y": num(self.y),
    "width": num(self.width),
    "height": num(self.height),
    "hit": match self.hit {
      Some(b) => Json::array([b.x, b.y, b.w, b.h].map(n => Json::number(n)))
      None => Json::null()
    },
    "truncated": Json::boolean(self.truncated),
    "cut": opt(self.cut),
    "broken": Json::boolean(self.broken),
    "covered": Json::boolean(self.covered),
    "overlaps": ToJson::to_json(self.overlaps),
    "hidden": Json::boolean(self.hidden),
    "enabled": Json::boolean(self.enabled),
    "prominent": Json::boolean(self.prominent),
    "heading": Json::boolean(self.heading),
    "selected": Json::boolean(self.selected),
    "part": Json::boolean(self.part),
    "multiline": Json::boolean(self.multiline),
  }
  // Written only when so, as evidence of an older host has none: its review
  // request stays the one its record answers (ADR 0123).
  if self.largest is Some(largest) {
    o["largest"] = Json::number(largest)
  }
  if !self.under.is_empty() {
    o["under"] = ToJson::to_json(self.under)
  }
  if self.symbol is Some(b) {
    o["symbol"] = Json::array([b.x, b.y, b.w, b.h].map(n => Json::number(n)))
  }
  Json::object(o)
}

///|
/// The field of a capture's JSON that holds its elements, as the host
/// writes it and `to_json` spells it: what else reads a capture's JSON
/// names it by this.
let elements_field : String = "elements"

///|
/// Writes into a capture's JSON what its host says of its layout only when
/// it holds: right to left, what the screen holds beyond it, and a live map
/// without its tiles.
fn write_layout(
  capture : Map[String, Json],
  right_to_left : Bool,
  beyond : Beyond?,
  mapless : Bool,
) -> Unit {
  if right_to_left {
    capture["right_to_left"] = Json::boolean(true)
  }
  if beyond is Some(beyond) {
    capture["beyond"] = ToJson::to_json(beyond)
  }
  if mapless {
    capture["mapless"] = Json::boolean(true)
  }
}

///|
pub impl ToJson for Capture with fn to_json(self) {
  let capture : Map[String, Json] = {
    "capture": Json::string(self.id()),
    "screen": Json::string(self.screen),
    "state": Json::string(self.state),
    "variant": ToJson::to_json(self.variant),
    "host": match self.host {
      Some(h) => Json::string(h)
      None => Json::null()
    },
    "digest": Json::string(self.digest),
    "image": match self.image {
      Some(i) => Json::string(i)
      None => Json::null()
    },
    "elements": ToJson::to_json(self.elements),
  }
  write_layout(capture, self.right_to_left, self.beyond, self.mapless)
  Json::object(capture)
}

///|
/// One element as a host read it, for `drawn`: `Element`'s fields the host
/// fills, its frame `[x, y, width, height]` in the window's points, and
/// whether its text is in the capture's locale, as the project's strings
/// tell.
#derive(Eq, Debug)
pub(all) struct DrawnElement {
  id : String
  role : String
  label : String?
  text : String?
  /// An empty field's, as `Element.prompt`.
  prompt : String?
  /// Its accessibility value, as `Element.value`.
  value : String?
  localized : Bool
  /// The source words drawn inside its text, as `Element.passed_over`.
  passed_over : String?
  frame : Array[Double]
  enabled : Bool
  prominent : Bool
  heading : Bool
  /// Drawn as chosen, as `Element.selected`.
  selected : Bool
  /// A stock control's part, as `Element.part`.
  part : Bool
  /// A field of several lines, as `Element.multiline`.
  multiline : Bool
  /// Cut short of its width, as `Element.truncated`.
  truncated : Bool
  /// The edge a view that clips it cuts it at, as `Element.cut`.
  cut : String?
  /// Broken inside a word, as `Element.broken`.
  broken : Bool
  /// Its words drawn over, as `Element.covered`.
  covered : Bool
  /// Its texts drawn over each other's, as `Element.overlaps`.
  overlaps : Array[Overlap]
  /// Its texts partly under a control, as `Element.under`.
  under : Array[Overlap]
  /// Drawn over by a Mac sheet, as `Element.hidden`.
  hidden : Bool
  /// Where a click acts on it, as `Element.hit`, framed as `frame` is.
  hit : Array[Double]?
  /// Where it draws its one symbol, as `Element.symbol`.
  symbol : Array[Double]?
  background : String?
  /// The size of its text, in points, and its weight, as its view says.
  points : Double?
  /// The size of its largest text, as `Element.largest`.
  largest : Double?
  weight : String?
  /// The color of its faintest text, read off the frame's pixels, its
  /// `background` then what that text is drawn on.
  foreground : String?
}

///|
/// The element as the evidence writes it; what the host left out is left
/// out, `localized` but when it is `false`, and `selected`, `part`,
/// `multiline`, `truncated`, `broken`, `covered` and `hidden` but when they
/// are `true`.
fn DrawnElement::to_json(self : DrawnElement) -> Json {
  let o : Map[String, Json] = {
    "id": Json::string(self.id),
    "role": Json::string(self.role),
    "frame": Json::array(self.frame.map(n => Json::number(n))),
    "enabled": Json::boolean(self.enabled),
    "prominent": Json::boolean(self.prominent),
    "heading": Json::boolean(self.heading),
  }
  let optional : Array[(String, String?)] = [
    ("label", self.label),
    ("text", self.text),
    ("prompt", self.prompt),
    ("value", self.value),
    ("passed_over", self.passed_over),
    ("background", self.background),
    ("weight", self.weight),
    ("foreground", self.foreground),
    ("cut", self.cut),
  ]
  for pair in optional {
    if pair.1 is Some(v) {
      o[pair.0] = Json::string(v)
    }
  }
  if !self.localized {
    o["localized"] = Json::boolean(false)
  }
  if self.selected {
    o["selected"] = Json::boolean(true)
  }
  if self.part {
    o["part"] = Json::boolean(true)
  }
  if self.multiline {
    o["multiline"] = Json::boolean(true)
  }
  if self.truncated {
    o["truncated"] = Json::boolean(true)
  }
  if self.broken {
    o["broken"] = Json::boolean(true)
  }
  if self.covered {
    o["covered"] = Json::boolean(true)
  }
  if !self.overlaps.is_empty() {
    o["overlaps"] = ToJson::to_json(self.overlaps)
  }
  if !self.under.is_empty() {
    o["under"] = ToJson::to_json(self.under)
  }
  if self.hidden {
    o["hidden"] = Json::boolean(true)
  }
  if self.points is Some(points) {
    o["points"] = Json::number(points)
  }
  if self.largest is Some(largest) {
    o["largest"] = Json::number(largest)
  }
  if self.foreground is Some(_) {
    o["measured"] = Json::boolean(true)
  }
  if self.hit is Some(hit) {
    o["hit"] = Json::array(hit.map(n => Json::number(n)))
  }
  if self.symbol is Some(symbol) {
    o["symbol"] = Json::array(symbol.map(n => Json::number(n)))
  }
  Json::object(o)
}

///|
/// One capture as a host drew it, for `drawn`: its screen and state, its
/// variant, whether it is laid out right to left, the host that drew it, its
/// image and that image's SHA-256, what its screen holds beyond it, whether a
/// live map lacks its tiles, where its sideways scroll views stand, each
/// framed as an element is, the item its scenario scrolls to, whether its Mac
/// title bar is cleared, and each element the host read.
#derive(Eq, Debug)
pub(all) struct Drawn {
  screen : String
  state : String
  variant : Variant
  right_to_left : Bool
  host : String
  sha256 : String
  image : String
  beyond : Beyond?
  mapless : Bool
  sideways : Array[Array[Double]]
  scroll : String?
  bar_cleared : Bool?
  bar_foot : Double?
  elements : Array[DrawnElement]
}

///|
/// The evidence file of `revision` holding `captures`, the scenarios left
/// `uncovered` when any is, those `failing` when any is, the platforms whose
/// host `failed` when any did,
/// and those `left_out` when the run was asked for others alone, as
/// `Evidence::read` reads it. What a host does not read, it leaves out.
pub fn drawn(
  revision : String,
  captures : Array[Drawn],
  uncovered~ : Array[Uncovered] = [],
  failing~ : Array[Failing] = [],
  failed~ : Array[Failed] = [],
  left_out~ : FixedArray[@design.Platform] = [],
) -> Json {
  let file = captures.map(c => {
    let capture : Map[String, Json] = {
      "screen": Json::string(c.screen),
      "state": Json::string(c.state),
      "variant": ToJson::to_json(c.variant),
      "host": Json::string(c.host),
      "digest": Json::string("sha256:\{c.sha256}"),
      "image": Json::string(c.image),
      "elements": Json::array(c.elements.map(e => e.to_json())),
    }
    write_layout(capture, c.right_to_left, c.beyond, c.mapless)
    if !c.sideways.is_empty() {
      capture["sideways"] = ToJson::to_json(c.sideways)
    }
    if c.scroll is Some(item) {
      capture["scroll"] = Json::string(item)
    }
    if c.bar_cleared is Some(cleared) {
      capture["bar_cleared"] = Json::boolean(cleared)
    }
    if c.bar_foot is Some(foot) {
      capture["bar_foot"] = Json::number(foot)
    }
    Json::object(capture)
  })
  let json : Map[String, Json] = {
    "kind": Json::string(evidence_kind),
    "version": 1,
    "revision": Json::string(revision),
    "captures": Json::array(file),
  }
  if !uncovered.is_empty() {
    json["uncovered"] = ToJson::to_json(uncovered)
  }
  if !failing.is_empty() {
    json["failing"] = ToJson::to_json(failing)
  }
  if !failed.is_empty() {
    json["failed"] = ToJson::to_json(failed)
  }
  if left_out.length() > 0 {
    json["left_out"] = platform_names(left_out)
  }
  Json::object(json)
}

///|
/// The variant as the evidence and the review request write it.
pub impl ToJson for Variant with fn to_json(self) {
  {
    "platform": Json::string(self.platform.name()),
    "size": Json::string(self.size),
    "appearance": Json::string(self.appearance),
    "locale": Json::string(self.locale),
    "text_size": Json::string(self.text_size),
  }
}
