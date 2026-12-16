///|
/// What scripts/qa-clock.sh answers for the trial of issue 7 started at
/// epoch 1000 and read at 4000, against a stand-in factorium whose issue
/// has had the heavy runs `runs`: each when it was asked, granted and ended,
/// epoch seconds, None what has not happened yet.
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
      .join(", ")
    @fs.write_text(
      "\{dir}/issue.json",
      "{\"spent\": {\"attempts\": [{\"steps\": {\"heavy\": [\{heavy}]}}]}}",
    )
    let factorium = "\{dir}/factorium"
    @fs.write_text(
      factorium,
      (
        #|#!/bin/sh
        #|[ "$*" = "issue show tide-xcode 7 --steps" ] || exit 2
        #|cat "$(dirname "$0")/issue.json"
      ),
    )
    let _ = @process.run("chmod", ["+x", factorium])
    let ran = @process.run(
      "sh",
      ["scripts/qa-clock.sh", "7", "1000", "4000"],
      extra_env={ "FACTORIUM": factorium },
      stdin=Empty,
      stdout=Collect,
      stderr=Collect,
      accepted_exit_code=_ => true,
    )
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
