// A fresh reviewer, told nothing of the record before, names a standing
// fault again in its own words, often on another element, state or
// platform. Once its verdict is in, a reviewer is asked which of its findings
// restate standing ones, so that each fault is listed once (ADR 0051).

///|
/// The kind of the question which findings restate standing ones.
pub let restatement_kind : String = "tide-xcode.restatement"

///|
/// The kind of the reviewer's answer to it.
pub let restated_kind : String = "tide-xcode.restated"

///|
/// What the reviewer is told of a restatement, before its data.
pub let restatement_instructions : String =
  #|Two reviewers, one after the other, judged the same unchanged captures of an app, neither knowing of the other. `standing` holds the first one's findings, `findings` the second one's, each with the `candidates` of `standing`, by number, on the same screen, in any of its states. For each of `findings`, say which one candidate it states again, if any. It does when both complain of one thing, so that one correction settles both, though their words, the element they point at, the guidance they cite, or the state or platform they saw it on differ: a fault of a screen shows in most of its states, and each reviewer cites one. Two faults on one capture or one element are not one for that: a label VoiceOver reads badly and a box that looks empty are two. Nor are two faults one that each lie in what only their own state shows, such as an empty list's message and a full list's row. A finding that states a candidate's fault and another one beside it, or that you are in doubt of, restates none: leave it out.
  #|
  #|Judge by the words given here; no image is needed. Answer one JSON object and nothing else: {"kind": "tide-xcode.restated", "version": 1, "restated": [{"finding": <its number in `findings`>, "standing": <the candidate's number>}]}, `restated` empty when none does.

///|
/// A finding of the verdict that states a standing one again: its place in
/// the verdict's findings, and the standing one's in the record's, both
/// from 0.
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
/// The question to ask of `verdict`, given on `captures`, when `last` is the
/// record before it: each of its findings on an unchanged capture that names
/// no standing fault by its parts, with the standing ones of its screen, in
/// any state. None when no finding has such a candidate.
pub fn Restatement::new(
  verdict : Verdict,
  captures~ : Array[(String, String)],
  last~ : Record,
) -> Restatement? {
  let carried = Carried::new(verdict, captures, Some(last))
  let asked = []
  let findings = []
  for other in carried.others {
    let (n, finding) = other
    guard last.holds(finding, captures) else { continue }
    let candidates = []
    for i, s in carried.standing {
      if s.screen() == finding.screen() {
        candidates.push(i)
      }
    }
    if !candidates.is_empty() {
      asked.push((n, candidates))
      let json = numbered("finding", n, finding)
      json["candidates"] = ToJson::to_json(candidates)
      findings.push(Json::object(json))
    }
  }
  guard !asked.is_empty() else { return None }
  let standing = []
  for i, s in carried.standing {
    if asked.iter().any(a => a.1.contains(i)) {
      standing.push(Json::object(numbered("standing", i, s)))
    }
  }
  let question : Json = {
    "kind": Json::string(restatement_kind),
    "version": Json::number(1.0),
    "instructions": Json::string(restatement_instructions),
    "standing": Json::array(standing),
    "findings": Json::array(findings),
  }
  Some({ text: question.stringify(), candidates: asked, })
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
  let place = fn(key : String) -> Int32 raise @input.InputError {
    let n = o.number(key)
    guard n.to_int().to_double() == n else {
      raise @input.BadInput("\{o.at(key)} is no whole number")
    }
    n.to_int()
  }
  { finding: place("finding"), standing: place("standing"), }
}
