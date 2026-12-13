///|
/// The kind an evidence file names.
pub let evidence_kind : String = "tide-xcode.evidence"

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
fn Variant::label(self : Variant) -> String {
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
  localized : Bool
  verbatim : Bool
  points : Double?
  weight : String
  foreground : String?
  background : String?
  x : Double?
  y : Double?
  width : Double?
  height : Double?
  truncated : Bool
  hidden : Bool
  enabled : Bool
  /// Drawn as the screen's prominent action (`.borderedProminent`, the
  /// default action).
  prominent : Bool
  /// Read as a heading (the accessibility header trait).
  heading : Bool
}

///|
/// One capture: a screen in a state, rendered in a variant, its image's
/// digest and the elements read from it.
#derive(Eq, Debug)
pub struct Capture {
  screen : String
  state : String
  variant : Variant
  /// The host that drew it, as the capture names it: its provenance.
  host : String?
  digest : String
  image : String?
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
/// The evidence of one source revision: every capture its platform's own
/// host made of it. A capture another host drew, or naming none, is kept
/// apart as historical (ADR 0002): no rule, scope or review reads it.
#derive(Eq, Debug)
pub struct Evidence {
  revision : String
  captures : FixedArray[Capture]
  /// Each historical capture's id, and why it is no evidence.
  historical : FixedArray[(String, String)]
}

///|
/// The evidence's historical captures: each id, and why it is no evidence.
pub fn Evidence::historical(self : Evidence) -> Array[(String, String)] {
  Array::from_fixed_array(self.historical)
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
/// The roles a person acts on, each needing a name VoiceOver reads.
let interactive : FixedArray[String] = [
  "button", "link", "toggle", "text_field", "slider", "tab", "menu", "picker", "back",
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
  ..Array::from_fixed_array(interactive),
]

///|
fn element(json : Json, path : String) -> Element raise @input.InputError {
  let o = @input.Obj::new(json, path, [
    "id", "role", "text", "label", "localized", "verbatim", "points", "weight", "foreground",
    "background", "frame", "truncated", "hidden", "enabled", "prominent", "heading",
  ])
  let role = o.string("role")
  guard roles.iter().any(r => r == role) else {
    raise @input.BadInput(
      "\{o.at("role")} `\{role}` is none of \{roles.iter().collect().join(", ")}",
    )
  }
  let frame = o.items("frame")
  let (x, y, width, height) = match frame {
    [] => (None, None, None, None)
    [Number(x, ..), Number(y, ..), Number(w, ..), Number(h, ..)] =>
      (Some(x), Some(y), Some(w), Some(h))
    _ =>
      raise @input.BadInput("\{o.at("frame")} is not `[x, y, width, height]`")
  }
  {
    id: o.string("id"),
    role,
    text: o.string_or_none("text"),
    label: o.string_or_none("label"),
    localized: o.flag("localized", true),
    verbatim: o.flag("verbatim", false),
    points: o.number_or_none("points"),
    weight: o.string_or_none("weight").unwrap_or("regular"),
    foreground: o.string_or_none("foreground"),
    background: o.string_or_none("background"),
    x,
    y,
    width,
    height,
    truncated: o.flag("truncated", false),
    hidden: o.flag("hidden", false),
    enabled: o.flag("enabled", true),
    prominent: o.flag("prominent", false),
    heading: o.flag("heading", false),
  }
}

///|
fn capture(json : Json, path : String) -> Capture raise @input.InputError {
  let o = @input.Obj::new(json, path, [
    "screen", "state", "variant", "host", "digest", "image", "elements",
  ])
  let v = match o.get("variant") {
    Some(v) =>
      @input.Obj::new(v, o.at("variant"), [
        "platform", "size", "appearance", "locale", "text_size",
      ])
    None => raise @input.BadInput("\{path} lacks `variant`")
  }
  let name = v.string("platform")
  guard @design.Platform::parse(name) is Some(platform) else {
    raise @input.BadInput(
      "\{v.at("platform")} `\{name}` is none of iOS, iPadOS, macOS",
    )
  }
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
    host: o.string_or_none("host"),
    digest: o.string("digest"),
    image: o.string_or_none("image"),
    elements: FixedArray::from_array(
      o
      .items("elements")
      .mapi((i, e) => element(e, "\{o.at("elements")}[\{i}]")),
    ),
  }
}

///|
/// An evidence file's JSON read; `what` names it in a refusal. Two captures
/// of one id are refused: a variant is captured once per revision.
pub fn Evidence::read(
  json : Json,
  what : String,
) -> Evidence raise @input.InputError {
  let o = @input.Obj::stamped(json, what, evidence_kind, 1, [
    "revision", "captures",
  ])
  let captures = o
    .items("captures")
    .mapi((i, c) => capture(c, "\{what}'s captures[\{i}]"))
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
  {
    revision: o.string("revision"),
    captures: FixedArray::from_array(trusted),
    historical: FixedArray::from_array(historical),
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
  {
    "id": Json::string(self.id),
    "role": Json::string(self.role),
    "text": opt(self.text),
    "label": opt(self.label),
    "localized": Json::boolean(self.localized),
    "verbatim": Json::boolean(self.verbatim),
    "points": num(self.points),
    "weight": Json::string(self.weight),
    "foreground": opt(self.foreground),
    "background": opt(self.background),
    "x": num(self.x),
    "y": num(self.y),
    "width": num(self.width),
    "height": num(self.height),
    "truncated": Json::boolean(self.truncated),
    "hidden": Json::boolean(self.hidden),
    "enabled": Json::boolean(self.enabled),
    "prominent": Json::boolean(self.prominent),
    "heading": Json::boolean(self.heading),
  }
}

///|
pub impl ToJson for Capture with fn to_json(self) {
  {
    "capture": Json::string(self.id()),
    "screen": Json::string(self.screen),
    "state": Json::string(self.state),
    "variant": {
      "platform": Json::string(self.variant.platform.name()),
      "size": Json::string(self.variant.size),
      "appearance": Json::string(self.variant.appearance),
      "locale": Json::string(self.variant.locale),
      "text_size": Json::string(self.variant.text_size),
    },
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
}

///|
/// One capture as a host drew it, for `drawn`: its screen and state, its
/// variant, the host that drew it, its image and that image's SHA-256, and
/// each semantic item the host read, `(id, role, label)`.
#derive(Eq, Debug)
pub(all) struct Drawn {
  screen : String
  state : String
  variant : Variant
  host : String
  sha256 : String
  image : String
  semantics : Array[(String, String, String)]
}

///|
/// The role a host's semantic item takes as an element: its own when it is
/// one of `roles`, a field as `text_field`, a title, banner or status as
/// `text`, anything else (a row, a list) as `container`.
fn semantic_role(role : String) -> String {
  if roles.contains(role) {
    return role
  }
  match role {
    "field" | "textbox" | "secure" => "text_field"
    "title" | "banner" | "status" | "label" => "text"
    _ => "container"
  }
}

///|
/// The evidence file of `revision` holding `captures`, as `Evidence::read`
/// reads it: each semantic item an element with its id, role and label (its
/// text, for text). What a host does not read, it leaves out.
pub fn drawn(revision : String, captures : Array[Drawn]) -> Json {
  let file = captures.map(c => {
    let elements = c.semantics.map(item => {
      let (id, role, label) = item
      let role = semantic_role(role)
      let element : Map[String, Json] = {
        "id": Json::string(id),
        "role": Json::string(role),
      }
      if label != "" {
        element["label"] = Json::string(label)
        if role == "text" {
          element["text"] = Json::string(label)
        }
      }
      Json::object(element)
    })
    let capture : Json = {
      "screen": Json::string(c.screen),
      "state": Json::string(c.state),
      "variant": {
        "platform": Json::string(c.variant.platform.name()),
        "size": Json::string(c.variant.size),
        "appearance": Json::string(c.variant.appearance),
        "locale": Json::string(c.variant.locale),
        "text_size": Json::string(c.variant.text_size),
      },
      "host": Json::string(c.host),
      "digest": Json::string("sha256:\{c.sha256}"),
      "image": Json::string(c.image),
      "elements": Json::array(elements),
    }
    capture
  })
  {
    "kind": Json::string(evidence_kind),
    "version": 1,
    "revision": Json::string(revision),
    "captures": Json::array(file),
  }
}
