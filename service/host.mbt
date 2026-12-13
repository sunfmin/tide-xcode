///|
/// A program a test stands in for the host this tide-xcode builds, to read
/// the command lines it is started with; none outside a test.
let recorder : Ref[String?] = Ref(None)

///|
/// The macOS host this tide-xcode built from the runtime it carries, `tool`
/// naming it: built now in the user's cache when absent (ADR 0019), refused
/// as `build_failed` when it does not build.
async fn host_built(tool : String) -> @hostbuild.Host {
  if recorder.val is Some(exe) {
    return { exe, build: { tool, digest: @hostbuild.runtime_digest, }, }
  }
  ensure_files(
    @hostbuild.runtime(),
    @hostbuild.runtime_digest,
    tool~,
    root=cache_root(),
  ) catch {
    NotBuilt(why) =>
      raise Stop(
        @core.Answer::refuse(
          BuildFailed,
          "the host this \{@core.binary} carries did not build: \{why}",
          "check that `swift build` works on this Mac (`xcode-select -p`, the license accepted), then run the command again; the build log says what failed",
        ),
      )
    e => raise e
  }
}

///|
/// The command that runs `verb` of the host this tide-xcode built, `tool`
/// naming it, on the project at `dir`, as `@project.host` spells it.
async fn host_command(
  tool : String,
  dir : String,
  m : @project.Manifest,
  verb : String,
  on~ : @design.Platform,
  extra~ : Array[String] = [],
) -> Array[String] {
  let built = host_built(tool)
  @project.host(
    built.exe,
    ToJson::to_json(built.build),
    dir,
    m,
    verb,
    on~,
    extra~,
  )
}

///|
/// `host`: `verb` of the host this tide-xcode built, run on the project at
/// `dir`, on the host of the project's first platform unless `args` names
/// another with `--platform`, with this process's stdin, stdout and stderr;
/// answers once it ends, with its exit code.
async fn hosted(
  dir : String,
  verb : String,
  args : Array[String],
  tool~ : String,
) -> @core.Answer {
  let m = see(dir).manifest
  let argv = host_command(tool, dir, m, verb, on=m.hosts()[0]) + args
  let code = @process.run(
      argv[0],
      argv[1:],
      stdin=Inherit,
      stdout=Inherit,
      stderr=Inherit,
      accepted_exit_code=_ => true,
    ).exit_code
  Hosted(argv=FixedArray::from_array(argv), code~)
}

///|
/// The host could not be built: what failed, and where its log is.
priv suberror NotBuilt {
  NotBuilt(String)
}

///|
/// The directory every runtime digest is built in, under the user's cache.
fn cache_root() -> String {
  let home = @env.get_env_vars().get("HOME").unwrap_or("/tmp")
  "\{home}/Library/Caches/tide-xcode/runtime"
}

///|
/// The host built from `files`, the runtime, `tool` naming this tide-xcode:
/// built when absent into `<root>/<digest>/`, the files written there,
/// `swift build --product tide-host` run there in the debug configuration,
/// under a lock, a stamp written last; every other digest's build under
/// `root` removed after.
async fn ensure_files(
  files : Array[(String, String)],
  digest : String,
  tool~ : String,
  root~ : String,
) -> @hostbuild.Host {
  let build : @hostbuild.Build = { tool, digest, }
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
    raise NotBuilt(
      "`swift build --product tide-host` of the runtime in \{dir} exited \{code}: \{@hostbuild.failure(@fs.read_text(log))}; its log is \{log}",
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
