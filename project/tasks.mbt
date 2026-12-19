///|
/// The design plan's path in a project.
pub let plan_path : String = "design/plan.md"

///|
/// The lines under `heading` in the markdown `plan`, to the next heading;
/// none when the plan has no such heading.
fn section(plan : String, heading : String) -> Array[String]? {
  let lines = plan.split("\n").map(l => l.to_owned()).collect()
  lines
  .search(heading)
  .map(start => {
    lines[start + 1:].iter().take_while(l => !l.has_prefix("#")).collect()
  })
}

///|
/// The core tasks the plan names, each a `- ` line under `## Core tasks`
/// without its dash; none when the plan has no such section.
pub fn core_tasks(plan : String) -> Array[String]? {
  section(plan, "## Core tasks").map(lines => {
    lines.filter_map(l => {
      if l.has_prefix("- ") {
        Some(l[2:].to_owned())
      } else {
        None
      }
    })
  })
}

///|
/// Each scenario id the Swift `sources` declare, `Scenario("<id>", …)`, in
/// order, each once; `MyScenario(` is another call.
pub fn declared_scenarios(sources : Array[(String, String)]) -> Array[String] {
  let found = []
  for source in sources {
    let pieces = source.1.split("Scenario(").map(p => p.to_owned()).collect()
    for i in 1..<pieces.length() {
      let before = pieces[i - 1].rev_iter().next().unwrap_or(' ')
      let after = pieces[i].trim_start(chars=" \n\t").split("\"").collect()
      if after.length() >= 3 &&
        after[0] == "" &&
        !(before.is_ascii_alphabetic() ||
        before.is_ascii_digit() ||
        before == '_') {
        let id = after[1].to_owned()
        if id != "" && !id.contains("\n") && !found.contains(id) {
          found.push(id)
        }
      }
    }
  }
  found
}

///|
/// The scenarios the template's app sources declare: with `modules`, the
/// capability modules'; without, the starter's own, its to-do flows.
pub fn starter_scenarios(modules~ : Bool = false) -> Array[String] {
  declared_scenarios(
    template_files.filter(f => {
      f.0.has_prefix("Sources/\{template_name}App/") &&
      f.0.has_suffix(".swift") &&
      (module_of(f.0) is Some(_)) == modules
    }),
  )
}

///|
/// A flow of the starter's to-do machinery that an app keeps only when a core
/// task names one of its `scenarios`: what it is, and the `marks` its
/// screens, reducer cases and tests leave in a source (ADR 0093). The
/// list's states (empty, loading, failure) are none: every app needs them.
priv struct StarterFlow {
  what : String
  scenarios : Array[String]
  marks : Array[String]
}

///|
/// The starter's flows an app of its own subject deletes unless its core
/// tasks name them: the editor's sheet, the undo bar a deletion leaves, and
/// the recovery from a failed load.
let prunable_flows : Array[StarterFlow] = [
  {
    what: "editor sheet",
    scenarios: ["new-item", "add-item", "edit-item"],
    marks: ["ItemEditorScreen", "StarterID.titleField", "editTitle"],
  },
  {
    what: "undo bar",
    scenarios: ["delete-item"],
    marks: ["UndoBar", "DeletionUndo", "StarterID.undo", "undoDelete"],
  },
  { what: "recovery from a failed load", scenarios: ["recovered"], marks: [], },
]

///|
/// The prefix of the core task that is the plan's signature interaction,
/// the one its winning concept names (ADR 0091).
pub let signature_task : String = "Signature interaction: "

///|
/// What the design plan's core tasks lack, each a sentence naming one thing
/// and what it may be (ADR 0082). `plan` is the project's plan, none when it
/// has none; `sources` its app's Swift sources, by path. An app whose Brief
/// is not the starter's keeps neither the starter's tasks nor exactly its
/// scenarios, and names its signature interaction as a core task whose
/// scenario is none of the starter's (ADR 0091), and keeps none of the
/// starter's flows its core tasks do not name, in `sources` or in `tests`,
/// its tests' Swift sources (ADR 0093).
pub fn task_problems(
  m : Manifest,
  plan : String?,
  sources : Array[(String, String)],
  tests~ : Array[(String, String)] = [],
) -> Array[String] {
  let how = "write it before any screen, three to five lines `- <what a person comes to do, in their words>: \\`<scenario>\\`` (`tide-xcode help design`, \"Core tasks\")"
  guard plan is Some(plan) else {
    return ["the design plan `\{plan_path}` is missing: \{how}"]
  }
  guard core_tasks(plan) is Some(tasks) else {
    return ["the design plan names no core tasks under `## Core tasks`: \{how}"]
  }
  let found = []
  if tasks.length() < 3 || tasks.length() > 5 {
    found.push(
      "the design plan names \{tasks.length()} core tasks: name three to five, what a person comes to the app to do",
    )
  }
  let declared = declared_scenarios(sources)
  let named = []
  // The signature task's scenario, empty when it names none.
  let mut signature : String? = None
  for task in tasks {
    if task.has_prefix(signature_task) {
      signature = Some("")
    }
    // Its scenario is in its last backticks.
    let parts = task.split("`").map(p => p.trim(chars=" ").to_owned()).collect()
    let n = parts.length()
    if n < 3 || parts[n - 2] == "" {
      found.push(
        "the core task \"\{task}\" names no scenario: end it with the scenario that shows it, in backticks",
      )
      continue
    }
    let s = parts[n - 2]
    if task.has_prefix(signature_task) {
      signature = Some(s)
    }
    if !declared.contains(s) {
      found.push(
        "the core task \"\{task}\" names the scenario `\{s}`, which no source declares: add `Scenario(\"\{s}\", …)` to the app's scenarios, or name one it has",
      )
    }
    named.push(s)
  }
  let flowing = m.core_flows.iter().flat_map(f => f.scenarios.iter()).collect()
  for flow in m.core_flows {
    for s in flow.scenarios {
      if !named.contains(s) {
        found.push(
          "the manifest's core flow `\{flow.id}` holds the scenario `\{s}`, which no core task names: the core flows are the core tasks' scenarios, so drop it from `core_flows` or name its task in the plan",
        )
      }
    }
  }
  for s in named {
    if !flowing.contains(s) {
      found.push(
        "the core task's scenario `\{s}` is in no core flow of the manifest: add a core flow for it to `core_flows` in `\{manifest_path}`",
      )
    }
  }
  let starter = template(plan_path)
  if section(plan, "## Brief") == section(starter, "## Brief") {
    return found
  }
  if core_tasks(starter) == Some(tasks) {
    found.push(
      "the design plan's Brief is the app's own, and its core tasks are still the starter's to-do's: name the tasks a person comes to this app for, each the scenario that shows it",
    )
  }
  let starters = starter_scenarios()
  match signature {
    None =>
      found.push(
        "the design plan names no signature interaction among its core tasks: write the winning concept's as one, a line `- \{signature_task}<what it does, the state before and after>, from `<the scenario of the state before>`: ` ending in the scenario of the app's own that performs it, in backticks",
      )
    Some(s) if starters.contains(s) =>
      found.push(
        "the signature interaction's scenario is `\{s}`, one of the starter's to-do flows, which do not perform it: add a scenario of the app's own that performs it, and name that one, after the scenario of the state before it in `from `…``",
      )
    Some(_) => ()
  }
  // A module's scenarios are `add`'s, never the app's choice.
  let modules = starter_scenarios(modules=true)
  let own = declared.filter(s => !modules.contains(s))
  if own.length() == starters.length() &&
    own.iter().all(s => starters.contains(s)) {
    found.push(
      "the app's scenarios are still exactly the starter's to-do flows (\{starters.join(", ")}) while its Brief is its own: make its core tasks' scenarios, and delete the starter's flows it has no use for",
    )
  }
  for flow in prunable_flows {
    if flow.scenarios.iter().any(s => named.contains(s)) {
      continue
    }
    let marks = flow.marks + flow.scenarios.map(s => "\"\{s}\"")
    let left = (sources + tests)
      .filter(f => marks.iter().any(mark => f.1.contains(mark)))
      .map(f => f.0)
    if !left.is_empty() {
      let flows = flow.scenarios.map(s => "`\{s}`").join(", ")
      found.push(
        "the starter's \{flow.what} (\{flows}) is still in \{left.join(", ")}, while no core task names it: delete its scenarios, screens, reducer cases and tests, and build the app's own tasks in its place; keep it only by naming its scenario in a core task",
      )
    }
  }
  found
}
