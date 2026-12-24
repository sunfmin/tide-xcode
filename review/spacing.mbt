// The spacing rule: the gaps and edges the app sets between its own
// elements, judged where a step of the design system's scale could set
// them, as measured on the trials' evidence in ADR 0063.

///|
/// How far apart, in points, macOS sets the radio buttons of a `Picker`
/// down its group, at every control size and font (macOS 27.2).
let radio_gap_down : Double = 6.0

///|
/// How far apart, in points, macOS sets them along a
/// `.horizontalRadioGroupLayout()` (macOS 27.2).
let radio_gap_along : Double = 8.0

///|
/// Whether the `gap` from `a` to `b`, below it or after it, is the one macOS
/// sets between a `Picker`'s radio buttons, within the half a point their
/// frames round by. Nothing read says which group a radio button is of: two
/// groups another distance apart are the app's to space.
fn within_radio_group(
  c : Capture,
  a : Element,
  b : Element,
  gap : Double,
  down : Bool,
) -> Bool {
  let set = if down { radio_gap_down } else { radio_gap_along }
  c.variant.platform is MacOS &&
  a.role == "radio" &&
  b.role == "radio" &&
  (gap - set).abs() <= 0.5
}

///|
/// Whether the texts `a` and `b` stand on two grounds: one is on a shape the
/// other is not on (a step's digit in its disc), and the gap between them is
/// that shape's inset too, whose edge no evidence holds. A ground the host
/// did not read says nothing.
fn on_two_grounds(a : Element, b : Element) -> Bool {
  let ground = (e : Element) => {
    e.background.bind(@tokens.Rgb::parse).map(c => (c.r, c.g, c.b))
  }
  a.role == "text" &&
  b.role == "text" &&
  ground(a) is Some(on) &&
  ground(b) is Some(other) &&
  apart(on, other) > ground_apart
}

///|
/// The most a gap is, in points, that joins two elements as a seam (a
/// List's rows, a segmented control's segments, a Stepper's halves) rather
/// than spacing them.
let seam : Double = 1.0

///|
/// How far apart, in points, the same gap may measure in two variants of
/// its screen and still be one constant: text sizes round a frame to half
/// a point at each end.
let steady_within : Double = 1.0

///|
/// How far, in points, a segment the system draws may reach past its
/// segmented control's frame: iOS draws an `.extraLarge` segment 49 pt tall
/// in the control's 48, 7 pt over the text a stack sets 8 below (iOS 27.2).
let segment_overreach : Double = 1.0

///|
/// Which of `boxes` are the segments of a segmented control: buttons or
/// tabs of one height on one line, each joined to the next by a seam, one of
/// them drawn as chosen.
fn segments(boxes : Array[Element]) -> Array[Bool] {
  let segment = boxes.map(_ => false)
  let row : Array[(Int32, Box)] = []
  for i, e in boxes {
    if (e.role == "button" || e.role == "tab") && e.box() is Some(b) {
      row.push((i, b))
    }
  }
  row.sort_by((p, q) => p.1.x.compare(q.1.x))
  let joined = (a : Box, b : Box) => {
    (a.y - b.y).abs() <= 0.5 &&
    (a.h - b.h).abs() <= 0.5 &&
    (b.x - (a.x + a.w)).abs() <= seam
  }
  // Each run of joined segments, from its first.
  for first in row {
    if row.iter().any(p => joined(p.1, first.1)) {
      continue
    }
    let run = [first]
    for next in row {
      if joined(run[run.length() - 1].1, next.1) {
        run.push(next)
      }
    }
    if run.length() >= 2 && run.iter().any(p => boxes[p.0].selected) {
      for p in run {
        segment[p.0] = true
      }
    }
  }
  segment
}

///|
/// How far, in points, macOS sets a `.formStyle(.columns)` Form's control
/// after its label (macOS 27.2).
let form_column_gap : Double = 8.0

///|
/// Which of `boxes` a Mac `.formStyle(.columns)` Form lays out in its rows:
/// each row's label text, its trailing edge in the Form's label column, and
/// what is level with it from the next. The Form adds no view or element of
/// its own (macOS 27.2): its column is known where two rows or more each
/// have a control that its label names and that starts
/// `form_column_gap` after it.
fn columns_form(c : Capture, boxes : Array[Element]) -> Array[Bool] {
  let rows = boxes.map(_ => false)
  guard c.variant.platform is MacOS else { rows }
  // Each label, the trailing edge it ends at, and what starts the gap after
  // it, level with it.
  let pairs : Array[(Int32, Int32, Double)] = []
  for t, text in boxes {
    guard text.role == "text" && text.box() is Some(tb) else { continue }
    let tb = tb.led(c.right_to_left)
    let end = tb.x + tb.w
    for e, other in boxes {
      guard other.role != "text" && other.box() is Some(eb) else { continue }
      let eb = eb.led(c.right_to_left)
      if tb.y < eb.y + eb.h &&
        eb.y < tb.y + tb.h &&
        (eb.x - end - form_column_gap).abs() <= 0.5 {
        pairs.push((t, e, end))
      }
    }
  }
  // A column: the trailing edge two rows or more end at, each a control
  // its label names.
  let named = pairs.filter(p => {
    boxes[p.1].label is Some(label) &&
    label != "" &&
    boxes[p.0].text == Some(label)
  })
  for p in pairs {
    let shared = named.iter().filter(q => (q.2 - p.2).abs() <= 0.5).count()
    if shared >= 2 {
      rows[p.0] = true
      rows[p.1] = true
    }
  }
  rows
}

///|
/// The element `id` names in `c`, where exactly one visible element has it.
fn Capture::only(self : Capture, id : String) -> Element? {
  let found = self.elements
    .iter()
    .filter(e => !e.hidden && e.id == id)
    .collect()
  if found.length() == 1 {
    Some(found[0])
  } else {
    None
  }
}

///|
/// The gap from `a` to `b`, `b` below `a` or, along its row, after it, as
/// `c` reads its leading edge.
fn gap_between(c : Capture, a : Element, b : Element, down : Bool) -> Double? {
  guard a.box() is Some(ab) && b.box() is Some(bb) else { None }
  let ab = ab.led(c.right_to_left)
  let bb = bb.led(c.right_to_left)
  Some(if down { bb.y - (ab.y + ab.h) } else { bb.x - (ab.x + ab.w) })
}

///|
/// What the spacing rule finds in the capture `c`, against `system`;
/// `captures` holds its other variants; `place`, whether the design plan
/// follows a plan of a place, whose marks are its drawing's.
fn spacing(
  c : Capture,
  captures : Array[Capture],
  system : @tokens.DesignSystem,
  gather : Gather,
  place~ : Bool,
) -> Unit {
  let id = c.id()
  let led = (e : Element) => e.box().map(b => b.led(c.right_to_left))
  let scale = system.spacing.iter().map(m => m.value).collect()
  let biggest = scale.iter().fold(init=0.0, (a, b) => @cmp.maximum(a, b))
  let boxes = c.elements
    .iter()
    .filter(e => !e.hidden && e.box() is Some(_))
    .collect()
  // The system's bars, and what they hold, are its own.
  let bars = boxes.filter(e => e.role == "toolbar" || e.role == "sidebar")
  let parent_of = boxes.map(e => parent(boxes, e, window=None))
  // The app's elements: none the system places. A `container` is a
  // layout's (a List's or Form's section and its header, a scroll view, a
  // column), a `part` a stock control's (a Stepper's half, a Table's cell,
  // a scroll bar), a row or a header a stock List lays out is as wide as
  // its section, and a Mac columns Form sets its rows' labels and controls.
  // A drawing's marks are spaced by what they measure (a plan's paths at
  // its scale), not by a stack's spacing. In an inspector at regular width
  // a grouped Form's sections and headers are on its glass, and the host
  // reads no fill of them: a `container` there with no `background` is one.
  // A Mac sheet is a surface of its own: under it only what it holds is
  // judged, as the window's is where no sheet covers it (its rows hidden,
  // their values left beside it, are no stack).
  let form = columns_form(c, boxes)
  let sheet = c.sheet().map(s => [s])
  let drawing = c.drawing(place~)
  let inspectors = c.inspectors()
  let section = (s : Element) => {
    grouping(s.role) &&
    (c.stock(s) || (s.background is None && held(s, inspectors)))
  }
  let mine = boxes.mapi((i, e) => {
    guard !form[i] && !drawing.contains(e.id) else { return false }
    guard e.box() is Some(eb) else { return false }
    let row = boxes
      .iter()
      .any(s => {
        s.id != e.id &&
        section(s) &&
        s.box() is Some(sb) &&
        (eb.x - sb.x).abs() <= 0.5 &&
        (eb.w - sb.w).abs() <= 0.5
      })
    !grouping(e.role) &&
    !e.part &&
    e.role != "back" &&
    !held(e, bars) &&
    !row &&
    sheet.map(s => held(e, s)).unwrap_or(true)
  })
  let sibling = (i : Int32, j : Int32) => {
    parent_of[i].map(p => p.id) == parent_of[j].map(p => p.id)
  }
  // Laid out together: no sibling partly covers it.
  let covered = boxes.mapi((i, a) => {
    guard a.box() is Some(ab) else { return false }
    for j, b in boxes {
      if i != j && sibling(i, j) && b.box() is Some(bb) && ab.overlaps(bb) {
        return true
      }
    }
    false
  })
  let judged = (i : Int32) => mine[i] && !covered[i]
  // Starts its row: no sibling on its row ends before its leading edge. One
  // in the middle of a row is placed by the row, not aligned to an edge.
  let first = boxes.mapi((i, a) => {
    guard led(a) is Some(ab) else { return false }
    for j, b in boxes {
      if i != j &&
        judged(j) &&
        sibling(i, j) &&
        led(b) is Some(bb) &&
        ab.y < bb.y + bb.h &&
        bb.y < ab.y + ab.h &&
        bb.x + bb.w <= ab.x + 0.5 {
        return false
      }
    }
    true
  })
  // Shares its row with a text on another ground: a shape stands there, and
  // whether it or the words make the row's height no evidence says.
  let by_shape = boxes.mapi((i, a) => {
    guard a.box() is Some(ab) else { return false }
    for j, b in boxes {
      if i != j &&
        sibling(i, j) &&
        on_two_grounds(a, b) &&
        b.box() is Some(bb) &&
        ab.y < bb.y + bb.h &&
        bb.y < ab.y + ab.h {
        return true
      }
    }
    false
  })
  let segment = segments(boxes)
  // Each of the app's elements and its nearest sibling below it and after
  // it on its row: the gaps a stack's spacing sets.
  let gaps : Array[(Int32, Int32, Double, Bool)] = []
  for i, a in boxes {
    guard judged(i) && led(a) is Some(ab) else { continue }
    let mut below : (Int32, Double)? = None
    let mut after : (Int32, Double)? = None
    for j, b in boxes {
      guard i != j && judged(j) && sibling(i, j) && led(b) is Some(bb) else {
        continue
      }
      let across = ab.x < bb.x + bb.w && bb.x < ab.x + ab.w
      let along = ab.y < bb.y + bb.h && bb.y < ab.y + ab.h
      let down = bb.y - (ab.y + ab.h)
      if across && down >= -0.5 && (below is None || below.unwrap().1 > down) {
        below = Some((j, down))
      }
      let past = bb.x - (ab.x + ab.w)
      if along && past >= -0.5 && (after is None || after.unwrap().1 > past) {
        after = Some((j, past))
      }
    }
    if below is Some((j, gap)) {
      gaps.push((i, j, gap, true))
    }
    if after is Some((j, gap)) {
      gaps.push((i, j, gap, false))
    }
  }
  // The same screen and state in the platform's other variants.
  let kin = captures.filter(o => {
    o.screen == c.screen &&
    o.state == c.state &&
    o.variant.platform == c.variant.platform
  })
  // A stack's spacing sets the same gap in every variant; what a flexible
  // space or the width leaves changes with the words.
  // So does an edge it aligns: one a datum places (a plot's mark) moves.
  let steady = (
    a : Element,
    b : Element,
    measure : (Capture, Element, Element) -> Double?,
    value : Double,
  ) => {
    kin
    .iter()
    .all(o => {
      match (o.only(a.id), o.only(b.id)) {
        (Some(oa), Some(ob)) =>
          measure(o, oa, ob) is Some(v) && (v - value).abs() <= steady_within
        _ => true
      }
    })
  }
  let offset = (o : Capture, a : Element, b : Element) => {
    match (a.box(), b.box()) {
      (Some(ab), Some(bb)) =>
        Some((ab.led(o.right_to_left).x - bb.led(o.right_to_left).x).abs())
      _ => None
    }
  }
  // The gaps the app sets: none macOS does inside a radio group, and none
  // measured past the edge of a shape a text stands on, or between two rows
  // that each hold one.
  let set_by_app = (g : (Int32, Int32, Double, Bool)) => {
    !within_radio_group(c, boxes[g.0], boxes[g.1], g.2, g.3) &&
    !on_two_grounds(boxes[g.0], boxes[g.1]) &&
    !(g.3 && by_shape[g.0] && by_shape[g.1])
  }
  for g in gaps {
    let (i, j, gap, down) = g
    let a = boxes[i]
    let b = boxes[j]
    // Edges: one stacked over the other, each the first of its row, within
    // the scale's largest step, their leading edges a point or a few apart,
    // neither centred on the other nor sharing its trailing edge.
    if down &&
      first[i] &&
      first[j] &&
      gap <= biggest + 0.5 &&
      led(a) is Some(ab) &&
      led(b) is Some(bb) {
      let edge = (ab.x - bb.x).abs()
      let centred = (ab.x + ab.w / 2.0 - (bb.x + bb.w / 2.0)).abs() <= 0.5
      let ended = (ab.x + ab.w - (bb.x + bb.w)).abs() <= 0.5
      if edge >= edge_least &&
        edge <= edge_most &&
        !centred &&
        !ended &&
        steady(a, b, offset, edge) {
        gather.add(
          Spacing.finding(
            c.at(b.id),
            "`\{b.id}` starts \{pt(edge)} pt off `\{a.id}`'s leading edge",
            "align the two on one leading edge",
          ),
          id,
        )
      }
    }
    // A segment may be drawn past its control's frame, into the gap.
    let reach = if segment[i] || segment[j] { segment_overreach } else { 0.0 }
    guard !scale.is_empty() &&
      set_by_app(g) &&
      gap > seam + 0.25 &&
      gap <= biggest + 0.5 &&
      !scale.iter().any(s => gap >= s - reach - 0.5 && gap <= s + 0.5) else {
      continue
    }
    // A constant repeats: the same gap between other pairs too.
    let same = gaps
      .iter()
      .filter(h => set_by_app(h) && (h.2 - gap).abs() <= 0.5)
      .count()
    if same >= 2 &&
      steady(a, b, (o, oa, ob) => gap_between(o, oa, ob, down), gap) {
      gather.add(
        Spacing.finding(
          c.at(b.id),
          "`\{a.id}` to `\{b.id}` is \{pt(gap)} pt, off the spacing scale \{scale.map(pt).join(", ")}",
          "space them by a step of the design system's `spacing`",
        ),
        id,
      )
    }
  }
}
