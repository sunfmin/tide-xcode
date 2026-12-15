///|
/// The reviewer's answers to every comparison of `r`: `new_first` in the
/// order that shows the changed capture first, `approved_first` in the other.
fn prefer(
  r : @review.Request,
  new_first : String,
  approved_first : String,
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
        "version": 1,
        "comparison": Json::string(c.digest()),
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
test "settle: a choice that follows the order is a tie" {
  assert_eq(@review.settle(First, Second), Better)
  assert_eq(@review.settle(Second, First), Worse)
  assert_eq(@review.settle(First, First), Tie)
  assert_eq(@review.settle(Second, Second), Tie)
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
test "a preference is its comparison's whatever id it echoes, and refused without a side" {
  let asked = changed().comparisons()
  let answer = (comparison : String, preferred : String) => {
    @review.Preference::read(
      {
        "kind": "tide-xcode.preference",
        "version": 1,
        "comparison": Json::string(comparison),
        "preferred": Json::string(preferred),
        "reason": "close",
      },
      asked[0],
    ).comparison catch {
      @input.BadInput(m) => m
      _ => "other"
    }
  }
  let own = asked[0].digest()
  assert_eq(answer(asked[1].digest(), "first"), own)
  assert_eq(answer("fnv1a64:0000000000000000", "second"), own)
  assert_true(
    answer(asked[0].digest(), "neither").contains("a choice even when close"),
  )
  // An answer that names no comparison is its comparison's too.
  let bare = @review.Preference::read(
    {
      "kind": "tide-xcode.preference",
      "version": 1,
      "preferred": "first",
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
