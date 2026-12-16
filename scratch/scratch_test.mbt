///|
async test "a scratch directory is new and empty, named by the prefix, and gone after" {
  let mut seen = ""
  let held = @scratch.with_dir("scratch-test", async fn(dir) {
    seen = dir
    assert_eq(@fs.readdir(dir), [])
    @fs.mkdir("\{dir}/nested/deeper", recursive=true)
    @fs.write_text("\{dir}/nested/deeper/file", "x")
    @fs.readdir(dir)
  })
  assert_eq(held, ["nested"])
  assert_true(seen.contains("/\{@scratch.prefix}scratch-test."), msg=seen)
  assert_false(@fs.exists(seen))
}

///|
/// A test that fails after writing into its directory, as an assertion
/// does: the directory it was given.
async fn failing(seen : Ref[String]) -> Unit {
  @scratch.with_dir("scratch-failing", async fn(dir) {
    seen.val = dir
    @fs.write_text("\{dir}/file", "x")
    fail("this test fails on purpose")
  })
}

///|
async test "a test that fails still removes its scratch directory" {
  let seen = Ref("")
  let failed = try failing(seen) catch {
    Failure(why) => why
    e => fail("not the failure: \{e}")
  } noraise {
    _ => fail("the failing test passed")
  }
  assert_true(failed.contains("this test fails on purpose"), msg=failed)
  assert_true(seen.val != "")
  assert_false(@fs.exists(seen.val))
}

///|
async test "a directory made apart is the prefix's, and remove takes it with what it holds" {
  let dir = @scratch.dir("scratch-apart")
  assert_true(dir.contains("/\{@scratch.prefix}scratch-apart."), msg=dir)
  @fs.mkdir("\{dir}/a", recursive=true)
  @fs.write_text("\{dir}/a/file", "x", permission=0o444)
  @scratch.remove(dir)
  assert_false(@fs.exists(dir))
}

///|
/// Another test of the package, run at once in the same process, may point
/// `PATH` at a directory of stubs: a scratch directory still goes when its
/// block ends, as `remove` finds no program through `PATH`.
async test "a scratch directory goes when its block ends with PATH pointing at an empty directory" {
  let path = @env.get_env_var("PATH")
  defer restore_path(path)
  let mut seen = ""
  @scratch.with_dir("scratch-path", async fn(empty) {
    @scratch.with_dir("scratch-path-held", async fn(dir) {
      seen = dir
      @fs.write_text("\{dir}/file", "x")
      @env.set_env_var("PATH", empty)
    })
  })
  assert_true(seen != "")
  assert_false(@fs.exists(seen))
}

///|
fn restore_path(path : String?) -> Unit {
  match path {
    Some(value) => @env.set_env_var("PATH", value)
    None => @env.unset_env_var("PATH")
  }
}

///|
/// What a script run here finds its programs through: the test above points
/// this process's own `PATH` elsewhere, maybe meanwhile.
let system_path : String = "/usr/bin:/bin"

///|
/// A run ended by SIGKILL removes nothing: what it leaves stays out of the
/// directories every program shares, where the next gate's sweep looks.
async test "a scratch directory is in the tool's own cache directory, where scratch-left.sh lists it" {
  guard @env.get_env_var("HOME") is Some(home) else { fail("no HOME") }
  let base = "\{home}/Library/Caches/tide-xcode-scratch"
  @scratch.with_dir("scratch-listed", async fn(dir) {
    assert_true(
      dir.has_prefix("\{base}/\{@scratch.prefix}scratch-listed."),
      msg=dir,
    )
    let listed = @process.run(
      "scripts/scratch-left.sh",
      ["list"],
      extra_env={ "PATH": system_path },
      stdout=Collect,
    )
    assert_true(
      listed.stdout_text().split("\n").any(line => line == dir),
      msg="\{dir} is not in:\n\{listed.stdout_text()}",
    )
  })
}

///|
/// The sweep removes by name what others may be using: a name that states
/// no maker is not known to be left, so it is nobody's to remove.
async test "scratch-left.sh sweep removes the directory of a maker that ended, and leaves a running one's and one that names none" {
  @scratch.with_dir("scratch-sweep", async fn(home) {
    let tmp = "\{home}/Library/Caches/tide-xcode-scratch"
    @fs.mkdir(tmp, recursive=true)
    let ended = @process.run("/bin/sh", ["-c", "echo $$"], stdout=Collect)
    let running = @process.run("/bin/sh", ["-c", "echo $PPID"], stdout=Collect)
    let name = (what : String, pid : String) => {
      "\{tmp}/\{@scratch.prefix}\{what}.\{pid.trim()}.a1"
    }
    let left = name("left", ended.stdout_text())
    let live = name("live", running.stdout_text())
    let unnamed = "\{tmp}/\{@scratch.prefix}acceptance-state-Ab12Cd"
    for dir in [left, live, unnamed] {
      @fs.mkdir(dir)
    }
    let swept = @process.run(
      "scripts/scratch-left.sh",
      ["sweep"],
      extra_env={ "HOME": home, "PATH": system_path },
      stderr=Collect,
    )
    let said = swept.stderr_text()
    assert_true(said.contains("\{left},"), msg="\{left}\n\{said}")
    assert_false(@fs.exists(left))
    assert_true(@fs.exists(unnamed))
    let listed = @process.run(
      "scripts/scratch-left.sh",
      ["list"],
      extra_env={ "HOME": home, "PATH": system_path },
      stdout=Collect,
    )
    assert_eq(listed.stdout_text(), "\{live}\n")
  })
}
