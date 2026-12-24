///|
/// The skeleton this build writes: the ledger records the one that last
/// wrote a project, and a project a newer skeleton wrote is refused.
pub let skeleton : Int32 = 4

///|
/// The design system's path in a project.
pub let design_system_path : String = "design/design-system.json"

///|
/// Who a file belongs to once it is written.
#derive(Eq, Debug)
pub(all) enum Ownership {
  /// tide-xcode's: `upgrade` brings it to this build's, unless it was edited.
  Owned
  /// The project's from the moment it is written: written when missing,
  /// never rewritten.
  Seed
  /// The project's, as a seed is; this build's text is the project's own
  /// with what the manifest declares and it lacks added (a locale), every
  /// edit kept: written when that adds something.
  Merged
}

///|
/// One file tide-xcode writes into a project.
#derive(Eq, Debug)
pub(all) struct File {
  path : String
  content : String
  ownership : Ownership
}

///|
/// The template file at `path`, as the template writes it, the template's
/// name and all; empty when there is none.
fn template(path : String) -> String {
  for entry in template_files {
    if entry.0 == path {
      return entry.1
    }
  }
  ""
}

///|
/// The design system a new project starts from: the template's, with the
/// manifest's platforms and locales.
pub fn seed_design_system(m : Manifest) -> String {
  guard parsed(template(design_system_path)) is Some(Object(o)) else {
    return template(design_system_path)
  }
  o["platforms"] = ToJson::to_json(m.platforms.map(p => p.name()))
  if o.get("variants") is Some(Object(v)) {
    v["locales"] = ToJson::to_json(m.locales)
  }
  Json::object(o).stringify(indent=2) + "\n"
}

///|
/// The project's design system `text` with each of the manifest's locales
/// its `variants.locales` lacks appended, everything else as it is: `text`
/// itself when it lacks none or does not read.
fn merged_design_system(m : Manifest, text : String) -> String {
  guard parsed(text) is Some(Object(o)) &&
    o.get("variants") is Some(Object(v)) &&
    v.get("locales") is Some(Array(had)) else {
    return text
  }
  let missing = m.locales
    .iter()
    .filter(l => !had.contains(Json::string(l)))
    .collect()
  if missing.is_empty() {
    return text
  }
  v["locales"] = Json::array(had + missing.map(l => Json::string(l)))
  Json::object(o).stringify(indent=2) + "\n"
}

///|
/// Each string's localizations in the template's string catalog `o`.
fn localizations(o : Map[String, Json]) -> Array[Map[String, Json]] {
  guard o.get("strings") is Some(Object(strings)) else { return [] }
  strings
  .values()
  .filter_map(entry => {
    guard entry is Object(e) && e.get("localizations") is Some(Object(ls)) else {
      return None
    }
    Some(ls)
  })
  .collect()
}

///|
/// The paths of the project's own files this build merges what the
/// manifest declares into: the design system, the string catalog and the
/// sample catalog.
pub fn merged_paths(m : Manifest) -> Array[String] {
  [design_system_path, strings_path(m.name), xcstrings_path(m.name, "Sample")]
}

///|
/// The string catalog's path in the project named `name`.
fn strings_path(name : String) -> String {
  xcstrings_path(name, "Localizable")
}

///|
/// The path of the catalog of `table` in the project named `name`:
/// `Localizable`, the string catalog, or `Sample`, the sample catalog, the
/// words of the sample `Sample.swift` writes in each locale.
pub fn xcstrings_path(name : String, table : String) -> String {
  "\{app_sources(name)}/\{table}.xcstrings"
}

///|
/// The state a String Catalog gives a string written for a translator to
/// replace: what `untranslated` counts.
let needs_review : String = "needs_review"

///|
/// The catalog `o`'s source language, and each of its strings that is to
/// be translated, by key.
fn translatable(
  o : Map[String, Json],
) -> (String, Array[(String, Map[String, Json])]) {
  let source = match o.get("sourceLanguage") {
    Some(String(l)) => l
    _ => "en"
  }
  guard o.get("strings") is Some(Object(strings)) else { return (source, []) }
  let found = []
  for key, entry in strings {
    if entry is Object(e) && !(e.get("shouldTranslate") is Some(False)) {
      found.push((key, e))
    }
  }
  (source, found)
}

///|
/// The string catalog of `m`: the project's `own`, or the template's
/// `text` holding only the manifest's locales. Each string that is to be
/// translated and lacks one of the manifest's locales gets it: the
/// template's words when it has them, else its English, marked
/// `needs_review`. `own` itself when it lacks nothing or does not read, so
/// every edit is kept.
fn string_catalog(m : Manifest, text : String, own~ : String?) -> String {
  guard parsed(own.unwrap_or(text)) is Some(Object(o)) else {
    return own.unwrap_or(text)
  }
  // The template's words, for a project's own catalog: the template's
  // catalog holds them already.
  let words = match (own, parsed(text)) {
    (Some(_), Some(Object(t))) => translatable(t).1
    _ => []
  }
  if own is None {
    for ls in localizations(o) {
      for locale in ls.keys().collect() {
        if !m.locales.contains(locale) {
          ls.remove(locale)
        }
      }
    }
  }
  let (source, strings) = translatable(o)
  let mut added = false
  for s in strings {
    let (key, e) = s
    let ls = match e.get("localizations") {
      Some(Object(ls)) => ls
      _ => {
        let ls = Map([])
        e["localizations"] = Json::object(ls)
        ls
      }
    }
    for locale in m.locales {
      if locale == source || ls.contains(locale) {
        continue
      }
      let template = words
        .iter()
        .find_first(w => w.0 == key)
        .bind(w => {
          guard w.1.get("localizations") is Some(Object(t)) else { None }
          t.get(locale)
        })
      ls[locale] = template.unwrap_or({
        "stringUnit": { "state": needs_review, "value": key },
      })
      added = true
    }
  }
  if own is Some(own) && !added {
    return own
  }
  Json::object(o).stringify(indent=2) + "\n"
}

///|
/// How many strings of a project's string catalog, and of its sample
/// catalog, are still to be written in one locale: missing there, or not
/// `translated`.
#derive(Eq, Debug, ToJson)
pub(all) struct Untranslated {
  locale : String
  /// The string catalog's, with each of `missing` and `untyped`.
  strings : Int32
  /// The sample's: a locale's falls back to the source language's words.
  samples : Int32
  /// Each key the app's sources use, as the upgrade leaves them, that the
  /// string catalog has no entry for: drawn in the source's words in every
  /// locale. Only keys a build looks up: a string whose key is not read
  /// is one of `untyped`.
  missing : Array[String]
  /// Each string the app's sources use, with no entry in the string
  /// catalog, holding an interpolation whose type the sources do not tell:
  /// where, and the value whose type its author is to write.
  untyped : Array[UntypedString]
}

///|
/// Each of the manifest's locales, but the catalogs' source language, in
/// which `files` (as this build writes them) leave strings of the string
/// catalog or the sample catalog to write, or keys the app's sources use
/// that the string catalog lacks; none when every one is translated. The
/// sources are those `steps` leave: each Swift file of `on_disk` (by path,
/// under `strings_dir`) as it is, but where a step writes or retires it. A
/// kept or conflicting file is the project's: a key only the template's
/// text of it uses is lacked nowhere, as `check` finds.
pub fn untranslated(
  m : Manifest,
  files : Array[File],
  steps : Array[Step],
  on_disk : Array[(String, String)],
) -> Array[Untranslated] {
  let find = (path : String) => {
    files.iter().find_first(f => f.path == path).map(f => f.content)
  }
  let read = (path : String) => read_catalog(find(path))
  let (source, strings) = read(strings_path(m.name))
  let sources = Map::from_array(on_disk)
  for s in steps {
    if !(s.path.has_prefix(app_sources(m.name) + "/") &&
      s.path.has_suffix(".swift")) {
      continue
    }
    match (s.action, s.content) {
      (Create | Update, Some(text)) => sources[s.path] = text
      (Retire, _) => sources.remove(s.path)
      _ => ()
    }
  }
  let sources = sources.to_array()
  sources.sort_by((a, b) => a.0.compare(b.0))
  let read_sources = Strings::new(catalog=find(strings_path(m.name)), sources~)
  let used = read_sources.missing(Array::from_fixed_array(m.locales))
  let untyped = read_sources.untyped()
  let (samples_source, samples) = read(xcstrings_path(m.name, "Sample"))
  let left = (entries : Array[Entry], from : String, locale : String) => {
    if locale == from {
      0
    } else {
      entries
      .filter(e => e.translate && e.state(locale) != "translated")
      .length()
    }
  }
  let found = []
  for locale in m.locales {
    let missing = used
      .filter(u => u.locale == locale && u.state == "missing")
      .map(u => u.key)
    // As `missing`, lacked in each locale but the source language.
    let untyped = if locale == source { [] } else { untyped }
    let s = left(strings, source, locale) + missing.length() + untyped.length()
    let n = left(samples, samples_source, locale)
    if s > 0 || n > 0 {
      found.push({ locale, strings: s, samples: n, missing, untyped, })
    }
  }
  found
}

///|
/// One app target of the Xcode project: an edition on a platform.
pub(all) struct Target {
  /// Its name, which its scheme takes too.
  name : String
  /// `iOS` or `macOS`, as XcodeGen and xcodebuild's destination write it.
  platform : String
  edition : String
  bundle_id : String
  /// The device family of an iOS target: `1` iPhone, `2` iPad.
  family : String?
}

///|
/// Every app target of `m`: each edition on iOS (iPhone, iPad or both, as
/// the platforms say), then on macOS.
pub fn targets(m : Manifest) -> Array[Target] {
  let family = match (m.platforms.contains(IOS), m.platforms.contains(IPadOS)) {
    (true, true) => Some("1,2")
    (true, false) => Some("1")
    (false, true) => Some("2")
    (false, false) => None
  }
  let found = []
  for i, edition in m.editions {
    let suffix = if i == 0 { "" } else { "-\{edition}" }
    let bundle_id = if i == 0 {
      m.bundle_id
    } else {
      "\{m.bundle_id}.\{edition}"
    }
    if family is Some(_) {
      found.push({
        name: "\{m.name}\{suffix}-iOS",
        platform: "iOS",
        edition,
        bundle_id,
        family,
      })
    }
    if m.platforms.contains(MacOS) {
      found.push({
        name: "\{m.name}\{suffix}-macOS",
        platform: "macOS",
        edition,
        bundle_id,
        family: None,
      })
    }
  }
  found
}

///|
/// The path of what the apps' Info.plist holds besides what Xcode generates
/// from the targets' settings.
let info_path : String = "App/Info.plist"

///|
/// The manifest's locales as the app's own localizations, which no build
/// setting declares: the system offers an app its languages from its own
/// bundle alone, and looks the strings of the package's bundle up in the
/// one it chose there.
fn info_plist(m : Manifest) -> String {
  let lines = [
    "<?xml version=\"1.0\" encoding=\"UTF-8\"?>", "<!DOCTYPE plist PUBLIC \"-//Apple//DTD PLIST 1.0//EN\" \"http://www.apple.com/DTDs/PropertyList-1.0.dtd\">",
    "<plist version=\"1.0\">", "<dict>", "\t<key>CFBundleLocalizations</key>", "\t<array>",
  ]
  for locale in m.locales {
    lines.push("\t\t<string>\{locale}</string>")
  }
  lines.append(["\t</array>", "</dict>", "</plist>"])
  lines.join("\n") + "\n"
}

///|
/// One target's XcodeGen spec; `accent` when the asset catalog has an
/// accent color.
fn target_yaml(m : Manifest, t : Target, accent~ : Bool) -> String {
  let lines = [
    "  \{t.name}:",
    "    type: application",
    "    platform: \{t.platform}",
    "    sources: [App]",
    "    dependencies:",
    "      - package: \{m.name}",
    "        product: \{m.name}App",
    "    scheme: {}",
    "    settings:",
    "      base:",
    "        PRODUCT_NAME: \{m.name}",
    "        PRODUCT_BUNDLE_IDENTIFIER: \{t.bundle_id}",
    "        MARKETING_VERSION: \"\{m.app_version}\"",
    "        CURRENT_PROJECT_VERSION: \"\{m.build}\"",
    "        GENERATE_INFOPLIST_FILE: YES",
    "        INFOPLIST_FILE: \{info_path}",
    "        SWIFT_VERSION: \"5.0\"",
    "        SWIFT_ACTIVE_COMPILATION_CONDITIONS: \"$(inherited) EDITION_\{t.edition.to_upper()}\"",
    "        CODE_SIGN_STYLE: Automatic",
    "        ENABLE_PREVIEWS: YES",
    "        INFOPLIST_KEY_ITSAppUsesNonExemptEncryption: NO",
  ]
  if m.team is Some(team) {
    lines.push("        DEVELOPMENT_TEAM: \{team}")
  }
  if accent {
    lines.push("        ASSETCATALOG_COMPILER_APPICON_NAME: AppIcon")
    lines.push(
      "        ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME: AccentColor",
    )
  }
  if t.family is Some(family) {
    lines.push("        TARGETED_DEVICE_FAMILY: \"\{family}\"")
    lines.push("        INFOPLIST_KEY_UILaunchScreen_Generation: YES")
    lines.push(
      "        INFOPLIST_KEY_UIApplicationSceneManifest_Generation: YES",
    )
  }
  lines.join("\n") + "\n"
}

///|
/// The Xcode project's spec, for XcodeGen: each of `targets`, on the
/// package's app library; `accent` when the asset catalog has an accent
/// color, and the icon drawn on it.
pub fn project_yaml(m : Manifest, accent~ : Bool = false) -> String {
  let head = [
    "# Generated by tide-xcode from tide-xcode.json: change that file, then run",
    "# `tide-xcode upgrade`.",
    "name: \{m.name}",
    "options:",
    "  developmentLanguage: \{m.locales.get(0).unwrap_or("en")}",
    "  deploymentTarget:",
    "    iOS: \"17.0\"",
    "    macOS: \"14.0\"",
    "packages:",
    "  \{m.name}:",
    "    path: .",
    "targets:",
  ]
  let yaml = head.join("\n") +
    "\n" +
    targets(m).map(t => target_yaml(m, t, accent~)).join("")
  if m.modules.contains(Purchase) {
    yaml + storekit_yaml(m)
  } else {
    yaml
  }
}

///|
/// The scheme the purchase module's StoreKit tests run under.
pub fn storekit_scheme(m : Manifest) -> String {
  "\{m.name}StoreKitTests"
}

///|
/// The purchase module's StoreKit tests: a macOS app that hosts them, as
/// StoreKit answers a test session only inside an app, and the tests with
/// the project's StoreKit configuration. Signed to run locally, never for
/// distribution.
fn storekit_yaml(m : Manifest) -> String {
  let host = "\{m.name}StoreKitHost"
  [
    "  \{host}:",
    "    type: application",
    "    platform: macOS",
    "    sources: [StoreKit/Host]",
    "    dependencies:",
    "      - package: \{m.name}",
    "        product: \{m.name}App",
    "    settings:",
    "      base:",
    "        PRODUCT_BUNDLE_IDENTIFIER: \{m.bundle_id}.storekit-host",
    "        GENERATE_INFOPLIST_FILE: YES",
    "        CODE_SIGN_IDENTITY: \"-\"",
    "        CODE_SIGN_STYLE: Manual",
    "  \{storekit_scheme(m)}:",
    "    type: bundle.unit-test",
    "    platform: macOS",
    "    sources:",
    "      - StoreKit/Tests",
    "      - path: StoreKit/Products.storekit",
    "        buildPhase: resources",
    "    dependencies:",
    "      - target: \{host}",
    "      - package: \{m.name}",
    "        product: \{m.name}App",
    "    settings:",
    "      base:",
    "        PRODUCT_BUNDLE_IDENTIFIER: \{m.bundle_id}.storekit-tests",
    "        GENERATE_INFOPLIST_FILE: YES",
    "        CODE_SIGN_IDENTITY: \"-\"",
    "        CODE_SIGN_STYLE: Manual",
    "        TEST_HOST: \"$(BUILT_PRODUCTS_DIR)/\{host}.app/Contents/MacOS/\{host}\"",
    "        BUNDLE_LOADER: \"$(TEST_HOST)\"",
    "    scheme:",
    "      testTargets: [\{storekit_scheme(m)}]",
  ].join("\n") +
  "\n"
}

///|
/// What a project ignores: build output, the generated Xcode project and
/// the last upgrade's copies.
let gitignore : String =
  #|.build/
  #|.swiftpm/*
  #|!.swiftpm/xcode/
  #|.swiftpm/xcode/*
  #|!.swiftpm/xcode/package.xcworkspace/
  #|.swiftpm/xcode/package.xcworkspace/*
  #|!.swiftpm/xcode/package.xcworkspace/contents.xcworkspacedata
  #|*.xcodeproj/
  #|.tide/rollback/
  #|

///|
/// The documents of the project's own that Swift is written from, besides
/// the design system: the OpenAPI document and the tracking plan. A
/// project's copy is read in place of the template's.
pub fn documents() -> Array[String] {
  [openapi_path, tracking_plan_path]
}

///|
/// The files generated from a document, by their template path: each one's
/// document, and the generator that writes it.
let generated : Array[(String, String, (String) -> String raise DocumentError)] = [
  (
    "Sources/\{template_name}App/API/APIClient.swift",
    openapi_path,
    openapi_client,
  ),
  (
    "Sources/\{template_name}App/Analytics/Events.swift",
    tracking_plan_path,
    tracking_events,
  ),
]

///|
/// The template's own seed documents: what a project starts from, and what
/// a test holds the template's generated files to.
pub fn template_text(path : String) -> String {
  template(path)
}

///|
/// The seeds of the modules, besides the documents: the StoreKit
/// configuration.
let module_seeds : Array[String] = ["StoreKit/Products.storekit"]

///|
/// Every file this build writes for `m`, by path. `system` is the project's
/// design system, which DesignTokens.swift and its test are written from;
/// `docs` holds
/// the project's text of each of `documents()` it has, the rest read from
/// the template; `own` the project's text of each file this build merges
/// into (`merged_paths`), by path. A document a declared module needs and
/// that does not read is refused, each fault naming where.
pub fn files(
  m : Manifest,
  system : @tokens.DesignSystem,
  docs~ : Map[String, String] = Map([]),
  own~ : Map[String, String] = Map([]),
) -> Array[File] raise DocumentError {
  let found : Array[File] = []
  let faults = []
  let tokens_path = "Sources/\{template_name}App/DesignTokens.swift"
  let tokens_test_path = "Tests/\{template_name}AppTests/DesignTokensTests.swift"
  for entry in template_files {
    let (path, text) = entry
    if module_of(path) is Some(owner) && !m.modules.contains(owner) {
      continue
    }
    let named = path.replace_all(old=template_name, new=m.name)
    let generator = generated.iter().find_first(g => g.0 == path)
    if generator is Some((_, doc, write)) {
      let content = write(docs.get(doc).unwrap_or(template(doc))) catch {
        DocumentError(found) => {
          faults.append(found)
          ""
        }
      }
      found.push({ path: named, content, ownership: Owned, })
    } else if documents().contains(path) ||
      module_seeds.contains(path) ||
      // The design plan: the project's from the moment it is written.
      path == plan_path {
      found.push({ path, content: text, ownership: Seed, })
    } else if path == design_system_path {
      let content = match own.get(path) {
        Some(had) => merged_design_system(m, had)
        None => seed_design_system(m)
      }
      found.push({ path, content, ownership: Merged, })
    } else if path == strings_path(template_name) ||
      path == xcstrings_path(template_name, "Sample") {
      found.push({
        path: named,
        content: string_catalog(m, text, own=own.get(named)),
        ownership: Merged,
      })
    } else if path == tokens_path {
      found.push({ path: named, content: system.swift(), ownership: Owned, })
    } else if path == tokens_test_path {
      found.push({
        path: named,
        content: system.swift_test("\{m.name}App"),
        ownership: Owned,
      })
    } else {
      found.push({
        path: named,
        content: only_declared(text, m).replace_all(
          old=template_name,
          new=m.name,
        ),
        ownership: Owned,
      })
    }
  }
  if !faults.is_empty() {
    raise DocumentError(faults)
  }
  found.push({
    path: "project.yml",
    content: project_yaml(m, accent=has_accent(system)),
    ownership: Owned,
  })
  found.push({ path: info_path, content: info_plist(m), ownership: Owned, })
  found.push({ path: ".gitignore", content: gitignore, ownership: Owned, })
  found.push({
    path: package_workspace_data,
    content: package_workspace,
    ownership: Owned,
  })
  found.append(assets(m, system))
  found.append(delivery_seeds(m))
  found.sort_by((a, b) => a.path.compare(b.path))
  found
}

///|
/// `text` as JSON, `None` when it is not: the template's own files, which a
/// test holds to parse.
fn parsed(text : String) -> Json? {
  Some(@json.parse(text)) catch {
    _ => None
  }
}

///|
/// Where the checks keep what they build and log, in the project: ignored
/// by git, as `.build/` is.
pub let check_dir : String = ".build/tide"

///|
/// Where `xcodebuild` builds, in the project.
let derived_data_dir : String = "\{check_dir}/DerivedData"

///|
/// Where the hosts build the scenes library, in the project, each build in
/// a directory of its own.
pub let scenes_dir : String = "\{check_dir}/scenes"

///|
/// The package's own workspace, the one Xcode writes when it opens
/// `Package.swift`: the one place `xcodebuild` finds the package's scheme,
/// `<Name>-Package`, beside the Xcode project. Kept in git, so a clone
/// checks as it is.
let package_workspace_path : String = ".swiftpm/xcode/package.xcworkspace"

///|
let package_workspace_data : String = "\{package_workspace_path}/contents.xcworkspacedata"

///|
let package_workspace : String =
  #|<?xml version="1.0" encoding="UTF-8"?>
  #|<Workspace
  #|   version = "1.0">
  #|   <FileRef
  #|      location = "self:">
  #|   </FileRef>
  #|</Workspace>
  #|

///|
/// The commands that build and test the project at `dir` on this Mac, each
/// as its program and arguments: the package's tests, the Xcode project,
/// then each app target built for a generic device, unsigned, and with the
/// purchase module its StoreKit tests on this Mac. None names a simulator.
pub fn checks(dir : String, m : Manifest) -> Array[Array[String]] {
  let found = [package_test(dir, m), xcodegen(dir)] +
    targets(m).map(t => xcodebuild(dir, m, t, "build"))
  if m.modules.contains(Purchase) {
    found.push(storekit_test(dir, m))
  }
  found
}

///|
/// The package's tests: `swift test`, which builds them for macOS, when the
/// project has a Mac target. Without one its views may use what only iOS
/// has, so they run under Mac Catalyst, built with iOS's SDK, on this Mac:
/// no simulator, and nothing needs an `#if os(iOS)` for the tests' sake.
fn package_test(dir : String, m : Manifest) -> Array[String] {
  if m.platforms.contains(MacOS) {
    return ["swift", "test", "--package-path", dir]
  }
  [
    "xcodebuild",
    "test",
    "-workspace",
    "\{dir}/\{package_workspace_path}",
    "-scheme",
    "\{m.name}-Package",
    "-destination",
    "platform=macOS,variant=Mac Catalyst",
    "-derivedDataPath",
    "\{dir}/\{derived_data_dir}",
  ]
}

///|
/// The purchase module's StoreKit tests, run on this Mac in their host app,
/// each test held to 60 s so a hang fails rather than waits.
fn storekit_test(dir : String, m : Manifest) -> Array[String] {
  [
    "xcodebuild",
    "test",
    "-project",
    "\{dir}/\{m.name}.xcodeproj",
    "-scheme",
    storekit_scheme(m),
    "-destination",
    "platform=macOS",
    "-derivedDataPath",
    "\{dir}/\{derived_data_dir}",
    "-test-timeouts-enabled",
    "YES",
    "-maximum-test-execution-time-allowance",
    "60",
  ]
}

///|
/// The command that runs `verb` of the native host `exe`, the one this
/// tide-xcode built, `build` naming it in every record it writes, on the
/// scenes library of the project at `dir`, `extra` after: on the host of
/// `on`'s platform, the iOS host for iOS and iPadOS, the macOS host for
/// macOS (ADR 0016, ADR 0019); it draws the variants of the project's
/// platforms alone (`--targets`).
pub fn host(
  exe : String,
  build : Json,
  dir : String,
  m : Manifest,
  verb : String,
  on~ : @design.Platform,
  extra~ : Array[String] = [],
) -> Array[String] {
  [
    exe,
    verb,
    "--host-build",
    build.stringify(),
    "--package",
    dir,
    "--product",
    m.scenes(),
    "--targets",
    m.platforms.iter().map(p => p.name()).join(","),
    "--platform",
    on.host().name(),
  ] +
  extra
}

///|
/// The library product that holds the project's scenes, which a host loads.
pub fn Manifest::scenes(self : Manifest) -> String {
  "\{self.name}Scenes"
}

///|
/// The hosts the project's platforms need, each once, in the order of its
/// platforms: what every run over its scenes is partitioned by.
pub fn Manifest::hosts(self : Manifest) -> Array[@design.Platform] {
  let hosts = []
  for p in self.platforms {
    if !hosts.contains(p.host()) {
      hosts.push(p.host())
    }
  }
  hosts
}

///|
/// The command that writes the Xcode project of the project at `dir`.
pub fn xcodegen(dir : String) -> Array[String] {
  ["xcodegen", "generate", "--spec", "\{dir}/project.yml", "--project", dir]
}

///|
/// The `xcodebuild` command that runs `action` on target `t` of the project
/// at `dir`, for a generic device, unsigned, into the checks' directory;
/// `extra` before the signing setting.
pub fn xcodebuild(
  dir : String,
  m : Manifest,
  t : Target,
  action : String,
  extra~ : Array[String] = [],
) -> Array[String] {
  [
    "xcodebuild",
    action,
    "-project",
    "\{dir}/\{m.name}.xcodeproj",
    "-scheme",
    t.name,
    "-destination",
    "generic/platform=\{t.platform}",
    "-derivedDataPath",
    "\{dir}/\{derived_data_dir}",
  ] +
  extra +
  ["CODE_SIGNING_ALLOWED=NO"]
}

///|
/// Whether `argv` would boot, lease or drive a simulator: a run refuses it.
pub fn simulated(argv : Array[String]) -> Bool {
  argv
  .iter()
  .any(a => {
    a.to_lower().contains("simulator") || a == "simctl" || a == "simhangar"
  })
}
