///|
/// A manifest of the starter on every platform, in English and Chinese.
fn manifest(name~ : String = "Todo") -> @project.Manifest {
  @project.Manifest::new(
    name~,
    bundle_id="com.example.todo",
    summary="A to-do list.",
    platforms=@design.Platform::all(),
    locales=["en", "zh-Hans"],
    editions=["main"],
  )
}

///|
/// The template's design system, read.
fn system() -> @tokens.DesignSystem raise {
  @tokens.read(@json.parse(@project.seed_design_system(manifest())))
}

///|
/// What a fresh write leaves on disk: each file's digest.
fn written(files : Array[@project.File]) -> Map[String, String] {
  Map::from_array(files.map(f => (f.path, @project.digest(f.content))))
}

///|
/// What a new project of `files` leaves untranslated: every file created.
fn untranslated_new(
  m : @project.Manifest,
  files : Array[@project.File],
) -> Array[@project.Untranslated] {
  @project.untranslated(m, files, @project.plan(files, None, Map([])).0, [])
}

///|
/// The action the plan takes on `path`.
fn action(steps : Array[@project.Step], path : String) -> @project.Action? {
  for s in steps {
    if s.path == path {
      return Some(s.action)
    }
  }
  None
}

///|
test "a new project creates every file, and a rerun changes none" {
  let files = @project.files(manifest(), system())
  let (steps, ledger) = @project.plan(files, None, Map([]))
  assert_true(steps.iter().all(s => s.action == Create))
  let (again, ledger2) = @project.plan(files, Some(ledger), written(files))
  assert_true(again.iter().all(s => s.action == Unchanged))
  assert_eq(ledger, ledger2)
}

///|
test "the template's name becomes the project's, in paths and text" {
  let files = @project.files(manifest(), system())
  assert_true(files.iter().all(f => !f.path.contains("TideStarter")))
  assert_true(files.iter().all(f => !f.content.contains("TideStarter")))
  assert_true(files.iter().any(f => f.path == "Sources/TodoApp/Model.swift"))
  assert_true(files.iter().any(f => f.path == "Sources/TideScene/Module.swift"))
}

///|
test "an edited file is kept; an untouched one is brought to the new build" {
  let old = @project.files(manifest(), system())
  let (_, ledger) = @project.plan(old, None, Map([]))
  let disk = written(old)
  disk["Sources/TodoApp/Screens.swift"] = @project.digest("my own screens")
  // The next build writes Model.swift and Screens.swift otherwise: an
  // untouched file is updated, an edited one in conflict.
  let new = old.map(f => {
    if f.path == "Sources/TodoApp/Model.swift" ||
      f.path == "Sources/TodoApp/Screens.swift" {
      @project.File::{ ..f, content: f.content + "// next build\n", }
    } else {
      f
    }
  })
  let (steps, next) = @project.plan(new, Some(ledger), disk)
  assert_eq(action(steps, "Sources/TodoApp/Model.swift"), Some(Update))
  assert_eq(action(steps, "Sources/TodoApp/Screens.swift"), Some(Conflict))
  // An edit where the build writes the same: kept.
  disk["Sources/TodoApp/Launch.swift"] = @project.digest("edited launch")
  let (steps, _) = @project.plan(new, Some(ledger), disk)
  assert_eq(action(steps, "Sources/TodoApp/Launch.swift"), Some(Kept))
  // The conflict keeps the ledger's old digest: it stays an edit until the
  // owner resolves it.
  assert_eq(
    next.digest_of("Sources/TodoApp/Screens.swift"),
    ledger.digest_of("Sources/TodoApp/Screens.swift"),
  )
}

///|
test "a resolved conflict is kept from then on" {
  let old = @project.files(manifest(), system())
  let (_, ledger) = @project.plan(old, None, Map([]))
  let disk = written(old)
  disk["Sources/TodoApp/Screens.swift"] = @project.digest("merged by hand")
  let new = old.map(f => {
    if f.path == "Sources/TodoApp/Screens.swift" {
      @project.File::{ ..f, content: f.content + "// next build\n", }
    } else {
      f
    }
  })
  let resolved = ledger.resolve(new, "Sources/TodoApp/Screens.swift").unwrap()
  let (steps, _) = @project.plan(new, Some(resolved), disk)
  assert_eq(action(steps, "Sources/TodoApp/Screens.swift"), Some(Kept))
  assert_eq(ledger.resolve(new, "no/such/file"), None)
}

///|
test "a file in the way that tide-xcode did not write is a conflict, never overwritten" {
  let files = @project.files(manifest(), system())
  let (steps, ledger) = @project.plan(
    files,
    None,
    Map([("Package.swift", @project.digest("someone else's"))]),
  )
  assert_eq(action(steps, "Package.swift"), Some(Conflict))
  assert_eq(ledger.digest_of("Package.swift"), None)
}

///|
test "a seed is the project's once written: edited, it is kept" {
  let files = @project.files(manifest(), system())
  let (_, ledger) = @project.plan(files, None, Map([]))
  let disk = written(files)
  let own = Map::from_array([
    (@project.design_system_path, "{\"my\": \"tokens\"}"),
    ("Sources/TodoApp/Localizable.xcstrings", "{}"),
    ("design/plan.md", "# Mine\n"),
  ])
  for path, text in own {
    disk[path] = @project.digest(text)
  }
  let files = @project.files(manifest(), system(), own~)
  let (steps, _) = @project.plan(files, Some(ledger), disk)
  assert_eq(action(steps, @project.design_system_path), Some(Unchanged))
  assert_eq(
    action(steps, "Sources/TodoApp/Localizable.xcstrings"),
    Some(Unchanged),
  )
  assert_eq(action(steps, "design/plan.md"), Some(Kept))
}

///|
/// The project's file at `path` among `files`.
fn content(files : Array[@project.File], path : String) -> String {
  files.filter(f => f.path == path)[0].content
}

///|
/// Each string of the catalog `text` and its localization in `locale`.
fn localized(text : String, locale : String) -> Array[(String, Json?)] raise {
  guard @json.parse(text) is Object(o) && o.get("strings") is Some(Object(s)) else {
    fail("no strings")
  }
  s
  .to_array()
  .map(kv => {
    guard kv.1 is Object(e) && e.get("localizations") is Some(Object(ls)) else {
      return (kv.0, None)
    }
    (kv.0, ls.get(locale))
  })
}

///|
test "a locale the template has no words for is written in English, to translate" {
  let m = @project.Manifest::{ ..manifest(), locales: ["en", "ja"], }
  assert_eq(m.problems(), [])
  let files = @project.files(m, system())
  let catalog = content(files, "Sources/TodoApp/Localizable.xcstrings")
  let strings = localized(catalog, "ja")
  assert_true(strings.length() > 0)
  for s in strings {
    let (key, ja) = s
    assert_eq(
      ja,
      Some({
        "stringUnit": { "state": "needs_review", "value": Json::string(key) },
      }),
    )
  }
  assert_false(catalog.contains("zh-Hans"))
  // The sample too: its source words, to be written as a person in Japan
  // writes them.
  let samples = localized(
    content(files, "Sources/TodoApp/Sample.xcstrings"),
    "ja",
  )
  assert_true(samples.length() > 0)
  for s in samples {
    let (key, ja) = s
    assert_eq(
      ja,
      Some({
        "stringUnit": { "state": "needs_review", "value": Json::string(key) },
      }),
    )
  }
  assert_eq(untranslated_new(m, files), [
    {
      locale: "ja",
      strings: strings.length(),
      samples: samples.length(),
      missing: [],
      untyped: [],
    },
  ])
  assert_eq(
    untranslated_new(manifest(), @project.files(manifest(), system())),
    [],
  )
  let ds = @tokens.read(
    @json.parse(content(files, @project.design_system_path)),
  )
  assert_eq(ds.locales(), ["en", "ja"])
}

///|
test "a locale added to the manifest is added to the catalog and design system, every edit kept" {
  let files = @project.files(manifest(), system())
  let (_, ledger) = @project.plan(files, None, Map([]))
  let path = "Sources/TodoApp/Localizable.xcstrings"
  // The owner's edits: a translation changed, a string of their own (in a
  // locale the manifest does not name too), a name not to translate, a token.
  let catalog = content(files, path)
    .replace(old="\"添加项目\"", new="\"新增项目\"")
    .replace(
      old="\"strings\": {",
      new="\"strings\" : {\"Water\": {\"localizations\": {\"zh-Hans\": {\"stringUnit\": {\"state\": \"translated\", \"value\": \"浇水\"}}, \"de\": {\"stringUnit\": {\"state\": \"translated\", \"value\": \"Gießen\"}}}}, \"Fern\": {\"shouldTranslate\": false},",
    )
  let design = content(files, @project.design_system_path).replace_all(
    old="#0A5FCC",
    new="#0A4FCC",
  )
  let own = Map::from_array([
    (path, catalog),
    (@project.design_system_path, design),
  ])
  let disk = written(files)
  for p, text in own {
    disk[p] = @project.digest(text)
  }
  let m = @project.Manifest::{ ..manifest(), locales: ["en", "zh-Hans", "fr"], }
  let next = @project.files(m, system(), own~)
  let (steps, _) = @project.plan(next, Some(ledger), disk)
  assert_eq(action(steps, path), Some(Update))
  assert_eq(action(steps, @project.design_system_path), Some(Update))
  let merged = content(next, path)
  let zh = localized(merged, "zh-Hans")
  let fr = localized(merged, "fr")
  let value = (strings : Array[(String, Json?)], key : String) => {
    strings.iter().find_first(s => s.0 == key).unwrap().1
  }
  assert_eq(
    value(zh, "Add Item"),
    Some({ "stringUnit": { "state": "translated", "value": "新增项目" } }),
  )
  assert_eq(
    value(zh, "Water"),
    Some({ "stringUnit": { "state": "translated", "value": "浇水" } }),
  )
  assert_eq(
    value(fr, "Water"),
    Some({ "stringUnit": { "state": "needs_review", "value": "Water" } }),
  )
  assert_eq(value(fr, "Fern"), None)
  assert_eq(
    value(localized(merged, "de"), "Water"),
    Some({ "stringUnit": { "state": "translated", "value": "Gießen" } }),
  )
  let on_disk = files
    .filter(f => {
      f.path.has_prefix("Sources/TodoApp/") && f.path.has_suffix(".swift")
    })
    .map(f => (f.path, f.content))
  assert_eq(@project.untranslated(m, next, steps, on_disk), [
    {
      locale: "fr",
      strings: fr.length() - 1,
      samples: localized(
        content(next, "Sources/TodoApp/Sample.xcstrings"),
        "fr",
      ).length(),
      missing: [],
      untyped: [],
    },
  ])
  let ds = content(next, @project.design_system_path)
  assert_true(ds.contains("#0A4FCC") && !ds.contains("#0A5FCC"))
  assert_eq(@tokens.read(@json.parse(ds)).locales(), ["en", "zh-Hans", "fr"])
  // Written once, a second upgrade finds nothing to add.
  let again = @project.files(
    m,
    system(),
    own=Map::from_array([(path, merged), (@project.design_system_path, ds)]),
  )
  assert_eq(content(again, path), merged)
  assert_eq(content(again, @project.design_system_path), ds)
}

///|
test "a key the written sources use that the project's catalog lacks is untranslated in each other locale, named" {
  let path = "Sources/TodoApp/Localizable.xcstrings"
  // The project's catalog, from a build before the sources used `Add Item`.
  let own = content(@project.files(manifest(), system()), path).replace(
    old="\"Add Item\"",
    new="\"Add Item (old)\"",
  )
  let next = @project.files(
    manifest(),
    system(),
    own=Map::from_array([(path, own)]),
  )
  assert_false(content(next, path).contains("\"Add Item\""))
  assert_eq(untranslated_new(manifest(), next), [
    {
      locale: "zh-Hans",
      strings: 1,
      samples: 0,
      missing: ["Add Item"],
      untyped: [],
    },
  ])
}

///|
test "a starter key the project's kept sources renamed is untranslated in no locale" {
  let path = "Sources/TodoApp/Localizable.xcstrings"
  let model = "Sources/TodoApp/Model.swift"
  let old = @project.files(manifest(), system())
  let (_, ledger) = @project.plan(old, None, Map([]))
  // The app renamed `Add Item` in its model and its catalog, translated.
  let renamed = (text : String) => {
    text.replace_all(old="\"Add Item\"", new="\"Add Mushroom\"")
  }
  let own = renamed(content(old, path))
  let sources = old
    .filter(f => {
      f.path.has_prefix("Sources/TodoApp/") && f.path.has_suffix(".swift")
    })
    .map(f => {
      (f.path, if f.path == model { renamed(f.content) } else { f.content })
    })
  let disk = written(old)
  disk[model] = @project.digest(renamed(content(old, model)))
  disk[path] = @project.digest(own)
  let next = @project.files(
    manifest(),
    system(),
    own=Map::from_array([(path, own)]),
  )
  let (steps, _) = @project.plan(next, Some(ledger), disk)
  assert_eq(action(steps, model), Some(Kept))
  assert_eq(@project.untranslated(manifest(), next, steps, sources), [])
  // A build that writes the model otherwise offers its text beside it:
  // the project's still holds no `Add Item`.
  let offered = next.map(f => {
    if f.path == model {
      @project.File::{ ..f, content: f.content + "// next build\n", }
    } else {
      f
    }
  })
  let (steps, _) = @project.plan(offered, Some(ledger), disk)
  assert_eq(action(steps, model), Some(Conflict))
  assert_eq(@project.untranslated(manifest(), offered, steps, sources), [])
}

///|
test "a locale is any Xcode names, and nothing else" {
  for l in ["ja", "fr", "pt-BR", "zh-Hans", "zh-Hant-TW", "es-419", "haw"] {
    let m = @project.Manifest::{ ..manifest(), locales: ["en", l], }
    assert_eq(m.problems(), [], msg=l)
  }
  for l in ["French", "en_US", "j", "pt-br", "zh-hans", "fr-", "a-b-c-d"] {
    let m = @project.Manifest::{ ..manifest(), locales: ["en", l], }
    assert_eq(m.problems().length(), 1, msg=l)
  }
}

///|
test "a new project starts with the starter's design plan, the project's to rewrite" {
  let plan = @project.files(manifest(), system()).filter(f => {
    f.path == "design/plan.md"
  })
  assert_eq(plan.length(), 1)
  assert_true(plan[0].ownership is Seed)
  assert_true(plan[0].content.has_prefix("# Design plan\n"))
  assert_true(plan[0].content.contains("## The signature"))
  // It writes a to-do's concepts, the starter the winner, each other lost
  // with its reason.
  for
    line in [
      "## Concepts", "A. A paper list on the fridge.", "B. ", "C. ", "- Follows: Reminders,",
      "A wins both its pairs, the starter, built.", "Judged by: a fresh model call",
      "- B lost:", "- C lost:",
    ] {
    assert_true(plan[0].content.contains(line), msg=line)
  }
  assert_true(
    plan[0].content.find("## Concepts").unwrap() <
    plan[0].content.find("## Layout").unwrap(),
  )
  // It answers what it asks of an app: the first screen, and each habit
  // it keeps with its reason, a to-do's.
  for
    line in [
      "- First screen, once it has content:", "- Kept: the check,", "- Kept: the line through a done title,",
      "- Kept: the empty pane beside the list,", "- Kept: the opened item read as a page",
      "it is the split view's sidebar, 280 pt wide, as rows of words",
    ] {
    assert_true(plan[0].content.contains(line), msg=line)
  }
}

///|
test "a deleted file stays deleted; a retired one is removed unless edited" {
  let files = @project.files(manifest(), system())
  let (_, ledger) = @project.plan(files, None, Map([]))
  let disk = written(files)
  disk.remove("Sources/TodoApp/Launch.swift")
  let fewer = files.filter(f => {
    f.path != "Sources/TodoApp/Scenarios.swift" &&
    f.path != "Sources/TodoApp/Screens.swift"
  })
  disk["Sources/TodoApp/Screens.swift"] = @project.digest("edited")
  let (steps, next) = @project.plan(fewer, Some(ledger), disk)
  assert_eq(action(steps, "Sources/TodoApp/Launch.swift"), Some(Deleted))
  assert_eq(action(steps, "Sources/TodoApp/Scenarios.swift"), Some(Retire))
  assert_eq(action(steps, "Sources/TodoApp/Screens.swift"), Some(Kept))
  assert_eq(next.digest_of("Sources/TodoApp/Scenarios.swift"), None)
  assert_eq(next.digest_of("Sources/TodoApp/Screens.swift"), None)
}

///|
test "the manifest reads back as written, and a wrong one names each problem" {
  let m = manifest()
  assert_eq(@project.Manifest::read(@json.parse(m.text())), m)
  assert_eq(m.problems(), [])
  let bad = @project.Manifest::{
    ..m,
    name: "9lives",
    bundle_id: "todo",
    locales: ["zh-Hans", "French"],
    editions: ["Main", "main", "main"],
    app_version: "1.x",
    build: 0,
  }
  assert_eq(bad.problems().length(), 8, msg=bad.problems().join("\n"))
  assert_eq(@project.Manifest::{ ..m, name: "SwiftUI", }.problems().length(), 1)
  assert_eq(@project.Manifest::{ ..m, platforms: [], }.problems().length(), 1)
}

///|
test "the string catalog and design system hold the manifest's locales and platforms" {
  let m = @project.Manifest::{
    ..manifest(),
    locales: ["en"],
    platforms: [@design.Platform::MacOS],
  }
  let files = @project.files(m, system())
  let catalog = files.filter(f => {
      f.path == "Sources/TodoApp/Localizable.xcstrings"
    })[0].content
  assert_false(catalog.contains("zh-Hans"))
  let ds = @tokens.read(@json.parse(@project.seed_design_system(m)))
  assert_eq(ds.check().filter(f => f.severity() == Error), [])
  assert_eq(@project.supported_locales(), ["en", "zh-Hans"])
}

///|
test "project.yml has a target per edition and platform, iPhone and iPad in one" {
  let m = @project.Manifest::{ ..manifest(), editions: ["main", "cn"], }
  let yaml = @project.project_yaml(m)
  for target in ["Todo-iOS:", "Todo-macOS:", "Todo-cn-iOS:", "Todo-cn-macOS:"] {
    assert_true(yaml.contains("\n  \{target}\n"), msg=target)
  }
  assert_true(yaml.contains("PRODUCT_BUNDLE_IDENTIFIER: com.example.todo.cn\n"))
  assert_true(yaml.contains("TARGETED_DEVICE_FAMILY: \"1,2\""))
  assert_true(yaml.contains("EDITION_CN"))
  let ipad = @project.project_yaml(@project.Manifest::{
    ..manifest(),
    platforms: [@design.Platform::IPadOS],
  })
  assert_true(ipad.contains("TARGETED_DEVICE_FAMILY: \"2\""))
  assert_false(ipad.contains("macOS:\n    type"))
}

///|
test "every app target declares each of the manifest's locales as the app's own" {
  let m = @project.Manifest::{
    ..manifest(),
    locales: ["en", "ur", "pt-BR"],
    editions: ["main", "cn"],
  }
  let files = @project.files(m, system())
  guard files.iter().find_first(f => f.path == "App/Info.plist") is Some(info) else {
    fail("no App/Info.plist")
  }
  let declared = info.content
    .split("<string>")
    .drop(1)
    .map(s => s.split("</string>").head().unwrap().to_owned())
    .collect()
  assert_eq(declared, ["en", "ur", "pt-BR"])
  let named = @project.project_yaml(m)
    .split("INFOPLIST_FILE: App/Info.plist\n")
    .count() -
    1
  assert_eq(named, @project.targets(m).length())
}

///|
test "the template's DesignTokens.swift and its test are what its design system writes" {
  let system = @tokens.read(
    @json.parse(@project.template_text(@project.design_system_path)),
  )
  assert_eq(
    system.swift(),
    @project.template_text("Sources/TideStarterApp/DesignTokens.swift"),
  )
  assert_eq(
    system.swift_test("TideStarterApp"),
    @project.template_text("Tests/TideStarterAppTests/DesignTokensTests.swift"),
  )
}

///|
test "a new project's contrast pair may name footnote and subheadline, the sizes help screens prescribes" {
  for text in ["footnote", "subheadline"] {
    let design = @project.template_text(@project.design_system_path).replace(
      old="\"contrast\": [",
      new="\"contrast\": [\n    { \"foreground\": \"text.onAccent\", \"background\": \"accent.fill\", \"text\": \"\{text}\" },",
    )
    assert_eq(@tokens.read(@json.parse(design)).check().length(), 0)
  }
}

///|
test "no check names a simulator, on any platform" {
  for
    platforms in [
      [@design.Platform::IOS],
      [IPadOS],
      [MacOS],
      [IOS, IPadOS, MacOS],
    ] {
    let m = @project.Manifest::new(
      name="Todo",
      bundle_id="com.example.todo",
      summary="",
      platforms~,
      locales=["en"],
      editions=["main", "cn"],
    )
    let checks = @project.checks("Todo", m)
    assert_true(checks.iter().all(c => !@project.simulated(c)))
    assert_true(checks.iter().all(c => !c.contains("-sdk")))
  }
  assert_true(
    @project.simulated(["xcodebuild", "-destination", "platform=iOS Simulator"]),
  )
  assert_true(@project.simulated(["xcrun", "simctl", "boot"]))
  assert_true(@project.simulated(["simhangar", "lease"]))
}

///|
test "the next build raises the build, and the app version as asked; never lower" {
  let m = @project.Manifest::new(
    name="Todo",
    bundle_id="com.example.todo",
    summary="",
    platforms=[MacOS],
    locales=["en"],
    editions=["main"],
  )
  let m = { ..m, app_version: "1.4.2", build: 9, }
  let next = (bump, to) => {
    match m.next(bump~, to~) {
      Ok(n) => "\{n.app_version} (\{n.build})"
      Err(e) => e
    }
  }
  assert_eq(next(None, None), "1.4.2 (10)")
  assert_eq(next(Some(@project.Bump::Major), None), "2.0.0 (10)")
  assert_eq(next(Some(Minor), None), "1.5.0 (10)")
  assert_eq(next(Some(Patch), None), "1.4.3 (10)")
  assert_eq(next(None, Some("1.5")), "1.5 (10)")
  assert_true(next(None, Some("1.4.1")).contains("lower"))
  assert_true(next(None, Some("v2")).contains("not one to three integers"))
}

///|
test "the asset catalog's accent and the icon's fill are the design system's accent, in each appearance" {
  let m = @project.Manifest::new(
    name="Todo",
    bundle_id="com.example.todo",
    summary="",
    platforms=[IOS, MacOS],
    locales=["en"],
    editions=["main"],
  )
  let text = @project.template_text(@project.design_system_path)
  let system = @tokens.read(@json.parse(text))
  let content_of = (system, path : String) => {
    guard @project.files(m, system).iter().find_first(f => f.path == path)
      is Some(f) else {
      fail("no \{path}")
    }
    f.content
  }
  let content = path => content_of(system, path)
  let accent_path = "App/Assets.xcassets/AccentColor.colorset/Contents.json"
  let accent = content(accent_path)
  assert_true(accent.contains("\"red\": \"0x0A\""), msg=accent)
  assert_true(accent.contains("\"blue\": \"0xCC\""), msg=accent)
  // On a Mac the accent's fill in each appearance, which AppKit puts a
  // selected row's white text on.
  let shown = (accent : String) => {
    guard @json.parse(accent) is { "colors": Array(colors), .. } else {
      fail(accent)
    }
    colors.map(c => {
      guard c
        is {
          "color": { "components": { "red": String(red), .. }, .. },
          "idiom": String(idiom),
          ..
        } else {
        fail(c.stringify())
      }
      "\{idiom} \{red}\{if c is { "appearances": _, .. } { " dark" } else { "" }}"
    })
  }
  assert_eq(shown(accent), [
    "universal 0x0A", "universal 0x64 dark", "mac 0x0A", "mac 0x0A dark",
  ])
  // A fill that is the accent, or none, gives the Mac no color of its own.
  for
    fill in [
      "\"accent.fill\": { \"light\": \"#0A5FCC\", \"dark\": \"#64B0FF\" }", "\"accent.other\": { \"light\": \"#0A5FCC\", \"dark\": \"#0A5FCC\" }",
    ] {
    let same = @tokens.read(
      @json.parse(
        text.replace(
          old="\"accent.fill\": { \"light\": \"#0A5FCC\", \"dark\": \"#0A5FCC\" }",
          new=fill,
        ),
      ),
    )
    assert_eq(shown(content_of(same, accent_path)), [
      "universal 0x0A", "universal 0x64 dark",
    ])
  }
  let icon = content("App/AppIcon.icon/icon.json")
  assert_true(
    icon.contains("extended-srgb:0.03922,0.37255,0.80000,1.00000"),
    msg=icon,
  )
  assert_true(
    content("App/AppIcon.icon/Assets/glyph.svg").contains(">T</text>"),
  )
  let yaml = content("project.yml")
  assert_true(yaml.contains("ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon"))
  assert_true(
    yaml.contains("ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME: AccentColor"),
  )
  // A design system without an accent: no color, no icon, nothing named.
  let bare = @tokens.read(
    @json.parse(text.replace(old="\"accent\"", new="\"accent2\"")),
  )
  let files = @project.files(m, bare)
  assert_true(files.iter().all(f => !f.path.contains("AccentColor")))
  assert_true(files.iter().all(f => !f.path.contains("AppIcon")))
  assert_true(
    files
    .iter()
    .all(f => f.path != "project.yml" || !f.content.contains("AppIcon")),
  )
}

///|
test "the listing is held to App Store Connect's limits, keywords counted in bytes" {
  let m = @project.Manifest::new(
    name="Todo",
    bundle_id="com.example.todo",
    summary="",
    platforms=[IOS],
    locales=["en", "zh-Hans"],
    editions=["main"],
  )
  fn text(name : String, keywords : String) -> Json {
    {
      "name": Json::string(name),
      "subtitle": "",
      "description": "A list.",
      "keywords": Json::string(keywords),
      "promotional_text": "",
      "whats_new": "",
      "screenshots": ["complete-item"],
    }
  }
  fn listing(en : Json, zh : Json?) -> Json {
    let locales : Map[String, Json] = { "en": en }
    if zh is Some(zh) {
      locales["zh-Hans"] = zh
    }
    {
      "kind": "tide-xcode.listing",
      "version": 1,
      "privacy_url": "https://example.com/p",
      "support_url": "example.com/s",
      "marketing_url": "",
      "editions": { "main": Json::object(locales) },
    }
  }
  let keys = (json : Json) => @project.read_listing(m, json).0.map(g => g.key)
  // 34 CJK characters are 102 bytes: over keywords' 100.
  let cjk = "待办".repeat(17)
  assert_eq(
    keys(listing(text("Todo", "todo,list"), Some(text("待办", cjk)))),
    ["listing.support_url", "listing.main.zh-Hans.keywords"],
  )
  assert_eq(keys(listing(text("T", ""), Some(text("A".repeat(31), "todo")))), [
    "listing.support_url", "listing.main.en.name", "listing.main.zh-Hans.name",
  ])
  assert_eq(keys(listing(text("Todo", ""), None)), [
    "listing.support_url", "listing.main.zh-Hans",
  ])
  assert_eq(@project.store_locale("en"), "en-US")
  let team = { ..m, team: Some("abc"), }.problems()
  assert_true(team.iter().any(p => p.contains("no Team ID")))
  assert_true({ ..m, team: Some("ABCDE12345"), }.problems().is_empty())
}

///|
test "screenshots: each scenario the listing names, in each edition and locale, on each display the platforms require, 1 to 10 of them" {
  let m = { ..manifest(), editions: ["main", "pro"], }
  fn listing(names : Array[String]) -> Json {
    let text : Json = {
      "name": "Todo",
      "subtitle": "",
      "description": "A list.",
      "keywords": "",
      "promotional_text": "",
      "whats_new": "",
      "screenshots": ToJson::to_json(names),
    }
    let locales : Json = { "en": text, "zh-Hans": text }
    {
      "kind": "tide-xcode.listing",
      "version": 1,
      "privacy_url": "https://example.com/p",
      "support_url": "https://example.com/s",
      "marketing_url": "",
      "editions": { "main": locales },
    }
  }
  let shots = @project.read_listing(m, listing(["complete-item", "detail"])).1
  // `pro` is missing from the listing: a listing gap, no shot.
  assert_eq(shots.length(), 1 * 2 * 5 * 2)
  assert_eq(
    shots[0].path,
    "store/screenshots/main/en/iphone-6.3/01-complete-item.png",
  )
  assert_eq(shots[1].path, "store/screenshots/main/en/iphone-6.3/02-detail.png")
  // Each display's points times its scale is a size App Store Connect takes.
  for d in @project.displays(m) {
    assert_true(
      d.accepted.contains((d.width * d.scale, d.height * d.scale)),
      msg=d.id,
    )
  }
  assert_eq(@project.displays(m).map(d => d.id), [
    "iphone-6.3", "iphone-duo-outer", "iphone-duo-inner", "ipad-13", "mac",
  ])
  // iPhone Duo folded and unfolded, at App Store Connect's sizes, drawn in
  // the Duo's own simulator.
  let duo = @project.displays(m).filter(d => d.device == "iPhone Duo")
  assert_eq(duo.map(d => (d.width * d.scale, d.height * d.scale)), [
    (1398, 2034),
    (2853, 2007),
  ])
  assert_true(duo.iter().all(d => d.platform is IOS))
  // No approval waits for them; every other display's does.
  assert_eq(@project.displays(m).filter(d => !d.approved).map(d => d.id), [
    "iphone-duo-outer", "iphone-duo-inner",
  ])
  assert_eq(@project.displays({ ..m, platforms: [MacOS], }).map(d => d.id), [
    "mac",
  ])
  assert_eq(
    ToJson::to_json(shots[0].variant()).stringify(),
    (
      #|{"id":"iphone-6.3-en","platform":"iPhone","width":393,"height":852,"dark":false,"textSize":"large","locale":"en"}
    ),
  )
  let keys = (json : Json) => {
    @project.read_listing(m, json).0
    .map(g => g.key)
    .filter(k => k.has_suffix("screenshots"))
  }
  assert_eq(keys(listing(["a"])), [])
  assert_eq(keys(listing([])), [
    "listing.main.en.screenshots", "listing.main.zh-Hans.screenshots",
  ])
  assert_eq(keys(listing(Array::make(11, "a"))), [
    "listing.main.en.screenshots", "listing.main.zh-Hans.screenshots",
  ])
}

///|
test "a listing screenshot naming no scenario the app declares blocks, once for each edition and locale, its fix the core tasks' scenarios first" {
  let m = { ..manifest(), platforms: [MacOS], }
  let text : Json = {
    "name": "Kumys",
    "description": "A list.",
    "screenshots": ["add-item", "list-loaded", "edit-item"],
  }
  let listing : Json = {
    "kind": "tide-xcode.listing",
    "version": 1,
    "privacy_url": "https://example.com/p",
    "support_url": "https://example.com/s",
    "editions": { "main": { "en": text, "zh-Hans": text } },
  }
  let shots = @project.read_listing(m, listing).1
  let scenarios = (ids : Array[String]) => {
    [
      (
        "Sources/KumysApp/Scenarios.swift",
        ids.map(id => "Scenario(\"\{id}\")").join("\n"),
      ),
    ]
  }
  let core = {
    ..m,
    core_flows: [{ ..@project.starter_flows()[0], scenarios: ["list-loaded"], }],
  }
  let gaps = @project.unnamed_screenshots(
    core,
    shots,
    scenarios(["detail", "list-loaded"]),
  )
  assert_eq(gaps.map(g => g.key), [
    "listing.main.en.screenshots.add-item", "listing.main.en.screenshots.edit-item",
    "listing.main.zh-Hans.screenshots.add-item", "listing.main.zh-Hans.screenshots.edit-item",
  ])
  assert_true(gaps.iter().all(g => g.weight is Blocking))
  assert_eq(
    gaps[0].message,
    "the listing of `main` in `en` names the screenshot `add-item`, which no scenario of the app declares: `release screenshots` cannot draw it",
  )
  assert_eq(
    gaps[0].fix,
    "name a scenario the app has under `screenshots` in store/listing.json, its core tasks' first: `list-loaded`, `detail`",
  )
  // A listing naming the app's own scenarios has no such gap.
  assert_eq(
    @project.unnamed_screenshots(
      core,
      shots,
      scenarios(["add-item", "edit-item", "list-loaded"]),
    ),
    [],
  )
}

///|
test "a screenshot missing, of a size App Store Connect does not take, with alpha, or drawn by another platform's host blocks; none taken yet is pending" {
  let m = { ..manifest(), platforms: [MacOS], locales: ["en"], }
  let text : Json = {
    "name": "Todo",
    "description": "A list.",
    "screenshots": ["complete-item", "detail"],
  }
  let listing : Json = {
    "kind": "tide-xcode.listing",
    "version": 1,
    "editions": { "main": { "en": text } },
  }
  let shots = @project.read_listing(m, listing).1
  assert_eq(shots.length(), 2)
  let gaps = (
    shots : Array[@project.Shot],
    drawn : Map[String, (Int32, Int32, Bool, String?)],
  ) => {
    @project.screenshot_gaps(
      shots,
      Some(path => drawn.get(path)),
      today="2026-12-18",
    ).map(g => (g.key, g.weight))
  }
  let first = shots[0].path
  let second = shots[1].path
  assert_eq(
    gaps(
      shots,
      Map::from_array([
        (first, (2880, 1800, false, Some("macOS"))),
        (second, (1440, 900, false, Some("macOS"))),
      ]),
    ),
    [],
  )
  assert_eq(
    gaps(
      shots,
      Map::from_array([
        (first, (2880, 1800, false, Some("macOS"))),
        (second, (786, 1704, false, Some("macOS"))),
      ]),
    ),
    [("store.screenshots.main.en.mac.detail", Blocking)],
  )
  assert_eq(
    gaps(shots, Map::from_array([(second, (2880, 1800, true, Some("macOS")))])),
    [
      ("store.screenshots.main.en.mac.complete-item", Blocking),
      ("store.screenshots.main.en.mac.detail", Blocking),
    ],
  )
  assert_eq(
    @project.screenshot_gaps(shots, None, today="2026-12-18").map(g => {
      (g.key, g.weight)
    }),
    [("store.screenshots", Pending)],
  )
  // An iPhone screenshot counts only drawn by the iOS host: one an AppKit
  // run left at its path, or naming no host, blocks at App Store
  // Connect's size.
  let all = @project.read_listing({ ..m, platforms: [IOS], }, listing).1
  // iPhone Duo's displays are advised until App Store Connect requires
  // them, and block from that day.
  let duo = all.filter(s => s.display.device == "iPhone Duo")
  assert_eq(duo.length(), 4)
  let advised = @project.screenshot_gaps(
    duo,
    Some(_ => None),
    today="2027-03-31",
  )
  assert_true(advised.iter().all(g => g.weight is Advised))
  assert_true(
    advised[0].message.contains("requires it from 2027-04-01"),
    msg=advised[0].message,
  )
  assert_true(
    @project.screenshot_gaps(duo, Some(_ => None), today="2027-04-01")
    .iter()
    .all(g => g.weight is Blocking && !g.message.contains("requires it from")),
  )
  assert_eq(
    gaps(
      duo,
      Map::from_array(
        duo.map(s => {
          (
            s.path,
            (s.display.width * 3, s.display.height * 3, false, Some("iOS")),
          )
        }),
      ),
    ),
    [],
  )
  let phone = all.filter(s => s.display.device == "iPhone")
  let size = (host : String?) => (1179, 2556, false, host)
  assert_eq(
    gaps(
      phone,
      Map::from_array([
        (phone[0].path, size(Some("macOS"))),
        (phone[1].path, size(None)),
      ]),
    ),
    [
      ("store.screenshots.main.en.iphone-6.3.complete-item", Blocking),
      ("store.screenshots.main.en.iphone-6.3.detail", Blocking),
    ],
  )
  let historical = @project.screenshot_gaps(
    phone,
    Some(_ => Some(size(Some("macOS")))),
    today="2026-12-18",
  )
  assert_true(
    historical[0].message.contains(
      "is an iPhone screen the macOS host drew, where only an iOS host renders iOS",
    ),
    msg=historical[0].message,
  )
  assert_eq(
    gaps(
      phone,
      Map::from_array([
        (phone[0].path, size(Some("iOS"))),
        (phone[1].path, size(Some("iOS"))),
      ]),
    ),
    [],
  )
}

///|
test "a PNG's size and alpha are read from its header" {
  let header = (colour : Byte) => {
    let b = Bytes::makei(26, _ => b'\x00')
    let png = b"\x89PNG\r\n\x1a\n\x00\x00\x00\x0dIHDR\x00\x00\x04\x9b\x00\x00\x09\xfc\x08"
    Bytes::makei(26, i => {
      if i < png.length() {
        png[i]
      } else if i == 25 {
        colour
      } else {
        b[i]
      }
    })
  }
  assert_eq(@project.png_size(header(b'\x02')), Some((1179, 2556, false)))
  assert_eq(@project.png_size(header(b'\x06')), Some((1179, 2556, true)))
  assert_eq(@project.png_size(b"GIF89a, not a PNG at all"), None)
  // A PNG's signature with another chunk first is no header to read.
  let other = header(b'\x02')
  assert_eq(
    @project.png_size(
      Bytes::makei(26, i => {
        if i >= 12 && i < 16 {
          b"IDAT"[i - 12]
        } else {
          other[i]
        }
      }),
    ),
    None,
  )
}

///|
/// A replay record of the scenarios `scenarios`, as `tide-host replay`
/// writes it.
fn replay_of(scenarios : Array[Json]) -> Array[@project.Replayed] raise {
  let record : Json = {
    "prototype": "Todo",
    "revision": "abc",
    "host": "macOS",
    "scenarios": Json::array(scenarios),
  }
  @project.read_replay(
    @hostwire.read(record.stringify(), "the replay"),
    on=MacOS,
  )
}

///|
/// One scenario of a replay record: `rows` its rows' ids, `draft` the
/// state's draft.
fn scenario(id : String, rows~ : Array[String], draft~ : String = "") -> Json {
  {
    "id": Json::string(id),
    "title": "A title",
    "screen": "list",
    "ends": "list",
    "expect": [{ "screen": "list" }],
    "failures": [],
    "run": { "state": { "draft": Json::string(draft) }, "world": { "now": 0 } },
    "elements": Json::array(
      rows.map(r => {
        "id": Json::string(r),
        "role": "row",
        "label": Json::string(r),
      }),
    ),
  }
}

///|
test "a replay compared with itself changes nothing; each difference in a scenario's semantics is named" {
  let before = replay_of([
    scenario("list", rows=["a", "b"]),
    scenario("gone", rows=[]),
  ])
  assert_eq(@project.compare_replays(before, before), [])
  let after = replay_of([
    scenario("list", rows=["a", "c"], draft="x"),
    scenario("new", rows=[]),
  ])
  let changed = @project.compare_replays(before, after)
  assert_eq(changed.map(c => c.scenario), ["list", "new", "gone"])
  assert_eq(changed[0].what, [
    "reaches state.draft: \"\" → \"x\"", "element `b` (row) is no longer shown",
    "element `c` (row \"c\") is shown",
  ])
  assert_eq(changed[1].what, ["is declared: no replay before had it"])
  assert_eq(changed[2].what, ["is no longer declared"])
}

///|
test "a title is no semantics; an order, a screen and a new failure are" {
  let before = replay_of([scenario("list", rows=["a", "b"])])
  guard scenario("list", rows=["b", "a"]) is Object(o) else {
    fail("no object")
  }
  o["title"] = "Another title"
  o["ends"] = "detail"
  o["failures"] = ["row items are [b, a], not [a, b]"]
  let changed = @project.compare_replays(before, replay_of([Json::object(o)]))
  assert_eq(changed.map(c => c.what), [
    [
      "ends on `detail`, was `list`", "fails: row items are [b, a], not [a, b]",
      "the elements are shown in another order: b, a",
    ],
  ])
  guard scenario("list", rows=[]) is Object(o) else { fail("no object") }
  o["title"] = "Another title"
  assert_eq(
    @project.compare_replays(
      replay_of([scenario("list", rows=[])]),
      replay_of([Json::object(o)]),
    ),
    [],
  )
}

///|
test "a replay record with a field the host does not write is refused" {
  let bad : Json = {
    "prototype": "Todo",
    "revision": "abc",
    "host": "macOS",
    "scenarios": [],
    "extra": 1,
  }
  let read = Ok(
    (@hostwire.read(bad.stringify(), "the replay") : @hostwire.ReplayRecord),
  ) catch {
    e => Err(e)
  }
  assert_true(read is Err(@input.UnknownField(_)))
}

///|
test "a replay is read only as the host it was asked of: another's is refused, and one naming none does not read" {
  let record = (host : String) => @hostwire.ReplayRecord::{
    host_build: None,
    prototype: "Todo",
    revision: "abc",
    host,
    scenarios: [],
  }
  assert_eq(@project.read_replay(record("iOS"), on=IPadOS), [])
  let read = Ok(@project.read_replay(record("macOS"), on=IOS)) catch {
    e => Err(e)
  }
  guard read is Err(@input.BadInput(why)) else { fail("read without refusal") }
  assert_true(why.contains("asked of the iOS host"), msg=why)
  let unnamed : Json = {
    "prototype": "Todo",
    "revision": "abc",
    "scenarios": [],
  }
  let read = Ok(
    (@hostwire.read(unnamed.stringify(), "the replay") : @hostwire.ReplayRecord),
  ) catch {
    e => Err(e)
  }
  assert_true(read is Err(@input.BadInput(_)))
}

///|
test "every run over a project's scenes is partitioned by the hosts its platforms need, each on its own host" {
  let m = manifest()
  assert_eq(m.hosts(), [IOS, MacOS])
  assert_eq({ ..m, platforms: [MacOS, IPadOS], }.hosts(), [MacOS, IOS])
  assert_eq({ ..m, platforms: [IPadOS], }.hosts(), [IOS])
  // A host draws the variants of the project's platforms alone: no iPad
  // capture without iPadOS.
  let m = { ..m, platforms: [IOS, MacOS], }
  for platform in @design.Platform::all() {
    let argv = @project.host("/h", {}, "/p", m, "replay", on=platform, extra=[
      "--out", "o",
    ])
    assert_eq(argv[argv.length() - 6:].to_owned(), [
      "--targets",
      "iOS,macOS",
      "--platform",
      platform.host().name(),
      "--out",
      "o",
    ])
  }
}

///|
test "a change replayed on two hosts names the host of each difference; on one, as before" {
  let before = replay_of([scenario("list", rows=["a"])])
  let after = replay_of([scenario("list", rows=["b"])])
  let one = @project.compare_hosts([(MacOS, before)], [(MacOS, after)])
  assert_eq(one, @project.compare_replays(before, after))
  let two = @project.compare_hosts([(IOS, before), (MacOS, before)], [
    (IOS, after),
    (MacOS, before),
  ])
  assert_eq(two.map(c => c.scenario), ["list"])
  assert_true(
    two[0].what.iter().all(w => w.has_prefix("on the iOS host: ")),
    msg=two[0].what.join("; "),
  )
}

///|
test "evidence: each display the platforms require, in each appearance and locale, the text sizes only where text scales" {
  let ids = @project.evidence_variants(manifest(), system()).map(v => v.1.id)
  // The template's system: light and dark, English and Chinese, `large`
  // and `accessibility3`.
  assert_eq(ids.length(), 8 + 8 + 8 + 8 + 4)
  assert_true(ids.contains("iphone-6.3-dark-zh-Hans-accessibility3"))
  // iPhone Duo folded and unfolded, each a variant of its own, drawn in
  // the Duo's simulator.
  assert_true(ids.contains("iphone-duo-outer-light-en-large"))
  assert_true(ids.contains("iphone-duo-inner-dark-zh-Hans-accessibility3"))
  assert_eq(
    @project.evidence_variants(manifest(), system())
    .filter(v => v.1.platform == "iPhone Duo")
    .length(),
    16,
  )
  assert_true(ids.contains("ipad-13-light-en-large"))
  assert_true(ids.contains("mac-dark-zh-Hans-large"))
  assert_false(ids.contains("mac-light-en-accessibility3"))
  let mac = @project.Manifest::{ ..manifest(), platforms: [MacOS], }
  assert_eq(@project.evidence_variants(mac, system()).length(), 4)
  // A device's screen is its display's size, a Mac's window the one the
  // app opens at; a store screenshot of it stays the display's.
  let sized = @project.evidence_variants(manifest(), system()).map(v => {
    (v.0.platform, v.1.width.to_int(), v.1.height.to_int())
  })
  let (width, height) = system().window()
  assert_true((width, height) != (1440, 900))
  assert_true(sized.contains((IOS, 393, 852)))
  assert_true(sized.contains((IOS, 466, 678)))
  assert_true(sized.contains((IOS, 951, 669)))
  for s in sized {
    assert_true(s.0 != MacOS || s == (MacOS, width, height))
  }
  assert_true(
    @project.files(manifest(), system())
    .iter()
    .any(f => {
      f.path.has_prefix("App/") &&
      f.content.contains(".defaultSize(DesignTokens.Window.size)")
    }),
  )
}

///|
/// One capture of the starter's list as `host` drew it in `variant`: its
/// bar, title `Items`, a prominent `Add` and its container.
fn host_capture(variant : String, host : String) -> @hostwire.Capture {
  let c : @hostwire.Capture = {
    path: "/tmp/x.png",
    sha256: "ab12",
    width: 786,
    height: 1704,
    scale: 2,
    session: "s",
    scenario: "list-loaded",
    screen: "list",
    variant,
    platform: "iPhone",
    right_to_left: None,
    host,
    presentation: { focus: None, scroll: None, },
    revision: "r1",
    semantics: [{ id: "add", role: "button", label: "Add", }],
    elements: Some([
      {
        id: "navigation-bar",
        role: "toolbar",
        label: None,
        text: None,
        prompt: None,
        value: None,
        frame: [0, 0, 393, 96],
        enabled: true,
        prominent: false,
        heading: false,
        selected: false,
        part: false,
        multiline: false,
        truncated: false,
        cut: None,
        broken: None,
        covered: None,
        overlaps: None,
        under: None,
        hidden: None,
        hit: None,
        symbol: None,
        background: None,
        points: None,
        largest: None,
        weight: None,
        foreground: None,
      },
      {
        id: "navigation-title",
        role: "text",
        label: Some("Items"),
        text: Some("Items"),
        prompt: None,
        value: None,
        frame: [16, 52, 87, 41],
        enabled: true,
        prominent: false,
        heading: true,
        selected: false,
        part: false,
        multiline: false,
        truncated: false,
        cut: None,
        broken: None,
        covered: None,
        overlaps: None,
        under: None,
        hidden: None,
        hit: None,
        symbol: None,
        background: Some("#F2F2F7"),
        points: Some(34),
        largest: Some(96),
        weight: Some("bold"),
        foreground: Some("#000000"),
      },
      {
        id: "add",
        role: "button",
        label: Some("Add"),
        text: None,
        prompt: Some("Name"),
        value: Some("Empty"),
        frame: [344, 100, 33, 44],
        enabled: false,
        prominent: true,
        heading: false,
        selected: false,
        part: false,
        multiline: true,
        truncated: true,
        cut: Some("right"),
        broken: Some(true),
        covered: Some(true),
        overlaps: Some([{ words: "Add", over: "Name", element: Some("text"), }]),
        under: Some([{ words: "Add", over: "Save", element: Some("button"), }]),
        hidden: Some(true),
        hit: Some([0, 100, 393, 44]),
        symbol: Some([354, 115, 13, 14]),
        background: None,
        points: None,
        largest: None,
        weight: None,
        foreground: None,
      },
      {
        id: "container",
        role: "container",
        label: None,
        text: None,
        prompt: None,
        value: None,
        frame: [0, 0, 393, 852],
        enabled: true,
        prominent: false,
        heading: false,
        selected: false,
        part: false,
        multiline: false,
        truncated: false,
        cut: None,
        broken: None,
        covered: None,
        overlaps: None,
        under: None,
        hidden: None,
        hit: None,
        symbol: None,
        background: Some("#F2F2F7"),
        points: None,
        largest: None,
        weight: None,
        foreground: None,
      },
    ]),
    approximations: [],
    runtime: None,
    undrawn: None,
    beyond: None,
    mapless: None,
    sideways: None,
    bar_cleared: None,
    bar_foot: None,
    roleless: None,
    past: None,
  }
  c
}

///|
/// The captures manifest `host` wrote of `captures`.
fn captures_manifest(
  host : String,
  captures : Array[@hostwire.Capture],
) -> @hostwire.CapturesManifest {
  let m : @hostwire.CapturesManifest = {
    host_build: None,
    prototype: "Todo",
    revision: "r1",
    host,
    captures,
    uncovered: [],
    failing: {},
    crashed: None,
  }
  m
}

///|
test "evidence: the hosts' captures manifests read as the evidence `review request` reads" {
  let variants = @project.evidence_variants(manifest(), system())
  let ios = captures_manifest("iOS", [
    host_capture("iphone-6.3-dark-zh-Hans-accessibility3", "iOS"),
  ])
  let mac = captures_manifest("macOS", [
    host_capture("mac-light-en-large", "macOS"),
  ])
  // `Items` has no Chinese yet: its text is lacked in zh-Hans alone.
  let strings = @project.Strings::new(
    catalog=Some("{\"sourceLanguage\": \"en\", \"strings\": {\"Items\": {}}}"),
    sources=[],
  )
  let json = @project.evidence("r1", [ios, mac], variants, strings~)
  let e = @review.Evidence::read(json, "the evidence")
  assert_eq(e.revision(), "r1")
  assert_eq(e.historical(), [])
  assert_eq(e.captures().map(c => c.id()), [
    "list/list-loaded@iOS,393x852,dark,zh-Hans,accessibility3", "list/list-loaded@macOS,880x560,light,en,large",
  ])
  // Each element as the host read it: its frame, prominence, heading,
  // state and background.
  let read = e.captures()[0].elements
  assert_eq(Array::from_fixed_array(read).map(x => x.id), [
    "navigation-bar", "navigation-title", "add", "container",
  ])
  assert_eq(read[0].role, "toolbar")
  assert_eq(
    (read[1].heading, read[1].text, read[1].localized),
    (true, Some("Items"), false),
  )
  assert_true(
    e.captures()[1].elements[1].localized,
    msg="English is the source",
  )
  assert_eq(
    (read[2].prominent, read[2].enabled, read[2].y, read[2].height),
    (true, false, Some(100.0), Some(44.0)),
  )
  assert_eq(read[3].background, Some("#F2F2F7"))
  // A text's color is measured, its size and weight its view's.
  assert_eq(
    (read[1].foreground, read[1].background, read[1].measured),
    (Some("#000000"), Some("#F2F2F7"), true),
  )
  assert_eq((read[1].points, read[1].weight), (Some(34.0), "bold"))
  assert_eq((read[1].largest, read[3].largest), (Some(96.0), None))
  assert_eq((read[3].measured, read[3].points), (false, None))
  assert_eq((read[2].value, read[0].value), (Some("Empty"), None))
  assert_eq((read[2].prompt, read[0].prompt), (Some("Name"), None))
  guard ToJson::to_json(read[2]) is { "hit": hit, .. } else { fail("no hit") }
  assert_eq(hit, [0, 100, 393, 44])
  guard ToJson::to_json(read[2]) is { "symbol": symbol, .. } else {
    fail("no symbol")
  }
  assert_eq(symbol, [354, 115, 13, 14])
  assert_eq((read[2].multiline, read[0].multiline), (true, false))
  assert_eq((read[2].truncated, read[0].truncated), (true, false))
  // A word broken inside, apart from a cut.
  assert_eq((read[2].broken, read[0].broken), (true, false))
  assert_eq((read[2].covered, read[0].covered), (true, false))
  // The edge a view that clips its words cuts them at, as its host says.
  assert_eq((read[2].cut, read[0].cut), (Some("right"), None))
  // Texts drawn over each other, by their words and the other's element.
  assert_eq(read[2].overlaps, [
    { words: "Add", over: "Name", element: Some("text"), },
  ])
  assert_eq(read[0].overlaps, [])
  // And a text a control hides part of, by the control's label and id.
  assert_eq(read[2].under, [
    { words: "Add", over: "Save", element: Some("button"), },
  ])
  assert_eq(read[0].under, [])
  // What a Mac sheet is drawn over is kept, and no rule judges it.
  assert_eq((read[2].hidden, read[0].hidden), (true, false))
  // Each capture's direction is its host's word, none read as left to right.
  let mirrored = @project.evidence(
    "r1",
    [
      captures_manifest("macOS", [
        {
          ..mac.captures[0],
          right_to_left: Some(true),
          beyond: Some({
            above: 0,
            below: 640,
            left: Some(0),
            right: Some(2400),
          }),
          mapless: Some(true),
          sideways: Some([[0, 600, 880, 152]]),
          bar_cleared: Some(true),
          bar_foot: Some(32),
          presentation: { focus: None, scroll: Some("add"), },
        },
      ]),
      ios,
    ],
    variants,
    strings~,
  )
  assert_eq(
    @review.Evidence::read(mirrored, "the evidence")
    .captures()
    .map(c => {
      (
        c.right_to_left,
        c.beyond,
        c.mapless,
        c.sideways.length(),
        c.scroll,
        c.bar_cleared,
        c.bar_foot,
      )
    }),
    [
      (
        true,
        Some({ above: 0, below: 640, left: 0, right: 2400, }),
        true,
        1,
        Some("add"),
        Some(true),
        Some(32.0),
      ),
      (false, None, false, 0, None, None, None),
    ],
  )
  let bare = @hostwire.Capture::{
    ..host_capture("iphone-6.3-dark-zh-Hans-accessibility3", "iOS"),
    elements: None,
  }
  let unread = try {
    @project.evidence(
      "r1",
      [captures_manifest("iOS", [bare])],
      variants,
      strings~,
    )
    |> ignore
    false
  } catch {
    _ => true
  }
  assert_true(unread, msg="a capture with no elements is refused")
  // A scenario whose drawing crashed the iOS host's app is uncovered, with
  // the crash; what else the host drew is evidence as ever.
  let crash = "the iOS host's app has ended in `open`, of session capture-add-sheet-iphone-light, scenario add-sheet: EXC_BAD_ACCESS (SIGSEGV); report: /r/tide-ios-host-1.ips"
  let crashed = @hostwire.CapturesManifest::{
    ..ios,
    crashed: Some({ "add-sheet": crash }),
  }
  let partial = @review.Evidence::read(
    @project.evidence("r1", [crashed, mac], variants, strings~),
    "the evidence",
  )
  assert_eq(partial.captures().length(), 2)
  assert_eq(partial.uncovered(), [
    { state: "add-sheet", host: "iOS", why: crash, },
  ])
  // A scenario a host drew whose capture does not show what it expects is
  // failing, with the host's reasons.
  let scrolled = @hostwire.CapturesManifest::{
    ..mac,
    failing: { "detail-end": ["detail-end is scrolled to detail.note", "x"] },
  }
  let failing = @review.Evidence::read(
    @project.evidence("r1", [ios, scrolled], variants, strings~),
    "the evidence",
  )
  assert_eq(failing.failing(), [
    {
      state: "detail-end",
      host: scrolled.host,
      why: "detail-end is scrolled to detail.note; x",
    },
  ])
  let refused = try {
    @project.evidence(
      "r1",
      [captures_manifest("iOS", [host_capture("iphone-light", "iOS")])],
      variants,
      strings~,
    )
    |> ignore
    false
  } catch {
    _ => true
  }
  assert_true(refused)
}

///|
test "evidence: a progress's message the locale lacks is not localized, alone or joined with how far it is" {
  let m = @project.Manifest::{
    ..manifest(),
    platforms: [MacOS],
    locales: ["en", "de"],
  }
  let system = @tokens.read(@json.parse(@project.seed_design_system(m)))
  let variants = @project.evidence_variants(m, system)
  let strings = @project.Strings::new(
    catalog=Some("{\"sourceLanguage\": \"en\", \"strings\": {\"Copying\": {}}}"),
    sources=[],
  )
  let localized = (role : String, text : String) => {
    let c = host_capture("mac-light-de-large", "macOS")
    let elements = c.elements.unwrap()
    elements[0] = { ..elements[0], role, text: Some(text), }
    let json = @project.evidence(
      "r1",
      [captures_manifest("macOS", [{ ..c, elements: Some(elements), }])],
      variants,
      strings~,
    )
    @review.Evidence::read(json, "the evidence").captures()[0].elements[0].localized
  }
  assert_eq(
    [
      localized("progress", "Copying"),
      localized("progress", "Copying, 4 von 10"),
      localized("progress", "Kopieren, 4 von 10"),
      localized("text", "Copying, 4 von 10"),
    ],
    [false, false, true, true],
  )
}

///|
test "evidence: a German Mac capture of a title the catalog has only in English is a `localized` error" {
  let m = @project.Manifest::{
    ..manifest(),
    platforms: [MacOS],
    locales: ["en", "de"],
  }
  let system = @tokens.read(@json.parse(@project.seed_design_system(m)))
  let variants = @project.evidence_variants(m, system)
  let captures = ["mac-light-en-large", "mac-light-de-large"].map(variant => @hostwire.Capture::{
    ..host_capture(variant, "macOS"),
    platform: "Mac",
  })
  let manifest = captures_manifest("macOS", captures)
  let strings = @project.Strings::new(
    catalog=Some("{\"sourceLanguage\": \"en\", \"strings\": {\"Items\": {}}}"),
    sources=[
      (
        "Sources/PantryApp/Screens.swift", "        .navigationTitle(Text(\"Items\", bundle: .module))",
      ),
    ],
  )
  let e = @review.Evidence::read(
    @project.evidence("r1", [manifest], variants, strings~),
    "the evidence",
  )
  let found = @review.run(e.captures(), e.captures().map(c => c.id()), system)
  assert_eq(
    found.map(f => f.finding().key()).filter(k => k.has_prefix("localized")),
    ["localized:list/list-loaded#navigation-title"],
  )
  assert_eq(
    found
    .filter(f => f.finding().key().has_prefix("localized"))
    .map(f => f.captures()),
    [["list/list-loaded@macOS,880x560,light,de,large"]],
  )
}

///|
test "evidence: a row that reads a sample word in the source's words, in its label alone, is a `localized` error naming it" {
  let m = @project.Manifest::{
    ..manifest(),
    platforms: [MacOS],
    locales: ["en", "de"],
  }
  let system = @tokens.read(@json.parse(@project.seed_design_system(m)))
  let captures = ["mac-light-en-large", "mac-light-de-large"].map(variant => {
    let c = host_capture(variant, "macOS")
    let row = {
      ..c.elements.unwrap()[1],
      id: "turn-1",
      role: "button",
      text: None,
      label: Some("Vier hoch., Sunday"),
    }
    // One that draws its text is judged by that, not by its label.
    let drawn = { ..row, id: "turn-2", text: Some("Vier hoch."), }
    @hostwire.Capture::{ ..c, platform: "Mac", elements: Some([row, drawn]), }
  })
  let e = @review.Evidence::read(
    @project.evidence(
      "r1",
      [captures_manifest("macOS", captures)],
      @project.evidence_variants(m, system),
      strings=@project.Strings::new(
        catalog=None,
        samples="{\"sourceLanguage\": \"en\", \"strings\": {\"Sunday\": {\"localizations\": {\"de\": {\"stringUnit\": {\"state\": \"translated\", \"value\": \"Sonntag\"}}}}}}",
        sources=[],
      ),
    ),
    "the evidence",
  )
  let found = @review.run(e.captures(), e.captures().map(c => c.id()), system).filter(f => {
      f.finding().key().has_prefix("localized")
    },
  )
  assert_eq(found.map(f => (f.finding().key(), f.captures())), [
    (
      "localized:list/list-loaded#turn-1",
      ["list/list-loaded@macOS,880x560,light,de,large"],
    ),
  ])
  let said = ToJson::to_json(found[0].finding()).stringify()
  // Its fix is a sample word's: kept in the fixtures.
  for words in ["Sunday", "kept in the fixtures"] {
    assert_true(said.contains(words), msg=said)
  }
}

///|
test "evidence: a Korean Mac capture titled in English, its catalog holding the Korean, is a `localized` error" {
  let m = @project.Manifest::{
    ..manifest(),
    platforms: [MacOS],
    locales: ["en", "ko"],
  }
  let system = @tokens.read(@json.parse(@project.seed_design_system(m)))
  let variants = @project.evidence_variants(m, system)
  // What the catalog's `Items` is in Korean, and whether the title is told.
  for (korean, told) in [("항목", true), ("Items", false)] {
    let captures = ["mac-light-en-large", "mac-light-ko-large"].map(variant => {
      let c = host_capture(variant, "macOS")
      // The same words beside the title may be the user's own.
      let row = c.elements.unwrap()[1]
      @hostwire.Capture::{
        ..c,
        platform: "Mac",
        elements: Some([..c.elements.unwrap(), { ..row, id: "items.row", }]),
      }
    })
    let strings = @project.Strings::new(
      catalog=Some(
        "{\"sourceLanguage\": \"en\", \"strings\": {\"Items\": {\"localizations\": {\"ko\": {\"stringUnit\": {\"state\": \"translated\", \"value\": \"\{korean}\"}}}}}}",
      ),
      sources=[],
    )
    let e = @review.Evidence::read(
      @project.evidence(
        "r1",
        [captures_manifest("macOS", captures)],
        variants,
        strings~,
      ),
      "the evidence",
    )
    let found = @review.run(e.captures(), e.captures().map(c => c.id()), system).filter(f => {
        f.finding().key().has_prefix("localized")
      },
    )
    assert_eq(
      found.map(f => (f.finding().key(), f.captures())),
      if told {
        [
          (
            "localized:list/list-loaded#navigation-title",
            ["list/list-loaded@macOS,880x560,light,ko,large"],
          ),
        ]
      } else {
        []
      },
    )
  }
}

///|
test "evidence: an empty field's prompt in the source's words is a `localized` error where the locale has or lacks the string" {
  let m = @project.Manifest::{
    ..manifest(),
    platforms: [IPadOS],
    locales: ["en", "ti"],
  }
  let system = @tokens.read(@json.parse(@project.seed_design_system(m)))
  let variants = @project.evidence_variants(m, system)
  // What the catalog's `Reply` is in Tigrinya, what the field draws there,
  // and whether it is told.
  for
    (entry, drawn, told) in [
      (
        "{\"localizations\": {\"ti\": {\"stringUnit\": {\"state\": \"translated\", \"value\": \"መልሲ\"}}}}",
        "Reply", true,
      ),
      (
        "{\"localizations\": {\"ti\": {\"stringUnit\": {\"state\": \"translated\", \"value\": \"መልሲ\"}}}}",
        "መልሲ", false,
      ),
      (
        "{\"localizations\": {\"ti\": {\"stringUnit\": {\"state\": \"translated\", \"value\": \"Reply\"}}}}",
        "Reply", false,
      ),
      ("{}", "Reply", true),
    ] {
    let captures = variants
      .filter(v => v.1.locale == "ti")
      .map(v => {
        let c = host_capture(v.1.id, "iOS")
        let field = {
          ..c.elements.unwrap()[1],
          id: "talk.reply",
          role: "text_field",
          heading: false,
          label: Some(drawn),
          text: Some(""),
          prompt: Some(drawn),
        }
        @hostwire.Capture::{ ..c, platform: "iPad", elements: Some([field]), }
      })
    let strings = @project.Strings::new(
      catalog=Some(
        "{\"sourceLanguage\": \"en\", \"strings\": {\"Reply\": \{entry}}}",
      ),
      sources=[],
    )
    let e = @review.Evidence::read(
      @project.evidence(
        "r1",
        [captures_manifest("iOS", captures)],
        variants,
        strings~,
      ),
      "the evidence",
    )
    let found = @review.run(e.captures(), e.captures().map(c => c.id()), system).filter(f => {
        f.finding().key().has_prefix("localized")
      },
    )
    assert_eq(
      found.map(f => {
        (
          f.finding().key(),
          f.finding().message,
          f.finding().fix.contains(
            "a `LocalizedStringResource` whose `locale` is the view's",
          ),
        )
      }),
      if told {
        [
          (
            "localized:list/list-loaded#talk.reply", "`talk.reply`'s prompt is not drawn in `ti`'s words",
            true,
          ),
        ]
      } else {
        []
      },
      msg="\{entry} \{drawn}",
    )
  }
}

///|
test "the starter's quiet text is 4.5:1 and more on every surface and on the sidebar's glass" {
  let source = @json.parse(@project.template_text(@project.design_system_path))
  guard source is { "colors": Object(colors), "contrast": Array(pairs), .. } &&
    colors.get("text.secondary")
    is Some({ "light": String(light), "dark": String(dark), .. }) &&
    @tokens.Rgb::parse(light) is Some(on_light) &&
    @tokens.Rgb::parse(dark) is Some(on_dark) else {
    fail("no fixed text.secondary")
  }
  // A surface is the system's, which the design system's own check resolves
  // and holds to 4.5:1, where a pair names it as under body text.
  let surfaces = colors
    .iter()
    .map(c => c.0)
    .filter(name => name.has_prefix("surface."))
    .collect()
  assert_true(surfaces.length() > 0)
  for surface in surfaces {
    assert_true(
      pairs.contains({
        "foreground": "text.secondary",
        "background": Json::string(surface),
        "text": "body",
      }),
      msg=surface,
    )
  }
  assert_eq(@tokens.read(source).check().map(f => f.key()), [])
  // No token names the glass: what captures of the starter's sidebar showed
  // under its text, an iPad's and a Mac's, iOS and macOS 27.2.
  for
    glass in [
      (on_light, "#E6EAEE"),
      (on_light, "#E2E6F0"),
      (on_light, "#FFFFFF"),
      (on_dark, "#181E20"),
      (on_dark, "#1E1E1E"),
    ] {
    guard @tokens.Rgb::parse(glass.1) is Some(under) else { fail(glass.1) }
    assert_true(
      @tokens.contrast(glass.0, under) >= @tokens.minimum_contrast(false),
      msg=glass.1,
    )
  }
}

///|
test "the starter's design system is the system's colors but its tint and quiet text, and passes its check on every platform combination" {
  let all = [
    @design.Platform::IOS,
    @design.Platform::IPadOS,
    @design.Platform::MacOS,
  ]
  for mask in 1..<8 {
    let platforms : Array[@design.Platform] = []
    for i, p in all {
      if ((mask >> i) & 1) == 1 {
        platforms.push(p)
      }
    }
    let m = @project.Manifest::{
      ..manifest(),
      platforms: FixedArray::from_array(platforms),
    }
    let ds = @tokens.read(@json.parse(@project.seed_design_system(m)))
    assert_eq(ds.check().map(f => f.key()), [], msg="\{mask}")
  }
  // Text and surfaces are the system's; quiet text, which the system's grey
  // has under 4.5:1 (ADR 0039), the accent, the app's tint, the fill of what
  // is prominent and the text on it are the fixed ones.
  guard @json.parse(@project.template_text(@project.design_system_path))
    is Object(o) &&
    o.get("colors") is Some(Object(colors)) else {
    fail("no colors")
  }
  let fixed = colors
    .iter()
    .filter(c => {
      guard c.1 is Object(v) else { return true }
      v
      .values()
      .any(value => value is String(s) && @tokens.Rgb::parse(s) is Some(_))
    })
    .map(c => c.0)
    .collect()
  assert_eq(fixed, ["text.secondary", "text.onAccent", "accent", "accent.fill"])
  let swift = @project.template_text(
    "Sources/TideStarterApp/DesignTokens.swift",
  )
  assert_true(swift.contains("Color(uiColor: .label)"))
  assert_true(
    swift.contains(
      "    public static let button = Font.system(.headline, weight: .semibold)\n",
    ),
  )
}

///|
test "the starter's accent reads as text in both appearances, and white on its fill; check fails an accent that does not" {
  let text = @project.template_text(@project.design_system_path)
  let system = @tokens.read(@json.parse(text))
  let value = (name : String, dark : Bool) => {
    guard system.colors.iter().find_first(c => c.name == name) is Some(c) &&
      (if dark { c.dark } else { c.light }) is Some(v) &&
      v.hex() is Some(rgb) else {
      fail("no fixed \{name}")
    }
    rgb
  }
  let reads = (a : @tokens.Rgb, b : String) => {
    @tokens.contrast(a, @tokens.Rgb::parse(b).unwrap()) >= 4.5
  }
  // Black, a grouped row, and that row elevated, as in a split view's
  // column; and the glass of a bar's button on the iPad's sheet, as the
  // editor's Cancel is drawn on it (iOS 27.2, at large and at
  // accessibility3), a ground no token names.
  for surface in ["#000000", "#1C1C1E", "#2C2C2E", "#3A3A3C", "#3B3B3D"] {
    assert_true(reads(value("accent", true), surface), msg=surface)
  }
  for surface in ["#FFFFFF", "#F2F2F7", "#F4F4F8"] {
    assert_true(reads(value("accent", false), surface), msg=surface)
  }
  for dark in [false, true] {
    assert_true(
      reads(value("accent.fill", dark), value("text.onAccent", dark).hex()),
    )
  }
  // One value for both appearances, dark enough for white on it or light
  // enough for a dark row, misses as text in the other.
  let failed = (light : String, dark : String) => {
    guard @json.parse(text) is Object(o) &&
      o.get("colors") is Some(Object(colors)) else {
      fail("no colors")
    }
    colors["accent"] = { "light": light, "dark": dark }
    @tokens.read(Json::object(o)).check().map(f => f.key())
  }
  let pairs = (appearance : String) => {
    ["base", "grouped", "row"].map(s => {
      "token_contrast:contrast.accent/surface.\{s}@\{appearance}"
    })
  }
  assert_eq(failed("#0A5FCC", "#0A5FCC"), pairs("dark"))
  assert_eq(failed("#409CFF", "#409CFF"), pairs("light"))
}

///|
test "the starter's editor fills its Save with accent.fill on every platform: the Mac's default button is filled with the tint, under white" {
  let swift = @project.template_text("Sources/TideStarterApp/Screens.swift")
  guard swift.find("Button { send(.save) }") is Some(start) else {
    fail("no Save")
  }
  let rest = swift[start:].to_owned()
  guard rest.find(".semantic(StarterID.save)") is Some(end) else {
    fail("no Save's id")
  }
  let save = rest[:end].to_owned()
  // After the last platform branch, so the Mac's takes it too: the sheet's
  // own tint, the accent, is too light for white on it in dark.
  let shared = match save.rev_find("#endif") {
    Some(i) => save[i:].to_owned()
    None => save
  }
  assert_true(
    shared.contains(".tint(DesignTokens.Colors.accentFill)"),
    msg=save,
  )
}

///|
test "evidence: an image under the evidence's directory is named relative to it, and a copy reads its own" {
  let variants = @project.evidence_variants(manifest(), system())
  let inside = {
    ..host_capture("mac-light-en-large", "macOS"),
    path: "/p/.build/tide/evidence/macOS/list.png",
  }
  let strings = @project.Strings::new(catalog=None, sources=[])
  let json = @project.evidence(
    "r1",
    [captures_manifest("macOS", [inside])],
    variants,
    strings~,
    under="/p/.build/tide/evidence",
  )
  guard json is Object({ "captures": [{ "image": String(image), .. }], .. }) else {
    fail("no image: \{json.stringify()}")
  }
  assert_eq(image, "macOS/list.png")
  // `cp -R` of the directory to `/kept`: its file reads its own images.
  let kept = @review.Evidence::read(json, "the base evidence", at="/kept")
  assert_eq(kept.captures().map(c => c.image), [Some("/kept/macOS/list.png")])
  // An image outside it stays as the host named it.
  let outside = @project.evidence(
    "r1",
    [captures_manifest("macOS", [host_capture("mac-light-en-large", "macOS")])],
    variants,
    strings~,
    under="/p/.build/tide/evidence",
  )
  let read = @review.Evidence::read(outside, "the evidence", at="/kept")
  assert_eq(read.captures().map(c => c.image), [Some("/tmp/x.png")])
}

///|
test "a project with no Mac target runs its tests under Mac Catalyst, with iOS's SDK; one with a Mac target, swift test" {
  let checks = platforms => {
    let m = @project.Manifest::new(
      name="Todo",
      bundle_id="com.example.todo",
      summary="",
      platforms~,
      locales=["en"],
      editions=["main"],
    )
    @project.checks("dir", m)[0].join(" ")
  }
  let catalyst = "xcodebuild test -workspace dir/.swiftpm/xcode/package.xcworkspace -scheme Todo-Package -destination platform=macOS,variant=Mac Catalyst -derivedDataPath dir/.build/tide/DerivedData"
  assert_eq(checks([@design.Platform::IOS]), catalyst)
  assert_eq(checks([IPadOS]), catalyst)
  assert_eq(checks([IOS, IPadOS]), catalyst)
  assert_eq(checks([MacOS]), "swift test --package-path dir")
  assert_eq(checks([IOS, IPadOS, MacOS]), "swift test --package-path dir")
}

///|
test "the package's own workspace, the one Xcode writes, is the project's and kept in git" {
  let files = @project.files(manifest(), system())
  let path = ".swiftpm/xcode/package.xcworkspace/contents.xcworkspacedata"
  guard files.iter().find_first(f => f.path == path) is Some(workspace) else {
    fail("no \{path}")
  }
  assert_true(workspace.content.contains("location = \"self:\""))
  guard files.iter().find_first(f => f.path == ".gitignore") is Some(ignore) else {
    fail("no .gitignore")
  }
  assert_true(ignore.content.contains("!\{path}"), msg=ignore.content)
}

///|
test "a run's phases add up to its seconds, each from its mark to the next" {
  let mark = (phase : @hostwire.Phase, at : Double) => {
    let m : @hostwire.Mark = {
      phase,
      of: None,
      at,
      drawn: None,
      total: None,
      crash: None,
    }
    m
  }
  let run = [
    mark(Lease, 0.1),
    mark(Build, 17.1),
    mark(Build, 40.0),
    mark(Draw, 60.2),
    mark(Draw, 63.0),
    mark(Lease, 63.1),
    mark(Wait, 70.1),
    mark(Build, 90.1),
    mark(Draw, 91.1),
    mark(Draw, 103.0),
  ]
  assert_eq(@project.Phases::of(run, 104.5), {
    build: 44.1,
    lease: 24.1,
    wait: 20.0,
    draw: 16.3,
  })
  // One that ended before it marked anything never got past its build.
  assert_eq(@project.Phases::of([], 3.2), {
    build: 3.2,
    lease: 0.0,
    wait: 0.0,
    draw: 0.0,
  })
  // A mark past the run's end, by the two clocks' difference, adds nothing.
  assert_eq(
    @project.Phases::of([mark(Build, 0.0), mark(Draw, 5.1)], 5.0).draw,
    0.0,
  )
}

///|
test "the starter's tests of the list's own layout are in StarterListTests.swift alone, so an app under wide deletes it and keeps the rest unedited" {
  let scenario = @project.template_text(
    "Tests/TideStarterAppTests/ScenarioTests.swift",
  )
  let list = @project.template_text(
    "Tests/TideStarterAppTests/StarterListTests.swift",
  )
  // The views and sizes `help design`'s `wide` takes away with the list.
  for
    name in [
      "sidebar: true", ".pane", "TickableRow(", "sidebarWidth", "ItemDetailScreen.margin",
      "UndoBar(sidebar",
    ] {
    assert_false(scenario.contains(name), msg="ScenarioTests: \{name}")
    assert_true(list.contains(name), msg="StarterListTests: \{name}")
  }
  assert_false(scenario.contains("ItemRow("), msg="ScenarioTests: ItemRow(")
  // An added item is compared by its fields, so an app's Item may gain some.
  assert_false(scenario.contains("Item(\""), msg="ScenarioTests builds an Item")
  // ScenarioTests reads nothing of the file deleted with the list.
  assert_false(scenario.contains("StarterListTests."))
}

///|
test "the starter's tests every app keeps ask nothing of the many items' done, as a log's past items are all done or none" {
  let scenario = @project.template_text(
    "Tests/TideStarterAppTests/ScenarioTests.swift",
  )
  // A to-do list's many mix done and open; swims, batches or visits finish
  // in turn, and such an app drops the check (`help design`) with no edit here.
  for line in scenario.split("\n") {
    let line = line.to_owned()
    if line.contains("many") {
      assert_false(line.contains("done"), msg="ScenarioTests: \{line}")
    }
  }
}

///|
test "evidence: a Macedonian capture of a translated sentence holding a word looked up as a String is a `localized` error naming its key" {
  let m = @project.Manifest::{
    ..manifest(),
    platforms: [MacOS],
    locales: ["en", "mk"],
  }
  let system = @tokens.read(@json.parse(@project.seed_design_system(m)))
  let variants = @project.evidence_variants(m, system)
  let translated = (key : String, mk : String) => {
    "\"\{key}\": {\"localizations\": {\"mk\": {\"stringUnit\": {\"state\": \"translated\", \"value\": \"\{mk}\"}}}}"
  }
  let catalog = "{\"sourceLanguage\": \"en\", \"strings\": {\{translated("We wrote, %@", "Напишавме ние, %@")}, \{translated("just now", "штотуку")}, \{translated("Items", "Ставки")}}}"
  // Each view, and what the host draws of it in `mk`: a `String` takes the
  // process's language, a `Text` the view's locale.
  let views = [
    (
      "Text(\"We wrote, \\(String(localized: \"just now\", bundle: .module))\", bundle: .module)",
      "Напишавме ние, just now",
    ),
    (
      "Text(\"We wrote, \\(Text(\"just now\", bundle: .module))\", bundle: .module)",
      "Напишавме ние, штотуку",
    ),
  ]
  let found = views.map(view => {
    let (source, drawn) = view
    let captures = ["mac-light-en-large", "mac-light-mk-large"].map(variant => {
      let c = host_capture(variant, "macOS")
      let elements = c.elements.unwrap().copy()
      let title = elements[1]
      let (heading, sentence) = if variant.contains("-mk-") {
        ("Ставки", drawn)
      } else {
        ("Items", "We wrote, just now")
      }
      elements[1] = { ..title, label: Some(heading), text: Some(heading), }
      elements.push({
        ..title,
        id: "text-3",
        heading: false,
        label: Some(sentence),
        text: Some(sentence),
      })
      @hostwire.Capture::{ ..c, platform: "Mac", elements: Some(elements), }
    })
    let strings = @project.Strings::new(catalog=Some(catalog), sources=[
      ("Sources/TodoApp/Screens.swift", source),
    ])
    let e = @review.Evidence::read(
      @project.evidence(
        "r1",
        [captures_manifest("macOS", captures)],
        variants,
        strings~,
      ),
      "the evidence",
    )
    @review.run(e.captures(), e.captures().map(c => c.id()), system)
    .filter(f => f.finding().key().has_prefix("localized"))
    .map(f => (f.finding().key(), f.finding().message.contains("`just now`")))
  })
  assert_eq(found, [[("localized:list/list-loaded#text-3", true)], []])
}

///|
test "the starter's Mac detail tints Edit and the toggle with the root's accent and draws Delete in the label's colour, as help design and the reviewer are told" {
  let swift = @project.template_text("Sources/TideStarterApp/Screens.swift")
  fn command(name : String, next : String) -> String {
    let start = swift.find("private var \{name}: some View {").unwrap()
    let rest = swift[start:].to_owned()
    rest[:rest.find(next).unwrap()].to_owned()
  }
  let edit = command("edit", "private var delete")
  let delete = command("delete", "private var toggle")
  let toggle = command("toggle", "static let lineMost")
  assert_true(!edit.contains(".tint("), msg=edit)
  assert_true(!toggle.contains(".tint("), msg=toggle)
  assert_true(
    delete.contains(".tint(DesignTokens.Colors.textPrimary)"),
    msg=delete,
  )
  assert_true(
    swift.contains("root\n            .tint(DesignTokens.Colors.accent)"),
  )
  for
    line in [
      "the accent on Edit and Mark as Done or Not Done", "Delete in the label's colour",
    ] {
    assert_true(@review.mac_detail_rule.contains(line), msg=line)
  }
}
