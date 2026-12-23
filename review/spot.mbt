// A fault named on an element is judged anew once its capture is drawn
// anew, also where only the rest of the screen was. So a record keeps what
// each element its findings name looked like, by which the next review tells
// whether that element is as it was (ADR 0137).

///|
/// An element a finding names, on the capture it cites, as the review
/// request holds both.
pub struct Spot {
  /// The finding's `Judged::spot`.
  name : String
  /// The capture's picture, and the digest the evidence gives it.
  image : String
  picture : String
  /// All the request says of the element.
  priv says : String
  priv frame : Box
  priv window : Double
}

///|
/// Where the finding points, `<capture>#<element>`: none when it names no
/// element.
fn Judged::spot(self : Judged) -> String? {
  self.element.map(e => "\{self.capture}#\{e}")
}

///|
/// Each element the findings of `verdict` name, once, on `request`, the
/// review request's JSON. One with no frame, or on a capture with no
/// picture, is left out.
pub fn spots(request : Json, verdict : Verdict) -> Array[Spot] {
  let found : Map[String, Spot] = Map([])
  for finding in verdict.findings {
    guard finding.spot() is Some(name) &&
      !found.contains(name) &&
      named_element(request, finding) is Some((capture, element)) &&
      capture
      is {
        "image": String(image),
        "digest": String(picture),
        "variant": Object({ "size": String(size), .. }),
        ..
      } &&
      element
      is {
        "x": Number(x, ..),
        "y": Number(y, ..),
        "width": Number(w, ..),
        "height": Number(h, ..),
        ..
      } else {
      continue
    }
    found[name] = {
      name,
      image,
      picture,
      says: Json::object(element).stringify(),
      frame: { x, y, w, h, },
      window: window_width(size),
    }
  }
  found.values().collect()
}

///|
/// One digest of all the request says of the element and of the pixels in
/// its frame, read off `bitmap`, its capture's picture as an uncompressed
/// bitmap (BMP): none where that is no bitmap.
pub fn Spot::digest(self : Spot, bitmap : Bytes) -> String? {
  guard Bitmap::read(bitmap) is Some(bitmap) &&
    bitmap.clip(self.frame, self.window) is Some((_, x0, y0, x1, y1)) else {
    return None
  }
  let mut pixels = fnv_start
  for y in y0..<y1 {
    for x in x0..<x1 {
      let (r, g, b) = bitmap.rgb(x, y)
      pixels = fnv(pixels, (r << 16) | (g << 8) | b)
    }
  }
  Some(digest("\{self.says} \{pixels}"))
}
