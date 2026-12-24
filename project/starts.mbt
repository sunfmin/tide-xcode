///|
/// What may differ between the people who open an app, so that one meets on
/// a core task what another does not (ADR 0162).
#derive(Eq, Debug)
pub(all) enum StartKind {
  Device
  System
  Installed
  Allowed
  Account
  Network
  Connected
  Return
}

///|
/// Every kind, in the order the manual lists them.
pub fn StartKind::all() -> Array[StartKind] {
  [Device, System, Installed, Allowed, Account, Network, Connected, Return]
}

///|
pub impl @help.Table for StartKind with fn code(self) {
  match self {
    Device => "device"
    System => "system"
    Installed => "installed"
    Allowed => "allowed"
    Account => "account"
    Network => "network"
    Connected => "connected"
    Return => "return"
  }
}

///|
pub impl @help.Table for StartKind with fn help(self) {
  match self {
    Device =>
      "The device and its role: a phone that controls, a tablet on the wall that shows."
    System =>
      "The system's version: one that lacks what a newer one does for the app."
    Installed =>
      "What is installed: a second part of the app, on this device or another, or an app it hands over to."
    Allowed =>
      "What is switched on or allowed: a permission refused, Bluetooth off, notifications off."
    Account => "The account: none, signed out, one with no right to this."
    Network => "The network: none, or one that does not reach the service."
    Connected =>
      "What else is connected: an accessory that is off, not paired, paired to another phone, on older firmware."
    Return =>
      "A first open with nothing kept, or a return after an earlier version left its data and settings."
  }
}

///|
/// What an end of a core task may name to show it is there.
pub(all) enum Proofs {
  /// A scenario the project's Swift sources declare, each source by its path.
  Scenarios(Array[(String, String)])
  /// In a directory `new` did not write: such a scenario, a test one of the
  /// Swift `sources` holds, or a picture, one of `pictures`, by its path.
  Outside(sources~ : Array[(String, String)], pictures~ : Array[String])
  /// Any name: the plan is read before what it names is built.
  Planned
}

///|
/// What a plan is told of a name that proves nothing, none of one that does.
fn Proofs::judge(self : Proofs) -> (String) -> String? {
  let (known, told) = match self {
    Planned => return _ => None
    Scenarios(sources) =>
      (
        declared_scenarios(sources),
        name => "the scenario `\{name}`, which no source declares",
      )
    Outside(sources~, pictures~) =>
      (
        [
          ..declared_scenarios(sources),
          ..sources.iter().flat_map(s => declared_tests(s.1).iter()).to_array(),
          ..pictures,
        ],
        (name : String) => {
          "`\{name}`, which is no test or scenario of a Swift source here, nor a picture's path"
        },
      )
  }
  name => if known.contains(name) { None } else { Some(told(name)) }
}

///|
/// The tests the Swift `text` declares, by function name: XCTest's
/// `func test…(`, and a function marked `@Test`.
fn declared_tests(text : String) -> Array[String] {
  let found = []
  let pieces = text.split("func ").map(p => p.to_owned()).to_array()
  for i in 1..<pieces.length() {
    let name = pieces[i]
      .iter()
      .take_while(c => c.is_ascii_alphabetic() || c.is_ascii_digit() || c == '_')
      .collect()
      |> String::from_array
    // What stands between the declaration before and this one.
    let before = pieces[i - 1].split("}").last().unwrap_or("")
    if name != "" && (name.has_prefix("test") || before.contains("@Test")) {
      found.push(name)
    }
  }
  found
}

///|
let picture_suffixes : Array[String] = [
  ".png", ".jpg", ".jpeg", ".heic", ".gif", ".webp",
]

///|
/// Each picture the plan's core tasks and starting points name, by the path
/// it is named by, each once: what a caller looks for on disk.
pub fn named_pictures(plan : String) -> Array[String] {
  let found = []
  for heading in ["## Core tasks", starts_heading] {
    for line in section(plan, heading).unwrap_or([]) {
      if line.contains("`") {
        for name in backticked(line) {
          if picture_suffixes.iter().any(s => name.to_lower().has_suffix(s)) &&
            !found.contains(name) {
            found.push(name)
          }
        }
      }
    }
  }
  found
}

///|
let starts_heading : String = "## Starting points"

///|
let starts_how : String = "`tide-xcode help starting-points`"

///|
/// `<head> [<kinds>]: <why>`, as a `- Start:` or `- Does not matter` line
/// holds it: the head, its kinds' codes and the reason. None when it is not.
fn kinds_line(text : String) -> (String, Array[String], String)? {
  guard text.find(" [") is Some(open) && text.find("]: ") is Some(close) else {
    return None
  }
  guard open + 2 <= close else { return None }
  Some(
    (
      text[:open].trim().to_owned(),
      text[open + 2:close].split(",").map(k => k.trim().to_owned()).to_array(),
      text[close + 3:].trim().to_owned(),
    ),
  )
}

///|
/// What an end lacks, `<one of three>, …, `<proof>``, as the rest of a
/// sentence that names its task and its starting point; none when it is
/// whole and `judge` finds nothing against its proof.
fn end_problem(end : String, judge : (String) -> String?) -> String? {
  let said = match end.rev_find(" `") {
    Some(at) => end[:at].to_owned()
    None => end
  }
  if end.has_prefix("refused") {
    let quoted = said.split("\"").to_array()
    if quoted.length() < 3 || words(quoted[1].to_owned()) < fewest_words {
      return Some(
        "is refused, not in the app's words: quote what the screen says, what is missing and what to do about it, `refused, \"<the words>\", `<scenario>``",
      )
    }
  } else if end.has_prefix("another way") {
    if words(said) < 2 + fewest_words {
      return Some(
        "takes another way and does not say what the other way is: `another way, <what it is, in \{fewest_words} words or more>, `<scenario>``",
      )
    }
  } else if !end.has_prefix("a way through") {
    return Some(
      "has none of the three ends: begin it `a way through`, `another way` or `refused` (\{starts_how})",
    )
  }
  match task_scenario(end) {
    None =>
      Some(
        "names no scenario: finish it with the one that shows it, in backticks",
      )
    Some(name) =>
      judge(name).map(told => "names \{told}: add it, or name one that is there")
  }
}

///|
/// What the plan's `## Starting points` lack, each a sentence naming one
/// thing and what it may be (ADR 0162): every kind of difference placed,
/// under a `- Start: <name> [<kinds>]: <who>` or, with why, under a
/// `- Does not matter [<kinds>]: <why>`; a start of two kinds at most, and
/// with more than one start a `- Pairs left out: <which, and why>`; and for
/// each core task from each start one end, `- From <start>, `<task's
/// scenario>`…: <end>, `<scenario>``, its scenario one of `proofs`.
pub fn start_problems(plan : String, proofs : Proofs) -> Array[String] {
  guard section(plan, starts_heading) is Some(lines) else {
    return [
      "the design plan has no `\{starts_heading}`: name what differs between the people who open the app, and how each core task ends from each (\{starts_how})",
    ]
  }
  let found = []
  let judge = proofs.judge()
  let tasks = core_tasks(plan)
    .unwrap_or([])
    .filter_map(task => task_scenario(task).map(s => (task, s)))
  let codes = StartKind::all().map(k => @help.Table::code(k))
  let placed = []
  let starts : Array[String] = []
  let mut pairs = false
  // Each start and task ended, by the start's name and the task's scenario.
  let ended : Array[(String, String)] = []
  let ends = []
  for line in lines {
    guard line.has_prefix("- ") else { continue }
    let line = line[2:].to_owned()
    if line.has_prefix("Pairs left out:") {
      pairs = words(line) >= 3 + fewest_words
    } else if line.has_prefix("From ") {
      // Read once every start is known.
      ends.push(line)
    } else if line.has_prefix("Start:") || line.has_prefix("Does not matter") {
      let start = line.has_prefix("Start:")
      let rest = if start { line[6:].to_owned() } else { line }
      guard kinds_line(rest) is Some((name, kinds, why)) &&
        name != "" &&
        !name.contains("`") else {
        found.push(
          "the starting points' line \"\{line}\" is not read: write `- Start: <name> [<kinds>]: <who it is>` or `- Does not matter [<kinds>]: <why>` (\{starts_how})",
        )
        continue
      }
      for kind in kinds {
        if codes.contains(kind) {
          placed.push(kind)
        } else {
          found.push(
            "the starting points' line \"\{line}\" names the kind `\{kind}`, not one of \{codes.map(c => "`\{c}`").join(", ")}",
          )
        }
      }
      if start {
        starts.push(name)
        if kinds.length() > 2 {
          found.push(
            "the starting point \"\{name}\" joins \{kinds.length()} kinds: a pair at most, and only one that changes what a person must do",
          )
        }
      } else if words(why) < fewest_words {
        found.push(
          "the starting points say \{kinds.map(c => "`\{c}`").join(", ")} does not matter and the line gives no reason: say why, for this app, in \{fewest_words} words or more",
        )
      }
    }
  }
  let unplaced = codes.filter(c => !placed.contains(c))
  if !unplaced.is_empty() {
    found.push(
      "the starting points say nothing of \{unplaced.map(c => "`\{c}`").join(", ")}: give each a `- Start:` where it changes what a person must do, else a `- Does not matter [<kinds>]: <why>` (\{starts_how})",
    )
  }
  if starts.length() > 1 && !pairs {
    found.push(
      "the starting points hold \{starts.length()} starts and no `- Pairs left out: <which, and why>`: say which of them, met together, you left out",
    )
  }
  for line in ends {
    guard line.find("`") is Some(first) &&
      line.find("`: ") is Some(at) &&
      first < at else {
      found.push(
        "the starting points' line \"\{line}\" is not read: write `- From <start>, `<a core task's scenario>`: <a way through, another way or refused>, …, `<scenario>`` (\{starts_how})",
      )
      continue
    }
    let start = line[5:first].trim(chars=" ,").to_owned()
    if !starts.contains(start) {
      found.push(
        "the starting points' line \"\{line}\" is from \"\{start}\", no `- Start:` of the plan",
      )
      continue
    }
    let end = line[at + 3:].trim().to_owned()
    let problem = end_problem(end, judge)
    for name in backticked(line[first:at + 1].to_owned()) {
      guard tasks.iter().find_first(t => t.1 == name) is Some((task, _)) else {
        found.push(
          "the end from \"\{start}\" is of `\{name}`, which ends no core task: name a task by the scenario its line ends in",
        )
        continue
      }
      ended.push((start, name))
      if problem is Some(problem) {
        found.push("the core task \"\{task}\" from \"\{start}\" \{problem}")
      }
    }
  }
  for start in starts {
    for task in tasks {
      if !ended.contains((start, task.1)) {
        found.push(
          "the core task \"\{task.0}\" has no end from \"\{start}\": add `- From \{start}, `\{task.1}`: …`, a way through, another way or a refusal that says what to do (\{starts_how})",
        )
      }
    }
  }
  found
}

///|
/// What the plan of a directory `new` did not write lacks: core tasks, each
/// ending in what shows it, and its starting points (`start_problems`).
pub fn outside_problems(
  plan : String,
  sources : Array[(String, String)],
  pictures : Array[String],
) -> Array[String] {
  let proofs = Outside(sources~, pictures~)
  let judge = proofs.judge()
  let found = []
  let tasks = core_tasks(plan).unwrap_or([])
  if tasks.is_empty() {
    found.push(
      "the design plan names no core tasks under `## Core tasks`: write three to five lines `- <what a person comes to do>: `<the test, picture or scenario that shows it>``",
    )
  }
  for task in tasks {
    match task_scenario(task) {
      None =>
        found.push(
          "the core task \"\{task}\" names nothing that shows it: end it with a test, a picture's path or a scenario, in backticks",
        )
      Some(name) =>
        if judge(name) is Some(told) {
          found.push("the core task \"\{task}\" names \{told}")
        }
    }
  }
  [..found, ..start_problems(plan, proofs)]
}
