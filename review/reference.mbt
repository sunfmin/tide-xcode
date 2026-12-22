///|
/// The kinds of screen `tide-xcode help screens` measures, one of which the
/// design plan's `## Reference` says its first screen follows.
#derive(Eq, Debug)
pub(all) enum Kind {
  Log
  Collection
  Words
  Place
  Lookup
  Tool
  Conversation
  Opened
  Form
}

///|
/// Every kind, as `help screens` lists them.
let kinds : Array[Kind] = [
  Log,
  Collection,
  Words,
  Place,
  Lookup,
  Tool,
  Conversation,
  Opened,
  Form,
]

///|
/// The words a plan names the kind by, as `help screens` heads it.
pub fn Kind::phrase(self : Kind) -> String {
  match self {
    Log => "a log"
    Collection => "a collection"
    Words => "a collection of words"
    Place => "a plan of a place"
    Lookup => "a reference"
    Tool => "a tool of one value"
    Conversation => "a conversation"
    Opened => "an opened item"
    Form => "a form"
  }
}

///|
/// The shape a kind's first screen takes when it is filled in with any
/// subject's words: the fallback `help screens` names, never the answer.
/// None for a kind whose first screen is already the subject's own picture
/// (a plan of a place draws its place) or whose rows are what it is read as.
/// The review request carries it, so the reviewer can tell a first screen
/// that is only it (AD-148).
pub fn Kind::shape(self : Kind) -> String? {
  match self {
    Log =>
      Some(
        "one figure in large bold digits, a bar chart of the period under it, a segmented range control under the chart, then rows of a day and its value",
      )
    Words =>
      Some(
        "a section header naming what is next over an inset card holding the one thing to act on, drawn, then a grouped list of rows, each a small drawing of the thing, its name, a grey line of its state and a chevron",
      )
    _ => None
  }
}

///|
/// Whether the kind's Wide says its content takes the window: a drawing, a
/// grid or a chart across it.
fn Kind::takes_window(self : Kind) -> Bool {
  self is (Log | Collection | Place)
}

///|
/// Whether `help screens` gives the kind's first screen on the iPhone as
/// rows: a reference's titles, a conversation's threads, an opened item's
/// properties, a form's grouped rows, a collection of words' rows led by a
/// picture or symbol. A log leads with its figure, a collection with its
/// grid, a place and a tool with their drawing.
fn Kind::opens_on_rows(self : Kind) -> Bool {
  self is (Words | Lookup | Conversation | Opened | Form)
}

///|
/// What a design plan's `## Reference` gives `check`: the kind it follows,
/// each departure it names, lowercased, and the readout's size in points
/// it takes, if it says one.
#derive(Eq, Debug)
pub struct Reference {
  kind : Kind
  departures : Array[String]
  readout : Double?
}

///|
/// The plan's `## Reference` read: none when it has none, or names none of
/// the kinds. Its kind is the one named first, the longest of those named
/// there (`a collection of words`, not `a collection`); a departure is a line's text
/// from its word `depart` (`Departs:`, `Departure:`) on; the readout's
/// size is the first `<n> pt` after the word `readout`, outside them.
pub fn Reference::read(plan : String) -> Reference? {
  let lines = plan.split("\n").map(l => l.to_owned().to_lower()).collect()
  guard lines.search("## reference") is Some(start) else { return None }
  let section = lines[start + 1:]
    .iter()
    .take_while(l => !l.has_prefix("## "))
    .collect()
  let departs = []
  let taken = StringBuilder()
  for line in section {
    match line.find("depart") {
      Some(at) => {
        departs.push(line[at:].to_owned())
        taken.write_string(line[:at].to_owned())
      }
      None => taken.write_string(line)
    }
    taken.write_char('\n')
  }
  let taken = taken.to_string()
  let mut first : (Int32, Kind)? = None
  for kind in kinds {
    guard named_at(taken, kind.phrase()) is Some(at) else { continue }
    let earlier = match first {
      None => true
      Some((before, had)) =>
        at < before ||
        (at == before && kind.phrase().length() > had.phrase().length())
    }
    if earlier {
      first = Some((at, kind))
    }
  }
  guard first is Some((_, kind)) else { return None }
  let readout = match taken.find("readout") {
    Some(at) => points_in(taken[at:].to_owned())
    None => None
  }
  Some({ kind, departures: departs, readout, })
}

///|
/// Where `phrase` first stands in `text` as words of its own: no letter
/// right before or after it (`a log`, never `a logo`).
fn named_at(text : String, phrase : String) -> Int32? {
  let letter = (c : Char) => c.is_ascii_alphabetic()
  let mut from = 0
  while text[from:].find(phrase) is Some(at) {
    let at = from + at
    let end = at + phrase.length()
    let before = at == 0 || !letter(text[at - 1:at].iter().head().unwrap())
    let after = end >= text.length() ||
      !letter(text[end:end + 1].iter().head().unwrap())
    if before && after {
      return Some(at)
    }
    from = at + 1
  }
  None
}

///|
/// The first number `text` writes before ` pt`.
fn points_in(text : String) -> Double? {
  let mut from = 0
  while text[from:].find(" pt") is Some(at) {
    let end = from + at
    let mut start = end
    while start > 0 &&
          text[start - 1:start].iter().head().unwrap().is_ascii_digit() {
      start -= 1
    }
    if start < end {
      return Some(@string.parse_double(text[start:end].to_owned())) catch {
        _ => None
      }
    }
    from = end + 1
  }
  None
}

///|
/// Whether a departure the plan names speaks of one of `words`, each a word
/// of its own, and, `also` given, of one of those too.
fn Reference::departs(
  self : Reference,
  words : Array[String],
  also~ : Array[String] = [],
) -> Bool {
  let speaks = (d : String, of : Array[String]) => {
    of.iter().any(w => named_at(d, w) is Some(_))
  }
  self.departures
  .iter()
  .any(d => speaks(d, words) && (also.is_empty() || speaks(d, also)))
}

///|
/// The scenario of the main screen holding its content, as the starter
/// names it: the first screen the Reference's numbers are measured on.
let loaded_state : String = "list-loaded"

///|
/// The most things a row carries, and the most lines of text it holds:
/// `help screens`, every kind's row and a reference's.
let row_carries_most : Int32 = 3

///|
/// The share of a wide window the content may leave bare below or beside
/// it, where its kind's content takes the window.
let bare_most : Double = 0.25

///|
/// The type sizes of a tool of one value's readout on the iPhone, in
/// points: `help screens`.
let readout_range : (Double, Double) = (28.0, 100.0)

///|
/// How far, as a share, a readout's size may stand from a number it is held
/// to, as its figures are read off the picture.
let readout_within : Double = 0.1

///|
/// The height of SF's Latin figures, of their type size: a readout's points
/// are its figures' height over it where its host read none they can be of.
/// Other digits are drawn taller, Arabic-Indic ones 0.78.
let figures_em : Double = 0.705

///|
/// The points of a readout whose figures are `tall` points tall: those its
/// host read, whatever the script of its digits, where figures so tall can
/// be of them, from SF's Latin ones, the lowest, less `readout_within`, to
/// the type size itself; else, and where it read none, the figures' height
/// over `figures_em`. A label set by `.accessibilityLabel` is said in the
/// body's font, 17 pt, whatever the view draws.
fn Element::readout_size(self : Element, tall : Double) -> Double {
  match self.points {
    Some(points) if tall >= points * figures_em * (1.0 - readout_within) &&
      tall <= points => points
    _ => tall / figures_em
  }
}

///|
/// The tallest row a list's row is, in points: a container taller is a
/// group of them, a card or a pane.
let row_tallest : Double = 200.0

///|
/// The rows of a list in `c`: `container`s, none a section's header, whose
/// boxes stack on one another's with the same leading edge and width, each
/// holding something.
fn Capture::rows(self : Capture) -> Array[Element] {
  let boxes = self.elements
    .iter()
    .filter(e => {
      e.role == "container" &&
      !e.hidden &&
      !e.heading &&
      !e.part &&
      e.box() is Some(b) &&
      b.h <= row_tallest
    })
    .collect()
  boxes.filter(e => {
    guard e.box() is Some(b) else { false }
    let stacked = boxes
      .iter()
      .any(o => {
        o.id != e.id &&
        o.box() is Some(ob) &&
        (ob.x - b.x).abs() < 0.5 &&
        (ob.w - b.w).abs() < 0.5 &&
        ((ob.y + ob.h - b.y).abs() <= 1.0 || (b.y + b.h - ob.y).abs() <= 1.0)
      })
    stacked &&
    self.elements
    .iter()
    .any(t => {
      t.role != "container" && !t.hidden && t.box() is Some(tb) && tb.within(b)
    })
  })
}

///|
/// The readout of `c`: of its texts outside a bar, none a heading, the one
/// whose tallest line of ink is tallest, read off the picture; and that
/// line's height in points.
fn Capture::readout(self : Capture) -> (Element, Double)? {
  let bars = self.elements.iter().filter(e => e.role == "toolbar").collect()
  let mut best : (Element, Double)? = None
  for e in self.elements {
    guard e.role == "text" &&
      !e.hidden &&
      !e.heading &&
      e.ink is Some(ink) &&
      !held(e, bars) else {
      continue
    }
    if !(best is Some((_, tallest)) && tallest >= ink.tallest) {
      best = Some((e, ink.tallest))
    }
  }
  best
}

///|
/// Whether `c` is drawn at compact width on an iPhone.
fn Capture::compact(self : Capture) -> Bool {
  self.variant.platform is IOS &&
  window(self.variant) is Some(w) &&
  w.w < regular_least
}

///|
/// Whether `c` is a wide window: the Mac's, or a regular-width iPad's.
fn Capture::wide(self : Capture) -> Bool {
  match self.variant.platform {
    MacOS => true
    IPadOS => window(self.variant) is Some(w) && w.w >= regular_least
    IOS => false
  }
}

///|
/// The words a departure names a wide window of `c` by.
fn Capture::wide_words(self : Capture) -> Array[String] {
  let named = if self.variant.platform is MacOS { "mac" } else { "ipad" }
  [named, "wide", "window"]
}

///|
/// The share of the wide window of `c` that its content leaves bare, below
/// it or beside it, in the pane beside its sidebar, and whether its foot is
/// a grid's (`Capture::drawing`); none where its content goes on past the
/// capture, or it holds none. Under a grid one row is not counted, its
/// cell's height and the spacing above it: `Fit` grows the cells until
/// every item fits and stops at a whole number of columns, so it leaves up
/// to a row under the last. Given `own`, the colors of the window's own
/// ground, what the picture shows drawn on another is not bare either: a
/// place's rock, water or floor, which no element holds.
fn Capture::bare(self : Capture, own? : Array[@tokens.Rgb]) -> (Double, Bool)? {
  guard self.beyond is None && window(self.variant) is Some(w) else {
    return None
  }
  let rtl = self.right_to_left
  let led = w.led(rtl)
  let mut lead = led.x
  for e in self.elements {
    guard e.box() is Some(b) && !e.hidden else { continue }
    let side = e.role == "sidebar" ||
      (
        e.role == "container" &&
        b.h >= w.h - 0.5 &&
        b.w <= w.w * 0.4 &&
        (b.led(rtl).x - led.x).abs() < 0.5
      )
    if side {
      lead = @cmp.maximum(lead, b.led(rtl).x + b.w)
    }
  }
  let bars = self.elements.iter().filter(e => e.role == "toolbar").collect()
  let mut foot : Double? = None
  let mut lowest : Element? = None
  let mut trail = lead
  for e in self.elements {
    guard !grouping(e.role) &&
      !e.hidden &&
      e.id != "navigation-title" &&
      e.box() is Some(b) &&
      b.led(rtl).x >= lead - 0.5 &&
      !held(e, bars) else {
      continue
    }
    if !(foot is Some(f) && f >= b.y + b.h) {
      foot = Some(b.y + b.h)
      lowest = Some(e)
    }
    trail = @cmp.maximum(trail, b.led(rtl).x + b.w)
  }
  guard foot is Some(foot) && led.x + w.w > lead else { return None }
  // The grid's last row: its cell, and the spacing up to the one above it.
  let drawn = self.drawing()
  let row = match lowest {
    Some(e) if drawn.contains(e.id) && e.box() is Some(b) =>
      self.elements
      .iter()
      .filter_map(o => {
        guard drawn.contains(o.id) && o.box() is Some(ob) && ob.y + ob.h <= b.y else {
          return None
        }
        Some(b.y + b.h - (ob.y + ob.h))
      })
      .fold(init=None, (m : Double?, r) => Some(@cmp.minimum(m.unwrap_or(r), r)))
    _ => None
  }
  // The part of the room under the content, and of that beside it, that the
  // picture shows no drawing in: all of it where that is not asked, or read.
  let (under, past) = match (own, self.grounds) {
    (Some(own), Some(grounds)) =>
      (
        undrawn(grounds.rows, w.h, own, y => y >= foot),
        undrawn(grounds.columns, w.w, own, x => {
          { x, y: 0.0, w: 1.0, h: w.h, }.led(rtl).x >= trail
        }),
      )
    _ => (1.0, 1.0)
  }
  let below = @cmp.maximum(0.0, (w.h - foot) * under - row.unwrap_or(0.0)) / w.h
  let beside = (led.x + w.w - trail) * past / (led.x + w.w - lead)
  Some((@cmp.maximum(below, beside), row is Some(_)))
}

///|
/// A share over a limit, as a percentage: rounded up, so that it never reads
/// as one within it.
fn percent_over(share : Double) -> String {
  "\{(share * 100.0 - 1.0e-9).ceil().to_int()}%"
}

///|
/// What `reference` finds in `captures` against the plan's `## Reference`,
/// `followed`: on the first screen holding content (`loaded_state`), at the
/// base text size, each number of its kind the element tree and the picture
/// give, unless a departure the plan names speaks of it.
fn followed(
  captures : Array[Capture],
  followed : Reference,
  system : @tokens.DesignSystem,
  gather : Gather,
) -> Unit {
  let kind = followed.kind
  let screens = "`tide-xcode help screens`, \{kind.phrase()}"
  let loaded = captures.filter(c => c.measured())
  for c in loaded {
    let place = "\{c.screen}/\{c.state}"
    // Rows: three things at most, and three lines of text. A row the
    // window's edge cuts is not measured: its picture is a slice, where a
    // drawing's marks, their round ends cut off, stand apart as things.
    let shown = window(c.variant)
    let rows = c
      .rows()
      .filter(r => !(shown is Some(w) && r.box() is Some(b) && !b.within(w)))
    let most = (measure : (Ink) -> Int32) => {
      let mut found : (Element, Int32)? = None
      for r in rows {
        guard r.ink is Some(ink) else { continue }
        if measure(ink) > row_carries_most &&
          !(found is Some((_, n)) && n >= measure(ink)) {
          found = Some((r, measure(ink)))
        }
      }
      found
    }
    if !followed.departs(["things"]) &&
      most(i => i.things.length()) is Some((r, n)) &&
      r.ink is Some(ink) {
      let stand = ink.things.map(t => "\{pt(t.0)} to \{pt(t.1)}").join(", ")
      gather.add(
        Referenced.finding(
          "\{place}#row-things",
          "a row carries \{n} things (`\{r.id}`, at \{stand} pt from the window's left edge), where a row of \{kind.phrase()} carries \{row_carries_most} at most (\{screens})",
          "drop what the row need not carry (a chevron, a second picture), or name the departure in the plan's `## Reference`: a `Departs:` line saying how many things its row carries and why",
        ),
        c.id(),
      )
    }
    if !followed.departs(["lines"]) && most(i => i.lines) is Some((r, n)) {
      gather.add(
        Referenced.finding(
          "\{place}#row-lines",
          "a row holds \{n} lines of text (`\{r.id}`), where a row of \{kind.phrase()} holds \{row_carries_most} at most (\{screens})",
          "give the row's column the width its words need, or say less in it, or name the departure in the plan's `## Reference`: a `Departs:` line saying how many lines its row holds and why",
        ),
        c.id(),
      )
    }
    // A wide window the content takes whole. A place's ground is content.
    let own = if kind is Place {
      Some(system.window_grounds(c.variant.platform, c.variant.appearance))
    } else {
      None
    }
    if kind.takes_window() &&
      c.wide() &&
      !followed.departs(c.wide_words()) &&
      c.bare(own?) is Some((share, grid)) &&
      share > bare_most {
      let departs = "name the departure in the plan's `## Reference`: a `Departs:` line saying what the window of \{c.variant.platform.name()} holds and why"
      // A grid grows already: a `Fit` at its `most` leaves the room under
      // it to what the plan's Layout says it holds.
      let fix = if grid {
        "put in the room under the grid what the plan's Layout says it holds (the opened item, a summary the items add up to: `tide-xcode help layout`, of short content), or \{departs}"
      } else if kind is Place {
        "draw the place to the window's edges, its own ground under the marks (a grid of plots grows by `tide-xcode help layout`, Fit), or \{departs}"
      } else {
        "let the content grow with the window (`tide-xcode help layout`, Fit), or \{departs}"
      }
      gather.add(
        Referenced.finding(
          "\{place}#bare",
          "the content leaves \{percent_over(share)} of the \{c.variant.size} window of \{c.variant.platform.name()} bare below or beside it, more than the \{bare_most * 100.0}% \{kind.phrase()} may, as it takes the whole window (\{screens})",
          fix,
        ),
        c.id(),
      )
    }
  }
  guard kind is Tool &&
    !followed.departs(["readout"], also=["pt", "size", "sized"]) else {
    return
  }
  // A tool of one value's readout.
  let (least, most) = readout_range
  for c in loaded {
    guard c.readout() is Some((e, tall)) else { continue }
    let size = e.readout_size(tall)
    let place = "\{c.screen}/\{c.state}"
    if c.compact() {
      let drawn = "the readout `\{e.id}` is drawn at about \{pt(size)} pt (its figures \{pt(tall)} pt tall)"
      let off = if size < least * (1.0 - readout_within) ||
        size > most * (1.0 + readout_within) {
        Some(
          (
            "\{drawn}, outside \{kind.phrase()}'s \{pt(least)} to \{pt(most)} pt (\{screens})",
            "draw the readout in the kind's range, or name the departure in the plan's `## Reference`: a `Departs:` line saying the readout's size and why",
          ),
        )
      } else if followed.readout is Some(taken) &&
        (size - taken).abs() > taken * readout_within {
        Some(
          (
            "\{drawn}, where the plan's Reference takes \{pt(taken)} pt",
            "draw the readout at the size the plan takes, or correct the plan's number",
          ),
        )
      } else {
        None
      }
      if off is Some((message, fix)) {
        gather.add(Referenced.finding("\{place}#readout", message, fix), c.id())
      }
    } else if c.wide() && !followed.departs(c.wide_words()) {
      let phone = loaded
        .iter()
        .find_first(p => {
          p.compact() &&
          p.screen == c.screen &&
          p.variant.appearance == c.variant.appearance &&
          p.variant.locale == c.variant.locale
        })
        .bind(p => p.readout())
      guard phone is Some((_, phone)) else { continue }
      if tall <= phone * (1.0 + readout_within) {
        gather.add(
          Referenced.finding(
            "\{place}#readout-wide",
            "the readout `\{e.id}` keeps the iPhone's size in the \{c.variant.size} window of \{c.variant.platform.name()}: its figures \{pt(tall)} pt tall, the iPhone's \{pt(phone)}, where \{kind.phrase()}'s readout grows with the window's height and the Mac's window opens about its size (\{screens})",
            "grow the readout with the window's height, or open the window about the readout's size (`window` in the design system), or name the departure in the plan's `## Reference`: a `Departs:` line saying what the wide window does with the readout and why",
          ),
          c.id(),
        )
      }
    }
  }
}
