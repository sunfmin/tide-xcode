///|
/// The plan of a keyboard of kept phrases with an app beside it: two things
/// nobody has seen work, under one approach and under another.
let keyboard_plan : String =
  #|# Design plan
  #|
  #|## Brief
  #|
  #|A keyboard that types a phrase kept in its app.
  #|
  #|## Core tasks
  #|
  #|- Turn the keyboard on: `turn-on`
  #|- Type a kept phrase: `type-phrase`
  #|- Keep a new phrase: `keep-phrase`
  #|
  #|## Assumptions
  #|
  #|- Assumed [screen]: a phrase of ten lines is typed in under a second.
  #|- Approach: the keyboard inserts the text itself.
  #|- Rests on it: `type-phrase`.
  #|- If false: a long phrase is seen arriving line by line.
  #|- Trial: a bare keyboard typing ten lines on the oldest iPhone.
  #|- Instead: the phrase goes on the pasteboard, to paste.
  #|- Assumed [task]: Settings opens on the keyboards' own page.
  #|- Approach: the app opens the system's page.
  #|- Rests on it: `turn-on`, `type-phrase`.
  #|- If false: a person must find the page alone.
  #|- Trial: one button on an iPhone that asks for the page.
  #|- Instead: the path through Settings, drawn in the app.
  #|
  #|## Layout
  #|

///|
/// The line of `keyboard_plan` its second assumption ends in.
let settings_end : String = "- Instead: the path through Settings, drawn in the app.\n"

///|
/// `keyboard_plan` with `lines` added under its second assumption.
fn tried(lines : Array[String]) -> String {
  keyboard_plan.replace(
    old=settings_end,
    new=settings_end + lines.map(l => "- \{l}\n").join(""),
  )
}

///|
let claimed = "Integrated: `turn-on`: the app on an iPhone 12."

///|
let failed = "Result: 2026-12-24, failed, real, iPhone 12 on iOS 26.1: Settings opened on its first page."

///|
let held = "Result: 2026-12-25, held, real, iPhone 12 on iOS 26.1: the keyboards' page opened."

///|
let accepted = "Owner: 2026-12-25, accepted: \"Fine, ship it with the drawing.\""

///|
test "a core task called integrated is refused while what it rests on is open or settled by a fake, and passes on a real result or the owner's word" {
  assert_eq(@project.assumption_problems(keyboard_plan), [])
  for basis in ["", "fake", "fixture", "document"] {
    let result = if basis == "" {
      []
    } else {
      ["Result: 2026-12-24, held, \{basis}, our own stand-in: the page opened."]
    }
    let found = @project.assumption_problems(tried([..result, claimed]))
    assert_eq(found.length(), 1, msg=found.join("\n"))
    assert_true(
      found[0].contains("\"Turn the keyboard on: `turn-on`\"") &&
      found[0].contains("Settings opens on the keyboards' own page") &&
      found[0].contains(if basis == "" { "nobody has tried it" } else { basis }),
      msg=found[0],
    )
  }
  assert_eq(@project.assumption_problems(tried([held, claimed])), [])
  assert_eq(@project.assumption_problems(tried([accepted, claimed])), [])
  // The latest real result holds: a fake after it changes nothing.
  assert_eq(
    @project.unproved(
      tried([held, "Result: 2026-12-26, failed, fake, a stand-in: it broke."]),
      "turn-on",
    ),
    [],
  )
  assert_eq(@project.unproved(tried([held]), "type-phrase").length(), 1)
  assert_eq(@project.unproved(keyboard_plan, "keep-phrase"), [])
}

///|
/// The approaches the plan with `lines` asks a fresh call about, the
/// problem naming each checked.
fn due(plan : String) -> Array[String] raise {
  let asked = @project.reconsider_questions(plan).map(q => q.0)
  let found = @project.assumption_problems(plan)
  assert_eq(found.length(), asked.length(), msg=found.join("\n"))
  for i, approach in asked {
    assert_true(
      found[i].contains(approach) && found[i].contains("tide-xcode reconsider"),
      msg=found[i],
    )
  }
  asked
}

///|
test "a second fault in one approach asks for the fresh call and the first does not, a failed assumption does at once" {
  let fault = (n : Int32) => {
    "Fault: 2026-12-2\{n}: the switch was not seen on return."
  }
  let approach = "the app opens the system's page"
  assert_eq(due(tried([fault(4)])), [])
  assert_eq(due(tried([fault(4), fault(5)])), [approach])
  assert_eq(due(tried([failed])), [approach])
  // A fake that fails is no failure of the approach.
  assert_eq(due(tried(["Result: 2026-12-24, failed, fake, a stand-in: no."])), [])
  // One fault apiece of two approaches is no second of either; under two
  // assumptions of one approach it is.
  let apart = tried([fault(4)]).replace(
    old="- Assumed [task]",
    new="- \{fault(5)}\n- Assumed [task]",
  )
  assert_eq(due(apart), [])
  let joined = apart.replace(
    old="the keyboard inserts the text itself",
    new=approach,
  )
  assert_eq(due(joined), [approach])
  // Answered, the count starts again.
  let call = "Fresh call: 2026-12-25, keep: the page is one tap further."
  assert_eq(due(tried([fault(4), fault(5), call, fault(6)])), [])
  assert_eq(due(tried([fault(4), fault(5), call, fault(6), fault(7)])), [
    approach,
  ])
}

///|
test "the fresh call is told the task, the results and the alternatives, and its answer is kept under each assumption of the approach" {
  let plan = tried([failed]).replace(
    old="the keyboard inserts the text itself",
    new="the app opens the system's page",
  )
  guard @project.reconsider_questions(plan) is [(approach, question)] else {
    fail("no question")
  }
  let asked = question.stringify()
  for
    told in [
      "A keyboard that types a phrase", "Turn the keyboard on", "Settings opened on its first page",
      "the path through Settings, drawn", "to paste",
    ] {
    assert_true(asked.contains(told), msg=told)
  }
  // What the author holds of it is not told.
  assert_false(asked.contains("[task]") || asked.contains("[screen]"))
  let answer : Json = {
    "answer": "change",
    "why": "the page cannot\nbe reached",
    "owner": "Draw the path, or leave the keyboard out?",
  }
  guard @project.reconsidered(plan, approach, answer, on="2026-12-24")
    is Some(kept) else {
    fail("not kept")
  }
  assert_eq(
    kept
    .split("- Fresh call: 2026-12-24, change: the page cannot be reached\n")
    .count(),
    3,
  )
  assert_eq(due(kept), [])
  guard @project.assumptions_json(kept) is { "owner": Array([choice]), .. } else {
    fail(kept)
  }
  assert_true(
    choice
    is {
      "question": "Draw the path, or leave the keyboard out?",
      "recommended": "change: the page cannot be reached",
      "results": Array([_]),
      "instead": Array([_, _]),
      ..
    },
    msg=choice.stringify(),
  )
  // The owner's word closes the choice.
  let chosen = kept.replace(
    old="- Asks the owner: Draw the path, or leave the keyboard out?\n",
    new="- Asks the owner: Draw the path, or leave the keyboard out?\n- Owner: 2026-12-25, change: \"Draw it.\"\n",
  )
  assert_true(@project.assumptions_json(chosen) is { "owner": Array([]), .. })
  for
    bad in (
      [{ "answer": "mend", "why": "x" }, { "answer": "keep" }] : Array[Json]) {
    assert_true(
      @project.reconsidered(plan, approach, bad, on="2026-12-24") is None,
    )
  }
}

///|
test "what is open is listed in the order to try it, the one that changes the design most first, until it is settled or dropped" {
  let open = (plan : String) => {
    guard @project.assumptions_json(plan) is { "open": Array(open), .. } else {
      []
    }
    open.map(a => {
      guard a is { "changes": String(c), .. } else { "?" }
      c
    })
  }
  assert_eq(open(keyboard_plan), ["task", "screen"])
  assert_eq(open(keyboard_plan.replace(old="[screen]", new="[concept]")), [
    "concept", "task",
  ])
  // Of two that change as much, the one more tasks rest on.
  assert_eq(open(keyboard_plan.replace(old="[screen]", new="[task]")), [
    "task", "task",
  ])
  assert_eq(open(tried([held])), ["screen"])
  let dropped = tried([failed, "Fresh call: 2026-12-25, drop: it cannot be."]).replace(
    old="- Rests on it: `turn-on`, `type-phrase`.",
    new="- Rests on it: nothing, dropped.",
  )
  assert_eq(open(dropped), ["screen"])
  assert_eq(@project.assumption_problems(dropped), [])
  // The first is warned of once a screen that rests on it is built.
  let warned = built => {
    @project.built_too_soon(keyboard_plan, Scenarios(guide_sources(built)))
  }
  assert_true(warned(["keep-phrase"]) is None)
  assert_true(
    warned(["type-phrase"]) is Some(w) &&
    w.contains("Settings opens on the keyboards' own page") &&
    w.contains("`type-phrase`"),
  )
}

///|
test "what the plan says of its assumptions is held to its form" {
  assert_eq(@project.assumption_problems(starter_plan()), [])
  let cases = [
    ("## Assumptions", "## Others", "no `## Assumptions`"),
    ("[task]", "[everything]", "`everything`"),
    ("- If false: a person must find the page alone.\n", "", "no `If false:`"),
    ("one button on an iPhone that asks for the page", "try", "no `Trial:`"),
    (
      "`turn-on`, `type-phrase`.", "`print`.", "`print`, which ends no core task",
    ),
    ("`turn-on`, `type-phrase`.", "nothing, dropped.", "names no core task"),
    (settings_end, settings_end + "- Result: held, it opened.\n", "is not read"),
    (
      settings_end,
      settings_end + "- Owner: 2026-12-24, accepted: fine\n",
      "in their words",
    ),
    (settings_end, settings_end + "- Integrated: `print`.\n", "`print`"),
  ]
  for c in cases {
    let (old, new, says) = c
    assert_true(keyboard_plan.contains(old), msg=old)
    let found = @project.assumption_problems(keyboard_plan.replace(old~, new~))
    assert_true(
      found.iter().any(f => f.contains(says)),
      msg="\{says}\n\{found.join("\n")}",
    )
  }
  let none = why => {
    @project.assumption_problems(
      "## Assumptions\n\n- Nothing assumed: \{why}\n",
    )
  }
  assert_eq(none("every part is the system's own, seen working."), [])
  assert_eq(none("no.").length(), 1)
}
