///|
/// An opaque sRGB color, each channel 0 to 255. Its only constructor reads
/// `#RRGGBB`.
#derive(Eq, Debug)
pub struct Rgb {
  r : Int32
  g : Int32
  b : Int32
}

///|
/// Whether `self` and `other` are at most one level apart in each channel.
fn Rgb::near(self : Rgb, other : Rgb) -> Bool {
  let close = (a : Int32, b : Int32) => a - b <= 1 && b - a <= 1
  close(self.r, other.r) && close(self.g, other.g) && close(self.b, other.b)
}

///|
/// The value of one hex digit, or -1.
fn hex_digit(c : Char) -> Int32 {
  if c >= '0' && c <= '9' {
    c.to_int() - '0'.to_int()
  } else if c >= 'a' && c <= 'f' {
    c.to_int() - 'a'.to_int() + 10
  } else if c >= 'A' && c <= 'F' {
    c.to_int() - 'A'.to_int() + 10
  } else {
    -1
  }
}

///|
/// `#RRGGBB` read, either case; `None` for anything else.
pub fn Rgb::parse(text : String) -> Rgb? {
  let chars = text.to_array()
  guard chars.length() == 7 && chars[0] == '#' else { return None }
  let digits = chars[1:].map(hex_digit)
  guard digits.iter().all(d => d >= 0) else { return None }
  Some({
    r: digits[0] * 16 + digits[1],
    g: digits[2] * 16 + digits[3],
    b: digits[4] * 16 + digits[5],
  })
}

///|
/// The color of a picture's pixel, each channel of 255.
pub fn Rgb::new(r : Int32, g : Int32, b : Int32) -> Rgb {
  { r, g, b, }
}

///|
/// The color as `#RRGGBB`, upper case.
pub fn Rgb::hex(self : Rgb) -> String {
  let digits = "0123456789ABCDEF"
  let buf = StringBuilder()
  buf.write_char('#')
  for channel in [self.r, self.g, self.b] {
    buf.write_char(digits[channel / 16].to_int().unsafe_to_char())
    buf.write_char(digits[channel % 16].to_int().unsafe_to_char())
  }
  buf.to_string()
}

///|
/// One channel's linear value, as WCAG 2 defines relative luminance.
fn linear(channel : Int32) -> Double {
  let c = channel.to_double() / 255.0
  if c <= 0.04045 {
    c / 12.92
  } else {
    @math.pow((c + 0.055) / 1.055, 2.4)
  }
}

///|
/// The relative luminance, 0 for black to 1 for white.
fn Rgb::luminance(self : Rgb) -> Double {
  0.2126 * linear(self.r) + 0.7152 * linear(self.g) + 0.0722 * linear(self.b)
}

///|
/// The contrast ratio of two colors, 1 to 21, either order.
pub fn contrast(a : Rgb, b : Rgb) -> Double {
  let la = a.luminance()
  let lb = b.luminance()
  let (hi, lo) = if la > lb { (la, lb) } else { (lb, la) }
  (hi + 0.05) / (lo + 0.05)
}

///|
/// Whether text this size and weight is large, as the catalog's contrast
/// entry (AD-075) reads it: 18 pt and above, or bold.
pub fn large_text(points : Double, bold : Bool) -> Bool {
  points >= 18.0 || bold
}

///|
/// The least contrast text needs: 3:1 when large, 4.5:1 otherwise (AD-075).
pub fn minimum_contrast(large : Bool) -> Double {
  if large {
    3.0
  } else {
    4.5
  }
}

///|
/// A ratio to two decimals, rounded down, as a message writes it.
pub fn ratio(value : Double) -> String {
  let hundredths = (value * 100.0).floor().to_int()
  let tail = hundredths % 100
  "\{hundredths / 100}.\{if tail < 10 { "0" } else { "" }}\{tail}:1"
}
