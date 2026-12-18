///|
/// The design plan's path in a project.
pub let plan_path : String = "design/plan.md"

///|
/// The heading of the plan's section that names the app's core tasks.
pub let core_tasks_heading : String = "## Core tasks"

///|
/// One of the app's core tasks, as the design plan names it: what a person
/// comes to the app to do, in their words, and the scenario that shows it.
#derive(Eq, Debug)
pub struct CoreTask {
  words : String
  scenario : String?
}

///|
/// The text under `heading` in the markdown `plan`, to the next heading of
/// its level; none when the plan has no such heading.
fn section(plan : String, heading : String) -> String? {
  let lines = plan.split("\n").map(l => l.to_owned()).collect()
  guard lines.search(heading) is Some(start) else { None }
  let under = []
  for line in lines[start + 1:] {
    if line.has_prefix("## ") || line.has_prefix("# ") {
      break
    }
    under.push(line)
  }
  Some(under.join("\n").trim(chars=" \n").to_owned())
}

///|
/// The core tasks the plan names: each `- ` line under `## Core tasks`,
/// its scenario the last word in backticks; none when the plan has no such
/// section.
pub fn core_tasks(plan : String) -> Array[CoreTask]? {
  section(plan, core_tasks_heading).map(text => {
    text
    .split("\n")
    .filter(l => l.has_prefix("- "))
    .map(l => {
      let words = l[2:].to_owned()
      let parts = words.split("`").map(p => p.to_owned()).collect()
      // Backticks in pairs: the scenario is the last pair's inside.
      let scenario = if parts.length() >= 3 {
        let inside = parts[parts.length() - 2 - (parts.length() + 1) % 2]
        if inside.trim(chars=" ") == "" {
          None
        } else {
          Some(inside.trim(chars=" ").to_owned())
        }
      } else {
        None
      }
      { words, scenario, }
    })
    .collect()
  })
}

///|
/// Each scenario id the Swift `sources` declare, `Scenario("<id>", …)`, in
/// order, each once.
pub fn declared_scenarios(sources : Array[(String, String)]) -> Array[String] {
  let found = []
  for source in sources {
    let cs = source.1.to_array()
    let n = cs.length()
    let call = "Scenario(".to_array()
    let mut i = 0
    while i + call.length() <= n {
      let mut matched = true
      for k in 0..<call.length() {
        if cs[i + k] != call[k] {
          matched = false
          break
        }
      }
      // A whole identifier: `MyScenario(` is another call.
      if matched &&
        i > 0 &&
        (
          cs[i - 1].is_ascii_alphabetic() ||
          cs[i - 1].is_ascii_digit() ||
          cs[i - 1] == '_'
        ) {
        matched = false
      }
      if !matched {
        i += 1
        continue
      }
      let mut j = i + call.length()
      while j < n && (cs[j] == ' ' || cs[j] == '\n' || cs[j] == '\t') {
        j += 1
      }
      if j < n && cs[j] == '"' {
        let start = j + 1
        let mut end = start
        while end < n && cs[end] != '"' && cs[end] != '\n' {
          end += 1
        }
        let id = String::from_array(cs[start:end])
        if end < n && cs[end] == '"' && id != "" && !found.contains(id) {
          found.push(id)
        }
      }
      i = j
    }
  }
  found
}

///|
/// The scenarios the template's app sources declare: with `modules`, those
/// the capability modules' files declare; without, the starter's own, its
/// to-do flows.
fn template_scenarios(modules~ : Bool) -> Array[String] {
  declared_scenarios(
    template_files.filter(f => {
      f.0.has_prefix("Sources/\{template_name}App/") &&
      f.0.has_suffix(".swift") &&
      (module_of(f.0) is Some(_)) == modules
    }),
  )
}

///|
/// The scenarios the starter declares: its to-do flows, no module's.
pub fn starter_scenarios() -> Array[String] {
  template_scenarios(modules=false)
}

///|
/// Whether `a` and `b` hold the same names, in any order.
fn same_set(a : Array[String], b : Array[String]) -> Bool {
  a.length() == b.length() && a.iter().all(x => b.contains(x))
}

///|
/// What the design plan's core tasks lack, each a sentence naming one thing
/// and what it may be (ADR 0082). `plan` is the project's plan, none when it
/// has none; `sources` its app's Swift sources, by path. The scenarios, the
/// manifest's core flows and the starter's tasks are all held to the
/// subject's own tasks: an app whose Brief is not the starter's keeps
/// neither the starter's tasks nor exactly its scenarios.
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
    return [
      "the design plan names no core tasks under `\{core_tasks_heading}`: \{how}",
    ]
  }
  let found = []
  if tasks.length() < 3 || tasks.length() > 5 {
    found.push(
      "the design plan names \{tasks.length()} core tasks: name three to five, what a person comes to the app to do",
    )
  }
  let declared = declared_scenarios(sources)
  let named = []
  for task in tasks {
    match task.scenario {
      None =>
        found.push(
          "the core task \"\{task.words}\" names no scenario: end it with the scenario that shows it, in backticks",
        )
      Some(s) => {
        if !declared.contains(s) {
          found.push(
            "the core task \"\{task.words}\" names the scenario `\{s}`, which no source declares: add `Scenario(\"\{s}\", …)` to the app's scenarios, or name one it has",
          )
        }
        if !named.contains(s) {
          named.push(s)
        }
      }
    }
  }
  let flowing = []
  for flow in m.core_flows {
    for s in flow.scenarios {
      if !named.contains(s) {
        found.push(
          "the manifest's core flow `\{flow.id}` holds the scenario `\{s}`, which no core task names: the core flows are the core tasks' scenarios, so drop it from `core_flows` or name its task in the plan",
        )
      }
      flowing.push(s)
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
  if section(plan, "## Brief") != section(starter, "## Brief") {
    if core_tasks(starter) == Some(tasks) {
      found.push(
        "the design plan's Brief is the app's own, and its core tasks are still the starter's to-do's: name the tasks a person comes to this app for, each the scenario that shows it",
      )
    }
    // A module's scenarios are `add`'s, never the app's choice.
    let modules = template_scenarios(modules=true)
    let starters = starter_scenarios()
    if same_set(declared.filter(s => !modules.contains(s)), starters) {
      found.push(
        "the app's scenarios are still exactly the starter's to-do flows (\{starters.join(", ")}) while its Brief is its own: make its core tasks' scenarios, and delete the starter's flows it has no use for",
      )
    }
  }
  found
}
