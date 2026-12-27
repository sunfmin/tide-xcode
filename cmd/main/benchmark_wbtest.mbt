///|
async test "the benchmark prints JSON or a plan and separates help from usage errors" {
  let (code, paths, log) = run(
    ["run", "--build-only", "--target", "native", "cmd/benchmark"],
    exe="moon",
  )
  assert_eq(code, 0, msg=log)
  guard @json.parse(paths) is { "artifacts_path": [String(exe)], .. } else {
    fail(paths)
  }
  let (code, usage, err) = run(["-h"], exe~)
  assert_eq((code, err), (0, ""))
  assert_true(usage.has_prefix("usage: bench "))
  for args in [["help", "next"], ["--help"], ["next", "--help", "--bad"]] {
    assert_eq(run(args, exe~), (0, usage, ""))
  }
  for args in [["bad"], ["next", "--record"], ["next", "help"]] {
    assert_eq(run(args, exe~), (2, "", usage))
  }
  @scratch.with_dir("bench-next", async fn(dir) {
    let next = ["next", "--record", dir]
    let plan = next + ["--plan"]
    assert_eq(run(plan, exe~), (0, "", ""))
    let row = (version : String, captures : Int32) => {
      (
        $|{"project":"pantry","version":"\{version}","commit":"\{version}","captures":\{captures},
        $|"seconds":{},"uncovered":[],"failed":[],"crashes":[],"findings":{},
        $|"false_positives":[],"review":"pass","blocking":[],"pixels":{}}
      )
    }
    @fs.write_text(
      "\{dir}/record.json",
      "{\"rows\":[\{row("v1", 2)},\{row("v2", 1)}]}",
    )
    let answer = @service.benchmark_tasks({ "record": dir })
    let text = @service.benchmark_plan(answer)
    assert_true(text.has_prefix("=== bench-captures-1\n"))
    assert_eq(run(next, exe~), (0, answer.stringify() + "\n", ""))
    assert_eq(run(plan, exe~), (0, text, ""))
  })
}
