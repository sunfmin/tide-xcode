///|
/// A row of `project` at `version`, as the benchmark measured it: every
/// step a second, nothing uncovered, failed or crashed, no false positive,
/// the review passing.
fn row(
  version : String,
  project~ : String = "pantry",
  seconds~ : Map[String, Double] = { "check": 10.0, "evidence macOS": 50.0 },
  captures~ : Int32 = 60,
  uncovered~ : Array[String] = [],
  failed~ : Array[String] = [],
  crashes~ : Array[String] = [],
  false_positives~ : Array[String] = [],
  review~ : String = "pass",
  pixels~ : Map[String, Double] = {},
) -> @bench.Row {
  {
    project,
    version,
    commit: "c-\{version}",
    seconds,
    captures,
    uncovered,
    failed,
    crashes,
    findings: { "mac_sizing": { errors: 0, warnings: 3, } },
    false_positives,
    review,
    blocking: [],
    pixels,
  }
}

///|
fn kinds(tasks : Array[@bench.Task]) -> Array[String] {
  tasks.map(t => t.kind)
}

///|
test "the same numbers, or better ones, are no task" {
  let before = row("v1")
  assert_eq(@bench.regressions(before, row("v2")), [])
  let better = row(
    "v2",
    seconds={ "check": 5.0, "evidence macOS": 20.0 },
    captures=70,
  )
  assert_eq(@bench.regressions(before, better), [])
}

///|
test "a step 20 % slower and two seconds more is a task naming both times" {
  let before = row("v1")
  let slower = row("v2", seconds={ "check": 10.0, "evidence macOS": 61.0 })
  let tasks = @bench.regressions(before, slower)
  assert_eq(kinds(tasks), ["bench-slower"])
  let summary = tasks[0].summary
  assert_true(summary.contains("pantry"), msg=summary)
  assert_true(summary.contains("evidence macOS"), msg=summary)
  assert_true(summary.contains("50.0 s at v1"), msg=summary)
  assert_true(summary.contains("61.0 s at v2"), msg=summary)
  assert_true(tasks[0].steps.contains("c-v1..c-v2"), msg=tasks[0].steps)
  // Within 20 %, or within two seconds: noise, no task.
  let within = row("v2", seconds={ "check": 11.9, "evidence macOS": 59.0 })
  assert_eq(@bench.regressions(before, within), [])
  let small = row("v2", seconds={ "check": 0.4, "evidence macOS": 50.0 })
  let tiny = row("v3", seconds={ "check": 1.9, "evidence macOS": 50.0 })
  assert_eq(@bench.regressions(small, tiny), [])
}

///|
test "a step only one row has is compared with nothing" {
  let before = row("v1", seconds={ "check": 10.0 })
  let after = row("v2", seconds={ "check": 10.0, "evidence iOS": 90.0 })
  assert_eq(@bench.regressions(before, after), [])
}

///|
test "fewer captures, a new uncovered, failure or crash, and a new false positive are tasks" {
  let before = row("v1", uncovered=["List/empty@iOS"], false_positives=[
    "label:List/empty#add",
  ])
  let after = row(
    "v2",
    captures=58,
    uncovered=["List/empty@iOS", "List/many@iOS"],
    failed=["iPadOS"],
    crashes=["add-item"],
    false_positives=["label:List/empty#add", "mac_sizing:List/many#row"],
  )
  let tasks = @bench.regressions(before, after)
  assert_eq(kinds(tasks), [
    "bench-captures", "bench-uncovered", "bench-failed", "bench-crash", "bench-false-positive",
  ])
  assert_true(tasks[0].summary.contains("60 at v1"), msg=tasks[0].summary)
  assert_true(tasks[0].summary.contains("58 at v2"), msg=tasks[0].summary)
  assert_true(tasks[1].summary.contains("List/many@iOS"), msg=tasks[1].summary)
  assert_false(tasks[1].summary.contains("List/empty@iOS"))
  assert_true(tasks[2].summary.contains("iPadOS"), msg=tasks[2].summary)
  assert_true(tasks[3].summary.contains("add-item"), msg=tasks[3].summary)
  assert_true(
    tasks[4].summary.contains("mac_sizing:List/many#row"),
    msg=tasks[4].summary,
  )
}

///|
test "a review that stops passing is a task; one that never passed is not" {
  let blocked = row("v2", review="blocked")
  assert_eq(kinds(@bench.regressions(row("v1"), blocked)), ["bench-review"])
  assert_eq(@bench.regressions(row("v1", review="blocked"), blocked), [])
}

///|
test "a changed capture alone is no task, and the row lists it" {
  let after = row("v2", pixels={
    "List/empty@macOS": 0.0,
    "List/many@macOS": 0.02,
  })
  assert_eq(@bench.regressions(row("v1"), after), [])
  assert_eq(after.changed(), ["List/many@macOS"])
}

///|
test "every task names its fixture and how to run the benchmark" {
  let tasks = @bench.regressions(row("v1"), row("v2", captures=1))
  assert_eq(tasks[0].files, ["bench/pantry"])
  assert_true(tasks[0].accept.contains("cmd/benchmark"), msg=tasks[0].accept)
}

///|
test "the latest two rows of each project are compared" {
  let record : @bench.Record = {
    rows: [
      row("v1"),
      row("v1", project="plant-care"),
      row("v2", captures=1),
      row("v2", project="plant-care"),
      row("v3", project="plant-care", review="blocked"),
    ],
  }
  let tasks = record.regressions()
  assert_eq(kinds(tasks), ["bench-captures", "bench-review"])
  assert_true(tasks[1].summary.contains("plant-care"))
  // A project measured once is compared with nothing.
  assert_eq(({ rows: [row("v1")], } : @bench.Record).regressions(), [])
}

///|
test "a record reads back as written" {
  let record : @bench.Record = { rows: [row("v1", pixels={ "a": 0.5 })], }
  let back : @bench.Record = @json.from_json(
    @json.parse(ToJson::to_json(record).stringify()),
  )
  assert_eq(back, record)
}

///|
test "a row measured again keeps each step's faster time, and the rest of the later" {
  let first = row(
    "v2",
    seconds={ "check": 40.0, "evidence macOS": 50.0 },
    captures=60,
  )
  let again = row(
    "v2",
    seconds={ "check": 22.0, "evidence macOS": 51.0, "evidence rest": 0.1 },
    captures=59,
  )
  let fastest = first.fastest(again)
  assert_eq(fastest.seconds, {
    "check": 22.0,
    "evidence macOS": 50.0,
    "evidence rest": 0.1,
  })
  assert_eq(fastest.captures, 59)
}

///|
test "only a slower step asks for the row measured again" {
  let before = row("v1")
  assert_true(
    @bench.slower(
      before,
      row("v2", seconds={ "check": 40.0, "evidence macOS": 50.0 }),
    ),
  )
  assert_false(@bench.slower(before, row("v2", captures=1)))
  assert_false(@bench.slower(before, row("v2")))
}
