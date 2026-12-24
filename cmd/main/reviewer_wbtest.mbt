///|
/// The environment of a user who set no reviewer, on a host whose PATH
/// holds only the stand-ins in `dir` and the system's own programs, so this
/// host's engines are never reached.
fn unset(dir : String) -> Map[String, String] {
  {
    "TIDE_XCODE_REVIEWER": "",
    "TIDE_XCODE_REVIEWER_ENGINE": "",
    "TIDE_XCODE_REVIEWER_LOG": "",
    "PATH": "\{dir}:/usr/bin:/bin",
    "TMPDIR": dir,
  }
}

///|
/// Writes the stand-in program `name` in `dir`: `body` after its `dir` is
/// set to where it lies.
async fn stand_in(dir : String, name : String, body : String) -> Unit {
  let path = "\{dir}/\{name}"
  @fs.write_text(path, "#!/bin/sh\ndir=$(dirname \"$0\")\n\{body}\n")
  let _ = @process.run("chmod", ["+x", path])
}

///|
/// A stand-in `stablehand`: `pick` answers what `STABLEHAND_PICK` holds,
/// `run` keeps the arguments it was started with and runs the command after
/// them.
let stablehand : String =
  #|[ "$1" = pick ] && { echo "$STABLEHAND_PICK"; exit 0; }
  #|printf '%s ' "$1" "$2" "$3" "$4" "$5" >"$dir/stablehand-args"
  #|shift 4
  #|exec "$@"

///|
/// A stand-in engine, whose last `-p` or only prompt argument names its
/// scratch directory: it keeps its arguments and `$TMPDIR`, and makes a file
/// there as a reviewer makes a montage.
let engine : String =
  #|printf '%s\n' "$@" >"$dir/args"
  #|printf '%s' "$TMPDIR" >"$dir/tmpdir"
  #|pwd >"$dir/cwd"
  #|echo x >"$TMPDIR/montage.png"
  #|

///|
/// What `tide-xcode reviewer` answers `question` in `env`: its exit code and
/// its JSON.
async fn put(
  env : Map[String, String],
  question~ : String = "{\"instructions\": \"judge\"}",
) -> (Int32, Json) {
  let exe = binary()
  @scratch.with_dir("question", async fn(dir) {
    let input = "\{dir}/question.json"
    @fs.write_text(input, question)
    let ran = @process.run(
      exe,
      ["reviewer"],
      extra_env=env,
      stdin=FromFile(input),
      stdout=Collect,
      stderr=Collect,
      accepted_exit_code=_ => true,
    )
    (ran.exit_code, @json.parse(ran.stdout_text()))
  })
}

///|
/// The first fault's message of a refusal.
fn said(json : Json) -> String {
  guard field(json, "faults") is Array([fault, ..]) &&
    field(fault, "message") is String(message) else {
    json.stringify()
  }
  message
}

///|
async test "with no reviewer set, doctor names the built-in one's engine: stablehand's pick, else the first found, or the one asked for" {
  let exe = binary()
  let named = async fn(
    programs : Array[String],
    pick : String,
    engine : String,
  ) {
    @scratch.with_dir("engines", async fn(dir) {
      for program in programs {
        stand_in(
          dir,
          program,
          if program == "stablehand" {
            stablehand
          } else {
            "exit 1"
          },
        )
      }
      let env = unset(dir)
      env["STABLEHAND_PICK"] = pick
      env["TIDE_XCODE_REVIEWER_ENGINE"] = engine
      let (code, out) = tide(exe, ["doctor"], env~)
      assert_eq(code, 0)
      field(out, "reviewer")
    })
  }
  let all = ["claude", "codex", "agy"]
  let kept = [..all, "stablehand"]
  let agy = "{\"engine\": \"agy\", \"account\": \"a\"}"
  let claude = "{\"engine\": \"claude-code\", \"account\": \"a\"}"
  let cases : Array[(Array[String], String, String, Json)] = [
    (all, "", "", "built-in: claude"),
    (["codex", "agy"], "", "", "built-in: codex"),
    (["agy"], "", "", "built-in: agy"),
    (all, "", "agy", "built-in: agy"),
    (kept, agy, "", "built-in: agy, through stablehand"),
    (kept, claude, "", "built-in: claude, through stablehand"),
    // It keeps no account of these engines, or none with room.
    (kept, "{\"none\": true}", "", "built-in: claude"),
    (["stablehand"], claude, "", Json::null()),
    (["claude"], "", "agy", Json::null()),
    (["claude"], "", "gpt", Json::null()),
  ]
  for c in cases {
    assert_eq(named(c.0, c.1, c.2), c.3)
  }
}

///|
async test "with no reviewer set and no engine, doctor and review run name the engines looked for" {
  let exe = binary()
  @scratch.with_dir("no-engine", async fn(dir) {
    let env = unset(dir)
    guard doctor(exe, env) is Array([finding]) else { fail("not one finding") }
    let (_, request) = tide(
      exe,
      ["review", "request", ..change("r2", "r2", base="r1")],
    )
    let (code, refusal) = tide(
      exe,
      ["review", "run", "--request", save(dir, "request.json", request)],
      env~,
    )
    assert_eq((code, code_of(refusal)), (10, "reviewer_unavailable"))
    let want = "no reviewer: none of `claude`, `codex`, `agy` is on PATH, and TIDE_XCODE_REVIEWER is not set"
    assert_eq(field(finding, "finding"), Json::string(want))
    assert_eq(said(refusal), want)
  })
}

///|
async test "review run with no reviewer set records the verdict of each engine alone on PATH" {
  let exe = binary()
  guard @env.current_dir() is Some(here) else { fail("no current directory") }
  let (_, request) = tide(
    exe,
    ["review", "request", ..change("r2", "r2", base="r1")],
  )
  for engine in ["claude", "codex", "agy"] {
    @scratch.with_dir("built-in", async fn(dir) {
      // Answers as the fixtures' reviewer does, the request read from the
      // file its prompt names.
      stand_in(
        dir,
        engine,
        "request=$(printf '%s' \"$*\" | sed -n 's/.*The file \\(.*\\.json\\) holds.*/\\1/p')\nexec sh '\{here}/\{fixtures}/reviewer.sh' <\"$request\"",
      )
      let (code, record) = tide(
        exe,
        ["review", "run", "--request", save(dir, "request.json", request)],
        env=unset(dir),
      )
      assert_eq(code, 0, msg=record.stringify())
      assert_eq(field(record, "kind"), "tide-xcode.review")
      assert_eq(field(record, "reviewer"), Json::string("built-in: \{engine}"))
    })
  }
}

///|
async test "the built-in reviewer works in a scratch directory of its own, gone as it ends, green or by TERM" {
  for last in ["", "kill -TERM $(ps -o ppid= -p $PPID)"] {
    @scratch.with_dir("reviewer", async fn(dir) {
      stand_in(
        dir,
        "claude",
        engine + "echo '{\"kind\": \"verdict\"}'\n" + last,
      )
      let (code, out) = put(unset(dir))
      if last == "" {
        assert_eq((code, out), (0, { "kind": "verdict" }))
      } else {
        assert_eq(code_of(out), "reviewer_unavailable")
      }
      let scratch = @fs.read_text("\{dir}/tmpdir")
      let args = @fs.read_text("\{dir}/args")
      assert_true(args.contains("only under \{scratch}"), msg=args)
      assert_true(args.contains("\"sandbox\":{\"enabled\":true"), msg=args)
      // Its commands are held by the sandbox alone, so it never runs without
      // one; its Write by the rule, to the scratch directory.
      assert_true(args.contains("\"failIfUnavailable\":true"), msg=args)
      assert_true(args.contains("\"allowUnsandboxedCommands\":false"), msg=args)
      assert_true(
        args.contains(
          "--allowedTools\nRead\nBash\nEdit(/\{scratch}/**)\n--permission-mode\ndontAsk\n",
        ),
        msg=args,
      )
      assert_false(args.contains("bypassPermissions"), msg=args)
      let cwd = @fs.read_text("\{dir}/cwd").trim().to_owned()
      assert_true(cwd.has_suffix(scratch), msg=cwd)
      assert_false(@fs.exists(scratch), msg=scratch)
    })
  }
}

///|
async test "agy is refused every command and write" {
  @scratch.with_dir("agy", async fn(dir) {
    stand_in(dir, "agy", engine + "echo '{\"winner\": \"A\"}'")
    assert_eq(put(unset(dir)), (0, { "winner": "A" }))
    let args = @fs.read_text("\{dir}/args")
    assert_true(
      args.contains("\"deny\":[\"command(*)\",\"write_file(*)\"]"),
      msg=args,
    )
  })
}

///|
async test "codex alone is asked in its own sandbox, and answers" {
  @scratch.with_dir("codex", async fn(dir) {
    stand_in(
      dir,
      "codex",
      engine + "echo 'session banner' >&2\necho '{\"winner\": \"A\"}'",
    )
    assert_eq(put(unset(dir)), (0, { "winner": "A" }))
    let args = @fs.read_text("\{dir}/args")
    assert_true(
      args.has_prefix("exec\n") && args.contains("--sandbox\nworkspace-write\n"),
      msg=args,
    )
  })
}

///|
async test "the built-in reviewer starts through stablehand, without the host's kept flags" {
  @scratch.with_dir("stablehand", async fn(dir) {
    stand_in(dir, "stablehand", stablehand)
    stand_in(dir, "claude", "echo '{}'")
    let env = unset(dir)
    env["STABLEHAND_PICK"] = "{\"engine\": \"claude-code\"}"
    assert_eq(put(env).0, 0)
    assert_eq(
      @fs.read_text("\{dir}/stablehand-args"),
      "run --bare --engine claude-code claude ",
    )
  })
}

///|
async test "what the reviewer prints beside its JSON is dropped, and quoted when there is no JSON" {
  @scratch.with_dir("prose", async fn(dir) {
    stand_in(
      dir,
      "claude",
      (
        #|echo 'Here is my verdict:'
        #|echo '```json'
        #|echo '{"kind": "verdict"}'
        #|echo '```'
      ),
    )
    assert_eq(put(unset(dir)), (0, { "kind": "verdict" }))
    stand_in(
      dir,
      "claude",
      (
        #|echo "You've hit your weekly limit"
        #|echo 'Invalid API key' >&2
      ),
    )
    let (code, out) = put(unset(dir))
    assert_eq((code, code_of(out)), (10, "reviewer_unavailable"))
    let message = said(out)
    assert_true(message.contains("You've hit your weekly limit"), msg=message)
    assert_true(message.contains("Invalid API key"), msg=message)
  })
}

///|
async test "the built-in reviewer keeps each request and answer where TIDE_XCODE_REVIEWER_LOG says" {
  @scratch.with_dir("log", async fn(dir) {
    stand_in(dir, "claude", "echo '{\"winner\": \"B\"}'")
    let log = "\{dir}/kept"
    let env = unset(dir)
    env["TIDE_XCODE_REVIEWER_LOG"] = log
    assert_eq(put(env).0, 0)
    let kept = @process.run(
      "sh",
      ["-c", "cat \"$1\"/*.json \"$1\"/*.out", "sh", log],
      stdout=Collect,
    )
    assert_eq(
      kept.stdout_text(),
      "{\"instructions\": \"judge\"}{\"winner\": \"B\"}\n",
    )
  })
}

///|
async test "reviewer asks the program TIDE_XCODE_REVIEWER names, and refuses a question that is no JSON" {
  @scratch.with_dir("named", async fn(dir) {
    stand_in(dir, "mine", "grep -q judge && echo '{\"from\": \"mine\"}'")
    let env = unset(dir)
    env["TIDE_XCODE_REVIEWER"] = "mine"
    assert_eq(put(env), (0, { "from": "mine" }))
    let (_, out) = put(env, question="judge these")
    assert_eq(code_of(out), "bad_input")
  })
}

///|
async test "a reviewer that answers whole and does not exit is answered within seconds, and nothing it started is left" {
  @scratch.with_dir("stall", async fn(dir) {
    for
      printed in [
        "printf '{\"winner\": \"A\"}'", "echo 'My verdict:'; echo '{\"winner\": \"A\"}'; echo 'That is {final}.' >&2",
        "echo '{\"winner\": \"A\"}'; sleep 1; echo; echo '{\"winner\": \"A\"}'",
      ] {
      stand_in(
        dir,
        "claude",
        engine + "sleep 1000 &\necho $$ $! >\"$dir/pids\"\n\{printed}\nwait",
      )
      let answer = @async.with_timeout(60_000, () => put(unset(dir)))
      assert_eq(answer, (0, { "winner": "A" }))
      let pids = @fs.read_text("\{dir}/pids").trim().to_owned()
      let left = @process.run(
        "/bin/ps",
        ["-o", "pid=,command=", "-p", pids.replace_all(old=" ", new=",")],
        stdout=Collect,
      )
      assert_eq(left.stdout_text(), "")
      let scratch = @fs.read_text("\{dir}/tmpdir")
      assert_false(@fs.exists(scratch), msg=scratch)
    }
  })
}

///|
/// A stand-in `stablehand` that keeps books: `run` starts the next account of
/// `$dir/accounts` with no limit booked, and names it on stderr as
/// stablehand does; `limit` books one; `pick` and `run` answer none once
/// every account has one.
let bookkeeper : String =
  #|touch "$dir/booked"
  #|account=$(grep -vxF -f "$dir/booked" "$dir/accounts" | head -n 1)
  #|none='{"none": true, "error": "none", "code": "none_picked", "until": "2026-12-24T10:30:00Z", "why": [{"reason": "limit"}]}'
  #|case $1 in
  #|pick) [ -n "$account" ] && echo "{\"engine\": \"claude-code\", \"account\": \"$account\"}" || echo "$none" ;;
  #|status) grep -qxF "$2" "$dir/booked" && echo '{"accounts": [{"limit": {"at": "x"}}]}' || echo '{"accounts": [{"limit": null}]}' ;;
  #|limit) echo "$2" >>"$dir/booked" ;;
  #|run)
  #|  [ -n "$account" ] || { echo "$none"; exit 1; }
  #|  echo "$account" >>"$dir/started"
  #|  echo "stablehand: claude-code on $account (opus)" >&2
  #|  shift 4
  #|  STABLEHAND_ACCOUNT=$account exec "$@" ;;
  #|esac

///|
/// What claude prints at its account's limit, alone, exit 1.
let spent : String = "echo \"You've hit your monthly spend limit · your 5-hour limit resets 7:30pm (Asia/Tokyo)\"; exit 1"

///|
/// `tide-xcode` run with `args` on a host whose stablehand keeps `accounts`
/// and whose claude is `claude`: its exit code, its JSON, its stderr, the
/// accounts started and those booked at their limit.
async fn on_accounts(
  accounts : Array[String],
  claude : String,
  args : Array[String],
  input~ : Json = { "instructions": "judge" },
) -> (Int32, Json, String, String, String) {
  let exe = binary()
  @scratch.with_dir("accounts", async fn(dir) {
    stand_in(dir, "stablehand", bookkeeper)
    stand_in(dir, "claude", claude)
    @fs.write_text("\{dir}/accounts", accounts.join("\n") + "\n")
    let path = save(dir, "input.json", input)
    let ran = @process.run(
      exe,
      args.map(arg => if arg == "INPUT" { path } else { arg }),
      extra_env=unset(dir),
      stdin=FromFile(path),
      stdout=Collect,
      stderr=Collect,
      accepted_exit_code=_ => true,
    )
    let kept = async fn(name : String) {
      let path = "\{dir}/\{name}"
      if @fs.exists(path) {
        @fs.read_text(path)
      } else {
        ""
      }
    }
    (
      ran.exit_code,
      @json.parse(ran.stdout_text()),
      ran.stderr_text(),
      kept("started"),
      kept("booked"),
    )
  })
}

///|
async test "a reviewer whose account met its usage limit is asked once more on the next account stablehand picks, said on stderr" {
  let (code, out, err, started, booked) = on_accounts(
    ["one", "two"],
    "[ \"$STABLEHAND_ACCOUNT\" = one ] && { \{spent}; }\necho '{\"winner\": \"A\"}'",
    ["reviewer"],
  )
  assert_eq((code, out), (0, { "winner": "A" }))
  assert_eq((started, booked), ("one\ntwo\n", "one\n"))
  assert_true(
    err.contains("monthly spend limit") && err.contains("asking once more"),
    msg=err,
  )
}

///|
async test "with no account left, or a second at its limit, the refusal says it is a usage limit and when it lifts, not that no reviewer is on PATH" {
  for
    c in [
      (["one"], "one\n"),
      (["one", "two"], "one\ntwo\n"),
      (["one", "two", "three"], "one\ntwo\n"),
    ] {
    let (code, out, _, started, booked) = on_accounts(c.0, spent, ["reviewer"])
    assert_eq((code, code_of(out)), (10, "reviewer_unavailable"))
    assert_eq((started, booked), (c.1, c.1))
    let message = said(out)
    assert_true(
      message.contains("is at its usage limit") &&
      message.contains("resets 7:30pm (Asia/Tokyo)"),
      msg=message,
    )
    assert_eq(
      message.contains("2026-12-24T10:30:00Z"),
      c.0.length() < 3,
      msg=message,
    )
    guard field(out, "faults") is Array([fault, ..]) &&
      field(fault, "fix") is String(fix) else {
      fail("no fix")
    }
    assert_true(fix.has_prefix("wait until the limit lifts"), msg=fix)
  }
}

///|
async test "codex's limit, the last of what it says on stderr, is asked again on another account too" {
  let (code, out, _, started, booked) = on_accounts(
    ["one", "two"],
    "[ \"$STABLEHAND_ACCOUNT\" = one ] && { for i in 1 2 3 4 5 6 7; do echo \"line $i\" >&2; done; echo \"ERROR: You've hit your usage limit.\" >&2; exit 1; }\necho '{}'",
    ["reviewer"],
  )
  assert_eq((code, out), (0, {}))
  assert_eq((started, booked), ("one\ntwo\n", "one\n"))
}

///|
async test "a reviewer's words that quote a limit among others are no limit" {
  let (code, out, _, started, booked) = on_accounts(
    ["one", "two"],
    "echo 'The banner reads:'; echo \"You've hit your weekly limit\"",
    ["reviewer"],
  )
  assert_eq((code, code_of(out)), (10, "reviewer_unavailable"))
  assert_eq((started, booked), ("one\n", ""))
}

///|
async test "review run asks a verdict and its comparisons again on another account, and says a usage limit when none is left" {
  let exe = binary()
  guard @env.current_dir() is Some(here) else { fail("no current directory") }
  let (_, request) = tide(
    exe,
    ["review", "request", ..change("r2", "r2", base="r1")],
  )
  let run = ["review", "run", "--request", "INPUT"]
  let answers = "request=$(printf '%s' \"$*\" | sed -n 's/.*The file \\(.*\\.json\\) holds.*/\\1/p')\nexec sh '\{here}/\{fixtures}/reviewer.sh' <\"$request\""
  let (code, record, err, _, booked) = on_accounts(
    ["one", "two"],
    "[ \"$STABLEHAND_ACCOUNT\" = one ] && { \{spent}; }\n\{answers}",
    run,
    input=request,
  )
  assert_eq(code, 0, msg=err)
  assert_eq(field(record, "kind"), "tide-xcode.review")
  assert_true(booked.contains("one\n") && !booked.contains("two"), msg=booked)
  let (code, out, _, _, _) = on_accounts(["one"], spent, run, input=request)
  assert_eq((code, code_of(out)), (10, "reviewer_unavailable"))
  assert_true(said(out).contains("is at its usage limit"), msg=said(out))
}
