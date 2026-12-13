///|
async test "runtime.mbt is runtime/Package.swift and runtime/Sources as scripts/templates.sh writes them" {
  let out = @fs.tmpdir(prefix="tide-xcode-runtime") + "/runtime.mbt"
  let _ = @process.run("sh", [
    "scripts/templates.sh", "runtime", out, "runtime_files", "Package.swift", "Sources",
  ])
  if @fs.read_text(out) != @fs.read_text("hostbuild/runtime.mbt") {
    fail(
      "hostbuild/runtime.mbt is stale: hostbuild/moon.pkg's pre-build no longer writes it on every build",
    )
  }
}
