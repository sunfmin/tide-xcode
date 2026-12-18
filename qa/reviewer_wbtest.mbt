///|
/// scripts/qa-reviewer.sh on a request, against a stand-in `claude` that
/// keeps the prompt it was given, makes a file in `$TMPDIR` as a reviewer
/// makes a montage, then prints `answer` and ends by `last`. With
/// `stablehand`, a stand-in `stablehand` beside it keeps the arguments it
/// was started with and runs the command after them, as `stablehand run`
/// does on the account it picks. The PATH holds only the stand-ins and the
/// system's own programs, so the host's stablehand is never reached. Answers
/// its stdout, its stderr, the prompt, the stand-in's `$TMPDIR`, whether that
/// directory is still there, and stablehand's arguments ("" when it was not
/// started).
async fn reviewed(
  last : String,
  answer~ : String = "echo '{\"kind\": \"verdict\"}'\n",
  stablehand~ : Bool = false,
) -> (String, String, String, String, Bool, String) {
  @scratch.with_dir("reviewer", async fn(dir) {
    if stablehand {
      let path = "\{dir}/stablehand"
      @fs.write_text(
        path,
        (
          #|#!/bin/sh
          #|printf '%s ' "$1" "$2" "$3" "$4" >"$(dirname "$0")/stablehand-args"
          #|echo 'stablehand: claude-code on claude-other (opus)' >&2
          #|shift 3
          #|exec "$@"
          #|
        ),
      )
      let _ = @process.run("chmod", ["+x", path])
    }
    let claude = "\{dir}/claude"
    @fs.write_text(
      claude,
      (
        #|#!/bin/sh
        #|dir=$(dirname "$0")
        #|printf '%s' "$2" >"$dir/prompt"
        #|printf '%s' "$TMPDIR" >"$dir/tmpdir"
        #|echo x >"$TMPDIR/montage.png"
        #|
      ) +
      answer +
      last,
    )
    let _ = @process.run("chmod", ["+x", claude])
    let ran = @process.run(
      "sh",
      [
        "-c", "PATH=\"$1:/usr/bin:/bin\" exec sh scripts/qa-reviewer.sh", "sh", dir,
      ],
      extra_env={ "QA_REVIEWER_LOG": "\{dir}/log", "TMPDIR": dir },
      stdin=Empty,
      stdout=Collect,
      stderr=Collect,
      accepted_exit_code=_ => true,
    )
    let scratch = @fs.read_text("\{dir}/tmpdir")
    let args = "\{dir}/stablehand-args"
    (
      ran.stdout_text(),
      ran.stderr_text(),
      @fs.read_text("\{dir}/prompt"),
      scratch,
      @fs.exists(scratch),
      if @fs.exists(args) {
        @fs.read_text(args)
      } else {
        ""
      },
    )
  })
}

///|
async test "a reviewer is told its scratch directory, which is gone as it ends, green or by TERM" {
  for last in ["", "kill -TERM $PPID"] {
    let (out, _, prompt, scratch, left, _) = reviewed(last)
    if last == "" {
      assert_eq(out, "{\"kind\": \"verdict\"}\n")
    }
    assert_true(prompt.contains("only under \{scratch}"), msg=prompt)
    assert_false(left, msg=scratch)
  }
}

///|
async test "what a reviewer prints that is no JSON, a usage limit or an auth error, reaches stderr" {
  let (out, err, _, _, _, _) = reviewed(
    "",
    answer=(
      #|echo "You've hit your weekly limit"
      #|echo 'Invalid API key' >&2
      #|
    ),
  )
  assert_eq(out, "")
  assert_true(err.contains("You've hit your weekly limit"), msg=err)
  assert_true(err.contains("Invalid API key"), msg=err)
}

///|
async test "prose a reviewer prints before its JSON reaches stderr, the JSON alone stdout" {
  let (out, err, _, _, _, _) = reviewed(
    "",
    answer=(
      #|echo 'Here is my verdict:'
      #|echo '```json'
      #|echo '{"kind": "verdict"}'
      #|echo '```'
      #|
    ),
  )
  assert_eq(out, "{\"kind\": \"verdict\"}\n")
  assert_true(err.contains("Here is my verdict:"), msg=err)
}

///|
async test "a reviewer starts through stablehand where it is installed, else on claude's own login" {
  let (out, err, _, _, _, args) = reviewed("", stablehand=true)
  assert_eq(out, "{\"kind\": \"verdict\"}\n")
  assert_eq(args, "run --engine claude-code claude ")
  assert_true(err.contains("stablehand: claude-code on claude-other"), msg=err)
  let (out, _, _, _, _, args) = reviewed("")
  assert_eq(out, "{\"kind\": \"verdict\"}\n")
  assert_eq(args, "")
}
