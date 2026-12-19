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
      "detail", "new-item", "recovered",
    ] {
    assert_true(starter.contains(s), msg=s)
  }
  assert_eq(starter.length(), 13)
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
  assert_eq(found.length(), 3)
  assert_true(found[0].contains("its core tasks are still the starter's"))
  assert_true(found[1].contains("`complete-item`, one of the starter's"))
  assert_true(found[2].contains("still exactly the starter's to-do flows"))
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
