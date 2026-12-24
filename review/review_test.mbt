///|
/// A design system for iOS in English and Chinese, light and dark, at the
/// default and one accessibility text size.
fn system() -> @tokens.DesignSystem raise {
  @tokens.read({
    "kind": "tide-xcode.design-system",
    "version": 1,
    "platforms": ["iOS"],
    "variants": {
      "locales": ["en", "zh-Hans"],
      "appearances": ["light", "dark"],
      "text_sizes": ["large", "accessibility3"],
    },
    "colors": {
      "text.primary": { "light": "#1C1C1E", "dark": "#F2F2F7" },
      "text.faint": { "light": "#8E8E93", "dark": "#8E8E93" },
      "surface.base": { "light": "#FFFFFF", "dark": "#000000" },
    },
    "spacing": { "xs": 4, "s": 8, "m": 16, "l": 24 },
    "controls": { "minimum_target": 44 },
  })
}

///|
/// A text element set in tokens, 17 pt regular.
fn text(id : String, label~ : String = "Hello") -> Map[String, Json] {
  {
    "id": Json::string(id),
    "role": "text",
    "text": Json::string(label),
    "label": Json::string(label),
    "points": 17,
    "foreground": "#1C1C1E",
    "background": "#FFFFFF",
  }
}

///|
/// A labelled 44 by 44 pt button, the screen's prominent action.
fn button(id : String) -> Map[String, Json] {
  {
    "id": Json::string(id),
    "role": "button",
    "label": "Sign in",
    "frame": [16, 700, 44, 44],
    "prominent": true,
  }
}

///|
/// One capture of `screen`/`state` in a variant, its elements `elements`.
fn capture(
  screen : String,
  state : String,
  elements : Array[Map[String, Json]],
  appearance~ : String = "light",
  locale~ : String = "en",
  text_size~ : String = "large",
  platform~ : String = "iOS",
  host~ : String = "iOS",
  digest~ : String = "d1",
  size~ : String = "390x844",
  right_to_left~ : Bool = false,
  below? : Double,
) -> Json {
  let o : Map[String, Json] = {
    "host": Json::string(host),
    "screen": Json::string(screen),
    "state": Json::string(state),
    "variant": {
      "platform": Json::string(platform),
      "size": Json::string(size),
      "appearance": Json::string(appearance),
      "locale": Json::string(locale),
      "text_size": Json::string(text_size),
    },
    "digest": Json::string(digest),
    "elements": Json::array(elements.map(Json::object)),
  }
  if right_to_left {
    o["right_to_left"] = true
  }
  if below is Some(below) {
    o["beyond"] = { "above": 0, "below": Json::number(below) }
  }
  Json::object(o)
}

///|
/// `screen`/`state` in the four variants that cover the design system:
/// light, dark, Chinese and an accessibility text size, each once.
fn covered(
  screen : String,
  state : String,
  elements : Array[Map[String, Json]],
  digest~ : String = "d1",
) -> Array[Json] {
  [
    capture(screen, state, elements, digest~),
    capture(
      screen,
      state,
      elements.map(e => {
        let e = e.copy()
        if e.contains("foreground") {
          e["foreground"] = "#F2F2F7"
          e["background"] = "#000000"
        }
        e
      }),
      appearance="dark",
      digest~,
    ),
    capture(screen, state, elements, locale="zh-Hans", digest~),
    capture(
      screen,
      state,
      elements.map(e => {
        let e = e.copy()
        if e.get("points") is Some(Number(p, ..)) {
          e["points"] = Json::number(p * 2.0)
        }
        e
      }),
      text_size="accessibility3",
      digest~,
    ),
  ]
}

///|
fn evidence(
  revision : String,
  captures : Array[Json],
) -> @review.Evidence raise {
  @review.Evidence::read(
    {
      "kind": "tide-xcode.evidence",
      "version": 1,
      "revision": Json::string(revision),
      "captures": Json::array(captures),
    },
    "the evidence",
  )
}

///|
/// The keys of what the rules find in `captures`, all in scope, each with
/// its severity.
fn found(
  captures : Array[Json],
  plan? : String,
) -> Array[(String, String)] raise {
  let e = evidence("r1", captures)
  @review.run(
    e.captures(),
    e.captures().map(c => c.id()),
    system(),
    reference?=plan.bind(@review.Reference::read),
  ).map(f => {
    let finding = f.finding()
    guard ToJson::to_json(finding.severity()) is String(s) else { ("", "") }
    (finding.key(), s)
  })
}

///|
test "evidence on every rule finds nothing" {
  assert_eq(
    found(covered("SignIn", "empty", [text("title"), button("submit")])),
    [],
  )
}

///|
test "contrast: faint body text is an error; large, disabled or hidden text is not" {
  // #8E8E93 on #FFFFFF: luminance 0.2705, (1.05) / (0.3205) = 3.27:1.
  let faint = text("hint")
  faint["foreground"] = "#8E8E93"
  assert_eq(
    found([capture("S", "s", [faint])]).filter(f => f.0.has_prefix("contrast")),
    [("contrast:S/s#hint", "error")],
  )
  let large = faint.copy()
  large["points"] = 20
  let bold = faint.copy()
  bold["weight"] = "bold"
  let disabled = faint.copy()
  disabled["enabled"] = false
  let hidden = faint.copy()
  hidden["hidden"] = true
  for e in [large, bold, disabled, hidden] {
    assert_eq(
      found([capture("S", "s", [e])]).filter(f => f.0.has_prefix("contrast")),
      [],
    )
  }
}

///|
test "accessibility: a control with no label is an error, an undescribed image a warning" {
  let unnamed = button("close")
  unnamed.remove("label")
  let image : Map[String, Json] = { "id": "hero", "role": "image" }
  let decorative : Map[String, Json] = {
    "id": "flourish",
    "role": "image",
    "hidden": true,
  }
  let hidden = button("ghost")
  hidden.remove("label")
  hidden["hidden"] = true
  let keys = found([capture("S", "s", [unnamed, image, decorative, hidden])])
  assert_eq(keys.filter(k => !k.0.has_prefix("coverage")), [
    ("label:S/s#close", "error"),
    ("image_label:S/s#hero", "warning"),
  ])
}

///|
test "localization: text the locale lacks is an error; verbatim or same-reading text is not" {
  let missing = text("title", label="Sign in")
  missing["localized"] = false
  missing["foreground"] = "#F2F2F7"
  missing["background"] = "#000000"
  let name = text("user", label="Felix")
  name["localized"] = false
  name["verbatim"] = true
  let ok = text("ok", label="OK")
  let keys = found(
    covered("S", "s", [ok, name]) +
    [
      capture(
        "S",
        "s",
        [missing],
        locale="zh-Hans",
        digest="d2",
        appearance="dark",
      ),
    ],
  )
  assert_eq(keys, [("localized:S/s#title", "error")])
}

///|
test "a progress's message is judged as text is, and it needs no name or target as a control does" {
  let waiting = text("loading", label="Loading")
  waiting["role"] = "progress"
  waiting["frame"] = [100, 400, 80, 30]
  waiting["localized"] = false
  waiting["foreground"] = "#8E8E93"
  let bare : Map[String, Json] = {
    "id": "spinner",
    "role": "progress",
    "frame": [100, 500, 20, 20],
  }
  assert_eq(
    found([capture("S", "s", [waiting, bare])]).filter(f => {
      !f.0.has_prefix("coverage")
    }),
    [("contrast:S/s#loading", "error"), ("localized:S/s#loading", "error")],
  )
}

///|
test "truncated: a Mac window's title ended in an ellipsis is let go where the content says it whole; elsewhere its fix is a title's" {
  let name = "The old lighthouse of Cabo Vilán, the stone tower of 1854"
  let framed = (e : Map[String, Json], y : Double) => {
    e["frame"] = [16, Json::number(y), 231, 74]
    e
  }
  let title = (words : String, cut : String?) => {
    let e = text("navigation-title", label=words)
    e["frame"] = [284, 0, 592, 52]
    e["truncated"] = true
    if cut is Some(edge) {
      e["cut"] = Json::string(edge)
    }
    e
  }
  // The starter's row: a button whose label joins the name and its state.
  let row = (y : Double) => {
    let e = text("item-long", label="\{name}, Unlit")
    e["role"] = "button"
    e.remove("text")
    framed(e, y)
  }
  let marked = (e : Map[String, Json], mark : String) => {
    e[mark] = true
    e
  }
  let warned = (title : Map[String, Json], content : Array[Map[String, Json]]) => {
    let shot = capture(
      "list",
      "list-long",
      [title, ..content],
      platform="macOS",
      host="macOS",
      size="880x560",
    )
    @review.run(evidence("r1", [shot]).captures(), [], system())
    .map(f => f.finding())
    .filter(f => f.key() == "truncated:list/list-long#navigation-title")
    .map(f => (f.message, f.fix))
  }
  let ended = [
    (
      "`navigation-title`, the window's title, is longer than its bar has room for: macOS ends it in an ellipsis, and nothing else here says it whole",
      "say the name whole in its row, or title the window in fewer words of the app's own and say the name whole in the content, as a heading; or explain why it may stay (the rule: `tide-xcode help rules-reading`, `truncated`)",
    ),
  ]
  // Whole in its row, in a text, or after the en space Nastaliq is given.
  assert_eq(warned(title(name, None), [row(258)]), [])
  assert_eq(
    warned(title(name, None), [framed(text("name", label=name), 258)]),
    [],
  )
  assert_eq(warned(title("\u{2002}\{name}", None), [row(258)]), [])
  // Nowhere else, or nowhere whole: cut itself, hidden, under a drawing or
  // a control, half under the bar or past the window's foot, or typed in a
  // field of one line, which scrolls.
  let under = row(258)
  under["under"] = [{ "words": Json::string(name), "over": "Add" }]
  let field = framed(text("name", label=name), 258)
  field["role"] = "text_field"
  for
    content in [
      [],
      [framed(text("other", label="The old lighthouse"), 258)],
      [marked(row(258), "truncated")],
      [marked(row(258), "hidden")],
      [marked(row(258), "covered")],
      [under],
      [row(20)],
      [row(520)],
      [field],
    ] {
    assert_eq(warned(title(name, None), content), ended)
  }
  assert_eq(warned(title(name, None), [marked(field, "multiline")]), [])
  // Cut at an edge, its letters are lost in the title itself: a row that
  // says it whole changes nothing.
  for edge in ["top", "bottom", "left", "right"] {
    let cut = warned(title(name, Some(edge)), [])
    assert_eq(cut.length(), 1)
    assert_eq(warned(title(name, Some(edge)), [row(258)]), cut)
  }
}

///|
test "text scaling: text the same size at an accessibility size, or cut off, is a warning" {
  let fixed = text("title")
  let cut = text("caption", label="Cut off")
  cut["truncated"] = true
  let captures = covered("S", "s", [fixed])
  // The accessibility capture keeps 17 pt: it does not scale.
  // A menu picker whose drawn value is cut, named whole, is one too.
  let picker : Map[String, Json] = {
    "id": "repeats",
    "role": "picker",
    "label": "Repeats, Every 3 months",
    "frame": [200, 455, 156, 62],
    "truncated": true,
  }
  captures[3] = capture(
    "S",
    "s",
    [fixed, cut, picker],
    text_size="accessibility3",
  )
  assert_eq(found(captures), [
    ("truncated:S/s#caption", "warning"),
    ("truncated:S/s#repeats", "warning"),
    ("text_scaling:S/s#title", "warning"),
  ])
}

///|
test "truncated: a word broken inside is keyed apart from a cut of the same element" {
  // A thread's row: its name broken inside a word ("İsm-/ayılova"), its
  // preview held to two lines by its line limit, no cut.
  let row = button("item-6")
  row["broken"] = true
  // A row both cut and broken, each a finding of its own.
  let both = button("item-7")
  both["truncated"] = true
  both["broken"] = true
  assert_eq(
    found(covered("S", "s", [row, both])).filter(f => {
      f.0.has_prefix("truncated")
    }),
    [
      ("truncated:S/s#item-6:broken", "warning"),
      ("truncated:S/s#item-7", "warning"),
      ("truncated:S/s#item-7:broken", "warning"),
    ],
  )
}

///|
test "truncated: words a clipped room cuts are a warning naming its edge; whole inside it, or scrolled, none" {
  // Hinaki's river beside an iPad's inspector, a room 592 pt wide: the
  // trap's words run 40 pt past its trailing edge.
  let words = text("detail#pipe", label="The black pipe trap")
  words["frame"] = [452, 300, 180, 22]
  words["truncated"] = true
  words["cut"] = "right"
  let warned = (captures : Array[Json]) => {
    let e = evidence("r1", captures)
    @review.run(e.captures(), [], system())
    .map(f => f.finding())
    .filter(f => f.key().has_prefix("truncated"))
    .map(f => (f.key(), f.message()))
  }
  assert_eq(warned([capture("detail", "detail", [words], size="1032x1376")]), [
    (
      "truncated:detail/detail#detail#pipe", "`detail#pipe` runs past the trailing edge of the view that clips it: its words there are cut off",
    ),
  ])
  // Right to left, the right edge is the leading one.
  assert_eq(
    warned([capture("detail", "detail", [words], right_to_left=true)]).map(f => {
      f.1
    }),
    [
      "`detail#pipe` runs past the leading edge of the view that clips it: its words there are cut off",
    ],
  )
  // A Mac window's title taller than its bar's line: no layout of the
  // app's moves it.
  let title = text(
    "navigation-title",
    label="နိုင်ငံကူးလက်မှတ်",
  )
  title["truncated"] = true
  title["cut"] = "bottom"
  assert_eq(
    warned([
      capture(
        "detail",
        "detail",
        [title],
        platform="macOS",
        host="macOS",
        size="880x560",
      ),
    ]).map(f => f.1),
    [
      "`navigation-title`, the window's title, is taller than the line macOS gives it: its letters are cut off at the bottom",
    ],
  )
  // An iPhone's is cut by no line of macOS's: the general words name it.
  assert_eq(warned([capture("detail", "detail", [title])]).map(f => f.1), [
    "`navigation-title` runs past the bottom edge of the view that clips it: its words there are cut off",
  ])
  // One whose first letter has a stroke past its line's end.
  let stroke = text("navigation-title", label="گیا کام")
  stroke["truncated"] = true
  stroke["cut"] = "right"
  assert_eq(
    warned([
      capture(
        "detail",
        "detail",
        [stroke],
        platform="macOS",
        host="macOS",
        size="880x560",
        right_to_left=true,
      ),
    ]).map(f => f.1),
    [
      "`navigation-title`, the window's title, has a stroke past the leading end of the line macOS clips it to: the stroke is cut off, and the letter may read as another",
    ],
  )
  // The same words whole inside it, a row scrolled under a bar and a page
  // of a sideways row past the window's edge: its host marks none cut.
  let whole = text("detail#pipe", label="The black pipe trap")
  whole["frame"] = [372, 300, 180, 22]
  let row = text("item-9", label="Row 9 of the list")
  row["frame"] = [16, 60, 300, 44]
  let page = text("page-2", label="Page 2 of the row")
  page["frame"] = [300, 400, 160, 22]
  assert_eq(warned([capture("detail", "detail", [whole, row, page])]), [])
}

///|
test "covered: words more than half under an opaque drawing are a warning, whatever else they pass" {
  // A loading message its picture is drawn over, its host telling no color.
  let loading = text("garden.loading", label="Loading your garden…")
  loading["role"] = "progress"
  loading["covered"] = true
  loading.remove("foreground")
  let captures = [capture("S", "s", [loading, text("title")])]
  assert_eq(found(captures).filter(f => !f.0.has_prefix("coverage")), [
    ("covered:S/s#garden.loading", "warning"),
  ])
  // Under a sheet, no rule judges it.
  loading["hidden"] = true
  assert_eq(
    found([capture("S", "s", [loading])]).filter(f => {
      !f.0.has_prefix("coverage")
    }),
    [],
  )
}

///|
test "covered: a line partly under a button is a warning naming both, keyed apart from words hidden whole" {
  // A part's late line, its foot under the button below it; and a text no
  // element has, told on the button.
  let part = text("part-brake", label="Kammrad, 3 Daag to laat")
  part["covered"] = true
  part["under"] = [
    {
      "words": "3 Daag to laat",
      "over": "Kammen wassen",
      "element": "mill.tend-next",
    },
  ]
  let next = button("mill.tend-next")
  next["under"] = [{ "words": "Due", "over": "Kammen wassen" }]
  let e = evidence("r1", [capture("S", "s", [part, next, text("clear")])])
  // A capture written out keeps it, and says nothing of a text under none.
  guard ToJson::to_json(e.captures()[0])
    is { "elements": [Object(partly), _, Object(clear)], .. } else {
    fail("not a capture of three elements")
  }
  assert_eq(partly.get("under"), part.get("under"))
  assert_false(clear.contains("under"))
  assert_eq(
    @review.run(e.captures(), [], system())
    .map(f => f.finding())
    .filter(f => f.key().has_prefix("covered"))
    .map(f => (f.key(), f.message())),
    [
      (
        "covered:S/s#part-brake", "words are hidden in `part-brake`: something opaque is drawn over more than half of a text there",
      ),
      (
        "covered:S/s#part-brake:under", "a control hides part of a line of text: \"3 Daag to laat\" of `part-brake` under `mill.tend-next` (\"Kammen wassen\")",
      ),
      (
        "covered:S/s#mill.tend-next:under", "a control hides part of a line of text: \"Due\" under `mill.tend-next` (\"Kammen wassen\")",
      ),
    ],
  )
}

///|
test "overlap: positioned labels drawn over each other at accessibility3 are a warning naming both, with no reviewer" {
  // A wheel's note names, one element joining them, crowd each other; and a
  // name of its own drawn over another element's.
  let wheel = button("detail.octave")
  wheel["overlaps"] = [
    { "words": "Sa", "over": "Re(k)", "element": "detail.octave" },
  ]
  let pa = text("pa", label="Pa")
  pa["overlaps"] = [{ "words": "Pa", "over": "Ma(t)", "element": "ma" }]
  let captures = [
    capture("detail", "walk-ascent", [button("detail.octave"), text("pa")]),
    capture(
      "detail",
      "walk-ascent",
      [wheel, pa, text("ma", label="Ma(t)")],
      text_size="accessibility3",
    ),
  ]
  let e = evidence("r1", captures)
  let warned = @review.run(e.captures(), [], system())
    .map(f => f.finding())
    .filter(f => f.key().has_prefix("overlap"))
  assert_eq(
    warned.map(f => {
      guard ToJson::to_json(f.severity()) is String(s) else { ("", "") }
      (f.key(), s)
    }),
    [
      ("overlap:detail/walk-ascent#detail.octave", "warning"),
      ("overlap:detail/walk-ascent#pa", "warning"),
    ],
  )
  assert_eq(warned.map(f => f.message()), [
    "texts are drawn over each other in `detail.octave`: \"Sa\" over \"Re(k)\"",
    "texts are drawn over each other in `pa`: \"Pa\" over `ma`'s \"Ma(t)\"",
  ])
}

///|
/// The `past_edge` findings of `captures`: each key and message.
fn past_edge(captures : Array[Json]) -> Array[(String, String)] raise {
  @review.run(evidence("r1", captures).captures(), [], system())
  .map(f => f.finding())
  .filter(f => f.key().has_prefix("past_edge"))
  .map(f => (f.key(), f.message()))
}

///|
/// `capture` with `fields` of its own set in it.
fn laid_out(capture : Json, fields : Map[String, Json]) -> Json raise {
  guard capture is Object(o) else { fail("no capture") }
  for key, value in fields {
    o[key] = value
  }
  Json::object(o)
}

///|
/// An element of `id` and `role` framed `frame`.
fn framed(
  id : String,
  frame : Array[Double],
  role~ : String = "button",
) -> Map[String, Json] {
  let e = button(id)
  e["role"] = Json::string(role)
  e["frame"] = ToJson::to_json(frame)
  e
}

///|
test "past_edge: a button and a picture wider than the window are warnings naming the element, its trailing edge and the window's width" {
  let wide = [
    framed("pot.tins", [0, 180, 488, 330], role="image"),
    framed("pot-supper", [16, 520, 456, 160]),
    framed("fits", [16, 700, 375, 44]),
  ]
  let id = "list/all-in@iOS,390x844,light,en,large"
  assert_eq(past_edge([capture("list", "all-in", wide, below=1074)]), [
    (
      "past_edge:list/all-in#pot.tins",
      "`pot.tins` runs past the window's trailing edge: it ends 488 pt from the leading one, and the window is 390 pt wide, in \{id}",
    ),
    (
      "past_edge:list/all-in#pot-supper",
      "`pot-supper` runs past the window's trailing edge: it ends 472 pt from the leading one, and the window is 390 pt wide, in \{id}",
    ),
  ])
  // Past the leading edge; and mirrored, where the trailing edge is the left.
  assert_eq(
    past_edge([capture("list", "s", [framed("dot", [-110, 208, 326, 44])])]).map(f => {
        f.1
      },
    ),
    [
      "`dot` runs past the window's leading edge: it starts 110 pt before it, and the window is 390 pt wide, in list/s@iOS,390x844,light,en,large",
    ],
  )
  assert_eq(
    past_edge([
      capture(
        "list",
        "s",
        [framed("dot", [-82, 208, 456, 44])],
        right_to_left=true,
      ),
    ]).map(f => f.1),
    [
      "`dot` runs past the window's trailing edge: it ends 472 pt from the leading one, and the window is 390 pt wide, in list/s@iOS,390x844,light,en,large",
    ],
  )
}

///|
test "past_edge: nothing a sideways scroll view holds is found, and what stands outside it is" {
  let page = framed("page-2", [300, 600, 176, 127])
  let wide = framed("wide", [16, 100, 456, 44])
  let row : Json = [[0, 590, 390, 150]]
  assert_eq(
    past_edge([
      laid_out(capture("list", "s", [page, wide]), { "sideways": row }),
    ]).map(f => f.0),
    ["past_edge:list/s#wide"],
  )
  // Evidence of a host that named the width alone, not where: none is judged.
  assert_eq(
    past_edge([
      laid_out(capture("list", "s", [page, wide]), {
        "beyond": { "above": 0, "below": 0, "left": 0, "right": 900 },
      }),
    ]),
    [],
  )
}

///|
test "past_edge: what runs under a column's glass, a hidden picture, what the system lays out and a point over are not found" {
  let bleed = framed("mat", [-40, 100, 1200, 300], role="image")
  bleed["hidden"] = true
  let part = framed("scroller", [1000, 500, 60, 20])
  part["part"] = true
  let at = elements => {
    past_edge([
      capture("list", "s", elements, platform="iPadOS", size="1032x1376"),
    ]).map(f => f.0)
  }
  let inspector = framed("inspector", [592, 0, 440, 1376], role="container")
  let sidebar = framed("side", [10, 10, 300, 1356], role="sidebar")
  assert_eq(
    at([
      // The pane's, read before the column it lies wholly under.
      framed("wholly-under", [900, 172, 140, 454]),
      inspector,
      sidebar,
      framed("under-inspector", [500, 200, 540, 44]),
      framed("under-sidebar", [-20, 200, 400, 44]),
      bleed,
      part,
      framed("point-over", [900, 300, 133, 44]),
      framed("pane", [-39, 0, 1071, 1376], role="container"),
      framed("bar", [-39, 0, 1100, 100], role="toolbar"),
    ]),
    [],
  )
  // The inspector's own content past the window's edge, and what runs past
  // the side no column stands on, are.
  assert_eq(
    at([
      inspector,
      framed("own", [608, 200, 500, 44]),
      framed("left", [-15, 184, 290, 48]),
    ]),
    ["past_edge:list/s#own", "past_edge:list/s#left"],
  )
}

///|
/// The `opens_scrolled` findings of `elements` captured as a screen that
/// rests 49 pt down its scroll view, `fields` said of the capture too: each
/// key and message.
fn opens_scrolled(
  elements : Array[Map[String, Json]],
  fields~ : Map[String, Json] = {},
  reference? : @review.Reference,
) -> Array[(String, String)] raise {
  let screen = capture("list", "list-loaded", elements, size="951x669")
  let c = laid_out(
    laid_out(screen, { "beyond": { "above": 49, "below": 0 } }),
    fields,
  )
  @review.run(evidence("r1", [c]).captures(), [], system(), reference?)
  .map(f => f.finding())
  .filter(f => f.key().has_prefix("opens_scrolled"))
  .map(f => (f.key(), f.message()))
}

///|
/// A screen whose scroll view rests 49 pt down: its first button 48.5 of its
/// 50 pt above the view's top, the next in it, as the iOS host read a line
/// of shafts under a line of text on an unfolded iPhone Duo. The text names a
/// shaft in view, which was in view from the top too.
fn shafts() -> Array[Map[String, Json]] {
  let words = framed("line.reach", [32, 90, 364, 33.5], role="text")
  words["text"] = "The water stops at Fig Shaft"
  let fig = framed("shaft-fig", [293, 303.5, 236.5, 50])
  fig["label"] = "Fig Shaft, Blocked at 27 m"
  [
    framed("container", [0, 0, 951, 669], role="container"),
    words,
    framed("container-2", [0, 152, 951, 517], role="container"),
    framed("shaft-mother", [89.5, 103.5, 201.5, 50]),
    framed("shaft-hoja", [140.5, 153.5, 201.5, 50]),
    framed("navigation-bar", [0, 24, 951, 58], role="toolbar"),
    fig,
  ]
}

///|
test "opens_scrolled: a button out of sight above its scroll view's top is one warning on the state, naming it and how far it is scrolled" {
  let found = opens_scrolled(shafts())
  assert_eq(found, [
    (
      "opens_scrolled:list/list-loaded", "the screen opens scrolled, 49 pt of its content above its scroll view's top: `shaft-mother` is out of sight there, in list/list-loaded@iOS,951x669,light,en,large",
    ),
  ])
  // Two of a row are one finding still.
  let row = shafts()
  row.push(framed("shaft-twin", [300, 103.5, 201.5, 50]))
  assert_eq(opens_scrolled(row).map(f => f.0), [
    "opens_scrolled:list/list-loaded",
  ])
  assert_true(opens_scrolled(row)[0].1.contains("`shaft-mother`, `shaft-twin`"))
  // Nor need the view be tall: what is left of the button fits a short one.
  let short = shafts()
  short[2]["frame"] = [0, 152, 951, 60]
  assert_eq(opens_scrolled(short).length(), 1)
}

///|
test "opens_scrolled: a button with no semantic id is named with its label, one with neither by its role" {
  let named = (id : String, label : String) => {
    let screen = shafts()
    screen[3] = framed(id, [89.5, 103.5, 201.5, 50])
    screen[3]["label"] = Json::string(label)
    opens_scrolled(screen).map(f => {
      f.1.split(" top: ").to_array()[1].split(" out of").to_array()[0].to_owned()
    })
  }
  assert_eq(named("button", "Shaft 0"), ["`button` \"Shaft 0\" is"])
  assert_eq(named("button-2", "Shaft 1"), ["`button-2` \"Shaft 1\" is"])
  assert_eq(named("shaft-mother", "Shaft 0"), ["`shaft-mother` is"])
  assert_eq(named("button", ""), ["`button` is"])
}

///|
test "opens_scrolled: at its top, scrolled by its scenario, to its selected row or to a conversation's latest turn, a screen is not found" {
  let top : Map[String, Json] = { "beyond": { "above": 0, "below": 49 } }
  assert_eq(opens_scrolled(shafts(), fields=top), [])
  assert_eq(opens_scrolled(shafts(), fields={ "scroll": "shaft-hoja" }), [])
  let chosen = shafts()
  chosen[4]["selected"] = true
  assert_eq(opens_scrolled(chosen), [])
  // Nor does it rest at a selected row that is itself out of sight.
  let lost = shafts()
  lost[3]["selected"] = true
  assert_eq(opens_scrolled(lost).length(), 1)
  // A row selected in the list beside it moves no other view.
  let beside = shafts()
  let row = framed("row", [10, 90, 60, 44])
  row["selected"] = true
  beside.push(row)
  assert_eq(opens_scrolled(beside).length(), 1)
  // A conversation, by the plan's Reference; and, with no plan, by its reply.
  let kind = plan => {
    @review.Reference::read("## Reference\n\nFollows: \{plan}.")
  }
  assert_eq(opens_scrolled(shafts(), reference?=kind("a conversation")), [])
  assert_eq(
    opens_scrolled(shafts(), reference?=kind("a plan of a place")).length(),
    1,
  )
  let thread = shafts()
  thread.push(framed("reply", [16, 609, 860, 44], role="text_field"))
  thread.push(framed("send", [884, 609, 44, 44]))
  assert_eq(opens_scrolled(thread), [])
}

///|
/// A kiln's ring drawn longer than its view and opened at its fire, as the
/// iOS host read it on a folded iPhone Duo: the first chamber out of sight
/// above, the burning one and the next in view, and the words that name them
/// over the docked button.
fn ring() -> Array[Map[String, Json]] {
  let chamber = (id, frame, label : String) => {
    let e = framed(id, frame)
    e["label"] = Json::string(label)
    e
  }
  let words = framed("text", [16, 535.5, 321.5, 42.5], role="text")
  words["text"] = "Neem Tree is at 540°. It can take the fire."
  [
    framed("container", [0, 0, 466, 678], role="container"),
    framed("container-2", [0, 82, 466, 445.5], role="container"),
    chamber("chamber-1", [204.5, 50, 88, 44], "Road Gate, 130°"),
    chamber("chamber-5", [273.5, 245, 84.5, 44], "Tube Well, Burning"),
    chamber("chamber-6", [270.5, 321, 91, 44], "Neem Tree, 540°"),
    words,
    framed("navigation-bar", [0, 24, 466, 58], role="toolbar"),
  ]
}

///|
test "opens_scrolled: a drawing opened at the place its words name is not found, resting short of its end, or at its end where the place was out of view" {
  let at = (screen, above : Double, below : Double) => {
    opens_scrolled(screen, fields={
      "beyond": { "above": Json::number(above), "below": Json::number(below) },
    }).length()
  }
  assert_eq(at(ring(), 152, 456), 0)
  // At its end, the way a `.bottom` anchor rests by accident: the next
  // chamber was in view from the top, so the scroll was not for it.
  assert_eq(at(ring(), 152, 0), 1)
  // It was not: the scroll brought it into view.
  assert_eq(at(ring(), 300, 0), 0)
  // What VoiceOver says of a picture is no word on the screen.
  let drawn = ring()
  drawn[5]["role"] = "image"
  drawn[5]["label"] = "Neem Tree is at 540°."
  assert_eq(at(drawn, 152, 456), 1)
}

///|
test "opens_scrolled: a scroll that leaves the place its words name out of view, or whose words name none, stays found" {
  let at = screen => {
    opens_scrolled(screen, fields={ "beyond": { "above": 152, "below": 456 } }).length()
  }
  // The words name no chamber.
  let silent = ring()
  silent[5]["text"] = "The fire can go on."
  assert_eq(at(silent), 1)
  // They name the one out of sight.
  let away = ring()
  away[5]["text"] = "Road Gate is at 130°."
  assert_eq(at(away), 1)
  // The place is cut at the view's foot.
  let cut = ring()
  cut[4]["frame"] = [270.5, 505, 91, 44]
  assert_eq(at(cut), 1)
  // The name is the caption on the place itself, or the bar's title.
  let caption = ring()
  caption[5]["frame"] = [280, 325, 60, 20]
  assert_eq(at(caption), 1)
  let title = ring()
  title[5]["frame"] = [16, 40, 321.5, 20]
  assert_eq(at(title), 1)
  // A number is no name, nor is a control with none.
  let number = ring()
  number[4]["label"] = "540, Neem"
  assert_eq(at(number), 1)
  let nameless = ring()
  nameless[4]["label"] = ""
  assert_eq(at(nameless), 1)
}

///|
test "opens_scrolled: half above or less, a text, a bar's button, a sheet's grabber and a row that ends where the next box starts are not found" {
  let at = (e : Map[String, Json]) => {
    let screen = shafts()
    screen[3] = e
    opens_scrolled(screen).length()
  }
  assert_eq(at(framed("half", [89.5, 127, 201.5, 50])), 0)
  assert_eq(at(framed("over-half", [89.5, 126.5, 201.5, 50])), 1)
  assert_eq(at(framed("words", [89.5, 103.5, 201.5, 50], role="text")), 0)
  assert_eq(at(framed("above", [89.5, 102.5, 201.5, 50])), 0)
  assert_eq(at(framed("SheetGrabber", [446, 149.5, 57.5, 4])), 0)
  // Astride the top of a picture, which is no scroll view, in the view whole.
  let astride = shafts()
  astride[3] = framed("picture", [0, 300, 951, 200], role="image")
  astride[4] = framed("caption", [89.5, 260, 201.5, 50])
  assert_eq(opens_scrolled(astride), [])
  // Beside the view, not in it.
  let screen = shafts()
  screen[2]["frame"] = [300, 152, 651, 517]
  assert_eq(opens_scrolled(screen), [])
  // A bar's own button, over the view's top.
  let bar = shafts()
  bar[5]["frame"] = [0, 24, 951, 140]
  assert_eq(opens_scrolled(bar), [])
}

///|
test "target size: 30 pt is a warning on iOS, 24 pt passes on macOS" {
  let small = button("close")
  small["frame"] = [0, 0, 30, 30]
  assert_eq(
    found([capture("S", "s", [small])]).filter(f => !f.0.has_prefix("coverage")),
    [("target_size:S/s#close", "warning")],
  )
  let mac = button("close")
  mac["frame"] = [8, 8, 24, 24]
  let toolbar : Map[String, Json] = {
    "id": "toolbar",
    "role": "toolbar",
    "frame": [0, 0, 390, 40],
  }
  assert_eq(
    found([capture("S", "s", [toolbar, mac], platform="macOS")]).filter(f => {
      !f.0.has_prefix("coverage")
    }),
    [],
  )
}

///|
test "target size: a sheet with detents raises nothing on UIKit's grabber, nor on help layout's Close its bar draws at 42 pt" {
  // Iglu's opened item, `.presentationDetents([.medium, .large])` on the
  // iPhone, its bar's Close and the grabber as the host read them (QA trial of 0.1.182, 2026-12-21).
  let bar : Map[String, Json] = {
    "id": "navigation-bar",
    "role": "toolbar",
    "frame": [8, 430, 377, 52],
  }
  let close = button("detail.close")
  close["label"] = "Close"
  close["prominent"] = false
  close["frame"] = [27, 430, 42, 42]
  let grabber = button("SheetGrabber")
  grabber["label"] = "Sheet Grabber"
  grabber["value"] = "Half screen"
  grabber["prominent"] = false
  grabber["frame"] = [167.5, 420.5, 57.5, 4]
  let targets = (elements : Array[Map[String, Json]]) => {
    found([capture("detail", "detail", elements)]).filter(f => {
      f.0.has_prefix("target_size")
    })
  }
  assert_eq(targets([bar, close, grabber]), [])
  // The bar of a screen pushed in a stack, no sheet's, gives the app's
  // frame its 44 pt: a lone symbol left at 42 there is the app's.
  assert_eq(targets([bar, close]), [
    ("target_size:detail/detail#detail.close", "warning"),
  ])
  // A sheet's bar clamps no button narrower than its lone symbol.
  let narrow = button("detail.more")
  narrow["prominent"] = false
  narrow["frame"] = [300, 436, 30, 30]
  assert_eq(targets([bar, narrow, grabber]), [
    ("target_size:detail/detail#detail.more", "warning"),
  ])
}

///|
test "light/dark: a color that is no token in its appearance is a warning" {
  // The light primary rendered in dark is no dark token.
  let wrong = text("title")
  let captures = covered("S", "s", [text("title")])
  captures[1] = capture("S", "s", [wrong], appearance="dark")
  assert_eq(found(captures), [("off_token:S/s#title", "warning")])
}

///|
test "light/dark: the fills a stock grouped list draws are tokens; an app's own fill is not" {
  let fill = (id : String, bg : String) => {
    "id": Json::string(id),
    "role": "container",
    "frame": [16, 100, 358, 44],
    "background": Json::string(bg),
  }
  let off = (elements : Array[Map[String, Json]], appearance : String) => {
    found([capture("S", "s", elements, appearance~)]).filter(f => {
      f.0.has_prefix("off_token")
    })
  }
  // The grouped background and its sections, in light; in dark, and
  // elevated in a sheet or a split view's column.
  assert_eq(off([fill("list", "#F2F2F7")], "light"), [])
  assert_eq(off([fill("row", "#1C1C1E"), fill("column", "#2C2C2E")], "dark"), [])
  let sidebar = fill("sidebar", "#F2F2F7")
  sidebar["role"] = "sidebar"
  assert_eq(off([sidebar], "light"), [])
  // A fill the app chose is no token.
  assert_eq(off([fill("banner", "#3D3D42")], "dark"), [
    ("off_token:S/s#banner", "warning"),
  ])
  // Read one level off a token in a channel, as a frame rounds it, a fill
  // is that token's; two off, it is the app's own.
  assert_eq(
    off([fill("near", "#1D1C1F"), fill("ground", "#FEFFFF")], "light"),
    [],
  )
  assert_eq(off([fill("banner", "#1E1C1E")], "light"), [
    ("off_token:S/s#banner", "warning"),
  ])
  // Text is no stock container: its background is judged as ever.
  let caption = text("caption")
  caption["background"] = "#2C2C2E"
  caption["foreground"] = "#F2F2F7"
  assert_eq(off([caption], "dark"), [("off_token:S/s#caption", "warning")])
}

///|
test "coverage: a screen in scope without dark, Chinese or a large text size is an error" {
  let keys = found([capture("S", "s", [text("t")])])
  assert_eq(keys, [("coverage:S/s", "error")])
  let e = evidence("r1", [capture("S", "s", [text("t")])])
  let message = @review.run(
      e.captures(),
      e.captures().map(c => c.id()),
      system(),
    )[0]
  guard ToJson::to_json(message.finding()) is Object(o) &&
    o.get("message") is Some(String(m)) else {
    fail("no message")
  }
  assert_eq(
    m, "`S/s` has no capture in appearance `dark`, locale `zh-Hans`, text size `accessibility3`",
  )
  // Out of scope, an unchanged screen is not held to coverage.
  assert_eq(@review.run(e.captures(), [], system()), [])
}

///|
test "coverage: a Mac screen owes no text size, as macOS has no Dynamic Type" {
  let mac = (appearance : String, locale : String) => {
    capture(
      "S",
      "s",
      [text("t")],
      appearance~,
      locale~,
      platform="macOS",
      host="macOS",
    )
  }
  let keys = found([
    mac("light", "en"),
    mac("dark", "en"),
    mac("light", "zh-Hans"),
  ])
  assert_eq(keys.filter(k => k.0.has_prefix("coverage")), [])
  // Its locales and appearances it still owes.
  assert_eq(found([mac("light", "en")]), [("coverage:S/s", "error")])
}

///|
test "scope: only captures added or changed since the base are reviewed" {
  let base = evidence(
    "r1",
    covered("A", "s", [text("t")]) + covered("B", "s", [text("t")]),
  )
  let current = evidence(
    "r2",
    covered("A", "s", [text("t")]) +
    covered("B", "s", [text("t")], digest="d2") +
    [capture("C", "s", [text("t")])],
  )
  let scope = @review.scope(current, Some(base))
  assert_eq(scope.ids(), [
    "C/s@iOS,390x844,light,en,large", "B/s@iOS,390x844,light,en,large", "B/s@iOS,390x844,dark,en,large",
    "B/s@iOS,390x844,light,zh-Hans,large", "B/s@iOS,390x844,light,en,accessibility3",
  ])
  let gone = evidence("r3", covered("A", "s", [text("t")]))
  assert_eq(@review.scope(gone, Some(base)).ids(), [])
  let request = @review.request(
    current,
    Some(base),
    system(),
    @design.catalog(),
  )
  guard ToJson::to_json(request) is Object(o) &&
    o.get("scope") is Some(Array(scoped)) &&
    o.get("guidance") is Some(Array(guidance)) else {
    fail("no scope")
  }
  assert_eq(scoped.length(), 5)
  // iOS only: entries automated, or for macOS alone, are left out.
  let ids = guidance.map(g => {
    guard g is Object(g) && g.get("id") is Some(String(id)) else { "" }
    id
  })
  assert_true(ids.contains("AD-075"))
  assert_true(!ids.contains("AD-084")) // automated
  assert_true(!ids.contains("AD-069")) // macOS alone
}

///|
test "a request's digest changes with any capture's, and with nothing else" {
  let a = evidence("r1", covered("S", "s", [text("t")]))
  let b = evidence("r1", covered("S", "s", [text("t")], digest="d9"))
  let r = @review.request(a, None, system(), @design.catalog())
  assert_eq(
    r.digest(),
    @review.request(a, None, system(), @design.catalog()).digest(),
  )
  assert_true(
    r.digest() != @review.request(b, None, system(), @design.catalog()).digest(),
  )
  assert_eq(@review.digest(""), "fnv1a64:cbf29ce484222325")
  // FNV-1a 64 of "a", from the algorithm's published test vectors.
  assert_eq(@review.digest("a"), "fnv1a64:af63dc4c8601ec8c")
}

///|
/// A verdict on `request` examining `examined`, finding `findings`.
fn verdict(
  request : @review.Request,
  findings : Array[Json],
  examined? : Array[String],
) -> @review.Verdict raise {
  let examined = match examined {
    Some(e) => e
    None => request.scope().ids()
  }
  @review.Verdict::read({
    "kind": "tide-xcode.verdict",
    "version": 1,
    "request": Json::string(request.digest()),
    "examined": ToJson::to_json(examined),
    "findings": Json::array(findings),
  })
}

///|
/// A finding of the reviewer's on the first capture of scope.
fn judged(
  request : @review.Request,
  severity : String,
  guidance~ : String = "AD-006",
  capture? : String,
) -> Json {
  {
    "severity": Json::string(severity),
    "guidance": [Json::string(guidance)],
    "capture": Json::string(capture.unwrap_or(request.scope().ids()[0])),
    "element": "submit",
    "finding": "The primary action does not stand out.",
    "fix": "Use the prominent button style for Sign in.",
    "evidence": "The button and the link share one weight and color.",
  }
}

///|
/// What `review check` answers: its JSON's `status`, `reviewer` and the
/// field `field`.
fn outcome(
  request : @review.Request,
  record : @review.Record?,
  explanations~ : Array[@review.Explanation] = [],
) -> Map[String, Json] {
  let given : @review.Given = match record {
    Some(r) => Recorded(r)
    None => NoRecord
  }
  let o = @review.check(request, given, explanations, @design.catalog())
  guard ToJson::to_json(o) is Object(json) else { {} }
  json
}

///|
fn explanation(finding : String) -> @review.Explanation raise {
  @review.explanations({
    "kind": "tide-xcode.explanations",
    "version": 1,
    "explanations": [
      {
        "finding": Json::string(finding),
        "reason": "The badge sits in a fixed-height row.",
        "by": "author",
      },
    ],
  })[0]
}

///|
test "an error blocks and an explanation does not clear it" {
  let unnamed = button("close")
  unnamed.remove("label")
  let r = @review.request(
    evidence("r1", covered("S", "s", [unnamed])),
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
  let o = outcome(r, Some(record), explanations=[explanation("label:S/s#close")])
  assert_eq(o.get("status"), Some("blocked"))
  assert_eq(o.get("unused_explanations"), Some(["label:S/s#close"]))
  assert_eq(
    o.get("blocking"),
    Some(["1 error(s): correct each; an explanation does not clear an error"]),
  )
}

///|
test "a warning passes once explained, or is counted corrected when it goes" {
  let cut = text("caption", label="Cut off")
  cut["truncated"] = true
  let before = evidence("r1", covered("S", "s", [cut]))
  let r = @review.request(before, None, system(), @design.catalog())
  let record = @review.Record::new(
    r.digest(),
    r.revision(),
    "reviewer",
    verdict(r, []),
  )
  assert_eq(outcome(r, Some(record)).get("status"), Some("blocked"))
  let explained = outcome(r, Some(record), explanations=[
    explanation("truncated:S/s#caption"),
  ])
  assert_eq(explained.get("status"), Some("pass"))
  guard explained.get("warnings") is Some(Array([Object(w)])) else {
    fail("no warning")
  }
  assert_eq(w.get("resolution"), Some("explained"))
  // Corrected: the next revision no longer shows it.
  let after = evidence("r2", covered("S", "s", [text("caption")], digest="d2"))
  let r2 = @review.request(after, Some(before), system(), @design.catalog())
  let record2 = recorded(r2, prefer(r2, "first", "second"))
  let o = outcome(r2, Some(record2))
  assert_eq(o.get("status"), Some("pass"))
  assert_eq(o.get("corrected"), Some(["truncated:S/s#caption"]))
}

///|
test "a reviewer's review item is carried with its evidence, judged by the reviewer, not the tool" {
  let r = @review.request(
    evidence("r1", covered("S", "s", [button("submit")])),
    None,
    system(),
    @design.catalog(),
  )
  let record = @review.Record::new(
    r.digest(),
    r.revision(),
    "reviewer",
    verdict(r, [judged(r, "review")]),
  )
  let o = outcome(r, Some(record))
  assert_eq(o.get("status"), Some("pass"))
  guard o.get("review") is Some(Array([Object(item)])) else {
    fail("no review item")
  }
  assert_eq(item.get("judged_by"), Some("reviewer"))
  assert_eq(
    item.get("evidence"),
    Some("The button and the link share one weight and color."),
  )
  // A reviewer's warning needs a correction or an explanation, as any.
  let record = @review.Record::new(
    r.digest(),
    r.revision(),
    "reviewer",
    verdict(r, [judged(r, "warning")]),
  )
  assert_eq(outcome(r, Some(record)).get("status"), Some("blocked"))
  let key = "reviewer:AD-006:S/s#submit"
  assert_eq(
    outcome(r, Some(record), explanations=[explanation(key)]).get("status"),
    Some("pass"),
  )
}

///|
/// The record a reviewer's `findings` on `request` make, `last` the record
/// of the review before it, `restated` what the next reviewer said restates
/// it, `picture` what every capture draws, a bitmap.
fn reviewed(
  request : @review.Request,
  findings : Array[Json],
  last? : @review.Record,
  restated~ : Array[@review.Restated] = [],
  picture? : Bytes,
  settled~ : Array[@review.Settled] = [],
) -> @review.Record raise {
  let json = ToJson::to_json(request)
  let (digest, revision, captures) = @review.Request::read(json)
  let verdict = verdict(request, findings)
  let elements = match picture {
    Some(picture) =>
      @review.spots(json, verdict).filter_map(s => {
        s.digest(picture).map(d => (s.name, d))
      })
    None => []
  }
  let record = @review.Record::new(
    digest,
    revision,
    "reviewer",
    verdict,
    captures~,
    last?,
    restated~,
    settled~,
    inputs=@review.inputs(json),
    elements~,
    plan?=@review.plan_of(json),
  )
  // As `review run` saves it and the next command reads it.
  let read = @review.Record::read(ToJson::to_json(record))
  assert_eq(read, record)
  assert_true(read.intact())
  read
}

///|
test "a fault on an unchanged capture stands as first judged, whatever the next reviewer calls it" {
  let r = @review.request(
    evidence("r1", covered("S", "s", [button("submit")])),
    None,
    system(),
    @design.catalog(),
  )
  // The next revision changed another screen; `S` is drawn as it was.
  let r2 = @review.request(
    evidence(
      "r2",
      [
        ..covered("S", "s", [button("submit")]),
        ..covered("T", "t", [button("send")], digest="d2"),
      ],
    ),
    None,
    system(),
    @design.catalog(),
  )
  let keys = (o : Map[String, Json], field : String) => {
    guard o.get(field) is Some(Array(items)) else { [] }
    items.map(i => {
      guard i is Object(i) && i.get("key") is Some(String(key)) else { "" }
      key
    })
  }
  let key = "reviewer:AD-006:S/s#submit"
  // A review item, called a warning next, on another variant, citing the
  // entry second: it is the review item still, under its key.
  let first = reviewed(r, [judged(r, "review")])
  guard judged(r2, "warning", capture=r2.scope().ids()[1]) is Object(again) else {
    fail("no finding")
  }
  again["guidance"] = ["AD-145", "AD-006"]
  let second = reviewed(r2, [Json::object(again)], last=first)
  let o = outcome(r2, Some(second))
  assert_eq(o.get("status"), Some("pass"))
  assert_eq((keys(o, "review"), keys(o, "warnings")), ([key], []))
  // And so on, through a reviewer who said nothing of it.
  let silent = reviewed(r2, [], last=second)
  let third = reviewed(r2, [judged(r2, "warning")], last=silent)
  assert_eq(outcome(r2, Some(third)).get("status"), Some("pass"))
  // Without the last record, the new severity is all there is.
  let alone = reviewed(r2, [judged(r2, "warning")])
  assert_eq(outcome(r2, Some(alone)).get("status"), Some("blocked"))
  // A warning stays one too: asking again clears nothing, explaining does.
  let warned = reviewed(r, [judged(r, "warning")])
  for findings in [[], [judged(r2, "review")]] {
    let next = reviewed(r2, findings, last=warned)
    let o = outcome(r2, Some(next))
    assert_eq(o.get("status"), Some("blocked"))
    assert_eq((keys(o, "review"), keys(o, "warnings")), ([], [key]))
    let o = outcome(r2, Some(next), explanations=[explanation(key)])
    assert_eq(o.get("status"), Some("pass"))
  }
}

///|
test "a finding on the app's signature never stands, and none hides it: it rests on the plan" {
  let r = @review.request(
    evidence("r1", covered("S", "s", [button("submit")])),
    None,
    system(),
    @design.catalog(),
    plan="The signature is a ring, on S.",
  )
  let signature = (severity : String) => {
    guard judged(r, severity, guidance="AD-148") is Object(f) else {
      Json::null()
    }
    f["element"] = Json::null()
    Json::object(f)
  }
  // The plan was corrected, the pictures were not: nothing is left to clear.
  let warned = reviewed(r, [signature("warning")])
  let o = outcome(r, Some(reviewed(r, [], last=warned)))
  assert_eq(o.get("status"), Some("pass"))
  // A review item on the same entry lets no later warning by.
  let let_by = reviewed(r, [signature("review")])
  let o = outcome(r, Some(reviewed(r, [signature("warning")], last=let_by)))
  assert_eq(o.get("status"), Some("blocked"))
}

///|
test "a finding that rests on the plan is judged anew once the plan changed, and one on the picture alone stands" {
  let request = (plan : String) => {
    @review.request(
      evidence("r1", covered("S", "s", [button("submit")])),
      None,
      system(),
      @design.catalog(),
      plan~,
    )
  }
  let r = request("## Reference\n\nRows of 60 to 64 pt.")
  let corrected = request("## Reference\n\n- Departs: rows of 70 pt, not 64.")
  let s = r.scope().ids()[0]
  let tall = (severity : String) => {
    guard on(r, s, Some("row"), "AD-145", severity~) is Object(f) else {
      Json::null()
    }
    f["on_plan"] = true
    Json::object(f)
  }
  let keys = (record : @review.Record) => record.findings.map(f => f.key())
  let (plan, picture) = (
    "reviewer:AD-145:S/s#row", "reviewer:AD-006:S/s#submit",
  )
  let last = reviewed(r, [tall("warning"), judged(r, "review")])
  // The picture did not change: on the same plan, both stand.
  assert_eq(keys(reviewed(r, [], last~)), [plan, picture])
  assert_eq(keys(reviewed(corrected, [], last=reviewed(r, [], last~))), [
    picture,
  ])
  // Judged anew, it is what this reviewer calls it, and it stands from then.
  let again = reviewed(corrected, [tall("review")], last~)
  assert_eq(keys(again), [picture, plan])
  assert_eq(outcome(corrected, Some(again)).get("status"), Some("pass"))
  assert_eq(keys(reviewed(corrected, [], last=again)), [picture, plan])
  // Nor is it asked whether it restates a fault that stands on the picture.
  let asked = (r : @review.Request) => {
    let json = ToJson::to_json(r)
    let (_, _, captures) = @review.Request::read(json)
    @review.Restatement::new(
      verdict(r, [tall("review")]),
      captures~,
      last=reviewed(request("## Reference\n\nRows of 60 to 64 pt."), [
        judged(r, "review"),
      ]),
      plan=@review.plan_of(json),
    )
    is Some(_)
  }
  assert_eq((asked(r), asked(corrected)), (true, false))
}

///|
test "the reviewer is told to say which finding rests on the plan" {
  assert_true(@review.instructions.contains("\"on_plan\": true | false"))
  assert_true(
    @review.instructions.contains(
      "`on_plan` is true when the finding weighs the capture against `plan`",
    ),
  )
}

///|
test "nothing stands on a changed capture, and another fault is judged anew" {
  let r = @review.request(
    evidence("r1", covered("S", "s", [button("submit")])),
    None,
    system(),
    @design.catalog(),
  )
  let let_by = reviewed(r, [judged(r, "review")])
  let changed = @review.request(
    evidence("r2", covered("S", "s", [button("submit")], digest="d2")),
    None,
    system(),
    @design.catalog(),
  )
  let o = outcome(
    changed,
    Some(reviewed(changed, [judged(changed, "warning")], last=let_by)),
  )
  assert_eq((o.get("status"), o.get("review")), (Some("blocked"), Some([])))
  // Nor does one unchanged variant answer for another that changed.
  let dark = r.scope().ids()[1]
  let captures = covered("S", "s", [button("submit")])
  captures[1] = covered("S", "s", [button("submit")], digest="d2")[1]
  let in_dark = @review.request(
    evidence("r2", captures),
    None,
    system(),
    @design.catalog(),
  )
  let o = outcome(
    in_dark,
    Some(
      reviewed(in_dark, [judged(in_dark, "warning", capture=dark)], last=let_by),
    ),
  )
  assert_eq(o.get("status"), Some("blocked"))
  // On the same picture, another element or another entry is another fault.
  guard judged(r, "warning") is Object(elsewhere) else { fail("no finding") }
  elsewhere["element"] = "title"
  for
    other in [Json::object(elsewhere), judged(r, "warning", guidance="AD-075")] {
    let o = outcome(r, Some(reviewed(r, [other], last=let_by)))
    assert_eq(o.get("status"), Some("blocked"))
  }
}

///|
test "a review item stays one on a capture redrawn elsewhere while its element is as it was, and is judged anew once that is redrawn" {
  let submit = button("submit")
  submit["frame"] = [10, 10, 50, 44]
  // The title over the button, then the button itself, drawn anew: a window
  // 100 points wide at 2 pixels a point.
  let drawn = (title : Int32, fill : Int32) => {
    picture((255, 255, 255), [
      ((20, 0, 100, 10), (title, title, title)),
      ((20, 20, 100, 88), (0, 0, fill)),
    ])
  }
  let request = (digest : String, submit : Map[String, Json], plan : String) => {
    let shown = capture("S", "s", [submit], digest~, size="100x80")
    guard shown is Object(o) else { fail("no capture") }
    o["image"] = "s.png"
    @review.request(
      evidence(digest, [shown]),
      None,
      system(),
      @design.catalog(),
      plan~,
    )
  }
  let r1 = request("d1", submit, "Rows of 64 pt.")
  let r2 = request("d2", submit, "Rows of 64 pt.")
  let key = "reviewer:AD-006:S/s#submit"
  let listed = (record : @review.Record) => {
    record.findings.map(f => (f.key(), f.severity))
  }
  let let_by = reviewed(r1, [judged(r1, "review")], picture=drawn(0, 200))
  let again = (r : @review.Request, last : @review.Record, now : Bytes) => {
    reviewed(r, [judged(r, "warning")], last~, picture=now)
  }
  let elsewhere = again(r2, let_by, drawn(90, 200))
  assert_eq(listed(elsewhere), [(key, Review)])
  // What the reviewer answered stays whole.
  assert_eq(elsewhere.verdict.findings[0].severity, Warning)
  // So on, through a review of the same capture that says nothing of it.
  let silent = reviewed(r2, [], last=elsewhere)
  let r3 = request("d3", submit, "Rows of 64 pt.")
  assert_eq(listed(again(r3, silent, drawn(180, 200))), [(key, Review)])
  // The button drawn in another color, or saying something else.
  assert_eq(listed(again(r2, let_by, drawn(0, 90))), [(key, Warning)])
  let renamed = submit.copy()
  renamed["label"] = "Join"
  let r = request("d2", renamed, "Rows of 64 pt.")
  assert_eq(listed(again(r, let_by, drawn(90, 200))), [(key, Warning)])
  // A picture that was not read, in either review, tells nothing.
  let unread = reviewed(r1, [judged(r1, "review")])
  assert_eq(listed(again(r2, unread, drawn(90, 200))), [(key, Warning)])
  let blind = reviewed(r2, [judged(r2, "warning")], last=let_by)
  assert_eq(listed(blind), [(key, Warning)])
  // Another fault of the element, by another entry.
  let other = judged(r2, "warning", guidance="AD-075")
  assert_eq(
    listed(reviewed(r2, [other], last=let_by, picture=drawn(90, 200))),
    [("reviewer:AD-075:S/s#submit", Warning)],
  )
  // One that rests on the plan is judged anew once that changed.
  guard judged(r1, "review") is Object(planned) else { fail("no finding") }
  planned["on_plan"] = true
  let planned = reviewed(r1, [Json::object(planned)], picture=drawn(0, 200))
  assert_eq(listed(again(r2, planned, drawn(90, 200))), [(key, Review)])
  let r = request("d2", submit, "Rows of 70 pt.")
  assert_eq(listed(again(r, planned, drawn(90, 200))), [(key, Warning)])
  // A warning called a review item on the new picture is one from then.
  let warned = reviewed(r1, [judged(r1, "warning")], picture=drawn(0, 200))
  let eased = reviewed(
    r2,
    [judged(r2, "review")],
    last=warned,
    picture=drawn(90, 200),
  )
  assert_eq(listed(eased), [(key, Review)])
}

///|
/// The plan `two_lined` requests are made with: its toolbar's line and its
/// empty state's.
let two_lines : (String, String) = (
  "- The toolbar's All Keys is words alone.", "- States: an empty list says what will happen one day.",
)

///|
/// A request whose capture, a button on it, has the digest `digest`, on a
/// plan of `lines`.
fn two_lined(
  digest : String,
  lines : (String, String),
) -> @review.Request raise {
  let submit = button("submit")
  submit["frame"] = [10, 10, 50, 44]
  guard capture("S", "s", [submit], digest~, size="100x80") is Object(o) else {
    fail("no capture")
  }
  o["image"] = "s.png"
  @review.request(
    evidence(digest, [Json::object(o)]),
    None,
    system(),
    @design.catalog(),
    plan="## Layout\n\n\{lines.0}\n\{lines.1}\n",
  )
}

///|
/// A finding on the button that rests on the plan, by the lines it quotes.
fn on_lines(
  request : @review.Request,
  severity : String,
  quotes : Array[String],
) -> Json {
  guard judged(request, severity) is Object(f) else { Json::null() }
  f["on_plan"] = true
  f["plan_lines"] = ToJson::to_json(quotes)
  Json::object(f)
}

///|
/// The picture of `two_lined`'s capture: its button as it was, the title over
/// it of the grey `title`.
fn titled(title : Int32) -> Bytes {
  picture((255, 255, 255), [
    ((20, 0, 100, 10), (title, title, title)),
    ((20, 20, 100, 88), (0, 0, 200)),
  ])
}

///|
test "a finding that quotes no line of the plan is written without the field, so a digest from before it holds" {
  let r = two_lined("d1", two_lines)
  let written = (quotes : Array[String]) => {
    let record = reviewed(r, [on_lines(r, "review", quotes)])
    guard ToJson::to_json(record.findings[0]) is Object(f) else {
      fail("no finding")
    }
    f.get("plan_lines")
  }
  assert_eq(written([]), None)
  assert_eq(written(["States"]), Some(["States"]))
}

///|
test "a review item on the plan stays one while the lines it quotes are as they were, and is judged anew once one changed" {
  let (toolbar, empty) = two_lines
  let r1 = two_lined("d1", two_lines)
  let key = "reviewer:AD-006:S/s#submit"
  let quote = "States: an empty list says what will happen"
  // The verdict's warning, on the plan of `lines`, after a review whose item
  // quoted `quotes`: what the record lists it as.
  let next = (quotes : Array[String], lines : (String, String)) => {
    let last = reviewed(r1, [on_lines(r1, "review", quotes)], picture=titled(0))
    let r2 = two_lined("d2", lines)
    let record = reviewed(
      r2,
      [on_lines(r2, "warning", quotes)],
      last~,
      picture=titled(90),
    )
    assert_eq(record.verdict.findings[0].severity, Warning)
    assert_eq(record.findings.map(f => f.key()), [key])
    record.findings[0].severity
  }
  let followed = "- The iPad's All Keys carries the back chevron."
  // Another line changed; the line quoted moved, as it was.
  assert_eq(next([quote], (followed, empty)), Review)
  assert_eq(next([quote], (empty, followed)), Review)
  // The line quoted changed, also past the words quoted, or is gone.
  assert_eq(next([quote], (toolbar, "\{empty} It offers Add Key.")), Warning)
  assert_eq(next([quote], (toolbar, followed)), Warning)
  assert_eq(
    next([quote, "All Keys is words alone"], (followed, empty)),
    Warning,
  )
  // It quotes nothing, or no words of the plan: the whole plan counts.
  for quotes in [[], [" "], ["An empty list says nothing."]] {
    assert_eq(next(quotes, (followed, empty)), Warning)
    assert_eq(next(quotes, two_lines), Review)
  }
}

///|
test "a finding on the plan stands on an unchanged capture while the lines it quotes are as they were, and is judged anew once one changed" {
  let (toolbar, empty) = two_lines
  let r1 = two_lined("d1", two_lines)
  let key = "reviewer:AD-006:S/s#submit"
  let quote = "States: an empty list says what will happen"
  let followed = "- The iPad's All Keys carries the back chevron."
  let said = "The button and the link look alike."
  // What stands of a finding that quoted `quotes`, the plan now of `lines`,
  // when the next reviewer answers `findings`.
  let next = (
    quotes : Array[String],
    lines : (String, String),
    findings : Array[Json],
  ) => {
    guard on_lines(r1, "review", quotes) is Object(first) else {
      fail("no finding")
    }
    first["finding"] = Json::string(said)
    let last = reviewed(r1, [Json::object(first)])
    reviewed(two_lined("d1", lines), findings, last~).findings.map(f => {
      (f.key(), f.severity, f.finding == said)
    })
  }
  let stands : FixedArray[_] = [(key, @design.Review, true)]
  // Another line changed, or the line quoted moved: it stands in its words.
  assert_eq(next([quote], (followed, empty), []), stands)
  assert_eq(next([quote], (empty, followed), []), stands)
  // Said again as a warning, by other words of the plan, it is the one fault.
  let r2 = two_lined("d1", (followed, empty))
  for quotes in [[quote], ["an empty list says"], []] {
    assert_eq(
      next([quote], (followed, empty), [on_lines(r2, "warning", quotes)]),
      stands,
    )
  }
  // The line quoted changed, or is gone.
  assert_eq(next([quote], (toolbar, "\{empty} It offers Add Key."), []), [])
  assert_eq(next([quote], (toolbar, followed), []), [])
  // It quotes nothing, or no words of the plan: the whole plan counts.
  for quotes in [[], [" "], ["An empty list says nothing."]] {
    assert_eq(next(quotes, (followed, empty), []), [])
    assert_eq(next(quotes, two_lines, []), stands)
  }
  // It stands on through the reviews after, by the line it quotes.
  let last = reviewed(r1, [on_lines(r1, "review", [quote])])
  let second = reviewed(r2, [], last~)
  let third = two_lined("d1", ("- The toolbar is gone.", empty))
  assert_eq(reviewed(third, [], last=second).findings.map(f => f.key()), [key])
}

///|
test "a finding on the plan is asked whether it restates one that stands by the lines it quotes" {
  let (_, empty) = two_lines
  let r1 = two_lined("d1", two_lines)
  let asked = (quotes : Array[String]) => {
    let last = reviewed(r1, [on_lines(r1, "review", quotes)])
    let r2 = two_lined("d1", ("- The toolbar is gone.", empty))
    guard on_lines(r2, "review", [empty]) is Object(other) else {
      fail("no finding")
    }
    other["guidance"] = ["AD-075"]
    let json = ToJson::to_json(r2)
    let (_, _, captures) = @review.Request::read(json)
    @review.Restatement::new(
      verdict(r2, [Json::object(other)]),
      captures~,
      last~,
      plan=@review.plan_of(json),
    )
    is Some(_)
  }
  assert_eq((asked([empty]), asked([])), (true, false))
}

///|
test "a review item on lines of the plan that are as they were stays one where the parts' settlement answers a warning" {
  let (_, empty) = two_lines
  let r1 = two_lined("d1", two_lines)
  let last = reviewed(r1, [on_lines(r1, "review", [empty])], picture=titled(0))
  let settled = (lines : (String, String)) => {
    let r2 = two_lined("d2", lines)
    let said = verdict(r2, [
      on_lines(r2, "review", [empty]),
      on_lines(r2, "warning", [empty]),
    ])
    let request = ToJson::to_json(r2)
    let (_, _, captures) = @review.Request::read(request)
    guard @review.Settlement::new(said, request, captures~, last~)
      is Some(question) else {
      fail("no question")
    }
    let settled = question.read(settled_answer([(0.0, "warning")]))
    let record = reviewed(
      r2,
      [on_lines(r2, "review", [empty]), on_lines(r2, "warning", [empty])],
      last~,
      picture=titled(90),
      settled~,
    )
    assert_eq(record.settled[0].severity, Warning)
    record.findings.map(f => f.severity)
  }
  let followed = "- The iPad's All Keys carries the back chevron."
  assert_eq(settled((followed, empty)), [Review, Review])
  assert_eq(settled((followed, "\{empty} It offers Add Key.")), [
    Review,
    Warning,
  ])
}

///|
test "a finding is judged anew once an element of its capture says something else, on the same picture, and stands while picture and elements are the same" {
  let labelled = (revision : String, label : String) => {
    let b = button("submit")
    b["label"] = Json::string(label)
    @review.request(
      evidence(revision, covered("S", "s", [b])),
      None,
      system(),
      @design.catalog(),
    )
  }
  let r = labelled("r1", "Count Tonight")
  let warned = reviewed(r, [judged(r, "warning")])
  let key = "reviewer:AD-006:S/s#submit"
  let listed = (record : @review.Record) => {
    record.findings.map(f => (f.key(), f.severity))
  }
  // Pictures and elements alike, it stands, whatever this reviewer calls it.
  let alike = labelled("r2", "Count Tonight")
  for findings in [[], [judged(alike, "review")]] {
    assert_eq(listed(reviewed(alike, findings, last=warned)), [(key, Warning)])
  }
  // The label corrected, no pixel changed: it is gone, unless said again.
  let corrected = labelled("r2", "66 of 67")
  let silent = reviewed(corrected, [], last=warned)
  assert_eq(listed(silent), [])
  assert_eq(outcome(corrected, Some(silent)).get("status"), Some("pass"))
  let again = reviewed(corrected, [judged(corrected, "review")], last=warned)
  assert_eq(listed(again), [(key, Review)])
}

///|
test "a reviewer raises no error: such a verdict is refused" {
  let r = @review.request(
    evidence("r1", covered("S", "s", [button("submit")])),
    None,
    system(),
    @design.catalog(),
  )
  let refused = try {
    verdict(r, [judged(r, "error")]) |> ignore
    ""
  } catch {
    @input.BadInput(m) => m
    _ => "other"
  }
  assert_true(refused.contains("never an error"), msg=refused)
}

///|
test "no record, a stale one, an altered one, an incomplete or invalid verdict: blocked" {
  let before = evidence("r1", covered("S", "s", [button("submit")]))
  let r = @review.request(before, None, system(), @design.catalog())
  assert_eq(outcome(r, None).get("reviewer"), Some("missing"))
  assert_eq(outcome(r, None).get("status"), Some("blocked"))
  // Stale: the record answers the request before a capture changed.
  let old = @review.Record::new(
    r.digest(),
    r.revision(),
    "reviewer",
    verdict(r, []),
  )
  let after = evidence("r2", covered("S", "s", [button("submit")], digest="d2"))
  let r2 = @review.request(after, None, system(), @design.catalog())
  assert_eq(outcome(r2, Some(old)).get("reviewer"), Some("stale"))
  // Altered: the author wrote the verdict into the record by hand.
  guard ToJson::to_json(old) is Object(json) else { fail("") }
  json["verdict"] = ToJson::to_json(verdict(r, [], examined=r.scope().ids()))
  guard json["verdict"] is Object(v) else { fail("") }
  v["findings"] = []
  v["examined"] = ["anything"]
  let forged = @review.Record::read(Json::object(json))
  assert_eq(outcome(r, Some(forged)).get("reviewer"), Some("altered"))
  // Incomplete: a capture of scope unexamined.
  let partial = @review.Record::new(
    r.digest(),
    r.revision(),
    "reviewer",
    verdict(r, [], examined=[r.scope().ids()[0]]),
  )
  assert_eq(outcome(r, Some(partial)).get("reviewer"), Some("incomplete"))
  // Invalid: no entry, an unknown entry, a capture outside scope.
  guard judged(r, "review") is Object(uncited) else { fail("no finding") }
  uncited["guidance"] = []
  for
    bad in [
      Json::object(uncited),
      judged(r, "review", guidance="AD-999"),
      judged(r, "review", capture="Other/s@iOS,390x844,light,en,large"),
    ] {
    let record = @review.Record::new(
      r.digest(),
      r.revision(),
      "reviewer",
      verdict(r, [bad]),
    )
    assert_eq(outcome(r, Some(record)).get("reviewer"), Some("invalid"))
  }
}

///|
test "a verdict's unknown fields, its own or a finding's, are kept as notes, never refused" {
  let e = evidence("r1", covered("S", "s", [button("submit")]))
  let r = @review.request(e, None, system(), @design.catalog())
  let ids = r.scope().ids()
  guard judged(r, "review") is Object(finding) else { fail("no finding") }
  finding["confidence"] = 0.5
  let answered = @review.Verdict::read({
    "kind": "tide-xcode.verdict",
    "version": 1,
    "request": Json::string(r.digest()),
    "examined": [Json::string(ids[0])],
    "findings": [Json::object(finding)],
    "note": "INCOMPLETE REVIEW",
  })
  assert_eq(Array::from_fixed_array(answered.notes), [
    "note: INCOMPLETE REVIEW", "findings[0].confidence: 0.5",
  ])
  // A verdict with none says nothing of them, so a record sealed before they
  // were kept is intact still.
  assert_eq(get(ToJson::to_json(verdict(r, [])), "notes"), Json::null())
  // The record keeps them, its seal too, read back; the review is judged by
  // what `examined` lists, its finding kept and each capture left named.
  let record = @review.Record::new(
    r.digest(),
    r.revision(),
    "reviewer",
    answered,
  )
  let again = @review.Record::read(ToJson::to_json(record))
  assert_eq(again, record)
  assert_true(again.intact())
  assert_eq(again.findings.length(), 1)
  let o = outcome(r, Some(again))
  assert_eq(o.get("reviewer"), Some("incomplete"))
  for id in ids[1:] {
    assert_true(Json::object(o).stringify().contains(id), msg=id)
  }
}

///|
test "with nothing changed since the base, no review is needed" {
  let e = evidence("r1", covered("S", "s", [button("submit")]))
  let again = evidence("r2", covered("S", "s", [button("submit")]))
  let r = @review.request(again, Some(e), system(), @design.catalog())
  let o = outcome(r, None)
  assert_eq(o.get("reviewer"), Some("not_needed"))
  assert_eq(o.get("status"), Some("pass"))
}

///|
test "partial evidence is blocked by the platform it left out alone, and says nothing of that platform's base captures" {
  let phones = covered("S", "s", [button("submit")])
  let mac = capture(
    "S",
    "s",
    [button("submit")],
    platform="macOS",
    host="macOS",
  )
  guard @review.drawn("r2", [], left_out=[MacOS]) is Object(file) else {
    fail("no object")
  }
  file["captures"] = Json::array(phones)
  let partial = @review.Evidence::read(Json::object(file), "the evidence")
  let base = evidence("r1", [..phones, mac]).without(partial.left_out)
  let r = @review.request(partial, Some(base), system(), @design.catalog())
  assert_eq(r.scope().removed, [])
  // The request says so under its digest, and reads back.
  assert_eq(@review.Request::read(ToJson::to_json(r)).1, "r2")
  let o = outcome(r, None)
  assert_eq(o.get("status"), Some("blocked"))
  assert_eq(
    o.get("blocking"),
    Some([
      "macOS was not drawn: this evidence is partial, of the platforms `evidence --platform` named alone. Run `evidence` without `--platform` and review the whole evidence it writes",
    ]),
  )
}

///|
test "an iPhone capture the macOS host drew is historical: no rule, scope or review reads it, and the check is blocked" {
  let base = evidence("r1", covered("S", "s", [button("submit")]))
  // The same images, now drawn by AppKit or naming no host.
  let appkit = covered("S", "s", [button("submit")]).map(c => {
    guard c is Object(o) else { c }
    let o = o.copy()
    o["host"] = "macOS"
    Json::object(o)
  })
  let mac = capture(
    "S",
    "s",
    [button("submit")],
    platform="macOS",
    host="macOS",
  )
  let current = evidence("r2", [..appkit, mac])
  assert_eq(current.captures().map(c => c.id()), [
    "S/s@macOS,390x844,light,en,large",
  ])
  assert_eq(current.historical().length(), 4)
  assert_eq(
    current.historical()[0],
    (
      "S/s@iOS,390x844,light,en,large", "an iPhone screen the macOS host drew, where only an iOS host renders iOS: historical, evidence of nothing now. Capture it again on the iOS host (`tide-xcode host <dir> captures --platform iOS`)",
    ),
  )
  let r = @review.request(current, Some(base), system(), @design.catalog())
  assert_eq(r.scope().ids(), ["S/s@macOS,390x844,light,en,large"])
  let o = outcome(r, None)
  assert_eq(o.get("status"), Some("blocked"))
  guard o.get("blocking") is Some(Array(why)) else { fail("no blocking") }
  assert_eq(
    why[0],
    "`S/s@iOS,390x844,light,en,large` is an iPhone screen the macOS host drew, where only an iOS host renders iOS: historical, evidence of nothing now. Capture it again on the iOS host (`tide-xcode host <dir> captures --platform iOS`), or leave it out of this revision's evidence",
  )
  // Naming no host is no provenance either.
  let unnamed = covered("S", "s", [button("submit")]).map(c => {
    guard c is Object(o) else { c }
    let o = o.copy()
    o.remove("host")
    Json::object(o)
  })
  assert_eq(evidence("r3", unnamed).captures(), [])
}

///|
test "target size: with iOS and macOS declared, a 28 pt control passes on the Mac and is a warning on iPhone" {
  let system = @tokens.read({
    "kind": "tide-xcode.design-system",
    "version": 1,
    "platforms": ["iOS", "macOS"],
    "variants": {
      "locales": ["en"],
      "appearances": ["light", "dark"],
      "text_sizes": ["large", "accessibility3"],
    },
    "controls": { "minimum_target": 44, "mac_control_size": "regular" },
  })
  let control = button("page.next")
  control["frame"] = [8, 8, 28, 28]
  let targets = (platform : String) => {
    let e = evidence("r1", [
      capture("S", "s", [control], platform~, host=platform),
    ])
    @review.run(e.captures(), [], system)
    .map(f => f.finding().key())
    .filter(k => k.has_prefix("target_size"))
  }
  assert_eq(targets("macOS"), [])
  assert_eq(targets("iOS"), ["target_size:S/s#page.next"])
}

///|
test "light/dark: a token naming a system color matches what the platform draws, and the fix names a system color" {
  let system = @tokens.read({
    "kind": "tide-xcode.design-system",
    "version": 1,
    "platforms": ["iOS", "macOS"],
    "variants": {
      "locales": ["en"],
      "appearances": ["light", "dark"],
      "text_sizes": ["large", "accessibility3"],
    },
    "colors": {
      "text.primary": { "light": "label", "dark": "label" },
      "text.secondary": { "light": "secondaryLabel", "dark": "secondaryLabel" },
      "surface.row": {
        "light": "secondarySystemGroupedBackground",
        "dark": "secondarySystemGroupedBackground",
      },
    },
    "controls": { "minimum_target": 44 },
  })
  let row = (fg : String, bg : String) => {
    let e = text("row")
    e["foreground"] = Json::string(fg)
    e["background"] = Json::string(bg)
    e
  }
  let off = (element, platform : String) => {
    let e = evidence("r1", [
      capture("S", "s", [element], appearance="dark", platform~, host=platform),
    ])
    @review.run(e.captures(), [], system)
    .filter(f => f.finding().key().has_prefix("off_token"))
    .map(f => f.finding())
  }
  // iOS dark: label white on the grouped row's #1C1C1E; secondaryLabel,
  // 235,235,245 at 0.6 over it, is #98989F.
  assert_eq(off(row("#FFFFFF", "#1C1C1E"), "iOS"), [])
  assert_eq(off(row("#98989F", "#1C1C1E"), "iOS"), [])
  // The Mac's dark row is #1E1E1E, its label white at 0.847: #DDDDDD.
  assert_eq(off(row("#DDDDDD", "#1E1E1E"), "macOS"), [])
  // Black rows in dark are no token: #000000 is the system's
  // `systemBackground` there, which the fix names.
  let found = off(row("#FFFFFF", "#000000"), "iOS")
  assert_eq(found.map(f => f.key()), ["off_token:S/s#row"])
  guard ToJson::to_json(found[0]) is Object(o) &&
    o.get("fix") is Some(String(fix)) else {
    fail("no fix")
  }
  assert_true(fix.contains("`systemBackground`"), msg=fix)
}

///|
test "a scenario whose drawing ended its host's app is uncovered: the evidence names it with the crash, and the check is blocked" {
  let crash = "the iOS host's app has ended in `open`, of session capture-add-sheet-iphone-light, scenario add-sheet, variant iphone-light: EXC_BAD_ACCESS (SIGSEGV); report: /r/tide-ios-host-1.ips"
  let uncovered : Array[@review.Uncovered] = [
    { state: "add-sheet", host: "iOS", why: crash, },
  ]
  let file = @review.drawn("r1", [], uncovered~)
  guard file is Object(o) && o.get("uncovered") is Some(Array(listed)) else {
    fail("no uncovered in \{file.stringify()}")
  }
  assert_eq(listed.length(), 1)
  // The drawn captures beside it read as ever.
  let read = @review.Evidence::read(
    {
      "kind": "tide-xcode.evidence",
      "version": 1,
      "revision": "r1",
      "captures": Json::array(covered("S", "s", [button("submit")])),
      "uncovered": Json::array(listed),
    },
    "the evidence",
  )
  assert_eq(read.uncovered(), uncovered)
  assert_eq(read.captures().length(), 4)
  let r = @review.request(read, None, system(), @design.catalog())
  guard ToJson::to_json(r) is Object(body) &&
    body.get("uncovered") is Some(Array(said)) else {
    fail("the request names no uncovered scenario")
  }
  assert_eq(said.length(), 1)
  let o = outcome(r, None)
  assert_eq(o.get("status"), Some("blocked"))
  guard o.get("blocking") is Some(Array(why)) else { fail("no blocking") }
  assert_eq(
    why[0],
    "the scenario `add-sheet` was not drawn on the iOS host: \{crash}. Correct what ended the app (ADR 0021), then run `evidence` again",
  )
  // Evidence without one is written and read as before.
  guard @review.drawn("r1", []) is Object(plain) else { fail("no object") }
  assert_eq(plain.get("uncovered"), None)
}

///|
test "a scenario whose capture does not show what it expects is failing: the evidence names it with the host's reason, and the check is blocked" {
  let why = "detail-end is scrolled to detail.note, which its capture does not show"
  let failing : Array[@review.Failing] = [
    { state: "detail-end", host: "macOS", why, },
  ]
  let file = @review.drawn("r1", [], failing~)
  guard file is Object(o) && o.get("failing") is Some(Array(listed)) else {
    fail("no failing in \{file.stringify()}")
  }
  let read = @review.Evidence::read(
    {
      "kind": "tide-xcode.evidence",
      "version": 1,
      "revision": "r1",
      "captures": Json::array(covered("S", "s", [button("submit")])),
      "failing": Json::array(listed),
    },
    "the evidence",
  )
  assert_eq(read.failing(), failing)
  let r = @review.request(read, None, system(), @design.catalog())
  guard ToJson::to_json(r) is Object(body) &&
    body.get("failing") is Some(Array(said)) else {
    fail("the request names no failing scenario")
  }
  assert_eq(said.length(), 1)
  let o = outcome(r, None)
  assert_eq(o.get("status"), Some("blocked"))
  guard o.get("blocking") is Some(Array(blocking)) else { fail("no blocking") }
  assert_eq(
    blocking[0],
    "the scenario `detail-end` fails on the macOS host: \{why}. Its capture is not the screen it names: correct the scenario until its capture shows what it expects, then run `evidence` again",
  )
  // Evidence without one is written and read as before.
  guard @review.drawn("r1", []) is Object(plain) else { fail("no object") }
  assert_eq(plain.get("failing"), None)
  // And a review request of it names none, so its digest is as before.
  let clean = @review.Evidence::read(
    {
      "kind": "tide-xcode.evidence",
      "version": 1,
      "revision": "r1",
      "captures": Json::array(covered("S", "s", [button("submit")])),
    },
    "the evidence",
  )
  guard ToJson::to_json(
      @review.request(clean, None, system(), @design.catalog()),
    )
    is Object(body) else {
    fail("no request body")
  }
  assert_eq(body.get("failing"), None)
}

///|
test "a capture whose screen runs past it says how far, the evidence names its state and variants, and the review request carries it to the reviewer" {
  let long = (text_size : String, below : Double) => {
    guard capture("Jar", "detail", [button("save")], text_size~) is Object(o) else {
      fail("no capture")
    }
    o["beyond"] = { "above": 0, "below": Json::number(below) }
    if below > 100 {
      o["mapless"] = true
    }
    Json::object(o)
  }
  // A sideways row of pages names what lies past its edge, left and right.
  guard capture("Jar", "pages", [button("save")]) is Object(pages) else {
    fail("no capture")
  }
  pages["beyond"] = { "above": 0, "below": 0, "left": 0, "right": 4800 }
  let read = evidence("r1", [
    long("large", 40),
    long("accessibility3", 812),
    capture("Jar", "empty", [button("save")]),
    Json::object(pages),
  ])
  assert_eq(read.captures().map(c => c.beyond), [
    Some({ above: 0, below: 40, left: 0, right: 0, }),
    Some({ above: 0, below: 812, left: 0, right: 0, }),
    None,
    Some({ above: 0, below: 0, left: 0, right: 4800, }),
  ])
  assert_eq(read.beyond(), [
    {
      state: "detail",
      variants: [
        "iOS,390x844,light,en,large", "iOS,390x844,light,en,accessibility3",
      ],
    },
    { state: "pages", variants: ["iOS,390x844,light,en,large"], },
  ])
  // A live map without its tiles is named the same way.
  assert_eq(read.mapless(), [
    { state: "detail", variants: ["iOS,390x844,light,en,accessibility3"], },
  ])
  // The reviewer's own copy, its elements moved out, keeps it.
  let request = ToJson::to_json(
    @review.request(read, None, system(), @design.catalog()),
  )
  let asked = @review.VerdictRequest::new(request, "/d")
  guard @input.parse(asked.parts[0], "the verdict request")
    is {
      "scope": [
        Object(mapped),
        { "beyond": beyond, "mapless": True, .. },
        Object(whole),
        { "beyond": sideways, .. },
      ],
      "instructions": String(told),
      ..
    } else {
    fail("no scope")
  }
  assert_eq(beyond, { "above": 0, "below": 812 })
  assert_eq(sideways, { "above": 0, "below": 0, "left": 0, "right": 4800 })
  assert_eq(whole.get("beyond"), None)
  assert_eq(mapped.get("mapless"), None)
  assert_true(told.contains("`beyond`") && told.contains("`mapless`"), msg=told)
}

///|
test "an ID several elements of one capture share is named, with how many carry it and where: a container's ID SwiftUI gave each element inside it" {
  let image = (id : String) => {
    let e = text(id)
    e["role"] = "image"
    e
  }
  let part = (id : String) => {
    let e = button(id)
    e["part"] = true
    e
  }
  let bar = () => {
    let e = button("navigation-bar")
    e["role"] = "toolbar"
    e
  }
  let read = evidence("r1", [
    // The VStack named `a` holds `b` and `c`: both came out `a`.
    capture("Shed", "list", [button("a"), button("a"), text("title")]),
    capture("Shed", "list", [button("a"), button("a"), text("a")], locale="sv"),
    // A later capture with fewer of them leaves the most as it was.
    capture("Shed", "list", [button("a"), button("a")], locale="de"),
    // The system's own names, a stock control's parts and the symbol an
    // image is drawn from repeat by right.
    capture("Shed", "detail", [
      text("navigation-title"),
      text("navigation-title"),
      bar(),
      bar(),
      button("count"),
      part("count"),
      part("count"),
      image("flame.fill"),
      image("flame.fill"),
    ]),
  ])
  assert_eq(read.shared(), [
    {
      state: "list",
      id: "a",
      elements: 3,
      variants: [
        "iOS,390x844,light,en,large", "iOS,390x844,light,sv,large", "iOS,390x844,light,de,large",
      ],
    },
  ])
}

///|
test "a stock control's part, a stepper's arrow or a scroller's, is named by its control and sized by the system" {
  // A Mac stepper's arrow, 13 by 10 pt, named as its stepper is.
  let arrow : Map[String, Json] = {
    "id": "button",
    "role": "button",
    "label": "Servings: 4",
    "frame": [221, 200, 13, 10],
    "part": true,
  }
  let toolbar : Map[String, Json] = {
    "id": "toolbar",
    "role": "toolbar",
    "frame": [0, 0, 390, 52],
  }
  let rules = (platform : String) => {
    found([capture("S", "s", [toolbar, arrow], platform~, host=platform)]).filter(f => {
        !f.0.has_prefix("coverage")
      },
    )
  }
  assert_eq(rules("macOS"), [])
  assert_eq(rules("iOS"), [])
  // Its control unnamed, the part is too: the app's to name.
  arrow.remove("label")
  assert_eq(rules("macOS"), [("label:S/s#button", "error")])
}

///|
test "a Form Toggle's switch, read as its part, adds no label finding on iOS or iPadOS" {
  // As the iOS host reads it in a simulator: the row, named, and the
  // UISwitch iOS draws in it, 51 by 31 pt, named as its row is.
  let row : Map[String, Json] = {
    "id": "share-sara",
    "role": "toggle",
    "label": "Sara",
    "frame": [20, 134, 780, 44],
  }
  let switch_ : Map[String, Json] = {
    "id": "toggle",
    "role": "toggle",
    "label": "Sara",
    "frame": [731, 140.5, 51, 31],
    "part": true,
  }
  for platform in ["iOS", "iPadOS"] {
    let findings = found([
      capture("S", "s", [row, switch_], platform~, host="iOS"),
    ]).filter(f => f.0.has_prefix("label") || f.0.has_prefix("target_size"))
    assert_eq(findings, [])
  }
}

///|
test "a platform whose host failed is not covered: the evidence keeps the other platforms' captures, names the failed one with its cause, and the check is blocked" {
  let cause = "the iOS host captured nothing: `tide-host captures …` exited 1 after 136.3s: error: no window; its log is /p/.build/tide/check/logs/evidence-iOS.log"
  let failed : Array[@review.Failed] = [
    { platform: IPadOS, host: "iOS", why: cause, },
  ]
  let file = @review.drawn("r1", [], failed~)
  guard file is Object(o) && o.get("failed") is Some(Array(listed)) else {
    fail("no failed in \{file.stringify()}")
  }
  assert_eq(
    Json::array(listed).stringify(),
    "[{\"platform\":\"iPadOS\",\"host\":\"iOS\",\"why\":\{Json::string(cause).stringify()}}]",
  )
  // The Mac's captures beside it are evidence as ever.
  o["captures"] = Json::array([
    capture("S", "s", [button("submit")], platform="macOS", host="macOS"),
  ])
  let read = @review.Evidence::read(Json::object(o), "the evidence")
  assert_eq(read.failed, FixedArray::from_array(failed))
  assert_eq(read.captures().length(), 1)
  let r = @review.request(read, None, system(), @design.catalog())
  guard ToJson::to_json(r) is Object(body) &&
    body.get("failed") is Some(Array(said)) &&
    body.get("scope") is Some(Array(scope)) else {
    fail("the request names no failed platform")
  }
  assert_eq((said.length(), scope.length()), (1, 1))
  // The request reads back: its digest holds over what it names.
  assert_eq(@review.Request::read(ToJson::to_json(r)).1, "r1")
  let o = outcome(r, None)
  assert_eq(o.get("status"), Some("blocked"))
  guard o.get("blocking") is Some(Array(why)) else { fail("no blocking") }
  assert_true(
    why.contains(
      Json::string(
        "iPadOS is not covered: its iOS host drew nothing: \{cause}. Correct what the host's log names, then run `evidence` again",
      ),
    ),
    msg=Json::array(why).stringify(),
  )
  // Evidence without one is written and read as before.
  guard @review.drawn("r1", []) is Object(plain) else { fail("no object") }
  assert_eq(plain.get("failed"), None)
}

///|
/// The `unjudged` of `captures`: each rule, and how many of how many.
fn unjudged(captures : Array[Json]) -> Array[(String, Int32, Int32)] raise {
  @review.unjudged(evidence("r1", captures).captures()).map(u => {
    (u.rule, u.elements, u.of)
  })
}

///|
test "contrast: a control's label is judged as a text is, and text of unknown size only where every size answers alike" {
  let keys = (e : Map[String, Json]) => {
    found([capture("S", "s", [e])]).filter(f => f.0.has_prefix("contrast"))
  }
  let row = button("row")
  row["points"] = 13
  row["foreground"] = "#9B9B9B"
  row["background"] = "#FFFFFF"
  assert_eq(keys(row), [("contrast:S/s#row", "error")])
  // A stock control's part is the system's.
  row["part"] = true
  assert_eq(keys(row), [])
  // #8E8E93 is 3.27:1, enough for large text alone; #9B9B9B 2.78:1, for none.
  let unsized = text("hint")
  unsized.remove("points")
  unsized["foreground"] = "#8E8E93"
  assert_eq(keys(unsized), [])
  assert_eq(
    unjudged([capture("S", "s", [unsized])]).filter(u => u.0 == "contrast"),
    [("contrast", 1, 1)],
  )
  unsized["foreground"] = "#9B9B9B"
  assert_eq(keys(unsized), [("contrast:S/s#hint", "error")])
}

///|
test "contrast: a control's fix says a drawing beside its words goes in a Canvas, a text's does not" {
  let says = (e : Map[String, Json]) => {
    e["points"] = 13
    e["foreground"] = "#9B9B9B"
    e["background"] = "#FFFFFF"
    @review.run(
      evidence("r1", [capture("S", "s", [e])]).captures(),
      [],
      system(),
    )
    .map(f => f.finding())
    .filter(f => f.key().has_prefix("contrast"))
    .map(f => {
      ToJson::to_json(f) is Object({ "fix": String(fix), .. }) &&
      fix.contains("`Canvas`")
    })
  }
  assert_eq(says(button("row")), [true])
  assert_eq(says(text("hint")), [false])
}

///|
test "contrast: small text measured a tenth or less under its need is unjudged, further under an error" {
  // On white #7C7C7C is 4.20:1, #858585 3.69:1; the need is 4.5:1.
  let near = text("near")
  near["foreground"] = "#7C7C7C"
  near["measured"] = true
  let far = near.copy()
  far["id"] = "far"
  far["foreground"] = "#858585"
  let exact = near.copy()
  exact["id"] = "exact"
  exact["measured"] = false
  // #9B9B9B, 2.78:1 where large text needs 3:1: its strokes are drawn whole.
  let large = near.copy()
  large["id"] = "large"
  large["points"] = 20
  large["foreground"] = "#9B9B9B"
  let captures = [capture("S", "s", [near, far, exact, large])]
  assert_eq(
    found(captures).filter(f => f.0.has_prefix("contrast")).map(f => f.0),
    ["contrast:S/s#far", "contrast:S/s#exact", "contrast:S/s#large"],
  )
  assert_eq(unjudged(captures).filter(u => u.0 == "contrast"), [
    ("contrast", 1, 4),
  ])
}

///|
test "contrast: an empty field is judged by its prompt, one whose color is not told is unjudged" {
  // As the iOS host reads a stock prompt in light.
  let empty : Map[String, Json] = {
    "id": "title",
    "role": "text_field",
    "label": "Title",
    "text": "",
    "prompt": "New Item",
    "points": 17,
    "foreground": "#C5C5C8",
    "background": "#FFFFFF",
    "measured": true,
  }
  let keys = (e : Map[String, Json]) => {
    found([capture("S", "s", [e])])
    .filter(f => f.0.has_prefix("contrast"))
    .map(f => f.0)
  }
  let counted = (e : Map[String, Json]) => {
    unjudged([capture("S", "s", [e])]).filter(u => u.0 == "contrast")
  }
  assert_eq(keys(empty), ["contrast:S/s#title"])
  let reads = empty.copy()
  reads["foreground"] = "#5C5C61"
  assert_eq((keys(reads), counted(reads)), ([], []))
  let untold = empty.copy()
  untold.remove("foreground")
  assert_eq((keys(untold), counted(untold)), ([], [("contrast", 1, 1)]))
  // With no prompt an empty field shows nothing to judge.
  untold.remove("prompt")
  assert_eq((keys(untold), counted(untold)), ([], []))
}

///|
test "unjudged: what a rule lacks to judge is counted, so no finding is not read as a pass" {
  assert_eq(unjudged([capture("S", "s", [text("title")])]), [])
  let bare : Map[String, Json] = { "id": "bare", "role": "text", "text": "Hi" }
  let measured = text("title")
  measured["measured"] = true
  measured["foreground"] = "#1D1D1F"
  let disabled = bare.copy()
  disabled["enabled"] = false
  disabled["points"] = 17
  let captures = [capture("S", "s", [measured, bare, disabled])]
  assert_eq(unjudged(captures), [
    ("contrast", 1, 2),
    ("off_token", 1, 1),
    ("type_scale", 1, 3),
    ("readable_width", 1, 3),
    ("text_scaling", 1, 3),
  ])
  // Its measured color is no token's, and is not judged as one.
  assert_eq(found(captures).filter(f => f.0.has_prefix("off_token")), [])
}

///|
test "unjudged: a container whose fill a bar took is counted under off_token; one in a bar or a sidebar is the system's" {
  let open = el("open", "container", [16, 200, 361, 78])
  open["background"] = "#F8F8F9"
  let captures = [
    capture("S", "s", [
      el("bar", "toolbar", [0, 62, 393, 54]),
      el("in-bar", "container", [10, 70, 40, 40]),
      el("sidebar", "sidebar", [0, 120, 10, 700]),
      el("glass", "container", [0, 130, 10, 40]),
      el("faded", "container", [16, -37.5, 361, 78]),
      open,
    ]),
  ]
  assert_eq(unjudged(captures), [("off_token", 1, 2)])
  // The same fill in the open is the app's.
  assert_eq(
    found(captures).filter(f => f.0.has_prefix("off_token")).map(f => f.0),
    ["off_token:S/s#open"],
  )
}

///|
test "contrast: the header of an iPhone's section is an error that says how the app colors it" {
  // As the iOS host reads it: a text in its cell, a `container` of a heading.
  let header = text("header")
  header["foreground"] = "#7F7F85"
  header["background"] = "#F2F2F7"
  header["frame"] = [16, 168, 361, 40]
  let cell : Map[String, Json] = {
    "id": "cell",
    "role": "container",
    "heading": true,
    "frame": [16, 168, 361, 40],
  }
  let row = cell.copy()
  row["heading"] = false
  let says_how = (cell : Map[String, Json], platform : String) => {
    let e = evidence("r1", [
      capture("S", "s", [cell, header], platform~, host=platform),
    ])
    @review.run(e.captures(), [], system())
    .map(f => f.finding())
    .filter(f => f.key() == "contrast:S/s#header")
    .map(f => {
      ToJson::to_json(f) is Object({ "fix": String(fix), .. }) &&
      fix.contains("header: {")
    })
  }
  assert_eq(says_how(cell, "iOS"), [true])
  assert_eq(says_how(row, "iOS"), [false])
  assert_eq(says_how(cell, "macOS"), [false])
  // In a color of the app's that reads, it is none.
  header["foreground"] = "#5C5C61"
  assert_eq(says_how(cell, "iOS"), [])
}

///|
test "contrast: a Mac sidebar's section header is macOS's, counted unjudged; text beside it is judged" {
  let sidebar : Map[String, Json] = {
    "id": "sidebar",
    "role": "sidebar",
    "frame": [0, 0, 280, 900],
  }
  let header = text("header")
  header["heading"] = true
  header["foreground"] = "#B4B4B4"
  header["frame"] = [14, 54, 37, 14]
  let row = header.copy()
  row["id"] = "row"
  row["heading"] = false
  let outside = header.copy()
  outside["id"] = "outside"
  outside["frame"] = [600, 54, 37, 14]
  let on = (platform : String) => {
    capture("S", "s", [sidebar, header, row, outside], platform~, host=platform)
  }
  let keys = (platform : String) => {
    found([on(platform)]).filter(f => f.0.has_prefix("contrast")).map(f => f.0)
  }
  assert_eq(keys("macOS"), ["contrast:S/s#row", "contrast:S/s#outside"])
  assert_eq(keys("iOS"), [
    "contrast:S/s#header", "contrast:S/s#row", "contrast:S/s#outside",
  ])
  assert_eq(unjudged([on("macOS")]), [("contrast", 1, 3)])
}

///|
/// The question `review run` asks of what the next reviewer found on `r`
/// after `last`, and the record its answer, the pairs `said`, makes.
fn restating(
  r : @review.Request,
  findings : Array[Json],
  last : @review.Record,
  said : Array[(Int32, Int32)],
) -> (Json, @review.Record) raise {
  let (_, _, captures) = @review.Request::read(ToJson::to_json(r))
  guard @review.Restatement::new(
      verdict(r, findings),
      captures~,
      plan=@review.plan_of(ToJson::to_json(r)),
      last~,
    )
    is Some(question) else {
    fail("no question")
  }
  let restated = question.read(restated_answer(said))
  (
    @input.parse(question.text, "the question"),
    reviewed(r, findings, last~, restated~),
  )
}

///|
/// The candidates of each finding the question asks of.
fn candidates(question : Json) -> Array[Json?] {
  guard question is Object({ "findings": Array(asked), .. }) else { [] }
  asked.map(f => {
    guard f is Object(f) else { None }
    f.get("candidates")
  })
}

///|
/// A reviewer's answer that pairs each finding with a standing one.
fn restated_answer(pairs : Array[(Int32, Int32)]) -> Json {
  {
    "kind": "tide-xcode.restated",
    "version": 1,
    "restated": Json::array(
      pairs.map(p => {
        (
          {
            "finding": Json::number(p.0.to_double()),
            "standing": Json::number(p.1.to_double()),
          } : Json)
      }),
    ),
  }
}

///|
/// The findings a trial's two reviews made on the list of an app, in short:
/// `judged` on `element` of `capture`, the entry `guidance`.
fn on(
  r : @review.Request,
  capture : String,
  element : String?,
  guidance : String,
  severity~ : String = "review",
) -> Json {
  guard judged(r, severity, guidance~, capture~) is Object(f) else {
    Json::null()
  }
  f["element"] = match element {
    Some(e) => Json::string(e)
    None => Json::null()
  }
  Json::object(f)
}

///|
test "a fault the next reviewer names on another element, entry or platform is listed once, as first judged" {
  let ios = "list/loaded@iOS,390x844,light,en,large"
  let mac = "list/loaded@macOS,1440x900,light,en,large"
  let r = @review.request(
    evidence("r1", [
      capture("list", "loaded", [button("day.12-1")]),
      capture(
        "list",
        "loaded",
        [text("month")],
        platform="macOS",
        size="1440x900",
        host="macOS",
      ),
      capture("list", "empty", [button("add")]),
    ]),
    None,
    system(),
    @design.catalog(),
  )
  let empty = "list/empty@iOS,390x844,light,en,large"
  let last = reviewed(r, [
    on(r, ios, Some("day.12-1"), "AD-145"),
    on(r, empty, Some("add"), "AD-194"),
  ])
  let found = [
    // The blank boxes again: on another day, as a warning, and on the Mac.
    on(r, ios, Some("day.12-20"), "AD-145", severity="warning"),
    on(r, mac, None, "AD-145"),
    // What VoiceOver says of that day is another fault.
    on(r, ios, Some("day.12-20"), "AD-082"),
    // The cut button, on no element and by another entry.
    on(r, empty, None, "AD-145"),
  ]
  let (question, record) = restating(r, found, last, [(0, 0), (1, 0), (3, 1)])
  let o = outcome(r, Some(record))
  guard o.get("review") is Some(Array(items)) else { fail("no review") }
  assert_eq(o.get("warnings"), Some([]))
  assert_eq(
    items.map(i => {
      guard i is Object(i) else { None }
      i.get("key")
    }),
    [
      Some("reviewer:AD-145:list/loaded#day.12-1"),
      Some("reviewer:AD-194:list/empty#add"),
      Some("reviewer:AD-082:list/loaded#day.12-20"),
    ],
  )
  // Each is asked against the standing ones of its own screen, by
  // its words, with no severity to lead the answer.
  assert_true(!question.stringify().contains("severity"))
  assert_eq(candidates(question), Array::make(4, Some([0, 1])))
  // An answer that says none restates leaves every finding in the list.
  let (_, record) = restating(r, found, last, [])
  guard outcome(r, Some(record)).get("warnings") is Some(Array([_])) else {
    fail("the warning is not listed")
  }
}

///|
test "a fault the next reviewer cites on another state of its screen is listed once; another screen's, or a redrawn picture's, is no candidate" {
  let request = (redrawn : String) => {
    let list = (state, platform, digest) => {
      let shown = [button("shoots")]
      capture("list", state, shown, platform~, host=platform, digest~)
    }
    @review.request(
      evidence("r", [
        list("many", "macOS", "d1"),
        list("many", "iOS", "d1"),
        list("long", "iOS", redrawn),
        list("loaded", "macOS", "d1"),
        list("loaded", "iOS", "d1"),
        capture("detail", "many", [button("delete")]),
      ]),
      None,
      system(),
      @design.catalog(),
    )
  }
  let r = request("d1")
  guard r.scope().ids() is [many_mac, many, long, loaded_mac, loaded, detail] else {
    fail("another scope")
  }
  let last = reviewed(r, [
    on(r, many_mac, Some("shoots"), "AD-145"),
    on(r, many, None, "AD-145"),
    on(r, long, None, "AD-190"),
  ])
  let found = [
    on(r, loaded_mac, Some("shoots"), "AD-010"),
    on(r, loaded, None, "AD-076"),
    on(r, many, None, "AD-190"),
    on(r, detail, None, "AD-190"),
  ]
  let (question, record) = restating(r, found, last, [(0, 0), (1, 1), (2, 2)])
  assert_eq(candidates(question), Array::make(3, Some([0, 1, 2])))
  assert_eq(record.restated.length(), 3)
  assert_eq(record.findings.map(f => f.key()), [
    "reviewer:AD-145:list/many#shoots", "reviewer:AD-145:list/many#", "reviewer:AD-190:list/long#",
    "reviewer:AD-190:detail/many#",
  ])
  // The long list drawn anew: what stood on it is no candidate.
  let (question, _) = restating(request("d2"), found, last, [])
  assert_eq(candidates(question), Array::make(3, Some([0, 1])))
}

///|
test "no restatement is asked of a fault named by its parts, on a changed capture or on a screen with none standing" {
  let request = (digest : String) => {
    @review.request(
      evidence(
        "r",
        [
          ..covered("S", "s", [button("submit")], digest~),
          ..covered("T", "t", [button("send")]),
        ],
      ),
      None,
      system(),
      @design.catalog(),
    )
  }
  let r = request("d1")
  let last = reviewed(r, [judged(r, "review")])
  let asked = (r : @review.Request, finding : Json) => {
    let (_, _, captures) = @review.Request::read(ToJson::to_json(r))
    @review.Restatement::new(
      verdict(r, [finding]),
      captures~,
      plan=@review.plan_of(ToJson::to_json(r)),
      last~,
    )
    is Some(_)
  }
  let s = r.scope().ids()[0]
  let t = r.scope().ids()[4]
  assert_true(asked(r, on(r, s, Some("title"), "AD-006")))
  assert_true(!asked(r, judged(r, "warning")))
  assert_true(!asked(r, on(r, t, Some("title"), "AD-006")))
  // The signature's finding rests on the plan: none may hide it.
  assert_true(!asked(r, on(r, s, None, "AD-148")))
  let changed = request("d2")
  assert_true(!asked(changed, on(changed, s, Some("title"), "AD-006")))
}

///|
test "a restated list that pairs a finding with no candidate, or twice, is refused" {
  let r = @review.request(
    evidence("r1", covered("S", "s", [button("submit")])),
    None,
    system(),
    @design.catalog(),
  )
  let s = r.scope().ids()[0]
  let last = reviewed(r, [
    on(r, s, Some("submit"), "AD-006"),
    on(r, s, Some("title"), "AD-075"),
  ])
  let (_, _, captures) = @review.Request::read(ToJson::to_json(r))
  let found = verdict(r, [on(r, s, None, "AD-006")])
  guard @review.Restatement::new(
      found,
      captures~,
      plan=@review.plan_of(ToJson::to_json(r)),
      last~,
    )
    is Some(question) else {
    fail("no question")
  }
  assert_eq(question.read(restated_answer([(0, 1)])).length(), 1)
  let refused = (json : Json) => {
    try {
      question.read(json) |> ignore
      ""
    } catch {
      @input.BadInput(m) => m
      _ => "other"
    }
  }
  for
    c in [
      (restated_answer([(0, 2)]), "no candidate"),
      (restated_answer([(0, 0), (0, 1)]), "again"),
      ({ "kind": "tide-xcode.restated", "version": 1 }, "lacks `restated`"),
      (
        {
          "kind": "tide-xcode.restated",
          "version": 1,
          "restated": [{ "finding": 0.5, "standing": 0 }],
        },
        "no whole number",
      ),
    ] {
    assert_true(refused(c.0).contains(c.1), msg=refused(c.0))
  }
}

///|
test "the restatement question holds the standing findings that are candidates, and no other" {
  let r = @review.request(
    evidence(
      "r1",
      [
        ..covered("S", "s", [button("submit")]),
        ..covered("T", "t", [button("send")]),
      ],
    ),
    None,
    system(),
    @design.catalog(),
  )
  let t = r.scope().ids()[4]
  let last = reviewed(r, [judged(r, "review"), on(r, t, Some("send"), "AD-006")])
  let (question, _) = restating(r, [on(r, t, None, "AD-006")], last, [])
  guard question is Object(q) && q.get("standing") is Some(Array(standing)) else {
    fail("no standing")
  }
  assert_eq(
    standing.map(s => {
      guard s is Object(s) else { (None, None) }
      (s.get("standing"), s.get("element"))
    }),
    [(Some(1), Some("send"))],
  )
}

///|
test "contrast: a chart's own text is in no element, and the chart is counted under unjudged, saying so" {
  // As the hosts read a Swift Charts `Chart` the app labels: one element,
  // its axis labels and annotations drawn in it and read by no host.
  let chart : Map[String, Json] = {
    "id": "laps",
    "role": "chart",
    "label": "Laps",
    "value": "8 laps, best 36.8",
    "frame": [16, 120, 358, 210],
  }
  for
    platform in [("iPadOS", "iOS", "1032x1376"), ("macOS", "macOS", "880x560")] {
    let captures = [
      capture(
        "S",
        "s",
        [chart, text("title")],
        platform=platform.0,
        host=platform.1,
        size=platform.2,
      ),
    ]
    assert_eq(found(captures).filter(f => f.0.has_prefix("contrast")), [])
    let counted = @review.unjudged(evidence("r1", captures).captures())
      .filter(u => u.rule == "contrast")
      .map(u => (u.elements, u.of, u.why.contains("chart")))
    assert_eq(counted, [(1, 2, true)])
  }
  // One hidden from VoiceOver shows nothing a rule reads.
  let hidden = chart.copy()
  hidden["hidden"] = true
  assert_eq(
    unjudged([capture("S", "s", [hidden])]).filter(u => u.0 == "contrast"),
    [],
  )
}

///|
test "the reviewer is told to cite first the entry that names a fault itself, before a general one" {
  let told = @review.instructions
  for
    line in [
      "look through `guidance` for one that names this very fault: cite that one first",
    ] {
    assert_true(told.contains(line), msg=line)
  }
}

///|
test "the reviewer is told a fix never caps Dynamic Type, which AD-074 makes the next reviewer's warning" {
  let told = @review.instructions
  for
    line in [
      "A `fix` names no remedy another entry you are given makes a fault", "AD-074 holds that words a person reads grow with the text size",
      "capping a text's Dynamic Type (`.dynamicTypeSize(...)`, a fixed font size) is never a fix for text a person reads",
      "moves them apart or grows the layout with the text",
    ] {
    assert_true(told.contains(line), msg=line)
  }
}

///|
test "the reviewer is told a text it measures under AD-075's contrast is a warning, whatever question it answers no to" {
  let told = @review.instructions
  for
    line in [
      "So is a text, or any part of one (its last word on a drawing), whose color you measure on the ground right there under what AD-075 asks, 4.5:1, or 3:1 at 18 pt and above or bold, whatever question of `rubric`",
      "small text short of it by 10% or less",
    ] {
    assert_true(told.contains(line), msg=line)
  }
}

///|
test "the reviewer is told to warn on the starter's list kept with no reason, as on a missing signature" {
  let told = @review.instructions
  for
    line in [
      "the check on every row, the line through a done item's name, and the split view's empty pane beside the list",
      "a to-do's reason is one only for a to-do list. \"As the starter's\" is none",
      "the shape of the item it opens is not the first screen's",
    ] {
    assert_true(told.contains(line), msg=line)
  }
  // Raised as the signature's is, so it never stands and none hides it.
  let at = told.find("the starter's list").unwrap()
  assert_true(
    told[at:].contains("AD-148 first in its `guidance` and its `element` null"),
  )
}

///|
test "the reviewer is told to warn on a leading control in every row whose meaning no label says, whatever the plan's reason" {
  let told = @review.instructions
  for
    line in [
      "a leading control in every row whose meaning no label says", "A reason in the plan is not on the screen",
      "A to-do's check needs no label",
    ] {
    assert_true(told.contains(line), msg=line)
  }
  // Raised as a kept habit's is: it never stands and none hides it.
  let at = told.find("A reason in the plan is not on the screen").unwrap()
  assert_true(told[at:].contains("AD-148 first in its `guidance`"))
}

///|
test "the reviewer is told to warn on a signature drawn in the sidebar beside an empty pane, as on a kept habit" {
  let told = @review.instructions
  for
    line in [
      "draws the plan's signature, or a grid, a chart or a drawing, in the split view's sidebar beside a pane that shows nothing opened",
      "a reason that speaks only of the empty pane does not answer it", "Raise nothing about it when the sidebar holds rows of words with at most a symbol each",
    ] {
    assert_true(told.contains(line), msg=line)
  }
  // Raised as a kept habit's is: it never stands and none hides it.
  let at = told.find("in the split view's sidebar beside a pane").unwrap()
  assert_true(
    told[at:].contains(
      "AD-148 first in its `guidance`, AD-164 after it, and its `element` null",
    ),
  )
}

///|
test "the reviewer is told to weigh a wide grid drawn at the phone's size over a window left half blank" {
  let told = @review.instructions
  for
    line in [
      "its cells no larger than the iPhone's", "more than half the window under it blank",
      "Raise nothing about it when the plan says what the room holds",
    ] {
    assert_true(told.contains(line), msg=line)
  }
}

///|
test "the reviewer is told that what lies beyond a capture is no finding, on any screen, and that a fault in what it shows is" {
  let told = @review.instructions
  for
    line in [
      "or that you could not judge the rest, is no finding by itself", "neither is a wish for another capture",
      "What a capture does show is judged in full, and so is what its first view leaves a person to scroll for",
      "a place on a drawing its words speak of", "cite AD-231 first",
    ] {
    assert_true(told.contains(line), msg=line)
  }
  assert_false(told.contains("say so in one `review` finding"))
}

///|
test "many_fits: `list-many` with nothing beyond its capture at `large` warns, per platform; one that scrolls there does not" {
  let many = (platform, size, text_size, below : Double?) => {
    let host = if platform == "macOS" { "macOS" } else { "iOS" }
    guard capture(
        "list",
        "list-many",
        [text("item-1")],
        platform~,
        host~,
        size~,
        text_size~,
      )
      is Object(o) else {
      Json::null()
    }
    if below is Some(below) {
      o["beyond"] = { "above": 0, "below": Json::number(below) }
    }
    Json::object(o)
  }
  let fits = (captures : Array[Json]) => {
    let e = evidence("r1", captures)
    @review.run(e.captures(), [], system())
    .filter(f => f.finding().key().has_prefix("many_fits:"))
    .map(f => (f.finding().key(), f.captures()))
  }
  // Darak's shelves: the iPad and the Mac hold all 18 books at `large`.
  assert_eq(
    fits([
      many("iPadOS", "1032x1376", "large", None),
      many("macOS", "880x560", "large", None),
      many("iPadOS", "1032x1376", "accessibility3", Some(400)),
    ]),
    [
      (
        "many_fits:list/list-many",
        [
          "list/list-many@iPadOS,1032x1376,light,en,large", "list/list-many@macOS,880x560,light,en,large",
        ],
      ),
    ],
  )
  // A list that scrolls at `large`, and one that fits only at a larger
  // text size than `large`'s, which no capture there asks of it.
  assert_eq(
    fits([
      many("iPadOS", "1032x1376", "large", Some(120)),
      many("macOS", "880x560", "large", Some(300)),
      many("iOS", "390x844", "accessibility1", None),
    ]),
    [],
  )
  // Takt's score pages, a sideways row of 30 of which five show at
  // `large`: what lies past the right edge is beyond it too. One that
  // shows every page, in either direction, has no `beyond` from its host
  // and still warns, as Darak's shelves above.
  guard many("iPadOS", "1032x1376", "large", None) is Object(pages) else {
    fail("no capture")
  }
  pages["beyond"] = { "above": 0, "below": 0, "left": 0, "right": 4800 }
  assert_eq(fits([Json::object(pages)]), [])
  // Another state that holds all it has is no list of many.
  guard capture("list", "list-loaded", [text("item-1")]) is loaded
  assert_eq(fits([loaded]), [])
  // Peenar's plan of a place shows the whole place by design
  // ("The place fills the screen edge to edge"); a collection's grid is
  // still judged.
  let followed = (kind : String, captures : Array[Json]) => {
    let reference = @review.Reference::read(
      "## Reference\n\nFollows: \{kind} (`tide-xcode help screens`).",
    )
    let e = evidence("r1", captures)
    @review.run(e.captures(), [], system(), reference?)
    .filter(f => f.finding().key().has_prefix("many_fits:"))
    .map(f => f.finding().key())
  }
  let whole = [many("macOS", "880x560", "large", None)]
  assert_eq(followed("a plan of a place", whole), [])
  assert_eq(followed("a collection", whole), ["many_fits:list/list-many"])
}

///|
test "an explained warning follows its fault onto a redrawn capture, named on another element; one of the entry on another state is the reviewer's to join" {
  // Kvasek's three reviews in the trial of 0.1.86: the Mac window's 16 pt margin,
  // AD-183, named on the chart, then on a text, then on a container, each
  // time on a capture the revision redrew.
  let request = (digest : String) => {
    let mac = (state : String, d : String) => {
      capture(
        "list",
        state,
        [text("text"), button("feeds.chart")],
        platform="macOS",
        host="macOS",
        size="880x560",
        digest=d,
      )
    }
    @review.request(
      evidence("r", [mac("list-loaded", digest), mac("list-empty", "d1")]),
      None,
      system(),
      @design.catalog(),
    )
  }
  let margin = (r : @review.Request, element : String) => {
    on(r, r.scope().ids()[0], Some(element), "AD-183", severity="warning")
  }
  let first = "reviewer:AD-183:list/list-loaded#feeds.chart"
  // The reviewer's warnings of an outcome, each its key and resolution.
  let judged_warnings = (o : Map[String, Json]) => {
    guard o.get("warnings") is Some(Array(warnings)) else { [] }
    warnings.filter_map(w => {
      guard w is Object({ "key": String(key), "resolution": r, .. }) &&
        key.has_prefix("reviewer:") else {
        None
      }
      Some((key, r))
    })
  }
  let v2 = request("d1")
  let last = reviewed(v2, [margin(v2, "feeds.chart")])
  let explained = [explanation(first)]
  let v3b = request("d2")
  let (question, record) = restating(v3b, [margin(v3b, "text")], last, [(0, 0)])
  assert_eq(candidates(question), [Some([0])])
  assert_eq(record.findings.map(f => f.key()), [first])
  let o = outcome(v3b, Some(record), explanations=explained)
  assert_eq(judged_warnings(o), [(first, "explained")])
  assert_eq(o.get("unused_explanations"), Some([]))
  // And on to the next revision, its record the last.
  // Unanswered, the redrawn picture's warning is its own, and open.
  let v4 = request("d3")
  let found = [margin(v4, "container-4")]
  for
    c in [
      ([(0, 0)], first, "explained"),
      ([], "reviewer:AD-183:list/list-loaded#container-4", "open"),
    ] {
    let (_, again) = restating(v4, found, record, c.0)
    assert_eq(again.findings.map(f => f.key()), [c.1])
    assert_eq(
      judged_warnings(outcome(v4, Some(again), explanations=explained)),
      [(c.1, Json::string(c.2))],
    )
  }
  // The same entry on another state is a candidate; answered a fault of
  // its own state, it is a new warning, and open.
  let empty = on(
    v3b,
    v3b.scope().ids()[1],
    Some("text"),
    "AD-183",
    severity="warning",
  )
  let (question, record) = restating(v3b, [empty], last, [])
  assert_eq(candidates(question), [Some([0])])
  let fresh = "reviewer:AD-183:list/list-empty#text"
  assert_eq(record.findings.map(f => f.key()), [fresh])
  assert_eq(
    judged_warnings(outcome(v3b, Some(record), explanations=explained)),
    [(fresh, Json::string("open"))],
  )
}

///|
test "an explained warning follows its fault onto another scenario of its screen, its picture redrawn or not; another screen's is no candidate" {
  // Iglu's r3 and r4 in the trial of 0.1.182: AD-074, the plan's labels
  // capped at xLarge, explained on the loaded list, then raised on the long
  // list and on the detail, the plan drawn the same in all three.
  let request = (loaded : String, long : String) => {
    @review.request(
      evidence("r", [
        capture("list", "list-loaded", [text("plan")], digest=loaded),
        capture("list", "list-long", [text("item-skins")], digest=long),
        capture("detail", "detail", [text("item-lamp")]),
      ]),
      None,
      system(),
      @design.catalog(),
    )
  }
  let capped = (r : @review.Request, n : Int32, element : String) => {
    on(r, r.scope().ids()[n], Some(element), "AD-074", severity="warning")
  }
  let first = "reviewer:AD-074:list/list-loaded#plan"
  let explained = [explanation(first)]
  let r3 = request("d1", "d1")
  let last = reviewed(r3, [capped(r3, 0, "plan")])
  let warned = (o : Map[String, Json]) => {
    guard o.get("warnings") is Some(Array(warnings)) else { [] }
    warnings.filter_map(w => {
      guard w is Object({ "key": String(key), "resolution": r, .. }) &&
        key.has_prefix("reviewer:") else {
        None
      }
      Some((key, r))
    })
  }
  // The loaded list redrawn, its warning past; or unchanged, standing, and
  // the long list redrawn.
  for digests in [("d2", "d1"), ("d2", "d2"), ("d1", "d2")] {
    let r4 = request(digests.0, digests.1)
    let found = [capped(r4, 1, "item-skins"), capped(r4, 2, "item-lamp")]
    let (question, record) = restating(r4, found, last, [(0, 0)])
    assert_eq(candidates(question), [Some([0])])
    let o = outcome(r4, Some(record), explanations=explained)
    assert_eq(warned(o), [
      (first, Json::string("explained")),
      ("reviewer:AD-074:detail/detail#item-lamp", Json::string("open")),
    ])
    assert_eq(o.get("unused_explanations"), Some([]))
  }
}

///|
test "a redrawn capture's warning is numbered after the standing ones and marked redrawn; a review finding there is no candidate" {
  let request = (digest : String) => {
    let mac = (state : String, d : String) => {
      capture(
        "list",
        state,
        [text("text"), button("feeds.chart")],
        platform="macOS",
        host="macOS",
        size="880x560",
        digest=d,
      )
    }
    @review.request(
      evidence("r", [mac("list-loaded", digest), mac("list-empty", "d1")]),
      None,
      system(),
      @design.catalog(),
    )
  }
  let at = (r : @review.Request, n : Int32, element : String, severity : String) => {
    on(r, r.scope().ids()[n], Some(element), "AD-183", severity~)
  }
  // One warning on the unchanged empty state stands; on the loaded state,
  // drawn anew next, a review finding and a warning, the warning alone past.
  let v2 = request("d1")
  let last = reviewed(v2, [
    at(v2, 1, "text", "warning"),
    at(v2, 0, "text", "review"),
    at(v2, 0, "feeds.chart", "warning"),
  ])
  let v3 = request("d2")
  let (question, record) = restating(
    v3,
    [at(v3, 0, "container-4", "warning")],
    last,
    [(0, 1)],
  )
  assert_eq(candidates(question), [Some([0, 1])])
  guard question is Object({ "standing": Array(standing), .. }) else {
    fail("no standing")
  }
  assert_eq(
    standing.map(s => {
      guard s is Object(s) else { None }
      s.get("redrawn")
    }),
    [None, Some(Json::boolean(true))],
  )
  assert_eq(record.findings.map(f => f.key()), [
    "reviewer:AD-183:list/list-empty#text", "reviewer:AD-183:list/list-loaded#feeds.chart",
  ])
  // Two warnings past, each numbered in its turn after the standing one.
  let both = reviewed(v2, [
    at(v2, 1, "text", "warning"),
    at(v2, 0, "text", "warning"),
    at(v2, 0, "feeds.chart", "warning"),
  ])
  let (question, _) = restating(
    v3,
    [at(v3, 0, "container-4", "warning")],
    both,
    [(0, 2)],
  )
  assert_eq(candidates(question), [Some([0, 1, 2])])
}

///|
test "the reviewer is told the `wide` Mac's Hide Inspector, disabled with no item open, is by design, as help layout gives it" {
  let told = @review.instructions
  assert_true(told.contains(@review.inspector_rule))
  for
    line in [
      "disabled while no item is open", "Raise nothing about its name or its disabled state",
    ] {
    assert_true(@review.inspector_rule.contains(line), msg=line)
  }
}

///|
test "the reviewer is told the starter's Mac detail, commands under the last box and parts in boxes, is a Mac layout, not an iPhone habit" {
  let told = @review.instructions
  assert_true(told.contains(@review.mac_detail_rule))
  for
    line in [
      "System Settings", "push buttons under the last box", "Item menu", "rather than in the toolbar",
      "bordered push-button look", "boxes or cards", "AD-166, AD-224",
    ] {
    assert_true(@review.mac_detail_rule.contains(line), msg=line)
  }
}

///|
test "the reviewer is told the chevron after a drawing's part is the sign help screens gives, on the Mac too, and a Mac list row's is still AD-166's" {
  let told = @review.instructions
  assert_true(told.contains(@review.opening_name_rule))
  assert_true(@review.opening_name_rule.contains(@review.opening_name_sign))
  for
    line in [
      "Raise nothing about those chevrons being there, on the Mac", "iPhone habit (AD-166)",
      "(AD-150)", "no `fix` drops them", "trailing edge of a plain list's", "still AD-166's",
    ] {
    assert_true(@review.opening_name_rule.contains(line), msg=line)
  }
}

///|
test "the reviewer is told a drawing's empty, loading and failed states keep its loaded size and place, over AD-164, and asks for no picture larger in one state alone" {
  let told = @review.instructions
  assert_true(told.contains(@review.drawing_states_rule))
  for
    line in [
      "AD-194 leads there, over AD-164", "no fault of either entry, however much of the window it is",
      "No `fix` makes the picture larger, or moves it, in one of these states alone",
      "a larger picture in the loaded screen too", "the ground of the scene carried down to the window's foot",
      "a small picture in the middle of a blank window where the loaded one is large, is still AD-194's",
      "With no loaded capture of that variant in scope, raise only a small picture in the middle of a blank window",
    ] {
    assert_true(@review.drawing_states_rule.contains(line), msg=line)
  }
}

///|
test "the reviewer is told iPhone Duo keeps an 84 pt column for its bars, empty on a top-level screen, as help layout gives it" {
  let told = @review.instructions
  assert_true(told.contains(@review.duo_column_rule))
  for
    line in [
      "466 × 678", "inner one in landscape", "about 84 points", "trailing edge",
      "raise nothing about the empty strip", "off-centre",
    ] {
    assert_true(@review.duo_column_rule.contains(line), msg=line)
  }
}

///|
test "the reviewer is told a folded iPhone Duo's pushed screen draws Back alone in the side column and the bar's items across the top, as help layout gives it" {
  let told = @review.instructions
  assert_true(told.contains(@review.duo_pushed_rule))
  for
    line in [
      "outer display", "Back alone in the system's column down the side", "across the top",
      "`.primaryAction`", "the system's layout", "Raise nothing about Back and the bar's items standing in two places",
      "AD-211",
    ] {
    assert_true(@review.duo_pushed_rule.contains(line), msg=line)
  }
}

///|
test "the reviewer weighs the first screen against the numbers the plan's Reference takes, and no departure it names" {
  let told = @review.instructions
  for
    line in [
      "`## Reference`", "`tide-xcode help screens`", "AD-145", "a departure the plan names with its reason is no finding",
    ] {
    assert_true(told.contains(line), msg=line)
  }
}

///|
test "the reviewer is told to warn on a pane that, before a selection, repeats the sidebar's rows or fills itself with one figure" {
  let told = @review.instructions
  for
    line in [
      "the pane beside a split view's sidebar, with no item opened, draws the sidebar's items again",
      "or one figure blown up to fill it", "Raise nothing about it when the pane opens an item, says nothing is selected",
    ] {
    assert_true(told.contains(line), msg=line)
  }
  let at = told.find("draws the sidebar's items again").unwrap()
  assert_true(
    told[at:].contains("AD-164 in its `guidance` and its `element` null"),
  )
}

///|
test "the reviewer weighs the plan's concepts: three that differ in kind, each lost with a reason, the winner's first screen drawn" {
  let told = @review.instructions
  for
    line in [
      "The plan's `## Concepts` holds 3 to 5 concepts of the app, which differ in kind",
      "holds fewer than three, holds concepts that share one first screen", "does not say why each concept but the winner lost",
      "is not the one the winner says it is built around", "which concept won is the plan's to argue, not yours",
      "the record of a judge that wrote none of them, each pair in both orders",
    ] {
    assert_true(told.contains(line), msg=line)
  }
  let at = told.find("The plan's `## Concepts`").unwrap()
  assert_true(
    told[at:].contains("AD-152 first in its `guidance` and its `element` null"),
  )
}

///|
/// The reason `review check` gives for a stale record of `was` checked
/// against `now`: the record keeping `inputs` of `was`.
fn stale(
  was : @review.Request,
  now : @review.Request,
  inputs : Array[(String, String)],
) -> String raise {
  let (_, _, captures) = @review.Request::read(ToJson::to_json(was))
  let record = @review.Record::new(
    was.digest(),
    was.revision(),
    "reviewer",
    verdict(was, []),
    captures~,
    inputs~,
  )
  guard outcome(now, Some(record)).get("blocking") is Some(Array(blocking)) &&
    blocking.iter().find_first(b => b is String(s) && s.contains("stale"))
    is Some(String(reason)) else {
    fail("no stale reason")
  }
  reason
}

///|
test "a stale record names the request's fields that changed, the plan's with why, and only guesses when it kept none" {
  let ev = evidence("r1", covered("S", "s", [text("t")]))
  let was = @review.request(ev, None, system(), @design.catalog(), plan="A")
  let now = @review.request(ev, None, system(), @design.catalog(), plan="B")
  let kept = @review.inputs(ToJson::to_json(was))
  // A request's revision and digest are not among the inputs a record keeps.
  assert_true(!kept.iter().any(i => i.0 == "revision" || i.0 == "digest"))
  assert_true(kept.iter().any(i => i.0 == "plan"))
  assert_true(
    stale(was, now, kept).contains(
      "the revision and the captures of scope are the same, but the design plan differs: it, `plan.md` beside `--system`, is read from the working tree",
    ),
  )
  // Another field changed: named alone, without the plan's why.
  let findings = @review.inputs(ToJson::to_json(now)).map(i => {
    if i.0 == "findings" {
      (i.0, "fnv1a64:0")
    } else {
      i
    }
  })
  let reason = stale(was, now, findings)
  assert_true(
    reason.contains("but the findings differs;") && !reason.contains("plan.md"),
    msg=reason,
  )
  // A record from before it kept them names what may have changed.
  assert_true(
    stale(was, now, []).contains(
      "the revision and the captures of scope are the same, so the findings, guidance, design plan, critiques or approved captures differ",
    ),
  )
}

///|
/// `r` as a tide-xcode `made_by` would have asked it, each of `fields` in
/// place of its own, and the record that answers it, which examined every
/// capture but `left`.
fn by_another(
  r : @review.Request,
  made_by : String?,
  fields : Map[String, Json],
  left? : String,
  findings~ : Array[Json] = [],
) -> @review.Record raise {
  guard ToJson::to_json(r) is Object(body) else { fail("not an object") }
  body.remove("digest")
  body.remove("made_by")
  for key, value in fields {
    body[key] = value
  }
  body["digest"] = Json::string(@review.digest(Json::object(body).stringify()))
  if made_by is Some(made_by) {
    body["made_by"] = Json::string(made_by)
  }
  let json = Json::object(body)
  let (digest, revision, captures) = @review.Request::read(json)
  @review.Record::new(
    digest,
    revision,
    "reviewer",
    @review.Verdict::read({
      "kind": "tide-xcode.verdict",
      "version": 1,
      "request": Json::string(digest),
      "examined": ToJson::to_json(
        r.scope().ids().filter(id => Some(id) != left),
      ),
      "findings": Json::array(findings),
    }),
    captures~,
    inputs=@review.inputs(json),
    guidance=@review.entries(json),
    made_by?=@review.made_by(json),
  )
}

///|
test "a record of another version names both, and stands when the reviewer's instructions alone differ" {
  let ev = evidence("r1", covered("S", "s", [text("t")]))
  let now = @review.request(
    ev,
    None,
    system(),
    @design.catalog(),
    made_by="tide-xcode 0.1.193",
  )
  // The version is no part of what the digest covers.
  assert_eq(
    now.digest(),
    @review.request(ev, None, system(), @design.catalog()).digest(),
  )
  let versions = "the record answers a request made by tide-xcode 0.1.192, this is tide-xcode 0.1.193"
  let told : Map[String, Json] = { "instructions": "As 0.1.192 told it." }
  let record = by_another(now, Some("tide-xcode 0.1.192"), told)
  let read = @review.Record::read(ToJson::to_json(record))
  assert_true(read.intact())
  let o = outcome(now, Some(read))
  assert_eq(
    (o.get("status"), o.get("reviewer"), o.get("other_version")),
    (
      Some("pass"),
      Some("done"),
      Some(
        Json::string(
          "\{versions}; only the reviewer's instructions differ, which are the tool's, so the record stands",
        ),
      ),
    ),
  )
  // One that left a capture out is completed on this request.
  let json = ToJson::to_json(now)
  assert_true(record.lacks(json, now.digest()) is None)
  let left = now.scope().ids()[0]
  let short = by_another(now, Some("tide-xcode 0.1.192"), told, left~)
  guard short.lacks(json, now.digest()) is Some(lacked) else {
    fail("nothing lacking")
  }
  assert_eq(lacked.captures, [left])
  let whole = short.completed(Some(verdict(now, [], examined=[left])), [], [])
  assert_true(whole.intact())
  assert_eq(outcome(now, Some(whole)).get("reviewer"), Some("done"))
  // Any other field that differs with them makes it stale, the versions said
  // first.
  let both = by_another(now, Some("tide-xcode 0.1.192"), {
    "instructions": "As 0.1.192 told it.",
    "guidance": [],
  })
  let o = outcome(now, Some(both))
  assert_eq(
    (o.get("reviewer"), o.get("other_version")),
    (Some("stale"), Some(Json::string(versions))),
  )
  guard o.get("blocking") is Some(Array([String(why)])) else {
    fail("not one reason")
  }
  assert_true(
    why.has_prefix("independent review stale: \{versions}: the record answers"),
    msg=why,
  )
  // One from before records named their version says so, and stands alike.
  let o = outcome(now, Some(by_another(now, None, told)))
  assert_eq(o.get("reviewer"), Some("done"))
  assert_true(
    o.get("other_version") is Some(String(s)) &&
    s.has_prefix(
      "the record answers a request made by a tide-xcode from before requests named it, this is tide-xcode 0.1.193",
    ),
  )
  // Of one version, other instructions are an edited request's: stale.
  let edited = by_another(now, Some("tide-xcode 0.1.193"), told)
  assert_eq(outcome(now, Some(edited)).get("reviewer"), Some("stale"))
  // The same version is not named.
  let same = by_another(now, Some("tide-xcode 0.1.193"), {})
  assert_true(outcome(now, Some(same)).get("other_version") is None)
}

///|
/// `r`'s guidance and rubric as a catalog had them whose entry `id` said
/// something else.
fn other_catalog(r : @review.Request, id : String) -> Map[String, Json] raise {
  guard ToJson::to_json(r)
    is Object({ "guidance": Array(guidance), "rubric": rubric, .. }) else {
    fail("no guidance")
  }
  {
    "guidance": Json::array(
      guidance.map(e => {
        guard e is Object(o) && o.get("id") == Some(Json::string(id)) else {
          return e
        }
        let o = o.copy()
        o["guidance"] = "As it was."
        Json::object(o)
      }),
    ),
    "rubric": rubric,
  }
}

///|
test "a record whose catalog an upgrade changed in one entry is asked again of that entry alone, and every other finding stands" {
  let ev = evidence("r1", covered("S", "s", [text("t")]))
  let was = "tide-xcode 0.1.195"
  let now = @review.request(
    ev,
    None,
    system(),
    @design.catalog(),
    made_by="tide-xcode 0.1.196",
  )
  let json = ToJson::to_json(now)
  let ids = now.scope().ids()
  let old = other_catalog(now, "AD-194")
  let record = by_another(now, Some(was), old, findings=[
    judged(now, "warning", guidance="AD-006"),
    judged(now, "warning", guidance="AD-194"),
  ])
  let record = @review.Record::read(ToJson::to_json(record))
  assert_true(record.intact())
  // `check` names the entry, how to ask of it, and the older version.
  let o = outcome(now, Some(record))
  assert_eq(o.get("reviewer"), Some("incomplete"))
  guard o.get("blocking") is Some(Array([String(why)])) else {
    fail("not one reason")
  }
  for
    said in [
      "the upgrade changed the guidance of AD-194: run `review request` again, then `review run --last`",
      "Or finish with tide-xcode 0.1.195, which can still check this record",
    ] {
    assert_true(why.contains(said), msg=why)
  }
  assert_true(!why.contains("so the record stands"), msg=why)
  // What is asked: that entry, on each capture it applies to.
  guard record.lacks(json, now.digest()) is Some(lacked) else {
    fail("nothing lacking")
  }
  assert_eq((lacked.entries, lacked.captures), (["AD-194"], ids))
  let asked = @review.VerdictRequest::new(
    json,
    "/d",
    left=lacked.captures,
    entries=lacked.entries,
  )
  guard @input.parse(asked.parts[0], "the part")
    is Object(
      {
        "guidance": Array([Object({ "id": String(id), .. })]),
        "rubric": Array([Object({ "entry": String(entry), .. })]),
        "instructions": String(told),
        ..
      },
    ) else {
    fail("not one entry")
  }
  assert_eq((id, entry), ("AD-194", "AD-194"))
  assert_true(told.has_prefix("This request asks again of the entries"))
  // A finding of another entry is no answer to it.
  let said = verdict(now, [
    judged(now, "review", guidance="AD-194"),
    judged(now, "warning", guidance="AD-090"),
  ]).citing(lacked.entries)
  let whole = lacked.record.completed(Some(said), [], [])
  assert_true(whole.intact())
  assert_eq(whole.findings.map(f => f.guidance[0]), ["AD-006", "AD-194"])
  assert_eq(whole.findings.map(f => f.severity), [Warning, Review])
  let o = outcome(now, Some(@review.Record::read(ToJson::to_json(whole))))
  assert_eq(o.get("reviewer"), Some("done"))
  assert_true(
    o.get("other_version") is Some(String(s)) &&
    s.contains("was asked again, so the record stands"),
  )
  // A capture the reviewer leaves out of that question is lacking still.
  let short = lacked.record.completed(
    Some(verdict(now, [], examined=ids[1:].to_owned())),
    [],
    [],
  )
  assert_eq(outcome(now, Some(short)).get("reviewer"), Some("incomplete"))
  guard short.lacks(json, now.digest()) is Some(lacked) else {
    fail("nothing lacking")
  }
  assert_eq((lacked.entries, lacked.captures), ([], [ids[0]]))
  // Asked again, it keeps the instructions its verdict was given by.
  old["instructions"] = "As 0.1.195 told it."
  let told = by_another(now, Some(was), old)
  guard told.lacks(json, now.digest()) is Some(lacked) else {
    fail("nothing lacking")
  }
  let instructions = (r : @review.Record) => {
    r.inputs.iter().find_first(i => i.0 == "instructions")
  }
  assert_true(instructions(told) is Some(_))
  assert_eq(instructions(lacked.record), instructions(told))
}

///|
test "a record whose evidence, plan or own edits changed beside one entry of the catalog is stale" {
  let was = "tide-xcode 0.1.195"
  let at = (ev : @review.Evidence, plan : String) => {
    @review.request(
      ev,
      None,
      system(),
      @design.catalog(),
      plan~,
      made_by="tide-xcode 0.1.196",
    )
  }
  let ev = evidence("r1", covered("S", "s", [text("t")]))
  let now = at(ev, "A")
  let stale = (record : @review.Record, against : @review.Request) => {
    let o = outcome(against, Some(record))
    assert_eq(o.get("reviewer"), Some("stale"))
    assert_true(
      record.lacks(ToJson::to_json(against), against.digest()) is None,
    )
    ToJson::to_json(o).stringify()
  }
  let old = other_catalog(now, "AD-194")
  let record = by_another(now, Some(was), old)
  let why = stale(record, at(ev, "B"))
  assert_true(!why.contains("can still check"), msg=why)
  let redrawn = evidence("r1", covered("S", "s", [text("t")], digest="d2"))
  let why = stale(record, at(redrawn, "A"))
  assert_true(!why.contains("can still check"), msg=why)
  // An entry it was judged by is gone, though the others are there still.
  guard old.get("guidance") is Some(Array(entries)) else { fail("no guidance") }
  let more = old.copy()
  more["guidance"] = Json::array(
    [..entries, { "id": "AD-gone", "guidance": "As it was." }],
  )
  ignore(stale(by_another(now, Some(was), more), now))
  // Of one version, another catalog is an edited request's.
  ignore(stale(by_another(now, Some("tide-xcode 0.1.196"), old), now))
  // One that left captures out would need every entry asked there.
  let left = now.scope().ids()[0]
  ignore(stale(by_another(now, Some(was), old, left~), now))
  // The rules' findings differ: stale, and the version that made it can
  // still check it.
  let why = stale(
    by_another(now, Some(was), { "findings": [{ "rule": "gone" }] }),
    now,
  )
  assert_true(why.contains("Or finish with \{was}"), msg=why)
}

///|
test "a record keeps `captures` and `inputs` in its JSON only when it has some" {
  let r = @review.request(
    evidence("r1", covered("S", "s", [text("t")])),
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
  guard ToJson::to_json(record) is Object(o) else { fail("not an object") }
  assert_true(
    o.get("captures") is None &&
    o.get("inputs") is None &&
    o.get("guidance") is None,
  )
}

///|
test "the reviewer weighs the signature scenario's captures: the state before and after the interaction the plan describes" {
  let told = @review.instructions
  for
    line in [
      "names the app's signature interaction, a line `- Signature interaction:",
      "show the state before the interaction and the performing scenario's the state after it",
      "AD-152 first in its `guidance` and its `element` null, when they do not",
      "Raise nothing about it when no capture of that scenario is in scope", "the scenario its state starts from, in `from `…``",
      "Never raise it for the performing scenario showing only the after when the `from` scenario's captures show the before",
      "saying the plan names no scenario for the before",
    ] {
    assert_true(told.contains(line), msg=line)
  }
}

///|
test "the reviewer raises a signature that is a stock control's selection alone against AD-148" {
  let told = @review.instructions
  for
    line in [
      "differ from the `from` scenario's only by a stock control's selection (a segmented picker's segment, a text button's word)",
      "AD-148 first in its `guidance` and its `element` null, naming the control",
    ] {
    assert_true(told.contains(line), msg=line)
  }
}

///|
test "contrast: the message names the colors it measured, their tokens, and the capture it read them in" {
  let says = (fg : String, appearance : String) => {
    let e = text("hint")
    e["foreground"] = Json::string(fg)
    e["background"] = Json::string(
      if appearance == "light" {
        "#FFFFFF"
      } else {
        "#000000"
      },
    )
    @review.run(
      evidence("r1", [capture("S", "s", [e], appearance~)]).captures(),
      [],
      system(),
    )
    .map(f => f.finding())
    .filter(f => f.key().has_prefix("contrast"))
    .map(f => f.message())
  }
  assert_eq(says("#8E8E93", "light"), [
    "`hint` is #8E8E93 (`text.faint`) on #FFFFFF (`surface.base`), 3.26:1, below 4.50:1, in S/s@iOS,390x844,light,en,large",
  ])
  // A color no token draws is named by its hex alone.
  assert_eq(says("#333333", "dark"), [
    "`hint` is #333333 on #000000 (`surface.base`), 1.66:1, below 4.50:1, in S/s@iOS,390x844,dark,en,large",
  ])
  // A ground is named by the background tokens of its value, every one of
  // them, never by a foreground's: the starter's white of words on its
  // accent is no row's.
  let on = (colors : Json, contrast : Json) => {
    let e = text("hint")
    e["foreground"] = "#8E8E93"
    @review.run(
      evidence("r1", [capture("S", "s", [e])]).captures(),
      [],
      @tokens.read({
        "kind": "tide-xcode.design-system",
        "version": 1,
        "platforms": ["iOS"],
        "variants": { "appearances": ["light", "dark"] },
        "colors": colors,
        "contrast": contrast,
        "spacing": { "s": 8 },
        "controls": { "minimum_target": 44 },
      }),
    )
    .map(f => f.finding())
    .filter(f => f.key().has_prefix("contrast"))
    .map(f => f.message())
  }
  let starter : Json = {
    "text.secondary": { "light": "#8E8E93", "dark": "#8E8E93" },
    "text.onAccent": { "light": "#FFFFFF", "dark": "#FFFFFF" },
    "surface.base": { "light": "systemBackground", "dark": "systemBackground" },
    "surface.row": {
      "light": "secondarySystemGroupedBackground",
      "dark": "secondarySystemGroupedBackground",
    },
    "accent.fill": { "light": "#0A5CC2", "dark": "#0A5CC2" },
  }
  let pairs : Json = [
    { "foreground": "text.secondary", "background": "surface.row" },
    { "foreground": "text.onAccent", "background": "accent.fill" },
  ]
  assert_eq(on(starter, pairs), [
    "`hint` is #8E8E93 (`text.secondary`) on #FFFFFF (`surface.base`, `surface.row`), 3.26:1, below 4.50:1, in S/s@iOS,390x844,light,en,large",
  ])
  assert_eq(
    on(
      {
        "text.secondary": { "light": "#8E8E93", "dark": "#8E8E93" },
        "text.onAccent": { "light": "#FFFFFF", "dark": "#FFFFFF" },
      },
      [],
    ),
    [
      "`hint` is #8E8E93 (`text.secondary`) on #FFFFFF, 3.26:1, below 4.50:1, in S/s@iOS,390x844,light,en,large",
    ],
  )
}

///|
test "the reviewer is told the `wide` inspector's Edit takes the label's colour where the iPhone's pushed detail keeps the accent, as help layout gives it" {
  let told = @review.instructions
  assert_true(told.contains(@review.edit_tint_rule))
  for
    line in [
      "inspector", "label's colour", "keeps Edit in the accent", "4.5:1", "AD-004",
      "Raise nothing about",
    ] {
    assert_true(@review.edit_tint_rule.contains(line), msg=line)
  }
}

///|
test "the reviewer is told a conversation's trailing bubble in the tint is the voice's side, not a second meaning of the accent, as help screens gives it" {
  let told = @review.instructions
  assert_true(told.contains(@review.conversation_tint_rule))
  for
    line in [
      "conversation", "`accent.fill`", "help screens", "not a second meaning of the accent",
      "raise nothing about", "AD-159",
    ] {
    assert_true(@review.conversation_tint_rule.contains(line), msg=line)
  }
}

///|
test "a Mac conversation's review request tells the reviewer its reply docked at the window's foot is no AD-184 finding, and leaves every other control there to AD-184" {
  let thread = [
    capture(
      "Thread",
      "list-loaded",
      [text("reply")],
      platform="macOS",
      host="macOS",
      size="1200x800",
    ),
  ]
  let request = ToJson::to_json(
    @review.request(
      evidence("r1", thread),
      None,
      system(),
      @design.catalog(),
      plan="## Reference\n\nFollows: a conversation (`tide-xcode help screens`).",
    ),
  )
  guard request
    is { "instructions": String(told), "guidance": Array(guidance), .. } else {
    fail("no instructions")
  }
  // AD-184 is still the reviewer's to judge on the Mac.
  assert_true(
    guidance.iter().any(e => e is { "id": String("AD-184"), .. }),
    msg="AD-184 not asked",
  )
  // Its one exception, the conversation's reply, is told once.
  assert_eq(told.split("docked at the window's foot").count() - 1, 1)
  for
    line in [
      "conversation", "docked at the window's foot", "help screens", "Raise nothing about",
      "AD-184", "Any other control or key fact at a Mac window's bottom edge",
    ] {
    assert_true(told.contains(line), msg=line)
  }
}

///|
test "a Mac capture's review request tells the reviewer a ground of the app's own under a cleared title bar is no AD-171 finding, and leaves a bar of another colour to AD-171" {
  let scene = [
    capture(
      "List",
      "scene-start",
      [text("toolbar")],
      platform="macOS",
      host="macOS",
      size="1120x760",
    ),
  ]
  let request = ToJson::to_json(
    @review.request(evidence("r1", scene), None, system(), @design.catalog()),
  )
  guard request
    is { "instructions": String(told), "guidance": Array(guidance), .. } else {
    fail("no instructions")
  }
  // AD-171 is still the reviewer's to judge on the Mac.
  assert_true(
    guidance.iter().any(e => e is { "id": String("AD-171"), .. }),
    msg="AD-171 not asked",
  )
  assert_true(told.contains(@review.title_bar_rule))
  for
    line in [
      "ground runs under its cleared title bar", "the ground's own colour", "no custom background",
      "Raise nothing about", "A bar of another colour than the ground beneath it still is a custom background",
    ] {
    assert_true(@review.title_bar_rule.contains(line), msg=line)
  }
}

///|
test "contrast: an element with no semantic id is named with its words, its first capture's" {
  let says = (id : String) => {
    let faint = (appearance : String, words : String) => {
      let e = text(id, label=words)
      e["foreground"] = "#7E7E82"
      capture("S", "s", [e], appearance~)
    }
    @review.run(
      evidence("r1", [faint("light", "160 km"), faint("dark", "161 km")]).captures(),
      [],
      system(),
    )
    .map(f => f.finding())
    .filter(f => f.key().has_prefix("contrast"))
    .map(f => f.message())
  }
  assert_eq(says("text-5"), [
    "`text-5` \"160 km\" is #7E7E82 on #FFFFFF (`surface.base`), 4.04:1, below 4.50:1, in S/s@iOS,390x844,light,en,large",
  ])
  // The host's first, unnumbered, is no semantic id either.
  assert_true(says("text")[0].has_prefix("`text` \"160 km\" is"))
  // A semantic id names the element alone.
  assert_true(says("distance")[0].has_prefix("`distance` is"))
  assert_true(says("text-5a")[0].has_prefix("`text-5a` is"))
}

///|
test "target size: the composer `help screens` gives a conversation passes on iPadOS, SwiftUI's field in the same pill warns" {
  // As the iOS host captured each docked under a thread on an iPad at the
  // large size (iOS 27.2, SimulatorTests'
  // testTheHelpsComposerFieldAndSendAreAsTallAsThePill): the help's `ComposerField`
  // as tall as its pill, SwiftUI's `TextField` at its own line whatever its
  // frame (QA trial of 0.1.147: 8 warnings on its thread).
  let thread = (field : Array[Json]) => {
    let reply : Map[String, Json] = {
      "id": "detail.reply",
      "role": "text_field",
      "label": "Reply",
      "text": "",
      "prompt": "Reply",
      "frame": Json::array(field),
    }
    let send : Map[String, Json] = {
      "id": "detail.send",
      "role": "button",
      "label": "Send",
      "frame": [972, 1304, 44, 44],
    }
    let window : Map[String, Json] = {
      "id": "window",
      "role": "container",
      "frame": [0, 0, 1032, 1376],
    }
    found([
      capture(
        "thread",
        "thread-loaded",
        [window, reply, send],
        platform="iPadOS",
        size="1032x1376",
      ),
    ])
    .filter(f => f.0.has_prefix("target_size"))
    .map(f => f.0)
  }
  assert_eq(thread([32, 1304, 936, 44]), [])
  assert_eq(thread([16, 1263, 1000, 22]), [
    "target_size:thread/thread-loaded#detail.reply",
  ])
}

///|
/// A screen's two states on the iPhone and one on the Mac, as two reviewers
/// side by side each judge a share of them.
fn shared() -> @review.Request raise {
  let mac = (state : String) => {
    capture(
      "list",
      state,
      [text("filter")],
      platform="macOS",
      size="1440x900",
      host="macOS",
    )
  }
  @review.request(
    evidence("r1", [
      capture("list", "empty", [button("filter")]),
      capture("list", "loaded", [button("filter")]),
      mac("empty"),
    ]),
    None,
    system(),
    @design.catalog(),
  )
}

///|
/// Captures of `shared`: the iPhone's empty and loaded list, the Mac's empty.
let phone_empty : String = "list/empty@iOS,390x844,light,en,large"

///|
let phone_loaded : String = "list/loaded@iOS,390x844,light,en,large"

///|
let mac_empty : String = "list/empty@macOS,1440x900,light,en,large"

///|
/// `finding` in other words, as another reviewer says it.
fn saying(finding : Json, words : String) -> Json {
  guard finding is Object(f) else { finding }
  f["finding"] = Json::string(words)
  Json::object(f)
}

///|
/// Each entry of `items`: its key, its captures, and what each finding
/// listed with it says, with its capture.
fn entries(items : Json?) -> Array[(Json, Json, Array[(Json, Json)])] {
  guard items is Some(Array(items)) else { [] }
  items.map(i => {
    let also = match get(i, "also") {
      Array(also) => also.map(a => (get(a, "capture"), get(a, "finding")))
      _ => []
    }
    (get(i, "key"), get(i, "captures"), also)
  })
}

///|
test "two parts of one verdict citing one key on two platforms are one entry, every capture and every word named, counted once" {
  let r = shared()
  let warned = (capture : String) => {
    on(r, capture, Some("filter"), "AD-194", severity="warning")
  }
  let first = verdict(r, [warned(phone_empty)], examined=[
    phone_empty, phone_loaded,
  ])
  let second = verdict(
    r,
    [
      saying(warned(mac_empty), "The Mac offers it too."),
      // The same key, left for the owner to weigh: it is one fault still.
      saying(on(r, mac_empty, Some("filter"), "AD-194"), "It may be noise."),
    ],
    examined=[mac_empty],
  )
  let record = @review.Record::new(
    r.digest(),
    r.revision(),
    "reviewer",
    @review.Verdict::joined([first, second]),
  )
  let key = "reviewer:AD-194:list/empty#filter"
  let o = outcome(r, Some(record))
  assert_eq(entries(o.get("warnings")), [
    (
      Json::string(key),
      [Json::string(phone_empty), Json::string(mac_empty)],
      [
        (Json::string(mac_empty), "The Mac offers it too."),
        (Json::string(mac_empty), "It may be noise."),
      ],
    ),
  ])
  assert_eq(o.get("review"), Some([]))
  guard o.get("blocking") is Some(Array(blocking)) else { fail("passes") }
  assert_true(
    blocking.contains(
      "1 open warning(s): correct each, or record an explanation naming its key",
    ),
  )
  // One explanation naming the key clears it.
  guard outcome(r, Some(record), explanations=[explanation(key)]).get(
      "warnings",
    )
    is Some(Array([warning])) else {
    fail("not one warning")
  }
  assert_eq(get(warning, "resolution"), "explained")
}

///|
test "one fault two parts weigh differently is one warning, every capture named, each finding as its part weighed it" {
  let r = shared()
  let (_, _, captures) = @review.Request::read(ToJson::to_json(r))
  let inputs = @review.inputs(ToJson::to_json(r))
  let pole = (capture : String, severity : String) => {
    on(r, capture, None, "AD-074", severity~)
  }
  let said = @review.Verdict::joined([
    verdict(r, [pole(phone_loaded, "review")], examined=[phone_loaded]),
    verdict(r, [pole(phone_empty, "warning"), pole(mac_empty, "warning")], examined=[
      phone_empty, mac_empty,
    ]),
  ])
  guard @review.Restatement::between(said, captures~, plan=None)
    is Some(question) else {
    fail("no question")
  }
  let record = @review.Record::new(
    r.digest(),
    r.revision(),
    "reviewer",
    said,
    captures~,
    inputs~,
    joined=question.read(restated_answer([(1, 0), (2, 1)])),
  )
  let key = "reviewer:AD-074:list/loaded#"
  guard ToJson::to_json(record) is Object({ "findings": Array(kept), .. }) else {
    fail("no findings")
  }
  assert_eq(kept.map(f => (get(f, "key"), get(f, "severity"))), [
    (Json::string(key), "review"),
    (Json::string(key), "warning"),
    (Json::string(key), "warning"),
  ])
  let o = outcome(r, Some(record))
  guard o.get("warnings") is Some(Array([warning])) else {
    fail("not one warning")
  }
  assert_eq(
    (get(warning, "key"), get(warning, "severity")),
    (Json::string(key), "warning"),
  )
  assert_eq(
    get(warning, "captures"),
    ToJson::to_json([phone_empty, phone_loaded, mac_empty]),
  )
  assert_eq(o.get("review"), Some([]))
}

///|
/// The answer to a settlement: each fault, its severity and why.
fn settled_answer(settled : Array[(Double, String)]) -> Json {
  {
    "kind": "tide-xcode.settled",
    "version": 1,
    "settled": Json::array(
      settled.map(s => {
        "fault": Json::number(s.0),
        "severity": Json::string(s.1),
        "why": "AD-074 names it.",
      }),
    ),
  }
}

///|
test "one fault two parts weigh differently has the severity the reviewer settles on, the record naming what each gave" {
  let r = shared()
  let request = ToJson::to_json(r)
  let (_, _, captures) = @review.Request::read(request)
  let inputs = @review.inputs(request)
  let pole = (capture : String, severity : String) => {
    on(r, capture, None, "AD-074", severity~)
  }
  let said = @review.Verdict::joined([
    verdict(
      r,
      [
        pole(phone_loaded, "review"),
        // A fault all name alike is not asked of.
        on(r, phone_loaded, Some("add"), "AD-194", severity="warning"),
      ],
      examined=[phone_loaded],
    ),
    verdict(r, [pole(phone_empty, "warning"), pole(mac_empty, "warning")], examined=[
      phone_empty, mac_empty,
    ]),
  ])
  let joined = [(2, 0), (3, 2)]
  guard @review.Restatement::between(said, captures~, plan=None)
    is Some(joining) else {
    fail("no joining question")
  }
  let joined = joining.read(restated_answer(joined))
  guard @review.Settlement::new(said, request, captures~, joined~)
    is Some(question) else {
    fail("no question")
  }
  let text = @input.parse(question.text, "the question")
  assert_eq(get(text, "told"), get(request, "instructions"))
  guard get(text, "guidance") is Array(cited) else { fail("no guidance") }
  assert_eq(cited.map(g => get(g, "id")), ["AD-074"])
  guard get(text, "faults") is Array([fault]) &&
    get(fault, "findings") is Array(asked) else {
    fail("not one fault")
  }
  // What each gave is not told.
  assert_eq(asked.map(f => (get(f, "finding"), get(f, "severity"))), [
    (0, Json::null()),
    (2, Json::null()),
    (3, Json::null()),
  ])
  for
    c in [
      ([(1.0, "review")], "fault 1, none asked of"),
      ([(0.0, "review"), (0.0, "warning")], "names fault 0 again"),
      ([(0.0, "error")], "never an error"),
      ([], "0 of the 1 faults"),
    ] {
    let refused = try {
      question.read(settled_answer(c.0)) |> ignore
      ""
    } catch {
      e => e.message()
    }
    assert_true(refused.contains(c.1), msg="\{c.1}: \{refused}")
  }
  let pole_key = "reviewer:AD-074:list/loaded#"
  let other = "reviewer:AD-194:list/loaded#add"
  for c in [("review", [other], [pole_key]), ("warning", [pole_key, other], [])] {
    let (severity, warnings, review) = c
    let record = @review.Record::new(
      r.digest(),
      r.revision(),
      "reviewer",
      said,
      captures~,
      inputs~,
      joined~,
      settled=question.read(settled_answer([(0.0, severity)])),
    )
    let read = @review.Record::read(ToJson::to_json(record))
    assert_eq(read, record)
    assert_true(read.intact())
    // The verdict stays as answered.
    assert_eq(read.verdict, said)
    assert_eq(ToJson::to_json(read.settled), [
      {
        "gave": [
          { "finding": 0, "severity": "review" },
          { "finding": 2, "severity": "warning" },
          { "finding": 3, "severity": "warning" },
        ],
        "severity": Json::string(severity),
        "why": "AD-074 names it.",
      },
    ])
    let o = outcome(r, Some(read))
    let keys = (field : String) => entries(o.get(field)).map(e => e.0)
    assert_eq(keys("warnings"), warnings.map(k => Json::string(k)))
    assert_eq(keys("review"), review.map(k => Json::string(k)))
  }
  // Parts that agree are asked of nothing.
  assert_true(@review.Settlement::new(said, request, captures~) is None)
}

///|
test "one fault two reviewers side by side name on other states and elements is one entry once the reviewer says so" {
  let r = shared()
  let (_, _, captures) = @review.Request::read(ToJson::to_json(r))
  let inputs = @review.inputs(ToJson::to_json(r))
  let said = verdict(r, [
    on(r, phone_empty, Some("filter"), "AD-145"),
    on(r, phone_empty, Some("filter"), "AD-194", severity="warning"),
    on(r, phone_loaded, Some("filter"), "AD-145"),
    saying(on(r, mac_empty, None, "AD-224"), "The Mac's filter is no clearer."),
    on(r, mac_empty, Some("add"), "AD-194", severity="warning"),
    // The first one's key: listed with it already.
    on(r, mac_empty, Some("filter"), "AD-145"),
  ])
  guard @review.Restatement::between(said, captures~, plan=None)
    is Some(question) else {
    fail("no question")
  }
  let text = @input.parse(question.text, "the question")
  assert_eq(get(text, "standing"), Json::null())
  guard get(text, "findings") is Array(asked) else { fail("no findings") }
  // Every finding, whatever its severity, each with the earlier ones of its
  // screen.
  assert_eq(asked.map(f => (get(f, "finding"), get(f, "candidates"))), [
    (0, []),
    (1, [0]),
    (2, [0, 1]),
    (3, [0, 1, 2]),
    (4, [0, 1, 2, 3]),
    (5, [0, 1, 2, 3, 4]),
  ])
  // The Mac's is the loaded list's, and that the empty one's; the last is
  // said of its own key's.
  let joined = question.read(restated_answer([(2, 0), (3, 2), (5, 0)]))
  let record = @review.Record::new(
    r.digest(),
    r.revision(),
    "reviewer",
    said,
    captures~,
    inputs~,
    joined~,
  )
  let read = @review.Record::read(ToJson::to_json(record))
  assert_eq(read, record)
  let o = outcome(r, Some(read))
  assert_eq(entries(o.get("review")), [
    (
      "reviewer:AD-145:list/empty#filter",
      ToJson::to_json([phone_empty, phone_loaded, mac_empty]),
      [
        (Json::string(phone_loaded), "The primary action does not stand out."),
        (Json::string(mac_empty), "The Mac's filter is no clearer."),
        (Json::string(mac_empty), "The primary action does not stand out."),
      ],
    ),
  ])
  guard o.get("warnings") is Some(Array([_, _])) else {
    fail("a warning the reviewer did not name was joined")
  }
  // Kept by the next review, which is asked nothing of what stands.
  let next = @review.Record::new(
    r.digest(),
    r.revision(),
    "reviewer",
    verdict(r, []),
    captures~,
    inputs~,
    last=read,
  )
  assert_eq(outcome(r, Some(next)).get("review"), o.get("review"))
  assert_true(
    @review.Restatement::between(said, captures~, plan=None, last=read) is None,
  )
  // One finding a key, or a screen, has none to be joined to.
  assert_true(
    @review.Restatement::between(
      verdict(r, [on(r, phone_empty, Some("filter"), "AD-145")]),
      captures~,
      plan=None,
    )
    is None,
  )
}

///|
test "a warning on an element's label or value is asked of beside what the evidence holds there, and one that refutes is let go, saying by what" {
  let bed = (id : String, value : Json) => {
    let b = button(id)
    b["label"] = Json::string("The Cross")
    b["value"] = value
    b
  }
  let r = @review.request(
    evidence(
      "r1",
      covered("S", "s", [
        bed("cross", "Weed on its bags"),
        bed("rock", Json::null()),
      ]),
    ),
    None,
    system(),
    @design.catalog(),
  )
  let request = ToJson::to_json(r)
  let (_, _, captures) = @review.Request::read(request)
  let inputs = @review.inputs(request)
  let id = r.scope().ids()[0]
  let warned = (element : String?, guidance : String) => {
    on(r, id, element, guidance, severity="warning")
  }
  let said = verdict(r, [
    // Asked of none: a review item, another entry, no element, none there.
    on(r, id, Some("cross"), "AD-083"),
    warned(Some("cross"), "AD-006"),
    warned(None, "AD-082"),
    warned(Some("gone"), "AD-082"),
    warned(Some("cross"), "AD-083"),
    warned(Some("rock"), "AD-082"),
  ])
  guard @review.Recheck::new(said, request, captures~) is Some(question) else {
    fail("no question")
  }
  guard get(@input.parse(question.text, "the question"), "findings")
    is Array(asked) else {
    fail("no findings")
  }
  let held = (value : Json) => {
    (
      { "role": "button", "label": "The Cross", "value": value, "text": null } :
      Json)
  }
  assert_eq(asked.map(f => (get(f, "finding"), get(f, "is"))), [
    (4, held("Weed on its bags")),
    (5, held(Json::null())),
  ])
  let answer = (refuted : Json) => {
    ({ "kind": "tide-xcode.rechecked", "version": 1, "refuted": refuted } : Json)
  }
  let by = (finding : Json, field : String) => {
    (
      {
        "finding": finding,
        "by": Json::string(field),
        "why": "The value tells the weed.",
      } : Json)
  }
  for
    c in [
      (([by(0, "value")] : Json), "finding 0 by `value`"),
      // A field with no words there refutes nothing.
      ([by(5, "value")], "asked of beside none"),
      ([by(4, "role")], "asked of beside none"),
      ([by(4, "value"), by(4, "label")], "again"),
      ([by(4.5, "value")], "no whole number"),
      (Json::null(), "lacks `refuted`"),
    ] {
    let refused = try {
      question.read(answer(c.0)) |> ignore
      ""
    } catch {
      e => e.message()
    }
    assert_true(refused.contains(c.1), msg="\{c.1}: \{refused}")
  }
  let refuted = question.read(answer([by(4, "value")]))
  let keys = (record : @review.Record) => {
    record.findings
    .iter()
    .filter(f => f.severity == Warning)
    .map(f => f.key())
    .collect()
  }
  let rest = [
    "reviewer:AD-006:S/s#cross", "reviewer:AD-082:S/s#", "reviewer:AD-082:S/s#gone",
    "reviewer:AD-082:S/s#rock",
  ]
  let record = @review.Record::new(
    r.digest(),
    r.revision(),
    "reviewer",
    said,
    captures~,
    inputs~,
    refuted~,
  )
  let read = @review.Record::read(ToJson::to_json(record))
  assert_eq(read, record)
  assert_true(read.intact())
  assert_eq(keys(read), rest)
  assert_eq(ToJson::to_json(read.refuted), [
    {
      "finding": 4,
      "by": "value",
      "holds": "Weed on its bags",
      "why": "The value tells the weed.",
    },
  ])
  // No other finding is joined to it, nor takes its key.
  guard @review.Restatement::between(said, captures~, plan=None, refuted~)
    is Some(joining) else {
    fail("no joining question")
  }
  guard get(@input.parse(joining.text, "the question"), "findings")
    is Array(joinable) else {
    fail("no findings")
  }
  assert_eq(joinable.map(f => get(f, "finding")), [0, 1, 2, 3, 5])
  // A completed record lets go of the new verdict's, by its place in both.
  let short = @review.Record::new(
    r.digest(),
    r.revision(),
    "reviewer",
    verdict(r, [warned(Some("cross"), "AD-006")], examined=[]),
    captures~,
    inputs~,
  )
  let whole = short.completed(Some(said), [], [], refuted~)
  assert_eq(keys(whole), rest)
  assert_eq(whole.refuted.map(f => f.finding), [5])
  // One that stands already is asked of no more.
  assert_true(
    @review.Recheck::new(
      verdict(r, [warned(Some("rock"), "AD-082")]),
      request,
      captures~,
      last=read,
    )
    is None,
  )
}

///|
test "a warning on an element an earlier review asked to change is asked of beside that fix, two reviews back too, and one the fix asked for is let go" {
  let drawn = (label : String, picture : String) => {
    let call = button("call")
    call["label"] = Json::string(label)
    @review.request(
      evidence("r1", covered("S", "s", [call], digest=picture)),
      None,
      system(),
      @design.catalog(),
    )
  }
  let reviewed = (
    r : @review.Request,
    findings : Array[Json],
    last : @review.Record?,
    refuted : Array[@review.Refuted],
  ) => {
    let request = ToJson::to_json(r)
    let (_, _, captures) = @review.Request::read(request)
    @review.Record::new(
      r.digest(),
      r.revision(),
      "reviewer",
      verdict(r, findings),
      captures~,
      last?,
      refuted~,
      inputs=@review.inputs(request),
    )
  }
  let r = drawn("Glass", "d1")
  let phone = r.scope().ids()[0]
  // The review that asks, one that says nothing of what was done, and the
  // one that calls it a fault.
  let first = reviewed(r, [on(r, phone, Some("call"), "AD-096")], None, [])
  let second = reviewed(drawn("Words", "d2"), [], Some(first), [])
  let r = drawn("Words", "d3")
  let request = ToJson::to_json(r)
  let (_, _, captures) = @review.Request::read(request)
  let question = (findings, last) => {
    @review.Recheck::new(verdict(r, findings), request, captures~, last~)
  }
  let warned = (element, capture) => {
    on(r, capture, element, "AD-173", severity="warning")
  }
  let said = [warned(Some("call"), phone)]
  let fix = "Use the prominent button style for Sign in."
  for last in [first, second] {
    guard question(said, last) is Some(asking) &&
      get(@input.parse(asking.text, "the question"), "findings")
      is Array([asked]) else {
      fail("no question")
    }
    assert_eq(get(asked, "is"), Json::null())
    guard get(asked, "asked") is Array([earlier]) else { fail("none asked") }
    assert_eq(get(earlier, "fix"), Json::string(fix))
    let refuted = asking.read({
      "kind": "tide-xcode.rechecked",
      "version": 1,
      "refuted": [{ "finding": 0, "by": "asked", "why": "It asked for words." }],
    })
    assert_eq(refuted.map(f => (f.by, f.holds)), [("asked", fix)])
    let record = reviewed(r, said, Some(last), refuted)
    assert_eq(record.findings.length(), 0)
    assert_eq(@review.Record::read(ToJson::to_json(record)), record)
  }
  // No fix was asked of another element, of none, nor on another platform;
  // a review item blocks nothing.
  let elsewhere = phone.replace(old="@iOS", new="@macOS")
  for
    f in [
      warned(Some("other"), phone),
      warned(None, phone),
      warned(Some("call"), elsewhere),
      on(r, phone, Some("call"), "AD-173"),
    ] {
    assert_true(question([f], second) is None, msg=f.stringify())
  }
}

///|
test "a finding is asked of beside the fixes the last two reviews asked for on its screen, on any element, and one that objects to a fix is listed with the fix that meets both" {
  let made = (picture : String) => {
    let r = @review.request(
      evidence("r1", covered("S", "s", [button("call")], digest=picture)),
      None,
      system(),
      @design.catalog(),
    )
    let request = ToJson::to_json(r)
    let (_, _, captures) = @review.Request::read(request)
    (r, captures, @review.inputs(request))
  }
  let reviewed = (
    of : (@review.Request, Array[(String, String)], Array[(String, String)]),
    findings : Array[Json],
    last : @review.Record?,
    reconciled : Array[@review.Reconciled],
  ) => {
    let (r, captures, inputs) = of
    @review.Record::new(
      r.digest(),
      r.revision(),
      "reviewer",
      verdict(r, findings),
      captures~,
      last?,
      reconciled~,
      inputs~,
    )
  }
  let d1 = made("d1")
  let r = d1.0
  let phone = r.scope().ids()[0]
  let first = reviewed(d1, [on(r, phone, Some("call"), "AD-010")], None, [])
  let second = reviewed(made("d2"), [], Some(first), [])
  let now = made("d3")
  let asking = (findings, last, captures) => {
    @review.Reconciliation::new(
      verdict(now.0, findings),
      captures~,
      plan=None,
      last~,
    )
  }
  let packed = on(now.0, phone, None, "AD-164", severity="warning")
  let asked = "Use the prominent button style for Sign in."
  let answer = (pairs : Json) => {
    (
      { "kind": "tide-xcode.reconciled", "version": 1, "reconciled": pairs } :
      Json)
  }
  let pair = (finding : Json, to : Json, fix : String) => {
    (
      {
        "finding": finding,
        "asked": to,
        "fix": Json::string(fix),
        "why": "It asked for the edge.",
      } : Json)
  }
  let both = "Centre the pair and the heading."
  for last in [first, second] {
    guard asking([packed], last, now.1) is Some(question) else {
      fail("no question")
    }
    let sent = @input.parse(question.text, "the question")
    guard get(sent, "asked") is Array([earlier]) &&
      get(sent, "findings") is Array([finding]) else {
      fail("not one of each")
    }
    assert_eq(get(earlier, "fix"), Json::string(asked))
    assert_eq(get(finding, "candidates"), [0])
    let reconciled = question.read(answer([pair(0, 0, both)]))
    let record = reviewed(now, [packed], Some(last), reconciled)
    assert_eq(record.findings.map(f => f.fix), [both])
    assert_true(record.findings[0].finding.contains("«\{asked}»"))
    assert_eq(record.verdict.findings.map(f => f.fix), [asked])
    // Having done what was asked blocks nothing; a warning that objects to
    // nothing does, beside it or alone.
    let other = on(now.0, phone, None, "AD-143", severity="warning")
    let listed = (o : Map[String, Json], field) => {
      guard o.get(field) is Some(Array(items)) else { 0 }
      items.length()
    }
    for
      c in [
        ([packed], reconciled, "pass", 1, 0),
        ([packed, other], reconciled, "blocked", 1, 1),
        ([packed], [], "blocked", 0, 1),
      ] {
      let (findings, reconciled, status, items, warnings) = c
      let o = outcome(
        now.0,
        Some(reviewed(now, findings, Some(last), reconciled)),
      )
      assert_eq(o.get("status"), Some(Json::string(status)))
      assert_eq((listed(o, "review"), listed(o, "warnings")), (items, warnings))
    }
    let read = @review.Record::read(ToJson::to_json(record))
    assert_eq(read, record)
    assert_true(read.intact())
    for
      c in [
        (([pair(0, 1, both)] : Json), "no candidate"),
        ([pair(1, 0, both)], "no candidate"),
        ([pair(0, 0, both), pair(0, 0, both)], "again"),
        ([pair(0, 0, " ")], "no fix"),
        (Json::null(), "lacks `reconciled`"),
      ] {
      let refused = try {
        question.read(answer(c.0)) |> ignore
        ""
      } catch {
        e => e.message()
      }
      assert_true(refused.contains(c.1), msg="\{c.1}: \{refused}")
    }
  }
  // A completed record words the new verdict's finding, by its place in both.
  let short = reviewed(now, [on(now.0, phone, Some("call"), "AD-006")], None, [])
  guard asking([packed], first, now.1) is Some(question) else {
    fail("no question")
  }
  let whole = short.completed(
    Some(verdict(now.0, [packed])),
    [],
    [],
    reconciled=question.read(answer([pair(0, 0, both)])),
  )
  assert_eq(whole.findings.map(f => f.fix), [asked, both])
  assert_eq(whole.reconciled.map(f => f.finding), [1])
  assert_true(whole.findings.iter().all(f => f.severity == Review))
  // Nothing was asked on another platform, nor done on a picture as it was.
  let elsewhere = phone.replace(old="@iOS", new="@macOS")
  assert_true(
    asking([on(now.0, elsewhere, None, "AD-164")], first, now.1) is None,
  )
  assert_true(asking([packed], first, d1.1) is None)
}

///|
test "a log's request carries the kind's reference shape, and the reviewer raises a first screen that is only it against AD-148" {
  let ev = evidence("r1", covered("S", "s", [text("t")]))
  let asked = (plan : String) => {
    guard ToJson::to_json(
        @review.request(ev, None, system(), @design.catalog(), plan~),
      )
      is Object(body) else {
      fail("no object")
    }
    body
  }
  let log = asked("## Reference\n\nFollows: a log (`tide-xcode help screens`).")
  guard log.get("shape")
    is Some({ "kind": String(kind), "shape": String(shape), .. }) else {
    fail("no shape in a log's request")
  }
  assert_eq(kind, "a log")
  for word in ["figure", "bar chart", "segmented", "rows"] {
    assert_true(shape.contains(word), msg=word)
  }
  assert_eq(shape, @review.Kind::Log.shape().unwrap())
  // A plan of a place leaves the picture to its subject: no shape to fill.
  let place = asked(
    "## Reference\n\nFollows: a plan of a place (`tide-xcode help screens`).",
  )
  assert_eq(place.get("shape"), None)
  assert_eq(asked("A").get("shape"), None)
  let told = @review.instructions
  for
    line in [
      "`shape`", "that shape filled with other words", "AD-148 first in its `guidance` and its `element` null",
      "any app could show it",
    ] {
    assert_true(told.contains(line), msg=line)
  }
}

///|
test "beyond names its width where a sideways scroll leaves some left of it alone" {
  let scrolled_to_end : @review.Beyond = {
    above: 0,
    below: 0,
    left: 4800,
    right: 0,
  }
  assert_eq(ToJson::to_json(scrolled_to_end), {
    "above": 0,
    "below": 0,
    "left": 4800,
    "right": 0,
  })
}

///|
test "every rule's finding names in its fix the topic that holds the rule's fine points, and the rule" {
  let faint = text("hint")
  faint["foreground"] = "#8E8E93"
  let unnamed = button("close")
  unnamed.remove("label")
  let image : Map[String, Json] = { "id": "hero", "role": "image" }
  let e = evidence("r1", [capture("S", "s", [faint, unnamed, image])])
  let found = @review.run(e.captures(), e.captures().map(c => c.id()), system())
  assert_true(found.length() >= 3)
  for f in found {
    let f = f.finding()
    guard @review.Rule::all()
      .iter()
      .find_first(r => @help.Table::code(r) == f.rule())
      is Some(rule) else {
      fail("no rule \{f.rule()}")
    }
    let topic = @help.Table::code(rule.topic())
    assert_true(
      f
      .fix()
      .has_suffix("(the rule: `tide-xcode help \{topic}`, `\{f.rule()}`)"),
      msg=f.fix(),
    )
  }
}

///|
test "a collection of words' request carries its next-card-over-rows shape, and the reviewer weighs the skeleton and a plan's reason for a list" {
  let ev = evidence("r1", covered("S", "s", [text("t")]))
  guard ToJson::to_json(
      @review.request(
        ev,
        None,
        system(),
        @design.catalog(),
        plan="## Reference\n\nFollows: a collection of words (`tide-xcode help screens`).",
      ),
    )
    is Object(body) else {
    fail("no object")
  }
  guard body.get("shape")
    is Some({ "kind": String(kind), "shape": String(shape), .. }) else {
    fail("no shape in a collection of words' request")
  }
  assert_eq(kind, "a collection of words")
  for
    word in [
      "next", "inset card", "drawing", "name", "grey line of its state", "chevron",
    ] {
    assert_true(shape.contains(word), msg=word)
  }
  assert_eq(shape, @review.Kind::Words.shape().unwrap())
  let told = @review.instructions
  for
    line in [
      "its skeleton the shape's whatever its drawings", "the thing of parts drawn whole with its parts marked",
      "the place where the things are kept", "says why that shape is its subject's own form and the reason holds",
    ] {
    assert_true(told.contains(line), msg=line)
  }
}

///|
test "localization: CLDR's fallback month in one locale, not in another's capture of the state, is an error" {
  // iOS 27.2 has no month names for Dhivehi: a formatter draws `M04 10`
  // where English draws `Apr 10`.
  let day = text("row.day", label="Apr 10 · 14 days")
  let fallback = text("row.day", label="M04 10 · 14 ދުވަސް")
  // A part's name holding the token in every locale is the app's own.
  let part = text("part", label="M10 bolt")
  // Not a month: `M13`, `M4`, `AM04`, `M045`.
  let others = text("others", label="M13 M4 AM04 M045")
  let rtl = capture(
    "S",
    "s",
    [fallback, part, others],
    locale="dv",
    digest="d3",
    right_to_left=true,
  )
  assert_eq(
    found(covered("S", "s", [day, part, others]) + [rtl]).filter(f => {
      !f.0.has_prefix("coverage")
    }),
    [("localized:S/s#row.day", "error")],
  )
  // Alone, with no capture of another locale to tell it by, it is not judged.
  assert_eq(found([rtl]).filter(f => f.0.has_prefix("localized")), [])
}

///|
test "the reviewer is told what the elements leave out and what a progress with a value and no label is, as help captures says" {
  let told = @review.instructions
  assert_true(told.contains(@review.elements_limits))
  for
    line in [
      "an element the app gives a value and no role reads as a `progress` too", "`.accessibilityAdjustableAction`, which is a `slider`",
      "has no `value`, though VoiceOver reads its number", "an element the app makes with a label and neither a role nor a value",
      "it is no sign that VoiceOver misses it", "never from an element's absence",
    ] {
    assert_true(told.contains(line), msg=line)
  }
}

///|
test "the reviewer is told to weigh a tool of one value's wide window drawn as the phone's column" {
  let told = @review.instructions
  for
    line in [
      "A tool of one value's wide window is weighed too", "not the phone's column scaled up",
      "the figure (the subject's drawing) and the value with its control stand side by side",
      "spanning under about two thirds of the window's width", "or leaves the window's lower half bare",
      "why one column is its subject's form",
    ] {
    assert_true(told.contains(line), msg=line)
  }
  let at = told.find("A tool of one value's wide window").unwrap()
  assert_true(
    told[at:].contains(
      "raise one `review` on that capture, AD-164 first in its `guidance`, AD-145 after it",
    ),
  )
}
