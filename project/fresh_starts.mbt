///|
/// A starting point a fresh call named, told only the app's Brief and core
/// tasks: who starts there, the core task it changes and what they meet.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct NamedStart {
  start : String
  task : String
  meets : String
}

///|
/// A named start the plan does not answer, and why.
#derive(Eq, Debug, ToJson)
pub(all) struct Unanswered {
  start : String
  task : String
  meets : String
  why : String
}

///|
/// The question a fresh call is asked for the starting points of the app
/// `plan` is of: its Brief and core tasks, and nothing of what the plan says
/// of them. None when the plan lacks either.
pub fn starts_question(plan : String) -> Json? {
  guard section(plan, "## Brief") is Some(brief) &&
    core_tasks(plan) is Some([_, ..] as tasks) else {
    return None
  }
  let kinds = StartKind::all()
    .map(k => "- \{@help.Table::code(k)}: \{@help.Table::help(k)}")
    .join("\n")
  let instructions =
    $|You are given an app by its `brief` and its `core_tasks` alone. Its author designed it for the one setup they were told of. Name who else opens it: the starting points from which a person, on the way through a core task, meets something the author's own setup never shows, and must do something else or be told something. They may differ in:
    $|
    $|\{kinds}
    $|
    $|Name only what follows from this app's own brief and tasks, not what any app may meet, each once, the likeliest first, ten at most. Join two only where together they ask something neither does alone. Answer one JSON object and nothing else: {"starts": [{"start": "<who, and what is so of their setup>", "task": "<the core task it changes, in its words>", "meets": "<what they meet there if the author never thought of it>"}]}.
  Some({
    "instructions": Json::string(instructions),
    "brief": Json::string(brief.join("\n").trim().to_owned()),
    "core_tasks": ToJson::to_json(tasks),
  })
}

///|
/// The question a second fresh call is asked: which of `named` the plan's
/// starting points leave unanswered, each by its number in `named`.
pub fn unanswered_question(plan : String, named : Array[NamedStart]) -> Json {
  let instructions =
    #|`starts` are starting points of an app, from which people open it, each with its `number`. `plan` is what the app's design plan says of starting points: each `- Start:` line names one, each `- From` line how core tasks end from it (a way through, another way to the same end, or a refusal in the app's words), each `- Does not matter` line what makes no difference, with why, and `- Pairs left out:` which were left out together. Say which of `starts` the plan does not answer. One is answered when a `- Start:` covers it, in whatever words, and its task ends there in a way that serves this person too, or when the reason given for leaving it out holds for it. It is not answered by a kind's name alone, nor by a reason that does not hold for this person. Judge nothing else. Answer one JSON object and nothing else: {"unanswered": [{"number": <its number>, "why": "<what the plan says nearest to it, and what that leaves open>"}]}, [] when all are answered.
  {
    "instructions": Json::string(instructions),
    "core_tasks": ToJson::to_json(core_tasks(plan).unwrap_or([])),
    "plan": Json::string(
      section(plan, starts_heading).unwrap_or([]).join("\n").trim().to_owned(),
    ),
    "starts": Json::array(
      named.mapi((i, n) => {
        "number": Json::number((i + 1).to_double()),
        "start": Json::string(n.start),
        "task": Json::string(n.task),
        "meets": Json::string(n.meets),
      }),
    ),
  }
}

///|
/// The starting points the first call's `answer` names; none when it is not
/// of the shape asked for.
pub fn named_starts(answer : Json) -> Array[NamedStart]? {
  guard answer is { "starts": starts, .. } else { return None }
  Some(@json.from_json(starts)) catch {
    _ => None
  }
}

///|
/// Those of `named` the second call's `answer` says are left unanswered;
/// none when it is not of the shape asked for, or numbers one never named.
pub fn unanswered(
  answer : Json,
  named : Array[NamedStart],
) -> Array[Unanswered]? {
  guard answer is { "unanswered": Array(items), .. } else { return None }
  let found = []
  for item in items {
    guard item is { "number": Number(n, ..), "why": String(why), .. } &&
      n.to_int() >= 1 &&
      n.to_int() <= named.length() else {
      return None
    }
    let start = named[n.to_int() - 1]
    found.push({
      start: start.start,
      task: start.task,
      meets: start.meets,
      why,
    })
  }
  Some(found)
}
