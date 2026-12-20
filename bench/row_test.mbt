///|
/// A finding of `rule` under `key`, as `review request` answers it.
fn finding(key : String, rule : String, severity : String) -> Json {
  {
    "key": Json::string(key),
    "rule": Json::string(rule),
    "severity": Json::string(severity),
  }
}

///|
test "a row reads what evidence, review request and review check answered" {
  let evidence : Json = {
    "captures": 58,
    "uncovered": [{ "state": "add-item", "host": "iOS", "why": "crashed" }],
    "failed": [{ "platform": "iPadOS", "host": "iOS", "why": "no window" }],
    "steps": [],
  }
  let request : Json = {
    "findings": [
      finding("coverage:List/empty", "coverage", "error"),
      finding("mac_sizing:List/many#row", "mac_sizing", "warning"),
      finding("mac_sizing:List/many#done", "mac_sizing", "warning"),
      finding("label:List/many#add", "label", "error"),
    ],
  }
  let check : Json = { "status": "blocked", "blocking": ["1 open warning(s)"] }
  let row = @bench.Row::read(
    project="pantry",
    version="v1",
    commit="c1",
    seconds={ "check": 1.0 },
    evidence~,
    request~,
    check~,
    truths=[
      "coverage:List/empty", "mac_sizing:List/many#row", "label:List/many#add",
    ],
    pixels={},
  )
  assert_eq(row.captures, 58)
  assert_eq(row.crashes, ["add-item"])
  assert_eq(row.failed, ["iPadOS"])
  assert_eq(row.uncovered, ["coverage:List/empty"])
  let counts : Map[String, @bench.Count] = {
    "coverage": { errors: 1, warnings: 0, },
    "mac_sizing": { errors: 0, warnings: 2, },
    "label": { errors: 1, warnings: 0, },
  }
  assert_eq(row.findings, counts)
  assert_eq(row.false_positives, ["mac_sizing:List/many#done"])
  assert_eq(row.review, "blocked")
  assert_eq(row.blocking, ["1 open warning(s)"])
}

///|
test "a refused review check is its refusal's code" {
  let row = @bench.Row::read(
    project="pantry",
    version="v1",
    commit="c1",
    seconds={},
    evidence={ "captures": 1 },
    request={ "findings": [] },
    check={
      "error": "no review",
      "faults": [{ "code": "reviewer_unavailable", "message": "m", "fix": "f" }],
    },
    truths=[],
    pixels={},
  )
  assert_eq(row.review, "reviewer_unavailable")
  assert_eq(row.blocking, ["no review"])
}

///|
test "each host's longest step of evidence is timed under its platform, the steps run at once" {
  let steps : Json = [
    {
      "command": "/x/tide-host captures --package /p --targets iOS,macOS --platform iOS --variants v",
      "seconds": 60.5,
    },
    { "command": "/x/tide-host captures --platform iOS", "seconds": 30.0 },
    { "command": "/x/tide-host captures --platform macOS", "seconds": 40.0 },
  ]
  assert_eq(@bench.evidence_seconds({ "steps": steps }, 105.0), {
    "evidence iOS": 60.5,
    "evidence macOS": 40.0,
    "evidence rest": 44.5,
  })
  // A refusal times no host: the whole run is the rest.
  assert_eq(@bench.evidence_seconds({ "error": "e" }, 3.0), {
    "evidence rest": 3.0,
  })
}
