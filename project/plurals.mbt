///|
/// The plural forms the platform picks beside `other` for some number, whole
/// or decimal, and the languages it picks them in: Foundation's own rules.
/// In every other language each number takes `other`, but 0 where the string
/// has a `zero`, which every language draws. A test asks Foundation, and
/// names each language that differs.
let plural_rules : Array[(Array[String], String)] = [
  (
    ["one"],
    "af ak am an as asa ast az bal bem bez bg bho blo bn brx ce ceb " +
    "cgg chr ckb csw cv da de doi dv ee el en eo et eu fa fat ff fi " +
    "fil fo fur fy gl gsw gu ha haw hi hu hy ia ie io is jgo ji jmc " +
    "ka kab kaj kcg kk kkj kl kn kok ks ksb ksh ku ky lag lb lg lij " +
    "ln lv mas mg mgo mk ml mn mr nb nd ne nl nn nnh no nr nso ny " +
    "nyn om or os pa pap pcm prg ps rm rof rwk saq sc sd sdh seh si " +
    "sn so sq ss ssy st sv sw syr ta te teo ti tig tk tl tn tr ts tw " +
    "tzm ug ur uz ve vo vun wa wae xh xog yi zu",
  ),
  (["one", "two"], "he iu iw naq sat se sma smj smn sms"),
  (["one", "two", "few", "many"], "ar ars br cy ga gv kw mt sgs"),
  (["one", "few", "many"], "be cs lt pl ru sk uk"),
  (["one", "few"], "bs hr mo ro sh shi sr"),
  (["one", "many"], "ca es fr it pt scn vec"),
  (["one", "two", "few"], "dsb gd hsb sl"),
]

///|
/// The plural forms the platform picks in `locale`, whose region or script
/// changes none: the rules are its language's.
fn plural_forms(locale : String) -> Array[String] {
  let language = locale
    .split("-")
    .next()
    .map(l => l.to_owned())
    .unwrap_or(locale)
  let picked = plural_rules
    .iter()
    .find_first(r => r.1.split(" ").any(l => l == language))
    .map(r => r.0)
    .unwrap_or([])
  ["zero", ..picked, "other"]
}

///|
/// A string whose plural forms in one locale hold some the platform never
/// picks there, whatever the number: written, and never drawn.
#derive(Eq, Debug, ToJson)
pub(all) struct Undrawn {
  locale : String
  /// The string's key in the catalog.
  key : String
  /// Each such form (`one`), once.
  forms : Array[String]
}

///|
/// Each string of the string catalog `catalog` (its text, none when the
/// project has none) with a plural form that one of `locales` never draws;
/// each locale's in the catalog's order.
pub fn undrawn(catalog : String?, locales : Array[String]) -> Array[Undrawn] {
  let entries = read_catalog(catalog).1
  let found = []
  for locale in locales {
    let picked = plural_forms(locale)
    for e in entries {
      guard e.localizations.iter().find_first(l => l.locale == locale)
        is Some(l) else {
        continue
      }
      let forms = l.plurals.filter(f => !picked.contains(f))
      if !forms.is_empty() {
        found.push({ locale, key: e.key, forms, })
      }
    }
  }
  found
}

///|
/// Adds to `found` each plural form the localization `l` of a string writes,
/// once: its own, and those within a device's variation or a substitution's.
fn plurals_of(l : Json, found : Array[String]) -> Unit {
  guard l is Object(l) else { return }
  if l.get("variations") is Some(Object(by)) {
    for kind, variants in by {
      guard variants is Object(variants) else { continue }
      for name, variant in variants {
        if kind == "plural" && !found.contains(name) {
          found.push(name)
        }
        plurals_of(variant, found)
      }
    }
  }
  if l.get("substitutions") is Some(Object(substitutions)) {
    for _, s in substitutions {
      plurals_of(s, found)
    }
  }
}
