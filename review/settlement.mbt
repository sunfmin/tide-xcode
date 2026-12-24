// Reviewers side by side may give one fault two severities, and the sterner
// would block the change by which part it saw. Once their findings are
// joined, a reviewer is shown what each said of such a fault and asked which
// severity the test they were all told gives it (ADR 0140).

///|
/// The kind of the question which severity a fault has.
let settlement_kind : String = "tide-xcode.settlement"

///|
/// The kind of the reviewer's answer to it.
let settled_kind : String = "tide-xcode.settled"

///|
/// What the reviewer is told of a settlement, before its data.
let settlement_instructions : String =
  #|Several reviewers, side by side, each judged a share of one app's captures, none knowing of the others. Each of `faults` is one fault that two or more of them named, and they gave it different severities, some a `warning` and some a `review`: `findings` holds what each said. Give each fault the one severity it has. `told` is what the reviewers were told: the severity follows from it, by its test of what is a `warning` and what is a `review`, or by the paragraph that names the severity of just such a finding, and never from how many reviewers named the fault or how much it matters. `guidance` holds the entries the findings cite. Judge the fault its findings share, by what they read off the captures: one finding that adds a point the others lack does not decide it, unless `told` makes that point a `warning` by itself, as a text measured under its contrast is. Judge by the words given here; no image is needed. Answer one JSON object and nothing else, not the verdict `told` asks for: {"kind": "tide-xcode.settled", "version": 1, "settled": [{"fault": <its number in `faults`>, "severity": "warning" | "review", "why": "<one line: what the entry names and what is read off the capture, or what someone has to weigh>"}]}, each of `faults` once.

///|
/// The severity a part gave the verdict's finding at this place, from 0.
#derive(Eq, Debug, ToJson)
pub struct Gave {
  finding : Int32
  severity : @design.Severity
}

///|
/// A fault the parts of a verdict weighed differently: what each gave it,
/// the severity it has, and why, in the reviewer's words.
#derive(Eq, Debug, ToJson)
pub struct Settled {
  gave : FixedArray[Gave]
  severity : @design.Severity
  why : String
}

///|
/// The question which severity each fault weighed differently has: `text` is
/// its JSON as the reviewer reads it.
pub struct Settlement {
  text : String
  /// Each fault asked of, by its number: its findings, each with its place
  /// in the verdict.
  faults : Array[Array[(Int32, Judged)]]
}

///|
/// The question to ask of `verdict`, joined of the parts several reviewers
/// answered on `request`, the review request's JSON: each fault, its
/// findings those the record will list under one key by `joined`, that some
/// gave as a warning and some as a review item. What each gave is left out,
/// so that none is followed. None when there is no such fault.
pub fn Settlement::new(
  verdict : Verdict,
  request : Json,
  captures~ : Array[(String, String)],
  last? : Record,
  restated~ : Array[Restated] = [],
  joined~ : Array[Restated] = [],
  refuted~ : Array[Refuted] = [],
) -> Settlement? {
  let by_key : Map[String, Array[(Int32, Judged)]] = Map([])
  for
    o in own_findings(
      verdict,
      captures,
      plan_of(request),
      last,
      restated~,
      refuted~,
    ) {
    let key = verdict.findings[first_said(o.0, joined)].key()
    by_key.get_or_init(key, () => []).push(o)
  }
  let faults = by_key
    .values()
    .filter(all => {
      all.iter().any(o => o.1.severity == Warning) &&
      all.iter().any(o => o.1.severity == Review)
    })
    .collect()
  guard !faults.is_empty() && request is Object(fields) else { return None }
  let cited = (entry : Json) => {
    entry is Object({ "id": String(id), .. }) &&
    faults.iter().any(all => all.iter().any(o => o.1.guidance.contains(id)))
  }
  let question : Json = {
    "kind": Json::string(settlement_kind),
    "version": 1,
    "instructions": Json::string(settlement_instructions),
    "told": fields.get("instructions").unwrap_or(Json::null()),
    "guidance": match fields.get("guidance") {
      Some(Array(entries)) => Json::array(entries.filter(cited))
      _ => []
    },
    "faults": Json::array(
      faults.mapi((n, all) => {
        "fault": Json::number(n.to_double()),
        "findings": Json::array(
          all.map(o => Json::object(numbered("finding", o.0, o.1))),
        ),
      }),
    ),
  }
  Some({ text: question.stringify(), faults, })
}

///|
/// The reviewer's answer read, each fault with what its parts gave it, as
/// the verdict holds that: refused when it names a fault it was not asked
/// of, one twice, or leaves one out.
pub fn Settlement::read(
  self : Settlement,
  json : Json,
) -> Array[Settled] raise @input.InputError {
  let o = @input.Obj::stamped(json, "the settled", settled_kind, 1, ["settled"])
  let answered : Map[Int32, Settled] = Map([])
  for i, s in o.items("settled") {
    let path = "\{o.at("settled")}[\{i}]"
    let s = @input.Obj::new(s, path, ["fault", "severity", "why"])
    let n = s.whole("fault")
    guard self.faults.get(n) is Some(all) else {
      raise @input.BadInput("\{path} names fault \{n}, none asked of")
    }
    guard !answered.contains(n) else {
      raise @input.BadInput("\{path} names fault \{n} again")
    }
    answered[n] = {
      gave: FixedArray::from_array(
        all.map(o => { finding: o.0, severity: o.1.severity, }),
      ),
      severity: reviewer_severity(s, path),
      why: s.string("why"),
    }
  }
  guard answered.length() == self.faults.length() else {
    raise @input.BadInput(
      "the settled holds \{answered.length()} of the \{self.faults.length()} faults asked of",
    )
  }
  answered.values().collect()
}

///|
/// Whether `settled` finds the fault of the verdict's finding `n` a review
/// item. One found a warning needs nothing: its entry is one already, by the
/// finding that gave it as one.
fn settled_as_review(settled : Array[Settled], n : Int32) -> Bool {
  settled
  .iter()
  .any(s => s.severity == Review && s.gave.iter().any(g => g.finding == n))
}

///|
/// One settled fault of a record, at `path`.
fn settled(json : Json, path : String) -> Settled raise @input.InputError {
  let o = @input.Obj::new(json, path, ["gave", "severity", "why"])
  let gave = o
    .items("gave")
    .mapi((i, g) => {
      let path = "\{path}.gave[\{i}]"
      let g = @input.Obj::new(g, path, ["finding", "severity"])
      { finding: g.whole("finding"), severity: reviewer_severity(g, path), }
    })
  {
    gave: FixedArray::from_array(gave),
    severity: reviewer_severity(o, path),
    why: o.string("why"),
  }
}
