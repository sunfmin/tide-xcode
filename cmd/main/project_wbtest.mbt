///|
/// A new project `Todo` at `<root>/Todo`, made by the real binary `exe`:
/// its directory.
async fn todo(exe : String, root : String) -> String {
  let dir = "\{root}/Todo"
  let (code, out) = tide(exe, [
    "new", dir, "--name", "Todo", "--bundle-id", "com.example.todo", "--locales",
    "en,zh-Hans",
  ])
  guard code == 0 else { fail("new exited \{code}: \{out.stringify()}") }
  dir
}

///|
/// Each file's action in an `upgrade` or `inspect` answer.
fn actions(json : Json) -> Map[String, String] {
  let found = Map([])
  guard field(json, "files") is Array(files) else { return found }
  for f in files {
    guard field(f, "path") is String(p) && field(f, "action") is String(a) else {
      continue
    }
    found[p] = a
  }
  found
}

///|
/// The manifest of the project at `dir`, its field `key` set to `value`.
async fn redeclare(dir : String, key : String, value : Json) -> Unit {
  let path = "\{dir}/tide-xcode.json"
  guard @json.parse(@fs.read_text(path)) is Object(o) else {
    fail("the manifest is no object")
  }
  o[key] = value
  @fs.write_text(
    path,
    Json::object(o).stringify(),
    create_mode=CreateOrTruncate,
  )
}

///|
async test "new writes a project that inspects current, with its core flows closed, and a rerun writes nothing" {
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = todo(exe, scratch)
    let (code, out) = tide(exe, ["inspect", dir])
    assert_eq(code, 0)
    assert_eq(field(out, "status"), "current")
    assert_true(actions(out).values().all(a => a == "unchanged"))
    assert_true(actions(out).contains("Sources/TodoApp/Scenarios.swift"))
    assert_true(actions(out).contains("project.yml"))
    guard field(out, "core_flows") is Array(flows) else {
      fail("no core flows: \{out.stringify()}")
    }
    assert_eq(flows.map(f => field(f, "id")), [
      "create-item", "edit-item", "complete-item",
    ])
    assert_true(flows.iter().all(f => field(f, "integration") == "closed"))
    guard field(out, "checks") is Array(checks) else { fail("no checks") }
    assert_true(
      checks.iter().all(c => !c.stringify().contains("simulator")),
      msg=out.stringify(),
    )
    let ledger = @fs.read_text("\{dir}/.tide/ledger.json")
    let (code, again) = tide(exe, ["upgrade", dir])
    assert_eq((code, field(again, "status")), (0, "current"))
    assert_eq(@fs.read_text("\{dir}/.tide/ledger.json"), ledger)
  })
}

///|
/// What `git -C dir args` prints, trimmed, and whether it exited 0.
async fn git_in(dir : String, args : Array[String]) -> (Bool, String) {
  let ran = @process.run(
    "git",
    ["-C", dir, ..args],
    stdin=Empty,
    stdout=Collect,
    stderr=Discard,
    accepted_exit_code=_ => true,
  )
  (ran.exit_code == 0, ran.stdout_text().trim().to_owned())
}

///|
async test "new commits what it wrote outside a repository, and leaves one it is inside alone" {
  let exe = binary()
  // A Git identity and no configuration of the host's own (hooks, signing).
  let env : Map[String, String] = {
    "GIT_CONFIG_GLOBAL": "/dev/null",
    "GIT_CONFIG_NOSYSTEM": "1",
    "GIT_AUTHOR_NAME": "T",
    "GIT_AUTHOR_EMAIL": "t@example.com",
    "GIT_COMMITTER_NAME": "T",
    "GIT_COMMITTER_EMAIL": "t@example.com",
  }
  @scratch.with_dir("project", async fn(root) {
    let dir = "\{root}/Todo"
    let (code, out) = tide(
      exe,
      ["new", dir, "--name", "Todo", "--bundle-id", "com.example.todo"],
      env~,
    )
    assert_eq((code, field(out, "git")), (0, "initialized"))
    assert_eq(git_in(dir, ["log", "--format=%s"]), (true, "tide-xcode new"))
    assert_eq(git_in(dir, ["status", "--porcelain"]), (true, ""))
    let outer = "\{root}/outer"
    @fs.mkdir(outer)
    assert_true(git_in(outer, ["init", "--quiet"]).0)
    let inner = "\{outer}/Todo"
    let (code, out) = tide(
      exe,
      ["new", inner, "--name", "Todo", "--bundle-id", "com.example.todo"],
      env~,
    )
    assert_eq((code, field(out, "git")), (0, "inside"))
    assert_false(@fs.exists("\{inner}/.git"))
    assert_false(git_in(outer, ["rev-parse", "HEAD"]).0)
  })
}

///|
async test "new refuses a directory that holds something, and options a project cannot have" {
  let exe = binary()
  @scratch.with_dir("project", async fn(root) {
    let dir = todo(exe, root)
    let (code, out) = tide(exe, [
      "new", dir, "--name", "Todo", "--bundle-id", "com.example.todo",
    ])
    assert_eq((code, code_of(out)), (12, "not_empty"))
    let (code, out) = tide(exe, [
      "new",
      "\{root}/Bad",
      "--name",
      "9lives",
      "--bundle-id",
      "todo",
      "--platforms",
      "ios,watchos",
      "--locales",
      "en,French",
    ])
    assert_eq((code, code_of(out)), (11, "bad_project"))
    guard field(out, "faults") is Array(faults) else { fail("no faults") }
    assert_eq(faults.length(), 4, msg=out.stringify())
    assert_false(@fs.exists("\{root}/Bad"))
  })
}

///|
async test "inspect and upgrade refuse a directory new did not make" {
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let (code, out) = tide(exe, ["inspect", scratch])
    assert_eq((code, code_of(out)), (13, "not_a_project"))
    let (code, out) = tide(exe, ["upgrade", scratch, "--rollback"])
    assert_eq((code, code_of(out)), (16, "no_rollback"))
  })
}

///|
async test "an upgrade after a manifest change rewrites what it owns and keeps every local edit" {
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = todo(exe, scratch)
    let screens = "\{dir}/Sources/TodoApp/Screens.swift"
    let mine = @fs.read_text(screens) + "// my own change\n"
    @fs.write_text(screens, mine, create_mode=CreateOrTruncate)
    redeclare(dir, "editions", ["main", "cn"])
    redeclare(dir, "build", 2)
    redeclare(dir, "locales", ["en", "zh-Hans", "ur"])
    never_written(dir, "App/Info.plist")
    let (code, out) = tide(exe, ["upgrade", dir, "--dry-run"])
    assert_eq(code, 0)
    assert_eq(actions(out).get("project.yml"), Some("update"))
    assert_eq(actions(out).get("Sources/TodoApp/Screens.swift"), Some("kept"))
    assert_false(@fs.read_text("\{dir}/project.yml").contains("Todo-cn-iOS"))
    let (code, out) = tide(exe, ["upgrade", dir])
    assert_eq((code, field(out, "status")), (0, "current"))
    let yaml = @fs.read_text("\{dir}/project.yml")
    assert_true(yaml.contains("Todo-cn-iOS:"))
    assert_true(yaml.contains("CURRENT_PROJECT_VERSION: \"2\""))
    assert_eq(@fs.read_text(screens), mine)
    assert_true(
      @fs.read_text("\{dir}/App/Info.plist").contains("<string>ur</string>"),
    )
    let (_, out) = tide(exe, ["upgrade", dir])
    assert_eq(@fs.read_text(screens), mine)
    assert_true(
      actions(out).values().all(a => a == "unchanged" || a == "kept"),
      msg=out.stringify(),
    )
  })
}

///|
async test "a hand-edited file the build writes otherwise is a conflict: kept, offered beside, resolved by the owner" {
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = todo(exe, scratch)
    let yaml = "\{dir}/project.yml"
    let mine = @fs.read_text(yaml) + "# my own setting\n"
    @fs.write_text(yaml, mine, create_mode=CreateOrTruncate)
    redeclare(dir, "app_version", "1.1.0")
    let (code, out) = tide(exe, ["upgrade", dir])
    assert_eq((code, field(out, "status")), (20, "conflict"))
    assert_eq(field(out, "conflicts"), ["project.yml"])
    assert_eq(@fs.read_text(yaml), mine)
    assert_true(
      @fs.read_text("\{yaml}.tide-new").contains("MARKETING_VERSION: \"1.1.0\""),
    )
    let (code, out) = tide(exe, ["inspect", dir])
    assert_eq((code, field(out, "status")), (0, "conflict"))
    // The owner merges the new version into their file.
    @fs.write_text(
      yaml,
      mine.replace_all(old="1.0.0", new="1.1.0"),
      create_mode=CreateOrTruncate,
    )
    let (code, out) = tide(exe, ["upgrade", dir, "--resolved", "project.yml"])
    assert_eq((code, field(out, "status")), (0, "current"))
    assert_eq(actions(out).get("project.yml"), Some("kept"))
    assert_false(@fs.exists("\{yaml}.tide-new"))
    let (code, _) = tide(exe, ["upgrade", dir, "--resolved", "no/such.swift"])
    assert_eq(code, 2)
  })
}

///|
async test "rollback puts back the last upgrade: replaced files, created ones and the ledger" {
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = todo(exe, scratch)
    let yaml = @fs.read_text("\{dir}/project.yml")
    let ledger = @fs.read_text("\{dir}/.tide/ledger.json")
    @fs.remove("\{dir}/.gitignore")
    redeclare(dir, "build", 7)
    let (code, _) = tide(exe, ["upgrade", dir])
    assert_eq(code, 0)
    assert_true(@fs.read_text("\{dir}/project.yml").contains("\"7\""))
    let (code, out) = tide(exe, ["upgrade", dir, "--rollback"])
    assert_eq(code, 0, msg=out.stringify())
    assert_eq(field(out, "restored"), ["project.yml"])
    assert_eq(@fs.read_text("\{dir}/project.yml"), yaml)
    assert_eq(@fs.read_text("\{dir}/.tide/ledger.json"), ledger)
    assert_false(@fs.exists("\{dir}/.gitignore"))
    let (code, out) = tide(exe, ["upgrade", dir, "--rollback"])
    assert_eq((code, code_of(out)), (16, "no_rollback"))
  })
}

///|
async test "an upgrade that cannot write puts back everything it wrote" {
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = todo(exe, scratch)
    let yaml = @fs.read_text("\{dir}/project.yml")
    let ledger_path = "\{dir}/.tide/ledger.json"
    let ledger = @fs.read_text(ledger_path)
    redeclare(dir, "build", 3)
    @fs.chmod(ledger_path, 0x124)
    let (code, out) = tide(exe, ["upgrade", dir])
    @fs.chmod(ledger_path, 0x1a4)
    assert_eq((code, code_of(out)), (15, "write_failed"))
    assert_eq(@fs.read_text("\{dir}/project.yml"), yaml)
    assert_eq(@fs.read_text(ledger_path), ledger)
  })
}

///|
async test "a project a newer tide-xcode wrote is refused" {
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = todo(exe, scratch)
    let path = "\{dir}/.tide/ledger.json"
    guard @json.parse(@fs.read_text(path)) is Object(o) else { fail("ledger") }
    o["skeleton"] = Json::number((@project.skeleton + 1).to_double())
    @fs.write_text(
      path,
      Json::object(o).stringify(),
      create_mode=CreateOrTruncate,
    )
    let (code, out) = tide(exe, ["upgrade", dir])
    assert_eq((code, code_of(out)), (14, "newer_skeleton"))
  })
}

///|
async test "a changed design system rewrites DesignTokens.swift and its test; one with an error is refused" {
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = todo(exe, scratch)
    let system = "\{dir}/design/design-system.json"
    let tokens = "\{dir}/Sources/TodoApp/DesignTokens.swift"
    @fs.write_text(
      system,
      @fs.read_text(system).replace_all(old="\"xs\": 4", new="\"xs\": 6"),
      create_mode=CreateOrTruncate,
    )
    let (code, out) = tide(exe, ["upgrade", dir])
    assert_eq(code, 0)
    assert_eq(
      actions(out).get("Sources/TodoApp/DesignTokens.swift"),
      Some("update"),
    )
    // The project's own, as it is: no locale to add.
    assert_eq(actions(out).get("design/design-system.json"), Some("unchanged"))
    assert_true(@fs.read_text(tokens).contains("xs: CGFloat = 6"))
    // The accent changed, as `tokens --help` says: `upgrade` writes the
    // tokens, their test and the asset, and leaves nothing in conflict.
    @fs.write_text(
      system,
      @fs.read_text(system).replace_all(old="#0A5FCC", new="#1F6B5C"),
      create_mode=CreateOrTruncate,
    )
    let (code, out) = tide(exe, ["upgrade", dir])
    assert_eq(code, 0, msg=out.stringify())
    let accent = actions(out)
    for
      path in [
        "Sources/TodoApp/DesignTokens.swift", "Tests/TodoAppTests/DesignTokensTests.swift",
        "App/Assets.xcassets/AccentColor.colorset/Contents.json",
      ] {
      assert_eq(accent.get(path), Some("update"), msg=path)
    }
    let (code, out) = tide(exe, ["upgrade", dir, "--dry-run"])
    assert_eq((code, field(out, "status")), (0, "current"), msg=out.stringify())
    // A color edited, the test of the tokens follows it.
    let tokens_test = "\{dir}/Tests/TodoAppTests/DesignTokensTests.swift"
    @fs.write_text(
      system,
      // `text.primary`, the one `label` in light, set to a fixed black.
      @fs.read_text(system).replace_all(
        old="\"light\": \"label\"",
        new="\"light\": \"#000000\"",
      ),
      create_mode=CreateOrTruncate,
    )
    let (code, out) = tide(exe, ["upgrade", dir])
    assert_eq(code, 0)
    assert_eq(
      actions(out).get("Tests/TodoAppTests/DesignTokensTests.swift"),
      Some("update"),
    )
    assert_true(
      @fs.read_text(tokens_test).contains(
        "rgba(DesignTokens.Colors.textPrimary, .aqua), [0, 0, 0, 255], \"text.primary in light\")",
      ),
    )
    @fs.write_text(
      system,
      @fs.read_text(system).replace_all(old="\"#000000\"", new="\"#FFFFFF\""),
      create_mode=CreateOrTruncate,
    )
    let (code, out) = tide(exe, ["upgrade", dir])
    assert_eq((code, code_of(out)), (9, "design_system"))
  })
}

///|
async test "check runs a fresh project's checks green, timing each; a broken Swift file is build_failed with its error and log" {
  guard !mutated() else { return }
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = "\{scratch}/Mac"
    let (code, out) = tide(exe, [
      "new", dir, "--name", "Mac", "--bundle-id", "com.example.mac", "--platforms",
      "macos", "--locales", "en,ur",
    ])
    assert_eq(code, 0, msg=out.stringify())
    built_as_starter(dir)
    let (code, out) = tide(exe, ["check", dir])
    assert_eq((code, field(out, "status")), (0, "pass"), msg=out.stringify())
    guard field(out, "steps") is Array(steps) else { fail("no steps") }
    assert_eq(steps.length(), 3, msg=out.stringify())
    for s in steps {
      guard field(s, "seconds") is Number(seconds, ..) &&
        field(s, "log") is String(log) else {
        fail("no seconds or log: \{s.stringify()}")
      }
      assert_true(seconds >= 0.0 && @fs.exists(log))
    }
    // The app carries the icon and accent color the design system gave it.
    let app = "\{dir}/.build/tide/DerivedData/Build/Products/Debug/Mac.app/Contents"
    assert_true(@fs.exists("\{app}/Resources/AppIcon.icns"))
    assert_true(@fs.read_text("\{app}/Info.plist").contains("AccentColor"))
    // And the manifest's locales as its own, in which the system offers it.
    assert_true(
      @fs.read_text("\{app}/Info.plist").contains("<string>ur</string>"),
    )
    let model = "\{dir}/Sources/MacApp/Model.swift"
    @fs.write_text(
      model,
      @fs.read_text(model) + "\nlet broken: Int = \"not a number\"\n",
      create_mode=CreateOrTruncate,
    )
    let (code, out) = tide(exe, ["check", dir])
    assert_eq((code, code_of(out)), (17, "build_failed"))
    guard field(out, "error") is String(error) else { fail("no error") }
    assert_true(error.contains("swift test"), msg=error)
    assert_true(error.contains("Model.swift"), msg=error)
    assert_true(error.contains(".build/tide/logs/1-swift.log"), msg=error)
  })
}

///|
async test "check refuses an app of its own Brief that keeps the starter's tasks and scenarios, before building anything" {
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = "\{scratch}/Guide"
    let (code, out) = tide(exe, [
      "new", dir, "--name", "Guide", "--bundle-id", "com.example.guide", "--platforms",
      "macos",
    ])
    assert_eq(code, 0, msg=out.stringify())
    let plan = "\{dir}/design/plan.md"
    @fs.write_text(
      plan,
      @fs.read_text(plan).replace(
        old="A personal to-do list:",
        new="A field guide to the mushrooms of the woods:",
      ),
      create_mode=CreateOrTruncate,
    )
    let (code, out) = tide(exe, ["check", dir])
    assert_eq((code, code_of(out)), (11, "bad_project"), msg=out.stringify())
    guard field(out, "faults") is Array(faults) else { fail("no faults") }
    // Its five of tasks and scenarios, then each of the starter's three
    // concepts with no picked line, nothing said of what it dropped (ADR
    // 0129) or of what opening a part is (ADR 0135), then each with no sketch
    // of its first screen (ADR 0115), and no finish check (ADR 0129).
    assert_eq(faults.length(), 18, msg=out.stringify())
    // Concept A sketched, its PNG under design/sketches: read from there,
    // it is no fault, the other two still are.
    @fs.write_text(
      plan,
      @fs.read_text(plan).replace(
        old="- Follows: Reminders, its inset grouped rows and the one `+` in the bar.\n",
        new="- Follows: Reminders, its inset grouped rows and the one `+` in the bar.\n- Sketch: `design/sketches/a.png`\n- Picked: \"A field guide's plate.\" It answers at a glance.\n- Dropped: nothing\n- Opens: the plate turns to the kind held, its marks named on it.\n",
      ),
      create_mode=CreateOrTruncate,
    )
    @fs.mkdir("\{dir}/design/sketches", recursive=true, allow_existing=true)
    @fs.write_text(
      "\{dir}/design/sketches/a.png",
      "png",
      create_mode=CreateOrTruncate,
    )
    let (_, sketched) = tide(exe, ["check", dir])
    let said = sketched.stringify()
    assert_false(said.contains("concept A"), msg=said)
    assert_true(said.contains("concept B names no `Sketch:`"), msg=said)
    assert_true(
      field(faults[0], "message") is String(m) &&
      m.contains("core tasks are still the starter's"),
    )
    for i, letter in ["A", "B", "C"] {
      assert_true(
        field(faults[7 + 3 * i], "message") is String(m) &&
        m.contains("concept \{letter} names no `Opens:`"),
        msg=out.stringify(),
      )
      assert_true(
        field(faults[14 + i], "message") is String(m) &&
        m.contains("concept \{letter} names no `Sketch:`"),
        msg=out.stringify(),
      )
    }
    // The undo bar its tasks do not name, in its screens and its tests.
    assert_true(
      field(faults[3], "message") is String(m) &&
      m.contains("the starter's undo bar") &&
      m.contains("Sources/GuideApp/Screens.swift") &&
      m.contains("Tests/GuideAppTests/StarterListTests.swift"),
      msg=out.stringify(),
    )
    assert_false(@fs.exists("\{dir}/.build/tide/logs"))
  })
}

///|
/// scripts/qa-preflight.sh on the project at `dir`, asking `exe`: its exit
/// code and stdout.
async fn preflight(exe : String, dir : String) -> (Int32, String) {
  let ran = @process.run(
    "scripts/qa-preflight.sh",
    [dir],
    // One module cache for every project of a run: the system's modules are
    // read from their interfaces once for each platform.
    extra_env={
      "TIDE_XCODE": exe,
      "PREFLIGHT_MODULE_CACHE": "\{@env.current_dir().unwrap()}/_build/preflight-modules",
    },
    stdin=Empty,
    stdout=Collect,
    accepted_exit_code=_ => true,
  )
  (ran.exit_code, ran.stdout_text())
}

///|
async test "the QA trial's pre-flight passes a fresh project unbuilt, and names a compile error only one platform's code holds" {
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = todo(exe, scratch)
    let (code, out) = preflight(exe, dir)
    assert_eq(code, 0, msg=out)
    assert_true(out.contains("preflight: sources pass in "), msg=out)
    assert_true(out.contains("preflight: iOS pass in "), msg=out)
    assert_true(out.contains("preflight: macOS pass in "), msg=out)
    // A cut made before `check --no-build`: it answers `usage` to it.
    let old = "\{scratch}/old-tide-xcode"
    let answers =
      #|#!/bin/sh
      #|[ "$1" = --version ] && echo 'tide-xcode 0.1.111' && exit 0
      #|echo '{"error":"unexpected argument","faults":[{"code":"usage","message":"unexpected argument"}]}'
      #|exit 2
    @fs.write_text(old, answers)
    @fs.chmod(old, 0o755)
    let (code, out) = preflight(old, dir)
    assert_eq(code, 0, msg=out)
    assert_true(
      out.contains(
        "preflight: sources skipped: tide-xcode 0.1.111 has no check --no-build",
      ),
      msg=out,
    )
    assert_true(out.contains("preflight: iOS pass in "), msg=out)
    assert_true(out.contains("preflight: macOS pass in "), msg=out)
    let model = "\{dir}/Sources/TodoApp/Model.swift"
    @fs.write_text(
      model,
      @fs.read_text(model) +
      "#if os(iOS)\nfunc broken(_ b: Bool) -> Int { if b { return 1 } }\n#endif\n",
      create_mode=CreateOrTruncate,
    )
    let (code, out) = preflight(exe, dir)
    assert_eq(code, 1, msg=out)
    assert_true(out.contains("Model.swift:"), msg=out)
    assert_true(out.contains("error: missing return"), msg=out)
    assert_true(out.contains("preflight: iOS fail in "), msg=out)
    assert_true(out.contains("preflight: macOS pass in "), msg=out)
  })
}

///|
async test "the QA trial's pre-flight names a key the sources use that the string catalog has no entry for, in check's own words, building nothing" {
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = todo(exe, scratch)
    @fs.write_text(
      "\{dir}/Sources/TodoApp/Empty.swift",
      "import SwiftUI\n\nstruct Empty: View {\n    var body: some View { Text(\"No Mushroom Found\", bundle: .module) }\n}\n",
      create_mode=CreateOrTruncate,
    )
    let (code, out) = preflight(exe, dir)
    assert_eq(code, 1, msg=out)
    assert_true(
      out.contains(
        "the string catalog has no entry for 1 key(s) the app's sources use: \"No Mushroom Found\": no entry in Sources/TodoApp/Localizable.xcstrings, used at Sources/TodoApp/Empty.swift:4",
      ),
      msg=out,
    )
    assert_true(out.contains("preflight: sources fail in "), msg=out)
    let (code, out) = tide(exe, ["check", dir, "--no-build"])
    assert_eq((code, code_of(out)), (17, "build_failed"), msg=out.stringify())
    // A plan check refuses too: both are named, the plan's first.
    let plan = "\{dir}/design/plan.md"
    @fs.write_text(
      plan,
      @fs.read_text(plan).replace(
        old="A personal to-do list:",
        new="A field guide to the mushrooms of the woods:",
      ),
      create_mode=CreateOrTruncate,
    )
    let (code, out) = tide(exe, ["check", dir, "--no-build"])
    assert_eq((code, code_of(out)), (11, "bad_project"), msg=out.stringify())
    guard field(out, "faults") is Array(faults) else { fail("no faults") }
    assert_true(
      field(faults[faults.length() - 1], "message") is String(m) &&
      m.contains("\"No Mushroom Found\": no entry"),
      msg=out.stringify(),
    )
    assert_false(@fs.exists("\{dir}/.build/tide/logs"))
  })
}

///|
async test "a LabelStyle and a ButtonStyle written as Apple writes them compile in the app library, of a fresh project and of an upgraded one whose own module reads the old `Configuration.value`" {
  let exe = binary()
  let styles =
    #|import SwiftUI
    #|
    #|struct BesideItsMark: LabelStyle {
    #|    func makeBody(configuration: Configuration) -> some View {
    #|        HStack { configuration.icon; configuration.title }
    #|    }
    #|}
    #|
    #|struct Pressed: ButtonStyle {
    #|    func makeBody(configuration: Configuration) -> some View {
    #|        configuration.label.opacity(configuration.isPressed ? 0.5 : 1)
    #|    }
    #|}
    #|
  @scratch.with_dir("project", async fn(scratch) {
    let fresh = todo(exe, scratch)
    @fs.write_text(
      "\{fresh}/Sources/TodoApp/Styles.swift",
      styles,
      create_mode=CreateOrTruncate,
    )
    let (code, out) = preflight(exe, fresh)
    assert_eq(code, 0, msg=out)
    let old = "\{scratch}/MacApp"
    let _ = @process.run("cp", ["-R", "fixtures/old-layout/MacApp", old])
    let own =
      #|import Foundation
      #|
      #|public struct Weather {
      #|    let token: String?
      #|    public init(token: String? = Configuration.value("WEATHER_TOKEN")) { self.token = token }
      #|}
      #|
    @fs.write_text(
      "\{old}/Sources/MacAppApp/Weather.swift",
      styles + own,
      create_mode=CreateOrTruncate,
    )
    let (code, out) = tide(exe, ["upgrade", old])
    assert_eq(code, 0, msg=out.stringify())
    let (code, out) = preflight(exe, old)
    assert_eq(code, 0, msg=out)
  })
}

///|
async test "version raises the build and app version and upgrades; a conflict in an edited file blocks, and a rollback undoes it whole" {
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = todo(exe, scratch)
    let manifest = @fs.read_text("\{dir}/tide-xcode.json")
    let (code, out) = tide(exe, ["version", dir, "--bump", "minor", "--dry-run"])
    assert_eq(code, 0, msg=out.stringify())
    assert_eq((field(out, "app_version"), field(out, "build")), ("1.1.0", 2))
    assert_eq(@fs.read_text("\{dir}/tide-xcode.json"), manifest)
    let (code, out) = tide(exe, ["version", dir, "--bump", "minor"])
    assert_eq((code, field(out, "status")), (0, "current"))
    assert_eq(actions(out).get("project.yml"), Some("update"))
    let yaml = @fs.read_text("\{dir}/project.yml")
    assert_true(yaml.contains("MARKETING_VERSION: \"1.1.0\""))
    assert_true(yaml.contains("CURRENT_PROJECT_VERSION: \"2\""))
    assert_true(
      @fs.read_text("\{dir}/tide-xcode.json").contains(
        "\"app_version\": \"1.1.0\"",
      ),
    )
    // The owner edits project.yml; the next version conflicts with it.
    let mine = yaml + "# my own setting\n"
    @fs.write_text("\{dir}/project.yml", mine, create_mode=CreateOrTruncate)
    let bumped = @fs.read_text("\{dir}/tide-xcode.json")
    let (code, out) = tide(exe, ["version", dir, "--to", "2.0"])
    assert_eq(
      (code, field(out, "status")),
      (20, "conflict"),
      msg=out.stringify(),
    )
    assert_eq(field(out, "conflicts"), ["project.yml"])
    assert_eq(@fs.read_text("\{dir}/project.yml"), mine)
    assert_true(
      @fs.read_text("\{dir}/project.yml.tide-new").contains(
        "MARKETING_VERSION: \"2.0\"",
      ),
    )
    let (code, out) = tide(exe, ["upgrade", dir, "--rollback"])
    assert_eq(code, 0, msg=out.stringify())
    assert_eq(field(out, "restored"), ["tide-xcode.json"])
    assert_eq(@fs.read_text("\{dir}/tide-xcode.json"), bumped)
    assert_eq(@fs.read_text("\{dir}/project.yml"), mine)
    assert_false(@fs.exists("\{dir}/project.yml.tide-new"))
    let (code, out) = tide(exe, ["version", dir, "--to", "1.0.9"])
    assert_eq((code, code_of(out)), (11, "bad_project"))
    assert_eq(@fs.read_text("\{dir}/tide-xcode.json"), bumped)
  })
}

///|
/// The project at `dir` made ready to deliver: its team, and its listing's
/// URLs and descriptions written.
async fn fill_in(dir : String) -> Unit {
  redeclare(dir, "team", "ABCDE12345")
  let path = "\{dir}/store/listing.json"
  guard @json.parse(@fs.read_text(path)) is Object(o) &&
    o.get("editions") is Some(Object(editions)) else {
    fail("no listing")
  }
  o["privacy_url"] = "https://example.com/privacy"
  o["support_url"] = "https://example.com/support"
  for _, locales in editions {
    guard locales is Object(locales) else { fail("no locales") }
    for _, text in locales {
      guard text is Object(text) else { fail("no text") }
      text["description"] = "Keep track of what to do."
    }
  }
  @fs.write_text(
    path,
    Json::object(o).stringify(),
    create_mode=CreateOrTruncate,
  )
}

///|
async test "readiness answers each target's signing and every gap: blocked until the team and listing are written, device checks pending" {
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = todo(exe, scratch)
    let (code, out) = tide(exe, ["release", "readiness", dir])
    assert_eq(
      (code, field(out, "status")),
      (20, "blocked"),
      msg=out.stringify(),
    )
    guard field(out, "signing") is Array(signing) else { fail("no signing") }
    assert_eq(signing.length(), 2)
    assert_eq(field(signing[0], "bundle_id"), "com.example.todo")
    let blocking = (out : Json) => {
      guard field(out, "gaps") is Array(gaps) else { return [] }
      // The iPhone and iPad screenshots no host here draws block apart.
      gaps
      .filter(g => {
        field(g, "weight") == "blocking" &&
        !(field(g, "key") is String(k) && k.has_prefix("store.screenshots."))
      })
      .map(g => field(g, "key").stringify())
    }
    assert_eq(blocking(out), [
      "\"signing.team\"", "\"listing.privacy_url\"", "\"listing.support_url\"", "\"listing.main.en.description\"",
      "\"listing.main.zh-Hans.description\"",
    ])
    fill_in(dir)
    let (code, _) = tide(exe, ["upgrade", dir])
    assert_eq(code, 0)
    // A required-reason API the privacy manifest does not declare blocks.
    let model = "\{dir}/Sources/TodoApp/Model.swift"
    @fs.write_text(
      model,
      @fs.read_text(model) +
      "\nlet lastOpened = UserDefaults.standard.double(forKey: \"lastOpened\")\n",
      create_mode=CreateOrTruncate,
    )
    let (code, out) = tide(exe, ["release", "readiness", dir])
    assert_eq(code, 20)
    assert_eq(blocking(out), [
      "\"privacy.api.NSPrivacyAccessedAPICategoryUserDefaults\"",
    ])
    let privacy = "\{dir}/App/PrivacyInfo.xcprivacy"
    @fs.write_text(
      privacy,
      @fs.read_text(privacy).replace(
        old="<key>NSPrivacyAccessedAPITypes</key>\n\t<array/>",
        new="<key>NSPrivacyAccessedAPITypes</key>\n\t<array><dict><key>NSPrivacyAccessedAPIType</key><string>NSPrivacyAccessedAPICategoryUserDefaults</string><key>NSPrivacyAccessedAPITypeReasons</key><array><string>CA92.1</string></array></dict></array>",
      ),
      create_mode=CreateOrTruncate,
    )
    let (code, out) = tide(exe, ["release", "readiness", dir])
    assert_eq(blocking(out), [])
    assert_true(out.stringify().contains("\"device.launch\""))
    // Every display has its host now (ADR 0016): none taken yet is one
    // pending gap, iPhone and iPad among them.
    assert_eq(gaps_of(out, "store.screenshots"), [
      ("store.screenshots", "pending"),
    ])
    assert_eq((code, field(out, "status")), (0, "ready"), msg=out.stringify())
  })
}

///|
async test "rehearse archives unsigned and names what it would upload, uploading nothing; submit and publish are the owner's" {
  guard !mutated() else { return }
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = "\{scratch}/Mac"
    let (code, _) = tide(exe, [
      "new", dir, "--name", "Mac", "--bundle-id", "com.example.mac", "--platforms",
      "macos",
    ])
    assert_eq(code, 0)
    built_as_starter(dir, at=".build/tide/scenes/main")
    fill_in(dir)
    let (code, out) = tide(exe, ["version", dir, "--to", "1.2.0"])
    assert_eq(code, 0, msg=out.stringify())
    let (code, out) = tide(exe, ["release", "screenshots", dir])
    assert_eq(code, 0, msg=out.stringify())
    let (code, out) = tide(exe, ["release", "rehearse", dir])
    assert_eq((code, field(out, "status")), (0, "ready"), msg=out.stringify())
    assert_eq(field(out, "uploaded"), false)
    guard field(out, "would_upload") is Array([sent]) else {
      fail("not one upload: \{out.stringify()}")
    }
    assert_eq(field(sent, "sends"), "Mac.pkg")
    // And the screenshots it would send beside it: one of each core flow's
    // scenario, as the listing starts, on the Mac display, in English.
    guard field(out, "screenshots") is Array(shots) else {
      fail("no screenshots: \{out.stringify()}")
    }
    assert_eq(shots.map(s => field(s, "scenario")), [
      "add-item", "edit-item", "complete-item",
    ])
    assert_true(
      shots
      .iter()
      .all(s => {
        field(s, "display") == "mac" && field(s, "store_locale") == "en-US"
      }),
    )
    assert_eq(field(sent, "bundle_id"), "com.example.mac")
    assert_eq(
      (field(sent, "app_version"), field(sent, "build")),
      ("1.2.0", "2"),
    )
    guard field(sent, "archive") is String(archive) else { fail("no archive") }
    assert_true(@fs.exists("\{archive}/Products/Applications/Mac.app"))
    // An archive that disagrees with the manifest blocks.
    redeclare(dir, "build", 9)
    let (code, out) = tide(exe, ["release", "rehearse", dir])
    assert_eq(code, 20)
    assert_true(out.stringify().contains("export.Mac-macOS.version"))
    for verb in ["submit", "publish"] {
      let (code, out) = tide(exe, ["release", verb, dir])
      assert_eq((code, code_of(out)), (18, "owner_only"))
      guard field(out, "error") is String(error) else { fail("no error") }
      assert_true(error.contains("the owner's own action"), msg=error)
      assert_true(error.contains("sends nothing"), msg=error)
    }
  })
}

///|
/// Whether `path` is none of the repo's own source: a build's, a tool's
/// copy of the tree (slimfit's `.slimfit/out`) or a dependency's.
fn not_source(path : String) -> Bool {
  path.contains("_build") ||
  path.contains(".build") ||
  path.contains(".git") ||
  path.contains(".slimfit") ||
  path.contains(".mooncakes") ||
  path.contains("node_modules")
}

///|
async test "no request can reach App Store Connect: no package imports a network client" {
  let found = []
  let read = Ref(0)
  // The WebDriver endpoint (ADR 0011) listens on 127.0.0.1 and is served by
  // service, the one package that may import a network library: its sources
  // open no connection of their own, which the loop below holds it to.
  let listener = "./service"
  @fs.walk(".", exclude=not_source, (path, names) => {
    for name in names {
      if name == "moon.pkg" {
        read.val += 1
        let text = @fs.read_text("\{path}/\{name}")
        for
          client in [
            "async/http", "async/socket", "async/tls", "async/websocket",
          ] {
          if text.contains(client) && path != listener {
            found.push("\{path}: \{client}")
          }
        }
      } else if path == listener && name.has_suffix(".mbt") {
        let text = @fs.read_text("\{path}/\{name}")
        for
          client in [
            "@http.get", "@http.post", "@http.put", "@http.Client", "@socket.Tcp::connect",
            "@socket.connect", "@tls.", "Conn::connect", "@websocket.connect",
          ] {
          if text.contains(client) {
            found.push("\{path}/\{name}: \{client}")
          }
        }
      }
    }
  })
  assert_eq(found, [])
  assert_true(read.val >= 9, msg="read \{read.val} moon.pkg")
}

///|
async test "one maker of scratch directories: only scratch/scratch.mbt calls tmpdir, so each is removed" {
  let call = "@fs." + "tmpdir("
  let found = []
  @fs.walk(".", exclude=not_source, (path, names) => {
    for name in names {
      let file = "\{path}/\{name}"
      if name.has_suffix(".mbt") &&
        file != "./scratch/scratch.mbt" &&
        @fs.read_text(file).contains(call) {
        found.push(file)
      }
    }
  })
  assert_eq(found, [])
}

///|
async test "effect packages: only service, scratch and the binary import moonbitlang/core/async outside their tests" {
  let found = []
  @fs.walk(".", exclude=not_source, (path, names) => {
    if !names.contains("moon.pkg") ||
      path == "./service" ||
      path == "./scratch" ||
      path == "./cmd/main" {
      return
    }
    // Each import block, and what follows its brace: ` for "test"` or
    // ` for "wbtest"` marks a test's.
    let blocks = @fs.read_text("\{path}/moon.pkg").split("import {").drop(1)
    for block in blocks {
      guard block.find("}") is Some(end) else { continue }
      let after = block[end + 1:].trim_start()
      if !after.has_prefix("for \"") &&
        block[:end].contains("moonbitlang/core/async") {
        found.push(path)
      }
    }
  })
  assert_eq(found, [])
}

///|
/// The listing of the project at `dir`, each locale of its main edition
/// naming `names` for its screenshots.
async fn name_screenshots(dir : String, names : Array[String]) -> Unit {
  let path = "\{dir}/store/listing.json"
  guard @json.parse(@fs.read_text(path)) is Object(o) &&
    o.get("editions") is Some(Object(editions)) &&
    editions.get("main") is Some(Object(locales)) else {
    fail("no listing")
  }
  for _, text in locales {
    guard text is Object(text) else { fail("no text") }
    text["screenshots"] = ToJson::to_json(names)
  }
  @fs.write_text(
    path,
    Json::object(o).stringify(),
    create_mode=CreateOrTruncate,
  )
}

///|
/// A new macOS-only project `Mac` at `<root>/Mac`: its directory.
async fn mac(exe : String, root : String) -> String {
  let dir = "\{root}/Mac"
  let (code, out) = tide(exe, [
    "new", dir, "--name", "Mac", "--bundle-id", "com.example.mac", "--platforms",
    "macos",
  ])
  guard code == 0 else { fail("new exited \{code}: \{out.stringify()}") }
  dir
}

///|
/// The file `path` of the project at `dir` written as `text`, its ledger
/// recording it as tide-xcode's own: what an older template wrote.
async fn as_written(dir : String, path : String, text : String) -> Unit {
  @fs.write_text("\{dir}/\{path}", text, create_mode=CreateOrTruncate)
  reledger(dir, files => files[path] = Json::string(@project.digest(text)))
}

///|
/// The project at `dir` as a tide-xcode that never wrote `path` left it:
/// no such file, and none in its ledger.
async fn never_written(dir : String, path : String) -> Unit {
  @fs.remove("\{dir}/\{path}")
  reledger(dir, files => files.remove(path))
}

///|
/// The ledger of the project at `dir`, its files' digests changed by `edit`.
async fn reledger(dir : String, edit : (Map[String, Json]) -> Unit) -> Unit {
  let ledger = "\{dir}/.tide/ledger.json"
  guard @json.parse(@fs.read_text(ledger)) is Object(o) &&
    o.get("files") is Some(Object(files)) else {
    fail("no ledger")
  }
  edit(files)
  @fs.write_text(
    ledger,
    Json::object(o).stringify(),
    create_mode=CreateOrTruncate,
  )
}

///|
/// The keys of the gaps in `out` whose key starts with `prefix`, each with
/// its weight.
fn gaps_of(out : Json, prefix : String) -> Array[(String, String)] {
  guard field(out, "gaps") is Array(gaps) else { return [] }
  gaps.filter_map(g => {
    guard field(g, "key") is String(k) &&
      field(g, "weight") is String(w) &&
      k.has_prefix(prefix) else {
      return None
    }
    Some((k, w))
  })
}

///|
async test "release screenshots draws each display on its own platform's host, the Mac's by the macOS host, and stops without the iOS host's credentials; an undeclared scenario is refused" {
  guard !mutated() else { return }
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = "\{scratch}/Todo"
    let (code, _) = tide(exe, [
      "new", dir, "--name", "Todo", "--bundle-id", "com.example.todo", "--locales",
      "en,zh-Hans", "--platforms", "macos,ios,ipados",
    ])
    assert_eq(code, 0)
    built_as_starter(dir, at=".build/tide/scenes/main")
    fill_in(dir)
    let (code, _) = tide(exe, ["upgrade", dir])
    assert_eq(code, 0)
    let undrawn = (out : Json) => {
      gaps_of(out, "store.screenshots.").filter(g => !g.0.contains(".mac."))
    }
    // Without the iOS host's signing credentials, whatever this machine has.
    let unsigned = Map::from_array([
      ("APPLE_DEV_P12_B64", ""),
      ("APPLE_DEV_P12_PASSWORD", ""),
      ("APPLE_DEV_TEAM", ""),
    ])
    // A scenario the project does not declare: refused by the first host,
    // the macOS host, naming it; nothing is drawn.
    name_screenshots(dir, ["complete-item", "no-such-scenario"])
    let (code, out) = tide(exe, ["release", "screenshots", dir], env=unsigned)
    assert_eq((code, code_of(out)), (11, "bad_project"), msg=out.stringify())
    guard field(out, "error") is String(error) else { fail("no error") }
    assert_true(error.contains("`no-such-scenario`"), msg=error)
    assert_true(error.contains("complete-item"), msg=error)
    assert_false(@fs.exists("\{dir}/store/screenshots"))
    // The iPhone and iPad displays are the iOS host's: without its
    // credentials it stops with the fix, and nothing replaces the
    // screenshots, the Mac's drawn by then among them.
    name_screenshots(dir, ["complete-item", "detail"])
    let (code, out) = tide(exe, ["release", "screenshots", dir], env=unsigned)
    assert_eq((code, code_of(out)), (17, "build_failed"), msg=out.stringify())
    assert_true(
      out.stringify().contains("the iOS host drew nothing"),
      msg=out.stringify(),
    )
    assert_false(@fs.exists("\{dir}/store/screenshots"))
    // The Mac display alone, the project targeting macOS alone.
    let manifest = "\{dir}/tide-xcode.json"
    let targets = @fs.read_text(manifest)
    guard @json.parse(targets) is Object(o) else { fail("no manifest") }
    o["platforms"] = ["macOS"]
    @fs.write_text(
      manifest,
      Json::object(o).stringify(),
      create_mode=CreateOrTruncate,
    )
    assert_eq(tide(exe, ["upgrade", dir]).0, 0)
    let (code, out) = tide(exe, ["release", "screenshots", dir], env=unsigned)
    @fs.write_text(manifest, targets, create_mode=CreateOrTruncate)
    assert_eq(tide(exe, ["upgrade", dir]).0, 0)
    assert_eq(field(out, "status"), "drawn", msg=out.stringify())
    assert_eq(code, 0, msg=out.stringify())
    guard field(out, "screenshots") is Array(shots) else { fail("no shots") }
    // 2 scenarios, 2 locales, the Mac display alone.
    assert_eq(shots.length(), 4)
    for s in shots {
      guard field(s, "display") is String(display) &&
        field(s, "path") is String(path) &&
        field(s, "sha256") is String(digest) &&
        field(s, "host") is String(host) else {
        fail("a screenshot without its display, path or host")
      }
      assert_eq((display, host), ("mac", "macOS"))
      let png = @project.png_size(@fs.read_binary("\{dir}/\{path}"))
      assert_eq(png, Some((2880, 1800, false)), msg=path)
      assert_eq(digest.length(), 64)
    }
    assert_false(@fs.exists("\{dir}/store/screenshots/main/en/iphone-6.3"))
    assert_false(@fs.exists("\{dir}/store/screenshots/main/en/ipad-13"))
    // Each locale draws its own words: no two images alike but by chance.
    let en = "\{dir}/store/screenshots/main/en/mac/01-complete-item.png"
    let zh = "\{dir}/store/screenshots/main/zh-Hans/mac/01-complete-item.png"
    assert_true(@fs.read_binary(en) != @fs.read_binary(zh))
    let (code, out) = tide(exe, ["release", "readiness", dir])
    assert_eq(code, 20)
    assert_eq(
      gaps_of(out, "store.screenshots").filter(g => g.0.contains(".mac.")),
      [],
    )
    // iPhone Duo's are advised until App Store Connect requires them.
    assert_true(
      undrawn(out).all(g => {
        g.1 == "blocking" || (g.0.contains(".iphone-duo-") && g.1 == "advised")
      }),
    )
    assert_eq(undrawn(out).length(), 2 * 2 * 4)
    // An AppKit image of App Store Connect's iPhone size at an iPhone path,
    // which the record names no host of, fills nothing: the gap stays.
    @fs.mkdir(
      "\{dir}/store/screenshots/main/en/iphone-6.3",
      recursive=true,
      allow_existing=true,
    )
    @fs.write_binary(
      "\{dir}/store/screenshots/main/en/iphone-6.3/01-complete-item.png",
      @fs.read_binary(en),
      create_mode=CreateOrTruncate,
    )
    let (_, out) = tide(exe, ["release", "readiness", dir])
    assert_true(
      undrawn(out).contains(
        ("store.screenshots.main.en.iphone-6.3.complete-item", "blocking"),
      ),
    )
    // A screenshot of a size App Store Connect does not take, and a missing
    // one, block.
    @fs.write_binary(
      en,
      b"\x89PNG\r\n\x1a\n\x00\x00\x00\x0dIHDR\x00\x00\x01\x00\x00\x00\x01\x00\x08\x02",
      create_mode=CreateOrTruncate,
    )
    @fs.remove(zh)
    let (code, out) = tide(exe, ["release", "readiness", dir])
    assert_eq(code, 20)
    assert_eq(
      gaps_of(out, "store.screenshots").filter(g => g.0.contains(".mac.")),
      [
        ("store.screenshots.main.en.mac.complete-item", "blocking"),
        ("store.screenshots.main.zh-Hans.mac.complete-item", "blocking"),
      ],
    )
  })
}

///|
async test "release screenshots names a scenario whose expectations fail once, however many editions draw it" {
  guard !mutated() else { return }
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = "\{scratch}/Todo"
    let (code, _) = tide(exe, [
      "new", dir, "--name", "Todo", "--bundle-id", "com.example.todo", "--platforms",
      "macos",
    ])
    assert_eq(code, 0)
    built_as_starter(dir, at=".build/tide/scenes/main")
    built_as_starter(dir, at=".build/tide/scenes/cn")
    redeclare(dir, "editions", ["main", "cn"])
    let (code, _) = tide(exe, ["upgrade", dir])
    assert_eq(code, 0)
    fill_in(dir)
    // The cn edition's listing, its main's, both naming `complete-item`.
    name_screenshots(dir, ["complete-item"])
    let path = "\{dir}/store/listing.json"
    guard @json.parse(@fs.read_text(path)) is Object(o) &&
      o.get("editions") is Some(Object(editions)) &&
      editions.get("main") is Some(main) else {
      fail("no listing")
    }
    editions["cn"] = main
    @fs.write_text(
      path,
      Json::object(o).stringify(),
      create_mode=CreateOrTruncate,
    )
    let scenarios = "\{dir}/Sources/TodoApp/Scenarios.swift"
    let text = @fs.read_text(scenarios)
    let broken = text.replace(
      old="expect: [.screen(\"list\"), .shows(\"item-third\")]",
      new="expect: [.screen(\"list\"), .shows(\"no-such-item\")]",
    )
    assert_true(broken != text)
    @fs.write_text(scenarios, broken, create_mode=CreateOrTruncate)
    let (code, out) = tide(exe, ["release", "screenshots", dir])
    assert_eq((code, field(out, "status")), (0, "drawn"), msg=out.stringify())
    assert_eq(field(out, "failing"), ["complete-item"], msg=out.stringify())
  })
}

///|
async test "a replay around a version that keeps every scenario passes; a template change that breaks one names it and blocks, and a rollback is the way back" {
  guard !mutated() else { return }
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = mac(exe, scratch)
    built_as_starter(dir)
    let (code, out) = tide(exe, ["version", dir, "--bump", "patch", "--replay"])
    assert_eq((code, field(out, "status")), (0, "current"), msg=out.stringify())
    assert_eq(field(field(out, "replay"), "changed"), [])
    assert_eq(
      field(field(out, "replay"), "scenarios"),
      Json::number(@project.starter_scenarios().length().to_double()),
    )
    // An older template added another item in `add-item`: this build's
    // template changes what that scenario reaches.
    let path = "Sources/MacApp/Sample.swift"
    let current = @fs.read_text("\{dir}/\{path}")
    let older = current.replace(
      old="Pick up the birthday cake",
      new="Pick up the cake",
    )
    as_written(dir, path, older)
    let (code, out) = tide(exe, ["upgrade", dir, "--replay"])
    assert_eq(
      (code, field(out, "status")),
      (20, "changed"),
      msg=out.stringify(),
    )
    guard field(field(out, "replay"), "changed") is Array([changed]) else {
      fail("not one scenario changed: \{out.stringify()}")
    }
    assert_eq(field(changed, "scenario"), "add-item")
    let what = field(changed, "what").stringify()
    assert_true(what.contains("Pick up the birthday cake"), msg=what)
    assert_true(what.contains("element `item-1`"), msg=what)
    assert_eq(@fs.read_text("\{dir}/\{path}"), current)
    let (code, out) = tide(exe, ["upgrade", dir, "--rollback"])
    assert_eq((code, field(out, "restored")), (0, [path]), msg=out.stringify())
    assert_eq(@fs.read_text("\{dir}/\{path}"), older)
    // A project whose scenarios do not build is refused before anything is
    // written.
    let model = "\{dir}/Sources/MacApp/Model.swift"
    let broken = @fs.read_text(model) + "\nlet broken: Int = \"not a number\"\n"
    @fs.write_text(model, broken, create_mode=CreateOrTruncate)
    redeclare(dir, "build", 9)
    let ledger = @fs.read_text("\{dir}/.tide/ledger.json")
    let (code, out) = tide(exe, ["upgrade", dir, "--replay"])
    assert_eq((code, code_of(out)), (17, "build_failed"), msg=out.stringify())
    guard field(out, "error") is String(error) else { fail("no error") }
    assert_true(error.contains("it wrote nothing"), msg=error)
    assert_true(error.contains("Model.swift"), msg=error)
    assert_eq(@fs.read_text("\{dir}/.tide/ledger.json"), ledger)
    let (code, _) = tide(exe, ["upgrade", dir, "--replay", "--dry-run"])
    assert_eq(code, 2)
  })
}

///|
async test "measure times the budget on a fresh generated app with its samples and verdict; a deliberately slow screen is over budget" {
  guard !mutated() else { return }
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = mac(exe, scratch)
    let copy = measured_as_starter(dir)
    let (code, out) = tide(exe, ["measure", dir, "--samples", "3"])
    assert_true(code == 0 || code == 20, msg=out.stringify())
    assert_true(@fs.exists("\{copy}/Package.swift"), msg=copy)
    let report = field(out, "report")
    assert_eq(field(field(report, "switchScreen"), "count"), 3)
    assert_eq(built_by(report), Json::string(@hostbuild.runtime_digest))
    assert_eq(field(field(report, "switchState"), "failures"), 0)
    assert_eq(field(field(report, "budget"), "switch_screen"), 100)
    guard field(field(report, "editToVisible"), "samples") is Array(edits) else {
      fail("no edits: \{out.stringify()}")
    }
    assert_eq(edits.length(), 3, msg=out.stringify())
    // The detail screen sleeps 250 ms each time it is drawn.
    let screens = "\{dir}/Sources/MacApp/Screens.swift"
    let drawn = @fs.read_text(screens)
    let slow = drawn.replace(
      old="        GeometryReader { pane in ScrollViewReader { proxy in\n            Form {\n",
      new="        GeometryReader { pane in ScrollViewReader { proxy in\n            let _ = usleep(250_000)\n            Form {\n",
    )
    assert_true(
      slow != drawn,
      msg="the template's detail screen changed: slow it where it is drawn now",
    )
    @fs.write_text(screens, slow, create_mode=CreateOrTruncate)
    let (code, out) = tide(exe, ["measure", dir, "--samples", "3"])
    assert_eq((code, field(out, "status")), (20, "over_budget"))
    guard field(out, "over") is Array(over) else { fail("no over") }
    assert_true(
      over.iter().any(o => o.stringify().contains("switch_screen")),
      msg=out.stringify(),
    )
    assert_eq(field(field(field(out, "report"), "met"), "switch_screen"), false)
    let (code, out) = tide(exe, ["measure", dir, "--samples", "0"])
    assert_eq((code, code_of(out)), (2, "usage"))
    // Its scenes library speaking module ABI 1, it is refused
    // outdated_runtime, naming upgrade.
    let catalog = "\{dir}/Sources/TideScene/Catalog.swift"
    let text = @fs.read_text(catalog)
    assert_true(text.contains("public static let abi = 2"))
    @fs.write_text(
      catalog,
      text.replace(
        old="public static let abi = 2",
        new="public static let abi = 1",
      ),
      create_mode=CreateOrTruncate,
    )
    let (code, out) = tide(exe, ["measure", dir, "--samples", "1"])
    assert_eq(
      (code, code_of(out)),
      (24, "outdated_runtime"),
      msg=out.stringify(),
    )
    let fix = out.stringify()
    assert_true(fix.contains("tide-xcode upgrade \{dir}"), msg=fix)
  })
}

///|
async test "rollback of an upgrade left in conflict removes the text it offered beside" {
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = todo(exe, scratch)
    let yaml = "\{dir}/project.yml"
    let mine = @fs.read_text(yaml) + "# my own setting\n"
    @fs.write_text(yaml, mine, create_mode=CreateOrTruncate)
    redeclare(dir, "app_version", "1.1.0")
    let (code, _) = tide(exe, ["upgrade", dir])
    assert_eq(code, 20)
    assert_true(@fs.exists("\{yaml}.tide-new"))
    let (code, out) = tide(exe, ["upgrade", dir, "--rollback"])
    assert_eq(code, 0, msg=out.stringify())
    assert_eq(field(out, "removed"), ["project.yml.tide-new"])
    assert_false(@fs.exists("\{yaml}.tide-new"))
    assert_eq(@fs.read_text(yaml), mine)
  })
}

///|
/// The `host_build` a host's record names: this tide-xcode's runtime digest.
fn built_by(record : Json) -> Json {
  field(field(record, "host_build"), "digest")
}

///|
async test "new writes no host into a project: it carries TideScene alone" {
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = mac(exe, scratch)
    for host in @project.retired_hosts {
      assert_false(@fs.exists("\{dir}/\{host}"), msg=host)
    }
    assert_true(@fs.exists("\{dir}/Sources/TideScene/Catalog.swift"))
    let manifest = @fs.read_text("\{dir}/Package.swift")
    assert_false(manifest.contains("TideHost"), msg=manifest)
    assert_false(manifest.contains("tide-host"), msg=manifest)
  })
}

///|
async test "a project the previous release generated measures and replays on this tide-xcode's own host without an upgrade; upgrade retires its host files and rollback brings them back" {
  guard !mutated() else { return }
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = "\{scratch}/MacApp"
    let _ = @process.run("cp", ["-R", "fixtures/old-layout/MacApp", dir])
    built_as_starter(dir)
    let copy = measured_as_starter(dir)
    let host_file = "Sources/TideHost/Host.swift"
    assert_true(@fs.exists("\{dir}/\{host_file}"))
    let (code, out) = tide(exe, ["measure", dir, "--samples", "1"])
    assert_true(code == 0 || code == 20, msg=out.stringify())
    assert_true(@fs.exists("\{copy}/Package.swift"), msg=copy)
    assert_eq(
      built_by(field(out, "report")),
      Json::string(@hostbuild.runtime_digest),
      msg=out.stringify(),
    )
    let record = "\{dir}/replay.json"
    let (code, out) = tide(exe, ["host", dir, "replay", "--out", record])
    assert_eq((code, field(out, "exit")), (0, 0), msg=out.stringify())
    let replay = @json.parse(@fs.read_text(record))
    assert_eq(built_by(replay), Json::string(@hostbuild.runtime_digest))
    assert_eq(field(replay, "host"), "macOS")
    // An edited host file is kept, and named as no longer run.
    let conformance = "Sources/TideConformance/Conformance.swift"
    @fs.write_text(
      "\{dir}/\{conformance}",
      @fs.read_text("\{dir}/\{conformance}") + "// mine\n",
      create_mode=CreateOrTruncate,
    )
    let (code, out) = tide(exe, ["upgrade", dir])
    assert_eq(code, 0, msg=out.stringify())
    assert_eq(actions(out).get(host_file), Some("retire"))
    assert_eq(field(out, "no_longer_run"), [Json::string(conformance)])
    assert_false(@fs.exists("\{dir}/\{host_file}"))
    assert_false(@fs.exists("\{dir}/Sources/tide-host"))
    assert_true(@fs.exists("\{dir}/\{conformance}"))
    let (code, out) = tide(exe, ["upgrade", dir, "--rollback"])
    assert_eq(code, 0, msg=out.stringify())
    assert_true(@fs.exists("\{dir}/\{host_file}"))
    assert_true(@fs.exists("\{dir}/Sources/tide-host/main.swift"))
  })
}

///|
async test "new takes a locale the template has no words for, and upgrade adds one keeping every edit" {
  let exe = binary()
  @scratch.with_dir("project", async fn(scratch) {
    let dir = "\{scratch}/Plants"
    let (code, out) = tide(exe, [
      "new", dir, "--name", "Plants", "--bundle-id", "com.example.plants", "--locales",
      "en,ja",
    ])
    guard code == 0 else { fail("new exited \{code}: \{out.stringify()}") }
    guard field(out, "untranslated") is Array([ja]) &&
      field(ja, "locale") == "ja" &&
      field(ja, "strings") is Number(strings, ..) &&
      strings > 0.0 else {
      fail("no strings of `ja` to translate: \{out.stringify()}")
    }
    let catalog = "\{dir}/Sources/PlantsApp/Localizable.xcstrings"
    let written = @fs.read_text(catalog)
    assert_true(written.contains("\"needs_review\""))
    // The owner translates one string, then adds French.
    guard @json.parse(written) is Object(o) &&
      o.get("strings") is Some(Object(s)) &&
      s.get("Add Item") is Some(Object(add)) &&
      add.get("localizations") is Some(Object(ls)) else {
      fail("no `Add Item` in the catalog: \{written}")
    }
    ls["ja"] = { "stringUnit": { "state": "translated", "value": "追加" } }
    @fs.write_text(
      catalog,
      Json::object(o).stringify(indent=2),
      create_mode=CreateOrTruncate,
    )
    redeclare(dir, "locales", ToJson::to_json(["en", "ja", "fr"]))
    let (code, out) = tide(exe, ["upgrade", dir])
    assert_eq(code, 0, msg=out.stringify())
    assert_eq(
      actions(out).get("Sources/PlantsApp/Localizable.xcstrings"),
      Some("update"),
    )
    assert_eq(actions(out).get("design/design-system.json"), Some("update"))
    let after = @fs.read_text(catalog)
    assert_true(after.contains("追加"))
    guard @json.parse(after) is Object(o) &&
      o.get("strings") is Some(Object(s)) &&
      s.get("Add Item") is Some(Object(add)) &&
      add.get("localizations") is Some(Object(ls)) else {
      fail("no `Add Item` in the catalog")
    }
    assert_eq(
      ls.get("fr"),
      Some({ "stringUnit": { "state": "needs_review", "value": "Add Item" } }),
    )
    assert_true(
      @fs.read_text("\{dir}/design/design-system.json").contains("\"fr\""),
    )
    let (code, out) = tide(exe, ["inspect", dir])
    assert_eq(code, 0)
    assert_eq(field(out, "status"), "current", msg=out.stringify())
  })
}
