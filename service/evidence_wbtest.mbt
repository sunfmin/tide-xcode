///|
async test "evidence keeps the Mac's captures when the iOS host captures nothing, and names iOS failed with its cause" {
  let root = @fs.tmpdir(prefix="tide-xcode-evidence-failed")
  let dir = "\{root}/Todo"
  let created = handle(
    New(dir~, options={
      name: "Todo",
      bundle_id: "com.example.todo",
      summary: "",
      platforms: ["iOS", "macOS"],
      locales: ["en"],
      editions: ["main"],
    }),
  )
  assert_true(
    created.exit_code().get() == 0,
    msg=ToJson::to_json(created).stringify(),
  )
  let m = see(dir).manifest
  let system = design_system(at(dir, @project.design_system_path))
  guard @project.evidence_variants(m, system)
    .iter()
    .find_first(v => v.0.platform == MacOS)
    is Some((_, mac)) else {
    fail("no Mac variant")
  }
  // What the macOS host writes of its one capture, at the sources' revision.
  let capture : @hostwire.Capture = {
    path: "\{root}/mac.png",
    sha256: "ab12",
    width: 800,
    height: 600,
    scale: 2,
    session: "s",
    scenario: "list-loaded",
    screen: "list",
    variant: mac.id,
    platform: "Mac",
    host: "macOS",
    presentation: { focus: None, scroll: None, },
    revision: source_revision(dir),
    semantics: [],
    elements: Some([
      {
        id: "add",
        role: "button",
        label: Some("Add"),
        text: None,
        frame: [10, 10, 80, 32],
        enabled: true,
        prominent: false,
        heading: false,
        part: false,
        background: None,
      },
    ]),
    approximations: [],
    runtime: None,
    undrawn: None,
  }
  let drawn : @hostwire.CapturesManifest = {
    host_build: None,
    prototype: "Todo",
    revision: source_revision(dir),
    host: "macOS",
    captures: [capture],
    uncovered: [],
    failing: {},
    crashed: None,
  }
  @fs.write_text("\{root}/mac.json", ToJson::to_json(drawn).stringify())
  // A host in the built one's place: the iOS one fails with an error, as
  // an app that never got a window does; the macOS one writes its manifest
  // where `--out` names.
  let host = "\{root}/host"
  @fs.write_text(
    host,
    "#!/bin/sh\ncase \"$*\" in *'--platform iOS'*) echo 'error: the iOS host app got no window'; exit 1;; esac\nwhile [ $# -gt 0 ]; do if [ \"$1\" = --out ]; then out=$2; fi; shift; done\nmkdir -p \"$out\" && cp '\{root}/mac.json' \"$out/manifest.json\"\n",
  )
  @process.run("chmod", ["+x", host]) |> ignore
  stand_in(host)
  defer stand_down()
  let answer = ToJson::to_json(handle(Evidence(dir~)))
  guard answer is Object(a) &&
    a.get("captures") is Some(Number(1.0, ..)) &&
    a.get("failed") is Some([{ "platform": "iOS", "why": String(why), .. }]) &&
    a.get("evidence") is Some(String(path)) else {
    fail("no evidence: \{answer.stringify()}")
  }
  assert_true(
    why.contains("the iOS host captured nothing") &&
    why.contains("the iOS host app got no window") &&
    why.contains("evidence-iOS.log"),
    msg=why,
  )
  // The evidence written names it too, beside the Mac's capture.
  let written = @review.Evidence::read(
    @json.parse(@fs.read_text(path)),
    "the evidence",
  )
  assert_eq(written.captures().map(c => c.variant.platform), [MacOS])
  assert_eq(written.failed.map(f => (f.platform, f.host)), [(IOS, "iOS")])
  // With no host drawing, there is no evidence: refused, as before.
  @fs.write_text(host, "#!/bin/sh\necho 'error: nothing'\nexit 1\n")
  let none = ToJson::to_json(handle(Evidence(dir~)))
  assert_true(none.stringify().contains("build_failed"), msg=none.stringify())
  @fs.remove(root, recursive=true)
}

///|
async test "a run that draws nothing leaves the last good evidence and every capture byte for byte, and says it is kept" {
  let root = @fs.tmpdir(prefix="tide-xcode-evidence-kept")
  let dir = "\{root}/Todo"
  let created = handle(
    New(dir~, options={
      name: "Todo",
      bundle_id: "com.example.todo",
      summary: "",
      platforms: ["iOS", "macOS"],
      locales: ["en"],
      editions: ["main"],
    }),
  )
  assert_true(
    created.exit_code().get() == 0,
    msg=ToJson::to_json(created).stringify(),
  )
  let m = see(dir).manifest
  let system = design_system(at(dir, @project.design_system_path))
  guard @project.evidence_variants(m, system)
    .iter()
    .find_first(v => v.0.platform == MacOS)
    is Some((_, mac)) else {
    fail("no Mac variant")
  }
  let out = at(dir, @project.evidence_dir)
  let image = "\{out}/macOS/list-loaded/\{mac.id}.png"
  let drawn : @hostwire.CapturesManifest = {
    host_build: None,
    prototype: "Todo",
    revision: source_revision(dir),
    host: "macOS",
    captures: [
      {
        path: image,
        sha256: "ab12",
        width: 800,
        height: 600,
        scale: 2,
        session: "s",
        scenario: "list-loaded",
        screen: "list",
        variant: mac.id,
        platform: "Mac",
        host: "macOS",
        presentation: { focus: None, scroll: None, },
        revision: source_revision(dir),
        semantics: [],
        elements: Some([]),
        approximations: [],
        runtime: None,
        undrawn: None,
      },
    ],
    uncovered: [],
    failing: {},
    crashed: None,
  }
  @fs.write_text("\{root}/mac.json", ToJson::to_json(drawn).stringify())
  // The macOS host draws its capture; the iOS one fails, as in the trial.
  let host = "\{root}/host"
  let draws = "#!/bin/sh\ncase \"$*\" in *'--platform iOS'*) echo 'error: the iOS host app got no window'; exit 1;; esac\nwhile [ $# -gt 0 ]; do if [ \"$1\" = --out ]; then out=$2; fi; shift; done\nmkdir -p \"$out/list-loaded\" && cp '\{root}/mac.json' \"$out/manifest.json\" && printf 'mac' > '\{image}'\n"
  @fs.write_text(host, draws)
  @process.run("chmod", ["+x", host]) |> ignore
  stand_in(host)
  defer stand_down()
  let good = ToJson::to_json(handle(Evidence(dir~))).stringify()
  assert_true(good.contains("\"captures\":1"), msg=good)
  // The iOS captures of an earlier good run, as PlantCare's 56 were.
  put("\{out}/iOS/list-loaded/phone.png", "ios")
  let before = snapshot(out)
  // No host draws: refused, and the evidence before it stays as it was.
  @fs.write_text(
    host, "#!/bin/sh\necho 'error: the iOS host app got no window'\nexit 1\n",
  )
  let none = ToJson::to_json(handle(Evidence(dir~))).stringify()
  assert_true(none.contains("build_failed"), msg=none)
  assert_true(
    none.contains(
      "the previous evidence, of revision `\{source_revision(dir)}` written ",
    ) &&
    none.contains("UTC, is kept at \{out}"),
    msg=none,
  )
  assert_eq(snapshot(out), before)
  // The iOS host alone fails: the Mac's evidence is new, the iOS captures
  // before it are kept.
  @fs.write_text(host, draws)
  let mac_only = ToJson::to_json(handle(Evidence(dir~))).stringify()
  assert_true(mac_only.contains("\"captures\":1"), msg=mac_only)
  assert_eq(@fs.read_text("\{out}/iOS/list-loaded/phone.png"), "ios")
  assert_false(@fs.exists("\{out}.kept"))
  @fs.remove(root, recursive=true)
}

///|
/// Every file under `dir`, each with its bytes, in order.
async fn snapshot(dir : String) -> Array[(String, Bytes)] {
  let files = []
  @fs.walk(dir, (path, names) => {
    for name in names {
      let file = "\{path}/\{name}"
      if @fs.kind(file) == Regular {
        files.push((file, @fs.read_binary(file)))
      }
    }
  })
  files.sort_by((a, b) => a.0.compare(b.0))
  files
}
