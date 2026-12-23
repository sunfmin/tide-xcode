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
  let manifest = see(dir).manifest
  let left_out = left_out(manifest, platforms)
  refuse_unjudged(dir, manifest, [])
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
    let seen = see(dir)
    draw(
      dir,
      seen,
      tool~,
      out,
      matrix(dir, seen.manifest, left_out~),
      left_out~,
    )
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
    // Every capture in scope, as on a first review.
    findings=found(dir, evidence, evidence.captures().map(c => c.id())),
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
  let seen = see(dir)
  let all = matrix(
    dir,
    seen.manifest,
    left_out=left_out(seen.manifest, platforms),
  )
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
  refuse_unjudged(dir, seen.manifest, scenarios)
  let out = at(dir, @project.draft_evidence_dir)
  @fs.remove(out, recursive=true, allow_missing=true)
  let { path, evidence, failing, steps, .. } = draw(
    dir,
    seen,
    tool~,
    out,
    all.filter(v => variants.is_empty() || variants.contains(label(v))),
    scenarios~,
    kind=@review.draft_kind,
  )
  Drafted(
    evidence=path,
    revision=evidence.revision(),
    captures=evidence.captures().length(),
    // None in scope: `coverage` judges the screens of those that are.
    findings=found(dir, evidence, []),
    failing~,
    uncovered=FixedArray::from_array(evidence.uncovered()),
    failed=evidence.failed,
    steps~,
  )
}

///|
/// What the rules find on `evidence`, just drawn of the project at `dir`,
/// against its design system and plan; `coverage` judges the screens of the
/// captures `scoped` names.
async fn found(
  dir : String,
  evidence : @review.Evidence,
  scoped : Array[String],
) -> FixedArray[@review.Found] {
  let system = at(dir, @project.design_system_path)
  let reference = design_plan(system).bind(@review.Reference::read)
  FixedArray::from_array(
    @review.run(
      read_off(evidence).captures(),
      scoped,
      design_system(system),
      starter=@project.starter_sentences(),
      reference?,
    ),
  )
}

///|
/// Refuses to draw a built screen, one of `scenarios` or, with none named,
/// every one, while the project's concepts are sketched and none has won.
async fn refuse_unjudged(
  dir : String,
  m : @project.Manifest,
  scenarios : Array[String],
) -> Unit {
  let sources = swift_under(dir, @project.strings_dir(m))
  if @project.unjudged_screens(sources, scenarios) is Some(problem) {
    raise Stop(
      @core.Answer::bad_project(
        [problem],
        fix="draw the `sketch-<letter>` scenarios alone until the judges have answered, then delete the sketches' views, scenarios and switch and draw the winner's screens (`tide-xcode help concepts`)",
      ),
    )
  }
}

///|
/// The platforms `m` targets that `platforms` does not name, none when it
/// names none. Refused when it names one `m` does not target.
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
  if platforms.length() == 0 {
    return []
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
/// host there is here, as its design system requires, with its display, but
/// those of the platforms `left_out`.
async fn matrix(
  dir : String,
  m : @project.Manifest,
  left_out~ : FixedArray[@design.Platform] = [],
) -> Array[(@project.Display, @hostwire.Variant)] {
  let system = design_system(at(dir, @project.design_system_path))
  @project.evidence_variants(m, system).filter(v => {
    v.0.platform.unavailable() == "" && !left_out.contains(v.0.platform)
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
/// One run, by `argv`, of the host of `display`, on its variants.
priv struct Run {
  display : @project.Display
  argv : Array[String]
  code : Int32
  ran : @core.Ran
}

///|
/// `variants` by the display each is drawn on, in their order.
fn by_display(
  variants : Array[(@project.Display, @hostwire.Variant)],
) -> Array[Array[(@project.Display, @hostwire.Variant)]] {
  let found : Map[String, Array[(@project.Display, @hostwire.Variant)]] = Map([])
  for v in variants {
    found.get_or_init(v.0.id, () => []).push(v)
  }
  found.values().collect()
}

///|
/// `evidence`'s drawing into `out`, empty, of `variants` alone, on the hosts
/// of their platforms, and of `scenarios` alone when any is named; its file,
/// of `kind`, names the platforms `left_out`.
async fn draw(
  dir : String,
  seen : Seen,
  tool~ : String,
  out : String,
  variants : Array[(@project.Display, @hostwire.Variant)],
  scenarios~ : Array[String] = [],
  left_out~ : FixedArray[@design.Platform] = [],
  kind~ : String = @review.evidence_kind,
) -> Drawing {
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
  let manifests : Array[@hostwire.CapturesManifest] = []
  let failing : Array[String] = []
  let lost : Array[@review.Failed] = []
  let failed_hosts : Array[String] = []
  let mut first : @core.Answer? = None
  // One after another: the first may build the host itself.
  let asked = []
  for mine in by_display(variants) {
    let display = mine[0].0
    let host = display.platform.host()
    let variants_path = "\{out}/\{display.id}.variants.json"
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
        "\{out}/\{host.name()}/\{display.id}",
        "--scratch-path",
        at(dir, "\{@project.scenes_dir}/evidence"),
        ..scenarios.iter().flat_map(s => ["--scenario", s].iter()).collect(),
      ],
    )
    asked.push(async fn() -> Run {
      let log = "\{work}/logs/evidence-\{display.id}.log"
      let (seconds, code, phases) = told(argv, log, display.id)
      let ran : @core.Ran = {
        command: argv.join(" "),
        seconds,
        log,
        phases: Some(phases),
      }
      { display, argv, code, ran, }
    })
  }
  // All at once, each on a lease of its own that it waits for holding none
  // (ADR 0109).
  let runs = @async.all(asked)
  for host in m.hosts() {
    let mine = runs.filter(r => r.display.platform.host() == host)
    let name = host.name()
    if mine.iter().find_first(r => r.code != 0) is Some(run) {
      // A host that failed on a display costs only its own platforms: the
      // others' captures are kept, and these are named failed with the cause.
      let refused = failed(
        dir,
        run.argv,
        run.code,
        run.ran.seconds,
        run.ran.log,
        failure=(
          "the \{name} host captured nothing",
          "correct what the log names, then run it again",
        ),
      )
      guard refused is Refused(error=why, ..) else { raise Stop(refused) }
      for p in @design.Platform::all() {
        if mine.iter().any(r => r.display.platform == p) {
          lost.push({ platform: p, host: name, why, })
        }
      }
      failed_hosts.push(name)
      first = Some(first.unwrap_or(refused))
      continue
    }
    let drawn : Array[@hostwire.CapturesManifest] = []
    for r in mine {
      let raw = text("\{out}/\{name}/\{r.display.id}/manifest.json")
      drawn.push(@hostwire.read(raw, "the \{name} host's captures manifest")) catch {
        e => raise Stop(@core.Answer::input(e))
      }
    }
    if drawn.iter().find_first(d => d.revision != revision) is Some(stale) {
      raise Stop(
        @core.Answer::refuse(
          StaleEvidence,
          "the \{name} host drew revision `\{stale.revision}` of the sources, which are now at `\{revision}`: they changed while it drew",
          "leave the sources as they are while `\{@core.binary} evidence` runs, then run it again",
        ),
      )
    }
    let manifest = @hostwire.CapturesManifest::joined(drawn)
    // Written last: the host completed (`keep_earlier`).
    put(
      "\{out}/\{name}/manifest.json",
      ToJson::to_json(manifest).stringify(indent=2),
    )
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
    steps: FixedArray::from_iter(runs.iter().map(r => r.ran)),
  }
}

///|
/// Runs `argv`, a host's drawing on the display `name`, as `step` does, telling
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
