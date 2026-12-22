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
  // Small enough for one reviewer: one part, which says nothing of parts.
  assert_eq(asked.parts.length(), 1)
  let view = @input.parse(asked.parts[0], "the verdict request")
  assert_eq(get(view, "part"), Json::null())
  // The verdict answers the request's digest, under its instructions.
  assert_eq(get(view, "digest"), get(request, "digest"))
  assert_eq(get(view, "instructions"), get(request, "instructions"))
  assert_eq(get(view, "approved"), Json::null())
  assert_true(get(request, "corrected") is Array(_))
  assert_eq(get(view, "corrected"), Json::null())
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
    // The brief is the capture's id, image and detail alone: the rest of
    // it is the detail's, as its elements are.
    guard c is Object(o) else { fail("not an object") }
    for key in o.keys() {
      assert_true(["capture", "image", "detail"].contains(key), msg=key)
    }
    assert_eq(get(c, "capture"), get(full[i], "capture"))
    let (written, text) = asked.details[i]
    assert_eq(written, path)
    let detail = @input.parse(text, "a detail")
    assert_eq(get(detail, "capture"), get(full[i], "capture"))
    for key in ["elements", "screen", "state", "variant", "host", "digest"] {
      assert_eq(get(detail, key), get(full[i], key))
    }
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
/// The request of `n` screens, each in its four variants, none reviewed
/// before, with `plan` as the design plan.
fn many(n : Int32, plan? : String) -> Json raise {
  let captures = []
  for i in 0..<n {
    captures.append(covered("S\{i}", "s", [text("t")]))
  }
  ToJson::to_json(
    @review.request(
      evidence("r1", captures),
      None,
      system(),
      @design.catalog(),
      plan?,
    ),
  )
}

///|
test "a verdict request too large for one reviewer is split into parts each within the budget, every capture of scope in one" {
  let request = many(20)
  // Detail files under a path so long that the bytes of a few captures, far
  // under `reviewer_captures`, fill a part.
  let asked = @review.VerdictRequest::new(request, "/\{"d".repeat(20_000)}")
  let n = asked.parts.length()
  guard get(request, "scope") is Array(full) else { fail("no scope") }
  assert_true(n > full.length() / @review.reviewer_captures + 1, msg="\{n}")
  let seen = []
  for k, part in asked.parts {
    assert_true(
      @utf8.encode(part).length() <= @review.reviewer_budget,
      msg="part \{k + 1}",
    )
    let view = @input.parse(part, "a part")
    // Each part answers the request's digest, under its instructions.
    assert_eq(get(view, "digest"), get(request, "digest"))
    assert_eq(get(view, "instructions"), get(request, "instructions"))
    assert_eq(get(view, "part"), {
      "number": Json::number((k + 1).to_double()),
      "of": Json::number(n.to_double()),
    })
    guard get(view, "scope") is Array(scope) else { fail("no scope") }
    for c in scope {
      seen.push(get(c, "capture"))
    }
  }
  assert_eq(seen, full.map(c => get(c, "capture")))
  assert_eq(asked.details.length(), full.length())
  let size = asked.size()
  assert_true(size.contains("in \{n} parts"), msg=size)
  assert_true(!size.contains("past the budget"), msg=size)
}

///|
test "a verdict request of more captures than one reviewer opens is split by them, and asked again of those left out alone, each in its part" {
  let request = many(20)
  guard get(request, "scope") is Array(full) else { fail("no scope") }
  let ids = full.map(c => {
    guard get(c, "capture") is String(id) else { "" }
    id
  })
  let scopes = (asked : @review.VerdictRequest) => {
    asked.parts.map(part => {
      let view = @input.parse(part, "a part") catch { _ => Json::null() }
      guard get(view, "scope") is Array(scope) else { (Json::null(), []) }
      (get(view, "part"), scope.map(c => get(c, "capture")))
    })
  }
  let whole = @review.VerdictRequest::new(request, "/d")
  let shares = scopes(whole)
  assert_eq(shares.length(), (ids.length() + 31) / 32)
  for s in shares {
    assert_true(s.1.length() <= @review.reviewer_captures)
  }
  assert_eq(
    shares.iter().flat_map(s => s.1.iter()).collect(),
    [
      for id in ids => Json::string(id)
    ],
  )
  // The last capture alone left: its own part asks it, and no other.
  let last = ids[ids.length() - 1]
  let left = @review.VerdictRequest::new(request, "/d", left=[last])
  assert_eq(scopes(left), [
    (shares[shares.length() - 1].0, [Json::string(last)]),
  ])
  assert_eq(left.details, [whole.details[ids.length() - 1]])
}

///|
test "a verdict request whose part of one capture is past the budget says so, with what makes it so" {
  let plan = "a".repeat(@review.reviewer_budget)
  let size = @review.VerdictRequest::new(many(1, plan~), "/d").size()
  assert_true(size.contains("past the budget of 300 KB"), msg=size)
  assert_true(size.contains("whatever its scope"), msg=size)
}

///|
test "the verdicts of a split request's parts join into one, which check judges as one verdict on the whole scope" {
  let before = evidence("r1", covered("A", "s", [button("submit")]))
  let after = evidence("r2", covered("A", "s", [button("submit")], digest="d2"))
  let r = @review.request(after, Some(before), system(), @design.catalog())
  let ids = r.scope().ids()
  let first = verdict(r, [judged(r, "review")], examined=ids[:2].to_owned())
  let second = verdict(r, [], examined=ids[2:].to_owned())
  let joined = @review.Verdict::joined([first, second])
  assert_eq(joined, verdict(r, [judged(r, "review")]))
  // One part alone leaves the rest of scope unexamined.
  let alone = outcome(
    r,
    Some(@review.Record::new(r.digest(), r.revision(), "reviewer", first)),
  )
  guard alone.get("blocking") is Some(Array(why)) else { fail("no blocking") }
  assert_true(
    why.iter().any(w => w is String(w) && w.contains("did not examine")),
    msg=Json::array(why).stringify(),
  )
}

///|
test "each part of a verdict request names every state the whole evidence holds, and its reviewer is told to ask for none of them" {
  // `T` did not change since the base, so no part holds it.
  let still = covered("T", "end", [text("t")])
  let changed = (digest : String) => {
    let all = []
    for i in 0..<10 {
      all.append(covered("S\{i}", "s", [text("t")], digest~))
    }
    [..all, ..still]
  }
  let request = ToJson::to_json(
    @review.request(
      evidence("r2", changed("d2")),
      Some(evidence("r1", changed("d1"))),
      system(),
      @design.catalog(),
    ),
  )
  let asked = @review.VerdictRequest::new(request, "/d")
  assert_eq(asked.parts.length(), 2)
  let states = [ for i in 0..<10 => Json::string("S\{i}/s") ]
  for part in asked.parts {
    let view = @input.parse(part, "a part")
    assert_eq(get(view, "states"), Json::array([..states, "T/end"]))
    guard get(view, "instructions") is String(told) else { fail("untold") }
    assert_true(told.contains("`states` names every screen and state"))
    assert_true(
      told.contains(
        "or that you could not judge the rest, is no finding by itself",
      ),
    )
    // Words for the lack are raised as an item in those words.
    assert_false(told.contains("not in this share"))
    assert_false(told.contains("what no capture shows"))
  }
}
