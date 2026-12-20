// A reviewer sometimes misreads what an element holds: it says a button's
// value is null where the request gave it one. The tool holds the element, so
// before a warning on a label or a value blocks, a reviewer is given that
// element's own words and asked whether they contradict the warning
// (ADR 0107).

///|
/// The kind of the question which warnings an element's own words contradict.
let recheck_kind : String = "tide-xcode.recheck"

///|
/// The kind of the reviewer's answer to it.
let rechecked_kind : String = "tide-xcode.rechecked"

///|
/// The entries of a label and of an image's description: a warning that cites
/// one on an element rests on that element's words.
let spoken_entries : Array[String] = ["AD-082", "AD-083"]

///|
/// The fields of an element that hold its words, by which a warning is
/// refuted.
let spoken_fields : Array[String] = ["label", "value", "text"]

///|
/// What the reviewer is told of a recheck, before its data.
let recheck_instructions : String =
  #|A reviewer judged the captures of an app and raised the warnings in `findings`, each on one element, about what an assistive technology reads of it. Each holds `is`, that element's `role`, `label`, `value` and `text` as the capture holds them, null where it has none: these are facts, and the reviewer may have misread them. For each finding, say whether `is` contradicts it. It does when the finding rests on a field lacking or holding something, and the field does not lack it or hold it: the finding says no field tells a state, and `value` tells it; or it quotes a `label` the element does not have. What is contradicted must be what the finding is about: one that still names a fault with `is` as it stands, or is wrong in a detail alone, is not contradicted. Nor is one for being small or arguable, nor for what `is` cannot show, such as the picture, another element, or another language. In doubt, leave it out. Judge by the words given here; no image is needed. Answer one JSON object and nothing else: {"kind": "tide-xcode.rechecked", "version": 1, "refuted": [{"finding": <its number>, "by": "label" | "value" | "text", "why": "<one line: what that field holds, and what the finding says of it>"}]}, `by` the field that contradicts it, `refuted` empty when none is.

///|
/// A warning of the verdict that its element's own words contradict: its
/// place in the verdict's findings, from 0, the field that does, what the
/// evidence holds there, and why, in the reviewer's words.
#derive(Eq, Debug, ToJson)
pub struct Refuted {
  finding : Int32
  by : String
  holds : String
  why : String
}

///|
/// Whether `refuted` names the verdict's finding `n`.
fn refutes(refuted : Array[Refuted], n : Int32) -> Bool {
  refuted.iter().any(r => r.finding == n)
}

///|
/// The question which warnings of a verdict their elements' words
/// contradict: `text` is its JSON as the reviewer reads it.
pub struct Recheck {
  text : String
  /// The element each warning asked of names, by its place in the verdict.
  elements : Array[(Int32, Map[String, Json])]
}

///|
/// The question to ask of `verdict`, given on `request`, the review request's
/// JSON, of `captures` and `inputs`, when `last` is the record before it: each
/// of its warnings that the record will list as its own and that cites an
/// entry of `spoken_entries` on an element with words, beside what the
/// request holds of that element. None when there is no such warning.
pub fn Recheck::new(
  verdict : Verdict,
  request : Json,
  captures~ : Array[(String, String)],
  inputs~ : Array[(String, String)],
  last? : Record,
) -> Recheck? {
  let asked = []
  let elements = []
  for other in Carried::new(verdict, captures, inputs, last).others {
    let (n, finding) = other
    guard finding.severity == Warning &&
      finding.guidance.iter().any(g => spoken_entries.contains(g)) &&
      named_element(request, finding) is Some(element) &&
      spoken_fields.iter().any(f => said_in(element, f) is Some(_)) else {
      continue
    }
    let held : Map[String, Json] = Map([])
    for field in ["role", ..spoken_fields] {
      held[field] = element.get(field).unwrap_or(Json::null())
    }
    let json = numbered("finding", n, finding)
    json["is"] = Json::object(held)
    asked.push(Json::object(json))
    elements.push((n, element))
  }
  guard !asked.is_empty() else { return None }
  let question : Json = {
    "kind": Json::string(recheck_kind),
    "version": 1,
    "instructions": Json::string(recheck_instructions),
    "findings": Json::array(asked),
  }
  Some({ text: question.stringify(), elements, })
}

///|
/// The element `finding` names, as `request` holds it on the capture it
/// cites.
fn named_element(request : Json, finding : Judged) -> Map[String, Json]? {
  guard finding.element is Some(id) &&
    request is Object({ "scope": Array(scope), .. }) else {
    return None
  }
  for c in scope {
    guard c is Object(c) &&
      c.get("capture") is Some(String(capture)) &&
      capture == finding.capture &&
      c.get(elements_field) is Some(Array(elements)) else {
      continue
    }
    for e in elements {
      if e is Object(e) && e.get("id") == Some(Json::string(id)) {
        return Some(e)
      }
    }
  }
  None
}

///|
/// What `element` holds in `field`, when it holds words there.
fn said_in(element : Map[String, Json], field : String) -> String? {
  match element.get(field) {
    Some(String(s)) if s != "" => Some(s)
    _ => None
  }
}

///|
/// The reviewer's answer read, each warning with the words that refute it, as
/// the evidence holds them: refused when it names a warning it was not asked
/// of, one twice, or a field its element has no words in.
pub fn Recheck::read(
  self : Recheck,
  json : Json,
) -> Array[Refuted] raise @input.InputError {
  let o = @input.Obj::stamped(json, "the rechecked", rechecked_kind, 1, [
    "refuted",
  ])
  guard o.get("refuted") is Some(_) else {
    raise @input.BadInput("the rechecked lacks `refuted`")
  }
  let answered = []
  for i, r in o.items("refuted") {
    let path = "\{o.at("refuted")}[\{i}]"
    let r = @input.Obj::new(r, path, ["finding", "by", "why"])
    let finding = r.whole("finding")
    let by = r.string("by")
    guard self.elements.iter().find_first(e => e.0 == finding)
      is Some((_, element)) else {
      raise @input.BadInput("\{path} names finding \{finding}, none asked of")
    }
    guard spoken_fields.contains(by) && said_in(element, by) is Some(holds) else {
      raise @input.BadInput(
        "\{path} refutes finding \{finding} by `\{by}`, where its element has no words",
      )
    }
    guard !answered.iter().any((a : Refuted) => a.finding == finding) else {
      raise @input.BadInput("\{path} names finding \{finding} again")
    }
    answered.push({ finding, by, holds, why: r.string("why"), })
  }
  answered
}

///|
/// One refuted warning of a record, at `path`.
fn refuted(json : Json, path : String) -> Refuted raise @input.InputError {
  let o = @input.Obj::new(json, path, ["finding", "by", "holds", "why"])
  {
    finding: o.whole("finding"),
    by: o.string("by"),
    holds: o.string("holds"),
    why: o.string("why"),
  }
}
