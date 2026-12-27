///|
/// How to run it: its verbs and flags.
let usage : String =
  #|usage: bench run [--record <dir>] [--tool <tide-xcode>] [--fixtures <dir>]
  #|       bench next [--record <dir>]
  #|       bench calibrate [--set <file>] [--record <dir>]
  #|
  #|Measures tide-xcode on the frozen projects of bench/ and lists regressions (bench/README.md).
  #|
  #|  run   Measures each project once at the tool's version: `--tool`, the tide-xcode it runs
  #|        (default _build/native/release/build/cmd/main/main.exe), its row appended to the record.
  #|        A version at a commit the record holds a row of for every project is measured no more: it answers
  #|        `{"skipped": "<version>"}`.
  #|  next  Compares each project's latest two rows and prints `{"by": "tide-xcode bench", "tasks": [...]}`.
  #|        Use set -o pipefail in bash or zsh. A jq error goes to stderr and emits no tasks.
  #|        moon run --target native cmd/benchmark -- next | jq -j -f scripts/plan.jq | ringmaster plan --crew 'tide-xcode regressions' --plan-file -
  #|  calibrate  Asks the reviewer in use each pair of a set whose better capture
  #|        is known, in both orders as `review run` does, and answers how often its orders agreed and
  #|        how often it settled right: `{"all": {...}, "by_source": {...}, "pairs": [...]}`, its
  #|        summary appended to the record's calibration.jsonl. Run it before and after a change
  #|        to the taste judge (ADR 0020).
  #|
  #|  --record    Where the record and the last version's captures are kept
  #|              (default $XDG_STATE_HOME/tide-xcode/bench, ~/.local/state when unset).
  #|  --fixtures  The directory of the projects (default bench).
  #|  --set       The known pairs (default bench/calibration/known.json).

///|
/// The flags given, by name, and the verb.
fn parse(argv : Array[String]) -> (String, Map[String, String])? {
  guard argv is [verb, .. rest] && ["run", "next", "calibrate"].contains(verb) else {
    return None
  }
  let flags = Map([])
  for i = 0; i < rest.length(); i = i + 2 {
    guard i + 1 < rest.length() &&
      ["--record", "--tool", "--fixtures", "--set"].contains(rest[i]) else {
      return None
    }
    flags[rest[i].strip_prefix("--").unwrap().to_owned()] = rest[i + 1]
  }
  Some((verb, flags))
}

///|
async fn main {
  let argv = @env.args()[1:].to_owned()
  if argv is ["-h" | "help", ..] || argv.contains("--help") {
    println(usage)
    return
  }
  guard parse(argv) is Some((verb, flags)) else {
    eprintln(usage)
    @env.exit(2)
  }
  let answer = match verb {
    "run" => @service.benchmark(flags)
    "calibrate" => @service.calibrate(flags)
    _ => @service.benchmark_tasks(flags)
  }
  println(answer.stringify())
}
