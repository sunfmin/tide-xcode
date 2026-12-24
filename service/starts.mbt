///|
/// The design plan's core tasks, starting points and assumptions in a
/// directory `new` did not write, which has no manifest: what `check` answers
/// there, its plan at `plan`.
/// Nothing else of it is checked, as its answer says.
async fn check_outside(dir : String, plan : String) -> @core.Answer {
  let pictures = []
  for path in @project.named_pictures(plan) {
    if @fs.exists(at(dir, path)) {
      pictures.push(path)
    }
  }
  let sources = swift_in(dir)
  let found = @project.outside_problems(plan, sources, pictures)
  if !found.is_empty() {
    return @core.Answer::bad_project(
      found,
      fix="correct `\{@project.plan_path}` as the message says, then run `check` again",
    )
  }
  let warnings = [
    "`\{dir}` holds no `\{@project.manifest_path}`, so only the core tasks, starting points and assumptions of its `\{@project.plan_path}` were checked: nothing was built or tested",
  ]
  if @project.built_too_soon(plan, Outside(sources~, pictures~))
    is Some(warning) {
    warnings.push(warning)
  }
  Built(
    steps=[],
    strings=[],
    samples=[],
    warnings=FixedArray::from_array(warnings),
  )
}

///|
/// Every Swift file of the directory `dir`, whoever laid it out: links, and
/// directories of hidden, built or fetched files, are not entered.
async fn swift_in(dir : String) -> Array[(String, String)] {
  let sources = []
  async fn walk(under : String) -> Unit {
    let names = @fs.readdir(at(dir, under))
    names.sort()
    for name in names {
      if name.has_prefix(".") ||
        ["build", "DerivedData", "Pods", "Carthage", "node_modules"].contains(
          name,
        ) {
        continue
      }
      let path = "\{under}\{name}"
      match @fs.kind(at(dir, path), follow_symlink=false) {
        Directory => walk("\{path}/")
        Regular =>
          if name.has_suffix(".swift") && existing(at(dir, path)) is Some(text) {
            sources.push((path, text))
          }
        _ => ()
      }
    }
  }
  walk("")
  sources
}

///|
/// `starts`: the starting points a fresh reviewer call names, told only the
/// Brief and core tasks of the design plan in `dir`, and those of them a
/// second finds the plan does not answer. Refused until the plan's own are
/// written whole, so that their author has not seen the call's; what they
/// name need not be built yet.
async fn starts(dir : String) -> Json {
  let path = at(dir, @project.plan_path)
  let plan = text(path, what="the design plan")
  let fix = "write it in `\{path}`, then run `starts` again"
  guard @project.starts_question(plan) is Some(question) else {
    raise Stop(
      @core.Answer::refuse(
        BadProject,
        "the design plan lacks a `## Brief` or a task under `## Core tasks`, all a fresh call is told",
        fix,
      ),
    )
  }
  let problems = @project.start_problems(plan, Planned)
  if !problems.is_empty() {
    raise Stop(@core.Answer::bad_project(problems, fix~))
  }
  let reviewer = reviewer_or_stop()
  let seconds = []
  let put = async fn(question : Json) {
    let start = @async.now()
    let answer = answer_to(reviewer, question.stringify())
    seconds.push(((@async.now() - start) / 100L).to_double() / 10.0)
    answer
  }
  let unread = (what : String, answer : Json) => {
    unavailable(
      "the reviewer `\{reviewer.name}` did not answer \{what}: \{quoted(answer.stringify())}",
      fix=answer_fix,
    )
  }
  let answer = put(question)
  guard @project.named_starts(answer) is Some(named) else {
    raise unread("the starting points as asked", answer)
  }
  let findings = if named.is_empty() {
    []
  } else {
    let answer = put(@project.unanswered_question(plan, named))
    guard @project.unanswered(answer, named) is Some(found) else {
      raise unread("which starting points the plan leaves unanswered", answer)
    }
    found
  }
  {
    "reviewer": Json::string(reviewer.answered_by()),
    "named": ToJson::to_json(named),
    "findings": ToJson::to_json(findings),
    "seconds": ToJson::to_json(seconds),
  }
}
