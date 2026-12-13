///|
test "a host's module_abi fault is outdated_runtime below its range, outdated_tool above it" {
  let log = "building\n{\"fault\":\"module_abi\",\"host\":[2,2],\"library\":1}\n"
  guard @core.Answer::module_fault(log, "/p") is Some(Refused(faults~, ..)) else {
    fail("no refusal")
  }
  assert_eq(faults[0].code, OutdatedRuntime)
  assert_true(
    faults[0].fix.contains("tide-xcode upgrade /p"),
    msg=faults[0].fix,
  )
  guard @core.Answer::module_fault(
      "{\"fault\":\"module_abi\",\"host\":[2,3],\"library\":4}", "/p",
    )
    is Some(Refused(faults~, ..)) else {
    fail("no refusal")
  }
  assert_eq(faults[0].code, OutdatedTool)
  assert_eq(
    @core.Answer::module_fault("error: x\n{\"error\":\"y\"}", "/p"),
    None,
  )
}
