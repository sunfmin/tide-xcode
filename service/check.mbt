///|
/// `line` without its terminal escapes (`ESC [ … letter`): the compilers
/// colour their diagnostics even into a file.
fn plain(line : StringView) -> String {
  let found = StringBuilder()
  let mut escaped = false
  for c in line {
    if c == '\u{1b}' {
      escaped = true
    } else if escaped {
      if (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') {
        escaped = false
      }
    } else {
      found.write_char(c)
    }
  }
  found.to_string().trim().to_owned()
}

///|
/// What a failed step answers of its log: each failing test's first failure
/// (XCTest's `<file>:<line>: error: -[<test>] : …`), each test once, as one
/// run fails several; else the first diagnostic that names where it is
/// (`<file>:<line>:<col>: error: …`), else the last line naming an error,
/// else the last line.
fn last_error(log : String) -> String {
  let lines = log.split("\n").map(plain).filter(l => l != "").to_array()
  let tests : Array[String] = []
  let failures : Array[String] = []
  for line in lines {
    guard line.find(": error: -[") is Some(at) else { continue }
    let named = line.clamped_view(start=at)
    let which = named
      .clamped_view(end=named.find("]").unwrap_or(named.length()))
      .to_owned()
    if !tests.contains(which) {
      tests.push(which)
      failures.push(line)
    }
  }
  match failures.length() {
    0 => ()
    1 => return failures[0]
    n => return "\{n} tests failed: \{failures.join("; ")}"
  }
  match lines.search_by(l => l.contains(": error:")) {
    Some(i) => return lines[i]
    None => ()
  }
  for i = lines.length() - 1; i >= 0; i = i - 1 {
    if lines[i].contains("error") {
      return lines[i]
    }
  }
  lines.last().unwrap_or("(no output)")
}

///|
/// Runs `argv` with its output in the log `log`, refusing a simulator: the
/// one function a check runs a program through. Answers the seconds it took
/// and its exit code. With `answer`, its stdout goes to that file instead,
/// apart from what it logs.
async fn step(
  argv : Array[String],
  log : String,
  answer? : String,
) -> (Double, Int32) {
  if @project.simulated(argv) {
    raise Stop(
      @core.Answer::refuse(
        BuildFailed,
        "`\{argv.join(" ")}` names a simulator, which no check may use",
        "build for a generic device (`-destination generic/platform=iOS`) and run the model tests on this Mac; iOS screens render only on an iOS host (ADR 0016)",
      ),
    )
  }
  put(log, "")
  let out = @process.redirect_to_file(log, create_mode=CreateOrTruncate)
  let said = match answer {
    Some(path) => {
      put(path, "")
      @process.redirect_to_file(path, create_mode=CreateOrTruncate)
    }
    None => out
  }
  let start = @async.now()
  let code = @process.run(
      argv[0],
      argv[1:],
      stdin=Empty,
      stdout=Shared(said),
      stderr=Shared(out),
      accepted_exit_code=_ => true,
    ).exit_code catch {
      e => {
        out.close()
        @fs.write_text(log, "error: cannot start `\{argv[0]}`: \{e}\n")
        127
      }
    }
  out.close()
  if answer is Some(_) {
    said.close()
  }
  (((@async.now() - start) / 100L).to_double() / 10.0, code)
}

///|
/// `check`: refuses a design plan whose core tasks are not the app's own,
/// or whose concepts are not each whole and judged by another call, and
/// each key the sources use that the string catalog has no entry for, and
/// each set of the string or sample catalog's keys that name one string
/// symbol, and each of their keys that has none, all in one refusal; then
/// runs each of the project's checks in order, timing each, and stops at the first that fails; answers with each string the
/// sources use that a locale of the manifest lacks, and what its sample
/// lacks there, and warns of a signature interaction whose state changes
/// with no haptic or motion of its own (ADR 0096), and of each screenshot the
/// listing names that no scenario of the app declares, and of each
/// plural form a locale never draws. With `no_build`, it
/// stops before the first check: what it
/// refuses then reads only the sources, so it runs in seconds outside any
/// queue. In a directory with a plan and no manifest, the plan's own
/// sections alone (`check_outside`).
async fn check(dir : String, no_build~ : Bool) -> @core.Answer {
  if !@fs.exists(at(dir, @project.manifest_path)) {
    guard existing(at(dir, @project.plan_path)) is Some(plan) else {
      return @core.Answer::refuse(
        NotAProject,
        "`\{dir}` holds neither `\{@project.manifest_path}` nor `\{@project.plan_path}`",
        "for a new app run `\{@core.binary} new \{dir} --name <Name> --bundle-id <id>` on a missing or empty directory; for one `new` did not write, write `\{@project.plan_path}` (`\{@core.binary} help starting-points`)",
      )
    }
    return check_outside(dir, plan)
  }
  let seen = see(dir)
  // The subject's own tasks, before any build: nothing built stands in for
  // them (ADR 0082).
  // Its concepts each whole and judged by a call that wrote none of them,
  // before any build too (ADR 0089).
  let plan = existing(at(dir, @project.plan_path))
  let sources = swift_under(dir, @project.strings_dir(seen.manifest))
  let tasks = @project.task_problems(
    seen.manifest,
    plan,
    sources,
    tests=swift_under(dir, "Tests"),
  )
  if plan is Some(plan) {
    let drawn = if @fs.exists(at(dir, @project.sketches_dir)) {
      @fs.readdir(at(dir, @project.sketches_dir)).map(name => {
        "\{@project.sketches_dir}/\{name}"
      })
    } else {
      []
    }
    tasks.append(
      @project.concept_problems(
        plan,
        drawn~,
        platforms=Array::from_fixed_array(seen.manifest.platforms),
      ),
    )
    // Each core task's end from each starting point (ADR 0163).
    tasks.append(@project.start_problems(plan, Scenarios(sources)))
    // No core task integrated on what nobody has seen work (ADR 0168).
    tasks.append(@project.assumption_problems(plan))
  }
  let warnings = match plan {
    Some(plan) => {
      let found = @project.signature_warnings(plan, sources)
      if @project.built_too_soon(plan, Scenarios(sources)) is Some(warning) {
        found.push(warning)
      }
      found
    }
    None => []
  }
  // Each screenshot the listing names that no scenario declares, which
  // `release screenshots` cannot draw.
  for
    gap in @project.unnamed_screenshots(
      seen.manifest,
      listing(dir, seen.manifest).1,
      sources,
    ) {
    warnings.push("\{gap.message}; \{gap.fix}")
  }
  for u in undrawn(dir, seen.manifest) {
    let forms = u.forms.map(f => "`\{f}`").join(", ")
    warnings.push(
      "\"\{u.key}\": its plural form \{forms} in `\{u.locale}` is never drawn, as the platform picks it there for no number; remove it from \{@project.strings_catalog(seen.manifest)}, and where that leaves `other` alone, word it so that no word agrees with the number (\"Parts left: %lld\")",
    )
  }
  if behind_seen(dir, seen) is Some(behind) {
    warnings.insert(0, behind)
  }
  let locales = Array::from_fixed_array(seen.manifest.locales)
  let strings = strings(dir, seen.manifest)
  let found = strings.missing(locales)
  let catalog = @project.strings_catalog(seen.manifest)
  let samples = @project.xcstrings_path(seen.manifest.name, "Sample")
  let keys = [
    colliding(strings.same_symbol(), catalog, what="string catalog"),
    colliding(strings.sample_same_symbol(), samples, what="sample catalog"),
    nameless(strings.no_symbol(), catalog, what="string catalog"),
    nameless(strings.sample_no_symbol(), samples, what="sample catalog"),
  ].fold(init=lacking(found, strings.untyped(), catalog), merged)
  // Each is read from the sources alone: named together, so one run tells
  // all that a build would wait in the queue to refuse.
  if !tasks.is_empty() {
    let refused = @core.Answer::bad_project(
      tasks,
      fix="correct the design plan's concepts, core tasks, starting points or assumptions, the app's scenarios or the manifest's core flows as the message says, then run `check` again",
    )
    return merged(Some(refused), keys).unwrap_or(refused)
  }
  if keys is Some(refused) {
    return refused
  }
  let logs = at(dir, "\{@project.check_dir}/logs")
  let ran : Array[@core.Ran] = []
  let checks = if no_build { [] } else { @project.checks(dir, seen.manifest) }
  for i, argv in checks {
    let log = "\{logs}/\{i + 1}-\{argv[0]}.log"
    let (seconds, code) = step(argv, log)
    if code != 0 {
      raise Stop(failed(dir, argv, code, seconds, log))
    }
    ran.push({ command: argv.join(" "), seconds, log, phases: None, })
  }
  Built(
    steps=FixedArray::from_array(ran),
    strings=FixedArray::from_array(found),
    samples=FixedArray::from_array(strings.samples(locales)),
    warnings=FixedArray::from_array(warnings),
  )
}

///|
/// The refusal of the keys of `found` the catalog at `catalog` has no
/// entry for, each named once with every place the sources use it: such a
/// string is drawn in the source's words in every locale, and no test of
/// the catalog reads it. Each of `untyped`, whose key is not read as an
/// interpolation's type is not told, is named with the value whose type
/// its author is to write. None when the catalog has every key.
fn lacking(
  found : Array[@project.MissingString],
  untyped : Array[@project.UntypedString],
  catalog : String,
) -> @core.Answer? {
  // A key with no entry is missing alike in every locale: named once.
  let faults : Array[@core.Fault] = found
    .filter(s => s.state == "missing" && s.locale == found[0].locale)
    .map(s => {
      code: BuildFailed,
      message: "\"\{s.key}\": no entry in \{catalog}, used at \{s.at.join(", ")}",
      fix: "add the key to \{catalog} as written here, translated in each of the manifest's locales, then run `check` again",
    })
  for u in untyped {
    let values = u.values.map(v => "`\{v}`").join(", ")
    faults.push({
      code: BuildFailed,
      message: "\"\{u.form}\": no entry in \{catalog}, and its key is not read, as the sources do not tell the type of \{values}, used at \{u.at.join(", ")}",
      fix: "write the type of \{values} where it is declared (`let total: Int = …`), or give the interpolation one (`\\(Int(…))`), then add the key `check` names to \{catalog}, translated in each of the manifest's locales, and run `check` again",
    })
  }
  refused_for(
    faults,
    "the string catalog has no entry for \{faults.length()} key(s) the app's sources use",
  )
}

///|
/// The refusal of `faults`: `what` they are, and the first's message. None
/// when there is no fault.
fn refused_for(faults : Array[@core.Fault], what : String) -> @core.Answer? {
  guard faults is [first, ..] else { None }
  Some(
    Refused(
      error="\{what}: \{first.message}",
      faults=FixedArray::from_array(faults),
    ),
  )
}

///|
/// The refusal of each set of catalog keys in `sets` (`Strings::same_symbol`)
/// (or `Strings::sample_same_symbol`) that name one string symbol in the
/// catalog at `catalog`, the `what` catalog, each key with where the
/// sources use it: the build's string-symbol generation refuses them. None
/// when there is no such set.
fn colliding(
  sets : Array[Array[(String, Array[String])]],
  catalog : String,
  what~ : String,
) -> @core.Answer? {
  let faults : Array[@core.Fault] = sets.map(keys => {
    let named = keys.map(with_uses)
    {
      code: BuildFailed,
      message: "\{named.join(" and ")} name one string symbol in \{catalog}, which the build refuses",
      fix: "keep one of these keys, in \{catalog} and every source that uses the others, then run `check` again",
    }
  })
  refused_for(
    faults,
    "the \{what} has \{faults.length()} set(s) of keys the build's string-symbol generation names alike",
  )
}

///|
/// The refusal of each of `keys` (`Strings::no_symbol` or
/// `Strings::sample_no_symbol`) of the catalog at `catalog`, the `what`
/// catalog, each with where the sources use it: the build's string-symbol
/// generation has no name to give it. None when there is no such key.
fn nameless(
  keys : Array[(String, Array[String])],
  catalog : String,
  what~ : String,
) -> @core.Answer? {
  let faults : Array[@core.Fault] = keys.map(k => {
    code: BuildFailed,
    message: "\{with_uses(k)} has no string symbol in \{catalog}, as it holds no letter or digit but its format specifiers', which the build refuses",
    fix: "put a word in the key (`%@ and %@`), in \{catalog} and every source that uses it, or take it out of \{catalog} and join the texts with no key of their own (`Text(verbatim: \"\\(first), \\(second)\")`), then run `check` again",
  })
  refused_for(
    faults,
    "the \{what} has \{faults.length()} key(s) the build's string-symbol generation has no name for",
  )
}

///|
/// The catalog key `k`, quoted, with where the sources use it, if they do.
fn with_uses(k : (String, Array[String])) -> String {
  if k.1 is [] {
    "\"\{k.0}\""
  } else {
    "\"\{k.0}\" (used at \{k.1.join(", ")})"
  }
}

///|
/// One refusal of the refusals `a` and `b`: their errors joined, `a`'s
/// faults then `b`'s; either alone where the other is none.
fn merged(a : @core.Answer?, b : @core.Answer?) -> @core.Answer? {
  match (a, b) {
    (Some(Refused(error~, faults~)), Some(Refused(error=more, faults=also))) =>
      Some(
        Refused(
          error="\{error}; \{more}",
          faults=FixedArray::from_array(
            Array::from_fixed_array(faults) + Array::from_fixed_array(also),
          ),
        ),
      )
    (Some(_), _) => a
    (None, _) => b
  }
}

///|
/// The refusal of `argv`, a step that exited `code` after `seconds`: its
/// last error, and its log; `failure`, when given, what the failure means
/// before them, and the fix in place of the usual one.
async fn failed(
  dir : String,
  argv : Array[String],
  code : Int32,
  seconds : Double,
  log : String,
  failure? : (String, String),
) -> @core.Answer {
  let said = existing(log).unwrap_or("")
  // A host that does not read the library's module ABI says so, typed.
  if @core.Answer::module_fault(said, dir) is Some(refused) {
    return refused
  }
  let (when, fix) = match failure {
    Some((when, fix)) => ("\{when}: ", fix)
    None =>
      (
        "",
        "read the log, correct what it names, then run the command again on `\{dir}`",
      )
  }
  @core.Answer::refuse(
    BuildFailed,
    "\{when}`\{argv.join(" ")}` exited \{code} after \{seconds}s: \{last_error(said)}; its log is \{log}",
    fix,
  )
}
