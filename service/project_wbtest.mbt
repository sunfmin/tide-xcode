///|
test "an upgrade's scenarios are the most any one host replays, wherever it comes" {
  assert_eq(most_scenarios(([] : Array[(String, Array[Int32])])), 0)
  assert_eq(most_scenarios([("mac", [1, 2, 3]), ("ios", [1])]), 3)
  assert_eq(most_scenarios([("ios", [1]), ("mac", [1, 2, 3])]), 3)
}

///|
/// The measurement fixtures/wire holds, its misses `over`.
async fn measured(over : Array[String]) -> @hostwire.Measurement {
  let root = if @fs.exists("fixtures/wire") { "." } else { ".." }
  let m : @hostwire.Measurement = @hostwire.read(
    @fs.read_text("\{root}/fixtures/wire/measurement.json"),
    "the measurement",
  )
  { ..m, over, }
}

///|
async test "one host's measurement is its own; several are keyed by host, each miss naming it" {
  let mac = measured(["scroll 20ms > 16ms"])
  let ios = measured(["open 300ms > 250ms"])
  assert_eq(
    measurement([("mac", mac)]),
    (ToJson::to_json(mac), ["scroll 20ms > 16ms"]),
  )
  assert_eq(
    measurement([("mac", mac), ("ios", ios)]),
    (
      { "mac": ToJson::to_json(mac), "ios": ToJson::to_json(ios) },
      ["mac host: scroll 20ms > 16ms", "ios host: open 300ms > 250ms"],
    ),
  )
}

///|
async test "check's strings: a key the sources use that German lacks, named where it is used" {
  @scratch.with_dir("strings", async fn(root) {
    let project = "\{root}/Pantry"
    let created = handle(
      New(dir=project, options={
        name: "Pantry",
        bundle_id: "com.example.pantry",
        summary: "",
        platforms: ["macOS"],
        locales: ["en", "de"],
        editions: ["main"],
      }),
    )
    assert_true(
      created.exit_code().get() == 0,
      msg=ToJson::to_json(created).stringify(),
    )
    let m = see(project).manifest
    let locales = Array::from_fixed_array(m.locales)
    // The starter's strings are all in the catalog, in German to review.
    let starter = strings(project, m).missing(locales)
    assert_true(starter.iter().all(s => s.state == "needs_review"))
    put(
      "\{project}/Sources/PantryApp/Add/AddView.swift",
      "import SwiftUI\n\nstruct AddView: View {\n    var body: some View {\n        Form {}.navigationTitle(Text(\"Scan a Jar\", bundle: .module))\n    }\n}\n",
    )
    let found = strings(project, m)
      .missing(locales)
      .filter(s => s.state != "needs_review")
    assert_eq(found, [
      {
        locale: "de",
        key: "Scan a Jar",
        state: "missing",
        at: ["Sources/PantryApp/Add/AddView.swift:5"],
      },
    ])
    // The starter looks its sample up by locale: German has every text of
    // the sample catalog still to write.
    guard strings(project, m).samples(locales) is [gap] else {
      fail("German's sample gap is not one")
    }
    assert_eq((gap.locale, gap.state), ("de", "untranslated"))
    assert_true(gap.keys.contains("Book the dentist for next week"))
    // An older Sample.swift, its words in Swift alone, is told so.
    put(
      "\{project}/Sources/PantryApp/Sample.swift",
      "extension Pantry {\n    static let sample = [Item(\"jar-1\", \"Honey\")]\n}\n",
    )
    assert_eq(strings(project, m).samples(locales), [
      { locale: "de", state: "one_language", keys: [], },
    ])
    // Without the app's sources, no source uses a string.
    @fs.remove("\{project}/\{@project.strings_dir(m)}", recursive=true)
    assert_eq(strings(project, m).missing(locales), [])
    @fs.remove(root, recursive=true)
  })
}

///|
async test "check is red on each key the sources use that the catalog has no entry for, before any build" {
  @scratch.with_dir("strings-check", async fn(root) {
    let project = "\{root}/Pantry"
    let created = handle(
      New(dir=project, options={
        name: "Pantry",
        bundle_id: "com.example.pantry",
        summary: "",
        platforms: ["macOS"],
        locales: ["en", "de"],
        editions: ["main"],
      }),
    )
    assert_true(
      created.exit_code().get() == 0,
      msg=ToJson::to_json(created).stringify(),
    )
    put(
      "\{project}/Sources/PantryApp/Plan.swift",
      "import SwiftUI\n\nstruct Plan: View {\n    let n: Int\n    let b: Bool\n    var body: some View {\n        Text(\"\\(n) days\", bundle: .module)\n        Text(b ? \"A\" : \"B\", bundle: .module)\n    }\n}\n",
    )
    guard handle(Check(dir=project, no_build=false)) is Refused(faults~, error~) else {
      fail("check passed a catalog without the keys its sources use")
    }
    assert_true(error.contains("%lld days"), msg=error)
    assert_eq(Array::from_fixed_array(faults.map(f => (f.code, f.message))), [
      (
        @core.BuildFailed,
        "\"%lld days\": no entry in Sources/PantryApp/Localizable.xcstrings, used at Sources/PantryApp/Plan.swift:7",
      ),
      (
        @core.BuildFailed,
        "\"A\": no entry in Sources/PantryApp/Localizable.xcstrings, used at Sources/PantryApp/Plan.swift:8",
      ),
      (
        @core.BuildFailed,
        "\"B\": no entry in Sources/PantryApp/Localizable.xcstrings, used at Sources/PantryApp/Plan.swift:8",
      ),
    ])
    guard handle(Inspect(dir=project, verdicts=None, captures=[], approved=[]))
      is Inspected(untranslated~, ..) else {
      fail("inspect answered no project")
    }
    assert_eq(Array::from_fixed_array(untranslated.map(u => u.missing)), [
      ["%lld days", "A", "B"],
    ])
    // A `Text` interpolated into a `Text` is `%@` whatever it holds, a `??`
    // inside its call too, on the path `check --no-build` takes: 0.1.152
    // named these `%{specifier of …}`.
    put(
      "\{project}/Sources/PantryApp/Bloom.swift",
      (
        #|import SwiftUI
        #|
        #|struct Bloom: View {
        #|    var count: Int?
        #|    var lookalike: Item?
        #|    var boat: Item?
        #|    var body: some View {
        #|        Text("Compare with \(Text(verbatim: lookalike?.title ?? ""))", bundle: .module)
        #|        if let boat {
        #|            let state = boat
        #|            Text("From \(Text(verbatim: boat.home ?? ""))", bundle: .module)
        #|            Text("\(Text(verbatim: boat.title)) from \(Text(verbatim: (state.waiting?.home ?? ""))) is waiting…", bundle: .module)
        #|        }
        #|    }
        #|}
      ),
    )
    guard handle(Check(dir=project, no_build=true)) is Refused(faults~, ..) else {
      fail("check --no-build passed a catalog without the keys its sources use")
    }
    assert_eq(
      Array::from_fixed_array(faults.map(f => f.message)).filter(m => {
        m.contains("Bloom.swift")
      }),
      [
        "\"Compare with %@\": no entry in Sources/PantryApp/Localizable.xcstrings, used at Sources/PantryApp/Bloom.swift:8",
        "\"From %@\": no entry in Sources/PantryApp/Localizable.xcstrings, used at Sources/PantryApp/Bloom.swift:11",
        "\"%@ from %@ is waiting…\": no entry in Sources/PantryApp/Localizable.xcstrings, used at Sources/PantryApp/Bloom.swift:12",
      ],
    )
    // A local summed by `reduce(0)` is an `Int`, and its key the one the
    // build looks up; one whose type is not told is no key of `missing`,
    // but named, where it is used, with the type to write (0.1.169 named
    // `%{specifier of \(total)} lobsters kept`).
    put(
      "\{project}/Sources/PantryApp/Log.swift",
      (
        #|import SwiftUI
        #|
        #|struct Log: View {
        #|    var items: [Haul]
        #|    var body: some View {
        #|        let shown = items
        #|        let total = shown.reduce(0) { $0 + $1.landed }
        #|        let hauls = shown.count
        #|        let before = items.filter { $0.old }.reduce(0) { $0 + $1.landed }
        #|        let heft = shown.first?.heft
        #|        Text("\(total) lobsters kept", bundle: .module)
        #|        Text("In the last 7 days, from \(hauls) hauls. \(before) the week before.", bundle: .module)
        #|        Text("\(heft) heft", bundle: .module)
        #|    }
        #|}
      ),
    )
    guard handle(Inspect(dir=project, verdicts=None, captures=[], approved=[]))
      is Inspected(untranslated~, ..) else {
      fail("inspect answered no project")
    }
    guard untranslated is [u] else {
      fail("inspect answered \{untranslated.length()} locales")
    }
    assert_true(
      u.missing.contains("%lld lobsters kept") &&
      u.missing.contains(
        "In the last 7 days, from %lld hauls. %lld the week before.",
      ) &&
      !u.missing.iter().any(k => k.contains("{specifier")),
      msg=u.missing.join("\n"),
    )
    assert_eq(u.untyped, [
      {
        form: "%{specifier of \\(heft)} heft",
        values: ["heft"],
        at: ["Sources/PantryApp/Log.swift:13"],
      },
    ])
    // Its count takes in each untyped string, as each missing one.
    assert_eq(u.strings, 41)
    guard handle(Check(dir=project, no_build=true)) is Refused(faults~, ..) else {
      fail("check --no-build passed a catalog without the keys its sources use")
    }
    assert_eq(
      Array::from_fixed_array(faults.map(f => (f.message, f.fix))).filter(m => {
        m.0.contains("Log.swift")
      }),
      [
        (
          "\"%lld lobsters kept\": no entry in Sources/PantryApp/Localizable.xcstrings, used at Sources/PantryApp/Log.swift:11",
          "add the key to Sources/PantryApp/Localizable.xcstrings as written here, translated in each of the manifest's locales, then run `check` again",
        ),
        (
          "\"In the last 7 days, from %lld hauls. %lld the week before.\": no entry in Sources/PantryApp/Localizable.xcstrings, used at Sources/PantryApp/Log.swift:12",
          "add the key to Sources/PantryApp/Localizable.xcstrings as written here, translated in each of the manifest's locales, then run `check` again",
        ),
        (
          "\"%{specifier of \\(heft)} heft\": no entry in Sources/PantryApp/Localizable.xcstrings, and its key is not read, as the sources do not tell the type of `heft`, used at Sources/PantryApp/Log.swift:13",
          "write the type of `heft` where it is declared (`let total: Int = …`), or give the interpolation one (`\\(Int(…))`), then add the key `check` names to Sources/PantryApp/Localizable.xcstrings, translated in each of the manifest's locales, and run `check` again",
        ),
      ],
    )
    @fs.remove(root, recursive=true)
  })
}

///|
async test "check --no-build is red on catalog keys whose string symbols collide, before any build" {
  @scratch.with_dir("strings-symbol", async fn(root) {
    let project = "\{root}/Kupela"
    let created = handle(
      New(dir=project, options={
        name: "Kupela",
        bundle_id: "com.example.kupela",
        summary: "",
        platforms: ["macOS"],
        locales: ["en"],
        editions: ["main"],
      }),
    )
    assert_true(
      created.exit_code().get() == 0,
      msg=ToJson::to_json(created).stringify(),
    )
    let catalog = "\{project}/Sources/KupelaApp/Localizable.xcstrings"
    guard @json.parse(existing(catalog).unwrap()) is Object(o) &&
      o.get("strings") is Some(Object(strings)) else {
      fail("the new project's catalog does not read")
    }
    strings["Poured tonight"] = Json::empty_object()
    strings["Poured Tonight"] = Json::empty_object()
    put(catalog, Json::object(o).stringify())
    put(
      "\{project}/Sources/KupelaApp/Pour.swift",
      "import SwiftUI\n\nstruct Pour: View {\n    @State var on = false\n    var body: some View {\n        Toggle(isOn: $on) { Text(\"Poured Tonight\", bundle: .module) }\n            .accessibilityValue(Text(\"Poured tonight\", bundle: .module))\n    }\n}\n",
    )
    guard handle(Check(dir=project, no_build=true)) is Refused(faults~, error~) else {
      fail("check --no-build passed keys whose string symbols collide")
    }
    assert_true(error.contains("Poured Tonight"), msg=error)
    assert_eq(Array::from_fixed_array(faults.map(f => (f.code, f.message))), [
      (
        @core.BuildFailed,
        "\"Poured tonight\" (used at Sources/KupelaApp/Pour.swift:7) and \"Poured Tonight\" (used at Sources/KupelaApp/Pour.swift:6) name one string symbol in Sources/KupelaApp/Localizable.xcstrings, which the build refuses",
      ),
    ])
    @fs.remove(root, recursive=true)
  })
}

///|
async test "check --no-build is red on sample catalog keys whose string symbols collide, before any build" {
  @scratch.with_dir("sample-symbol", async fn(root) {
    let project = "\{root}/Raag"
    let created = handle(
      New(dir=project, options={
        name: "Raag",
        bundle_id: "com.example.raag",
        summary: "",
        platforms: ["macOS"],
        locales: ["en"],
        editions: ["main"],
      }),
    )
    assert_true(
      created.exit_code().get() == 0,
      msg=ToJson::to_json(created).stringify(),
    )
    let catalog = "\{project}/Sources/RaagApp/Sample.xcstrings"
    guard @json.parse(existing(catalog).unwrap()) is Object(o) &&
      o.get("strings") is Some(Object(strings)) else {
      fail("the new project's sample catalog does not read")
    }
    strings["S r G"] = Json::empty_object()
    strings["S R G"] = Json::empty_object()
    put(catalog, Json::object(o).stringify())
    guard handle(Check(dir=project, no_build=true)) is Refused(faults~, error~) else {
      fail("check --no-build passed sample keys whose string symbols collide")
    }
    assert_true(error.contains("Sample.xcstrings"), msg=error)
    assert_eq(Array::from_fixed_array(faults.map(f => (f.code, f.message))), [
      (
        @core.BuildFailed,
        "\"S r G\" and \"S R G\" name one string symbol in Sources/RaagApp/Sample.xcstrings, which the build refuses",
      ),
    ])
    @fs.remove(root, recursive=true)
  })
}

///|
async test "check --no-build is red on a key of either catalog that has no string symbol, before any build" {
  @scratch.with_dir("no-symbol", async fn(root) {
    let project = "\{root}/Keys"
    let created = handle(
      New(dir=project, options={
        name: "Keys",
        bundle_id: "com.example.keys",
        summary: "",
        platforms: ["macOS"],
        locales: ["en"],
        editions: ["main"],
      }),
    )
    assert_true(
      created.exit_code().get() == 0,
      msg=ToJson::to_json(created).stringify(),
    )
    // Adds `keys` to the catalog named `name`, each written by hand.
    async fn add(name : String, keys : Array[String]) -> Unit {
      let catalog = "\{project}/Sources/KeysApp/\{name}.xcstrings"
      guard @json.parse(existing(catalog).unwrap()) is Object(o) &&
        o.get("strings") is Some(Object(strings)) else {
        fail("the new project's \{name} catalog does not read")
      }
      for key in keys {
        strings[key] = { "extractionState": "manual" }
      }
      put(catalog, Json::object(o).stringify())
    }

    add("Localizable", ["%@ and %@", "%lld cm"])
    let passed = handle(Check(dir=project, no_build=true))
    assert_true(
      passed.exit_code().get() == 0,
      msg=ToJson::to_json(passed).stringify(),
    )
    add("Localizable", ["%@, %@"])
    add("Sample", ["—"])
    guard handle(Check(dir=project, no_build=true)) is Refused(faults~, error~) else {
      fail("check --no-build passed keys with no string symbol")
    }
    assert_true(error.contains("%@, %@"), msg=error)
    assert_eq(Array::from_fixed_array(faults.map(f => (f.code, f.message))), [
      (
        @core.BuildFailed,
        "\"%@, %@\" has no string symbol in Sources/KeysApp/Localizable.xcstrings, as it holds no letter or digit but its format specifiers', which the build refuses",
      ),
      (
        @core.BuildFailed,
        "\"—\" has no string symbol in Sources/KeysApp/Sample.xcstrings, as it holds no letter or digit but its format specifiers', which the build refuses",
      ),
    ])
    assert_true(faults[0].fix.contains("`%@ and %@`"), msg=faults[0].fix)
    @fs.remove(root, recursive=true)
  })
}

///|
async test "check warns while the project is behind its design system, naming what upgrade would write, and not after it" {
  @scratch.with_dir("behind", async fn(root) {
    let project = "\{root}/Marka"
    let created = handle(
      New(dir=project, options={
        name: "Marka",
        bundle_id: "com.example.marka",
        summary: "",
        platforms: ["macOS"],
        locales: ["en"],
        editions: ["main"],
      }),
    )
    assert_true(
      created.exit_code().get() == 0,
      msg=ToJson::to_json(created).stringify(),
    )
    let warnings = async fn() {
      guard handle(Check(dir=project, no_build=true)) is Built(warnings~, ..) else {
        fail("check --no-build refused the project")
      }
      Array::from_fixed_array(warnings).filter(w => w.contains("upgrade"))
    }
    assert_eq(warnings(), [])
    let system = "\{project}/\{@project.design_system_path}"
    put(
      system,
      existing(system).unwrap().replace_all(old="#0A5FCC", new="#A8321F"),
    )
    let behind = warnings()
    assert_eq(behind.length(), 1)
    assert_true(
      behind[0].contains("`Sources/MarkaApp/DesignTokens.swift`") &&
      behind[0].contains("`Tests/MarkaAppTests/DesignTokensTests.swift`") &&
      behind[0].contains("`\{@core.binary} upgrade \{project}`"),
      msg=behind[0],
    )
    // `review request` finds the project by its `--system`.
    assert_eq(behind_system(system), Some(behind[0]))
    assert_eq(behind_system("\{root}/elsewhere.json"), None)
    let upgraded = handle(
      Upgrade(dir=project, verb=Apply(dry_run=false, resolved=[], replay=false)),
    )
    assert_true(
      upgraded.exit_code().get() == 0,
      msg=ToJson::to_json(upgraded).stringify(),
    )
    assert_eq(warnings(), [])
    assert_eq(behind_system(system), None)
    @fs.remove(root, recursive=true)
  })
}

///|
async test "check warns of each listing screenshot that names no scenario of the app, and readiness blocks on it" {
  @scratch.with_dir("listing", async fn(root) {
    let project = "\{root}/Kumys"
    let created = handle(
      New(dir=project, options={
        name: "Kumys",
        bundle_id: "com.example.kumys",
        summary: "",
        platforms: ["macOS"],
        locales: ["en"],
        editions: ["main"],
      }),
    )
    assert_true(
      created.exit_code().get() == 0,
      msg=ToJson::to_json(created).stringify(),
    )
    let warnings = async fn() {
      guard handle(Check(dir=project, no_build=true)) is Built(warnings~, ..) else {
        fail("check --no-build refused the project")
      }
      Array::from_fixed_array(warnings).filter(w => {
        w.contains(@project.listing_path)
      })
    }
    // The listing as `new` wrote it names the starter's own scenarios.
    assert_eq(warnings(), [])
    let path = "\{project}/\{@project.listing_path}"
    let listing = existing(path).unwrap()
    assert_true(listing.contains("\"add-item\""), msg=listing)
    // The starter's to-do flows gone, the listing still naming them.
    let starter = ["add-item", "edit-item", "complete-item"]
    put(
      path,
      starter.fold(init=listing, (text, s) => {
        text.replace_all(old="\"\{s}\"", new="\"gone-\{s}\"")
      }),
    )
    let stale = warnings()
    assert_eq(stale.length(), 3, msg=stale.join("\n"))
    for i, s in starter {
      assert_true(
        stale[i].contains("`gone-\{s}`") &&
        stale[i].contains("`main` in `en`") &&
        stale[i].contains("its core tasks' first"),
        msg=stale[i],
      )
    }
    let (_, _, gaps) = ready(project)
    let blocking = gaps.filter(g => {
      g.weight is Blocking && g.key.has_prefix("listing.main.en.screenshots.")
    })
    assert_eq(
      blocking.map(g => g.key),
      starter.map(s => "listing.main.en.screenshots.gone-\{s}"),
    )
    put(path, listing)
    assert_eq(warnings(), [])
    @fs.remove(root, recursive=true)
  })
}

///|
/// Prints the plural forms Foundation picks in each language it names, over
/// whole and decimal numbers, `<language> <form>…` a line: from a strings
/// file it writes under its argument.
let picked_forms : String =
  #|import Foundation
  #|
  #|let forms = ["zero", "one", "two", "few", "many", "other"]
  #|let root = URL(fileURLWithPath: CommandLine.arguments[1])
  #|let lproj = root.appendingPathComponent("en.lproj")
  #|try FileManager.default.createDirectory(at: lproj, withIntermediateDirectories: true)
  #|func rule(_ type: String) -> [String: Any] {
  #|    var n = ["NSStringFormatSpecTypeKey": "NSStringPluralRuleType", "NSStringFormatValueTypeKey": type]
  #|    for form in forms { n[form] = form }
  #|    return ["NSStringLocalizedFormatKey": "%#@n@", "n": n]
  #|}
  #|let rules = ["whole": rule("lld"), "decimal": rule(".1lf")]
  #|try PropertyListSerialization.data(fromPropertyList: rules, format: .xml, options: 0)
  #|    .write(to: lproj.appendingPathComponent("Localizable.stringsdict"))
  #|let bundle = Bundle(path: root.path)!
  #|let whole = bundle.localizedString(forKey: "whole", value: nil, table: nil)
  #|let decimal = bundle.localizedString(forKey: "decimal", value: nil, table: nil)
  #|let wholes = Array(0...110) + [1000, 10000, 1_000_000]
  #|let decimals = [0.0, 0.1, 0.5, 1.0, 1.1, 1.5, 2.0, 2.5, 5.5]
  #|let languages = Set(Locale.LanguageCode.isoLanguageCodes.map(\.identifier))
  #|    .union(Locale.availableIdentifiers.map { String($0.prefix { $0 != "_" && $0 != "-" }) })
  #|    .union(["iw", "ji", "mo", "sh", "tl"])
  #|for language in languages.sorted() {
  #|    let locale = Locale(identifier: language)
  #|    let picked = Set(wholes.map { String(format: whole, locale: locale, $0) }
  #|        + decimals.map { String(format: decimal, locale: locale, $0) })
  #|    print(([language] + forms.filter(picked.contains)).joined(separator: " "))
  #|}

///|
async test "undrawn names the plural forms Foundation never picks, in every language it names" {
  @scratch.with_dir("plural-forms", async fn(root) {
    put("\{root}/picked.swift", picked_forms)
    let ran = @process.run(
      "swift",
      ["\{root}/picked.swift", "\{root}/strings"],
      stdout=Collect,
    )
    let picked = ran
      .stdout_text()
      .trim()
      .split("\n")
      .map(l => l.split(" ").map(w => w.to_owned()).to_array())
      .to_array()
    // The cause: a count of 1 in Low German, whose `one` is never drawn.
    assert_true(picked.contains(["nds", "zero", "other"]))
    assert_true(picked.contains(["de", "zero", "one", "other"]))
    let forms = ["zero", "one", "two", "few", "many", "other"]
    let unit : Json = { "stringUnit": { "state": "translated", "value": "n" } }
    let plural = Json::object(Map::from_array(forms.map(f => (f, unit))))
    let languages = picked.map(l => l[0])
    let localizations = Json::object(
      Map::from_array(
        languages.map(l => (l, { "variations": { "plural": plural } })),
      ),
    )
    let catalog : Json = {
      "sourceLanguage": "en",
      "strings": { "n": { "localizations": localizations } },
    }
    let expected : Array[@project.Undrawn] = picked
      .map(l => @project.Undrawn::{
        locale: l[0],
        key: "n",
        forms: forms.filter(f => !l.contains(f)),
      })
      .filter(u => !u.forms.is_empty())
    let found = @project.undrawn(Some(catalog.stringify()), languages)
    // Each language that differs, not two lists of hundreds.
    assert_eq(found.filter(u => !expected.contains(u)), [])
    assert_eq(expected.filter(u => !found.contains(u)), [])
  })
}

///|
async test "inspect, upgrade and check tell of a plural form a locale never draws" {
  @scratch.with_dir("undrawn", async fn(root) {
    let project = "\{root}/Mohl"
    handle(
      New(dir=project, options={
        name: "Mohl",
        bundle_id: "com.example.mohl",
        summary: "",
        platforms: ["macOS"],
        locales: ["en", "nds", "de"],
        editions: ["main"],
      }),
    )
    |> ignore
    let path = "\{project}/Sources/MohlApp/Localizable.xcstrings"
    guard @json.parse(existing(path).unwrap_or("")) is Object(catalog) else {
      fail("the catalog is no object")
    }
    guard catalog.get("strings") is Some(Object(strings)) else {
      fail("the catalog has no strings")
    }
    let one : Json = {
      "stringUnit": { "state": "translated", "value": "%lld Deel" },
    }
    let other : Json = {
      "stringUnit": { "state": "translated", "value": "%lld Delen" },
    }
    let forms : Json = {
      "variations": { "plural": { "one": one, "other": other } },
    }
    strings["%lld parts left"] = {
      "localizations": { "nds": forms, "de": forms },
    }
    put(path, Json::object(catalog).stringify(indent=2))
    let expected : Array[@project.Undrawn] = [
      { locale: "nds", key: "%lld parts left", forms: ["one"], },
    ]
    guard handle(Inspect(dir=project, verdicts=None, captures=[], approved=[]))
      is Inspected(undrawn~, ..) else {
      fail("inspect answered no project")
    }
    assert_eq(Array::from_fixed_array(undrawn), expected)
    guard handle(
        Upgrade(
          dir=project,
          verb=Apply(dry_run=true, resolved=[], replay=false),
        ),
      )
      is Upgraded(undrawn~, ..) else {
      fail("upgrade answered no plan")
    }
    assert_eq(Array::from_fixed_array(undrawn), expected)
    guard handle(Check(dir=project, no_build=true)) is Built(warnings~, ..) else {
      fail("check refused the project")
    }
    assert_eq(
      Array::from_fixed_array(warnings).filter(w => w.contains("plural")),
      [
        "\"%lld parts left\": its plural form `one` in `nds` is never drawn, as the platform picks it there for no number; remove it from Sources/MohlApp/Localizable.xcstrings, and where that leaves `other` alone, word it so that no word agrees with the number (\"Parts left: %lld\")",
      ],
    )
  })
}

///|
/// Prints each language code Foundation has data for, a line each: of every
/// two- and three-letter code, those it takes for a language it lists, and
/// of those it names and lists or is given, any whose dates or direction are
/// not the fallback's. Then `nearest <code>` for each `<code>=<locale>` it is
/// given whose locale it has, in the script and region it takes the code to
/// be of. And `astray <code>-<script> <locale>` for each
/// `<code>-<script>=<locale>` whose locale it lacks, or has in another
/// script, where it has that locale's language in the script named.
let served_codes : String =
  #|import Foundation
  #|
  #|let day = Date(timeIntervalSince1970: 0)
  #|func date(_ id: String) -> String {
  #|    day.formatted(Date.FormatStyle(date: .complete, time: .omitted, locale: Locale(identifier: id)))
  #|}
  #|func full(_ id: String) -> [Substring] { Locale.Language(identifier: id).maximalIdentifier.split(separator: "-") }
  #|let given = CommandLine.arguments.dropFirst().map { $0.split(separator: "=").map(String.init) }
  #|let pairs = given.filter { !$0[0].contains("-") }
  #|let ids = Locale.availableIdentifiers
  #|let listed = Set(ids.compactMap { Locale(identifier: $0).language.languageCode?.identifier })
  #|let letters = "abcdefghijklmnopqrstuvwxyz".map(String.init)
  #|let two = letters.flatMap { a in letters.map { a + $0 } }
  #|let codes = two + two.flatMap { a in letters.map { a + $0 } }
  #|var served = Set(codes.filter { listed.contains(Locale(identifier: $0).language.languageCode?.identifier ?? "") })
  #|let fallback = date("qqq")
  #|let named = Set(Locale.LanguageCode.isoLanguageCodes.map(\.identifier)).union(pairs.map { $0[0] })
  #|    .union(["iw", "ji", "mo", "mol", "sh", "tl"])
  #|for code in named where date(code) != fallback
  #|    || Locale.Language(identifier: code).characterDirection == .rightToLeft { served.insert(code) }
  #|print(served.sorted().joined(separator: "\n"))
  #|let locales = Set(ids.map(full))
  #|for pair in pairs where locales.contains(full(pair[1])) && full(pair[0]).dropFirst() == full(pair[1]).dropFirst() {
  #|    print("nearest \(pair[0])")
  #|}
  #|let written = Set(locales.map { $0.prefix(2) })
  #|for pair in given where pair[0].contains("-") {
  #|    let near = full(pair[1])
  #|    let wanted = [near[0], full(pair[0])[1]]
  #|    if written.contains(wanted[...]) && !(locales.contains(near) && near.prefix(2) == wanted[...]) {
  #|        print("astray \(pair[0]) \(pair[1])")
  #|    }
  #|}

///|
/// Every two- and three-letter code.
fn every_code() -> Array[String] {
  let letters = "abcdefghijklmnopqrstuvwxyz".iter().map(c => "\{c}").collect()
  let codes = []
  for a in letters {
    for b in letters {
      codes.push(a + b)
      for c in letters {
        codes.push(a + b + c)
      }
    }
  }
  codes
}

///|
async test "locale_warnings names every language Foundation has no data for, and a nearest locale it has" {
  @scratch.with_dir("served", async fn(root) {
    let codes = every_code()
    // The locale each warning names, then the nearest, where it names one.
    let warnings = (locales : Array[String]) => {
      @project.locale_warnings(FixedArray::from_array(locales)).map(w => {
        w.split("`").map(p => p.to_owned()).to_array()
      })
    }
    let warned = warnings(codes)
    let near = warned.filter(w => w.length() > 3)
    // Each of those in each script the platform has two of for a language.
    let named = []
    for w in near {
      for script in ["Adlm", "Arab", "Cyrl", "Hans", "Hant", "Latn"] {
        named.push("\{w[1]}-\{script}")
      }
    }
    let scripted = warnings(named)
    put("\{root}/served.swift", served_codes)
    let ran = @process.run(
      "swift",
      [
        "\{root}/served.swift",
        ..[..near, ..scripted].map(w => "\{w[1]}=\{w[3]}"),
      ],
      stdout=Collect,
    )
    let lines = ran
      .stdout_text()
      .trim()
      .split("\n")
      .map(l => l.to_owned())
      .to_array()
    let served = lines.filter(l => !l.contains(" "))
    // The cause: Egyptian Arabic, whose nearest is Arabic's.
    assert_true(served.contains("ar") && !served.contains("arz"))
    // Each code that differs, not two lists of hundreds.
    let without = Map::from_array(warned.map(w => (w[1], true)))
    assert_eq(served.filter(c => without.contains(c)), [])
    let with_data = Map::from_array(served.map(c => (c, true)))
    assert_eq(
      codes.filter(c => !without.contains(c) && !with_data.contains(c)),
      [],
    )
    assert_eq(
      near.map(w => w[1]).filter(c => !lines.contains("nearest \{c}")),
      [],
    )
    assert_eq(lines.filter(l => l.has_prefix("astray ")), [])
  })
}

///|
/// Prints each language the system offers a person in one writing, which a
/// locale naming `Arab` for it draws in another face: that locale, the
/// language offered, and the one of `en` and that locale an app opens in for
/// a person who chose the language offered.
let naskh_codes : String =
  #|import AppKit
  #|let list = URL(fileURLWithPath: "/System/Library/PrivateFrameworks/IntlPreferences.framework/Resources/RenderableUILanguages.plist")
  #|let offered = try PropertyListSerialization.propertyList(from: Data(contentsOf: list), format: nil) as! [String]
  #|func face(_ language: String) -> String {
  #|    let words = NSAttributedString(string: "\u{628}", attributes: [
  #|        .font: NSFont.systemFont(ofSize: 17), NSAttributedString.Key(kCTLanguageAttributeName as String): language,
  #|    ])
  #|    let run = (CTLineGetGlyphRuns(CTLineCreateWithAttributedString(words)) as! [CTRun])[0]
  #|    return CTFontCopyPostScriptName((CTRunGetAttributes(run) as! [String: Any])[kCTFontAttributeName as String] as! CTFont) as String
  #|}
  #|for language in offered.sorted() {
  #|    let written = Locale.Language(identifier: language)
  #|    guard let code = written.languageCode?.identifier, ["Arab", "Aran"].contains(written.script?.identifier) else { continue }
  #|    let named = code + "-Arab"
  #|    if offered.contains(named) || face(named) == face(language) { continue }
  #|    print(named, language, Bundle.preferredLocalizations(from: ["en", named], forPreferences: [language])[0])
  #|}

///|
async test "locale_warnings names every language the system offers in Nastaliq and draws in Naskh where a locale names Arab" {
  @scratch.with_dir("naskh", async fn(root) {
    put("\{root}/naskh.swift", naskh_codes)
    let ran = @process.run("swift", ["\{root}/naskh.swift"], stdout=Collect)
    let said = ran
      .stdout_text()
      .trim()
      .split("\n")
      .map(l => l.to_owned())
      .to_array()
    // The cause: Punjabi in Pakistan, whose app opened in English.
    assert_true(said.contains("pa-Arab pa-Aran en"), msg=said.join("\n"))
    // Each language the platform has data for, as its warning reads.
    let warned = every_code().filter_map(code => {
      let named = "\{code}-Arab"
      guard @project.locale_warnings([code]).is_empty() &&
        @project.locale_warnings([named]) is [w] else {
        return None
      }
      let opens = if w.contains("opens in English") { "en" } else { named }
      Some("\{named} \{w.split("`").to_array()[3]} \{opens}")
    })
    assert_eq(warned, said)
  })
}

///|
/// Prints each of the languages it is given whose script the Mac draws in
/// one face, with the system's serif asked for and without. One Foundation
/// names no script of (an old code, `per`) it prints as `unknown`.
let sans_codes : String =
  #|import AppKit
  #|let sans = NSFont.systemFont(ofSize: 17)
  #|let serif = NSFont(descriptor: sans.fontDescriptor.withDesign(.serif)!, size: 17)!
  #|func face(_ s: String, _ font: NSFont) -> String {
  #|    CTFontCopyPostScriptName(CTFontCreateForString(font, s as CFString, CFRange(location: 0, length: s.utf16.count))) as String
  #|}
  #|var one: [String: Bool] = [:]
  #|for id in Locale.availableIdentifiers.sorted() {
  #|    guard let script = Locale(identifier: id).language.script?.identifier, one[script] == nil,
  #|          let used = NSLocale(localeIdentifier: id).object(forKey: .exemplarCharacterSet) as? CharacterSet,
  #|          let letter = (0x61...0x1FFFF).lazy.compactMap(Unicode.Scalar.init).first(where: { used.contains($0) && $0.properties.isAlphabetic && $0.properties.generalCategory != .nonspacingMark })
  #|    else { continue }
  #|    one[script] = face(String(letter), sans) == face(String(letter), serif)
  #|}
  #|for code in CommandLine.arguments.dropFirst() {
  #|    guard let script = Locale.Language(identifier: code).script?.identifier, let same = one[script] else { print("unknown \(code)"); continue }
  #|    if same { print(code) }
  #|}

///|
async test "serif_warning names every language whose script the Mac's serif draws in its sans" {
  @scratch.with_dir("serif", async fn(root) {
    // The languages the platform has data for, and Western Armenian.
    let codes = every_code().filter(c => {
      c == "hyw" || @project.locale_warnings([c]).is_empty()
    })
    put("\{root}/sans.swift", sans_codes)
    let ran = @process.run(
      "swift",
      ["\{root}/sans.swift", ..codes],
      stdout=Collect,
    )
    let lines = ran
      .stdout_text()
      .trim()
      .split("\n")
      .map(l => l.to_owned())
      .to_array()
    assert_true(lines.contains("hyw") && !lines.contains("el"))
    assert_eq(
      codes.filter(c => {
        !lines.contains("unknown \{c}") &&
        @project.serif_warning([c], [MacOS]) is Some(_)
      }),
      lines.filter(l => !l.has_prefix("unknown ")),
    )
  })
}

///|
async test "new warns of a locale the platform has no data for, and of one its serif has no face for" {
  @scratch.with_dir("unserved", async fn(root) {
    let warned = async fn(name : String, locales : FixedArray[String]) {
      guard handle(
          New(dir="\{root}/\{name}", options={
            name,
            bundle_id: "com.example.app",
            summary: "",
            platforms: ["macOS"],
            locales,
            editions: ["main"],
          }),
        )
        is Upgraded(warnings~, blocked=false, ..) else {
        fail("new wrote no project")
      }
      Array::from_fixed_array(warnings)
    }
    guard warned("Masri", ["en", "arz"]) is [w, _] else {
      fail("not one warning of `arz`'s data")
    }
    assert_true(w.contains("`arz`") && w.contains("`ar-EG`"), msg=w)
    assert_eq(warned("Known", ["en", "el", "de"]), [])
    guard warned("Bhatta", ["en", "pa-Arab"]).filter(w => w.contains("Naskh"))
      is [w] else {
      fail("not one warning of `pa-Arab`'s Naskh")
    }
    assert_true(w.contains("`pa-Aran`"), msg=w)
    guard warned("Badvasd", ["en", "hyw"]).filter(w => w.contains("serif"))
      is [w] else {
      fail("not one warning of `hyw`'s serif")
    }
    assert_true(w.contains("`hyw`"), msg=w)
  })
}
