///|
/// `clean`: removes the build products of the project at `dir`, each named
/// with the bytes it took. Refused while a process works in the project;
/// one that holds a file git tracks is left whole.
async fn clean(dir : String) -> @core.Answer {
  manifest_of(dir) |> ignore
  let real = @fs.realpath(dir)
  let ps = asked("/bin/ps", ["-axww", "-o", "pid=,ppid=,command="])
  let cwds = asked("/usr/sbin/lsof", ["-n", "-P", "-w", "-d", "cwd", "-Fpn"])
  let given = if dir.has_suffix("/") {
    dir[:dir.length() - 1].to_owned()
  } else {
    dir
  }
  let busy = @project.at_work(ps, cwds, dirs=[given, real], asker=getpid())
  if !busy.is_empty() {
    raise Stop(
      @core.Answer::refuse(
        Busy,
        "\{busy.length()} process(es) work in `\{dir}`, so nothing was removed: \{busy.join(", ")}",
        "wait until each has ended, or end it if it is yours (an endpoint `live` started: `\{@core.binary} live \{dir} --off`), then run `clean` again",
      ),
    )
  }
  let removed : Array[@core.Removed] = []
  let tracked : Array[String] = []
  for path in @project.build_products {
    let full = at(real, path)
    if !@fs.exists(full) {
      continue
    }
    if holds_tracked(real, path) {
      tracked.push(path)
      continue
    }
    let kib = asked("/usr/bin/du", ["-skx", full])
      .split("\t")
      .next()
      .unwrap_or("")
    let bytes = @string.parse_double(kib.trim()) * 1024.0
    @fs.remove(full, recursive=true)
    removed.push({ path, bytes, })
  }
  Cleaned(
    removed=FixedArray::from_array(removed),
    tracked=FixedArray::from_array(tracked),
  )
}

///|
/// Whether git tracks a file under `path` of the project at `dir`; none
/// where it is in no repository.
async fn holds_tracked(dir : String, path : String) -> Bool {
  let ran = @process.run(
    "git",
    ["-C", dir, "ls-files", "--", path],
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  if ran.exit_code != 0 {
    let why = ran.stderr_text()
    if why.contains("not a git repository") {
      return false
    }
    fail("git does not say what it tracks in \{dir}: \{why.trim()}")
  }
  ran.stdout_text().trim() != ""
}

///|
/// What `program` prints, run from `/`, so that it is itself no process of
/// a project. One that prints nothing told nothing: an error, never "none".
async fn asked(program : String, args : Array[String]) -> String {
  let ran = @process.run(
    program,
    args,
    cwd="/",
    stdout=Collect,
    stderr=Discard,
    // `lsof` exits 1 when any one process could not be read.
    accepted_exit_code=_ => true,
  )
  let said = ran.stdout_text()
  if said.trim() == "" {
    fail(
      "`\{program}` said nothing (exit \{ran.exit_code}), so nothing was removed",
    )
  }
  said
}
