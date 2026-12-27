///|
/// scripts/simulator-tests.sh in a repository of its own, whose tests are
/// `testGreen` and `testRed`: `swift` and `xcrun` are stand-ins, the second
/// failing `testRed` and writing each test it runs to a log. Runs it, then
/// `between`, then it again; answers both answers and the log.
async fn simulated(between : String) -> (Json, Json, String) {
  @scratch.with_dir("simulators", async fn(dir) {
    let script =
      #|set -e
      #|mkdir -p "$1/repo/scripts" "$1/repo/runtime" "$1/repo/templates/app" "$1/repo/cmd/main" "$1/bin"
      #|cp scripts/simulator-tests.sh scripts/plan.jq "$1/repo/scripts"
      #|cd "$1/repo"
      #|printf 'echo SimulatorTests/testGreen\necho SimulatorTests/testRed\necho HostTests/testOther\n' >runtime/test-names.sh
      #|echo app >templates/app/a
      #|echo help >cmd/main/screens.mbt
      #|tool() { cat >"$1"; chmod +x "$1"; }
      #|printf '#!/bin/sh\necho 1\n' | tool "$1/bin/xcodebuild"
      #|printf '#!/bin/sh\necho /built\n' | tool "$1/bin/swift"
      #|tool "$1/bin/xcrun" <<XCRUN
      #|#!/bin/sh
      #|[ "\$1" = xctest ] || { echo runtimes; exit 0; }
      #|echo "\$TIDE_SIMULATOR_TESTS \$3" >>"$1/ran"
      #|case \$3 in
      #|*Red) echo 'T.swift:7: error: no "sidebar"'; exit 1 ;;
      #|*) echo "Executed 1 test, with 0 failures (0 unexpected)" ;;
      #|esac
      #|XCRUN
      #|export PATH="$1/bin:$PATH" XDG_CACHE_HOME="$1/cache"
      #|commit() { git add . && git -c user.name=t -c user.email=t@t commit -qm t --allow-empty; }
      #|git init -q && commit
      #|scripts/simulator-tests.sh 2
      #|eval "$2"
      #|scripts/simulator-tests.sh 2
      #|scripts/simulator-tests.sh --plan 2 >"$1/plan"
      #|sort "$1/ran"
      #|scripts/simulator-tests.sh 1 testGreen --plan >"$1/empty"
      #|test ! -s "$1/empty"
    let ran = @process.run(
      "sh",
      ["-c", script, "sh", dir, between],
      stdin=Empty,
      stdout=Collect,
      stderr=Collect,
      accepted_exit_code=_ => true,
    )
    assert_eq(ran.exit_code, 0, msg=ran.stderr_text())
    let plan = @fs.read_text("\{dir}/plan")
    assert_true(
      plan.has_prefix(
        "=== simulator-test-1\nfiles: runtime/Tests/TideHostTests/SimulatorTests.swift\nkind: simulator-test\n\nSimulatorTests/testRed ",
      ),
      msg=plan,
    )
    assert_true(plan.contains("scripts/simulator-tests.sh 1 testRed"))
    assert_true(plan.contains("5 runs of 5"))
    assert_false(plan.contains("testGreen"))
    guard ran.stdout_text().split("\n").map(l => l.to_owned()).collect()
      is [first, second, .. log] else {
      fail(ran.stdout_text())
    }
    (@json.parse(first), @json.parse(second), log.join("\n"))
  })
}

///|
async test "the simulator script lists each failing test and reuses results until its inputs change" {
  let once = "1 TideHostTests.SimulatorTests/testGreen\n1 TideHostTests.SimulatorTests/testRed\n"
  let (first, again, ran) = simulated("echo more >note; commit")
  guard first
    is {
      "by": "tide-xcode simulator tests",
      "tasks": [{ "kind": "simulator-test", "summary": String(summary), .. }],
      ..
    } else {
    fail(first.stringify())
  }
  assert_eq(
    summary, "SimulatorTests/testRed is red in a leased simulator: T.swift:7: error: no \"sidebar\"",
  )
  assert_eq(again, first)
  assert_eq(ran, once)
  for tested in ["templates/app/a", "cmd/main/screens.mbt"] {
    let (_, _, ran) = simulated("echo more >\{tested}; commit")
    assert_eq(ran.split("\n").count(), 5, msg="\{tested}: \{ran}")
  }
}
