///|
/// Where an upgrade keeps what undoes it, in the project.
let rollback_dir : String = ".tide/rollback"

///|
/// The rollback record's kind.
let rollback_kind : String = "tide-xcode.rollback"

///|
/// `dir`/`path`.
fn at(dir : String, path : String) -> String {
  "\{dir}/\{path}"
}

///|
/// The directory part of `path`, empty for none.
fn parent(path : String) -> String {
  match path.rev_find("/") {
    Some(i) => path[:i].to_owned()
    None => ""
  }
}

///|
/// The text at `path`, or `None` when there is no file.
async fn existing(path : String) -> String? {
  if !@fs.exists(path) {
    return None
  }
  let bytes = @fs.read_binary(path)
  Some(
    @utf8.decode(bytes) catch {
      _ =>
        "\u{0}binary \{bytes.length()} \{@project.digest(Show::to_string(bytes))}"
    },
  )
}

///|
/// Writes `text` to `path`, its directories made first.
async fn put(path : String, text : String) -> Unit {
  let dir = parent(path)
  if dir != "" {
    @fs.mkdir(dir, recursive=true, allow_existing=true)
  }
  @fs.write_text(path, text, create_mode=CreateOrTruncate)
}

///|
/// The project's checks, as `inspect` and `upgrade` answer them: each
/// command as one line.
fn checks(dir : String, m : @project.Manifest) -> Array[String] {
  @project.checks(dir, m).map(argv => argv.join(" "))
}

///|
/// A project as this build sees it: its manifest, the ledger tide-xcode
/// last wrote, the files this build writes and each one's digest on disk.
priv struct Seen {
  manifest : @project.Manifest
  ledger : @project.Ledger?
  files : Array[@project.File]
  disk : Map[String, String]
}

///|
/// The manifest's path in the project at `dir`, refused when it holds no
/// project `new` made.
async fn manifest_of(dir : String) -> String {
  let path = at(dir, @project.manifest_path)
  if !@fs.exists(path) {
    raise Stop(
      @core.Answer::refuse(
        NotAProject,
        "`\{dir}` holds no `\{@project.manifest_path}`: it is no project `\{@core.binary} new` made",
        "run `\{@core.binary} new \{dir} --name <Name> --bundle-id <id>` on a missing or empty directory",
      ),
    )
  }
  path
}

///|
/// Reads the project at `dir`, refused when it is none, a newer build wrote
/// it, or its manifest, design system or a module's document has a
/// problem. `manifest`, when given, stands for the one on disk: the one
/// `version` or `add` is about to write.
async fn see(dir : String, manifest? : @project.Manifest) -> Seen {
  let path = manifest_of(dir)
  let manifest = match manifest {
    Some(m) => m
    None => read(path, "the manifest", @project.Manifest::read)
  }
  let problems = manifest.problems()
  if !problems.is_empty() {
    raise Stop(@core.Answer::bad_project(problems))
  }
  let ledger_path = at(dir, @project.ledger_path)
  let ledger = if @fs.exists(ledger_path) {
    Some(read(ledger_path, "the ledger", @project.Ledger::read))
  } else {
    None
  }
  if ledger is Some(l) && l.skeleton() > @project.skeleton {
    raise Stop(
      @core.Answer::refuse(
        NewerSkeleton,
        "`\{dir}` was last written by skeleton \{l.skeleton()}; this \{@core.binary} writes skeleton \{@project.skeleton}",
        "upgrade \{@core.binary}, then run the command again",
      ),
    )
  }
  let system_text = match existing(at(dir, @project.design_system_path)) {
    Some(text) => text
    None => @project.seed_design_system(manifest)
  }
  let system = @tokens.read(@input.parse(system_text, "the design system")) catch {
    e => raise Stop(@core.Answer::input(e))
  }
  let errors = system.check().filter(f => f.severity() == Error)
  if !errors.is_empty() {
    raise Stop(@core.Answer::design_system(errors))
  }
  let docs = Map([])
  for doc in @project.documents() {
    if existing(at(dir, doc)) is Some(text) {
      docs[doc] = text
    }
  }
  let own = Map([])
  for path in @project.merged_paths(manifest) {
    if existing(at(dir, path)) is Some(text) {
      own[path] = text
    }
  }
  let files = @project.files(manifest, system, docs~, own~) catch {
    DocumentError(faults) => raise Stop(@core.Answer::module_document(faults))
  }
  let disk = Map([])
  let paths = files.map(f => f.path)
  if ledger is Some(l) {
    paths.append(l.paths())
  }
  for path in paths {
    if existing(at(dir, path)) is Some(text) {
      disk[path] = @project.digest(text)
    }
  }
  { manifest, ledger, files, disk, }
}

///|
/// Every Swift file under `path` of the project at `dir`, each by its path
/// in the project, in order of path; none when `path` is missing.
async fn swift_under(dir : String, path : String) -> Array[(String, String)] {
  let sources = []
  async fn walk(path : String) -> Unit {
    let names = @fs.readdir(at(dir, path))
    names.sort()
    for name in names {
      let child = "\{path}/\{name}"
      if @fs.kind(at(dir, child)) == Directory {
        walk(child)
      } else if name.has_suffix(".swift") &&
        existing(at(dir, child)) is Some(text) {
        sources.push((child, text))
      }
    }
  }
  if @fs.exists(at(dir, path)) {
    walk(path)
  }
  sources
}

///|
/// The project's localizable strings: its string catalog, and every Swift
/// file under the app's own sources.
async fn strings(dir : String, m : @project.Manifest) -> @project.Strings {
  @project.Strings::new(
    catalog=existing(at(dir, @project.strings_catalog(m))),
    samples?=existing(at(dir, @project.xcstrings_path(m.name, "Sample"))),
    sources=swift_under(dir, @project.strings_dir(m)),
  )
}

///|
/// Each string of the project's string catalog with a plural form a locale
/// of its manifest never draws.
async fn undrawn(
  dir : String,
  m : @project.Manifest,
) -> Array[@project.Undrawn] {
  @project.undrawn(
    existing(at(dir, @project.strings_catalog(m))),
    Array::from_fixed_array(m.locales),
  )
}

///|
/// `inspect`: where the project stands, and each core flow's integration,
/// changing nothing. In a directory with a plan and no manifest, where the
/// plan's assumptions stand alone. A flow that rests on an open one is closed,
/// whatever the owner approved (ADR 0168).
async fn inspect(
  dir : String,
  verdicts~ : String?,
  captures~ : Array[String],
  approved~ : Array[String],
) -> @core.Answer {
  let plan = existing(at(dir, @project.plan_path))
  if plan is Some(plan) && !@fs.exists(at(dir, @project.manifest_path)) {
    let answer : Json = { "assumptions": @project.assumptions_json(plan) }
    return Replied(answer.stringify())
  }
  let plan = plan.unwrap_or("")
  let seen = see(dir)
  let (steps, _) = @project.plan(seen.files, seen.ledger, seen.disk)
  Inspected(
    manifest=seen.manifest,
    skeleton=seen.ledger.map(l => l.skeleton()),
    steps=FixedArray::from_array(steps),
    checks=FixedArray::from_array(checks(dir, seen.manifest)),
    untranslated=FixedArray::from_array(
      @project.untranslated(
        seen.manifest,
        seen.files,
        steps,
        swift_under(dir, @project.strings_dir(seen.manifest)),
      ),
    ),
    undrawn=FixedArray::from_array(undrawn(dir, seen.manifest)),
    integration=FixedArray::from_array(
      integration(dir, seen.manifest, verdicts~, captures~, approved~).map(d => {
        let i = answered(d)
        let open = seen.manifest.core_flows
          .iter()
          .filter(f => f.id == d.flow)
          .flat_map(f => f.scenarios.iter())
          .flat_map(s => @project.unproved(plan, s).iter())
          .to_array()
        if open.is_empty() {
          i
        } else {
          let why = FixedArray::from_array([..i.why, ..open])
          { ..i, open: false, why, }
        }
      }),
    ),
    assumptions=@project.assumptions_json(plan).stringify(),
  )
}

///|
/// `new`: writes the manifest of `options` into the missing or empty `dir`,
/// then the project.
async fn create(dir : String, options : @core.NewOptions) -> @core.Answer {
  let platforms = []
  let problems = []
  for name in options.platforms {
    match @design.Platform::parse(name) {
      Some(p) => platforms.push(p)
      None =>
        problems.push(
          "the platform `\{name}` is none of \{@design.Platform::all().map(p => @help.Table::code(p)).join(", ")}",
        )
    }
  }
  let manifest = @project.Manifest::new(
    name=options.name,
    bundle_id=options.bundle_id,
    summary=options.summary,
    platforms~,
    locales=Array::from_fixed_array(options.locales),
    editions=Array::from_fixed_array(options.editions),
  )
  let problems = problems + manifest.problems()
  if !problems.is_empty() {
    raise Stop(@core.Answer::bad_project(problems))
  }
  if @fs.exists(dir) {
    let empty = @fs.kind(dir) == Directory &&
      @fs.readdir(dir, include_hidden=true).is_empty()
    if !empty {
      raise Stop(
        @core.Answer::refuse(
          NotEmpty,
          "`\{dir}` exists and is not an empty directory",
          "name a missing or empty directory; on a project `new` made, run `\{@core.binary} upgrade \{dir}`",
        ),
      )
    }
  }
  put(at(dir, @project.manifest_path), manifest.text())
  apply(dir, dry_run=false, resolved=[], first=true)
}

///|
/// Makes `dir`, which `new` just wrote, a Git repository holding one commit
/// of every file in it, `tide-xcode new`, unless it is inside a work tree
/// already: that repository is the user's, and what to commit to it theirs.
/// Committed as the user's own Git identity; `Failed` when `git` is missing
/// or refuses (no identity, a hook), the project written either way.
async fn first_commit(dir : String) -> @core.Git {
  if git_says(dir, ["rev-parse", "--is-inside-work-tree"]) == "true" {
    return Inside
  }
  try {
    for
      args in [
        ["init"],
        ["add", "--all"],
        ["commit", "-m", "\{@core.binary} new"],
      ] {
      @process.run("git", ["-C", dir, ..args], stdout=Discard, stderr=Discard)
      |> ignore
    }
  } catch {
    _ => return Failed
  }
  Initialized
}

///|
/// `add`: declares `capability` in the project's manifest and writes its
/// files, as `upgrade` writes them. Refused, writing nothing, when the
/// project lacks a module it needs. Declared already, it is an upgrade:
/// a rerun writes nothing.
async fn add(dir : String, capability : @project.Module) -> @core.Answer {
  let seen = see(dir)
  let code = @help.Table::code(capability)
  let missing = capability
    .requires()
    .filter(r => !seen.manifest.modules.contains(r))
  if !missing.is_empty() {
    let names = missing.map(r => @help.Table::code(r))
    raise Stop(
      @core.Answer::refuse(
        MissingModule,
        "the module `\{code}` needs \{names.map(n => "`\{n}`").join(" and ")}, which `\{dir}` does not declare",
        names.map(n => "`\{@core.binary} add \{dir} \{n}`").join(", then ") +
        ", then `\{@core.binary} add \{dir} \{code}` again",
      ),
    )
  }
  if seen.manifest.modules.contains(capability) {
    return apply(dir, dry_run=false, resolved=[])
  }
  let modules = @project.Module::all().filter(m => {
    m == capability || seen.manifest.modules.contains(m)
  })
  apply(dir, dry_run=false, resolved=[], manifest={
    ..seen.manifest,
    modules: FixedArray::from_array(modules),
  })
}

///|
/// `upgrade`: brings the project at `dir` to this build's files, each
/// written, kept or offered as the plan says; with `dry_run`, only answers
/// the plan. Every file it writes is recorded first, so a failed write puts
/// back all it had written. `manifest`, when given, is written first, in
/// place of the one on disk, and recorded as the files are. `first`, as
/// `new` calls it: once written, `first_commit` makes its first commit.
async fn apply(
  dir : String,
  dry_run~ : Bool,
  resolved~ : Array[String],
  replay~ : Bool = false,
  manifest? : @project.Manifest,
  tool~ : String = @core.binary,
  first~ : Bool = false,
) -> @core.Answer {
  let seen = see(dir, manifest?)
  let mut ledger = seen.ledger
  for path in resolved {
    match ledger.unwrap_or(@project.Ledger::empty()).resolve(seen.files, path) {
      Some(l) => ledger = Some(l)
      None =>
        raise Stop(
          @core.Answer::usage(
            "`--resolved \{path}` names no file \{@core.binary} writes in this project",
            command="upgrade",
          ),
        )
    }
  }
  let (steps, next) = @project.plan(seen.files, ledger, seen.disk)
  let checks = checks(dir, seen.manifest)
  let untranslated = @project.untranslated(
    seen.manifest,
    seen.files,
    steps,
    swift_under(dir, @project.strings_dir(seen.manifest)),
  )
  let undrawn = undrawn(dir, seen.manifest)
  let answer = (dry_run, replayed : @core.Replay?, git : @core.Git?) => {
    @core.Answer::upgraded(
      steps,
      dry_run~,
      checks~,
      manifest=seen.manifest,
      untranslated~,
      undrawn~,
      replay?=replayed,
      git?,
    )
  }
  if dry_run {
    return answer(true, None, None)
  }
  let writes = steps.filter(s => {
    s.action is (Create | Update | Conflict | Retire)
  })
  if writes.is_empty() &&
    manifest is None &&
    ledger == seen.ledger &&
    seen.ledger == Some(next) {
    return answer(false, None, None)
  }
  let start = @async.now()
  let before = if replay {
    Some(replay_scenarios(dir, seen.manifest, "before", tool~))
  } else {
    None
  }
  record(dir, seen.ledger, writes, manifest=manifest is Some(_))
  try {
    if manifest is Some(m) {
      put(at(dir, @project.manifest_path), m.text())
    }
    for path in resolved {
      @fs.remove(at(dir, path + @project.offered_suffix), allow_missing=true)
    }
    for s in writes {
      match (s.action, s.content) {
        (Create | Update, Some(text)) => put(at(dir, s.path), text)
        (Conflict, Some(text)) =>
          put(at(dir, s.path + @project.offered_suffix), text)
        (Retire, _) => {
          @fs.remove(at(dir, s.path))
          prune(dir, parent(s.path))
        }
        _ => ()
      }
    }
    put(at(dir, @project.ledger_path), next.text())
  } catch {
    e => {
      let undone = try {
        let _ = rollback(dir)
        "every file it had written was put back"
      } catch {
        undo =>
          "putting back what it had written failed too: \{undo}; `.tide/rollback/` still holds it"
      }
      raise Stop(
        @core.Answer::refuse(
          WriteFailed,
          "the upgrade could not write: \{e}; \{undone}",
          "make the paths it names writable (a file or directory in the way, permissions, space), then run `\{@core.binary} upgrade \{dir}` again",
        ),
      )
    }
  }
  let git = if first { Some(first_commit(dir)) } else { None }
  guard before is Some(before) else { return answer(false, None, git) }
  let after = replay_scenarios(dir, seen.manifest, "after", written=true, tool~)
  answer(
    false,
    Some({
      scenarios: most_scenarios(after),
      changed: @project.compare_hosts(before, after),
      seconds: ((@async.now() - start) / 100L).to_double() / 10.0,
    }),
    git,
  )
}

///|
/// The most scenarios any one host's replay holds.
fn[H, R] most_scenarios(replays : Array[(H, Array[R])]) -> Int32 {
  replays.fold(init=0, (n, h) => if h.1.length() > n { h.1.length() } else { n })
}

///|
/// Runs `verb` of the host this tide-xcode built, `tool` naming it, on the
/// project at `dir`, `extra` before `--out`: answers the file it wrote, `.build/tide/<name>.json`, its log
/// beside the checks' logs. A run that fails is refused as `failed` says,
/// `failure` naming what it means and what to do, when given.
async fn run_host(
  dir : String,
  m : @project.Manifest,
  verb : String,
  name : String,
  on~ : @design.Platform,
  extra~ : Array[String] = [],
  failure? : (String, String),
  tool~ : String,
) -> String {
  let name = "\{name}-\{on.host().name()}"
  let out = at(dir, "\{@project.check_dir}/\{name}.json")
  let log = at(dir, "\{@project.check_dir}/logs/\{name}.log")
  @fs.remove(out, allow_missing=true)
  let argv = host_command(tool, dir, m, verb, on~, extra=extra + ["--out", out])
  let (seconds, code) = step(argv, log)
  if code != 0 {
    raise Stop(failed(dir, argv, code, seconds, log, failure?))
  }
  out
}

///|
/// Every scenario of the project at `dir` replayed through each host its
/// platforms need, apart, `label` naming the records and logs. `written`
/// says the upgrade is written by then, and how to undo it, should a
/// replay fail.
async fn replay_scenarios(
  dir : String,
  m : @project.Manifest,
  label : String,
  written~ : Bool = false,
  tool~ : String,
) -> Array[(@design.Platform, Array[@project.Replayed])] {
  let failure = if written {
    (
      "the upgrade is written, but its scenarios no longer replay",
      "run `\{@core.binary} upgrade \{dir} --rollback` to undo it, or correct what the log names",
    )
  } else {
    (
      "the scenarios do not replay before the upgrade, so it wrote nothing", "correct what the log names, or upgrade without `--replay`",
    )
  }
  let replays = []
  for host in m.hosts() {
    let out = run_host(
      dir,
      m,
      "replay",
      "replay-\{label}",
      on=host,
      failure~,
      tool~,
    )
    let raw = text(out)
    let replayed = @project.read_replay(
      @hostwire.read(raw, "the replay"),
      on=host,
    ) catch {
      e =>
        raise Stop(
          @core.Answer::refuse(
            BuildFailed,
            "\{failure.0}: \{e.message()}",
            failure.1,
          ),
        )
    }
    replays.push((host, replayed))
  }
  replays
}

///|
/// `measure`: the ADR 0002 budget timed on the project's scenes by each
/// host its platforms need, apart, `samples` of each warm measure; over
/// budget when one is not met on one of them. With one host the report is
/// its own; with several, each host's by its name, and each miss names its
/// host.
async fn measure(dir : String, samples : Int32, tool~ : String) -> @core.Answer {
  let seen = see(dir)
  let reports = []
  for host in seen.manifest.hosts() {
    let out = run_host(
      dir,
      seen.manifest,
      "measure",
      "measure",
      on=host,
      extra=["--samples", samples.to_string()],
      tool~,
    )
    let raw = text(out)
    let measured : @hostwire.Measurement = @hostwire.read(
      raw, "the measurement",
    ) catch {
      e => raise Stop(@core.Answer::input(e))
    }
    reports.push((host.name(), measured))
  }
  let (report, over) = measurement(reports)
  @core.Answer::measured(report, over)
}

///|
/// The report and the misses of the measurements of `reports`, each by its
/// host's name: one host's report is its own; several are keyed by host,
/// and each miss names its host.
fn measurement(
  reports : Array[(String, @hostwire.Measurement)],
) -> (Json, Array[String]) {
  let several = reports.length() > 1
  let over = []
  for report in reports {
    let (host, measured) = report
    for miss in measured.over {
      over.push(if several { "\{host} host: \{miss}" } else { miss })
    }
  }
  match reports {
    [(_, only)] => (ToJson::to_json(only), over)
    _ =>
      (
        Json::object(
          Map::from_array(reports.map(r => (r.0, ToJson::to_json(r.1)))),
        ),
        over,
      )
  }
}

///|
/// Records what undoes the writes `steps` are about to make: the ledger
/// before them, each file they replace or remove, as it is, and each they
/// create, with the digest it will have; with `manifest`, the manifest as
/// it is too.
async fn record(
  dir : String,
  ledger : @project.Ledger?,
  steps : Array[@project.Step],
  manifest~ : Bool,
) -> Unit {
  let root = at(dir, rollback_dir)
  @fs.remove(root, recursive=true, allow_missing=true)
  let created : Array[Json] = []
  let replaced : Array[Json] = []
  let offered : Array[Json] = []
  if manifest {
    replaced.push(Json::string(@project.manifest_path))
    let text = existing(at(dir, @project.manifest_path)).unwrap_or("")
    put(at(root, "files/\{@project.manifest_path}"), text)
  }
  for s in steps {
    match (s.action, s.content) {
      (Create, Some(text)) =>
        created.push({
          "path": Json::string(s.path),
          "digest": Json::string(@project.digest(text)),
        })
      (Update | Retire, _) => {
        replaced.push(Json::string(s.path))
        let text = existing(at(dir, s.path)).unwrap_or("")
        put(at(root, "files/\{s.path}"), text)
      }
      (Conflict, _) =>
        offered.push(Json::string(s.path + @project.offered_suffix))
      _ => ()
    }
  }
  let run : Json = {
    "kind": Json::string(rollback_kind),
    "version": Json::number(1),
    "ledger": match ledger {
      Some(l) => ToJson::to_json(l)
      None => Json::null()
    },
    "created": Json::array(created),
    "replaced": Json::array(replaced),
    "offered": Json::array(offered),
  }
  put(at(root, "run.json"), run.stringify(indent=2) + "\n")
}

///|
/// `upgrade --rollback`: puts the project back as it was before the last
/// upgrade that wrote anything. A file that upgrade created and that was
/// edited since is kept.
async fn rollback(dir : String) -> @core.Answer {
  let root = at(dir, rollback_dir)
  let run_path = at(root, "run.json")
  if !@fs.exists(run_path) {
    raise Stop(
      @core.Answer::refuse(
        NoRollback,
        "`\{dir}` holds no `\{rollback_dir}/run.json`: there is no upgrade to undo",
        "nothing to do: `\{@core.binary} inspect \{dir}` answers where the project stands",
      ),
    )
  }
  let (created, replaced, offered, ledger) = read(
    run_path,
    "the rollback record",
    json => {
      let o = @input.Obj::stamped(
        json,
        "the rollback record",
        rollback_kind,
        1,
        ["ledger", "created", "replaced", "offered"],
      )
      let created = o
        .items("created")
        .map(item => {
          let c = @input.Obj::new(item, "the rollback record's created", [
            "path", "digest",
          ])
          (c.string("path"), c.string("digest"))
        })
      let ledger = match o.get("ledger") {
        Some(json) => Some(@project.Ledger::read(json))
        None => None
      }
      (created, o.strings("replaced"), o.strings("offered"), ledger)
    },
  )
  let restored = []
  let removed = []
  let kept = []
  for entry in created {
    let (path, digest) = entry
    match existing(at(dir, path)) {
      Some(text) if @project.digest(text) == digest => {
        @fs.remove(at(dir, path))
        removed.push(path)
      }
      Some(_) => kept.push(path)
      None => ()
    }
  }
  for path in replaced {
    let text = existing(at(root, "files/\{path}")).unwrap_or("")
    // A file the upgrade never came to write is left untouched: it may be
    // the very one that refused the write.
    if existing(at(dir, path)) != Some(text) {
      put(at(dir, path), text)
      restored.push(path)
    }
  }
  for path in offered {
    if @fs.exists(at(dir, path)) {
      @fs.remove(at(dir, path))
      removed.push(path)
    }
  }
  match ledger {
    Some(l) =>
      if existing(at(dir, @project.ledger_path)) != Some(l.text()) {
        put(at(dir, @project.ledger_path), l.text())
      }
    None => @fs.remove(at(dir, @project.ledger_path), allow_missing=true)
  }
  @fs.remove(root, recursive=true, allow_missing=true)
  RolledBack(
    restored=FixedArray::from_array(restored),
    removed=FixedArray::from_array(removed),
    kept=FixedArray::from_array(kept),
  )
}

///|
/// `version`: the manifest's next build, its app version raised as `bump`
/// says or set `to`, written and upgraded as one upgrade, which
/// `upgrade --rollback` undoes whole.
async fn version(
  dir : String,
  bump~ : @project.Bump?,
  to~ : String?,
  dry_run~ : Bool,
  replay~ : Bool,
  tool~ : String,
) -> @core.Answer {
  let now = see(dir).manifest
  match now.next(bump~, to~) {
    Ok(next) => apply(dir, dry_run~, resolved=[], replay~, manifest=next, tool~)
    Err(problem) => raise Stop(@core.Answer::bad_project([problem]))
  }
}

///|
/// Removes the directory `path` of the project at `dir`, and each above it
/// in the project, while it is empty: what retiring its last file leaves.
async fn prune(dir : String, path : String) -> Unit {
  let mut path = path
  while path != "" && @fs.readdir(at(dir, path), include_hidden=true).is_empty() {
    @fs.remove(at(dir, path))
    path = parent(path)
  }
}

///|
/// What `@project.behind` says of the project at `dir` as `see` read it:
/// None while an upgrade would write nothing.
fn behind_seen(dir : String, seen : Seen) -> String? {
  let (steps, _) = @project.plan(seen.files, seen.ledger, seen.disk)
  @project.behind(steps, dir, @core.binary)
}

///|
/// The same, of the project whose design system file `system` is, as
/// `review request` names it: None when it is no project's, or the project
/// does not read (`check` and `evidence` refuse that).
async fn behind_system(system : String) -> String? {
  guard system.strip_suffix(@project.design_system_path) is Some(prefix) else {
    return None
  }
  let dir = match prefix.strip_suffix("/") {
    _ if prefix == "" => "."
    Some("") => "/"
    Some(d) => d.to_owned()
    None => return None
  }
  guard @fs.exists(at(dir, @project.manifest_path)) else { return None }
  behind_seen(dir, see(dir)) catch {
    _ => None
  }
}
