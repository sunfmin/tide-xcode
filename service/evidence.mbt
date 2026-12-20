///|
/// `evidence`: draws every scenario of the project at `dir` in every variant
/// its design system requires, each on its own platform's host (ADR 0016),
/// and writes the evidence `review request` reads, at the revision of the
/// project's sources the hosts drew. A host that captures nothing costs
/// only its own platforms, named failed in the evidence; refused only when
/// no host drew. The evidence before it is set aside while it draws and is
/// kept whole when it is refused; when it is not, each failed host's last
/// completed captures are kept apart (`keep_earlier`): a run that draws
/// nothing destroys nothing. The evidence before it, when a `review check`
/// passed on it, is kept whole in `reviewed_evidence_dir`, the base `review
/// --base last` reads.
///
/// With `platforms` named, only those are drawn. When that leaves out one the
/// project targets, the evidence is partial: it names each left out, and goes
/// to a directory of its own, the last whole evidence untouched.
async fn evidence(
  dir : String,
  platforms : FixedArray[@design.Platform],
  tool~ : String,
) -> @core.Answer {
  let left_out : FixedArray[@design.Platform] = if platforms.length() == 0 {
    []
  } else {
    left_out(see(dir).manifest, platforms)
  }
  let out = at(
    dir,
    if left_out.length() == 0 {
      @project.evidence_dir
    } else {
      @project.partial_evidence_dir
    },
  )
  let kept = "\{out}.kept"
  // A run that stopped part-way left the last good evidence aside.
  if @fs.exists(kept) {
    @fs.remove(out, recursive=true, allow_missing=true)
    @fs.rename(kept, out)
  }
  if @fs.exists(out) {
    @fs.rename(out, kept)
  }
  let drawing = try {
    let m = see(dir).manifest
    let variants = matrix(dir, m).filter(v => !left_out.contains(v.0.platform))
    draw(dir, tool~, out, variants, left_out~)
  } catch {
    e => {
      @fs.remove(out, recursive=true, allow_missing=true)
      if !@fs.exists(kept) {
        raise e
      }
      @fs.rename(kept, out)
      let previous = "\{out}/evidence.json"
      guard e is Stop(refused) else { raise e }
      let evidence = @review.Evidence::read(
        @json.parse(text(previous)),
        previous,
        at=out,
      ) catch {
        _ => raise e
      }
      raise Stop(
        refused.keeping(out, evidence.revision(), @fs.mtime(previous).sec()),
      )
    }
  }
  // The evidence a `review check` passed on is kept whole, as `--base last`.
  let marked = @fs.exists("\{kept}/\{@project.reviewed_mark}")
  keep_earlier(kept, "\{out}.earlier", drawing.failed_hosts, copy=marked)
  if marked {
    let reviewed = at(dir, @project.reviewed_evidence_dir)
    @fs.remove(reviewed, recursive=true, allow_missing=true)
    @fs.rename(kept, reviewed)
  } else {
    @fs.remove(kept, recursive=true, allow_missing=true)
  }
  let { path, evidence, failing, steps, .. } = drawing
  Captured(
    evidence=path,
    revision=evidence.revision(),
    captures=evidence.captures().length(),
    failing~,
    beyond=FixedArray::from_array(evidence.beyond()),
    mapless=FixedArray::from_array(evidence.mapless()),
    shared=FixedArray::from_array(evidence.shared()),
    uncovered=FixedArray::from_array(evidence.uncovered()),
    failed=evidence.failed,
    left_out~,
    steps~,
  )
}

///|
/// `evidence --scenario --variant`: draws `scenarios` in `variants` alone,
/// each variant as a capture's id writes it and every one where none is
/// named, of `platforms` alone when any is, into `draft_evidence_dir`, in
/// place of the last draft; answers what the rules find on it. Its file is
/// of a kind no review reads. `coverage` asks for the variants left out, so
/// it is not judged.
async fn draft(
  dir : String,
  platforms : FixedArray[@design.Platform],
  scenarios : Array[String],
  variants : Array[String],
  tool~ : String,
) -> @core.Answer {
  let m = see(dir).manifest
  // Refuses a platform the project does not target.
  left_out(m, platforms) |> ignore
  let all = matrix(dir, m).filter(v => {
    platforms.length() == 0 || platforms.contains(v.0.platform)
  })
  let label = (v : (@project.Display, @hostwire.Variant)) => {
    @project.evidence_variant(v.0, v.1).label()
  }
  let labels = all.map(label)
  if variants.iter().find_first(v => !labels.contains(v)) is Some(v) {
    raise Stop(
      @core.Answer::usage(
        "`evidence --variant \{v}`: the project is captured in no such variant; it is in \{labels.join(" ")}",
        command="evidence",
      ),
    )
  }
  let out = at(dir, @project.draft_evidence_dir)
  @fs.remove(out, recursive=true, allow_missing=true)
  let { path, evidence, failing, steps, .. } = draw(
    dir,
    tool~,
    out,
    all.filter(v => variants.is_empty() || variants.contains(label(v))),
    scenarios~,
    kind=@review.draft_kind,
  )
  let system = at(dir, @project.design_system_path)
  let reference = design_plan(system).bind(@review.Reference::read)
  // None in scope: `coverage` judges the screens of those that are.
  let findings = @review.run(
    read_off(evidence).captures(),
    [],
    design_system(system),
    starter=@project.starter_sentences(),
    reference?,
  )
  Drafted(
    evidence=path,
    revision=evidence.revision(),
    captures=evidence.captures().length(),
    findings=FixedArray::from_array(findings),
    failing~,
    uncovered=FixedArray::from_array(evidence.uncovered()),
    failed=evidence.failed,
    steps~,
  )
}

///|
/// The platforms `m` targets that `platforms` does not name. Refused when
/// `platforms` names one `m` does not target.
fn left_out(
  m : @project.Manifest,
  platforms : FixedArray[@design.Platform],
) -> FixedArray[@design.Platform] raise Stop {
  if platforms.iter().find_first(p => !m.platforms.contains(p)) is Some(p) {
    raise Stop(
      @core.Answer::usage(
        "`evidence --platform \{p.name()}`: the project targets \{m.platforms.iter().map(t => t.name()).join(", ")} alone",
        command="evidence",
      ),
    )
  }
  FixedArray::from_iter(m.platforms.iter().filter(p => !platforms.contains(p)))
}

///|
/// Makes `earlier` hold, for each of `failed_hosts` alone, the directory of
/// the last run the host completed: the one in `kept`, the evidence before
/// this one, when it has the manifest a host writes last, naming its
/// revision; else the one `earlier` has already. It is never in the new
/// evidence's directory, whose pictures are all of its own revision. Moved
/// out of `kept`, or with `copy`, copied, `kept` staying whole.
async fn keep_earlier(
  kept : String,
  earlier : String,
  failed_hosts : Array[String],
  copy~ : Bool = false,
) -> Unit {
  if @fs.exists(earlier) {
    for name in @fs.readdir(earlier) {
      if !failed_hosts.contains(name) {
        @fs.remove("\{earlier}/\{name}", recursive=true)
      }
    }
  }
  for name in failed_hosts {
    if @fs.exists("\{kept}/\{name}/manifest.json") {
      @fs.remove("\{earlier}/\{name}", recursive=true, allow_missing=true)
      @fs.mkdir(earlier, recursive=true, allow_existing=true)
      if copy {
        @process.run("cp", ["-R", "\{kept}/\{name}", "\{earlier}/\{name}"])
        |> ignore
      } else {
        @fs.rename("\{kept}/\{name}", "\{earlier}/\{name}")
      }
    }
  }
}

///|
/// Every variant the project at `dir`, of manifest `m`, is captured in by a
/// host there is here, as its design system requires, with its display.
async fn matrix(
  dir : String,
  m : @project.Manifest,
) -> Array[(@project.Display, @hostwire.Variant)] {
  let system = design_system(at(dir, @project.design_system_path))
  @project.evidence_variants(m, system).filter(v => {
    v.0.platform.unavailable() == ""
  })
}

///|
/// What the hosts drew: the file it is written in, as read back, the
/// scenarios whose expectations did not hold, the hosts that captured
/// nothing, and each host run.
priv struct Drawing {
  path : String
  evidence : @review.Evidence
  failing : FixedArray[String]
  failed_hosts : Array[String]
  steps : FixedArray[@core.Ran]
}

///|
/// `evidence`'s drawing into `out`, empty, of `variants` alone, on the hosts
/// of their platforms, and of `scenarios` alone when any is named; its file,
/// of `kind`, names the platforms `left_out`.
async fn draw(
  dir : String,
  tool~ : String,
  out : String,
  variants : Array[(@project.Display, @hostwire.Variant)],
  scenarios~ : Array[String] = [],
  left_out~ : FixedArray[@design.Platform] = [],
  kind~ : String = @review.evidence_kind,
) -> Drawing {
  let seen = see(dir)
  if behind_seen(dir, seen) is Some(behind) {
    say("evidence: \{behind}")
  }
  // The project as if it had the platforms drawn alone: a host starts
  // nothing for another, such as an iPhone simulator for an iPad's variant.
  let m = {
    ..seen.manifest,
    platforms: FixedArray::from_iter(
      seen.manifest.platforms
      .iter()
      .filter(p => variants.iter().any(v => v.0.platform == p)),
    ),
  }
  let work = at(dir, @project.check_dir)
  let revision = source_revision(dir)
  let ran : Array[@core.Ran] = []
  let manifests : Array[@hostwire.CapturesManifest] = []
  let failing : Array[String] = []
  let lost : Array[@review.Failed] = []
  let failed_hosts : Array[String] = []
  let mut first : @core.Answer? = None
  for host in m.hosts() {
    let mine = variants.filter(v => v.0.platform.host() == host)
    let name = host.name()
    let variants_path = "\{out}/\{name}.variants.json"
    put(variants_path, ToJson::to_json(mine.map(v => v.1)).stringify())
    // The host this tide-xcode built (ADR 0019) draws them.
    let argv = host_command(
      tool,
      dir,
      m,
      "captures",
      on=host,
      extra=[
        "--variants",
        variants_path,
        "--out",
        "\{out}/\{name}",
        "--scratch-path",
        "\{work}/scenes/evidence",
        ..scenarios.iter().flat_map(s => ["--scenario", s].iter()).collect(),
      ],
    )
    let log = "\{work}/logs/evidence-\{name}.log"
    let (seconds, code, phases) = told(argv, log, name)
    ran.push({ command: argv.join(" "), seconds, log, phases: Some(phases), })
    if code != 0 {
      // A host that drew nothing costs only its own platforms: the others'
      // captures are kept, and these are named failed with the cause.
      let refused = failed(
        dir,
        argv,
        code,
        seconds,
        log,
        failure=(
          "the \{name} host captured nothing",
          "correct what the log names, then run it again",
        ),
      )
      guard refused is Refused(error=why, ..) else { raise Stop(refused) }
      for p in @design.Platform::all() {
        if mine.iter().any(v => v.0.platform == p) {
          lost.push({ platform: p, host: name, why, })
        }
      }
      failed_hosts.push(name)
      first = Some(first.unwrap_or(refused))
      continue
    }
    let raw = text("\{out}/\{name}/manifest.json")
    let manifest : @hostwire.CapturesManifest = @hostwire.read(
      raw,
      "the \{name} host's captures manifest",
    ) catch {
      e => raise Stop(@core.Answer::input(e))
    }
    if manifest.revision != revision {
      raise Stop(
        @core.Answer::refuse(
          StaleEvidence,
          "the \{name} host drew revision `\{manifest.revision}` of the sources, which are now at `\{revision}`: they changed while it drew",
          "leave the sources as they are while `\{@core.binary} evidence` runs, then run it again",
        ),
      )
    }
    for scenario, _ in manifest.failing {
      if !failing.contains(scenario) {
        failing.push(scenario)
      }
    }
    manifests.push(manifest)
  }
  // No host drew anything: there is no evidence to write.
  if manifests.is_empty() && first is Some(refused) {
    raise Stop(refused)
  }
  let strings = strings(dir, m)
  let json = @project.evidence(
    revision,
    manifests,
    variants,
    strings~,
    failed=lost,
    left_out~,
    under=out,
  ) catch {
    e => raise Stop(@core.Answer::input(e))
  }
  // What it writes reads as `review request` reads it.
  let written = @review.Evidence::read(json, "the evidence", at=out) catch {
    e => raise Stop(@core.Answer::input(e))
  }
  if json is Object(file) {
    file["kind"] = Json::string(kind)
  }
  let path = "\{out}/evidence.json"
  put(path, json.stringify(indent=2))
  {
    path,
    evidence: written,
    failing: FixedArray::from_array(failing),
    failed_hosts,
    steps: FixedArray::from_array(ran),
  }
}

///|
/// Runs `argv`, the drawing of the host `name`, as `step` does, telling
/// `tell` what its log marks as it goes; answers its seconds by phase too.
async fn told(
  argv : Array[String],
  log : String,
  name : String,
  tell~ : async (String) -> Unit = say,
) -> (Double, Int32, @project.Phases) {
  // The last run's marks are not this one's.
  put(log, "")
  let telling = @hostwire.Telling::new("evidence: \{name}")
  let mut heard = 0
  let hear = async fn() -> Array[@hostwire.Mark] {
    let marks = @hostwire.marks(@utf8.decode_lossy(@fs.read_binary(log)))
    for mark in marks[heard:] {
      for line in telling.hear(mark) {
        tell(line)
      }
    }
    heard = marks.length()
    marks
  }
  let mut ran = (0.0, 0)
  @async.with_task_group(group => {
    let mut running = true
    group.spawn_bg(() => {
      while running {
        hear() |> ignore
        @async.sleep(250)
      }
    })
    ran = step(argv, log)
    running = false
  })
  let (seconds, code) = ran
  let marks = hear()
  for line in telling.end(seconds, failed=code != 0) {
    tell(line)
  }
  (seconds, code, @project.Phases::of(marks, seconds))
}

///|
/// What `doctor` finds of the reviewer `review run` starts: none named, or
/// a program it cannot start (ADR 0008).
async fn reviewer_findings() -> Array[@core.Finding] {
  let fix = "set \{@core.reviewer_variable} to a program that reads a review request on stdin and answers its verdict on stdout, an agent started fresh for each request (`\{@core.binary} help design`); until one is set, `review run` answers `reviewer_unavailable` and every UI change stays blocked"
  guard @env.get_env_var(@core.reviewer_variable) is Some(reviewer) &&
    reviewer != "" else {
    return [
      { finding: "no reviewer: \{@core.reviewer_variable} is not set", fix, },
    ]
  }
  if startable(reviewer) {
    return []
  }
  [
    {
      finding: "the reviewer `\{reviewer}` \{@core.reviewer_variable} names is no program this user can run",
      fix,
    },
  ]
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

///|
/// What `doctor` finds of the console session the iOS host's app is shown
/// in, as `ioreg` reads it: none of this user on the console, where the app
/// gets no window and writes nothing until a watchdog ends it. A locked one
/// shows it (ADR 0022). Nothing where `ioreg` is not: off a Mac.
async fn console_findings() -> Array[@core.Finding] {
  let read = (program : String, args : Array[String]) => {
    let ran = @process.run(program, args, stdout=Collect, stderr=Collect, accepted_exit_code=_ => {
      true
    })
    guard ran.exit_code == 0 else { None }
    Some(ran.stdout_text())
  }
  let ioreg = read("/usr/sbin/ioreg", ["-n", "Root", "-d1"]) catch { _ => None }
  let uid = read("/usr/bin/id", ["-u"]) catch { _ => None }
  guard ioreg is Some(ioreg) && uid is Some(uid) else { return [] }
  console_session(ioreg, uid.trim().to_owned())
}

///|
/// The same, of `ioreg -n Root -d1`'s text and this user's id `uid`: its
/// `IOConsoleUsers`, one `{…}` a session, each key `"name"=value`.
fn console_session(ioreg : String, uid : String) -> Array[@core.Finding] {
  let users = match ioreg.find("\"IOConsoleUsers\" = (") {
    Some(at) => ioreg.clamped_view(start=at).split("\n").next().unwrap_or("")
    None => ""
  }
  let mine = users
    .split("}")
    .find_first(s => {
      s.contains("\"kCGSSessionUserIDKey\"=\{uid},") ||
      s.has_suffix("\"kCGSSessionUserIDKey\"=\{uid}")
    })
  if mine is Some(s) && s.contains("\"kCGSSessionOnConsoleKey\"=Yes") {
    return []
  }
  [
    {
      finding: "this user has no session on this Mac's console: the iOS host's app gets no window, and `evidence`, `measure` and `release screenshots` on iOS or iPadOS refuse",
      fix: "log in at the console as this user (not only over SSH or behind another user's session); the session may be locked",
    },
  ]
}
