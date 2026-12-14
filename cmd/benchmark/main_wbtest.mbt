///|
test "a capture's id is review's" {
  let capture : Json = {
    "screen": "list",
    "state": "list-loaded",
    "variant": {
      "platform": "iOS",
      "size": "393x852",
      "appearance": "dark",
      "locale": "ja",
      "text_size": "accessibility3",
    },
  }
  assert_eq(
    capture_id(capture),
    Some("list/list-loaded@iOS,393x852,dark,ja,accessibility3"),
  )
  assert_eq(capture_id({ "screen": "list" }), None)
}

///|
test "the verbs and flags parse; anything else is usage" {
  assert_eq(parse(["next"]), Some(("next", {})))
  assert_eq(
    parse(["run", "--record", "/r", "--tool", "/t"]),
    Some(("run", { "record": "/r", "tool": "/t" })),
  )
  assert_eq(parse(["run", "--record"]), None)
  assert_eq(parse(["run", "--other", "x"]), None)
  assert_eq(parse(["measure"]), None)
  assert_eq(parse([]), None)
}
