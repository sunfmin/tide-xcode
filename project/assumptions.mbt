///|
let assumptions_heading : String = "## Assumptions"

///|
let assumptions_how : String = "`tide-xcode help assumptions`"

///|
/// What a false assumption changes, the most first: the order to try them.
let stakes : Array[String] = ["concept", "task", "screen"]

///|
/// What came of an assumption, one line of the plan each, in order.
priv enum Trace {
  /// A trial's result, on `basis`: the real thing, or what stands in for it.
  Tried(held~ : Bool, basis~ : String)
  /// A fault found in the approach.
  Fault
  /// A fresh call's answer.
  Called(String)
  /// What the owner said of it: that, or `accepted`.
  Ruled(String)
  /// A choice put to the owner.
  Asked(String)
}

///|
/// Something a core task needs that nobody has seen work (ADR 0168).
priv struct Assumption {
  says : String
  /// Its place in `stakes`, past them all when it names none of them.
  stake : Int32
  /// The way the app does what this is of, which others may share.
  approach : String
  if_false : String
  trial : String
  instead : String
  /// The scenarios of the core tasks that rest on it.
  tasks : Array[String]
  /// Each trace with its line, less its dash.
  traces : Array[(Trace, String)]
  /// The plan's line its last one is, counted from 0.
  last : Int32
}

///|
/// Why it is open, none once settled: by its latest real result, or the
/// owner's acceptance.
fn Assumption::open(self : Assumption) -> String? {
  let mut why = "nobody has tried it"
  let mut settled = false
  let mut real = false
  for trace in self.traces {
    match trace.0 {
      Tried(basis="real", held~) => {
        real = true
        settled = held
        why = "it failed when tried"
      }
      // What stands in for the real thing settles nothing, either way.
      Tried(basis~, ..) =>
        if !real {
          why = "its result is of a \{basis}, which settles nothing"
        }
      Ruled("accepted") => settled = true
      _ => ()
    }
  }
  if settled {
    None
  } else {
    Some(why)
  }
}

///|
/// What came of it since a fresh call or the owner last answered: how many
/// real failures, and how many faults.
fn Assumption::unanswered(self : Assumption) -> (Int32, Int32) {
  let mut failures = 0
  let mut faults = 0
  for trace in self.traces {
    match trace.0 {
      Tried(held=false, basis="real") => failures += 1
      Fault => faults += 1
      Called(_) | Ruled(_) => {
        failures = 0
        faults = 0
      }
      _ => ()
    }
  }
  (failures, faults)
}

///|
/// The plan's assumptions as written, the scenarios of the core tasks it
/// calls integrated, and what is wrong with the form of either.
priv struct Assumptions {
  list : Array[Assumption]
  integrated : Array[String]
  problems : Array[String]
}

///|
/// The trace the plan's `line` writes, `<head>: <rest>`; none when it is not
/// of its head's form.
fn trace(head : String, rest : String) -> Trace? {
  if head == "Asks the owner" {
    return Some(Asked(rest))
  }
  guard rest.find(": ") is Some(at) else { return None }
  let parts = rest[:at].split(", ").map(p => p.trim().to_owned()).to_array()
  let said = rest[at + 2:].trim().to_owned()
  // A day, `2026-12-24`.
  guard parts[0].length() == 10 &&
    parts[0].iter().all(c => c.is_ascii_digit() || c == '-') &&
    said != "" else {
    return None
  }
  match (head, parts[1:]) {
    ("Result", ["held" | "failed" as end, basis, _, ..]) if [
        "real", "fixture", "fake", "document",
      ].contains(basis) => Some(Tried(held=end == "held", basis~))
    ("Fault", []) => Some(Fault)
    ("Fresh call", ["keep" | "change" | "drop" as answer]) =>
      Some(Called(answer))
    ("Owner", ["accepted" | "keep" | "change" | "drop" as answer]) if said.contains(
        "\"",
      ) => Some(Ruled(answer))
    _ => None
  }
}

///|
/// How each trace's line is written.
let trace_forms : Map[String, String] = {
  "Result": "<day>, <held or failed>, <real, fixture, fake or document>, <on what>: <what was seen>",
  "Fault": "<day>: <what went wrong>",
  "Fresh call": "<day>, <keep, change or drop>: <why>",
  "Owner": "<day>, <accepted, keep, change or drop>: \"<what they said, in their words>\"",
  "Asks the owner": "<the choice>",
}

///|
/// Reads the plan's `## Assumptions`.
fn assumptions(plan : String) -> Assumptions {
  let list : Array[Assumption] = []
  let integrated = []
  let problems = []
  guard section(plan, assumptions_heading) is Some(lines) else {
    return {
      list,
      integrated,
      problems: [
        "the design plan has no `\{assumptions_heading}`: list what a core task needs that nobody has seen work, or `- Nothing assumed: <why>` (\{assumptions_how})",
      ],
    }
  }
  let from = plan
    .split("\n")
    .map(l => l.to_owned())
    .to_array()
    .search(assumptions_heading)
    .unwrap_or(0) +
    1
  let tasks = core_tasks(plan).unwrap_or([]).filter_map(task_scenario)
  let known = (names : Array[String]) => {
    for name in names {
      if !tasks.contains(name) {
        problems.push(
          "the assumptions name `\{name}`, which ends no core task: name a task by the scenario its line ends in",
        )
      }
    }
  }
  let mut nothing = false
  for i, line in lines {
    guard line.has_prefix("- ") && line.find(":") is Some(at) else { continue }
    let head = line[2:at].to_owned()
    let rest = line[at + 1:].trim().to_owned()
    if head.has_prefix("Assumed") {
      let stake = head[7:].trim(chars=" []").to_owned()
      if !stakes.contains(stake) {
        problems.push(
          "the assumption \"\{rest}\" changes `\{stake}`, not one of \{stakes.map(s => "`\{s}`").join(", ")}: write `- Assumed [<what changes if it is false>]: <what must be true>`",
        )
      }
      list.push({
        says: rest.trim_end(chars=".").to_owned(),
        stake: stakes.search(stake).unwrap_or(stakes.length()),
        approach: "",
        if_false: "",
        trial: "",
        instead: "",
        tasks: [],
        traces: [],
        last: from + i,
      })
      continue
    }
    if head == "Nothing assumed" {
      nothing = words(rest) >= fewest_words
      continue
    }
    if head == "Integrated" {
      let names = backticked(rest)
      known(names)
      integrated.append(names)
      continue
    }
    guard list.last() is Some(a) else { continue }
    let read = match head {
      "Approach" => { ..a, approach: rest.trim_end(chars=".").to_owned(), }
      "If false" => { ..a, if_false: rest, }
      "Trial" => { ..a, trial: rest, }
      "Instead" => { ..a, instead: rest, }
      "Rests on it" => {
        let tasks = if rest.contains("`") { backticked(rest) } else { [] }
        known(tasks)
        { ..a, tasks, }
      }
      _ => {
        guard trace_forms.get(head) is Some(form) else { continue }
        match trace(head, rest) {
          Some(trace) => a.traces.push((trace, line[2:].to_owned()))
          None =>
            problems.push(
              "the assumption \"\{a.says}\": its line \"\{line}\" is not read: write `- \{head}: \{form}`",
            )
        }
        a
      }
    }
    list[list.length() - 1] = { ..read, last: from + i, }
  }
  if list.is_empty() && !nothing {
    problems.push(
      "the design plan's `\{assumptions_heading}` names none: write `- Assumed [<\{stakes.join(", ")}>]: …` for what nobody has seen work, or `- Nothing assumed: <why, in \{fewest_words} words or more>` (\{assumptions_how})",
    )
  }
  for a in list {
    for
      named in [
        ("Approach", a.approach),
        ("If false", a.if_false),
        ("Trial", a.trial),
        ("Instead", a.instead),
      ] {
      let (field, said) = named
      if words(said) < fewest_words {
        problems.push(
          "the assumption \"\{a.says}\" names no `\{field}:` in \{fewest_words} words or more (\{assumptions_how})",
        )
      }
    }
    if a.tasks.is_empty() &&
      !a.traces.iter().any(e => e.0 is (Called("drop") | Ruled("drop"))) {
      problems.push(
        "the assumption \"\{a.says}\" names no core task that rests on it: write `- Rests on it: `<a task's scenario>`, …`, and `nothing` only once its approach was dropped by a fresh call or the owner",
      )
    }
  }
  { list, integrated, problems, }
}

///|
/// The approaches a fresh call is to judge before any more is mended: one
/// whose assumption failed on the real thing, or that met a second fault,
/// under any of its assumptions, since it was last answered.
fn Assumptions::due(self : Assumptions) -> Array[String] {
  let met : Map[String, (Int32, Int32)] = Map([])
  for a in self.list {
    let (failures, faults) = a.unanswered()
    let before = met.get(a.approach).unwrap_or((0, 0))
    met[a.approach] = (before.0 + failures, before.1 + faults)
  }
  met.iter().filter(m => m.1.0 > 0 || m.1.1 > 1).map(m => m.0).to_array()
}

///|
/// Why the core task ending in `scenario` is not to be integrated: each
/// assumption of the plan it rests on that is open, with why.
fn Assumptions::unproved(
  self : Assumptions,
  scenario : String,
) -> Array[String] {
  self.list.filter_map(a => {
    guard a.tasks.contains(scenario) && a.open() is Some(why) else {
      return None
    }
    Some(
      "it rests on the open assumption \"\{a.says}\": \{why}. Try it on the real thing (\{a.trial}) and keep the result, or keep the owner's words that accept it (\{assumptions_how})",
    )
  })
}

///|
/// Why the core task ending in `scenario` is not to be connected to anything
/// live yet, none when nothing it rests on is open (ADR 0168).
pub fn unproved(plan : String, scenario : String) -> Array[String] {
  assumptions(plan).unproved(scenario)
}

///|
/// What is wrong with the form of the plan's `## Assumptions` alone.
pub fn assumption_form_problems(plan : String) -> Array[String] {
  assumptions(plan).problems
}

///|
/// What the plan's `## Assumptions` lack (ADR 0168), each a sentence: what is
/// wrong with their form, each approach a fresh call is to judge, and each
/// core task called integrated while an assumption it rests on is open.
pub fn assumption_problems(plan : String) -> Array[String] {
  let read = assumptions(plan)
  let found = read.problems.copy()
  for approach in read.due() {
    found.push(
      "the approach \"\{approach}\" failed its trial or met a second fault: mend it no further, and run `tide-xcode reconsider <dir>`, which asks a fresh call whether to keep, change or drop it",
    )
  }
  let tasks = core_tasks(plan).unwrap_or([])
  for name in read.integrated {
    let task = tasks
      .iter()
      .find_first(t => task_scenario(t) == Some(name))
      .unwrap_or(name)
    for why in read.unproved(name) {
      found.push("the core task \"\{task}\" is called integrated, and \{why}")
    }
  }
  found
}

///|
/// The open assumptions a core task still rests on, in the order to try
/// them: what changes the design most, then what more tasks rest on, then the
/// plan's order.
fn Assumptions::to_try(self : Assumptions) -> Array[Assumption] {
  let open = self.list.filter(a => !a.tasks.is_empty() && a.open() is Some(_))
  open.sort_by((a, b) => {
    match a.stake.compare(b.stake) {
      0 =>
        match b.tasks.length().compare(a.tasks.length()) {
          0 => a.last.compare(b.last)
          order => order
        }
      order => order
    }
  })
  open
}

///|
/// A warning when a screen that rests on the assumption to try first is
/// built, as `proofs` tell, before it is settled.
pub fn built_too_soon(plan : String, proofs : Proofs) -> String? {
  guard assumptions(plan).to_try() is [first, ..] else { return None }
  let judge = proofs.judge()
  let built = first.tasks.filter(t => judge(t) is None)
  if built.is_empty() {
    return None
  }
  Some(
    "\{built.map(t => "`\{t}`").join(", ")} stands on \"\{first.says}\", the open assumption that would change the design most: try it before building more on it (\{first.trial})",
  )
}

///|
/// What was seen of `approach` under each of its assumptions, as written,
/// and what the app may do instead.
fn Assumptions::seen(
  self : Assumptions,
  approach : String,
) -> (Array[String], Array[String]) {
  let of_ = self.list.filter(a => a.approach == approach)
  (
    of_
    .iter()
    .flat_map(a => {
      a.traces
      .iter()
      .filter(e => e.0 is (Tried(_) | Fault | Ruled(_)))
      .map(e => e.1)
    })
    .to_array(),
    of_.map(a => a.instead),
  )
}

///|
/// Where the plan's assumptions stand, as `inspect` answers it: what is
/// wrong with their form, those open in the order to try them, the
/// approaches `reconsider` is to ask about, and each choice the owner has not
/// answered, with what was seen and what a fresh call recommends.
pub fn assumptions_json(plan : String) -> Json {
  let read = assumptions(plan)
  let open = read
    .to_try()
    .map(a => {
      let one : Json = {
        "assumption": Json::string(a.says),
        "why": Json::string(a.open().unwrap_or("")),
        "changes": Json::string(stakes.get(a.stake).unwrap_or("")),
        "core_tasks": ToJson::to_json(a.tasks),
        "results": ToJson::to_json(a.traces.map(e => e.1)),
        "approach": Json::string(a.approach),
        "if_false": Json::string(a.if_false),
        "trial": Json::string(a.trial),
        "instead": Json::string(a.instead),
      }
      one
    })
  let choices : Array[Json] = []
  for a in read.list {
    let mut question : String? = None
    let mut recommended = ""
    for trace in a.traces {
      match trace {
        (Asked(asked), _) => question = Some(asked)
        (Ruled(_), _) => question = None
        (Called(answer), line) =>
          recommended = "\{answer}: " +
            line.split(": ").to_array()[2:]
            .iter()
            .map(p => p.to_owned())
            .join(": ")
        _ => ()
      }
    }
    if question is Some(question) {
      let (results, instead) = read.seen(a.approach)
      choices.push({
        "approach": Json::string(a.approach),
        "question": Json::string(question),
        "results": ToJson::to_json(results),
        "instead": ToJson::to_json(instead),
        "recommended": Json::string(recommended),
      })
    }
  }
  {
    "problems": ToJson::to_json(read.problems),
    "open": Json::array(open),
    "reconsider": ToJson::to_json(read.due()),
    "owner": Json::array(choices),
  }
}

///|
/// Each approach a fresh call is to judge, with its question: the app's
/// Brief, the core tasks that rest on it, what was seen and the
/// alternatives, and nothing of what the author holds of them.
pub fn reconsider_questions(plan : String) -> Array[(String, Json)] {
  let read = assumptions(plan)
  let instructions =
    #|An app's `core_tasks` were designed on one `approach`, which rests on the `assumptions` given. `results` is what was seen when it was tried or built, each line with its day; only a result marked `real` is of the real thing. `instead` holds the alternatives. Judge whether the approach still serves the people the `brief` describes, as if nothing had been built: the work already done is no reason to keep it, and neither is a fault that one repair ends a reason to leave it. Answer `keep` when what was seen is a fault of this build and not of the approach, `change` when the approach serves only once part of it is done another way, `drop` when an alternative serves the task better or the approach cannot. Where your answer gives up something the brief promises a person, or costs the owner money, an account or a promise to others, the choice is the owner's: put it to them as one question naming the ways open to them, in words of what a person using the app gets, with no fault report. Two short sentences each at most. Answer one JSON object and nothing else: {"answer": "keep" | "change" | "drop", "why": "<what decides it, and for change or drop what to do instead>", "owner": "<the question>" or null}.
  read
  .due()
  .map(approach => {
    let of_ = read.list.filter(a => a.approach == approach)
    let (results, instead) = read.seen(approach)
    let question : Json = {
      "instructions": Json::string(instructions),
      "brief": Json::string(
        section(plan, "## Brief").unwrap_or([]).join("\n").trim().to_owned(),
      ),
      "core_tasks": ToJson::to_json(
        core_tasks(plan)
        .unwrap_or([])
        .filter(t => {
          task_scenario(t) is Some(s) &&
          of_.iter().any(a => a.tasks.contains(s))
        }),
      ),
      "approach": Json::string(approach),
      "assumptions": Json::array(
        of_.map(a => {
          "assumption": Json::string(a.says),
          "if_false": Json::string(a.if_false),
        }),
      ),
      "results": ToJson::to_json(results),
      "instead": ToJson::to_json(instead),
    }
    (approach, question)
  })
}

///|
/// The plan with the fresh call's `answer` of `approach`, given `on` that
/// day, written under each assumption of it, and under the first the choice
/// it leaves the owner; none when it is not of the shape asked for.
pub fn reconsidered(
  plan : String,
  approach : String,
  answer : Json,
  on~ : String,
) -> String? {
  guard answer
    is {
      "answer": String("keep" | "change" | "drop" as said),
      "why": String(why),
      ..
    } else {
    return None
  }
  let one_line = (text : String) => {
    text.split("\n").map(l => l.trim().to_owned()).join(" ").trim().to_owned()
  }
  guard one_line(why) != "" else { return None }
  let of_ = assumptions(plan).list.filter(a => a.approach == approach)
  let lines = plan.split("\n").map(l => l.to_owned()).to_array()
  // From the last, so each line's place holds.
  for i = of_.length() - 1; i >= 0; i = i - 1 {
    if i == 0 &&
      answer is { "owner": String(asked), .. } &&
      one_line(asked) != "" {
      lines.insert(of_[i].last + 1, "- Asks the owner: \{one_line(asked)}")
    }
    lines.insert(
      of_[i].last + 1,
      "- Fresh call: \{on}, \{said}: \{one_line(why)}",
    )
  }
  Some(lines.join("\n"))
}
