///|
/// The reviewer's answers to every comparison of `r`: `new_first` in the
/// order that shows the changed capture first, `approved_first` in the other,
/// each by `margin`.
fn prefer(
  r : @review.Request,
  new_first : String,
  approved_first : String,
  margin~ : String = "clear",
) -> Array[@review.Preference] raise {
  r
  .comparisons()
  .map(c => {
    guard @input.parse(c.text(), "the comparison") is Object(o) &&
      o.get("order") is Some(String(order)) else {
      fail("no order")
    }
    @review.Preference::read(
      {
        "kind": "tide-xcode.preference",
        "version": 2,
        "comparison": Json::string(c.digest()),
        "margin": Json::string(margin),
        "preferred": Json::string(
          if order == "new_first" {
            new_first
          } else {
            approved_first
          },
        ),
        "reason": Json::string("\{order}: the list's rows breathe"),
      },
      c,
    )
  })
}

///|
/// A change of one screen in its four variants, against the base that held
/// them at another digest, and the request of its review.
fn changed() -> @review.Request raise {
  let before = evidence("r1", covered("S", "s", [button("submit")]))
  let after = evidence("r2", covered("S", "s", [button("submit")], digest="d2"))
  @review.request(after, Some(before), system(), @design.catalog())
}

///|
/// The record of a fresh reviewer that found nothing and answered `prefs`.
fn recorded(
  r : @review.Request,
  prefs : Array[@review.Preference],
) -> @review.Record raise {
  @review.Record::new(
    r.digest(),
    r.revision(),
    "reviewer",
    verdict(r, []),
    preferences=prefs,
  )
}

///|
test "settle: a choice that follows the order is a tie, and so is one either order calls slight" {
  assert_eq(@review.settle((First, Clear), (Second, Clear)), Better)
  assert_eq(@review.settle((Second, Clear), (First, Clear)), Worse)
  assert_eq(@review.settle((First, Clear), (First, Clear)), Tie)
  assert_eq(@review.settle((Second, Clear), (Second, Clear)), Tie)
  assert_eq(@review.settle((First, Slight), (Second, Clear)), Tie)
  assert_eq(@review.settle((Second, Clear), (First, Slight)), Tie)
}

///|
test "a slight margin never blocks: the approved one preferred in both orders, but slightly, is a tie" {
  let r = changed()
  let o = outcome(
    r,
    Some(recorded(r, prefer(r, "second", "first", margin="slight"))),
  )
  assert_eq(o.get("status"), Some("pass"))
  guard o.get("compared") is Some(Array([Object(c), ..])) else {
    fail("no compared")
  }
  assert_eq(c.get("result"), Some("tie"))
  assert_eq(c.get("orders"), Some("agreed"))
  assert_eq(c.get("decided_by"), Some("owner"))
}

///|
test "review check says how often the two orders preferred the same capture" {
  let r = changed()
  let follows = outcome(r, Some(recorded(r, prefer(r, "first", "first"))))
  assert_eq(
    follows.get("order_consistency"),
    Some({ "pairs": 4, "agreed": 0, "rate": 0 }),
  )
  let steady = outcome(r, Some(recorded(r, prefer(r, "first", "second"))))
  assert_eq(
    steady.get("order_consistency"),
    Some({ "pairs": 4, "agreed": 4, "rate": 1 }),
  )
}

///|
test "each changed capture is compared with its approved one in both orders, each order sealed apart" {
  let r = changed()
  let asked = r.comparisons()
  // Four changed variants, two orders each.
  assert_eq(asked.length(), 8)
  guard @input.parse(asked[0].text(), "the comparison") is Object(first) &&
    @input.parse(asked[1].text(), "the comparison") is Object(second) else {
    fail("not objects")
  }
  assert_eq(first.get("kind"), Some("tide-xcode.comparison"))
  assert_eq(first.get("order"), Some("new_first"))
  assert_eq(second.get("order"), Some("approved_first"))
  assert_eq(first.get("capture"), second.get("capture"))
  guard first.get("first") is Some(Object(shown)) else { fail("no first") }
  assert_eq(shown.get("digest"), Some("d2"))
  guard second.get("first") is Some(Object(shown)) else { fail("no first") }
  assert_eq(shown.get("digest"), Some("d1"))
  assert_true(asked[0].digest() != asked[1].digest())
  // An added capture has nothing approved to be compared with.
  let added = @review.request(
    evidence("r1", covered("S", "s", [button("submit")])),
    None,
    system(),
    @design.catalog(),
  )
  assert_eq(added.comparisons().length(), 0)
}

///|
test "a pair whose two orders disagree is a tie for the owner, and does not block" {
  let r = changed()
  // The reviewer preferred whichever it was shown first.
  let o = outcome(r, Some(recorded(r, prefer(r, "first", "first"))))
  assert_eq(o.get("reviewer"), Some("done"))
  assert_eq(o.get("status"), Some("pass"))
  guard o.get("compared") is Some(Array(compared)) else { fail("no compared") }
  assert_eq(compared.length(), 4)
  guard compared[0] is Object(tie) else { fail("not an object") }
  assert_eq(tie.get("result"), Some("tie"))
  assert_eq(tie.get("orders"), Some("disagreed"))
  assert_eq(tie.get("decided_by"), Some("owner"))
  assert_eq(tie.get("key"), Some("taste:S/s@iOS,390x844,light,en,large"))
  assert_eq(
    tie.get("reasons"),
    Some([
      "new_first: the list's rows breathe", "approved_first: the list's rows breathe",
    ]),
  )
}

///|
test "preferred in both orders is better; the approved one preferred in both is a warning to correct or explain" {
  let r = changed()
  let better = outcome(r, Some(recorded(r, prefer(r, "first", "second"))))
  assert_eq(better.get("status"), Some("pass"))
  guard better.get("compared") is Some(Array([Object(c), ..])) else {
    fail("no compared")
  }
  assert_eq(c.get("result"), Some("better"))
  assert_eq(c.get("decided_by"), Some("reviewer"))
  let worse = recorded(r, prefer(r, "second", "first"))
  let o = outcome(r, Some(worse))
  assert_eq(o.get("status"), Some("blocked"))
  guard o.get("warnings") is Some(Array(warnings)) else { fail("no warnings") }
  assert_eq(warnings.length(), 4)
  let keys = r.scope().ids().map(id => explanation("taste:\{id}"))
  assert_eq(
    outcome(r, Some(worse), explanations=keys).get("status"),
    Some("pass"),
  )
}

///|
test "a record missing a comparison in either order is incomplete" {
  let r = changed()
  let prefs = prefer(r, "first", "second")
  prefs.remove(1) |> ignore
  let o = outcome(r, Some(recorded(r, prefs)))
  assert_eq(o.get("reviewer"), Some("incomplete"))
  assert_eq(o.get("status"), Some("blocked"))
}

///|
test "a preference is its comparison's whatever id it echoes, and refused without a side or a margin" {
  let asked = changed().comparisons()
  let answer = (comparison : String, preferred : String, margin : Json) => {
    @review.Preference::read(
      {
        "kind": "tide-xcode.preference",
        "version": 2,
        "comparison": Json::string(comparison),
        "preferred": Json::string(preferred),
        "margin": margin,
        "reason": "close",
      },
      asked[0],
    ).comparison catch {
      @input.BadInput(m) => m
      _ => "other"
    }
  }
  let own = asked[0].digest()
  assert_eq(answer(asked[1].digest(), "first", "slight"), own)
  assert_eq(answer("fnv1a64:0000000000000000", "second", "clear"), own)
  assert_true(
    answer(asked[0].digest(), "neither", "clear").contains(
      "a choice even when close",
    ),
  )
  assert_true(
    answer(asked[0].digest(), "first", Json::null()).contains("else `slight`"),
  )
  assert_true(
    answer(asked[0].digest(), "first", "huge").contains("else `slight`"),
  )
  // An answer that names no comparison is its comparison's too.
  let bare = @review.Preference::read(
    {
      "kind": "tide-xcode.preference",
      "version": 2,
      "preferred": "first",
      "margin": "clear",
      "reason": "close",
    },
    asked[0],
  )
  assert_eq(bare.comparison, asked[0].digest())
}

///|
/// A critique file holding `entries`: (capture, reason).
fn kept(entries : Array[(Json, String)]) -> Array[@review.Critique] raise {
  @review.critiques({
    "kind": "tide-xcode.critiques",
    "version": 1,
    "critiques": Json::array(
      entries.map(e => {
        (
          {
            "capture": e.0,
            "verdict": "rejected",
            "reason": Json::string(e.1),
            "by": "Felix",
          } : Json)
      }),
    ),
  })
}

///|
test "a kept owner critique is recalled for a similar capture and is in the reviewer's input" {
  let list = [text("items.title"), button("items.add"), text("items.row")]
  // Felix rejected the list in another state, and a Mac settings screen.
  let critiques = kept([
    (
      capture("List", "empty", list, digest="old"),
      "The empty list leaves the Add button floating far from the field.",
    ),
    (
      capture(
        "Settings",
        "general",
        [text("settings.font")],
        platform="macOS",
        host="macOS",
      ),
      "The settings stretch an iPhone form across the window.",
    ),
  ])
  let before = evidence("r1", covered("List", "loaded", list))
  let after = evidence("r2", covered("List", "loaded", list, digest="d2"))
  let r = @review.request(
    after,
    Some(before),
    system(),
    @design.catalog(),
    critiques~,
  )
  let input = ToJson::to_json(r).stringify()
  assert_true(input.contains("Add button floating"), msg=input)
  assert_true(!input.contains("stretch an iPhone form"))
  guard ToJson::to_json(r) is Object(o) &&
    o.get("critiques") is Some(Array(recalled)) else {
    fail("no critiques")
  }
  // Each of the four variants recalls it.
  assert_eq(recalled.length(), 4)
  // The pairwise judge is given it too.
  let compared = r.comparisons()[0].text()
  assert_true(compared.contains("Add button floating"), msg=compared)
  // Without the critique, the request is another.
  assert_true(
    r.digest() !=
    @review.request(after, Some(before), system(), @design.catalog()).digest(),
  )
}

///|
test "a reason the owner gives again is recurring: a review rule to propose" {
  let shot = (screen : String) => capture(screen, "s", [text("t")])
  let critiques = kept([
    (shot("A"), "主按钮一开始就是灰的"),
    (shot("B"), "Spacing feels cramped"),
    (shot("C"), "主按钮一开始就是灰色的"),
  ])
  assert_eq(@review.recurring(critiques).map(r => ToJson::to_json(r)), [
    {
      "reason": "主按钮一开始就是灰的",
      "count": 2,
      "captures": [
        "A/s@iOS,390x844,light,en,large", "C/s@iOS,390x844,light,en,large",
      ],
    },
  ])
}

///|
test "a critique's reason is one line the owner gave" {
  let refused = try {
    kept([(capture("A", "s", [text("t")]), "two\nlines")]) |> ignore
    ""
  } catch {
    @input.BadInput(m) => m
    _ => "other"
  }
  assert_true(refused.contains("in one line"), msg=refused)
}

///|
test "the rubric asks the platform's yes/no questions of the reviewer" {
  let r = changed()
  guard ToJson::to_json(r) is Object(o) &&
    o.get("rubric") is Some(Array(rubric)) else {
    fail("no rubric")
  }
  let entries = rubric.map(q => {
    guard q is Object(q) && q.get("entry") is Some(String(id)) else { "" }
    id
  })
  // iOS: native, not a ported website; the Mac's question is not asked.
  assert_true(entries.contains("AD-165"))
  assert_true(!entries.contains("AD-166"))
  guard ToJson::to_json(r) is Object(o) &&
    o.get("instructions") is Some(String(i)) else {
    fail("no instructions")
  }
  assert_true(i.contains("`rubric`"))
}

///|
test "progress says how many comparisons are answered and how long the rest take at the pace so far" {
  assert_eq(
    @review.progress(4, 128, 22000L),
    "review run: compared 4 of 128 in 22 s, about 682 s left",
  )
  assert_eq(
    @review.progress(128, 128, 90500L),
    "review run: compared 128 of 128 in 90 s, about 0 s left",
  )
}

///|
/// `screen`/`state` in every variant of two sizes, two appearances, two
/// locales and two text sizes on the iPhone, sixteen, and two on the Mac.
fn crossed(
  screen : String,
  state : String,
  digest~ : String = "d1",
) -> Array[Json] {
  let all = []
  for size in ["390x844", "430x932"] {
    for appearance in ["light", "dark"] {
      for locale in ["en", "ar"] {
        for text_size in ["large", "accessibility3"] {
          all.push(
            capture(
              screen,
              state,
              [button("submit")],
              size~,
              appearance~,
              locale~,
              text_size~,
              digest~,
            ),
          )
        }
      }
    }
  }
  for appearance in ["light", "dark"] {
    all.push(
      capture(
        screen,
        state,
        [button("submit")],
        platform="macOS",
        host="macOS",
        size="1024x768",
        appearance~,
        digest~,
      ),
    )
  }
  all
}

///|
test "a scenario changed in many variants is compared in the fewest that show each size, appearance, locale and text size of each platform once" {
  let before = evidence("r1", crossed("S", "s") + crossed("S", "t"))
  // One variant the sample leaves out regressed alone: its words are cut.
  let regressed = "S/s@iOS,430x932,light,ar,accessibility3"
  let cut = text("words")
  cut["truncated"] = true
  let changed = crossed("S", "s", digest="d2").map(c => {
    guard c is Object(o) &&
      o.get("variant") is Some(Object(v)) &&
      v.get("size") == Some("430x932") &&
      v.get("appearance") == Some("light") &&
      v.get("locale") == Some("ar") &&
      v.get("text_size") == Some("accessibility3") else {
      c
    }
    let o = o.copy()
    o["elements"] = Json::array([
      Json::object(button("submit")),
      Json::object(cut),
    ])
    Json::object(o)
  })
  let after = evidence("r2", changed + crossed("S", "t", digest="d2"))
  let r = @review.request(after, Some(before), system(), @design.catalog())
  // Every changed capture is still the verdict's to examine, and the rules'.
  assert_eq(r.scope().ids().length(), 36)
  assert_true(r.scope().ids().contains(regressed))
  assert_true(
    r
    .findings()
    .iter()
    .any(f => {
      f.finding().key() == "truncated:S/s#words" &&
      f.captures().contains(regressed)
    }),
  )
  let asked = r.comparisons()
  assert_true(!asked.iter().any(c => c.capture == regressed))
  // Per state, two iPhone captures cover both values of every axis, and one
  // Mac capture its one size; the other Mac appearance needs a second.
  assert_eq(asked.length(), 2 * 2 * (2 + 2))
  let shown = (state : String) => {
    asked.filter(c => c.capture.has_prefix("S/\{state}@")).map(c => c.capture)
  }
  for state in ["s", "t"] {
    let ids = shown(state)
    for
      value in [
        "iOS,390x844", "iOS,430x932", ",light,", ",dark,", ",en,", ",ar,", ",large",
        ",accessibility3", "macOS,1024x768,light", "macOS,1024x768,dark",
      ] {
      assert_true(ids.iter().any(id => id.contains(value)), msg="\{value}")
    }
  }
  // Each pair's two orders stay adjacent, the changed capture first.
  for i = 0; i + 1 < asked.length(); i = i + 2 {
    assert_eq(asked[i].capture, asked[i + 1].capture)
    assert_eq(asked[i].order, NewFirst)
    assert_eq(asked[i + 1].order, ApprovedFirst)
  }
}

///|
test "the owner's revision is kept as what to change, to what, and why; one without both is refused" {
  let shown = ToJson::to_json(capture("A", "s", [text("t")]))
  let read = (revision : Map[String, Json]) => {
    let entry : Map[String, Json] = {
      "capture": shown,
      "verdict": "revised",
      "reason": "a found mushroom is not a done task",
      "by": "Felix",
    }
    for k, v in revision {
      entry[k] = v
    }
    @review.critiques({
      "kind": "tide-xcode.critiques",
      "version": 1,
      "critiques": [Json::object(entry)],
    })
  }
  let kept = read({
    "change": "the line through a found mushroom's name",
    "to": "the name as it is, the filled check alone saying found",
  })
  guard ToJson::to_json(kept[0]) is Object(o) else { fail("not an object") }
  assert_eq(o.get("verdict"), Some("revised"))
  assert_eq(o.get("change"), Some("the line through a found mushroom's name"))
  assert_eq(
    o.get("to"),
    Some("the name as it is, the filled check alone saying found"),
  )
  let refused = try {
    read({ "change": "the line" }) |> ignore
    ""
  } catch {
    @input.BadInput(m) => m
    _ => "other"
  }
  assert_true(refused.contains("`to`"), msg=refused)
}

///|
/// The `asked` of each comparison of `r` given `notes`, as JSON.
fn asked_of(
  r : @review.Request,
  notes : Array[@review.Judged],
) -> Array[Json] raise {
  r
  .comparisons(notes~)
  .map(c => {
    guard @input.parse(c.text(), "the comparison") is Object(o) else {
      Json::null()
    }
    o.get("asked").unwrap_or(Json::null())
  })
}

///|
test "a comparison is told what the change was asked: the contrast it corrected and the last review's notes, and `review check` weighs that" {
  // v1 draws a form's value in the system's secondary grey, 3.27:1, and its
  // review asks the rows to grow.
  let faint = text("value")
  faint["foreground"] = "#8E8E93"
  let before = evidence("r1", covered("S", "s", [faint]))
  let r1 = @review.request(before, None, system(), @design.catalog())
  let v1 = r1.scope().ids().map(id => (id, "d1"))
  let grow : Json = {
    "severity": "review",
    "guidance": ["AD-164"],
    "capture": Json::string(r1.scope().ids()[0]),
    "element": Json::null(),
    "finding": "Seven rows about 56 pt tall, phone size; most of the window under them is blank.",
    "fix": "Grow the rows.",
    "evidence": "The rows end at a third of the window.",
  }
  let last = @review.Record::new(
    r1.digest(),
    r1.revision(),
    "reviewer",
    verdict(r1, [grow]),
    captures=v1,
  )
  // v2 draws it in the primary text and grows the rows: no other change.
  let after = evidence("r2", covered("S", "s", [text("value")], digest="d2"))
  let r2 = @review.request(after, Some(before), system(), @design.catalog())
  let v2 = r2.scope().ids().map(id => (id, "d2"))
  let notes = @review.notes(Some(last), v2)
  assert_eq(notes.length(), 1)
  // Each comparison holds both, whichever order it shows.
  for asked in asked_of(r2, notes) {
    guard asked is Object(a) &&
      a.get("corrected") is Some(Array([Object(fault)])) &&
      a.get("notes") is Some(Array([Object(note)])) else {
      fail("no asked: \{asked.stringify()}")
    }
    assert_eq(fault.get("key"), Some("contrast:S/s#value"))
    assert_eq(fault.get("severity"), Some("error"))
    assert_eq(note.get("fix"), Some("Grow the rows."))
  }
  assert_true(@review.comparison_instructions.contains("never against it"))
  // A change with nothing asked of it is compared as before.
  assert_true(asked_of(changed(), []).iter().all(a => a is Null))
  // The judge, told what was asked, prefers the change in both orders; the
  // record keeps the notes its comparisons were given, so `check` finds
  // each answer.
  let record = @review.Record::new(
    r2.digest(),
    r2.revision(),
    "reviewer",
    verdict(r2, []),
    preferences=r2
      .comparisons(notes~)
      .map(c => {
        guard @input.parse(c.text(), "the comparison") is Object(o) &&
          o.get("order") is Some(String(order)) else {
          fail("no order")
        }
        @review.Preference::read(
          {
            "kind": "tide-xcode.preference",
            "version": 2,
            "preferred": if order == "new_first" {
              "first"
            } else {
              "second"
            },
            "margin": "clear",
            "reason": "the values read, and the rows fill the window as asked",
          },
          c,
        )
      }),
    captures=v2,
    last~,
  )
  let o = outcome(r2, Some(record))
  assert_eq(o.get("reviewer"), Some("done"))
  assert_eq(o.get("errors"), Some([]))
  assert_eq(o.get("corrected"), Some(["contrast:S/s#value"]))
  guard o.get("compared") is Some(Array(compared)) else { fail("no compared") }
  assert_true(compared.length() > 0)
  for c in compared {
    guard c is Object(c) else { fail("not an object") }
    assert_eq(c.get("result"), Some("better"))
  }
  assert_eq(o.get("status"), Some("pass"))
  // A record read back keeps its notes, and so its answers.
  let read = @review.Record::read(ToJson::to_json(record))
  assert_true(read.intact())
  assert_eq(outcome(r2, Some(read)).get("status"), Some("pass"))
  // The same record as a `review run` from before margins wrote it, sealed
  // over what it wrote: a `check` that reads its preferences as slight
  // still finds it as written: 0.1.110, installed while 0.1.109's run
  // went on, read one so and blocked it as altered.
  guard ToJson::to_json(record) is Object(json) &&
    json.get("preferences") is Some(Array(preferences)) else {
    fail("no preferences")
  }
  for p in preferences {
    guard p is Object(p) else { fail("not an object") }
    p.remove("margin")
  }
  json.remove("digest")
  json["digest"] = Json::string(@review.digest(Json::object(json).stringify()))
  let earlier = @review.Record::read(Json::object(json))
  assert_true(earlier.intact())
  assert_eq(outcome(r2, Some(earlier)).get("reviewer"), Some("done"))
}

///|
test "lacks: a record whose verdict examined only some captures of scope is asked those left out, and completed with them" {
  let r = changed()
  let ids = r.scope().ids()
  assert_true(ids.length() > 2)
  let captures = ids.map(id => (id, "d2"))
  let partial = (examined : Array[String]) => {
    @review.Record::new(
      r.digest(),
      r.revision(),
      "reviewer",
      verdict(r, [], examined~),
      captures~,
    )
  }
  let json = ToJson::to_json(r)
  // Its verdict whole, it lacks every comparison it did not answer.
  guard partial(ids).lacks(json, r.digest()) is Some(lacked) else {
    fail("a whole verdict lacks its comparisons")
  }
  assert_eq(lacked.captures, [])
  assert_eq(lacked.comparisons.length(), r.comparisons().length())
  // Its verdict on two of them: the others, in scope order.
  let short = partial([ids[0], ids[1]])
  guard short.lacks(json, r.digest()) is Some(lacked) else {
    fail("a short verdict lacks captures")
  }
  assert_eq(lacked.captures, ids[2:].to_owned())
  // Completed by a verdict on those, it lacks no capture, and holds the
  // findings of both, one fault the two name once.
  let first = judged(r, "review")
  let other = judged(r, "warning", guidance="AD-019", capture=ids[2])
  let base = @review.Record::new(
    r.digest(),
    r.revision(),
    "reviewer",
    verdict(r, [first], examined=ids[:2].to_owned()),
    captures~,
  )
  let done = base.completed(
    Some(verdict(r, [first, other], examined=ids[2:].to_owned())),
    [],
    [],
  )
  assert_true(done.intact())
  assert_eq(done.unexamined(), [])
  assert_eq(done.findings.length(), 2)
  assert_eq(done.verdict.findings.length(), 3)
  // Of another request: none.
  assert_true(partial(ids).lacks(json, "another") is None)
}
