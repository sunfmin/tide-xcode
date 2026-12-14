///|
async test "a scratch directory is new and empty, named by the prefix, and gone after" {
  let mut seen = ""
  let held = with_scratch("scratch-test", async fn(dir) {
    seen = dir
    assert_eq(@fs.readdir(dir), [])
    @fs.mkdir("\{dir}/nested/deeper", recursive=true)
    @fs.write_text("\{dir}/nested/deeper/file", "x")
    @fs.readdir(dir)
  })
  assert_eq(held, ["nested"])
  assert_true(seen.contains("/\{scratch_prefix}scratch-test."))
  assert_false(@fs.exists(seen))
}

///|
/// The fixture of a test that fails: its body fails as an assertion does,
/// after writing into its directory.
async fn failing(seen : Ref[String]) -> Unit {
  with_scratch("scratch-failing", async fn(dir) {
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
  assert_true(failed.contains("this test fails on purpose"))
  assert_true(seen.val != "")
  assert_false(@fs.exists(seen.val))
}

///|
async test "a scratch directory made in a tagged run ends its name with the run's tag" {
  let before = @env.get_env_var(scratch_run_variable)
  defer (match before {
    Some(v) => @env.set_env_var(scratch_run_variable, v)
    None => @env.unset_env_var(scratch_run_variable)
  })
  @env.set_env_var(scratch_run_variable, "t-tagged")
  let seen = with_scratch("scratch-tagged", fn(dir) { dir })
  assert_true(seen.contains("/\{scratch_prefix}scratch-tagged-t-tagged."))
  assert_false(@fs.exists(seen))
}

///|
async test "runtime.mbt is runtime/Package.swift and runtime/Sources as scripts/templates.sh writes them" {
  with_scratch("runtime", async fn(scratch) {
    let out = scratch + "/runtime.mbt"
    let _ = @process.run("sh", [
      "scripts/templates.sh", "runtime", out, "runtime_files", "Package.swift", "Sources",
    ])
    if @fs.read_text(out) != @fs.read_text("hostbuild/runtime.mbt") {
      fail(
        "hostbuild/runtime.mbt is stale: hostbuild/moon.pkg's pre-build no longer writes it on every build",
      )
    }
  })
}

///|
async test "template.mbt is templates/app as scripts/templates.sh writes it" {
  with_scratch("template", async fn(scratch) {
    let out = scratch + "/template.mbt"
    let _ = @process.run("sh", ["scripts/templates.sh", "templates/app", out])
    let fresh = @fs.read_text(out)
    let built = @fs.read_text("project/template.mbt")
    if fresh != built {
      fail(
        "project/template.mbt is stale: project/moon.pkg's pre-build no longer writes it on every build",
      )
    }
  })
}
