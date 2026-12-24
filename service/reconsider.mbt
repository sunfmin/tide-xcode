///|
/// `reconsider`: puts each approach of the design plan in `dir` that failed
/// its trial or met a second fault to a fresh reviewer call, and keeps its
/// answer in the plan. Refused while the assumptions are not whole; it calls
/// nobody where no approach is due.
async fn reconsider(dir : String) -> Json {
  let path = at(dir, @project.plan_path)
  let plan = text(path, what="the design plan")
  let problems = @project.assumption_form_problems(plan)
  if !problems.is_empty() {
    raise Stop(
      @core.Answer::bad_project(
        problems,
        fix="write it in `\{path}`, then run `reconsider` again",
      ),
    )
  }
  let asked = []
  let questions = @project.reconsider_questions(plan)
  if questions.is_empty() {
    return { "reviewer": Json::null(), "approaches": [] }
  }
  let reviewer = reviewer_or_stop()
  for question in questions {
    let (approach, question) = question
    let answer = answer_to(reviewer, question.stringify())
    // Read again: the plan may have been edited while the call ran.
    let now = text(path, what="the design plan")
    guard @project.reconsidered(now, approach, answer, on=today()) is Some(kept) &&
      answer is Object(fields) else {
      raise unavailable(
        "the reviewer `\{reviewer.name}` did not answer whether to keep, change or drop \"\{approach}\": \{quoted(answer.stringify())}",
        fix=answer_fix,
      )
    }
    put(path, kept)
    fields["approach"] = Json::string(approach)
    asked.push(Json::object(fields))
  }
  {
    "reviewer": Json::string(reviewer.answered_by()),
    "approaches": Json::array(asked),
  }
}
