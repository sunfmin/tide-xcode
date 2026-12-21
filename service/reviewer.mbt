///|
/// The program asked for a review, as `ask` starts it, and the name its
/// record and `doctor` give it.
priv struct Reviewer {
  name : String
  program : String
  args : Array[String]
}

///|
/// The reviewer in use, the one home of the choice (ADR 0102): the program
/// `TIDE_XCODE_REVIEWER` names, else the built-in one on an engine on PATH;
/// or why there is none.
async fn reviewer_in_use() -> Result[Reviewer, String] {
  if env_set(@core.reviewer_variable) is Some(program) {
    return if startable(program) {
      Ok({ name: program, program, args: [], })
    } else {
      Err(
        "the reviewer `\{program}` \{@core.reviewer_variable} names is no program this user can run",
      )
    }
  }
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
  guard found is [first, ..] else {
    return Err(
      match engines {
        [engine] =>
          "no reviewer: `\{@help.Table::code(engine)}`, which \{@core.engine_variable} names, is not on PATH"
        _ =>
          "no reviewer: none of \{engine_names} is on PATH, and \{@core.reviewer_variable} is not set"
      },
    )
  }
  Ok(
    match picked(found) {
      Some(engine) => built_in(engine, stablehand=true)
      None => built_in(first, stablehand=false)
    },
  )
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
  }
}

///|
/// The engine of `found` stablehand picks, by its order and what is left of
/// its accounts. None where it is not installed or picks none, as when it
/// keeps no account of theirs: the engine's own login is tried then.
async fn picked(found : Array[@core.Engine]) -> @core.Engine? {
  guard startable("stablehand") else { return None }
  let args = ["pick"]
  for engine in found {
    args.push("--engine")
    args.push(engine.in_stablehand())
  }
  let ran = @process.run("stablehand", args, stdout=Collect, stderr=Discard, accepted_exit_code=_ => {
    true
  }) catch {
    _ => return None
  }
  let answer = @json.parse(ran.stdout_text()) catch { _ => return None }
  guard answer is Object(o) && o.get("engine") is Some(String(name)) else {
    return None
  }
  found.iter().find_first(engine => engine.in_stablehand() == name)
}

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
  let reviewer = reviewer_or_stop()
  let (out, err) = @scratch.with_dir("reviewer", async fn(dir) {
    ask(reviewer, question, input="\{dir}/question.json")
  })
  reviewer_json(out, "the answer") catch {
    e =>
      raise unavailable(
        "the reviewer `\{reviewer.name}` answered no JSON: \{e.message()}; \{said(out, err)}",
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
