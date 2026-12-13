///|
/// The screenshots answer fixtures/wire holds, with `unknown` and
/// `uncovered`.
async fn taken(
  unknown : Array[String],
  uncovered : Array[@hostwire.Refused],
) -> @hostwire.ScreenshotsTaken {
  let root = if @fs.exists("fixtures/wire") { "." } else { ".." }
  let t : @hostwire.ScreenshotsTaken = @hostwire.read(
    @fs.read_text("\{root}/fixtures/wire/screenshots.json"),
    "the host's answer",
  )
  { ..t, unknown, declared: ["full"], uncovered, }
}

///|
/// The code of the refusal `answer` reads to, if it is one.
fn refused(answer : @hostwire.ScreenshotsTaken) -> @core.Refusal? {
  match refusal(answer, edition="free", project="Todo") {
    Some(Refused(faults~, ..)) => Some(faults[0].code)
    _ => None
  }
}

///|
async test "a screenshots answer is refused with an unknown scenario or an uncovered shot" {
  assert_eq(refused(taken([], [])), None)
  assert_eq(refused(taken(["empty"], [])), Some(BadProject))
  assert_eq(
    refused(
      taken([], [
        { path: "ipad/home.png", reason: "only the iOS host draws iPad", },
      ]),
    ),
    Some(BuildFailed),
  )
}
