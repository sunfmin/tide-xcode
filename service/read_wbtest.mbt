///|
async test "a directory given for a file is refused in words: tokens check ." {
  @scratch.with_dir("tokens-dir", async fn(dir) {
    guard handle(Tokens(verb=Check, system=dir)) is Refused(faults~, error~) else {
      fail("a directory read as a design system")
    }
    assert_eq(faults[0].code, Unreadable)
    assert_true(error.contains("`\{dir}` is a directory"))
    assert_true(error.contains(@project.design_system_path))
    assert_false(error.contains("moonbitlang"))
  })
}
