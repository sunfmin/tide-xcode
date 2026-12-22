///|
/// One acceptance run at a time: moon runs a package's async tests at once,
/// and each endpoint's host builds the same prototype package.
let one_at_a_time : @async.Mutex = @async.Mutex()

///|
/// The path of the runtime's `tide-host`, once a test of this run built it.
let built_tide_host : Ref[String?] = Ref(None)

///|
/// The `tide-host` the runtime package builds, built once a run: its path.
/// Its caller holds `one_at_a_time`.
async fn tide_host() -> String {
  if built_tide_host.val is Some(path) {
    return path
  }
  let built = @process.run(
    "swift",
    ["build", "--package-path", "runtime", "--product", "tide-host"],
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  if built.exit_code != 0 {
    fail("`swift build` of tide-host failed: \{built.stderr_text()}")
  }
  let bin = @process.run(
    "swift",
    ["build", "--package-path", "runtime", "--show-bin-path"],
    stdout=Collect,
    stderr=Discard,
  )
  let path = bin.stdout_text().trim().to_owned() + "/tide-host"
  built_tide_host.val = Some(path)
  path
}

///|
/// Where the starter's build is kept for `built_as_starter`: under moon's
/// own build output, which git ignores.
let starter_build : String = "_build/starter-build"

///|
/// Whether a test of this run has put the starter's build in `starter_build`.
let starter_is_built : Ref[Bool] = Ref(false)

///|
/// Held while the starter is built.
let building_starter : @async.Mutex = @async.Mutex()

///|
/// Runs `sh -c script` on `args`, failing with what it printed unless it
/// exits 0.
async fn shell(script : String, args : Array[String]) -> Unit {
  let ran = @process.run(
    "sh",
    ["-ec", script, "sh", ..args],
    stdin=Empty,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  if ran.exit_code != 0 {
    fail(
      "`\{script}` exited \{ran.exit_code}: \{ran.stdout_text()}\{ran.stderr_text()}",
    )
  }
}

///|
/// Builds templates/app for macOS, once a run, and keeps a copy of its build
/// directory in `starter_build`.
async fn build_starter() -> Unit {
  building_starter.acquire()
  defer building_starter.release()
  if starter_is_built.val {
    return
  }
  // An acceptance case builds it where it stands too.
  one_at_a_time.acquire()
  defer one_at_a_time.release()
  shell(
    "swift build --package-path templates/app --product TideStarterScenes && rm -rf \"$1\" && mkdir -p \"$(dirname \"$1\")\" && cp -cR templates/app/.build \"$1\"",
    [starter_build],
  )
  starter_is_built.val = true
}

///|
/// Gives the package at `dir`, not built yet, a copy (APFS's clone) of the
/// starter's build as its build directory `at`. SwiftPM builds all of the
/// package's own sources there still, but not the system's modules again: a
/// first build takes 19 s of CPU, not 57 (2026-12-22).
async fn built_as_starter(dir : String, at~ : String = ".build") -> Unit {
  build_starter()
  shell("mkdir -p \"$(dirname \"$2\")\" && cp -cR \"$1\" \"$2\"", [
    starter_build,
    "\{dir}/\{at}",
  ])
}

///|
/// The copy of the project at `dir` that `measure` builds, in the user's
/// cache, given a copy of the starter's build before its first: its path, as
/// the runtime's `Measure.mirror` names it. The caller asserts `measure` used
/// it, so a mirror named otherwise fails here and is not merely slow.
async fn measured_as_starter(dir : String) -> String {
  guard @env.get_env_var("HOME") is Some(home) else { fail("no HOME") }
  let name = dir.split("/").last().unwrap()
  let copy = "\{home}/Library/Caches/tide-xcode/measure/\{@approval.sha256_hex(@utf8.encode(dir))[:8]}/\{name}"
  built_as_starter(copy)
  copy
}

///|
/// Installs the pinned WebdriverIO client of acceptance/, unless the lock it
/// was installed from is the lock now (`npm ci`, scripts off).
async fn install_client() -> Unit {
  let installed = @process.run(
    "sh",
    [
      "-c", "cmp -s acceptance/package-lock.json acceptance/node_modules/.installed-lock || { npm ci --prefix acceptance --ignore-scripts --no-audit --no-fund && cp acceptance/package-lock.json acceptance/node_modules/.installed-lock; }",
    ],
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  if installed.exit_code != 0 {
    fail("`npm ci` in acceptance/ failed: \{installed.stderr_text()}")
  }
}

///|
/// The reference prototype's package.
let tasks : String = "runtime/Examples/Tasks"

///|
/// Runs the WebdriverIO acceptance cases of acceptance/acceptance.mjs whose
/// name holds `only`, against this binary's `webdriver` and the Tasks
/// prototype: fails with what they printed unless every one passes. Nothing
/// runs when `mutated`.
async fn acceptance(only : String) -> Unit {
  guard !mutated() else { return }
  build_starter()
  one_at_a_time.acquire()
  defer one_at_a_time.release()
  if !@fs.exists("\{tasks}/.build") {
    built_as_starter(tasks)
  }
  let exe = binary()
  let host = tide_host()
  install_client()
  let ran = @process.run(
    "node",
    [
      "acceptance/acceptance.mjs", "--binary", exe, "--tide-host", host, "--package",
      tasks, "--built", starter_build, "--only", only,
    ],
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  if ran.exit_code != 0 {
    fail("\{ran.stdout_text()}\{ran.stderr_text()}")
  }
}

///|
/// The stand-in for the host ends the run by SIGKILL once its directories
/// are made, so the run removes none.
async test "an acceptance run ended by SIGKILL leaves its directories to its own gate's check alone" {
  guard !mutated() else { return }
  one_at_a_time.acquire()
  defer one_at_a_time.release()
  install_client()
  @scratch.with_dir("acceptance-killed", async fn(root) {
    let kills = "\{root}/tide-host"
    @fs.write_text(kills, "#!/bin/sh\nkill -9 $PPID\n")
    @fs.chmod(kills, 0o755)
    let env = fn(gate : String) {
      {
        "XDG_CACHE_HOME": "\{root}/cache",
        "TIDE_CLI_SCRATCH": "\{root}/\{gate}",
      }
    }
    ignore(
      @process.run(
        "node",
        [
          "acceptance/acceptance.mjs", "--binary", kills, "--tide-host", kills, "--package",
          "runtime/Examples/Tasks", "--only", "shows a project in its own variants",
        ],
        extra_env=env("its-gate"),
        stdout=Collect,
        stderr=Collect,
        accepted_exit_code=_ => true,
      ),
    )
    let check = async fn(gate) {
      @process.run(
        "scripts/scratch-left.sh",
        ["check"],
        extra_env=env(gate),
        stdout=Collect,
        stderr=Collect,
        accepted_exit_code=_ => true,
      )
    }
    let own = check("its-gate")
    let said = own.stderr_text()
    assert_eq(own.exit_code, 1, msg=said)
    for name in ["state", "project"] {
      assert_true(
        said.contains("\{root}/its-gate/tide-xcode-acceptance-\{name}."),
        msg=said,
      )
    }
    let other = check("another-gate")
    assert_eq(other.exit_code, 0, msg=other.stderr_text())
  })
}

///|
async test "webdriver passes the shared Moonlight conformance suite and refuses an incompatible client" {
  acceptance("passes the shared Moonlight conformance suite")
}

///|
async test "the vendored Moonlight binding says what the pinned profile says" {
  acceptance("holds the vendored MoonBit binding")
}

///|
/// The cap's one home is the runtime's `Pool.most`; the manual says it.
async test "webdriver --help says how many hosts of a pool run at once, as the runtime bounds them" {
  let claims = @fs.read_text("runtime/Sources/TideHost/Claims.swift")
  guard claims.split("static let most = ").to_array() is [_, rest, ..] else {
    fail("Claims.swift bounds no pool")
  }
  let most = rest.split("\n").next().unwrap()
  let (_, said, _) = run(["webdriver", "--help"])
  assert_true(said.contains("at \{most} hosts at once"), msg=said)
}

///|
async test "webdriver discovers, selects, resets and changes the variant of the Tasks views, and inspects them" {
  acceptance("discovers, selects, resets")
}

///|
async test "webdriver drives the app template's own controls, each by its own semantic ID" {
  acceptance("drives the app template's own controls")
}

///|
async test "a live session draws every scenario of the app template as the host's captures do" {
  acceptance("draws every scenario of the app template")
}

///|
async test "webdriver adds with the app template's +, which opens the editor's sheet; its Add puts the item in the list" {
  acceptance("adds with the app template's +")
}

///|
async test "webdriver draws a scenario with steps after them, as the host's captures do" {
  acceptance("draws a scenario with steps after them")
}

///|
async test "webdriver shows a project in its own variants, each drawn as the captures manifest names it" {
  acceptance("shows a project in its own variants")
}

///|
async test "webdriver clicks, types and scrolls the Tasks list through its own views" {
  acceptance("clicks, types and scrolls")
}

///|
async test "webdriver keeps an action on its semantic identity through a row reorder and a translation" {
  acceptance("through a row reorder and a translation")
}

///|
async test "webdriver pushes each frame to every attached client, and a reload starts a new generation" {
  acceptance("pushes each frame")
}

///|
async test "webdriver reloads on a saved source without a restart" {
  acceptance("reloads on a saved source")
}

///|
async test "webdriver pins a frame with the state it was drawn at while another client makes frames" {
  acceptance("pins a frame")
}

///|
async test "webdriver keeps the owner session and an agent session apart" {
  acceptance("owner session and an agent session")
}

///|
async test "webdriver reconnects a socket, and tears a session and then the endpoint down" {
  acceptance("reconnects a socket")
}

///|
async test "webdriver ends a session left unused for its lifetime" {
  acceptance("unused for its lifetime")
}

///|
async test "webdriver listens on loopback alone, and its host neither listens nor takes global input" {
  acceptance("listens on loopback alone")
}

///|
async test "webdriver leaks no secret typed into a secure field or held in its environment" {
  acceptance("leaks no secret")
}

///|
async test "webdriver writes no live image anywhere" {
  acceptance("writes no live image")
}

///|
async test "webdriver measures transport apart from the host" {
  acceptance("measures transport")
}

///|
async test "webdriver refuses a port it cannot take: usage, exit 2" {
  let (code, out, _) = run(["webdriver", "--port", "70000"])
  assert_eq(code, 2)
  assert_true(out.contains("--port"), msg=out)
}
