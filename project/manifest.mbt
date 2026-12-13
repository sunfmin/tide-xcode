///|
/// The manifest's kind, as its `kind` field writes it.
pub let manifest_kind : String = "tide-xcode.project"

///|
/// The manifest's path in a project.
pub let manifest_path : String = "tide-xcode.json"

///|
/// The template's own name: every path and file of it has the project's
/// name in its place.
let template_name : String = "TideStarter"

///|
/// The fields a manifest holds, besides `kind` and `version`.
let manifest_fields : Array[String] = [
  "name", "bundle_id", "summary", "platforms", "locales", "editions", "app_version",
  "build", "core_flows", "team", "modules", "owner_key",
]

///|
/// A core flow: a product-critical path, named before it is built, whose
/// integration stays closed until the owner approves it (ADR 0005).
#derive(Eq, Debug)
pub(all) struct Flow {
  id : String
  summary : String
  scenarios : FixedArray[String]
  /// The trot-cli flow recorded for each target, `ios/iphone` to its name:
  /// one flow per target, sharing one script (trot-cli ADR 0012). A target
  /// it does not name is the flow named `id`.
  flows : FixedArray[(String, String)]
}

///|
/// The name of the trot-cli flow recorded for `target`, as `self` binds it.
pub fn Flow::recorded(self : Flow, target : @protocol.Target) -> String {
  let wire = target_name(target)
  match self.flows.iter().find_first(f => f.0 == wire) {
    Some((_, name)) => name
    None => self.id
  }
}

///|
/// How a manifest writes `target`: `ios/iphone`.
pub fn target_name(target : @protocol.Target) -> String {
  "\{target.platform}/\{target.device_family}"
}

///|
/// A project, as its manifest declares it: the one file the owner edits to
/// change what `upgrade` writes.
#derive(Eq, Debug)
pub(all) struct Manifest {
  name : String
  bundle_id : String
  summary : String
  platforms : FixedArray[@design.Platform]
  locales : FixedArray[String]
  editions : FixedArray[String]
  app_version : String
  build : Int32
  core_flows : FixedArray[Flow]
  /// The owner's Apple Developer Team ID the targets sign with; none until
  /// the owner names it.
  team : String?
  /// The capability modules `add` wrote, in `Module::all`'s order.
  modules : FixedArray[Module]
  /// The public key of the owner's Moonlight passkey, base64 DER, pinned by
  /// the owner: only verdicts it signs open a core flow's integration (ADR
  /// 0005). None until the owner pins it.
  owner_key : String?
}

///|
/// The starter's core flows: the paths the template's scenarios declare,
/// each to be approved by the owner before it meets a live service.
pub fn starter_flows() -> FixedArray[Flow] {
  [
    {
      id: "create-item",
      summary: "Type a title on the list and add it as a new item.",
      scenarios: ["add-item"],
      flows: [],
    },
    {
      id: "edit-item",
      summary: "Open an item from the list, rename it, and return to the list.",
      scenarios: ["edit-item"],
      flows: [],
    },
    {
      id: "complete-item",
      summary: "Open an item from the list, mark it done, and return to the list.",
      scenarios: ["complete-item"],
      flows: [],
    },
  ]
}

///|
/// A new project's manifest: version 1.0.0, build 1, one edition, the
/// starter's core flows.
pub fn Manifest::new(
  name~ : String,
  bundle_id~ : String,
  summary~ : String,
  platforms~ : Array[@design.Platform],
  locales~ : Array[String],
  editions~ : Array[String],
) -> Manifest {
  {
    name,
    bundle_id,
    summary,
    platforms: FixedArray::from_array(platforms),
    locales: FixedArray::from_array(locales),
    editions: FixedArray::from_array(editions),
    app_version: "1.0.0",
    build: 1,
    core_flows: starter_flows(),
    team: None,
    modules: [],
    owner_key: None,
  }
}

///|
pub impl ToJson for Flow with fn to_json(self) {
  let json : Json = {
    "id": Json::string(self.id),
    "summary": Json::string(self.summary),
    "scenarios": ToJson::to_json(self.scenarios),
  }
  if !self.flows.is_empty() && json is Object(o) {
    o["flows"] = Json::object(
      Map::from_array(
        self.flows.iter().map(f => (f.0, Json::string(f.1))).collect(),
      ),
    )
  }
  json
}

///|
pub impl ToJson for Manifest with fn to_json(self) {
  let json : Json = {
    "kind": Json::string(manifest_kind),
    "version": Json::number(1),
    "name": Json::string(self.name),
    "bundle_id": Json::string(self.bundle_id),
    "summary": Json::string(self.summary),
    "platforms": ToJson::to_json(self.platforms.map(p => p.name())),
    "locales": ToJson::to_json(self.locales),
    "editions": ToJson::to_json(self.editions),
    "app_version": Json::string(self.app_version),
    "build": Json::number(self.build.to_double()),
    "core_flows": ToJson::to_json(self.core_flows),
    "modules": ToJson::to_json(self.modules.map(m => @help.Table::code(m))),
  }
  guard json is Object(o) else { return json }
  if self.team is Some(team) {
    o["team"] = Json::string(team)
  }
  if self.owner_key is Some(key) {
    o["owner_key"] = Json::string(key)
  }
  json
}

///|
/// The manifest's text, as `new` writes it.
pub fn Manifest::text(self : Manifest) -> String {
  ToJson::to_json(self).stringify(indent=2) + "\n"
}

///|
/// The manifest `json` reads as, refused as a document is refused. What it
/// declares is judged by `problems`.
pub fn Manifest::read(json : Json) -> Manifest raise @input.InputError {
  let o = @input.Obj::stamped(
    json, "the manifest", manifest_kind, 1, manifest_fields,
  )
  let platforms = o
    .strings("platforms")
    .map(name => {
      guard @design.Platform::parse(name) is Some(p) else {
        raise @input.BadInput(
          "the manifest's platform `\{name}` is none of iOS, iPadOS, macOS",
        )
      }
      p
    })
  let modules = o
    .strings("modules")
    .map(code => {
      guard Module::parse(code) is Some(m) else {
        raise @input.BadInput(
          "the manifest's module `\{code}` is none of \{Module::all().map(m => @help.Table::code(m)).join(", ")}",
        )
      }
      m
    })
  let build = o.number("build")
  guard build == build.to_int().to_double() else {
    raise @input.BadInput("the manifest's `build` is not a whole number")
  }
  {
    name: o.string("name"),
    bundle_id: o.string("bundle_id"),
    summary: o.string_or_none("summary").unwrap_or(""),
    platforms: FixedArray::from_array(platforms),
    locales: FixedArray::from_array(o.strings("locales")),
    editions: FixedArray::from_array(o.strings("editions")),
    app_version: o.string("app_version"),
    build: build.to_int(),
    core_flows: FixedArray::from_array(
      o
      .items("core_flows")
      .mapi((i, item) => {
        let f = @input.Obj::new(item, "the manifest's core_flows[\{i}]", [
          "id", "summary", "scenarios", "flows",
        ])
        let flows = match f.get("flows") {
          None => []
          Some(Object(named)) => {
            let flows = []
            for target, name in named {
              guard name is String(name) else {
                raise @input.BadInput(
                  "\{f.at("flows")}.\{target} is no flow's name: name the trot-cli flow recorded for that target",
                )
              }
              flows.push((target, name))
            }
            flows
          }
          Some(_) =>
            raise @input.BadInput(
              "\{f.at("flows")} is not an object of each target's flow: {\"ios/iphone\": \"<flow>\"}",
            )
        }
        {
          id: f.string("id"),
          summary: f.string("summary"),
          scenarios: FixedArray::from_array(f.strings("scenarios")),
          flows: FixedArray::from_array(flows),
        }
      }),
    ),
    team: o.string_or_none("team"),
    modules: FixedArray::from_array(modules),
    owner_key: o.string_or_none("owner_key"),
  }
}

///|
/// The module names a project may not take: its targets would clash with
/// them.
let reserved_names : Array[String] = [
  "App", "TideScene", "SwiftUI", "Foundation", "XCTest", "Testing", "UIKit", "AppKit",
  "Combine", "Observation", "Swift", "StoreKit",
]

///|
/// Whether `s` is an ASCII letter, then letters and digits, at most `most`.
fn identifier(s : String, most : Int32) -> Bool {
  if s.length() == 0 || s.length() > most {
    return false
  }
  let mut first = true
  for c in s {
    let letter = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
    let digit = c >= '0' && c <= '9'
    if !(letter || (!first && digit)) {
      return false
    }
    first = false
  }
  true
}

///|
/// Whether `s` is a reverse-DNS identifier: two or more parts of letters,
/// digits and `-`, each starting with a letter, joined by `.`.
fn reverse_dns(s : String) -> Bool {
  let parts = s.split(".").to_array()
  parts.length() >= 2 &&
  parts
  .iter()
  .all(part => {
    let mut ok = part.length() > 0
    let mut first = true
    for c in part {
      let letter = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z')
      let other = (c >= '0' && c <= '9') || c == '-'
      if !(letter || (!first && other)) {
        ok = false
      }
      first = false
    }
    ok
  })
}

///|
/// Whether `s` is a version App Store Connect takes: one to three integers
/// joined by `.`.
fn app_version(s : String) -> Bool {
  let parts = s.split(".").to_array()
  parts.length() >= 1 &&
  parts.length() <= 3 &&
  parts
  .iter()
  .all(p => {
    p.length() > 0 && p.length() <= 9 && p.iter().all(c => c >= '0' && c <= '9')
  })
}

///|
/// The locales the template has words for: its development locale, then
/// each its string catalog translates into.
pub fn supported_locales() -> Array[String] {
  let found = ["en"]
  guard parsed(template(strings_path(template_name))) is Some(Object(o)) else {
    return found
  }
  for ls in localizations(o) {
    for locale, _ in ls {
      if !found.contains(locale) {
        found.push(locale)
      }
    }
  }
  found
}

///|
/// Whether `s` names a locale as Xcode's String Catalog does: a language of
/// two or three lowercase letters, then a script (`Hans`) and a region
/// (`BR`, `419`), either optional, joined by `-`.
fn locale_identifier(s : String) -> Bool {
  let parts = s.split("-").map(p => p.to_owned()).to_array()
  let letters = (p : String, lower : Bool) => {
    p
    .iter()
    .all(c => if lower { c >= 'a' && c <= 'z' } else { c >= 'A' && c <= 'Z' })
  }
  let language = parts[0]
  guard (language.length() == 2 || language.length() == 3) &&
    letters(language, true) &&
    parts.length() <= 3 else {
    return false
  }
  let mut i = 1
  if i < parts.length() &&
    parts[i].length() == 4 &&
    parts[i].iter().take(1).all(c => c >= 'A' && c <= 'Z') &&
    parts[i].iter().drop(1).all(c => c >= 'a' && c <= 'z') {
    i += 1
  }
  if i < parts.length() &&
    (
      (parts[i].length() == 2 && letters(parts[i], false)) ||
      (parts[i].length() == 3 && parts[i].iter().all(c => c >= '0' && c <= '9'))
    ) {
    i += 1
  }
  i == parts.length()
}

///|
/// Everything wrong with what the manifest declares, each a sentence with
/// its fix: empty when `upgrade` can write it.
pub fn Manifest::problems(self : Manifest) -> Array[String] {
  let found = []
  if !identifier(self.name, 40) || reserved_names.contains(self.name) {
    found.push(
      "the name `\{self.name}` is no app name: an ASCII letter, then letters and digits, at most 40, and none of \{reserved_names.join(", ")}",
    )
  }
  if !reverse_dns(self.bundle_id) {
    found.push(
      "the bundle identifier `\{self.bundle_id}` is not reverse-DNS, such as `com.example.todo`",
    )
  }
  if self.platforms.is_empty() {
    found.push("no platform: name one or more of iOS, iPadOS, macOS")
  }
  for i, p in self.platforms {
    if self.platforms[:i].contains(p) {
      found.push("the platform `\{p.name()}` is named twice")
    }
  }
  if self.locales.get(0) != Some("en") {
    found.push(
      "the locales do not start with `en`: the screens' source strings are English, the development locale",
    )
  }
  for i, l in self.locales {
    if !locale_identifier(l) {
      found.push(
        "the locale `\{l}` is no locale Xcode names: a language of two or three lowercase letters, then a script and a region if it needs them, joined by `-`, such as `ja`, `pt-BR` or `zh-Hans`",
      )
    } else if self.locales[:i].contains(l) {
      found.push("the locale `\{l}` is named twice")
    }
  }
  if self.editions.is_empty() {
    found.push("no edition: name the main one, such as `main`")
  }
  for i, e in self.editions {
    if !identifier(e, 16) || e.to_lower() != e {
      found.push(
        "the edition `\{e}` is no edition name: a lowercase letter, then lowercase letters and digits, at most 16",
      )
    } else if self.editions[:i].contains(e) {
      found.push("the edition `\{e}` is named twice")
    }
  }
  if !app_version(self.app_version) {
    found.push(
      "the app version `\{self.app_version}` is not one to three integers joined by `.`, such as `1.2.3`",
    )
  }
  if self.team is Some(team) &&
    !(team.length() == 10 &&
    team.iter().all(c => (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9'))) {
    found.push(
      "the team `\{team}` is no Team ID: ten upper-case letters and digits, as the account's Membership details give it",
    )
  }
  if self.build < 1 {
    found.push("the build `\{self.build}` is not a positive whole number")
  }
  for i, wanted in self.modules {
    let code = @help.Table::code(wanted)
    if self.modules[:i].contains(wanted) {
      found.push("the module `\{code}` is declared twice")
    }
    for needed in wanted.requires() {
      if !self.modules.contains(needed) {
        found.push(
          "the module `\{code}` needs `\{@help.Table::code(needed)}`, which the manifest does not declare: add it first",
        )
      }
    }
  }
  for i, f in self.core_flows {
    if f.scenarios.is_empty() {
      found.push(
        "the core flow `\{f.id}` names no scenario: name the scenarios that demonstrate it",
      )
    }
    if self.core_flows[:i].iter().any(g => g.id == f.id) {
      found.push("the core flow `\{f.id}` is declared twice")
    }
    let needed = self.platforms
      .iter()
      .map(p => target_name(p.target()))
      .collect()
    for named in f.flows {
      let (target, _) = named
      if !needed.contains(target) {
        found.push(
          "the core flow `\{f.id}` names a flow for `\{target}`, which none of the platforms needs: name one for each of \{needed.join(", ")}",
        )
      }
    }
  }
  found
}

///|
/// Which part of the app version `version` raises.
#derive(Eq, Debug)
pub(all) enum Bump {
  Major
  Minor
  Patch
}

///|
/// Every bump, in the order the manual lists them.
pub fn Bump::all() -> Array[Bump] {
  [Major, Minor, Patch]
}

///|
pub impl @help.Table for Bump with fn code(self) {
  match self {
    Major => "major"
    Minor => "minor"
    Patch => "patch"
  }
}

///|
pub impl @help.Table for Bump with fn help(self) {
  match self {
    Major => "`1.4.2` becomes `2.0.0`."
    Minor => "`1.4.2` becomes `1.5.0`."
    Patch => "`1.4.2` becomes `1.4.3`."
  }
}

///|
/// The parts of an app version `app_version` accepts, three of them.
fn version_parts(v : String) -> Array[Int32] {
  let parts = v
    .split(".")
    .map(p => {
      p.iter().fold(init=0, (n, c) => n * 10 + (c.to_int() - '0'.to_int()))
    })
    .to_array()
  while parts.length() < 3 {
    parts.push(0)
  }
  parts
}

///|
/// The manifest of the next build: its build one higher, its app version
/// `to` when given, else raised as `bump` says, else the same. A
/// version lower than this one, or none App Store Connect takes, is a
/// problem, as `problems` words one.
pub fn Manifest::next(
  self : Manifest,
  bump~ : Bump?,
  to~ : String?,
) -> Result[Manifest, String] {
  let was = version_parts(self.app_version)
  let version = match (to, bump) {
    (Some(v), _) => v
    (None, Some(Major)) => "\{was[0] + 1}.0.0"
    (None, Some(Minor)) => "\{was[0]}.\{was[1] + 1}.0"
    (None, Some(Patch)) => "\{was[0]}.\{was[1]}.\{was[2] + 1}"
    (None, None) => self.app_version
  }
  if !app_version(version) {
    return Err(
      "the app version `\{version}` is not one to three integers joined by `.`, such as `1.2.3`",
    )
  }
  let now = version_parts(version)
  if now[0] < was[0] ||
    (
      now[0] == was[0] &&
      (now[1] < was[1] || (now[1] == was[1] && now[2] < was[2]))
    ) {
    return Err(
      "the app version `\{version}` is lower than the project's `\{self.app_version}`: App Store Connect takes only a higher one",
    )
  }
  Ok({ ..self, app_version: version, build: self.build + 1, })
}
