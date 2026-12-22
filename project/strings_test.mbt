///|
/// A catalog in English, its strings in German as `de` gives them: each
/// `(key, state, words)`, a state of `""` none in German.
fn catalog(de : Array[(String, String, String)]) -> String {
  let strings : Map[String, Json] = Map([])
  for s in de {
    let (key, state, words) = s
    strings[key] = if state == "" {
      Json::empty_object()
    } else {
      {
        "localizations": {
          "de": { "stringUnit": { "state": state, "value": words } },
        },
      }
    }
  }
  let o : Json = {
    "sourceLanguage": "en",
    "version": "1.0",
    "strings": Json::object(strings),
  }
  o.stringify()
}

///|
let screens : String =
  #|import SwiftUI
  #|
  #|struct AddView: View {
  #|    var body: some View {
  #|        Form {
  #|            Text("Name", bundle: .module)
  #|        }
  #|        .navigationTitle(Text("New Item", bundle: .module))
  #|    }
  #|}

///|
test "check: a key one locale leaves untranslated is named with its file and line" {
  let strings = @project.Strings::new(
    catalog=Some(
      catalog([("Name", "translated", "Name"), ("New Item", "", "")]),
    ),
    sources=[("Sources/PantryApp/Screens.swift", screens)],
  )
  assert_eq(strings.missing(["en", "de"]), [
    {
      locale: "de",
      key: "New Item",
      state: "untranslated",
      at: ["Sources/PantryApp/Screens.swift:8"],
    },
  ])
}

///|
test "check: a key missing from the catalog, or to review, is named in each locale; one not to translate, or verbatim, is not" {
  let source =
    #|// Text("A comment")
    #|let a = Text("Missing")
    #|let b = String(localized: "Review me")
    #|let c = Text(verbatim: "Ada")
    #|let d = LocalizedStringKey("Missing")
    #|let e = MyText("Not a key")
    #|let f = Text("Brand")
    #|/* Text("Also a comment") */
    #|let g = Text("Line\nbreak \u{2014} \"quoted\"")
    #|let h = SwiftUI.Text("Missing")
    #|let i = HStack { Text("Missing"); Text("Missing") }
  let strings = @project.Strings::new(
    catalog=Some(
      catalog([
        ("Review me", "needs_review", "Review me"),
        ("Line\nbreak \u{2014} \"quoted\"", "translated", "Zeile"),
      ]).replace(
        old="\"strings\":{",
        new="\"strings\":{\"Brand\":{\"shouldTranslate\":false},",
      ),
    ),
    sources=[("Sources/AApp/A.swift", source)],
  )
  assert_eq(strings.missing(["en", "de"]).map(m => (m.key, m.state, m.at)), [
    (
      "Missing",
      "missing",
      [
        "Sources/AApp/A.swift:2", "Sources/AApp/A.swift:5", "Sources/AApp/A.swift:10",
        "Sources/AApp/A.swift:11",
      ],
    ),
    ("Review me", "needs_review", ["Sources/AApp/A.swift:3"]),
  ])
}

///|
test "check: an interpolation is the catalog's format specifier" {
  let strings = @project.Strings::new(
    catalog=Some(
      catalog([
        ("%lld items", "translated", "%lld Artikel"),
        ("Hello, %@", "", ""),
        ("%1$@ of %2$lld", "translated", "%2$lld von %1$@"),
      ]),
    ),
    sources=[
      (
        "Sources/AApp/A.swift", "Text(\"\\(count) items\", bundle: .module)\nText(\"Hello, \\(name(of: user))\")\nText(\"\\(page) of \\(pages)\")",
      ),
    ],
  )
  assert_eq(strings.missing(["de"]).map(m => (m.key, m.state, m.at)), [
    ("Hello, %@", "untranslated", ["Sources/AApp/A.swift:2"]),
  ])
}

///|
test "check: a new project's sources use no string its catalog lacks" {
  let m = manifest()
  let files = @project.files(m, system())
  let catalog = files
    .iter()
    .find_first(f => f.path == @project.strings_catalog(m))
    .map(f => f.content)
  let sources = files
    .filter(f => {
      f.path.has_prefix(@project.strings_dir(m) + "/") &&
      f.path.has_suffix(".swift")
    })
    .map(f => (f.path, f.content))
  assert_true(sources.length() > 5)
  // The app target writes no words: its bundle has no catalog, so a menu
  // command's would stay English in every locale and go unchecked here.
  for f in files {
    if f.path.has_prefix("App/") && f.path.has_suffix(".swift") {
      assert_false(f.content.contains("Button(\""), msg=f.path)
    }
  }
  let strings = @project.Strings::new(catalog~, sources~)
  assert_eq(strings.missing(Array::from_fixed_array(m.locales)), [])
}

///|
test "evidence: drawn text is lacked in a locale only as its source words, untranslated there" {
  let strings = @project.Strings::new(
    catalog=Some(
      catalog([
        ("New Item", "", ""),
        ("Save", "translated", "Sichern"),
        ("OK", "translated", "OK"),
        ("Draft", "needs_review", "Draft"),
      ]),
    ),
    sources=[("Sources/AApp/A.swift", "Text(\"Not in the catalog\")")],
  )
  assert_true(strings.lacks("de", "New Item"))
  assert_true(strings.lacks("de", "Draft"))
  assert_true(strings.lacks("de", "Not in the catalog"))
  assert_false(strings.lacks("de", "Sichern"))
  assert_false(strings.lacks("de", "OK"))
  assert_false(strings.lacks("de", "Ada Lovelace"))
  assert_false(strings.lacks("en", "New Item"))
}

///|
test "evidence: a locale's string is passed over only as its source words, translated otherwise there" {
  let strings = @project.Strings::new(
    catalog=Some(
      catalog([
        ("New Item", "", ""),
        ("Save", "translated", "Sichern"),
        ("OK", "translated", "OK"),
        ("Draft", "needs_review", "Entwurf"),
        ("Post", "translated", "Mail"),
        ("Mail", "translated", "Senden"),
      ]),
    ),
    sources=[],
  )
  assert_true(strings.passes_over("de", "Save"))
  assert_true(strings.passes_over("de", "Post"))
  // German of one string, English of another: it may be either.
  for text in ["Mail", "OK", "Sichern", "New Item", "Draft", "Ada"] {
    assert_false(strings.passes_over("de", text), msg=text)
  }
  assert_false(strings.passes_over("en", "Save"))
}

///|
let sample_source : String =
  #|import TideScene
  #|
  #|private func words(_ source: String) -> String {
  #|    SampleLocale.words(source, bundle: .module)
  #|}

///|
test "check's samples: each locale's sample words still to write, by key; one the sources write in one language, named" {
  let samples = catalog([
    ("Buy milk", "translated", "Milch kaufen"),
    ("Call Sam", "needs_review", "Call Sam"),
    ("H2O", "", ""),
  ]).replace(old="\"H2O\":{}", new="\"H2O\":{\"shouldTranslate\":false}")
  let looked_up = @project.Strings::new(catalog=None, samples~, sources=[
    ("Sources/PantryApp/Sample.swift", sample_source),
  ])
  assert_eq(looked_up.samples(["en", "de"]), [
    { locale: "de", state: "untranslated", keys: ["Call Sam"], },
  ])
  // An older project's Sample.swift, its words in Swift alone: every locale
  // shows them, which each locale is told once.
  let one = @project.Strings::new(catalog=None, samples~, sources=[
    ("Sources/PantryApp/Sample.swift", "let sample = [\"Buy milk\"]\n"),
  ])
  assert_eq(one.samples(["en", "de", "ja"]), [
    { locale: "de", state: "one_language", keys: [], },
    { locale: "ja", state: "one_language", keys: [], },
  ])
  assert_eq(one.samples(["en"]), [])
}

///|
test "the starter's sentences are its states' words, in each locale it has, and none of its labels" {
  let said = @project.starter_sentences()
  assert_true(
    said.contains(
      "The server didn’t answer. Check your connection and try again.",
    ),
  )
  assert_true(said.contains("Loading your items…"))
  assert_true(said.contains("添加你想完成的第一件事。"))
  for label in ["Undo", "Try Again", "No Items Yet", "Items"] {
    assert_false(said.contains(label))
  }
}

///|
test "check: a missing interpolation is named by its catalog key, each specifier its value's type" {
  let source =
    #|struct Plan: View {
    #|    let days: Int
    #|    var weight: Double
    #|    var name: String?
    #|    var body: some View {
    #|        Text("\(days) days to harvest", bundle: .module)
    #|        Text("\(name ?? "") weighs \(weight, specifier: "%.1f") kg")
    #|        Text("\(items.count) left, \(weight)", bundle: .module)
    #|        Text("Picked \(Date.now, format: .dateTime)")
    #|        Text("\(1) more")
    #|    }
    #|}
  let strings = @project.Strings::new(catalog=Some(catalog([])), sources=[
    ("Sources/AApp/Plan.swift", source),
  ])
  assert_eq(strings.missing(["de"]).map(m => (m.key, m.state, m.at)), [
    ("%lld days to harvest", "missing", ["Sources/AApp/Plan.swift:6"]),
    ("%@ weighs %.1f kg", "missing", ["Sources/AApp/Plan.swift:7"]),
    ("%lld left, %lf", "missing", ["Sources/AApp/Plan.swift:8"]),
    ("Picked %@", "missing", ["Sources/AApp/Plan.swift:9"]),
    ("%lld more", "missing", ["Sources/AApp/Plan.swift:10"]),
  ])
}

///|
test "check: both literals of a conditional are keys, in Text, Label, Button and String(localized:)" {
  let source =
    #|Text(item.done ? "Mark as Not Harvested" : "Mark as Harvested", bundle: .module)
    #|Label(open(of: item) ? "Close" : "Open", systemImage: "door")
    #|Button(isOn
    #|    ? "Stop"
    #|    : "Start") {}
    #|let s = String(localized: a == b ? "Same" : "Different")
    #|let t = name ?? "Untitled"
    #|let u = flag ? "Not" : "Keys"
    #|Text(verbatim: flag ? "Ada" : "Lovelace")
    #|Text(Label("Inner", systemImage: "x") == y ? "Yes" : "No")
  let strings = @project.Strings::new(
    catalog=Some(catalog([("Close", "translated", "Schließen")])),
    sources=[("Sources/AApp/A.swift", source)],
  )
  assert_eq(strings.missing(["de"]).map(m => (m.key, m.at)), [
    ("Mark as Not Harvested", ["Sources/AApp/A.swift:1"]),
    ("Mark as Harvested", ["Sources/AApp/A.swift:1"]),
    ("Open", ["Sources/AApp/A.swift:2"]),
    ("Stop", ["Sources/AApp/A.swift:4"]),
    ("Start", ["Sources/AApp/A.swift:5"]),
    ("Same", ["Sources/AApp/A.swift:6"]),
    ("Different", ["Sources/AApp/A.swift:6"]),
    ("Inner", ["Sources/AApp/A.swift:10"]),
    ("Yes", ["Sources/AApp/A.swift:10"]),
    ("No", ["Sources/AApp/A.swift:10"]),
  ])
}

///|
test "check: a closure's parameter is the type of the value it maps over" {
  let source =
    #|struct Heat: View {
    #|    let n: Int? = 3
    #|    let picks: [Double]
    #|    var body: some View {
    #|        n.map { Text("\($0) degrees", bundle: .module) }
    #|        ForEach(picks, id: \.self) { p in Text("\(p) kg") }
    #|    }
    #|}
  let sources = [("Sources/AApp/Heat.swift", source)]
  let keys = (de : Array[(String, String, String)]) => {
    @project.Strings::new(catalog=Some(catalog(de)), sources~)
    .missing(["de"])
    .map(m => (m.key, m.state))
  }
  assert_eq(keys([]), [("%lld degrees", "missing"), ("%lf kg", "missing")])
  assert_eq(
    keys([
      ("%lld degrees", "translated", "%lld Grad"),
      ("%lf kg", "translated", "%lf kg"),
    ]),
    [],
  )
  // An entry under a key the app never looks up is none.
  assert_eq(
    keys([
      ("%@ degrees", "translated", "%@ Grad"),
      ("%lf kg", "translated", "%lf kg"),
    ]),
    [("%lld degrees", "missing")],
  )
}

///|
test "check: an interpolation of a type the sources do not tell is named as one whose specifier is to be chosen, never %@" {
  let source = "Text(\"\\($0) degrees\")\nText(\"\\(total(of: xs)) left\")"
  let strings = @project.Strings::new(catalog=Some(catalog([])), sources=[
    ("Sources/AApp/A.swift", source),
  ])
  assert_eq(strings.missing(["de"]).map(m => m.key), [])
  assert_eq(strings.untyped().map(u => u.form), [
    "%{specifier of \\($0)} degrees", "%{specifier of \\(total(of: xs))} left",
  ])
  // Its entry under any specifier is the one it may look up.
  let found = @project.Strings::new(
    catalog=Some(
      catalog([
        ("%lld degrees", "translated", "%lld Grad"),
        ("%@ left", "translated", "%@ übrig"),
      ]),
    ),
    sources=[("Sources/AApp/A.swift", source)],
  )
  assert_eq(found.missing(["de"]), [])
}

///|
test "check: a Text interpolated into a Text is %@, whatever it holds" {
  let source = "Text(\"You: \\(Text(verbatim: last.text))\", bundle: .module)\nText(\"We wrote, \\(Text(\"just now\", bundle: .module))\", bundle: .module)"
  let keys = (de : Array[(String, String, String)]) => {
    @project.Strings::new(catalog=Some(catalog(de)), sources=[
      ("Sources/AApp/A.swift", source),
    ])
    .missing(["de"])
    .map(m => m.key)
  }
  assert_eq(keys([]), ["You: %@", "We wrote, %@"])
  assert_eq(
    keys([
      ("You: %@", "translated", "Du: %@"),
      ("We wrote, %@", "translated", "Wir schrieben, %@"),
    ]),
    [],
  )
}

///|
test "check: a `??` inside a call is the call's, a `??` outside it of its left side's type" {
  let source =
    #|struct Bloom: View {
    #|    var count: Int?
    #|    var lookalike: Flower?
    #|    func pots(_ n: Int) -> Int { n }
    #|    var body: some View {
    #|        Text("Compare with \(Text(verbatim: lookalike?.title ?? ""))", bundle: .module)
    #|        Text("\(count ?? 0) seeds", bundle: .module)
    #|        Text("\(pots(count ?? 0)) pots", bundle: .module)
    #|    }
    #|}
  let strings = @project.Strings::new(catalog=Some(catalog([])), sources=[
    ("Sources/AApp/Bloom.swift", source),
  ])
  assert_eq(strings.missing(["de"]).map(m => m.key), [
    "Compare with %@", "%lld seeds", "%lld pots",
  ])
}

///|
test "check: an Int's entry under %i is the %lld one the app looks up" {
  let source = "let days: Int\nText(\"\\(days) days\", bundle: .module)"
  let keys = (de : Array[(String, String, String)]) => {
    @project.Strings::new(catalog=Some(catalog(de)), sources=[
      ("Sources/AApp/A.swift", source),
    ])
    .missing(["de"])
    .map(m => m.key)
  }
  assert_eq(keys([]), ["%lld days"])
  assert_eq(keys([("%i days", "translated", "%i Tage")]), [])
}

///|
test "check: a closure over a dictionary, and a projected value in a closure, are of a type the sources do not tell" {
  let source =
    #|struct Tally: View {
    #|    let counts: [String: Int]?
    #|    let n: Int?
    #|    @State var flag: Bool
    #|    var body: some View {
    #|        counts.map { Text("\($0) counted", bundle: .module) }
    #|        n.map { Text("\($flag) set", bundle: .module) }
    #|    }
    #|}
  let strings = @project.Strings::new(catalog=Some(catalog([])), sources=[
    ("Sources/AApp/Tally.swift", source),
  ])
  assert_eq(strings.missing(["de"]).map(m => m.key), [])
  assert_eq(strings.untyped().map(u => u.form), [
    "%{specifier of \\($0)} counted", "%{specifier of \\($flag)} set",
  ])
}

///|
test "check: only ForEach's own closure takes its elements: not one after its modifier, nor another call's" {
  let source =
    #|struct Pick: View {
    #|    let picks: [Double]
    #|    var body: some View {
    #|        ForEach(picks) { Text("\($0) kg", bundle: .module) }
    #|        ForEach(picks, id: \.self).task { Text("\($0) tasks", bundle: .module) }
    #|        Pager(picks) { Text("\($0) pages", bundle: .module) }
    #|    }
    #|}
  let strings = @project.Strings::new(catalog=Some(catalog([])), sources=[
    ("Sources/AApp/Pick.swift", source),
  ])
  assert_eq(strings.missing(["de"]).map(m => m.key), ["%lf kg"])
  assert_eq(strings.untyped().map(u => u.form), [
    "%{specifier of \\($0)} tasks", "%{specifier of \\($0)} pages",
  ])
}

///|
test "check: a name is of the type its declaration in scope says, not another type's of the same name" {
  let source =
    #|struct PlaceMark {
    #|    let passed: Bool
    #|}
    #|struct KoraPlan {
    #|    let items: [Item]
    #|    var key: some View {
    #|        let passed: Int = items.filter(\.done).count
    #|        Text("\(passed) of \(items.count) passed today", bundle: .module)
    #|    }
    #|    var left: some View {
    #|        let passed = items.filter(\.done).count
    #|        Text("\(passed) done", bundle: .module)
    #|    }
    #|    var other: some View {
    #|        let passed = items.first(where: \.done)
    #|        Text("\(passed) first", bundle: .module)
    #|        let weights = items.count
    #|        weights.map { Text("\($0) weighed", bundle: .module) }
    #|    }
    #|}
    #|struct Tally {
    #|    let passed: Int
    #|    var body: some View {
    #|        if flag {
    #|            let passed = "no"
    #|        }
    #|        Text("\(passed) tallied", bundle: .module)
    #|    }
    #|}
    #|struct Lap {
    #|    let passed: Int
    #|    var body: some View {
    #|        if let passed = label { Text("\(passed) named", bundle: .module) }
    #|        Text("\(passed) laps", bundle: .module)
    #|    }
    #|}
    #|struct KoraDial {
    #|    let passed: Bool
    #|}
  let strings = @project.Strings::new(catalog=Some(catalog([])), sources=[
    ("Sources/AApp/Plan.swift", source),
  ])
  assert_eq(strings.missing(["de"]).map(m => m.key), [
    "%lld of %lld passed today", "%lld done", "%lld tallied", "%lld laps",
  ])
  assert_eq(strings.untyped().map(u => u.form), [
    "%{specifier of \\(passed)} first", "%{specifier of \\($0)} weighed", "%{specifier of \\(passed)} named",
  ])
}

///|
test "check: a literal passed to a LocalizedStringKey parameter of the app's own function is a key" {
  let screens =
    #|struct Editor: View {
    #|    var body: some View {
    #|        field("Name", draft.title) { .editTitle(text: $0) }
    #|        header(flag ? "On My Boat" : "Ashore")
    #|        self.section(title: "How to Tie It")
    #|        notAKey("Plain")
    #|        prefixfield("Plain")
    #|        sub_field("Plain")
    #|        caption("Plain")
    #|    }
    #|    private func field(_ key: LocalizedStringKey, _ text: String, _ edit: @escaping (String) -> AppAction) -> some View {
    #|        Text(key, bundle: .module)
    #|    }
    #|    func notAKey(_ s: String) -> some View { Text(verbatim: s) }
    #|    // myfunc caption(_ k: LocalizedStringKey)
    #|}
  let helpers =
    #|private func header(_ key: LocalizedStringKey) -> some View { Text(key, bundle: .module) }
    #|func section<V: View>(
    #|    title: SwiftUI.LocalizedStringKey, @ViewBuilder _ content: () -> V
    #|) -> some View { Text(title, bundle: .module) }
  let strings = @project.Strings::new(
    catalog=Some(catalog([("Ashore", "translated", "An Land")])),
    sources=[
      ("Sources/KnopApp/Editor.swift", screens),
      ("Sources/KnopApp/Helpers.swift", helpers),
    ],
  )
  assert_eq(strings.missing(["de"]).map(m => (m.key, m.state, m.at)), [
    ("Name", "missing", ["Sources/KnopApp/Editor.swift:3"]),
    ("On My Boat", "missing", ["Sources/KnopApp/Editor.swift:4"]),
    ("How to Tie It", "missing", ["Sources/KnopApp/Editor.swift:5"]),
  ])
}

///|
test "check: catalog keys that differ only in case or punctuation name one string symbol, each named with its uses" {
  let source =
    #|struct Pour: View {
    #|    var body: some View {
    #|        Toggle(isOn: $on) { Text("Poured Tonight", bundle: .module) }
    #|            .accessibilityValue(Text("Poured tonight", bundle: .module))
    #|        Text("Poured, tonight!", bundle: .module)
    #|        Text("Poured", bundle: .module)
    #|    }
    #|}
  let strings = @project.Strings::new(
    catalog=Some(
      catalog([
        ("Poured Tonight", "", ""),
        ("Poured tonight", "", ""),
        ("Poured, tonight!", "", ""),
        ("Poured", "", ""),
        ("Unused", "", ""),
      ]),
    ),
    sources=[("Sources/KupelaApp/Pour.swift", source)],
  )
  assert_eq(strings.same_symbol(), [
    [
      ("Poured Tonight", ["Sources/KupelaApp/Pour.swift:3"]),
      ("Poured tonight", ["Sources/KupelaApp/Pour.swift:4"]),
      ("Poured, tonight!", ["Sources/KupelaApp/Pour.swift:5"]),
    ],
  ])
}

///|
test "check: sample catalog keys that differ only in case name one string symbol, each set named" {
  let strings = @project.Strings::new(
    catalog=Some(catalog([])),
    samples=catalog([
      ("S r G", "", ""),
      ("S R G", "", ""),
      ("CO", "", ""),
      ("Co", "", ""),
    ]),
    sources=[],
  )
  assert_eq(strings.same_symbol(), [])
  assert_eq(strings.sample_same_symbol(), [
    [("S r G", []), ("S R G", [])],
    [("CO", []), ("Co", [])],
  ])
}

///|
/// A catalog of `keys`, each written by hand (`manual`), as the build
/// generates a symbol for.
fn by_hand(keys : Array[String]) -> String {
  let strings : Map[String, Json] = Map([])
  for key in keys {
    strings[key] = { "extractionState": "manual" }
  }
  let o : Json = { "sourceLanguage": "en", "strings": Json::object(strings) }
  o.stringify()
}

///|
test "check: a key of specifiers and punctuation alone has no string symbol, named once with its uses" {
  let source =
    #|struct Thread: View {
    #|    let first: String
    #|    let second: String
    #|    var body: some View {
    #|        Text("\(first), \(second)", bundle: .module)
    #|    }
    #|}
  let refused = [
    "%@, %@", "%@ %@", "%lld", "%1$@ %2$@", "%+.1f", "%lld%%", "%.1f × %.1f", "—",
    "%ld°", "",
  ]
  let strings = @project.Strings::new(
    catalog=Some(by_hand(refused)),
    samples=by_hand(["…", "Dash"]),
    sources=[("Sources/KeysApp/Thread.swift", source)],
  )
  assert_eq(
    strings.no_symbol(),
    refused.map(key => {
      (
        key,
        if key == "%@, %@" {
          ["Sources/KeysApp/Thread.swift:5"]
        } else {
          []
        },
      )
    }),
  )
  assert_eq(strings.sample_no_symbol(), [("…", [])])
  // Named by that fault alone, never as keys of one symbol too.
  assert_eq(strings.same_symbol(), [])
}

///|
test "check: a key with a letter, a digit or another character of a Swift name has a string symbol" {
  let strings = @project.Strings::new(
    catalog=Some(
      by_hand([
        "%@ and %@", "%lld cm", "%lld 3", "%@ 你", "é", "ნ", "🙂", "½", "_",
        "%@ · %@", "$", "100%",
      ]),
    ),
    sources=[],
  )
  assert_eq(strings.no_symbol(), [])
}

///|
test "check: a key the build generates no string symbol for is not refused for having none" {
  let strings = @project.Strings::new(
    catalog=Some(
      (
        #|{"sourceLanguage": "en", "strings": {
        #|  "%@, %@": {},
        #|  "%@ %@": {"extractionState": "stale"},
        #|  "%@": {"extractionState": "manual", "generatesSymbol": false}
        #|}}
      ),
    ),
    sources=[],
  )
  assert_eq(strings.no_symbol(), [])
  assert_eq(strings.same_symbol(), [])
}

///|
test "check: a let of an integer literal in another file, and arithmetic of Int operands, are Ints" {
  let model =
    #|public let n = 108
    #|struct Item {
    #|    let rounds: Int
    #|    let weight: Double
    #|}
  let screen =
    #|struct Count: View {
    #|    let item: Item
    #|    var body: some View {
    #|        Text("\(n) of \(item.count + 1)", bundle: .module)
    #|        Text("Round \(item.rounds + 1) of \(n * 2)", bundle: .module)
    #|        Text("\(item.weight * 0.5) kg", bundle: .module)
    #|        Text("\(item.weight + item.rounds) mixed", bundle: .module)
    #|        Text("\(total(of: item) + 1) left", bundle: .module)
    #|    }
    #|}
  let strings = @project.Strings::new(catalog=Some(catalog([])), sources=[
    ("Sources/AApp/Model.swift", model),
    ("Sources/AApp/Count.swift", screen),
  ])
  assert_eq(strings.missing(["de"]).map(m => m.key), [
    "%lld of %lld", "Round %lld of %lld", "%lf kg",
  ])
  assert_eq(strings.untyped().map(u => u.form), [
    "%{specifier of \\(item.weight + item.rounds)} mixed", "%{specifier of \\(total(of: item) + 1)} left",
  ])
}

///|
test "check: a ( in a literal is its text; only \\( opens an interpolation" {
  let source =
    #|struct A: View {
    #|    let items: [Int]
    #|    var body: some View {
    #|        Text("Olives (kg)", bundle: .module)
    #|        Text("Oil (\(items.count) pressings)", bundle: .module)
    #|        Text("\(f(items.count)) L")
    #|    }
    #|}
  let strings = @project.Strings::new(catalog=Some(catalog([])), sources=[
    ("Sources/AApp/A.swift", source),
  ])
  assert_eq(strings.missing(["de"]).map(m => m.key), [
    "Olives (kg)", "Oil (%lld pressings)",
  ])
  assert_eq(strings.untyped().map(u => u.form), [
    "%{specifier of \\(f(items.count))} L",
  ])
}

///|
test "evidence: a locale's string is passed over within a text only as its source words, a whole word run, translated otherwise there" {
  let strings = @project.Strings::new(
    catalog=Some(
      catalog([
        ("We wrote, %@", "translated", "Wir schrieben, %@"),
        ("just now", "translated", "gerade eben"),
        ("New Item", "", ""),
        ("OK", "translated", "OK"),
        ("Mail", "translated", "Senden"),
        ("Email", "translated", "E-Mail"),
        // Translated to no words: no gap cut at every letter.
        ("Draft", "translated", ""),
      ]),
    ),
    sources=[],
  )
  assert_eq(
    strings.passed_over_within("de", "Wir schrieben, just now"),
    Some("just now"),
  )
  assert_eq(
    strings.passed_over_within("de", "Wir schrieben, just now."),
    Some("just now"),
  )
  for
    text in [
      "Wir schrieben, gerade eben",
      // Not a whole word run.
       "Wir schrieben, adjust nowhere", "Wir schrieben, adjust now", "Wir schrieben, just nowhere",
      // Read the same in both, or untranslated: another rule's.
       "Alles OK", "Ein New Item",
      // Inside the locale's own words of another string.
       "Ihre E-Mail",
      // Wholly the source words: a title's rule, as the user's may be the same.
       "just now",
    ] {
    assert_eq(strings.passed_over_within("de", text), None, msg=text)
  }
  assert_eq(strings.passed_over_within("en", "We wrote, just now"), None)
}

///|
test "evidence: a sample text drawn in the source's words is passed over whole or beside others, unless it reads the same there or is not to translate" {
  let samples =
    #|{"sourceLanguage": "en", "strings": {
    #|  "Sunday": {"localizations": {"de": {"stringUnit": {"state": "needs_review", "value": "Sonntag"}}}},
    #|  "Hem": {"localizations": {"de": {"stringUnit": {"state": "translated", "value": "Hem"}}}},
    #|  "Cirrus": {"localizations": {"de": {"stringUnit": {"state": "translated", "value": "Federwolke"}}}},
    #|  "Rest": {"localizations": {"de": {"stringUnit": {"state": "translated", "value": "Pause"}}}},
    #|  "Waist": {"shouldTranslate": false, "localizations": {"de": {"stringUnit": {"state": "translated", "value": "Taille"}}}},
    #|  "Chest": {}
    #|}}
  let strings = @project.Strings::new(
    catalog=Some(catalog([("Remainder", "translated", "Rest")])),
    samples~,
    sources=[],
  )
  for text in ["Sunday", "Vier hoch., Hem, Sunday", "Sunday · 46 kg"] {
    assert_eq(strings.sample_passed_over("de", text), Some("Sunday"), msg=text)
  }
  for
    text in [
      "Vier hoch., Hem, Sonntag", "Hem", "Waist", "Chest",
      // A longer name of the locale's own that holds the word.
       "Cirrus uncinus, 5 km", "Ein Sunday",
      // The locale's own word for another string.
       "Rest, 4 km",
    ] {
    assert_eq(strings.sample_passed_over("de", text), None, msg=text)
  }
  assert_eq(strings.sample_passed_over("en", "Sunday"), None)
}

///|
test "check: a call to a function the sources declare is of the type it returns; one they do not declare is still to be chosen" {
  let source =
    #|struct Hive: View {
    #|    let item: Item
    #|    func weight(_ kg: Double) -> Text {
    #|        Text(kg, format: .number)
    #|    }
    #|    func rounds<T>(of xs: [T], _ f: (T) -> Int) throws -> Int { 0 }
    #|    var body: some View {
    #|        Text("\(weight(item.kg)) kg", bundle: .module)
    #|        Text("Up \(weight(abs(d))) kg since the evening before", bundle: .module)
    #|        Text("\(rounds(of: xs) { $0 }) rounds", bundle: .module)
    #|        Text("\(heft(item.kg)) heft", bundle: .module)
    #|        Text("\(weight(a) + weight(b)) both", bundle: .module)
    #|    }
    #|}
  let strings = @project.Strings::new(catalog=Some(catalog([])), sources=[
    ("Sources/AApp/Hive.swift", source),
  ])
  assert_eq(strings.missing(["de"]).map(m => m.key), [
    "%@ kg", "Up %@ kg since the evening before", "%@ both",
  ])
  assert_eq(strings.untyped().map(u => u.form), [
    "%{specifier of \\(rounds(of: xs) { $0 })} rounds", "%{specifier of \\(heft(item.kg))} heft",
  ])
}

///|
test "check: a number's or a `String`'s initializer is of its type, whatever its arguments" {
  let source =
    #|struct Cup: View {
    #|    let steeped: Double
    #|    let tea: Tea?
    #|    var body: some View {
    #|        Text("The cup, \(Int(steeped * 100))% steeped", bundle: .module)
    #|        Text("At \(Int(Double(tea?.celsius ?? 0) * 1.8 + 32)) °F", bundle: .module)
    #|        Text("\(Double(mystery(x))) left", bundle: .module)
    #|        Text("Named \(String(describing: mystery))", bundle: .module)
    #|    }
    #|}
  let strings = @project.Strings::new(catalog=Some(catalog([])), sources=[
    ("Sources/AApp/Cup.swift", source),
  ])
  assert_eq(strings.missing(["de"]).map(m => m.key), [
    "The cup, %lld%% steeped", "At %lld °F", "%lf left", "Named %@",
  ])
}

///|
test "check: a `??` is found past a string's brackets and escaped quotes, and past a call's arguments" {
  let source =
    #|struct Bloom: View {
    #|    var names: [String: String]
    #|    func pots(_ n: Int) -> Int? { n }
    #|    var body: some View {
    #|        Text("\(names["]"]?.count ?? 0) closes", bundle: .module)
    #|        Text("\(names["\"]"]?.count ?? 0) quotes", bundle: .module)
    #|        Text("\(pots(1) ?? 0) pots", bundle: .module)
    #|    }
    #|}
  let strings = @project.Strings::new(catalog=Some(catalog([])), sources=[
    ("Sources/AApp/Bloom.swift", source),
  ])
  assert_eq(strings.missing(["de"]).map(m => m.key), [
    "%lld closes", "%lld quotes", "%lld pots",
  ])
}

///|
test "check: a name bound by if let or guard let is of its value's unwrapped type" {
  let source =
    #|public struct Item {
    #|    public var tempo: Int?
    #|    public var mood: String?
    #|    public var minutes: Int
    #|}
    #|struct Probe: View {
    #|    let item: Item
    #|    let lookalike: Item?
    #|    var body: some View {
    #|        if let tempo = item.tempo { Text("\(tempo) bpm", bundle: .module) }
    #|        if let mood = item.mood, flag { Text("Feeling \(mood)", bundle: .module) }
    #|        if let pace = lookalike?.tempo { Text("\(pace) steps", bundle: .module) }
    #|    }
    #|    var other: some View {
    #|        guard let left = lookalike?.mood else { return EmptyView() }
    #|        Text("\(left) left", bundle: .module)
    #|    }
    #|}
  let strings = @project.Strings::new(catalog=Some(catalog([])), sources=[
    ("Sources/AApp/Probe.swift", source),
  ])
  assert_eq(strings.missing(["de"]).map(m => m.key), [
    "%lld bpm", "Feeling %@", "%lld steps", "%@ left",
  ])
}

///|
test "check: a literal % is doubled in the key of a text holding an interpolation, as SwiftUI doubles it, and single in one without" {
  let source =
    #|let n: Int
    #|Text("\(n)% done", bundle: .module)
    #|Text("100% of \(n)", bundle: .module)
    #|Text("\(share(of: n))% left", bundle: .module)
    #|Text("100% cotton", bundle: .module)
  let keys = (de : Array[String]) => {
    @project.Strings::new(
      catalog=Some(catalog(de.map(k => (k, "translated", k)))),
      sources=[("Sources/AApp/A.swift", source)],
    ).named()
  }
  let wanted = [
    "%lld%% done", "100%% of %lld", "100% cotton", "%{specifier of \\(share(of: n))}%% left",
  ]
  assert_eq(keys([]), wanted)
  // Under a single % beside a specifier is an entry no build looks up.
  assert_eq(
    keys(["%lld% done", "100% of %lld", "%lld% left", "100%% cotton"]),
    wanted,
  )
  assert_eq(
    keys(["%lld%% done", "100%% of %lld", "%lld%% left", "100% cotton"]),
    [],
  )
}

///|
/// The keys the catalog lacks that `self` names: `missing`'s in German,
/// then `untyped`'s forms.
fn @project.Strings::named(self : @project.Strings) -> Array[String] {
  self.missing(["de"]).map(m => m.key) + self.untyped().map(u => u.form)
}

///|
/// The catalog keys `sources`, each a file's text, use and the catalog
/// lacks.
fn keys_asked(sources : Array[String]) -> Array[String] {
  @project.Strings::new(
    catalog=Some(catalog([])),
    sources=sources.mapi((i, s) => ("Sources/AApp/\{i}.swift", s)),
  )
  .missing(["de"])
  .map(m => m.key)
}

///|
test "check: a call's argument label declares nothing, whichever file and order the call is in" {
  let call = "func g() { Cloth(fingers: 4) }\n"
  let converted = "func g() { Cloth(fingers: Int(4)) }\n"
  let cloth = "struct Cloth { var fingers: Int }\n"
  let text = "func facts(_ cloth: Cloth) -> Text { Text(\"\\(cloth.fingers) fingers\", bundle: .module) }\n"
  for
    sources in [
      [call + cloth + text],
      [cloth + call + text],
      [converted + cloth + text],
      [call, cloth + text],
      [cloth + text, call],
    ] {
    assert_eq(keys_asked(sources), ["%lld fingers"])
  }
}

///|
test "check: no form of call, literal or comment declares the name before its colon" {
  let model =
    #|struct Plan { var days: Int; var title: Double }
    #|func facts(_ p: Plan) -> Text { Text("\(p.days) days, \(p.title)", bundle: .module) }
  for
    call in [
      "f(days: nil); f(title: \"a\")", "f(days: String(4), title: Other.b)", "f(mark: \":)\", days: nil, title: nil)",
      "f(\n  x: (1, 2),\n  days: nil, title: nil)", "Box<Int>(days: nil, title: nil)",
      "self.init(days: nil, title: nil)", "[Int](days: nil, title: nil)", "make()(days: nil, title: nil)",
      "done?(days: nil, title: nil)", "grid[days: nil, title: nil]", "if case .a = x, f(days: nil, title: nil) {}",
      "// days: many, title: none", "/* days: many */ /* title: none */", "\"\\(f(\")\", days: nil, title: nil)) days: x\"",
      "\"\"\"\n \"days: many\" title: none\n\"\"\"", "#\"a \" days: many, title: none\"#",
    ] {
    assert_eq(keys_asked([call, model]), ["%lld days, %lf"])
  }
}

///|
test "check: a parameter, an enum case's value and a tuple's member are declared where they are written" {
  for
    declaration in [
      "func f(days: Int) {}", "func f<T: View, U>(x: T, days: Int) {}", "func == (days: Int, b: Int) {}",
      "struct A { init(days: Int) {} }", "struct A { init?(days: Int) {} }", "struct A { subscript(days: Int) -> A { a } }",
      "enum A { case b(days: Int) }", "enum A { case a, b(x: A), c(days: Int) }",
      "var a: (days: Int, b: Bool)", "let f = { (days: Int) in a }", "func f(_ days: Int) {}",
    ] {
    assert_eq(
      keys_asked([
        declaration, "let t = Text(\"\\(a.days) days\", bundle: .module)",
      ]),
      ["%lld days"],
    )
  }
}

///|
test "check: a local summed by reduce from an integer seed, counted or the max of integers is an Int; one of a type not told is no key of missing but untyped, where it is used" {
  let source =
    #|struct Log: View {
    #|    let items: [Haul]
    #|    var body: some View {
    #|        let shown = items
    #|        let total = shown.reduce(0) { $0 + $1.landed }
    #|        let hauls = shown.count
    #|        let before = items.filter { $0.old }.reduce(0) { $0 + $1.landed }
    #|        let most = max(total, before)
    #|        let weight = shown.reduce(into: 0.0) { $0 += $1.kg }
    #|        Text("\(total) lobsters kept", bundle: .module)
    #|        Text("In the last 7 days, from \(hauls) hauls. \(before) the week before.", bundle: .module)
    #|        Text("\(most) at most, \(weight) kg", bundle: .module)
    #|        let heft = shown.map(\.kg).first
    #|        Text("\(heft) heft and \(hauls) hauls", bundle: .module)
    #|        let tally = shown.reduce(0, +).formatted()
    #|        Text("\(heft) heft and \(hauls) hauls", bundle: .module); Text("\(heft) heft and \(hauls) hauls", bundle: .module)
    #|        Text("\(tally) tallied", bundle: .module)
    #|    }
    #|}
  let strings = @project.Strings::new(catalog=Some(catalog([])), sources=[
    ("Sources/AApp/Log.swift", source),
  ])
  assert_eq(strings.missing(["de"]).map(m => m.key), [
    "%lld lobsters kept", "In the last 7 days, from %lld hauls. %lld the week before.",
    "%lld at most, %lf kg",
  ])
  assert_eq(strings.untyped(), [
    {
      form: "%{specifier of \\(heft)} heft and %lld hauls",
      values: ["heft"],
      at: ["Sources/AApp/Log.swift:14", "Sources/AApp/Log.swift:16"],
    },
    // A call after the fold is none of its closure: its type is not told.
    {
      form: "%{specifier of \\(tally)} tallied",
      values: ["tally"],
      at: ["Sources/AApp/Log.swift:17"],
    },
  ])
}

///|
test "check: a name two types declare with types of two specifiers is of the type the expression names" {
  let shelf = "enum Shelf { static let tens: ClosedRange<CGFloat> = 0...1 }\n"
  let tally =
    #|public struct Tally: Sendable { public var tens: Int; var next: Tally? }
    #|struct Cord { var tally: Tally; func counted() -> Tally { tally } }
    #|
  let text = "Text(\"\\(tally.tens) tens\", bundle: .module)"
  for
    use_ in [
      "struct A: View { let tally: Tally; var body: some View { \{text} } }",
      "struct A: View { let tally: Khipu.Tally?; var body: some View { \{text} } }",
      "func f(tally: Tally) -> Text { \{text} }",
      "func f(c: Cord) { let tally = c.tally\n\{text} }",
      "func f(c: Cord) { let tally = Tally(tens: 1)\n\{text} }",
      "func f(c: Cord) { let tally = c.counted()\n\{text} }",
      "func f(c: Cord) { if let tally = c.tally.next { \{text} } }",
      "func f(all: [Tally]) { ForEach(all) { tally in \{text} } }",
      "func f(c: Cord) { Text(\"\\(c.tally.next?.tens ?? 0) tens\") }",
      "extension Tally { var text: Text { Text(\"\\(self.tens) tens\") } }",
      "extension Tally { var text: Text { Text(\"\\(tens) tens\") } }",
    ] {
    assert_eq(keys_asked([shelf, tally, use_]), ["%lld tens"], msg=use_)
    assert_eq(keys_asked([tally, use_, shelf]), ["%lld tens"], msg=use_)
  }
  assert_eq(
    keys_asked([
      tally, shelf, "let t = Text(\"\\(Shelf.tens) tens\", bundle: .module)",
    ]),
    ["%@ tens"],
  )
  // `class func` opens a member's body, not a type's.
  assert_eq(
    keys_asked([
      shelf, "class Quipu { static let tens: Int = 10 }\n", "extension Quipu { class func label() -> Text { Text(\"\\(tens) tens\") } }",
    ]),
    ["%lld tens"],
  )
}

///|
test "check: a name declared with types of two specifiers, its expression telling neither, is untyped until the catalog holds its key" {
  let shelf = "enum Shelf { static let tens: ClosedRange<CGFloat> = 0...1 }\n"
  let tally = "struct Tally { var tens: Int }\n"
  let strings = (use_ : String, de : Array[String]) => {
    @project.Strings::new(
      catalog=Some(catalog(de.map(k => (k, "translated", k)))),
      sources=[shelf, tally, use_].mapi((i, s) => ("Sources/AApp/\{i}.swift", s)),
    )
  }
  let unknown = "let t = Text(\"\\(made().tally.tens) \\(x.tens) tens\", bundle: .module)"
  assert_eq(strings(unknown, []).missing(["de"]), [])
  let use_ = "let t = Text(\"\\(x.tens) tens\", bundle: .module)"
  assert_eq(strings(use_, []).missing(["de"]), [])
  assert_eq(strings(use_, []).untyped().map(u => u.values), [["x.tens"]])
  assert_eq(strings(use_, ["%lld tens"]).named(), [])
  // A parameter hides the member of the type it is written in.
  let hidden = "extension Shelf { func f(tens: Int) -> Text { Text(\"\\(tens) tens\") } }"
  assert_eq(strings(hidden, []).missing(["de"]), [])
  // A number's literal is a declaration as a written type is.
  assert_eq(
    keys_asked([
      "enum A { static let tens = 0.5\n}\n", tally, "let t = Text(\"\\(x.tens) tens\")",
    ]),
    [],
  )
}

///|
test "check: a name declared twice with types of one specifier is keyed by it" {
  assert_eq(
    keys_asked([
      "struct A { var tens: Int }\nstruct B { var tens: Int64? }\nlet n = 1; enum C { static let tens = 10\n}\n",
      "let t = Text(\"\\(x.tens) tens\", bundle: .module)",
    ]),
    ["%lld tens"],
  )
}

///|
test "check: a type that holds the name's own letters is read whole" {
  assert_eq(
    keys_asked([
      "struct A { var n: Int }\n", "let t = Text(\"\\(x.n) left\", bundle: .module)",
    ]),
    ["%lld left"],
  )
}

///|
/// A string catalog holding `Parts left`, whose string in each of `locales`
/// is `localization`.
fn counted(locales : Array[String], localization : Json) -> String {
  let localizations = Json::object(
    Map::from_array(locales.map(l => (l, localization))),
  )
  let o : Json = {
    "sourceLanguage": "en",
    "strings": { "Parts left": { "localizations": localizations } },
  }
  o.stringify()
}

///|
test "undrawn: a plural form the platform never picks in a locale is named by string, locale and form" {
  let unit : Json = { "stringUnit": { "state": "translated", "value": "%lld" } }
  let forms : Json = {
    "variations": { "plural": { "zero": unit, "one": unit, "other": unit } },
  }
  let locales = ["en", "de", "nds"]
  let nds : Array[@project.Undrawn] = [
    { locale: "nds", key: "Parts left", forms: ["one"], },
  ]
  assert_eq(@project.undrawn(Some(counted(locales, forms)), locales), nds)
  // Only the manifest's locales, by their language whatever their region.
  assert_eq(@project.undrawn(Some(counted(locales, forms)), ["en", "de"]), [])
  assert_eq(@project.undrawn(Some(counted(["de-AT"], forms)), ["de-AT"]), [])
  assert_eq(@project.undrawn(None, locales), [])
  // Each locale's by its own string, never another's.
  let own : Json = {
    "sourceLanguage": "en",
    "strings": {
      "Parts left": { "localizations": { "de": forms, "nds": unit } },
    },
  }
  assert_eq(@project.undrawn(Some(own.stringify()), ["de", "nds"]), [])
  // Within a device's variation, and a substitution's, each form once.
  assert_eq(
    @project.undrawn(
      Some(
        counted(locales, {
          "variations": { "device": { "mac": forms, "other": forms } },
        }),
      ),
      locales,
    ),
    nds,
  )
  assert_eq(
    @project.undrawn(
      Some(
        counted(locales, {
          "stringUnit": { "state": "translated", "value": "%#@parts@" },
          "substitutions": { "parts": forms },
        }),
      ),
      locales,
    ),
    nds,
  )
}
