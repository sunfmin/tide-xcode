///|
/// The most one channel of a pixel differs by, of 255, between two frames
/// of an unchanged screen: what Liquid Glass settles by after its window
/// shows (ADR 0037).
let settling : Int32 = 1

///|
/// Where a bitmap's pixels start: its header's four bytes from the tenth,
/// the lowest first.
fn pixels(bitmap : Bytes) -> Int32 {
  guard bitmap.length() >= 14 else { bitmap.length() }
  for i = 13, at = 0; i >= 10; i = i - 1 {
    continue i - 1, at * 256 + bitmap[i].to_int()
  } nobreak {
    if at < 0 || at > bitmap.length() {
      bitmap.length()
    } else {
      at
    }
  }
}

///|
/// Whether `a` and `b`, each a frame as an uncompressed 8-bit bitmap (BMP),
/// are one version of a screen: of one size and format, and no channel of a
/// pixel more than one level of 255 apart.
pub fn same_version(a : Bytes, b : Bytes) -> Bool {
  guard a.length() == b.length() else { return false }
  let start = pixels(a)
  for i in 0..<a.length() {
    let apart = (a[i].to_int() - b[i].to_int()).abs()
    if apart > (if i < start { 0 } else { settling }) {
      return false
    }
  }
  true
}
