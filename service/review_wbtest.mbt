///|
/// What `reviewer_json` refuses `out` with, or a failure if it reads it.
fn json_refusal(out : String) -> String raise {
  let value = reviewer_json(out, "the verdict") catch {
    e => return e.message()
  }
  fail("read \{value.stringify()}")
}

///|
test "reviewer_json reads one object printed twice whose string holds an escaped quote and braces" {
  let one = "{\"said\":\"a \\\"}{\\\" b\"}"
  let value = reviewer_json("\{one}\n\{one}\n", "the verdict")
  assert_eq(value, { "said": "a \"}{\" b" })
}

///|
/// The answer of a built-in claude in a QA trial, its captures and findings
/// but one of each cut out.
let verdict_then_words : String =
  #|{"kind":"tide-xcode.verdict","version":1,"request":"fnv1a64:879ae3f6af105154","examined":["list/list-loading@iPadOS,1032x1376,light,en,large"],"findings":[{"severity":"review","guidance":["AD-006"],"capture":"list/list-loading@iPadOS,1032x1376,light,en,large","element":null,"finding":"The text repeats the button's words.","fix":"Keep the title, leaving Try Again to the button.","evidence":"Couldn’t Load the Survey is followed by The club’s survey didn’t arrive.","on_plan":false}]}
  #|
  #|The failed background job was only the montage helper: the sandbox blocked its download from `pypi.org`. It doesn't affect the review, because I opened all 32 captures directly instead. The JSON verdict above is final and unchanged.

///|
test "reviewer_json reads a verdict with words after it as that verdict" {
  let verdict = @review.Verdict::read(
    reviewer_json(verdict_then_words, "the verdict"),
  )
  assert_eq(verdict.request(), "fnv1a64:879ae3f6af105154")
}

///|
test "reviewer_json reads one object with words, a quote among them, on either side" {
  let value = reviewer_json(
    "It's 12\" wide: {\"a\":1} \nThat's \"all\".\n", "the verdict",
  )
  assert_eq(value, { "a": 1 })
}

///|
test "reviewer_json refuses an object it does not close, or that lost its head, whatever the words around" {
  for
    out in [
      "{\"a\":1}\n{\"a\":1}\n{\"a\":", "Here:\n{\"a\":{\"b\":1}", "{\"a\":{\"b\":1}\n\nThat is all.",
      "\"a\":{\"b\":1}}\n\nThat is all.", "Nothing to report.", "Set {a, b}.",
    ] {
    let message = json_refusal(out)
    assert_true(message.contains("is not JSON"), msg="\{out}: \{message}")
  }
}

///|
test "reviewer_json reads a raw line break, tab and carriage return in a string as them, words around the object or none" {
  let raw = "{\"said\":\"a \\\"b\\\"\r\n\tc\",\n\t\"n\":1}"
  for out in [raw, "Mine:\n\{raw}", "\{raw}\nThat is all.", "\{raw}\n\{raw}"] {
    assert_eq(
      reviewer_json(out, "the verdict"),
      { "said": "a \"b\"\r\n\tc", "n": 1 },
      msg=out,
    )
  }
}

///|
test "reviewer_json refuses a string never closed, a quote not escaped and an object cut short, a raw line break in them" {
  for
    out in [
      "{\"a\":\"b\nc}", "{\"a\":\"b\nc,\"d\":\"e\"}", "{\"a\":\"b\n\"c\" d\"}", "{\"a\":\"b\nc\"",
      "{\"a\":{\"b\":\"c\nd\"}\nThat is all.", "{\"a\":\"b\\\nc\"}",
    ] {
    let message = json_refusal(out)
    assert_true(message.contains("is not JSON"), msg="\{out}: \{message}")
  }
}

///|
test "reviewer_json refuses two objects that differ, words between them" {
  let message = json_refusal("First:\n{\"a\":1}\nNo, rather:\n{\"a\":2}\n")
  assert_true(
    message.contains("holds 2 JSON objects, and they differ"),
    msg=message,
  )
}

///|
test "reviewer_json names two long objects that differ by their heads, each with its length" {
  let long = "x".repeat(said_limit)
  let first = "{\"said\":\"\{long}\"}"
  let second = "{\"said\":\"y\{long}\"}"
  let message = json_refusal("\{first}\n\{second}\n")
  assert_true(
    message.contains("holds 2 JSON objects, and they differ"),
    msg=message,
  )
  assert_true(
    message.contains("…» (\{first.length()} characters)"),
    msg=message,
  )
  assert_true(
    message.contains("…» (\{second.length()} characters)"),
    msg=message,
  )
}

///|
/// What `ask_once` refuses the built-in reviewer with at a limit of 2 s, its
/// engine the shell script `body`, which writes the pids it holds to
/// `$dir/pids`; and which of those still run after.
async fn overrun(body : String) -> (String, String) {
  @scratch.with_dir("overrun", async fn(dir) {
    let claude = "\{dir}/claude"
    @fs.write_text(claude, "#!/bin/sh\ndir='\{dir}'\n\{body}\n")
    @process.run("chmod", ["+x", claude]) |> ignore
    let own = built_in(Claude, stablehand=false)
    let reviewer = {
      ..own,
      program: "/usr/bin/env",
      args: [
        "PATH=\{dir}:/usr/bin:/bin",
        "TMPDIR=\{dir}",
        "TIDE_XCODE_REVIEWER_LOG=",
        own.program,
        ..own.args,
      ],
    }
    let message = try
      ask_once(reviewer, "{}", input="\{dir}/question.json", limit=2000)
    catch {
      Stop(Refused(error~, ..)) => error
      e => raise e
    } noraise {
      (out, _) => fail("answered \{out}")
    }
    let pids = @fs.read_text("\{dir}/pids").trim().to_owned()
    let left = @process.run(
      "/bin/ps",
      ["-o", "pid=,command=", "-p", pids.replace_all(old=" ", new=",")],
      stdout=Collect,
    )
    (message, left.stdout_text())
  })
}

///|
async test "a reviewer ended at its limit is refused with the bytes it printed, and nothing it started is left, one that ignores TERM too" {
  let held = "sleep 1000 &\necho $$ $! >\"$dir/pids\"\n"
  // Cut inside a character, as a limit may cut it: still refused as late, not
  // as no UTF-8.
  let (message, left) = overrun(held + "printf '{\"a\": \"half\\342'\nwait")
  assert_true(
    message.contains("12 bytes, no whole JSON object, within 2 s"),
    msg=message,
  )
  assert_eq(left, "")
  let (message, left) = overrun("trap '' TERM\n" + held + "wait")
  assert_true(message.contains("answered nothing within 2 s"), msg=message)
  assert_eq(left, "")
}

///|
test "a reviewer's output holds its answer once the object is whole, and not while it ends inside a character" {
  let out = Buffer()
  out.write_bytesview(b"{\"a\":1}\n")
  assert_true(holds_answer(out))
  out.write_bytesview(b"That\xe2\x80")
  assert_false(holds_answer(out))
}

///|
async test "end_tree lets a process end by itself on TERM" {
  let child = @process.spawn_orphan(
    "/bin/sh",
    [
      "-c", "trap 'kill $!; echo ended; exit' TERM; sleep 1000 & echo ready; wait",
    ],
    stdout=Collect,
  )
  defer {
    child.stdout.close()
    child.close()
  }
  // Its trap is set once it says so.
  assert_true(child.stdout.read() is Some(_))
  end_tree(child.pid)
  let last = Buffer()
  collect(child.stdout, last)
  assert_eq(@utf8.decode(last.contents()), "ended\n")
}

///|
test "reviewer_json reads an object on lines of its own after words that hold braces" {
  let value = reviewer_json("Set {a, b} {.\n```json\n{\"a\":1}\n```\n", "x")
  assert_eq(value, { "a": 1 })
}
