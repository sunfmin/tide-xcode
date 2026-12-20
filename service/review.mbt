///|
/// The design system at `path`.
async fn design_system(path : String) -> @tokens.DesignSystem {
  read(
    path,
    "the design system",
    @tokens.read,
    example=@project.design_system_path,
  )
}

///|
/// The evidence file at `path`, its images read against its directory:
/// a copy of the evidence names the images copied with it. The directory is
/// the file's resolved one, so the same file read by another path (relative,
/// absolute, through a link) names the same images, and a review request
/// made of it has the same digest. What the rules read off a picture is
/// read (`read_off`).
async fn read_evidence(path : String, what : String) -> @review.Evidence {
  let file = @fs.realpath(path) catch { _ => path }
  read_off(
    read(path, what, json => @review.Evidence::read(json, what, at=parent(file))),
  )
}

///|
/// The text of the design plan of the design system at `system`: the
/// `plan.md` beside it, where `new` writes both; none when there is none.
async fn design_plan(system : String) -> String? {
  let path = "\{parent(system)}/plan.md"
  if @fs.exists(path) {
    Some(text(path))
  } else {
    None
  }
}

///|
/// The evidence file `--base last` names beside the evidence at `evidence`:
/// the last whole evidence a `review check` passed on. That is the whole
/// evidence's own directory, marked so, when `evidence` is in another, as
/// partial evidence is; else the one the next `evidence` run kept,
/// `reviewed_evidence_dir`. None when there is neither: every capture is in
/// scope, as on a project's first review.
async fn last_reviewed(evidence : String) -> String? {
  let dir = parent(@fs.realpath(evidence) catch { _ => evidence })
  let beside = (path : String) => {
    "\{parent(dir)}/\{path[parent(path).length() + 1:]}"
  }
  let whole = beside(@project.evidence_dir)
  let marked = @fs.exists("\{whole}/\{@project.reviewed_mark}") &&
    (@fs.realpath(whole) catch { _ => whole }) != dir
  let kept = beside(@project.reviewed_evidence_dir)
  if marked {
    Some("\{whole}/evidence.json")
  } else if @fs.exists("\{kept}/evidence.json") {
    Some("\{kept}/evidence.json")
  } else {
    None
  }
}

///|
/// The review request of `change`. Refused when the design system has
/// errors or the evidence is of another revision.
async fn review_request(change : @core.Change) -> @review.Request {
  let system = design_system(change.system)
  let errors = system.check().filter(f => f.severity() == Error)
  if !errors.is_empty() {
    raise Stop(@core.Answer::design_system(errors))
  }
  let evidence = read_evidence(change.evidence, "the evidence")
  if evidence.revision() != change.revision {
    raise Stop(
      @core.Answer::refuse(
        StaleEvidence,
        "the evidence was captured at revision `\{evidence.revision()}`, not `\{change.revision}`",
        "capture the screens again at `\{change.revision}`, then run the command again",
      ),
    )
  }
  let base = match change.base {
    Some("last") => last_reviewed(change.evidence)
    other => other
  }
  let base = match base {
    Some(path) =>
      Some(read_evidence(path, "the base evidence").without(evidence.left_out))
    None => None
  }
  let evidence = match base {
    Some(base) => unchanged(evidence, base)
    None => evidence
  }
  let critiques = match change.critiques {
    Some(path) => read(path, "the critiques", @review.critiques)
    None => []
  }
  @review.request(
    evidence,
    base,
    system,
    @design.catalog(),
    critiques~,
    plan?=design_plan(change.system),
    starter=@project.starter_sentences(),
  )
}

///|
/// Marks the evidence at `evidence` as the last reviewed, a check passed on
/// it: the next `evidence` run keeps it, as `--base last`. Only a project's
/// whole evidence, the one `evidence` keeps; any other is left as it is. The
/// mark is the file alone.
async fn mark_reviewed(evidence : String) -> Unit {
  let file = @fs.realpath(evidence) catch { _ => evidence }
  guard file.has_suffix("/\{@project.evidence_dir}/evidence.json") else {
    return
  }
  @fs.write_text(
    "\{parent(file)}/\{@project.reviewed_mark}",
    "{}",
    create_mode=CreateOrTruncate,
  )
}

///|
/// The refusal of a review no reviewer gave.
fn unavailable(why : String) -> Stop {
  Stop(
    @core.Answer::refuse(
      ReviewerUnavailable,
      why,
      "set \{@core.reviewer_variable} to a program that reads a review request on stdin and answers its verdict on stdout, started fresh for each request; until one answers, the change stays blocked",
    ),
  )
}

///|
/// `line` on stderr, a progress line: one that cannot be written is lost.
async fn say(line : String) -> Unit {
  @stdio.stderr.text.write(line + "\n") catch {
    _ => ()
  }
}

///|
/// Starts `reviewer`, fresh, with `text` alone on stdin, written first to
/// `input`, and answers what it printed on stdout and on stderr: refused as
/// unavailable when it fails, overruns or prints no UTF-8.
async fn ask(
  reviewer : String,
  text : String,
  input~ : String,
) -> (String, String) {
  @fs.write_text(input, text)
  let ran = @async.with_timeout_opt(@core.reviewer_limit * 1000, () => {
    @process.run(
      reviewer,
      [],
      stdin=FromFile(input),
      stdout=Collect,
      stderr=Collect,
      accepted_exit_code=_ => true,
    )
  }) catch {
    e => raise unavailable("the reviewer `\{reviewer}` did not start: \{e}")
  }
  guard ran is Some(ran) else {
    raise unavailable(
      "the reviewer `\{reviewer}` answered nothing within \{@core.reviewer_limit} s",
    )
  }
  let err = ran.stderr_text() catch { _ => "" }
  if ran.exit_code != 0 {
    raise unavailable(
      "the reviewer `\{reviewer}` exited \{ran.exit_code}: \{err.trim()}",
    )
  }
  let out = ran.stdout_text() catch {
    _ => raise unavailable("the reviewer `\{reviewer}` answered no UTF-8")
  }
  (out, err)
}

///|
/// What a reviewer printed, as an error that its answer does not read
/// quotes it: the head of its stdout and of its stderr.
fn said(out : String, err : String) -> String {
  let head = (text : String) => {
    let text = text.trim().to_owned()
    if text == "" {
      "nothing"
    } else if text.length() <= said_limit {
      "«\{text}»"
    } else {
      "«\{text.clamped_view(start=0, end=said_limit)}…» (\{text.length()} characters)"
    }
  }
  "it printed \{head(out)} on stdout and \{head(err)} on stderr"
}

///|
/// The characters of a reviewer's stdout, and of its stderr, `said` quotes.
let said_limit : Int32 = 400

///|
/// What `read` makes of the reviewer's answer to `text`, the `question`. An
/// `answer` that does not read is asked for once more, fresh; a second one
/// leaves the question unanswered, said on stderr, and what else the
/// reviewer answered stands.
async fn[T] ask_twice(
  reviewer : String,
  text : String,
  input~ : String,
  question~ : String,
  answer~ : String,
  read : (Json) -> T raise @input.InputError,
) -> T? {
  for again in [true, false] {
    let (out, err) = ask(reviewer, text, input~)
    return Some(read(@input.parse(out, "the \{answer}"))) catch {
      e => {
        let why = "\{e.message()}; \{said(out, err)}"
        say(
          if again {
            "review run: the reviewer answered no \{answer} on \{question}, asking once more: \{why}"
          } else {
            "review run: left \{question} unanswered, after a second answer that is no \{answer}: \{why}"
          },
        )
        continue
      }
    }
  }
  None
}

///|
/// Each of `asked` put to `reviewer`, fresh, its input in `dir`, at most
/// `at_once` running, each answered said on stderr with how many are left
/// and about how long they take: one answered no preference twice is none.
async fn compare_each(
  reviewer : String,
  asked : Array[@review.Comparison],
  dir~ : String,
  at_once~ : Int32,
) -> Array[@review.Preference?] {
  let start = @async.now()
  let mut compared = 0
  @async.all(
    asked.map(c => {
      () => {
        let answer = ask_twice(
          reviewer,
          c.text(),
          input="\{dir}/\{c.digest().replace_all(old=":", new="-")}.json",
          question="comparison \{c.digest()}",
          answer="preference",
          json => @review.Preference::read(json, c),
        )
        compared += 1
        say(@review.progress(compared, asked.length(), @async.now() - start))
        answer
      }
    }),
    max_concurrency=at_once,
  )
}

///|
/// `compare_each` on `asked`, and once more on each it left unanswered,
/// after the rest: a reviewer that answers nothing for a while (a model's
/// account at its limit) is asked again later than `ask_twice` does. Answers
/// each comparison's answer, in `asked`'s order, and those still
/// unanswered, named on stderr.
async fn compare_all(
  reviewer : String,
  asked : Array[@review.Comparison],
  dir~ : String,
  at_once~ : Int32,
) -> (Array[@review.Preference?], Array[@review.Uncompared]) {
  let answers = compare_each(reviewer, asked, dir~, at_once~)
  let left = []
  for i, a in answers {
    if a is None {
      left.push(i)
    }
  }
  if !left.is_empty() {
    say(
      "review run: \{left.length()} comparison\{if left.length() == 1 { "" } else { "s" }} unanswered, asking each once more",
    )
    let again = compare_each(reviewer, left.map(i => asked[i]), dir~, at_once~)
    for k, i in left {
      answers[i] = again[k]
    }
  }
  let uncompared = left
    .filter(i => answers[i] is None)
    .map(i => asked[i].uncompared())
  if !uncompared.is_empty() {
    say(
      "review run: left \{uncompared.map(u => u.name()).join(", ")} uncompared; the record keeps every other answer and names them in `uncompared`: run `review run` on the same request with `--last` this record, which asks only them",
    )
  }
  (answers, uncompared)
}

///|
/// Starts the reviewer on the request at `path`, unless its rules found an
/// error, which no verdict passes: refused then, naming each. It is given
/// nothing but its
/// verdict request on stdin, once a part, the detail files in a directory
/// of their own, and once more, fresh, on each comparison the request asks
/// (`@review.comparisons`), in each order: all of them at once, at
/// most `@core.reviewer_pool` running, each comparison answered said on
/// stderr with how many are left. Answers the record of its verdict and
/// preferences: a comparison answered no preference twice, and twice again
/// after the rest, is left out of it and named in its `uncompared`, any
/// other refusal stops the rest. A record at `last` that answers this
/// request, its verdict whole, and lacks comparisons is completed instead:
/// only those are asked (`Record::lacks`). Of the record at `last`, the findings
/// on captures unchanged since stand. The verdict's reviewer is told nothing
/// of them; once it has answered, one more is asked which of its findings
/// restate them.
async fn run_reviewer(path : String, last~ : String?) -> @review.Record {
  let last = match last {
    Some(path) =>
      Some(
        read(path, "the last review record", json => {
          let last = @review.Record::read(json)
          guard last.intact() else {
            raise @input.BadInput(
              "the last review record is not as `review run` wrote it: pass the record `review run` answered, unedited",
            )
          }
          last
        }),
      )
    None => None
  }
  let request_text = text(path)
  let (request, digest, revision, captures) = try {
    let json = @input.parse(request_text, "the review request")
    let (digest, revision, captures) = @review.Request::read(json)
    (json, digest, revision, captures)
  } catch {
    e => raise Stop(@core.Answer::input(e))
  }
  let errors = @review.rule_errors(request) catch {
    e => raise Stop(@core.Answer::input(e))
  }
  if !errors.is_empty() {
    raise Stop(@core.Answer::rule_errors(errors))
  }
  guard @env.get_env_var(@core.reviewer_variable) is Some(reviewer) &&
    reviewer != "" else {
    raise unavailable("no reviewer: \{@core.reviewer_variable} is not set")
  }
  if last is Some(last) && last.lacks(request, digest) is Some(lacked) {
    say(
      "review run: the last record answers this request, its verdict whole: asking only the \{lacked.length()} comparisons it lacks, at most \{@core.reviewer_pool} at once",
    )
    return @scratch.with_dir("review", async fn(dir) {
      let (answers, uncompared) = compare_all(
        reviewer,
        lacked,
        dir~,
        at_once=@core.reviewer_pool,
      )
      last.completed(answers.filter_map(p => p), uncompared)
    })
  }
  let asked = @review.comparisons(request, notes=@review.notes(last, captures))
  // What each reviewer reads, its stdin and the verdict's detail files, for
  // as long as the run lasts.
  @scratch.with_dir("review", async fn(dir) {
    let verdict_request = @review.VerdictRequest::new(request, dir)
    for detail in verdict_request.details {
      @fs.write_text(detail.0, detail.1)
    }
    let parts = verdict_request.parts
    say(
      "review run: asking \{parts.length()} verdict\{if parts.length() == 1 { "" } else { "s (one a part)" }} and \{asked.length()} comparisons, at most \{@core.reviewer_pool} at once",
    )
    say("review run: \{verdict_request.size()}")
    // One part's verdict, refused unless it answers this request.
    let judge = async fn(k : Int32, part : String) -> @review.Verdict {
      let (out, err) = ask(
        reviewer,
        part,
        input=if parts.length() == 1 {
          "\{dir}/verdict.json"
        } else {
          "\{dir}/verdict-\{k + 1}.json"
        },
      )
      let answer = @review.Verdict::read(@input.parse(out, "the verdict")) catch {
        e =>
          raise unavailable(
            "the reviewer `\{reviewer}` answered no verdict: \{e.message()}; \{said(out, err)}",
          )
      }
      if answer.request() != digest {
        raise unavailable(
          "the reviewer `\{reviewer}` answered request \{answer.request()}, not \{digest}",
        )
      }
      answer
    }
    let verdict : Ref[@review.Verdict?] = { val: None, }
    let mut preferences = []
    let mut restated = []
    let mut uncompared = []
    @async.with_task_group(group => {
      group.spawn_bg(() => {
        let answer = @review.Verdict::joined(
          @async.all(
            parts.mapi((k, part) => () => judge(k, part)),
            max_concurrency=parts.length(),
          ),
        )
        verdict.val = Some(answer)
        if last is Some(last) &&
          @review.Restatement::new(answer, captures~, last~) is Some(question) {
          say("review run: asking which findings restate standing ones")
          restated = ask_twice(
            reviewer,
            question.text,
            input="\{dir}/restatement.json",
            question="the restatement question",
            answer="restated list",
            json => question.read(json),
          ).unwrap_or([])
        }
      })
      let (answers, left) = compare_all(
        reviewer,
        asked,
        dir~,
        at_once=@cmp.maximum(1, @core.reviewer_pool - parts.length()),
      )
      uncompared = left
      let orders = @review.agreement(answers)
      say(
        "review run: the two orders preferred the same capture in \{orders.agreed} of \{orders.pairs} pairs",
      )
      preferences = answers.filter_map(p => p)
    })
    @review.Record::new(
      digest,
      revision,
      reviewer,
      verdict.val.unwrap(),
      preferences~,
      captures~,
      last?,
      restated~,
      uncompared~,
      inputs=@review.inputs(request),
    )
  })
}
