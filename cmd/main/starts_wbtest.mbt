///|
/// The sample plan of an app `new` did not write, a photo frame's, and its
/// one Swift test file.
let frame_app : String = "fixtures/starting-points/photo-frame"

///|
/// A copy of `frame_app` in `scratch`, its plan's `old` made `new`.
async fn frame_copy(scratch : String, old : String, new : String) -> String {
  let dir = "\{scratch}/frame"
  let _ = @process.run("rm", ["-rf", dir])
  let _ = @process.run("cp", ["-R", frame_app, dir])
  let plan = "\{dir}/design/plan.md"
  let text = @fs.read_text(plan)
  assert_true(text.contains(old), msg=old)
  @fs.write_text(
    plan,
    text.replace_all(old~, new~),
    create_mode=CreateOrTruncate,
  )
  dir
}

///|
async test "check reads the starting points of a directory with no manifest, building nothing, and refuses each lack by its own fault" {
  let exe = binary()
  let (code, out) = tide(exe, ["check", frame_app])
  assert_eq((code, field(out, "steps")), (0, []), msg=out.stringify())
  guard field(out, "warnings") is Array([String(only), ..]) else {
    fail(out.stringify())
  }
  assert_true(only.contains("no `tide-xcode.json`"), msg=only)
  @scratch.with_dir("starts", async fn(scratch) {
    let (code, out) = tide(exe, ["check", scratch])
    assert_eq((code, code_of(out)), (13, "not_a_project"))
    assert_true(said(out).contains("nor `design/plan.md`"), msg=said(out))
    let cases = [
      ("## Starting points", "## Others", "no `## Starting points`"),
      (
        "- From offline, `testSend`, `testRemove`:", "- From offline, `testSend`:",
        "\"Take a photo off the frame: `testRemove`\" has no end from \"offline\"",
      ),
      (
        ", `testSignedOut`.", ", `shots/signed-out.png`.", "`shots/signed-out.png`, which is no test",
      ),
    ]
    for c in cases {
      let (old, new, says) = c
      let dir = frame_copy(scratch, old, new)
      let (code, out) = tide(exe, ["check", dir])
      assert_eq((code, code_of(out)), (11, "bad_project"), msg=out.stringify())
      assert_true(said(out).contains(says), msg=said(out))
      if new.contains(".png") {
        // The picture there, the plan passes.
        @fs.mkdir("\{dir}/shots")
        @fs.write_text("\{dir}/shots/signed-out.png", "png")
        let (code, out) = tide(exe, ["check", dir])
        assert_eq(code, 0, msg=out.stringify())
      }
    }
  })
}

///|
async test "starts tells its first call the brief and the tasks alone, answers what the plan leaves open, and asks nobody before the plan's own are whole" {
  let exe = binary()
  @scratch.with_dir("starts", async fn(scratch) {
    // Each question is kept, by its number; the second numbers the start the
    // first named.
    let reviewer =
      #|n=$(ls "$dir" | grep -c '^asked-')
      #|cat >"$dir/asked-$n"
      #|if [ "$n" = 0 ]; then
      #|  echo '{"starts": [{"start": "signed out", "task": "Send", "meets": "nothing"}, {"start": "frame off", "task": "Send", "meets": "a spinner"}]}'
      #|else
      #|  echo "{\"unanswered\": [{\"number\": ${SECOND:-2}, \"why\": \"it says always on\"}]}"
      #|fi
    stand_in(scratch, "reviewer", reviewer)
    let env = { "TIDE_XCODE_REVIEWER": "\{scratch}/reviewer" }
    let partial = frame_copy(scratch, "- From offline, `testShowing`", "- For")
    let (code, out) = tide(exe, ["starts", partial], env~)
    assert_eq((code, code_of(out)), (11, "bad_project"), msg=out.stringify())
    assert_false(@fs.exists("\{scratch}/asked-0"))
    // What it names need not be built yet.
    let dir = frame_copy(scratch, "testQueued", "testNotWritten")
    let (code, out) = tide(exe, ["starts", dir], env~)
    assert_eq(code, 0, msg=out.stringify())
    assert_eq(field(out, "findings"), [
      {
        "start": "frame off",
        "task": "Send",
        "meets": "a spinner",
        "why": "it says always on",
      },
    ])
    assert_true(field(out, "named") is Array([_, _]))
    assert_true(field(out, "seconds") is Array([_, _]))
    let first = @fs.read_text("\{scratch}/asked-0")
    assert_true(
      first.contains("a digital picture frame") &&
      first.contains("Take a photo off the frame"),
      msg=first,
    )
    // Nothing the plan says of starting points reaches it.
    assert_false(
      first.contains("beside the phone, paired") ||
      first.contains("never signed in"),
      msg=first,
    )
    let second = @fs.read_text("\{scratch}/asked-1")
    assert_true(second.contains("beside the phone, paired"), msg=second)
    // A number never named is no answer.
    let _ = @process.run("rm", ["\{scratch}/asked-0", "\{scratch}/asked-1"])
    env["SECOND"] = "3"
    let (_, out) = tide(exe, ["starts", dir], env~)
    assert_eq(code_of(out), "reviewer_unavailable", msg=out.stringify())
  })
}
