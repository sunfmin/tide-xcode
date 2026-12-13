///|
/// The code of the refusal `answer` reads to, if it is one.
fn refused(answer : Json) -> @core.Refusal? {
  match refusal(answer, edition="free", dir="/p", project="Todo") {
    Some(Refused(faults~, ..)) => Some(faults[0].code)
    _ => None
  }
}

///|
test "a screenshots answer is refused without captures, with an unknown scenario or an uncovered shot" {
  assert_eq(refused({ "captures": [] }), None)
  assert_eq(refused({ "captures": [], "uncovered": [] }), None)
  assert_eq(refused({ "unknown": [] }), Some(BuildFailed))
  assert_eq(
    refused({ "captures": [], "unknown": ["empty"], "declared": ["full"] }),
    Some(BadProject),
  )
  assert_eq(
    refused({
      "captures": [],
      "uncovered": [
        { "variant": "ipad", "platform": "ios", "reason": "the mac host" },
      ],
    }),
    Some(BuildFailed),
  )
}
