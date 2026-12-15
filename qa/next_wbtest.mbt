///|
/// A run of scripts/qa-trial-next.sh against a stand-in tide-xcode that
/// answers `version` to `--version`, a record holding a trial of each of
/// `trialed`, and a stand-in factorium whose tracker holds issues titled
/// `titles` (closed) and `open` (open); with `refuse`, its first `issue add`
/// is refused with that message as `maybe_duplicate`; with `down`, it
/// refuses every command. With `cut`, it runs as the cut's step runs it,
/// `--cut <cut>`. Answers its exit code, its stdout parsed, and the
/// arguments of each `issue add`, one line each, a blank line after each
/// call.
async fn next(
  version : String,
  trialed : Array[String],
  titles~ : Array[String] = [],
  open~ : Array[String] = [],
  refuse? : String,
  cut? : String,
  down~ : Bool = false,
) -> (Int32, Json, String) {
  @scratch.with_dir("qa", async fn(dir) {
    let tool = "\{dir}/tide-xcode"
    @fs.write_text(tool, "#!/bin/sh\necho 'tide-xcode \{version}'\n")
    let record = "\{dir}/trials.jsonl"
    @fs.write_text(
      record,
      trialed
      .map(v => "{\"version\": \"\{v}\", \"app\": \"a\", \"total_s\": 1}\n")
      .join(""),
    )
    @fs.write_text(
      "\{dir}/issues.json",
      Json::array(
        titles.map(t => {
          "number": 1,
          "title": Json::string(t),
          "status": "closed",
        }) +
        open.map(t => {
          "number": 2,
          "title": Json::string(t),
          "status": "ready",
        }),
      ).stringify(),
    )
    match refuse {
      Some(message) =>
        @fs.write_text(
          "\{dir}/refusal.json",
          (
            {
              "error": {
                "code": "maybe_duplicate",
                "message": Json::string(message),
              },
            } : Json).stringify(),
        )
      None => ()
    }
    @fs.write_text("\{dir}/added", "")
    let factorium = "\{dir}/factorium"
    @fs.write_text(
      factorium,
      (
        #|#!/bin/sh
        #|dir=$(dirname "$0")
        #|[ ! -f "$dir/down" ] || { echo 'database is locked'; exit 1; }
        #|case "$1 $2" in
        #|"issue list") cat "$dir/issues.json" ;;
        #|"issue add")
        #|    printf '%s\n' "$@" "" >>"$dir/added"
        #|    if [ -f "$dir/refusal.json" ]; then
        #|        mv "$dir/refusal.json" "$dir/refused"
        #|        cat "$dir/refused"
        #|        exit 1
        #|    fi
        #|    echo '{"number": 106}' ;;
        #|*) exit 2 ;;
        #|esac
      ),
    )
    if down {
      @fs.write_text("\{dir}/down", "")
    }
    let _ = @process.run("chmod", ["+x", tool, factorium])
    let args = match cut {
      Some(v) => ["scripts/qa-trial-next.sh", "--cut", v, record]
      None => ["scripts/qa-trial-next.sh", record]
    }
    let ran = @process.run(
      "sh",
      args,
      extra_env={ "TIDE_XCODE": tool, "FACTORIUM": factorium },
      stdin=Empty,
      stdout=Collect,
      stderr=Collect,
      accepted_exit_code=_ => true,
    )
    let out = ran.stdout_text()
    let json = @json.parse(out) catch {
      _ => fail("not JSON, exit \{ran.exit_code}: \{out} \{ran.stderr_text()}")
    }
    let added = @fs.read_text("\{dir}/added")
    (ran.exit_code, json, added)
  })
}

///|
let none : Json = { "by": "tide-xcode qa-trial", "tasks": [] }

///|
async test "a released version newer than the last trial's is filed as its own issue, QA trial of it" {
  let (code, json, added) = next("0.1.17", ["0.1.5", "0.1.16", "0.1.9"])
  assert_eq((code, json), (0, none))
  let args = added.split("\n").map(s => s.to_owned()).to_array()
  assert_eq(args[0:3].to_owned(), ["issue", "add", "tide-xcode"])
  assert_eq(args[3], "QA trial of v0.1.17")
  assert_eq(args[4], "--body-file")
  assert_eq(args[6:9].to_owned(), ["--goal", "11", "--ahead"])
  assert_eq(added.split("\n\n").to_array().length(), 2) // one call
}

///|
async test "a version with an issue on the tracker, open or closed, files nothing" {
  let (code, json, added) = next("0.1.18", ["0.1.13"], titles=[
    "Mutants of a..b", "QA trial of v0.1.18",
  ])
  assert_eq((code, json, added), (0, none, ""))
}

///|
async test "an open trial of any version files nothing, so trials do not pile up" {
  for cut in [None, Some("v0.1.19")] {
    let (code, json, added) = next(
      "0.1.18",
      ["0.1.13"],
      open=["QA trial of v0.1.15"],
      cut?,
    )
    assert_eq((code, json, added), (0, none, ""))
  }
}

///|
async test "an open issue only titled like a trial does not stop the filing" {
  let (_, _, added) = next("0.1.18", ["0.1.13"], open=[
    "QA trial of each version is Task 32 of 32",
  ])
  assert_true(added.contains("QA trial of v0.1.18"))
}

///|
async test "the cut files its own version, newer than the one installed yet" {
  let (code, json, added) = next("0.1.26", ["0.1.22"], cut="v0.1.27")
  assert_eq((code, json), (0, none))
  assert_true(added.contains("QA trial of v0.1.27"), msg=added)
}

///|
async test "the cut is not turned red by a tracker that refuses" {
  let (code, json, added) = next("0.1.26", ["0.1.22"], cut="v0.1.27", down=true)
  assert_eq((code, json, added), (0, none, ""))
}

///|
async test "the tasks line is red on a tracker that refuses" {
  let (code, _, _) = next("0.1.26", ["0.1.22"], down=true) catch {
    _ => (1, none, "")
  }
  assert_true(code != 0)
}

///|
async test "an issue of another version does not stop the filing" {
  let (_, _, added) = next("0.1.18", ["0.1.13"], titles=["QA trial of v0.1.17"])
  assert_true(added.contains("QA trial of v0.1.18"))
}

///|
async test "maybe_duplicate is answered naming each listed issue distinct" {
  // factorium's maybe_duplicate message, as its duplicates.rs words it.
  let message = [
    "tide-xcode has open issues other workers filed in the last `duplicate_window`; one may be what you file. Answer each:",
    "- tide-xcode#98 \"A review request\", filed 2026-12-14 from tide-xcode#97:",
    "    Based on tide-xcode", "- tide-xcode#101 \"Warnings\", filed 2026-12-14 from tide-xcode#96:",
    "    Based on tide-xcode", "Either comment on it instead (`issue comment`); or file anyway naming each listed issue distinct, with why: `--distinct-from \"N: why\"`, once for each.",
  ].join("\n")
  let (code, json, added) = next("0.1.18", ["0.1.13"], refuse=message)
  assert_eq((code, json), (0, none))
  let calls = added.split("\n\n").to_array()
  assert_eq(calls.length(), 3) // two calls
  assert_false(calls[0].contains("--distinct-from"))
  assert_true(
    calls[1].contains("--distinct-from\n98: not a QA trial of v0.1.18"),
    msg=calls[1].to_owned(),
  )
  assert_true(
    calls[1].contains("--distinct-from\n101: not a QA trial of v0.1.18"),
  )
}

///|
async test "a version trialed already, or older, files nothing" {
  for case in [("0.1.16", ["0.1.16"]), ("0.1.10", ["0.1.9", "0.1.16"])] {
    let (code, json, added) = next(case.0, case.1)
    assert_eq((code, json, added), (0, none, ""))
  }
}

///|
async test "versions compare by number, not as text" {
  let (_, _, added) = next("0.1.10", ["0.1.9"])
  assert_true(added.contains("QA trial of v0.1.10"))
}

///|
async test "an empty record trials the installed version" {
  let (_, _, added) = next("0.2.0", [])
  assert_true(added.contains("QA trial of v0.2.0"))
}

///|
async test "a build that is no release files nothing" {
  let (code, json, added) = next("0.1.17+3.gabc1234", ["0.1.16"])
  assert_eq((code, json, added), (0, none, ""))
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
