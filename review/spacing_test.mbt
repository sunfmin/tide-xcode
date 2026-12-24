///|
/// The keys `spacing` finds in the screen S/s drawn by `draw` at `large` and
/// at `accessibility3` (its argument `true`), on `platform`.
fn spaced(
  draw : (Bool) -> Array[Map[String, Json]],
  platform~ : String = "iOS",
  right_to_left~ : Bool = false,
  size~ : String = "393x852",
  plan? : String,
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
      size~,
      right_to_left~,
    )
  }
  found([at(false), at(true)], plan?)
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
  let own = form.filter(e => e.get("role") != Some(Json::string("text")))
  assert_eq(spaced(_ => own, platform="macOS"), [
    "spacing:S/s#expires", "spacing:S/s#note",
  ])
  // A stack the app sets above the Form is still judged.
  let stacked = [..form, ..stack(["a", "b", "c"], 13, x=70, wide=100)]
  assert_eq(spaced(_ => stacked, platform="macOS"), [
    "spacing:S/s#b", "spacing:S/s#c",
  ])
}

///|
test "spacing: a Mac sheet is judged alone, not with the window's text it leaves uncovered" {
  // Bodka's new-item: the editor sheet over the opened sign's grouped Form,
  // whose rows and labels it hides, leaving their values to its right, the
  // system's 21 pt row gaps apart.
  let hid = (e : Map[String, Json]) => {
    e["hidden"] = Json::boolean(true)
    e
  }
  let window = [
    el("container-5", "container", [280, 52, 600, 508]),
    hid(el("container-7", "container", [300, 218, 560, 110])),
    hid(el("container-8", "container", [300, 218, 560, 37])),
    hid(el("container-9", "container", [300, 255, 560, 37])),
    hid(el("container-10", "container", [300, 292, 560, 36])),
    hid(line("text-2", "Signals", [310, 228, 44, 16])),
    line("text-3", "2", [841, 228, 9, 16]),
    hid(line("text-4", "Length", [310, 265, 42, 16])),
    line("text-5", "5 units", [808, 265, 42, 16]),
    hid(line("text-6", "Status", [310, 302, 39, 16])),
    line("text-7", "Not known yet", [762, 302, 88, 16]),
    el("toolbar", "toolbar", [0, 0, 880, 52]),
  ]
  let sheet = [
    el("container-16", "container", [205, 52, 470, 345]),
    line("text-10", "New Sign", [253, 69, 61, 16]),
    el("editor.cancel", "button", [515, 353, 66, 24]),
  ]
  let mac = (elements : Array[Map[String, Json]]) => {
    spaced(_ => elements, platform="macOS", size="880x560")
  }
  assert_eq(mac([..window, ..sheet]), [])
  // The app's own stack in the sheet is still judged.
  let own = stack(["a", "b", "c"], 13, x=225, wide=430, tall=20)
  assert_eq(mac([..window, ..sheet, ..own]), ["spacing:S/s#b", "spacing:S/s#c"])
}

///|
test "spacing: help screens' log range, a segmented Picker at extraLarge 8 pt over a text, is the system's segments, not a gap off the scale" {
  // Kosnica's hive log: the chart, its three segments 49 pt tall in the
  // control's 48 pt, the text the VStack sets 8 pt below the control.
  let log = (below : Double, chosen : Bool) => {
    let segment = (id : String, said : String, x : Double, on : Bool) => {
      let fields : Map[String, Json] = { "label": Json::string(said) }
      if chosen && on {
        fields["selected"] = Json::boolean(true)
      }
      el(id, "button", [x, 499.5, 107, 49], fields~)
    }
    [
      el("log.chart", "chart", [36, 291.5, 321, 200]),
      segment("button", "Week", 36, false),
      segment("button-2", "Month", 143, true),
      segment("button-3", "Season", 250, false),
      line("text-3", "A dot marks a day the hive was opened.", [
        36,
        548.5 + below,
        272,
        18,
      ]),
    ]
  }
  assert_eq(spaced(_ => log(7, true)), [])
  // The Mac's segments, 7.5 pt over the text.
  let mac = [
    el("log.chart", "chart", [16, 157, 831, 204]),
    el("tab", "tab", [16, 369, 69, 24], fields={ "label": "Week" }),
    el("tab-2", "tab", [85, 369, 69, 24], fields={ "label": "Month" }),
    el("tab-3", "tab", [154, 369, 69, 24], fields={ "label": "Season" }),
    line("text-3", "A dot marks a day the hive was opened.", [
      16, 400.5, 209, 14,
    ]),
  ]
  assert_eq(spaced(_ => mac, platform="macOS", size="880x560"), [])
  // A gap the app sets off the scale still warns: 7 pt (6 as the segment
  // is drawn) below the segments, or 7 below buttons that are no segments.
  assert_eq(spaced(_ => log(6, true)), ["spacing:S/s#text-3"])
  assert_eq(spaced(_ => log(7, false)), ["spacing:S/s#text-3"])
}

///|
test "spacing: a segmented control's tabs, one chosen, reach past their frame as its buttons do" {
  // The log range drawn as tabs, 7 pt over the text: 6.5 to 8 is the
  // segments' step, so only tabs with none chosen leave a gap off the scale.
  let tabs = (chosen : Bool) => {
    let tab = (id : String, x : Double, on : Bool) => {
      let fields : Map[String, Json] = { "label": Json::string(id) }
      if chosen && on {
        fields["selected"] = Json::boolean(true)
      }
      el(id, "tab", [x, 499.5, 107, 49], fields~)
    }
    [
      tab("week", 36, false),
      tab("month", 143, true),
      tab("season", 250, false),
      line("text-3", "A dot marks a day the hive was opened.", [
        36, 555.5, 272, 18,
      ]),
    ]
  }
  assert_eq(spaced(_ => tabs(true)), [])
  assert_eq(spaced(_ => tabs(false)), ["spacing:S/s#text-3"])
}

///|
test "spacing: a button apart from a segmented control keeps the scale, its segments' reach no wider" {
  // The chosen range's segments 7 pt over their text, and a Save button
  // below, 7 pt over its own: only Save's gap is the app's, off the scale.
  let segment = (id : String, x : Double, on : Bool) => {
    let fields : Map[String, Json] = { "label": Json::string(id) }
    if on {
      fields["selected"] = Json::boolean(true)
    }
    el(id, "button", [x, 499.5, 107, 49], fields~)
  }
  let screen = [
    segment("week", 36, false),
    segment("month", 143, true),
    segment("season", 250, false),
    line("text-3", "A dot marks a day the hive was opened.", [
      36, 555.5, 272, 18,
    ]),
    el("save", "button", [36, 700, 321, 44], fields={ "label": "Save" }),
    line("saved", "Saved to the hive's log.", [36, 751, 272, 18]),
  ]
  assert_eq(spaced(_ => screen), ["spacing:S/s#saved"])
}

///|
/// Bryggja's harbour (v2) on the iPhone Duo's 466x678 display, in the QA
/// trial of 0.1.152, where `review check` warned 77 `spacing` on its
/// Duo captures alone: 15 boats, each a button as tall as its
/// berth (4.2 m, 44.5 pt at the plan's scale here) and as wide as its
/// length, in rows 19 pt apart down three jetties' berths.
fn harbour(tall~ : Double = 44.5) -> Array[Map[String, Json]] {
  let lengths = [9, 6, 7, 8, 5, 10, 6, 5, 9, 7, 6, 8, 7, 5, 9]
  let boats = lengths.mapi((i, metres) => {
    let x = 41.5 + (i % 3).to_double() * 109.0
    let y = 97.0 + (i / 3).to_double() * (tall + 19.0)
    let wide = metres.to_double() * 103.0 / 9.0
    el("boat-\{i}", "button", [x, y, wide, tall], fields={
      "label": Json::string("Boat \{i}"),
      "points": 13.0,
      "measured": true,
      "background": "#2F6FA8",
    })
  })
  [
    el("container", "container", [0, 62, 466, 616]),
    el("container-2", "container", [20, 80, 426, 560], fields={
      "background": "#DCE8EE",
    }),
  ] +
  boats
}

///|
test "spacing: a plan's marks of varied widths are a drawing where its scale makes them 44 pt tall; a keypad's keys of one size are judged" {
  assert_eq(spaced(_ => harbour(), size="466x678"), [])
  assert_eq(spaced(_ => harbour(tall=44.0), size="951x669"), [])
  assert_eq(spaced(_ => harbour(tall=46.0)), [])
  // Twelve keys of one size, 44 pt tall, 12 pt apart each way.
  let keys = spaced(_ => plot_plan(wide=80, tall=44, across=12, down=12))
  assert_true(keys.length() > 0)
}

///|
/// A Mac `Picker`'s radio buttons from y 386, as macOS 27.2 lays out the
/// `.inline` one of a QA trial's grouped Form: rows 22 to 22.5 pt apart,
/// the gaps between them 5.5 to 6.5.
fn radio_group() -> Array[Map[String, Json]] {
  let rows = [
    (386.0, 16.0),
    (408.5, 16.5),
    (431, 16),
    (453, 16.5),
    (475, 16.5),
    (497.5, 16.5),
    (519.5, 16.5),
    (542, 16),
  ]
  rows.mapi((i, row) => {
    el("radio-\{i}", "radio", [335, row.0, 99, row.1], fields={
      "label": Json::string("Choice \{i}"),
    })
  })
}

///|
test "spacing: the gaps between a Mac radio group's buttons are the system's; what the app stacks beside it is judged" {
  let mac = (elements : Array[Map[String, Json]]) => {
    spaced(_ => elements, platform="macOS", size="1080x660")
  }
  assert_eq(mac(radio_group()), [])
  // Texts the app stacks 13 pt under the group, which ends at 558.
  let under = [
    line("text", "Worn on the left", [335, 571, 200, 16]),
    line("text-2", "Since the spring", [335, 600, 200, 16]),
  ]
  assert_eq(mac([..radio_group(), ..under]), [
    "spacing:S/s#text", "spacing:S/s#text-2",
  ])
  // A lone 6 pt gap of the app's is no constant for the group's repeating it.
  let close = line("text", "Worn on the left", [335, 564, 200, 16])
  assert_eq(mac([..radio_group(), close]), [])
  // Three groups the app stacks 10 pt apart: a choice's rows 6 pt apart.
  let groups = [100.0, 148.0, 196.0]
    .mapi((i, y) => {
      ["\{i}-yes", "\{i}-no"].mapi((j, id) => {
        el(id, "radio", [335, y + j.to_double() * 22.0, 99, 16], fields={
          "label": Json::string(id),
        })
      })
    })
    .flatten()
  assert_eq(mac(groups), ["spacing:S/s#1-yes", "spacing:S/s#2-yes"])
  // The same buttons 6 pt apart, as no radio buttons, are the app's.
  assert_eq(mac(stack(["a", "b", "c"], 6)), ["spacing:S/s#b", "spacing:S/s#c"])
}

///|
test "spacing: a leading edge is judged against what starts a row, not a control in the middle of one" {
  // takt's metronome: the tempo's word over a row of three discs, − Start +.
  let row = (word : Array[Double]) => {
    [
      line("word", "Largo", word),
      el("minus", "button", [32, 128, 64, 64], fields={ "label": "Slower" }),
      el("start", "button", [104, 128, 64, 64], fields={ "label": "Start" }),
      el("plus", "button", [176, 128, 64, 64], fields={ "label": "Faster" }),
    ]
  }
  // Over the first disc, 4 pt off its edge, it warns.
  assert_eq(spaced(_ => row([28, 100, 60, 20])), ["spacing:S/s#minus"])
  // Over the middle disc, which the row places, the 4 pt are chance.
  assert_eq(spaced(_ => row([100, 100, 60, 20])), [])
}

///|
test "spacing: a control whose row sibling ends at its edge, touching it, is in the middle of the row" {
  // The tempo's word over the middle of three touching discs, 4 pt off its
  // edge: the disc before it ends where it starts, so the row places it.
  let row = [
    line("word", "Largo", [100, 100, 50, 20]),
    el("minus", "button", [32, 128, 64, 64], fields={ "label": "Slower" }),
    el("start", "button", [96, 128, 64, 64], fields={ "label": "Start" }),
    el("plus", "button", [160, 128, 64, 64], fields={ "label": "Faster" }),
  ]
  assert_eq(spaced(_ => row), [])
}

///|
/// Hinaki's twelve traps down its river bend in `list-many`, as the Mac's
/// host captured them at `large`: each a `Button` placed by `.position`
/// where the trap lies, over a `Canvas` of the river the host reads no
/// element of, in the window's content.
fn traps() -> Array[Map[String, Json]] {
  let marks = [
    ("trap-1", [653.0, 60, 116, 40]),
    ("koro", [684.0, 117, 113, 40]),
    ("trap-2", [743.0, 184, 116, 40]),
    ("aroha", [768.0, 251, 111, 40]),
    ("trap-3", [760.0, 308, 144, 40]),
    ("pipe", [519.0, 365, 145, 40]),
    ("trap-4", [406.0, 414, 128, 40]),
    ("raupo", [530.0, 464, 140, 40]),
    ("trap-5", [326.0, 524, 157, 40]),
    ("nanny", [222.0, 584, 143, 40]),
    ("trap-6", [252.0, 634, 106, 40]),
    ("tamariki", [453.0, 683, 118, 40]),
  ]
  [
    el("container", "container", [0, 52, 1100, 708]),
    ..marks.map(m => {
      el(m.0, "button", m.1, fields={ "label": Json::string(m.0) })
    }),
  ]
}

///|
test "spacing: a plan of a place's marks, placed where each lies, are its drawing's; a stack of the same buttons is judged" {
  let place = Some(
    "## Reference\n\nFollows: a plan of a place (`tide-xcode help screens`).",
  )
  let mac = (elements : Array[Map[String, Json]], plan : String?) => {
    spaced(_ => elements, platform="macOS", size="1100x760", plan?)
  }
  assert_eq(mac(traps(), place), [])
  // Twelve marks at equal gaps, 17 pt apart, each where it lies on the bend.
  let ids = (1).until(13).map(i => "trap-\{i}").collect()
  let bend = ids.mapi((i, id) => {
    let x = 300.0 + 40.0 * (i % 4).to_double()
    let y = 100.0 + i.to_double() * 57.0
    el(id, "button", [x, y, 120, 40], fields={ "label": Json::string(id) })
  })
  assert_eq(mac(bend, place), [])
  // A stack of the same buttons, 17 pt apart, sets its gaps: judged.
  assert_true(mac(stack(ids, 17, wide=120), place).length() > 0)
  // Where the plan follows no plan of a place, its marks are judged.
  assert_true(mac(traps(), None).length() > 0)
}

///|
/// Four of Fresko's numbered steps, on an iPhone: a digit centred in a
/// drawn disc 22 pt wide, filled `disc`, and its words 8 pt after the disc
/// on the tray, whose ground is `tray`. The disc itself is no element.
fn steps(
  disc : String,
  tray : String,
  every~ : Double = 58.0,
) -> Array[Map[String, Json]] {
  let on = (e : Map[String, Json], ground : String) => {
    e["background"] = Json::string(ground)
    e["measured"] = true
    e
  }
  Array::makei(4, i => {
    let y = 500.0 + i.to_double() * every
    [
      on(line("digit-\{i}", "\{i + 1}", [22.5, y + 4, 8.5, 15.5]), disc),
      on(line("step-\{i}", "Wet the wall", [46, y, 294.5, 42.5]), tray),
    ]
  }).flatten()
}

///|
test "spacing: the gap from a text on a shape of its own to one that is not on it is the shape's inset too, not judged" {
  assert_eq(spaced(_ => steps("#FFFBF0", "#F6DFB4")), [])
  // On one ground the 15 pt are the app's, also where a picture reads its
  // one color a shade apart.
  let judged = [0, 1, 2, 3].map(i => "spacing:S/s#step-\{i}")
  assert_eq(spaced(_ => steps("#F6DFB4", "#F6DFB4")), judged)
  assert_eq(spaced(_ => steps("#F4E0B6", "#F6DFB4")), judged)
  // Nor are the steps' words 13 pt apart, taller than their digits as they
  // are: the disc may be taller still.
  assert_eq(spaced(_ => steps("#FFFBF0", "#F6DFB4", every=55.5)), [])
}

///|
/// Three rows of a list as a host measured them: the disc 24 pt wide and
/// tall, a digit `digit` tall centred in it, the words `words` tall 8 pt
/// after it, the rows 8 pt apart. `disc` is what the digit stands on.
fn numbered(
  digit : Double,
  words : Double,
  disc~ : String = "#000000",
) -> Array[Map[String, Json]] {
  let on = (e : Map[String, Json], ground : String) => {
    e["background"] = Json::string(ground)
    e["measured"] = true
    e
  }
  Array::makei(3, i => {
    let middle = 182.0 + i.to_double() * 32.0
    [
      on(
        line("digit-\{i}", "\{i + 1}", [32.5, middle - digit / 2.0, 7, digit]),
        disc,
      ),
      on(
        line("step-\{i}", "Wind the silk", [
          56,
          middle - words / 2.0,
          149,
          words,
        ]),
        "#CCB38C",
      ),
    ]
  }).flatten()
}

///|
test "spacing: the gap between two rows that each hold a text on a shape of its own is not judged, digit to digit or words to words" {
  // An iPad's: the words 11.5 pt apart, in rows the disc makes 24 tall.
  assert_eq(spaced(_ => numbered(16, 20.5), platform="iPadOS"), [])
  // A Mac's: the digits 19 pt apart.
  assert_eq(spaced(_ => numbered(13, 16), platform="macOS"), [])
  // Words with no shape on their rows, the same 11.5 pt apart, are judged.
  let bare = numbered(16, 20.5).filter(e => {
    !(e["id"] is String(id) && id.has_prefix("digit"))
  })
  let judged = ["spacing:S/s#step-1", "spacing:S/s#step-2"]
  assert_eq(spaced(_ => bare, platform="iPadOS"), judged)
  // So are rows whose digit stands on the words' own ground.
  assert_eq(
    spaced(_ => numbered(16, 20.5, disc="#CCB38C"), platform="iPadOS").filter(k => {
      k.has_prefix("spacing:S/s#step")
    }),
    judged,
  )
}
