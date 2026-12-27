///|
/// Feed one JSON answer to the formatter exactly as the director's pipe does.
async fn plan_text(answer : Json, invalid~ : Bool = false) -> String {
  @scratch.with_dir("plan", async fn(dir) {
    let input = "\{dir}/tasks.json"
    @fs.write_text(input, answer.stringify())
    let ran = @process.run(
      "jq",
      ["-j", "-f", "scripts/plan.jq"],
      stdin=FromFile(input),
      stdout=Collect,
      stderr=Collect,
      accepted_exit_code=_ => true,
    )
    assert_eq(ran.exit_code != 0, invalid, msg=ran.stderr_text())
    if invalid {
      assert_true(ran.stderr_text().contains("invalid plan kind or file name"))
    }
    ran.stdout_text()
  })
}

///|
fn task(summary : String, file~ : String = "bench/pantry") -> Json {
  {
    "kind": "bench-slower",
    "files": [Json::string(file)],
    "summary": Json::string(summary),
    "steps": "Read bench/README.md and fix this regression.",
    "accept": "the step takes under 10 s.",
  }
}

///|
async test "a malformed task rejects the whole plan before printing any job" {
  let good = task("check")
  let bad = task("evidence", file="bench/bad,name")
  assert_eq(plan_text({ "tasks": [good, bad] }, invalid=true), "")
}

///|
async test "a plan prints each regression once, with distinct names even for two slower steps" {
  assert_eq(plan_text({ "tasks": [] }), "")
  let text = plan_text({
    "tasks": [task("check"), task("evidence\n=== diagnostic")],
  })
  assert_eq(
    text,
    [
      "=== bench-slower-1", "files: bench/pantry", "kind: bench-slower", "", "check",
      "", "Read bench/README.md and fix this regression.", "", "Done when the step takes under 10 s.",
      "", "=== bench-slower-2", "files: bench/pantry", "kind: bench-slower", "",
      "evidence", "> === diagnostic", "", "Read bench/README.md and fix this regression.",
      "", "Done when the step takes under 10 s.", "",
    ].join("\n"),
  )
}
