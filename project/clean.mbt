// What `clean` removes of a project, and who keeps it from it.

///|
/// SwiftPM's own build directory in the project, `swift test`'s of `check`.
let swiftpm_dir : String = ".build/out"

///|
/// What the project's directory holds of a build and nothing else: each is
/// made again by the next command that needs it. The rest of `.build/` is
/// evidence, logs and what a person or an agent put there. `preflight` is
/// written by scripts/qa-preflight.sh.
pub let build_products : FixedArray[String] = [
  swiftpm_dir,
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
/// that runs `clean` may stand in the project.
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
  let parents : Map[String, String] = Map([])
  let running : Array[(String, String)] = []
  for line in ps.split("\n") {
    let line = line.trim()
    guard line.find(" ") is Some(i) else { continue }
    let rest = line[i:].trim()
    guard rest.find(" ") is Some(j) else { continue }
    let pid = line[:i].to_owned()
    parents[pid] = rest[:j].to_owned()
    running.push((pid, rest[j:].trim().to_owned()))
  }
  let askers : Array[String] = []
  let mut up = Some(asker.to_string())
  while up is Some(pid) && !askers.contains(pid) {
    askers.push(pid)
    up = parents.get(pid)
  }
  running
  .filter(p => {
    !askers.contains(p.0) &&
    (inside.contains(p.0) || dirs.iter().any(d => names(p.1, d)))
  })
  .map(p => "\{p.0} `\{p.1.iter().take(160).collect() |> String::from_array}`")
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
