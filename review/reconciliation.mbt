// A reviewer judges afresh, told nothing of what the reviews before it asked
// for, so it may object to what the author did because one of them asked, on
// another element or on none. Once its verdict is in, a reviewer is shown
// those fixes beside its findings: a finding that objects to one says so,
// with one fix that meets both (ADR 0152), and is a review item, so that no
// author is blocked by having listened (ADR 0159).

///|
/// The kind of the question which findings object to an earlier fix.
let reconciliation_kind : String = "tide-xcode.reconciliation"

///|
/// The kind of the reviewer's answer to it.
let reconciled_kind : String = "tide-xcode.reconciled"

///|
/// What the reviewer is told of a reconciliation, before its data.
let reconciliation_instructions : String =
  #|A reviewer judged the captures of an app, knowing nothing of the reviews before it. `findings` holds what it found, `asked` what those earlier reviews found on the same screens, each with the `fix` it asked for, which the author may have done since. For each of `findings`, say which one of its `candidates`, by number in `asked`, it objects to, if any. It objects to one when what it calls a fault is what that fix asked for, one of the ways it offered, or what doing it led to, so that an author who did the one and then the other would be led back near where they began, whatever element, state or guidance each names: a fix asked for a picture aligned to the words' leading edge, and the finding says the picture is packed against that edge. It does not when it asks for the same as the fix, still not done, nor when it only names another fault of the same screen that can be corrected with the fix left as done.
  #|
  #|For each that objects, give one `fix` in place of its own, that meets both: it corrects what the finding names and still what the earlier one named, concretely enough to be done without reading either. Never offer a way that brings back what either complained of. When no change meets both, the `fix` keeps what the earlier review asked for and says what is left as it is.
  #|
  #|In doubt, leave a finding out. Judge by the words given here; no image is needed. Answer one JSON object and nothing else: {"kind": "tide-xcode.reconciled", "version": 1, "reconciled": [{"finding": <its number in `findings`>, "asked": <the candidate's number>, "fix": "<the one fix that meets both>", "why": "<one line: what the earlier fix asked for, and what the finding says of it>"}]}, `reconciled` empty when none does.

///|
/// A finding of the verdict that objects to what an earlier review asked
/// for: its place in the verdict's findings, from 0, the fix that review
/// asked for, the one that meets both, and why, in the reviewer's words.
#derive(Eq, Debug, ToJson)
pub struct Reconciled {
  finding : Int32
  asked : String
  fix : String
  why : String
}

///|
/// The question which findings of a verdict object to an earlier fix: `text`
/// is its JSON as the reviewer reads it.
pub struct Reconciliation {
  text : String
  /// What the earlier reviews found, by its number.
  asked : Array[Judged]
  /// The candidates of each finding asked of, by its place in the verdict.
  candidates : Array[(Int32, Array[Int32])]
}

///|
/// The question to ask of `verdict`, given on the `captures` and design
/// `plan` of its request, when `last` is the record before it: each of its
/// own findings (`own_findings`), a warning or a review item, with what the
/// last two reviews found on the same screen and platform, in any state and
/// on any element, on a capture drawn anew since (`notes`). None when no
/// finding has such a candidate.
pub fn Reconciliation::new(
  verdict : Verdict,
  captures~ : Array[(String, String)],
  plan~ : String?,
  last~ : Record,
  restated~ : Array[Restated] = [],
  refuted~ : Array[Refuted] = [],
) -> Reconciliation? {
  let earlier = [..notes(Some(last), captures), ..last.notes]
  let own = own_findings(
    verdict,
    captures,
    plan,
    Some(last),
    restated~,
    refuted~,
  )
  let candidates = []
  let findings = []
  for o in own {
    let (n, finding) = o
    let of_it : Array[Int32] = []
    for i, j in earlier {
      if j.screen() == finding.screen() && j.platform() == finding.platform() {
        of_it.push(i)
      }
    }
    if !of_it.is_empty() {
      candidates.push((n, of_it))
      let json = numbered("finding", n, finding)
      json["candidates"] = ToJson::to_json(of_it)
      findings.push(Json::object(json))
    }
  }
  guard !findings.is_empty() else { return None }
  let asked = []
  for i, j in earlier {
    if candidates.iter().any(c => c.1.contains(i)) {
      asked.push(Json::object(numbered("asked", i, j)))
    }
  }
  let question : Json = {
    "kind": Json::string(reconciliation_kind),
    "version": 1,
    "instructions": Json::string(reconciliation_instructions),
    "asked": Json::array(asked),
    "findings": Json::array(findings),
  }
  Some({ text: question.stringify(), asked: earlier, candidates, })
}

///|
/// The reviewer's answer read, each finding with the earlier fix as the last
/// record holds it: refused when it pairs a finding with what is no
/// candidate of it, names one twice, or gives no fix.
pub fn Reconciliation::read(
  self : Reconciliation,
  json : Json,
) -> Array[Reconciled] raise @input.InputError {
  let o = @input.Obj::stamped(json, "the reconciled", reconciled_kind, 1, [
    "reconciled",
  ])
  guard o.get("reconciled") is Some(_) else {
    raise @input.BadInput("the reconciled lacks `reconciled`")
  }
  let answered : Array[Reconciled] = []
  for i, r in o.items("reconciled") {
    let path = "\{o.at("reconciled")}[\{i}]"
    let r = @input.Obj::new(r, path, ["finding", "asked", "fix", "why"])
    let finding = r.whole("finding")
    let asked = r.whole("asked")
    guard self.candidates.iter().any(c => c.0 == finding && c.1.contains(asked)) else {
      raise @input.BadInput(
        "\{path} pairs finding \{finding} with \{asked}, no candidate of it",
      )
    }
    guard !answered.iter().any(a => a.finding == finding) else {
      raise @input.BadInput("\{path} names finding \{finding} again")
    }
    let fix = r.string("fix")
    guard !fix.trim(chars=" \n").is_empty() else {
      raise @input.BadInput("\{path} gives no fix")
    }
    answered.push({
      finding,
      asked: self.asked[asked].fix,
      fix,
      why: r.string("why"),
    })
  }
  answered
}

///|
/// The verdict's finding `n` as the record lists it: one that `reconciled`
/// names is a review item that says what an earlier review asked for, with the
/// fix that meets both.
fn Judged::reconciled(
  self : Judged,
  n : Int32,
  reconciled : Array[Reconciled],
) -> Judged {
  match reconciled.iter().find_first(r => r.finding == n) {
    Some(r) =>
      {
        ..self,
        severity: Review,
        finding: "\{self.finding} This objects to what an earlier review asked for: «\{r.asked}» The fix here meets both.",
        fix: r.fix,
      }
    None => self
  }
}

///|
/// One reconciled finding of a record, at `path`.
fn reconciled(json : Json, path : String) -> Reconciled raise @input.InputError {
  let o = @input.Obj::new(json, path, ["finding", "asked", "fix", "why"])
  {
    finding: o.whole("finding"),
    asked: o.string("asked"),
    fix: o.string("fix"),
    why: o.string("why"),
  }
}
