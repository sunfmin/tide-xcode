///|
/// A capture's picture as an uncompressed 8-bit bitmap (BMP) holds it, as
/// `/usr/bin/sips -s format bmp` writes a PNG: rows of blue, green, red
/// (and alpha), top down when its height is negative, else bottom up. Each
/// row is padded to a multiple of four bytes, and `sips` leaves that
/// padding unwritten: it is not alike from one run to the next, so only the
/// pixels are read.
priv struct Bitmap {
  bytes : Bytes
  width : Int32
  height : Int32
  start : Int32
  stride : Int32
  depth : Int32
  top_down : Bool
}

///|
/// The little-endian integer of `n` bytes of `b` at `at`.
fn little(b : Bytes, at : Int32, n : Int32) -> Int32 {
  for i = n - 1, v = 0; i >= 0; i = i - 1 {
    continue i - 1, v * 256 + b[at + i].to_int()
  } nobreak {
    v
  }
}

///|
/// `bytes` read as a bitmap of 24 or 32 bits a pixel; none when it is not one.
fn Bitmap::read(bytes : Bytes) -> Bitmap? {
  guard bytes.length() >= 54 && bytes[0] == b'B' && bytes[1] == b'M' else {
    return None
  }
  let start = little(bytes, 10, 4)
  let width = little(bytes, 18, 4)
  // A height is signed, its four bytes wrapping as an `Int` does:
  // negative, the rows run top down.
  let raw = little(bytes, 22, 4)
  let height = raw.abs()
  let bits = little(bytes, 28, 2)
  guard bits == 24 || bits == 32 else { return None }
  let depth = bits / 8
  let stride = (width * bits + 31) / 32 * 4
  guard width > 0 &&
    height > 0 &&
    start >= 54 &&
    start + stride * height <= bytes.length() else {
    return None
  }
  Some({ bytes, width, height, start, stride, depth, top_down: raw < 0, })
}

///|
/// Where the pixels of row `y` from the top start.
fn Bitmap::row_start(self : Bitmap, y : Int32) -> Int32 {
  let row = if self.top_down { y } else { self.height - 1 - y }
  self.start + row * self.stride
}

///|
/// The red, green and blue of the pixel at column `x`, row `y` from the top.
fn Bitmap::rgb(self : Bitmap, x : Int32, y : Int32) -> (Int32, Int32, Int32) {
  let at = self.row_start(y) + x * self.depth
  (
    self.bytes[at + 2].to_int(),
    self.bytes[at + 1].to_int(),
    self.bytes[at].to_int(),
  )
}

///|
/// The most one channel of a pixel differs by, of 255, between two frames
/// of an unchanged screen: what Liquid Glass settles by after its window
/// shows (ADR 0037).
let settling : Int32 = 1

///|
/// Whether `a` and `b`, each a frame as an uncompressed 8-bit bitmap (BMP),
/// are one version of a screen: of one width, height and bits a pixel, and
/// no channel of a pixel more than `settling` levels of 255 apart. Only the
/// pixels are compared, not the padding of their rows; what is no bitmap
/// is one version of nothing.
pub fn one_version(a : Bytes, b : Bytes) -> Bool {
  guard Bitmap::read(a) is Some(a) &&
    Bitmap::read(b) is Some(b) &&
    a.width == b.width &&
    a.height == b.height &&
    a.depth == b.depth else {
    return false
  }
  for y in 0..<a.height {
    let at_a = a.row_start(y)
    let at_b = b.row_start(y)
    for i in 0..<(a.width * a.depth) {
      if (a.bytes[at_a + i].to_int() - b.bytes[at_b + i].to_int()).abs() >
        settling {
        return false
      }
    }
  }
  true
}

///|
/// The color most of the box from `(x0, y0)` to `(x1, y1)`, in pixels,
/// shows: its background, as red, green and blue.
fn Bitmap::background(
  self : Bitmap,
  x0 : Int32,
  y0 : Int32,
  x1 : Int32,
  y1 : Int32,
) -> (Int32, Int32, Int32) {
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
  ((bg >> 16) & 255, (bg >> 8) & 255, bg & 255)
}

///|
/// The pixels of `frame`, in points, of a picture whose window is `window`
/// points wide: its pixels a point, and the box it covers in the picture,
/// `(x0, y0, x1, y1)`, clipped to it. None where the window is unknown.
fn Bitmap::clip(
  self : Bitmap,
  frame : Box,
  window : Double,
) -> (Double, Int32, Int32, Int32, Int32)? {
  guard window > 0.0 else { return None }
  let scale = self.width.to_double() / window
  let px = (v : Double) => (v * scale).round().to_int()
  Some(
    (
      scale,
      @cmp.maximum(px(frame.x), 0),
      @cmp.maximum(px(frame.y), 0),
      @cmp.minimum(px(frame.x + frame.w), self.width),
      @cmp.minimum(px(frame.y + frame.h), self.height),
    ),
  )
}

///|
/// How far around a mark, in points, its ground is read.
let ground_ring : Double = 2.0

///|
/// The color `frame`, in points, of a picture whose window is `window`
/// points wide, is drawn in: of its pixels, the one furthest from its
/// ground (the color most pixels of a ring `ground_ring` wide around it
/// hold, as a symbol may fill its frame whole), its ink's solid core rather
/// than an edge smoothed into the ground. None where nothing is drawn on
/// the ground or the window is unknown.
fn Bitmap::fill(
  self : Bitmap,
  frame : Box,
  window : Double,
) -> (Int32, Int32, Int32)? {
  let around = {
    x: frame.x - ground_ring,
    y: frame.y - ground_ring,
    w: frame.w + 2.0 * ground_ring,
    h: frame.h + 2.0 * ground_ring,
  }
  guard self.clip(frame, window) is Some((_, x0, y0, x1, y1)) &&
    self.clip(around, window) is Some((_, ax0, ay0, ax1, ay1)) &&
    x1 > x0 &&
    y1 > y0 else {
    return None
  }
  let counts : Map[Int32, Int32] = Map([])
  for y in ay0..<ay1 {
    for x in ax0..<ax1 {
      guard x < x0 || x >= x1 || y < y0 || y >= y1 else { continue }
      let (r, g, b) = self.rgb(x, y)
      let key = (r << 16) | (g << 8) | b
      counts[key] = counts.get(key).unwrap_or(0) + 1
    }
  }
  let mut ground = -1
  let mut most = 0
  for key, n in counts {
    if n > most || (n == most && key < ground) {
      ground = key
      most = n
    }
  }
  guard ground >= 0 else { return None }
  let (gr, gg, gb) = ((ground >> 16) & 255, (ground >> 8) & 255, ground & 255)
  let mut best = None
  let mut far = 0
  for y in y0..<y1 {
    for x in x0..<x1 {
      let (r, g, b) = self.rgb(x, y)
      let d = (r - gr).abs() + (g - gg).abs() + (b - gb).abs()
      if d > far {
        far = d
        best = Some((r, g, b))
      }
    }
  }
  best
}
