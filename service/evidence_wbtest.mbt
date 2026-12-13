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
        background: None,
      },
    ]),
    approximations: [],
    runtime: None,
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
  recorder.val = Some(host)
  defer {
    recorder.val = None
  }
  let answer = ToJson::to_json(handle(Evidence(dir~)))
  guard answer is Object(a) &&
    a.get("captures") is Some(Number(captures, ..)) &&
    a.get("failed") is Some(Array(failed)) &&
    a.get("evidence") is Some(String(path)) else {
    fail("no evidence: \{answer.stringify()}")
  }
  assert_eq(captures, 1.0)
  assert_eq(
    failed.map(f => {
      guard f is Object(f) &&
        f.get("platform") is Some(String(p)) &&
        f.get("why") is Some(String(why)) else {
        ""
      }
      assert_true(
        why.contains("the iOS host captured nothing") &&
        why.contains("the iOS host app got no window") &&
        why.contains("evidence-iOS.log"),
        msg=why,
      )
      p
    }),
    ["iOS"],
  )
  // The evidence written names it too, beside the Mac's capture.
  let written = @review.Evidence::read(
    @json.parse(@fs.read_text(path)),
    "the evidence",
  )
  assert_eq(written.captures().map(c => c.variant.platform), [MacOS])
  assert_eq(written.failed().map(f => (f.platform, f.host)), [(IOS, "iOS")])
  // With no host drawing, there is no evidence: refused, as before.
  @fs.write_text(host, "#!/bin/sh\necho 'error: nothing'\nexit 1\n")
  let none = ToJson::to_json(handle(Evidence(dir~)))
  assert_true(none.stringify().contains("build_failed"), msg=none.stringify())
  @fs.remove(root, recursive=true)
}
