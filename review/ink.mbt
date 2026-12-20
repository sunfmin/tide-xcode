///|
/// What an element draws, read off its capture's picture: the things it
/// carries side by side, the lines of text it holds, and its tallest line.
#derive(Eq, Debug)
pub(all) struct Ink {
  /// Its runs of ink side by side, apart by more than `thing_gap` and by
  /// more than one text's blank (`text_gap`): a row's check, its words, its
  /// picture, its chevron. Each where it starts and ends, in points from the
  /// window's left edge.
  things : Array[(Double, Double)]
  /// The most lines of ink one of its things stacks, of those whose every
  /// line is no taller than `line_tallest`: its lines of text.
  lines : Int32
  /// Its tallest line of ink, across its width, in points.
  tallest : Double
}

///|
/// The gap, in points, that parts two things a row carries: wider than a
/// space between words at body size.
let thing_gap : Double = 8.0

///|
/// The widest blank inside one text, as a share of the taller of the two
/// glyphs beside it: a figure 1 set in a full figure's width and the space
/// before its unit leave 0.75 of the figures' height (`2.81 m`), a chevron
/// after a value 1.04 or more.
let text_gap : Double = 0.9

///|
/// How far past a letter, above it and below it, ink reaches that is no
/// letter of its line, in points: a symbol centred on it.
let letter_past : Double = 1.0

///|
/// The gap, in points, that parts two lines of text: wider than an accent
/// stands over its letter.
let line_gap : Double = 2.0

///|
/// The tallest a line of text is, in points: a thing with a taller line is
/// a picture.
let line_tallest : Double = 30.0

///|
/// The share of a frame's width a line drawn across it covers, and the most
/// it is thick, in points: a row's separator, read as no ink.
let rule_share : Double = 0.6

///|
let rule_thickest : Double = 1.5

///|
/// The runs of `marks` from its first to its last, parted where more than
/// `gap` lies between two: each as its first and last index.
fn runs(marks : Array[Bool], gap : Double) -> Array[(Int32, Int32)] {
  let found = []
  let mut start : Int32? = None
  let mut last = 0
  for i, m in marks {
    guard m else { continue }
    match start {
      None => start = Some(i)
      Some(s) =>
        if (i - last).to_double() > gap {
          found.push((s, last))
          start = Some(i)
        }
    }
    last = i
  }
  if start is Some(s) {
    found.push((s, last))
  }
  found
}

///|
/// Whether two glyphs `apart` pixels apart, each its first and last row of
/// pixels, are of one text: no taller than a line, none reaching past the
/// other both above and below, and no more than `text_gap` between them.
fn one_text(
  a : (Int32, Int32),
  b : (Int32, Int32),
  apart : Int32,
  scale : Double,
) -> Bool {
  let tall = (@cmp.maximum(a.1 - a.0, b.1 - b.0) + 1).to_double()
  let past = letter_past * scale
  let around = (o : (Int32, Int32), i : (Int32, Int32)) => {
    (i.0 - o.0).to_double() > past && (o.1 - i.1).to_double() > past
  }
  tall <= line_tallest * scale &&
  apart.to_double() <= text_gap * tall &&
  !around(a, b) &&
  !around(b, a)
}

///|
/// What `frame`, in points, of a capture whose window is `window` points
/// wide draws, read off its picture `self`; none where it lies outside it.
fn Bitmap::ink(self : Bitmap, frame : Box, window : Double) -> Ink? {
  guard self.clip(frame, window) is Some((scale, x0, y0, x1, y1)) else {
    return None
  }
  let w = x1 - x0
  let h = y1 - y0
  guard w >= 2 && h >= 2 else { return None }
  let (br, bg, bb) = self.background(x0, y0, x1, y1)
  let ink = FixedArray::make(w * h, false)
  let across = FixedArray::make(h, 0)
  for y in 0..<h {
    for x in 0..<w {
      let (r, g, b) = self.rgb(x0 + x, y0 + y)
      if (r - br).abs() > inked ||
        (g - bg).abs() > inked ||
        (b - bb).abs() > inked {
        ink[y * w + x] = true
        across[y] += 1
      }
    }
  }
  // A separator: rows of ink across the frame, no thicker than a rule.
  let wide = Array::makei(h, y => {
    across[y].to_double() > rule_share * w.to_double()
  })
  for rule in runs(wide, 1.0) {
    if (rule.1 - rule.0 + 1).to_double() <= rule_thickest * scale {
      for y in rule.0..<=rule.1 {
        for x in 0..<w {
          ink[y * w + x] = false
        }
      }
    }
  }
  let inked_rows = (from : Int32, to : Int32) => {
    Array::makei(h, y => {
      for x in from..<=to {
        if ink[y * w + x] {
          return true
        }
      }
      false
    })
  }
  let bands = (from : Int32, to : Int32) => {
    runs(inked_rows(from, to), line_gap * scale).map(r => {
      (r.1 - r.0 + 1).to_double() / scale
    })
  }
  let columns = Array::makei(w, x => {
    for y in 0..<h {
      if ink[y * w + x] {
        return true
      }
    }
    false
  })
  // A glyph's rows, from its top to its foot; none where it stacks lines.
  let reach = (glyph : (Int32, Int32)) => {
    match runs(inked_rows(glyph.0, glyph.1), line_gap * scale) {
      [one] => Some(one)
      _ => None
    }
  }
  let things : Array[(Int32, Int32)] = []
  let mut before : (Int32, Int32)? = None
  for glyph in runs(columns, 1.0) {
    if before is Some(b) &&
      (
        (glyph.0 - b.1).to_double() <= thing_gap * scale ||
        (
          reach(b) is Some(left) &&
          reach(glyph) is Some(right) &&
          one_text(left, right, glyph.0 - b.1, scale)
        )
      ) {
      let last = things.length() - 1
      things[last] = (things[last].0, glyph.1)
    } else {
      things.push(glyph)
    }
    before = Some(glyph)
  }
  let mut lines = 0
  for t in things {
    let tall = bands(t.0, t.1)
    if tall.iter().all(b => b <= line_tallest) {
      lines = @cmp.maximum(lines, tall.length())
    }
  }
  let tallest = bands(0, w - 1).fold(init=0.0, @cmp.maximum)
  let at = (x : Int32) => (x0 + x).to_double() / scale
  Some({ things: things.map(t => (at(t.0), at(t.1 + 1))), lines, tallest, })
}
