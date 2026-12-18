///|
/// The design plan's path in a project.
pub let plan_path : String = "design/plan.md"

///|
/// One of the app's core tasks, as the design plan names it: what a person
/// comes to the app to do, in their words, and the scenario that shows it.
#derive(Eq, Debug)
pub struct CoreTask {
  words : String
  scenario : String?
}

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
/// The core tasks the plan names: each `- ` line under `## Core tasks`, its
/// scenario in its last backticks; none when the plan has no such section.
pub fn core_tasks(plan : String) -> Array[CoreTask]? {
  section(plan, "## Core tasks").map(lines => {
    lines
    .filter(l => l.has_prefix("- "))
    .map(l => {
      let parts = l.split("`").map(p => p.trim(chars=" ").to_owned()).collect()
      let n = parts.length()
      let words = l[2:].to_owned()
      {
        words,
        scenario: if n >= 3 && parts[n - 2] != "" {
          Some(parts[n - 2])
        } else {
          None
        },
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
/// What the design plan's core tasks lack, each a sentence naming one thing
/// and what it may be (ADR 0082). `plan` is the project's plan, none when it
/// has none; `sources` its app's Swift sources, by path. An app whose Brief
/// is not the starter's keeps neither the starter's tasks nor exactly its
/// scenarios.
pub fn task_problems(
  m : Manifest,
  plan : String?,
  sources : Array[(String, String)],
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
  for task in tasks {
    match task.scenario {
      None =>
        found.push(
          "the core task \"\{task.words}\" names no scenario: end it with the scenario that shows it, in backticks",
        )
      Some(s) if !declared.contains(s) =>
        found.push(
          "the core task \"\{task.words}\" names the scenario `\{s}`, which no source declares: add `Scenario(\"\{s}\", …)` to the app's scenarios, or name one it has",
        )
      _ => ()
    }
  }
  let named = tasks.filter_map(t => t.scenario)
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
  // A module's scenarios are `add`'s, never the app's choice.
  let modules = starter_scenarios(modules=true)
  let own = declared.filter(s => !modules.contains(s))
  let starters = starter_scenarios()
  if own.length() == starters.length() &&
    own.iter().all(s => starters.contains(s)) {
    found.push(
      "the app's scenarios are still exactly the starter's to-do flows (\{starters.join(", ")}) while its Brief is its own: make its core tasks' scenarios, and delete the starter's flows it has no use for",
    )
  }
  found
}
