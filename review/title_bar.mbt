///|
/// How far above and below a title bar's foot, in points, its color and the
/// ground's are read: clear of the hairline macOS draws there.
let foot_apart : Double = 2.0

///|
/// The share of the window's width the bar's edge runs along, at least, to
/// be a band: over the content beside an inspector, 62 % of the window in
/// the trials, and not over a picture that fills half of it.
let band_least : Double = 0.6

///|
/// The chroma (the brightest channel less the darkest), of 255, that the
/// system's bar shows of the ground under it, at most: Kuein's over wood
/// has up to 28, an app's own pale wall 30.
let bar_chroma : Int32 = 28

///|
/// The title bar's foot, in points, where the capture is one to judge its
/// bar on: a Mac's, its content at rest at its top and no sheet over it, its
/// bar not told cleared. In evidence whose host did not tell the foot, it is
/// the toolbar element's.
fn Capture::bar_foot(self : Capture) -> Double? {
  guard self.variant.platform is MacOS &&
    self.bar_cleared != Some(true) &&
    !(self.beyond is Some(beyond) && beyond.above > 0) &&
    self.sheet() is None else {
    return None
  }
  if self.bar_foot is Some(foot) {
    return Some(foot)
  }
  self.elements
  .iter()
  .find_first(e => e.role == "toolbar" && !e.hidden)
  .bind(bar => bar.box())
  .map(b => b.y + b.h)
}

///|
/// Whether the picture shows the system's title bar as a band over a ground
/// of the app's own: along most of the window the color above the bar's
/// `foot` differs from the one below, which is no fill of the system's.
/// Where the host did not tell the bar is the system's, it is by its grey.
fn Capture::banded(self : Capture, bitmap : Bitmap, foot : Double) -> Bool {
  let window = window_width(self.variant.size)
  guard window > 0.0 else { return false }
  let scale = bitmap.width.to_double() / window
  let row = (y : Double) => (y * scale).to_int()
  let (above, below, middle) = (
    row(foot - foot_apart),
    row(foot + foot_apart),
    row(foot * 0.4),
  )
  guard below < bitmap.height else { return false }
  let mut edge = 0
  for point in 0..<window.to_int() {
    let x = (point.to_double() * scale).to_int()
    let (r, g, b) = bitmap.rgb(x, below)
    let (br, bg, bb) = bitmap.rgb(x, middle)
    let chroma = @cmp.maximum(br, @cmp.maximum(bg, bb)) -
      @cmp.minimum(br, @cmp.minimum(bg, bb))
    if apart(bitmap.rgb(x, above), (r, g, b)) > ground_apart &&
      !@tokens.stock_fill(
        @tokens.Rgb::new(r, g, b),
        MacOS,
        self.variant.appearance,
      ) &&
      (self.bar_cleared is Some(_) || chroma <= bar_chroma) {
      edge += 1
    }
  }
  edge.to_double() >= band_least * window
}

///|
/// The system's title bar drawn as a band over the app's own ground.
fn title_bar(c : Capture, gather : Gather) -> Unit {
  guard c.banded else { return }
  gather.add(
    MacTitleBar.finding(
      "\{c.screen}/\{c.state}",
      "the system's title bar lies as a band of another color, with a hard edge, over the app's own ground",
      "take the bar's background away and run the ground under it: `.modifier(ClearTitlebar())` on the content that has the ground, or `.modifier(DarkTitlebar(ground:))` where the ground is dark in the light appearance, the ground itself `.ignoresSafeArea()` (both are in `tide-xcode help layout`); or explain why it may stay",
    ),
    c.id(),
  )
}
