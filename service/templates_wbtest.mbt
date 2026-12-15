///|
async test "runtime.mbt is runtime/Package.swift and runtime/Sources as scripts/templates.sh writes them" {
  @scratch.with_dir("runtime", async fn(scratch) {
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
  @scratch.with_dir("template", async fn(scratch) {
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
