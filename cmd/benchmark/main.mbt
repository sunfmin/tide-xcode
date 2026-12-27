///|
/// How to run it: its verbs and flags.
let usage : String =
  #|usage: bench run [--record <dir>] [--tool <tide-xcode>] [--fixtures <dir>]
  #|       bench next [--record <dir>] [--plan]
  #|       bench calibrate [--set <file>] [--record <dir>]
  #|
  #|Measures tide-xcode on the frozen projects of bench/ and lists regressions (bench/README.md).
  #|
  #|  run   Measures each project once at the tool's version: `--tool`, the tide-xcode it runs
  #|        (default _build/native/release/build/cmd/main/main.exe), its row appended to the record.
  #|        A version at a commit the record holds a row of for every project is measured no more: it answers
  #|        `{"skipped": "<version>"}`.
  #|  next  Compares each project's latest two rows and prints `{"by": "tide-xcode bench", "tasks": [...]}`.
  #|        --plan uses jq to print a Ringmaster plan, empty when there are no regressions.
  #|        moon run --target native cmd/benchmark -- next --plan | ringmaster plan --crew 'tide-xcode regressions' --plan-file -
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
  for i = 0; i < rest.length(); {
    if rest[i] == "--plan" && verb == "next" && !flags.contains("plan") {
      flags["plan"] = ""
      continue i + 1
    }
    guard i + 1 < rest.length() &&
      !rest[i + 1].has_prefix("--") &&
      ["--record", "--tool", "--fixtures", "--set"].contains(rest[i]) else {
      return None
    }
    flags[rest[i].strip_prefix("--").unwrap().to_owned()] = rest[i + 1]
    continue i + 2
  }
  Some((verb, flags))
}

///|
/// Use the same task format as the QA and simulator scripts. Feed the
/// whole record through stdin so long diagnostics fit too.
async fn plan(answer : Json) -> String {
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
    let _ = jq.wait()
  })
  text
}

///|
async fn main {
  let argv = @env.args()[1:].to_owned()
  guard parse(argv) is Some((verb, flags)) else {
    if !(argv is ["-h" | "help", ..]) && !argv.contains("--help") {
      @stdio.stderr.text.write(usage + "\n")
      @env.exit(2)
    }
    println(usage)
    return
  }
  let answer = match verb {
    "run" => @service.benchmark(flags)
    "calibrate" => @service.calibrate(flags)
    _ => @service.benchmark_tasks(flags)
  }
  if flags.contains("plan") {
    @stdio.stdout.text.write(plan(answer))
  } else {
    println(answer.stringify())
  }
}
