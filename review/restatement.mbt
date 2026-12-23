// A fresh reviewer, told nothing of the record before, names a standing
// fault again in its own words, often on another element, state or
// platform. Once its verdict is in, a reviewer is asked which of its findings
// restate standing ones, so that each fault is listed once (ADR 0051). Of a
// verdict several reviewers gave side by side, each on a share of the
// captures, one is asked which of its findings restate each other (ADR 0106).

///|
/// The kind of the question which findings restate standing ones.
pub let restatement_kind : String = "tide-xcode.restatement"

///|
/// The kind of the reviewer's answer to it.
pub let restated_kind : String = "tide-xcode.restated"

///|
/// How a question of restatements is answered, the end of what either tells
/// the reviewer.
let answered_so : String =
  #|Judge by the words given here; no image is needed. Answer one JSON object and nothing else: {"kind": "tide-xcode.restated", "version": 1, "restated": [{"finding": <its number in `findings`>, "standing": <the candidate's number>}]}, `restated` empty when none does.

///|
/// What the reviewer is told of a restatement, before its data.
pub let restatement_instructions : String =
  #|Two reviewers, one after the other, judged the same captures of an app, neither knowing of the other. `standing` holds the first one's findings, `findings` the second one's, each with the `candidates` of `standing`, by number, on the same screen, in any of its states. A candidate marked `redrawn` was found on an earlier version of a capture whose picture or elements changed since, of the same screen as the finding: the finding restates it when it complains of the same fault, still there in the new version, whatever element or state it points at. For each of `findings`, say which one candidate it states again, if any. It does when both complain of one thing, so that one correction settles both, though their words, the element they point at, the guidance they cite, or the state or platform they saw it on differ: a fault of a screen shows in most of its states, and each reviewer cites one. Two faults on one capture or one element are not one for that: a label VoiceOver reads badly and a box that looks empty are two. Nor are two faults one that each lie in what only their own state shows, such as an empty list's message and a full list's row. A finding that states a candidate's fault and another one beside it, or that you are in doubt of, restates none: leave it out.

///|
/// What the reviewer is told of a restatement between the parts of one
/// verdict, before its data.
let between_instructions : String =
  #|Several reviewers, side by side, each judged a share of one app's captures, none knowing of the others. `findings` holds what they found, in order, each with its number and its `candidates`: the earlier findings on the same screen, in any of its states. For each of `findings`, say which one candidate it states again, if any: the first that names the same fault. It does when both complain of one thing, so that one correction settles both, though their words, the element they point at, the guidance they cite, or the state or platform they saw it on differ: a fault of a screen shows in most of its states, and each reviewer cites one. Two faults on one capture or one element are not one for that: a label VoiceOver reads badly and a box that looks empty are two. Nor are two faults one that each lie in what only their own state or platform shows, such as an empty list's message and a full list's row. A finding that states a candidate's fault and another one beside it, or that you are in doubt of, restates none: leave it out.

///|
/// A finding of the verdict that states a standing one again: its place in
/// the verdict's findings, and the standing one's in the record's, both
/// from 0; past the standing ones, the place of the last record's warning
/// on a redrawn capture among those, in its order. Between the parts of one
/// verdict, `standing` is the earlier finding's place in the verdict's.
#derive(Eq, Debug, ToJson)
pub struct Restated {
  finding : Int32
  standing : Int32
}

///|
/// The question which findings of a verdict restate standing ones: `text`
/// is its JSON as the reviewer reads it.
pub struct Restatement {
  text : String
  /// The candidates of each finding asked of, by its place.
  candidates : Array[(Int32, Array[Int32])]
}

///|
/// What the reviewer reads of `finding`, numbered `n` under `name`: not its
/// severity, which says nothing of whether two are one.
fn numbered(name : String, n : Int32, finding : Judged) -> Map[String, Json] {
  let json : Map[String, Json] = Map([])
  json[name] = Json::number(n.to_double())
  json["capture"] = Json::string(finding.capture)
  json["element"] = match finding.element {
    Some(e) => Json::string(e)
    None => Json::null()
  }
  json["guidance"] = ToJson::to_json(finding.guidance)
  json["says"] = Json::string(finding.finding)
  json["fix"] = Json::string(finding.fix)
  json["evidence"] = Json::string(finding.evidence)
  json
}

///|
/// The question to ask of `verdict`, given on the `captures` and `inputs` of
/// its request, when `last` is the record before it: each of its findings
/// that may stand (`Record::stands`) and names no standing fault by its
/// parts, with the standing ones of its screen, in any state; and each of
/// its warnings, with the last record's warnings of the same screen, in any
/// state or platform, that share a guidance id and are keyed otherwise: the
/// standing ones, and those on a capture drawn anew since, numbered after
/// the standing ones. None when no finding has such a candidate.
pub fn Restatement::new(
  verdict : Verdict,
  captures~ : Array[(String, String)],
  inputs~ : Array[(String, String)],
  last~ : Record,
) -> Restatement? {
  let carried = Carried::new(verdict, captures, inputs, Some(last))
  let asked = []
  let s = carried.standing.length()
  for other in carried.others {
    let (n, finding) = other
    let candidates = []
    // A warning of the last record that its explanation may still clear:
    // of the same screen, in any state, on a picture redrawn or not, with a
    // guidance id in common, keyed otherwise.
    let explained = (p : Judged) => {
      finding.severity == Warning &&
      p.severity == Warning &&
      p.screen() == finding.screen() &&
      p.key() != finding.key() &&
      p.guidance.iter().any(g => finding.guidance.contains(g))
    }
    let stands = last.stands(finding, captures, inputs)
    for i, standing in carried.standing {
      if standing.screen() == finding.screen() &&
        (stands || explained(standing)) {
        candidates.push(i)
      }
    }
    for i, p in carried.past {
      if explained(p) {
        candidates.push(s + i)
      }
    }
    if !candidates.is_empty() {
      asked.push((n, finding, candidates))
    }
  }
  guard !asked.is_empty() else { return None }
  let standing = []
  for i, j in [..carried.standing, ..carried.past] {
    if asked.iter().any(a => a.2.contains(i)) {
      let json = numbered("standing", i, j)
      if i >= s {
        json["redrawn"] = Json::boolean(true)
      }
      standing.push(Json::object(json))
    }
  }
  Some(asking(restatement_instructions, asked, standing~))
}

///|
/// The question of `instructions` on the findings `asked`, each by its place
/// with its candidates: those of `standing`, or others of `asked` with none.
fn asking(
  instructions : String,
  asked : Array[(Int32, Judged, Array[Int32])],
  standing? : Array[Json],
) -> Restatement {
  let question : Map[String, Json] = {
    "kind": Json::string(restatement_kind),
    "version": Json::number(1.0),
    "instructions": Json::string("\{instructions}\n\n\{answered_so}"),
  }
  if standing is Some(standing) {
    question["standing"] = Json::array(standing)
  }
  question["findings"] = Json::array(
    asked.map(a => {
      let json = numbered("finding", a.0, a.1)
      json["candidates"] = ToJson::to_json(a.2)
      Json::object(json)
    }),
  )
  {
    text: Json::object(question).stringify(),
    candidates: asked.map(a => (a.0, a.2)),
  }
}

///|
/// The findings of `verdict` the record will list as its own, each with its
/// place in it: none standing in `last`, none `restated` or `refuted` names.
fn own_findings(
  verdict : Verdict,
  captures : Array[(String, String)],
  inputs : Array[(String, String)],
  last : Record?,
  restated~ : Array[Restated],
  refuted~ : Array[Refuted],
) -> Array[(Int32, Judged)] {
  Carried::new(verdict, captures, inputs, last, refuted~).others.filter(o => {
    !restated.iter().any(r => r.finding == o.0)
  })
}

///|
/// The question to ask of `verdict`, joined of the parts several reviewers
/// answered: each of its own findings (`own_findings`), with the earlier ones
/// on the same screen, in any state, whatever severity each was given: two
/// parts may weigh one fault differently, which `Settlement` then asks of.
/// One of its own key is a candidate too,
/// though they are one entry already: a reviewer that says so is right, and
/// refused it would cost every other pair. None when no finding has a
/// candidate of another key.
pub fn Restatement::between(
  verdict : Verdict,
  captures~ : Array[(String, String)],
  inputs~ : Array[(String, String)],
  last? : Record,
  restated~ : Array[Restated] = [],
  refuted~ : Array[Refuted] = [],
) -> Restatement? {
  let own = own_findings(verdict, captures, inputs, last, restated~, refuted~)
  let asked = []
  let mut apart = false
  for k, o in own {
    let (n, finding) = o
    let earlier = own[:k]
      .iter()
      .filter(e => e.1.screen() == finding.screen())
      .collect()
    apart = apart || earlier.iter().any(e => e.1.key() != finding.key())
    asked.push((n, finding, earlier.map(e => e.0)))
  }
  guard apart else { return None }
  Some(asking(between_instructions, asked))
}

///|
/// The place of the finding that first said what the verdict's finding `n`
/// says, by the pairs `joined`, each to an earlier one: `n` when none did.
fn first_said(n : Int32, joined : Array[Restated]) -> Int32 {
  match joined.iter().find_first(r => r.finding == n) {
    Some(r) if r.standing < n => first_said(r.standing, joined)
    _ => n
  }
}

///|
/// The reviewer's answer read: refused when it pairs a finding with what is
/// no candidate of it, or with two.
pub fn Restatement::read(
  self : Restatement,
  json : Json,
) -> Array[Restated] raise @input.InputError {
  let o = @input.Obj::stamped(json, "the restated", restated_kind, 1, [
    "restated",
  ])
  guard o.get("restated") is Some(_) else {
    raise @input.BadInput("the restated lacks `restated`")
  }
  let answered = []
  for i, r in o.items("restated") {
    let path = "\{o.at("restated")}[\{i}]"
    let r = restated(r, path)
    guard self.candidates
      .iter()
      .any(c => c.0 == r.finding && c.1.contains(r.standing)) else {
      raise @input.BadInput(
        "\{path} pairs finding \{r.finding} with \{r.standing}, no candidate of it",
      )
    }
    guard !answered.iter().any((a : Restated) => a.finding == r.finding) else {
      raise @input.BadInput("\{path} names finding \{r.finding} again")
    }
    answered.push(r)
  }
  answered
}

///|
/// One pair at `path`.
fn restated(json : Json, path : String) -> Restated raise @input.InputError {
  let o = @input.Obj::new(json, path, ["finding", "standing"])
  { finding: o.whole("finding"), standing: o.whole("standing"), }
}
