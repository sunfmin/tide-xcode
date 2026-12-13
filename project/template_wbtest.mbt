///|
async test "template.mbt is templates/app as scripts/templates.sh writes it" {
  let out = @fs.tmpdir(prefix="tide-xcode-template") + "/template.mbt"
  let _ = @process.run("sh", ["scripts/templates.sh", "templates/app", out])
  let fresh = @fs.read_text(out)
  let built = @fs.read_text("project/template.mbt")
  if fresh != built {
    fail(
      "project/template.mbt is stale: project/moon.pkg's pre-build no longer writes it on every build",
    )
  }
}
