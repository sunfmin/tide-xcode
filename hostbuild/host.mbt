///|
/// The host a record was made by: this tide-xcode's version and the digest
/// of the runtime it built the host from. Never `runtime`, which names the
/// target's runtime (ADR 0006).
#derive(Eq, Debug, ToJson)
pub(all) struct Build {
  tool : String
  digest : String
}

///|
/// The macOS host, built: its executable and what it was built from.
pub(all) struct Host {
  exe : String
  build : Build
}

///|
/// The host could not be built: what failed, and where its log is.
pub suberror BuildFailed {
  BuildFailed(String)
}

///|
/// The directory every runtime digest is built in, under the user's cache.
pub fn cache_root() -> String {
  let home = @env.get_env_vars().get("HOME").unwrap_or("/tmp")
  "\{home}/Library/Caches/tide-xcode/runtime"
}

///|
/// The host built from the runtime this binary carries, `tool` naming this
/// tide-xcode: built when absent into `<root>/<digest>/`, the runtime's
/// files written there, `swift build --product tide-host` run there in the
/// debug configuration, under a lock, a stamp written last; every other
/// digest's build under `root` removed after.
pub async fn ensure(tool~ : String, root~ : String = cache_root()) -> Host {
  ensure_files(runtime_files, runtime_digest, tool~, root~)
}

///|
/// `ensure` of `files`, built under the name `digest`.
async fn ensure_files(
  files : Array[(String, String)],
  digest : String,
  tool~ : String,
  root~ : String,
) -> Host {
  let build = { tool, digest, }
  let dir = "\{root}/\{digest}"
  let stamp = "\{dir}/stamp"
  if built(stamp) is Some(exe) {
    return { exe, build, }
  }
  @fs.mkdir(root, recursive=true, allow_existing=true)
  let lock = @fs.open(
    "\{root}/\{digest}.lock",
    mode=WriteOnly,
    create_mode=OpenOrCreate,
  )
  defer lock.close()
  lock.lock(Exclusive)
  // Another run may have built it while this one waited.
  if built(stamp) is Some(exe) {
    return { exe, build, }
  }
  // What an interrupted build left is written again, from nothing.
  @fs.remove(dir, recursive=true, allow_missing=true)
  for entry in files {
    let (path, text) = entry
    let at = "\{dir}/\{path}"
    match at.rev_find("/") {
      Some(i) => @fs.mkdir(at[:i], recursive=true, allow_existing=true)
      None => ()
    }
    @fs.write_text(at, text, create_mode=CreateNew)
  }
  let log = "\{dir}/build.log"
  let code = @process.run(
      "swift",
      ["build", "--package-path", dir, "--product", "tide-host"],
      stdin=Empty,
      stdout=ToFile(log),
      stderr=AppendFile(log),
      accepted_exit_code=_ => true,
    ).exit_code
  if code != 0 {
    raise BuildFailed(
      "`swift build --product tide-host` of the runtime in \{dir} exited \{code}: \{tail(@fs.read_text(log))}; its log is \{log}",
    )
  }
  let bin = @process.run(
      "swift",
      ["build", "--package-path", dir, "--show-bin-path"],
      stdin=Empty,
      stdout=Collect,
      stderr=Discard,
    )
    .stdout_text()
    .trim()
    .to_owned()
  let exe = "\{bin}/tide-host"
  @fs.write_text(stamp, exe + "\n", create_mode=CreateOrTruncate)
  for name in @fs.readdir(root) {
    if name != digest && name != "\{digest}.lock" {
      @fs.remove("\{root}/\{name}", recursive=true, allow_missing=true)
    }
  }
  { exe, build, }
}

///|
/// The executable `stamp` names, when the build it closes is whole.
async fn built(stamp : String) -> String? {
  guard @fs.exists(stamp) else { return None }
  let exe = @fs.read_text(stamp).trim().to_owned()
  if exe != "" && @fs.exists(exe) {
    Some(exe)
  } else {
    None
  }
}

///|
/// The last lines of a build's log that say `error:`, else its last line.
fn tail(log : String) -> String {
  let lines = log
    .split("\n")
    .map(l => l.to_owned())
    .filter(l => l != "")
    .collect()
  let errors = lines.filter(l => l.contains("error:"))
  if !errors.is_empty() {
    errors[:if errors.length() > 5 { 5 } else { errors.length() }]
    .to_owned()
    .join("\n")
  } else {
    lines.last().unwrap_or("it printed nothing")
  }
}
