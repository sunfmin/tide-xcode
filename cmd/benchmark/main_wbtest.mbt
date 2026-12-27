///|
test "the verbs and flags parse; anything else is usage" {
  assert_eq(parse(["next"]), Some(("next", {})))
  for
    args in [
      ["next", "--plan", "--record", "/r"],
      ["next", "--record", "/r", "--plan"],
    ] {
    assert_eq(parse(args), Some(("next", { "record": "/r", "plan": "" })))
  }
  assert_eq(parse(["run", "--plan"]), None)
  assert_eq(parse(["calibrate", "--plan"]), None)
  assert_eq(parse(["next", "--plan", "--plan"]), None)
  assert_eq(parse(["next", "--record", "--plan"]), None)
  assert_eq(
    parse(["run", "--record", "/r", "--tool", "/t"]),
    Some(("run", { "record": "/r", "tool": "/t" })),
  )
  assert_eq(
    parse(["calibrate", "--set", "/s"]),
    Some(("calibrate", { "set": "/s" })),
  )
  assert_eq(parse(["run", "--record"]), None)
  assert_eq(parse(["run", "--other", "x"]), None)
  assert_eq(parse(["measure"]), None)
  assert_eq(parse([]), None)
}

///|
async test "a plan prints each regression once, with distinct names even for two slower steps" {
  let task = fn(summary : String) -> Json {
    {
      "kind": "bench-slower",
      "files": ["bench/pantry"],
      "summary": Json::string(summary),
      "steps": "Read bench/README.md and fix this regression.",
      "accept": "the step takes under 10 s.",
    }
  }
  assert_eq(plan({ "tasks": [] }), "")
  let text = plan({ "tasks": [task("check"), task("evidence\n=== diagnostic")] })
  assert_eq(
    text,
    [
      "=== bench-slower-1", "files: bench/pantry", "kind: bench-slower", "", "check",
      "", "Read bench/README.md and fix this regression.", "", "Done when the step takes under 10 s.",
      "", "=== bench-slower-2", "files: bench/pantry", "kind: bench-slower", "",
      "evidence", "> === diagnostic", "", "Read bench/README.md and fix this regression.",
      "", "Done when the step takes under 10 s.", "",
    ].join("\n"),
  )
}
