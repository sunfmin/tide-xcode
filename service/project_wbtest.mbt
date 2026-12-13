///|
test "an upgrade's scenarios are the most any one host replays, wherever it comes" {
  assert_eq(most_scenarios(([] : Array[(String, Array[Int32])])), 0)
  assert_eq(most_scenarios([("mac", [1, 2, 3]), ("ios", [1])]), 3)
  assert_eq(most_scenarios([("ios", [1]), ("mac", [1, 2, 3])]), 3)
}

///|
/// The measurement fixtures/wire holds, its misses `over`.
async fn measured(over : Array[String]) -> @hostwire.Measurement {
  let root = if @fs.exists("fixtures/wire") { "." } else { ".." }
  let m : @hostwire.Measurement = @hostwire.read(
    @fs.read_text("\{root}/fixtures/wire/measurement.json"),
    "the measurement",
  )
  { ..m, over, }
}

///|
async test "one host's measurement is its own; several are keyed by host, each miss naming it" {
  let mac = measured(["scroll 20ms > 16ms"])
  let ios = measured(["open 300ms > 250ms"])
  assert_eq(
    measurement([("mac", mac)]),
    (ToJson::to_json(mac), ["scroll 20ms > 16ms"]),
  )
  assert_eq(
    measurement([("mac", mac), ("ios", ios)]),
    (
      { "mac": ToJson::to_json(mac), "ios": ToJson::to_json(ios) },
      ["mac host: scroll 20ms > 16ms", "ios host: open 300ms > 250ms"],
    ),
  )
}
