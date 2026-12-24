// The taste rules: what the catalog's taste entries checkable from the
// captures and the view tree (`basis: 截图`) say, judged on one capture's
// elements and their frames. Each threshold, and the captures it was
// measured on, is recorded in ADR 0003.

///|
/// The most prominent actions a screen shows.
let most_prominent : Int32 = 2

///|
/// The iOS touch target, in points: no Mac control's height.
let ios_target : Double = 44.0

///|
/// The least a tile is each way, in points, half again `ios_target`: macOS
/// draws a push button around a label framed at that at most 64 pt tall, its
/// `.extraLarge` bezel (macOS 27.2).
let tile_least : Double = 66.0

///|
/// Sizes of iOS's text styles that no macOS text style has, in points.
let ios_only_points : Array[Double] = [34.0, 28.0, 20.0, 16.0]

///|
/// The widest a text field reads well in a wide window, in points, and as a
/// share of the window's width: also the farthest a control row's label and
/// its control (an iOS Toggle's switch) sit apart, and, in points, the widest
/// a push button is, stretched across a form's column.
let field_most : Double = 600.0

///|
let field_share : Double = 0.8

///|
/// The narrowest iPad window drawn at regular width, in points: half of a
/// 13-inch iPad in landscape (678) is regular, half of an 11-inch one (590)
/// compact. Narrower, an iPad draws the phone's stack, judged as a phone's.
let regular_least : Double = 640.0

///|
/// The most room under a thread's docked reply to the window's foot, in
/// points: 8 on a Mac, 28 on an iPad, 42 on an iPhone over its home
/// indicator; a list's add field with its button beside it ends 95 or more
/// above (the QA trials' captures, 2026-12-21).
let docked_most : Double = 60.0

///|
/// The most characters a line of text holds and still reads well.
let line_most : Double = 80.0

///|
/// Leading edges this far apart, in points, are meant to be one edge.
let edge_least : Double = 1.0

///|
let edge_most : Double = 4.0

///|
/// The most distinct sizes of text on one screen, whatever their weights.
let sizes_most : Int32 = 5

///|
/// Words and phrases nobody using an app writes, developer text wherever
/// they stand.
let developer_phrases : Array[String] = ["lorem", "ipsum", "foo", "on the host"]

///|
/// Words of a developer's, a test's or the tool's vocabulary that people
/// write too ("Test the smoke alarms"): developer text only where nothing
/// but them, `generic_nouns` and numbers is said.
let developer_words : Array[String] = [
  "test", "dummy", "placeholder", "host", "capture", "scenario", "fixture", "simulator",
  "debug",
]

///|
/// Nouns that, followed by a number (`Item 1`) or beside one of
/// `developer_words` (`Test item`), name a placeholder.
let generic_nouns : Array[String] = [
  "item", "task", "row", "cell", "entry", "note", "user", "test", "title", "sample",
]

///|
/// A frame: x, y, width, height, in points.
#derive(Eq, Debug)
struct Box {
  x : Double
  y : Double
  w : Double
  h : Double
}

///|
fn Element::box(self : Element) -> Box? {
  match (self.x, self.y, self.width, self.height) {
    (Some(x), Some(y), Some(w), Some(h)) => Some({ x, y, w, h, })
    _ => None
  }
}

///|
/// The least size of a section's figure, text no heading in its rows that its
/// header is not judged against: title 3's, on macOS where `mac`, else iOS.
fn section_figure_least(mac : Bool) -> Double? {
  @tokens.style_points("title3", mac~)
}

///|
/// The size of the Mac's body text, in points.
let mac_body : Double = 13.0

///|
/// How wide `text` is set on one line at `points`: a character half as wide
/// as its points, a CJK one as wide.
fn set_width(text : StringView, points : Double) -> Double {
  text
  .iter()
  .fold(init=0.0, (sum, c) => {
    sum + (if c.to_int() >= 0x2E80 { points } else { points / 2.0 })
  })
}

///|
/// Whether `self` is a button outside a List at its own `points` whose label
/// is too long for one line of its width: its words, wrapped, make its height.
/// One that draws a symbol draws none of its label.
fn Element::wrapped_row(self : Element) -> Bool {
  guard self.role == "button" &&
    self.hit is None &&
    self.symbol is None &&
    self.label is Some(l) &&
    self.width is Some(w) &&
    self.points is Some(points) else {
    return false
  }
  set_width(l, points) > w
}

///|
/// How many times the height of its words a button is, at least, where it
/// holds a picture beside them: over the trials' Macs a row of words is 2.8 at
/// most, a drawing over its name and a line 4.9 or more (ADR 0130).
let pictured_least : Double = 3.0

///|
/// Whether `self` is a mark of a drawing: a button whose words the host reads
/// none of (not `measured`), or one that holds a picture beside its words, a
/// tile (`tile_least`) far taller than the lines they take in its width, each
/// text its label combines (SwiftUI joins them with ", ") on lines of its own,
/// a line 1.3 times its points tall.
/// A List row's (`hit`) is none: what it stacks makes its height.
fn Element::drawn_mark(self : Element) -> Bool {
  guard self.role == "button" else { return false }
  guard self.measured else { return true }
  guard self.hit is None &&
    self.label is Some(l) &&
    self.box() is Some({ w, h, .. }) &&
    self.largest_points() is Some(points) &&
    w >= tile_least &&
    h >= tile_least else {
    return false
  }
  let lines = l
    .split(", ")
    .fold(init=0.0, (sum, t) => sum + (set_width(t, points) / w).ceil())
  h >= pictured_least * lines * points * 1.3
}

///|
/// Whether `self` is as tall as iOS's touch target makes it: at least
/// `ios_target`, the bezel macOS draws around a label framed to it included.
/// A Mac List row's (`hit`) height is what its label stacks (lines of text,
/// a picture), and a button's whose label the host reads no words off (not
/// `measured`: a drawing, an image) is its drawing's, as is a button's whose
/// label combines several texts (SwiftUI joins them with ", "), which may
/// stack them in lines: each is sized to the target only by a frame of it,
/// as tall as it to half a point. One `symbol` shorter than the target makes
/// no such height: its button's is its frame's.
fn Element::framed_to_target(self : Element) -> Bool {
  let height = self.height.unwrap_or(0.0)
  let stacked = self.label is Some(l) && l.contains(", ")
  let framed = self.symbol is Some(s) && s.h < ios_target
  if self.hit is Some(_) ||
    (self.role == "button" && !framed && (!self.measured || stacked)) {
    (height - ios_target).abs() <= 0.5
  } else {
    height >= ios_target
  }
}

///|
/// `self` as its row among `shown` has it: a button is one the host reads no
/// words off (not `measured`) where it reads none off another of the row's, of
/// one frame in one innermost container, as one view draws them all and their
/// pixels alone part them. One whose words are `covered`, or that draws a
/// `symbol`, is read none for that, and says nothing of the others.
fn Element::as_its_row(self : Element, shown : Array[Element]) -> Element {
  guard self.role == "button" && self.measured && self.box() is Some(b) else {
    return self
  }
  let within = (e : Element) => parent(shown, e, window=None).map(p => p.id)
  let same = (p : Double, q : Double) => (p - q).abs() <= 0.5
  let drawn = shown
    .iter()
    .any(e => {
      e.role == "button" &&
      !e.part &&
      !e.measured &&
      !e.covered &&
      e.symbol is None &&
      e.box() is Some(o) &&
      same(o.y, b.y) &&
      same(o.w, b.w) &&
      same(o.h, b.h) &&
      within(e) == within(self)
    })
  { ..self, measured: !drawn, }
}

///|
/// Whether `self` is a button larger than any push button framed to iOS's
/// touch target, its content's size: both ways, a picture or a tile; or wider
/// than a form's column, a row of content (a chart's lane). No color
/// tells one: a captioned tile's words are measured as a push button's are.
/// A List row's (`hit`) is none: what it stacks makes its height
/// (`framed_to_target`).
fn Element::holds_content(self : Element) -> Bool {
  let width = self.width.unwrap_or(0.0)
  self.role == "button" &&
  self.hit is None &&
  (
    width > field_most ||
    (width >= tile_least && self.height.unwrap_or(0.0) >= tile_least)
  )
}

///|
/// Whether `self` is a drawing that is a slider to VoiceOver (a `Canvas`
/// with a `Slider` as its `.accessibilityRepresentation`), as tall as it is
/// drawn: a tile's height or more, where macOS draws a stock slider at its
/// control size whatever its frame (ADR 0045).
fn Element::drawn_slider(self : Element) -> Bool {
  self.role == "slider" && self.height.unwrap_or(0.0) >= tile_least
}

///|
/// The least of a drawing's marks that stand beside another of them: two
/// rows of two at least, more than a form's pair of buttons over a third.
let drawing_least : Int32 = 4

///|
/// The ids of the app's buttons that draw a plan, a chart or a grid to
/// their content's measure (a bed at its metres times the plot's scale, a
/// `Fit` grid's cells), not controls the platform lays out: of one innermost
/// container, `drawing_least` or more of them set beside another on a row,
/// and two over one another in a column. A keypad's keys, the container's
/// buttons framed to `ios_target` when they are all of one width, are
/// controls wherever they stand, as are a List's row (`hit`) and a stock
/// control's `part`; a plan's marks that its scale makes as tall on one
/// display vary in width (a boat's length), and stay a drawing. Where the
/// design plan follows `a plan of a place` (`place`), `drawing_least` or more
/// such buttons of one container are its marks too, wherever they lie, as
/// `.position` sets each where its thing is (a trap down a river's bend),
/// unless they share an edge or a centre, as a stack aligns what it holds.
/// A button of one `symbol` is a mark only among others of one, or where a
/// button of none is as large, as a keypad's keys are beside its delete: a
/// minus and a plus beside a plan, in its container, are controls (`apart`).
fn Capture::drawing(self : Capture, place~ : Bool = false) -> Array[String] {
  let boxes = self.elements
    .iter()
    .filter(e => !e.hidden && e.box() is Some(_))
    .collect()
  let buttons = boxes.filter(e => e.role == "button" && !e.part && e.hit is None)
  let within = buttons.map(e => parent(boxes, e, window=None).map(p => p.id))
  let apart = buttons.mapi((i, e) => {
    e.symbol is Some(_) &&
    !buttons
    .mapi((j, b) => {
      within[j] == within[i] &&
      b.symbol is None &&
      (b.width, b.height) == (e.width, e.height)
    })
    .contains(true)
  })
  let drawn : Array[String] = []
  for i, a in buttons {
    guard !drawn.contains(a.id) else { continue }
    let mates : Array[Element] = []
    for j, b in buttons {
      if within[j] == within[i] && apart[j] == apart[i] {
        mates.push(b)
      }
    }
    let keys = mates.filter(e => {
      (e.height.unwrap_or(0.0) - ios_target).abs() <= 0.5
    })
    let one_width = keys.all(k => {
      (k.width.unwrap_or(0.0) - keys[0].width.unwrap_or(0.0)).abs() <= 0.5
    })
    let group = if one_width {
      mates.filter(e => !keys.contains(e))
    } else {
      mates
    }
    guard group.length() > 0 && group.contains(a) else { continue }
    let boxed = group.map(e => e.box().unwrap())
    let beside = (p : Box, q : Box) => {
      p.y < q.y + q.h &&
      q.y < p.y + p.h &&
      (p.x + p.w <= q.x || q.x + q.w <= p.x)
    }
    let over = (p : Box, q : Box) => {
      p.x < q.x + q.w &&
      q.x < p.x + p.w &&
      (p.y + p.h <= q.y || q.y + q.h <= p.y)
    }
    let paired = boxed.filter(p => boxed.iter().any(q => beside(p, q))).length()
    let stacked = boxed.iter().any(p => boxed.iter().any(q => over(p, q)))
    let aligned = (at : (Box) -> Double) => {
      boxed.all(b => (at(b) - at(boxed[0])).abs() <= 0.5)
    }
    let placed = place &&
      group.length() >= drawing_least &&
      !aligned(b => b.x) &&
      !aligned(b => b.x + b.w) &&
      !aligned(b => b.x + b.w / 2.0) &&
      !aligned(b => b.y) &&
      !aligned(b => b.y + b.h) &&
      !aligned(b => b.y + b.h / 2.0)
    if (paired >= drawing_least && stacked) || placed {
      group.each(e => drawn.push(e.id))
    }
  }
  drawn
}

///|
/// The smallest box holding `self` and `other`.
fn Box::union(self : Box, other : Box) -> Box {
  let x = @cmp.minimum(self.x, other.x)
  let y = @cmp.minimum(self.y, other.y)
  let w = @cmp.maximum(self.x + self.w, other.x + other.w) - x
  let h = @cmp.maximum(self.y + self.h, other.y + other.h) - y
  { x, y, w, h, }
}

///|
/// Whether `self` and `other` partly cover each other, by more than half a
/// point each way, neither within the other.
fn Box::overlaps(self : Box, other : Box) -> Bool {
  let wide = @cmp.minimum(self.x + self.w, other.x + other.w) -
    @cmp.maximum(self.x, other.x)
  let tall = @cmp.minimum(self.y + self.h, other.y + other.h) -
    @cmp.maximum(self.y, other.y)
  wide > 0.5 && tall > 0.5 && !self.within(other) && !other.within(self)
}

///|
/// Whether `self` lies within `other`, to half a point.
fn Box::within(self : Box, other : Box) -> Bool {
  self.x >= other.x - 0.5 &&
  self.y >= other.y - 0.5 &&
  self.x + self.w <= other.x + other.w + 0.5 &&
  self.y + self.h <= other.y + other.h + 0.5
}

///|
/// The box as its window reads, its `x` growing from the leading side to the
/// trailing one: as it is left to right, mirrored `right_to_left`. Only
/// boxes led alike compare, as a mirrored `x` is below zero.
fn Box::led(self : Box, right_to_left : Bool) -> Box {
  if right_to_left {
    { ..self, x: -(self.x + self.w), }
  } else {
    self
  }
}

///|
fn Box::same(self : Box, other : Box) -> Bool {
  self.within(other) && other.within(self)
}

///|
/// Whether `e` lies within one of `among`, itself aside.
fn held(e : Element, among : Array[Element]) -> Bool {
  e.box() is Some(b) &&
  among.iter().any(t => t.id != e.id && t.box() is Some(tb) && b.within(tb))
}

///|
/// The window of `variant`, in points, as its size `<width>x<height>` says.
fn window(variant : Variant) -> Box? {
  match variant.size.split("x").to_array() {
    [w, h] => {
      let w = @string.parse_int(w) catch { _ => return None }
      let h = @string.parse_int(h) catch { _ => return None }
      Some({ x: 0.0, y: 0.0, w: w.to_double(), h: h.to_double(), })
    }
    _ => None
  }
}

///|
/// The columns that part the window, each a `container` from its head to its
/// foot: an inspector, a split view's; or the one on its `trailing` edge.
fn Capture::columns(self : Capture, trailing~ : Bool = false) -> Array[Element] {
  guard window(self.variant) is Some(wb) else { return [] }
  let edge = if self.right_to_left { 0.0 } else { wb.w }
  self.elements
  .iter()
  .filter(e => {
    e.role == "container" &&
    !e.hidden &&
    e.box() is Some(b) &&
    b.h >= wb.h - 0.5 &&
    b.w < wb.w - 0.5 &&
    (
      !trailing ||
      (b.led(self.right_to_left) is { x, w, .. } && x + w >= edge - 0.5)
    )
  })
  .collect()
}

///|
/// The inspector of a Mac's or an iPad's window, its trailing column, and of
/// an iPhone's at regular width (the iPhone Duo's inner display). At compact
/// width iOS presents one as a sheet, which is none.
fn Capture::inspectors(self : Capture) -> Array[Element] {
  if self.variant.platform is IOS &&
    !(window(self.variant) is Some(wb) && wb.w >= regular_least) {
    []
  } else {
    self.columns(trailing=true)
  }
}

///|
/// Whether `self` stands in one of `columns` by width alone: what is scrolled
/// past a column's foot is still its own.
fn Box::beneath(self : Box, columns : Array[Element]) -> Bool {
  columns
  .iter()
  .any(p => {
    p.box() is Some(c) &&
    self.x >= c.x - 0.5 &&
    self.x + self.w <= c.x + c.w + 0.5
  })
}

///|
/// The fills that `among`, the evidence's captures, show beside the rest at
/// `large`, never as wide as the window, where `self` is the same screen at
/// an accessibility size, which stacks what stood side by side: a drawing
/// beside its figure there stands under it here, no second ground.
fn Capture::stacked_fills(
  self : Capture,
  among : Array[Capture],
) -> Array[String] {
  guard self.variant.text_size.has_prefix("accessibility") &&
    among
    .iter()
    .find_first(c => {
      c.screen == self.screen &&
      c.state == self.state &&
      c.variant == { ..self.variant, text_size: "large", }
    })
    is Some(base) &&
    window(base.variant) is Some(win) else {
    return []
  }
  let filled = base.elements
    .iter()
    .filter(e => e.role == "container" && !e.hidden && e.box() is Some(_))
    .collect()
  let grounds = filled.filter(e => e.box().unwrap().spans(win))
  filled
  .filter_map(e => e.background)
  .filter(f => !grounds.iter().any(g => g.background == Some(f)))
}

///|
/// Whether `self` is as wide as `window`, from its leading side.
fn Box::spans(self : Box, window : Box) -> Bool {
  self.x <= 0.5 && self.w >= window.w - 1.0
}

///|
/// The pane of a split view at regular width, what lies in none of its
/// columns, beside a leading one (the sidebar's); none where no leading
/// column parts the window, or an iPhone is compact.
fn Capture::pane(self : Capture) -> ((Element) -> Bool)? {
  guard !self.compact() else { return None }
  let columns = self.columns()
  let trailing = self.columns(trailing=true)
  guard columns.iter().any(c => !trailing.iter().any(t => t.id == c.id)) else {
    return None
  }
  Some(e => !held(e, columns))
}

///|
/// Whether the form of `fields` (its `text_field`s outside the bars) is
/// modal, a sheet or an editor that can be cancelled: a field outside the
/// window's inspector, and the capture either the form alone (no `sidebar`
/// and no `back` shown) or a Mac's sheet drawn over the window, beside its
/// sidebar, over what it hid (`hidden`), which only a sheet hides. Its
/// edits wait for its confirmation; an item opened beside a sidebar, under
/// a back button or in an inspector applies them as they are made.
fn Capture::modal(self : Capture, fields : Array[Element]) -> Bool {
  let shown = self.elements.iter().filter(e => !e.hidden)
  let inspectors = self.inspectors()
  !fields.iter().all(f => held(f, inspectors)) &&
  (
    !shown.any(e => e.role == "sidebar" || e.role == "back") ||
    self.elements.iter().any(e => e.hidden)
  )
}

///|
/// The `text_field`s shown outside the bars and the sidebar: a form's, or a
/// thread's docked reply. One in a bar or the sidebar (the toolbar's draft,
/// the sidebar's add row) adds to the list.
fn Capture::fields(self : Capture) -> Array[Element] {
  let shown = Array::from_fixed_array(self.elements).filter(e => !e.hidden)
  let bars = shown.filter(e => e.role == "toolbar" || e.role == "sidebar")
  shown.filter(e => e.role == "text_field" && !held(e, bars))
}

///|
/// Whether `fields` (the `text_field`s outside the bars) are one thread's
/// docked reply, which takes the next turn and edits nothing: one field,
/// whole, at the window's foot, every text of its column starting above it
/// (a turn may run on behind it), and one button, its send, level with it.
fn Capture::docked_reply(self : Capture, fields : Array[Element]) -> Bool {
  guard fields is [field] &&
    field.box() is Some(f) &&
    window(self.variant) is Some(wb) &&
    f.within({ ..wb, y: wb.h - docked_most - f.h, h: docked_most + f.h, }) else {
    return false
  }
  let others = self.columns().filter(p => !held(field, [p]))
  let column = self.elements
    .iter()
    .filter(e => !e.hidden && e.box() is Some(b) && !b.beneath(others))
    .collect()
  let level = column.filter(e => {
    e.role == "button" &&
    !e.part &&
    e.box() is Some(b) &&
    b.y < f.y + f.h &&
    b.y + b.h > f.y &&
    (b.x >= f.x + f.w - 0.5 || b.x + b.w <= f.x + 0.5)
  })
  level.length() == 1 &&
  column.iter().all(e => e.role != "text" || (e.box() is Some(b) && b.y < f.y))
}

///|
/// Whether `role` groups others: the containers, the toolbar and sidebar.
fn grouping(role : String) -> Bool {
  role == "container" || role == "toolbar" || role == "sidebar"
}

///|
/// The part of the box between the head and the foot of `window`; all of it
/// where no window is known or none of it shows.
fn Box::shown(self : Box, window : Box?) -> Box {
  guard window is Some(w) else { self }
  let y = @cmp.maximum(self.y, w.y)
  let h = @cmp.minimum(self.y + self.h, w.y + w.h) - y
  if h > 0.0 {
    { ..self, y, h, }
  } else {
    self
  }
}

///|
/// The innermost element of `among` grouping `e`, `e` itself aside: the one
/// around what shows of `e` in `window`, as a row scrolled partly out of it
/// stands out of its list too; around the whole of `e` where that is None.
fn parent(among : Array[Element], e : Element, window~ : Box?) -> Element? {
  guard e.box() is Some(whole) else { None }
  let b = whole.shown(window)
  let mut best : (Element, Double)? = None
  for c in among {
    guard grouping(c.role) && c.id != e.id && c.box() is Some(cb) else {
      continue
    }
    guard b.within(cb) && !cb.within(whole) else { continue }
    let area = cb.w * cb.h
    match best {
      Some((_, a)) if a <= area => ()
      _ => best = Some((c, area))
    }
  }
  best.map(p => p.0)
}

///|
/// The names of `elements`, the first three and a count of the rest: each its
/// id, quoted, or what `called` says of it.
fn names(
  elements : Array[Element],
  called~ : (Element) -> String = e => "`\{e.id}`",
) -> String {
  let shown = elements.iter().take(3).map(called).collect()
  let more = elements.length() - shown.length()
  if more > 0 {
    "\{shown.join(", ")} and \{more} more"
  } else {
    shown.join(", ")
  }
}

///|
/// A number of points as the messages write it.
fn pt(value : Double) -> String {
  let rounded = (value * 10.0).round() / 10.0
  if rounded == rounded.floor() {
    rounded.to_int().to_string()
  } else {
    rounded.to_string()
  }
}

///|
/// The words of `text`, lowercased: its runs of letters and digits, those of
/// any script: from U+00C0 up, but for the symbols at U+2000 to U+2BFF.
fn words(text : String) -> Array[String] {
  let out = []
  let buf = StringBuilder()
  for c in text {
    if (c >= 'a' && c <= 'z') ||
      (c >= '0' && c <= '9') ||
      (c >= '\u{C0}' && !(c >= '\u{2000}' && c <= '\u{2BFF}')) {
      buf.write_char(c)
    } else if c >= 'A' && c <= 'Z' {
      buf.write_char((c.to_int() + 32).unsafe_to_char())
    } else {
      if buf.to_string() != "" {
        out.push(buf.to_string())
      }
      buf.reset()
    }
  }
  if buf.to_string() != "" {
    out.push(buf.to_string())
  }
  out
}

///|
/// Whether `text` is one identifier: no spaces, its letters joined by `_`
/// or `.`, or a lowercase letter followed by an uppercase one.
fn identifier(text : String) -> Bool {
  let cs = text.to_array()
  if cs.length() < 3 || cs.iter().any(c => c == ' ') {
    return false
  }
  let lower = (c : Char) => c >= 'a' && c <= 'z'
  let upper = (c : Char) => c >= 'A' && c <= 'Z'
  for i in 1..<cs.length() {
    let joined = i + 1 < cs.length() &&
      (cs[i] == '_' || cs[i] == '.') &&
      (lower(cs[i - 1]) || upper(cs[i - 1])) &&
      (lower(cs[i + 1]) || upper(cs[i + 1]))
    if joined || (lower(cs[i - 1]) && upper(cs[i])) {
      return true
    }
  }
  false
}

///|
/// The texts `text` joins: a row read as one element says its lines with a
/// comma between ("Test item, Due today"). A comma before a lowercase letter
/// is a sentence's own.
fn lines(text : String) -> Array[String] {
  let out : Array[String] = []
  for piece in text.split(", ") {
    let piece = piece.to_owned()
    match (out.last(), piece.iter().head()) {
      (Some(before), Some('a'..<='z')) =>
        out[out.length() - 1] = "\{before}, \{piece}"
      _ => out.push(piece)
    }
  }
  out
}

///|
/// Whether `word` is a number in digits.
fn number(word : String) -> Bool {
  word.iter().all(c => c >= '0' && c <= '9')
}

///|
/// Whether `line` is one coordinate of a place, as `Block 2` beside `Row 3`:
/// a noun and its number, and no placeholder's noun.
fn coordinate(line : String) -> Bool {
  words(line) is [noun, n] &&
  !number(noun) &&
  number(n) &&
  !generic_nouns.contains(noun) &&
  !developer_words.contains(noun)
}

///|
/// Why `text` reads as developer text, or `None`.
fn developer(text : String) -> String? {
  let ws = words(text)
  let spaced = " \{ws.join(" ")} "
  for phrase in developer_phrases {
    if spaced.contains(" \{phrase} ") {
      return Some("\"\{phrase}\"")
    }
  }
  let lines = lines(text)
  let place = lines.iter().any(coordinate)
  for line in lines {
    let said = words(line)
    if said.iter().any(w => developer_words.contains(w)) &&
      said
      .iter()
      .all(w => {
        developer_words.contains(w) || generic_nouns.contains(w) || number(w)
      }) {
      return Some("nothing but \"\{said.join(" ")}\"")
    }
    // A generic noun and a number warn only in a line that holds nothing
    // else (`Item 1`, never `Next, at row 48`). A count against a total,
    // `Row 47 / 120`, reads as `Row 47 of 120`: no placeholder reads so.
    let counted = words(line.replace_all(old="/", new=" of "))
    if !counted
      .iter()
      .all(w => {
        developer_words.contains(w) || generic_nouns.contains(w) || number(w)
      }) {
      continue
    }
    for i in 1..<said.length() {
      if generic_nouns.contains(said[i - 1]) &&
        number(said[i]) &&
        !(place && said[i - 1] == "row") {
        return Some("a placeholder \"\{said[i - 1]} \{said[i]}\"")
      }
    }
  }
  if identifier(text.trim().to_owned()) {
    return Some("an identifier")
  }
  None
}

///|
/// The Mac host reads the window through its toolbar, then the sheet's
/// content, centred below the bar (Canvas.placement). A pane can have the
/// same frame, but comes before the bar. Without a bar only a sheet can
/// account for a hidden element, which the host also reads before it.
fn Capture::sheet(self : Capture) -> Element? {
  guard self.variant.platform is MacOS && window(self.variant) is Some(win) else {
    return None
  }
  let mut start = 0
  let mut top = None
  for i, e in self.elements {
    if e.role == "toolbar" {
      top = e.box().map(b => b.y + b.h)
      start = i + 1
      break
    }
    if e.hidden {
      start = i + 1
    }
  }
  guard start > 0 else { return None }
  self.elements
  .iter()
  .drop(start)
  .find_first(e => {
    e.role == "container" &&
    !e.hidden &&
    e.box() is Some(b) &&
    (b.x * 2.0 + b.w - win.w).abs() <= 1.0 &&
    (b.y - top.unwrap_or(b.y)).abs() <= 0.5
  })
}

///|
/// What the taste rules find in the capture `c` of `captures`; `tool` where
/// the design plan's `## Reference` follows a tool of one value.
fn taste(
  c : Capture,
  captures : Array[Capture],
  gather : Gather,
  tool~ : Bool,
  place~ : Bool,
) -> Unit {
  let id = c.id()
  let screen = "\{c.screen}/\{c.state}"
  let shown = Array::from_fixed_array(c.elements).filter(e => !e.hidden)
  let mac = c.variant.platform is MacOS
  let win = window(c.variant)
  let led = (e : Element) => e.box().map(b => b.led(c.right_to_left))
  let add = (rule : Rule, at : String, message : String, fix : String) => {
    gather.add(rule.finding(at, message, fix), id)
  }
  let sidebars = shown.filter(e => e.role == "sidebar")
  let toolbars = shown.filter(e => e.role == "toolbar")
  let titled = (e : Element) => e.id == "navigation-title"
  // Compare a Table's values within each cell, then the remaining text
  // within the sheet or the window that shows it.
  let groups = shown.filter(Element::table_part)
  let sheet = c.sheet()
  if sheet is Some(sheet) {
    groups.push(sheet)
  }
  // What a bar covers or fades of what scrolls by it, from the bar to the
  // window's nearer edge, as the host reads it (ADR 0039): a text there,
  // wholly or partly, is blurred and veiled, as contrast leaves it unjudged,
  // and says nothing again (the starter's heading scrolled under an
  // iPhone's status bar once the bar takes its name). The bar's own words
  // are read: its title, and what it holds whose color the host measured,
  // as it measures none of what scrolls under it, which may lie wholly in
  // the bar's frame (an iPad's heading under its bar).
  let faded = toolbars.filter_map(t => {
    t
    .box()
    .map(b => {
      let edge = match win {
        Some(w) if b.y + b.h / 2.0 >= w.h / 2.0 => w.h
        _ => 0.0
      }
      b.union({ ..b, y: edge, h: 0.0, })
    })
  })
  let veiled = (e : Element) => {
    !titled(e) &&
    !(held(e, toolbars) && e.foreground is Some(_)) &&
    e.box() is Some(b) &&
    faded.iter().any(f => b.overlaps(f) || b.within(f))
  }
  let inspectors = c.inspectors()
  // Where an item is opened beside other content: a wide layout's
  // inspector, and on iOS and iPadOS a split view's pane.
  let columns : Array[(Element) -> Bool] = [e => held(e, inspectors)]
  if !mac && c.pane() is Some(pane) {
    columns.push(pane)
  }
  let said : Array[(String, String?, Array[Element])] = []
  for e in shown {
    guard (e.role == "text" || e.role == "text_field") && e.text is Some(t) else {
      continue
    }
    guard !veiled(e) else { continue }
    let t = t.trim().to_owned()
    guard t != "" else { continue }
    let group = groups.iter().find_first(c => held(e, [c])).map(c => c.id)
    match said.search_by(s => s.0 == t && s.1 == group) {
      Some(i) => said[i].2.push(e)
      None => said.push((t, group, [e]))
    }
  }
  for s in said {
    // A Mac window's title is the system's, read in the Window menu, Mission
    // Control and the Dock: it names the item opened (AD-177), as the field
    // that edits that name does. A text saying it again still repeats it.
    // The window is named by its sidebar's selected row too, as in Notes and
    // Mail: the one row that reads the same.
    let rows = s.2.filter(e => e.role == "text" && held(e, sidebars))
    let named = (e : Element) => {
      titled(e) || (rows.length() == 1 && e.id == rows[0].id)
    }
    let repeats = if mac &&
      s.2.iter().any(titled) &&
      s.2.iter().all(e => named(e) || e.role == "text_field") {
      s.2.filter(e => !named(e))
    } else {
      s.2
    }
    // The values of a Mac Form's rows, each under its own label, are a fact
    // each: two settings both `On`.
    // An opened item's row label in a wide layout's inspector names a fact
    // of it (`Snow`, 14 cm) where the content beside it may say the word as
    // something else (a chart's legend): it is read against that content
    // only when the inspector says the word once, as that label. On iOS and
    // iPadOS a row's value too (the entry's monsoon, `Dry`, beside a
    // legend's `Dry`), and in a split view's pane as in an inspector.
    let row = (e : Element) => c.row_label(e) || (!mac && c.row_value(e))
    let repeats = columns.fold(init=repeats, (repeats, within) => {
      let inside = repeats.filter(within)
      if inside is [one] && repeats.length() > 1 && row(one) {
        repeats.filter(e => e.id != one.id)
      } else {
        repeats
      }
    })
    let rows = repeats.filter_map(e => c.labelled_row(e))
    let facts = rows.length() == repeats.length() &&
      @hashset.HashSet(rows).length() == rows.length()
    if repeats.length() > 1 && !facts {
      add(
        Repeated,
        c.at(repeats[0].id),
        "\{names(repeats)} all read \"\{s.0}\"",
        // An item read says its title once: on the Mac that is the
        // window's, over its pane or inspector (ADR 0090).
        if mac && repeats.iter().any(titled) {
          "say it once: the Mac window's title is the item's one title, so the pane or inspector reading it carries none of its own; cut or reword the rest"
        } else {
          "say it once: keep the one the screen needs, usually the title, and cut or reword the rest"
        },
      )
    }
  }
  // The primary action.
  // The app's buttons: a stock control's part (a stepper's arrow) is no
  // action of the app's.
  let buttons = shown.filter(e => e.role == "button" && !e.part)
  // A choice drawn as chosen (a picker's chip) is its state, not an action.
  let prominent = buttons.filter(e => e.prominent && !e.selected)
  // Only a modal form (a sheet, an editor that can be cancelled) asks for a
  // prominent action, its confirmation: a list's or a browse screen's
  // create button is a plain bar or toolbar `+` (AD-173), as the platform
  // draws it. A field in a bar or the sidebar (the toolbar's draft, the
  // sidebar's add row) adds to the list, no form; the sidebar's buttons (its
  // rows, its toggle) navigate, and are no candidate for a confirmation. A
  // form beside a split view's sidebar, pushed under a back button, or in a
  // Mac's, an iPad's or an unfolded iPhone Duo's inspector, is the item opened, whose edits apply as
  // they are made: it asks for none, and a prominent button in its bar is a
  // Save it does not need. A sheet over that window is centred, out of its
  // inspector. A thread's docked reply takes the next turn: no form.
  let fields = c.fields()
  let form = !fields.is_empty() && !c.docked_reply(fields)
  let columns = c.columns()
  let modal = c.modal(fields)
  if form && modal && !buttons.is_empty() && prominent.is_empty() {
    add(
      Primary,
      screen,
      "no prominent primary action among \{names(buttons)}",
      "draw the form's confirmation prominent (`.borderedProminent`, or the toolbar's confirmation placement)",
    )
  }
  if form && !modal {
    for b in prominent {
      if b.enabled && held(b, toolbars) {
        add(
          Primary,
          c.at(b.id),
          "`\{b.id}` confirms edits to the item opened, which is no modal",
          "apply each edit as it is made, with no Save; keep a confirmation for a sheet or an editor that can be cancelled",
        )
      }
    }
  }
  if prominent.length() > most_prominent {
    add(
      Primary,
      screen,
      "\{prominent.length()} prominent actions: \{names(prominent)}",
      "keep one prominent action, two at most; draw the rest as secondary",
    )
  }
  // Whether `a` ends before `b` starts, as the window reads.
  let before = (a : Element, b : Element) => {
    led(a) is Some(ab) && led(b) is Some(bb) && ab.x + ab.w <= bb.x + 0.5
  }
  // A button that navigates has nowhere to go when disabled, and is no
  // form's main action (AD-174): the sidebar's, a bar's before its title (a
  // calendar's arrows), and the content's before the column that holds the
  // form (its days).
  let navigates = (b : Element) => {
    held(b, sidebars) ||
    (if held(b, toolbars) {
      shown.any(t => titled(t) && held(t, toolbars) && before(b, t))
    } else {
      fields.iter().all(f => columns.any(p => held(f, [p]) && before(b, p)))
    })
  }
  for b in buttons {
    if !b.enabled &&
      (
        (b.prominent && !b.selected) ||
        (form && prominent.is_empty() && !navigates(b))
      ) {
      add(
        Primary,
        c.at(b.id),
        "`\{b.id}` is disabled at rest",
        "keep the main action enabled and say on tap what is missing; disable it only while its request runs",
      )
    }
  }
  // The Mac's idiom.
  if mac {
    let sidebar = shown.any(e => e.role == "sidebar")
    for e in shown {
      if e.role == "back" && !sidebar {
        add(
          MacNavigation,
          c.at(e.id),
          "`\{e.id}` pushes a level in one full-width column, with no sidebar",
          "use NavigationSplitView: the levels in a sidebar, the content beside it",
        )
      }
    }
    if !buttons.is_empty() && !buttons.iter().any(e => held(e, toolbars)) {
      add(
        MacToolbar,
        screen,
        "the toolbar holds no action while \{names(buttons)} sit in the content",
        "put the window's actions in its toolbar (`.toolbar`), leaving the content to the content",
      )
    }
    let drawing = c.drawing(place~)
    for e in shown {
      if interactive_role(e.role) &&
        !e.part &&
        !drawing.contains(e.id) &&
        e.role != "picker" &&
        !e.wrapped_row() &&
        !e.multiline &&
        !e.holds_content() &&
        !e.drawn_slider() &&
        e.as_its_row(shown).framed_to_target() {
        add(
          MacSizing,
          c.at(e.id),
          "`\{e.id}` is \{pt(e.height.unwrap_or(0.0))} pt tall, sized to the iOS touch target of \{pt(ios_target)} pt",
          "let `.controlSize` size Mac controls; keep 44 pt targets to iOS",
        )
      }
      if e.text is Some(_) && e.points is Some(p) && ios_only_points.contains(p) {
        add(
          MacSizing,
          c.at(e.id),
          "`\{e.id}` is set at \{pt(p)} pt, an iOS text size",
          "set it in a macOS text style (body 13 pt)",
        )
      }
    }
  }
  // A wide window's fields and control rows at a readable width: the Mac's,
  // and an iPad's at regular width, where a phone's Form stretched across
  // the pane makes one field a bar and parts a label from its switch.
  let wide = mac ||
    (c.variant.platform is IPadOS && win is Some(wb) && wb.w >= regular_least)
  if wide {
    let limit = match win {
      Some(wb) => @cmp.minimum(field_most, wb.w * field_share)
      None => field_most
    }
    for e in shown {
      guard e.role == "text_field" && e.width is Some(w) && w > limit else {
        continue
      }
      add(
        Readable,
        c.at(e.id),
        "`\{e.id}` is \{pt(w)} pt wide",
        "size the field to what it holds (`.frame(maxWidth:)`), or keep the form at a readable width, leaving the window's width to the content",
      )
    }
    // A control row: a control holding its stock part (a Toggle's switch),
    // its label on the row's leading edge.
    for e in shown {
      guard interactive_role(e.role) && !e.part && led(e) is Some(row) else {
        continue
      }
      for p in shown {
        guard p.part && led(p) is Some(pb) && pb.within(row) else { continue }
        let apart = pb.x - row.x
        if apart > limit {
          add(
            Readable,
            c.at(e.id),
            "`\{e.id}`'s label and its control are \{pt(apart)} pt apart",
            "keep the form at a readable width (a column of about \{pt(field_most)} pt), so each label sits by its control",
          )
          break
        }
      }
    }
  }
  for e in shown {
    guard e.role == "text" &&
      e.text is Some(t) &&
      e.width is Some(w) &&
      e.points is Some(p) &&
      p > 0.0 else {
      continue
    }
    let per_line = w / (p * 0.5)
    if per_line > line_most && t.length().to_double() > line_most {
      add(
        Readable,
        c.at(e.id),
        "`\{e.id}` holds about \{pt(per_line)} characters a line",
        "bound the text column's width so a line holds about \{pt(line_most)} characters",
      )
    }
  }
  // Cards and backgrounds.
  let filled = shown.filter(e => {
    e.role == "container" && e.background is Some(_) && e.box() is Some(_)
  })
  // A drawing of the subject's own container (a chest, a shelf, a rack)
  // round its marks: it holds two or more (`drawn_mark`), at most one plain
  // button for what is done to them, and nothing else. A card round a form,
  // a list or worded buttons holds more. What it holds is what lies in it
  // and in no container within it, by their whole boxes: a chest of many
  // quilts runs on under the window's foot. A stock control's part, as the
  // scroll bar such a chest has, is the system's and not counted.
  let holds_marks = (e : Element) => {
    guard e.box() is Some(eb) else { false }
    let inside = shown.filter(x => {
      x.id != e.id &&
      !(x.role == "button" && x.part) &&
      x.box() is Some(xb) &&
      xb.within(eb)
    })
    let held = inside.filter(x => {
      let xb = x.box().unwrap()
      !inside
      .iter()
      .any(g => {
        grouping(g.role) &&
        g.id != x.id &&
        g.box() is Some(gb) &&
        xb.within(gb) &&
        !gb.within(xb)
      })
    })
    let marks = held.filter(x => x.drawn_mark()).length()
    marks >= 2 &&
    held.length() <= marks + 1 &&
    held.all(x => x.role == "button")
  }
  // A Mac sheet is a screen of its own over the window's, its inspector's too.
  let sheets = sheet.map_or([], s => [s])
  // Whether an inspector's column holds `e`.
  let inspected = (e : Element) => {
    !held(e, sheets) && e.box() is Some(b) && b.beneath(inspectors)
  }
  // The content's sides are the window's, or the inspector's beside it: a
  // pane that reaches the window's side reaches the inspector's once one is
  // opened, and is no more a card for it.
  let card = (e : Element) => {
    guard e.box() is Some(b) && win is Some(wb) else { false }
    let reaches = (p : Element) => {
      led(e) is Some(eb) && led(p) is Some(pb) && eb.x + eb.w > pb.x - 1.0
    }
    let inset = b.x >= 1.0 &&
      b.x + b.w <= wb.w - 1.0 &&
      (held(e, sheets) || inspected(e) || !inspectors.iter().any(reaches))
    let around = parent(filled, e, window=win)
    inset &&
    !c.stock(e, sheet~) &&
    !holds_marks(e) &&
    (match around {
      Some(a) => a.background != e.background
      None => true
    })
  }
  for e in filled {
    guard card(e) else { continue }
    match parent(filled, e, window=win) {
      Some(outer) if card(outer) =>
        add(
          Card,
          c.at(e.id),
          "the card `\{e.id}` sits in the card `\{outer.id}`",
          "keep one level of grouping: a list section or a pane, not a card in a card",
        )
      _ =>
        if mac {
          add(
            Card,
            c.at(e.id),
            "the card `\{e.id}` is a shell inside the window",
            "let the window be the container: a pane, a list or a form, no card around it",
          )
        }
    }
  }
  if win is Some(wb) {
    let stacked = c.stacked_fills(captures)
    let planes : Array[(String, Element)] = []
    for e in filled {
      guard !c.table_fill(e) &&
        !c.list_selection(e) &&
        e.box() is Some(b) &&
        e.background is Some(bg) else {
        continue
      }
      if b.spans(wb) &&
        !stacked.contains(bg) &&
        !planes.iter().any(p => p.0 == bg) {
        planes.push((bg, e))
      }
    }
    if planes.length() > 1 {
      add(
        Backgrounds,
        screen,
        "full-width backgrounds \{planes.map(p => "\{p.0} (`\{p.1.id}`)").join(", ")}",
        "keep one background system: the system's grouped background pair, or one surface, with bars on the system's material",
      )
    }
  }
  // Type. The system's bars, what they hold and the back button are its
  // own.
  let bars = shown.filter(e => e.role == "toolbar" || e.role == "sidebar")
  let chrome = (e : Element) => {
    bars.iter().any(t => t.id == e.id) || e.role == "back" || held(e, bars)
  }
  // The sizes the app sets: a bar's title is at the system's, and its buttons
  // are no text. Other text in a bar's frame may be content scrolled under it.
  // An element that joins several texts sets its smallest and its largest.
  let sizes : Array[String] = []
  for e in shown {
    guard !titled(e) && e.text is Some(_) && e.points is Some(p) else {
      continue
    }
    for size in [pt(p), pt(e.largest_points().unwrap_or(p))] {
      if !sizes.contains(size) {
        sizes.push(size)
      }
    }
  }
  if sizes.length() > sizes_most {
    add(
      TypeScale,
      screen,
      "\{sizes.length()} text sizes: \{sizes.join(", ")} pt",
      "keep to \{sizes_most} text sizes at most, in any weights: the hierarchy in weight and spacing, not in more sizes",
    )
  }
  // A tool of one value's readout, its largest text that is no heading at a
  // readout's size or larger: the hero `help screens` draws larger than
  // the name heading it, not text a heading must top.
  let mut hero : (Element, Double)? = None
  if tool {
    for e in shown {
      guard !e.heading &&
        !chrome(e) &&
        e.text is Some(_) &&
        e.largest_points() is Some(p) &&
        p >= readout_range.0 else {
        continue
      }
      if !(hero is Some((_, most)) && most >= p) {
        hero = Some((e, p))
      }
    }
  }
  // A section's figure: text no heading at title 3 or larger, as Health's
  // and Fitness's summaries draw a count under a section's small header.
  let figure = section_figure_least(mac)
  // The largest text that is no heading, among the `rows` where given. A
  // section's field is what its header labels: what is typed there is the
  // person's, not the section's hierarchy; its figure is the section's
  // hero, which the header labels too.
  let largest = (rows : Array[Element]?, surface : Array[Element]) => {
    let mut best : (Element, Double)? = None
    for e in rows.unwrap_or(surface) {
      guard !e.heading &&
        e.text is Some(_) &&
        e.largest_points() is Some(p) &&
        !(hero is Some((h, _)) && h.id == e.id) else {
        continue
      }
      if rows is Some(_) &&
        (e.role == "text_field" || (figure is Some(least) && p >= least)) {
        continue
      }
      if best is None || best.unwrap().1 < p {
        best = Some((e, p))
      }
    }
    best
  }
  let content = shown.filter(e => !chrome(e))
  // A Mac sheet is a screen of its own over the window's: neither's heading
  // heads the other's text. An inspector's heads what the inspector holds,
  // not the content beside it.
  for e in content {
    guard e.heading && e.largest_points() is Some(p) else { continue }
    // The section of a Mac's grouped Form or List, or of an iOS one.
    let section = match c.form_headed(e, shown) {
      Some(form) => Some(form)
      None =>
        match c.list_headed(e) {
          Some(list) => Some(list)
          None => c.headed_by(e).map(h => c.headed_rows(h))
        }
    }
    let rows = match section {
      Some(within) =>
        Some(shown.filter(r => r.box() is Some(b) && b.within(within)))
      None => c.section_headed(e, content)
    }
    let surface = shown.filter(o => {
      held(o, sheets) == held(e, sheets) && (!inspected(e) || inspected(o))
    })
    guard largest(rows, surface) is Some((l, lp)) else { continue }
    // As macOS draws a section's header, it heads rows of the body's size.
    let drawn = mac && rows is Some(_) && p >= form_header && lp <= mac_body
    if p < lp && !drawn {
      add(
        TypeScale,
        c.at(e.id),
        "the heading `\{e.id}` is \{pt(p)} pt, smaller than `\{l.id}` at \{pt(lp)} pt",
        "make the title the largest text on the screen",
      )
    }
  }
  // Sample content: the words a capture shows. A label none shows is the
  // interface's.
  for e in shown {
    guard e.words() is Some(t) && developer(t) is Some(why) else { continue }
    add(
      Sample,
      c.at(e.id),
      "`\{e.id}` reads \"\{t}\", developer text: \{why}",
      "write what a person using the app would write, kept in the one file of sample content",
    )
  }
}
