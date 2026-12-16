///|
/// How the name of every scratch directory starts, in
/// `~/Library/Caches/tide-xcode-scratch`:
/// `scripts/scratch-left.sh` reads it from this line,
/// and the gate fails on one of them the tests leave.
pub let prefix : String = "tide-xcode-"

///|
/// `body` run on a new, empty directory of its own,
/// `<scratch>/<prefix><name>.<pid>.<random>`, which is removed with all it
/// holds when `body` ends, whether it returns, raises or is cancelled.
pub async fn[T] with_dir(name : StringView, body : async (String) -> T) -> T {
  let dir = dir(name)
  defer @async.protect_from_cancel(() => remove(dir))
  body(dir)
}

///|
/// A new, empty directory `<scratch>/<prefix><name>.<pid>.<random>`, for what
/// outlives one block (a bench its tests share): its maker removes it with
/// `remove`. A block's own is `with_dir`'s.
///
/// `<scratch>` is `~/Library/Caches/tide-xcode-scratch`, which holds nothing
/// else. Not `/tmp`, where `@fs.tmpdir` makes them: a run ended by SIGKILL
/// leaves its own, and `/tmp` is every program's. Nor `$TMPDIR`: linking a
/// project reads each directory above it whole (`dsymutil`), 1.5 to 3.7 s a
/// link with 850,000 entries there and 0.04 s here (2026-12-16).
/// `$PPID` is this process, the shell's parent; both programs are named by
/// path, as a test may point `PATH` elsewhere.
pub async fn dir(name : StringView) -> String {
  let made = @process.run(
    "/bin/sh",
    [
      "-c",
      "base=$HOME/Library/Caches/tide-xcode-scratch; /bin/mkdir -p \"$base\" && exec /usr/bin/mktemp -d \"$base/$1.$PPID.XXXXXXXX\"",
      "sh",
      "\{prefix}\{name}",
    ],
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  guard made.exit_code == 0 else {
    fail("no scratch directory: \{made.stderr_text()}")
  }
  made.stdout_text().trim_end(chars="\n").to_owned()
}

///|
/// Removes `dir`, a scratch directory, with all it holds, the git
/// repositories among it: git writes its objects read-only, and Windows
/// deletes a read-only file only once it is made writable, which
/// `@fs.remove` does not do and Git Bash's `rm -rf` does. It runs
/// `/bin/rm` where there is one (macOS, Linux), so a test that points
/// `PATH` elsewhere, in the process every test of the package shares, does
/// not stop it; Git Bash's is found through `PATH`.
pub async fn remove(dir : String) -> Unit {
  let rm = if @fs.exists("/bin/rm") { "/bin/rm" } else { "rm" }
  let ran = @process.run(rm, ["-rf", dir], stderr=Collect, accepted_exit_code=_ => {
    true
  })
  guard ran.exit_code == 0 else {
    fail("`rm -rf \{dir}` exited \{ran.exit_code}: \{ran.stderr_text()}")
  }
}
