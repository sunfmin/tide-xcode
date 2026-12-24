///|
/// Whether a mutant is what runs (`slimfit help mutants-scope`, "A test kept
/// out of mutant runs"): a test that builds the host or a generated project
/// with swift and takes near 30 s or more alone, and the webdriver
/// acceptance, return at once then, so a range's mutants fit factorium's
/// hold bound. What only they would catch wants a fast test beside them.
fn mutated() -> Bool {
  @env.get_env_var("SLIMFIT_MUTANT") is Some(_)
}

///|
/// The real binary's path, once a test of this run has had it built: a build
/// with nothing to do still costs over a second of CPU, and near every test
/// here asks for it.
let built_binary : Ref[String?] = Ref(None)

///|
/// Held while the binary is built: moon runs a package's async tests at once.
let building_binary : @async.Mutex = @async.Mutex()

///|
/// The binary built for native, once a run: the path of its executable.
async fn binary() -> String {
  building_binary.acquire()
  defer building_binary.release()
  if built_binary.val is Some(path) {
    return path
  }
  let built = @process.run(
    "moon",
    ["build", "--target", "native", "cmd/main"],
    stdout=Collect,
    stderr=Collect,
  )
  let path = built
    .stdout_text()
    .split("\n")
    .filter_map(line => {
      let line = line.trim()
      if line.has_suffix("main.exe") {
        line.split(" ").to_array().last().map(path => path.to_owned())
      } else {
        None
      }
    })
  guard path.next() is Some(path) else {
    fail("`moon build` named no main.exe: \{built.stdout_text()}")
  }
  built_binary.val = Some(path)
  path
}

///|
/// What the real binary answers `args`: its exit code, stdout and stderr.
/// `exe` is the binary already built, when a test has it.
async fn run(args : Array[String], exe? : String) -> (Int32, String, String) {
  let exe = match exe {
    Some(exe) => exe
    None => binary()
  }
  let ran = @process.run(
    exe,
    args,
    stdin=Empty,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  (ran.exit_code, ran.stdout_text(), ran.stderr_text())
}

///|
/// `doctor`'s findings but that of this Mac's console session, which
/// who is logged in decides, tested apart.
async fn doctor(exe : String, env : Map[String, String]) -> Json {
  let (code, out) = tide(exe, ["doctor"], env~)
  assert_eq(code, 0)
  guard field(out, "findings") is Array(findings) else {
    fail("no findings: \{out.stringify()}")
  }
  Json::array(
    findings.filter(f => {
      !(field(f, "finding") is String(said) &&
      said.has_prefix("this user has no session"))
    }),
  )
}

///|
async test "doctor answers its findings, exit 0" {
  assert_eq(doctor(binary(), reviewer("review")), [])
}

///|
async test "doctor names a reviewer it cannot start, with the fix" {
  let exe = binary()
  let finding = (env : Map[String, String]) => {
    let out = doctor(exe, env)
    guard out is Array([only]) &&
      field(only, "finding") is String(finding) &&
      field(only, "fix") is String(fix) else {
      fail("not one finding: \{out.stringify()}")
    }
    assert_true(fix.contains("TIDE_XCODE_REVIEWER"), msg=fix)
    finding
  }
  assert_true(
    finding({ "TIDE_XCODE_REVIEWER": "/nonexistent/reviewer" }).contains(
      "is no program this user can run",
    ),
  )
  assert_true(
    finding({ "TIDE_XCODE_REVIEWER": "no-such-reviewer-on-path" }).contains(
      "no-such-reviewer-on-path",
    ),
  )
}

///|
async test "--version names the binary and its stamped version" {
  let (code, out, err) = run(["--version"])
  assert_eq((code, err), (0, ""))
  assert_true(out.has_prefix("\{@core.binary} 0.1.0"), msg=out)
}

///|
async test "--help answers the manual's index" {
  let (code, out, err) = run(["--help"])
  assert_eq((code, err), (0, ""))
  assert_eq(out, manual().index())
}

///|
async test "after a design-system change, tokens --help and upgrade --help name one step: upgrade" {
  let (_, tokens, _) = run(["tokens", "--help"])
  assert_true(
    tokens.contains("whenever the design system changes, run `upgrade`"),
    msg=tokens,
  )
  let (_, upgrade, _) = run(["upgrade", "--help"])
  assert_true(
    upgrade.contains(
      "Run it whenever the manifest or the design system changes",
    ),
    msg=upgrade,
  )
}

///|
async test "a command there is not is refused: usage, exit 2" {
  let (code, out, err) = run(["nosuch"])
  assert_eq((code, err), (2, ""))
  let answer : @core.Answer = @json.from_json(@json.parse(out))
  guard answer is Refused(faults~, ..) && faults.length() == 1 else {
    fail("not one fault: \{out}")
  }
  assert_eq(faults[0].code, Usage)
  assert_eq(
    faults[0].fix,
    "run `\{@core.binary} --help`, then the command with what it takes",
  )
}

///|
test "the manual is whole" {
  @help.check(manual())
}

///|
/// What `argv` asks, as `main` reads it: its `Request`, or the refusal.
fn asked(argv : Array[String]) -> Result[@core.Request, String] {
  match manual().parse(argv, env=Map([])) {
    Run(command, args) => request(command, args)
    Refused(why) => Err(why)
    Answer(_) => Err("an answer, not a request")
  }
}

///|
test "each command's arguments are the request they name" {
  let change : @core.Change = {
    evidence: "e",
    base: None,
    system: "s",
    revision: "r",
    critiques: None,
  }
  let review = ["--evidence", "e", "--system", "s", "--revision", "r"]
  let cases : Array[(Array[String], @core.Request)] = [
    (
      [
        "new", "d", "--name", "N", "--bundle-id", "b.n", "--platforms", "ios, macos,",
      ],
      New(dir="d", options={
        name: "N",
        bundle_id: "b.n",
        summary: "",
        platforms: ["ios", "macos"],
        locales: ["en"],
        editions: ["main"],
      }),
    ),
    (
      ["upgrade", "d", "--resolved", "a", "--resolved", "b", "--replay"],
      Upgrade(
        dir="d",
        verb=Apply(dry_run=false, resolved=["a", "b"], replay=true),
      ),
    ),
    (["starts", "d"], Starts(dir="d")),
    (["reconsider", "d"], Reconsider(dir="d")),
    (["upgrade", "d", "--rollback"], Upgrade(dir="d", verb=Rollback)),
    (
      ["version", "d", "--bump", "minor", "--dry-run"],
      Version(dir="d", bump=Some(Minor), to=None, dry_run=true, replay=false),
    ),
    (
      ["guidance", "--platform", "macos", "--id", "a", "--id", "b"],
      Guidance(
        platform=Some(MacOS),
        kind=None,
        how=None,
        group=None,
        topic=None,
        ids=["a", "b"],
      ),
    ),
    (["review", "request", ..review], Review(Ask(change))),
    (
      ["review", "run", "--request", "q", "--last", "l"],
      Review(Run(request="q", last=Some("l"))),
    ),
    (
      ["review", "check", ..review, "--record", "k", "--base", "o"],
      Review(
        Check(
          { ..change, base: Some("o"), },
          record=Some("k"),
          explanations=None,
        ),
      ),
    ),
    (["live", "d", "--unbind"], Live(dir="d", unbind=true)),
    (["live", "d", "--off"], LiveOff(dir="d")),
    (["live"], LiveList),
    (["service", "install"], Service(Install)),
    (
      [
        "webdriver", "--platform", "ios", "--pool", "live", "--port", "65535", "--parent",
        "7",
      ],
      Webdriver(
        port=65535,
        tide_host="",
        package_dir=None,
        product=None,
        idle=600,
        platform=IOS,
        pool=Live,
        parent=7,
      ),
    ),
  ]
  // A platform goes by Apple's name or its code.
  assert_eq(
    asked(["evidence", "d", "--platform", "macOS", "--platform", "ipados"]),
    Ok(Evidence(dir="d", platforms=[MacOS, IPadOS])),
  )
  assert_eq(asked(["evidence", "d"]), Ok(Evidence(dir="d", platforms=[])))
  // A scenario or a variant named is a draft; either alone is enough.
  assert_eq(
    asked([
      "evidence", "d", "--scenario", "a", "--scenario", "b", "--variant", "v", "--variant",
      "w",
    ]),
    Ok(Draft(dir="d", platforms=[], scenarios=["a", "b"], variants=["v", "w"])),
  )
  assert_eq(
    asked(["evidence", "d", "--variant", "v", "--platform", "macOS"]),
    Ok(Draft(dir="d", platforms=[MacOS], scenarios=[], variants=["v"])),
  )
  for c in cases {
    assert_eq(asked(c.0), Ok(c.1))
  }
}

///|
test "arguments that contradict or lack each other are refused, saying which" {
  let cases : Array[(Array[String], String)] = [
    (["new", "d", "--name", "N"], "--bundle-id"),
    (["version", "d", "--bump", "minor", "--to", "2.0"], "not both"),
    (["version", "d", "--replay", "--dry-run"], "give one"),
    (["upgrade", "d", "--replay", "--dry-run"], "give one"),
    (["upgrade", "d", "--rollback", "--dry-run"], "`upgrade --rollback`"),
    (["upgrade", "d", "--rollback", "--resolved", "a"], "`upgrade --rollback`"),
    (["measure", "d", "--samples", "0"], "positive number"),
    (["evidence", "d", "--platform", "mac"], "not `mac`"),
    (["review", "run"], "--request"),
    (["review", "check", "--evidence", "e"], "`review check`"),
    (["webdriver", "--port", "65536"], "--port"),
    (["webdriver", "--idle", "soon"], "--idle"),
    (["live", "--off"], "directory"),
    (["live", "d", "--off", "--unbind"], "not both"),
  ]
  for c in cases {
    guard asked(c.0) is Err(why) else { fail("not refused: \{c.0.join(" ")}") }
    assert_true(why.contains(c.1), msg=why)
  }
}

///|
async test "new --help marks --name and --bundle-id required" {
  let (code, out, err) = run(["new", "--help"])
  assert_eq((code, err), (0, ""))
  assert_true(out.contains("`--name <name>`: Required."), msg=out)
  assert_true(out.contains("`--bundle-id <bundle-id>`: Required."), msg=out)
}

///|
async test "a command's usage refusal points at that command's --help" {
  let (code, out, err) = run(["new", "d"])
  assert_eq((code, err), (2, ""))
  let answer : @core.Answer = @json.from_json(@json.parse(out))
  guard answer is Refused(faults~, ..) && faults.length() == 1 else {
    fail("not one fault: \{out}")
  }
  assert_eq(faults[0].code, Usage)
  assert_eq(
    faults[0].fix,
    "run `\{@core.binary} new --help`, then the command with what it takes",
  )
}

///|
async test "every command's usage refusal names that command's --help, in its message and fix" {
  let names : Array[String] = []
  for path in manual().paths(served=_ => true) {
    let name = path.1.split("/").filter(part => part != "").to_array()[0].to_owned()
    if !names.contains(name) {
      names.push(name)
    }
  }
  let cases = names.map(name => [name, "--bogus"])
  cases.push(["tokens", "check", "--system", "x"])
  cases.push(["review", "request", "--bogus"])
  for argv in cases {
    let (code, out, err) = run(argv)
    assert_eq((code, err), (2, ""), msg=argv.join(" "))
    let answer : @core.Answer = @json.from_json(@json.parse(out))
    guard answer is Refused(faults~, ..) && faults.length() == 1 else {
      fail("not one fault: \{out}")
    }
    let help = "run `\{@core.binary} \{argv[0]} --help`"
    assert_eq(faults[0].code, Usage)
    assert_eq(faults[0].fix, "\{help}, then the command with what it takes")
    assert_true(faults[0].message.contains(help), msg=out)
  }
}

///|
/// Each topic `text` sends its reader to by `tide-xcode help <topic>`.
fn topics_named(text : String) -> Array[String] {
  text
  .split("\{@core.binary} help ")
  .drop(1)
  .map(after => {
    let name = StringBuilder()
    for c in after {
      guard c is ('a'..<='z' | '-') else { break }
      name.write_char(c)
    }
    name.to_string()
  })
  .filter(name => name != "")
  .to_array()
}

///|
async test "each topic the manual and the starter's sources name is one help answers" {
  let manual = manual()
  let texts = [("the manual", manual.manual())]
  @fs.walk("templates/app", (path, names) => {
    for name in names {
      if name.has_suffix(".swift") || name.has_suffix(".md") {
        let file = "\{path}/\{name}"
        texts.push((file, @fs.read_text(file)))
      }
    }
  })
  let missing = []
  let sources = Ref(0)
  for text in texts {
    let (at, text) = text
    let named = topics_named(text)
    if at.has_suffix(".swift") && !named.is_empty() {
      sources.val += 1
    }
    for topic in named {
      ignore(manual.topic_help(topic)) catch {
        _ => missing.push("\{at}: \{topic}")
      }
    }
  }
  assert_eq(missing, [])
  assert_true(sources.val > 0, msg="no source of the starter names a topic")
}
