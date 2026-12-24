///|
/// A new iOS and macOS project under `root`: its directory, its first iPhone
/// variant, and what the macOS host writes of one capture of it, at the
/// sources' revision.
async fn todo(
  root : String,
) -> (String, @hostwire.Variant, @hostwire.CapturesManifest) {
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
  let variants = @project.evidence_variants(m, system)
  let of = (p : @design.Platform) => {
    variants.iter().find_first(v => v.0.platform == p)
  }
  guard (of(MacOS), of(IOS)) is (Some((_, mac)), Some((_, phone))) else {
    fail("no Mac or iPhone variant")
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
    right_to_left: None,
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
        prompt: None,
        value: None,
        frame: [10, 10, 80, 32],
        enabled: true,
        prominent: false,
        heading: false,
        selected: false,
        part: false,
        multiline: false,
        truncated: false,
        cut: None,
        broken: None,
        covered: None,
        overlaps: None,
        under: None,
        hidden: None,
        hit: None,
        symbol: None,
        background: None,
        points: None,
        largest: None,
        weight: None,
        foreground: None,
      },
    ]),
    approximations: [],
    runtime: None,
    undrawn: None,
    beyond: Some({ above: 0, below: 812, left: None, right: None, }),
    mapless: Some(true),
    sideways: None,
    bar_cleared: None,
    bar_foot: None,
    roleless: None,
    past: Some([]),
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
  (dir, phone, drawn)
}

///|
/// The last line of a stand-in host's script: writes the manifest of its
/// platform `$on` in `root` where `--out` names, `$out`, without its one
/// capture, the iPhone's, on iPhone Duo's displays.
fn drew(root : String) -> String {
  "case \"$out\" in */iphone-duo-*) not='s/\"captures\":.*,\"uncovered\"/\"captures\":[],\"uncovered\"/';; *) not=;; esac; sed \"$not\" \"\{root}/$on.json\" > \"$out/manifest.json\"\n"
}

///|
async test "evidence draws every display at once, each in a run of its own, and names a scenario several of them lost once" {
  @scratch.with_dir("evidence-at-once", async fn(root) {
    let (dir, phone, mac) = todo(root)
    let ios = {
      ..mac,
      host: "iOS",
      captures: [
        {
          ..mac.captures[0],
          host: "iOS",
          platform: "iPhone",
          variant: phone.id,
        },
      ],
      failing: { "list-long": ["no row"] },
      crashed: Some({ "list-empty": "it crashed" }),
    }
    @fs.write_text("\{root}/macOS.json", ToJson::to_json(mac).stringify())
    @fs.write_text("\{root}/iOS.json", ToJson::to_json(ios).stringify())
    // A host that draws nothing until a run of each of the four displays has
    // started: run one after another, the first fails.
    let host = "\{root}/host"
    @fs.write_text(
      host,
      "#!/bin/sh\nwhile [ $# -gt 0 ]; do case \"$1\" in --out) out=$2;; --platform) on=$2;; esac; shift; done\nmkdir -p \"$out\" '\{root}/started'\ntouch \"\{root}/started/${out##*/}\"\nfor _ in $(seq 100); do [ $(ls '\{root}/started' | wc -l) = 4 ] && break; sleep 0.1; done\n[ $(ls '\{root}/started' | wc -l) = 4 ] || exit 1\n\{drew(root)}",
    )
    @process.run("chmod", ["+x", host]) |> ignore
    stand_in(host)
    defer stand_down()
    let answer = ToJson::to_json(handle(Evidence(dir~, platforms=[])))
    guard answer is Object(a) &&
      a.get("captures") is Some(Number(2.0, ..)) &&
      a.get("failed") is Some([]) &&
      a.get("steps") is Some(Array(steps)) &&
      a.get("evidence") is Some(String(path)) else {
      fail("not drawn at once: \{answer.stringify()}")
    }
    assert_eq(steps.length(), 4)
    let written = @review.Evidence::read(
      @json.parse(@fs.read_text(path)),
      "the evidence",
    )
    assert_eq(written.uncovered().map(u => (u.state, u.host, u.why)), [
      ("list-empty", "iOS", "it crashed"),
    ])
    assert_eq(a.get("failing"), Some(["list-long"]))
    let whole : @hostwire.CapturesManifest = @hostwire.read(
      @fs.read_text("\{at(dir, @project.evidence_dir)}/iOS/manifest.json"),
      "the iOS host's manifest",
    )
    assert_eq(whole, ios)
  })
}

///|
async test "evidence keeps the Mac's captures when the iOS host captures nothing, and names iOS failed with its cause" {
  @scratch.with_dir("evidence-failed", async fn(root) {
    let (dir, _, mac) = todo(root)
    // The session of list-long the macOS host never answered.
    let hung = "session capture-list-long-\{mac.captures[0].variant}: the macOS host did not answer within 60 s, after retrying it once"
    let drawn = { ..mac, crashed: Some({ "list-long": hung }), }
    @fs.write_text("\{root}/mac.json", ToJson::to_json(drawn).stringify())
    // A host in the built one's place: the iOS one fails with an error, as
    // an app that never got a window does, one capture finished; the macOS
    // one writes its manifest where `--out` names.
    let host = "\{root}/host"
    let draws = "#!/bin/sh\nall=$*\nwhile [ $# -gt 0 ]; do if [ \"$1\" = --out ]; then out=$2; fi; shift; done\nmkdir -p \"$out/list-loaded\"\ncase \"$all\" in *'--platform iOS'*) printf new > \"$out/list-loaded/phone.png\"; [ -f '\{root}/ios.json' ] && exec cp '\{root}/ios.json' \"$out/manifest.json\"; echo 'error: the iOS host app got no window'; exit 1;; esac\ncp '\{root}/mac.json' \"$out/manifest.json\"\n"
    @fs.write_text(host, draws)
    @process.run("chmod", ["+x", host]) |> ignore
    stand_in(host)
    defer stand_down()
    let answer = ToJson::to_json(handle(Evidence(dir~, platforms=[])))
    guard answer is Object(a) &&
      a.get("captures") is Some(Number(1.0, ..)) &&
      a.get("uncovered")
      is Some(
        [{ "state": "list-long", "host": "macOS", "why": String(lost), .. }],
      ) &&
      a.get("failed") is Some([{ "platform": "iOS", "why": String(why), .. }]) &&
      a.get("evidence") is Some(String(path)) else {
      fail("no evidence: \{answer.stringify()}")
    }
    assert_true(
      why.contains("the iOS host captured nothing") &&
      why.contains("the iOS host app got no window") &&
      why.contains("evidence-iphone-6.3.log"),
      msg=why,
    )
    assert_eq(lost, hung)
    // What its one capture left out below it is answered by its variant.
    guard a.get("beyond")
      is Some([{ "state": "list-loaded", "variants": [String(past)], .. }]) else {
      fail("no capture runs past: \{answer.stringify()}")
    }
    assert_true(past.has_prefix("macOS,"), msg=past)
    // As is its live map, which got no tiles.
    assert_eq(a.get("mapless"), a.get("beyond"))
    // No two of its elements share an ID.
    assert_eq(a.get("shared"), Some([]))
    // The evidence written names it too, beside the Mac's capture.
    let written = @review.Evidence::read(
      @json.parse(@fs.read_text(path)),
      "the evidence",
    )
    assert_eq(written.captures().map(c => c.variant.platform), [MacOS])
    assert_eq(written.failed.map(f => (f.platform, f.host)), [(IOS, "iOS")])
    // The iOS captures of an earlier good run, as PlantCare's 56 were.
    let out = at(dir, @project.evidence_dir)
    let phone = "iOS/iphone-6.3/list-loaded/phone.png"
    put("\{out}/\{phone}", "ios")
    put("\{out}/iOS/manifest.json", "{}")
    let before = snapshot(out)
    // With no host drawing, there is no evidence: refused, as before, and
    // the evidence before it stays byte for byte, the refusal naming it.
    @fs.write_text(host, "#!/bin/sh\necho 'error: nothing'\nexit 1\n")
    let none = ToJson::to_json(handle(Evidence(dir~, platforms=[]))).stringify()
    assert_true(
      none.contains("build_failed") &&
      none.contains(
        "the previous evidence, of revision `\{source_revision(dir)}` written ",
      ) &&
      none.contains("UTC, is kept at \{out}"),
      msg=none,
    )
    assert_eq(snapshot(out), before)
    // The iOS host alone fails again, twice: its directory holds only what
    // that run finished, and the last captures it completed stay apart, never
    // displaced by a failed run's.
    @fs.write_text(host, draws)
    for _ in 0..<2 {
      handle(Evidence(dir~, platforms=[])) |> ignore
      assert_eq(@fs.read_text("\{out}/\{phone}"), "new")
      assert_false(@fs.exists("\{out}/iOS/manifest.json"))
      assert_eq(@fs.read_text("\{out}.earlier/\{phone}"), "ios")
      assert_false(@fs.exists("\{out}.kept"))
    }
    // A later run it completed takes their place.
    put("\{out}/\{phone}", "later")
    put("\{out}/iOS/manifest.json", "{}")
    handle(Evidence(dir~, platforms=[])) |> ignore
    assert_eq(@fs.read_text("\{out}.earlier/\{phone}"), "later")
    // Drawn again, it needs no earlier captures.
    let ios : @hostwire.CapturesManifest = {
      ..drawn,
      host: "iOS",
      captures: [],
      crashed: None,
    }
    @fs.write_text("\{root}/ios.json", ToJson::to_json(ios).stringify())
    let both = ToJson::to_json(handle(Evidence(dir~, platforms=[])))
    guard both is Object(b) && b.get("failed") is Some([]) else {
      fail("iOS not drawn: \{both.stringify()}")
    }
    assert_false(@fs.exists("\{out}.earlier/iOS"))
    @fs.remove(root, recursive=true)
  })
}

///|
async test "evidence of the Mac alone runs no iOS host, leaves the whole evidence as it was, and passes no review" {
  @scratch.with_dir("evidence-partial", async fn(root) {
    let (dir, phone, mac) = todo(root)
    let ios = {
      ..mac,
      host: "iOS",
      captures: [
        {
          ..mac.captures[0],
          host: "iOS",
          platform: "iPhone",
          variant: phone.id,
        },
      ],
    }
    @fs.write_text("\{root}/macOS.json", ToJson::to_json(mac).stringify())
    @fs.write_text("\{root}/iOS.json", ToJson::to_json(ios).stringify())
    // A host in the built one's place: each run is recorded, and writes its
    // platform's manifest where `--out` names.
    let host = "\{root}/host"
    @fs.write_text(
      host,
      "#!/bin/sh\nwhile [ $# -gt 0 ]; do case \"$1\" in --out) out=$2;; --platform) on=$2;; esac; shift; done\necho \"$on\" >> '\{root}/ran'\nmkdir -p \"$out\"\n\{drew(root)}",
    )
    @process.run("chmod", ["+x", host]) |> ignore
    stand_in(host)
    defer stand_down()
    // Every platform named is the whole evidence, as none named is.
    handle(Evidence(dir~, platforms=[MacOS, IOS])) |> ignore
    let out = at(dir, @project.evidence_dir)
    let whole = snapshot(out)
    @fs.write_text("\{root}/ran", "")
    let answer = ToJson::to_json(handle(Evidence(dir~, platforms=[MacOS])))
    guard answer is Object(a) &&
      a.get("evidence") is Some(String(path)) &&
      a.get("captures") is Some(Number(1.0, ..)) &&
      a.get("left_out") is Some([String("iOS")]) else {
      fail("no partial evidence: \{answer.stringify()}")
    }
    assert_eq(@fs.read_text("\{root}/ran"), "macOS\n")
    assert_eq(path, at(dir, ".build/tide/evidence.partial/evidence.json"))
    assert_eq(snapshot(out), whole)
    // Nothing the Mac shows changed since the whole evidence, so only the
    // platform left out blocks; its captures there are not removed.
    let checked = ToJson::to_json(
      handle(
        Review(
          Check(
            {
              evidence: path,
              base: Some("\{out}/evidence.json"),
              system: at(dir, @project.design_system_path),
              revision: mac.revision,
              critiques: None,
            },
            record=None,
            explanations=None,
          ),
        ),
      ),
    )
    guard checked is Object(c) &&
      c.get("status") is Some("blocked") &&
      c.get("removed") is Some([]) &&
      c.get("reviewer") is Some("not_needed") &&
      c.get("blocking") is Some([String(why), ..]) else {
      fail("the partial evidence is not blocked: \{checked.stringify()}")
    }
    assert_true(why.has_prefix("iOS was not drawn"), msg=why)
    // A platform the project does not target is refused, naming those it does.
    let other = handle(Evidence(dir~, platforms=[IPadOS]))
    assert_eq(other.exit_code().get(), 2)
    let said = ToJson::to_json(other).stringify()
    assert_true(
      said.contains("iPadOS") && said.contains("iOS, macOS"),
      msg=said,
    )
    @fs.remove(root, recursive=true)
  })
}

///|
async test "a draft draws only the scenario and variant named, answers the rules' findings on it, and none once fixed" {
  @scratch.with_dir("evidence-draft", async fn(root) {
    let (dir, phone, mac) = todo(root)
    let draw = async fn(truncated : Bool) {
      let element = {
        ..mac.captures[0].elements.unwrap()[0],
        frame: [10, 10, 80, 44],
        truncated,
      }
      let ios = {
        ..mac,
        host: "iOS",
        captures: [
          {
            ..mac.captures[0],
            host: "iOS",
            platform: "iPhone",
            variant: phone.id,
            elements: Some([element]),
          },
        ],
      }
      @fs.write_text(
        "\{root}/iOS.json",
        ToJson::to_json(ios).stringify(),
        create_mode=CreateOrTruncate,
      )
    }
    @fs.write_text("\{root}/macOS.json", ToJson::to_json(mac).stringify())
    draw(true)
    let host = "\{root}/host"
    @fs.write_text(
      host,
      "#!/bin/sh\necho \"$@\" >> '\{root}/ran'\nwhile [ $# -gt 0 ]; do case \"$1\" in --out) out=$2;; --variants) variants=$2;; --platform) on=$2;; esac; shift; done\ncp \"$variants\" '\{root}/variants'\nmkdir -p \"$out\"\n\{drew(root)}",
    )
    @process.run("chmod", ["+x", host]) |> ignore
    stand_in(host)
    defer stand_down()
    handle(Evidence(dir~, platforms=[])) |> ignore
    let out = at(dir, @project.evidence_dir)
    let whole = snapshot(out)
    @fs.write_text("\{root}/ran", "", create_mode=CreateOrTruncate)
    let appearance = if phone.dark { "dark" } else { "light" }
    let label = "iOS,\{phone.width.to_int()}x\{phone.height.to_int()},\{appearance},\{phone.locale},\{phone.text_size}"
    let draft = async fn(variant : String) {
      ToJson::to_json(
        handle(
          Draft(dir~, platforms=[], scenarios=["list-loaded"], variants=[
            variant,
          ]),
        ),
      )
    }
    let first = draft(label)
    guard first is Object(a) &&
      a.get("evidence") is Some(String(path)) &&
      a.get("captures") is Some(Number(1.0, ..)) &&
      a.get("findings")
      is Some(
        [
          {
            "key": "truncated:list/list-loaded#add",
            "captures": [String(id)],
            ..
          },
        ],
      ) else {
      fail("no truncated finding alone: \{first.stringify()}")
    }
    assert_eq(id, "list/list-loaded@\{label}")
    // One host ran, for the one scenario, the one variant and its platform.
    let ran = @fs.read_text("\{root}/ran")
    assert_eq(ran.split("\n").count(), 2)
    assert_true(
      ran.contains("--scenario list-loaded") && ran.contains("--targets iOS "),
      msg=ran,
    )
    assert_eq(
      @json.parse(@fs.read_text("\{root}/variants")),
      ToJson::to_json([phone]),
    )
    // Apart from the whole evidence, and nothing a review takes.
    assert_eq(path, at(dir, ".build/tide/evidence.draft/evidence.json"))
    assert_eq(snapshot(out), whole)
    let asked = handle(
      Review(
        Ask({
          evidence: path,
          base: None,
          system: at(dir, @project.design_system_path),
          revision: mac.revision,
          critiques: None,
        }),
      ),
    )
    guard asked is Refused(error~, faults~) else { fail("a draft is reviewed") }
    assert_eq(faults[0].code, UnknownKind)
    assert_true(error.contains("tide-xcode.evidence-draft"), msg=error)
    // Fixed, it answers no finding.
    draw(false)
    guard draft(label) is Object(a) && a.get("findings") is Some([]) else {
      fail("a finding is left")
    }
    // A variant the project is not captured in is refused, before any host.
    @fs.write_text("\{root}/ran", "", create_mode=CreateOrTruncate)
    let other = draft("iOS,1x1,light,en,large").stringify()
    assert_true(
      other.contains("usage") && other.contains("iOS,1x1,light,en,large"),
      msg=other,
    )
    assert_eq(@fs.read_text("\{root}/ran"), "")
    // While the concepts' sketches are declared, a built screen is refused
    // before any host, drafted or in the whole evidence, and what was drawn
    // stays.
    @fs.write_text(
      at(dir, "Sources/TodoApp/Sketches.swift"),
      "let sketches = [Scenario(\"sketch-a\", state: .loaded)]\n",
      create_mode=CreateOrTruncate,
    )
    for
      asked in [
        draft(label),
        ToJson::to_json(handle(Evidence(dir~, platforms=[]))),
      ] {
      let said = asked.stringify()
      assert_true(
        said.contains("bad_project") && said.contains("`sketch-a`"),
        msg=said,
      )
    }
    assert_eq(@fs.read_text("\{root}/ran"), "")
    assert_true(@fs.exists(path))
    assert_eq(snapshot(out), whole)
    @fs.remove(root, recursive=true)
  })
}

///|
async test "a whole run answers what the rules find on it, an error and a warning, and says so when they find none" {
  @scratch.with_dir("evidence-findings", async fn(root) {
    let (dir, phone, mac) = todo(root)
    let system = design_system(at(dir, @project.design_system_path))
    let variants = @project.evidence_variants(see(dir).manifest, system)
    // What each host writes: its capture in every variant of its display, the
    // iPhone's holding the button alone, labelled `label` and `truncated`.
    let draw = async fn(label : String?, truncated : Bool) {
      let element = {
        ..mac.captures[0].elements.unwrap()[0],
        frame: [10, 10, 80, 44],
        label,
        truncated,
      }
      for
        on in [
          ("macOS", "Mac", mac.captures[0].variant, []),
          ("iOS", "iPhone", phone.id, [element]),
        ] {
        let (host, platform, id, elements) = on
        guard variants.iter().find_first(v => v.1.id == id)
          is Some((display, _)) else {
          fail("no display draws \{id}")
        }
        let captures = variants
          .filter(v => v.0.id == display.id)
          .map(v => {
            ..mac.captures[0],
            host,
            platform,
            variant: v.1.id,
            elements: Some(elements),
          })
        @fs.write_text(
          "\{root}/\{host}.json",
          ToJson::to_json({ ..mac, host, captures, }).stringify(),
          create_mode=CreateOrTruncate,
        )
      }
    }
    let host = "\{root}/host"
    @fs.write_text(
      host,
      "#!/bin/sh\nwhile [ $# -gt 0 ]; do case \"$1\" in --out) out=$2;; --platform) on=$2;; esac; shift; done\nmkdir -p \"$out\"\n\{drew(root)}",
    )
    @process.run("chmod", ["+x", host]) |> ignore
    stand_in(host)
    defer stand_down()
    let found = async fn() {
      let answer = ToJson::to_json(handle(Evidence(dir~, platforms=[])))
      guard answer is Object(a) && a.get("findings") is Some(Array(found)) else {
        fail("no findings answered: \{answer.stringify()}")
      }
      found.map(f => {
        guard f
          is {
            "key": String(key),
            "severity": String(severity),
            "captures": [_, ..],
            ..
          } else {
          "\{f.stringify()}"
        }
        "\{severity} \{key}"
      })
    }
    draw(None, true)
    let both = found()
    assert_true(
      both.contains("error label:list/list-loaded#add") &&
      both.contains("warning truncated:list/list-loaded#add"),
      msg=both.join(", "),
    )
    draw(Some("Add"), false)
    assert_eq(found(), [])
    @fs.remove(root, recursive=true)
  })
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

///|
async test "the evidence a review check passed on is kept when evidence runs again, and --base last names it: only what changed since is in scope" {
  @scratch.with_dir("evidence-reviewed", async fn(root) {
    let (dir, phone, mac) = todo(root)
    let ios = (digest : String) => {
      ..mac,
      host: "iOS",
      captures: [
        {
          ..mac.captures[0],
          host: "iOS",
          platform: "iPhone",
          variant: phone.id,
          sha256: digest,
        },
      ],
    }
    @fs.write_text("\{root}/macOS.json", ToJson::to_json(mac).stringify())
    @fs.write_text("\{root}/iOS.json", ToJson::to_json(ios("ab12")).stringify())
    let host = "\{root}/host"
    @fs.write_text(
      host,
      "#!/bin/sh\nwhile [ $# -gt 0 ]; do case \"$1\" in --out) out=$2;; --platform) on=$2;; esac; shift; done\nmkdir -p \"$out\"\n\{drew(root)}",
    )
    @process.run("chmod", ["+x", host]) |> ignore
    stand_in(host)
    defer stand_down()
    let out = at(dir, @project.evidence_dir)
    let kept = at(dir, @project.reviewed_evidence_dir)
    let path = "\{out}/evidence.json"
    let change = (base : String) => @core.Change::{
      evidence: path,
      base: Some(base),
      system: at(dir, @project.design_system_path),
      revision: mac.revision,
      critiques: None,
    }
    let request = async fn(base : String) -> Json {
      ToJson::to_json(handle(Review(Ask(change(base)))))
    }
    // Its two warnings explained: with nothing in scope, a check passes.
    let explanations = "\{root}/explanations.json"
    let explained : Json = {
      "kind": "tide-xcode.explanations",
      "version": 1,
      "explanations": [
        "target_size:list/list-loaded#add", "mac_toolbar:list/list-loaded",
      ].map(key => { "finding": key, "reason": "a stand-in", "by": "author" }),
    }
    @fs.write_text(explanations, explained.stringify())
    let check = async fn(base : String) -> Json {
      ToJson::to_json(
        handle(
          Review(
            Check(change(base), record=None, explanations=Some(explanations)),
          ),
        ),
      )
    }
    handle(Evidence(dir~, platforms=[])) |> ignore
    // Nothing reviewed yet: `last` is no base, every capture in scope, and
    // a check that does not pass keeps nothing.
    guard request("last") is Object(r) && r.get("added") is Some(Array(added)) else {
      fail("no request")
    }
    assert_eq(added.length(), 2)
    guard check("last") is Object(c) && c.get("status") is Some("blocked") else {
      fail("not blocked")
    }
    // Partial evidence takes `last` from the whole evidence beside it, once a
    // check passed on that: unmarked, it is no base, every capture in scope.
    let partial = async fn() -> Json {
      let drawn = ToJson::to_json(handle(Evidence(dir~, platforms=[MacOS])))
      guard drawn is Object(d) && d.get("evidence") is Some(String(p)) else {
        fail("no partial evidence: \{drawn.stringify()}")
      }
      let asked : @core.Change = { ..change("last"), evidence: p, }
      ToJson::to_json(handle(Review(Ask(asked))))
    }
    guard partial() is Object(r) && r.get("added") is Some([_]) else {
      fail("the unmarked whole evidence is a base")
    }
    handle(Evidence(dir~, platforms=[])) |> ignore
    assert_false(@fs.exists(kept))
    // A check that passes: nothing changed since its base.
    let passed = check(path)
    guard passed is Object(c) && c.get("status") is Some("pass") else {
      fail("no pass: \{passed.stringify()}")
    }
    let reviewed = snapshot(out)
    // Partial evidence now has it as its base: the Mac's capture is as it was.
    let scoped = partial()
    guard scoped is Object(r) &&
      r.get("added") is Some([]) &&
      r.get("changed") is Some([]) else {
      fail("the reviewed whole evidence is no base: \{scoped.stringify()}")
    }
    // A change to the iPhone's screen, drawn again: the reviewed evidence is
    // kept whole, its images with it.
    @fs.write_text("\{root}/iOS.json", ToJson::to_json(ios("cd34")).stringify())
    handle(Evidence(dir~, platforms=[])) |> ignore
    assert_eq(
      snapshot(kept).map(f => (f.0.replace(old=kept, new=out), f.1)),
      reviewed,
    )
    // `--base last` reads it: the iPhone's capture alone is in scope, and
    // asked again, the request is the same.
    let first = request("last")
    guard first is Object(r) &&
      r.get("added") is Some([]) &&
      r.get("changed") is Some([String(changed)]) else {
      fail("not scoped to the change: \{first.stringify()}")
    }
    assert_true(changed.contains("@iOS,"), msg=changed)
    assert_eq(request("last"), first)
    // Checked with the same arguments, it judges that request.
    guard check("last") is Object(c) && c.get("request") is Some(digest) else {
      fail("no check")
    }
    assert_eq(Some(digest), r.get("digest"))
    // Passed again, then drawn with the iPhone's host capturing nothing: this
    // evidence replaces the one kept before, whole, the iPhone's captures with
    // it, and they are copied apart as that host's earlier ones.
    guard check(path) is Object(c) && c.get("status") is Some("pass") else {
      fail("no second pass")
    }
    let again = snapshot(out)
    @fs.remove("\{root}/iOS.json")
    handle(Evidence(dir~, platforms=[])) |> ignore
    assert_eq(
      snapshot(kept).map(f => (f.0.replace(old=kept, new=out), f.1)),
      again,
    )
    assert_true(@fs.exists("\{out}.earlier/iOS/manifest.json"))
    @fs.remove(root, recursive=true)
  })
}

///|
async test "a copied evidence directory, as a later --base, reads its own images, not those the next evidence run writes" {
  @scratch.with_dir("evidence-copy", async fn(root) {
    let out = "\{root}/.build/tide/evidence"
    let file : Json = {
      "kind": "tide-xcode.evidence",
      "version": 1,
      "revision": "r1",
      "captures": [
        {
          "screen": "list",
          "state": "list-loaded",
          "variant": {
            "platform": "macOS",
            "size": "1440x900",
            "appearance": "light",
            "locale": "en",
            "text_size": "large",
          },
          "host": "macOS",
          "digest": "sha256:ab12",
          "image": "macOS/list.png",
          "elements": [],
        },
      ],
    }
    put("\{out}/evidence.json", file.stringify())
    put("\{out}/macOS/list.png", "old")
    // The agent keeps it, `cp -R`, then the next run writes new images.
    let kept = "\{root}/kept"
    @process.run("cp", ["-R", out, kept]) |> ignore
    put("\{out}/macOS/list.png", "new")
    let base = read_evidence("\{kept}/evidence.json", "the base evidence")
    guard base.captures() is [{ image: Some(image), .. }] else {
      fail("no image")
    }
    assert_eq(image, "\{kept}/macOS/list.png")
    assert_eq(@fs.read_text(image), "old")
    @fs.remove(root, recursive=true)
  })
}

///|
async test "a host's phases are told while it runs, and its seconds are theirs" {
  @scratch.with_dir("evidence-told", async fn(root) {
    // A host that goes on drawing only once its build was told: nothing but
    // a line told meanwhile lets it end well.
    let script = "echo '{\"phase\":\"build\",\"of\":\"TodoScenes\",\"at\":0}'\nfor _ in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do [ -f '\{root}/told' ] && break; sleep 0.5; done\n[ -f '\{root}/told' ] || exit 1\necho '{\"phase\":\"draw\",\"at\":0.1,\"drawn\":2,\"total\":2}'\n"
    let log = "\{root}/host.log"
    // An earlier run's log says nothing of this one.
    @fs.write_text(log, "{\"phase\":\"lease\",\"of\":\"old\",\"at\":0}\n")
    let said = []
    let (seconds, code, phases) = told(
      ["/bin/sh", "-c", script],
      log,
      "macOS",
      tell=line => {
        said.push(line)
        @fs.write_text("\{root}/told", "", create_mode=CreateOrTruncate)
      },
    )
    assert_eq(code, 0)
    assert_eq(said[:4].to_owned(), [
      "evidence: macOS: building TodoScenes", "evidence: macOS: built TodoScenes in 0.1 s",
      "evidence: macOS: drawing", "evidence: macOS: 2 of 2 captures drawn",
    ])
    assert_true(
      said is [.., last] && last.has_suffix(" s, 2 of 2 captures drawn"),
      msg=said.join("\n"),
    )
    assert_eq(phases, {
      build: 0.1,
      lease: 0.0,
      wait: 0.0,
      draw: ((seconds - 0.1) * 10.0).round() / 10.0,
    })
  })
}
