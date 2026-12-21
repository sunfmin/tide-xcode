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
test "reviewer_json refuses two objects and a third it does not close" {
  let message = json_refusal("{\"a\":1}\n{\"a\":1}\n{\"a\":")
  assert_false(message.contains("differ"), msg=message)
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
