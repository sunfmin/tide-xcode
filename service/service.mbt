///|
/// A command ended early with its answer: a refusal.
priv suberror Stop {
  Stop(@core.Answer)
}

///|
/// Answers every command: the one function the binary carries a `Request` to.
/// A stream command's lines before its answer go to `emit`; `provider` is
/// the name and version the binary answers clients with.
pub async fn handle(
  request : @core.Request,
  emit~ : async (Json) -> Unit = _ => (),
  provider~ : String = @core.binary,
) -> @core.Answer {
  answer(request, emit, provider) catch {
    Stop(answer) => answer
    e =>
      @core.Answer::refuse(Unreadable, e.to_string(), "check the paths given")
  }
}

///|
async fn answer(
  request : @core.Request,
  emit : async (Json) -> Unit,
  provider : String,
) -> @core.Answer {
  match absolute(request, @env.current_dir().unwrap_or(".")) {
    Webdriver(
      port~,
      tide_host~,
      package_dir~,
      product~,
      idle~,
      platform~,
      pool~,
    ) => {
      // No `--tide-host`: the host this tide-xcode builds (ADR 0019).
      let tide_host = if tide_host == "" {
        host_built(provider).exe
      } else {
        tide_host
      }
      webdriver(
        {
          port,
          tide_host,
          package_dir,
          product,
          idle,
          provider,
          platform,
          pool,
        },
        emit,
      )
    }
    Live(dir~, unbind~) => live(dir, unbind~, tool=provider, emit)
    Doctor =>
      Doctor(
        findings=FixedArray::from_array(
          @design.problems().map(p => {
            let line = ToJson::to_json(p).stringify()
            @core.Finding::{
              finding: "the built-in design catalog does not read: \{line}",
              fix: "correct design/apple.jsonl and build again",
            }
          }) +
          reviewer_findings() +
          console_findings(),
        ),
      )
    Guidance(platform~, kind~, how~, group~, topic~, ids~) => {
      let catalog = @design.catalog()
      let entries = @design.select(
        catalog,
        platform?,
        kind?,
        how?,
        group?,
        topic?,
        ids=Array::from_fixed_array(ids),
      )
      Guidance(entries=FixedArray::from_array(entries), total=catalog.length())
    }
    Tokens(verb~, system~) => {
      let system = design_system(system)
      let findings = system.check()
      match verb {
        Check => @core.Answer::tokens(findings)
        Swift => {
          let errors = findings.filter(f => f.severity() == Error)
          if !errors.is_empty() {
            raise Stop(@core.Answer::design_system(errors))
          }
          Swift(swift=system.swift())
        }
      }
    }
    New(dir~, options~) => create(dir, options)
    Inspect(dir~, verdicts~, captures~, approved~) =>
      inspect(dir, verdicts~, captures~, approved~)
    Upgrade(dir~, verb=Apply(dry_run~, resolved~, replay~)) =>
      apply(
        dir,
        dry_run~,
        resolved=Array::from_fixed_array(resolved),
        replay~,
        tool=provider,
      )
    Upgrade(dir~, verb=Rollback) => rollback(dir)
    Check(dir~) => check(dir)
    Evidence(dir~) => evidence(dir, tool=provider)
    Measure(dir~, samples~) => measure(dir, samples, tool=provider)
    Host(dir~, verb~, args~) =>
      hosted(dir, verb, Array::from_fixed_array(args), tool=provider)
    Release(verb=Readiness, dir~) => {
      let (_, signing, gaps) = ready(dir)
      @core.Answer::ready(signing, gaps)
    }
    Release(verb=Screenshots, dir~) => screenshots(dir, tool=provider)
    Release(verb=Rehearse, dir~) => rehearse(dir)
    Release(verb=Submit, ..) => owner_only("submit")
    Release(verb=Publish, ..) => owner_only("publish")
    Version(dir~, bump~, to~, dry_run~, replay~) =>
      version(dir, bump~, to~, dry_run~, replay~, tool=provider)
    Add(dir~, capability~) => add(dir, capability)
    Review(Ask(change)) => {
      let request = review_request(change).0
      // Sized under a stand-in directory: `review run`'s own differs only in
      // the length of its path, in each capture's `detail`.
      let sized = @review.VerdictRequest::new(
        ToJson::to_json(request),
        "/tmp/tide-xcode-verdict",
      )
      say("review request: \{sized.size()}")
      Asked(request)
    }
    Review(Run(request~)) => Recorded(run_reviewer(request))
    Review(Check(change, record~, explanations~)) => {
      let (request, system, base) = review_request(change)
      let record = match record {
        Some(path) =>
          Some(read(path, "the review record", @review.Record::read))
        None => None
      }
      let explanations = match explanations {
        Some(path) => read(path, "the explanations", @review.explanations)
        None => []
      }
      let base_findings = match base {
        Some(base) =>
          @review.run(base.captures(), [], system).map(f => f.finding())
        None => []
      }
      @core.Answer::checked(
        @review.check(
          request,
          record,
          explanations,
          base_findings,
          @design.catalog(),
        ),
      )
    }
  }
}

///|
/// The text of the file at `path`, `-` for stdin.
async fn text(path : String) -> String {
  let bytes = if path == "-" {
    @stdio.stdin.read_all()
  } else {
    @fs.read_binary(path) catch {
      e =>
        raise Stop(
          @core.Answer::refuse(
            Unreadable,
            "cannot read `\{path}`: \{e}",
            "check the path, or pass `-` to read stdin",
          ),
        )
    }
  }
  @utf8.decode(bytes) catch {
    _ =>
      raise Stop(
        @core.Answer::refuse(
          BadInput,
          "`\{path}` is not UTF-8",
          "pass the JSON file the command names",
        ),
      )
  }
}

///|
/// The file at `path`, `what`, read as JSON by `reader`: refused as the
/// reader refuses.
async fn[T] read(
  path : String,
  what : String,
  reader : (Json) -> T raise @input.InputError,
) -> T {
  let text = text(path)
  reader(@input.parse(text, what)) catch {
    e => raise Stop(@core.Answer::input(e))
  }
}

///|
/// The design system at `path`.
async fn design_system(path : String) -> @tokens.DesignSystem {
  read(path, "the design system", @tokens.read)
}

///|
/// The evidence file at `path`, its images read against its directory:
/// a copy of the evidence names the images copied with it.
async fn read_evidence(path : String, what : String) -> @review.Evidence {
  read(path, what, json => @review.Evidence::read(json, what, at=parent(path)))
}

///|
/// The review request of `change`, with the design system and the base
/// evidence it was made from. Refused when the design system has errors or
/// the evidence is of another revision.
async fn review_request(
  change : @core.Change,
) -> (@review.Request, @tokens.DesignSystem, @review.Evidence?) {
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
    Some(path) => Some(read_evidence(path, "the base evidence"))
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
  (
    @review.request(evidence, base, system, @design.catalog(), critiques~),
    system,
    base,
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
/// Starts the reviewer on the request at `path`, given nothing but its
/// verdict request on stdin, the detail files in a directory of their own, and once more, fresh, on each comparison of a changed
/// capture with its approved one, in each order: all of them at once, at
/// most `@core.reviewer_pool` running, each comparison answered said on
/// stderr with how many are left. Answers the record of its verdict and
/// preferences: a comparison answered no preference twice is left out of it,
/// any other refusal stops the rest.
async fn run_reviewer(path : String) -> @review.Record {
  let request_text = text(path)
  let (request, digest, revision) = try {
    let json = @input.parse(request_text, "the review request")
    let (digest, revision) = @review.Request::read(json)
    (json, digest, revision)
  } catch {
    e => raise Stop(@core.Answer::input(e))
  }
  guard @env.get_env_var(@core.reviewer_variable) is Some(reviewer) &&
    reviewer != "" else {
    raise unavailable("no reviewer: \{@core.reviewer_variable} is not set")
  }
  let asked = @review.comparisons(request)
  // What each reviewer reads, its stdin and the verdict's detail files, for
  // as long as the run lasts.
  @scratch.with_dir("review", async fn(dir) {
    let verdict_request = @review.VerdictRequest::new(request, dir)
    for detail in verdict_request.details {
      @fs.write_text(detail.0, detail.1)
    }
    let start = @async.now()
    say(
      "review run: asking 1 verdict and \{asked.length()} comparisons, at most \{@core.reviewer_pool} at once",
    )
    say("review run: \{verdict_request.size()}")
    let mut compared = 0
    // An answer that does not read is asked once more, fresh; a second one
    // leaves that comparison unanswered, for `review check` to name, and the
    // verdict and every other comparison stand.
    let compare = async fn(c : @review.Comparison) -> @review.Preference? {
      let attempt = async fn() -> Result[@review.Preference, String] {
        let name = c.digest().replace_all(old=":", new="-")
        let (out, err) = ask(reviewer, c.text(), input="\{dir}/\{name}.json")
        Ok(@review.Preference::read(@input.parse(out, "the preference"), c)) catch {
          e => Err("\{e.message()}; \{said(out, err)}")
        }
      }
      let answer = match attempt() {
        Err(first) => {
          say(
            "review run: the reviewer answered no preference on comparison \{c.digest()}, asking once more: \{first}",
          )
          attempt()
        }
        ok => ok
      }
      compared += 1
      say(@review.progress(compared, asked.length(), @async.now() - start))
      match answer {
        Ok(preference) => Some(preference)
        Err(why) => {
          say(
            "review run: left comparison \{c.digest()} unanswered, after a second answer that is no preference: \{why}",
          )
          None
        }
      }
    }
    let verdict : Ref[@review.Verdict?] = { val: None, }
    let mut preferences = []
    @async.with_task_group(group => {
      group.spawn_bg(() => {
        let (out, err) = ask(
          reviewer,
          verdict_request.text,
          input="\{dir}/verdict.json",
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
        verdict.val = Some(answer)
      })
      preferences = @async.all(
        asked.map(c => () => compare(c)),
        max_concurrency=@core.reviewer_pool - 1,
      ).filter_map(p => p)
    })
    @review.Record::new(
      digest,
      revision,
      reviewer,
      verdict.val.unwrap(),
      preferences~,
    )
  })
}

///|
/// `request` with the directory it names, a project's or a prototype's
/// package, made absolute against `here`, the current directory: the one
/// place it is resolved. Every path a command builds from it, and every host
/// it starts is given, is then absolute too; the iOS host's app, which
/// `open` starts in another directory, finds nothing at a relative one.
fn absolute(request : @core.Request, here : String) -> @core.Request {
  let resolve = (dir : String) => {
    if dir.has_prefix("/") {
      dir
    } else if dir == "." {
      here
    } else {
      "\{here}/\{dir}"
    }
  }
  match request {
    New(dir~, options~) => New(dir=resolve(dir), options~)
    Inspect(dir~, verdicts~, captures~, approved~) =>
      Inspect(dir=resolve(dir), verdicts~, captures~, approved~)
    Upgrade(dir~, verb~) => Upgrade(dir=resolve(dir), verb~)
    Check(dir~) => Check(dir=resolve(dir))
    Evidence(dir~) => Evidence(dir=resolve(dir))
    Measure(dir~, samples~) => Measure(dir=resolve(dir), samples~)
    Host(dir~, verb~, args~) => Host(dir=resolve(dir), verb~, args~)
    Version(dir~, bump~, to~, dry_run~, replay~) =>
      Version(dir=resolve(dir), bump~, to~, dry_run~, replay~)
    Release(verb~, dir~) => Release(verb~, dir=resolve(dir))
    Add(dir~, capability~) => Add(dir=resolve(dir), capability~)
    Live(dir~, unbind~) => Live(dir=resolve(dir), unbind~)
    Webdriver(
      port~,
      tide_host~,
      package_dir~,
      product~,
      idle~,
      platform~,
      pool~,
    ) =>
      Webdriver(
        port~,
        tide_host~,
        package_dir=package_dir.map(resolve),
        product~,
        idle~,
        platform~,
        pool~,
      )
    Doctor | Guidance(..) | Tokens(..) | Review(_) => request
  }
}
