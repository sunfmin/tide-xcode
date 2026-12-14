///|
/// The field `key` of `json`, null when it has none.
fn get(json : Json, key : String) -> Json {
  guard json is Object(o) && o.get(key) is Some(v) else { Json::null() }
  v
}

///|
test "the verdict request moves each capture's elements and findings into a detail file, counts the findings by rule and leaves out approved" {
  let base = evidence("r1", covered("A", "s", [text("t")]))
  let faint = text("t")
  faint["foreground"] = "#8E8E93"
  let current = evidence(
    "r2",
    covered("A", "s", [faint], digest="d2") +
    [capture("C", "s", [text("t"), button("go")])],
  )
  let request = ToJson::to_json(
    @review.request(current, Some(base), system(), @design.catalog()),
  )
  let asked = @review.VerdictRequest::new(request, "/d")
  let view = @input.parse(asked.text, "the verdict request")
  // The verdict answers the request's digest, under its instructions.
  assert_eq(get(view, "digest"), get(request, "digest"))
  assert_eq(get(view, "instructions"), get(request, "instructions"))
  assert_eq(get(view, "approved"), Json::null())
  guard get(request, "scope") is Array(full) &&
    get(view, "scope") is Array(brief) &&
    get(request, "findings") is Array(findings) &&
    get(view, "findings") is Array(rules) else {
    fail("no scope or findings")
  }
  assert_eq(brief.length(), full.length())
  assert_eq(asked.details.length(), full.length())
  for i, c in brief {
    let path = "/d/capture-\{i + 1}.json"
    assert_eq(get(c, "detail"), Json::string(path))
    assert_eq(get(c, "elements"), Json::null())
    assert_eq(get(c, "capture"), get(full[i], "capture"))
    let (written, text) = asked.details[i]
    assert_eq(written, path)
    let detail = @input.parse(text, "a detail")
    assert_eq(get(detail, "capture"), get(full[i], "capture"))
    assert_eq(get(detail, "elements"), get(full[i], "elements"))
    // Its findings are those on it, each without the captures it is on.
    let on = findings.filter(f => {
      get(f, "captures") is Array(on) && on.contains(get(full[i], "capture"))
    })
    guard get(detail, "findings") is Array(mine) else { fail("no findings") }
    assert_eq(mine.length(), on.length())
    for f in mine {
      assert_eq(get(f, "captures"), Json::null())
    }
  }
  // Every finding is counted once, under its rule.
  assert_true(findings.length() > 0)
  let counted = rules.fold(init=0, (n, r) => {
    guard get(r, "count") is Number(c, ..) else { n }
    n + c.to_int()
  })
  assert_eq(counted, findings.length())
  assert_true(asked.size().contains("the reviewer reads a verdict request of"))
  assert_true(!asked.size().contains("past the budget"))
}

///|
test "a verdict request past the budget says so, with what to do" {
  let captures = []
  for i in 0..<200 {
    captures.append(covered("S\{i}", "s", [text("t")]))
  }
  let request = ToJson::to_json(
    @review.request(evidence("r1", captures), None, system(), @design.catalog()),
  )
  let size = @review.VerdictRequest::new(request, "/d").size()
  assert_true(size.contains("past the budget of 300 KB"), msg=size)
}
