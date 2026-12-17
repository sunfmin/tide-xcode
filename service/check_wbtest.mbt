///|
test "a failed step answers its first located error, without terminal escapes" {
  let log =
    #|error: SwiftCompile normal arm64 failed with a nonzero exit code.
    #|/p/Sources/A/Model.swift:187:19: [1;31merror: [1;39mcannot convert[0;0m
    #|error: Build failed
    #|error: fatalError
  assert_eq(
    last_error(log.replace_all(old="[", new="\u{1b}[")),
    "/p/Sources/A/Model.swift:187:19: error: cannot convert",
  )
  assert_eq(last_error("a\nerror: Build failed\nb\n"), "error: Build failed")
  assert_eq(last_error("a\nb\n"), "b")
  assert_eq(last_error(""), "(no output)")
}

///|
test "a failed test run answers every failing test, each once" {
  let log =
    #|/p/Tests/T.swift:614: error: -[A.S testRow] : XCTAssertEqual failed - row
    #|/p/Tests/T.swift:615: error: -[A.S testRow] : XCTAssertEqual failed - row
    #|Test Case '-[A.S testRow]' failed (0.1 seconds).
    #|/p/Tests/T.swift:428: error: -[A.S testQuiet] : XCTAssertLessThan failed
    #|error: fatalError
  assert_eq(
    last_error(log),
    "2 tests failed: /p/Tests/T.swift:614: error: -[A.S testRow] : XCTAssertEqual failed - row; /p/Tests/T.swift:428: error: -[A.S testQuiet] : XCTAssertLessThan failed",
  )
  assert_eq(
    last_error("/p/T.swift:9: error: -[A.S testOne] : failed\nerror: x\n"),
    "/p/T.swift:9: error: -[A.S testOne] : failed",
  )
}
