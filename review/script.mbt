///|
/// A script whose letters read small at the Mac's text sizes, as its name
/// and the first and last code point of its Unicode block. Tibetan alone:
/// the QA trial of 0.1.151 found its 13 pt body hard to read on the Mac and
/// its 17 pt body on the iPhone good. Its letters' core is as tall as SF's
/// x-height at the same size, measured off Metok's captures (0.54 of the
/// size in both), so it is not drawn smaller: it stacks vowel signs and
/// subjoined letters into that height, each small. A script joins only
/// with a trial that found it so.
let small_scripts : Array[(String, Int32, Int32)] = [
  ("Tibetan", 0x0F00, 0x0FFF),
]

///|
/// How many times its Latin size a script of `small_scripts` is drawn on
/// the Mac: the iPhone's body over the Mac's, 17 over 13, where the trial
/// found Tibetan reads well.
pub let script_scale : Double = 1.3

///|
/// How far, as a share, a script's drawn scale may fall short of
/// `script_scale` and pass: a size rounded to a whole point (10 pt at 1.3
/// times is 13).
let script_within : Double = 0.1

///|
/// Whether `words` holds a letter of the block from `first` to `last`.
fn writes(words : String, first : Int32, last : Int32) -> Bool {
  words.iter().any(c => c.to_int() >= first && c.to_int() <= last)
}

///|
/// The median size of the visible texts of `c` whose host told their size,
/// of those that `keep` keeps; none where it holds none.
fn Capture::text_size_of(self : Capture, keep : (String) -> Bool) -> Double? {
  let sizes = []
  for e in self.elements {
    if e.text is Some(t) && !e.hidden && e.points is Some(p) && keep(t) {
      sizes.push(p)
    }
  }
  guard !sizes.is_empty() else { return None }
  sizes.sort()
  let n = sizes.length()
  Some((sizes[(n - 1) / 2] + sizes[n / 2]) / 2.0)
}

///|
/// `script_size`: each Mac capture whose texts write a script of
/// `small_scripts` at less than `script_scale` times, short of it by more
/// than `script_within`, the size its texts have in a capture of the same
/// screen, state and variant in a locale that writes none of it.
fn small_script(captures : Array[Capture], gather : Gather) -> Unit {
  for c in captures {
    guard c.variant.platform is MacOS else { continue }
    for script in small_scripts {
      let (name, first, last) = script
      guard c.text_size_of(t => writes(t, first, last)) is Some(drawn) else {
        continue
      }
      let mut latin : (String, Double)? = None
      for d in captures {
        guard latin is None &&
          d.variant.locale != c.variant.locale &&
          { ..d.variant, locale: c.variant.locale, } == c.variant &&
          d.screen == c.screen &&
          d.state == c.state &&
          !d.elements
          .iter()
          .any(e => e.text is Some(t) && writes(t, first, last)) &&
          d.text_size_of(_ => true) is Some(size) else {
          continue
        }
        latin = Some((d.variant.locale, size))
      }
      guard latin is Some((other, base)) else { continue }
      if drawn < base * script_scale * (1.0 - script_within) {
        let locale = c.variant.locale
        gather.add(
          ScriptSize.finding(
            "\{c.screen}/\{c.state}",
            "`\{locale}` text, in \{name}, is drawn on the Mac at \{drawn} pt, where `\{other}` draws \{base} pt at the same text styles: \{name} stacks its vowel signs and subjoined letters into a Latin x-height, and reads small at the Mac's sizes",
            "draw `\{locale}`'s text \{script_scale} times larger on the Mac, each text style's size by the locale's script, as `ScriptSized` in `tide-xcode help design` (Scripts that read small) does",
          ),
          c.id(),
        )
      }
    }
  }
}
