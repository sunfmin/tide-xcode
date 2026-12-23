///|
/// A script whose letters read small at the system's text sizes, as its
/// name and the first and last code point of its Unicode block. Tibetan
/// alone: the QA trial of 0.1.151 found its 13 pt body hard to read on the
/// Mac, and the trial of 0.1.174 (Bangchung, `dz`) its 15 and 17 pt text on
/// the iPhone and the iPad. Its letters' core is as tall as SF's x-height
/// at the same size, and each as wide as a Latin letter, measured off
/// Metok's and Bangchung's captures, so it is not drawn smaller: it stacks
/// vowel signs and subjoined letters into that core, the open space between
/// its strokes 2 pt where Latin's is 3 at 15 and 17 pt. A script joins only
/// with a trial that found it so.
let small_scripts : Array[(String, Int32, Int32)] = [
  ("Tibetan", 0x0F00, 0x0FFF),
]

///|
/// How many times its Latin size a script of `small_scripts` is drawn at a
/// text style under `script_largest`: the iPhone's body over the Mac's, 17
/// over 13, and Latin's open space between strokes over Tibetan's, 3 over 2
/// at 15 and 17 pt, near enough.
pub let script_scale : Double = 1.3

///|
/// The size, at the platform's default text size, from which a text style
/// draws a script of `small_scripts` as Latin's: iOS's `title`, at which
/// Bangchung's Tibetan leaves as much space between its strokes as Latin
/// (4 pt to 3.5), where at 22 pt it leaves less (2.5 to 3). Every Mac text
/// style is under it.
pub let script_largest : Double = 28.0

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
/// The smallest size of the visible texts of `c` whose host told their
/// size, of those that `keep` keeps; none where it holds none. The smallest
/// is of a text style drawn larger, as a title, `script_largest` or more,
/// may be drawn as Latin's. A Mac window's title is not of them: macOS sets
/// it at one size, whatever its script, and no app draws it larger.
fn Capture::text_size_of(self : Capture, keep : (String) -> Bool) -> Double? {
  let mut least = None
  let mac = self.variant.platform is MacOS
  for e in self.elements {
    if mac && e.id == "navigation-title" {
      continue
    }
    if e.text is Some(t) && !e.hidden && e.points is Some(p) && keep(t) {
      least = Some(if least is Some(l) && l < p { l } else { p })
    }
  }
  least
}

///|
/// `script_size`: each capture whose texts write a script of
/// `small_scripts` at less than `script_scale` times, short of it by more
/// than `script_within`, the size its texts have in a capture of the same
/// screen, state and variant in a locale that writes none of it, each the
/// smallest; none where that is `script_largest` or more, as text drawn so
/// large reads as Latin.
fn small_script(captures : Array[Capture], gather : Gather) -> Unit {
  for c in captures {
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
      guard latin is Some((other, base)) && base < script_largest else {
        continue
      }
      if drawn < base * script_scale * (1.0 - script_within) {
        let locale = c.variant.locale
        let on = c.variant.platform.name()
        gather.add(
          ScriptSize.finding(
            "\{c.screen}/\{c.state}",
            "`\{locale}` text, in \{name}, is drawn on \{on} at \{drawn} pt at the least, where `\{other}` draws \{base} pt at the same text styles: \{name} stacks its vowel signs and subjoined letters into a Latin x-height, its strokes closer than Latin's, and reads small at the system's sizes",
            "draw `\{locale}`'s text \{script_scale} times larger at each text style under \{script_largest} pt, by the locale's script, as `ScriptSized` in `tide-xcode help scripts` does",
          ),
          c.id(),
        )
      }
    }
  }
}
