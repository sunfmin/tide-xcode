///|
/// The keys `spacing` finds in the screen S/s drawn by `draw` at `large` and
/// at `accessibility3` (its argument `true`), on `platform`.
fn spaced(
  draw : (Bool) -> Array[Map[String, Json]],
  platform~ : String = "iOS",
  right_to_left~ : Bool = false,
) -> Array[String] raise {
  let at = (big : Bool) => {
    capture(
      "S",
      "s",
      draw(big),
      text_size=if big { "accessibility3" } else { "large" },
      digest=if big { "d2" } else { "d1" },
      platform~,
      host=if platform == "macOS" { "macOS" } else { "iOS" },
      size="393x852",
      right_to_left~,
    )
  }
  found([at(false), at(true)])
  .filter(f => f.0.has_prefix("spacing:"))
  .map(f => f.0)
}

///|
/// Buttons stacked from y 100, each `tall` points tall and `gap` apart, at
/// `x`, `wide` points wide.
fn stack(
  ids : Array[String],
  gap : Double,
  tall~ : Double = 40.0,
  x~ : Double = 36.0,
  wide~ : Double = 321.0,
) -> Array[Map[String, Json]] {
  ids.mapi((i, id) => {
    let y = 100.0 + i.to_double() * (tall + gap)
    el(id, "button", [x, y, wide, tall], fields={ "label": Json::string(id) })
  })
}

///|
test "spacing: a gap off the scale warns where a constant sets it, between two pairs or more and in every variant" {
  // Vedbod's tracks, 13 pt apart at every size: each gap is judged.
  let judged = ["spacing:S/s#b", "spacing:S/s#c"]
  assert_eq(
    spaced(big => stack(["a", "b", "c"], 13, tall=if big { 60 } else { 40 })),
    judged,
  )
  // A step of the scale, or wider than its largest, is not.
  assert_eq(spaced(_ => stack(["a", "b", "c"], 16)), [])
  assert_eq(spaced(_ => stack(["a", "b", "c"], 30)), [])
  // One gap alone is no constant: a scroll position, a bar's inset.
  assert_eq(spaced(_ => stack(["a", "b"], 13)), [])
}

///|
test "spacing: a gap that changes between variants is what a Spacer() or the width leaves, not judged" {
  // Axis words spread across a plot: 103 pt apart at `large`, 19 at
  // `accessibility3`, the two gaps equal as the spaces share the width.
  let words = (gap : Double) => {
    [
      line("mellow", "Mellow", [32, 469, 80, 15.5]),
      line("acidity", "Acidity", [112.0 + gap, 469, 80, 15.5]),
      line("bright", "Bright", [192.0 + gap * 2.0, 469, 80, 15.5]),
    ]
  }
  assert_eq(spaced(big => words(if big { 19 } else { 103 })), [])
  // An `HStack(spacing: 19)` sets them 19 apart at every size.
  assert_eq(spaced(_ => words(19)), [
    "spacing:S/s#acidity", "spacing:S/s#bright",
  ])
}

///|
test "spacing: only the app's elements are judged, not the containers, parts, bars and rows the system places" {
  let cards = ["a", "b", "c"].mapi((i, id) => {
    el(id, "container", [16, 100.0 + i.to_double() * 57.5, 361, 40])
  })
  assert_eq(spaced(_ => cards), [])
  // A stock control's parts: a Stepper's halves, a Table's cells.
  let halves = stack(["a", "b", "c"], 13).map(e => {
    e["part"] = true
    e
  })
  assert_eq(spaced(_ => halves), [])
  // What a bar holds.
  let bar = el("bar", "toolbar", [0, 90, 393, 200])
  assert_eq(spaced(_ => [bar, ..stack(["a", "b", "c"], 13)]), [])
  // A stock List's rows, as wide as its section; content inset in one row
  // is the app's.
  let section = el("section", "container", [16, 90, 361, 300], fields={
    "background": "#FFFFFF",
  })
  assert_eq(
    spaced(_ => [section, ..stack(["a", "b", "c"], 13, x=16, wide=361)]),
    [],
  )
  assert_eq(spaced(_ => [section, ..stack(["a", "b", "c"], 13)]), [
    "spacing:S/s#b", "spacing:S/s#c",
  ])
}

///|
test "spacing: a point's gap is a seam that joins, not a spacing; two points apart are spaced" {
  assert_eq(spaced(_ => stack(["a", "b", "c"], 1)), [])
  // Darak's spines, 2 pt apart.
  assert_eq(spaced(_ => stack(["a", "b", "c"], 2)), [
    "spacing:S/s#b", "spacing:S/s#c",
  ])
}

///|
test "spacing: an element a sibling partly covers is not laid out with them" {
  let over = el("over", "button", [100, 150, 200, 30], fields={
    "label": "Undo",
  })
  assert_eq(spaced(_ => [over, ..stack(["a", "b", "c"], 13)]), [])
}

///|
test "spacing: a leading edge a few points off the one stacked above it warns, where it holds in every variant" {
  let pair = (b : Array[Double]) => {
    [line("a", "First", [16, 100, 200, 20]), line("b", "Second", b)]
  }
  assert_eq(spaced(_ => pair([20, 128, 200, 20])), ["spacing:S/s#b"])
  // Centred on it, or ending with it, it is aligned.
  assert_eq(spaced(_ => pair([18, 128, 196, 20])), [])
  assert_eq(spaced(_ => pair([20, 128, 196, 20])), [])
  // Further below than the scale's largest step, it is laid out apart.
  assert_eq(spaced(_ => pair([20, 228, 200, 20])), [])
  // Where a datum places it (a plot's mark), the offset moves.
  assert_eq(spaced(big => pair([if big { 26 } else { 20 }, 128, 200, 20])), [])
}

///|
test "spacing: right to left, the leading edge is the right one" {
  // Right edges 216 and 212, left edges 16 and 10.
  let pair = [
    line("a", "First", [16, 100, 200, 20]),
    line("b", "Second", [10, 128, 202, 20]),
  ]
  assert_eq(spaced(_ => pair, right_to_left=true), ["spacing:S/s#b"])
  assert_eq(spaced(_ => pair), [])
}

///|
test "spacing: a Mac columns Form's rows are laid out by the system, the app's own stack of the same controls is judged" {
  // pantry's add screen: each row's label text ends 8 pt before its
  // control, named by it; the rows 5 pt apart, as macOS sets them.
  let row = (id : String, said : String, role : String, y : Double) => {
    [
      line("\{id}-label", said, [16, y + 4, 46, 16], points=13),
      el(id, role, [70, y, 300, 24], fields={ "label": Json::string(said) }),
    ]
  }
  let form = [
    ..row("quantity", "Quantity", "text_field", 400),
    ..row("expires", "Expires", "picker", 429),
    ..row("note", "Note", "text_field", 458),
  ]
  assert_eq(spaced(_ => form, platform="macOS"), [])
  // The same controls 5 pt apart in the app's own VStack, no label beside
  // them.
  let own = [
    el("quantity", "text_field", [70, 400, 300, 24], fields={
      "label": "Quantity",
    }),
    el("expires", "picker", [70, 429, 300, 24], fields={ "label": "Expires" }),
    el("note", "text_field", [70, 458, 300, 24], fields={ "label": "Note" }),
  ]
  assert_eq(spaced(_ => own, platform="macOS"), [
    "spacing:S/s#expires", "spacing:S/s#note",
  ])
  // A stack the app sets above the Form is still judged.
  let stacked = [..form, ..stack(["a", "b", "c"], 13, x=70, wide=100)]
  assert_eq(spaced(_ => stacked, platform="macOS"), [
    "spacing:S/s#b", "spacing:S/s#c",
  ])
}
