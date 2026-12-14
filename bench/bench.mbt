///|
/// A rule's findings in one row: how many are errors, how many warnings.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Count {
  errors : Int32
  warnings : Int32
}

///|
/// One project of the benchmark measured at one version of tide-xcode: the
/// seconds of each step (`check`, `evidence <platform>`, `review request`,
/// …), what `evidence` drew and missed, the findings by rule, those not on
/// the fixture's list of true ones, whether `review check` passes with the
/// fixture's explanations (`pass`, `blocked`, or the refusal's code), and
/// each capture's share of pixels changed since the previous version's.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Row {
  project : String
  version : String
  commit : String
  seconds : Map[String, Double]
  captures : Int32
  uncovered : Array[String]
  failed : Array[String]
  crashes : Array[String]
  findings : Map[String, Count]
  false_positives : Array[String]
  review : String
  blocking : Array[String]
  pixels : Map[String, Double]
}

///|
/// Every row the benchmark wrote, oldest first.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Record {
  rows : Array[Row]
}

///|
/// One regression as the idle line files it (`factorium help idle`).
#derive(Eq, Debug, ToJson)
pub(all) struct Task {
  kind : String
  summary : String
  files : Array[String]
  steps : String
  accept : String
}

///|
/// A step is slower when it takes this share more than before…
let slower_by : Double = 1.2

///|
/// …and at least these seconds more: below it, a step's noise.
let slower_floor : Double = 2.0

///|
/// The captures whose pixels changed since the previous version's: no task,
/// listed for a person to look at.
pub fn Row::changed(self : Row) -> Array[String] {
  self.pixels.iter().filter(p => p.1 > 0.0).map(p => p.0).collect()
}

///|
/// `seconds` with one decimal: `50.0`.
fn tenths(seconds : Double) -> String {
  let t = (seconds * 10.0).round().to_int64()
  "\{t / 10}.\{t % 10}"
}

///|
/// What `after` lost against `before`, the same project's row at the
/// version before: a step slower, fewer captures, an uncovered variant, a
/// failed platform or a crash it did not have, a new false positive, a
/// review that no longer passes. Each task names both numbers.
pub fn regressions(before : Row, after : Row) -> Array[Task] {
  let tasks = []
  let task = (kind : String, summary : String) => {
    tasks.push({
      kind,
      summary: "\{after.project}: \{summary}",
      files: ["bench/\{after.project}"],
      steps: "The benchmark measured the fixture bench/\{after.project} at \{before.version} and \{after.version}: find the change of `git log \{before.commit}..\{after.commit}` that did it, and correct it; an intended one, leave this task with the why (`Left task <n>: <why>`). Run the benchmark on the correction as its accept says.",
      accept: "`moon run --target native --release cmd/benchmark -- run --record <scratch dir>` at \{before.commit}, then at the correction, then `moon run --target native --release cmd/benchmark -- next --record <scratch dir>` lists no `\{kind}` task of \{after.project}",
    })
  }
  for step, now in after.seconds {
    // Paid once per runtime, whatever the version: not the version's cost.
    if step.has_prefix("host build") {
      continue
    }
    guard before.seconds.get(step) is Some(then) else { continue }
    if now > then * slower_by && now - then >= slower_floor {
      task(
        "bench-slower",
        "\{step} took \{tenths(then)} s at \{before.version}, \{tenths(now)} s at \{after.version}",
      )
    }
  }
  if after.captures < before.captures {
    task(
      "bench-captures",
      "captures \{before.captures} at \{before.version}, \{after.captures} at \{after.version}",
    )
  }
  let added = (
    kind : String,
    what : String,
    was : Array[String],
    is_ : Array[String],
  ) => {
    let new = is_.filter(x => !was.contains(x))
    if new.length() > 0 {
      task(
        kind,
        "\{what} \{was.length()} at \{before.version}, \{is_.length()} at \{after.version}, new: \{new.join(", ")}",
      )
    }
  }
  added("bench-uncovered", "uncovered", before.uncovered, after.uncovered)
  added("bench-failed", "failed platforms", before.failed, after.failed)
  added("bench-crash", "crashed scenarios", before.crashes, after.crashes)
  added(
    "bench-false-positive",
    "false positives",
    before.false_positives,
    after.false_positives,
  )
  if before.review == "pass" && after.review != "pass" {
    task(
      "bench-review",
      "review check passed at \{before.version}, \{after.review} at \{after.version}: \{after.blocking.join("; ")}",
    )
  }
  tasks
}

///|
/// The regressions of each project's latest row against the one before it,
/// projects in the order the record first names them.
pub fn Record::regressions(self : Record) -> Array[Task] {
  let projects : Array[String] = []
  for row in self.rows {
    if !projects.contains(row.project) {
      projects.push(row.project)
    }
  }
  let tasks = []
  for project in projects {
    let rows = self.rows.filter(r => r.project == project)
    if rows.length() >= 2 {
      tasks.append(
        regressions(rows[rows.length() - 2], rows[rows.length() - 1]),
      )
    }
  }
  tasks
}

///|
/// The strings of `json`'s array `field`, each element's `inner` field when
/// it names one.
pub fn strings(json : Json, field : String, inner? : String) -> Array[String] {
  guard json is Object(o) && o.get(field) is Some(Array(items)) else { [] }
  items.filter_map(item => {
    match (item, inner) {
      (String(s), None) => Some(s)
      (Object(i), Some(name)) =>
        match i.get(name) {
          Some(String(s)) => Some(s)
          _ => None
        }
      _ => None
    }
  })
}

///|
/// The seconds of `evidence`, which took `total`: each host's step its
/// answer names, under `evidence <platform>`, the platform its command
/// passes as `--platform`, and what is left of `total`, tide-xcode's own
/// work, under `evidence rest`.
pub fn evidence_seconds(evidence : Json, total : Double) -> Map[String, Double] {
  let seconds : Map[String, Double] = Map([])
  let steps = match evidence {
    Object(o) =>
      match o.get("steps") {
        Some(Array(steps)) => steps
        _ => []
      }
    _ => []
  }
  for step in steps {
    guard step is Object(s) &&
      s.get("command") is Some(String(command)) &&
      s.get("seconds") is Some(Number(n, ..)) else {
      continue
    }
    let words = command.split(" ").map(w => w.to_owned()).collect()
    let platform = match words.search("--platform") {
      Some(i) if i + 1 < words.length() => words[i + 1]
      _ => "?"
    }
    seconds["evidence \{platform}"] = n
  }
  let hosts = seconds.values().fold(init=0.0, (a, b) => a + b)
  seconds["evidence rest"] = ((total - hosts) * 10.0).round() / 10.0
  seconds
}

///|
/// The row of `project` at `version` (`commit`) from what its run
/// answered: `evidence`'s answer, the review request, and `review check`'s
/// answer or refusal; `truths` the keys of the fixture's findings a person
/// judged true, every other one a false positive.
pub fn Row::read(
  project~ : String,
  version~ : String,
  commit~ : String,
  seconds~ : Map[String, Double],
  evidence~ : Json,
  request~ : Json,
  check~ : Json,
  truths~ : Array[String],
  pixels~ : Map[String, Double],
) -> Row {
  let findings : Map[String, Count] = Map([])
  let keys = []
  let uncovered = []
  if request is Object(r) && r.get("findings") is Some(Array(all)) {
    for f in all {
      guard f is Object(f) &&
        f.get("key") is Some(String(key)) &&
        f.get("rule") is Some(String(rule)) &&
        f.get("severity") is Some(String(severity)) else {
        continue
      }
      let c = findings.get(rule).unwrap_or({ errors: 0, warnings: 0, })
      findings[rule] = if severity == "error" {
        { ..c, errors: c.errors + 1, }
      } else {
        { ..c, warnings: c.warnings + 1, }
      }
      keys.push(key)
      if rule == "coverage" {
        uncovered.push(key)
      }
    }
  }
  let (review, blocking) = match check {
    Object(c) =>
      match (c.get("status"), c.get("error")) {
        (Some(String(status)), _) => (status, strings(check, "blocking"))
        (_, Some(String(error))) =>
          (
            strings(check, "faults", inner="code").get(0).unwrap_or("refused"),
            [error],
          )
        _ => ("refused", [])
      }
    _ => ("refused", [])
  }
  {
    project,
    version,
    commit,
    seconds,
    captures: match evidence {
      Object(e) =>
        match e.get("captures") {
          Some(Number(n, ..)) => n.to_int()
          _ => 0
        }
      _ => 0
    },
    uncovered,
    failed: strings(evidence, "failed", inner="platform"),
    crashes: strings(evidence, "uncovered", inner="state"),
    findings,
    false_positives: keys.filter(k => !truths.contains(k)),
    review,
    blocking,
    pixels,
  }
}
