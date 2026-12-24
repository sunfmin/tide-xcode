// What the host answers and writes, each type named and shaped as
// runtime/Sources/TideHost and TideScene declare it. A field is read under
// the host's name for it; an optional field the host leaves out is `None`,
// and is left out again when written.

///|
/// A rendering environment, as the host's catalog declares it (`Variant`):
/// its device (`iPhone`, `iPad`, `Mac`) picks the host that renders it.
#derive(Eq, Debug, ToJson(fields(text_size(rename="textSize"))), FromJson(fields(text_size(rename="textSize"))))
pub(all) struct Variant {
  id : String
  platform : String
  width : Double
  height : Double
  dark : Bool
  text_size : String
  locale : String
}

///|
/// One item a screen shows, as a scenario's model names it
/// (`SemanticItem`).
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct SemanticItem {
  id : String
  role : String
  label : String
}

///|
/// One element of a frame, as the evidence reads it (`Element`): its
/// identifier or role, its frame `[x, y, width, height]` in the window's
/// points, and what `tide-xcode help design` says of each other field.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Element {
  id : String
  role : String
  label : String?
  text : String?
  prompt : String?
  value : String?
  frame : Array[Double]
  enabled : Bool
  prominent : Bool
  heading : Bool
  selected : Bool
  part : Bool
  multiline : Bool
  truncated : Bool
  /// The window's edge (`left`, `right`, `top`, `bottom`) past which a view
  /// that clips its words cuts them, none scrolling them into view; written
  /// only when so.
  cut : String?
  /// Broken inside a word, apart from a cut; written only when so.
  broken : Bool?
  /// More than half of one of its texts under an opaque drawing; written
  /// only when so.
  covered : Bool?
  /// Each of its texts drawn over another text; written only when there is
  /// one.
  overlaps : Array[Overlap]?
  /// Each of its texts a control hides part of, half or less: the control's
  /// label and id; written only when there is one.
  under : Array[Overlap]?
  /// Drawn over by a Mac sheet, half of it or more; written only when so.
  hidden : Bool?
  hit : Array[Double]?
  /// Where a Mac's button that draws one symbol and nothing else but its
  /// ground draws it; written only when so.
  symbol : Array[Double]?
  background : String?
  points : Double?
  /// The size of its largest text, where that is more than `points`;
  /// written only when so.
  largest : Double?
  weight : String?
  foreground : String?
}

///|
/// Two texts drawn over each other (`Overlap`): the words of an element's
/// own, of the other, and the element the other is of, none where it is no
/// element's.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Overlap {
  words : String
  over : String
  element : String?
}

///|
/// The focused field and the item scrolled to of a session
/// (`Presentation`).
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Presentation {
  focus : String?
  scroll : String?
}

///|
/// What must be observable after a scenario's steps (`Expectation`).
#derive(Eq, Debug)
pub(all) enum Expectation {
  /// The screen shown.
  Screen(String)
  /// The IDs of the items of `role`, in the order shown.
  Items(role~ : String, ids~ : Array[String])
  /// An item with this ID is shown.
  Shows(String)
  /// No item with this ID is shown.
  Hides(String)
}

///|
/// As Swift encodes an enum's case: `{"screen": "list"}`,
/// `{"items": {"role": "row", "ids": […]}}`.
pub impl ToJson for Expectation with fn to_json(self) {
  let one = (name : String, value : String) => {
    Json::object(Map::from_array([(name, Json::string(value))]))
  }
  match self {
    Screen(s) => one("screen", s)
    Items(role~, ids~) =>
      { "items": { "role": Json::string(role), "ids": ToJson::to_json(ids) } }
    Shows(id) => one("shows", id)
    Hides(id) => one("hides", id)
  }
}

///|
pub impl @json.FromJson for Expectation with fn from_json(json, path) {
  guard json is Object(o) && o.length() == 1 else {
    raise path.error("an expectation is one of screen, items, shows, hides")
  }
  let (case, value) = o.iter().collect()[0]
  let only = () => {
    guard value is String(s) else {
      raise path.error("`\{case}` takes a string")
    }
    s
  }
  match case {
    "screen" => Screen(only())
    "shows" => Shows(only())
    "hides" => Hides(only())
    "items" => {
      guard value is Object(v) &&
        v.get("role") is Some(String(role)) &&
        v.get("ids") is Some(ids) else {
        raise path.error("`items` takes `{\"role\", \"ids\"}`")
      }
      Items(role~, ids=@json.from_json(ids, path~))
    }
    other => raise path.error("`\{other}` is no expectation")
  }
}

///|
/// One scenario of a catalog (`Catalog.Entry`): the steps as the host
/// encodes its typed actions, passed through.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct CatalogEntry {
  id : String
  title : String
  screen : String
  ends : String
  steps : Array[Json]
  expect : Array[Expectation]
  failures : Array[String]
  /// The item its finished frame is scrolled to; none at the top.
  scroll : String?
}

///|
/// A prototype's scenarios and variants (`Catalog`), and the module
/// boundary's version it came through.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Catalog {
  abi : Int32
  prototype : String
  screens : Array[String]
  variants : Array[Variant]
  scenarios : Array[CatalogEntry]
}

///|
/// A variant a host does not draw, and why (`Uncovered`).
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Uncovered {
  variant : String
  platform : String
  reason : String
}

///|
/// The runtime a host draws on, as it measured it at launch
/// (`HostRuntime`).
#derive(Eq, Debug, ToJson(fields(ios_app_on_mac(rename="iOSAppOnMac"), screen_scale(rename="screenScale"), screen_width(rename="screenWidth"), screen_height(rename="screenHeight"), text_scales(rename="textScales"))), FromJson(fields(ios_app_on_mac(rename="iOSAppOnMac"), screen_scale(rename="screenScale"), screen_width(rename="screenWidth"), screen_height(rename="screenHeight"), text_scales(rename="textScales"))))
pub(all) struct HostRuntime {
  pid : Int32
  system : String
  model : String
  ios_app_on_mac : Bool
  /// True in an iOS simulator (ADR 0017); none from a host before it said.
  simulator : Bool?
  idiom : String
  screen_scale : Double
  screen_width : Double
  screen_height : Double
  text_scales : Bool
}

///|
/// A frame written to a file, with everything it is evidence of
/// (`Capture`): the one type every capture the host writes is read into.
#derive(Eq, Debug, ToJson(fields(right_to_left(rename="rightToLeft"), bar_cleared(rename="barCleared"), bar_foot(rename="barFoot"))), FromJson(fields(right_to_left(rename="rightToLeft"), bar_cleared(rename="barCleared"), bar_foot(rename="barFoot"))))
pub(all) struct Capture {
  path : String
  sha256 : String
  width : Int32
  height : Int32
  scale : Int32
  session : String
  scenario : String
  screen : String
  variant : String
  /// The variant's device.
  platform : String
  /// Laid out right to left, as the host derives it from the variant's
  /// locale; none in a capture recorded before captures carried it.
  right_to_left : Bool?
  /// The host that drew it: its provenance.
  host : String
  presentation : Presentation
  revision : String
  semantics : Array[SemanticItem]
  /// Every element the frame shows, as the evidence reads it; none in a
  /// capture recorded before captures carried them.
  elements : Array[Element]?
  approximations : Array[String]
  /// The runtime that drew it; none in a capture recorded before captures
  /// carried it.
  runtime : HostRuntime?
  /// What the scenario's screen presents over its window that the frame
  /// does not show (`an alert`); none when it shows all. The host fails the
  /// scenario in the manifest's `failing` for each.
  undrawn : Array[String]?
  /// How much of the screen's content is scrolled out of the frame; none
  /// when the frame holds it all.
  beyond : Beyond?
  /// True when a map the screen draws live got no tiles in time; none when
  /// each did.
  mapless : Bool?
  /// Where each scroll view that scrolls sideways stands in the frame, each
  /// framed as an element is; none when none does.
  sideways : Array[Array[Double]]?
  /// Whether the content cleared its Mac window's title bar or gave it a color;
  /// none on iOS, where the host cannot tell, or in a capture recorded before
  /// captures carried it.
  bar_cleared : Bool?
  /// Where its Mac window's title bar ends, in points from the window's top;
  /// none on iOS, or in a capture recorded before captures carried it.
  bar_foot : Int32?
  /// The IDs of the elements the frame draws with a label and neither a
  /// role nor a value, which `elements` leaves out; none where the host
  /// cannot tell, or in a capture recorded before captures carried it.
  roleless : Array[String]?
  /// The IDs of the elements the screen lays out past the frame, which
  /// `elements` leaves out; set whenever `beyond` is, none when the frame
  /// holds it all, or in a capture recorded before captures carried it.
  past : Array[String]?
}

///|
/// The points of content a frame leaves out, above and below, and left and
/// right where a sideways scroll leaves some (`Beyond`).
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Beyond {
  above : Int32
  below : Int32
  left : Int32?
  right : Int32?
}

///|
/// A session, as a client reads it (`SessionSummary`).
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct SessionSummary {
  id : String
  prototype : String
  scenario : String
  screen : String
  variant : String
  presentation : Presentation
  semantics : Array[SemanticItem]
  run : Json
}

///|
/// One session after a reload (`ReloadReport.Outcome`).
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Outcome {
  session : String
  kept : Bool
  reset : String?
}

///|
/// What a reload did (`ReloadReport`).
#derive(Eq, Debug, ToJson(fields(build_seconds(rename="buildSeconds"), load_ms(rename="loadMs"))), FromJson(fields(build_seconds(rename="buildSeconds"), load_ms(rename="loadMs"))))
pub(all) struct ReloadReport {
  revision : String
  build_seconds : Double
  load_ms : Double
  sessions : Array[Outcome]
  error : String?
}

///|
/// One control of a session's frame, as its views draw it (`Control`).
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Control {
  id : String
  role : String
  label : String
  value : String?
  /// Of `button`, `textField`, `secure`, `disabled`, `selected`,
  /// `focused`, `row`, `offscreen`.
  traits : Array[String]
  /// In scene points (`Rect`), as the profile writes one.
  rect : @protocol.Rect
}

///|
/// Whether the control has `trait_`.
pub fn Control::has(self : Control, trait_ : String) -> Bool {
  self.traits.contains(trait_)
}

///|
/// What the control reads as: a field's or a labelled element's value, else
/// its label; nothing of a secure field.
pub fn Control::text(self : Control) -> String {
  if self.has("secure") {
    ""
  } else {
    self.value.unwrap_or(self.label)
  }
}

///|
/// Why an input was refused (`InputRefusal`).
#derive(Eq, Debug)
pub(all) enum InputRefusal {
  /// No control carries the semantic ID (or not that many do).
  MissingTarget
  /// The control is disabled, or does not take that input.
  NotInteractable
}

///|
pub impl ToJson for InputRefusal with fn to_json(self) {
  match self {
    MissingTarget => "missing-target"
    NotInteractable => "not-interactable"
  }
}

///|
pub impl @json.FromJson for InputRefusal with fn from_json(json, path) {
  match json {
    String("missing-target") => MissingTarget
    String("not-interactable") => NotInteractable
    _ => raise path.error("a refusal is missing-target or not-interactable")
  }
}

///|
/// The host's answer to one command (`HostReply`), with the milliseconds it
/// took to the frame.
#derive(Eq, Debug, ToJson(fields(text_size(rename="textSize"))), FromJson(fields(text_size(rename="textSize"))))
pub(all) struct Reply {
  /// The command's `id`; none on a line the host writes unasked.
  id : Int32?
  error : String?
  refusal : InputRefusal?
  session : SessionSummary?
  capture : Capture?
  reload : ReloadReport?
  catalog : Catalog?
  catalogs : Array[Catalog]?
  revision : String?
  controls : Array[Control]?
  bounds : @protocol.Rect?
  text_size : String?
  approximations : Array[String]?
  changed : Array[String]?
  actions : Array[Json]?
  uncovered : Array[Uncovered]?
  runtime : HostRuntime?
  png : String?
  ms : Double
}

///|
/// The host that made a record (`HostBuild`): the tide-xcode that built it
/// and the digest of the runtime it built it from.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct HostBuild {
  tool : String
  digest : String
}

///|
/// What `tide-host captures` writes as `manifest.json`
/// (`Captures.Manifest`).
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct CapturesManifest {
  /// The host that wrote it (`Stamped`, ADR 0019).
  host_build : HostBuild?
  prototype : String
  revision : String
  /// The host that drew every capture.
  host : String
  captures : Array[Capture]
  uncovered : Array[Uncovered]
  failing : Map[String, Array[String]]
  /// Each scenario whose drawing ended the host's app, with the error
  /// naming the crash: none of it drawn from there on. None from an older
  /// host.
  crashed : Map[String, String]?
}

///|
/// The one manifest of a host's runs at once, each on a display of its own,
/// from each run's, in order, one at least: every capture, and each
/// scenario's reasons, a scenario of several runs once, with each reason once.
pub fn CapturesManifest::joined(
  runs : Array[CapturesManifest],
) -> CapturesManifest {
  let failing : Map[String, Array[String]] = Map([])
  let crashes : Map[String, Array[String]] = Map([])
  let add = (to : Map[String, Array[String]], scenario : String, why : String) => {
    let said = to.get_or_init(scenario, () => [])
    if !said.contains(why) {
      said.push(why)
    }
  }
  for run in runs {
    for scenario, reasons in run.failing {
      for why in reasons {
        add(failing, scenario, why)
      }
    }
    for scenario, why in run.crashed.unwrap_or({}) {
      add(crashes, scenario, why)
    }
  }
  {
    ..runs[0],
    captures: runs.iter().flat_map(r => r.captures.iter()).collect(),
    uncovered: runs.iter().flat_map(r => r.uncovered.iter()).collect(),
    failing,
    crashed: Some(crashes.map((_, said) => said.join("; "))),
  }
}

///|
/// One scenario as `tide-host replay` read it (`Replay.Scenario`).
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct ReplayScenario {
  id : String
  title : String
  screen : String
  ends : String
  expect : Array[Expectation]
  failures : Array[String]
  run : Json
  elements : Array[SemanticItem]
}

///|
/// What `tide-host replay` writes (`Replay.Record`).
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct ReplayRecord {
  /// The host that wrote it (`Stamped`, ADR 0019).
  host_build : HostBuild?
  prototype : String
  revision : String
  /// The host that replayed it.
  host : String
  scenarios : Array[ReplayScenario]
}

///|
/// One budgeted measure's samples (`Measure.Stats`), in milliseconds.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Stats {
  count : Int32
  failures : Int32
  median : Double
  p95 : Double
  min : Double
  max : Double
  samples : Array[Double]
}

///|
/// One saved edit, timed to its reloaded frame (`Measure.Edit`).
#derive(Eq, Debug, ToJson(fields(build_seconds(rename="buildSeconds"))), FromJson(fields(build_seconds(rename="buildSeconds"))))
pub(all) struct Edit {
  edit : String
  ms : Double
  build_seconds : Double
  visible : Bool
  sessions : Array[Outcome]
  error : String?
}

///|
/// What `tide-host measure` writes (`Measure.Report`): the budget of ADR
/// 0002 timed on one host, and `over`, each measure not met.
#derive(Eq, Debug, ToJson(fields(first_build_seconds(rename="firstBuildSeconds"), cold_start(rename="coldStart"), switch_screen(rename="switchScreen"), switch_state(rename="switchState"), edit_to_visible(rename="editToVisible"))), FromJson(fields(first_build_seconds(rename="firstBuildSeconds"), cold_start(rename="coldStart"), switch_screen(rename="switchScreen"), switch_state(rename="switchState"), edit_to_visible(rename="editToVisible"))))
pub(all) struct Measurement {
  /// The host that wrote it (`Stamped`, ADR 0019).
  host_build : HostBuild?
  platform : String
  runtime : HostRuntime?
  machine : String
  os : String
  workspace : String
  first_build_seconds : Double
  cold_start : Stats
  switch_screen : Stats
  switch_state : Stats
  png : Stats
  edit_to_visible : Stats
  edits : Array[Edit]
  budget : Map[String, Double]
  met : Map[String, Bool]
  /// Each budgeted measure not met, with its p95 and its budget.
  over : Array[String]
  notes : Array[String]
}

///|
/// One store screenshot a plan asks for (`Screenshots.Shot`).
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct PlannedShot {
  path : String
  scenario : String
  variant : Variant
  scale : Int32
}

///|
/// What `tide-host screenshots --plan` reads (`Screenshots.Plan`).
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct ScreenshotsPlan {
  shots : Array[PlannedShot]
}

///|
/// A planned shot the host does not draw, and why (`Screenshots.Refused`).
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Refused {
  path : String
  reason : String
}

///|
/// What `tide-host screenshots` writes (`Screenshots.Taken`): the
/// captures, in the plan's order, or the scenarios it does not declare.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct ScreenshotsTaken {
  /// The host that wrote it (`Stamped`, ADR 0019).
  host_build : HostBuild?
  prototype : String
  revision : String
  /// The scenarios the plan names that the prototype does not declare.
  unknown : Array[String]
  declared : Array[String]
  captures : Array[Capture]
  uncovered : Array[Refused]
  failing : Map[String, Array[String]]
}

///|
/// `text`, a file the host wrote as `what`, read as `T`: refused as input
/// that does not read when it is not one, and when it holds anything `T`
/// does not, which this tide-xcode would drop unread.
pub fn[T : @json.FromJson + ToJson] read(
  text : String,
  what : String,
) -> T raise @input.InputError {
  let json = @input.parse(text, what)
  let value : T = @json.from_json(json) catch {
    JsonDecodeError((path, why)) =>
      raise @input.InputError::BadInput(
        "\{what} is not what this tide-xcode's host writes: at `\{path}`, \{why}",
      )
  }
  if canonical(ToJson::to_json(value)) != canonical(json) {
    raise @input.InputError::UnknownField(
      "\{what} holds what this tide-xcode's host does not write: \{json.stringify()}",
    )
  }
  value
}

///|
/// One line `tide-host serve` wrote, read as its reply; none when it is
/// none. What a newer host adds is passed over here, as a reply is read
/// while its command waits.
pub fn reply(line : String) -> Reply? {
  Some(@json.from_json(@json.parse(line))) catch {
    _ => None
  }
}

///|
/// `json` with each object's keys sorted and each number by its value
/// alone: how two encodings of one value compare.
fn canonical(json : Json) -> Json {
  match json {
    Object(o) => {
      let keys = o.keys().collect()
      keys.sort()
      Json::object(Map::from_array(keys.map(k => (k, canonical(o[k])))))
    }
    Array(a) => Json::array(a.map(canonical))
    Number(n, ..) => Json::number(n)
    other => other
  }
}

///|
/// A command the host answered with an error: what it said, and why an
/// input was refused when it was one.
#derive(Eq, Debug)
pub(all) struct HostFault {
  error : String
  refusal : InputRefusal?
}

///|
/// The reply, or the fault it answers when it names an error.
pub fn Reply::fault(self : Reply) -> Result[Reply, HostFault] {
  match self.error {
    Some(error) => Err({ error, refusal: self.refusal, })
    None => Ok(self)
  }
}

///|
/// What a host prints in place of an error when a project's library speaks
/// a module ABI it does not read (`ModuleFault`, ADR 0019): `fault` is
/// `module_abi`, `host` the lowest and highest ABI it reads.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct ModuleFault {
  fault : String
  library : Int32
  host : Array[Int32]
}

///|
/// The module fault a host printed in `said`, its log, if it printed one.
pub fn module_fault(said : String) -> ModuleFault? {
  let faults : Array[ModuleFault] = typed(said)
  faults.iter().find_first(f => f.fault == "module_abi" && f.host.length() == 2)
}

///|
/// Each line of `said`, a host's log, that is one `T` whole, in order.
fn[T : @json.FromJson + ToJson] typed(said : String) -> Array[T] {
  let found = []
  for line in said.split("\n") {
    let line = line.trim()
    guard line.has_prefix("{") else { continue }
    found.push(read(line.to_owned(), "the host's line")) catch {
      _ => ()
    }
  }
  found
}
