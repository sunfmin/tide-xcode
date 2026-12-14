///|
/// How to run it: its verbs and flags.
let usage : String =
  #|usage: bench run|next [--record <dir>] [--tool <tide-xcode>] [--fixtures <dir>]
  #|
  #|Measures tide-xcode on the frozen projects of bench/ and files its regressions (bench/README.md).
  #|
  #|  run   Measures each project once at the tool's version: `--tool`, the tide-xcode it runs
  #|        (default _build/native/release/build/cmd/main/main.exe), its row appended to the record.
  #|        A version the record holds a row of for every project is measured no more: it answers
  #|        `{"skipped": "<version>"}`.
  #|  next  Prints the regressions of each project's latest row against the one before, as the
  #|        idle tasks line reads them: `{"by": "tide-xcode bench", "tasks": [...]}`.
  #|
  #|  --record    Where the record and the last version's captures are kept
  #|              (default $XDG_STATE_HOME/tide-xcode/bench, ~/.local/state when unset).
  #|  --fixtures  The directory of the projects (default bench).

///|
/// The flags given, by name, and the verb.
fn parse(argv : Array[String]) -> (String, Map[String, String])? {
  guard argv is [verb, .. rest] && (verb == "run" || verb == "next") else {
    return None
  }
  let flags = Map([])
  for i = 0; i < rest.length(); i = i + 2 {
    guard i + 1 < rest.length() &&
      ["--record", "--tool", "--fixtures"].contains(rest[i]) else {
      return None
    }
    flags[rest[i].strip_prefix("--").unwrap().to_owned()] = rest[i + 1]
  }
  Some((verb, flags))
}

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
/// Writes `text` at `path` whole: into a file beside it, then renamed.
async fn put(path : String, text : String) -> Unit {
  @fs.write_text("\{path}.new", text, create_mode=CreateOrTruncate)
  @fs.rename("\{path}.new", path, replace=true)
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
/// A capture's id as `review` names it:
/// `<screen>/<state>@<platform>,<size>,<appearance>,<locale>,<text size>`.
fn capture_id(capture : Json) -> String? {
  guard capture is Object(c) &&
    c.get("screen") is Some(String(screen)) &&
    c.get("state") is Some(String(state)) &&
    c.get("variant") is Some(Object(v)) else {
    return None
  }
  let part = (name : String) => {
    match v.get(name) {
      Some(String(s)) => s
      _ => "?"
    }
  }
  Some(
    "\{screen}/\{state}@\{part("platform")},\{part("size")},\{part("appearance")},\{part("locale")},\{part("text_size")}",
  )
}

///|
/// Each capture of the evidence at `path`: its id, digest and image.
async fn captures(path : String) -> Array[(String, String, String)] {
  guard json_at(path) is Object(e) && e.get("captures") is Some(Array(all)) else {
    return []
  }
  all.filter_map(c => {
    guard capture_id(c) is Some(id) &&
      c is Object(o) &&
      o.get("digest") is Some(String(digest)) &&
      o.get("image") is Some(String(image)) else {
      return None
    }
    Some((id, digest, image))
  })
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
/// reviewer and explanations, each timed.
async fn measure(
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
    pixels=pixels(
      "\{dir}/.build/tide/evidence/evidence.json",
      "\{record}/captures/\{project}",
      fixtures,
    ),
  )
}

///|
/// `run`: each project measured once at `tool`'s version.
async fn run(flags : Map[String, String]) -> Json {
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
  let todo = projects.filter(p => {
    !rows.iter().any(r => r.project == p && r.version == version)
  })
  if todo.length() == 0 {
    return { "skipped": Json::string(version) }
  }
  let start = @env.now()
  let measured = []
  for project in todo {
    let row = measure(project, tool, version, commit, fixtures, record)
    // Written after each project, so a run cut short keeps what it measured.
    rows.push(row)
    measured.push(row)
    put(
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
async fn main {
  let argv = @env.args()[1:].to_owned()
  guard parse(argv) is Some((verb, flags)) else {
    println(usage)
    if !(argv is ["--help" | "-h" | "help", ..]) {
      @env.exit(2)
    }
    return
  }
  let answer = if verb == "run" {
    run(flags)
  } else {
    let record = read_record(flags.get("record").unwrap_or(default_record()))
    { "by": "tide-xcode bench", "tasks": ToJson::to_json(record.regressions()) }
  }
  println(answer.stringify())
}
