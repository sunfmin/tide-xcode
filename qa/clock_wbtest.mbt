///|
/// What scripts/qa-clock.sh answers for a trial that started at epoch
/// 1000 and ended at 4000. Each recorded run gives the epochs when it was
/// requested, started and ended, with None for what has yet to happen.
async fn clock(runs : Array[(Int32, Int32?, Int32?)]) -> Json {
  @scratch.with_dir("clock", async fn(dir) {
    let ms = (at : Int32?) => {
      match at {
        Some(s) => "\{s}000"
        None => "null"
      }
    }
    let heavy = runs
      .map(r => {
        let (asked, started, ended) = r
        "{\"asked_at\": \{asked}000, \"started_at\": \{ms(started)}, \"ended_at\": \{ms(ended)}}"
      })
      .join("\n")
    let args = ["scripts/qa-clock.sh"]
    if !runs.is_empty() {
      let file = "\{dir}/runs.jsonl"
      @fs.write_text(file, heavy)
      args.append(["--runs", file])
    }
    let ran = @process.run(
      "sh",
      args + ["1000", "4000"],
      stdin=Empty,
      stdout=Collect,
      stderr=Collect,
      accepted_exit_code=_ => true,
    )
    assert_eq(ran.exit_code, 0, msg=ran.stderr_text())
    @json.parse(ran.stdout_text())
  })
}

///|
async test "waits side by side count once, and not while another run of the trial goes" {
  // Two waits over 1100-2000, the second on to 2500 while the first runs to
  // 2200: 900 s and 300 s.
  json_inspect(
    clock([(1100, Some(2000), Some(2200)), (1200, Some(2500), Some(2600))]),
    content={ "total_s": 3000, "queue_s": 1200, "work_s": 1800 },
  )
}

///|
async test "a run still queued waits until now, and what lies outside the trial is not counted" {
  json_inspect(
    clock([
      (500, Some(1300), Some(1400)),
      (3500, None, None),
      (4100, Some(4200), Some(4300)),
    ]),
    content={ "total_s": 3000, "queue_s": 800, "work_s": 2200 },
  )
}

///|
async test "a trial that queued nothing is all work" {
  json_inspect(clock([]), content={
    "total_s": 3000,
    "queue_s": 0,
    "work_s": 3000,
  })
}
