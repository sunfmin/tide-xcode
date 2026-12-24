///|
/// An element of `role` with the frame `frame`, `fields` added.
fn el(
  id : String,
  role : String,
  frame : Array[Double],
  fields~ : Map[String, Json] = {},
) -> Map[String, Json] {
  let e : Map[String, Json] = {
    "id": Json::string(id),
    "role": Json::string(role),
    "frame": Json::array(frame.map(n => Json::number(n))),
  }
  for k, v in fields {
    e[k] = v
  }
  e
}

///|
/// A text element reading `said` at `points`, framed.
fn line(
  id : String,
  said : String,
  frame : Array[Double],
  points~ : Double = 17.0,
  weight~ : String = "regular",
) -> Map[String, Json] {
  el(id, "text", frame, fields={
    "text": Json::string(said),
    "points": Json::number(points),
    "weight": Json::string(weight),
  })
}

///|
/// The keys `rule` finds in one capture of `elements` on `platform`, in
/// `appearance`.
fn finds(
  rule : String,
  elements : Array[Map[String, Json]],
  platform~ : String = "iOS",
  appearance~ : String = "light",
  size~ : String = "390x844",
  text_size~ : String = "large",
  right_to_left~ : Bool = false,
  plan? : String,
  below? : Double,
) -> Array[String] raise {
  let host = if platform == "macOS" { "macOS" } else { "iOS" }
  found(
    [
      capture(
        "S",
        "s",
        elements,
        platform~,
        host~,
        appearance~,
        size~,
        text_size~,
        right_to_left~,
        below?,
      ),
    ],
    plan?,
  )
  .filter(f => f.0.has_prefix("\{rule}:"))
  .map(f => f.0)
}

///|
test "repeated_text: a title and a field saying one thing trip it; different text does not" {
  let title = line("title", "Plan the first screen", [16, 96, 358, 41])
  let field = el("field", "text_field", [16, 160, 358, 44], fields={
    "text": "Plan the first screen",
    "label": "Title",
  })
  assert_eq(finds("repeated_text", [title, field]), ["repeated_text:S/s#title"])
  field["text"] = "Buy oat milk"
  assert_eq(finds("repeated_text", [title, field]), [])
}

///|
test "repeated_text: a Mac sheet and its window each say Note once" {
  let repeats = elements => {
    finds("repeated_text", elements, platform="macOS", size="760x560")
  }
  // The sheet covers only the first three points of the window's heading.
  let heading = line("text-5", "Note", [310, 394, 31, 16])
  let label = line("text-8", "Note", [175, 176, 30, 64])
  // A centred pane can start just below the bar too. The host reads it
  // with the window, before the toolbar, and the sheet after both.
  let pane = el("pane", "container", [100, 52, 560, 508])
  let bar = el("bar", "toolbar", [0, 0, 760, 52])
  let under = el("under", "text", [310, 338, 30, 16], fields={
    "text": "Soak",
    "hidden": true,
  })
  let window = [pane, under, heading, bar]
  let sheet = [
    el("sheet", "container", [145, 52, 470, 345]),
    label,
    el("field", "text_field", [213, 176, 372, 64]),
  ]
  assert_eq(repeats([..window, ..sheet]), [])
  assert_eq(repeats([heading, bar, ..sheet]), [])
  assert_eq(repeats([under, heading, ..sheet]), [])
  let again = line("again", "Note", [310, 430, 31, 16])
  let warning = ["repeated_text:S/s#text-5"]
  assert_eq(repeats([heading, again]), warning)
  assert_eq(repeats([heading, ..sheet, bar]), warning)
  // A sheet must be centred and touch the bottom of the toolbar.
  let left = el("left", "container", [0, 52, 300, 345])
  let inset = el("inset", "container", [145, 68, 470, 320])
  assert_eq(repeats([heading, bar, left, label]), warning)
  assert_eq(repeats([heading, bar, inset, label]), warning)
  assert_eq(repeats([..window, again, ..sheet]), warning)
  let second = line("second", "Note", [175, 260, 30, 16])
  assert_eq(repeats([..window, ..sheet, second]), ["repeated_text:S/s#text-8"])
}

///|
test "repeated_text: a Mac window's title may name what its field edits; an iPad's bar title, a text or a second field may not" {
  let title = line("navigation-title", "Clair de lune", [300, 16, 90, 16])
  let field = (id, y) => {
    el(id, "text_field", [600, y, 520, 24], fields={
      "text": "Clair de lune",
      "label": "Title",
    })
  }
  let edited = field("title-field", 120)
  let repeats = (elements, platform) => {
    finds("repeated_text", elements, platform~, size="1440x900")
  }
  assert_eq(repeats([title, edited], "macOS"), [])
  assert_eq(repeats([title, edited], "iPadOS"), [
    "repeated_text:S/s#navigation-title",
  ])
  let heading = line("heading", "Clair de lune", [600, 80, 200, 22])
  assert_eq(repeats([title, heading], "macOS"), [
    "repeated_text:S/s#navigation-title",
  ])
  assert_eq(repeats([title, heading, edited], "macOS"), [
    "repeated_text:S/s#navigation-title",
  ])
  // The content's own repeats, the title aside.
  assert_eq(repeats([heading, edited], "macOS"), ["repeated_text:S/s#heading"])
  assert_eq(repeats([title, edited, field("again", 160)], "macOS"), [
    "repeated_text:S/s#title-field",
  ])
}

///|
test "repeated_text: a Mac window's title may name its sidebar's selected row; a heading, or two rows, may not" {
  let sidebar = el("sidebar", "sidebar", [0, 0, 210, 900])
  let row = (id, y) => line(id, "December 2026", [21, y, 127, 16])
  let title = line("navigation-title", "December 2026", [294, 0, 1098, 52])
  let repeats = (elements : Array[Map[String, Json]], platform) => {
    finds("repeated_text", [sidebar, ..elements], platform~, size="1440x900")
  }
  let selected = row("row", 60)
  assert_eq(repeats([selected, title], "macOS"), [])
  assert_eq(repeats([selected, title], "iPadOS"), ["repeated_text:S/s#row"])
  // The field that edits the name the row and the title show.
  let field = el("field", "text_field", [600, 120, 520, 24], fields={
    "text": "December 2026",
    "label": "Title",
  })
  assert_eq(repeats([selected, title, field], "macOS"), [])
  let judged = ["repeated_text:S/s#row"]
  let heading = line("heading", "December 2026", [600, 80, 200, 22])
  assert_eq(repeats([selected, title, heading], "macOS"), judged)
  assert_eq(repeats([selected, heading], "macOS"), judged)
  assert_eq(repeats([selected, row("again", 92), title], "macOS"), judged)
}

///|
test "repeated_text: the values of a Mac Form's labelled rows may be equal; an unlabelled row's, one row's two or the window's title may not" {
  let judge = (elements, right_to_left) => {
    finds(
      "repeated_text",
      elements,
      platform="macOS",
      size="1080x660",
      right_to_left~,
    )
  }
  let row = (id, y) => section(id, [730, y, 340, 37], background="#F8F8F8")
  // A sign's tubes in an inspector, as macOS 27.2 draws three
  // `LabeledContent` rows, the last cut by the window's foot.
  let rows = [
    section("section", [730, 557, 340, 110], background="#F8F8F8"),
    row("row", 557),
    row("row-2", 594),
    row("row-3", 631),
  ]
  let bat = line("bat", "Bat", [740, 567, 21, 16])
  let first = line("first", "Burning", [1013, 567, 47, 16])
  let letters = line("letters", "Characters", [740, 641, 67, 16])
  let last = line("last", "Burning", [1013, 641, 47, 16])
  let form = [
    ..rows,
    bat,
    first,
    line("coin", "Coin", [740, 604, 28, 16]),
    line("second", "Dark", [1031, 604, 29, 16]),
    letters,
    last,
  ]
  assert_eq(judge(form, false), [])
  let judged = ["repeated_text:S/s#first"]
  // A row with no label of its own, or with its words on another line.
  assert_eq(judge([..rows, bat, first, last], false), judged)
  let under = line("under", "Characters", [740, 658, 67, 8])
  assert_eq(judge([..rows, bat, first, under, last], false), judged)
  // A label as wide as its room ends where its value starts; one that runs
  // on under the value is not beside it.
  let wide = (w : Double) => line("wide", "Characters", [740, 641, w, 16])
  assert_eq(judge([..rows, bat, first, wide(273), last], false), [])
  assert_eq(judge([..rows, bat, first, wide(275), last], false), judged)
  // One row's value said twice, and rows of no Form.
  let twice = line("twice", "Burning", [950, 567, 47, 16])
  assert_eq(judge([..rows, bat, twice, first], false), [
    "repeated_text:S/s#twice",
  ])
  assert_eq(judge([bat, first, letters, last], false), judged)
  // The window's title, over one value and over two.
  let title = line("navigation-title", "Burning", [22, 0, 938, 52])
  assert_eq(judge([..rows, bat, first, title], false), judged)
  assert_eq(judge([..form, title], false), judged)
  // Right to left, the label is on the right.
  let mirrored = form.map(e => {
    guard e["frame"] is [Number(x, ..), y, Number(w, ..), h] else { return e }
    let m = e.copy()
    m["frame"] = [Json::number(1080.0 - x - w), y, Json::number(w), h]
    m
  })
  assert_eq(judge(mirrored, true), [])
}

///|
test "repeated_text: a row's label in a wide layout's inspector may read as a word of the content beside it; a heading there, two rows' or no inspector's may not" {
  let judge = (elements, platform, size) => {
    finds("repeated_text", elements, platform~, size~)
  }
  // A log's legend under its chart, and the drilling opened beside it, as
  // the iOS host reads it on iPadOS 27.2 in a trial of 0.1.177.
  let content = [
    section("window", [0, 0, 1032, 1376], background="#F2F2F7"),
    line("legend", "Snow", [36, 457.5, 33.5, 16], points=13),
    line(
      "legend-2",
      "White ice, counts half",
      [101.5, 457.5, 131, 16],
      points=13,
    ),
  ]
  let inspector = el("inspector", "container", [672, 0, 360, 1376])
  let row = el("row", "container", [688, 375.5, 328, 52])
  let label = line("label", "Snow", [748, 391.5, 42, 20.5])
  let value = line("value", "14 cm", [947.5, 391.5, 48.5, 20.5])
  let opened = [..content, inspector, row, label, value]
  assert_eq(judge(opened, "iPadOS", "1032x1376"), [])
  // The unfolded Duo's inspector, at regular width.
  assert_eq(judge(opened, "iOS", "951x669"), [])
  let judged = ["repeated_text:S/s#legend"]
  // A label with no value after it on its line is no row's label.
  assert_eq(
    judge([..content, inspector, row, label], "iPadOS", "1032x1376"),
    judged,
  )
  // A heading in the inspector saying the word again still repeats it.
  let heading = line("heading", "Snow", [688, 86, 328, 54.5], points=22)
  assert_eq(judge([..opened, heading], "iPadOS", "1032x1376"), judged)
  // Two rows labelled alike in the inspector.
  let again = [
    el("row-2", "container", [688, 427.5, 328, 52]),
    line("label-2", "Snow", [748, 443.5, 42, 20.5]),
    line("value-2", "6 cm", [957.5, 443.5, 38.5, 20.5]),
  ]
  assert_eq(judge([..opened, ..again], "iPadOS", "1032x1376"), judged)
  // An iPhone at compact width has no inspector: the column is no inspector.
  assert_eq(judge(opened, "iOS", "390x844"), judged)
}

///|
test "repeated_text: a row stacked at an accessibility size, or for want of room, its label over its value, is a row in an inspector; a heading there, a value out of line or one at large that fits beside its label may not" {
  let judge = (elements, text_size) => {
    finds(
      "repeated_text",
      elements,
      platform="iPadOS",
      size="1032x1376",
      text_size~,
    )
  }
  // The turn opened in the inspector beside its list, as the iOS host reads
  // it on iPadOS at accessibility3 in a trial of 0.1.184 (Atumpan).
  let title = line("navigation-title", "Nana Kwabena", [380, 16, 120, 22])
  let inspector = el("inspector", "container", [672, 0, 360, 1376])
  let row = el("row", "container", [688, 400.5, 328, 132])
  let label = line("label", "Drummed by", [708, 416.5, 220.5, 48])
  let value = (x : Double) => line("value", "Nana Kwabena", [x, 468.5, 257, 48])
  let opened = [title, inspector, row, label, value(708)]
  assert_eq(judge(opened, "accessibility3"), [])
  let judged = ["repeated_text:S/s#navigation-title"]
  // A heading in the inspector saying the name again still repeats it.
  let heading = line("heading", "Nana Kwabena", [688, 86, 328, 108], points=44)
  assert_eq(judge([..opened, heading], "accessibility3"), judged)
  // A value not aligned under its label is no stacked row's.
  assert_eq(
    judge([title, inspector, row, label, value(740)], "accessibility3"),
    judged,
  )
  // At large iOS draws a row whose texts fit side by side on one line: two
  // such texts stacked are no row.
  let stacked = (width : Double) => {
    [
      title,
      inspector,
      row,
      line("label", "Drummed by", [748, 416.5, 90, 20.5]),
      line("value", "Nana Kwabena", [748, 441, width, 20.5]),
    ]
  }
  assert_eq(judge(stacked(110), "large"), judged)
  assert_eq(judge(stacked(160), "large"), judged)
  // Past the room beside the label, the value stands under it, as the
  // starter's `PropertyRow` lays it out.
  assert_eq(judge(stacked(161), "large"), [])
  // At the row's margin, with no symbol before it, it is a title over a
  // note, which says the name again.
  let titled = [
    line("name", "Nana Kwabena", [708, 416.5, 110, 20.5]),
    line("note", "Plays the atumpan at every durbar.", [708, 441, 288, 41]),
  ]
  assert_eq(judge([title, inspector, row, ..titled], "large"), judged)
}

///|
test "repeated_text: two rows of a Mac's inspector whose equal values wrap under their labels, as PropertyRow draws them, are a fact each" {
  // As macOS 27.3 draws the starter's `PropertyRow` in an inspector.
  let rows = (x : Double) => {
    [
      section("section", [620, 132, 250, 146], background="#F8F8F8"),
      section("row", [620, 132, 250, 73], background="#F8F8F8"),
      section("row-2", [620, 205, 250, 73], background="#F8F8F8"),
      line("warp", "Warp", [x, 142, 38, 16]),
      line("first", "Madder red, undyed cream", [x, 162, 126, 32]),
      line("weft", "Weft", [x, 215, 33, 16]),
      line("second", "Madder red, undyed cream", [x, 235, 126, 32]),
    ]
  }
  let judge = elements => {
    finds("repeated_text", elements, platform="macOS", size="880x560")
  }
  assert_eq(judge(rows(664)), [])
  assert_eq(judge(rows(630)), ["repeated_text:S/s#first"])
}

///|
test "repeated_text: a row's value in a split view's pane may read as a legend's key in the sidebar; one said twice in the pane, a heading there or a Mac's may not" {
  let judge = (elements, platform, size) => {
    finds("repeated_text", elements, platform~, size~)
  }
  // A reference's sidebar draws the year's ring with its legend, and the
  // pane opens the ruling entry, as the iOS host reads it on iPadOS in a
  // trial of 0.1.180 (Nakaiy).
  let sidebar = [
    el("column", "container", [0, 0, 280, 1376]),
    line("legend", "Iruvai, dry", [58.5, 365, 60, 16], points=13),
    line("legend-2", "Hulhangu, wet", [158.5, 365, 87, 16], points=13),
    el("sidebar", "sidebar", [0, 0, 280, 1376]),
  ]
  let pane = [
    el("row", "container", [380, 244.5, 552, 52]),
    line("label", "Monsoon", [440, 260.5, 71, 20.5]),
    line("value", "Iruvai, dry", [852, 260.5, 60, 20.5]),
  ]
  let opened = [..sidebar, ..pane]
  assert_eq(judge(opened, "iPadOS", "1032x1376"), [])
  // The unfolded Duo's split view, at regular width.
  assert_eq(judge(opened, "iOS", "951x669"), [])
  let judged = ["repeated_text:S/s#legend"]
  // A value with no label before it on its line is no row's value.
  let bare = [pane[0], pane[2]]
  assert_eq(judge([..sidebar, ..bare], "iPadOS", "1032x1376"), judged)
  // The pane saying the words again, as a heading, still repeats them.
  let heading = line("heading", "Iruvai, dry", [380, 86, 552, 54.5], points=22)
  assert_eq(judge([..opened, heading], "iPadOS", "1032x1376"), judged)
  // No column beside it: a screen of its own, no split view.
  assert_eq(judge([..sidebar[1:3], ..pane], "iPadOS", "1032x1376"), judged)
  // A Mac's value still reads as any other text does.
  assert_eq(judge(opened, "macOS", "1032x1376"), judged)
}

///|
test "primary_action: a form with none prominent, too many, or one disabled at rest trips it" {
  let name = el("name", "text_field", [16, 120, 358, 44], fields={
    "label": "Name",
  })
  let save = button("save")
  save.remove("prominent")
  assert_eq(finds("primary_action", [name, save]), ["primary_action:S/s"])
  assert_eq(finds("primary_action", [name, button("save")]), [])
  let three = [button("a"), button("b"), button("c")]
  assert_eq(finds("primary_action", three), ["primary_action:S/s"])
  assert_eq(finds("primary_action", [button("a"), button("b")]), [])
  let grey = button("save")
  grey["enabled"] = false
  assert_eq(finds("primary_action", [grey]), ["primary_action:S/s#save"])
  // A disabled secondary action beside an enabled prominent one passes.
  let secondary = button("delete")
  secondary.remove("prominent")
  secondary["enabled"] = false
  assert_eq(finds("primary_action", [button("save"), secondary]), [])
}

///|
test "primary_action: the item opened beside a sidebar or under a back button asks for no Save, and a prominent one in its bar trips it" {
  let name = el("name", "text_field", [320, 120, 358, 44], fields={
    "label": "Title",
  })
  let toggle = button("toggle")
  toggle.remove("prominent")
  let sidebar = el("sidebar", "sidebar", [0, 52, 280, 700])
  let back = el("back", "back", [8, 54, 44, 44])
  // Edits that apply as they are made: no confirmation is asked for.
  assert_eq(
    finds("primary_action", [sidebar, name, toggle], platform="macOS"),
    [],
  )
  assert_eq(finds("primary_action", [back, name, toggle]), [])
  // A prominent Save in the bar of a selected item is the finding.
  let bar = el("toolbar", "toolbar", [280, 0, 720, 52])
  let save = button("save")
  save["frame"] = [900, 10, 60, 30]
  assert_eq(
    finds(
      "primary_action",
      [bar, sidebar, name, toggle, save],
      platform="macOS",
    ),
    ["primary_action:S/s#save"],
  )
  // Prominent in the content, outside the bar, it confirms no edits.
  let act = button("act")
  act["frame"] = [320, 300, 120, 44]
  assert_eq(
    finds("primary_action", [bar, sidebar, name, toggle, act], platform="macOS"),
    [],
  )
  // The same form with neither, a sheet's, still asks for its confirmation.
  assert_eq(finds("primary_action", [bar, name, toggle]), ["primary_action:S/s"])
  assert_eq(finds("primary_action", [bar, name, toggle, save]), [])
  // A Mac's sheet drawn over the window beside its sidebar, over the text
  // it hid, is a sheet's form too, as Skyjabok's new item.
  let under = el("under", "text", [320, 400, 300, 20], fields={
    "text": "Hidden under the sheet",
    "hidden": true,
  })
  assert_eq(
    finds("primary_action", [sidebar, under, name, toggle], platform="macOS"),
    ["primary_action:S/s"],
  )
}

///|
test "primary_action: the item opened in a Mac window's inspector, with no sidebar, asks for no Save; a sheet's form over it does" {
  // A chart's lane and the dish opened beside it, macOS 27.2.
  let inspector = el("inspector", "container", [1120, 0, 320, 900])
  let opened = [
    el("window", "container", [0, 0, 1440, 900]),
    el("chart", "container", [0, 52, 1120, 848]),
    el("item-soup", "button", [20, 113, 1073, 42]),
    inspector,
    el("detail.title-field", "text_field", [1140, 157, 280, 16]),
    el("detail.delete", "button", [1326, 402, 94, 24]),
    el("toolbar", "toolbar", [0, 0, 1440, 52]),
  ]
  let judged = (
    elements : Array[Map[String, Json]],
    platform : String,
    right_to_left : Bool,
  ) => {
    finds(
      "primary_action",
      elements,
      platform~,
      size="1440x900",
      right_to_left~,
    )
  }
  assert_eq(judged(opened, "macOS", false), [])
  // Nor at an iPhone's regular width, the iPhone Duo's inner display; at
  // its compact width, see the Duo's test below.
  assert_eq(judged(opened, "iOS", false), [])
  // Its edits apply as they are made: a prominent Save in the bar trips it.
  let save = button("save")
  save["frame"] = [1380, 14, 40, 24]
  assert_eq(judged([..opened, save], "macOS", false), [
    "primary_action:S/s#save",
  ])
  // A sheet over the window, and a form in the window's own content.
  let asked = ["primary_action:S/s"]
  let name = el("name", "text_field", [560, 120, 320, 22])
  assert_eq(judged([..opened, name], "macOS", false), asked)
  // Right to left, the trailing column is the left one.
  assert_eq(judged(opened, "macOS", true), asked)
  let mirrored = opened.map(e => {
    guard e["frame"] is [Number(x, ..), y, Number(w, ..), h] else { return e }
    let m = e.copy()
    m["frame"] = [Json::number(1440.0 - x - w), y, Json::number(w), h]
    m
  })
  assert_eq(judged(mirrored, "macOS", true), [])
  // A column that does not end the window, or not as high as it, is none.
  inspector["frame"] = [1110, 0, 320, 900]
  assert_eq(judged(opened, "macOS", false), asked)
  inspector["frame"] = [1120, 52, 320, 848]
  assert_eq(judged(opened, "macOS", false), asked)
}

///|
/// A day opened in an iPad's inspector as the iOS host reads it (iPadOS
/// 27.2, 1032 pt wide): the glass and a stock Form's sections on it have no
/// `background`, the footer 17.5 pt over the next section.
fn ipad_inspector() -> Array[Map[String, Json]] {
  [
    section("window", [0, 0, 1032, 1376], background="#FFFFFF"),
    el("item-biella", "button", [24, 1010, 654, 52], fields={
      "label": "Rifugio Biella",
    }),
    el("inspector", "container", [702, 0, 330, 1376]),
    el("distance-row", "container", [718, 265.5, 298, 52]),
    el("detail.distance", "text_field", [813, 280.5, 155.5, 22], fields={
      "label": "Distance",
    }),
    el("via-row", "container", [718, 317.5, 298, 52]),
    el("footer", "container", [718, 369.5, 298, 46]),
    line("note", "The highest pass.", [718, 369.5, 298, 46]),
    el("climb-row", "container", [718, 433, 298, 52]),
    el("content-bar", "toolbar", [0, 32, 1032, 54]),
    el("inspector-bar", "toolbar", [702, 32, 330, 54]),
  ]
}

///|
test "an iPad's inspector with no sidebar trips no rule; the app's own fill in it and a sheet's form over the window do" {
  let of = (rule : String, elements : Array[Map[String, Json]]) => {
    finds(rule, elements, platform="iPadOS", size="1032x1376")
  }
  for rule in ["primary_action", "off_token", "spacing", "card"] {
    assert_eq(of(rule, ipad_inspector()), [], msg=rule)
  }
  // The glass and the sections are the system's, none left unjudged; a
  // container elsewhere whose fill is not read is.
  let unread = (elements : Array[Map[String, Json]]) => {
    unjudged([capture("S", "s", elements, platform="iPadOS", size="1032x1376")]).filter(u => {
        u.0 == "off_token"
      },
    )
  }
  assert_eq(unread(ipad_inspector()), [])
  let pane = el("pane", "container", [24, 154, 654, 200])
  assert_eq(unread([..ipad_inspector(), pane]), [("off_token", 1, 2)])
  // A fill of the app's own, of a row or of the whole column.
  for id in ["via-row", "inspector"] {
    let filled = ipad_inspector().map(e => {
      if e["id"] == Json::string(id) {
        e["background"] = "#CC3366"
      }
      e
    })
    assert_eq(of("off_token", filled), ["off_token:S/s#\{id}"])
  }
  // A form in a sheet, which the host reads without the window it covers,
  // and one over a window still read.
  let asked = ["primary_action:S/s"]
  let sheet = [
    section("sheet", [160, 180, 712, 1016], background="#F2F2F7"),
    el("name", "text_field", [196, 280, 640, 22], fields={ "label": "Name" }),
    el("cancel", "button", [176, 196, 44, 44], fields={ "label": "Cancel" }),
  ]
  assert_eq(of("primary_action", sheet), asked)
  assert_eq(of("primary_action", [..ipad_inspector(), ..sheet]), asked)
}

///|
test "primary_action: a thread's docked reply is no form, on iPad, iPhone and Mac; an editor's one field still asks for its confirmation" {
  let plain = (id : String, frame : Array[Double]) => {
    el(id, "button", frame, fields={ "label": Json::string(id) })
  }
  let shut = (id : String, frame : Array[Double]) => {
    let b = plain(id, frame)
    b["enabled"] = false
    b
  }
  // One thread whose drawing opens on a tap, as the hosts captured it in the
  // QA trial of 0.1.167: its last turn runs on behind the Mac's pill, and the
  // Mac's inspector, closed, cannot be hidden.
  let ipad = [
    el("window", "container", [0, 0, 1032, 1376]),
    plain("border-rain", [0, 966, 1032, 139]),
    line("turn", "Then we weave it.", [256, 1268, 391, 34]),
    el("talk.reply", "text_field", [272, 1304, 456, 44]),
    plain("talk.send", [732, 1304, 44, 44]),
    el("navigation-bar", "toolbar", [0, 32, 1032, 54]),
  ]
  let on_ipad = (elements : Array[Map[String, Json]]) => {
    finds("primary_action", elements, platform="iPadOS", size="1032x1376")
  }
  assert_eq(on_ipad(ipad), [])
  let mac = [
    el("window", "container", [0, 0, 1080, 740]),
    plain("border-rain", [0, 640, 1080, 148]),
    line("turn", "Hello Haile", [387, 687, 413, 48]),
    el("talk.reply", "text_field", [296, 704, 464, 20]),
    plain("talk.send", [764, 696, 36, 36]),
    el("toolbar", "toolbar", [0, 0, 1080, 52]),
    shut("hide-inspector", [1040, 14, 28, 24]),
  ]
  let on_mac = (elements : Array[Map[String, Json]]) => {
    finds("primary_action", elements, platform="macOS", size="1080x740")
  }
  assert_eq(on_mac(mac), [])
  let turn = line("turn", "Hello Haile", [16, 700, 280, 34])
  let reply = el("reply", "text_field", [16, 758, 310, 44])
  let send = plain("send", [330, 758, 44, 44])
  assert_eq(finds("primary_action", [turn, reply, send]), [])
  // The inspector beside the thread is a column of its own, its last text
  // scrolled past the window's foot and a button level with the reply.
  assert_eq(
    on_ipad([
      line("turn", "Then we weave it.", [36, 1127, 414, 145]),
      el("talk.reply", "text_field", [52, 1296, 456, 52]),
      plain("talk.send", [512, 1300, 44, 44]),
      el("inspector", "container", [592, 0, 440, 1376]),
      plain("border.agree", [608, 1290, 342, 50]),
      line("width", "Width, 4 fingers", [608, 1352, 408, 43]),
    ]),
    [],
  )
  // An editor: its field at the head, its Save plain in the bar or beside
  // it; a field at the foot with a text under it, no send, or two buttons.
  let asked = ["primary_action:S/s"]
  let bar = el("navigation-bar", "toolbar", [0, 60, 390, 54])
  let name = el("name", "text_field", [16, 130, 310, 44])
  let save = plain("save", [330, 65, 44, 44])
  assert_eq(finds("primary_action", [bar, save, name]), asked)
  let add = plain("add", [330, 130, 44, 44])
  assert_eq(finds("primary_action", [bar, name, add]), asked)
  let hint = line("hint", "As on its label", [16, 806, 200, 16])
  assert_eq(finds("primary_action", [turn, reply, send, hint]), asked)
  let cancel = plain("cancel", [16, 65, 60, 44])
  assert_eq(finds("primary_action", [bar, cancel, turn, reply]), asked)
  let clear = plain("clear", [282, 758, 44, 44])
  reply["frame"] = [16, 758, 262, 44]
  assert_eq(finds("primary_action", [turn, reply, clear, send]), asked)
  // A list's add row scrolled past the foot, as Kanji Deck's, is not docked.
  let draft = el("draft", "text_field", [96, 829, 261, 48])
  let plus = plain("plus", [36, 827, 52, 52])
  assert_eq(finds("primary_action", [turn, draft, plus]), asked)
  // Two fields are no reply, the last one docked or not.
  assert_eq(finds("primary_action", [name, turn, reply, send]), asked)
}

///|
test "truncated: a bar's title the system ends once its heading has scrolled out is no cut; one at rest is, and so is any other text" {
  // The starter's opened item: whole in its heading, "Book the dentist f…"
  // in the bar once that has scrolled out.
  let cut = (id : String) => {
    let e = line(id, "Book the dentist for next week", [140, 78, 120, 20])
    e["truncated"] = true
    e
  }
  let warned = (above : Double, size : String) => {
    let c = capture("S", "s", [cut("navigation-title"), cut("caption")], size~)
    guard c is Object(o) else { fail("a capture is an object") }
    o["beyond"] = { "above": Json::number(above), "below": 0 }
    @review.run(evidence("r1", [c]).captures(), [], system())
    .map(f => f.finding().key())
    .filter(k => k.has_prefix("truncated"))
  }
  assert_eq(warned(420, "393x852"), ["truncated:S/s#caption"])
  assert_eq(warned(0, "393x852"), [
    "truncated:S/s#navigation-title", "truncated:S/s#caption",
  ])
}

///|
test "truncated: a thread's docked reply of one line cut short of its draft is a warning; a form's one-line field, which scrolls, is not" {
  // Gambit's thread at accessibility3, the help's one-line `UITextField`
  // (QA trial of 0.1.176): "Queen to h5. Merry Christmas to you and Ezra!"
  // drawn "Queen to h5. M…".
  let draft = "Queen to h5. Merry Christmas to you and Ezra!"
  let one_line = (id : String, frame : Array[Double]) => {
    el(id, "text_field", frame, fields={
      "text": Json::string(draft),
      "truncated": Json::boolean(true),
    })
  }
  let turn = line("turn", "Your move.", [16, 700, 280, 34])
  let send = el("send", "button", [330, 758, 44, 44], fields={
    "label": Json::string("Send"),
  })
  let reply = one_line("thread.reply", [16, 758, 310, 52])
  assert_eq(finds("truncated", [turn, reply, send]), [
    "truncated:S/s#thread.reply",
  ])
  // The help's composer wraps its draft and grows with it: whole, no cut.
  let grown = el("thread.reply", "text_field", [16, 700, 310, 110], fields={
    "text": Json::string(draft),
    "multiline": Json::boolean(true),
  })
  assert_eq(finds("truncated", [turn, grown, send]), [])
  // A form's one-line field scrolls its typed value as it is edited.
  let bar = el("navigation-bar", "toolbar", [0, 60, 390, 54])
  let name = one_line("name", [16, 130, 358, 44])
  assert_eq(finds("truncated", [bar, name]), [])
  // A field of a vertical axis held to one line is cut wherever it is.
  name["multiline"] = Json::boolean(true)
  assert_eq(finds("truncated", [bar, name]), ["truncated:S/s#name"])
}

///|
test "primary_action: a list's plain create button and its rows ask for no prominent action" {
  // A list: its create button a plain `+` in the bar, its
  // rows buttons; the native pattern, as Reminders and Notes draw it.
  let bar = el("navigation-bar", "toolbar", [0, 54, 393, 96])
  let add = button("compose")
  add.remove("prominent")
  add["frame"] = [343, 54, 42, 44]
  let row = button("row.check")
  row.remove("prominent")
  row["frame"] = [16, 189, 361, 66]
  assert_eq(finds("primary_action", [bar, row, add]), [])
  assert_eq(finds("primary_action", [bar, row, add], platform="macOS"), [])
  // Nor does a disabled plain button there stand for a missing primary.
  row["enabled"] = false
  assert_eq(finds("primary_action", [bar, row, add]), [])
}

///|
test "primary_action: a split view's sidebar rows, its toggle and its add row ask for no prominent action" {
  // The starter's iPad list, as a 2026-12-15 trial drew it: the rows
  // buttons, the sidebar's toggle and add row, and its draft a field.
  let plain = (id : String, frame : Array[Double]) => {
    let b = button(id)
    b.remove("prominent")
    b["frame"] = Json::array(frame.map(n => Json::number(n)))
    b
  }
  let sidebar = el("sidebar", "sidebar", [0, 0, 280, 1376])
  let rows = [
    plain("item-first", [16, 134, 248, 64.5]),
    plain("item-second", [16, 198.5, 248, 64.5]),
  ]
  let toggle = plain("ToggleSidebar", [5, 35, 52.5, 44])
  let add = plain("items.add", [24, 360.5, 44, 44])
  let draft = el("items.draft", "text_field", [76, 371.5, 180, 22])
  let ipad = "1032x1376"
  assert_eq(
    finds("primary_action", [sidebar, ..rows, toggle, add, draft], size=ipad),
    [],
  )
  assert_eq(finds("primary_action", [sidebar, toggle, add, draft], size=ipad), [])
  // The Mac's: the draft and Add in the toolbar, its sidebar toggle over
  // the sidebar's column.
  let mac = [
    el("sidebar", "sidebar", [0, 0, 280, 900]),
    plain("item-first", [18, 56, 163, 34]),
    el("toolbar", "toolbar", [0, 0, 1440, 52]),
    plain("button", [240, 14, 28, 24]),
    el("items.draft", "text_field", [288, 14, 240, 24]),
    plain("items.add", [536, 14, 24, 24]),
  ]
  assert_eq(finds("primary_action", mac, platform="macOS", size="1440x900"), [])
  // The detail beside them: its field a form, the item opened and no modal,
  // so a prominent Save in its bar trips it and a plain one does not.
  let field = el("detail.title-field", "text_field", [396, 126.5, 520, 25])
  let walked = plain("detail.toggle", [376, 319, 560, 44])
  let bar = el("navigation-bar", "toolbar", [280, 32, 752, 50])
  let save = button("detail.rename")
  save["frame"] = [965.5, 43, 46.5, 28.5]
  let split = [sidebar, ..rows, toggle, add, draft, bar, field, walked]
  assert_eq(finds("primary_action", [..split, save], size=ipad), [
    "primary_action:S/s#detail.rename",
  ])
  save.remove("prominent")
  assert_eq(finds("primary_action", [..split, save], size=ipad), [])
  // Disabled at rest beside it: the detail's button warns, a sidebar row not.
  walked["enabled"] = false
  rows[0]["enabled"] = false
  assert_eq(finds("primary_action", [..split, save], size=ipad), [
    "primary_action:S/s#detail.toggle",
  ])
}

///|
test "primary_action: a calendar beside an inspector's form, and what stands before the window's title, may be disabled" {
  let off = (id : String, frame : Array[Double]) => {
    let b = button(id)
    b.remove("prominent")
    b["enabled"] = false
    b["frame"] = Json::array(frame.map(n => Json::number(n)))
    b
  }
  // A month and the day opened in the Mac's inspector, macOS 27.2.
  let split = [
    el("window", "container", [0, 0, 1440, 900]),
    el("sidebar", "sidebar", [0, 0, 210, 900]),
    el("month", "container", [210, 52, 890, 848]),
    el("inspector", "container", [1100, 0, 340, 900]),
    el("section", "container", [1110, 352, 320, 36]),
    el("detail.title-field", "text_field", [1164, 362, 256, 16]),
    el("toolbar", "toolbar", [0, 0, 1440, 52]),
    line("navigation-title", "New Kolam", [294, 0, 1098, 52]),
  ]
  let judged = (more : Array[Map[String, Json]]) => {
    finds(
      "primary_action",
      [..split, ..more],
      platform="macOS",
      size="1440x900",
    )
  }
  let day = off("day.12-31", [720, 659, 115, 134])
  let next = off("month.next", [259, 14, 27, 24])
  assert_eq(judged([day, next]), [])
  // The form's own, in its bar or its column, under its sections.
  let save = off("save", [1402, 14, 24, 24])
  let delete = off("delete", [1120, 630, 104, 24])
  assert_eq(judged([day, next, save, delete]), [
    "primary_action:S/s#save", "primary_action:S/s#delete",
  ])
  // A field beside the calendar makes the form the calendar's too.
  let note = el("note", "text_field", [475, 820, 256, 16])
  assert_eq(judged([note, day]), ["primary_action:S/s#day.12-31"])
  // Right to left, the window is mirrored.
  let mirrored = [..split, day, next, save].map(e => {
    guard e["frame"] is [Number(x, ..), y, Number(w, ..), h] else { return e }
    e["frame"] = [Json::number(1440.0 - x - w), y, Json::number(w), h]
    e
  })
  assert_eq(
    finds(
      "primary_action",
      mirrored,
      platform="macOS",
      size="1440x900",
      right_to_left=true,
    ),
    ["primary_action:S/s#save"],
  )
}

///|
test "primary_action: a picker's selected choices are no prominent actions" {
  // A new-habit form: the chosen symbol and colour
  // chips draw filled, selected; only Add is an action.
  let name = el("name", "text_field", [16, 120, 358, 44], fields={
    "label": "Name",
  })
  let chip = (id : String) => {
    let c = button(id)
    c["selected"] = true
    c
  }
  let chips = [chip("form.symbol.book.fill"), chip("form.color.coral")]
  assert_eq(
    finds("primary_action", [name, ..chips, button("form.save"), button("x")]),
    [],
  )
  // A selected choice is no primary either: a form with nothing else
  // prominent still asks for its confirmation.
  let save = button("form.save")
  save.remove("prominent")
  assert_eq(finds("primary_action", [name, ..chips, save]), [
    "primary_action:S/s",
  ])
}

///|
test "mac_navigation: a back button and no sidebar on the Mac trips it" {
  let back = el("back", "back", [8, 8, 24, 24], fields={ "label": "Back" })
  assert_eq(finds("mac_navigation", [back], platform="macOS"), [
    "mac_navigation:S/s#back",
  ])
  let sidebar = el("sidebar", "sidebar", [0, 0, 120, 844])
  assert_eq(finds("mac_navigation", [sidebar, back], platform="macOS"), [])
  assert_eq(finds("mac_navigation", [back]), [])
}

///|
test "mac_toolbar: actions in the content and none in the toolbar trips it" {
  let add = button("add")
  add["frame"] = [300, 80, 60, 24]
  assert_eq(finds("mac_toolbar", [add], platform="macOS"), ["mac_toolbar:S/s"])
  let toolbar = el("toolbar", "toolbar", [0, 0, 390, 52])
  let tool = button("add")
  tool["frame"] = [300, 14, 60, 24]
  assert_eq(finds("mac_toolbar", [toolbar, tool], platform="macOS"), [])
  // Flush with the toolbar's bottom edge is still in it.
  let flush = button("add")
  flush["frame"] = [300, 28, 60, 24]
  assert_eq(finds("mac_toolbar", [toolbar, flush], platform="macOS"), [])
  assert_eq(finds("mac_toolbar", [add]), [])
}

///|
test "mac_sizing: a 44 pt control or 34 pt text on the Mac trips it; Mac sizes do not" {
  let tall = button("add")
  assert_eq(finds("mac_sizing", [tall], platform="macOS"), [
    "mac_sizing:S/s#add",
  ])
  let big = line("title", "Items", [20, 60, 200, 41], points=34.0)
  assert_eq(finds("mac_sizing", [big], platform="macOS"), [
    "mac_sizing:S/s#title",
  ])
  let small = button("add")
  small["frame"] = [300, 14, 60, 22]
  let body = line("title", "Items", [20, 60, 200, 16], points=13.0)
  assert_eq(finds("mac_sizing", [small, body], platform="macOS"), [])
  assert_eq(finds("mac_sizing", [tall, big]), [])
}

///|
test "readable_width: a Mac field over the readable width, or a line over 80 characters, trips it" {
  // The capture's window is 390 pt wide: a field holds 312 pt at most.
  let wide = el("draft", "text_field", [16, 80, 358, 22], fields={
    "label": "New item",
  })
  assert_eq(finds("readable_width", [wide], platform="macOS"), [
    "readable_width:S/s#draft",
  ])
  let bounded = el("draft", "text_field", [16, 80, 240, 22], fields={
    "label": "New item",
  })
  assert_eq(finds("readable_width", [bounded], platform="macOS"), [])
  assert_eq(finds("readable_width", [wide]), [])
  let long = "A paragraph long enough to fill a line of the column, " +
    "so its width decides how many characters a line holds."
  // 374 pt at 8 pt: 93 characters a line.
  let column = line("body", long, [8, 100, 374, 60], points=8.0)
  assert_eq(finds("readable_width", [column]), ["readable_width:S/s#body"])
  // 358 pt at 17 pt: 42 characters a line.
  let narrow = line("body", long, [16, 100, 358, 60])
  assert_eq(finds("readable_width", [narrow]), [])
}

///|
test "readable_width: body text across the starter's readable column at its margin passes on the Mac" {
  let long = "A paragraph long enough to fill a line of the column, " +
    "so its width decides how many characters a line holds, " +
    "and then some more words to be sure it wraps."
  // The starter's `ItemDetailScreen.readable`, 552 pt, less 16 pt a side:
  // 520 pt at the Mac's 13 pt, 80 characters a line.
  let column = line("body", long, [196, 100, 520, 60], points=13.0)
  assert_eq(finds("readable_width", [column], platform="macOS"), [])
  // The old 560 pt column's 528 pt: 81.2 characters a line, as Pyaw's thread was.
  let old = line("body", long, [196, 100, 528, 60], points=13.0)
  assert_eq(finds("readable_width", [old], platform="macOS"), [
    "readable_width:S/s#body",
  ])
}

///|
/// A Mac window's `Table`, a `heading` beside it: its header and two rows of
/// three cells, each saying what `said` holds for it, the second row drawn in
/// `fill`.
fn table(
  said : Array[String],
  fill~ : String = "#F4F5F5",
  part~ : Bool = true,
) -> Array[Map[String, Json]] {
  let box = (id, frame, fill : String) => {
    el(id, "container", frame, fields={
      "background": Json::string(fill),
      "part": Json::boolean(part),
    })
  }
  let elements = [
    el("window", "container", [0, 0, 1440, 900], fields={
      "background": "#FFFFFF",
    }),
    line("heading", "Nights", [20, 660, 80, 16], points=13),
    el("table", "container", [0, 708, 1440, 192], fields={
      "background": "#FFFFFF",
    }),
    box("header", [0, 708, 1440, 28], "#FFFFFF"),
  ]
  for i, text in said {
    let x = 16.0 + (i % 3).to_double() * 257.0
    let y = 741.0 + (i / 3).to_double() * 24.0
    elements.push(
      box("cell-\{i}", [x, y, 240, 24], if i < 3 { "#FFFFFF" } else { fill }),
    )
    elements.push(line("text-\{i}", text, [x, y + 4, 60, 16], points=13))
  }
  elements
}

///|
/// Every key the rules find in a Mac window of `elements`, but the coverage
/// of its variants.
fn mac_window(elements : Array[Map[String, Json]]) -> Array[String] raise {
  found([
    capture("S", "s", elements, platform="macOS", host="macOS", size="1440x900"),
  ])
  .map(f => f.0)
  .filter(key => !key.has_prefix("coverage"))
}

///|
test "a Mac Table's rows trip no rule, alternating or selected, its cells' values equal" {
  let said = ["Biella", "0 m", "14 km", "Fanes", "0 m", "14 km"]
  for fill in ["#F4F5F5", "#841D41", "#DCDCDC"] {
    assert_eq(mac_window(table(said, fill~)), [], msg=fill)
  }
  // Its host reads the Table's own fill between its cells: a row's, or one
  // the app gives it.
  let filled = (fill : String) => {
    let elements = table(said)
    elements[2]["background"] = Json::string(fill)
    mac_window(elements)
  }
  assert_eq(filled("#F4F5F5"), [])
  assert_eq(filled("#FFF4E0"), ["off_token:S/s#table", "backgrounds:S/s"])
  // The same boxes drawn by the app.
  let own = mac_window(table(said, part=false))
  for
    key in [
      "card:S/s#cell-3", "off_token:S/s#cell-3", "repeated_text:S/s#text-1",
    ] {
    assert_true(own.contains(key), msg="\{key} in \{own.join(", ")}")
  }
  // A Table of one column runs from side to side.
  let wide = (part : Bool) => {
    let elements = table([])
    elements.push(
      el("cell", "container", [0, 741, 1440, 24], fields={
        "background": "#F4F5F5",
        "part": Json::boolean(part),
      }),
    )
    mac_window(elements).contains("backgrounds:S/s")
  }
  assert_eq((wide(true), wide(false)), (false, true))
}

///|
test "a card the app draws beside a Mac Table, and what it draws in a cell, are still judged" {
  let said = ["Biella", "0 m", "14 km", "Fanes", "0 m", "14 km"]
  let finds = (more : Array[Map[String, Json]]) => {
    mac_window([..table(said), ..more])
  }
  let card = el("card", "container", [20, 100, 400, 200], fields={
    "background": "#FFF4E0",
  })
  assert_eq(finds([card]), ["off_token:S/s#card", "card:S/s#card"])
  // In the second row's first cell, whose fill is the system's.
  let chip = el("chip", "container", [100, 767, 60, 20], fields={
    "background": "#FFF4E0",
  })
  let found = finds([chip])
  assert_true(found.contains("card:S/s#chip"), msg=found.join(", "))
  let faint = line("faint", "Closed", [100, 769, 60, 16], points=13)
  faint["foreground"] = "#B0B0B0"
  faint["background"] = "#F4F5F5"
  faint["measured"] = true
  let found = finds([faint])
  assert_true(found.contains("contrast:S/s#faint"), msg=found.join(", "))
  let small = el("go", "button", [100, 769, 18, 16], fields={ "label": "Go" })
  let found = finds([small])
  assert_true(found.contains("target_size:S/s#go"), msg=found.join(", "))
  // A heading may name the row it opens; one cell says a thing once.
  let again = line("again", "Fanes", [20, 400, 60, 16], points=13)
  assert_eq(finds([again]), [])
  again["frame"] = [100, 769, 60, 16]
  assert_true(finds([again]).contains("repeated_text:S/s#text-3"))
}

///|
test "readable_width: a phone Form stretched across a regular-width iPad pane trips it; one at a readable width does not" {
  // KanjiDeck's detail on the 13-inch iPad (QA v0.1.22, docs/qa): the field 672
  // pt wide, the Toggle's switch 643 pt from its row's leading edge.
  let stretched = [
    el("detail.title-field", "text_field", [320, 397.5, 672, 22], fields={
      "label": "意味",
      "text": "mountain",
    }),
    el("detail.toggle", "toggle", [300, 465.5, 712, 44], fields={
      "label": "覚えた",
    }),
    el("toggle", "toggle", [943, 472, 51, 31], fields={
      "label": "覚えた",
      "part": true,
    }),
  ]
  assert_eq(
    finds("readable_width", stretched, platform="iPadOS", size="1032x1376"),
    [
      "readable_width:S/s#detail.title-field", "readable_width:S/s#detail.toggle",
    ],
  )
  // The same in a 560 pt column centred in the pane.
  let column = [
    el("detail.title-field", "text_field", [416, 397.5, 520, 22], fields={
      "label": "意味",
      "text": "mountain",
    }),
    el("detail.toggle", "toggle", [396, 465.5, 560, 44], fields={
      "label": "覚えた",
    }),
    el("toggle", "toggle", [889, 472, 51, 31], fields={
      "label": "覚えた",
      "part": true,
    }),
  ]
  assert_eq(
    finds("readable_width", column, platform="iPadOS", size="1032x1376"),
    [],
  )
  // A compact-width iPad window draws the phone's stack, not judged so.
  assert_eq(
    finds("readable_width", stretched, platform="iPadOS", size="600x1376"),
    [],
  )
}

///|
test "card: a card in a card trips it, one card on iOS does not, any card on the Mac does" {
  let page = el("page", "container", [0, 0, 390, 844], fields={
    "background": "#F2F2F7",
  })
  let outer = el("outer", "container", [16, 100, 358, 300], fields={
    "background": "#FFF4E0",
  })
  let inner = el("inner", "container", [32, 120, 326, 100], fields={
    "background": "#EADBC0",
  })
  assert_eq(finds("card", [page, outer, inner]), ["card:S/s#inner"])
  assert_eq(finds("card", [page, outer]), [])
  assert_eq(finds("card", [page, outer], platform="macOS"), ["card:S/s#outer"])
}

///|
test "card, off_token: a Mac sheet over a grid is the system's, an inset card in it is the app's" {
  let bar = el("toolbar", "toolbar", [0, 0, 880, 52])
  let grid = el("grid", "container", [0, 100, 880, 460])
  for seen in [("light", "#F9F9F9"), ("dark", "#1D1D1D")] {
    let sheet = section("container-4", [205, 52, 470, 345], background=seen.1)
    let editor = [
      grid,
      bar,
      sheet,
      el("editor.title-field", "text_field", [270, 130, 375, 16]),
      el("editor.note-field", "text_field", [273, 176, 372, 64]),
      el("editor.cancel", "button", [515, 353, 66, 24]),
      el("editor.save", "button", [589, 353, 66, 24]),
    ]
    for rule in ["card", "off_token"] {
      let of = elements => {
        finds(
          rule,
          elements,
          platform="macOS",
          size="880x560",
          appearance=seen.0,
        )
      }
      assert_eq(of(editor), [])
      // SwiftUI can give a child the same identifier as its container.
      for id in ["card", "container-4"] {
        let card = section(id, [225, 120, 430, 130], background="#FFF4E0")
        assert_eq(of([..editor, card]), ["\{rule}:S/s#\{id}"])
      }
      // The same fill and frame in the window, before the bar, are the app's.
      assert_eq(of([grid, sheet, bar]), ["\{rule}:S/s#container-4"])
    }
  }
}

///|
test "card: the system's grouped sections, in a split view's columns, a sheet or a Mac form, are no cards" {
  // An iPad detail's middle column, inset-grouped: the column the grouped
  // background, its rows the grouped sections, in light and in dark, where
  // the rows of a column beside the sidebar are elevated.
  let window = (bg : String) => {
    el("window", "container", [0, 0, 390, 844], fields={
      "background": Json::string(bg),
    })
  }
  let column = (bg : String) => {
    el("column", "container", [100, 0, 190, 844], fields={
      "background": Json::string(bg),
    })
  }
  let row = (bg : String) => {
    el("row", "container", [108, 100, 174, 44], fields={
      "background": Json::string(bg),
    })
  }
  assert_eq(
    finds("card", [window("#BDBDC3"), column("#F2F2F7"), row("#FFFFFF")]),
    [],
  )
  assert_eq(
    finds(
      "card",
      [window("#000000"), column("#000000"), row("#1C1C1E")],
      appearance="dark",
    ),
    [],
  )
  assert_eq(
    finds(
      "card",
      [window("#000000"), column("#1C1C1E"), row("#2C2C2E")],
      appearance="dark",
    ),
    [],
  )
  // A Mac sheet's grouped Form: its sections are the system's.
  let sheet = el("sheet", "container", [100, 52, 190, 400], fields={
    "background": "#FFFFFF",
  })
  let section = el("section", "container", [120, 100, 150, 36], fields={
    "background": "#F7F7F7",
  })
  assert_eq(
    finds("card", [window("#FFFFFF"), sheet, section], platform="macOS"),
    [],
  )
  // An app's own card in a column is still one.
  assert_eq(
    finds("card", [window("#BDBDC3"), column("#FFF4E0"), row("#EADBC0")]),
    ["card:S/s#row"],
  )
}

///|
test "backgrounds: two full-width fills on one screen trip it; one does not" {
  let band = el("header", "container", [0, 0, 390, 198], fields={
    "background": "#FFFFFF",
  })
  let list = el("list", "container", [0, 198, 390, 646], fields={
    "background": "#ECECEC",
  })
  assert_eq(finds("backgrounds", [band, list]), ["backgrounds:S/s"])
  band["background"] = "#ECECEC"
  assert_eq(finds("backgrounds", [band, list]), [])
}

///|
test "target_size: a control in a bar is measured by the bar's height, its hit area" {
  let bar = el("navigation-bar", "toolbar", [0, 54.5, 393, 44])
  let save = el("save", "button", [330.5, 62.5, 46.5, 28.5], fields={
    "label": "Save",
  })
  assert_eq(finds("target_size", [bar, save]), [])
  // Outside a bar, its drawn frame is its hit area.
  assert_eq(finds("target_size", [save]), ["target_size:S/s#save"])
  // A bar does not widen it.
  let narrow = el("narrow", "button", [330.5, 62.5, 30, 28.5], fields={
    "label": "Edit",
  })
  assert_eq(finds("target_size", [bar, narrow]), ["target_size:S/s#narrow"])
}

///|
test "type_scale: six text sizes, or a heading not the largest, trips it" {
  let sizes = [
    line("a", "One", [16, 100, 200, 20], points=34.0, weight="bold"),
    line("b", "Two", [16, 140, 200, 20], points=22.0),
    line("c", "Three", [16, 180, 200, 20], points=17.0),
    line("d", "Four", [16, 220, 200, 20], points=15.0),
    line("e", "Five", [16, 260, 200, 20], points=13.0),
  ]
  assert_eq(finds("type_scale", sizes), [])
  sizes.push(line("f", "Six", [16, 300, 200, 20], points=12.0))
  assert_eq(finds("type_scale", sizes), ["type_scale:S/s"])
  let heading = line("title", "Items", [16, 60, 200, 20])
  heading["heading"] = true
  let big = line("hero", "Hello", [16, 100, 200, 40], points=34.0)
  assert_eq(finds("type_scale", [heading, big]), ["type_scale:S/s#title"])
  heading["points"] = 34.0
  assert_eq(finds("type_scale", [heading, big]), [])
}

///|
test "type_scale: an element that joins several texts counts its smallest size and its largest" {
  let joined = (id : String, y : Double, points : Double, largest : Double) => {
    let e = line(id, id, [16, y, 200, 40], points~)
    e["largest"] = Json::number(largest)
    e
  }
  // Two readouts over their captions: 28, 17, 13, 22 and 20 pt, a size of
  // both an element's own and another's largest counted once.
  let screen = [
    line("name", "Aït Moussa", [16, 100, 200, 34], points=28.0),
    line("place", "Sidi Hssain", [16, 140, 200, 20], points=17.0),
    joined("harvest", 180, 13.0, 22.0),
    line("price", "816 dirhams", [16, 240, 200, 24], points=20.0),
    joined("first", 280, 13.0, 17.0),
  ]
  assert_eq(finds("type_scale", screen), [])
  // The sixth is a largest alone.
  screen.push(joined("last", 340, 13.0, 34.0))
  assert_eq(finds("type_scale", screen), ["type_scale:S/s"])
}

///|
test "type_scale: a bar's title and buttons, at the system's sizes, are not counted; content is, under a bar too" {
  let heading = (e : Map[String, Json]) => {
    e["heading"] = true
    e
  }
  // Aod's plan and its inspector on an iPad at accessibility3, scrolled, as
  // the evidence records them (the QA trial of 0.1.166): the large title at
  // 52 pt, the inspector's inline title and the bars' buttons at 21 pt.
  let screen = [
    line("shore.figure", "2:40 PM", [20, 151.5, 401.5, 53], points=44.0),
    line("shore.low-water", "Low water", [20, 208.5, 490.5, 86], points=36.0),
    heading(
      line("navigation-title", "The Shore", [20, 86, 244, 62.5], points=52.0),
    ),
    el("navigation-bar", "toolbar", [0, 32, 1032, 119.5]),
    line("text", "Dry 2:24 PM", [628, 167, 260, 96], points=40.0),
    line("text-2", "4:30 PM", [747, 545.5, 130, 43], points=33.0),
    el("navigation-bar", "toolbar", [592, 32, 440, 54]),
    el("bed.change", "button", [966.5, 32, 51.5, 44], fields={
      "label": "Edit",
      "points": 21,
    }),
    heading(
      line("navigation-title", "Long Table", [760, 41, 104, 26], points=21.0),
    ),
  ]
  let scale = elements => {
    finds("type_scale", elements, platform="iPadOS", size="1032x1376")
  }
  assert_eq(scale(screen), [])
  // Six sizes in the content warn, the sixth of a text scrolled under the
  // inspector's bar: the bar holds its frame, but the app sets its size.
  screen.push(line("text-3", "Second year", [628, 705.5, 213, 48], points=30.0))
  assert_eq(scale(screen), [])
  screen.push(line("text-4", "This Tide", [608, 40, 140, 40], points=28.0))
  assert_eq(scale(screen), ["type_scale:S/s"])
}

///|
test "type_scale: a tool of one value's readout is its hero, not text its heading must top" {
  let tool = "# Plan\n\n## Reference\n\nFollows: a tool of one value (`tide-xcode help screens`), one readout.\n"
  // Takaran's opened rice: a 22 pt title2 over the water to pour, 72 pt
  // bold, 128 pt in the iPad's pane.
  let heading = line("detail.title", "Jasmine", [16, 100, 300, 28], points=22.0)
  heading["heading"] = true
  let cups = line(
    "detail.cups",
    "2 cups of rice",
    [16, 300, 300, 22],
    points=17.0,
  )
  let water = (points : Double) => {
    line(
      "detail.readout",
      "540 ml",
      [16, 140, 300, 150],
      points~,
      weight="bold",
    )
  }
  assert_eq(finds("type_scale", [heading, water(72.0), cups], plan=tool), [])
  assert_eq(finds("type_scale", [heading, water(128.0), cups], plan=tool), [])
  // A plan of another kind, or none: the readout tops the heading.
  assert_eq(finds("type_scale", [heading, water(72.0), cups]), [
    "type_scale:S/s#detail.title",
  ])
  // Text beside the readout larger than the heading still warns.
  let note = line("detail.note", "Rinse twice", [16, 330, 300, 30], points=28.0)
  assert_eq(finds("type_scale", [heading, water(72.0), note], plan=tool), [
    "type_scale:S/s#detail.title",
  ])
  // A heading smaller than ordinary text: a 13 pt heading over 17 pt rows.
  let small = line("rows.title", "Rice", [16, 60, 200, 16], points=13.0)
  small["heading"] = true
  let row = line("rows.first", "Jasmine", [16, 90, 200, 22], points=17.0)
  assert_eq(finds("type_scale", [small, row], plan=tool), [
    "type_scale:S/s#rows.title",
  ])
  // Of two readout-sized texts, the larger is the hero, whichever comes
  // first: the other, 30 pt, stays under a 40 pt heading.
  let large = line("rows.title", "Jasmine", [16, 60, 300, 44], points=40.0)
  large["heading"] = true
  let unit = line("detail.unit", "ml", [16, 300, 300, 34], points=30.0)
  assert_eq(finds("type_scale", [large, water(72.0), unit], plan=tool), [])
  assert_eq(finds("type_scale", [large, unit, water(72.0)], plan=tool), [])
}

///|
test "type_scale: an iPhone Duo's bar title, read as the navigation-title, tops no heading of the screen's" {
  let tool = "# Plan\n\n## Reference\n\nFollows: a tool of one value (`tide-xcode help screens`), one readout.\n"
  // Prakham's list folded on iPhone Duo, 466x678, as the evidence records
  // it (a 2026-12-19 QA trial): the system's large title, 28 pt, in the bar
  // across the top, over the list's own 17 pt heading.
  let heading = (e : Map[String, Json]) => {
    e["heading"] = true
    e
  }
  let title = (id : String, read_as_heading : Bool) => {
    let e = line(id, "Today", [20, 31, 78.5, 34], points=28.0, weight="bold")
    e["heading"] = Json::boolean(read_as_heading)
    e
  }
  let screen = [
    line("text", "Buddho", [160, 98, 62, 20.5], weight="semibold"),
    line("counter.readout", "71", [136.5, 197, 109, 100.5], points=84.0),
    line("text-2", "of 108", [169.5, 297.5, 43.5, 18], points=15.0),
    line("text-3", "Round 2 of 3", [142, 394, 98, 20.5]),
    heading(line("text-4", "Today’s Chants", [32, 526.5, 121.5, 20.5])),
    el("navigation-bar", "toolbar", [0, 24, 466, 58]),
  ]
  let read = (t : Map[String, Json]) => [..screen, t]
  assert_eq(
    finds(
      "type_scale",
      read(title("navigation-title", true)),
      size="466x678",
      plan=tool,
    ),
    [],
  )
  // Read as content text, as the host read it before, it topped the heading.
  assert_eq(
    finds("type_scale", read(title("text-5", false)), size="466x678", plan=tool),
    ["type_scale:S/s#text-4"],
  )
}

///|
test "type_scale: a size in several weights is one size, as an iPad split view draws" {
  // An iPad's text 1032 pt wide, as the system weighs it (iOS 27.2).
  let drawn = (
    id : String,
    points : Double,
    weight : String,
    frame : Array[Double],
  ) => line(id, id, frame, points~, weight~)
  let heading = (e : Map[String, Json]) => {
    e["heading"] = true
    e
  }
  let bar = el("bar", "toolbar", [0, 32, 420, 54])
  // The opened item at accessibility3: its title, a row, a Form's section
  // header, the sidebar's, the bar's title.
  let detail = [
    bar,
    heading(el("form-header", "container", [446, 390.5, 560, 68])),
    heading(el("list-header", "container", [16, 86, 388, 70])),
    drawn("Harbor at Dusk", 43, "semibold", [466, 136, 520, 52]),
    drawn("Maker", 40, "regular", [466, 218, 106, 48]),
    heading(drawn("The Bottle", 40, "semibold", [446, 390.5, 560, 68])),
    heading(drawn("In a Pen", 40, "medium", [16, 86, 388, 70])),
    heading(drawn("Inks", 21, "semibold", [190, 41, 39.5, 26])),
  ]
  assert_eq(finds("type_scale", detail, platform="iPadOS", size="1032x1376"), [])
  // Nothing opened, at large: ContentUnavailableView beside the sidebar.
  let empty = [
    bar,
    heading(el("list-header", "container", [16, 86, 248, 44])),
    drawn("No Ink Selected", 20, "bold", [582.5, 650.5, 147.5, 87.5]),
    drawn("Choose one", 20, "regular", [385, 741, 542, 24]),
    heading(drawn("On the Shelf", 17, "medium", [16, 86, 248, 44])),
    drawn("Ink Deleted", 17, "regular", [32, 1312, 86.5, 20.5]),
    heading(drawn("Inks", 17, "semibold", [16, 43.5, 33, 21])),
  ]
  assert_eq(finds("type_scale", empty, platform="iPadOS", size="1032x1376"), [])
}

///|
test "type_scale: an iOS section's header is the heading of its own rows, not of the section before" {
  // The starter's title field, its section alone, then a headed section
  // (iOS 27.2, 393 pt wide).
  let cell = (id : String, y : Double, h : Double, heading : Bool) => {
    el(id, "container", [16, y, 361, h], fields={
      "heading": Json::boolean(heading),
    })
  }
  let field = el("title-field", "text_field", [36, 166, 321, 25], fields={
    "label": "Title",
    "text": "Lemon rice",
    "points": 20,
    "weight": "semibold",
  })
  let title = line("title", "Notes", [16, 531.5, 361, 40.5], weight="semibold")
  title["heading"] = true
  let notes = line("notes", "Peanuts apart.", [36, 586.5, 321, 20])
  let more = line("more", "Until noon.", [36, 680, 321, 20])
  let after = line("after", "Large", [36, 780, 321, 25], points=20.0)
  let form = [
    cell("first", 151, 55, false),
    field,
    cell("header", 531.5, 40.5, true),
    title,
    // Half a point off the header's foot, as frames round.
    cell("row", 571.5, 94.5, false),
    notes,
    cell("row-2", 666, 52, false),
    more,
    cell("apart", 766, 52, false),
    after,
  ]
  assert_eq(finds("type_scale", form), [])
  // Drawn smaller than a row of its own section, any of them, it is judged.
  title["points"] = 15.0
  assert_eq(finds("type_scale", form), ["type_scale:S/s#title"])
  notes["points"] = 13.0
  assert_eq(finds("type_scale", form), ["type_scale:S/s#title"])
  notes["points"] = 17.0
  title["points"] = 17.0
  // A figure in its rows, at title 3 or larger, is the section's hero: no
  // row its header must top.
  more["points"] = 20.0
  assert_eq(finds("type_scale", form), [])
  more["points"] = 17.0
  // A title in no section's header is the screen's.
  let screen = form.filter(e => e.get("id") != Some("header"))
  assert_eq(finds("type_scale", screen), ["type_scale:S/s#title"])
}

///|
test "type_scale: an iOS section's header over a field is its label, not judged against what is typed" {
  // The starter's detail as Grybai drew it (iOS 27.2, 393 pt wide): its
  // header over the title field's section, the field 20 pt, the header 17.
  let header = el("container-6", "container", [16, 310.5, 361, 40.5], fields={
    "heading": true,
  })
  let name = line("text-2", "Name", [16, 310.5, 361, 40.5], weight="semibold")
  name["heading"] = true
  let row = el("container-4", "container", [16, 351, 361, 55])
  let field = el("detail.title-field", "text_field", [36, 366, 321, 25], fields={
    "label": "Name",
    "text": "",
    "points": 20,
    "weight": "semibold",
  })
  let detail = [header, name, row, field]
  assert_eq(finds("type_scale", detail), [])
  // A text in the field's row is still its section's, and judged.
  name["points"] = 15.0
  let note = line("note", "Found in May", [36, 366, 321, 25])
  assert_eq(finds("type_scale", detail + [note]), ["type_scale:S/s#text-2"])
}

///|
test "type_scale: the header macOS draws over a grouped Form's section is its section's heading; a page's is the screen's" {
  // An inspector beside a board (macOS 27.2, 1440 pt wide).
  let header = line(
    "header",
    "Row 3, Block 2",
    [1140, 62, 80, 14],
    points=11.0,
    weight="semibold",
  )
  header["heading"] = true
  let section = el("section", "container", [1130, 82, 300, 117], fields={
    "background": "#F8F8F8",
  })
  let row = el("row", "container", [1130, 82, 300, 39], fields={
    "background": "#F8F8F8",
  })
  let label = line("label", "Pattern", [1140, 92, 45, 16], points=13.0)
  let last = line("last", "Sewn", [1140, 169, 34, 16], points=13.0)
  let board = line("board", "Winter Quilt", [300, 100, 200, 26], points=22.0)
  let form = [section, row, header, label, last, board]
  let scale = (elements : Array[Map[String, Json]]) => {
    finds("type_scale", elements, platform="macOS", size="1440x900")
  }
  assert_eq(scale(form), [])
  // A row the app draws larger than the system does, or a header smaller.
  last["points"] = 14.0
  assert_eq(scale(form), ["type_scale:S/s#header"])
  last["points"] = 13.0
  header["points"] = 10.0
  assert_eq(scale(form), ["type_scale:S/s#header"])
  header["points"] = 11.0
  // Over no section, or under one, it is the screen's heading.
  assert_eq(scale([header, label, last]), ["type_scale:S/s#header"])
  header["frame"] = [1140, 209, 80, 14]
  assert_eq(scale(form), ["type_scale:S/s#header"])
}

///|
test "type_scale: a Mac window's heading is compared with the window's text, a sheet's with the sheet's" {
  let scale = (elements : Array[Map[String, Json]]) => {
    finds("type_scale", elements, platform="macOS", size="1100x680")
  }
  // A count tied in a sheet over the window that lists the evenings.
  let standing = line("standing", "21 evenings", [20, 70, 100, 21], points=17.0)
  standing["heading"] = true
  let bar = el("bar", "toolbar", [0, 0, 1100, 52])
  let sheet = el("sheet", "container", [315, 52, 470, 585])
  let title = line("title", "Tonight", [335, 72, 80, 21], points=17.0)
  title["heading"] = true
  let total = line("total", "38", [335, 300, 40, 32], points=26.0)
  assert_eq(scale([standing, bar, sheet, total]), [])
  // Beside it in the window, or in the sheet under its own heading, it is.
  let beside = line("beside", "38", [20, 300, 40, 32], points=26.0)
  assert_eq(scale([standing, beside, bar, sheet]), ["type_scale:S/s#standing"])
  assert_eq(scale([standing, bar, sheet, title, total]), [
    "type_scale:S/s#title",
  ])
  assert_eq(scale([standing, bar, total]), ["type_scale:S/s#standing"])
}

///|
test "type_scale: a Mac List's section header is its section's heading, not the inspector's or an undo bar's" {
  // Kvasek's feeds under their header, the opened feed's form in the
  // inspector beside them, the undo bar over them (macOS 27.2, 880 pt wide).
  let header = line(
    "header",
    "In the Order Fed",
    [16, 390, 89, 14],
    points=11.0,
    weight="semibold",
  )
  header["heading"] = true
  let row = line("row", "Rye 1:5:5", [18, 415, 469, 16], points=13.0)
  let elements = [
    el("list", "container", [0, 108, 520, 452]),
    el("cell", "container", [16, 383, 471, 28], fields={
      "part": Json::boolean(true),
    }),
    header,
    row,
    line("undo", "Feed Deleted", [36, 68, 81, 16], points=13.0),
    el("inspector", "container", [520, 108, 360, 452]),
    line("label", "Fed With", [540, 128, 55, 16], points=13.0),
  ]
  let scale = (elements : Array[Map[String, Json]]) => {
    finds("type_scale", elements, platform="macOS", size="880x560")
  }
  assert_eq(scale(elements), [])
  // A header the app sets smaller, or a row larger than the system's body.
  header["points"] = 10.0
  assert_eq(scale(elements), ["type_scale:S/s#header"])
  header["points"] = 11.0
  row["points"] = 14.0
  assert_eq(scale(elements), ["type_scale:S/s#header"])
  row["points"] = 13.0
  // A later section's rows are its own header's, not this one's.
  let next = line("next", "Starters", [16, 450, 60, 14], points=11.0)
  next["heading"] = true
  let large = line("large", "Wheat", [18, 475, 469, 20], points=14.0)
  let two = [
    ..elements,
    el("cell-2", "container", [16, 443, 471, 28], fields={
      "part": Json::boolean(true),
    }),
    next,
    large,
  ]
  assert_eq(scale(two), ["type_scale:S/s#next"])
  // A heading in an ordinary container, no section's cell, ends no section:
  // the larger row under it is still the first header's, and it the
  // screen's heading.
  let plain = [
    ..elements,
    el("group", "container", [16, 443, 471, 28]),
    next,
    large,
  ]
  assert_eq(scale(plain), ["type_scale:S/s#header", "type_scale:S/s#next"])
  // A row's own cell, with no heading in it, ends no section either.
  let rows = [
    ..elements,
    el("row-2", "container", [16, 470, 471, 28], fields={
      "part": Json::boolean(true),
    }),
    large,
  ]
  assert_eq(scale(rows), ["type_scale:S/s#header"])
  // In no cell of a List, it is the screen's heading.
  let screen = elements.filter(e => e.get("id") != Some("cell"))
  assert_eq(scale(screen), ["type_scale:S/s#header"])
}

///|
test "sample_content: developer text trips it; what a person would write does not" {
  for
    said in [
      "Review it on the host", "Item 1", "Lorem ipsum dolor", "items.add", "itemFirst",
      "Test", "test test", "Test – 1", "Test item", "test 1", "Test item, Due in 31 days · Whole house",
      "Row 7", "Row 7, Widest", "Widest, Row 7, Decrement", "Row 1", "Cell 3", "Cell 3, Block 2",
      "Row 1, Item 2", "Row 1, Due in 2 days",
    ] {
    assert_eq(
      finds("sample_content", [line("row", said, [16, 100, 200, 20])]),
      ["sample_content:S/s#row"],
    )
  }
  for
    said in [
      "Buy oat milk", "Call the dentist at 9", "Pick up the contest form", "Test the smoke alarms, Due in 31 days · Whole house",
      "Host dinner on Friday", "Capture, edit and share", "دھوئیں کا الارم test کریں",
      "Sample item", "Widest Row, 7 dots", "Widest Row, 7 dots, Decrement", "Row 3, Block 2",
      "Row 3, Block 2, Churn Dash", "Seat 4, Row 12", "Next, at row 48", "Row 47 of 120",
      "Blanket for Nain, Row 47 of 120", "Row 47 / 120", "Item 3 of 12",
    ] {
    assert_eq(
      finds("sample_content", [line("row", said, [16, 100, 200, 20])]),
      [],
    )
  }
  let row = el("row", "button", [16, 100, 358, 44], fields={
    "label": "Review it on the host",
    "prominent": true,
    "foreground": "#FFFFFF",
    "measured": true,
  })
  assert_eq(finds("sample_content", [row]), ["sample_content:S/s#row"])
  // A row whose shown title is a placeholder.
  let item = el("item", "button", [16, 100, 358, 44], fields={
    "label": "Item 1",
    "foreground": "#000000",
    "measured": true,
  })
  assert_eq(finds("sample_content", [item]), ["sample_content:S/s#item"])
}

///|
test "sample_content: a button's label that no pixel shows is the interface's, not sample content" {
  // A seed tray's cell, a drawing whose VoiceOver label "Cell 1" is a key of
  // the string catalog: the host reads no color of words off it.
  let cell = el("tray.cell-1", "button", [396, 234, 56, 56], fields={
    "label": "Cell 1",
    "value": "empty",
    "points": 17,
  })
  assert_eq(finds("sample_content", [cell]), [])
  assert_eq(finds("sample_content", [cell], platform="macOS"), [])
}

///|
test "a stock control's part, sized by the system and no action of the app's, trips no taste rule" {
  let page = el("button", "button", [130, 167, 11, 330], fields={
    "label": "scroll bar",
    "part": true,
  })
  assert_eq(finds("mac_sizing", [page], platform="macOS"), [])
  // Nor is it an action of the app's, in the content or out of it.
  assert_eq(finds("mac_toolbar", [page], platform="macOS"), [])
  assert_eq(finds("primary_action", [page], platform="macOS"), [])
}

///|
test "target_size: a field in a list row is measured by the row's height, its hit area" {
  let row = el("row", "container", [16, 349.5, 361, 66])
  let field = el("draft", "text_field", [88, 371.5, 269, 22], fields={
    "label": "New item",
  })
  assert_eq(finds("target_size", [row, field]), [])
  // Outside a row, on the screen itself, the field is its own hit area.
  let screen = el("screen", "container", [0, 0, 393, 852])
  assert_eq(finds("target_size", [screen, field]), ["target_size:S/s#draft"])
  // A row lends its height to a field, not to a button drawn small in it.
  let button = el("more", "button", [330, 371.5, 22, 22], fields={
    "label": "More",
  })
  assert_eq(finds("target_size", [row, button]), ["target_size:S/s#more"])
}

///|
test "target_size: a slider in a list row of any height is measured by the row's; one in no row is not, whatever its frame" {
  let screen = [
    section("screen", [0, 0, 1032, 1376], background="#F2F2F7"),
    section("list", [0, 0, 1032, 1376], background="#F2F2F7"),
  ]
  let row = frame => section("row", frame, background="#FFFFFF")
  let slider = frame => el("left", "slider", frame, fields={ "label": "Left" })
  // As an iPad on iOS 27.2 draws them: beside its label, under it, and both
  // at accessibility3.
  for
    stock in [
      [row([376, 350.5, 560, 61]), slider([644, 365.5, 220, 31])],
      [row([376, 445, 560, 102.5]), slider([396, 495, 520, 31])],
      [row([446, 458.5, 560, 130]), slider([466, 534, 220, 31])],
      [row([446, 607.5, 560, 182]), slider([466, 737, 520, 31])],
    ] {
    assert_eq(finds("target_size", [..screen, ..stock], platform="iPadOS"), [])
  }
  let judged = ["target_size:S/s#left"]
  let free = slider([40, 512, 952, 31])
  assert_eq(finds("target_size", [..screen, free], platform="iPadOS"), judged)
  // Its correction is one that clears it: no frame does.
  let e = evidence("r1", [
    capture("S", "s", [..screen, free], platform="iPadOS", host="iOS"),
  ])
  let said = @review.run(e.captures(), e.captures().map(c => c.id()), system())
    .filter(f => f.finding().key() == judged[0])
    .map(f => ToJson::to_json(f.finding()).stringify())
  assert_eq(said.length(), 1)
  assert_true(said[0].contains("put it in a List's or Form's row"))
  // A row gives a slider no width.
  let narrow = [row([376, 350.5, 560, 61]), slider([644, 365.5, 40, 31])]
  assert_eq(
    finds("target_size", [..screen, ..narrow], platform="iPadOS"),
    judged,
  )
}

///|
test "target_size: a Mac's radio button as tall as its regular control size is the system's; a mini one warns" {
  let radios = (heights : Array[Double]) => {
    heights.mapi((i, h) => {
      el("radio-\{i}", "radio", [330, 224.0 + i.to_double() * 22.0, 340, h], fields={
        "label": "Choice \{i}",
      })
    })
  }
  // As macOS 27.2 draws a Picker's: in a grouped Form, and as a radio group.
  let stock = radios([16.0, 16.2, 16.5, 16.8])
  assert_eq(finds("target_size", stock, platform="macOS"), [])
  // At `.mini`, and the tallest at `.small`.
  let small = radios([12.0, 14.6])
  let judged = ["target_size:S/s#radio-0", "target_size:S/s#radio-1"]
  assert_eq(finds("target_size", small, platform="macOS"), judged)
  // Its correction is one that clears it: no frame does.
  let e = evidence("r1", [
    capture("S", "s", small, platform="macOS", host="macOS"),
  ])
  let said = @review.run(e.captures(), e.captures().map(c => c.id()), system())
    .filter(f => judged.contains(f.finding().key()))
    .map(f => ToJson::to_json(f.finding()).stringify())
  assert_eq(said.length(), 2)
  assert_true(
    said.iter().all(f => f.contains("draw it at `.controlSize(.regular)`")),
  )
  // Its width is judged as any control's.
  let narrow = el("radio", "radio", [330, 224, 16, 16.5], fields={
    "label": "Worn",
  })
  assert_eq(finds("target_size", [narrow], platform="macOS"), [
    "target_size:S/s#radio",
  ])
}

///|
test "target_size: a row the window's edge cuts is still its list's, and its slider is measured by it" {
  let screen = [
    section("screen", [0, 0, 393, 852], background="#F2F2F7"),
    section("list", [0, 0, 393, 852], background="#F2F2F7"),
  ]
  let row = frame => section("row", frame, background="#FFFFFF")
  let slider = frame => {
    el("water", "slider", frame, fields={ "label": "Water" })
  }
  let judged = (elements : Array[Map[String, Json]]) => {
    finds("target_size", [..screen, ..elements], size="393x852")
  }
  // A Form scrolled to its end at accessibility3 (iOS 27.2).
  let water = slider([36, 118.5, 321, 31])
  assert_eq(judged([row([16, -23, 361, 187.5]), water]), [])
  // What fills the row, or its head, is in it, not around it.
  for h in [187.5, 120.0] {
    let content = el("content", "container", [16, -23, 361, h])
    assert_eq(judged([row([16, -23, 361, 187.5]), content, water]), [])
  }
  // Cut by the window's foot.
  assert_eq(judged([row([16, 700, 361, 187.5]), slider([36, 800, 321, 31])]), [])
  // In no row, beside a cut one or alone.
  assert_eq(judged([water]), ["target_size:S/s#water"])
  assert_eq(judged([row([16, -100, 361, 187.5]), water]), [
    "target_size:S/s#water",
  ])
  // What is scrolled as tall as the window is no row.
  assert_eq(judged([row([16, -23, 361, 1200]), water]), [
    "target_size:S/s#water",
  ])
}

///|
test "card: a container the window's edge cuts is judged against the one around it" {
  let pane = section("pane", [0, 0, 390, 844], background="#FFF4E0")
  let group = y => section("group", [16, y, 358, 120], background="#FFF4E0")
  for y in [100.0, -40.0, 800.0] {
    assert_eq(finds("card", [pane, group(y)], platform="macOS"), [])
  }
}

///|
test "target_size: a row's button is measured by its hit area, the row whose click acts on it" {
  // The Mac's sidebar: a label 17.5 pt tall in a 32 pt row the List selects.
  let row = el("item-first", "button", [21, 59.5, 218, 17.5], fields={
    "label": "Water the plants",
    "hit": [0, 52, 280, 32],
  })
  assert_eq(finds("target_size", [row], platform="macOS"), [])
  // Narrow, too: the row is as wide as its List.
  row["frame"] = [21, 59.5, 12, 17.5]
  assert_eq(finds("target_size", [row], platform="macOS"), [])
  // A row itself under the minimum is judged.
  row["hit"] = [0, 52, 280, 18]
  assert_eq(finds("target_size", [row], platform="macOS"), [
    "target_size:S/s#item-first",
  ])
  // With no hit area of its own the button is its frame.
  row.remove("hit")
  row["frame"] = [21, 59.5, 218, 17.5]
  assert_eq(finds("target_size", [row], platform="macOS"), [
    "target_size:S/s#item-first",
  ])
}

///|
/// A section of a Mac's grouped Form at `frame`, filled as macOS fills it.
fn section(
  id : String,
  frame : Array[Double],
  background~ : String = "#F7F7F7",
) -> Map[String, Json] {
  el(id, "container", frame, fields={ "background": Json::string(background) })
}

///|
test "target_size: a grouped Form's field is as tall as macOS draws it; one the app sizes is judged" {
  let field = (height : Double) => {
    el("title", "text_field", [645, 82, 465, height], fields={
      "label": "Title",
    })
  }
  let judged = ["target_size:S/s#title"]
  let form = section("form-row", [600, 72, 520, 36])
  assert_eq(finds("target_size", [form, field(16)], platform="macOS"), [])
  // A section of several rows is one container.
  let tall = section("form-row", [600, 72, 520, 108])
  assert_eq(finds("target_size", [tall, field(16)], platform="macOS"), [])
  // Shorter than the Form draws it, outside a Form, or in the app's own
  // card: the app's.
  assert_eq(finds("target_size", [form, field(13)], platform="macOS"), judged)
  assert_eq(finds("target_size", [field(16)], platform="macOS"), judged)
  // A field on the window's own background is in no Form.
  let window = section("window", [0, 0, 1440, 900], background="#FFFFFF")
  assert_eq(finds("target_size", [window, field(16)], platform="macOS"), judged)
  let card = section("card", [600, 72, 520, 36], background="#FFF4E0")
  assert_eq(finds("target_size", [card, field(16)], platform="macOS"), judged)
  // A button in the Form's row is no field.
  let button = el("more", "button", [645, 82, 60, 16], fields={
    "label": "More",
  })
  assert_eq(finds("target_size", [form, button], platform="macOS"), [
    "target_size:S/s#more",
  ])
}

///|
test "target_size: a Mac's slider is as tall as its control size; one smaller than the stock is judged, and its correction is the one that clears it" {
  let slider = (width : Double, height : Double) => {
    el("left", "slider", [838, 253, width, height], fields={ "label": "Left" })
  }
  let row = section("form-row", [600, 243, 520, 37])
  // As macOS draws it at `.regular`, in a grouped Form's row and in none.
  assert_eq(finds("target_size", [row, slider(220, 16)], platform="macOS"), [])
  assert_eq(finds("target_size", [slider(220, 16)], platform="macOS"), [])
  // `.small`, and one too narrow at the stock height.
  let judged = ["target_size:S/s#left"]
  let small = [row, slider(220, 14)]
  assert_eq(finds("target_size", small, platform="macOS"), judged)
  let narrow = [row, slider(12, 16)]
  assert_eq(finds("target_size", narrow, platform="macOS"), judged)
  let corrected = elements => {
    let e = evidence("r1", [
      capture("S", "s", elements, platform="macOS", host="macOS"),
    ])
    let said = @review.run(
        e.captures(),
        e.captures().map(c => c.id()),
        system(),
      )
      .filter(f => f.finding().key() == judged[0])
      .map(f => ToJson::to_json(f.finding()).stringify())
    assert_eq(said.length(), 1)
    said[0]
  }
  assert_true(corrected(small).contains(".controlSize(.regular)"))
  // No control size widens it.
  assert_true(corrected(narrow).contains("enlarge its hit area"))
}

///|
test "a grouped Form in a Mac's inspector, its sections filled a level lighter, trips no rule; the app's own cards there do" {
  // As the Mac host reads it at the window's trailing edge, in light.
  let form = (fill : String) => {
    let elements = [
      section("window", [0, 0, 1440, 900], background="#FFFFFF"),
      section("picture-row", [1110, 62, 320, 280], background=fill),
      section("name-row", [1110, 352, 320, 36], background=fill),
      el("title", "text_field", [1165, 362, 255, 16], fields={
        "label": "Title",
      }),
    ]
    let of = (rule : String) => {
      finds(rule, elements, platform="macOS", size="1440x900")
    }
    [..of("off_token"), ..of("card"), ..of("target_size")]
  }
  assert_eq(form("#F8F8F8"), [])
  let own = form("#FFF4E0")
  for
    key in [
      "off_token:S/s#picture-row", "off_token:S/s#name-row", "card:S/s#picture-row",
      "target_size:S/s#title",
    ] {
    assert_true(own.contains(key), msg=key)
  }
}

///|
test "mac_sizing: a List row as tall as its wrapped title is no touch target; one padded to 44 pt is" {
  let row = (label : String, height : Double) => {
    el("row", "button", [21, 57, 243, height], fields={
      "label": Json::string(label),
      "measured": true,
      "hit": [0, 52, 280, height + 9.5],
    })
  }
  let long = "Call the landlord about the dripping kitchen tap and ask whether the plumber can come before Friday"
  assert_eq(finds("mac_sizing", [row(long, 64.5)], platform="macOS"), [])
  // Words twice as wide, as Chinese is set.
  let chinese = "给房东打电话说厨房水龙头漏水的事再问问水管工星期五下午之前能不能来一趟"
  assert_eq(finds("mac_sizing", [row(chinese, 64.5)], platform="macOS"), [])
  let judged = ["mac_sizing:S/s#row"]
  assert_eq(
    finds("mac_sizing", [row("Buy oat milk", 44)], platform="macOS"),
    judged,
  )
  // Outside a List's row, a long label excuses no height.
  let button = row(long, 64.5)
  button.remove("hit")
  assert_eq(finds("mac_sizing", [button], platform="macOS"), judged)
}

///|
test "target_size: a bar's item is measured by its hit area, when UIKit gives it more than its frame" {
  let bar = el("navigation-bar", "toolbar", [-100, 32, 380, 107.5])
  // A stock `+` in an iPad's sidebar bar.
  let add = el("add", "button", [230.5, 35, 41.5, 44], fields={
    "label": "Add",
    "hit": [229, 35, 44, 44],
  })
  assert_eq(finds("target_size", [bar, add], platform="iPadOS"), [])
  // One the app frames smaller is hit in no more than that.
  add["hit"] = [229, 35, 30, 44]
  assert_eq(finds("target_size", [bar, add], platform="iPadOS"), [
    "target_size:S/s#add",
  ])
}

///|
test "readable_width: right to left, a control row's label is at its right, its switch at its left" {
  let row = el("detail.toggle", "toggle", [20, 465.5, 712, 44], fields={
    "label": "Done",
  })
  let switch = x => {
    el("toggle", "toggle", [x, 472, 51, 31], fields={
      "label": "Done",
      "part": true,
    })
  }
  let mirrored = elements => {
    finds(
      "readable_width",
      elements,
      platform="iPadOS",
      size="1032x1376",
      right_to_left=true,
    )
  }
  assert_eq(mirrored([row, switch(38)]), ["readable_width:S/s#detail.toggle"])
  assert_eq(mirrored([row, switch(600)]), [])
}

///|
/// What the size, spacing and repeat rules find in `elements`.
fn form_finds(
  elements : Array[Map[String, Json]],
  platform : String,
) -> Array[String] raise {
  [
    ..finds("target_size", elements, platform~, size="1032x1376"),
    ..finds("spacing", elements, platform~, size="1032x1376"),
    ..finds("repeated_text", elements, platform~, size="1032x1376"),
  ]
}

///|
test "a Form's stock rows, as each host reads them, trip no size, spacing or repeat rule" {
  let named = (label : String) => { "label": Json::string(label) }
  let part = (id, frame) => {
    el(id, "button", frame, fields={ "label": "Remaining", "part": true })
  }
  // An iPad's: a row each, its picker and its date 34.5 pt tall in 44.
  let row = (id, y) => section(id, [376, y, 560, 44], background="#FFFFFF")
  let ipad = [
    row("row", 196),
    line("text", "Roaster", [396, 208, 58.5, 20.5]),
    line("text-2", "Fritz Coffee", [827, 208, 89, 20.5]),
    row("row-2", 240),
    el(
      "detail.roast",
      "picker",
      [849.5, 245, 66.5, 34.5],
      fields=named("Roast"),
    ),
    row("row-3", 284),
    line("text-3", "Roasted On", [396, 296, 89, 20.5]),
    el("detail.roasted", "picker", [798, 289, 118, 34.5], fields=named("Date")),
    row("row-4", 328),
    part("less", [822, 334, 46.5, 32]),
    part("more", [869.5, 334, 46.5, 32]),
    row("row-5", 372),
    line("text-4", "Enough For", [396, 384, 87.5, 20.5]),
    line("text-5", "12 cups", [857, 384, 59, 20.5]),
  ]
  assert_eq(form_finds(ipad, "iPadOS"), [])
  // A Mac's: a section's rows, as tall as the control each holds.
  let row = (id, y, height : Double) => section(id, [600, y, 520, height])
  let mac = [
    section("section", [600, 118, 520, 193]),
    row("row", 118, 37),
    line("text", "Roaster", [610, 128.5, 47, 16]),
    line("text-2", "Fritz Coffee", [1038, 128.5, 72, 16]),
    row("row-2", 155, 38),
    line("text-3", "Roast", [610, 165.5, 35, 16]),
    el("detail.roast", "picker", [1032, 162, 78, 24], fields=named("Roast")),
    row("row-3", 193, 40),
    line("text-4", "Roasted On", [610, 204, 71, 16]),
    el("detail.roasted", "picker", [1012, 200, 98, 24], fields=named("Date")),
    row("row-4", 233, 41),
    line("text-5", "Remaining", [610, 244, 64, 16]),
    line("detail.grams", "180 g", [1046, 244, 36, 16]),
    part("more", [1090, 240, 20, 12]),
    part("less", [1090, 252, 20, 12]),
    row("row-5", 274, 37),
    line("text-6", "Enough For", [610, 285, 70, 16]),
    line("text-7", "12 cups", [1063, 285, 47, 16]),
  ]
  assert_eq(form_finds(mac, "macOS"), [])
}

///|
test "spacing: a grouped Form's section gaps in an inspector's glass are the system's; the same gaps the app sets outside one are judged" {
  // Parikrama's detail in `wide`'s inspector on the 13-inch iPad, as the
  // host reads it in the QA trial of 0.1.117: each section and each section's header
  // a `container` around its one element, on glass, with no `background`,
  // 17.5 pt from a section's foot to the next header.
  let glass = (id, frame) => el(id, "container", frame)
  let form = [
    glass("container-6", [688, 86, 328, 54.5]),
    line("detail.title", "Main Gate", [688, 86, 328, 54.5]),
    glass("container-3", [688, 140.5, 328, 52]),
    el("detail.toggle", "button", [688, 140.5, 328, 52], fields={
      "label": "Mark as Not Passed",
    }),
    glass("container-7", [688, 210, 328, 40.5]),
    line("text-3", "On the Ring", [688, 210, 328, 40.5]),
    glass("container-4", [688, 250.5, 328, 74]),
    line("text-2", "South side, by the main gate", [688, 250.5, 328, 74]),
    glass("container-8", [688, 342, 328, 40.5]),
    line("text-4", "Note", [688, 342, 328, 40.5]),
    glass("container-5", [688, 382.5, 328, 94.5]),
    line("detail.note", "Where the walk starts.", [688, 382.5, 328, 94.5]),
  ]
  let inspector = glass("container-2", [672, 0, 360, 1376])
  let found = elements => {
    finds("spacing", elements, platform="iPadOS", size="1032x1376")
  }
  assert_eq(found([inspector, ..form]), [])
  // Outside an inspector the host reads a stock section's fill: one it
  // reads none of is the app's, and its gaps are judged.
  assert_eq(found(form), ["spacing:S/s#text-3", "spacing:S/s#text-4"])
}

///|
test "a Form row's own button and repeated text are judged" {
  let button = (frame : Array[Double]) => {
    el("go", "button", frame, fields={ "label": "Go" })
  }
  let row = section("row", [376, 240, 560, 44], background="#FFFFFF")
  let framed = [row, button([856, 247, 60, 30])]
  assert_eq(form_finds(framed, "iPadOS"), ["target_size:S/s#go"])
  // A picker outside a row has no row to be measured by.
  let alone = el("pick", "picker", [849.5, 245, 35.5, 34.5], fields={
    "label": "Roast",
  })
  assert_eq(form_finds([alone], "iPadOS"), ["target_size:S/s#pick"])
  assert_eq(form_finds([row, alone], "iPadOS"), [])
  // A field the app frames narrow in its row is the app's.
  let field = el("grams", "text_field", [849.5, 245, 35.5, 34.5], fields={
    "label": "Grams",
  })
  assert_eq(form_finds([row, field], "iPadOS"), ["target_size:S/s#grams"])
  let stack = [
    section("section", [600, 118, 520, 108]),
    section("row", [600, 118, 520, 71]),
    line("first", "Washed", [610, 128, 61, 16]),
    line("second", "Sun dried", [610, 162, 60, 16]),
    section("row-2", [600, 189, 520, 37]),
    line("third", "Washed", [610, 199.5, 61, 16]),
  ]
  assert_eq(form_finds(stack, "macOS"), ["repeated_text:S/s#first"])
}

///|
test "target_size: a Form picker iOS stacks under its label is the row's, whatever the row's height; one in a tall row of the app's own is not" {
  let picker = (id, frame) => {
    el(id, "picker", frame, fields={ "label": "Kind, Pickled greens" })
  }
  let row = (y, height : Double) => {
    section("row", [16, y, 361, height], background="#FFFFFF")
  }
  // As iOS 27.2 draws them: a label of one line at Large, of two, and one
  // at accessibility3. The host reads the label in the picker's.
  for
    stacked in [
      [row(203, 89), picker("kind", [36, 242.5, 316.5, 34.5])],
      [row(240, 110.5), picker("kind", [36, 301.5, 316.5, 34.5])],
      [row(295, 147.5), picker("kind", [36, 362, 321, 65.5])],
    ] {
    assert_eq(finds("target_size", stacked), [])
  }
  // Centred in a row the app makes 120 pt tall, its label hidden or beside.
  for x in [36.0, 304.5] {
    let alone = [row(350.5, 150), picker("kind", [x, 408.5, 52.5, 34.5])]
    assert_eq(finds("target_size", alone), ["target_size:S/s#kind"])
  }
  // Under a text of the app's own, in a stack it spaces.
  let stack = [
    row(800.5, 108.5),
    line("name", "Kind", [36, 815.5, 34.5, 20.5]),
    picker("kind", [36, 859.5, 52.5, 34.5]),
  ]
  assert_eq(finds("target_size", stack), ["target_size:S/s#kind"])
}

///|
test "target_size: a Form DatePicker iOS puts under its label is the row's; a picker the app stacks under a text is not" {
  let row = (y, height : Double) => {
    section("row", [16, y, 361, height], background="#FFFFFF")
  }
  let date = frame => {
    el("day", "picker", frame, fields={
      "label": "Date Picker",
      "value": "Nov 15, 2023",
    })
  }
  let label = frame => line("name", "The day it was opened", frame)
  // As iOS 27.2 draws them: the date and the time at Large, a date alone,
  // one under a label of two texts, and both sizes of accessibility3.
  for
    stock in [
      [row(168, 112.5), label([36, 183, 245, 42.5]), date([36, 229.5, 216, 36])],
      [
        row(280.5, 110.5),
        label([36, 295.5, 278, 42.5]),
        date([36, 341.5, 125, 34.5]),
      ],
      [
        row(280.5, 134.5),
        label([36, 295.5, 245, 42.5]),
        line("more", "A second line", [36, 341.5, 92, 18]),
        date([36, 363.5, 216, 36]),
      ],
      [
        row(181.5, 306),
        label([36, 196.5, 284, 144]),
        date([36, 344.5, 253.5, 128]),
      ],
      [
        row(487.5, 336),
        label([36, 502.5, 284, 240]),
        date([36, 746.5, 253.5, 62]),
      ],
    ] {
    assert_eq(finds("target_size", stock), [])
  }
  // The app's own stacks: SwiftUI's spacing, 10.5 pt, and 24; 4 pt over a
  // menu, whose stock label is in it; 4 pt with the app's room under it; and
  // 4 pt under a button.
  let judged = ["target_size:S/s#day"]
  let name = label([36, 183, 44.5, 20.5])
  for
    own in [
      [row(168, 95.5), name, date([36, 214, 125, 34.5])],
      [row(168, 108.5), name, date([36, 227, 125, 34.5])],
      [
        row(168, 89),
        name,
        el("day", "picker", [36, 207.5, 66.5, 34.5], fields={
          "label": "Kind, Light",
        }),
      ],
      [row(168, 120), name, date([36, 207.5, 125, 34.5])],
      [
        row(168, 112.5),
        el("go", "button", [36, 183, 60, 44], fields={ "label": "Go" }),
        date([36, 231, 125, 34.5]),
      ],
    ] {
    assert_eq(finds("target_size", own), judged)
  }
}

///|
test "mac_sizing: a grid's plain picture buttons are as tall as their pictures; a push button or field framed 44 pt is sized to a touch target" {
  let sized = (role, w : Double, h : Double, prominent : Bool) => {
    // A label that fits one line of the narrowest: a wrapped one makes its
    // button's height.
    el("day", role, [643, 93, w, h], fields={
      "label": "Dec 1",
      "points": 13.0,
      "measured": true,
      "prominent": Json::boolean(prominent),
    })
  }
  let found = e => finds("mac_sizing", [e], platform="macOS")
  let judged = ["mac_sizing:S/s#day"]
  // A month's days, each a plain button around its picture, and a red one,
  // which the host reads as prominent.
  assert_eq(found(sized("button", 116, 135, false)), [])
  assert_eq(found(sized("button", 116, 135, true)), [])
  // A push button whose label is framed 44 pt, as macOS draws it: plain,
  // bordered, prominent, and at `.extraLarge`, the tallest, however wide.
  assert_eq(found(sized("button", 120, 44, false)), judged)
  assert_eq(found(sized("button", 79, 52, false)), judged)
  assert_eq(found(sized("button", 79, 52, true)), judged)
  assert_eq(found(sized("button", 400, 64, false)), judged)
  // The bound, each way.
  assert_eq(found(sized("button", 66, 66, false)), [])
  assert_eq(found(sized("button", 66, 65.5, false)), judged)
  assert_eq(found(sized("button", 65.5, 66, false)), judged)
  // A lane of a chart, two lines tall, wider than a form's column; a push
  // button stretched across that column is judged.
  assert_eq(found(sized("button", 601, 50, false)), [])
  assert_eq(found(sized("button", 600, 50, false)), judged)
  assert_eq(found(sized("text_field", 1400, 50, false)), judged)
  // A List row as wide as a chart's lane is no lane.
  let row = sized("button", 700, 44, false)
  row["hit"] = [0, 52, 720, 53.5]
  assert_eq(found(row), judged)
  // Tall alone is no tile, and only a button is one.
  assert_eq(found(sized("button", 64, 135, false)), judged)
  assert_eq(found(sized("text_field", 116, 135, false)), judged)
  assert_eq(found(sized("menu", 116, 135, false)), judged)
}

///|
test "mac_sizing: a date picker's calendar is as tall as macOS draws it" {
  let calendar = el("day", "picker", [691, 100, 139, 148], fields={
    "label": "Day",
  })
  assert_eq(finds("mac_sizing", [calendar], platform="macOS"), [])
}

///|
test "mac_sizing: a field of several lines is as tall as they are; a one-line field framed 44 pt is sized to a touch target" {
  let field = (height : Double, multiline : Bool) => {
    el("detail.notes", "text_field", [654, 255, 456, height], fields={
      "label": "Notes",
      "multiline": Json::boolean(multiline),
    })
  }
  // Three lines of the Mac's body, 16 pt each, and a TextEditor's ten.
  for height in [48.0, 160.0] {
    assert_eq(finds("mac_sizing", [field(height, true)], platform="macOS"), [])
  }
  assert_eq(finds("mac_sizing", [field(44, false)], platform="macOS"), [
    "mac_sizing:S/s#detail.notes",
  ])
  // A host that does not say is read as one line.
  let unsaid = field(44, false)
  unsaid.remove("multiline")
  assert_eq(finds("mac_sizing", [unsaid], platform="macOS"), [
    "mac_sizing:S/s#detail.notes",
  ])
}

///|
test "mac_sizing: a plain button outside a List whose label wraps is as tall as its lines; one of a short label framed 44 pt is judged" {
  let button = (label : String) => {
    el("item-long", "button", [1084, 188, 309, 56], fields={
      "label": Json::string(label),
      "points": 13.0,
      "measured": true,
    })
  }
  // A name of 100 characters, wrapped to three lines of 13 pt text.
  let long = "Raga of the late evening, sung after sunset when the lamps are lit and the long day is done, slowly."
  assert_eq(long.length(), 100)
  assert_eq(finds("mac_sizing", [button(long)], platform="macOS"), [])
  assert_eq(finds("mac_sizing", [button("Add")], platform="macOS"), [
    "mac_sizing:S/s#item-long",
  ])
}

///|
test "mac_sizing: a List row stacking a title, a picture and a caption is as tall as its lines; a one-line row padded to 44 pt is judged" {
  let row = (label : String, height : Double) => {
    el("item-1", "button", [21, 234, 145, height], fields={
      "label": Json::string(label),
      "points": 10.0,
      "hit": [0, 229, 280, height + 9.5],
    })
  }
  assert_eq(
    finds(
      "mac_sizing",
      [row("New Hive, 0 brood · 0 honey", 49.5)],
      platform="macOS",
    ),
    [],
  )
  assert_eq(finds("mac_sizing", [row("New Hive", 44)], platform="macOS"), [
    "mac_sizing:S/s#item-1",
  ])
}

///|
test "mac_sizing: a List row stacking a one-line title over a drawing is as tall as they are; one padded to 44 pt is judged" {
  // Palanta's tray: a title over a 6 × 4 grid of 7 pt cells, 30 pt tall.
  let row = (height : Double) => {
    el("item-first", "button", [23, 57, 163, height], fields={
      "label": "San Marzano tomatoes",
      "value": "Not watered",
      "points": 13.0,
      "measured": true,
      "hit": [0, 52, 280, height + 9],
    })
  }
  assert_eq(finds("mac_sizing", [row(55)], platform="macOS"), [])
  assert_eq(finds("mac_sizing", [row(44)], platform="macOS"), [
    "mac_sizing:S/s#item-first",
  ])
}

///|
test "mac_sizing: a button of one symbol framed 44 pt or more is sized to a touch target, plain or bordered; a drawing as tall is not" {
  // Acqua's minus, a title 3 symbol in a ring framed 48 pt beside its list
  // and 44 beside its inspector, its name longer than it is wide.
  let button = (side : Double, symbol : Json?) => {
    let e = el("forecast.lower", "button", [67, 377, side, side], fields={
      "label": "Lower the Forecast",
      "points": 15.0,
      "weight": "bold",
    })
    if symbol is Some(box) {
      e["symbol"] = box
    }
    e
  }
  let found = e => finds("mac_sizing", [e], platform="macOS")
  let judged = ["mac_sizing:S/s#forecast.lower"]
  let minus : Json = [85, 400, 13, 3]
  // Framed so, and with the bezel macOS draws round a label framed 44.
  for side in [44.0, 48.0, 52.0, 65.5] {
    assert_eq(found(button(side, Some(minus))), judged)
  }
  // At the Mac's own sizes, or as large as a tile.
  assert_eq(found(button(28, Some(minus))), [])
  assert_eq(found(button(66, Some(minus))), [])
  // A symbol 44 pt tall itself is a picture, and a host that names no
  // symbol read a drawing: each makes its button's height.
  assert_eq(found(button(48, Some([69, 379, 44, 44]))), [])
  assert_eq(found(button(48, None)), [])
  // The marks of a plan stay its drawing's, a symbol in each.
  let plan = plot_plan()
  for bed in plan[1:] {
    bed["symbol"] = [40, 121, 13, 13]
  }
  assert_eq(finds("mac_sizing", plan, platform="macOS"), [])
  // The minus beside a plan, in its container, is none of its marks; a
  // keypad's delete, a symbol in a key as large as the rest, is one of them.
  let minus_at = [40.0, 400.0, 48.0, 48.0]
  let beside = button(48, Some([58, 422, 13, 3]))
  beside["frame"] = ToJson::to_json(minus_at)
  assert_eq(
    finds("mac_sizing", plot_plan() + [beside], platform="macOS"),
    judged,
  )
  let keypad = plot_plan(wide=60, tall=48)
  keypad[12]["symbol"] = [580, 210, 13, 13]
  assert_eq(finds("mac_sizing", keypad, platform="macOS"), [])
}

///|
test "mac_sizing: a plain button whose label is a drawing is as tall as it; one framed 44 pt is judged" {
  // A tray's cell, a 56 pt RoundedRectangle: no words to read off it.
  let cell = (side : Double) => {
    el("tray.cell-1", "button", [310, 136, side, side], fields={
      "label": "Cell 1",
      "value": "sprouted",
    })
  }
  assert_eq(finds("mac_sizing", [cell(56)], platform="macOS"), [])
  assert_eq(finds("mac_sizing", [cell(44)], platform="macOS"), [
    "mac_sizing:S/s#tray.cell-1",
  ])
  // A button whose words are drawn, as tall, is a push button framed 44 pt.
  let push = cell(56)
  push["measured"] = true
  assert_eq(finds("mac_sizing", [push], platform="macOS"), [
    "mac_sizing:S/s#tray.cell-1",
  ])
}

///|
test "mac_sizing: a drawing that is a slider to VoiceOver is as tall as it is drawn; a slider framed 44 pt is judged" {
  // A glass's float, a `Canvas` with a `Slider` for its representation.
  let slider = (wide : Double, tall : Double) => {
    el("glass.float", "slider", [95, 58, wide, tall], fields={
      "label": "The float",
    })
  }
  let found = e => finds("mac_sizing", [e], platform="macOS")
  for size in [(236.0, 627.0), (236.0, 200.0), (24.0, 200.0), (236.0, 66.0)] {
    assert_eq(found(slider(size.0, size.1)), [])
  }
  // An iPhone's slider brought over in its frame, and a stock one.
  for tall in [44.0, 64.0, 65.5] {
    assert_eq(found(slider(236, tall)), ["mac_sizing:S/s#glass.float"])
  }
  assert_eq(found(slider(236, 16)), [])
}

///|
test "mac_sizing: a row of equal buttons is drawings where the host reads no words off some; a keypad's row read whole is judged" {
  // Mizan's rack of eight brass weights (QA trial of 0.1.218), a number
  // struck on each, five of them read.
  let row = (tall : Double, unread : Array[Int32]) => {
    Array::makei(8, i => {
      let x = 230.0 + i.to_double() * 55.0
      let e = el("weight-\{i}", "button", [x, 508, 55, tall], fields={
        "label": Json::string("\{i} g"),
        "points": 13.0,
      })
      if !unread.contains(i) {
        e["measured"] = true
      }
      e
    })
  }
  let count = elements => {
    finds("mac_sizing", elements, platform="macOS").length()
  }
  assert_eq(count(row(84, [2, 3, 4])), 0)
  // Framed 44 pt, or with every key read, they are controls.
  assert_eq(count(row(44, [])), 8)
  assert_eq(count(row(44, [2, 3, 4])), 8)
  assert_eq(count(row(84, [])), 8)
  // A key whose words are covered, or that draws a symbol, is no drawing.
  let covered = row(48, [2])
  covered[2]["covered"] = true
  assert_eq(count(covered), 7)
  let delete = row(48, [7])
  delete[7]["symbol"] = [635, 525, 13, 13]
  assert_eq(count(delete), 8)
  // Nor does a drawing answer for a button of another row, size or container.
  for frame in [[230, 300, 55, 84], [700, 508, 60, 84], [700, 508, 55, 80]] {
    let other = el("other", "button", frame.map(n => n.to_double()), fields={
      "label": "Weigh",
      "points": 13.0,
      "measured": true,
    })
    assert_eq(count([row(84, [2])[2], other]), 1)
  }
  let tray = el("tray", "container", [220, 500, 125, 100])
  assert_eq(count([tray] + row(84, [2])), 2)
}

///|
test "starter_words: a sentence of the starter's left on a screen trips it; the app's own words and the starter's labels do not" {
  let starter = [
    "The server didn’t answer. Check your connection and try again.", "添加你想完成的第一件事。",
  ]
  let said = (texts : Array[String]) => {
    let e = evidence("r1", [
      capture(
        "list",
        "list-failure",
        texts.mapi((i, t) => {
          line("text-\{i}", t, [16, 100.0 + 30.0 * i.to_double(), 358, 20])
        }),
      ),
    ])
    @review.run(e.captures(), [], system(), starter~)
    .map(f => f.finding().key())
    .filter(k => k.has_prefix("starter_words:"))
  }
  assert_eq(
    said([
      "Couldn’t Load Your Quilts", "The server didn’t answer. Check your connection and try again.",
    ]),
    ["starter_words:list/list-failure#text-1"],
  )
  assert_eq(said(["添加你想完成的第一件事。"]), [
    "starter_words:list/list-failure#text-0",
  ])
  assert_eq(
    said([
      "iCloud Drive didn’t answer. Check your connection and try again.", "Try Again",
    ]),
    [],
  )
}

///|
/// A List on an iPad whose opened row keeps the system's selection, as the
/// iOS host reads it (iPadOS 27.2, 1032 pt wide, the trial Phsar): the
/// row's `container` runs on under the inspector's glass to the window's
/// edge, filled with the selection's grey.
fn ipad_selection(
  selection : String,
  window~ : String = "#FFFFFF",
) -> Array[Map[String, Json]] {
  [
    section("window", [0, 0, 1032, 1376], background=window),
    section("row-1", [0, 143.5, 1032, 88.5], background=selection),
    el("line-1.check", "toggle", [20, 166, 44, 44], fields={
      "label": "Mark as practised",
      "selected": true,
    }),
    section("row-2", [0, 232, 1032, 88.5], background=window),
    el("line-2.check", "toggle", [20, 254.5, 44, 44], fields={
      "label": "Mark as practised",
    }),
    el("navigation-bar", "toolbar", [0, 32, 1032, 111.5]),
    el("inspector", "container", [672, 0, 360, 1376]),
  ]
}

///|
test "off_token, backgrounds: a List's system selection under an iPad's inspector is the system's; the same fill on a row not selected is the app's" {
  let of = (rule : String, elements, appearance : String) => {
    finds(rule, elements, platform="iPadOS", size="1032x1376", appearance~)
  }
  for seen in [("light", "#D1D1D6", "#FFFFFF"), ("dark", "#3A3A3C", "#000000")] {
    let (appearance, grey, window) = seen
    for rule in ["off_token", "backgrounds"] {
      assert_eq(
        of(rule, ipad_selection(grey, window~), appearance),
        [],
        msg="\{rule} \{appearance}",
      )
    }
  }
  // Nothing in the row is selected: the grey is a fill of the app's.
  let unselected = ipad_selection("#D1D1D6").map(e => {
    e.remove("selected")
    e
  })
  assert_eq(of("off_token", unselected, "light"), ["off_token:S/s#row-1"])
  assert_eq(of("backgrounds", unselected, "light"), ["backgrounds:S/s"])
}

///|
/// The rooms' column of an iPhone Duo unfolded (iOS 27.2, 669 by 951 pt,
/// the trial Kistu's `detail/detail`): the opened row keeps the system's
/// selection, its `container` filled with the selection's grey, its check
/// and its button `selected`, over rows filled white.
fn duo_selection(
  selection : String,
  row~ : String = "#FFFFFF",
  column~ : String = "#F2F2F7",
) -> Array[Map[String, Json]] {
  [
    section("container-2", [0, 0, 270, 951], background=column),
    section("container-3", [16, 125.5, 238, 70.5], background=selection),
    el("item-first.check", "toggle", [36, 138.5, 44, 44.5], fields={
      "label": "Pack a box in “Kitchen”",
      "selected": true,
    }),
    el("item-first", "button", [80, 132.5, 154, 56.5], fields={
      "label": "Kitchen, 5 of 12 packed",
      "selected": true,
    }),
    section("container-4", [16, 196, 238, 70.5], background=row),
    el("item-second.check", "toggle", [36, 209, 44, 44.5], fields={
      "label": "Unpack a box in “Bathroom”",
    }),
    el("item-second", "button", [80, 203, 154, 56.5], fields={
      "label": "Bathroom, 3 of 3 packed",
    }),
    el("navigation-bar", "toolbar", [0, 10, 270, 115.5]),
    section("container-10", [270.5, 0, 398.5, 951], background=column),
  ]
}

///|
test "off_token: a List's system selection on an iPhone Duo unfolded is the system's, as on an iPad" {
  let of = (elements, appearance : String) => {
    finds("off_token", elements, size="669x951", appearance~)
  }
  assert_eq(of(duo_selection("#D1D1D6"), "light"), [])
  assert_eq(
    of(duo_selection("#3A3A3C", row="#1C1C1E", column="#000000"), "dark"),
    [],
  )
  // Nothing in the row is selected: the grey is a fill of the app's.
  let unselected = duo_selection("#D1D1D6").map(e => {
    e.remove("selected")
    e
  })
  assert_eq(of(unselected, "light"), ["off_token:S/s#container-3"])
}

///|
test "primary_action: the item opened in an iPhone Duo's inner display's inspector asks for none, as an iPad's; a compact width's sheet does" {
  // help layout's `wide` on the inner display (iOS, 951 pt wide): the plan's
  // beds across the window, the opened bed's form in the inspector.
  let duo = [
    section("window", [0, 0, 951, 669], background="#FFFFFF"),
    el("item-first", "button", [24, 120, 560, 52], fields={ "label": "First" }),
    el("item-second", "button", [24, 180, 560, 52], fields={ "label": "Second" }),
    el("inspector", "container", [621, 0, 330, 669]),
    el("detail.name", "text_field", [637, 120, 298, 22], fields={
      "label": "Name",
    }),
    el("inspector-bar", "toolbar", [621, 24, 330, 54]),
  ]
  assert_eq(finds("primary_action", duo, size="951x669"), [])
  // At compact width iOS draws no inspector: a form in a column there asks
  // for its confirmation.
  let compact = [
    section("window", [0, 0, 600, 669], background="#FFFFFF"),
    el("item-first", "button", [16, 120, 260, 52], fields={ "label": "First" }),
    el("column", "container", [300, 0, 300, 669]),
    el("detail.name", "text_field", [316, 120, 268, 22], fields={
      "label": "Name",
    }),
  ]
  assert_eq(finds("primary_action", compact, size="600x669"), [
    "primary_action:S/s",
  ])
}

///|
test "mac_sizing: a plain button outside a List stacking two lines of text is as tall as they are; one framed 44 pt is judged" {
  // Taar's row: a name over a note, 8 pt padding, 48 pt; 600 pt wide beside
  // the inspector, 960 without it: judged alike.
  let row = (label : String, height : Double, width : Double) => {
    el("string-baaj", "button", [0, 68, width, height], fields={
      "label": Json::string(label),
      "points": 11.0,
      "measured": true,
    })
  }
  let found = e => finds("mac_sizing", [e], platform="macOS")
  let judged = ["mac_sizing:S/s#string-baaj"]
  assert_eq(found(row("Baaj, Ma, 41 days", 48, 600)), [])
  assert_eq(found(row("Baaj, Ma, 41 days", 48, 960)), [])
  assert_eq(found(row("Baaj, Ma, 41 days", 44, 600)), judged)
  assert_eq(found(row("Baaj", 44, 600)), judged)
  assert_eq(found(row("Baaj", 48, 600)), judged)
}

///|
test "repeated_text: a Mac window titled by the item read in its inspector, its heading saying it again, is told the window's title is that item's one title" {
  // Peenar, QA of 0.1.108: under `wide` the window takes the opened bed's
  // name, and the inspector headed it too (ADR 0090).
  let title = line("navigation-title", "Carrots ‘Nantes’", [
    300, 16, 120, 16,
  ])
  let inspector = el("inspector", "container", [1120, 52, 320, 848])
  let heading = line("detail.title", "Carrots ‘Nantes’", [1136, 80, 288, 25])
  let e = evidence("r1", [
    capture(
      "detail",
      "detail",
      [title, inspector, heading],
      platform="macOS",
      host="macOS",
      size="1440x900",
    ),
  ])
  let repeated = @review.run(
      e.captures(),
      e.captures().map(c => c.id()),
      system(),
    )
    .map(f => f.finding())
    .filter(f => f.rule() == "repeated_text")
  assert_eq(repeated.map(f => f.key()), [
    "repeated_text:detail/detail#navigation-title",
  ])
  assert_true(
    repeated[0].fix().contains("the Mac window's title is the item's one title"),
  )
  // On an iPad the bar's title says it once the heading has scrolled away:
  // the fix there is the general one.
  let ipad = evidence("r1", [
    capture(
      "detail",
      "detail",
      [title, heading],
      platform="iPadOS",
      size="1440x900",
    ),
  ])
  let fixes = @review.run(
      ipad.captures(),
      ipad.captures().map(c => c.id()),
      system(),
    )
    .map(f => f.finding())
    .filter(f => f.rule() == "repeated_text")
    .map(f => f.fix())
  assert_false(fixes.iter().any(f => f.contains("Mac")))
}

///|
/// Peenar's plan of 12 beds on the Mac, in the QA trial of 0.1.108, where
/// `review` warned 92 `mac_sizing` and 81 `spacing` on them: each bed a button
/// sized by its metres at the plot's scale, the paths between them 19 pt
/// across and 22 pt down, in the plot's filled container.
fn plot_plan(
  wide~ : Double = 86.0,
  tall~ : Double = 59.0,
  across~ : Double = 19.0,
  down~ : Double = 22.0,
) -> Array[Map[String, Json]] {
  let beds = Array::makei(12, i => {
    let x = 38.0 + (i % 6).to_double() * (wide + across)
    let y = 119.0 + (i / 6).to_double() * (tall + down)
    el("bed-\{i}", "button", [x, y, wide, tall], fields={
      "label": Json::string("Bed \{i}"),
      "points": 13.0,
      "measured": true,
      "background": "#F7D9B5",
    })
  })
  [
    el("plot", "container", [0, 52, 697, 508], fields={
      "background": "#EFE8DB",
    }),
  ] +
  beds
}

///|
test "mac_sizing and spacing: a plan's beds drawn to scale are a drawing, not controls; a grid or a column framed 44 pt is judged" {
  let plan = plot_plan()
  assert_eq(finds("mac_sizing", plan, platform="macOS"), [])
  assert_eq(spaced(_ => plot_plan(), platform="macOS"), [])
  // Of one bed size, and of many, as Peenar's loaded plot draws them.
  let mixed = plot_plan()
  mixed[3]["frame"] = [353, 119, 86, 140]
  assert_eq(finds("mac_sizing", mixed, platform="macOS"), [])
  // A keypad's keys, each framed at iOS's 44 pt target, are controls.
  let keys = plot_plan(tall=44, down=13)
  assert_eq(finds("mac_sizing", keys, platform="macOS").length(), 12)
  // A Mac List's rows padded to 44 pt, one column, are controls too.
  let rows = stack(["a", "b", "c"], 13, tall=44)
  assert_eq(finds("mac_sizing", rows, platform="macOS"), [
    "mac_sizing:S/s#a", "mac_sizing:S/s#b", "mac_sizing:S/s#c",
  ])
  assert_eq(spaced(_ => stack(["a", "b", "c"], 13), platform="macOS"), [
    "spacing:S/s#b", "spacing:S/s#c",
  ])
}

///|
test "repeated_text: a heading scrolled under the bar or its fade is no repeat of the bar's title; one read below the bar is" {
  let repeats = (elements, platform, size) => {
    finds("repeated_text", elements, platform~, size~)
  }
  // The starter's detail scrolled to its foot: its heading under an
  // iPhone's status bar, above the navigation bar that now says its name.
  let bar = el("navigation-bar", "toolbar", [0, 62, 393, 54])
  let title = line("navigation-title", "Bowline", [160, 79, 73, 20])
  let under = line("detail.title", "Bowline", [20, 14, 200, 41])
  assert_eq(repeats([bar, title, under], "iOS", "393x852"), [])
  // Partly under the bar itself.
  let half = line("detail.title", "Bowline", [20, 100, 200, 41])
  assert_eq(repeats([bar, title, half], "iOS", "393x852"), [])
  // An iPad's, under its bar.
  let wide = el("navigation-bar", "toolbar", [0, 24, 1032, 50])
  let named = line("navigation-title", "Bowline", [480, 38, 73, 20])
  let scrolled = line("detail.title", "Bowline", [40, 30, 200, 41])
  assert_eq(repeats([wide, named, scrolled], "iPadOS", "1032x1376"), [])
  // Read below the bar, it says the bar's title again.
  let read = line("detail.title", "Bowline", [20, 130, 200, 41])
  assert_eq(repeats([bar, title, read], "iOS", "393x852"), [
    "repeated_text:S/s#navigation-title",
  ])
  // Two texts under the bar that say one thing are not judged either.
  let again = line("again", "Bowline", [20, 20, 200, 20])
  assert_eq(repeats([bar, under, again], "iOS", "393x852"), [])
}

///|
test "type_scale: a section's header over a figure in its own rows, at title 3 or larger, is not judged against it" {
  // Snath's opened yarn on the Mac (macOS 27.2, 1440 pt wide): the grouped
  // form's first section, "On the Shelf" at 11 pt over the skeins' count in
  // `.title2.bold()`, 17 pt, and a row of the body's size.
  let header = line(
    "text",
    "On the Shelf",
    [1140, 62, 80, 14],
    points=11.0,
    weight="semibold",
  )
  header["heading"] = true
  let section = el("section", "container", [1130, 82, 300, 117], fields={
    "background": "#F8F8F8",
  })
  let row = el("row", "container", [1130, 82, 300, 39], fields={
    "background": "#F8F8F8",
  })
  let skeins = line(
    "detail.skeins",
    "6 skeins left",
    [1140, 92, 120, 20],
    points=17.0,
    weight="bold",
  )
  let last = line("last", "Merino", [1140, 169, 50, 16], points=13.0)
  let form = [section, row, header, skeins, last]
  let scale = (elements : Array[Map[String, Json]]) => {
    finds("type_scale", elements, platform="macOS", size="1440x900")
  }
  assert_eq(scale(form), [])
  // A row larger than the body but below title 3 (15 pt on macOS) is no
  // figure: the header is still judged against it.
  skeins["points"] = 14.0
  assert_eq(scale(form), ["type_scale:S/s#text"])
  skeins["points"] = 17.0
  // Over no section, the header is the screen's heading, and the figure
  // tops it.
  assert_eq(scale([header, skeins, last]), ["type_scale:S/s#text"])
  // On iOS, a section's header over a figure at title 3 (20 pt) or larger.
  let cell = el("header", "container", [16, 310.5, 361, 40.5], fields={
    "heading": true,
  })
  let name = line("name", "On the Shelf", [16, 310.5, 361, 40.5], points=13.0)
  name["heading"] = true
  let count = line("count", "6 skeins left", [36, 366, 321, 28], points=22.0)
  let ios = [cell, name, el("row", "container", [16, 351, 361, 55]), count]
  assert_eq(finds("type_scale", ios), [])
  count["points"] = 17.0
  assert_eq(finds("type_scale", ios), ["type_scale:S/s#name"])
}

///|
test "type_scale: a heading under a screen's figure is its section's, judged against what is under it" {
  // Potz's log on the unfolded iPhone Duo (iOS 27.2, 951x669): the figure,
  // its drawing, "Evenings" over a grid of rows, and the evening opened in
  // the inspector beside them.
  let heading = (e : Map[String, Json]) => {
    e["heading"] = true
    e
  }
  let evenings = heading(
    line("text", "Evenings", [24, 494.5, 62, 18], points=15.0),
  )
  let figure = line(
    "well.water",
    "2.81 m of water",
    [16, 98, 206.5, 33.5],
    points=28.0,
    weight="bold",
  )
  let row = line("row", "Sunday, August 16", [16, 528.5, 230, 18], points=15.0)
  let next = line(
    "next",
    "Saturday, August 15",
    [16, 620, 230, 18],
    points=15.0,
  )
  let inspector = el("inspector", "container", [507, 0, 444, 669])
  // The evening's note runs past the window's foot, and its column's.
  let note = line("note", "Aubergines and peppers.", [527, 637.5, 320, 94.5])
  let log = [
    figure,
    el("drawing", "image", [16, 172, 475, 298.5]),
    evenings,
    row,
    next,
    inspector,
    note,
  ]
  let scale = (elements : Array[Map[String, Json]]) => {
    finds("type_scale", elements, size="951x669")
  }
  assert_eq(scale(log), [])
  // The figure may end where the heading starts.
  figure["frame"] = [16, 461, 206.5, 33.5]
  assert_eq(scale(log), [])
  figure["frame"] = [16, 98, 206.5, 33.5]
  // Joined with its words for VoiceOver, it is told by its largest text
  // (Kapoaka's readout, 96 pt over lines of 17 and 15); words alone are no
  // figure.
  figure["points"] = 15.0
  assert_eq(scale(log), ["type_scale:S/s#text"])
  figure["largest"] = 96.0
  assert_eq(scale(log), [])
  // So is a heading joined with a smaller line.
  let joined = heading(line("joined", "Well", [16, 98, 62, 18], points=15.0))
  let words = line("words", "Enough for 36 evenings", [16, 130, 228.5, 20.5])
  assert_eq(scale([joined, words]), ["type_scale:S/s#joined"])
  joined["largest"] = 28.0
  assert_eq(scale([joined, words]), [])
  // A row under it, drawn larger, is still judged; one under the next
  // heading is that heading's.
  next["points"] = 17.0
  assert_eq(scale(log), ["type_scale:S/s#text"])
  let dry = heading(line("dry", "Dry", [24, 580, 60, 20.5], points=17.0))
  assert_eq(scale([..log, dry]), [])
  next["points"] = 15.0
  // Over nothing of its own, or under no figure in its own column, it is
  // the screen's heading.
  let bare = log.filter(e => {
    e.get("id") != Some("row") && e.get("id") != Some("next")
  })
  assert_eq(scale(bare), ["type_scale:S/s#text"])
  // Its rows start below what the capture shows, as at accessibility3.
  assert_eq(finds("type_scale", bare, size="951x669", below=9570.0), [])
  figure["frame"] = [547, 98, 206.5, 33.5]
  assert_eq(scale(log), ["type_scale:S/s#text"])
  // The screen's own heading, the first text of its content, smaller than
  // the body under it.
  let body = line("body", "Enough for 36 evenings", [16, 130, 228.5, 20.5])
  let first = heading(line("first", "Well", [16, 98, 62, 18], points=15.0))
  assert_eq(scale([first, body]), ["type_scale:S/s#first"])
}

///|
test "type_scale: a button's label is a figure over a heading, whose section ends at the screen's next line" {
  // Fresko's cart on the unfolded iPhone Duo (iOS 27.2, 951x669): the
  // syrup's name opens it, "Buy on the way" heads three lines, and the last
  // line is of the screen's own, as the first.
  let heading = line(
    "text-2",
    "Buy on the way",
    [24, 162.5, 95.5, 15.5],
    points=13.0,
  )
  heading["heading"] = true
  let name = el("cart.first", "button", [24, 110.5, 186.5, 44], fields={
    "label": "Grenadine",
    "points": 20.0,
    "largest": 34.0,
    "foreground": "#9B001C",
  })
  let last = line("text-6", "Last day for Star Anise", [24, 245, 171.5, 20.5])
  let cart = [
    line("text", "Cook tonight", [24, 90, 98, 20.5]),
    name,
    heading,
    line("text-3", "Two cups of sugar", [24, 182, 111.5, 15.5], points=13.0),
    line(
      "text-4",
      "Six ripe pomegranates",
      [24, 201.5, 135.5, 15.5],
      points=13.0,
    ),
    line("text-5", "One green lime", [24, 221.5, 91.5, 15.5], points=13.0),
    last,
  ]
  let scale = (elements : Array[Map[String, Json]]) => {
    finds("type_scale", elements, size="951x669")
  }
  let warned = ["type_scale:S/s#text-2"]
  assert_eq(scale(cart), [])
  assert_eq(scale(cart.filter(e => e.get("id") != Some("cart.first"))), warned)
  // A label no pixel shows is no figure.
  name.remove("foreground")
  assert_eq(scale(cart), warned)
  name["foreground"] = "#9B001C"
  // As close as the rows are to each other, in type no line above has, or
  // first under the heading, the last line is the section's.
  last["frame"] = [24, 241.5, 171.5, 20.5]
  assert_eq(scale(cart), warned)
  last["frame"] = [24, 245, 171.5, 20.5]
  last["weight"] = "semibold"
  assert_eq(scale(cart), warned)
  last["weight"] = "regular"
  let bare = cart.filter(e => {
    !(e.get("id") is Some("text-3" | "text-4" | "text-5"))
  })
  assert_eq(scale(bare), warned)
}

///|
test "type_scale: a Mac's heading under the screen's figure may be drawn as a section's header is, and a sheet's text is not under it" {
  // Potz's log on the Mac (macOS 27.3, 960x680), the tape's sheet over it.
  let header = line("text", "Evenings", [24, 490, 48, 14], points=11.0)
  header["heading"] = true
  let row = line("row", "Sunday, August 16", [16, 520, 120, 16], points=13.0)
  let log = [
    line("well.water", "2.81 m of water", [16, 68, 162, 26], points=22.0),
    header,
    row,
  ]
  let scale = (elements : Array[Map[String, Json]]) => {
    finds("type_scale", elements, platform="macOS", size="960x680")
  }
  assert_eq(scale(log), [])
  // The sheet's words, larger than the heading, are the sheet's.
  let over = [
    ..log,
    el("toolbar", "toolbar", [0, 0, 960, 52]),
    el("sheet", "container", [245, 52, 470, 605]),
    line("sheet.water", "Draw the tape", [275, 530, 174, 18], points=14.0),
  ]
  assert_eq(scale(over), [])
  row["points"] = 14.0
  assert_eq(scale(log), ["type_scale:S/s#text"])
}

///|
test "card: on the Mac a drawing of the subject's container round its marks is no card; a filled card round a form, a list or worded buttons is" {
  // Kuiki's chest in the trial of 0.1.181: a koa container holding the
  // quilts' folds, each a button drawn, whose label the host reads no words off.
  let window = el("pane", "container", [0, 52, 1100, 668], fields={
    "background": "#FFFFFF",
  })
  let chest = el("chest", "container", [182, 146, 720, 553], fields={
    "background": "#7A4A2A",
  })
  let fold = (id : String, y : Double) => {
    el(id, "button", [194, y, 696, 78], fields={
      "label": "Ulu no Kaʻiulani, Malia Kealoha, 2019",
      "points": 10,
    })
  }
  let folds = [fold("q-a", 156), fold("q-b", 238), fold("q-c", 320)]
  assert_eq(
    finds("card", [window, chest, ..folds], platform="macOS", size="1100x720"),
    [],
  )
  // A chest of many quilts runs on under the window's foot, larger than
  // the pane it scrolls in: still the folds' container.
  let tall = el("chest", "container", [182, 146, 720, 3044], fields={
    "background": "#7A4A2A",
  })
  assert_eq(
    finds("card", [window, tall, ..folds], platform="macOS", size="1100x720"),
    [],
  )
  // The same fill round a form's field and its label is a shell.
  let form = [
    line("label", "Name", [194, 156, 200, 20]),
    el("field", "text_field", [194, 180, 400, 22], fields={ "label": "Name" }),
  ]
  assert_eq(
    finds("card", [window, chest, ..form], platform="macOS", size="1100x720"),
    ["card:S/s#chest"],
  )
  // Round a list, or round buttons whose words the host reads, still a card.
  let list = el("list", "container", [194, 156, 696, 400])
  assert_eq(
    finds(
      "card",
      [window, chest, list, ..folds],
      platform="macOS",
      size="1100x720",
    ),
    ["card:S/s#chest"],
  )
  let worded = folds.map(f => {
    let w = f.copy()
    w["foreground"] = Json::string("#171717")
    w["background"] = Json::string("#7A4A2A")
    w["measured"] = Json::boolean(true)
    w
  })
  assert_eq(
    finds("card", [window, chest, ..worded], platform="macOS", size="1100x720"),
    ["card:S/s#chest"],
  )
}

///|
test "card: on the Mac a drawing whose marks carry their names is no card, one plain button on it aside; a filled box round plain worded buttons is" {
  // Nanduti's cloth in the trial of 0.1.204 (macOS 27.3, 1160x850), inset in
  // its frame: each wheel a button, its drawing over its name and a line.
  let window = el("container", "container", [0, 0, 1160, 850])
  let cloth = el("cloth", "container", [28, 80, 1104, 742], fields={
    "background": "#FCF8EF",
  })
  let button = (
    id : String,
    label : String,
    frame : Array[Double],
    points : Double,
  ) => {
    el(id, "button", frame, fields={
      "label": Json::string(label),
      "points": Json::number(points),
      "foreground": "#67676A",
      "background": "#FCF8EF",
      "measured": true,
    })
  }
  let cards = (held : Array[Map[String, Json]]) => {
    finds("card", [window, cloth, ..held], platform="macOS", size="1160x850")
  }
  let wheels = [
    button("guava", "Guava Flower, For Lucía", [186, 134, 151, 189], 10),
    button(
      "moon",
      "Full Moon, For Ña Celsa, In the sun",
      [823, 134, 151, 207],
      10,
    ),
  ]
  let cut = button("cut", "Cut It Free", [536, 331, 88, 24], 13)
  let string = button("string", "String a Wheel", [636, 331, 110, 24], 13)
  assert_eq(cards(wheels), [])
  assert_eq(cards([..wheels, cut]), [])
  // Many wheels scroll: the scroll bar macOS draws is none of the app's.
  let scroller = el("button", "button", [1118, 401, 11, 418], fields={
    "label": "scroll bar",
    "part": true,
  })
  assert_eq(cards([..wheels, cut, scroller]), [])
  assert_eq(cards([wheels[0], scroller]), ["card:S/s#cloth"])
  // A List's rows are no marks, however tall for their words.
  let rows = wheels.map(w => {
    let r = w.copy()
    r["hit"] = [28, 130, 1104, 215]
    r
  })
  assert_eq(cards(rows), ["card:S/s#cloth"])
  // Two plain buttons are a card's, alone or under the marks, as are one mark
  // and one button.
  assert_eq(cards([cut, string]), ["card:S/s#cloth"])
  assert_eq(cards([..wheels, cut, string]), ["card:S/s#cloth"])
  assert_eq(cards([wheels[0], cut]), ["card:S/s#cloth"])
  // Tall for its words alone: a paragraph wrapped in its width holds no
  // picture, nor does a push button framed to iOS's target.
  let prose = "Jaguar's footprint the way my grandmother wove it in Guarambaré, before the road came and the market moved"
  assert_eq(
    cards([
      button("a", prose, [186, 134, 100, 96], 13),
      button("b", prose, [345, 134, 100, 96], 13),
    ]),
    ["card:S/s#cloth"],
  )
  // A CJK character is as wide as its points: these words take two lines.
  let hanzi = "把祖母的花边留到明年春天再剪"
  assert_eq(
    cards([
      button("a", hanzi, [186, 134, 100, 72], 13),
      button("b", hanzi, [345, 134, 100, 72], 13),
    ]),
    ["card:S/s#cloth"],
  )
  assert_eq(
    cards([
      button("a", "Add", [186, 134, 120, 64], 13),
      button("b", "Undo", [345, 134, 120, 64], 13),
    ]),
    ["card:S/s#cloth"],
  )
}

///|
/// Dudhiya's house front on the Mac, an evening opened in the inspector
/// beside it (macOS 27.3, 1080x700): the door its days are chalked on, from
/// the toolbar to the foot, each day a button with its words over its strokes.
fn chalked_door() -> Array[Map[String, Json]] {
  let day = (id : String, x : Double, y : Double) => {
    el(id, "button", [x, y, 86, 84], fields={
      "label": "On Tuesday, December 1, 2 litres came",
      "points": 10,
      "foreground": "#F9F6EE",
      "background": "#28647A",
      "measured": true,
    })
  }
  let title = line(
    "evening.title",
    "Tuesday, December 8",
    [740, 62, 177, 21],
    points=17.0,
  )
  title["heading"] = true
  [
    el("container", "container", [0, 0, 1080, 700], fields={
      "background": "#F4E9D6",
    }),
    line("door.owed", "₹2,460", [20, 92, 157, 52], points=44.0),
    el("container-3", "container", [234, 52, 486, 648], fields={
      "background": "#28647A",
    }),
    day("evening-1", 250, 153),
    day("evening-3", 250, 338),
    day("evening-8", 372, 153),
    day("evening-10", 372, 338),
    el("container-4", "container", [720, 0, 360, 700]),
    title,
    line("evening.came", "0 litres", [1018, 313, 42, 16], points=13.0),
    el("toolbar", "toolbar", [0, 0, 1080, 52]),
  ]
}

///|
test "card: what reaches the inspector beside it is a pane, as what reaches the window's side; a card inset in the content, or in the inspector, is a card" {
  let cards = (elements : Array[Map[String, Json]], right_to_left : Bool) => {
    finds("card", elements, platform="macOS", size="1080x700", right_to_left~)
  }
  let front = chalked_door()
  assert_eq(cards(front, false), [])
  // Mirrored, the inspector is on the left and the door reaches its right.
  let mirrored = front.map(e => {
    let e = e.copy()
    if e["frame"] is Array([Number(x, ..), y, Number(w, ..), h]) {
      e["frame"] = Json::array([
        Json::number(1080.0 - x - w),
        y,
        Json::number(w),
        h,
      ])
    }
    e
  })
  assert_eq(cards(mirrored, true), [])
  // The app's own card round worded buttons, or round a form, short of the
  // inspector.
  front[2]["frame"] = [234, 52, 470, 648]
  assert_eq(cards(front, false), ["card:S/s#container-3"])
  let form = [
    front[0],
    front[2],
    line("label", "Name", [250, 80, 200, 16], points=13.0),
    el("field", "text_field", [250, 100, 300, 22], fields={ "label": "Name" }),
    front[7],
  ]
  assert_eq(cards(form, false), ["card:S/s#container-3"])
  // One inset in the inspector is judged by the window's sides.
  let inner = el("inner", "container", [730, 303, 340, 73], fields={
    "background": "#28647A",
  })
  assert_eq(cards([front[0], front[7], inner], false), ["card:S/s#inner"])
  // One in a sheet over the window and its inspector is the sheet's.
  let sheet = el("sheet", "container", [305, 52, 470, 585])
  let over = el("over", "container", [325, 100, 430, 200], fields={
    "background": "#28647A",
  })
  assert_eq(cards([front[0], front[7], front[10], sheet, over], false), [
    "card:S/s#over",
  ])
}

///|
test "backgrounds: a fill that stands beside the rest at large is no second ground stacked at an accessibility size; a band as wide at both is" {
  // Dudhiya's door on the iPad (iPadOS 27, 1032x1376): beside the wall at
  // `large`, under it at accessibility3, bare as in its empty state.
  let grounds = (door : Array[Double], others : Array[String]) => {
    let front = (frame : Array[Double]) => {
      [
        el("container", "container", [0, 0, 1032, 1376], fields={
          "background": "#F4E9D6",
        }),
        el("container-2", "container", frame, fields={ "background": "#28647A" }),
      ]
    }
    let drawn = (frame, text_size) => {
      capture(
        "S",
        "s",
        front(frame),
        platform="iPadOS",
        size="1032x1376",
        text_size~,
      )
    }
    found(
      [
        drawn([0, 423, 1032, 953], "accessibility3"),
        ..others.map(size => drawn(door, size)),
      ],
    )
    .filter(f => f.0.has_prefix("backgrounds:"))
    .map(f => f.0)
  }
  let beside = [323.5, 0, 708.5, 1376]
  assert_eq(grounds(beside, ["large"]), [])
  // Full width at both, or with no capture at `large` to tell it by.
  assert_eq(grounds([0, 198, 1032, 1178], ["large"]), ["backgrounds:S/s"])
  assert_eq(grounds(beside, []), ["backgrounds:S/s"])
}

///|
test "type_scale: an inspector's heading is compared with what the inspector holds, not with the content beside it" {
  let scale = (elements : Array[Map[String, Json]]) => {
    finds("type_scale", elements, platform="macOS", size="1080x700")
  }
  let front = chalked_door()
  assert_eq(scale(front), [])
  // Larger text of its own inspector, one running on under the window's foot
  // too.
  let cost = line("evening.cost", "₹120", [740, 690, 60, 26], points=22.0)
  assert_eq(scale([..front, cost]), ["type_scale:S/s#evening.title"])
  // A sheet's text that lies over the inspector is still its heading's.
  let title = line("title", "Settle Up", [325, 72, 80, 21], points=17.0)
  title["heading"] = true
  let sum = line("sum", "₹2,460", [725, 300, 40, 26], points=22.0)
  let sheet = el("sheet", "container", [305, 52, 470, 585])
  assert_eq(scale([..front, sheet, title, sum]), ["type_scale:S/s#title"])
  // A heading of the content's under no figure is still the content's.
  let wall = line("wall", "The Door", [20, 62, 80, 21], points=17.0)
  wall["heading"] = true
  assert_eq(scale([..front, wall]), ["type_scale:S/s#wall"])
}

///|
test "type_scale: a heading in a side column is its section's, judged against its own rows, not a figure in the column before it" {
  // Mizan's balance on the unfolded iPhone Duo (iOS 27.2, 951x669): what the
  // family is paid, the pan, and the other families in two groups.
  let heading = (id : String, said : String, y : Double) => {
    let e = line(id, said, [663, y, 104, 15.5], points=13.0)
    e["heading"] = true
    e
  }
  let row = (id : String, y : Double) => {
    el(id, "button", [663, y, 188, 44], fields={ "label": id, "points": 17 })
  }
  let weighed = heading("weighed", "Weighed tonight", 98)
  let still = heading("still", "Still to weigh", 265.5)
  let pays = line("pays", "296 dirhams", [24, 160, 128, 46], points=22.0)
  let sum = line("sum", "8.7 g", [379.5, 331.5, 107.5, 76.5])
  let balance = [
    pays,
    weighed,
    row("idder", 117.5),
    still,
    row("baha", 285.5),
    sum,
  ]
  let scale = (elements : Array[Map[String, Json]]) => {
    finds("type_scale", elements, size="951x669")
  }
  assert_eq(scale(balance), [])
  // Right to left the side column is on the left.
  let mirrored = balance.map(e => {
    let e = e.copy()
    guard e["frame"] is [Number(x, ..), y, Number(w, ..), h] else {
      fail("no frame")
    }
    e["frame"] = [Json::number(951.0 - x - w), y, Json::number(w), h]
    e
  })
  assert_eq(finds("type_scale", mirrored, size="951x669", right_to_left=true), [])
  // Read left to right, that column leads: its headings are the screen's.
  assert_eq(scale(mirrored), ["type_scale:S/s#weighed", "type_scale:S/s#still"])
  // A row's text larger than its heading is judged, under that heading alone.
  let note = line("note", "Owed since Friday", [663, 340, 180, 20.5])
  assert_eq(scale([..balance, note]), ["type_scale:S/s#still"])
  // Text of its column over the first heading, and the heading is no
  // section's; nor is one over nothing, unless its rows are scrolled below.
  let over = line("over", "Families", [663, 70, 80, 18], points=13.0)
  assert_eq(scale([..balance, over]), [
    "type_scale:S/s#weighed", "type_scale:S/s#still",
  ])
  let bare = [pays, weighed, sum]
  assert_eq(scale(bare), ["type_scale:S/s#weighed"])
  assert_eq(finds("type_scale", bare, size="951x669", below=818.0), [])
  // What runs across both leaves no column of its own.
  let across = line(
    "across",
    "Souk of Tafraout",
    [24, 620, 800, 18],
    points=13.0,
  )
  assert_eq(scale([..balance, across]), [
    "type_scale:S/s#weighed", "type_scale:S/s#still",
  ])
  // The screen's only heading, smaller than its text.
  let title = line("title", "Tonight", [24, 98, 60, 18], points=15.0)
  title["heading"] = true
  assert_eq(scale([title, pays, sum]), ["type_scale:S/s#title"])
}
