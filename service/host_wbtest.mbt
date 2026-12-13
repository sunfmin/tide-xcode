///|
/// A package whose `tide-host` prints `said`.
fn tiny(said : String) -> Array[(String, String)] {
  [
    (
      "Package.swift", "// swift-tools-version: 5.9\nimport PackageDescription\nlet package = Package(name: \"Tiny\", targets: [.executableTarget(name: \"tide-host\")])\n",
    ),
    ("Sources/tide-host/main.swift", "print(\"\{said}\")\n"),
  ]
}

///|
async test "ensure builds a digest once, stamps it, and removes every other digest" {
  let root = @fs.tmpdir(prefix="tide-xcode-hostbuild")
  @fs.mkdir("\{root}/old", recursive=true)
  @fs.write_text("\{root}/old/stamp", "gone\n")
  let first = ensure_files(tiny("one"), "d1", tool="tide-xcode/test", root~)
  assert_eq(first.build, { tool: "tide-xcode/test", digest: "d1", })
  let ran = @process.run(first.exe, [], stdout=Collect)
  assert_eq(ran.stdout_text().trim(), "one")
  assert_true(@fs.exists("\{root}/d1/stamp"))
  assert_false(@fs.exists("\{root}/old"))
  // Stamped: the same digest is not built again, whatever the files say.
  let again = ensure_files(tiny("two"), "d1", tool="tide-xcode/test", root~)
  assert_eq(again.exe, first.exe)
  let ran = @process.run(again.exe, [], stdout=Collect)
  assert_eq(ran.stdout_text().trim(), "one")
  // A build without its stamp, as an interrupted one leaves, is redone.
  @fs.remove("\{root}/d1/stamp")
  let redone = ensure_files(tiny("three"), "d1", tool="tide-xcode/test", root~)
  let ran = @process.run(redone.exe, [], stdout=Collect)
  assert_eq(ran.stdout_text().trim(), "three")
  @fs.remove(root, recursive=true)
}

///|
async test "ensure refuses a runtime that does not build, naming its log" {
  let root = @fs.tmpdir(prefix="tide-xcode-hostbuild")
  let broken = tiny("x")
  broken[1] = ("Sources/tide-host/main.swift", "this is not swift\n")
  let said = try {
    let _ = ensure_files(broken, "bad", tool="t", root~)
    "built"
  } catch {
    NotBuilt(why) => why
    e => e.to_string()
  }
  assert_true(said.contains("\{root}/bad/build.log"), msg=said)
  assert_true(said.contains("error:"), msg=said)
  assert_false(@fs.exists("\{root}/bad/stamp"))
  @fs.remove(root, recursive=true)
}

///|
/// The path that reaches `to`, an absolute path, from `here`, another.
fn relative_to(here : String, to : String) -> String {
  let up = here.split("/").filter(s => s != "").map(_ => "..").to_array()
  up.join("/") + to
}

///|
async test "every host command line for a relative project names only absolute paths" {
  let root = @fs.tmpdir(prefix="tide-xcode-relative")
  let project = "\{root}/Todo"
  let created = handle(
    New(dir=project, options={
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
  // A recorder in the built host's place: each command line it is started
  // with, one per line, then it fails, as a host that drew nothing does.
  let record = "\{root}/record"
  let host = "\{root}/host"
  @fs.write_text(
    host,
    "#!/bin/sh\nprintf '%s\\n' \"$*\" >> '\{record}'\nexit 1\n",
  )
  @process.run("chmod", ["+x", host]) |> ignore
  let dir = relative_to(@env.current_dir().unwrap(), project)
  assert_false(dir.has_prefix("/"))
  recorder.val = Some(host)
  defer {
    recorder.val = None
  }
  let requests : Array[@core.Request] = [
    Host(dir~, verb="captures", args=[]),
    Measure(dir~, samples=1),
    Upgrade(dir~, verb=Apply(dry_run=false, resolved=[], replay=true)),
    Version(dir~, bump=Some(Patch), to=None, dry_run=false, replay=true),
    Release(verb=Screenshots, dir~),
    Webdriver(
      port=0,
      tide_host="",
      package_dir=Some(dir),
      product=None,
      idle=0,
      platform=IOS,
    ),
  ]
  for request in requests {
    handle(request) |> ignore
  }
  let lines = @fs.read_text(record).trim().split("\n").to_array()
  let verbs = lines.map(l => l.split(" ").next().unwrap().to_owned())
  for verb in ["captures", "measure", "replay", "screenshots", "serve"] {
    assert_true(
      verbs.contains(verb),
      msg="no `\{verb}` in \{lines.join(" | ")}",
    )
  }
  // Every word naming the project, and every shot a screenshots plan
  // names, is an absolute path.
  let named = []
  for line in lines {
    let words = line.split(" ").map(w => w.to_owned()).to_array()
    for i, word in words {
      if word.contains("tide-xcode-relative") {
        named.push(word)
      }
      if word == "--plan" {
        guard @json.parse(@fs.read_text(words[i + 1])) is Object(plan) &&
          plan.get("shots") is Some(Array(shots)) else {
          fail("no shots in the plan \{words[i + 1]}")
        }
        for shot in shots {
          guard shot is Object(s) && s.get("path") is Some(String(path)) else {
            fail("a shot without a path")
          }
          named.push(path)
        }
      }
    }
  }
  assert_true(named.length() > lines.length(), msg=named.join(" "))
  assert_eq(named.filter(p => !p.has_prefix("/")), [])
  @fs.remove(root, recursive=true)
}
