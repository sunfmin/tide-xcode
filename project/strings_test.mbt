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
test "check: a new project's Mac menu commands are its catalog's strings, named where a locale lacks one" {
  let m = manifest()
  let files = @project.files(m, system())
  let sources = files
    .filter(f => {
      f.path.has_prefix(@project.strings_dir(m) + "/") &&
      f.path.has_suffix(".swift")
    })
    .map(f => (f.path, f.content))
  // The app target writes no menu command's words itself: its main bundle
  // has no catalog, so they would stay English in every locale.
  for f in files {
    if f.path.has_prefix("App/") && f.path.has_suffix(".swift") {
      assert_false(f.content.contains("Button(\""), msg=f.path)
      assert_false(f.content.contains("CommandMenu(\""), msg=f.path)
    }
  }
  let commands = ["Add Item", "Save", "Item", "Mark as Done or Not Done"]
  // A catalog with no Chinese for any of them.
  let catalog = Some("{\"sourceLanguage\": \"en\", \"strings\": {}}")
  let strings = @project.Strings::new(catalog~, sources~)
  let lacked = strings
    .missing(Array::from_fixed_array(m.locales))
    .map(s => s.key)
  for key in commands {
    assert_true(lacked.contains(key), msg=key)
  }
}
