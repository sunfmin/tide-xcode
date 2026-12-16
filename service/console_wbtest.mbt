///|
/// `ioreg -n Root -d1`'s line of console sessions, as a Mac prints it.
fn console_users(sessions : Array[String]) -> String {
  let each = sessions.map(s => "{\"kCGSSessionSystemSafeBoot\"=No,\{s}}")
  "  | \"IOConsoleLocked\" = No\n  | \"IOConsoleUsers\" = (\{each.join(",")})\n  | \"IORegistryEntryName\" = \"Root\"\n"
}

///|
test "doctor names no session of this user on the console, with the fix, and nothing of a locked one" {
  let open = "\"kCGSSessionOnConsoleKey\"=Yes,\"CGSSessionScreenIsLocked\"=No,\"kCGSSessionUserIDKey\"=502"
  assert_eq(console_session(console_users([open]), "502"), [])
  let locked = "\"kCGSSessionOnConsoleKey\"=Yes,\"CGSSessionScreenIsLocked\"=Yes,\"kCGSSessionUserIDKey\"=502"
  assert_eq(console_session(console_users([locked]), "502"), [])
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
    assert_true(only.fix.has_prefix("log in at the console"), msg=only.fix)
  }
  // Another user's session beside this user's, unlocked.
  let other = "\"kCGSSessionOnConsoleKey\"=No,\"CGSSessionScreenIsLocked\"=Yes,\"kCGSSessionUserIDKey\"=501"
  assert_eq(console_session(console_users([other, open]), "502"), [])
}

///|
async test "doctor finds this user's console session missing only when another user holds the console" {
  let said = (program : String, args : Array[String]) => {
    @process.run(program, args, stdout=Collect).stdout_text().trim().to_owned()
  }
  let mine = said("/usr/bin/stat", ["-f", "%u", "/dev/console"]) ==
    said("/usr/bin/id", ["-u"])
  assert_eq(console_findings().is_empty(), mine)
}
