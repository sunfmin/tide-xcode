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
/// answers once it ends, with its exit code. `captures` draws the variants a
/// session of the project lists on that host (ADR 0028), unless `args` gives
/// others with `--variants`.
async fn hosted(
  dir : String,
  verb : String,
  args : Array[String],
  tool~ : String,
) -> @core.Answer {
  let m = see(dir).manifest
  let argv = host_command(tool, dir, m, verb, on=m.hosts()[0]) + args
  if verb == "captures" && !args.contains("--variants") {
    let on = match args.search("--platform") {
      Some(i) => args.get(i + 1).bind(@design.Platform::parse)
      None => Some(m.hosts()[0])
    }
    // A platform there is no host of is the host's to refuse.
    if on is Some(on) && own_variants(dir, on) is Some(variants) {
      let path = "\{at(dir, @project.check_dir)}/captures-\{on.host().name()}.variants.json"
      put(path, ToJson::to_json(variants).stringify())
      argv.append(["--variants", path])
    }
  }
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
/// under a lock, a stamp written last. Held in use by this process for its
/// life (`use_build`), whatever it finds; every other digest's build under
/// `root` that no process holds removed then, whether this one is built now or
/// was already, when unused for `unused_ms` or past the newest `kept_unheld`
/// (`evict`), so tide-xcodes of different runtimes never remove a host another
/// runs (ADR 0019).
async fn ensure_files(
  files : Array[(String, String)],
  digest : String,
  tool~ : String,
  root~ : String,
  unused_ms~ : UInt64 = day_ms,
) -> @hostbuild.Host {
  let build : @hostbuild.Build = { tool, digest, }
  let dir = "\{root}/\{digest}"
  let stamp = "\{dir}/stamp"
  @fs.mkdir(root, recursive=true, allow_existing=true)
  use_build(root, digest)
  evict(root, digest, unused_ms)
  if built(stamp) is Some(exe) {
    return { exe, build, }
  }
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
  say(
    "\{@core.binary}: building its own host, once for this version; its log is \{log}",
  )
  let start = @async.now()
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
  say(
    "\{@core.binary}: built its own host in \{(@async.now() - start) / 1000L} s",
  )
  @fs.write_text(stamp, exe + "\n", create_mode=CreateOrTruncate)
  { exe, build, }
}

///|
/// A day: how long a build no process holds is kept after its last use.
let day_ms : UInt64 = 86_400_000

///|
/// How many builds no process holds are kept, the newest by their last use.
let kept_unheld : Int32 = 3

///|
/// Each digest's `<root>/<digest>.use` this process holds a shared lock on,
/// open for its life: the build it names is in use while any process holds
/// one.
let in_use : Map[String, @fs.File] = Map([])

///|
/// Holds `digest`'s build under `root` in use for this process's life: a
/// shared lock on `<digest>.use`, taken before the build is read or made, so
/// an `evict` holding it exclusively ends first; the time of this use
/// written in it after.
async fn use_build(root : String, digest : String) -> Unit {
  let path = "\{root}/\{digest}.use"
  if !in_use.contains(path) {
    let file = @fs.open(path, mode=ReadOnly, create_mode=OpenOrCreate)
    file.lock(Shared)
    in_use[path] = file
  }
  @fs.write_text(path, "\{@env.now()}\n", create_mode=CreateOrTruncate)
}

///|
/// Every digest's build under `root` but `keep` that no process holds in use
/// removed when its last use, as its `.use` says, is `unused_ms` or more ago,
/// or when `kept_unheld` builds no process holds were used later; one with no
/// `.use`, as an older tide-xcode left, never used. A held build is never
/// removed, nor counted. The `.lock` and `.use` files stay: a process may
/// wait on them.
async fn evict(root : String, keep : String, unused_ms : UInt64) -> Unit {
  let now = @env.now()
  // Each unheld build within the bound, its `.use` held exclusively until
  // the newest are chosen, so no process takes it in use meanwhile.
  let unheld : Array[(String, UInt64, @fs.File)] = []
  defer (for entry in unheld {
    entry.2.close()
  })
  for name in @fs.readdir(root) {
    if name == keep || name.has_suffix(".lock") || name.has_suffix(".use") {
      continue
    }
    let path = "\{root}/\{name}.use"
    let use_file = @fs.open(path, mode=ReadOnly, create_mode=OpenOrCreate)
    if !use_file.try_lock(Exclusive) {
      use_file.close()
      continue
    }
    let last = @string.parse_uint64(@fs.read_text(path).trim()) catch {
      _ => 0UL
    }
    if now >= last && now - last >= unused_ms {
      @fs.remove("\{root}/\{name}", recursive=true, allow_missing=true)
      use_file.close()
      continue
    }
    unheld.push((name, last, use_file))
  }
  unheld.sort_by((a, b) => b.1.compare(a.1))
  for i in kept_unheld..<unheld.length() {
    @fs.remove("\{root}/\{unheld[i].0}", recursive=true, allow_missing=true)
  }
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
