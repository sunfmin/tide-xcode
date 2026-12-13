///|
test "an upgrade's scenarios are the most any one host replays, wherever it comes" {
  assert_eq(most_scenarios(([] : Array[(String, Array[Int32])])), 0)
  assert_eq(most_scenarios([("mac", [1, 2, 3]), ("ios", [1])]), 3)
  assert_eq(most_scenarios([("ios", [1]), ("mac", [1, 2, 3])]), 3)
}

///|
test "one host's measurement is its own; several are keyed by host, each miss naming it" {
  let mac : Json = { "over": ["scroll 20ms > 16ms"], "scenes": 2 }
  let ios : Json = { "over": ["open 300ms > 250ms"], "scenes": 3 }
  assert_eq(measurement([("mac", mac)]), (mac, ["scroll 20ms > 16ms"]))
  assert_eq(
    measurement([("mac", mac), ("ios", ios)]),
    (
      { "mac": mac, "ios": ios },
      ["mac host: scroll 20ms > 16ms", "ios host: open 300ms > 250ms"],
    ),
  )
  let read = Some(measurement([("mac", { "scenes": 2 })])) catch { _ => None }
  assert_eq(read, None)
}
