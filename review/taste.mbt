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
/// The size of the Mac's body text, in points.
let mac_body : Double = 13.0

///|
/// Whether `self` is a button outside a List at its own `points` whose label
/// is too long for one line of its width, a character set half as wide as
/// its points, a CJK one as wide: its words, wrapped, make its height.
fn Element::wrapped_row(self : Element) -> Bool {
  guard self.role == "button" &&
    self.hit is None &&
    self.label is Some(l) &&
    self.width is Some(w) &&
    self.points is Some(points) else {
    return false
  }
  let set = l
    .iter()
    .fold(init=0.0, (sum, c) => {
      sum + (if c.to_int() >= 0x2E80 { points } else { points / 2.0 })
    })
  set > w
}

///|
/// Whether `self` is as tall as iOS's touch target makes it: at least
/// `ios_target`, the bezel macOS draws around a label framed to it included.
/// A Mac List row's (`hit`) height is what its label stacks (lines of text,
/// a picture), and a button's whose label the host reads no words off (not
/// `measured`: a drawing, a symbol) is its drawing's: either is sized to the
/// target only by a frame of it, as tall as it to half a point.
fn Element::framed_to_target(self : Element) -> Bool {
  let height = self.height.unwrap_or(0.0)
  if self.hit is Some(_) || (self.role == "button" && !self.measured) {
    (height - ios_target).abs() <= 0.5
  } else {
    height >= ios_target
  }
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
/// The inspector of a Mac's or an iPad's window, its trailing column. At
/// compact width iPadOS presents one as a sheet, which is none.
fn Capture::inspectors(self : Capture) -> Array[Element] {
  if self.variant.platform is IOS {
    []
  } else {
    self.columns(trailing=true)
  }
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
/// The ids of `elements`, quoted, the first three and a count of the rest.
fn names(elements : Array[Element]) -> String {
  let shown = elements.iter().take(3).map(e => "`\{e.id}`").collect()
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
/// What the taste rules find in the capture `c`, against `system`.
fn taste(c : Capture, system : @tokens.DesignSystem, gather : Gather) -> Unit {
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
  let cells = shown.filter(Element::table_part)
  // The same text twice. A Table's cells hold its rows' values, which may be
  // equal, or what another text names: each cell's are compared among
  // themselves.
  let said : Array[(String, String?, Array[Element])] = []
  for e in shown {
    guard (e.role == "text" || e.role == "text_field") && e.text is Some(t) else {
      continue
    }
    let t = t.trim().to_owned()
    guard t != "" else { continue }
    let cell = cells.iter().find_first(c => held(e, [c])).map(c => c.id)
    match said.search_by(s => s.0 == t && s.1 == cell) {
      Some(i) => said[i].2.push(e)
      None => said.push((t, cell, [e]))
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
    if repeats.length() > 1 {
      add(
        Repeated,
        c.at(repeats[0].id),
        "\{names(repeats)} all read \"\{s.0}\"",
        "say it once: keep the one the screen needs, usually the title, and cut or reword the rest",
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
  // Mac's or an iPad's inspector, is the item opened, whose edits apply as
  // they are made: it asks for none, and a prominent button in its bar is a
  // Save it does not need. A sheet over that window is centred, out of its
  // inspector.
  let fields = shown.filter(e => {
    e.role == "text_field" && !held(e, toolbars) && !held(e, sidebars)
  })
  let form = !fields.is_empty()
  let columns = c.columns()
  let inspectors = c.inspectors()
  let modal = sidebars.is_empty() &&
    !shown.any(e => e.role == "back") &&
    !fields.iter().all(f => held(f, inspectors))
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
    for e in shown {
      if interactive_role(e.role) &&
        !e.part &&
        e.role != "picker" &&
        !e.wrapped_row() &&
        !e.multiline &&
        !e.holds_content() &&
        e.framed_to_target() {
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
  let card = (e : Element) => {
    guard e.box() is Some(b) && win is Some(wb) else { false }
    let inset = b.x >= 1.0 && b.x + b.w <= wb.w - 1.0
    let around = parent(filled, e, window=win)
    inset &&
    !c.stock(e) &&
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
    let planes : Array[(String, Element)] = []
    for e in filled {
      guard !c.table_fill(e) && e.box() is Some(b) && e.background is Some(bg) else {
        continue
      }
      if b.x <= 0.5 && b.w >= wb.w - 1.0 && !planes.iter().any(p => p.0 == bg) {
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
  // Spacing and edges, among siblings the app places: the system's bars,
  // what they hold and the back button are its own, and so is where a Table
  // puts its cells, each the parent of what the app draws in it.
  let bars = shown.filter(e => e.role == "toolbar" || e.role == "sidebar")
  let chrome = (e : Element) => {
    bars.iter().any(t => t.id == e.id) || e.role == "back" || held(e, bars)
  }
  let scale = system.spacing.iter().map(m => m.value).collect()
  let biggest = scale.iter().fold(init=0.0, (a, b) => @cmp.maximum(a, b))
  let least = scale.iter().fold(init=biggest, (a, b) => @cmp.minimum(a, b))
  // A scroll bar the system draws is no sibling either: it sits on its
  // pane's edge, wherever the app's content ends.
  let boxes = shown.filter(e => {
    e.box() is Some(_) && !chrome(e) && !e.scroll_bar()
  })
  let placed = boxes.filter(e => !e.table_part())
  // What the window's edge cuts is no sibling of what it shows whole: a
  // scrolled list's gaps are not judged from it.
  let parent_of = placed.map(e => parent(boxes, e, window=None).map(p => p.id))
  // A sibling placed after another on its row (a LabeledContent's value
  // after its label) has its edge from what precedes it: only the edges
  // rows start at are leading edges.
  let follows = placed.mapi((i, a) => {
    guard led(a) is Some(ab) else { return false }
    for j, b in placed {
      guard i != j && parent_of[i] == parent_of[j] && led(b) is Some(bb) else {
        continue
      }
      if ab.y < bb.y + bb.h && bb.y < ab.y + ab.h && bb.x + bb.w <= ab.x + 0.5 {
        return true
      }
    }
    false
  })
  // A member of a column aligned on its trailing edge (labels left of a
  // figure) starts where its words make it: it has no leading edge to align
  // with any sibling. It shares that edge, within half a point, with a
  // sibling not on its row and starting elsewhere, that starts its own row.
  let ended = placed.mapi((i, a) => {
    guard led(a) is Some(ab) else { return false }
    for j, b in placed {
      guard i != j &&
        !follows[j] &&
        parent_of[i] == parent_of[j] &&
        led(b) is Some(bb) else {
        continue
      }
      let along = ab.y < bb.y + bb.h && bb.y < ab.y + ab.h
      if !along &&
        (ab.x + ab.w - (bb.x + bb.w)).abs() <= 0.5 &&
        (ab.x - bb.x).abs() > 0.5 {
        return true
      }
    }
    false
  })
  // An element a sibling partly covers, by more than half a point each way
  // (a bar over rows scrolled under it), is not laid out with them.
  let covered = placed.mapi((i, a) => {
    guard a.box() is Some(ab) else { return false }
    for j, b in placed {
      guard i != j && parent_of[i] == parent_of[j] && b.box() is Some(bb) else {
        continue
      }
      if ab.overlaps(bb) {
        return true
      }
    }
    false
  })
  // A bar the app insets over a scroll view's edge (the starter's undo bar,
  // any `safeAreaInset`) lies in that edge's half of the window. Measured
  // inward from that edge, a box spans `near` to `far`; the bar reaches as
  // far as the farthest of what stands so. It stands over what scrolls past
  // the edge there: an element that runs past it, or one whole in a
  // `container` that does (a list's card, whose last rows the edge cuts).
  // Where the edge cuts nothing, it is set apart from all else: that lies in
  // the window's other half, more than the scale's largest step away, or in
  // the scroll view the bar is inset over, a `container` from beyond it to
  // the window's other edge (the Mac's, from under the bar's ground to the
  // window's foot). What lies whole between where the bar reaches and the
  // edge is the bar's, its words as its button: the gap from it to the rest
  // is the scroll position's, not the layout's, whether or not they overlap.
  // Each edge, the foot's then the head's, and how far in its bar reaches.
  let reach : Array[Double?] = [None, None]
  let span = (b : Box, side : Int32) => {
    guard win is Some(wb) else { (0.0, 0.0) }
    if side == 0 {
      (wb.y + wb.h - (b.y + b.h), wb.y + wb.h - b.y)
    } else {
      (b.y - wb.y, b.y + b.h - wb.y)
    }
  }
  if win is Some(wb) {
    let half = wb.h / 2.0
    for side in 0..<2 {
      let near = (b : Box) => span(b, side).0
      let far = (b : Box) => span(b, side).1
      let scrolls = (bb : Box) => {
        near(bb) < -0.5 ||
        placed
        .iter()
        .any(c => {
          grouping(c.role) &&
          c.box() is Some(cb) &&
          near(cb) < -0.5 &&
          bb.within(cb)
        })
      }
      let apart = (a : Box) => {
        let views = placed.filter(s => {
          grouping(s.role) &&
          s.box() is Some(sb) &&
          near(sb) >= far(a) - 0.5 &&
          far(sb) >= wb.h - 0.5
        })
        placed
        .iter()
        .all(e => {
          guard e.box() is Some(eb) else { return true }
          (eb.within(wb) && far(eb) <= far(a) + 0.5) ||
          (grouping(e.role) && a.within(eb)) ||
          (near(eb) >= half - 0.5 && near(eb) - far(a) > biggest + 0.5) ||
          views.iter().any(s => s.box() is Some(sb) && eb.within(sb))
        })
      }
      for a in placed {
        guard a.box() is Some(ab) &&
          ab.within(wb) &&
          far(ab) <= half &&
          !(reach[side] is Some(r) && r >= far(ab)) else {
          continue
        }
        // What no `container` holds stands over what it lies in: a row that
        // is a button holds no other element.
        let over = placed
          .iter()
          .any(b => {
            b.id != a.id &&
            b.box() is Some(bb) &&
            (ab.overlaps(bb) || (ab.within(bb) && !grouping(b.role))) &&
            scrolls(bb)
          })
        if over || apart(ab) {
          reach[side] = Some(far(ab))
        }
      }
    }
  }
  // Which bar each lies under, the foot's (1) or the head's (2): only what
  // lies under one bar, or none, is laid out together.
  let barred = placed.map(a => {
    guard a.box() is Some(ab) && win is Some(wb) && ab.within(wb) else {
      return 0
    }
    for side in 0..<2 {
      if reach[side] is Some(r) && span(ab, side).1 <= r + 0.5 {
        return side + 1
      }
    }
    0
  })
  // A column that parts the window (an inspector, a split view's) is placed
  // by the system, and so is the inset its content keeps from it: it is no
  // neighbour the app spaces against.
  let columns = c.columns()
  let column = placed.map(e => columns.iter().any(k => k.id == e.id))
  // Whether `e` lies in the rows of the section whose header holds `header`,
  // on iOS or iPadOS: the List or Form lays it out there, not under it.
  let in_section = (header : Element, e : Element) => {
    c.headed_by(header) is Some(hb) &&
    e.box() is Some(eb) &&
    !eb.within(hb) &&
    eb.within(c.headed_rows(hb))
  }
  // Whether macOS places `e`, the header or the footer of a Form's section.
  let framing = (e : Element) => {
    placed.iter().any(s => c.form_row(e, s, placed))
  }
  // Whether the gap `gap` after `placed[i]` on its row is one a flexible
  // space sets (`Spacer()` between texts at a row's two ends, or spread
  // across it): what the width leaves, no spacing the app chose. The
  // parent's content starts where its leading-most child does, inset by no
  // more than the scale's largest step; the row ends at the same inset from
  // its trailing edge and starts within that step of the content's leading
  // edge (a Label's symbol, not captured, before its words), and the gap is
  // its widest, the spaces sharing the width to a pixel.
  let spread = (i : Int32, gap : Double) => {
    guard led(placed[i]) is Some(ab) else { return false }
    let ground = match parent_of[i] {
      Some(p) => boxes.iter().find_first(e => e.id == p).bind(led)
      None => win.map(w => w.led(c.right_to_left))
    }
    guard ground is Some(pb) else { return false }
    let kin = placed
      .mapi((j, b) => (j, led(b)))
      .filter(jb => {
        let (j, bb) = jb
        !covered[j] &&
        barred[i] == barred[j] &&
        parent_of[i] == parent_of[j] &&
        bb is Some(_)
      })
    let row = kin
      .filter(jb => {
        let bb = jb.1.unwrap()
        ab.y < bb.y + bb.h && bb.y < ab.y + ab.h
      })
      .map(jb => jb.1.unwrap())
    row.sort_by((p, q) => p.x.compare(q.x))
    let inset = kin.fold(init=pb.w, (m, jb) => @cmp.minimum(m, jb.1.unwrap().x)) -
      pb.x
    let end = row.fold(init=row[0].x, (m, b) => @cmp.maximum(m, b.x + b.w))
    let mut widest = 0.0
    for k in 1..<row.length() {
      widest = @cmp.maximum(widest, row[k].x - (row[k - 1].x + row[k - 1].w))
    }
    inset >= -0.5 &&
    inset <= biggest + 0.5 &&
    (pb.x + pb.w - inset - end).abs() <= 0.5 &&
    row[0].x - (pb.x + inset) <= biggest + 0.5 &&
    gap >= widest - 1.0
  }
  for i, a in placed {
    guard !covered[i] && !column[i] && led(a) is Some(ab) else { continue }
    let mut below : (Element, Double)? = None
    let mut after : (Element, Double)? = None
    for j, b in placed {
      guard i != j &&
        !covered[j] &&
        !column[j] &&
        barred[i] == barred[j] &&
        parent_of[i] == parent_of[j] &&
        !in_section(a, b) &&
        !in_section(b, a) &&
        led(b) is Some(bb) else {
        continue
      }
      let across = ab.x < bb.x + bb.w && bb.x < ab.x + ab.w
      let along = ab.y < bb.y + bb.h && bb.y < ab.y + ab.h
      let down = bb.y - (ab.y + ab.h)
      if across && down >= -0.5 && (below is None || below.unwrap().1 > down) {
        below = Some((b, down))
      }
      let past = bb.x - (ab.x + ab.w)
      if along && past >= -0.5 && (after is None || after.unwrap().1 > past) {
        after = Some((b, past))
      }
      let edge = (ab.x - bb.x).abs()
      // Two centred on one axis are aligned by their centres, as
      // ContentUnavailableView stacks its title and its action.
      let centred = (ab.x + ab.w / 2.0 - (bb.x + bb.w / 2.0)).abs() <= 0.5
      if j > i &&
        !centred &&
        !ended[i] &&
        !ended[j] &&
        !follows[i] &&
        !follows[j] &&
        edge >= edge_least &&
        edge <= edge_most &&
        !(framing(a) && framing(b)) {
        add(
          Spacing,
          c.at(b.id),
          "`\{b.id}` starts \{pt(edge)} pt off `\{a.id}`'s leading edge",
          "align the two on one leading edge",
        )
      }
    }
    guard !scale.is_empty() else { continue }
    for k, next in [below, after] {
      guard next is Some((b, gap)) else { continue }
      // Text stacked closer than the least step is the text's own leading,
      // as the system lays it out (ContentUnavailableView's title over its
      // description, a label over its secondary line): no step sets it.
      let leading = k == 0 &&
        a.role == "text" &&
        b.role == "text" &&
        gap < least - 0.5
      // Under text, centred on its axis by its centre, not its edge: a
      // stack the system centres (ContentUnavailableView's title over its
      // description over its actions), spaced by the platform's own metrics
      // (the Mac's 6 and 18 pt).
      let stacked = k == 0 &&
        a.role == "text" &&
        led(b) is Some(bb) &&
        (ab.x - bb.x).abs() > 0.5 &&
        (ab.x + ab.w / 2.0 - (bb.x + bb.w / 2.0)).abs() <= 0.5
      let sections = k == 0 &&
        (
          (
            c.form_section(a) &&
            c.form_section(b) &&
            (gap - form_gap).abs() <= 0.5
          ) ||
          c.form_row(a, b, placed) ||
          c.form_row(b, a, placed)
        )
      let headed = k == 0 &&
        (gap - header_gap).abs() <= 0.5 &&
        (c.section_header(a, b) || c.section_footer(a, b))
      let halves = k == 1 &&
        a.part &&
        b.part &&
        (gap - stepper_gap).abs() <= 0.5
      // A stock control's part and the text beside it: the control's own
      // label, where the system puts it (AppKit's 5 pt after a Stepper's
      // arrows).
      let labelled = k == 1 &&
        ((a.part && b.role == "text") || (a.role == "text" && b.part))
      let spaced = k == 1 && spread(i, gap)
      if !leading &&
        !stacked &&
        !sections &&
        !headed &&
        !halves &&
        !labelled &&
        !spaced &&
        gap > 0.5 &&
        gap <= biggest + 0.5 &&
        !scale.iter().any(s => (gap - s).abs() <= 0.5) {
        add(
          Spacing,
          c.at(b.id),
          "`\{a.id}` to `\{b.id}` is \{pt(gap)} pt, off the spacing scale \{scale.map(pt).join(", ")}",
          "space them by a step of the design system's `spacing`",
        )
      }
    }
  }
  // Type.
  let sizes : Array[String] = []
  for e in shown {
    guard e.text is Some(_) && e.points is Some(p) else { continue }
    let size = pt(p)
    if !sizes.contains(size) {
      sizes.push(size)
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
  // The largest text that is no heading, among the `rows` where given.
  let largest = (rows : Box?) => {
    let mut best : (Element, Double)? = None
    for e in shown {
      guard !e.heading && e.text is Some(_) && e.points is Some(p) else {
        continue
      }
      if rows is Some(within) && !(e.box() is Some(b) && b.within(within)) {
        continue
      }
      if best is None || best.unwrap().1 < p {
        best = Some((e, p))
      }
    }
    best
  }
  for e in shown {
    guard e.heading && !chrome(e) && e.points is Some(p) else { continue }
    let form = c.form_headed(e, shown)
    let rows = match form {
      Some(_) => form
      None => c.headed_by(e).map(h => c.headed_rows(h))
    }
    guard largest(rows) is Some((l, lp)) else { continue }
    // As macOS draws a Form's header, it heads rows of the body's size.
    let drawn = form is Some(_) && p >= form_header && lp <= mac_body
    if p < lp && !drawn {
      add(
        TypeScale,
        c.at(e.id),
        "the heading `\{e.id}` is \{pt(p)} pt, smaller than `\{l.id}` at \{pt(lp)} pt",
        "make the title the largest text on the screen",
      )
    }
  }
  // Sample content: the words a capture shows. A button's label counts where
  // its words are drawn, their color read off the capture; one no pixel
  // shows (a drawing's VoiceOver label, "Cell 1") is the interface's.
  for e in shown {
    let said = match e.text {
      Some(t) => Some(t)
      None =>
        if e.role == "button" && e.foreground is Some(_) {
          e.label
        } else {
          None
        }
    }
    guard said is Some(t) && developer(t) is Some(why) else { continue }
    add(
      Sample,
      c.at(e.id),
      "`\{e.id}` reads \"\{t}\", developer text: \{why}",
      "write what a person using the app would write, kept in the one file of sample content",
    )
  }
}
