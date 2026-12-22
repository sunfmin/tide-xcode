///|
/// The ground a picture shows, line by line: the color most of each row of
/// points from its top, and of each column of points from its left edge,
/// is drawn in, as red, green and blue.
#derive(Eq, Debug)
struct Grounds {
  rows : FixedArray[(Int32, Int32, Int32)]
  columns : FixedArray[(Int32, Int32, Int32)]
}

///|
/// How far apart, as `apart` sums it, a color a picture shows is from the
/// one it was drawn in, at most: an iPad's picture, in its display's own
/// color space, reads #E8DCC8 as #E6DDCA, 5 apart.
let ground_apart : Int32 = 8

///|
/// The grounds of a picture whose window is `window` points wide, one pixel
/// read a point; none where the window is unknown.
fn Bitmap::grounds(self : Bitmap, window : Double) -> Grounds? {
  guard window > 0.0 else { return None }
  let scale = self.width.to_double() / window
  let points = (pixels : Int32) => (pixels.to_double() / scale).to_int()
  let at = (point : Int32, pixels : Int32) => {
    @cmp.minimum((point.to_double() * scale).to_int(), pixels - 1)
  }
  let w = points(self.width)
  let h = points(self.height)
  let line = (n : Int32, pixel : (Int32) -> (Int32, Int32, Int32)) => {
    let counts : Map[(Int32, Int32, Int32), Int32] = Map([])
    let mut most = 0
    let mut ground = (0, 0, 0)
    for i in 0..<n {
      let color = pixel(i)
      let count = counts.get(color).unwrap_or(0) + 1
      counts[color] = count
      if count > most {
        most = count
        ground = color
      }
    }
    ground
  }
  Some({
    rows: FixedArray::makei(h, y => {
      line(w, x => self.rgb(at(x, self.width), at(y, self.height)))
    }),
    columns: FixedArray::makei(w, x => {
      line(h, y => self.rgb(at(x, self.width), at(y, self.height)))
    }),
  })
}

///|
/// The share of `lines`, of the `of` the window has, that `within` picks and
/// no drawing fills: each whose ground is one of `own`, the window's, or
/// that the picture does not reach.
fn undrawn(
  lines : FixedArray[(Int32, Int32, Int32)],
  of : Double,
  own : Array[@tokens.Rgb],
  within : (Double) -> Bool,
) -> Double {
  let mut picked = 0
  let mut bare = 0
  for i in 0..<of.to_int() {
    guard within(i.to_double()) else { continue }
    picked += 1
    if i >= lines.length() ||
      own.iter().any(c => apart(lines[i], (c.r, c.g, c.b)) <= ground_apart) {
      bare += 1
    }
  }
  if picked == 0 {
    1.0
  } else {
    bare.to_double() / picked.to_double()
  }
}
