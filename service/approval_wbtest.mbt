///|
async test "approval recomputes the revision the host stamps on fixtures/revision" {
  let root = if @fs.exists("fixtures/revision") {
    "fixtures/revision"
  } else {
    "../fixtures/revision"
  }
  let expected = @fs.read_text("\{root}/revision.txt").trim().to_owned()
  assert_eq(source_revision(root), expected)
}
