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
  right_to_left~ : Bool = false,
) -> Array[String] raise {
  let host = if platform == "macOS" { "macOS" } else { "iOS" }
  found([
    capture(
      "S",
      "s",
      elements,
      platform~,
      host~,
      appearance~,
      size~,
      right_to_left~,
    ),
  ])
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
  // No iPhone has one.
  assert_eq(judged(opened, "iOS", false), ["primary_action:S/s"])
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
      "card:S/s#cell-3", "off_token:S/s#cell-3", "spacing:S/s#cell-1", "repeated_text:S/s#text-1",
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
test "spacing: a gap off the scale, or edges 1 to 4 pt apart, trips it" {
  let a = line("a", "First", [16, 100, 200, 20])
  let off = line("b", "Second", [16, 132, 200, 20])
  assert_eq(finds("spacing", [a, off]), ["spacing:S/s#b"])
  let on = line("b", "Second", [16, 136, 200, 20])
  assert_eq(finds("spacing", [a, on]), [])
  let nudged = line("b", "Second", [18, 136, 200, 20])
  assert_eq(finds("spacing", [a, nudged]), ["spacing:S/s#b"])
  // A gap wider than the scale's largest step is a flexible space.
  let far = line("b", "Second", [16, 300, 200, 20])
  assert_eq(finds("spacing", [a, far]), [])
}

///|
test "spacing: text stacked closer than the scale's least step is the system's, not judged" {
  // ContentUnavailableView's title over its description, a label over its
  // secondary line: 3 pt, the text's own leading, which no step sets.
  let title = line("title", "No Items Yet", [16, 100, 200, 20])
  let description = line("description", "Add the first one.", [16, 123, 200, 20])
  assert_eq(finds("spacing", [title, description]), [])
  // A control that close to text is the app's, and judged.
  let field = el("field", "text_field", [16, 123, 200, 44], fields={
    "label": "Title",
  })
  assert_eq(finds("spacing", [title, field]), ["spacing:S/s#field"])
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
  title["points"] = 17.0
  more["points"] = 20.0
  assert_eq(finds("type_scale", form), ["type_scale:S/s#title"])
  more["points"] = 17.0
  // A title in no section's header is the screen's.
  let screen = form.filter(e => e.get("id") != Some("header"))
  assert_eq(finds("type_scale", screen), ["type_scale:S/s#title"])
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
  // The 6 pt to it are macOS's too; the app's own box is judged.
  let gaps = (box : Map[String, Json]) => {
    finds("spacing", [header, box], platform="macOS", size="1440x900")
  }
  assert_eq(gaps(section), [])
  let card = el("card", "container", [1130, 82, 300, 117], fields={
    "background": "#FFF4E0",
  })
  assert_eq(gaps(card), ["spacing:S/s#card"])
  // A row the app draws larger than the system does, or a header smaller.
  last["points"] = 15.0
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
      "Row 3, Block 2, Churn Dash", "Seat 4, Row 12",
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
test "spacing: centred siblings' leading edges are not judged as near-aligned" {
  // ContentUnavailableView's title over its button, both centred, at an
  // accessibility text size: their leading edges 3.5 pt apart.
  let title = line("title", "Couldn’t Load Items", [87.5, 244.5, 218.5, 197.5])
  let retry = el("retry", "button", [91, 679.5, 211.5, 78], fields={
    "label": "Try Again",
  })
  assert_eq(finds("spacing", [title, retry]), [])
  // Leading edges 3 pt apart, centres apart: meant as one edge.
  let nudged = el("retry", "button", [91, 679.5, 160, 78], fields={
    "label": "Try Again",
  })
  assert_eq(finds("spacing", [title, nudged]), ["spacing:S/s#retry"])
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
test "spacing: a container the window's edge cuts is no sibling of what shows whole" {
  let screen = el("screen", "container", [0, 0, 390, 844])
  let next = el("next", "container", [16, 120, 358, 80])
  let first = y => el("first", "container", [16, y, 358, 98 - y])
  assert_eq(finds("spacing", [screen, first(-40), next]), [])
  assert_eq(finds("spacing", [screen, first(10), next]), ["spacing:S/s#next"])
}

///|
test "spacing: a centred stack's gaps are the system's on the Mac, not judged" {
  // ContentUnavailableView on macOS: its title (with its symbol), 6 pt to
  // its description, 18 pt to its action, all centred on one axis.
  let title = line("title", "Couldn’t Load Hikes", [786.5, 394, 147, 80])
  let failure = line("failure", "The server didn’t answer.", [
    690.5, 480, 339, 39,
  ])
  let retry = el("retry", "button", [820, 537, 81, 24], fields={
    "label": "Try Again",
  })
  assert_eq(finds("spacing", [title, failure, retry], platform="macOS"), [])
  // A gap the app sets off the scale between leading-aligned siblings
  // still trips it on the Mac.
  let label = line("label", "Notes", [300, 124, 120, 16])
  let note = el("note", "button", [300, 158, 120, 24], fields={
    "label": "Add Note",
  })
  assert_eq(finds("spacing", [label, note], platform="macOS"), [
    "spacing:S/s#note",
  ])
}

///|
test "spacing: a value placed after its label on its row has no leading edge to align" {
  // Two LabeledContent rows the Mac lays out: each value 8 pt after its
  // label, the values' edges 4 pt apart only by the labels' widths.
  let distance = line("distance", "Strecke", [300, 124, 47, 16])
  let km = line("km", "21,4 km", [355, 124, 47, 16])
  let climb = line("climb", "Aufstieg", [300, 164, 51, 16])
  let metres = line("metres", "2.200 m", [359, 164, 50, 16])
  assert_eq(finds("spacing", [distance, km, climb, metres], platform="macOS"), [])
  // Two rows that start 4 pt apart are still judged.
  let nudged = line("climb", "Aufstieg", [304, 164, 51, 16])
  assert_eq(finds("spacing", [distance, nudged], platform="macOS"), [
    "spacing:S/s#climb",
  ])
}

///|
test "spacing: only a sibling on its own row, ending before it, puts it after" {
  // A row below sits right of the label above it, yet starts its own
  // leading edge: two such rows 4 pt apart are judged.
  let label = line("label", "Strecke", [300, 124, 47, 16])
  let value = line("value", "21,4 km", [355, 124, 47, 16])
  let first = line("first", "Aufstieg", [351, 164, 51, 16])
  let second = line("second", "Abstieg", [355, 204, 52, 16])
  assert_eq(finds("spacing", [label, value, first, second], platform="macOS"), [
    "spacing:S/s#second",
  ])
  // A short label before a wide value on its row is still a row's start:
  // the value is after it, not it after the value.
  let short = line("short", "Ort", [300, 124, 20, 16])
  let wide = line("wide", "Garmisch", [328, 124, 60, 16])
  let nudged = line("nudged", "Aufstieg", [304, 164, 51, 16])
  assert_eq(finds("spacing", [short, wide, nudged], platform="macOS"), [
    "spacing:S/s#nudged",
  ])
  // A value touching its label is still after it.
  let a = line("a", "Strecke", [300, 124, 47, 16])
  let b = line("b", "21,4 km", [347, 124, 47, 16])
  let c = line("c", "Aufstieg", [300, 164, 51, 16])
  let d = line("d", "2.200 m", [351, 164, 47, 16])
  assert_eq(finds("spacing", [a, b, c, d], platform="macOS"), [])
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
    [..of("off_token"), ..of("card"), ..of("spacing"), ..of("target_size")]
  }
  assert_eq(form("#F8F8F8"), [])
  let own = form("#FFF4E0")
  for
    key in [
      "off_token:S/s#picture-row", "off_token:S/s#name-row", "card:S/s#picture-row",
      "spacing:S/s#name-row", "target_size:S/s#title",
    ] {
    assert_true(own.contains(key), msg=key)
  }
}

///|
test "spacing: the gap macOS draws between a grouped Form's sections is the system's; another is judged" {
  let first = section("first", [600, 72, 520, 36])
  let second = (y : Double) => section("second", [600, y, 520, 44])
  let judged = ["spacing:S/s#second"]
  assert_eq(finds("spacing", [first, second(118)], platform="macOS"), [])
  // A gap the app sets between them.
  assert_eq(finds("spacing", [first, second(121)], platform="macOS"), judged)
  // In dark, the section's fill there.
  let dark = (id, y) => section(id, [600, y, 520, 36], background="#252525")
  assert_eq(
    finds(
      "spacing",
      [dark("first", 72), dark("second", 118)],
      platform="macOS",
      appearance="dark",
    ),
    [],
  )
  // The same gap between the app's own cards, or on iOS.
  let card = section("second", [600, 118, 520, 44], background="#FFF4E0")
  assert_eq(finds("spacing", [first, card], platform="macOS"), judged)
  let row = (id, y) => section(id, [16, y, 358, 44], background="#FFFFFF")
  assert_eq(finds("spacing", [row("first", 100), row("second", 154)]), judged)
}

///|
test "spacing: the gap macOS draws between a grouped Form's header and its section is the system's; a text over the app's own box is judged" {
  // A header `gap` over its section, `inset` from its leading edge, in a Form
  // filled as macOS fills it.
  let form = (
    gap : Double,
    inset : Double,
    fill : String,
    appearance : String,
    right_to_left : Bool,
    platform : String,
  ) => {
    let x = if right_to_left { 1120.0 - inset - 38.0 } else { 600.0 + inset }
    finds(
      "spacing",
      [
        line("header", "Notes", [x, 265, 38, 16], points=13),
        section("box", [600, 281.0 + gap, 520, 68], background=fill),
      ],
      platform~,
      appearance~,
      size="1440x900",
      right_to_left~,
    )
  }
  let judged = ["spacing:S/s#box"]
  for right_to_left in [false, true] {
    assert_eq(form(10, 10, "#F7F7F7", "light", right_to_left, "macOS"), [])
    assert_eq(form(10, 10, "#252525", "dark", right_to_left, "macOS"), [])
    // A Label's icon starts a point in.
    assert_eq(form(10, 11, "#F7F7F7", "light", right_to_left, "macOS"), [])
    // Over the app's own box, outside a Form: its fill, or its text flush
    // with a box filled as a section is.
    assert_eq(form(10, 10, "#FFF4E0", "light", right_to_left, "macOS"), judged)
    assert_eq(form(10, 0, "#F7F7F7", "light", right_to_left, "macOS"), judged)
    // Another gap, and iOS, which draws none.
    assert_eq(form(13, 10, "#F7F7F7", "light", right_to_left, "macOS"), judged)
    assert_eq(form(10, 10, "#F7F7F7", "light", right_to_left, "iOS"), judged)
  }
}

///|
test "spacing: the gap macOS draws under a grouped Form's section to its footer is the system's; a text under the app's own box is judged" {
  // A footer `gap` under its section, `inset` from its leading edge.
  let form = (
    gap : Double,
    inset : Double,
    fill : String,
    right_to_left : Bool,
    platform : String,
  ) => {
    let x = if right_to_left { 680.0 - inset - 24.0 } else { 20.0 + inset }
    finds(
      "spacing",
      [
        section("box", [20, 660, 660, 36], background=fill),
        line("footer", "Foot", [x, 696.0 + gap, 24, 14], points=11),
      ],
      platform~,
      size="700x800",
      right_to_left~,
    )
  }
  let judged = ["spacing:S/s#footer"]
  for right_to_left in [false, true] {
    assert_eq(form(10, 10, "#F7F7F7", right_to_left, "macOS"), [])
    // Under the app's own box, outside a Form: its fill, or its text flush
    // with a box filled as a section is.
    assert_eq(form(10, 10, "#FFF4E0", right_to_left, "macOS"), judged)
    assert_eq(form(10, 0, "#F7F7F7", right_to_left, "macOS"), judged)
    // Another gap, and iOS, which draws none.
    assert_eq(form(13, 10, "#F7F7F7", right_to_left, "macOS"), judged)
    assert_eq(form(10, 10, "#F7F7F7", right_to_left, "iOS"), judged)
  }
}

///|
test "spacing: the gaps macOS draws over a grouped Form's section from a header's text and button are the system's; another row's are judged" {
  // A header's text centred on its taller button, the row `gap` over the
  // section, as the Mac host reads it; beside the Form, another column's
  // text, lower than the row.
  let form = (gap : Double, fill : String, right_to_left : Bool) => {
    let (text, add) = if right_to_left { (630.0, 30.0) } else { (30.0, 621.0) }
    let top = 406.0 - gap
    finds(
      "spacing",
      [
        line("header", "Seeds", [text, top + 4.0, 40, 16], points=13),
        el("add", "button", [add, top, 49, 24], fields={ "label": "Add" }),
        section("box", [20, 430, 660, 36], background=fill),
        line("beside", "Elsewhere", [800, top + 10.0, 80, 16], points=13),
      ],
      platform="macOS",
      size="1440x900",
      right_to_left~,
    )
  }
  let judged = ["spacing:S/s#box"]
  for right_to_left in [false, true] {
    assert_eq(form(10, "#F7F7F7", right_to_left), [])
    assert_eq(form(13, "#F7F7F7", right_to_left), judged)
    assert_eq(form(10, "#FFF4E0", right_to_left), judged)
  }
  // A header of a button alone, at the trailing edge.
  let alone = (x : Double) => {
    finds(
      "spacing",
      [
        el("add", "button", [x, 396, 49, 24], fields={ "label": "Add" }),
        section("box", [20, 430, 660, 36]),
      ],
      platform="macOS",
      size="700x800",
    )
  }
  assert_eq(alone(621), [])
  assert_eq(alone(500), judged)
}

///|
test "spacing: the point macOS starts a Label further in than a text, in a grouped Form's headers and footers, is the system's; the app's own texts a point apart are judged" {
  // A Label header over its section, then a text: the section's footer, or
  // the next section's header, as the Mac host reads them.
  let finds_of = (
    second : String,
    inset : Double,
    fill : String,
    right_to_left : Bool,
  ) => {
    let at = (x : Double, w : Double) => {
      if right_to_left {
        700.0 - x - w
      } else {
        x
      }
    }
    let box = (id, y) => section(id, [20, y, 660, 36], background=fill)
    let label = line("label", "Lab", [at(31, 47), 186, 47, 16], points=13)
    let after = if second == "footer" {
      [line("footer", "Last", [at(20.0 + inset, 23), 258, 23, 14], points=11)]
    } else {
      let next = line(
        "next",
        "Next",
        [at(20.0 + inset, 24), 302, 24, 16],
        points=13,
      )
      next["heading"] = true
      [next, box("box2", 328)]
    }
    finds(
      "spacing",
      [label, box("box", 212), ..after],
      platform="macOS",
      size="700x900",
      right_to_left~,
    )
  }
  for right_to_left in [false, true] {
    for second in ["footer", "next"] {
      assert_eq(finds_of(second, 10, "#F7F7F7", right_to_left), [])
      // A text the app sets further off than the Form's rows start: a text
      // header's is one place, a footer's may be a Label's.
      let off = if second == "footer" { 15.0 } else { 13.0 }
      assert_eq(
        finds_of(second, off, "#F7F7F7", right_to_left).is_empty(),
        false,
      )
      // By the app's own boxes, outside a Form.
      assert_eq(
        finds_of(second, 10, "#FFF4E0", right_to_left).contains(
          "spacing:S/s#\{second}",
        ),
        true,
      )
    }
  }
  // Two texts in no Form.
  assert_eq(
    finds(
      "spacing",
      [
        line("one", "One", [31, 186, 47, 16], points=13),
        line("two", "Two", [30, 302, 24, 16], points=13),
      ],
      platform="macOS",
      size="700x900",
    ),
    ["spacing:S/s#two"],
  )
}

///|
test "spacing: a grouped Form's Label headers and footers raise nothing on the Mac, whatever their symbol; the app's own texts 2 pt apart are judged" {
  // Each Label's inset from its section's edge, its gap to the section and
  // its width, as the Mac host reads `iphone.and.vision.pro`,
  // `person.3.sequence`, `gift`, `car.top.door.rear.right.open` and
  // `mappin` (macOS 27.2), each a header, then a footer, beside a text's.
  let labels = [
    (5.0, 11.0, 172.0),
    (11.0, 10.0, 172.0),
    (12.0, 9.5, 59.0),
    (14.0, 11.0, 60.0),
    (14.0, 10.0, 60.0),
  ]
  let form = (fill : String, right_to_left : Bool) => {
    let at = (inset : Double, w : Double) => {
      if right_to_left {
        680.0 - inset - w
      } else {
        20.0 + inset
      }
    }
    let plan = line("plan", "Plan", [at(10, 31), 50, 31, 16], points=13)
    plan["heading"] = true
    let elements = [plan, section("box", [20, 76, 660, 36], background=fill)]
    for i, label in labels {
      let (inset, gap, w) = label
      let top = 200.0 + i.to_double() * 160.0
      elements.push(
        line(
          "header\{i}",
          "Header \{i}",
          [at(inset, w), top - gap - 16.0, w, 16],
          points=13,
        ),
      )
      elements.push(section("box\{i}", [20, top, 660, 36], background=fill))
      elements.push(
        line(
          "footer\{i}",
          "Footer \{i}",
          [at(inset, w), top + 36.0 + gap, w, 14],
          points=11,
        ),
      )
    }
    finds(
      "spacing",
      elements,
      platform="macOS",
      size="700x1000",
      right_to_left~,
    )
  }
  for right_to_left in [false, true] {
    assert_eq(form("#F7F7F7", right_to_left), [])
    // By the app's own boxes, outside a Form.
    assert_eq(
      form("#FFF4E0", right_to_left).contains("spacing:S/s#header2"),
      true,
    )
  }
}

///|
/// What `spacing` finds in a grouped iPhone List as the iOS host reads it: a
/// section's last row, a button filling it, the next one's header `gap` below it, read as a heading
/// when `heading`, whatever its `title` is, and that section's row under it.
fn list_finds(
  gap : Double,
  fill~ : String = "#FFFFFF",
  behind~ : String = "#F2F2F7",
  appearance~ : String = "light",
  height~ : Double = 38.5,
  right_to_left~ : Bool = false,
  heading~ : Bool = true,
  platform~ : String = "iOS",
) -> Array[String] raise {
  let top = 359.5 + gap
  let title = if right_to_left { 283.5 } else { 32.0 }
  let header = line("title", "Returned", [title, top + 10.0, 77.5, 20.5])
  let cell = section("header", [16, top, 361, height], background=behind)
  cell["heading"] = Json::boolean(heading)
  finds(
    "spacing",
    [
      section("list", [0, 0, 393, 852], background=behind),
      section("row", [16, 274.5, 361, 85], background=fill),
      el("item", "button", [16, 274.5, 361, 85], fields={ "label": "Tent" }),
      cell,
      header,
      section("next", [16, top + height, 361, 85], background=fill),
    ],
    size="393x852",
    platform~,
    appearance~,
    right_to_left~,
  )
}

///|
test "spacing: the gap iOS draws before a grouped List's section header is the system's; another is judged" {
  for right_to_left in [false, true] {
    // At `large` and at `accessibility3`, its header taller.
    for height in [38.5, 62.5] {
      // As its rows' heights round.
      for gap in [17.0, 17.5, 18.0] {
        assert_eq(list_finds(gap, height~, right_to_left~), [])
      }
    }
  }
  assert_eq(
    list_finds(17.5, fill="#1C1C1E", behind="#000000", appearance="dark"),
    [],
  )
  assert_eq(list_finds(17.5, platform="iPadOS"), [])
  // A section spacing the app sets; the same gap before no header; and
  // between two scroll views on one fill, the second under a heading.
  let judged = ["spacing:S/s#header"]
  assert_eq(list_finds(12), judged)
  assert_eq(list_finds(17.5, heading=false), judged)
  assert_eq(list_finds(17.5, fill="#F2F2F7"), judged)
  // macOS draws no such gap.
  assert_eq(list_finds(17.5, platform="macOS"), judged)
}

///|
test "spacing: the gap iOS draws from a grouped Form's section's footer to the next section is the system's; another is judged" {
  let white : Json = "#FFFFFF"
  let grey : Json = "#F2F2F7"
  // A section's last row, its footer `under` it, and the next section.
  let form = (
    gap : Double,
    under : Double,
    fills : (Json?, Json?, Json?),
    platform : String,
  ) => {
    let cell = (id : String, y : Double, h : Double, fill : Json?) => {
      let e = el(id, "container", [16, y, 361, h])
      if fill is Some(f) {
        e["background"] = f
      }
      e
    }
    finds(
      "spacing",
      [
        cell("row", 100, 52, fills.0),
        cell("footer", 152 + under, 46, fills.1),
        // Its text fills it, and the next section's button its row.
        line("note", "The highest pass.", [16, 152 + under, 361, 46]),
        cell("next", 198 + under + gap, 52, fills.2),
        el("delete", "button", [16, 198 + under + gap, 361, 52], fields={
          "label": "Delete",
        }),
      ],
      platform~,
    )
  }
  let drawn = (Some(white), Some(grey), Some(white))
  for platform in ["iOS", "iPadOS"] {
    for gap in [17.0, 17.5, 18.0] {
      assert_eq(form(gap, 0, drawn, platform), [])
    }
  }
  // On glass, or under a bar, none is read.
  assert_eq(form(17.5, 0, (None, None, None), "iPadOS"), [])
  // A footer over the next section's header, filled as it is.
  assert_eq(form(17.5, 0, (Some(white), Some(grey), Some(grey)), "iOS"), [])
  // A spacing the app sets; a row of the section, no footer; one that
  // touches no row; and macOS, which draws no such gap.
  let judged = ["spacing:S/s#next"]
  assert_eq(form(12, 0, drawn, "iOS"), judged)
  assert_eq(
    form(17.5, 0, (Some(white), Some(white), Some(white)), "iOS"),
    judged,
  )
  assert_eq(form(17.5, 8, drawn, "iOS"), judged)
  assert_eq(form(17.5, 0, drawn, "macOS"), judged)
}

///|
test "spacing: a section's header whose fill a bar took, as its row's, is still its header" {
  let row = el("row", "container", [16, -10, 361, 44])
  let header = el("header", "container", [16, 51.5, 361, 40.5], fields={
    "heading": true,
  })
  assert_eq(finds("spacing", [row, header]), [])
  // Both read, and filled alike, they are the app's.
  row["background"] = "#FFFFFF"
  header["background"] = "#FFFFFF"
  assert_eq(finds("spacing", [row, header]), ["spacing:S/s#header"])
}

///|
test "spacing: two app views 17.5 pt apart in a stack are judged, a heading among them" {
  let list = section("list", [0, 0, 393, 852], background="#F2F2F7")
  let note = line("note", "Due Friday", [16, 339, 361, 20.5])
  let title = line("title", "Returned", [16, 377, 361, 20.5])
  let judged = ["spacing:S/s#title"]
  assert_eq(finds("spacing", [list, note, title], size="393x852"), judged)
  title["heading"] = true
  assert_eq(finds("spacing", [list, note, title], size="393x852"), judged)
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
test "spacing: the gap iOS draws between a stock Stepper's halves is the system's; one the app sets is judged" {
  let row = el("row", "container", [64, 147, 904, 44])
  let half = (id, x, part : Bool) => {
    el(id, "button", [x, 153, 46.5, 32], fields={
      "label": Json::string(id),
      "part": Json::boolean(part),
    })
  }
  let less = half("less", 854, true)
  assert_eq(
    finds("spacing", [row, less, half("more", 901.5, true)], platform="iPadOS"),
    [],
  )
  // As wide a gap as the app's own two buttons leave, or a gap the app sets
  // between two steppers.
  let judged = ["spacing:S/s#more"]
  assert_eq(
    finds(
      "spacing",
      [row, half("less", 854, false), half("more", 901.5, false)],
      platform="iPadOS",
    ),
    judged,
  )
  assert_eq(
    finds("spacing", [row, less, half("more", 905.5, true)], platform="iPadOS"),
    judged,
  )
}

///|
test "spacing: the gap beside a stock control's part and a text on its row is the system's; an app's button, or a text under the part, is judged" {
  // A Mac's Stepper as a LabeledContent's value: its arrows, then its label
  // 5 pt after them, where AppKit puts it.
  let row = section("row", [600, 281, 520, 41])
  let number = line("number", "Number", [610, 293.5, 50, 16])
  let arrow = (id, y : Double, part : Bool) => {
    el(id, "button", [1043, y, 20, 12], fields={
      "label": "2 birds",
      "part": Json::boolean(part),
    })
  }
  let label = line("label", "2 birds", [1068, 293.5, 42, 16])
  let found = elements => finds("spacing", elements, platform="macOS")
  let up = arrow("up", 290, true)
  let down = arrow("down", 302, true)
  assert_eq(found([row, number, up, down, label]), [])
  // The text before the part.
  let before = line("before", "2 birds", [996, 293.5, 42, 16])
  assert_eq(found([row, before, up, down]), [])
  // A button of the app's own, on either side of the text.
  let own = arrow("own", 290, false)
  assert_eq(found([row, own, label]), ["spacing:S/s#label"])
  assert_eq(found([row, before, own]), ["spacing:S/s#own"])
  // The app's own button beside the part is no text.
  let go = el("go", "button", [1068, 290, 42, 24], fields={ "label": "Go" })
  assert_eq(found([row, up, go]), ["spacing:S/s#go"])
  // A text the app sets under the part.
  let under = line("under", "At most 999", [1043, 319, 70, 16])
  assert_eq(found([up, down, under]), ["spacing:S/s#under"])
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
test "spacing: right to left, the leading edge is the right one, and what precedes a sibling is right of it" {
  let mirrored = elements => {
    finds("spacing", elements, platform="macOS", right_to_left=true)
  }
  // Two rows whose left edges are 3 pt apart, their right ones 10.
  let a = line("a", "First", [902, 100, 105, 20])
  let shared = line("b", "Second", [899, 136, 118, 20])
  assert_eq(mirrored([a, shared]), [])
  assert_eq(finds("spacing", [a, shared], platform="macOS"), ["spacing:S/s#b"])
  // Two whose right edges are 3 pt apart, their left ones 10.
  let nudged = line("b", "Second", [892, 136, 118, 20])
  assert_eq(mirrored([a, nudged]), ["spacing:S/s#b"])
  assert_eq(finds("spacing", [a, nudged], platform="macOS"), [])
  // Values after their labels, left of them, start wherever those end.
  let distance = line("distance", "Strecke", [653, 124, 47, 16])
  let km = line("km", "21,4 km", [598, 124, 47, 16])
  let climb = line("climb", "Aufstieg", [649, 164, 51, 16])
  let metres = line("metres", "2.200 m", [591, 164, 50, 16])
  assert_eq(mirrored([distance, km, climb, metres]), [])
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
test "a Form row's own button, stack and repeated text are judged" {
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
  assert_eq(form_finds(stack, "macOS"), [
    "spacing:S/s#second", "repeated_text:S/s#first",
  ])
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
test "spacing: a column aligned on its trailing edge has leading edges where its words end; trailing edges apart are judged" {
  // Labels left of a figure, a `VStack(alignment: .trailing)`: both end at 348.
  let early = line("text", "9 AM – 12 PM", [284, 200.5, 64, 13], points=13)
  let late = line("text-2", "6 AM – 9 AM", [288, 370.5, 60, 13], points=13)
  assert_eq(finds("spacing", [early, late], platform="macOS"), [])
  // Trailing edges 2 pt apart, leading 4: meant as one leading edge.
  let nudged = line("text-2", "6 AM – 9 AM", [288, 370.5, 62, 13], points=13)
  assert_eq(finds("spacing", [early, nudged], platform="macOS"), [
    "spacing:S/s#text-2",
  ])
  // Right to left, the trailing edge is the left one.
  let mirrored = elements => {
    finds("spacing", elements, platform="macOS", right_to_left=true)
  }
  let first = line("text", "9 AM – 12 PM", [300, 200.5, 64, 13], points=13)
  let second = line("text-2", "6 AM – 9 AM", [300, 370.5, 60, 13], points=13)
  assert_eq(mirrored([first, second]), [])
  let off = line("text-2", "6 AM – 9 AM", [298, 370.5, 62, 13], points=13)
  assert_eq(mirrored([first, off]), ["spacing:S/s#text-2"])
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
test "spacing: an element of a column aligned on its trailing edge has no leading edge for any sibling; two left-aligned siblings apart are judged" {
  // A legend, a `VStack(alignment: .trailing)` ending at 88, and a caption
  // under it on the section's leading edge.
  let brood = line("text", "Brood: 4", [36, 182, 52, 16], points=13)
  let honey = line("text-2", "Honey: 3", [33, 202, 55, 16], points=13)
  let caption = line(
    "caption",
    "Press a frame to see what it holds.",
    [33.5, 234, 209, 16],
    points=13,
  )
  assert_eq(finds("spacing", [brood, honey, caption], platform="macOS"), [])
  // Neither in such a column, two siblings 1 to 4 pt apart still are.
  let first = line("text", "Brood: 4", [36, 182, 52, 16], points=13)
  let second = line("text-2", "Honey: 3", [33, 202, 60, 16], points=13)
  assert_eq(finds("spacing", [first, second], platform="macOS"), [
    "spacing:S/s#text-2",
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
test "spacing: an element another covers, and a section's header against its rows' content, are not laid out with them; two texts of one row are" {
  let size = "393x852"
  // A row scrolled under an undo bar, which covers its check.
  let row = el("container-5", "container", [16, 679, 361, 200.5], fields={
    "background": "#FFFFFF",
  })
  let check = el("item-4.check", "toggle", [36, 694, 60.5, 60.5])
  let deleted = line("items.deleted", "Hive Deleted", [36, 720, 218.5, 48])
  let undo = el("items.undo", "button", [36, 776, 94, 48], fields={
    "label": "Undo",
  })
  assert_eq(finds("spacing", [row, check, deleted, undo], size~), [])
  // Under the bar's own container.
  let bar = el("bar", "container", [16, 712, 361, 120], fields={
    "background": "#FFFFFF",
  })
  assert_eq(finds("spacing", [row, check, bar, deleted, undo], size~), [])
  // A grouped Form's section header, and the first text of its row.
  let screen = el("container-2", "container", [0, 0, 393, 852], fields={
    "background": "#F2F2F7",
  })
  let header = el("container-5", "container", [16, 301.5, 361, 68], fields={
    "heading": true,
    "background": "#F2F2F7",
  })
  let title = line("text-5", "Frames", [16, 301.5, 361, 68])
  title["heading"] = true
  let section = el("container-4", "container", [16, 369.5, 361, 998], fields={
    "background": "#FFFFFF",
  })
  let brood = line("text", "Brood: 4", [36, 392.5, 144.5, 48])
  assert_eq(finds("spacing", [screen, header, title, section, brood], size~), [])
  // Two texts of one row, 21.5 pt apart.
  let one = line("one", "Brood: 4", [36, 400, 144.5, 48])
  let two = line("two", "Honey: 3", [36, 469.5, 144.5, 48])
  assert_eq(finds("spacing", [section, one, two], size~), ["spacing:S/s#two"])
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
test "spacing: a grid tile scrolled under the undo bar, its foot hidden by the bar's ground, is not measured against the bar; siblings 2 pt apart are" {
  let size = "393x852"
  let tile = (id : String, frame : Array[Double], filled : Bool) => {
    el(
      id,
      "button",
      frame,
      fields=if filled {
        { "label": Json::string(id), "background": "#FFFFFF" }
      } else {
        { "label": Json::string(id) }
      },
    )
  }
  // Marani's cellar floor in `delete-item` (tide-xcode 0.1.79, iPhone).
  let screen = [
    el("container", "container", [0, 0, 393, 852], fields={
      "background": "#FFFFFF",
    }),
    el("container-2", "container", [0, 0, 393, 852], fields={
      "background": "#FFFFFF",
    }),
    tile("item-first", [16, 184, 172.5, 188.5], true),
    tile("item-third", [204.5, 184, 172.5, 166.5], true),
    tile("item-4", [16, 388.5, 172.5, 188.5], true),
    tile("item-5", [204.5, 388.5, 172.5, 188.5], true),
    tile("item-6", [16, 593.5, 172.5, 166.5], true),
    tile("item-7", [204.5, 593.5, 172.5, 188.5], true),
    tile("item-8", [16, 798, 172.5, 188.5], false),
    tile("item-9", [204.5, 798, 172.5, 188.5], false),
    line("items.deleted", "Qvevri Deleted", [36, 796, 112.5, 20.5]),
    el("items.undo", "button", [313, 784, 44, 44], fields={
      "label": "Undo",
      "background": "#FFFFFF",
    }),
  ]
  assert_eq(finds("spacing", screen, size~), [])
  // A List's last visible row ends 1 pt above the Undo; the next runs
  // under the bar and past the window's foot.
  let rows = [
    screen[0],
    screen[1],
    tile("row-6", [16, 700, 361, 83], true),
    tile("row-7", [16, 783, 361, 83], true),
    line("items.deleted", "Qvevri Deleted", [36, 796, 112.5, 20.5]),
    el("items.undo", "button", [313, 784, 44, 44], fields={
      "label": "Undo",
      "background": "#FFFFFF",
    }),
  ]
  assert_eq(finds("spacing", rows, size~), [])
  // Two siblings laid out 2 pt apart, under no bar.
  let one = tile("one", [16, 184, 172.5, 100], true)
  let two = tile("two", [16, 286, 172.5, 100], true)
  assert_eq(finds("spacing", [one, two], size~), ["spacing:S/s#two"])
}

///|
test "spacing: a bar inset over a scroll view's edge is found by what runs past that edge, top or foot; siblings beside each other are not covered" {
  let size = "393x852"
  let tile = (id : String, frame : Array[Double]) => {
    el(id, "button", frame, fields={
      "label": Json::string(id),
      "background": "#FFFFFF",
    })
  }
  // Side by side, 2 pt apart: neither covers the other.
  assert_eq(
    finds(
      "spacing",
      [tile("one", [16, 100, 100, 50]), tile("two", [118, 100, 100, 50])],
      size~,
    ),
    ["spacing:S/s#two"],
  )
  // A row clipped at the foot, over nothing: no bar, so siblings either side
  // of the window's middle are measured.
  assert_eq(
    finds(
      "spacing",
      [
        tile("one", [16, 300, 100, 124]),
        tile("two", [16, 426, 100, 74]),
        tile("row", [200, 800, 177, 100]),
      ],
      size~,
    ),
    ["spacing:S/s#two"],
  )
  // A row ending flush with the window's foot runs past no edge: what lies
  // in it is no bar.
  assert_eq(
    finds(
      "spacing",
      [
        tile("one", [16, 600, 100, 182]),
        tile("two", [16, 784, 100, 30]),
        tile("row", [200, 700, 177, 152]),
        tile("undo", [313, 784, 44, 44]),
      ],
      size~,
    ),
    ["spacing:S/s#two"],
  )
  // A bar inset over the top edge, over a row scrolled past it: what lies
  // whole above its foot is the bar's, not measured against what scrolls.
  assert_eq(
    finds(
      "spacing",
      [
        tile("one", [16, 30, 100, 50]),
        tile("two", [16, 82, 100, 40]),
        tile("row", [200, -50, 177, 120]),
        tile("done", [313, 40, 44, 44]),
      ],
      size~,
    ),
    [],
  )
  // A tile clipped at the foot, under no bar, is measured as any other.
  assert_eq(
    finds(
      "spacing",
      [tile("one", [16, 700, 100, 100]), tile("two", [16, 802, 100, 100])],
      size~,
    ),
    ["spacing:S/s#two"],
  )
}

///|
test "spacing: a list's row scrolled under the undo bar is measured against neither the bar's words nor its Undo, the words in the row the bar covers; siblings 14 pt apart are" {
  let size = "393x852"
  for up in [0.0, 5.0, 9.0] {
    let row = (id : String, y : Double) => {
      el("progress-\{id}", "progress", [36, y - up, 321, 37], fields={
        "label": Json::string(id),
      })
    }
    // Vedbod's shed in `delete-item` (tide-xcode 0.1.81, iPhone, large): the
    // list's card runs past the window's foot, its last whole row under the
    // bar's words; the row above ends 14 to 23 pt over them, scrolled `up`.
    let screen = [
      el("container", "container", [0, 0, 393, 852], fields={
        "background": "#F2F2F7",
      }),
      el("container-3", "container", [16, 168, 361, 986], fields={
        "background": "#FFFFFF",
      }),
      row("9", 644),
      row("10", 694.5),
      row("11", 745),
      row("12", 795),
      el("progress-13", "progress", [36, 845.5 - up, 321, 37.5], fields={
        "label": "13",
      }),
      line("items.deleted", "Stack Deleted", [36, 796, 106.5, 20.5]),
      el("items.undo", "button", [313, 784, 44, 44], fields={
        "label": "Undo",
        "background": "#FFFFFF",
      }),
    ]
    assert_eq(
      finds("spacing", screen, size~).filter(f => f.contains("items.")),
      [],
    )
  }
  // Two siblings laid out 14 pt apart, under no bar.
  let one = el("one", "button", [16, 184, 172.5, 100], fields={ "label": "one" })
  let two = el("two", "button", [16, 298, 172.5, 100], fields={ "label": "two" })
  assert_eq(finds("spacing", [one, two], size~), ["spacing:S/s#two"])
}

///|
test "spacing: a Mac's scroll bar is the system's, drawn on the pane's edge, and no gap is measured to it; two of the app's buttons 23 pt apart are judged" {
  // Vedbod's pane on an 880x560 Mac window: a stack's button 20 pt in from
  // the pane's edge, the overlay scroller the system draws on that edge.
  let chart = el("shed.chart", "button", [300, 116, 543, 34], fields={
    "label": "Juniper sticks",
  })
  let bar = el("button-2", "button", [866, 286, 11, 263], fields={
    "label": "scroll bar",
    "part": true,
  })
  let sidebar_bar = el("button", "button", [266, 496, 11, 61], fields={
    "label": "scroll bar",
    "part": true,
  })
  assert_eq(
    finds(
      "spacing",
      [chart, bar, sidebar_bar],
      platform="macOS",
      size="880x560",
    ),
    [],
  )
  // A scroller whose bar ends 30 pt or 20 pt off the content, either side.
  for x in [873.0, 863.0] {
    let near = el("button-2", "button", [x, 116, 11, 263], fields={
      "label": "scroll bar",
      "part": true,
    })
    assert_eq(
      finds("spacing", [chart, near], platform="macOS", size="880x560"),
      [],
    )
  }
  // The app's own button where the bar was is laid out by the app.
  let own = el("more", "button", [866, 116, 11, 34], fields={ "label": "More" })
  assert_eq(finds("spacing", [chart, own], platform="macOS", size="880x560"), [
    "spacing:S/s#more",
  ])
}

///|
test "spacing: a bar inset over a scroll view's edge that cuts nothing is measured against neither the scroll view nor its content; siblings across the middle 16 pt apart are" {
  let spine = (id : String, frame : Array[Double]) => {
    el(id, "button", frame, fields={ "label": Json::string(id) })
  }
  let bar = (deleted : Array[Double], undo : Array[Double]) => {
    [
      line("items.deleted", "Book Deleted", deleted),
      el("items.undo", "button", undo, fields={ "label": "Undo" }),
    ]
  }
  // Darak's shelves in `delete-item` (tide-xcode 0.1.82, iPad, large): the
  // spines end some 880 pt above the bar inset over the scroll view's foot.
  let ipad = [
    el("container", "container", [0, 0, 1032, 1376]),
    line("text", "5 of 17 books read", [24, 167.5, 140, 20.5]),
    spine("item-first", [32, 248, 29.5, 180]),
    spine("item-third", [69.5, 266, 22, 162]),
    ..bar([36, 1312, 102.5, 20.5], [952, 1300, 44, 44]),
  ]
  assert_eq(finds("spacing", ipad, size="1032x1376"), [])
  // The Mac's: the bar inset over the top of the scroll view, a `container`
  // running from under its ground to the window's foot, 20 pt under Undo.
  let mac = [
    el("container", "container", [0, 0, 880, 560]),
    ..bar([40, 68, 82, 16], [807, 64, 33, 24]),
    el("container-3", "container", [0, 108, 880, 452]),
    line("text", "5 of 17 books read", [20, 128, 112, 16], points=13),
    spine("item-first", [28, 204, 29, 180]),
    spine("item-third", [65, 222, 22, 162]),
  ]
  assert_eq(finds("spacing", mac, platform="macOS", size="880x560"), [])
  // Laid out together across the middle, 4 pt off one edge and 20 pt apart:
  // what crosses the middle sets nothing apart.
  let together = [
    line("one", "One", [36, 400, 100, 20.5]),
    line("two", "Two", [32, 440.5, 100, 20.5]),
    spine("three", [32, 481, 100, 44]),
  ]
  assert_eq(finds("spacing", together, size="1032x1376"), [
    "spacing:S/s#two", "spacing:S/s#three",
  ])
}

///|
test "spacing: the gap from content to an inspector's column is the system's, not measured; the app's own sections 19 pt apart are" {
  // Tassa's `detail` on the iPad (tide-xcode 0.1.84, large): the inset
  // grouped List's plot section ends 20 pt before the inspector's column.
  let ipad = [
    el("container", "container", [0, 0, 1032, 1376]),
    el("container-2", "container", [0, 0, 1032, 1376]),
    el("container-3", "container", [20, 138, 632, 542]),
    line("text", "Body", [36, 154, 32.5, 16], points=13),
    el("container-14", "container", [672, 0, 360, 1376]),
    el("container-15", "container", [688, 121, 328, 55]),
    el("detail.title-field", "text_field", [708, 136, 288, 25], fields={
      "label": "Name",
    }),
  ]
  assert_eq(finds("spacing", ipad, platform="iPadOS", size="1032x1376"), [])
  // The app's own sections, side by side 19 pt apart, are measured.
  let own = [
    el("container", "container", [0, 0, 1032, 1376]),
    el("left", "container", [20, 138, 300, 200]),
    el("right", "container", [339, 138, 300, 200]),
  ]
  assert_eq(finds("spacing", own, platform="iPadOS", size="1032x1376"), [
    "spacing:S/s#right",
  ])
}

///|
test "spacing: the gaps Spacer() sets across a row are the width's, not judged" {
  // Axis words under a plot at accessibility3: `Text; Spacer(); Text;
  // Spacer(); Text` across a card padded 16 pt, the gaps what the width
  // leaves (19 and 18.5 pt, the spaces sharing it to a pixel).
  let card = el("card", "container", [16, 400, 361, 120])
  let mellow = line("mellow", "Mellow", [32, 469, 80, 15.5])
  let acidity = line("acidity", "Acidity", [131, 469, 92, 15.5])
  let bright = line("bright", "Bright", [241.5, 469, 119.5, 15.5])
  assert_eq(finds("spacing", [card, mellow, acidity, bright]), [])
  // The same three in an `HStack(spacing: 19)`, at the leading edge or
  // centred in the card, are the app's spacing, and judged.
  let lead = (x : Double) => {
    [
      card,
      line("mellow", "Mellow", [x, 469, 80, 15.5]),
      line("acidity", "Acidity", [x + 99, 469, 92, 15.5]),
      line("bright", "Bright", [x + 210, 469, 80, 15.5]),
    ]
  }
  assert_eq(finds("spacing", lead(32)), [
    "spacing:S/s#acidity", "spacing:S/s#bright",
  ])
  assert_eq(finds("spacing", lead(51.5)), [
    "spacing:S/s#acidity", "spacing:S/s#bright",
  ])
  // Tassa's header at accessibility3, a plot under it starting at the
  // card's padding: `Label("Body", ..); Spacer(); legend`, the Label's
  // symbol not captured. The Spacer's gap goes unjudged; the legend's own
  // gaps are still the app's.
  let plot = el("plot", "button", [32, 472, 44, 44], fields={ "label": "Dot" })
  let header = (gap : Double) => {
    [
      card,
      plot,
      line("body", "Body", [48, 416, 129.5, 39.5]),
      el("dot", "image", [189, 423, 26.5, 26.5]),
      line("tasted", "Buy again", [215.5 + gap, 416, 145.5 - gap, 39.5]),
    ]
  }
  assert_eq(finds("spacing", header(8)), [])
  assert_eq(finds("spacing", header(6)), ["spacing:S/s#tasted"])
}

///|
test "spacing: a Spacer()'s row may sit the scale's largest step in, and start that step past the content; one with nothing to run to is judged" {
  // The card padded 24 pt, the scale's largest step: the row runs from
  // its padding to its trailing padding, the gaps the width's.
  let card = el("card", "container", [16, 400, 361, 120])
  assert_eq(
    finds("spacing", [
      card,
      line("mellow", "Mellow", [40, 469, 80, 15.5]),
      line("acidity", "Acidity", [139, 469, 92, 15.5]),
      line("bright", "Bright", [250, 469, 103, 15.5]),
    ]),
    [],
  )
  // Padded 16 pt, a plot at the padding, the header's row starting 24 pt
  // past it (a Label's wider symbol): still the width's.
  assert_eq(
    finds("spacing", [
      card,
      el("plot", "button", [32, 472, 44, 44], fields={ "label": "Dot" }),
      line("body", "Body", [56, 416, 80, 39.5]),
      line("acidity", "Acidity", [155, 416, 92, 39.5]),
      line("tasted", "Buy again", [266, 416, 95, 39.5]),
    ]),
    [],
  )
  // Neither a container nor a window to run to: the gap is the app's.
  assert_eq(
    finds(
      "spacing",
      [
        line("mellow", "Mellow", [32, 469, 80, 15.5]),
        line("acidity", "Acidity", [131, 469, 92, 15.5]),
      ],
      size="free",
    ),
    ["spacing:S/s#acidity"],
  )
}
