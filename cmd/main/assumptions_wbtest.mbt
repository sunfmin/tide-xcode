///|
/// The line `frame_app`'s one assumption ends in.
let frame_end : String = "- Instead: a card the app writes and the person puts in the frame.\n"

///|
async test "inspect lists the open assumption of a directory with no manifest and check refuses its task called integrated until a real result or the owner's word" {
  let exe = binary()
  let (code, out) = tide(exe, ["inspect", frame_app])
  assert_eq(code, 0, msg=out.stringify())
  guard field(out, "assumptions") is { "open": Array([open]), .. } else {
    fail(out.stringify())
  }
  assert_eq(field(open, "core_tasks"), ["testSend", "testRemove"])
  assert_eq(field(open, "why"), "nobody has tried it")
  let (code, out) = tide(exe, ["check", frame_app])
  assert_eq(code, 0, msg=out.stringify())
  assert_true(
    field(out, "warnings").stringify().contains("stands on"),
    msg=out.stringify(),
  )
  let claimed = "- Integrated: `testSend`: a frame on the desk.\n"
  @scratch.with_dir("assumptions", async fn(scratch) {
    for
      c in [
        ("", false),
        (
          "- Result: 2026-12-24, held, fake, our own server: it took it.\n", false,
        ),
        ("- Result: 2026-12-24, held, real, a Pix-Star 10: it showed.\n", true),
        ("- Owner: 2026-12-24, accepted: \"Ours to risk.\"\n", true),
      ] {
      let dir = frame_copy(scratch, frame_end, frame_end + c.0 + claimed)
      let (code, out) = tide(exe, ["check", dir])
      if c.1 {
        assert_eq(code, 0, msg=out.stringify())
      } else {
        assert_eq((code, code_of(out)), (11, "bad_project"), msg=c.0)
        assert_true(said(out).contains("is called integrated"), msg=said(out))
      }
    }
  })
}

///|
async test "reconsider asks a fresh call of an approach that met a second fault, keeps its answer in the plan, and asks nobody after the first" {
  let exe = binary()
  @scratch.with_dir("assumptions", async fn(scratch) {
    let reviewer =
      #|cat >"$dir/asked"
      #|echo '{"answer": "drop", "why": "no frame takes it", "owner": "A card, or our own frame?"}'
    stand_in(scratch, "reviewer", reviewer)
    let env = { "TIDE_XCODE_REVIEWER": "\{scratch}/reviewer" }
    let first = "- Fault: 2026-12-24: the photo came out sideways.\n"
    let dir = frame_copy(scratch, frame_end, frame_end + first)
    let (code, out) = tide(exe, ["check", dir])
    assert_eq(code, 0, msg=out.stringify())
    let (code, out) = tide(exe, ["reconsider", dir], env~)
    assert_eq((code, field(out, "approaches")), (0, []), msg=out.stringify())
    assert_false(@fs.exists("\{scratch}/asked"))
    let second = "- Fault: 2026-12-25: the second photo never arrived.\n"
    let dir = frame_copy(scratch, frame_end, frame_end + first + second)
    let (code, out) = tide(exe, ["check", dir])
    assert_eq((code, code_of(out)), (11, "bad_project"), msg=out.stringify())
    assert_true(said(out).contains("tide-xcode reconsider"), msg=said(out))
    let (code, out) = tide(exe, ["reconsider", dir], env~)
    assert_eq(code, 0, msg=out.stringify())
    guard field(out, "approaches") is Array([asked]) else {
      fail(out.stringify())
    }
    assert_eq(field(asked, "answer"), "drop")
    let question = @fs.read_text("\{scratch}/asked")
    assert_true(question.contains("never arrived"), msg=question)
    assert_true(
      @fs.read_text("\{dir}/design/plan.md").contains(
        ", drop: no frame takes it\n- Asks the owner: A card, or our own frame?\n",
      ),
    )
    let (code, _) = tide(exe, ["check", dir])
    assert_eq(code, 0)
    let (_, out) = tide(exe, ["inspect", dir])
    guard field(out, "assumptions") is { "owner": Array([choice]), .. } else {
      fail(out.stringify())
    }
    assert_eq(field(choice, "recommended"), "drop: no frame takes it")
  })
}
