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
/// errors or the evidence is of another revision. `tool` is this
/// tide-xcode, `tide-xcode/0.1.192`.
async fn review_request(
  change : @core.Change,
  tool~ : String,
) -> @review.Request {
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
    made_by="\{@core.binary} \{version_of(tool)}",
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
fn unavailable(why : String, fix~ : String = reviewer_fix) -> Stop {
  Stop(@core.Answer::refuse(ReviewerUnavailable, why, fix))
}

///|
/// What to do about a reviewer that ran and answered what is no answer: it
/// is installed and starts, so no `reviewer_fix`.
let answer_fix : String = "read what it printed: where it names a login or a limit, log in or wait for it; else run the command again, which asks afresh. `\{@core.reviewer_log_variable}` set to a directory keeps what the built-in reviewer was asked and answered"

///|
/// `line` on stderr, a progress line: one that cannot be written is lost.
async fn say(line : String) -> Unit {
  @stdio.stderr.text.write(line + "\n") catch {
    _ => ()
  }
}

///|
/// Starts `reviewer`, fresh, with `text` alone on stdin, written first to
/// `input`, and answers what it printed on stdout and on stderr: once it
/// ends, or once it has printed a whole JSON object and nothing for
/// `reviewer_quiet` s, as an engine may answer and never exit, or at `limit`
/// ms when it holds one. Refused as unavailable when it fails, overruns or
/// prints no UTF-8. However this ends, nothing the reviewer started is left
/// running.
async fn ask_once(
  reviewer : Reviewer,
  text : String,
  input~ : String,
  limit~ : Int32 = @core.reviewer_limit * 1000,
) -> (String, String) {
  @fs.write_text(input, text)
  // No task's, which would signal the reviewer alone as it is cancelled and
  // hide what it started: `end_tree` ends it.
  let child = @process.spawn_orphan(
    reviewer.program,
    reviewer.args,
    stdin=FromFile(input),
    stdout=Collect,
    stderr=Collect,
  ) catch {
    e =>
      raise unavailable("the reviewer `\{reviewer.name}` did not start: \{e}")
  }
  let out = Buffer()
  let err = Buffer()
  let mut exited : Int32? = None
  defer {
    child.stdout.close()
    child.stderr.close()
    child.close()
  }
  defer @async.protect_from_cancel(() => {
    if exited is None {
      end_tree(child.pid)
    }
  })
  @async.with_timeout_opt(limit, () => {
    @async.any([
      () => {
        @async.all([
          () => collect(child.stdout, out),
          () => collect(child.stderr, err),
          () => exited = Some(child.wait()),
        ])
        |> ignore
      },
      () => {
        for seen = -1 {
          let length = out.length()
          if length == seen && holds_answer(out) {
            break
          }
          @async.sleep(@core.reviewer_quiet * 1000)
          continue length
        }
      },
    ])
  })
  |> ignore
  let said = @utf8.decode_lossy(err.contents())
  if exited is Some(code) && code != 0 {
    raise unavailable(
      "the reviewer `\{reviewer.name}` exited \{code}: \{said.trim()}",
    )
  }
  // One ended at the limit may have been cut inside a character.
  let text = if exited is None {
    @utf8.decode_lossy(out.contents())
  } else {
    @utf8.decode(out.contents()) catch {
      _ =>
        raise unavailable("the reviewer `\{reviewer.name}` answered no UTF-8")
    }
  }
  if exited is None && whole_objects(text) is None {
    let printed = if out.length() == 0 {
      "nothing"
    } else {
      "\{out.length()} bytes, no whole JSON object,"
    }
    raise unavailable(
      "the reviewer `\{reviewer.name}` answered \{printed} within \{limit / 1000} s",
      fix=answer_fix,
    )
  }
  (text, said)
}

///|
/// Adds to `into` what `from` gives, as it comes, until it ends.
async fn collect(from : @process.ReadFromProcess, into : Buffer) -> Unit {
  while from.read() is Some(bytes) {
    into.write_bytesview(bytes)
  }
}

///|
/// Whether what a reviewer printed so far reads as the JSON object it was
/// asked for.
fn holds_answer(out : Buffer) -> Bool {
  let text = @utf8.decode(out.contents()) catch { _ => return false }
  (reviewer_json(text, "the answer") catch { _ => return false }) is Object(_)
}

///|
/// What a reviewer printed, as an error that its answer does not read
/// quotes it: the head of its stdout and of its stderr.
fn said(out : String, err : String) -> String {
  "it printed \{quoted(out)} on stdout and \{quoted(err)} on stderr"
}

///|
/// The head of `text`, trimmed, quoted as `said` quotes what a reviewer
/// printed.
fn quoted(text : String) -> String {
  let text = text.trim().to_owned()
  if text == "" {
    "nothing"
  } else if text.length() <= said_limit {
    "«\{text}»"
  } else {
    "«\{text.clamped_view(start=0, end=said_limit)}…» (\{text.length()} characters)"
  }
}

///|
/// A reviewer's stdout `out` read as the one JSON value it answers, `what`
/// naming it in a refusal: also when it printed one JSON object with words
/// before or after it, or more than once, or with a raw line break in a
/// string, as reviewers have: the object is whole, and its reader checks it
/// as any other. Refused when it holds no whole object, and when it holds
/// objects that differ, naming the first two.
fn reviewer_json(out : String, what : String) -> Json raise @input.InputError {
  @input.parse(out, what) catch {
    e => {
      guard whole_objects(out) is Some(found) else { raise e }
      for i, object in found {
        if object.1 != found[0].1 {
          raise @input.BadInput(
            "\{what} holds \{found.length()} JSON objects, and they differ: object 1 is \{quoted(found[0].0)}, object \{i + 1} \{quoted(object.0)}",
          )
        }
      }
      found[0].1
    }
  }
}

///|
/// The JSON objects `out` holds, each as its text and its value: of all of
/// it, or, where words before them hold braces of their own, from the first
/// line that starts with one. None when neither holds only whole ones.
fn whole_objects(out : String) -> Array[(String, Json)]? {
  let lines = out.split("\n").to_array()
  let mut first = 0
  while first < lines.length() && !lines[first].trim().has_prefix("{") {
    first += 1
  }
  for text in [out, lines[first:].join("\n")] {
    if objects(text) is Some([_, ..] as texts) {
      return Some(texts.map(t => (t, @json.parse(t)))) catch { _ => continue }
    }
  }
  None
}

///|
/// The JSON objects `text` holds one after another, whatever words between
/// and around, each its own text; none when a brace is left unpaired, as by
/// an object cut short at either end. Only the braces outside an object's
/// strings are counted: each object is parsed after. A line break, carriage
/// return or tab raw in a string, which can mean nothing but itself there,
/// is written as JSON escapes it.
fn objects(text : String) -> Array[String]? {
  let found = []
  let current = StringBuilder()
  let mut depth = 0
  let mut in_string = false
  let mut escaped = false
  for c in text {
    if depth == 0 && c != '{' {
      guard c != '}' else { return None }
      continue
    }
    match (in_string && !escaped, c) {
      (true, '\n') => current.write_string("\\n")
      (true, '\r') => current.write_string("\\r")
      (true, '\t') => current.write_string("\\t")
      _ => current.write_char(c)
    }
    match (in_string, escaped, c) {
      (true, true, _) => escaped = false
      (true, false, '\\') => escaped = true
      (_, false, '"') => in_string = !in_string
      (false, _, '{') => depth += 1
      (false, _, '}') => {
        depth -= 1
        if depth == 0 {
          found.push(current.to_string())
          current.reset()
        }
      }
      _ => ()
    }
  }
  if depth == 0 {
    Some(found)
  } else {
    None
  }
}

///|
/// The characters of a reviewer's stdout, and of its stderr, `said` quotes.
let said_limit : Int32 = 400

///|
/// What `read` makes of the reviewer's answer to `text`, the `question`. An
/// `answer` that does not read is asked for once more, fresh; a second one
/// leaves the question unanswered, said on stderr, and what else the
/// reviewer answered stands. One at its usage limit, no account left, is not
/// asked again at once.
async fn[T] ask_twice(
  reviewer : Reviewer,
  text : String,
  input~ : String,
  question~ : String,
  answer~ : String,
  read : (Json) -> T raise @input.InputError,
) -> T? {
  for again in [true, false] {
    let (out, err) = match ask(reviewer, text, input~) {
      Ok(printed) => printed
      Err(why) => {
        say("review run: left \{question} unanswered: \{why}")
        return None
      }
    }
    return Some(read(reviewer_json(out, "the \{answer}"))) catch {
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
  reviewer : Reviewer,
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
  reviewer : Reviewer,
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
/// The verdict of one reviewer on `part`, refused unless it answers the
/// request of `digest`.
async fn judge(
  reviewer : Reviewer,
  part : String,
  digest : String,
  input~ : String,
) -> @review.Verdict {
  let (out, err) = match ask(reviewer, part, input~) {
    Ok(printed) => printed
    Err(why) => raise unavailable(why, fix=limit_fix)
  }
  let answer = @review.Verdict::read(reviewer_json(out, "the verdict")) catch {
    e =>
      raise unavailable(
        "the reviewer `\{reviewer.name}` answered no verdict: \{e.message()}; \{said(out, err)}",
        fix=answer_fix,
      )
  }
  if answer.request() != digest {
    raise unavailable(
      "the reviewer `\{reviewer.name}` answered request \{answer.request()}, not \{digest}",
      fix=answer_fix,
    )
  }
  answer
}

///|
/// The verdict of `reviewer` on the captures `asked` of `request`, whose
/// digest is `digest`: `first`, their verdict request, one reviewer a part,
/// at most `at_once` running, then once more, fresh, on those it left out,
/// the captures of a part that answered no verdict among them. What is still
/// left out is named on stderr. Refused when no part answers the first time.
/// With `entries` not empty, it is asked of those guidance entries alone, and
/// what it finds of others is dropped.
async fn examine(
  reviewer : Reviewer,
  request : Json,
  digest : String,
  asked : Array[String],
  first : @review.VerdictRequest,
  entries~ : Array[String],
  dir~ : String,
  at_once~ : Int32,
) -> @review.Verdict {
  let answered = []
  let mut verdict_request = first
  for again in [false, true] {
    for detail in verdict_request.details {
      @fs.write_text(detail.0, detail.1)
    }
    say("review run: \{verdict_request.size()}")
    let refused : Ref[Error?] = { val: None, }
    let verdicts = @async.all(
      verdict_request.parts.mapi((k, part) => {
        () => {
          let input = "\{dir}/verdict-\{if again { "again-" } else { "" }}\{k + 1}.json"
          Some(judge(reviewer, part, digest, input~)) catch {
            Stop(answer) as stop => {
              if answer is Refused(error=why, ..) {
                say("review run: no verdict on part \{k + 1}: \{why}")
              }
              refused.val = Some(stop)
              None
            }
            e => raise e
          }
        }
      }),
      max_concurrency=at_once,
    ).filter_map(v => v)
    answered.append(verdicts)
    if answered.is_empty() && refused.val is Some(stop) {
      raise stop
    }
    for note in verdicts.iter().flat_map(v => v.notes.iter()) {
      say("review run: the reviewer noted: \{note}")
    }
    let left = @review.Verdict::joined(answered).unexamined(asked)
    if left.is_empty() {
      break
    }
    if again {
      say(
        "review run: left \{left.join(", ")} unexamined; the record keeps every finding: run `review run` on the same request with `--last` this record, which asks only them",
      )
    } else {
      say(
        "review run: \{left.length()} of \{asked.length()} captures unexamined, asking once more on them",
      )
      verdict_request = @review.VerdictRequest::new(
        request,
        dir,
        left~,
        entries~,
      )
    }
  }
  let verdict = @review.Verdict::joined(answered)
  if entries.is_empty() {
    verdict
  } else {
    verdict.citing(entries)
  }
}

///|
/// Starts the reviewer on the request at `path`, unless its rules found an
/// error, which no verdict passes: refused then, naming each. It is given
/// nothing but its
/// verdict request on stdin, once a part and once more on the captures left
/// out (`examine`), the detail files in a directory of their own, and once
/// more, fresh, on each comparison the request asks
/// (`@review.comparisons`), in each order: all of them at once, at
/// most `@core.reviewer_pool` running, each comparison answered said on
/// stderr with how many are left. Answers the record of its verdict and
/// preferences: a comparison answered no preference twice, and twice again
/// after the rest, is left out of it and named in its `uncompared`, any
/// other refusal stops the rest. A record at `last` that answers this
/// request and lacks captures or comparisons is completed instead: only
/// those are asked, or, when an upgrade changed guidance entries since, those
/// entries (`Record::lacks`). Of the record at `last`, the findings
/// on captures unchanged since stand, but those whose lines of the plan
/// changed since (`Record::stands`). The verdict's reviewer is told nothing
/// of them; once it has answered, one more is asked which of its findings
/// restate them, and of a verdict in parts, another which of the rest
/// restate each other; before both, which of its warnings their elements'
/// own words or an earlier fix contradict, and after the restatement, which
/// of its findings object to an earlier fix, of a completed record's new ones
/// too.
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
  if @core.Answer::rule_errors(request) is Some(refused) {
    raise Stop(refused)
  }
  let inputs = @review.inputs(request)
  let plan = @review.plan_of(request)
  let reviewer = reviewer_or_stop()
  let lacked = last.bind(last => last.lacks(request, digest))
  let last = match lacked {
    Some(lacked) => Some(lacked.record)
    None => last
  }
  let entries = lacked.map(l => l.entries).unwrap_or([])
  let asked = match lacked {
    Some(lacked) => lacked.comparisons
    None => @review.comparisons(request, notes=@review.notes(last, captures))
  }
  let ids = match lacked {
    Some(lacked) => lacked.captures
    None => captures.map(c => c.0)
  }
  // What each reviewer reads, its stdin and the verdict's detail files, for
  // as long as the run lasts.
  @scratch.with_dir("review", async fn(dir) {
    // None when the last record lacks comparisons alone.
    let first = match lacked {
      None => Some(@review.VerdictRequest::new(request, dir))
      Some({ captures: [], .. }) => None
      Some({ captures: left, .. }) =>
        Some(@review.VerdictRequest::new(request, dir, left~, entries~))
    }
    let parts = match first {
      Some(first) => first.parts.length()
      None => 0
    }
    if lacked is Some(_) {
      let left = if ids.is_empty() {
        ""
      } else {
        "\{ids.length()} captures its verdict left out and the "
      }
      if !entries.is_empty() {
        say(
          "review run: an upgrade changed the guidance of \{entries.join(", ")} since the last record: asking only of \{if entries.length() == 1 { "it" } else { "them" }} on \{ids.length()} captures, and the \{asked.length()} comparisons it lacks; every other finding stands",
        )
      } else {
        say(
          "review run: the last record answers this request: asking only the \{left}\{asked.length()} comparisons it lacks, at most \{@core.reviewer_pool} at once",
        )
      }
    } else {
      say(
        "review run: asking \{parts} verdict\{if parts == 1 { "" } else { "s (one a part)" }} and \{asked.length()} comparisons, at most \{@core.reviewer_pool} at once",
      )
    }
    // The pool's share of the verdict's parts: one is left to the comparisons.
    let judging = @cmp.minimum(parts, @core.reviewer_pool - 1)
    let verdict : Ref[@review.Verdict?] = { val: None, }
    let mut restated = []
    let mut joined = []
    let mut refuted = []
    let mut reconciled = []
    let mut settled = []
    let mut compared : (Array[@review.Preference?], Array[@review.Uncompared]) = (
      [],
      [],
    )
    @async.with_task_group(group => {
      if first is Some(first) {
        group.spawn_bg(() => {
          let answer = examine(
            reviewer,
            request,
            digest,
            ids,
            first,
            entries~,
            dir~,
            at_once=judging,
          )
          verdict.val = Some(answer)
          if @review.Recheck::new(answer, request, captures~, last?)
            is Some(question) {
            say(
              "review run: asking whether the evidence or an earlier fix contradicts a warning",
            )
            refuted = ask_twice(
              reviewer,
              question.text,
              input="\{dir}/recheck.json",
              question="the recheck question",
              answer="rechecked list",
              json => question.read(json),
            ).unwrap_or([])
            for r in refuted {
              let why = if r.by == "asked" {
                "an earlier review asked"
              } else {
                "its element's \{r.by} is"
              }
              say(
                "review run: let go the warning \{answer.findings[r.finding].key()}, as \{why} «\{r.holds}»: \{r.why}",
              )
            }
          }
          let restating = (question : @review.Restatement, name : String) => {
            ask_twice(
              reviewer,
              question.text,
              input="\{dir}/\{name}.json",
              question="the \{name} question",
              answer="restated list",
              json => question.read(json),
            ).unwrap_or([])
          }
          if lacked is None &&
            last is Some(last) &&
            @review.Restatement::new(answer, captures~, plan~, last~)
            is Some(question) {
            say("review run: asking which findings restate standing ones")
            restated = restating(question, "restatement")
          }
          if last is Some(last) &&
            @review.Reconciliation::new(
              answer,
              captures~,
              plan~,
              last~,
              restated~,
              refuted~,
            )
            is Some(question) {
            say(
              "review run: asking which findings object to what an earlier review asked for",
            )
            reconciled = ask_twice(
              reviewer,
              question.text,
              input="\{dir}/reconciliation.json",
              question="the reconciliation question",
              answer="reconciled list",
              json => question.read(json),
            ).unwrap_or([])
            for r in reconciled {
              say(
                "review run: \{answer.findings[r.finding].key()} objects to what an earlier review asked for, «\{r.asked}», so it is a `review`, given one fix that meets both: \{r.why}",
              )
            }
          }
          if lacked is Some(_) {
            return
          }
          if parts > 1 &&
            @review.Restatement::between(
              answer,
              captures~,
              plan~,
              last?,
              restated~,
              refuted~,
            )
            is Some(question) {
            say("review run: asking which findings of its parts are one fault")
            joined = restating(question, "joining")
          }
          if parts > 1 &&
            @review.Settlement::new(
              answer,
              request,
              captures~,
              last?,
              restated~,
              joined~,
              refuted~,
            )
            is Some(question) {
            say(
              "review run: asking the severity of each fault its parts weighed differently",
            )
            settled = ask_twice(
              reviewer,
              question.text,
              input="\{dir}/settlement.json",
              question="the settlement question",
              answer="settled list",
              json => question.read(json),
            ).unwrap_or([])
            for s in settled {
              say(
                "review run: settled \{answer.findings[s.gave[0].finding].key()}, given \{s.gave.map(g => @help.Table::code(g.severity)).join(", ")}, as `\{@help.Table::code(s.severity)}`: \{s.why}",
              )
            }
          }
        })
      }
      compared = compare_all(
        reviewer,
        asked,
        dir~,
        at_once=@core.reviewer_pool - judging,
      )
    })
    let (answers, uncompared) = compared
    let preferences = answers.filter_map(p => p)
    let elements = match verdict.val {
      Some(verdict) => spot_digests(@review.spots(request, verdict))
      None => []
    }
    if lacked is Some(_) && last is Some(last) {
      return last.completed(
        verdict.val,
        preferences,
        uncompared,
        refuted~,
        reconciled~,
        elements~,
        plan?,
      )
    }
    let orders = @review.agreement(answers)
    say(
      "review run: the two orders preferred the same capture in \{orders.agreed} of \{orders.pairs} pairs",
    )
    @review.Record::new(
      digest,
      revision,
      reviewer.answered_by(),
      verdict.val.unwrap(),
      preferences~,
      captures~,
      last?,
      restated~,
      joined~,
      refuted~,
      reconciled~,
      settled~,
      uncompared~,
      inputs~,
      guidance=@review.entries(request),
      elements~,
      plan?,
      made_by?=@review.made_by(request),
    )
  })
}
