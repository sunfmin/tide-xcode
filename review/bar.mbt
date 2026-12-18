// The bar: what the industry's top apps do that generic ones do not, where
// a capture's elements measure it (ADR 0084). Its findings are `Review`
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
    let run = g.1.copy()
    run.sort_by_key(e => e.y.unwrap_or(0.0))
    guard run.length() >= 3 else { continue }
    let mut stacked = true
    for i in 0..<(run.length() - 1) {
      let a = run[i].box().unwrap()
      let b = run[i + 1].box().unwrap()
      if b.y < a.y + a.h - row_overlap {
        stacked = false
      }
    }
    if stacked {
      found.push(run)
    }
  }
  found
}

///|
/// The total area of `elements`, in square points.
fn area(elements : Array[Element]) -> Double {
  elements.fold(init=0.0, (sum, e) => {
    match e.box() {
      Some(b) => sum + b.w * b.h
      None => sum
    }
  })
}

///|
/// The bar's measured checks on `captures`, the first of which is the
/// first screen with the first scenario the evidence holds.
fn bar(captures : Array[Capture], gather : Gather) -> Unit {
  guard captures.get(0) is Some(first) else { return }
  for c in captures {
    let id = c.id()
    let add = (rule : Rule, message : String, fix : String) => {
      gather.add(rule.finding(c.screen, message, fix), id)
    }
    let shown = Array::from_fixed_array(c.elements).filter(e => {
      !e.hidden && e.box() is Some(_)
    })
    let bars = shown.filter(e => e.role == "toolbar" || e.role == "sidebar")
    let sidebars = shown.filter(e => e.role == "sidebar")
    let chrome = (e : Element) => {
      e.role == "toolbar" ||
      e.role == "sidebar" ||
      e.role == "back" ||
      held(e, bars)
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
    // list of rows of words.
    if c.screen == first.screen &&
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
          run.iter().all(e => e.height.unwrap_or(0.0) <= row_most) &&
          b.w >= wb.w / 2.0 &&
          (b.y - ty).abs() <= 1.0 &&
          b.y - foot <= open_most
        })
      if listed {
        add(
          RecordList,
          "the first thing under the first screen's bar is a plain list of records",
          "build the first screen around the subject's one object or question (its figure, its drawing, its timeline, its map) above the rows or in their place; where a list is what this subject is, say so in the plan",
        )
      }
    }
    // An opened item, at the base text size: more of it fields and controls
    // than what it shows to read.
    let opened = !sidebars.is_empty() || shown.any(e => e.role == "back")
    let fields = content.filter(e => e.role == "text_field")
    if c.screen != first.screen &&
      c.variant.text_size == "large" &&
      !scrolled &&
      opened &&
      !fields.is_empty() {
      let read = content.filter(e => {
        (e.role == "text" && !e.heading) ||
        e.role == "image" ||
        e.role == "chart" ||
        e.role == "progress" ||
        e.holds_content()
      })
      let controls = content.filter(e => {
        (
          e.role == "text_field" ||
          e.role == "toggle" ||
          e.role == "picker" ||
          e.role == "slider" ||
          e.role == "button"
        ) &&
        !e.part &&
        !e.holds_content()
      })
      // A drawing no element reads (a `Canvas`) stands above the first.
      let drawn = match top {
        Some(t) =>
          t.y.unwrap_or(0.0) - foot > drawn_least ||
          t.role == "image" ||
          t.role == "chart"
        None => true
      }
      if !drawn && area(read) <= area(controls) {
        add(
          FormDetail,
          "the opened item is a form: its fields and controls take more of it than what it shows to read",
          "show the item: its facts, its state, its history, the content largest; put its editing behind Edit or in a sheet",
        )
      }
    }
    // Three rows or more led by the same mark.
    let marks = shown.filter(e => {
      (e.role == "toggle" || e.role == "image") && !e.part
    })
    let led = (m : Element) => {
      guard m.box() is Some(mb) else { false }
      let mb = mb.led(c.right_to_left)
      !shown.any(o => {
        !grouping(o.role) &&
        o.id != m.id &&
        o.box() is Some(ob) &&
        ob.led(c.right_to_left) is { x, y, h, .. } &&
        x < mb.x - 1.0 &&
        y < mb.y + mb.h &&
        y + h > mb.y
      })
    }
    for run in rows(marks, e => "\{e.role}|\{e.height.unwrap_or(0.0).round()}") {
      if run.iter().all(led) {
        add(
          LeadingMarks,
          "three or more rows lead with the same `\{run[0].role}`",
          "lead each row with what only this subject has (its own value or drawing), or with nothing; where a mark stays, say on the screen what it marks",
        )
        break
      }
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
