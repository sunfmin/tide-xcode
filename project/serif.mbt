///|
/// The scripts the system's serif (`design: .serif`) has no face for, and
/// draws in its sans: each script's code, its name, whether the Mac alone has
/// one, and the languages Foundation writes in it by default, Western
/// Armenian's too. Read with Core Text, the face of each script's letter with
/// the design and without, on macOS and in the iOS and iPadOS 27.3
/// simulators. A test reads the Mac's again.
let sans_scripts : Array[(String, String, Bool, String)] = [
  ("Adlm", "Adlam", false, ""),
  (
    "Arab", "Arabic", false, "ar ara ars ckb fa fas lrc mzn ps pus sd snd ug uig",
  ),
  ("Aran", "Nastaliq", false, "kas ks ur urd"),
  ("Armn", "Armenian", false, "hy hye hyw"),
  ("Beng", "Bangla", false, "as asm ben bn mni"),
  ("Cakm", "Chakma", false, "ccp"),
  ("Cans", "Canadian syllabics", false, "cr cre crj crk crl crm csw cwd iku iu"),
  ("Cher", "Cherokee", false, "chr"),
  (
    "Deva", "Devanagari", false, "bgc bho brx doi hi hin knn kok mai mar mr ne nep raj sa san xnr",
  ),
  ("Ethi", "Ethiopic", false, "am amh byn ti tig tir wal"),
  ("Geor", "Georgian", false, "ka kat"),
  ("Gujr", "Gujarati", false, "gu guj"),
  ("Guru", "Gurmukhi", false, "pa pan"),
  ("Hans", "Simplified Chinese", true, "wuu zh zho"),
  ("Hant", "Traditional Chinese", true, "yue"),
  ("Hmng", "Pahawh Hmong", false, "hmn"),
  ("Khmr", "Khmer", true, "khm km"),
  ("Knda", "Kannada", false, "kan kn"),
  ("Kore", "Korean", true, "ko kor"),
  ("Laoo", "Lao", true, "lao lo"),
  ("Mand", "Mandaic", false, "mid"),
  ("Mlym", "Malayalam", false, "mal ml"),
  ("Mtei", "Meetei Mayek", false, ""),
  ("Mymr", "Burmese", true, "my mya shn"),
  ("Nkoo", "N'Ko", false, "nqo"),
  ("Olck", "Ol Chiki", false, "sat"),
  ("Orya", "Odia", false, "or ori"),
  ("Osge", "Osage", false, "osa"),
  ("Rjng", "Rejang", false, ""),
  ("Rohg", "Hanifi Rohingya", false, "rhg"),
  ("Sinh", "Sinhala", true, "si sin"),
  ("Syrc", "Syriac", false, "syr"),
  ("Taml", "Tamil", false, "ta tam"),
  ("Telu", "Telugu", false, "te tel"),
  ("Tfng", "Tifinagh", false, "ber shi zgh"),
  ("Thaa", "Thaana", false, "div dv"),
  ("Thai", "Thai", false, "th tha"),
  ("Tibt", "Tibetan", false, "bo bod dz dzo"),
  ("Vaii", "Vai", false, "vai"),
  ("Wcho", "Wancho", false, "nnp"),
  ("Yiii", "Yi", true, "ii iii"),
]

///|
/// The names of the scripts the system has no serif for on any platform, or,
/// with `on_mac`, of those it has one for on the Mac alone.
pub fn scripts_without_serif(on_mac~ : Bool) -> String {
  sans_scripts.filter(s => s.2 == on_mac).map(s => s.1).join(", ")
}

///|
/// The warning that names each of `locales` whose script the system's serif
/// has no face for on one of `platforms`: the script the locale names, else
/// its language's.
pub fn serif_warning(
  locales : FixedArray[String],
  platforms : FixedArray[@design.Platform],
) -> String? {
  let mobile = platforms.any(p => p != MacOS)
  let lost = Array::from_fixed_array(locales).filter(locale => {
    let written = locale.split("-").map(p => p.to_owned()).to_array()
    let language = match nearest(written[0]) {
      Some(form) => language_of(form)
      None => written[0]
    }
    sans_scripts.any(s => {
      (mobile || !s.2) &&
      (match written {
        [_, script, ..] if script.length() == 4 => s.0 == script
        _ => holds(s.3, language)
      })
    })
  })
  guard !lost.is_empty() else { None }
  let named = lost.map(l => "`\{l}`").join(", ")
  Some(
    "the system's serif has no face for the script of \{named} on a platform of this app, and draws it in the sans: where a serif (`design: .serif`) tells a voice apart, tell it by size, weight or place as well (`tide-xcode help scripts`)",
  )
}
