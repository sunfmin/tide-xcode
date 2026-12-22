///|
/// The directory of the app's own sources in the project named `name`:
/// its string catalog and every Swift file whose strings it holds.
fn app_sources(name : String) -> String {
  "Sources/\{name}App"
}

///|
/// The directory `Strings::new` reads the sources of, for `m`: what `check`
/// and `evidence` walk for Swift files.
pub fn strings_dir(m : Manifest) -> String {
  app_sources(m.name)
}

///|
/// The project's string catalog's path, for `m`.
pub fn strings_catalog(m : Manifest) -> String {
  strings_path(m.name)
}

///|
/// One locale's string of a catalog entry: its state, its words when it has
/// a string unit, and each plural form it writes.
priv struct Localization {
  locale : String
  state : String
  words : String?
  plurals : Array[String]
}

///|
/// One entry of a string catalog: its key, whether it is to be translated,
/// whether the build generates a string symbol for it, and its string in
/// each locale it has one in.
priv struct Entry {
  key : String
  translate : Bool
  symbol : Bool
  localizations : Array[Localization]
}

///|
/// The catalog's entry `e` of `key`. A locale's state is its string unit's
/// (`translated`, `needs_review`, `new`); a string with plural or device
/// variations keeps its states in them, and is translated once the locale
/// has it. The build generates a symbol for each entry written by hand
/// (`manual`), unless it says not to.
fn Entry::read(key : String, e : Map[String, Json]) -> Entry {
  let localizations = match e.get("localizations") {
    Some(Object(ls)) =>
      ls
      .to_array()
      .map(kv => {
        let unit = match kv.1 {
          Object(l) =>
            match l.get("stringUnit") {
              Some(Object(u)) => Some(u)
              _ => None
            }
          _ => None
        }
        let state = match unit.bind(u => u.get("state")) {
          Some(String(state)) => state
          _ => "translated"
        }
        let words = match unit.bind(u => u.get("value")) {
          Some(String(v)) => Some(v)
          _ => None
        }
        let plurals = []
        plurals_of(kv.1, plurals)
        { locale: kv.0, state, words, plurals, }
      })
    _ => []
  }
  {
    key,
    translate: !(e.get("shouldTranslate") is Some(False)),
    symbol: e.get("extractionState") is Some(String("manual")) &&
    !(e.get("generatesSymbol") is Some(False)),
    localizations,
  }
}

///|
/// The state of the entry's string in `locale`: its own, else
/// `untranslated` where it has none.
fn Entry::state(self : Entry, locale : String) -> String {
  match self.localizations.iter().find_first(l => l.locale == locale) {
    Some(l) => l.state
    None => "untranslated"
  }
}

///|
/// The words of the entry's string in `locale`, when it has a string unit
/// there.
fn Entry::words(self : Entry, locale : String) -> String? {
  self.localizations
  .iter()
  .find_first(l => l.locale == locale)
  .bind(l => l.words)
}

///|
/// A string the app's sources use that one locale's catalog lacks.
#derive(Eq, Debug, ToJson)
pub(all) struct MissingString {
  locale : String
  /// The key as the catalog writes it: its entry's, else the source's
  /// literal with each interpolation its format specifier, and each literal
  /// `%` beside one doubled.
  key : String
  /// `missing`: the catalog has no entry for it; `untranslated`: none in
  /// this locale; else the catalog's state for it (`needs_review`, `new`).
  state : String
  /// Every use, `<path>:<line>`, the path the project's.
  at : Array[String]
}

///|
/// A string the app's sources use, with no catalog entry, that holds an
/// interpolation whose type the sources do not tell, or tell two of
/// different specifiers: its key cannot be
/// read, as the build looks up the one of that type's specifier, until its
/// author writes the type (`let total: Int = …`).
#derive(Eq, Debug, ToJson)
pub(all) struct UntypedString {
  /// The literal, each interpolation of a told type its specifier, each
  /// other `%{specifier of \(…)}`.
  form : String
  /// The expression of each interpolation whose type is not told.
  values : Array[String]
  /// Every use, `<path>:<line>`, the path the project's.
  at : Array[String]
}

///|
/// One key a source uses: as the source writes it, the catalog's form of
/// it (each interpolation its format specifier, or `%{specifier of \(…)}`
/// where the sources do not tell its type, and each literal `%` beside one
/// `%%`), the shape of the keys it may look up, each interpolation whose
/// type the sources do not tell (its expression), where.
priv struct Use {
  key : String
  form : String
  shape : String
  untold : Array[String]
  path : String
  line : Int32
}

///|
/// The app's localizable strings: its string catalog's entries, and each
/// key its sources use.
pub struct Strings {
  priv source : String
  priv entries : Array[Entry]
  priv uses : Array[Use]
  /// The sample catalog's entries.
  priv samples : Array[Entry]
  /// Whether a source looks its sample's words up in the locale its
  /// scenarios are built in (`SampleLocale.words`).
  priv looked_up : Bool
}

///|
/// What one locale's sample content lacks: `untranslated`, the sample
/// catalog's `keys` still to write there, which show the source language's
/// words; or `one_language`, the sources look no sample up by locale, so
/// every locale shows the source's.
#derive(Eq, Debug, ToJson)
pub(all) struct SampleGap {
  locale : String
  state : String
  keys : Array[String]
}

///|
/// The strings of the catalog `catalog` (its text, none when the project
/// has none or it does not read) and the Swift `sources`, each its path in
/// the project and its text. A key is used where a source writes it as the
/// first argument of `Text(…)` (its `bundle:` and `tableName:` forms too,
/// never `Text(verbatim:)`), `String(localized:)`, `LocalizedStringKey(…)`
/// or `LocalizedStringResource(…)`, `Label(…)` or `Button(…)`, or of a
/// function `sources` declare whose first parameter is a
/// `LocalizedStringKey` (`field(_ key: LocalizedStringKey, …)` called as
/// `field("Name", …)`, its label too where it has one), as one
/// literal or as either literal of a conditional (`c ? "a" : "b"`); an
/// interpolation stands for the format specifier the catalog writes for it,
/// which the type its value is declared with in `sources` chooses.
///
/// `samples` is the sample catalog's text, none when the project has none.
pub fn Strings::new(
  catalog~ : String?,
  samples? : String,
  sources~ : Array[(String, String)],
) -> Strings {
  let (source, entries) = read_catalog(catalog)
  // What the sources declare is read from their code alone.
  let code = sources.map(s => (s.0, code_of(s.1)))
  let calls = [..keyed_calls, ..key_functions(code)]
  let uses = []
  for s in sources {
    uses.append(used(s.0, s.1, code, calls))
  }
  let looked_up = sources.iter().any(s => s.1.contains("SampleLocale.words("))
  { source, entries, uses, samples: read_catalog(samples).1, looked_up, }
}

///|
/// The source language of the catalog `text` and its entries; English and
/// none when there is none or it does not read.
fn read_catalog(text : String?) -> (String, Array[Entry]) {
  guard text.bind(parsed) is Some(Object(o)) else { return ("en", []) }
  let source = match o.get("sourceLanguage") {
    Some(String(l)) => l
    _ => "en"
  }
  let entries = match o.get("strings") {
    Some(Object(strings)) =>
      strings
      .to_array()
      .filter_map(kv => {
        guard kv.1 is Object(e) else { None }
        Some(Entry::read(kv.0, e))
      })
    _ => []
  }
  (source, entries)
}

///|
/// What each of `locales`, but the source language, lacks of the sample
/// content: the sample catalog's keys it has still to write, or that the
/// sources look no sample up by locale. An entry not to translate is
/// lacked nowhere: its words are the same everywhere.
pub fn Strings::samples(
  self : Strings,
  locales : Array[String],
) -> Array[SampleGap] {
  let found = []
  for locale in locales {
    if locale == self.source {
      continue
    }
    if !self.looked_up {
      found.push({ locale, state: "one_language", keys: [], })
      continue
    }
    let keys = self.samples
      .filter(e => e.translate && e.state(locale) != "translated")
      .map(e => e.key)
    if !keys.is_empty() {
      found.push({ locale, state: "untranslated", keys, })
    }
  }
  found
}

///|
/// The catalog entry of the key `u` writes: by its key, else by its shape,
/// each interpolation a format specifier of its value's kind, any kind
/// where the sources do not tell its type.
fn Strings::entry(self : Strings, u : Use) -> Entry? {
  match self.entries.iter().find_first(e => e.key == u.key) {
    Some(e) => Some(e)
    None if !u.key.contains("\\(") => None
    None =>
      self.entries.iter().find_first(e => fits(catalog_shape(e.key), u.shape))
  }
}

///|
/// Whether the catalog key of shape `key` is one a use of shape `wanted` looks
/// up: each specifier of the same kind, or of any where the use's is `*`.
fn fits(key : String, wanted : String) -> Bool {
  let k = key.to_array()
  let u = wanted.to_array()
  guard k.length() == u.length() else { return false }
  for i in 0..<k.length() {
    if k[i] != u[i] && !(u[i] == '*' && i > 0 && u[i - 1] == '\u{1}') {
      return false
    }
  }
  true
}

///|
/// Each key the sources use that one of `locales`, but the catalog's
/// source language, lacks: missing from the catalog, untranslated there,
/// or in a state but `translated`; each locale's in the order the sources
/// first use them. A key the catalog says is not to be translated is
/// lacked nowhere.
pub fn Strings::missing(
  self : Strings,
  locales : Array[String],
) -> Array[MissingString] {
  let found = []
  for locale in locales {
    if locale == self.source {
      continue
    }
    let mine : Array[MissingString] = []
    for u in self.uses {
      let (key, state) = match self.entry(u) {
        // No key a build looks up: `untyped` names it.
        None if !u.untold.is_empty() => continue
        None => (u.form, "missing")
        Some(e) if !e.translate => continue
        Some(e) => (e.key, e.state(locale))
      }
      if state == "translated" {
        continue
      }
      let at = "\{u.path}:\{u.line}"
      match mine.iter().find_first(m => m.key == key) {
        Some(m) => if !m.at.contains(at) { m.at.push(at) }
        None => mine.push({ locale, key, state, at: [at], })
      }
    }
    found.append(mine)
  }
  found
}

///|
/// Each string the sources use with no catalog entry whose key is not
/// read, as an interpolation's type is not told (see `UntypedString`), in
/// the order the sources first use them; never one of `missing`'s.
pub fn Strings::untyped(self : Strings) -> Array[UntypedString] {
  let found : Array[UntypedString] = []
  for u in self.uses {
    guard !u.untold.is_empty() && self.entry(u) is None else { continue }
    let at = "\{u.path}:\{u.line}"
    match found.iter().find_first(m => m.form == u.form) {
      Some(m) => if !m.at.contains(at) { m.at.push(at) }
      None => found.push({ form: u.form, values: u.untold, at: [at], })
    }
  }
  found
}

///|
/// Each set of the catalog's keys that name one string symbol, which the
/// build's string-symbol generation (`GenerateStringSymbols`) refuses: keys
/// equal once case is folded and all but letters and digits dropped
/// (`Poured tonight`, `Poured Tonight`). Each key with every place the
/// sources use it, `<path>:<line>`, in the catalog's order; the sets in the
/// order of their first key.
pub fn Strings::same_symbol(
  self : Strings,
) -> Array[Array[(String, Array[String])]] {
  same_symbol(self.entries, e => self.used_at(e))
}

///|
/// Every place the sources use the entry `e`, `<path>:<line>`.
fn Strings::used_at(self : Strings, e : Entry) -> Array[String] {
  self.uses
  .filter(u => self.entry(u) is Some(found) && found.key == e.key)
  .map(u => "\{u.path}:\{u.line}")
}

///|
/// Each set of the sample catalog's keys that name one string symbol, as
/// `same_symbol` reads the string catalog's (`S r G`, `S R G`): the build
/// generates symbols for every catalog of the app's target, and refuses
/// them alike. Each key with no uses, in the catalog's order.
pub fn Strings::sample_same_symbol(
  self : Strings,
) -> Array[Array[(String, Array[String])]] {
  same_symbol(self.samples, _ => [])
}

///|
/// Each key of the catalog the build is to generate a string symbol for and
/// that has none, which it refuses: one of format specifiers, spaces and
/// punctuation alone (`%@, %@`). Each with every place the sources use it,
/// `<path>:<line>`, in the catalog's order.
pub fn Strings::no_symbol(self : Strings) -> Array[(String, Array[String])] {
  no_symbol(self.entries, e => self.used_at(e))
}

///|
/// Each such key of the sample catalog, as `no_symbol` reads the string
/// catalog's, with no uses.
pub fn Strings::sample_no_symbol(
  self : Strings,
) -> Array[(String, Array[String])] {
  no_symbol(self.samples, _ => [])
}

///|
/// Each key of `entries` that is to have a string symbol and names none,
/// with what `at` answers for its entry.
fn no_symbol(
  entries : Array[Entry],
  at : (Entry) -> Array[String],
) -> Array[(String, Array[String])] {
  entries.filter(e => e.symbol && !names_symbol(e.key)).map(e => (e.key, at(e)))
}

///|
/// Whether a string symbol can be named after `key`: whether it holds, but
/// for its format specifiers, a character the generator keeps.
fn names_symbol(key : String) -> Bool {
  let cs = catalog_shape(key).to_array()
  for i, c in cs {
    // A specifier's kind, after its mark.
    let kind = i > 0 && cs[i - 1] == '\u{1}'
    if !kind && in_symbol(c) {
      return true
    }
  }
  false
}

///|
/// Whether the generator keeps `c` in a symbol's name. Past ASCII it drops
/// the symbols, punctuation and spaces Swift allows in no name: read from
/// `xcstringstool generate-symbols` (Xcode's), each character a key of its
/// own.
fn in_symbol(c : Char) -> Bool {
  match c {
    '\u{0}'..<='\u{7F}' => word(c) || c == '$'
    '\u{80}'..<='\u{A7}'
    | '\u{A9}'
    | '\u{AB}'..<='\u{AC}'
    | '\u{AE}'
    | '\u{B0}'..<='\u{B1}'
    | '\u{B6}'
    | '\u{BB}'
    | '\u{BF}'
    | '\u{D7}'
    | '\u{F7}'
    | '\u{1680}'
    | '\u{180E}'
    | '\u{2000}'..<='\u{2001}'
    | '\u{2004}'..<='\u{200A}'
    | '\u{200E}'..<='\u{2029}'
    | '\u{202F}'..<='\u{203E}'
    | '\u{2041}'..<='\u{2053}'
    | '\u{2055}'..<='\u{205F}'
    | '\u{2190}'..<='\u{245F}'
    | '\u{2500}'..<='\u{2775}'
    | '\u{2794}'..<='\u{2BFF}'
    | '\u{2E00}'..<='\u{2E7F}'
    | '\u{3000}'..<='\u{3003}'
    | '\u{3008}'..<='\u{3020}'
    | '\u{3030}'
    | '\u{E000}'..<='\u{F8FF}'
    | '\u{FD3E}'..<='\u{FD3F}'
    | '\u{FDD0}'..<='\u{FDEF}'
    | '\u{FE45}'..<='\u{FE46}'
    | '\u{FFFE}'..<='\u{FFFF}' => false
    _ => true
  }
}

///|
/// Each set of `entries` whose keys name one string symbol, each key with
/// what `at` answers for its entry; the sets in the order of their first
/// key. A key that names none is in no set.
fn same_symbol(
  entries : Array[Entry],
  at : (Entry) -> Array[String],
) -> Array[Array[(String, Array[String])]] {
  let sets : Array[(String, Array[(String, Array[String])])] = []
  for e in entries {
    guard names_symbol(e.key) else { continue }
    // The symbol's name: the key's letters and digits, case folded.
    let name = String::from_iter(
      e.key
      .iter()
      .filter(c => !c.is_ascii() || (word(c) && c != '_'))
      .map(Char::to_ascii_lowercase),
    )
    match sets.iter().find_first(s => s.0 == name) {
      Some(s) => s.1.push((e.key, at(e)))
      None => sets.push((name, [(e.key, at(e))]))
    }
  }
  sets.filter(s => s.1.length() > 1).map(s => s.1)
}

///|
/// Whether `text`, drawn in `locale`, is a string the locale lacks: the
/// source language's words (or the key) of a string the catalog leaves
/// untranslated there, or of a key the sources use that it has no entry
/// for, and none of the locale's own translated words. Never in the source
/// language.
pub fn Strings::lacks(self : Strings, locale : String, text : String) -> Bool {
  let text = text.trim().to_owned()
  if locale == self.source || text == "" {
    return false
  }
  let translated = self.entries
    .iter()
    .any(e => e.state(locale) == "translated" && e.words(locale) == Some(text))
  if translated {
    return false
  }
  let untranslated = self.entries
    .iter()
    .any(e => {
      e.translate &&
      e.state(locale) != "translated" &&
      e.words(self.source).unwrap_or(e.key) == text
    })
  untranslated ||
  self.uses.iter().any(u => u.key == text && self.entry(u) is None)
}

///|
/// Each string the catalog has translated in `locale`, its words to be
/// translated: its source language's words (or its key), and the locale's.
fn Strings::translated(
  self : Strings,
  locale : String,
) -> Array[(String, String)] {
  self.entries.filter_map(e => {
    guard e.translate && e.state(locale) == "translated" else { None }
    e.words(locale).map(w => (e.words(self.source).unwrap_or(e.key), w))
  })
}

///|
/// Whether `text`, drawn in `locale`, is the source language's words (or
/// the key) of a string the catalog has in other words there, and none of
/// the locale's own: drawn untranslated though the locale has it. The words
/// alone cannot tell a name the user typed from the string. Never in the
/// source language.
pub fn Strings::passes_over(
  self : Strings,
  locale : String,
  text : String,
) -> Bool {
  let text = text.trim().to_owned()
  let words = self.translated(locale)
  locale != self.source &&
  words.iter().any(w => w.0 == text) &&
  !words.iter().any(w => w.1 == text)
}

///|
/// The source language's words of a string the catalog has in other words
/// in `locale` that `text`, drawn there, holds as a whole word run inside
/// it, outside every one of the locale's own translated words: a word a
/// view looked up as a `String` (`String(localized:)`, in the process's
/// language) and drew inside a translated sentence. None for a text that is
/// wholly such words (`passes_over`'s, a title's or a prompt's alone), for words that read
/// the same in both, a format's, or none of a letter, and in the source
/// language.
pub fn Strings::passed_over_within(
  self : Strings,
  locale : String,
  text : String,
) -> String? {
  let text = text.trim().to_owned()
  if locale == self.source {
    return None
  }
  let words = self.translated(locale)
  // The locale's own words cut out, the longest first, each a gap.
  let own = words.map(w => w.1).filter(w => w != "" && !w.contains("%"))
  own.sort_by((a, b) => b.length().compare(a.length()))
  let rest = own.fold(init=text, (t, w) => t.replace_all(old=w, new="\u{0}"))
  for w in words {
    let (source, translated) = w
    if source != translated &&
      source != text &&
      !source.contains("%") &&
      source.iter().any(c => c.is_ascii_alphabetic() || !c.is_ascii()) &&
      within(rest, source) {
      return Some(source)
    }
  }
  None
}

///|
/// The source language's words of a sample text that `text`, drawn in
/// `locale`, is or holds between punctuation (a row's texts are read joined
/// by commas), though the sample catalog has other words there, translated
/// or to review: a word a reducer looked up after its scenario was built
/// (`SampleLocale.words`). A name that only starts with the word (`Cirrus
/// uncinus`), and either catalog's own words in the locale, are none of it.
pub fn Strings::sample_passed_over(
  self : Strings,
  locale : String,
  text : String,
) -> String? {
  guard locale != self.source else { None }
  let own = [..self.entries, ..self.samples].filter_map(e => e.words(locale))
  self.samples
  .iter()
  .filter(e => e.translate)
  .filter_map(e => {
    let source = e.words(self.source).unwrap_or(e.key)
    guard e.words(locale) is Some(w) &&
      w != source &&
      source.iter().any(c => letter(c) && !c.is_ascii_digit()) &&
      text.contains(source) else {
      None
    }
    let rest = own
      .filter(w => w.contains(source))
      .fold(init=text, (t, w) => t.replace_all(old=w, new="\u{0}"))
    // Its neighbors are read past the spaces: another word is no end.
    if within(
        rest.replace_all(old=" ", new=""),
        source.replace_all(old=" ", new=""),
      ) {
      Some(source)
    } else {
      None
    }
  })
  .next()
}

///|
/// Whether `c` is a letter or a digit; any character but ASCII's is read as
/// one, but the middle dot and Unicode's general and CJK punctuation.
fn letter(c : Char) -> Bool {
  match c {
    '\u{B7}' | '\u{2000}'..<='\u{206F}' | '\u{3000}'..<='\u{303F}' => false
    _ => !c.is_ascii() || c.is_ascii_alphabetic() || c.is_ascii_digit()
  }
}

///|
/// Whether `text` holds `run` with no letter or digit just before or after
/// it.
fn within(text : String, run : String) -> Bool {
  let parts = text.split(run).map(p => p.to_owned()).collect()
  for i in 1..<parts.length() {
    let before = parts[i - 1].rev_iter().next()
    let after = parts[i].iter().next()
    if !(before is Some(c) && letter(c)) && !(after is Some(c) && letter(c)) {
      return true
    }
  }
  false
}

///|
/// A catalog key's shape: each format specifier (`%@`, `%lld`, `%1$@`) a
/// `\u{1}` and its kind, the conversion that ends it (`@`, `d` for `%lld`
/// and `%i`, `f` for `%.1f`, `%+.1f` and `%lf`); `%*`, of a value of a type the
/// sources do not tell, `\u{1}*`.
fn catalog_shape(key : String) -> String {
  let cs = key.to_array()
  let out = StringBuilder()
  let mut i = 0
  while i < cs.length() {
    if cs[i] == '%' && i + 1 < cs.length() {
      if cs[i + 1] == '%' {
        out.write_string("%%")
        i += 2
        continue
      }
      let mut j = i + 1
      while j < cs.length() &&
            (
              (cs[j] >= '0' && cs[j] <= '9') ||
              cs[j] == '$' ||
              cs[j] == '.' ||
              cs[j] == '+' ||
              cs[j] == '-'
            ) {
        j += 1
      }
      while j < cs.length() && (cs[j] == 'l' || cs[j] == 'h' || cs[j] == 'q') {
        j += 1
      }
      if j < cs.length() &&
        (
          (cs[j] >= 'a' && cs[j] <= 'z') ||
          (cs[j] >= 'A' && cs[j] <= 'Z') ||
          cs[j] == '@' ||
          cs[j] == '*'
        ) {
        out.write_char('\u{1}')
        out.write_char(if cs[j] == 'i' { 'd' } else { cs[j] })
        i = j + 1
        continue
      }
    }
    out.write_char(cs[i])
    i += 1
  }
  out.to_string()
}

///|
/// The calls whose first argument, a literal, is a key.
let keyed_calls : Array[String] = [
  "Text(", "String(localized:", "String(localized: ", "LocalizedStringKey(", "LocalizedStringResource(",
  "Label(", "Button(",
]

///|
/// The calls, as `keyed_calls` writes them, of each function `sources`
/// declare whose first parameter is a `LocalizedStringKey`: `field(` of
/// `func field(_ key: LocalizedStringKey, …)`, `section(title:` of `func
/// section<V>(title: LocalizedStringKey, …)`.
fn key_functions(sources : Array[(String, String)]) -> Array[String] {
  let found = []
  for s in sources {
    let parts = s.1.split("func ").collect()
    for i in 1..<parts.length() {
      // `func` a whole word.
      guard !parts[i - 1].rev_iter().take(1).any(word) else { continue }
      let part = parts[i]
      let name = String::from_iter(part.iter().take_while(word))
      let rest = part[name.length():]
      // Past a generic clause to the parameters.
      guard name != "" && rest.find("(") is Some(open) else { continue }
      let generic = rest[:open].trim()
      guard generic == "" || generic.has_prefix("<") else { continue }
      let first = rest[open + 1:].trim_start(chars=" \t\n")
      guard first.find(":") is Some(colon) else { continue }
      let labels = first[:colon].split(" ").filter(l => l != "").collect()
      let t = typed(first[colon + 1:])
      guard labels is [label, ..] &&
        labels.length() <= 2 &&
        label.iter().all(word) &&
        (t == "LocalizedStringKey" || t == "SwiftUI.LocalizedStringKey") else {
        continue
      }
      let call = if label == "_" { "\{name}(" } else { "\{name}(\{label}:" }
      if !found.contains(call) {
        found.push(call)
      }
    }
  }
  found
}

///|
/// Where the code before `at` in `cs` ends: past its last character not a
/// space, a tab or a line break.
fn code_end(cs : Array[Char], at : Int32) -> Int32 {
  let mut end = at
  while end > 0 &&
        (cs[end - 1] == ' ' || cs[end - 1] == '\n' || cs[end - 1] == '\t') {
    end -= 1
  }
  end
}

///|
/// Whether the literal at `at` in `cs` is the first of a conditional
/// (`c ? "a" : "b"`) whose condition starts where a key of `calls` (see
/// `keyed`) does: read back over the condition to the bracket, label, comma or
/// assignment before it.
fn conditional(cs : Array[Char], at : Int32, calls : Array[String]) -> Bool {
  let q = code_end(cs, at) - 1
  // `??` is no conditional.
  guard q > 0 && cs[q] == '?' && cs[q - 1] != '?' else { return false }
  let n = cs.length()
  // An `=` neither of `==`, `!=`, `<=`, `>=`, nor one's second.
  let assigns = (k : Int32) => {
    cs[k] == '=' &&
    (k == 0 || !"=!<>".contains_char(cs[k - 1])) &&
    (k + 1 == n || cs[k + 1] != '=')
  }
  let mut depth = 0
  let mut k = q - 1
  while k >= 0 {
    let c = cs[k]
    if c == ')' || c == ']' || c == '}' {
      depth += 1
    } else if c == '(' || c == '[' || c == '{' {
      if depth == 0 {
        break
      }
      depth -= 1
    } else if depth == 0 && (c == ',' || c == ';' || c == ':' || assigns(k)) {
      break
    }
    k -= 1
  }
  k >= 0 && keyed(cs, k + 1, calls)
}

///|
/// Whether the code before `at` in `cs` ends in one of `calls` (those of
/// `keyed_calls`, and of the app's functions of a key), the call's name a
/// whole identifier.
fn keyed(cs : Array[Char], at : Int32, calls : Array[String]) -> Bool {
  let end = code_end(cs, at)
  calls
  .iter()
  .any(call => {
    let k = end - call.length() - 1
    guard k + 1 >= 0 && String::from_array(cs[k + 1:end]) == call else { false }
    k < 0 ||
    !(cs[k].is_ascii_alphabetic() || cs[k].is_ascii_digit() || cs[k] == '_')
  })
}

///|
/// Each key the Swift source `text`, at `path`, uses: a one-line literal
/// that is the first argument of one of `calls` (see `keyed`), or either
/// literal of a conditional that is, its escapes read and its interpolations kept as
/// written; its catalog form's specifiers chosen by the declarations of
/// `sources` (each file's `code_of`). Comments, multi-line and raw literals are passed over.
fn used(
  path : String,
  text : String,
  sources : Array[(String, String)],
  calls : Array[String],
) -> Array[Use] {
  let cs = text.to_array()
  let n = cs.length()
  let found = []
  let mut line = 1
  let mut i = 0
  // Where the first literal of the last conditional of two keys ends.
  let mut condition = -1
  // Whether the literal at `k` follows that one's `:`.
  let otherwise = (k : Int32) => {
    let colon = code_end(cs, k) - 1
    colon > 0 && cs[colon] == ':' && code_end(cs, colon) - 1 == condition
  }
  let at = (k : Int32, s : String) => starts(cs, k, s)
  // Passes over what opens with `open` to the `close` after it.
  let skip = (open : String, close : String) => {
    let end = past(cs, i + open.length(), close)
    line += cs[i:end.min(n)].iter().filter(c => c == '\n').count()
    i = end
  }
  while i < n {
    let c = cs[i]
    if c == '\n' {
      line += 1
      i += 1
    } else if at(i, "//") {
      while i < n && cs[i] != '\n' {
        i += 1
      }
    } else if at(i, "/*") {
      skip("/*", "*/")
    } else if at(i, "\"\"\"") {
      skip("\"\"\"", "\"\"\"")
    } else if at(i, "#\"") {
      skip("#\"", "\"#")
    } else if c == '"' {
      let start = i
      let key = StringBuilder()
      let form = StringBuilder()
      // The form, each interpolation of a type the sources do not tell `%*`.
      let shaped = StringBuilder()
      // The closure the literal is in: its parameter and what it maps over.
      let bound = closure_of(cs, start)
      // Where the interpolation being read starts, its value's expression.
      let mut value = i
      let mut depth = 0
      // Whether the literal holds an interpolation.
      let mut formatted = false
      // Each interpolation of a type the sources do not tell.
      let untold = []
      // A character of the literal: the key's, and the form's outside an
      // interpolation, a `%` there doubled, as a format writes it.
      let write = (ch : Char) => {
        key.write_char(ch)
        if depth == 0 {
          let said = if ch == '%' { "%%" } else { ch.to_string() }
          form.write_string(said)
          shaped.write_string(said)
        }
      }
      i += 1
      while i < n && cs[i] != '\n' && (depth > 0 || cs[i] != '"') {
        if cs[i] == '\\' && i + 1 < n {
          let e = cs[i + 1]
          match e {
            '(' => {
              if depth == 0 {
                value = i + 2
              }
              depth += 1
              formatted = true
              key.write_string("\\(")
            }
            'u' => {
              let mut j = i + 3
              let mut v = 0
              while j < n && cs[j] != '}' {
                v = v * 16 + hex(cs[j])
                j += 1
              }
              write(Int32::unsafe_to_char(v))
              i = j - 1
            }
            'n' => write('\n')
            't' => write('\t')
            '0' => write('\u{0}')
            other => write(other)
          }
          i += 2
          continue
        }
        // Outside an interpolation a parenthesis is the literal's text:
        // only the one that closes it ends the interpolation.
        let closes = depth == 1 && cs[i] == ')'
        write(cs[i])
        if depth > 0 && cs[i] == '(' {
          depth += 1
        } else if depth > 0 && cs[i] == ')' {
          depth -= 1
        }
        if closes {
          let expr = String::from_array(cs[value:i])
          match specifier(expr, sources, bound, (cs, start)) {
            Some(s) => {
              form.write_string(s)
              shaped.write_string(s)
            }
            None => {
              form.write_string("%{specifier of \\(\{expr})}")
              shaped.write_string("%*")
              untold.push(expr.trim().to_owned())
            }
          }
        }
        i += 1
      }
      let closed = i < n && cs[i] == '"'
      let first = closed && conditional(cs, start, calls)
      if closed && (first || keyed(cs, start, calls) || otherwise(start)) {
        found.push({
          key: key.to_string(),
          // With no interpolation the key is no format: its `%` is single.
          form: (if formatted { form } else { key }).to_string(),
          shape: catalog_shape(shaped.to_string()),
          untold,
          path,
          line,
        })
      }
      if first {
        condition = i
      }
      i += 1
    } else {
      i += 1
    }
  }
  found
}

///|
/// The format specifier the catalog writes for an interpolation of `value`,
/// an expression, in a literal in the closure `bound` (its parameter and
/// what it maps over, see `closure_of`): the one it names (`specifier:
/// "…"`); `%@` for a `format:`; `%lld` for an integer literal, a `.count` or
/// a name `sources` declare an `Int` (or a `let` of an integer literal);
/// a call of a function `sources` declare, the type it returns (a `Text`,
/// `Text(verbatim: x)`, `%@`); a call of an `Int`'s, `Double`'s, `Float`'s,
/// `CGFloat`'s or `String`'s initializer, that type (`Int(x * 100)`, `%lld`);
/// arithmetic its operands'; `%lf` for a `Double` or `CGFloat`,
/// `%f` for a `Float`; `%@` for a name of any other type. A closure's
/// parameter (`$0`, or the name it binds) is of the type of the elements
/// of what it maps over (`n: Int?` in `n.map { … }`, `xs: [Int]` in
/// `ForEach(xs) { … }`). A name an `if let`, `guard let` or `while let` binds
/// is of its value's unwrapped type (`x = a?.b`, `b: Int?`, an `Int`). A
/// name is of the type its declaration in scope at
/// `scope` (a file's text and the literal's place in it) says, or its
/// value's, before any declaration of the name the sources write (see
/// `in_scope`); of those, where their types have different specifiers, the
/// ones the expression tells (see `told_apart`). None where the sources do
/// not tell its type, or tell two of different specifiers: the app may look
/// up any specifier.
fn specifier(
  value : String,
  sources : Array[(String, String)],
  bound : (String, String)?,
  scope : (Array[Char], Int32),
) -> String? {
  let v = value.trim().to_owned()
  if v.contains("specifier:") && v.split("\"").collect() is [_, s, ..] {
    return Some(s.to_owned())
  }
  if v.contains("format:") {
    return Some("%@")
  }
  // `a ?? b` is of `a`'s type; a `??` inside a call's arguments is the
  // call's (`Text(verbatim: a ?? "")`).
  // `a?.b` is read as `a.b`: the binding that unwraps it takes `b`'s type.
  let v = unwrapped(v)
  if v.has_suffix(".count") || literal(v) == "Int" {
    return Some("%lld")
  }
  // A fold (`xs.reduce(0) { $0 + $1.kg }`, `xs.reduce(into: 0.0) { … }`):
  // its seed's type, which Swift gives its result.
  if seed(v) is Some(s) {
    return agreed([s], sources, bound, scope)
  }
  // A call (`weight(item.kg)`): the type its function returns; a `Text`
  // (`Text(verbatim: x)`) is `%@`, whatever it holds.
  // A number's or a `String`'s initializer (`Int(x * 100)`) is of its
  // type, whatever its arguments.
  match called(v) {
    Some("Text") => return Some("%@")
    // `max(a, b)`, `min(…)`, `abs(…)`: their arguments' one type, a number
    // literal taking it as Swift does.
    Some("max" | "min" | "abs") =>
      return agreed(arguments(v), sources, bound, scope)
    Some(name) if name == "String" || kind(name) is Some("%lld" | "%lf" | "%f") =>
      return kind(name)
    Some(name) => return returned(name, sources).bind(kind)
    None => ()
  }
  // Arithmetic (`item.rounds + 1`): its operands' one specifier, a number
  // literal taking it as Swift does; none where one is not told (one in
  // brackets never is) or two disagree.
  let parts = String::from_iter(
      v.iter().map(c => if "+-*/%".contains_char(c) { '\u{1}' } else { c }),
    )
    .split("\u{1}")
    .map(p => p.trim())
    .filter(p => p != "")
    .collect()
  if parts.length() > 1 {
    return agreed(parts.map(p => p.to_owned()), sources, bound, scope)
  }
  let (v, bound, element) = mapped(v, bound)
  let name = last_part(v)
  guard v.iter().all(c => word(c) || c == '.') && name != "" else {
    return None
  }
  let (cs, at) = scope
  let t = match in_scope(cs, at, v) {
    Some((d, _)) if d.has_prefix(":") => typed(d[1:])
    // A value's type, unless what is taken is its elements'.
    Some((d, k)) =>
      return if element {
        None
      } else {
        value_of(cs, d, k).bind(e => specifier(e, sources, None, (cs, k)))
      }
    None => {
      let all = declared(name, sources)
      return match one(all.map(d => kind_of(d.written, element))) {
        Some(k) => k
        None => {
          let seen = told_apart(all, v, sources, bound, scope)
          one(seen.map(d => kind_of(d.written, element))).unwrap_or(None)
        }
      }
    }
  }
  kind_of(t, element)
}

///|
/// The format specifier of a value of the type written `t`, or of its
/// elements where `element`.
fn kind_of(t : String, element : Bool) -> String? {
  kind(
    if element {
      element_of(t)
    } else if t.has_prefix("[") {
      "[]"
    } else {
      String::from_array(t.iter().take_while(word).collect())
    },
  )
}

///|
/// The one value all of `values` are; none where there is none or two
/// differ.
fn[T : Eq] one(values : Array[T]) -> T? {
  guard values is [first, .. rest] && rest.iter().all(v => v == first) else {
    return None
  }
  Some(first)
}

///|
/// The value the declaration `d`, what follows its name, at `k` in `cs`
/// (see `in_scope`) gives the name; none where it gives none on its line.
fn value_of(cs : Array[Char], d : String, k : Int32) -> String? {
  d
  .split("\n")
  .next()
  .unwrap_or("")
  .strip_prefix("=")
  .map(e => {
    if condition(cs, k) is Some(_) {
      bound_value(e.to_owned())
    } else {
      e.to_owned()
    }
  })
}

///|
/// Those of `all`, the declarations of the last name of `v` (a name, or a
/// member `a.b`), that `v` may name: the members of the type of what it is a
/// member of; for a name alone, those of the type the code at `scope` is in
/// and those that are no type's (a parameter hides a member). All of them
/// where that type is not told or declares none.
fn told_apart(
  all : Array[Declaration],
  v : String,
  sources : Array[(String, String)],
  bound : (String, String)?,
  scope : (Array[Char], Int32),
) -> Array[Declaration] {
  let owner = match v.rev_find(".") {
    Some(dot) => type_of(v[:dot].to_owned(), sources, bound, scope)
    None => type_around(scope)
  }
  guard owner is Some(_) && all.iter().any(d => d.owner == owner) else {
    return all
  }
  all.filter(d => d.owner == owner || (d.owner is None && !v.contains(".")))
}

///|
/// The name of the type of `v`, a name or a member `a.b` in code at `scope`
/// (see `specifier`): `Tally` of `tally` in `let tally: Tally?`, in `let
/// tally = Tally()` and in `ForEach(tallies) { tally in`, and of `Tally`
/// itself. None where the sources do not tell one.
fn type_of(
  v : String,
  sources : Array[(String, String)],
  bound : (String, String)?,
  scope : (Array[Char], Int32),
) -> String? {
  guard v != "" && v.iter().all(c => word(c) || c == '.') else { return None }
  let name = last_part(v)
  if name.iter().take(1).any(c => c.is_ascii_uppercase()) {
    return Some(name)
  }
  if v == "self" {
    return type_around(scope)
  }
  let (v, bound, element) = mapped(v, bound)
  guard v.iter().all(c => word(c) || c == '.') else { return None }
  let (cs, at) = scope
  let written = match in_scope(cs, at, v) {
    Some((d, _)) if d.has_prefix(":") => [typed(d[1:])]
    Some((d, k)) => {
      guard !element && value_of(cs, d, k) is Some(e) else { return None }
      let e = unwrapped(e)
      return match called(e) {
        // A function's call, else an initializer's (`Tally(tens: 1)`).
        Some(f) =>
          match returned(f, sources) {
            None if f.iter().take(1).any(c => c.is_ascii_uppercase()) => Some(f)
            t => t
          }
        None => type_of(e, sources, None, (cs, k))
      }
    }
    None =>
      told_apart(declared(last_part(v), sources), v, sources, bound, scope).map(d => {
          d.written
        },
      )
  }
  let names = written.map(t => {
    if element {
      element_of(t)
    } else {
      last_part(
        String::from_iter(t.iter().take_while(c => word(c) || c == '.')),
      )
    }
  })
  one(names).filter(n => n != "")
}

///|
/// `v` before its `??`, its unwrapping marks dropped (`a?.b!` is `a.b`).
fn unwrapped(v : String) -> String {
  coalesced(v)
  .trim()
  .trim_end(chars="!?")
  .replace_all(old="?.", new=".")
  .to_owned()
}

///|
/// What `v` is in the closure `bound` (see `closure_of`): for its parameter
/// (`$0`, or the name it binds) what it maps over, outside any closure, and
/// that `v` is one of its elements; else `v` as it is.
fn mapped(
  v : String,
  bound : (String, String)?,
) -> (String, (String, String)?, Bool) {
  let parameter = v.has_prefix("$") &&
    v.length() > 1 &&
    v.iter().drop(1).all(c => c.is_ascii_digit())
  match bound {
    Some((name, over)) if parameter || (name != "" && v == name) =>
      (over, None, true)
    _ => (v, bound, false)
  }
}

///|
/// What follows the last `.` of `v`; all of it where it has none.
fn last_part(v : String) -> String {
  match v.rev_find(".") {
    Some(dot) => v[dot + 1:].to_owned()
    None => v
  }
}

///|
/// The type whose body or extension the code at `scope` is in, the
/// innermost; None where it is in none.
fn type_around(scope : (Array[Char], Int32)) -> String? {
  let (cs, at) = scope
  let code = code_of(String::from_array(cs[:at]))
  let mut before = code[:]
  while opening(before, "{", "}") is Some(open) {
    before = before[:open]
    if type_headed(before) is Some(t) {
      return Some(t)
    }
  }
  None
}

///|
/// The type whose declaration or extension `head`, the code before a `{`,
/// ends in the header of (`Tally` of `struct Tally: Sendable`, `extension
/// Khipu.Tally`); None where that `{` opens anything else.
fn type_headed(head : StringView) -> String? {
  let line = head
    .rev_iter()
    .take_while(c => !"{};".contains_char(c))
    .collect()
    .rev()
  let words = String::from_array(
      line.map(c => if word(c) || c == '.' { c } else { ' ' }),
    )
    .split(" ")
    .filter(w => w != "")
    .map(w => w.to_owned())
    .collect()
  for i = words.length() - 2; i >= 0; i = i - 1 {
    if words[i]
      is ("struct" | "class" | "enum" | "actor" | "extension" | "protocol") {
      // `class func`, `class var`: a member's.
      return if words[i + 1] is ("func" | "var" | "let" | "subscript") {
        None
      } else {
        Some(last_part(words[i + 1]))
      }
    }
  }
  None
}

///|
/// The one specifier of `values` (arithmetic's operands, `max`'s
/// arguments), a number literal taking it as Swift does; none where one is
/// not told or two disagree.
fn agreed(
  values : Array[String],
  sources : Array[(String, String)],
  bound : (String, String)?,
  scope : (Array[Char], Int32),
) -> String? {
  let mut kind = None
  let mut fraction = false
  for p in values {
    match literal(p) {
      "Int" => ()
      "Double" => fraction = true
      _ => {
        let k = specifier(p, sources, bound, scope)
        guard k is Some(_) && (kind is None || kind == k) else { return None }
        kind = k
      }
    }
  }
  match kind {
    None => Some(if fraction { "%lf" } else { "%lld" })
    Some("%lld") if fraction => None
    k => k
  }
}

///|
/// The seed of the fold `v` is, where it is one: a `reduce` its last call,
/// at no bracket's depth, followed by nothing or its trailing closure
/// (`xs.filter { … }.reduce(0) { $0 + $1 }` the seed `0`, `reduce(0, +)`
/// too, `reduce(into: 0) { … }` too); its closure may run past the line.
fn seed(v : String) -> String? {
  let cs = v.to_array()
  let call = ".reduce(".to_array()
  let mut depth = 0
  let mut found = None
  for k in 0..<cs.length() {
    let c = cs[k]
    if depth == 0 &&
      c == '.' &&
      k + call.length() <= cs.length() &&
      cs[k:k + call.length()] == call[:] {
      found = Some(k + call.length() - 1)
    }
    if c == '(' || c == '[' || c == '{' {
      depth += 1
    } else if c == ')' || c == ']' || c == '}' {
      depth -= 1
    }
  }
  guard found is Some(open) else { return None }
  let close = closing(cs, open)
  guard close < cs.length() else { return None }
  let rest = String::from_array(cs[close + 1:]).trim().to_owned()
  // Its trailing closure, whole or cut at the line's end.
  guard rest == "" ||
    (rest.has_prefix("{") && (rest.has_suffix("}") || !rest.contains("}"))) else {
    return None
  }
  guard split(String::from_array(cs[open + 1:close])) is [first, ..] else {
    return None
  }
  Some(first.strip_prefix("into:").unwrap_or(first).trim().to_owned())
}

///|
/// The arguments of the call `v` (see `called`), each trimmed.
fn arguments(v : String) -> Array[String] {
  let cs = v.to_array()
  guard cs.search('(') is Some(open) else { return [] }
  split(String::from_array(cs[open + 1:cs.length() - 1]))
}

///|
/// `args`, a call's arguments, split at their commas outside brackets and
/// string literals, each trimmed.
fn split(args : String) -> Array[String] {
  let found = []
  let mut rest = args
  while rest.trim() != "" {
    let a = up_to(rest, (a, k) => a[k] == ',')
    found.push(a.trim().to_owned())
    rest = String::from_array(
      rest.to_array()[(a.length() + 1).min(rest.length()):],
    )
  }
  found
}

///|
/// The value a condition's `let` binds, from the text after its `=`: up to
/// where the condition ends (`a.b` of `a.b { … }`, `a.b else { … }`,
/// `a.b, flag {`).
fn bound_value(e : String) -> String {
  up_to(e, (cs, k) => {
    "{,".contains_char(cs[k]) ||
    (
      (k == 0 || !word(cs[k - 1])) &&
      String::from_array(cs[k:(k + 4).min(cs.length())]) == "else" &&
      !cs[k + 4:].iter().take(1).any(word)
    )
  })
}

///|
/// The format specifier of a value of the type named `t`: `%lld` an
/// integer, `%lf` a `Double` or `CGFloat`, `%f` a `Float`, `%@` any other;
/// none for no name.
fn kind(t : String) -> String? {
  match t {
    "" => None
    "Int" | "Int8" | "Int16" | "Int32" | "Int64" => Some("%lld")
    "Double" | "CGFloat" => Some("%lf")
    "Float" => Some("%f")
    _ => Some("%@")
  }
}

///|
/// The left side of `v`'s first `??` outside brackets and string literals;
/// all of `v` where it has none.
fn coalesced(v : String) -> String {
  up_to(v, (cs, k) => cs[k] == '?' && k + 1 < cs.length() && cs[k + 1] == '?')
}

///|
/// `v` up to the first place `k` outside brackets and string literals where
/// `at(cs, k)` holds, `cs` its characters; all of `v` where none does.
fn up_to(v : String, at : (Array[Char], Int32) -> Bool) -> String {
  let cs = v.to_array()
  let mut depth = 0
  let mut quoted = false
  let mut k = 0
  while k < cs.length() {
    let c = cs[k]
    if quoted && c == '\\' {
      k += 1
    } else if c == '"' {
      quoted = !quoted
    } else if quoted {
      ()
    } else if depth == 0 && at(cs, k) {
      return String::from_array(cs[:k])
    } else if c == '(' || c == '[' || c == '{' {
      depth += 1
    } else if c == ')' || c == ']' || c == '}' {
      depth -= 1
    }
    k += 1
  }
  v
}

///|
/// The name of the function `v` calls, where `v` is one whole call
/// (`weight(item.kg)`, `abs(d)`, `model.weight(x)` the name `weight`): its
/// arguments' brackets close at its end. None for any other expression.
fn called(v : String) -> String? {
  let cs = v.to_array()
  guard cs.search('(') is Some(open) &&
    open > 0 &&
    closing(cs, open) == cs.length() - 1 else {
    return None
  }
  let callee = String::from_array(cs[:open])
  guard callee.iter().all(c => word(c) || c == '.') &&
    callee.split(".").collect().last() is Some(name) &&
    name != "" &&
    !name.iter().take(1).any(c => c.is_ascii_digit()) else {
    return None
  }
  Some(name.to_owned())
}

///|
/// Where the `)` that closes the `(` at `open` in `cs` is; `cs`'s length
/// where none does.
fn closing(cs : Array[Char], open : Int32) -> Int32 {
  let mut depth = 0
  for k in open..<cs.length() {
    if cs[k] == '(' {
      depth += 1
    } else if cs[k] == ')' {
      depth -= 1
      if depth == 0 {
        return k
      }
    }
  }
  cs.length()
}

///|
/// The type the sources' `func name(…) -> Type` returns, its name
/// (`Text`, `Int`, `String`): none where the sources declare no such
/// function, it returns none or an opaque type (`some View`), or two of its
/// declarations disagree.
fn returned(name : String, sources : Array[(String, String)]) -> String? {
  let head = "func \{name}".to_array()
  let mut found = None
  for s in sources {
    let cs = s.1.to_array()
    let n = cs.length()
    for k in 0..<n {
      guard k + head.length() < n &&
        (k == 0 || !word(cs[k - 1])) &&
        cs[k:k + head.length()] == head[:] else {
        continue
      }
      // Past its generic parameters, to its parameters' brackets.
      let mut j = k + head.length()
      if cs[j] == '<' {
        while j < n && cs[j] != '>' {
          j += 1
        }
        j += 1
      }
      guard j < n && cs[j] == '(' else { continue }
      let j = closing(cs, j)
      let mut after = String::from_array(cs[(j + 1).min(n):(j + 120).min(n)]).trim_start(
        chars=" ",
      )
      for effect in ["async", "throws"] {
        after = after
          .strip_prefix(effect)
          .unwrap_or(after)
          .trim_start(chars=" ")
      }
      guard after.strip_prefix("->") is Some(r) else { return None }
      let r = r.trim_start(chars=" ")
      guard !r.has_prefix("some ") && !r.has_prefix("any ") else { return None }
      let t = String::from_array(r.iter().take_while(word).collect())
      guard t != "" && (found is None || found == Some(t)) else { return None }
      found = Some(t)
    }
  }
  found
}

///|
/// The declaration of the name `name` in scope at `at` in `cs`, what
/// follows the name (`: Int = …`, `= xs.count`), and where it is: the
/// nearest `let` or `var` of it before `at` in a block that holds `at` (a
/// local of the enclosing function or computed property first, then a member
/// of the enclosing type); an `if let` or `while let` only where `at` is in
/// its body. None where no such declaration is in the file.
fn in_scope(cs : Array[Char], at : Int32, name : String) -> (String, Int32)? {
  let mut depth = 0
  // Whether the first `{` after the place read is one whose block holds `at`.
  let mut opens_scope = false
  for k = at - 1; k >= 0; k = k - 1 {
    if cs[k] == '}' {
      depth += 1
    } else if cs[k] == '{' {
      opens_scope = depth == 0
      depth = if depth > 0 { depth - 1 } else { 0 }
    } else if depth == 0 &&
      (cs[k] == 'l' || cs[k] == 'v') &&
      (k == 0 || !word(cs[k - 1])) {
      let ahead = String::from_array(cs[k:(k + 200).min(cs.length())])
      let rest = ahead[ahead.length().min(4):].trim_start(chars=" ")
      // An `if let` or `while let` binds in its body only; a `guard let`
      // in the rest of the block, as a `let` does.
      let conditional = match condition(cs, k) {
        Some("guard") | None => false
        Some(_) => true
      }
      if (ahead.has_prefix("let ") || ahead.has_prefix("var ")) &&
        rest.has_prefix(name) &&
        !rest.iter().drop(name.length()).take(1).any(word) &&
        (!conditional || opens_scope) {
        return Some((rest[name.length():].trim_start(chars=" ").to_owned(), k))
      }
    }
  }
  None
}

///|
/// The condition the `let` or `var` at `k` in `cs` binds in, by the code
/// just before it: `if`, `while`, `guard`, or `,` for one after another
/// condition; None for a plain declaration.
fn condition(cs : Array[Char], k : Int32) -> String? {
  let before = " " +
    String::from_array(cs[(k - 64).max(0):k]).trim_end().to_owned()
  [",", "if", "while", "guard"]
  .iter()
  .find_first(w => before.has_suffix(if w == "," { w } else { " " + w }))
}

///|
/// Whether `c` may be in a Swift name.
fn word(c : Char) -> Bool {
  c.is_ascii_alphabetic() || c.is_ascii_digit() || c == '_'
}

///|
/// One declaration of a name: its type as written (`Int?`, `[Double]`), or
/// that of the number literal it is (`let n = 108`, `Int`), and the type it
/// is a member of; none for a parameter, a local or a global.
priv struct Declaration {
  written : String
  owner : String?
}

///|
/// Each declaration of `name` in the sources, in their order: each `name:
/// Type`, `name` a whole name and no argument's label (see
/// `labels_argument`), and each `let` or `var` of it that is a number
/// literal.
fn declared(
  name : String,
  sources : Array[(String, String)],
) -> Array[Declaration] {
  let found = []
  for s in sources {
    let mut before = ""
    // Where `part` starts.
    let mut at = 0
    for part in s.1.split(name) {
      let whole = before != "" &&
        !before.rev_iter().take(1).any(c => word(c) || c == '.')
      if whole {
        let head = s.1[:at - name.length()]
        // Whole: `part` ends where the name is next in a type (`n: Int`).
        let after = s.1[at:]
        let t = typed(after.strip_prefix(": ").unwrap_or(""))
        let written = if t != "" && !labels_argument(head) {
          t
        } else if (before.has_suffix("let ") || before.has_suffix("var ")) &&
          after.trim_start(chars=" ").strip_prefix("=") is Some(value) {
          let line = value.iter().take_while(c => !";\n".contains_char(c))
          literal(String::from_iter(line).trim())
        } else {
          ""
        }
        if written != "" {
          let owner = match opening(head, "([{", ")]}") {
            Some(open) if head[open:].has_prefix("{") =>
              type_headed(head[:open])
            _ => None
          }
          found.push({ written, owner, })
        }
      }
      before = part.to_owned()
      at += part.length() + name.length()
    }
  }
  found
}

///|
/// Whether a name written after `before`, with a `:` after it, labels an
/// argument of a call (`Cloth(fingers: 4)`, `grid[row: 1]`) or a
/// dictionary's key: the bracket it is in follows what is called, and is not
/// the parameters of a `func`, an `init` or a `subscript`, nor the values of
/// an enum's `case`. `before` is code (see `code_of`).
fn labels_argument(before : StringView) -> Bool {
  guard !before.has_suffix("let ") && !before.has_suffix("var ") else {
    return false
  }
  guard opening(before, "([{", ")]}") is Some(open) else { return false }
  guard before[open:].has_prefix("(") else {
    return before[open:].has_prefix("[")
  }
  let head = before[:open]
  // Past a generic clause, and an `init?`'s mark.
  let callee = bracketed(head.trim_end(), "<", ">")
  let (name, prior) = last_name(callee.trim_end(chars=" \n\t?!"))
  if ends_in_word(prior, "func") || name == "init" || name == "subscript" {
    return false
  }
  // A space before the bracket calls nothing (`return (`, `-> (`).
  guard name != "" && !head.has_suffix(" ") && !head.has_suffix("\n") else {
    return head.has_suffix(")") || head.has_suffix("]")
  }
  // `case a, b(x: Int), c(days: Int)`: back over the cases before it.
  let mut prior = prior
  while prior.strip_suffix(",") is Some(list) {
    let (name, rest) = last_name(bracketed(list.trim_end(), "(", ")"))
    guard name != "" else { break }
    prior = rest
  }
  !ends_in_word(prior, "case")
}

///|
/// Where the bracket still open at the end of `before` is, one of `opens`,
/// each closed by one of `closes`; None where none is open.
fn opening(before : StringView, opens : String, closes : String) -> Int32? {
  let mut depth = 0
  let mut at = before.length()
  for c in before.rev_iter() {
    at -= c.utf16_len()
    if closes.contains_char(c) {
      depth += 1
    } else if opens.contains_char(c) {
      if depth == 0 {
        return Some(at)
      }
      depth -= 1
    }
  }
  None
}

///|
/// `code` before the bracket, `open` closed by `close`, it ends in; all of
/// it where it ends in none.
fn bracketed(code : StringView, open : String, close : String) -> StringView {
  match code.strip_suffix(close) {
    Some(inner) =>
      match opening(inner, open, close) {
        Some(k) => inner[:k]
        None => code
      }
    None => code
  }
}

///|
/// The run `code` ends in of characters neither space, bracket, comma nor
/// colon (a name, a member `a.b`, an operator), and the code before it, its
/// trailing space dropped.
fn last_name(code : StringView) -> (StringView, StringView) {
  let mut at = code.length()
  for c in code.rev_iter() {
    guard !" \n\t(){}[],;:".contains_char(c) else { break }
    at -= c.utf16_len()
  }
  (code[at:], code[:at].trim_end())
}

///|
/// Whether `code` ends in `keyword`, a whole word.
fn ends_in_word(code : StringView, keyword : String) -> Bool {
  code.strip_suffix(keyword) is Some(rest) && !rest.rev_iter().take(1).any(word)
}

///|
/// The Swift `text`'s code: each character of a comment or a string
/// literal, its interpolations' too, a space, so that neither a bracket nor a
/// name there is read as code; its line breaks kept.
fn code_of(text : String) -> String {
  let cs = text.to_array()
  let n = cs.length()
  let code = StringBuilder()
  let mut i = 0
  while i < n {
    let end = if starts(cs, i, "//") {
      past(cs, i, "\n")
    } else if starts(cs, i, "/*") {
      past(cs, i + 2, "*/")
    } else if starts(cs, i, "#\"") {
      past(cs, i + 2, "\"#")
    } else if cs[i] == '"' {
      literal_end(cs, i)
    } else {
      code.write_char(cs[i])
      i += 1
      continue
    }
    while i < end {
      code.write_char(if cs[i] == '\n' { '\n' } else { ' ' })
      i += 1
    }
  }
  code.to_string()
}

///|
/// Whether `cs` holds `s` at `k`.
fn starts(cs : Array[Char], k : Int32, s : String) -> Bool {
  k + s.length() <= cs.length() && String::from_array(cs[k:k + s.length()]) == s
}

///|
/// Just past the first `close` in `cs` from `k` on; `cs`'s length where none
/// is.
fn past(cs : Array[Char], k : Int32, close : String) -> Int32 {
  for j in k..<cs.length() {
    if starts(cs, j, close) {
      return j + close.length()
    }
  }
  cs.length()
}

///|
/// Just past the string literal that opens at `open` in `cs`, the literals
/// in its interpolations passed over whole; a one-line literal ends with its
/// line at the latest.
fn literal_end(cs : Array[Char], open : Int32) -> Int32 {
  let quote = if starts(cs, open, "\"\"\"") { "\"\"\"" } else { "\"" }
  let mut k = open + quote.length()
  // How many brackets the interpolation at `k` is in, 0 outside one.
  let mut depth = 0
  while k < cs.length() {
    if cs[k] == '\n' && quote == "\"" {
      return k
    } else if depth == 0 && starts(cs, k, quote) {
      return k + quote.length()
    } else if depth > 0 && cs[k] == '"' {
      k = literal_end(cs, k)
      continue
    } else if cs[k] == '\\' {
      if depth == 0 && starts(cs, k, "\\(") {
        depth = 1
      }
      k += 1
    } else if depth > 0 && cs[k] == '(' {
      depth += 1
    } else if depth > 0 && cs[k] == ')' {
      depth -= 1
    }
    k += 1
  }
  cs.length()
}

///|
/// The type of the number literal `v`: `Int` of `108` (`1_000` too),
/// `Double` of `0.5`; empty where it is none.
fn literal(v : StringView) -> String {
  let digits = (d : StringView) => {
    d != "" && d.iter().all(c => c.is_ascii_digit() || c == '_')
  }
  match v.split(".").collect() {
    [i] if digits(i) => "Int"
    [i, f] if digits(i) && digits(f) => "Double"
    _ => ""
  }
}

///|
/// The type written at the start of `s`, the text after a name's `:`.
fn typed(s : StringView) -> String {
  let t = s.iter().take_while(c => !"=,){;\n".contains_char(c))
  String::from_iter(t).trim().to_owned()
}

///|
/// The type of the elements of a value of the type `t`, as a closure that
/// maps over it takes them: of an optional, the wrapped type; of an array,
/// its element's. Empty for a dictionary's.
fn element_of(t : String) -> String {
  let t = t.trim_end(chars="?!").to_owned()
  let inner = match t.strip_prefix("[").bind(r => r.strip_suffix("]")) {
    Some(r) => r.to_owned()
    None => t
  }
  if inner.contains(":") || inner.contains(",") {
    return ""
  }
  String::from_array(inner.trim().iter().take_while(word).collect())
}

///|
/// The closure the literal at `at` in `cs` is in, where it maps over a
/// value: the name its parameter binds (`x` of `{ x in`, empty for `$0`)
/// and the value, a name (`n` of `n.map {`, `xs` of `ForEach(xs) {`). None
/// where the literal is in no closure, or in one over no such value.
fn closure_of(cs : Array[Char], at : Int32) -> (String, String)? {
  let mut depth = 0
  let mut k = at - 1
  while k >= 0 {
    let c = cs[k]
    if c == ')' || c == ']' || c == '}' {
      depth += 1
    } else if c == '(' || c == '[' || c == '{' {
      if depth == 0 && c == '{' {
        break
      }
      if depth > 0 {
        depth -= 1
      }
    }
    k -= 1
  }
  guard k >= 0 else { return None }
  // The name it binds.
  let after = String::from_array(
    cs[k + 1:if k + 64 < cs.length() { k + 64 } else { cs.length() }],
  )
  let after = after.trim_start(chars=" \t")
  let name = String::from_iter(after.iter().take_while(word))
  let rest = after[name.length():].trim_start(chars=" ")
  let binds = rest.has_prefix("in") && !rest.iter().drop(2).take(1).any(word)
  let name = if binds { name } else { "" }
  // What it maps over.
  let end = code_end(cs, k)
  let chain = (e : Int32) => {
    let mut b = e
    while b > 0 && (word(cs[b - 1]) || cs[b - 1] == '.') {
      b -= 1
    }
    String::from_array(cs[b:e]).trim_start(chars=".").to_owned()
  }
  let before = chain(end)
  for call in [".map", ".compactMap", ".flatMap", ".forEach"] {
    if before.strip_suffix(call) is Some(over) && over != "" {
      return Some((name, over.to_owned()))
    }
  }
  // `ForEach(xs) {`, `ForEach(xs, id: \.self) {`.
  guard end > 0 && cs[end - 1] == ')' else { return None }
  let mut open = end - 1
  let mut d = 0
  while open >= 0 {
    if cs[open] == ')' {
      d += 1
    } else if cs[open] == '(' {
      d -= 1
      if d == 0 {
        break
      }
    }
    open -= 1
  }
  guard open > 0 && chain(open) == "ForEach" else { return None }
  let args = String::from_array(cs[open + 1:end - 1])
  match args.split(",").next() {
    Some(first) => Some((name, first.trim().to_owned()))
    None => None
  }
}

///|
/// The value of the hexadecimal digit `c`, 0 for any other.
fn hex(c : Char) -> Int32 {
  if c >= '0' && c <= '9' {
    c.to_int() - '0'.to_int()
  } else if c >= 'a' && c <= 'f' {
    c.to_int() - 'a'.to_int() + 10
  } else if c >= 'A' && c <= 'F' {
    c.to_int() - 'A'.to_int() + 10
  } else {
    0
  }
}

///|
/// The sentences of the starter's string catalog, its source's words and
/// each locale's: the words of its to-do list's states (what failed, what to
/// add first, what to select), which an app of another subject rewrites
/// (`starter_words`). A sentence ends in a full stop, a question or
/// exclamation mark or an ellipsis; a label (`Undo`, `Try Again`) is none.
pub fn starter_sentences() -> Array[String] {
  let (_, entries) = read_catalog(Some(template(strings_path(template_name))))
  entries
  .filter(e => {
    e.key
    .rev_iter()
    .next()
    .map_or(false, c => "。！？.!?…".contains_char(c))
  })
  .map(e => [e.key, ..e.localizations.filter_map(l => l.words)])
  .flatten()
}
