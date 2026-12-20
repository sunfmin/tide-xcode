///|
/// `value` written as JSON, then read back.
fn[T : ToJson + @json.FromJson] round_trip(value : T) -> T raise {
  @json.from_json(@json.parse(ToJson::to_json(value).stringify()))
}

///|
test "a request is its command under `command`" {
  let doctor = @core.Request::Doctor
  assert_eq(ToJson::to_json(doctor).stringify(), "{\"command\":\"doctor\"}")
  assert_eq(round_trip(doctor), doctor)
}

///|
test "an answer is its fields alone, and reads back" {
  let found = @core.Answer::Doctor(
    findings=[{ finding: "f", fix: "x", }],
    reviewer=Some("r"),
  )
  assert_eq(
    ToJson::to_json(found).stringify(),
    "{\"reviewer\":\"r\",\"findings\":[{\"finding\":\"f\",\"fix\":\"x\"}]}",
  )
  assert_eq(round_trip(found), found)
  let refused = @core.Answer::usage("no command `x`")
  assert_eq(
    ToJson::to_json(refused).stringify(),
    "{\"error\":\"no command `x`\",\"faults\":[{\"code\":\"usage\",\"message\":\"no command `x`\",\"fix\":\"run `tide-xcode --help`, then the command with what it takes\"}]}",
  )
  assert_eq(round_trip(refused), refused)
}

///|
test "a refusal exits with its code, an answer 0" {
  assert_eq(@core.Answer::usage("x").exit_code().get(), 2)
  assert_eq(
    @core.Answer::Doctor(findings=[], reviewer=None).exit_code().get(),
    0,
  )
}

///|
/// A variant with an optional field, its JSON written as `Request` and
/// `Answer` write theirs: by `@help.nullable` and
/// `@core.optional_from`.
#derive(Eq, Debug)
enum Shape {
  Add(text~ : String, id~ : Int32?)
}

///|
impl ToJson for Shape with fn to_json(self) {
  match self {
    Add(text~, id~) =>
      { "text": ToJson::to_json(text), "id": @help.nullable(id) }
  }
}

///|
impl @json.FromJson for Shape with fn from_json(json, path) {
  guard json is Object(object) && object.get("text") is Some(String(text)) else {
    raise path.error("an add is `{\"text\", \"id\"}`")
  }
  Add(text~, id=@core.optional_from(object.get("id"), path))
}

///|
test "an optional field is its value or null, never MoonBit's array" {
  let set = Shape::Add(text="t", id=Some(4))
  assert_eq(ToJson::to_json(set).stringify(), "{\"text\":\"t\",\"id\":4}")
  assert_eq(round_trip(set), set)
  let unset = Shape::Add(text="t", id=None)
  assert_eq(ToJson::to_json(unset).stringify(), "{\"text\":\"t\",\"id\":null}")
  assert_eq(round_trip(unset), unset)
}

///|
test "a refused evidence run names the evidence it keeps, with its revision and UTC time" {
  let refused = @core.Answer::refuse(
    BuildFailed,
    "the iOS host captured nothing",
    "fix",
  )
  let kept = refused.keeping("/p/evidence", "r1", 1797223800L)
  let note = "; the previous evidence, of revision `r1` written 2026-12-14 04:50 UTC, is kept at /p/evidence"
  guard kept is Refused(error~, faults~) else { fail("not refused") }
  assert_eq(error, "the iOS host captured nothing\{note}")
  assert_eq(faults[0].message, "the iOS host captured nothing\{note}")
  assert_eq(kept.exit_code().get(), refused.exit_code().get())
  guard @core.Answer::refuse(BuildFailed, "x", "y").keeping(
      "p", "r", 951782400L,
    )
    is Refused(error~, ..) else {
    fail("not refused")
  }
  assert_true(error.contains("2000-02-29 00:00 UTC"), msg=error)
}

///|
test "a command's usage refusal points at that command's help" {
  guard @core.Answer::usage("x", command="new") is Refused(faults~, ..) else {
    fail("not refused")
  }
  assert_eq(
    faults[0].fix,
    "run `tide-xcode new --help`, then the command with what it takes",
  )
}
