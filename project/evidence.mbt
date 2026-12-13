///|
/// Where `evidence` writes a project's evidence, `evidence.json`, and each
/// host's captures under `<host>/`.
pub let evidence_dir : String = ".build/tide/evidence"

///|
/// One variant a project's evidence is captured in: a display its
/// platforms require, in one appearance, locale and text size its design
/// system requires.
#derive(Eq, Debug)
pub(all) struct EvidenceVariant {
  display : Display
  appearance : String
  locale : String
  text_size : String
}

///|
/// Its id, as the host names its captures:
/// `<display>-<appearance>-<locale>-<text size>`.
pub fn EvidenceVariant::id(self : EvidenceVariant) -> String {
  "\{self.display.id}-\{self.appearance}-\{self.locale}-\{self.text_size}"
}

///|
/// The variant as the host's `Variant` reads JSON.
pub fn EvidenceVariant::to_host(self : EvidenceVariant) -> Json {
  {
    "id": Json::string(self.id()),
    "platform": Json::string(self.display.platform.device()),
    "width": Json::number(self.display.width.to_double()),
    "height": Json::number(self.display.height.to_double()),
    "dark": Json::boolean(self.appearance == "dark"),
    "textSize": Json::string(self.text_size),
    "locale": Json::string(self.locale),
  }
}

///|
/// Every variant `m`'s screens are captured in for review: on each display
/// its platforms require, each appearance, locale and text size `system`
/// requires, crossed, the text sizes only where text scales (a Mac keeps
/// `large`, as macOS has no Dynamic Type). What the review's coverage rule
/// asks of each screen and state, and the scaling rule's pairs.
pub fn evidence_variants(
  m : Manifest,
  system : @tokens.DesignSystem,
) -> Array[EvidenceVariant] {
  let found = []
  for display in displays(m) {
    let sizes = if display.platform.dynamic_type() {
      system.text_sizes()
    } else {
      ["large"]
    }
    for appearance in system.appearances() {
      for locale in system.locales() {
        for text_size in sizes {
          found.push({ display, appearance, locale, text_size, })
        }
      }
    }
  }
  found
}

///|
/// The roles a host's semantic item takes in the evidence: its own when the
/// review knows it, a field as `text_field`, a title, banner or status as
/// `text`, anything else (a row, a list) as `container`.
fn evidence_role(role : String) -> String {
  match role {
    "button"
    | "link"
    | "toggle"
    | "slider"
    | "tab"
    | "menu"
    | "picker"
    | "image"
    | "text"
    | "text_field"
    | "container" => role
    "field" | "textbox" | "secure" => "text_field"
    "title" | "banner" | "status" | "label" => "text"
    _ => "container"
  }
}

///|
/// The evidence of `revision`, `{"kind": "tide-xcode.evidence", …}` as
/// `review request` reads it, from the manifests the hosts' `captures`
/// wrote in `variants`: each capture's screen, its scenario as the state,
/// its variant's platform, size, appearance, locale and text size, the host
/// that drew it, its image and digest, and each semantic item the host read
/// as an element. A capture of a variant `variants` does not name is
/// refused.
pub fn evidence(
  revision : String,
  manifests : Array[Json],
  variants : Array[EvidenceVariant],
) -> Json raise @input.InputError {
  let captures : Array[Json] = []
  for i, manifest in manifests {
    let what = "the host's captures manifest \{i + 1}"
    guard manifest is Object(o) && o.get("captures") is Some(Array(drawn)) else {
      raise @input.BadInput("\{what} lists no `captures`")
    }
    for j, c in drawn {
      let at = "\{what}'s captures[\{j}]"
      guard c is Object(c) else { raise @input.BadInput("\{at} is no object") }
      let field = (key : String) => {
        match c.get(key) {
          Some(String(s)) => s
          _ => raise @input.BadInput("\{at} lacks `\{key}`")
        }
      }
      let id = field("variant")
      guard variants.iter().find_first(v => v.id() == id) is Some(v) else {
        raise @input.BadInput("\{at} is of the variant `\{id}`, none asked for")
      }
      let elements = match c.get("semantics") {
        Some(Array(items)) =>
          items.filter_map(item => {
            guard item is Object(item) &&
              item.get("id") is Some(String(eid)) &&
              item.get("role") is Some(String(role)) else {
              return None
            }
            let role = evidence_role(role)
            let element : Map[String, Json] = {
              "id": Json::string(eid),
              "role": Json::string(role),
            }
            if item.get("label") is Some(String(label)) && label != "" {
              element["label"] = Json::string(label)
              if role == "text" {
                element["text"] = Json::string(label)
              }
            }
            Some(Json::object(element))
          })
        _ => []
      }
      captures.push({
        "screen": Json::string(field("screen")),
        "state": Json::string(field("scenario")),
        "variant": {
          "platform": Json::string(v.display.platform.name()),
          "size": Json::string("\{v.display.width}x\{v.display.height}"),
          "appearance": Json::string(v.appearance),
          "locale": Json::string(v.locale),
          "text_size": Json::string(v.text_size),
        },
        "host": Json::string(field("host")),
        "digest": Json::string("sha256:\{field("sha256")}"),
        "image": Json::string(field("path")),
        "elements": Json::array(elements),
      })
    }
  }
  {
    "kind": Json::string(@review.evidence_kind),
    "version": 1,
    "revision": Json::string(revision),
    "captures": Json::array(captures),
  }
}
