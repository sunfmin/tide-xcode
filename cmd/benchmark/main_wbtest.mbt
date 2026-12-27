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
