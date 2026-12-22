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
async test "ensure builds a digest once, stamps it, and removes a digest no process uses" {
  @scratch.with_dir("hostbuild", async fn(root) {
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
    let redone = ensure_files(
      tiny("three"),
      "d1",
      tool="tide-xcode/test",
      root~,
    )
    let ran = @process.run(redone.exe, [], stdout=Collect)
    assert_eq(ran.stdout_text().trim(), "three")
    @fs.remove(root, recursive=true)
  })
}

///|
/// A process, started now, that holds a shared lock on `path` until it is
/// killed, as another tide-xcode running its host does; its pid.
async fn holding(path : String, marker : String) -> String {
  let script = "use Fcntl qw(:flock); open(F, '<', $ARGV[0]) or die; flock(F, LOCK_SH) or die; open(M, '>', $ARGV[1]) or die; close(M); sleep 600"
  let started = @process.run(
    "sh",
    [
      "-c", "perl -e \"$0\" \"$1\" \"$2\" >/dev/null 2>&1 & echo $!", script, path,
      marker,
    ],
    stdout=Collect,
  )
  for _ in 0..<100 {
    if @fs.exists(marker) {
      break
    }
    @async.sleep(50)
  }
  assert_true(@fs.exists(marker), msg="the holder never took \{path}")
  started.stdout_text().trim().to_owned()
}

///|
/// `digest` under `root` as a build of it leaves it: a `tide-host` that says
/// `one`, and the stamp naming it.
async fn stamped(root : String, digest : String) -> Unit {
  let exe = "\{root}/\{digest}/tide-host"
  @fs.mkdir("\{root}/\{digest}", recursive=true)
  @fs.write_text(exe, "#!/bin/sh\necho one\n")
  @fs.chmod(exe, 0o755)
  @fs.write_text("\{root}/\{digest}/stamp", "\{exe}\n")
}

///|
async test "ensure leaves a digest another process holds, and removes it once unheld and unused past the bound" {
  @scratch.with_dir("hostbuild", async fn(root) {
    // Each digest is there as an earlier run built it: no swift runs here.
    stamped(root, "d1")
    let first = ensure_files(tiny("one"), "d1", tool="t", root~)
    // This process holds d1; a test stands for another, so it lets go of it.
    in_use.get("\{root}/d1.use").unwrap().close()
    in_use.remove("\{root}/d1.use")
    // Another tide-xcode runs d1's host: it holds d1, last used long ago.
    let pid = holding("\{root}/d1.use", "\{root}/held")
    @fs.write_text("\{root}/d1.use", "0\n")
    stamped(root, "d2")
    let _ = ensure_files(tiny("two"), "d2", tool="t", root~, unused_ms=0)
    let ran = @process.run(first.exe, [], stdout=Collect)
    assert_eq(ran.stdout_text().trim(), "one")
    // Unheld but used within the bound: kept.
    @process.run("kill", [pid]) |> ignore
    @async.sleep(200)
    @fs.write_text("\{root}/d1.use", "\{@env.now()}\n")
    stamped(root, "d3")
    let _ = ensure_files(tiny("three"), "d3", tool="t", root~)
    assert_true(@fs.exists(first.exe))
    // Unheld and unused past the bound: removed. d2, held by this process,
    // stays whatever its age.
    @fs.write_text("\{root}/d1.use", "0\n")
    stamped(root, "d4")
    let _ = ensure_files(tiny("four"), "d4", tool="t", root~, unused_ms=0)
    assert_false(@fs.exists("\{root}/d1"))
    assert_true(@fs.exists("\{root}/d2/stamp"))
    @fs.remove(root, recursive=true)
  })
}

///|
async test "ensure keeps only the newest unheld builds used within the bound, and every held one" {
  @scratch.with_dir("hostbuild", async fn(root) {
    // Six builds of other runtimes, as other worktrees leave: all used
    // within the day, each later than the one before, none built.
    let now = @env.now()
    for i in 0..<6 {
      @fs.mkdir("\{root}/old\{i}", recursive=true)
      @fs.write_text("\{root}/old\{i}/stamp", "gone\n")
      @fs.write_text(
        "\{root}/old\{i}.use",
        "\{now - 60_000UL + i.to_uint64()}\n",
      )
    }
    // The oldest is another tide-xcode's, running its host.
    let pid = holding("\{root}/old0.use", "\{root}/held")
    let _ = ensure_files(tiny("one"), "d1", tool="t", root~)
    @process.run("kill", [pid]) |> ignore
    let left = @fs.readdir(root)
      .filter(n => !n.has_suffix(".lock") && !n.has_suffix(".use"))
      .filter(n => n != "held")
    left.sort()
    // Held: old0 and d1. Unheld: the newest kept_unheld, old3..old5.
    assert_eq(left, ["d1", "old0", "old3", "old4", "old5"])
    assert_eq(kept_unheld, 3)
    @fs.remove(root, recursive=true)
  })
}

///|
async test "ensure prunes when its build is already there, as a second run's is" {
  @scratch.with_dir("hostbuild", async fn(root) {
    // d1 built by an earlier run: stamped, its executable there.
    @fs.mkdir("\{root}/d1", recursive=true)
    @fs.write_text("\{root}/d1/tide-host", "")
    @fs.write_text("\{root}/d1/stamp", "\{root}/d1/tide-host\n")
    // Six builds of other runtimes, used within the day, none running.
    let now = @env.now()
    for i in 0..<6 {
      @fs.mkdir("\{root}/old\{i}", recursive=true)
      @fs.write_text(
        "\{root}/old\{i}.use",
        "\{now - 60_000UL + i.to_uint64()}\n",
      )
    }
    let host = ensure_files(tiny("one"), "d1", tool="t", root~)
    assert_eq(host.exe, "\{root}/d1/tide-host")
    let left = @fs.readdir(root).filter(n => {
      !n.has_suffix(".lock") && !n.has_suffix(".use")
    })
    left.sort()
    assert_eq(left, ["d1", "old3", "old4", "old5"])
    @fs.remove(root, recursive=true)
  })
}

///|
async test "ensure refuses a runtime that does not build, naming its log" {
  @scratch.with_dir("hostbuild", async fn(root) {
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
  })
}

///|
/// Held by the test that has `recorder` stand in for the host: the
/// package's async tests run at once, and each sets the one seam.
let recording : @async.Mutex = @async.Mutex()

///|
/// Has `host` stand in for the built host until `stand_down`, once no other
/// test's does.
async fn stand_in(host : String) -> Unit {
  recording.acquire()
  recorder.val = Some(host)
}

///|
/// Gives the seam back.
fn stand_down() -> Unit {
  recorder.val = None
  recording.release()
}

///|
/// The path that reaches `to`, an absolute path, from `here`, another.
fn relative_to(here : String, to : String) -> String {
  let up = here.split("/").filter(s => s != "").map(_ => "..").to_array()
  up.join("/") + to
}

///|
async test "every host command line for a relative project names only absolute paths" {
  @scratch.with_dir("relative", async fn(root) {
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
    // with, in a file of its own, then it fails, as a host that drew nothing
    // does. Evidence starts a host per display at once; their lines, past a
    // kilobyte under a deep scratch directory, appended to one file
    // interleave (a gate's, 2026-12-21).
    let record = "\{root}/record"
    @fs.mkdir(record, permission=0o755)
    let host = "\{root}/host"
    @fs.write_text(
      host,
      "#!/bin/sh\nprintf '%s\\n' \"$*\" > \"$(mktemp '\{record}/line.XXXXXXXX')\"\nexit 1\n",
    )
    @process.run("chmod", ["+x", host]) |> ignore
    let dir = relative_to(@env.current_dir().unwrap(), project)
    assert_false(dir.has_prefix("/"))
    stand_in(host)
    defer stand_down()
    let requests : Array[@core.Request] = [
      Host(dir~, verb="captures", args=[]),
      Evidence(dir~, platforms=[]),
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
        pool=Host,
        parent=0,
      ),
    ]
    for request in requests {
      handle(request) |> ignore
    }
    let lines = []
    for file in @fs.readdir(record) {
      lines.push(@fs.read_text("\{record}/\{file}").trim().to_owned())
    }
    let verbs = lines.map(l => l.split(" ").next().unwrap().to_owned())
    for verb in ["build", "captures", "measure", "replay", "screenshots"] {
      assert_true(
        verbs.contains(verb),
        msg="no `\{verb}` in \{lines.join(" | ")}",
      )
    }
    // `evidence` starts its host with the variants it draws.
    assert_true(
      lines.any(l => l.has_prefix("captures ") && l.contains("--variants")),
      msg="no evidence `captures` in \{lines.join(" | ")}",
    )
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
  })
}

///|
async test "host captures draws the variants a session of the project lists on that host, unless it is given others" {
  @scratch.with_dir("captures", async fn(root) {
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
    assert_eq(created.exit_code().get(), 0)
    let record = "\{root}/record"
    let host = "\{root}/host"
    @fs.write_text(host, "#!/bin/sh\nprintf '%s\\n' \"$*\" > '\{record}'\n")
    @process.run("chmod", ["+x", host]) |> ignore
    stand_in(host)
    defer stand_down()
    // What the host's `captures` was started with after `args`.
    let given = async fn(args : FixedArray[String]) -> Array[String] {
      handle(Host(dir~, verb="captures", args~)) |> ignore
      let words = @fs.read_text(record)
        .trim()
        .split(" ")
        .map(w => w.to_owned())
        .to_array()
      let found = []
      for i, word in words {
        if word == "--variants" {
          found.push(words[i + 1])
        }
      }
      found
    }
    for
      case in [
        (([] : FixedArray[String]), @design.Platform::IOS),
        (["--platform", "macOS"], MacOS),
        (["--platform", "iOS", "--runtime", "mac"], IOS),
      ] {
      let (args, platform) = case
      guard given(args) is [path] else {
        fail("not one --variants after \{args.join(" ")}")
      }
      let drawn : Array[@hostwire.Variant] = @json.from_json(
        @json.parse(@fs.read_text(path)),
      )
      assert_eq(Some(drawn), own_variants(dir, platform))
    }
    assert_eq(given(["--variants", "mine.json"]), ["mine.json"])
  })
}
