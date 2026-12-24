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
      parent~,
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
          parent,
        },
        emit,
      )
    }
    Live(dir~, unbind~) => live(dir, unbind~, tool=provider, emit)
    LiveOff(dir~) => live_off(dir, tool=provider)
    LiveList => live_list(tool=provider)
    Service(Run) => keep_live(tool=provider)
    Service(Show) => agent_shown()
    Service(Install) => agent_installed()
    Service(Remove) => agent_removed()
    Reviewer => Replied(put_question().stringify())
    Starts(dir~) => Replied(starts(dir).stringify())
    Reconsider(dir~) => Replied(reconsider(dir).stringify())
    Doctor => {
      let (reviewer, unreviewed) = match reviewer_in_use() {
        Ok(reviewer) => (Some(reviewer.name), [])
        Err(finding) => (None, [@core.Finding::{ finding, fix: reviewer_fix, }])
      }
      Doctor(
        reviewer~,
        findings=FixedArray::from_array(
          @design.problems().map(p => {
            let line = ToJson::to_json(p).stringify()
            @core.Finding::{
              finding: "the built-in design catalog does not read: \{line}",
              fix: "correct design/apple.jsonl and build again",
            }
          }) +
          unreviewed +
          console_findings(),
        ),
      )
    }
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
    Check(dir~, no_build~) => check(dir, no_build~)
    Clean(dir~) => clean(dir)
    Evidence(dir~, platforms~) => evidence(dir, platforms, tool=provider)
    Draft(dir~, platforms~, scenarios~, variants~) =>
      draft(
        dir,
        platforms,
        Array::from_fixed_array(scenarios),
        Array::from_fixed_array(variants),
        tool=provider,
      )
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
      if behind_system(change.system) is Some(behind) {
        say("review request: \{behind}")
      }
      let request = review_request(change, tool=provider)
      // Sized under a stand-in directory: `review run`'s own differs only in
      // the length of its path, in each capture's `detail`.
      let sized = @review.VerdictRequest::new(
        ToJson::to_json(request),
        "/tmp/tide-xcode-verdict",
      )
      say("review request: \{sized.size()}")
      Asked(request)
    }
    Review(Run(request~, last~)) =>
      @core.Answer::recorded(run_reviewer(request, last~))
    Review(Check(change, record~, explanations~)) => {
      let request = review_request(change, tool=provider)
      let given : @review.Given = match record {
        Some(path) => read(path, "the review record", given)
        None => NoRecord
      }
      let explanations = match explanations {
        Some(path) => read(path, "the explanations", @review.explanations)
        None => []
      }
      let outcome = @review.check(
        request,
        given,
        explanations,
        @design.catalog(),
      )
      if outcome.pass() {
        mark_reviewed(change.evidence)
      }
      @core.Answer::checked(outcome)
    }
  }
}

///|
/// What `review check`'s `--record` holds: the record `review run` wrote,
/// or the refusal it wrote in its place, when the reviewer was unavailable.
fn given(json : Json) -> @review.Given raise @input.InputError {
  let answer : @core.Answer? = Some(@json.from_json(json)) catch { _ => None }
  match answer {
    Some(Refused(faults~, ..)) if faults.length() > 0 => {
      let fault = faults[0]
      Refusal(
        "\{@help.Table::code(fault.code)}: \{fault.message}",
        fix=fault.fix,
      )
    }
    _ => Recorded(@review.Record::read(json))
  }
}

///|
/// The text of the file at `path`, `-` for stdin: `what`, such as
/// `example`, when a directory is given in its place.
async fn text(
  path : String,
  what~ : String = "the file",
  example? : String,
) -> String {
  let bytes = if path == "-" {
    @stdio.stdin.read_all()
  } else {
    let such = match example {
      Some(example) => ", such as `\{example}`"
      None => ""
    }
    bytes(
      path,
      "give \{what} file\{such}",
      "check the path, or pass `-` to read stdin",
    )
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
/// The bytes of the file at `path`, refused `Unreadable` with `fix` when
/// they cannot be read: a directory said in words, `wanted` what to give in
/// its place, not the runtime's error.
async fn bytes(path : String, wanted : String, fix : String) -> Bytes {
  @fs.read_binary(path) catch {
    e => {
      let message = if (@fs.kind(path) catch { _ => Unknown }) == Directory {
        "`\{path}` is a directory: \{wanted}"
      } else {
        "cannot read `\{path}`: \{e}"
      }
      raise Stop(@core.Answer::refuse(Unreadable, message, fix))
    }
  }
}

///|
/// The file at `path`, `what`, read as JSON by `reader`: refused as the
/// reader refuses.
async fn[T] read(
  path : String,
  what : String,
  reader : (Json) -> T raise @input.InputError,
  example? : String,
) -> T {
  let text = text(path, what~, example?)
  reader(@input.parse(text, what)) catch {
    e => raise Stop(@core.Answer::input(e))
  }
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
    Check(dir~, no_build~) => Check(dir=resolve(dir), no_build~)
    Clean(dir~) => Clean(dir=resolve(dir))
    Starts(dir~) => Starts(dir=resolve(dir))
    Reconsider(dir~) => Reconsider(dir=resolve(dir))
    Evidence(dir~, platforms~) => Evidence(dir=resolve(dir), platforms~)
    Draft(dir~, platforms~, scenarios~, variants~) =>
      Draft(dir=resolve(dir), platforms~, scenarios~, variants~)
    Measure(dir~, samples~) => Measure(dir=resolve(dir), samples~)
    Host(dir~, verb~, args~) => Host(dir=resolve(dir), verb~, args~)
    Version(dir~, bump~, to~, dry_run~, replay~) =>
      Version(dir=resolve(dir), bump~, to~, dry_run~, replay~)
    Release(verb~, dir~) => Release(verb~, dir=resolve(dir))
    Add(dir~, capability~) => Add(dir=resolve(dir), capability~)
    Live(dir~, unbind~) => Live(dir=resolve(dir), unbind~)
    LiveOff(dir~) => LiveOff(dir=resolve(dir))
    Webdriver(
      port~,
      tide_host~,
      package_dir~,
      product~,
      idle~,
      platform~,
      pool~,
      parent~,
    ) =>
      Webdriver(
        port~,
        tide_host~,
        package_dir=package_dir.map(resolve),
        product~,
        idle~,
        platform~,
        pool~,
        parent~,
      )
    Doctor
    | Reviewer
    | Guidance(..)
    | Tokens(..)
    | Review(_)
    | LiveList
    | Service(_) => request
  }
}
