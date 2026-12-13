///|
async test "template.mbt is templates/app as scripts/templates.sh writes it" {
  let out = @fs.tmpdir(prefix="tide-xcode-template") + "/template.mbt"
  let _ = @process.run("sh", ["scripts/templates.sh", "templates/app", out])
  let fresh = @fs.read_text(out)
  let committed = @fs.read_text("project/template.mbt")
  if fresh != committed {
    fail(
      "project/template.mbt is stale: run `sh scripts/templates.sh templates/app project/template.mbt`",
    )
  }
}
