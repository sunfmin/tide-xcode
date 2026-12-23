// A reviewer sometimes misreads what an element holds: it says a button's
// value is null where the request gave it one. The tool holds the element, so
// before a warning on a label or a value blocks, a reviewer is given that
// element's own words and asked whether they contradict the warning
// (ADR 0108). Nor does a fresh reviewer know what an earlier one asked: a
// warning on an element is put beside the fixes asked of it, as doing one is
// no fault (ADR 0141).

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
/// What refutes a warning that calls a fault what an earlier review asked
/// for: `Refuted.by`, and the question's field of those fixes.
let by_asked : String = "asked"

///|
/// What the reviewer is told of a recheck, before its data.
let recheck_instructions : String =
  #|A reviewer judged the captures of an app and raised the warnings in `findings`, each on one element. Each holds `is`, `asked` or both, and is contradicted by either.
  #|
  #|`is`, on a warning about what an assistive technology reads of the element, is that element's `role`, `label`, `value` and `text` as the capture holds them, null where it has none: these are facts, and the reviewer may have misread them. `is` contradicts the finding when the finding rests on a field lacking or holding something, and the field does not lack it or hold it: the finding says no field tells a state, and `value` tells it; or it quotes a `label` the element does not have. What is contradicted must be what the finding is about: one that still names a fault with `is` as it stands, or is wrong in a detail alone, is not contradicted. Nor is one for being small or arguable, nor for what `is` cannot show, such as the picture, another element, or another language.
  #|
  #|`asked` holds what earlier reviews found on the same element of the same screen, `says`, and the `fix` each asked for; the author may have done it since, and this reviewer knew nothing of it. It contradicts the finding when what the finding calls a fault is what one of these fixes asked for, or one of the ways it offered, so that correcting the finding would take that fix back: a fix asked for a control in the label's color, and the finding says the control lacks the app's tint. It does not when the finding asks for the same as the fix, still not done, nor when it names another fault, one in how the fix was done among them (the words are cut, or too faint).
  #|
  #|In doubt, leave a finding out. Judge by the words given here; no image is needed. Answer one JSON object and nothing else: {"kind": "tide-xcode.rechecked", "version": 1, "refuted": [{"finding": <its number>, "by": "label" | "value" | "text" | "asked", "why": "<one line: what that field holds or that fix asked for, and what the finding says of it>"}]}, `by` the field of `is` that contradicts it, or `asked`, `refuted` empty when none is.

///|
/// A warning of the verdict that its element's own words contradict, or a fix
/// an earlier review asked for: its place in the verdict's findings, from 0,
/// the field that does or `asked`, what the evidence holds there or the
/// fixes, and why, in the reviewer's words.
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
/// The question which warnings of a verdict their elements' words or earlier
/// fixes contradict: `text` is its JSON as the reviewer reads it.
pub struct Recheck {
  text : String
  /// What may refute each warning asked of: its place in the verdict, the
  /// field of its element or `asked`, what that holds.
  held : Array[(Int32, String, String)]
}

///|
/// What `last` and the review before it (`notes`) found on the element
/// `finding` names, on the same screen and platform, in any state.
fn Record::asked_of(self : Record, finding : Judged) -> Array[Judged] {
  [..self.findings, ..self.notes].filter(j => {
    j.element == finding.element &&
    j.screen() == finding.screen() &&
    j.platform() == finding.platform()
  })
}

///|
/// The question to ask of `verdict`, given on `request`, the review request's
/// JSON, of `captures` and `inputs`, when `last` is the record before it: each
/// of its warnings on an element that the record will list as its own and
/// that cites an entry of `spoken_entries` on one with words, beside what the
/// request holds of that element, or that `last` holds findings on
/// (`asked_of`), beside their fixes. None when there is no such warning.
pub fn Recheck::new(
  verdict : Verdict,
  request : Json,
  captures~ : Array[(String, String)],
  inputs~ : Array[(String, String)],
  last? : Record,
) -> Recheck? {
  let asked = []
  let held = []
  for other in Carried::new(verdict, captures, inputs, last).others {
    let (n, finding) = other
    guard finding.severity == Warning && finding.element is Some(_) else {
      continue
    }
    let json = numbered("finding", n, finding)
    let before = held.length()
    if finding.guidance.iter().any(g => spoken_entries.contains(g)) &&
      named_element(request, finding) is Some((_, element)) {
      held.append(
        spoken_fields.filter_map(f => {
          match element.get(f) {
            Some(String(s)) if s != "" => Some((n, f, s))
            _ => None
          }
        }),
      )
      if held.length() > before {
        json["is"] = Json::object(
          Map::from_iter(
            ["role", ..spoken_fields]
            .iter()
            .map(f => (f, element.get(f).unwrap_or(Json::null()))),
          ),
        )
      }
    }
    let earlier = match last {
      Some(last) => last.asked_of(finding)
      None => []
    }
    if !earlier.is_empty() {
      held.push((n, by_asked, once(earlier.map(j => j.fix)).iter().join(" / ")))
      json[by_asked] = Json::array(
        earlier.map(j => {
          "says": Json::string(j.finding),
          "fix": Json::string(j.fix),
        }),
      )
    }
    if held.length() > before {
      asked.push(Json::object(json))
    }
  }
  guard !asked.is_empty() else { return None }
  let question : Json = {
    "kind": Json::string(recheck_kind),
    "version": 1,
    "instructions": Json::string(recheck_instructions),
    "findings": Json::array(asked),
  }
  Some({ text: question.stringify(), held, })
}

///|
/// The capture `finding` cites and the element it names there, as `request`
/// holds them.
fn named_element(
  request : Json,
  finding : Judged,
) -> (Map[String, Json], Map[String, Json])? {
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
        return Some((c, e))
      }
    }
  }
  None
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
    guard self.held.iter().find_first(h => h.0 == finding && h.1 == by)
      is Some((_, _, holds)) else {
      raise @input.BadInput(
        "\{path} refutes finding \{finding} by `\{by}`, where it was asked of beside none",
      )
    }
    guard !refutes(answered, finding) else {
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
