///|
/// How far a pixel's channel is from the background's, of 255, for it to be
/// drawn on it at all: what anti-aliasing leaves at a line's edge is less.
let inked : Int32 = 32

///|
/// How much more chroma (its brightest channel less its darkest), of 255,
/// than the background's makes a pixel colored: a grid's grey, an axis's
/// text and their edges blended with the background have none more.
let colored : Int32 = 40

///|
/// The side, in points, of a square drawn solid in one ink: no grid line
/// or axis text is as thick, as a bar or an area mark is.
let solid_side : Double = 4.0

///|
/// The share of a chart's frame its solid squares may reach and it still
/// draws no mark: a caption's larger text at an accessibility size, a dot
/// of punctuation (Somn's draw at most 0.03%; its bars over 3%).
let solid_most : Double = 0.01

///|
/// The square points of colored ink a chart may show and it still draws no
/// mark.
let colored_most : Double = 16.0

///|
/// Whether the chart in `frame`, in points, of a capture whose picture is
/// `bitmap` and whose window is `window` points wide, draws nothing but its
/// axes, grid and text: no pixel of it colored, none in a solid square of
/// `solid_side` points but a few. Where the frame lies outside the
/// picture, none is judged.
fn Bitmap::blank(self : Bitmap, frame : Box, window : Double) -> Bool {
  guard window > 0.0 else { return false }
  let scale = self.width.to_double() / window
  let px = (v : Double) => (v * scale).round().to_int()
  let x0 = @cmp.maximum(px(frame.x), 0)
  let y0 = @cmp.maximum(px(frame.y), 0)
  let x1 = @cmp.minimum(px(frame.x + frame.w), self.width)
  let y1 = @cmp.minimum(px(frame.y + frame.h), self.height)
  let w = x1 - x0
  let h = y1 - y0
  let side = px(solid_side)
  guard w >= side && h >= side && side > 0 else { return false }
  // The background: the color most of the frame shows.
  let counts : Map[Int32, Int32] = Map([])
  for y in y0..<y1 {
    for x in x0..<x1 {
      let (r, g, b) = self.rgb(x, y)
      let key = (r << 16) | (g << 8) | b
      counts[key] = counts.get(key).unwrap_or(0) + 1
    }
  }
  let mut bg = 0
  let mut most = -1
  for key, n in counts {
    if n > most || (n == most && key < bg) {
      bg = key
      most = n
    }
  }
  let (br, bgg, bb) = ((bg >> 16) & 255, (bg >> 8) & 255, bg & 255)
  let chroma = (r : Int32, g : Int32, b : Int32) => {
    @cmp.maximum(r, @cmp.maximum(g, b)) - @cmp.minimum(r, @cmp.minimum(g, b))
  }
  let bg_chroma = chroma(br, bgg, bb)
  // Ink, as a table of sums from the top left, one row and column wider.
  let sums = FixedArray::make((w + 1) * (h + 1), 0)
  let mut tinted = 0
  for y in 0..<h {
    let mut row = 0
    for x in 0..<w {
      let (r, g, b) = self.rgb(x0 + x, y0 + y)
      let ink = (r - br).abs() > inked ||
        (g - bgg).abs() > inked ||
        (b - bb).abs() > inked
      if ink {
        row += 1
        if chroma(r, g, b) > bg_chroma + colored {
          tinted += 1
        }
      }
      sums[(y + 1) * (w + 1) + x + 1] = sums[y * (w + 1) + x + 1] + row
    }
  }
  if tinted.to_double() >= colored_most * scale * scale {
    return false
  }
  let full = side * side
  let mut solid = 0
  for y in side..<=h {
    for x in side..<=w {
      let n = sums[y * (w + 1) + x] -
        sums[(y - side) * (w + 1) + x] -
        sums[y * (w + 1) + x - side] +
        sums[(y - side) * (w + 1) + x - side]
      if n == full {
        solid += 1
      }
    }
  }
  solid.to_double() < solid_most * (w * h).to_double()
}

///|
/// The width in points of the window a capture of `size` (`1032x1376`)
/// shows.
fn window_width(size : String) -> Double {
  match size.split("x").collect() {
    [w, _] => @string.parse_double(w.to_owned()) catch { _ => 0.0 }
    _ => 0.0
  }
}

///|
/// Each capture whose picture the rule `chart_empty` reads: one that shows
/// a chart.
pub fn Evidence::charted(self : Evidence) -> Array[Capture] {
  self.captures
  .iter()
  .filter(c => {
    c.image is Some(_) &&
    c.elements.iter().any(e => e.role == "chart" && !e.hidden)
  })
  .collect()
}

///|
/// The capture with each chart read off its picture, `bitmap`, an
/// uncompressed bitmap (BMP): one that draws nothing but its axes, grid and
/// text is `blank`. A picture that is no bitmap leaves its charts unread.
pub fn Capture::plotted(self : Capture, bitmap : Bytes) -> Capture {
  guard Bitmap::read(bitmap) is Some(bitmap) else { self }
  let window = window_width(self.variant.size)
  {
    ..self,
    elements: self.elements.map(e => {
      guard e.role == "chart" && !e.hidden && e.box() is Some(frame) else { e }
      { ..e, blank: bitmap.blank(frame, window), }
    }),
  }
}

///|
/// The evidence with each capture of `read`'s id in its place: its charts
/// read off its picture.
pub fn Evidence::plotted(self : Evidence, read : Array[Capture]) -> Evidence {
  let by_id = Map::from_iter(read.iter().map(c => (c.id(), c)))
  { ..self, captures: self.captures.map(c => by_id.get(c.id()).unwrap_or(c)), }
}
