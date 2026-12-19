///|
/// A picture of a window 100 points wide at 2 pixels a point (`w` pixels
/// wide), `h` pixels tall, as a bitmap of `bits` (24 or 32) a pixel written top down, as
/// `sips` writes one, or else bottom up: its background `bg`, each of
/// `drawn` a rectangle `[x, y, width, height]` in pixels and its color. At
/// 32 bits it is as `sips` writes a PNG with alpha: a 124-byte header, its
/// channels named by masks (compression 3), blue, green, red, alpha. Each
/// row's padding holds `pad`, as `sips` leaves it unwritten.
fn picture(
  bg : (Int32, Int32, Int32),
  drawn : Array[((Int32, Int32, Int32, Int32), (Int32, Int32, Int32))],
  h~ : Int32 = 160,
  bits~ : Int32 = 24,
  bottom_up~ : Bool = false,
  w~ : Int32 = 200,
  pad~ : Byte = b'\x00',
) -> Bytes {
  let depth = bits / 8
  let stride = (w * bits + 31) / 32 * 4
  let info = if bits == 32 { 124 } else { 40 }
  let header = 14 + info
  let size = header + stride * h
  let b = FixedArray::make(size, pad)
  for i in 0..<header {
    b[i] = b'\x00'
  }
  let put = (at : Int32, n : Int32, v : Int32) => {
    for i in 0..<n {
      b[at + i] = ((v >> (8 * i)) & 255).to_byte()
    }
  }
  b[0] = b'B'
  b[1] = b'M'
  put(2, 4, size)
  put(10, 4, header)
  put(14, 4, info)
  put(18, 4, w)
  put(22, 4, if bottom_up { h } else { -h })
  put(26, 2, 1)
  put(28, 2, bits)
  if bits == 32 {
    put(30, 4, 3)
    put(54, 4, 0x00ff0000)
    put(58, 4, 0x0000ff00)
    put(62, 4, 0x000000ff)
    put(66, 4, 0xff000000)
  }
  let paint = (x : Int32, y : Int32, rgb : (Int32, Int32, Int32)) => {
    let row = if bottom_up { h - 1 - y } else { y }
    let at = header + row * stride + x * depth
    b[at] = rgb.2.to_byte()
    b[at + 1] = rgb.1.to_byte()
    b[at + 2] = rgb.0.to_byte()
  }
  for y in 0..<h {
    for x in 0..<w {
      paint(x, y, bg)
    }
  }
  for d in drawn {
    let ((x, y, dw, dh), rgb) = d
    for yy in y..<(y + dh) {
      for xx in x..<(x + dw) {
        paint(xx, yy, rgb)
      }
    }
  }
  Bytes::from_array(Array::from_fixed_array(b))
}

///|
/// What every chart of these draws around its marks, in a frame of 80 by
/// 60 points at (10, 10): a dashed grey grid line every 20 points, a dashed
/// black rule, and axis labels of thin grey strokes under the plot.
fn axes() -> Array[((Int32, Int32, Int32, Int32), (Int32, Int32, Int32))] {
  let drawn = []
  for x in [20, 60, 100, 140, 180] {
    for y = 20; y < 120; y = y + 6 {
      drawn.push(((x, y, 1, 3), (208, 208, 208)))
    }
  }
  for y = 20; y < 120; y = y + 6 {
    drawn.push(((74, y, 1, 3), (0, 0, 0)))
  }
  // Labels: strokes 3 pixels thick, as text at 17 pt at most draws.
  for x in [22, 62, 102, 142] {
    drawn.push(((x, 124, 3, 12), (60, 60, 67)))
    drawn.push(((x, 133, 10, 3), (60, 60, 67)))
    drawn.push(((x + 14, 124, 3, 12), (60, 60, 67)))
  }
  drawn
}

///|
/// Somn's chart, `nights.chart`.
fn nights() -> Map[String, Json] {
  {
    "id": "nights.chart",
    "role": "chart",
    "frame": [10, 10, 80, 60],
    "label": "Each night’s sleep",
    "value": "22 nights, 9 shorter than seven hours",
  }
}

///|
/// A capture of `list/list-loaded` holding `nights.chart`, its picture named.
fn pictured(platform~ : String = "iPadOS", host~ : String = "iOS") -> Json {
  guard capture(
      "list",
      "list-loaded",
      [nights()],
      platform~,
      host~,
      size="100x80",
    )
    is Object(o) else {
    Json::null()
  }
  o["image"] = "list-loaded.png"
  Json::object(o)
}

///|
/// The keys of the `chart_empty` findings on `list/list-loaded`, captured on
/// the iPad's host and the Mac's, each drawn as `bitmap` draws it, with the
/// captures they fired in.
fn empty(bitmap : Bytes) -> Array[(String, Array[String])] raise {
  let e = evidence("r1", [pictured(), pictured(platform="macOS", host="macOS")])
  let e = e.read_off(e.pictured().map(c => c.read_off(bitmap)))
  @review.run(e.captures(), [], system())
  .filter(f => f.finding().key().has_prefix("chart_empty:"))
  .map(f => (f.finding().key(), f.captures()))
}

///|
test "chart_empty: Somn's v1, a chart drawing only its grid, a rule and its labels, warns on both hosts" {
  let white = (255, 255, 255)
  assert_eq(empty(picture(white, axes())), [
    (
      "chart_empty:list/list-loaded#nights.chart",
      [
        "list/list-loaded@iPadOS,100x80,light,en,large", "list/list-loaded@macOS,100x80,light,en,large",
      ],
    ),
  ])
  // In dark, the grid and labels light on black.
  let light = axes().map(d => (d.0, (255 - d.1.0, 255 - d.1.1, 255 - d.1.2)))
  assert_eq(empty(picture((0, 0, 0), light)).length(), 1)
  // On a tinted card, whose blend with the grid has no more chroma.
  let card = (232, 240, 255)
  assert_eq(empty(picture(card, axes())).length(), 1)
  // The finding names the rule's fix.
  let e = evidence("r1", [pictured()])
  let e = e.read_off(e.pictured().map(c => c.read_off(picture(white, axes()))))
  let finding = @review.run(e.captures(), [], system())[0].finding()
  let said = ToJson::to_json(finding).stringify()
  assert_true(said.contains("\"severity\":\"warning\""), msg=said)
  assert_true(said.contains("check the marks' scale types"), msg=said)
  // Both silent causes: `height:` on a numeric `y`, a `.ratio` width on a
  // numeric scale, which drew no bar of Yomgir's rain chart in its v1.
  assert_true(
    said.contains("`height:` draws nothing on a numeric `y`"),
    msg=said,
  )
  assert_true(said.contains("`.ratio(…)` on a numeric scale"), msg=said)
  assert_true(said.contains("`.fixed(6)`"), msg=said)
}

///|
test "chart_empty: a chart that draws its marks, colored or grey, or a few points, does not warn" {
  let white = (255, 255, 255)
  // v2's bars: indigo and grey, 6 points tall.
  let bars = axes()
  for i in 0..<6 {
    let color = if i % 2 == 0 { (67, 56, 202) } else { (168, 168, 168) }
    bars.push(((40 + i * 10, 24 + i * 16, 120 - i * 10, 12), color))
  }
  assert_eq(empty(picture(white, bars)), [])
  // Grey bars alone.
  let grey = axes()
  for i in 0..<4 {
    grey.push(((40, 24 + i * 24, 120, 12), (168, 168, 168)))
  }
  assert_eq(empty(picture(white, grey)), [])
  // One bar alone, in the frame's left fifth.
  let left = axes()
  left.push(((24, 30, 32, 80), (67, 56, 202)))
  assert_eq(empty(picture(white, left)), [])
  // A line in the accent color, one pixel wide, and a few points of it.
  let line = axes()
  for x in 20..<180 {
    line.push(((x, 100 - x / 3, 1, 1), (0, 122, 255)))
  }
  assert_eq(empty(picture(white, line)), [])
}

///|
test "chart_empty: a chart with no picture read, or none that is a bitmap, is not judged" {
  let e = evidence("r1", [
    capture("list", "list-loaded", [nights()], platform="iPadOS", size="100x80"),
  ])
  // No image named: nothing to read.
  assert_eq(e.pictured().length(), 0)
  let unread = @review.run(e.captures(), [], system())
  assert_false(
    unread.iter().any(f => f.finding().key().has_prefix("chart_empty:")),
  )
  assert_eq(empty(b"\x89PNG not a bitmap"), [])
}

///|
test "chart_empty: a bitmap of 32 bits a pixel, or written bottom up, is read as one" {
  let white = (255, 255, 255)
  assert_eq(empty(picture(white, axes(), bits=32)).length(), 1)
  // Bars in the frame's top rows (24 to 56), on a picture 200 pixels tall
  // written bottom up: read from its last row, the frame shows them.
  let bars = axes()
  for i in 0..<3 {
    bars.push(((40, 24 + i * 12, 120, 8), (67, 56, 202)))
  }
  assert_eq(empty(picture(white, bars, h=200, bottom_up=true)), [])
  assert_eq(empty(picture(white, bars, h=200, bits=32, bottom_up=true)), [])
}

///|
test "chart_empty: a few points of ink, colored or solid, still draw no mark" {
  let white = (255, 255, 255)
  // A colored dot of 25 pixels, 6 square points: fewer than 16.
  let dot = axes()
  dot.push(((100, 60, 5, 5), (0, 122, 255)))
  assert_eq(empty(picture(white, dot)).length(), 1)
  // A grey period 5 points square: 9 solid squares of 4 points, far under
  // 1% of the frame.
  let period = axes()
  period.push(((100, 60, 10, 10), (60, 60, 67)))
  assert_eq(empty(picture(white, period)).length(), 1)
}

///|
test "chart_empty: two colors each filling half the frame take the lower as the background" {
  // Greys 30 apart, neither ink on the other; a mark 60 from the darker
  // and 30 from the lighter is colored ink on the darker only.
  let dark = (100, 100, 100)
  let light = (130, 130, 130)
  let mark = (160, 100, 160)
  let halves = [((100, 0, 100, 160), light), ((95, 50, 10, 10), mark)]
  assert_eq(empty(picture(dark, halves)), [])
}
