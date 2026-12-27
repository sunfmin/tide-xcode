///|
test "the verbs and flags parse; anything else is usage" {
  assert_eq(parse(["next"]), Some(("next", {})))
  assert_eq(
    parse(["next", "--record", "/r"]),
    Some(("next", { "record": "/r" })),
  )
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
