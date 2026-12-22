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
