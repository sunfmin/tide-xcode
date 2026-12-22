///|
/// A design plan whose `## Reference` holds `lines`.
fn plan(lines : Array[String]) -> String {
  [
    "# Plan", "", "## Reference", "", ..lines, "", "## Sample content", "- Departs: things lines",
  ].join("\n")
}

///|
test "Reference::read: the kind named first, the departures, the readout's size" {
  let r = @review.Reference::read(
    plan([
      "Follows: a tool of one value (`tide-xcode help screens`): one readout is the screen, 84 pt bold tabular, a few things beside it.",
      "- Departs: the batches are under the readout on the iPhone.",
    ]),
  ).unwrap()
  assert_eq(r.kind, Tool)
  assert_eq(r.readout, Some(84.0))
  assert_eq(r.departures, [
    "departs: the batches are under the readout on the iphone.",
  ])
  // Grybai's: a reference, a form named after it in a departure.
  let r = @review.Reference::read(
    plan([
      "Follows: a reference (`tide-xcode help screens`, A reference), as a field guide.",
      "- Departs: the opened entry is a grouped form.",
    ]),
  ).unwrap()
  assert_eq(r.kind, Lookup)
  assert_eq(r.readout, None)
  // Taar's: the departure inside a paragraph.
  let r = @review.Reference::read(
    plan([
      "The first screen follows \"a reference\" of `help screens`, each row three things. Departure: the row's middle is the drawing.",
    ]),
  ).unwrap()
  assert_eq(r.departures, ["departure: the row's middle is the drawing."])
  // help screens' conversation, a kind of its own.
  assert_eq(
    @review.Reference::read(plan(["Follows: a conversation, as Messages."])).map(r => {
        r.kind
      },
    ),
    Some(Conversation),
  )
  // The kind named first wins over one named after it, longer or listed
  // before it in help screens.
  assert_eq(
    @review.Reference::read(
      plan([
        "Follows: a form of the ride, a log of them and a plan of a place beside it.",
      ]),
    ).map(r => r.kind),
    Some(Form),
  )
  assert_eq(
    @review.Reference::read(
      plan(["Follows: a log of rides, a plan of a place beside it."]),
    ).map(r => r.kind),
    Some(Log),
  )
  // A word that holds a kind's is not it; a plan naming none, or with no
  // Reference, follows none.
  assert_eq(
    @review.Reference::read(
      plan(["Messages' thread: a logo leads, a formal tone."]),
    ),
    None,
  )
  assert_eq(
    @review.Reference::read(
      "# Plan\n\n## Layout\n\nFollows: a log (`tide-xcode help screens`).",
    ),
    None,
  )
}

///|
/// A row of a list, `[x, y, width, height]` in points, holding a toggle.
fn rows(boxes : Array[(String, Array[Double])]) -> Array[Map[String, Json]] {
  let out = []
  for b in boxes {
    let (id, f) = b
    out.push({
      "id": Json::string(id),
      "role": "container",
      "frame": Json::array(f.map(n => Json::number(n))),
    })
    out.push({
      "id": Json::string("\{id}.check"),
      "role": "toggle",
      "label": "Mark as found",
      "frame": Json::array(
        [f[0] + 2.0, f[1] + 5.0, 10.0, 10.0].map(n => Json::number(n)),
      ),
    })
  }
  out
}

///|
/// A capture of `list/list-loaded`, its picture named.
fn loaded(
  elements : Array[Map[String, Json]],
  platform~ : String = "iOS",
  size~ : String = "100x80",
  text_size~ : String = "large",
) -> Json {
  guard capture(
      "list",
      "list-loaded",
      elements,
      platform~,
      host=if platform == "macOS" { "macOS" } else { "iOS" },
      size~,
      text_size~,
    )
    is Object(o) else {
    Json::null()
  }
  o["image"] = "list-loaded.png"
  Json::object(o)
}

///|
/// The keys of the `reference` findings on the captures, each read off its
/// picture, against the plan's Reference `followed`.
fn referenced(
  captures : Array[(Json, Bytes)],
  followed : String?,
) -> Array[String] raise {
  let e = evidence("r1", captures.map(c => c.0))
  let read = e.pictured().mapi((i, c) => c.read_off(captures[i].1))
  let e = e.read_off(read)
  @review.run(
    e.captures(),
    [],
    system(),
    reference?=followed.bind(@review.Reference::read),
  )
  .filter(f => f.finding().key().has_prefix("reference:"))
  .map(f => f.finding().key())
}

///|
/// Two rows of a list in a window 100 points wide (200 pixels): the first
/// carries four things (a check, three lines of words, a picture, a
/// chevron), the second holds four lines of words beside its check; a
/// separator a pixel thick under the first.
fn two_rows() -> Bytes {
  let ink = (40, 40, 40)
  let drawn = [
    // The first row, pixels 0 to 80: check, words, picture, chevron.
    ((4, 20, 8, 20), ink),
    ((30, 10, 30, 6), ink),
    ((30, 26, 30, 6), ink),
    ((30, 42, 30, 6), ink),
    ((100, 10, 40, 50), ink),
    ((180, 30, 6, 16), ink),
    ((0, 79, 200, 1), (200, 200, 200)),
    // The second, pixels 80 to 160: check and four lines.
    ((4, 100, 8, 20), ink),
    ((30, 86, 60, 6), ink),
    ((30, 100, 60, 6), ink),
    ((30, 114, 60, 6), ink),
    ((30, 128, 60, 6), ink),
  ]
  picture((255, 255, 255), drawn)
}

///|
test "reference: a row carrying four things, or holding four lines, warns for the kind the plan follows" {
  let list = loaded(
    rows([
      ("row-1", [0.0, 0.0, 100.0, 40.0]),
      ("row-2", [0.0, 40.0, 100.0, 40.0]),
    ]),
  )
  let followed = plan([
    "Follows: a reference (`tide-xcode help screens`): rows of a title, three lines at most.",
    "- Departs: the trailing picture is 64 pt, as it is one drawn outline.",
  ])
  assert_eq(referenced([(list, two_rows())], Some(followed)), [
    "reference:list/list-loaded#row-things", "reference:list/list-loaded#row-lines",
  ])
  // A departure naming the number is no finding.
  let departs = plan([
    "Follows: a reference.", "- Departs: its rows carry four things, the drawing among them.",
  ])
  assert_eq(referenced([(list, two_rows())], Some(departs)), [
    "reference:list/list-loaded#row-lines",
  ])
  // No Reference, or one naming no kind: nothing.
  assert_eq(referenced([(list, two_rows())], None), [])
  assert_eq(
    referenced([(list, two_rows())], Some(plan(["Messages' thread."]))),
    [],
  )
  // At an accessibility size, or in another state, not measured.
  assert_eq(
    referenced(
      [
        (
          loaded(
            rows([
              ("row-1", [0.0, 0.0, 100.0, 40.0]),
              ("row-2", [0.0, 40.0, 100.0, 40.0]),
            ]),
            text_size="accessibility3",
          ),
          two_rows(),
        ),
      ],
      Some(followed),
    ),
    [],
  )
}

///|
/// A reference's rows in a window 100 points by 60 (200 pixels by 120):
/// each a title, its code drawn trailing as round marks 6 pt apart, and a
/// chevron. The window's foot cuts the second row at its marks' tops, where
/// the rounding leaves them more than a thing's gap apart.
fn coded_rows() -> Bytes {
  let ink = (40, 40, 40)
  let drawn = [((10, 30, 12, 20), ink), ((180, 30, 6, 16), ink)]
  for x in [50, 76, 102, 128] {
    drawn.push(((x, 34, 14, 12), ink))
  }
  drawn.push(((10, 110, 12, 10), ink))
  drawn.push(((180, 112, 6, 8), ink))
  for x in [55, 81, 107, 133] {
    drawn.push(((x, 116, 4, 4), ink))
  }
  picture((255, 255, 255), drawn, h=120)
}

///|
test "reference: a drawing of several marks counts one thing, and a row the window's edge cuts is not measured" {
  let list = loaded(
    rows([
      ("row-1", [0.0, 0.0, 100.0, 40.0]),
      ("row-2", [0.0, 40.0, 100.0, 40.0]),
    ]),
    size="100x60",
  )
  assert_eq(
    referenced([(list, coded_rows())], Some(plan(["Follows: a reference."]))),
    [],
  )
}

///|
/// The message of the `row-things` finding on two rows of a list in a
/// window 100 points wide (200 pixels), `drawn` the ink of the first; none
/// where it raises none.
fn things_said(drawn : Array[(Int32, Int32, Int32, Int32)]) -> String? raise {
  let list = loaded(
    rows([
      ("row-1", [0.0, 0.0, 100.0, 40.0]),
      ("row-2", [0.0, 40.0, 100.0, 40.0]),
    ]),
  )
  let e = evidence("r1", [list])
  let bitmap = picture((255, 255, 255), drawn.map(d => (d, (40, 40, 40))))
  @review.run(
    e.read_off(e.pictured().map(c => c.read_off(bitmap))).captures(),
    [],
    system(),
    reference?=@review.Reference::read(plan(["Follows: a log."])),
  )
  .map(f => f.finding())
  .iter()
  .find_first(f => f.key() == "reference:list/list-loaded#row-things")
  .map(f => f.message())
}

///|
test "reference: a value whose last figure is a narrow 1 in a full figure's width counts one thing with its unit" {
  // Potz's `2.81 m` at 17 pt: figures 12 pt tall, the 1 drawn 4 wide, the m
  // 9.5 tall on the same line 9 pt after it; a name before, a chevron after.
  let name = (4, 28, 40, 24)
  let eight = (76, 28, 18, 24)
  let one = (100, 28, 8, 24)
  let chevron = (178, 28, 14, 24)
  assert_eq(things_said([name, eight, one, (125, 33, 24, 19), chevron]), None)
  // A unit whose foot hangs under the line, as a g's.
  assert_eq(things_said([name, eight, one, (125, 33, 16, 26), chevron]), None)
  // Type twice as large: the 1 and its unit 18 pt apart.
  assert_eq(
    things_said([
      (4, 16, 20, 48),
      (60, 16, 16, 48),
      (111, 26, 40, 38),
      (184, 28, 14, 24),
    ]),
    None,
  )
}

///|
test "reference: a symbol, a title, a value and a chevron are four things, the message saying where each stands" {
  // The symbol, taller than the title's letters above and below, stands 11.5
  // pt before it, as near as a large 1 to its unit.
  let symbol = (4, 24, 32, 32)
  let title = (58, 28, 22, 24)
  let one = (110, 28, 8, 24)
  let unit = (135, 33, 24, 19)
  let chevron = (186, 28, 8, 24)
  guard things_said([symbol, title, one, unit, chevron]) is Some(said) else {
    fail("no row-things")
  }
  assert_true(
    said.has_prefix(
      "a row carries 4 things (`row-1`, at 2 to 18, 29 to 40, 55 to 79.5, 93 to 97 pt from the window's left edge), where a row of a log carries 3 at most",
    ),
    msg=said,
  )
}

///|
test "reference: a row alone, or a container not stacked on another, is no row" {
  let lone = loaded(rows([("card", [0.0, 0.0, 100.0, 40.0])]))
  assert_eq(
    referenced([(lone, two_rows())], Some(plan(["Follows: a reference."]))),
    [],
  )
}

///|
/// A plot of a place in a regular-width iPad's window, its marks to `foot`.
fn place(
  foot : Double,
  platform~ : String = "iPadOS",
  text_size~ : String = "large",
) -> Json {
  loaded(
    [
      {
        "id": "bed",
        "role": "button",
        "label": "Kale by the gate",
        "frame": Json::array(
          [58.0, 154.0, 916.0, foot - 154.0].map(n => Json::number(n)),
        ),
      },
    ],
    platform~,
    size="1032x1376",
    text_size~,
  )
}

///|
test "reference: a plan of a place leaving a wide window bare under its marks warns" {
  let white = picture((255, 255, 255), [])
  let followed = plan([
    "Follows: a plan of a place (`tide-xcode help screens`): the place fills the screen.",
    "- Departs: the beds are drawn as a grid of plots.",
  ])
  // Shamba's: marks to 845 of 1376, 39% bare under them.
  assert_eq(referenced([(place(845.0), white)], Some(followed)), [
    "reference:list/list-loaded#bare",
  ])
  // No grid of cells: the place is told to be drawn to the edges.
  let fixes = bare_fixes(place(845.0), followed)
  assert_eq(fixes.length(), 1)
  assert_true(
    fixes[0].has_prefix("draw the place to the window's edges"),
    msg=fixes[0],
  )
  // Down to the window's foot: none.
  assert_eq(referenced([(place(1300.0), white)], Some(followed)), [])
  // A departure naming the iPad's window, or a kind whose content keeps
  // its size, a reference's: none.
  let departs = plan([
    "Follows: a plan of a place.", "- Departs on the iPad: the plots keep the phone's size.",
  ])
  assert_eq(referenced([(place(845.0), white)], Some(departs)), [])
  assert_eq(
    referenced([(place(845.0), white)], Some(plan(["Follows: a reference."]))),
    [],
  )
  // On an iPhone, not judged.
  assert_eq(
    referenced([(place(845.0, platform="iOS"), white)], Some(followed)),
    [],
  )
}

///|
/// The messages of the bare findings on a plan of a place in the Mac's
/// window, 1200 by 860, one mark on it, `wide` points from the leading edge
/// and its foot at `foot`: `drawn` painted in `color` on the ground `window`,
/// each `(x, y, width, height)` in points.
fn planned(
  drawn : Array[(Int32, Int32, Int32, Int32)],
  color : (Int32, Int32, Int32),
  window~ : (Int32, Int32, Int32) = (255, 255, 255),
  appearance~ : String = "light",
  foot~ : Double = 300.0,
  wide~ : Double = 600.0,
  right_to_left~ : Bool = false,
  kind~ : String = "a plan of a place",
) -> Array[String] raise {
  let x = if right_to_left { 1200.0 - wide } else { 0.0 }
  let mark : Map[String, Json] = {
    "id": "pitch",
    "role": "button",
    "label": "Last Rope",
    "frame": Json::array([x, foot - 32.0, wide, 32.0].map(n => Json::number(n))),
  }
  guard loaded([mark], platform="macOS", size="1200x860") is Object(o) &&
    o["variant"] is Object(variant) else {
    fail("no capture")
  }
  variant["appearance"] = Json::string(appearance)
  o["right_to_left"] = Json::boolean(right_to_left)
  // The picture at a pixel for four points.
  let bitmap = picture(
    window,
    drawn.map(d => ((d.0 / 4, d.1 / 4, d.2 / 4, d.3 / 4), color)),
    w=300,
    h=215,
  )
  let e = evidence("r1", [Json::object(o)])
  @review.run(
    e.read_off(e.pictured().map(c => c.read_off(bitmap))).captures(),
    [],
    system(),
    reference?=@review.Reference::read(plan(["Follows: \{kind}."])),
  )
  .map(f => f.finding())
  .filter(f => f.key() == "reference:list/list-loaded#bare")
  .map(f => f.message())
}

///|
test "reference: a place's plain ground drawn to the window's edges is not bare, whatever its marks leave" {
  // Pozu's: rock under the title bar to the window's foot, its marks far
  // from the foot and the trailing edge.
  let whole = [(0, 108, 1200, 752)]
  let rock = (228, 222, 210)
  assert_eq(planned(whole, rock).length(), 0)
  assert_eq(planned(whole, rock, right_to_left=true).length(), 0)
  // In dark, the rock near the window's own grey.
  assert_eq(
    planned(whole, (56, 52, 47), window=(30, 30, 30), appearance="dark").length(),
    0,
  )
  // Under the bar too, no pixel left of the window's own.
  assert_eq(planned([(0, 0, 1200, 860)], rock).length(), 0)
  // A log's ground is no content: its rows take the window or do not.
  assert_eq(planned(whole, rock, kind="a log").length(), 1)
}

///|
test "reference: a plan drawn in part of the window leaves the window's own ground bare" {
  let rock = (228, 222, 210)
  let said = (drawn, right_to_left) => planned(drawn, rock, right_to_left~)
  let share = (found : Array[String]) => {
    found.map(m => m.has_prefix("the content leaves 35% of the 1200x860 window"))
  }
  // 301 of 860 points under it; 420 of 1200 beside it, on either side.
  assert_eq(share(said([(0, 108, 1200, 452)], false)), [true])
  assert_eq(share(said([(0, 0, 780, 860)], false)), [true])
  assert_eq(share(said([(420, 0, 780, 860)], true)), [true])
  // In dark, where the design system's base is black, the Mac's own grey.
  assert_eq(
    planned([], rock, window=(30, 30, 30), appearance="dark").length(),
    1,
  )
  // A rule across the bare ground does not fill it.
  assert_eq(said([(0, 840, 1200, 4)], false).length(), 1)
  // A mark that reaches one edge leaves no line past it, and hides nothing
  // of what is bare at the other.
  assert_eq(planned([], rock, wide=1200.0).length(), 1)
  assert_eq(planned([], rock, foot=860.0).length(), 1)
}

///|
test "a picture's grounds are read only of a wide window on the first screen holding content, at the base text size" {
  let white = picture((255, 255, 255), [])
  let read = (json : Json) => {
    let c = evidence("r1", [json]).captures()[0]
    c.read_off(white) != c
  }
  assert_true(read(place(845.0)))
  assert_false(read(place(845.0, platform="iOS")))
  assert_false(read(place(845.0, text_size="accessibility3")))
}

///|
test "reference: the share left bare is written over the limit the message names" {
  let said = (foot : Double) => planned([], (0, 0, 0), foot~, wide=900.0)
  // 25.1% under the mark, beside 25%: over the limit, so never `25%`.
  guard said(644.0) is [over] else { fail("no bare") }
  assert_true(
    over.has_prefix(
      "the content leaves 26% of the 1200x860 window of macOS bare below or beside it, more than the 25% a plan of a place may",
    ),
    msg=over,
  )
  // A quarter is within it.
  assert_eq(said(645.0), [])
}

///|
/// A readout whose figures are `tall` pixels tall, in a window 100 points
/// wide.
fn figures(tall : Int32) -> Bytes {
  picture((255, 255, 255), [
    ((40, 20, 30, tall), (30, 30, 30)),
    ((80, 20, 30, tall), (30, 30, 30)),
  ])
}

///|
/// A capture of the readout of a tool of one value, its host reading its
/// type as `points`: 17 is the body a label set by `.accessibilityLabel` is
/// said in, whatever the view draws.
fn readout(
  platform~ : String = "iOS",
  text~ : String = "3:20",
  points~ : Double = 17.0,
  largest~ : Double = points,
) -> Json {
  loaded(
    [
      {
        "id": "batch.readout",
        "role": "text",
        "text": Json::string(text),
        "points": Json::number(points),
        "largest": Json::number(largest),
        "frame": Json::array([0.0, 0.0, 100.0, 80.0].map(n => Json::number(n))),
      },
    ],
    platform~,
  )
}

///|
test "reference: a tool of one value's readout off the plan's size, or keeping the iPhone's in a wide window, warns" {
  let followed = plan([
    "Follows: a tool of one value: one readout is the screen, 84 pt bold tabular.",
    "- Departs: the batches are under the readout on the iPhone.",
  ])
  // Figures 59 pt tall: 84 pt type, the plan's; on the Mac the same.
  let phone = (readout(), figures(118))
  assert_eq(referenced([phone], Some(followed)), [])
  assert_eq(
    referenced(
      [phone, (readout(platform="macOS"), figures(118))],
      Some(followed),
    ),
    ["reference:list/list-loaded#readout-wide"],
  )
  // Larger on the Mac, 70 pt: none.
  assert_eq(
    referenced(
      [phone, (readout(platform="macOS"), figures(140))],
      Some(followed),
    ),
    [],
  )
  // Figures 35 pt tall, about 50 pt type: off the plan's 84.
  assert_eq(referenced([(readout(), figures(70))], Some(followed)), [
    "reference:list/list-loaded#readout",
  ])
  // Figures 8 pt tall, about 11 pt type: outside the kind's 28 to 100.
  let unsized = plan(["Follows: a tool of one value."])
  assert_eq(referenced([(readout(), figures(16))], Some(unsized)), [
    "reference:list/list-loaded#readout",
  ])
  // A departure naming the readout's size: none.
  let departs = plan([
    "Follows: a tool of one value, 84 pt.", "- Departs: the readout is sized 40 pt, as it sits beside the list.",
  ])
  assert_eq(referenced([(readout(), figures(16))], Some(departs)), [])
}

///|
test "reference: a readout's size is the points its host read, whatever its digits' height, where its figures can be of them" {
  let followed = plan(["Follows: a tool of one value: a readout of 64 pt."])
  let found = (text : String, points : Double, tall : Int32) => {
    referenced([(readout(text~, points~), figures(tall))], Some(followed))
  }
  let off = ["reference:list/list-loaded#readout"]
  // Neer's, 64 pt: Latin figures 45 pt tall, Arabic-Indic ones 50.
  assert_eq(found("12:40", 64.0, 90), [])
  assert_eq(found("١٢:٤٠", 64.0, 100), [])
  // Drawn at 84 pt, where the plan takes 64: found in both.
  assert_eq(found("12:40", 84.0, 118), off)
  assert_eq(found("١٢:٤٠", 84.0, 131), off)
  // Points its figures cannot be of: read off the figures. A label's 17 pt
  // over figures of 64 pt type, and 64 pt said of type drawn at 50.
  assert_eq(found("12:40", 17.0, 90), [])
  assert_eq(found("12:40", 64.0, 70), off)
  // Joined with a line of 15 pt, it is of its largest text's.
  let joined = readout(text="١٢:٤٠, باقی", points=15.0, largest=64.0)
  assert_eq(referenced([(joined, figures(100))], Some(followed)), [])
}

///|
/// A `Fit` grid of `rows` rows of four cells 241 by 253 points, 12 apart,
/// from 154 down a regular-width iPad's window: Aptieka's kit.
/// `bottom_up` lists the rows from the last up, as a capture may.
fn grid(rows : Int32, bottom_up~ : Bool = false) -> Json {
  let cells = []
  for r in 0..<rows {
    for c in 0..<4 {
      let x = 16.0 + c.to_double() * 253.0
      let y = 154.0 + r.to_double() * 265.0
      cells.push({
        "id": Json::string("item-\{r * 4 + c}"),
        "role": "button",
        "label": "Plasters",
        "frame": Json::array([x, y, 241.0, 253.0].map(n => Json::number(n))),
      })
    }
  }
  if bottom_up {
    cells.rev_in_place()
  }
  loaded(cells, platform="iPadOS", size="1032x1376")
}

///|
/// The fixes of the bare findings on `capture`, read off a white picture,
/// against the plan's Reference `followed`.
fn bare_fixes(capture : Json, followed : String) -> Array[String] raise {
  let e = evidence("r1", [capture])
  let read = e.pictured().map(c => c.read_off(picture((255, 255, 255), [])))
  @review.run(
    e.read_off(read).captures(),
    [],
    system(),
    reference?=@review.Reference::read(followed),
  )
  .map(f => f.finding())
  .filter(f => f.key() == "reference:list/list-loaded#bare")
  .map(f => f.fix())
}

///|
test "reference: a Fit grid's remainder under its last row, less than a row, is not bare" {
  let white = picture((255, 255, 255), [])
  let followed = plan(["Follows: a collection (`tide-xcode help screens`)."])
  // Aptieka's v1: three rows to 937 of 1376, 32% under them, less than a
  // row's 265 pt: what `Fit` leaves at a whole number of columns.
  assert_eq(referenced([(grid(3), white)], Some(followed)), [])
  // Its rows listed from the last up: the last row is still the lowest.
  assert_eq(referenced([(grid(3, bottom_up=true), white)], Some(followed)), [])
  // Two rows to 672: more than a row bare, a grid at its `most`.
  let fixes = bare_fixes(grid(2), followed)
  assert_eq(fixes.length(), 1)
  assert_true(!fixes[0].contains("Fit"))
  assert_true(fixes[0].contains("Layout"))
}
