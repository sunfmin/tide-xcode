///|
test "every request reads back from its JSON" {
  let change : @core.Change = {
    evidence: "e.json",
    base: Some("b.json"),
    system: "s.json",
    revision: "abc",
    critiques: Some("c.json"),
  }
  let requests : Array[@core.Request] = [
    Doctor,
    Guidance(
      platform=Some(MacOS),
      kind=Some(ReviewRequirement),
      how=None,
      group=Some("无障碍"),
      topic=None,
      ids=["AD-075"],
    ),
    Tokens(verb=Swift, system="s.json"),
    Review(Ask({ ..change, base: None, })),
    Review(Run(request="-", last=None)),
    Review(Check(change, record=Some("r.json"), explanations=None)),
    Review(Run(request="r.json", last=Some("l.json"))),
    Reviewer,
    Check(dir="Todo", no_build=false),
    Check(dir="Todo", no_build=true),
    Starts(dir="Todo"),
    Reconsider(dir="Todo"),
    Clean(dir="Todo"),
    Evidence(dir="Todo", platforms=[]),
    Evidence(dir="Todo", platforms=[MacOS, IPadOS]),
    Draft(dir="Todo", platforms=[IOS], scenarios=["detail"], variants=[
      "iOS,393x852,light,en,large",
    ]),
    Live(dir="Todo", unbind=true),
    LiveOff(dir="Todo"),
    LiveList,
    Service(Install),
    Webdriver(
      port=0,
      tide_host="",
      package_dir=Some("Todo"),
      product=None,
      idle=600,
      platform=IOS,
      pool=Live,
      parent=7,
    ),
    Measure(dir="Todo", samples=5),
    Release(verb=Rehearse, dir="Todo"),
    Version(dir="Todo", bump=Some(Minor), to=None, dry_run=true, replay=false),
    Version(dir="Todo", bump=None, to=Some("2.0"), dry_run=false, replay=true),
    Upgrade(dir="Todo", verb=Apply(dry_run=false, resolved=["a"], replay=true)),
  ]
  for request in requests {
    assert_eq(round_trip(request), request)
  }
  assert_eq(
    ToJson::to_json(requests[4]).stringify(),
    "{\"command\":\"review\",\"verb\":\"run\",\"request\":\"-\",\"last\":null}",
  )
}

///|
test "a check blocked by an error exits 20, a passing one 0" {
  let error = @design.Finding::new(
    "token_contrast",
    Error,
    at="contrast.a/b@dark",
    message="m",
    fix="f",
    guidance=["AD-075"],
  )
  let warning = @design.Finding::new(
    "token_weight",
    Warning,
    at="typography.body",
    message="m",
    fix="f",
    guidance=["AD-027"],
  )
  assert_eq(@core.Answer::tokens([warning, error]).exit_code().get(), 20)
  assert_eq(@core.Answer::tokens([warning]).exit_code().get(), 0)
  assert_eq(@core.blocked_exit().get(), 20)
  assert_eq(@core.Answer::refuse(StaleEvidence, "m", "f").exit_code().get(), 8)
}

///|
test "a hosted run exits with the host's code, 1 for a code no exit can carry" {
  let hosted = (code : Int32) => {
    @core.Answer::Hosted(argv=["tide-host"], code~).exit_code().get()
  }
  assert_eq(hosted(0), 0)
  assert_eq(hosted(7), 7)
  assert_eq(hosted(125), 125)
  assert_eq(hosted(126), 1)
  assert_eq(hosted(255), 1)
  assert_eq(hosted(-6), 1)
}
