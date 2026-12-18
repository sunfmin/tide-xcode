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
/// One locale's string of a catalog entry: its state, and its words when
/// it has a string unit.
priv struct Localization {
  locale : String
  state : String
  words : String?
}

///|
/// One entry of a string catalog: its key, whether it is to be translated,
/// and its string in each locale it has one in.
priv struct Entry {
  key : String
  translate : Bool
  localizations : Array[Localization]
}

///|
/// The catalog's entry `e` of `key`. A locale's state is its string unit's
/// (`translated`, `needs_review`, `new`); a string with plural or device
/// variations keeps its states in them, and is translated once the locale
/// has it.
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
        { locale: kv.0, state, words, }
      })
    _ => []
  }
  { key, translate: !(e.get("shouldTranslate") is Some(False)), localizations, }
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
  /// literal with each interpolation its format specifier.
  key : String
  /// `missing`: the catalog has no entry for it; `untranslated`: none in
  /// this locale; else the catalog's state for it (`needs_review`, `new`).
  state : String
  /// Every use, `<path>:<line>`, the path the project's.
  at : Array[String]
}

///|
/// One key a source uses: as the source writes it, its shape (each
/// interpolation a `\u{1}`), the catalog's form of it (each interpolation
/// its format specifier), where.
priv struct Use {
  key : String
  shape : String
  form : String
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
/// or `LocalizedStringResource(…)`, `Label(…)` or `Button(…)`, as one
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
  let uses = []
  for s in sources {
    uses.append(used(s.0, s.1, sources))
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
/// each interpolation a format specifier.
fn Strings::entry(self : Strings, u : Use) -> Entry? {
  match self.entries.iter().find_first(e => e.key == u.key) {
    Some(e) => Some(e)
    None if u.shape == u.key => None
    None => self.entries.iter().find_first(e => catalog_shape(e.key) == u.shape)
  }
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
  let words = self.entries.filter_map(e => {
    guard e.translate && e.state(locale) == "translated" else { None }
    e.words(locale).map(w => (e.words(self.source).unwrap_or(e.key), w))
  })
  locale != self.source &&
  words.iter().any(w => w.0 == text) &&
  !words.iter().any(w => w.1 == text)
}

///|
/// A catalog key's shape: each format specifier (`%@`, `%lld`, `%1$@`) a
/// `\u{1}`.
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
      while j < cs.length() && ((cs[j] >= '0' && cs[j] <= '9') || cs[j] == '$') {
        j += 1
      }
      while j < cs.length() && (cs[j] == 'l' || cs[j] == 'h' || cs[j] == 'q') {
        j += 1
      }
      if j < cs.length() &&
        (
          (cs[j] >= 'a' && cs[j] <= 'z') ||
          (cs[j] >= 'A' && cs[j] <= 'Z') ||
          cs[j] == '@'
        ) {
        out.write_char('\u{1}')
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
/// (`c ? "a" : "b"`) whose condition starts where a key of `keyed_calls`
/// does: read back over the condition to the bracket, label, comma or
/// assignment before it.
fn conditional(cs : Array[Char], at : Int32) -> Bool {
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
  k >= 0 && keyed(cs, k + 1)
}

///|
/// Whether the code before `at` in `cs` ends in one of `keyed_calls`, the
/// call's name a whole identifier.
fn keyed(cs : Array[Char], at : Int32) -> Bool {
  let end = code_end(cs, at)
  let start = if end > 40 { end - 40 } else { 0 }
  let before = String::from_array(cs[start:end])
  keyed_calls
  .iter()
  .any(call => {
    guard before.has_suffix(call) else { false }
    let k = end - call.length() - 1
    k < 0 ||
    !(cs[k].is_ascii_alphabetic() || cs[k].is_ascii_digit() || cs[k] == '_')
  })
}

///|
/// Each key the Swift source `text`, at `path`, uses: a one-line literal
/// that is the first argument of a keyed call, or either literal of a
/// conditional that is, its escapes read and its interpolations kept as
/// written; its catalog form's specifiers chosen by the declarations of
/// `sources`. Comments, multi-line and raw literals are passed over.
fn used(
  path : String,
  text : String,
  sources : Array[(String, String)],
) -> Array[Use] {
  let cs = text.to_array()
  let n = cs.length()
  let found = []
  let mut line = 1
  let mut i = 0
  // Where the `:` of a conditional whose first literal was a key is.
  let mut otherwise = -1
  let at = (k : Int32, s : String) => {
    k + s.length() <= n && String::from_array(cs[k:k + s.length()]) == s
  }
  // Passes over what opens with `open` to the `close` after it.
  let skip = (open : String, close : String) => {
    i += open.length()
    while i < n && !at(i, close) {
      if cs[i] == '\n' {
        line += 1
      }
      i += 1
    }
    i += close.length()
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
      let shape = StringBuilder()
      let form = StringBuilder()
      // The interpolation being read, its value's expression.
      let value = StringBuilder()
      let mut depth = 0
      i += 1
      while i < n && cs[i] != '\n' && (depth > 0 || cs[i] != '"') {
        if cs[i] == '\\' && i + 1 < n {
          let e = cs[i + 1]
          match e {
            '(' => {
              if depth == 0 {
                shape.write_char('\u{1}')
                value.reset()
              } else {
                value.write_string("\\(")
              }
              depth += 1
              key.write_string("\\(")
            }
            'u' => {
              let mut j = i + 3
              let mut v = 0
              while j < n && cs[j] != '}' {
                v = v * 16 + hex(cs[j])
                j += 1
              }
              key.write_char(Int32::unsafe_to_char(v))
              if depth == 0 {
                shape.write_char(Int32::unsafe_to_char(v))
                form.write_char(Int32::unsafe_to_char(v))
              }
              i = j - 1
            }
            e => {
              let read = match e {
                'n' => '\n'
                't' => '\t'
                '0' => '\u{0}'
                other => other
              }
              key.write_char(read)
              if depth == 0 {
                shape.write_char(read)
                form.write_char(read)
              } else {
                value.write_char('\\')
                value.write_char(e)
              }
            }
          }
          i += 2
          continue
        }
        if depth == 0 {
          shape.write_char(cs[i])
          form.write_char(cs[i])
        } else if cs[i] == '(' {
          depth += 1
        } else if cs[i] == ')' {
          depth -= 1
        }
        if depth == 0 && cs[i] == ')' {
          form.write_string(specifier(value.to_string(), sources))
        } else if depth > 0 {
          value.write_char(cs[i])
        }
        key.write_char(cs[i])
        i += 1
      }
      let first = i < n && cs[i] == '"' && conditional(cs, start)
      if i < n &&
        cs[i] == '"' &&
        (first || keyed(cs, start) || code_end(cs, start) - 1 == otherwise) {
        found.push({
          key: key.to_string(),
          shape: shape.to_string(),
          form: form.to_string(),
          path,
          line,
        })
      }
      i += 1
      if first {
        let mut j = i
        while j < n && (cs[j] == ' ' || cs[j] == '\n' || cs[j] == '\t') {
          j += 1
        }
        otherwise = if j < n && cs[j] == ':' { j } else { -1 }
      }
    } else {
      i += 1
    }
  }
  found
}

///|
/// The format specifier the catalog writes for an interpolation of `value`,
/// an expression: the one it names (`specifier:`); `%lld` for an integer
/// (a literal, a `.count`, a name `sources` declare an `Int`); `%llu` for
/// an unsigned one; `%lf` for a `Double` or `CGFloat`, `%f` for a `Float`;
/// else `%@`, as for a `String`, a `format:` or a value of any other type.
fn specifier(value : String, sources : Array[(String, String)]) -> String {
  let cs = value.trim().to_owned().to_array()
  let v = String::from_array(cs)
  if v.find("specifier:") is Some(k) {
    let rest = v.to_array()[k:].to_owned()
    let open = rest.search('"')
    if open is Some(o) {
      let tail = rest[o + 1:].to_owned()
      if tail.search('"') is Some(c) {
        return String::from_array(tail[:c])
      }
    }
  }
  if v.contains(",") {
    return "%@"
  }
  let digits = (s : Array[Char]) => {
    !s.is_empty() && s.iter().all(c => c.is_ascii_digit() || c == '_')
  }
  if digits(cs) {
    return "%lld"
  }
  if cs.search('.') is Some(d) &&
    digits(cs[:d].to_owned()) &&
    digits(cs[d + 1:].to_owned()) {
    return "%lf"
  }
  if v.has_suffix(".count") {
    return "%lld"
  }
  // The last name of `a.b.c`, past a `!` or `?`.
  let mut end = cs.length()
  while end > 0 && (cs[end - 1] == '!' || cs[end - 1] == '?') {
    end -= 1
  }
  let mut start = end
  while start > 0 &&
        (
          cs[start - 1].is_ascii_alphabetic() ||
          cs[start - 1].is_ascii_digit() ||
          cs[start - 1] == '_'
        ) {
    start -= 1
  }
  guard start < end && (start == 0 || cs[start - 1] == '.') else { return "%@" }
  let name = String::from_array(cs[start:end])
  match declared(name, sources) {
    Some("Int" | "Int8" | "Int16" | "Int32" | "Int64") => "%lld"
    Some("UInt" | "UInt8" | "UInt16" | "UInt32" | "UInt64") => "%llu"
    Some("Double" | "CGFloat" | "TimeInterval") => "%lf"
    Some("Float") => "%f"
    _ => "%@"
  }
}

///|
/// The type the first declaration of `name` in `sources` writes
/// (`name: Type`), or its value's when it is a number (`name = 3` an `Int`,
/// `name = 1.5` a `Double`); none where no source declares it.
fn declared(name : String, sources : Array[(String, String)]) -> String? {
  let word = (c : Char) => {
    c.is_ascii_alphabetic() || c.is_ascii_digit() || c == '_'
  }
  for s in sources {
    let cs = s.1.to_array()
    let n = cs.length()
    let m = name.length()
    let names = name.to_array()
    for k in 0..<(n - m + 1) {
      if (k > 0 && (word(cs[k - 1]) || cs[k - 1] == '.')) ||
        (k + m < n && word(cs[k + m])) ||
        cs[k:k + m].to_owned() != names {
        continue
      }
      let mut j = k + m
      while j < n && cs[j] == ' ' {
        j += 1
      }
      guard j < n && (cs[j] == ':' || cs[j] == '=') else { continue }
      let colon = cs[j] == ':'
      j += 1
      if j < n && (cs[j] == ':' || cs[j] == '=') {
        continue
      }
      while j < n && cs[j] == ' ' {
        j += 1
      }
      let mut e = j
      while e < n && (word(cs[e]) || (!colon && cs[e] == '.')) {
        e += 1
      }
      let t = cs[j:e].to_owned()
      if t.is_empty() {
        continue
      }
      if colon && t[0].is_ascii_uppercase() {
        return Some(String::from_array(t))
      }
      if !colon &&
        t.iter().all(c => c.is_ascii_digit() || c == '_' || c == '.') &&
        t[0].is_ascii_digit() {
        return Some(if t.contains('.') { "Double" } else { "Int" })
      }
    }
  }
  None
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
