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
    put(
      path,
      ["add-item", "edit-item", "complete-item"].fold(init=listing, (text, s) => {
        text.replace_all(old="\"\{s}\"", new="\"gone-\{s}\"")
      }),
    )
    let stale = warnings()
    assert_eq(stale.length(), 3, msg=stale.join("\n"))
    for i, s in ["add-item", "edit-item", "complete-item"] {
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
    assert_eq(blocking.map(g => g.key), [
      "listing.main.en.screenshots.gone-add-item", "listing.main.en.screenshots.gone-edit-item",
      "listing.main.en.screenshots.gone-complete-item",
    ])
    put(path, listing)
    assert_eq(warnings(), [])
    @fs.remove(root, recursive=true)
  })
}
