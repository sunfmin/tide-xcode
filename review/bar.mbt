// The bar: what the industry's top apps do that generic ones do not, where
// a capture's elements measure it (ADR 0085). Its findings are `Review`
// items for the owner: they block nothing, as the gate is craft.

///|
/// The tallest a row of a plain list is, in points.
let row_most : Double = 120.0

///|
/// How far a row may run into the next one, in points, as a List's
/// separators and a section's insets let it.
let row_overlap : Double = 4.0

///|
/// The most room under the bar before a list's first row for it to be the
/// first thing there, in points: a section's header and its inset.
let open_most : Double = 80.0

///|
/// The room under the bar past which an opened item's first element leaves
/// a drawing above it no element reads (a `Canvas`), in points.
let drawn_least : Double = 100.0

///|
/// How many times the rows under it a list's first row is tall, alone in
/// its section, to be a figure over them: 1.3, as Basikal's most worn part
/// at 96 pt over its parts' rows of 70.5 is.
let figure_least : Double = 1.3

///|
/// Whether the first of `run`, a list's rows, is a figure over the rest: a
/// section of its own (the next row starts under its foot, past a List's
/// overlap), at least `figure_least` times the rest's middle height or of a
/// larger type than each of them, as a figure in an element of its own is.
fn figure_first(run : Array[Element]) -> Bool {
  guard run.length() >= 2 &&
    run[0].box() is Some(head) &&
    run[1].box() is Some(next) &&
    next.y > head.y + head.h + row_overlap else {
    false
  }
  let heights = run[1:].iter().map(e => e.height.unwrap_or(0.0)).collect()
  heights.sort()
  let taller = head.h >= figure_least * heights[(heights.length() - 1) / 2]
  let larger = run[0].points is Some(p) &&
    run[1:].iter().all(e => e.points is Some(q) && p > q)
  taller || larger
}

///|
/// The most text styles, a size and a weight each, one screen holds.
let styles_most : Int32 = 4

///|
/// The runs of `among` that stack as a list's rows: three or more alike by
/// `key`, at one leading edge and of one width to the point, each starting
/// below the one before, the topmost first.
fn rows(
  among : Array[Element],
  key : (Element) -> String,
) -> Array[Array[Element]] {
  let groups : Array[(String, Array[Element])] = []
  for e in among {
    guard e.box() is Some(b) else { continue }
    let k = "\{key(e)}|\{b.x.round()}|\{b.w.round()}"
    match groups.search_by(g => g.0 == k) {
      Some(i) => groups[i].1.push(e)
      None => groups.push((k, [e]))
    }
  }
  let found = []
  for g in groups {
    let run = g.1
    run.sort_by_key(e => e.y.unwrap_or(0.0))
    guard run.length() >= 3 else { continue }
    let stacked = (0)
      .until(run.length() - 1)
      .all(i => {
        let (a, b) = (run[i].box().unwrap(), run[i + 1].box().unwrap())
        b.y >= a.y + a.h - row_overlap
      })
    if stacked {
      found.push(run)
    }
  }
  found
}

///|
/// The capture's elements shown and framed.
fn Capture::shown(self : Capture) -> Array[Element] {
  Array::from_fixed_array(self.elements).filter(e => {
    !e.hidden && e.box() is Some(_)
  })
}

///|
/// The marks leading rows in the capture: its first run of three or more
/// shown `toggle`s or `image`s (no stock control's `part`) of one height,
/// leading edge and width, stacked as rows, each with nothing before it on
/// its row; none where it has no such run.
fn Capture::leading_marks(self : Capture) -> Array[Element]? {
  let shown = self.shown()
  let marks = shown.filter(e => ["toggle", "image"].contains(e.role) && !e.part)
  let led = (m : Element) => {
    guard m.box() is Some(mb) else { false }
    let mb = mb.led(self.right_to_left)
    !shown.any(o => {
      !grouping(o.role) &&
      o.id != m.id &&
      o.box() is Some(ob) &&
      ob.led(self.right_to_left) is { x, y, h, .. } &&
      x < mb.x - 1.0 &&
      y < mb.y + mb.h &&
      y + h > mb.y
    })
  }
  let key = (e : Element) => "\{e.role}|\{e.height.unwrap_or(0.0).round()}"
  rows(marks, key).iter().find_first(run => run.iter().all(led))
}

///|
/// How far apart, summed over red, green and blue of 255, two fills may be
/// and still be one color: a mark's core read in two rows, smoothed alike.
let fill_apart : Int32 = 48

///|
/// Whether `run`, the marks leading rows, repeats one mark: a `toggle` is
/// the same control in every row, whatever its state; two `image`s are one
/// picture when VoiceOver names them alike (an SF Symbol's own name,
/// `Flame`) and drawn in one fill, as far as their picture was read. Each
/// its own picture or color (a habit's symbol on its color) is what only
/// that row's subject has.
fn repeated(run : Array[Element]) -> Bool {
  let alike = (a : Element, b : Element) => {
    a.label == b.label &&
    (match (a.fill, b.fill) {
      (Some(f), Some(g)) => apart(f, g) <= fill_apart
      _ => a.fill == b.fill
    })
  }
  run[0].role == "toggle" ||
  (0)
  .until(run.length())
  .any(i => (i + 1).until(run.length()).any(j => alike(run[i], run[j])))
}

///|
/// The total area of `elements`, in square points.
fn area(elements : Array[Element]) -> Double {
  elements.fold(init=0.0, (sum, e) => {
    sum + e.box().map(b => b.w * b.h).unwrap_or(0.0)
  })
}

///|
/// The bar's measured checks on `captures`, the first of which is the
/// first screen with the first scenario the evidence holds; `reference` is
/// the design plan's.
fn bar(
  captures : Array[Capture],
  gather : Gather,
  reference : Reference?,
) -> Unit {
  guard captures.get(0) is Some(first) else { return }
  let rowed = kinds
    .filter(k => k.opens_on_rows())
    .map(k => k.phrase())
    .join(", ")
  for c in captures {
    let id = c.id()
    let add = (rule : Rule, message : String, fix : String) => {
      gather.add(rule.finding(c.screen, message, fix), id)
    }
    let shown = c.shown()
    let bars = shown.filter(e => e.role == "toolbar" || e.role == "sidebar")
    let sidebars = shown.filter(e => e.role == "sidebar")
    let chrome = (e : Element) => {
      ["toolbar", "sidebar", "back"].contains(e.role) || held(e, bars)
    }
    let content = shown.filter(e => !chrome(e) && e.role != "container")
    let scrolled = c.beyond is Some(b) && b.above > 0.0
    let win = window(c.variant)
    let height = win.map(w => w.h).unwrap_or(0.0)
    // The foot of the bar at the window's head: where the content opens.
    let foot = shown.fold(init=0.0, (most, e) => {
      match e.box() {
        Some(b) if (e.role == "toolbar" || e.role == "back") &&
          b.y < height / 3.0 => @cmp.maximum(most, b.y + b.h)
        _ => most
      }
    })
    let top = content
      .filter(e => !e.heading)
      .fold(init=None, (best : Element?, e) => {
        match best {
          Some(b) if b.y.unwrap_or(0.0) <= e.y.unwrap_or(0.0) => best
          _ => Some(e)
        }
      })
    // The first screen, at compact width: the first thing under its bar a
    // list of rows of words, unless the plan follows a kind that opens so.
    if c.screen == first.screen &&
      !(reference is Some(r) && r.kind.opens_on_rows()) &&
      c.state == first.state &&
      sidebars.is_empty() &&
      !scrolled &&
      win is Some(wb) &&
      top is Some(t) {
      let ty = t.y.unwrap_or(0.0)
      let listed = rows(
          content.filter(e => e.role == "button" || e.role == "text"),
          e => e.role,
        )
        .iter()
        .any(run => {
          let b = run[0].box().unwrap()
          !figure_first(run) &&
          run.iter().all(e => e.height.unwrap_or(0.0) <= row_most) &&
          b.w >= wb.w / 2.0 &&
          (b.y - ty).abs() <= 1.0 &&
          b.y - foot <= open_most
        })
      if listed {
        add(
          RecordList,
          "the first thing under the first screen's bar is a plain list of records",
          "build the first screen around the subject's one object or question (its figure, its drawing, its timeline, its map) above the rows or in their place: in an element of its own, or in the list's first section alone, at least \{figure_least} times the rows' height or in a larger type than theirs; where a list is what this subject is, say so in the plan's `## Reference`: follow a kind `tide-xcode help screens` opens on rows (\{rowed})",
        )
      }
    }
    // An opened item, at the base text size: more of it fields and controls
    // than what it shows to read.
    // A form in a sheet is none, though a Mac draws it over the window
    // beside its sidebar: it is the editing the fix asks for. Beside a
    // sidebar, the item opened is the one its selected row names: a pane
    // beside none selected (the form that adds a new item) opens none.
    let fields = content.filter(e => e.role == "text_field")
    let opened = shown.any(e => e.role == "back") ||
      shown.any(e => e.selected && held(e, sidebars))
    if c.screen != first.screen &&
      c.variant.text_size == "large" &&
      !scrolled &&
      opened &&
      !fields.is_empty() &&
      !c.modal(fields) {
      let read = content.filter(e => {
        (e.role == "text" && !e.heading) ||
        ["image", "chart", "progress"].contains(e.role) ||
        e.holds_content()
      })
      let controls = content.filter(e => {
        ["text_field", "toggle", "picker", "slider", "button"].contains(e.role) &&
        !e.part &&
        !e.holds_content()
      })
      // A drawing no element reads (a `Canvas`) stands above the first.
      let drawn = top is None ||
        top.unwrap().y.unwrap_or(0.0) - foot > drawn_least ||
        ["image", "chart"].contains(top.unwrap().role)
      if !drawn && area(read) <= area(controls) {
        add(
          FormDetail,
          "the opened item is a form: its fields and controls take more of it than what it shows to read",
          "show the item: its facts, its state, its history, the content largest; put its editing behind Edit or in a sheet",
        )
      }
    }
    // Three rows or more led by the same mark.
    if c.leading_marks() is Some(run) && repeated(run) {
      add(
        LeadingMarks,
        "three or more rows lead with the same `\{run[0].role}`",
        "lead each row with what only this subject has (its own value or drawing), or with nothing; where a mark stays, say on the screen what it marks",
      )
    }
    // Text styles, at the base text size: the app's, the bars' aside.
    if c.variant.text_size == "large" {
      let styles : Array[String] = []
      for e in content {
        guard e.text is Some(_) && e.points is Some(p) else { continue }
        let style = "\{pt(p)} pt \{e.weight}"
        if !styles.contains(style) {
          styles.push(style)
        }
      }
      if styles.length() > styles_most {
        add(
          TypeStyles,
          "more than \{styles_most} text styles, a size and a weight each",
          "keep to \{styles_most} styles at most: one hero, the body, a secondary line and a label",
        )
      }
    }
  }
}
