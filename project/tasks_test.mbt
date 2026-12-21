///|
/// The starter's plan, as `new` writes it.
fn starter_plan() -> String {
  @project.template_text(@project.plan_path)
}

///|
/// The starter's scenarios file, by its path in a project named `Todo`.
fn starter_sources() -> Array[(String, String)] {
  [
    (
      "Sources/TodoApp/Scenarios.swift",
      @project.template_text("Sources/TideStarterApp/Scenarios.swift"),
    ),
  ]
}

///|
/// A mushroom field guide's plan: its own brief and its own tasks.
let guide_plan : String =
  #|# Design plan
  #|
  #|## Brief
  #|
  #|A field guide to the mushrooms of Lithuania's woods.
  #|
  #|## Core tasks
  #|
  #|- Signature interaction: a drag along the year's strip turns the guide to that month: `season`
  #|- Tell what I am holding: `identify`
  #|- Tell it from its look-alikes: `look-alikes`
  #|
  #|## Layout
  #|

///|
/// A guide's sources, declaring each scenario in `ids`.
fn guide_sources(ids : Array[String]) -> Array[(String, String)] {
  let calls = ids.map(id => {
    "        Scenario(\n            \"\{id}\", \"…\",\n"
  })
  [("Sources/GuideApp/Scenarios.swift", calls.join(""))]
}

///|
/// A manifest whose core flows are one for each of `scenarios`.
fn flowing(scenarios : Array[String]) -> @project.Manifest {
  {
    ..manifest(),
    core_flows: FixedArray::from_array(
      scenarios.map(s => @project.Flow::{
        id: s,
        summary: "…",
        scenarios: [s],
        flows: [],
      }),
    ),
  }
}

///|
test "the starter's scenarios are read from its sources: its to-do flows" {
  let starter = @project.starter_scenarios()
  for
    s in [
      "list-loaded", "list-empty", "add-item", "edit-item", "complete-item", "delete-item",
      "detail", "new-item", "recovered", "detail-end", "edit-item-end",
    ] {
    assert_true(starter.contains(s), msg=s)
  }
  assert_eq(starter.length(), 15)
}

///|
test "the starter's plan names its to-do's tasks, each a core flow's scenario of the manifest" {
  // Its three tasks, each a scenario it declares and a core flow's.
  assert_eq(@project.core_tasks(starter_plan()).unwrap().length(), 3)
  // Its signature names the scenario before it, read with the one after.
  assert_true(starter_plan().contains("from `list-loaded`: `complete-item`"))
  assert_eq(
    @project.task_problems(manifest(), Some(starter_plan()), starter_sources()),
    [],
  )
}

///|
test "a plan with no core tasks, or none at all, is refused" {
  let without = starter_plan().replace(old="## Core tasks", new="## Tasks")
  let found = @project.task_problems(
    manifest(),
    Some(without),
    starter_sources(),
  )
  assert_eq(found.length(), 1)
  assert_true(found[0].contains("names no core tasks"))
  let missing = @project.task_problems(manifest(), None, starter_sources())
  assert_true(missing[0].contains("`design/plan.md` is missing"))
}

///|
test "an app of its own subject that keeps the starter's tasks and scenarios is refused for each" {
  let reskinned = starter_plan().replace(
    old="A personal to-do list:",
    new="A field guide to mushrooms:",
  )
  let found = @project.task_problems(
    manifest(),
    Some(reskinned),
    starter_sources(),
  )
  assert_eq(found.length(), 5)
  assert_true(found[0].contains("its core tasks are still the starter's"))
  assert_true(found[1].contains("`complete-item`, one of the starter's"))
  assert_true(found[2].contains("still exactly the starter's to-do flows"))
  // Its tasks name adding and renaming, so the editor stays; not deleting
  // or recovering.
  assert_true(found[3].contains("the starter's undo bar"))
  assert_true(found[4].contains("`recovered`"))
}

///|
test "an app's own tasks pass once its scenarios and core flows are theirs" {
  let own = ["season", "identify", "look-alikes"]
  // The starter's flows kept beside its own pass: the set is no longer the
  // starter's.
  let sources = guide_sources(own + ["list-loaded"])
  assert_eq(@project.task_problems(flowing(own), Some(guide_plan), sources), [])
  // The starter's core flows left in the manifest each name their own.
  let found = @project.task_problems(manifest(), Some(guide_plan), sources)
  assert_eq(found.length(), 6)
  assert_true(
    found[0].contains("core flow `create-item` holds the scenario `add-item`"),
  )
  assert_true(found[3].contains("`season` is in no core flow"))
}

///|
test "a task names a scenario the sources declare, and the plan three to five" {
  let found = @project.task_problems(
    flowing(["season", "identify", "look-alikes"]),
    Some(guide_plan.replace(old=": `identify`", new="")),
    guide_sources(["season", "look-alikes", "dry"]),
  )
  assert_eq(found.length(), 2)
  assert_true(found[0].contains("\"Tell what I am holding\" names no scenario"))
  assert_true(found[1].contains("core flow `identify` holds the scenario"))
  let two = @project.task_problems(
    flowing(["season", "identify"]),
    Some(
      guide_plan.replace(
        old="- Tell it from its look-alikes: `look-alikes`\n",
        new="",
      ),
    ),
    guide_sources(["season", "identify", "nope"]),
  )
  assert_eq(two, [
    "the design plan names 2 core tasks: name three to five, what a person comes to the app to do",
  ])
  let undeclared = @project.task_problems(
    flowing(["season", "identify", "look-alikes"]),
    Some(guide_plan),
    guide_sources(["season", "identify"]),
  )
  assert_eq(undeclared.length(), 1)
  assert_true(undeclared[0].contains("`look-alikes`, which no source declares"))
}

///|
test "a scenario is declared by a call of `Scenario` alone, each id once" {
  let sources = [
    (
      "a.swift", "Scenario(\"one\", \"x\")\nMyScenario(\"two\")\nScenario( \"one\")\n// Scenario<App>\nScenario(\n  \"three\",",
    ),
  ]
  assert_eq(@project.declared_scenarios(sources), ["one", "three"])
}

///|
test "an app of its own subject names its signature interaction as a core task, in a scenario of its own" {
  let own = ["season", "identify", "look-alikes"]
  let sources = guide_sources(own + ["detail"])
  // A plan whose signature is no core task is refused.
  let unsigned = guide_plan.replace(
    old="- Signature interaction: a drag along the year's strip turns the guide to that month: `season`",
    new="- See what grows this month: `season`",
  )
  let found = @project.task_problems(flowing(own), Some(unsigned), sources)
  assert_eq(found.length(), 1)
  assert_true(found[0].contains("names no signature interaction"))
  // One that names its signature without a scenario is told that alone.
  let bare = @project.task_problems(
    flowing(own),
    Some(
      guide_plan.replace(old=" to that month: `season`", new=" to that month"),
    ),
    sources,
  )
  assert_true(bare.iter().any(f => f.contains("names no scenario")))
  assert_true(
    bare.iter().all(f => !f.contains("names no signature interaction")),
  )
  // One that names a starter's scenario for it is refused.
  let starter = ["detail", "identify", "look-alikes"]
  let found = @project.task_problems(
    flowing(starter),
    Some(guide_plan.replace(old=": `season`", new=": `detail`")),
    sources,
  )
  assert_eq(found.length(), 1)
  assert_true(found[0].contains("`detail`, one of the starter's"))
  for s in ["list-loaded", "edit-item"] {
    let found = @project.task_problems(
      flowing([s, "identify", "look-alikes"]),
      Some(guide_plan.replace(old=": `season`", new=": `\{s}`")),
      guide_sources(own + [s]),
    )
    assert_true(found[0].contains("`\{s}`, one of the starter's"), msg=s)
  }
  // A starter's plan, Brief and all, names its own: tick it off.
  assert_eq(
    @project.core_tasks(starter_plan())
    .unwrap()
    .filter(t => t.has_prefix("Signature interaction: "))
    .length(),
    1,
  )
}

///|
/// The template's file at `path`, by its path in a project named `Guide`.
fn starter_file(path : String) -> (String, String) {
  (path.replace(old="TideStarter", new="Guide"), @project.template_text(path))
}

///|
/// The template's test files, by their paths in a project named `Guide`.
fn starter_tests() -> Array[(String, String)] {
  [
    "ScenarioTests", "StarterListTests", "EditorTests", "UndoTests", "RecoveryTests",
  ].map(name => starter_file("Tests/TideStarterAppTests/\{name}.swift"))
}

///|
test "each of the starter's flows an app may delete has its tests in a file deleted whole with it, so ScenarioTests passes unedited" {
  let own = ["season", "identify", "look-alikes"]
  let found = @project.task_problems(
    flowing(own),
    Some(guide_plan),
    guide_sources(own),
    tests=starter_tests(),
  )
  assert_eq(found.length(), 3, msg=found.join("\n"))
  for fault in found {
    assert_false(fault.contains("ScenarioTests.swift"), msg=fault)
  }
  assert_true(
    found[0].contains("Tests/GuideAppTests/EditorTests.swift"),
    msg=found[0],
  )
  assert_true(
    found[1].contains("Tests/GuideAppTests/UndoTests.swift"),
    msg=found[1],
  )
  assert_true(
    found[2].contains("Tests/GuideAppTests/RecoveryTests.swift"),
    msg=found[2],
  )
  // Of StarterListTests, which a sidebar keeps, the tests that hold the undo
  // bar are those named for it, as `help screens` says to delete them.
  let list = @project.template_text(
    "Tests/TideStarterAppTests/StarterListTests.swift",
  )
  for case in list.split("func test").to_array()[1:] {
    let case = case.to_owned()
    let name = case.split("(").next().unwrap().to_owned()
    let marked = [
      "UndoBar", "DeletionUndo", "StarterID.undo", "undoDelete", "undoable", "UndoTests.",
    ].any(mark => case.contains(mark))
    assert_eq(marked, name.contains("UndoBar"), msg=name)
  }
}

///|
test "the to-do's tick has its tests in TickTests, so an app whose items are not ticked deletes Item.done and toggle with it and edits no other test" {
  // StarterListTests goes with the sidebar, its TickableRow the tick's row.
  for name in ["ScenarioTests", "EditorTests", "UndoTests", "RecoveryTests"] {
    let text = @project.template_text("Tests/TideStarterAppTests/\{name}.swift")
    for mark in [".toggle(", ".done)", ".done,", ".done.", ".done ", ", done:"] {
      assert_false(text.contains(mark), msg="\{name} holds \{mark}")
    }
  }
  let tick = @project.template_text("Tests/TideStarterAppTests/TickTests.swift")
  assert_true(tick.contains(".toggle(") && tick.contains(".done"), msg=tick)
}

///|
test "an app of its own subject keeps none of the starter's flows its core tasks do not name: the editor, the undo bar, the recovery" {
  let own = ["season", "identify", "look-alikes"]
  let sources = guide_sources(own) +
    [
      starter_file("Sources/TideStarterApp/Scenarios.swift"),
      starter_file("Sources/TideStarterApp/Model.swift"),
      starter_file("Sources/TideStarterApp/Screens.swift"),
    ]
  let tests = starter_tests()
  let found = @project.task_problems(
    flowing(own),
    Some(guide_plan),
    sources,
    tests~,
  )
  assert_eq(found.length(), 3, msg=found.join("\n"))
  assert_true(found[0].contains("the starter's editor sheet"), msg=found[0])
  assert_true(
    found[0].contains("Sources/GuideApp/Screens.swift") &&
    found[0].contains("Tests/GuideAppTests/EditorTests.swift"),
    msg=found[0],
  )
  assert_true(found[1].contains("the starter's undo bar"), msg=found[1])
  assert_true(
    found[1].contains("Tests/GuideAppTests/StarterListTests.swift"),
    msg=found[1],
  )
  assert_true(
    found[2].contains("`recovered`") &&
    found[2].contains("keep it only by naming its scenario in a core task.") &&
    !found[2].contains("whose steps send"),
    msg=found[2],
  )
  // A flow a core task names stays, its machinery with it.
  let adding = guide_plan.replace(
    old="- Tell it from its look-alikes: `look-alikes`",
    new="- Add a find: `add-item`",
  )
  let kept = ["season", "identify", "add-item"]
  let found = @project.task_problems(
    flowing(kept),
    Some(adding),
    sources,
    tests~,
  )
  assert_eq(found.length(), 2, msg=found.join("\n"))
  assert_true(found[0].contains("the starter's undo bar"), msg=found[0])
  // With them gone, the list's states kept, it passes.
  let pruned = guide_sources(
    own + ["list-loaded", "list-empty", "list-failure"],
  )
  assert_eq(@project.task_problems(flowing(own), Some(guide_plan), pruned), [])
  // The starter itself, its Brief the to-do's, keeps them all.
  assert_eq(
    @project.task_problems(
      manifest(),
      Some(starter_plan()),
      starter_sources() + sources,
      tests~,
    ),
    [],
  )
}

///|
test "a sidebar app that deletes the undo bar's tests keeps StarterListTests' header, which names UndoBar only in a comment" {
  let own = ["season", "identify", "look-alikes"]
  let (path, list) = starter_file(
    "Tests/TideStarterAppTests/StarterListTests.swift",
  )
  let pieces = list.split("func test").to_array()
  let kept = pieces[1:]
    .iter()
    .filter(case => !case.split("(").next().unwrap().contains("UndoBar"))
    .map(case => case.to_owned())
    .collect()
  let pruned = ([pieces[0].to_owned()] + kept).join("func test")
  assert_true(pruned.contains("UndoBar"), msg="the header names it")
  assert_eq(
    @project.task_problems(flowing(own), Some(guide_plan), guide_sources(own), tests=[
      (path, pruned),
    ]),
    [],
  )
  // A mark in code, a string or a comment block around it aside, is refused
  // where it stands.
  let calling = "/* UndoBar */\nlet url = \"https://x\\\"\" // UndoBar\n    let bar = UndoBar(sidebar: true)\n"
  let found = @project.task_problems(
    flowing(own),
    Some(guide_plan),
    guide_sources(own),
    tests=[(path, pruned), ("Sources/GuideApp/Bar.swift", calling)],
  )
  assert_eq(found.length(), 1, msg=found.join("\n"))
  assert_true(
    found[0].contains("`Sources/GuideApp/Bar.swift:3` (`UndoBar`)"),
    msg=found[0],
  )
  assert_false(found[0].contains("StarterListTests"), msg=found[0])
}

///|
test "a mark in a string literal past its `//` is code, refused where it stands" {
  let own = ["season", "identify", "look-alikes"]
  let link = "let help = \"https://x/UndoBar\"\n"
  let found = @project.task_problems(
    flowing(own),
    Some(guide_plan),
    guide_sources(own),
    tests=[("Sources/GuideApp/Link.swift", link)],
  )
  assert_true(
    found
    .iter()
    .any(f => f.contains("`Sources/GuideApp/Link.swift:1` (`UndoBar`)")),
    msg=found.join("\n"),
  )
}

///|
/// What `task_problems` finds in a guide that deleted the starter's flows,
/// with `files` beside its scenarios.
fn guide_problems(files : Array[(String, String)]) -> Array[String] {
  let own = ["season", "identify", "look-alikes"]
  @project.task_problems(
    flowing(own),
    Some(guide_plan),
    guide_sources(own) + files,
  )
}

///|
test "an app's own undo and editTitle pass once the starter's bar and editor are gone" {
  let model =
    #|public enum AppAction { case retie(id: String), editTitle(id: String, text: String) }
    #|        case .editTitle(id: let id, text: let text):
    #|            state.rename(id, text)
    #|        SemanticItem(StarterID.undo, role: "button", label: "Undo")
    #|        SemanticItem(StarterID.titleField, role: "field", label: "Title")
    #|public enum StarterID {
    #|    public static let undo = "detail.undo" // once "items.undo"
    #|    public static let titleField = "detail.title-field"
    #|}
  let screens =
    #|        Button { send(.retie(id: id)) } label: { Text("Undo") }.semantic(StarterID.undo)
    #|        TextField("Title", text: title { .editTitle(id: id, text: $0) }).focusable(StarterID.titleField)
  assert_eq(
    guide_problems([
      ("Sources/GuideApp/Model.swift", model),
      ("Sources/GuideApp/Screens.swift", screens),
    ]),
    [],
  )
}

///|
test "the starter's undo bar and editor kept are refused, by their IDs and cases too, the message saying what is the app's own may be renamed" {
  let found = guide_problems([
    starter_file("Sources/TideStarterApp/Model.swift"),
    ("Sources/GuideApp/Bar.swift", ".semantic(StarterID.undo)\n"),
    ("Sources/GuideApp/Sheet.swift", ".focusable(StarterID.titleField)\n"),
  ])
  assert_eq(found.length(), 2, msg=found.join("\n"))
  let expected = [
    [
      "(`state.editor?.title`)", "`Sources/GuideApp/Sheet.swift:1` (`StarterID.titleField`)",
    ],
    ["(`undoDelete`)", "`Sources/GuideApp/Bar.swift:1` (`StarterID.undo`)"],
  ]
  for i, marks in expected {
    for mark in marks {
      assert_true(found[i].contains(mark), msg=found[i])
    }
    assert_true(
      found[i].contains(
        "a thing of the app's own that only shares one may be renamed",
      ),
      msg=found[i],
    )
  }
}

///|
test "a scenario made by a function that returns a `Scenario` is declared by its calls" {
  let sources = [
    (
      "Scenarios.swift", "let all = [\n  made(\"add-item\", \"Add\", state: s, fixtures: f, expect: []),\n  Text(\"edit-item\"),\n]\nprivate func made(_ id: String, _ t: String, state: AppState, fixtures: AppFixtures, steps: [Step<AppAction>] = [], expect: [Expectation]) -> Scenario<Probe> { Scenario(id, t, state: state, fixtures: fixtures, steps: steps, expect: expect) }\nstatic func other(_ id: String) -> Scenario<Probe> {\n  made(id, \"x\")\n}\nlet b = Self.other(\"complete-item\")\nfunc label(_ s: String) -> String { s }\nlet c = label(\"nope\")",
    ),
  ]
  assert_eq(@project.declared_scenarios(sources), ["add-item", "complete-item"])
}

///|
test "a core task's scenario of the app's own name keeps the starter's editor and undo bar when its steps send their actions" {
  let plan = guide_plan.replace(
    old="- Tell what I am holding: `identify`\n- Tell it from its look-alikes: `look-alikes`",
    new="- Correct a haul: `correct-haul`\n- Take a haul back: `delete-haul`",
  )
  let own = ["season", "correct-haul", "delete-haul"]
  let scenarios =
    #|        Scenario("season", "…"),
    #|        Scenario(
    #|            "correct-haul", "…", state: AppState(list: .loaded(sample)),
    #|            steps: [.send(.open(id: "item-first")), .send(.edit), .send(.editTitle(text: renamed)), .send(.save)]
    #|        ),
    #|        Scenario("delete-haul", "…", steps: [.send(.delete(id: "item-second"))]),
  let sources = [
    ("Sources/GuideApp/Scenarios.swift", scenarios),
    starter_file("Sources/TideStarterApp/Model.swift"),
    starter_file("Sources/TideStarterApp/Screens.swift"),
  ]
  let tests = starter_tests().filter(t => !t.0.has_suffix("RecoveryTests.swift"))
  assert_eq(@project.task_problems(flowing(own), Some(plan), sources, tests~), [])
  // A scenario whose steps send neither keeps neither, and the refusal says
  // what would keep it.
  let still = scenarios
    .replace(old=".send(.edit), ", new="")
    .replace(old=".send(.delete(id: \"item-second\"))", new="")
  let found = @project.task_problems(
    flowing(own),
    Some(plan),
    [("Sources/GuideApp/Scenarios.swift", still)] + sources[1:].to_owned(),
    tests~,
  )
  assert_eq(found.length(), 2, msg=found.join("\n"))
  assert_true(
    found[0].contains("the starter's editor sheet") &&
    found[0].contains(
      "one of any name whose steps send `.send(.add…)` or `.send(.edit…)`",
    ),
    msg=found[0],
  )
  assert_true(
    found[1].contains("the starter's undo bar") &&
    found[1].contains("`.send(.delete…)` or `.send(.undoDelete…)`"),
    msg=found[1],
  )
}
