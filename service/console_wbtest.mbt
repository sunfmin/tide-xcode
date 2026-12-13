///|
/// `ioreg -n Root -d1`'s line of console sessions, as a Mac prints it.
fn console_users(sessions : Array[String]) -> String {
  let each = sessions.map(s => "{\"kCGSSessionSystemSafeBoot\"=No,\{s}}")
  "  | \"IOConsoleLocked\" = No\n  | \"IOConsoleUsers\" = (\{each.join(",")})\n  | \"IORegistryEntryName\" = \"Root\"\n"
}

///|
test "doctor names a locked session or none of this user on the console, with the fix" {
  let open = "\"kCGSSessionOnConsoleKey\"=Yes,\"CGSSessionScreenIsLocked\"=No,\"kCGSSessionUserIDKey\"=502"
  assert_eq(console_session(console_users([open]), "502"), [])
  let locked = "\"kCGSSessionOnConsoleKey\"=Yes,\"CGSSessionScreenIsLocked\"=Yes,\"kCGSSessionUserIDKey\"=502"
  guard console_session(console_users([locked]), "502") is [only] else {
    fail("not one finding")
  }
  assert_true(only.finding.has_prefix("this Mac's session is locked"))
  assert_true(only.fix.has_prefix("unlock the Mac"))
  let none = "this user has no session on this Mac's console"
  for
    ioreg in [
      console_users([open]).replace(old="=502", new="=5021"),
      console_users([
        "\"kCGSSessionOnConsoleKey\"=No,\"kCGSSessionUserIDKey\"=502",
      ]),
      console_users([]),
      "  | \"IORegistryEntryName\" = \"Root\"\n",
    ] {
    guard console_session(ioreg, "502") is [only] else {
      fail("not one finding: \{ioreg}")
    }
    assert_true(only.finding.has_prefix(none), msg=ioreg)
  }
  // Another user's session beside this user's, unlocked.
  let other = "\"kCGSSessionOnConsoleKey\"=No,\"CGSSessionScreenIsLocked\"=Yes,\"kCGSSessionUserIDKey\"=501"
  assert_eq(console_session(console_users([other, open]), "502"), [])
}

///|
async test "doctor reads this Mac's console session as ioreg says it" {
  let found = console_findings()
  let ran = @process.run(
    "/usr/sbin/ioreg",
    ["-n", "Root", "-d1"],
    stdout=Collect,
    accepted_exit_code=_ => true,
  )
  let locked = ran.stdout_text().contains("\"CGSSessionScreenIsLocked\"=Yes")
  assert_eq(
    found.iter().any(f => f.finding.has_prefix("this Mac's session is locked")),
    locked,
  )
}
