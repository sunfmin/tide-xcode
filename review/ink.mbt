///|
/// What an element draws, read off its capture's picture: the things it
/// carries side by side, the lines of text it holds, and its tallest line.
#derive(Eq, Debug)
pub(all) struct Ink {
  /// Its runs of ink side by side, apart by more than `thing_gap`: a row's
  /// check, its words, its picture, its chevron.
  things : Int32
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
/// What `frame`, in points, of a capture whose window is `window` points
/// wide draws, read off its picture `self`; none where it lies outside it.
fn Bitmap::ink(self : Bitmap, frame : Box, window : Double) -> Ink? {
  guard window > 0.0 else { return None }
  let scale = self.width.to_double() / window
  let px = (v : Double) => (v * scale).round().to_int()
  let x0 = @cmp.maximum(px(frame.x), 0)
  let y0 = @cmp.maximum(px(frame.y), 0)
  let x1 = @cmp.minimum(px(frame.x + frame.w), self.width)
  let y1 = @cmp.minimum(px(frame.y + frame.h), self.height)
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
  let mut y = 0
  while y < h {
    let wide = (y : Int32) => across[y].to_double() > rule_share * w.to_double()
    if !wide(y) {
      y += 1
      continue
    }
    let mut end = y
    while end < h && wide(end) {
      end += 1
    }
    if (end - y).to_double() <= rule_thickest * scale {
      for yy in y..<end {
        for x in 0..<w {
          ink[yy * w + x] = false
        }
      }
    }
    y = end
  }
  let bands = (from : Int32, to : Int32) => {
    let marked = Array::makei(h, y => {
      for x in from..<=to {
        if ink[y * w + x] {
          return true
        }
      }
      false
    })
    runs(marked, line_gap * scale).map(r => (r.1 - r.0 + 1).to_double() / scale)
  }
  let columns = Array::makei(w, x => {
    for y in 0..<h {
      if ink[y * w + x] {
        return true
      }
    }
    false
  })
  let things = runs(columns, thing_gap * scale)
  let mut lines = 0
  for t in things {
    let tall = bands(t.0, t.1)
    if tall.iter().all(b => b <= line_tallest) {
      lines = @cmp.maximum(lines, tall.length())
    }
  }
  let tallest = bands(0, w - 1).fold(init=0.0, @cmp.maximum)
  Some({ things: things.length(), lines, tallest, })
}
