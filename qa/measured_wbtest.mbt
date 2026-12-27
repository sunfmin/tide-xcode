///|
/// scripts/measured.sh, in a repository of its own whose gate left the
/// measurement `gate`: kept, then taken after `between` ran there. Answers
/// what `slimfit next` would then find, "" for none.
async fn taken(between : String) -> String {
  @scratch.with_dir("measured", async fn(dir) {
    let script =
      #|set -e
      #|mkdir -p "$1/repo/scripts" "$1/repo/.slimfit/out" "$1/bin"
      #|cp scripts/measured.sh "$1/repo/scripts"
      #|cd "$1/repo"
      #|for tool in slimfit xcodebuild; do
      #|    printf '#!/bin/sh\necho 1\n' >"$1/bin/$tool"
      #|    chmod +x "$1/bin/$tool"
      #|done
      #|export PATH="$1/bin:$PATH" XDG_CACHE_HOME="$1/cache" TIDE_CLI_MOONC=v1
      #|printf '.slimfit/out\n' >.gitignore
      #|commit() { git add . && git -c user.name=t -c user.email=t@t commit -qm t --allow-empty; }
      #|git init -q && commit
      #|printf gate >.slimfit/out/timed.json
      #|scripts/measured.sh keep
      #|rm -r .slimfit/out
      #|eval "$2"
      #|scripts/measured.sh take
      #|cat .slimfit/out/timed.json 2>/dev/null || true
    let ran = @process.run(
      "sh",
      ["-c", script, "sh", dir, between],
      stdin=Empty,
      stdout=Collect,
      stderr=Collect,
      accepted_exit_code=_ => true,
    )
    assert_eq(ran.exit_code, 0, msg=ran.stderr_text())
    ran.stdout_text()
  })
}

///|
async test "slimfit next can reuse the gate measurement of the same tree, whatever its commit" {
  assert_eq(taken("commit"), "gate")
}

///|
async test "a measurement of another tree, or by another tool, is not taken, and nothing fails" {
  for
    between in [
      "echo more >new; commit", "export TIDE_CLI_MOONC=v2", "printf '#!/bin/sh\necho 2\n' >\"$1/bin/slimfit\"",
    ] {
    assert_eq(taken(between), "", msg=between)
  }
}
