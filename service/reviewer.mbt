///|
/// The program asked for a review, as `ask` starts it, and the name its
/// record and `doctor` give it. `built_in` is whether it is the tool's own,
/// whose engines' words at a usage limit are known; `others` names those that
/// answered in its place once its account was at one.
priv struct Reviewer {
  name : String
  program : String
  args : Array[String]
  built_in : Bool
  others : Array[String]
}

///|
/// The name a record keeps of who answered: its own, and each that answered
/// in its place.
fn Reviewer::answered_by(self : Reviewer) -> String {
  [self.name, ..self.others].join("; ")
}

///|
/// The reviewer in use, the one home of the choice (ADR 0102): the program
/// `TIDE_XCODE_REVIEWER` names, else the built-in one on an engine on PATH;
/// or why there is none.
async fn reviewer_in_use() -> Result[Reviewer, String] {
  if env_set(@core.reviewer_variable) is Some(program) {
    return if startable(program) {
      Ok({ name: program, program, args: [], built_in: false, others: [], })
    } else {
      Err(
        "the reviewer `\{program}` \{@core.reviewer_variable} names is no program this user can run",
      )
    }
  }
  let found = match engines_found() {
    Ok(found) => found
    Err(why) => return Err(why)
  }
  Ok(
    match picked(found) {
      Picked(engine, ..) => built_in(engine, stablehand=true)
      NonePicked(_) => built_in(found[0], stablehand=false)
    },
  )
}

///|
/// The engines the built-in reviewer may start, at least one: those on PATH,
/// of the one `TIDE_XCODE_REVIEWER_ENGINE` names or of all; or why there is
/// none.
async fn engines_found() -> Result[Array[@core.Engine], String] {
  let engines = match env_set(@core.engine_variable) {
    Some(code) =>
      match @design.by_code(@core.Engine::all(), code) {
        Some(engine) => [engine]
        None =>
          return Err(
            "no reviewer: \{@core.engine_variable} is `\{code}`, not one of \{engine_names}",
          )
      }
    None => @core.Engine::all()
  }
  let found = []
  for engine in engines {
    if startable(@help.Table::code(engine)) {
      found.push(engine)
    }
  }
  if found.is_empty() {
    return Err(
      match engines {
        [engine] =>
          "no reviewer: `\{@help.Table::code(engine)}`, which \{@core.engine_variable} names, is not on PATH"
        _ =>
          "no reviewer: none of \{engine_names} is on PATH, and \{@core.reviewer_variable} is not set"
      },
    )
  }
  Ok(found)
}

///|
/// The built-in reviewer on `engine`, service/reviewer.sh, which the binary
/// carries.
fn built_in(engine : @core.Engine, stablehand~ : Bool) -> Reviewer {
  let code = @help.Table::code(engine)
  let through = if stablehand { [engine.in_stablehand()] } else { [] }
  {
    name: "built-in: \{code}\{if stablehand { ", through stablehand" } else { "" }}",
    program: "sh",
    args: ["-c", reviewer_script, "tide-xcode-reviewer", code, ..through],
    built_in: true,
    others: [],
  }
}

///|
/// What stablehand picks: an engine and the account it would start on, or
/// none, with when the first account passed over lifts, where it says.
priv enum Pick {
  Picked(@core.Engine, account~ : String?)
  NonePicked(String?)
}

///|
/// The engine of `found` stablehand picks, by its order and what is left of
/// its accounts. None where it is not installed or picks none, as when it
/// keeps no account of theirs.
async fn picked(found : Array[@core.Engine]) -> Pick {
  let args = ["pick"]
  for engine in found {
    args.push("--engine")
    args.push(engine.in_stablehand())
  }
  guard stablehand(args) is Some(Object(answer)) else {
    return NonePicked(None)
  }
  let text = key => {
    match answer.get(key) {
      Some(String(value)) => Some(value)
      _ => None
    }
  }
  let engine = text("engine").bind(name => {
    found.iter().find_first(engine => engine.in_stablehand() == name)
  })
  match engine {
    Some(engine) => Picked(engine, account=text("account"))
    None => NonePicked(text("until"))
  }
}

///|
/// What `stablehand` answers `args`, a refusal too; none where it is not
/// installed or answers no JSON.
async fn stablehand(args : Array[String]) -> Json? {
  guard startable("stablehand") else { return None }
  let ran = @process.run("stablehand", args, stdout=Collect, stderr=Discard, accepted_exit_code=_ => {
    true
  }) catch {
    _ => return None
  }
  Some(@json.parse(ran.stdout_text())) catch {
    _ => None
  }
}

///|
/// A usage limit the built-in reviewer met: the account stablehand started
/// it on, where it did, and the words that tell of it, all that was printed.
priv struct Limit {
  account : String?
  words : String
}

///|
/// The usage limit that kept `reviewer` from answering, read off what it
/// printed: its engine's own words in place of an object, or `stablehand
/// run`'s refusal when no account has room. None when it printed an object,
/// or is a program of the user's.
fn Reviewer::limit_met(self : Reviewer, out : String, err : String) -> Limit? {
  guard self.built_in else { return None }
  if whole_objects(out) is Some(found) {
    guard found is [(_, Object(refusal)), ..] &&
      refusal.get("code") is Some(String("none_picked")) &&
      refusal.get("why") is Some(Array(passed)) &&
      passed
      .iter()
      .any(p => {
        p is Object(p) &&
        p.get("reason") is Some(String("limit" | "stopped" | "runs_out"))
      }) else {
      return None
    }
    return Some({ account: None, words: "stablehand has no account with room", })
  }
  let lines = (text : String) => {
    text
    .split("\n")
    .map(line => line.trim().to_owned())
    .filter(line => line != "")
    .to_array()
  }
  let told = lines(err)
  // An engine at its limit prints that line alone; a reviewer's prose that
  // quotes one is no limit.
  let printed = match lines(out) {
    [line] => [line]
    _ => []
  }
  guard [..printed, ..told].iter().any(says_limit) else { return None }
  Some({
    account: told.iter().find_first(_ => true).bind(started_on),
    words: said(out, err),
  })
}

///|
/// Whether `line` is an engine's word that its account met a usage limit:
/// claude's and codex's "You've hit your … limit", agy's "… quota reached".
fn says_limit(line : String) -> Bool {
  let line = line.to_lower()
  (line.contains("ve hit your ") && line.contains("limit")) ||
  line.contains("quota reached")
}

///|
/// The account the line `stablehand run` says its choice in names:
/// `stablehand: claude-code on <account> (opus)`.
fn started_on(line : String) -> String? {
  guard line.has_prefix("stablehand: ") else { return None }
  match line.split(" ").map(word => word.to_owned()).to_array() {
    [_, _, "on", account, ..] => Some(account)
    _ => None
  }
}

///|
/// Tells stablehand of `limit`, so that neither this tool nor another
/// session is started on that account, unless its books hold one already,
/// which may say when it lifts. `stablehand run` tells it nothing.
async fn report(limit : Limit) -> Unit {
  guard limit.account is Some(account) else { return }
  if stablehand(["status", account])
    is Some({ "accounts": [{ "limit": Object(_), .. }, ..], .. }) {
    return
  }
  stablehand(["limit", account]) |> ignore
}

///|
/// What the reviewer printed on stdout and on stderr, asked `text`: when its
/// account met its usage limit and stablehand picks another, that one's,
/// asked once, which stderr says. Err when no account is left, or the second
/// met its limit too: that it is a usage limit, and when it lifts as far as
/// the engine or stablehand says.
async fn ask(
  reviewer : Reviewer,
  text : String,
  input~ : String,
) -> Result[(String, String), String] {
  let printed = ask_once(reviewer, text, input~)
  guard reviewer.limit_met(printed.0, printed.1) is Some(limit) else {
    return Ok(printed)
  }
  report(limit)
  let found = engines_found().unwrap_or([])
  let next = match picked(found) {
    Picked(engine, account~) if account is None || account != limit.account =>
      built_in(engine, stablehand=true)
    Picked(_) => return Err(at_limit(reviewer, limit, None))
    NonePicked(until) => return Err(at_limit(reviewer, limit, until))
  }
  say(
    "the reviewer `\{reviewer.name}` is at its usage limit: \{limit.words}; asking once more on another account, `\{next.name}`",
  )
  let printed = ask_once(next, text, input~)
  if next.limit_met(printed.0, printed.1) is Some(limit) {
    report(limit)
    let until = match picked(found) {
      NonePicked(until) => until
      Picked(_) => None
    }
    return Err(at_limit(next, limit, until))
  }
  if next.name != reviewer.name && !reviewer.others.contains(next.name) {
    reviewer.others.push(next.name)
  }
  Ok(printed)
}

///|
/// Why `reviewer`, at `limit`, did not answer, `until` when stablehand says
/// the first account lifts.
fn at_limit(reviewer : Reviewer, limit : Limit, until : String?) -> String {
  let lifts = match until {
    Some(at) => "; stablehand has an account with room again at \{at}"
    None => ""
  }
  "the reviewer `\{reviewer.name}` is at its usage limit: \{limit.words}\{lifts}"
}

///|
/// What to do about a usage limit: a reviewer is there, so no
/// `reviewer_fix`.
let limit_fix : String = "wait until the limit lifts and run the command again, or give the reviewer an account with room: another one stablehand keeps (`stablehand account scan --add`), or `\{@core.engine_variable}` set to another of \{engine_names}"

///|
/// The engines' codes, as a message lists them.
let engine_names : String = @core.Engine::all()
  .map(engine => "`\{@help.Table::code(engine)}`")
  .join(", ")

///|
/// What gives a host a reviewer.
let reviewer_fix : String = "put one of \{engine_names} on PATH, logged in, or set \{@core.reviewer_variable} to a program that reads a review request on stdin and answers its verdict on stdout, an agent started fresh for each request (`\{@core.binary} help design`); until one answers, every UI change stays blocked"

///|
/// The reviewer in use, refused as unavailable when there is none.
async fn reviewer_or_stop() -> Reviewer {
  match reviewer_in_use() {
    Ok(reviewer) => reviewer
    Err(why) => raise unavailable(why)
  }
}

///|
/// `reviewer`: what the reviewer in use answers the question on stdin, a
/// JSON object holding its `instructions`.
async fn put_question() -> Json {
  let question = text("-")
  let _ = @input.parse(question, "the question") catch {
    e => raise Stop(@core.Answer::input(e))
  }
  answer_to(reviewer_or_stop(), question)
}

///|
/// The JSON object `reviewer`, started fresh, answers `question`; refused as
/// unavailable when it gives none.
async fn answer_to(reviewer : Reviewer, question : String) -> Json {
  let asked = @scratch.with_dir("reviewer", async fn(dir) {
    ask(reviewer, question, input="\{dir}/question.json")
  })
  let (out, err) = match asked {
    Ok(printed) => printed
    Err(why) => raise unavailable(why, fix=limit_fix)
  }
  reviewer_json(out, "the answer") catch {
    e =>
      raise unavailable(
        "the reviewer `\{reviewer.name}` answered no JSON: \{e.message()}; \{said(out, err)}",
        fix=answer_fix,
      )
  }
}

///|
/// The environment variable `name`, none when it is empty.
fn env_set(name : String) -> String? {
  match @env.get_env_var(name) {
    Some("") | None => None
    set => set
  }
}

///|
/// Whether `program` is one `@process.run` starts: a path to an executable,
/// or a name an executable on `PATH` has.
async fn startable(program : String) -> Bool {
  if program.contains("/") {
    return @fs.can_execute(program)
  }
  let path = @env.get_env_var("PATH").unwrap_or("")
  for dir in path.split(":") {
    if dir != "" && @fs.can_execute("\{dir}/\{program}") {
      return true
    }
  }
  false
}
