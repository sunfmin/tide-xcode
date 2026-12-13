///|
/// `evidence`: draws every scenario of the project at `dir` in every variant
/// its design system requires, each on its own platform's host (ADR 0016),
/// and writes the evidence `review request` reads, at the revision of the
/// project's sources the hosts drew.
async fn evidence(dir : String, tool~ : String) -> @core.Answer {
  // Absolute: the iOS host's app, which `open` starts elsewhere, finds
  // nothing at a path relative to this process's directory.
  let here = @env.current_dir().unwrap_or(".")
  let dir = if dir.has_prefix("/") {
    dir
  } else if dir == "." {
    here
  } else {
    "\{here}/\{dir}"
  }
  let m = see(dir).manifest
  let system = design_system(at(dir, @project.design_system_path))
  let variants = @project.evidence_variants(m, system).filter(v => {
    v.display.platform.unavailable() == ""
  })
  let out = at(dir, @project.evidence_dir)
  let work = at(dir, @project.check_dir)
  @fs.remove(out, recursive=true, allow_missing=true)
  let revision = source_revision(dir)
  let ran : Array[@core.Ran] = []
  let manifests : Array[@hostwire.CapturesManifest] = []
  let failing : Array[String] = []
  for host in m.hosts() {
    let mine = variants.filter(v => v.display.platform.host() == host)
    if mine.is_empty() {
      continue
    }
    let name = host.name()
    let variants_path = "\{out}/\{name}.variants.json"
    put(variants_path, ToJson::to_json(mine.map(v => v.to_host())).stringify())
    // The host this tide-xcode built (ADR 0019) draws them.
    let argv = host_command(tool, dir, m, "captures", on=host, extra=[
      "--variants",
      variants_path,
      "--out",
      "\{out}/\{name}",
      "--scratch-path",
      "\{work}/scenes/evidence",
    ])
    let log = "\{work}/logs/evidence-\{name}.log"
    let (seconds, code) = step(argv, log)
    ran.push({ command: argv.join(" "), seconds, log, })
    if code != 0 {
      raise Stop(
        failed(
          dir,
          argv,
          code,
          seconds,
          log,
          failure=(
            "the \{name} host captured nothing",
            "correct what the log names, then run it again",
          ),
        ),
      )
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
  let json = @project.evidence(revision, manifests, variants) catch {
    e => raise Stop(@core.Answer::input(e))
  }
  // What it writes reads as `review request` reads it.
  let written = @review.Evidence::read(json, "the evidence") catch {
    e => raise Stop(@core.Answer::input(e))
  }
  let path = "\{out}/evidence.json"
  put(path, json.stringify(indent=2))
  Captured(
    evidence=path,
    revision~,
    captures=written.captures().length(),
    failing=FixedArray::from_array(failing),
    steps=FixedArray::from_array(ran),
  )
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
