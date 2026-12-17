///|
/// A picture of a window 100 by 80 points at 2 pixels a point, as an
/// uncompressed 24-bit bitmap written top down, as `sips` writes one: its
/// background `bg`, each of `drawn` a rectangle `[x, y, width, height]` in
/// pixels and its color.
fn picture(
  bg : (Int32, Int32, Int32),
  drawn : Array[((Int32, Int32, Int32, Int32), (Int32, Int32, Int32))],
) -> Bytes {
  let (w, h) = (200, 160)
  let header = 54
  let size = header + w * h * 3
  let b = FixedArray::make(size, b'\x00')
  let put = (at : Int32, n : Int32, v : Int32) => {
    for i in 0..<n {
      b[at + i] = ((v >> (8 * i)) & 255).to_byte()
    }
  }
  b[0] = b'B'
  b[1] = b'M'
  put(2, 4, size)
  put(10, 4, header)
  put(14, 4, 40)
  put(18, 4, w)
  put(22, 4, -h)
  put(26, 2, 1)
  put(28, 2, 24)
  let paint = (x : Int32, y : Int32, rgb : (Int32, Int32, Int32)) => {
    let at = header + (y * w + x) * 3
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
  let e = e.plotted(e.charted().map(c => c.plotted(bitmap)))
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
  let e = e.plotted(e.charted().map(c => c.plotted(picture(white, axes()))))
  let finding = @review.run(e.captures(), [], system())[0].finding()
  let said = ToJson::to_json(finding).stringify()
  assert_true(said.contains("\"severity\":\"warning\""), msg=said)
  assert_true(said.contains("check the marks' scale types"), msg=said)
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
  assert_eq(e.charted().length(), 0)
  let unread = @review.run(e.captures(), [], system())
  assert_false(
    unread.iter().any(f => f.finding().key().has_prefix("chart_empty:")),
  )
  assert_eq(empty(b"\x89PNG not a bitmap"), [])
}
