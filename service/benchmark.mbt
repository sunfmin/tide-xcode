// The benchmark's effects (bench/README.md): its apps measured with a
// tide-xcode build, the record read and written; cmd/benchmark parses its
// arguments, and the pure bench package judges the rows.

///|
/// The record's directory unless `--record` names one.
fn default_record() -> String {
  let env = @env.get_env_vars()
  let state = match env.get("XDG_STATE_HOME") {
    Some(s) if s != "" => s
    _ => "\{env.get("HOME").unwrap_or("/tmp")}/.local/state"
  }
  "\{state}/tide-xcode/bench"
}

///|
/// The record at `dir`, empty when none was written.
async fn read_record(dir : String) -> @bench.Record {
  let path = "\{dir}/record.json"
  guard @fs.exists(path) else { { rows: [], } }
  @json.from_json(@json.parse(@fs.read_text(path)))
}

///|
/// Writes `text` at `path` whole: into a file beside it of this process's
/// own, then renamed.
async fn put_whole(path : String, text : String) -> Unit {
  let partial = "\{path}.\{getpid()}.new"
  @fs.write_text(partial, text, create_mode=CreateOrTruncate)
  @fs.rename(partial, path, replace=true)
}

///|
/// The JSON `path` holds, `null` when it holds none.
async fn json_at(path : String) -> Json {
  @json.parse(@fs.read_text(path)) catch {
    _ => Json::null()
  }
}

///|
/// Runs `program` with `args`, its stdout into `out` and its stderr into
/// `out`'s `.log`; answers the seconds it took.
async fn timed(
  program : String,
  args : Array[String],
  out : String,
  env~ : Map[String, String] = {},
) -> Double {
  let start = @env.now()
  @process.run(
    program,
    args,
    extra_env=env,
    stdin=Empty,
    stdout=ToFile(out),
    stderr=ToFile("\{out}.log"),
    accepted_exit_code=_ => true,
  )
  |> ignore
  (@env.now() - start).to_double() / 1000.0
}

///|
/// What `program args` printed on stdout, trimmed.
async fn output(program : String, args : Array[String]) -> String {
  @process.run(program, args, stdout=Collect, stderr=Discard)
  .stdout_text()
  .trim()
  .to_owned()
}

///|
/// Each capture of the evidence at `path`, as `review` reads it: its id,
/// digest and image, a relative one read against `path`'s directory. None
/// when it does not read.
async fn captures(path : String) -> Array[(String, String, String)] {
  let evidence = @review.Evidence::read(json_at(path), path, at=parent(path)) catch {
    _ => return []
  }
  evidence
  .captures()
  .filter_map(c => c.image.map(image => (c.id(), c.digest, image)))
}

///|
/// Each capture's share of pixels changed against the same capture of the
/// version before, kept under `kept`; then keeps this version's there in
/// its place: `index.json` maps each id to its digest and image file.
async fn pixels(
  evidence : String,
  kept : String,
  fixtures : String,
) -> Map[String, Double] {
  let before : Map[String, (String, String)] = Map([])
  if json_at("\{kept}/index.json") is Object(index) {
    for id, entry in index {
      if entry is { "digest": String(d), "file": String(f), .. } {
        before[id] = (d, "\{kept}/\{f}")
      }
    }
  }
  let now = captures(evidence)
  let result = Map([])
  let pairs = []
  for capture in now {
    let (id, digest, image) = capture
    match before.get(id) {
      Some((d, _)) if d == digest => result[id] = 0.0
      Some((_, file)) => pairs.push((id, file, image))
      None => ()
    }
  }
  if pairs.length() > 0 {
    let input = "\{kept}.pairs"
    @fs.write_text(
      input,
      pairs.map(p => "\{p.1}\t\{p.2}\n").join(""),
      create_mode=CreateOrTruncate,
    )
    let answers = @process.run(
        "swift",
        ["\{fixtures}/pixels.swift"],
        stdin=FromFile(input),
        stdout=Collect,
        stderr=Discard,
      )
      .stdout_text()
      .split("\n")
      .map(s => s.to_owned())
      .collect()
    for i, pair in pairs {
      result[pair.0] = @string.parse_double(answers.get(i).unwrap_or("-1")) catch {
        _ => -1.0
      }
    }
    @fs.remove(input, allow_missing=true)
  }
  let fresh = "\{kept}.new"
  @fs.remove(fresh, recursive=true, allow_missing=true)
  @fs.mkdir(fresh, recursive=true)
  let index : Map[String, Json] = Map([])
  for i, capture in now {
    let (id, digest, image) = capture
    let file = "\{i}.png"
    @fs.write_binary("\{fresh}/\{file}", @fs.read_binary(image))
    index[id] = { "digest": Json::string(digest), "file": Json::string(file) }
  }
  @fs.write_text("\{fresh}/index.json", Json::object(index).stringify())
  @fs.remove(kept, recursive=true, allow_missing=true)
  @fs.rename(fresh, kept)
  result
}

///|
/// The keys of the findings a fixture's judgements at `path` hold true:
/// `{"findings": [{"key", "true", "why"}]}`.
async fn truths(path : String) -> Array[String] {
  guard json_at(path) is Object(o) && o.get("findings") is Some(Array(all)) else {
    return []
  }
  all.filter_map(f => {
    match f {
      { "key": String(key), "true": True, .. } => Some(key)
      _ => None
    }
  })
}

///|
/// Measures `project`, the fixture `<fixtures>/<project>`, with `tool`, in
/// a fresh copy under `<record>/work/`: the host built for each platform,
/// then `upgrade`, `check`, `evidence`, and the review with the fixture's
/// reviewer and explanations, each timed; its pixels left to `run`.
async fn measure_app(
  project : String,
  tool : String,
  version : String,
  commit : String,
  fixtures : String,
  record : String,
) -> @bench.Row {
  let fixture = "\{fixtures}/\{project}"
  let work = "\{record}/work/\{project}"
  let dir = "\{work}/app"
  let out = "\{work}/out"
  @fs.remove(work, recursive=true, allow_missing=true)
  @fs.mkdir(out, recursive=true)
  @process.run("cp", ["-R", "\{fixture}/app", dir]) |> ignore
  let seconds : Map[String, Double] = Map([])
  let platforms = match json_at("\{dir}/tide-xcode.json") {
    Object(m) => @bench.strings(Json::object(m), "platforms")
    _ => []
  }
  let hosts = []
  for p in platforms {
    let host = if p == "macOS" { "macOS" } else { "iOS" }
    if !hosts.contains(host) {
      hosts.push(host)
      seconds["host build \{host}"] = timed(
        tool,
        ["host", dir, "help", "--platform", host],
        "\{out}/host-\{host}.json",
      )
    }
  }
  seconds["upgrade"] = timed(tool, ["upgrade", dir], "\{out}/upgrade.json")
  seconds["check"] = timed(tool, ["check", dir], "\{out}/check.json")
  let total = timed(tool, ["evidence", dir], "\{out}/evidence.json")
  let evidence = json_at("\{out}/evidence.json")
  for step, s in @bench.evidence_seconds(evidence, total) {
    seconds[step] = s
  }
  let revision = match evidence {
    Object(e) =>
      match e.get("revision") {
        Some(String(r)) => r
        _ => ""
      }
    _ => ""
  }
  let change = [
    "--evidence",
    "\{dir}/.build/tide/evidence/evidence.json",
    "--system",
    "\{dir}/design/design-system.json",
    "--revision",
    revision,
  ]
  seconds["review request"] = timed(
    tool,
    ["review", "request", ..change],
    "\{out}/request.json",
  )
  seconds["review run"] = timed(
    tool,
    ["review", "run", "--request", "\{out}/request.json"],
    "\{out}/review.json",
    env={ "TIDE_XCODE_REVIEWER": "\{fixtures}/reviewer.sh" },
  )
  seconds["review check"] = timed(
    tool,
    [
      "review",
      "check",
      ..change,
      "--record",
      "\{out}/review.json",
      "--explanations",
      "\{fixture}/explanations.json",
    ],
    "\{out}/check-review.json",
  )
  @bench.Row::read(
    project~,
    version~,
    commit~,
    seconds~,
    evidence~,
    request=json_at("\{out}/request.json"),
    check=json_at("\{out}/check-review.json"),
    truths=truths("\{fixture}/findings.json"),
    pixels=Map([]),
  )
}

///|
/// `run`: each project measured once at `tool`'s version.
pub async fn benchmark(flags : Map[String, String]) -> Json {
  let fixtures = @fs.realpath(flags.get("fixtures").unwrap_or("bench"))
  let record = flags.get("record").unwrap_or(default_record())
  let tool = @fs.realpath(
    flags.get("tool").unwrap_or("_build/native/release/build/cmd/main/main.exe"),
  )
  @fs.mkdir(record, recursive=true, allow_existing=true)
  let version = output(tool, ["--version"])
    .split(" ")
    .last()
    .unwrap_or("")
    .to_owned()
  let commit = output("git", ["-C", fixtures, "rev-parse", "--short", "HEAD"])
  let projects = []
  for p in @fs.readdir(fixtures, sort=true) {
    if (@fs.exists("\{fixtures}/\{p}/app/tide-xcode.json") catch { _ => false }) {
      projects.push(p)
    }
  }
  let rows = read_record(record).rows
  // A version at its commit: a warm build may keep an older commit's stamp.
  let todo = projects.filter(p => {
    !rows
    .iter()
    .any(r => r.project == p && r.version == version && r.commit == commit)
  })
  if todo.length() == 0 {
    return { "skipped": Json::string(version) }
  }
  let start = @env.now()
  let measured = []
  for project in todo {
    let previous = rows.filter(r => r.project == project).last()
    let first = measure_app(project, tool, version, commit, fixtures, record)
    // A step slower than the version before is measured again, and its
    // faster time kept: a loaded host slows one run, seldom two.
    let row = match previous {
      Some(p) if @bench.slower(p, first) =>
        first.fastest(
          measure_app(project, tool, version, commit, fixtures, record),
        )
      _ => first
    }
    let row = {
      ..row,
      pixels: pixels(
        "\{record}/work/\{project}/app/.build/tide/evidence/evidence.json",
        "\{record}/captures/\{project}",
        fixtures,
      ),
    }
    // Written after each project, so a run cut short keeps what it measured.
    rows.push(row)
    measured.push(row)
    put_whole(
      "\{record}/record.json",
      ToJson::to_json(@bench.Record::{ rows, }).stringify(),
    )
  }
  {
    "version": Json::string(version),
    "seconds": Json::number((@env.now() - start).to_double() / 1000.0),
    "record": Json::string("\{record}/record.json"),
    "rows": ToJson::to_json(measured),
    "changed": Json::object(
      Map::from_array(
        measured.map(r => (r.project, ToJson::to_json(r.changed()))),
      ),
    ),
  }
}

///|
/// The benchmark's `next`: the regressions of each app's latest row in the
/// record against the one before.
pub async fn benchmark_tasks(flags : Map[String, String]) -> Json {
  let record = read_record(flags.get("record").unwrap_or(default_record()))
  { "by": "tide-xcode bench", "tasks": ToJson::to_json(record.regressions()) }
}

///|
/// Use the same task format as the QA and simulator scripts. Feed the
/// whole record through stdin so long diagnostics fit too.
pub async fn benchmark_plan(answer : Json) -> String {
  let mut text = ""
  @async.with_task_group(group => {
    let jq = @process.spawn(
      group,
      "jq",
      ["-j", "-f", "scripts/plan.jq"],
      stdin=FeedFromParent,
      stdout=Collect,
      stderr=Inherit,
    )
    jq.stdin.text.write(answer.stringify())
    jq.stdin.close()
    text = jq.stdout.text.read_all()
    let code = jq.wait()
    if code != 0 {
      fail("could not format the benchmark plan (jq exited \{code})")
    }
  })
  text
}
