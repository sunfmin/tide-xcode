///|
/// What scripts/qa-trial-next.sh prints when the installed tide-xcode
/// answers `version` to `--version` and the record holds a trial of each of
/// `trialed`: its exit code and its stdout, parsed.
async fn next(version : String, trialed : Array[String]) -> (Int32, Json) {
  let dir = @fs.tmpdir(prefix="tide-xcode-qa")
  defer (@fs.remove(dir, recursive=true) catch { _ => () })
  let tool = "\{dir}/tide-xcode"
  @fs.write_text(tool, "#!/bin/sh\necho 'tide-xcode \{version}'\n")
  let _ = @process.run("chmod", ["+x", tool])
  let record = "\{dir}/trials.jsonl"
  @fs.write_text(
    record,
    trialed
    .map(v => "{\"version\": \"\{v}\", \"app\": \"a\", \"total_s\": 1}\n")
    .join(""),
  )
  let ran = @process.run(
    "sh",
    ["scripts/qa-trial-next.sh", record],
    extra_env={ "TIDE_XCODE": tool },
    stdin=Empty,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  let out = ran.stdout_text()
  let json = @json.parse(out) catch {
    _ => fail("not JSON, exit \{ran.exit_code}: \{out} \{ran.stderr_text()}")
  }
  (ran.exit_code, json)
}

///|
/// The summaries of the tasks `json` lists.
fn summaries(json : Json) -> Array[String] {
  guard json is Object(o) && o.get("tasks") is Some(Array(tasks)) else {
    return ["no tasks array"]
  }
  tasks.map(t => {
    guard t is Object(t) && t.get("summary") is Some(String(s)) else { "" }
    s
  })
}

///|
async test "a released version newer than the last trial's is one task, QA trial of it" {
  let (code, json) = next("0.1.17", ["0.1.5", "0.1.16", "0.1.9"])
  assert_eq(code, 0)
  assert_eq(summaries(json).length(), 1)
  assert_true(summaries(json)[0].has_prefix("QA trial of v0.1.17"))
  guard json is Object(o) && o.get("tasks") is Some(Array([Object(task)])) else {
    fail("no task")
  }
  assert_eq(task.get("kind"), Some(Json::string("qa-trial")))
  for key in ["files", "steps", "accept"] {
    assert_true(task.get(key) is Some(Array(_)), msg=key)
  }
}

///|
async test "a version trialed already, or older, is no task" {
  for case in [("0.1.16", ["0.1.16"]), ("0.1.10", ["0.1.9", "0.1.16"])] {
    let (code, json) = next(case.0, case.1)
    assert_eq((code, summaries(json)), (0, []))
  }
}

///|
async test "versions compare by number, not as text" {
  let (_, json) = next("0.1.10", ["0.1.9"])
  assert_eq(summaries(json).length(), 1)
}

///|
async test "an empty record trials the installed version" {
  let (_, json) = next("0.2.0", [])
  assert_eq(summaries(json).length(), 1)
}

///|
async test "a build that is no release is no task" {
  let (code, json) = next("0.1.17+3.gabc1234", ["0.1.16"])
  assert_eq((code, summaries(json)), (0, []))
}

///|
async test "no tide-xcode installed is red, not silence" {
  let ran = @process.run(
    "sh",
    ["scripts/qa-trial-next.sh", "docs/qa/trials.jsonl"],
    extra_env={ "TIDE_XCODE": "/nonexistent/tide-xcode" },
    stdin=Empty,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  assert_true(ran.exit_code != 0)
}
