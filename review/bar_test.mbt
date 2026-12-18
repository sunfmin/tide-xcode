///|
/// An iPhone's navigation bar with a large title, its foot at 168 pt.
fn navigation() -> Array[Map[String, Json]] {
  [
    el("navigation-bar", "toolbar", [0, 62, 393, 106]),
    line(
      "navigation-title",
      "Parts",
      [16, 120, 90, 40],
      points=34.0,
      weight="bold",
    ),
  ]
}

///|
/// Three rows of a list, each a check and a button, from `top`.
fn listed(top : Double) -> Array[Map[String, Json]] {
  let rows = []
  for i, name in ["first", "second", "third"] {
    let y = top + i.to_double() * 52.0
    rows.push(
      el("item-\{name}.check", "toggle", [36, y + 4.0, 44, 44], fields={
        "label": "Mark as done",
      }),
    )
    rows.push(
      el("item-\{name}", "button", [80, y, 274, 52], fields={
        "label": Json::string(name),
      }),
    )
  }
  rows
}

///|
/// The first screen, `list`, in `state`, on an iPhone.
fn first(elements : Array[Map[String, Json]], state~ : String = "list") -> Json {
  capture("list", state, elements, size="393x852")
}

///|
/// An opened item of `elements` under an inline bar, with a back button
/// unless it is `back=false`, a modal's.
fn opened(elements : Array[Map[String, Json]], back~ : Bool = true) -> Json {
  let bar = [el("navigation-bar", "toolbar", [0, 62, 393, 54])]
  if back {
    bar.push(el("back", "back", [16, 62, 44, 44]))
  }
  capture("detail", "detail", [..bar, ..elements], size="393x852")
}

///|
/// The keys and severities of what the rules find on the bar in `captures`.
fn barred(captures : Array[Json]) -> Array[(String, String)] raise {
  found(captures).filter(f => f.1 == "review")
}

///|
test "record_list: the first screen opening on rows of records is on the bar; a figure over them, or another screen's list, is not" {
  let rows = [..navigation(), ..listed(168.0)]
  assert_eq(barred([first(rows)]), [
    ("record_list:list", "review"),
    ("leading_marks:list", "review"),
  ])
  // A figure first: the rows start under it.
  let figure = line("left", "3:20", [16, 168, 361, 200], points=76.0)
  assert_eq(
    barred([first([..navigation(), figure, ..listed(380.0)])]).map(f => f.0),
    ["leading_marks:list"],
  )
  // A drawing no element reads: the rows start far under the bar.
  assert_eq(barred([first([..navigation(), ..listed(400.0)])]).map(f => f.0), [
    "leading_marks:list",
  ])
  // Only the first scenario's capture is the first screen.
  assert_eq(
    barred([first([..navigation()], state="empty"), first(rows)]).map(f => f.0),
    ["leading_marks:list"],
  )
}

///|
test "form_detail: an opened item of a field and a button is on the bar; one that shows more to read, or a modal form, is not" {
  let field = el("detail.title-field", "text_field", [36, 132, 321, 25], fields={
    "text": "Sheep's milk",
    "label": "Title",
  })
  let mark = el("detail.toggle", "button", [16, 200, 361, 52], fields={
    "label": "Mark as Done",
  })
  let list = capture("list", "list", [line("t", "Batches", [16, 120, 90, 40])])
  assert_eq(barred([list, opened([field, mark])]), [
    ("form_detail:detail", "review"),
  ])
  let story = line("story", "A fat white stem with a fine net near the top.", [
    16, 270, 361, 200,
  ])
  assert_eq(barred([list, opened([field, mark, story])]), [])
  assert_eq(barred([list, opened([field, mark], back=false)]), [])
}

///|
test "leading_marks: three rows led by the same check are on the bar; a check after the row's words is not" {
  assert_eq(barred([first(listed(400.0))]), [("leading_marks:list", "review")])
  let words = [
    line("a", "Kitchen", [20, 404, 50, 20]),
    line("b", "Bathroom", [20, 456, 50, 20]),
    line("c", "Hall", [20, 508, 50, 20]),
  ]
  assert_eq(barred([first([..words, ..listed(400.0)])]), [])
}

///|
test "type_styles: five styles of size and weight are on the bar, at the base text size alone; four are not" {
  let styles = [
    line("a", "3:20", [16, 120, 300, 80], points=76.0, weight="bold"),
    line("b", "Left to set", [16, 210, 300, 22], points=17.0, weight="semibold"),
    line("c", "Sheep's milk", [16, 240, 300, 22]),
    line("d", "Started at 44 °C", [16, 270, 300, 18], points=15.0),
  ]
  assert_eq(barred([capture("timer", "running", styles, size="393x852")]), [])
  let more = [
    ..styles,
    line("e", "Sets after 8 h", [16, 300, 300, 18], points=15.0, weight="bold"),
  ]
  assert_eq(barred([capture("timer", "running", more, size="393x852")]), [
    ("type_styles:timer", "review"),
  ])
  assert_eq(
    barred([
      capture(
        "timer",
        "running",
        more,
        size="393x852",
        text_size="accessibility3",
      ),
    ]),
    [],
  )
}

///|
test "a finding on the bar is the owner's to weigh: review check answers it under bar, and it blocks nothing" {
  let r = @review.request(
    evidence("r1", covered("list", "list", listed(400.0))),
    None,
    system(),
    @design.catalog(),
  )
  let record = @review.Record::new(
    r.digest(),
    r.revision(),
    "reviewer",
    verdict(r, []),
  )
  let o = outcome(r, Some(record))
  assert_eq(o.get("status"), Some("pass"))
  guard o.get("bar") is Some(Array(bar)) else { fail("no bar") }
  assert_true(bar.length() > 0)
  guard bar[0] is Object(f) else { fail("no finding") }
  assert_eq(f.get("rule"), Some("leading_marks"))
  assert_eq(f.get("severity"), Some("review"))
  assert_eq(o.get("warnings"), Some([]))
}

///|
test "the reviewer is told the two tiers, not to raise a rule's bar finding again, and nothing on what designers split on" {
  let told = @review.instructions
  for
    line in [
      "The review has two tiers. The gate is craft", "A rule's finding on the bar stands as measured: raise it again as none of yours.",
      "The plan's `## Preferences` records what designers split on: how dense the screens are, light or dark first, decorative or utilitarian, one primary action or many features. Raise nothing on any of these",
    ] {
    assert_true(told.contains(line), msg=line)
  }
}

///|
test "record_list: a plan whose Reference follows a kind help screens opens on rows (a reference) leaves its rows off the bar; a log's are on it" {
  // Skyjabok's first screen in the trial of 0.1.116: a reference, rows of
  // a title as `help screens` gives them.
  let rows = [..navigation(), ..listed(168.0)]
  let followed = (kind : String) => {
    let reference = @review.Reference::read(
      "## Reference\n\nFollows: \{kind} (`tide-xcode help screens`).",
    )
    let e = evidence("r1", [first(rows)])
    @review.run(e.captures(), [], system(), reference?)
    .filter(f => f.finding().key().has_prefix("record_list:"))
    .map(f => f.finding().key())
  }
  assert_eq(followed("a reference"), [])
  assert_eq(followed("a form"), [])
  assert_eq(followed("a log"), ["record_list:list"])
  assert_eq(followed("a collection"), ["record_list:list"])
}

///|
/// The starter's new item on a Mac, as Skyjabok's QA trial of 0.1.116 kept
/// it (`new-item`, 880x560): its editor sheet over the window, beside the
/// sidebar, over the detail it hid; `sheet=false`, the same fields opened in
/// the detail, nothing hidden.
fn mac_editor(sheet~ : Bool = true) -> Json {
  let detail = [
    line("text", "Height", [310, 72, 43, 16]),
    el("text-2", "text", [310, 108, 139, 96], fields={
      "text": "5–13 km, above the ground, Seen",
      "hidden": Json::boolean(sheet),
    }),
    el("text-4", "text", [310, 280, 540, 32], fields={
      "text": "Fine white threads or hooked strands, high and thin.",
      "hidden": Json::boolean(sheet),
    }),
    el("detail.delete", "button", [310, 424, 103, 24], fields={
      "label": "Delete Cloud",
    }),
    el("detail.edit", "button", [639, 424, 48, 24], fields={ "label": "Edit" }),
    el("detail.toggle", "button", [695, 424, 155, 24], fields={
      "label": "Mark as Not Seen",
    }),
  ]
  let form = [
    el("editor.title-field", "text_field", [270, 130, 375, 16], fields={
      "label": "Title",
    }),
    el("editor.note-field", "text_field", [273, 176, 372, 64], fields={
      "label": "Note",
    }),
    el("editor.cancel", "button", [515, 353, 66, 24], fields={
      "label": "Cancel",
    }),
    el("editor.save", "button", [589, 353, 66, 24], fields={
      "label": "Add",
      "prominent": true,
    }),
  ]
  capture(
    "editor",
    "editor",
    [
      el("sidebar", "sidebar", [0, 0, 280, 560]),
      el("toolbar", "toolbar", [0, 0, 880, 52]),
      ..detail,
      ..form,
    ],
    platform="macOS",
    host="macOS",
    size="880x560",
  )
}

///|
test "form_detail: a Mac's editor sheet over the window is no opened item; the same fields opened beside the sidebar are" {
  let list = capture("list", "list", [line("t", "Clouds", [16, 120, 90, 40])])
  assert_eq(barred([list, mac_editor()]), [])
  assert_eq(barred([list, mac_editor(sheet=false)]), [
    ("form_detail:editor", "review"),
  ])
}
