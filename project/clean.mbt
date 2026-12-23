// What `clean` removes of a project, and who keeps it from it.

///|
/// What the project's directory holds of a build and nothing else: each is
/// made again by the next command that needs it. The rest of `.build/` is
/// evidence, logs and what a person or an agent put there. `out` is SwiftPM's
/// own, `check`'s `swift test` among its writers; `preflight` is
/// written by scripts/qa-preflight.sh.
pub let build_products : FixedArray[String] = [
  ".build/out",
  derived_data_dir,
  scenes_dir,
  "\{check_dir}/preflight",
]

///|
/// The processes at work in a project, whose directory is any of `dirs`
/// (as given, and with its links resolved), each `<pid> `<command>``: those
/// whose working directory is in it, of `cwds` (`lsof -d cwd -Fpn`), and
/// those whose command line names it, of `ps` (`ps -o pid=,ppid=,command=`).
/// Neither the process `asker` nor any it descends from is one: the shell
/// that runs `clean` may stand in the project. Nor is `ibtoold`, which
/// Xcode leaves idle where a build ended; a build that runs has its
/// `xcodebuild`, whose command line names the project. Nor is simhangar's
/// timer, `simhangar reap`, which each release of a simulator, `evidence`'s
/// among them, leaves for minutes in the directory it ran in: it touches
/// nothing there, and ending it would leave the simulator running.
pub fn at_work(
  ps : String,
  cwds : String,
  dirs~ : Array[String],
  asker~ : Int32,
) -> Array[String] {
  let inside : Array[String] = []
  let mut pid = ""
  for line in cwds.split("\n") {
    if line.has_prefix("p") {
      pid = line[1:].to_owned()
    } else if line.has_prefix("n") &&
      dirs.iter().any(d => line[1:] == d[:] || line[1:].has_prefix("\{d}/")) {
      inside.push(pid)
    }
  }
  // Each process's parent and command, by its id.
  let running : Map[String, (String, String)] = Map([])
  for line in ps.split("\n") {
    let line = line.trim()
    guard line.find(" ") is Some(i) else { continue }
    let rest = line[i:].trim()
    guard rest.find(" ") is Some(j) else { continue }
    running[line[:i].to_owned()] = (
      rest[:j].to_owned(),
      rest[j:].trim().to_owned(),
    )
  }
  let mut up = asker.to_string()
  while running.get(up) is Some((parent, _)) {
    running.remove(up)
    up = parent
  }
  running
  .iter()
  .filter(p => {
    !p.1.1.contains("/usr/bin/ibtoold ") &&
    !is_simulator_timer(p.1.1) &&
    (inside.contains(p.0) || dirs.iter().any(d => names(p.1.1, d)))
  })
  .map(p => "\{p.0} `\{p.1.1.iter().take(160).collect() |> String::from_array}`")
  .collect()
}

///|
/// Whether the command line `command` is `simhangar reap`, whatever
/// directory simhangar is installed in.
fn is_simulator_timer(command : String) -> Bool {
  guard command.split(" ").take(2).collect() is [program, "reap"] else {
    return false
  }
  program == "simhangar" || program.has_suffix("/simhangar")
}

///|
/// Whether the command line `command` names the directory `dir` or a path
/// in it: `/t/acqua` is not named by `/t/acqua-hold`.
fn names(command : String, dir : String) -> Bool {
  command
  .split(dir)
  .drop(1)
  .any(after => {
    match after.iter().next() {
      Some(c) =>
        !(c.is_ascii_alphabetic() ||
        c.is_ascii_digit() ||
        c is ('-' | '_' | '.' | '+' | '@') ||
        c > '\u{7f}')
      None => true
    }
  })
}
