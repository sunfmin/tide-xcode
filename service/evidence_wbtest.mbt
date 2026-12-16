///|
async test "evidence keeps the Mac's captures when the iOS host captures nothing, and names iOS failed with its cause" {
  @scratch.with_dir("evidence-failed", async fn(root) {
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
    // The session of list-long the macOS host never answered.
    let hung = "session capture-list-long-\{mac.id}: the macOS host did not answer within 60 s, after retrying it once"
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
          value: None,
          frame: [10, 10, 80, 32],
          enabled: true,
          prominent: false,
          heading: false,
          selected: false,
          part: false,
          multiline: false,
          truncated: false,
          hit: None,
          background: None,
          points: None,
          weight: None,
          foreground: None,
        },
      ]),
      approximations: [],
      runtime: None,
      undrawn: None,
      beyond: Some({ above: 0, below: 812, }),
    }
    let drawn : @hostwire.CapturesManifest = {
      host_build: None,
      prototype: "Todo",
      revision: source_revision(dir),
      host: "macOS",
      captures: [capture],
      uncovered: [],
      failing: {},
      crashed: Some({ "list-long": hung }),
    }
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
    let answer = ToJson::to_json(handle(Evidence(dir~)))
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
      why.contains("evidence-iOS.log"),
      msg=why,
    )
    assert_eq(lost, hung)
    // What its one capture left out below it is answered by its variant.
    guard a.get("beyond")
      is Some([{ "state": "list-loaded", "variants": [String(past)], .. }]) else {
      fail("no capture runs past: \{answer.stringify()}")
    }
    assert_true(past.has_prefix("macOS,"), msg=past)
    // The evidence written names it too, beside the Mac's capture.
    let written = @review.Evidence::read(
      @json.parse(@fs.read_text(path)),
      "the evidence",
    )
    assert_eq(written.captures().map(c => c.variant.platform), [MacOS])
    assert_eq(written.failed.map(f => (f.platform, f.host)), [(IOS, "iOS")])
    // The iOS captures of an earlier good run, as PlantCare's 56 were.
    let out = at(dir, @project.evidence_dir)
    put("\{out}/iOS/list-loaded/phone.png", "ios")
    put("\{out}/iOS/manifest.json", "{}")
    let before = snapshot(out)
    // With no host drawing, there is no evidence: refused, as before, and
    // the evidence before it stays byte for byte, the refusal naming it.
    @fs.write_text(host, "#!/bin/sh\necho 'error: nothing'\nexit 1\n")
    let none = ToJson::to_json(handle(Evidence(dir~))).stringify()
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
    let phone = "iOS/list-loaded/phone.png"
    for _ in 0..<2 {
      handle(Evidence(dir~)) |> ignore
      assert_eq(@fs.read_text("\{out}/\{phone}"), "new")
      assert_false(@fs.exists("\{out}/iOS/manifest.json"))
      assert_eq(@fs.read_text("\{out}.earlier/\{phone}"), "ios")
      assert_false(@fs.exists("\{out}.kept"))
    }
    // A later run it completed takes their place.
    put("\{out}/\{phone}", "later")
    put("\{out}/iOS/manifest.json", "{}")
    handle(Evidence(dir~)) |> ignore
    assert_eq(@fs.read_text("\{out}.earlier/\{phone}"), "later")
    // Drawn again, it needs no earlier captures.
    let ios : @hostwire.CapturesManifest = {
      ..drawn,
      host: "iOS",
      captures: [],
      crashed: None,
    }
    @fs.write_text("\{root}/ios.json", ToJson::to_json(ios).stringify())
    let both = ToJson::to_json(handle(Evidence(dir~)))
    guard both is Object(b) && b.get("failed") is Some([]) else {
      fail("iOS not drawn: \{both.stringify()}")
    }
    assert_false(@fs.exists("\{out}.earlier/iOS"))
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
