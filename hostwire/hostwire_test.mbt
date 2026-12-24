// fixtures/wire/ is what runtime/Tests/TideHostTests/WireFixtureTests.swift
// encodes from Wire.swift's types: each is read here into hostwire's and
// written back, the same JSON, so a field one side has and the other lacks
// fails one of the two tests.

///|
/// The fixtures' directory, from the package's directory or the module's.
async fn fixtures() -> String {
  if @fs.exists("fixtures/wire") {
    "fixtures/wire"
  } else {
    "../fixtures/wire"
  }
}

///|
/// The fixture `name` read as `T`: `hostwire.read` refuses it unless `T`
/// writes it back, every field of it.
async fn[T : @json.FromJson + ToJson] round_trip(name : String) -> T {
  let path = "\{fixtures()}/\{name}"
  guard @fs.exists(path) else {
    fail(
      "\{path} is missing: runtime/Tests/TideHostTests/WireFixtureTests.swift writes it",
    )
  }
  @hostwire.read(@fs.read_text(path), name)
}

///|
async test "every hostwire.Command has its fixture, and each reads back as the host wrote it" {
  for name in @hostwire.command_names {
    let asked : @hostwire.Asked = round_trip("command-\{name}.json")
    assert_eq(asked.command.name(), name)
  }
}

///|
async test "every command the host has a fixture of is a hostwire.Command" {
  for file in @fs.readdir(fixtures()) {
    if file.has_prefix("command-") && file.has_suffix(".json") {
      let name = file["command-".length():file.length() - ".json".length()].to_owned()
      assert_true(
        @hostwire.command_names.contains(name),
        msg="the host has the command `\{name}` (fixtures/wire/\{file}), and hostwire has none",
      )
    }
  }
}

///|
async test "the host's reply, catalog and files read back as the host wrote them" {
  let reply : @hostwire.Reply = round_trip("reply.json")
  assert_eq(reply.refusal, Some(NotInteractable))
  let catalog : @hostwire.Catalog = round_trip("catalog.json")
  assert_true(catalog.scenarios[0].expect.length() == 4)
  let manifest : @hostwire.CapturesManifest = round_trip("captures.json")
  assert_eq(manifest.captures[0].runtime, reply.runtime)
  let _ : @hostwire.ReplayRecord = round_trip("replay.json")
  let measured : @hostwire.Measurement = round_trip("measurement.json")
  assert_true(measured.over.length() == 1)
  let _ : @hostwire.ScreenshotsTaken = round_trip("screenshots.json")
  let _ : @hostwire.ScreenshotsPlan = round_trip("screenshots-plan.json")
  let fault : @hostwire.ModuleFault = round_trip("module-fault.json")
  assert_eq(
    @hostwire.module_fault("building\n\{ToJson::to_json(fault).stringify()}\n"),
    Some(fault),
  )
  // A fault whose `host` is no range of two is none it can tell.
  let rangeless = { ..fault, host: [2], }
  assert_eq(
    @hostwire.module_fault(ToJson::to_json(rangeless).stringify()),
    None,
  )
  let mark : @hostwire.Mark = round_trip("mark.json")
  assert_eq(mark.of, Some("iPhone"))
  assert_true(mark.crash is Some(_))
  assert_eq(@hostwire.module_fault("error: x\n{\"error\":\"y\"}"), None)
}

///|
test "a file the host did not write is refused naming where" {
  let refused = try {
    let _ : @hostwire.Measurement = @hostwire.read("{}", "the measurement")
    ""
  } catch {
    e => e.message()
  }
  assert_true(refused.has_prefix("the measurement is not what"), msg=refused)
}

///|
/// The files that spell a field of the host's output and read none of it:
/// tide-xcode's own stamped kinds, `tide-xcode.evidence` and
/// `tide-xcode.screenshots`.
let own_formats : Array[String] = [
  "review/evidence.mbt", "project/screenshots.mbt",
]

///|
async test "no package but hostwire reads a field of what the host writes" {
  let root = if @fs.exists("fixtures/wire") { "." } else { ".." }
  let found = []
  @fs.walk(root, (dir, names) => {
    let rel = if dir == root { "" } else { dir[root.length() + 1:].to_owned() }
    for name in names {
      let path = if rel == "" { name } else { "\{rel}/\{name}" }
      guard name.has_suffix(".mbt") &&
        !name.has_suffix("_test.mbt") &&
        !name.has_suffix("_wbtest.mbt") &&
        !path.has_prefix("hostwire/") &&
        !path.has_prefix("cmd/main/") &&
        !path.has_prefix("_build/") &&
        !path.has_prefix(".") &&
        path != "project/template.mbt" &&
        !own_formats.contains(path) else {
        continue
      }
      let text = @fs.read_text("\{root}/\{path}")
      for field in ["\"sha256\"", "\"elements\""] {
        if text.contains(field) {
          found.push("\{path} spells \{field}")
        }
      }
    }
  })
  assert_eq(found, [])
}
