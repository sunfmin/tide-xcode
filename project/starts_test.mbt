///|
/// The plan of an app that syncs photos to an accessory's screen: every
/// core task ended from every starting point.
let frame_plan : String =
  #|# Design plan
  #|
  #|## Core tasks
  #|
  #|- Send a photo to the frame: `send`
  #|- See what the frame shows: `showing`
  #|- Take a photo off it: `remove`
  #|
  #|## Starting points
  #|
  #|- Start: no account [account]: the person has never signed in.
  #|- Start: frame off, offline [connected, network]: the frame is unplugged and the phone has no network.
  #|- Does not matter [device, system, installed, allowed, return]: one phone app whose picker asks for no permission.
  #|- Pairs left out: no account while the frame is off, as signing in comes first and asks the same.
  #|- From no account, `send`, `remove`: refused, "Sign in to reach your frame. Tap Sign In below.", `signed-out`.
  #|- From no account, `showing`: another way, the frame's last picture is kept on the phone, `last-shown`.
  #|- From frame off, offline, `send`: a way through, it waits and is sent later, `send-queued`.
  #|- From frame off, offline, `showing`, `remove`: another way, the last picture shown is kept here, `last-shown`.
  #|
  #|## Assumptions
  #|
  #|- Nothing assumed: each part was seen working with a frame.
  #|

///|
/// Sources declaring every scenario `frame_plan` names.
fn frame_sources() -> Array[(String, String)] {
  guide_sources([
    "send", "showing", "remove", "signed-out", "last-shown", "send-queued",
  ])
}

///|
/// What the plan lacks once `old` is `new` in it, and that it is one fault.
fn one_start_problem(old : String, new : String) -> String raise {
  assert_true(frame_plan.contains(old), msg=old)
  let found = @project.start_problems(
    frame_plan.replace_all(old~, new~),
    Scenarios(frame_sources()),
  )
  assert_eq(found.length(), 1, msg=found.join("\n"))
  found[0]
}

///|
test "a plan whose every core task ends from every starting point passes, the starter's own among them" {
  assert_eq(@project.start_problems(frame_plan, Scenarios(frame_sources())), [])
  assert_eq(
    @project.start_problems(starter_plan(), Scenarios(starter_sources())),
    [],
  )
}

///|
test "a plan with no starting points, a task with no end from one, and an end in no scenario are each refused by a fault of their own" {
  assert_true(
    one_start_problem("## Starting points", "## Others").contains(
      "no `## Starting points`",
    ),
  )
  let unanswered = one_start_problem(
    "- From frame off, offline, `send`: a way through, it waits and is sent later, `send-queued`.\n",
    "",
  )
  assert_true(
    unanswered.contains("\"Send a photo to the frame: `send`\"") &&
    unanswered.contains("has no end from \"frame off, offline\""),
    msg=unanswered,
  )
  let missing = one_start_problem("`send-queued`", "`send-later`")
  assert_true(
    missing.contains("\"Send a photo to the frame: `send`\"") &&
    missing.contains("from \"frame off, offline\"") &&
    missing.contains("`send-later`, which no source declares"),
    msg=missing,
  )
}

///|
test "what the starting points say is held to its form: each kind placed, a pair at most, a reason, an end that says what is missing" {
  let cases = [
    ("[device, system, ", "[device, ", "say nothing of `system`"),
    ("[device, ", "[device, weather, ", "`weather`"),
    ("[connected, network]", "[connected, network, device]", "a pair at most"),
    (
      "one phone app whose picker asks for no permission", "no", "gives no reason",
    ),
    (
      "- Pairs left out: no account while the frame is off, as signing in comes first and asks the same.\n",
      "", "no `- Pairs left out:",
    ),
    (
      "\"Sign in to reach your frame. Tap Sign In below.\"", "it cannot", "in the app's words",
    ),
    (
      "another way, the frame's last picture is kept on the phone", "another way",
      "what the other way is",
    ),
    ("a way through, it waits", "a spinner, it waits", "none of the three ends"),
    (
      "- From no account, `showing`:", "- From no acount, `showing`:", "\"no acount\", no `- Start:`",
    ),
    (
      "- From no account, `send`, `remove`:", "- From no account, `send`, `remove`, `print`:",
      "`print`, which ends no core task",
    ),
    ("later, `send-queued`.", "later.", "names no scenario"),
    (
      "- Start: no account [account]: the", "- Start: no account, the", "is not read",
    ),
  ]
  for c in cases {
    let (old, new, says) = c
    let found = @project.start_problems(
      frame_plan.replace(old~, new~),
      Scenarios(frame_sources()),
    )
    assert_true(
      found.iter().any(f => f.contains(says)),
      msg="\{says}\n\{found.join("\n")}",
    )
  }
}

///|
test "with no manifest an end and a core task may name a test or a picture, and one that is neither is refused" {
  let plan = frame_plan
    .replace_all(old="`send`", new="`testSend`")
    .replace_all(old="`showing`", new="`shows_the_frame`")
    .replace_all(old="`remove`", new="`shots/remove.png`")
  let tests = [
    (
      "AppTests/FrameTests.swift",
      (
        #|final class FrameTests: XCTestCase {
        #|    func testSend() async throws {}
        #|    func testHelp(_ n: Int) {}
        #|}
        #|@Test("The frame's picture")
        #|func shows_the_frame() { }
        #|func helper() { }
      ),
    ),
    ..guide_sources(["signed-out", "send-queued", "last-shown"]),
  ]
  let pictures = ["shots/remove.png"]
  assert_eq(@project.named_pictures(plan), pictures)
  assert_eq(@project.outside_problems(plan, tests, pictures), [])
  let gone = @project.outside_problems(plan, tests, [])
  assert_eq(gone.length(), 1, msg=gone.join("\n"))
  assert_true(gone[0].contains("`shots/remove.png`"), msg=gone[0])
  // A function that is no test proves nothing, nor is a scenario a project
  // of `new`'s may name in its place.
  let helped = plan.replace(old="`send-queued`", new="`helper`")
  let found = @project.outside_problems(helped, tests, pictures)
  assert_true(
    found.length() == 1 && found[0].contains("`helper`"),
    msg=found.join("\n"),
  )
  assert_true(
    @project.start_problems(
      frame_plan.replace(old="`send-queued`", new="`testSend`"),
      Scenarios([..frame_sources(), ..tests]),
    )
    is [_],
  )
  assert_true(
    @project.outside_problems("# Plan\n", tests, pictures) is [tasks, starts, _] &&
    tasks.contains("## Core tasks") &&
    starts.contains("## Starting points"),
  )
}
