///|
/// The privacy manifest's path: in the app targets' sources, so each app's
/// bundle carries it.
pub let privacy_path : String = "App/PrivacyInfo.xcprivacy"

///|
/// The store listing's path in a project.
pub let listing_path : String = "store/listing.json"

///|
/// The store listing's kind, as its `kind` field writes it.
pub let listing_kind : String = "tide-xcode.listing"

///|
/// How much a gap in a project's readiness weighs.
#derive(Eq, Debug)
pub(all) enum Weight {
  /// App Store Connect would refuse the upload or the submission.
  Blocking
  /// Only the owner, their account or a physical device can settle it.
  Pending
  /// App Store Connect takes it and will require it from a day the gap
  /// names: blocking from then.
  Advised
}

///|
pub impl @help.Table for Weight with fn code(self) {
  match self {
    Blocking => "blocking"
    Pending => "pending"
    Advised => "advised"
  }
}

///|
pub impl @help.Table for Weight with fn help(self) {
  match self {
    Blocking =>
      "App Store Connect would refuse the upload or the submission as the project stands: correct it as `fix` says."
    Pending =>
      "Nothing here can settle it: the owner's account, the owner's own declaration, or a physical device. It stays listed until it is."
    Advised =>
      "App Store Connect takes it and does not require it yet: the gap names the day it does, from which it is `blocking`. Correct it as `fix` says before then."
  }
}

///|
pub impl ToJson for Weight with fn to_json(self) {
  Json::string(@help.Table::code(self))
}

///|
/// What stands between a project and its delivery.
#derive(Eq, Debug)
pub(all) struct Gap {
  key : String
  weight : Weight
  message : String
  fix : String
}

///|
pub impl ToJson for Gap with fn to_json(self) {
  {
    "key": Json::string(self.key),
    "weight": ToJson::to_json(self.weight),
    "message": Json::string(self.message),
    "fix": Json::string(self.fix),
  }
}

///|
/// What one app target needs to archive and sign, as the project declares
/// it.
#derive(Eq, Debug)
pub(all) struct Signing {
  target : String
  platform : String
  bundle_id : String
  team : String?
  /// The entitlements file each target signs with; none for the template.
  entitlements : String?
  /// The capabilities its entitlements grant, by key.
  capabilities : FixedArray[String]
}

///|
pub impl ToJson for Signing with fn to_json(self) {
  {
    "target": Json::string(self.target),
    "platform": Json::string(self.platform),
    "bundle_id": Json::string(self.bundle_id),
    "team": match self.team {
      Some(t) => Json::string(t)
      None => Json::null()
    },
    "style": "automatic",
    "entitlements": match self.entitlements {
      Some(e) => Json::string(e)
      None => Json::null()
    },
    "capabilities": ToJson::to_json(self.capabilities),
  }
}

///|
/// Each category of required-reason API, as the privacy manifest names it,
/// the reason a generated app declares for it, and the Swift that uses it
/// (Apple, “Describing use of required reason API”, read 2026-12-13).
let required_reason : Array[(String, String, Array[String])] = [
  (
    "NSPrivacyAccessedAPICategoryUserDefaults",
    "CA92.1",
    ["UserDefaults", "@AppStorage", "NSUserDefaults"],
  ),
  (
    "NSPrivacyAccessedAPICategoryFileTimestamp",
    "C617.1",
    [
      "creationDate", "modificationDate", "contentModificationDate", "getattrlist",
      "fstat(", "lstat(", "fstatat(",
    ],
  ),
  (
    "NSPrivacyAccessedAPICategorySystemBootTime",
    "35F9.1",
    ["systemUptime", "mach_absolute_time"],
  ),
  (
    "NSPrivacyAccessedAPICategoryDiskSpace",
    "E174.1",
    [
      "volumeAvailableCapacity", "volumeTotalCapacity", "statfs(", "statvfs(", "systemFreeSize",
    ],
  ),
  (
    "NSPrivacyAccessedAPICategoryActiveKeyboards",
    "54BD.1",
    ["activeInputModes"],
  ),
]

///|
/// The required-reason API categories `sources` use, by path and text, each
/// with the first file that uses it and the reason a generated app declares.
pub fn used_categories(
  sources : Array[(String, String)],
) -> Array[(String, String, String)] {
  let found = []
  for entry in required_reason {
    let (category, reason, symbols) = entry
    for source in sources {
      if symbols.iter().any(s => source.1.contains(s)) {
        found.push((category, source.0, reason))
        break
      }
    }
  }
  found
}

///|
/// The privacy manifest a new project starts from: no tracking, no data
/// collected, no required-reason API, as the template uses none. The
/// project's from then on: declare there what the app collects and uses.
let privacy_manifest : String =
  #|<?xml version="1.0" encoding="UTF-8"?>
  #|<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
  #|<plist version="1.0">
  #|<dict>
  #|	<key>NSPrivacyTracking</key>
  #|	<false/>
  #|	<key>NSPrivacyTrackingDomains</key>
  #|	<array/>
  #|	<key>NSPrivacyCollectedDataTypes</key>
  #|	<array/>
  #|	<key>NSPrivacyAccessedAPITypes</key>
  #|	<array/>
  #|</dict>
  #|</plist>
  #|

///|
/// The App Store Connect locale a manifest locale is listed under.
pub fn store_locale(locale : String) -> String {
  if locale == "en" {
    "en-US"
  } else {
    locale
  }
}

///|
/// The listing a new project starts from: each edition in each locale, its
/// name the app's, everything else for the owner to write.
fn listing_seed(m : Manifest) -> String {
  let text : Json = {
    "name": Json::string(m.name),
    "subtitle": "",
    "description": Json::string(m.summary),
    "keywords": "",
    "promotional_text": "",
    "whats_new": "",
    "screenshots": ToJson::to_json(
      m.core_flows.iter().flat_map(f => f.scenarios.iter()).collect(),
    ),
  }
  let locales = Json::object(Map::from_array(m.locales.map(l => (l, text))))
  let editions = Map::from_array(m.editions.map(e => (e, locales)))
  let json : Json = {
    "kind": Json::string(listing_kind),
    "version": 1,
    "privacy_url": "",
    "support_url": "",
    "marketing_url": "",
    "editions": Json::object(editions),
  }
  json.stringify(indent=2) + "\n"
}

///|
/// The files of a project's delivery: its privacy manifest and its store
/// listing, both the project's from the moment they are written.
pub fn delivery_seeds(m : Manifest) -> Array[File] {
  [
    { path: privacy_path, content: privacy_manifest, ownership: Seed, },
    { path: listing_path, content: listing_seed(m), ownership: Seed, },
  ]
}

///|
/// One listing field's limit in App Store Connect (Apple, “App
/// information” and “Platform version information”, read 2026-12-13): its
/// key, whether it may be empty, and its most characters, or bytes for
/// keywords.
let listing_fields : Array[(String, Bool, Int32)] = [
  ("name", false, 30),
  ("subtitle", true, 30),
  ("description", false, 4000),
  ("keywords", true, 100),
  ("promotional_text", true, 170),
  ("whats_new", true, 4000),
]

///|
/// The listing `json` read: everything App Store Connect would refuse of
/// it (each edition and locale of `m`, its fields within their limits, and
/// the URLs it needs), and each screenshot it names, on each display `m`
/// requires. An edition or locale it lacks is a gap, not a shot.
pub fn read_listing(
  m : Manifest,
  json : Json,
) -> (Array[Gap], Array[Shot]) raise @input.InputError {
  let gaps = []
  let shots = []
  let gap = (key, message, fix) => {
    gaps.push({ key, weight: Blocking, message, fix, })
  }
  let o = @input.Obj::stamped(json, "the listing", listing_kind, 1, [
    "privacy_url", "support_url", "marketing_url", "editions",
  ])
  for url in ["privacy_url", "support_url", "marketing_url"] {
    let value = o.string_or_none(url).unwrap_or("")
    if value == "" && url != "marketing_url" {
      gap(
        "listing.\{url}",
        "the listing has no `\{url}`, which App Store Connect requires",
        "write the full URL, `https://…`, in \{listing_path}",
      )
    } else if value != "" &&
      !(value.has_prefix("https://") || value.has_prefix("http://")) {
      gap(
        "listing.\{url}",
        "the listing's `\{url}` `\{value}` names no protocol",
        "write the full URL, `https://…`",
      )
    }
  }
  let editions = Map::from_array(o.entries("editions"))
  for e in m.editions {
    guard editions.get(e) is Some(locales) else {
      gap(
        "listing.\{e}",
        "the listing has no edition `\{e}`",
        "add `\{e}` under `editions` in \{listing_path}, each locale's text in it",
      )
      continue
    }
    let locales = @input.Obj::new(
      locales,
      "the listing's \{e}",
      Array::from_fixed_array(m.locales),
    )
    for l in m.locales {
      let at = "listing.\{e}.\{l}"
      guard locales.get(l) is Some(text) else {
        gap(
          at,
          "the listing of `\{e}` has no locale `\{l}` (`\{store_locale(l)}` in App Store Connect)",
          "add `\{l}` under `editions.\{e}` in \{listing_path}",
        )
        continue
      }
      let f = @input.Obj::new(
        text,
        "the listing's \{e}.\{l}",
        listing_fields.map(f => f.0) + ["screenshots"],
      )
      for field in listing_fields {
        let (key, optional, most) = field
        let value = f.string_or_none(key).unwrap_or("")
        let length = if key == "keywords" {
          @utf8.encode(value).length()
        } else {
          value.iter().count()
        }
        let unit = if key == "keywords" { "bytes" } else { "characters" }
        if !optional && value == "" {
          gap(
            "\{at}.\{key}",
            "the listing of `\{e}` in `\{l}` has no `\{key}`",
            "write it in \{listing_path}",
          )
        } else if length > most || (key == "name" && length < 2) {
          gap(
            "\{at}.\{key}",
            "the listing of `\{e}` in `\{l}` has a `\{key}` of \{length} \{unit}: App Store Connect takes \{if key == "name" { "2 to " } else { "at most " }}\{most}",
            "shorten it in \{listing_path}",
          )
        }
      }
      let names = f.strings("screenshots")
      shots.append(shots_of(m, e, l, names))
      let named = names.length()
      if named == 0 || named > screenshots_most {
        gap(
          "\{at}.screenshots",
          "the listing of `\{e}` in `\{l}` names \{named} screenshots: App Store Connect takes 1 to \{screenshots_most} for each display",
          "name the scenarios its screenshots show under `screenshots` in \{listing_path}",
        )
      }
    }
  }
  (gaps, shots)
}

///|
/// Each scenario the listing's `shots` name that `declared`, the app's
/// scenarios, does not hold: `release screenshots` cannot draw it, so it
/// blocks, once for each edition and locale. Its fix names the scenarios
/// the app has, those of `m`'s core flows, its core tasks', first.
pub fn unnamed_screenshots(
  m : Manifest,
  shots : Array[Shot],
  declared~ : Array[String],
) -> Array[Gap] {
  let core = []
  for flow in m.core_flows {
    for s in flow.scenarios {
      if declared.contains(s) && !core.contains(s) {
        core.push(s)
      }
    }
  }
  let has = (core + declared.filter(s => !core.contains(s)))
    .map(s => "`\{s}`")
    .join(", ")
  let fix = if has == "" {
    "declare the scenarios the screenshots show in the app's sources, its core tasks' first, and name them under `screenshots` in \{listing_path}"
  } else {
    "name a scenario the app has under `screenshots` in \{listing_path}, its core tasks' first: \{has}"
  }
  let gaps : Array[Gap] = []
  for shot in shots {
    let key = "listing.\{shot.edition}.\{shot.locale}.screenshots.\{shot.scenario}"
    if !declared.contains(shot.scenario) && !gaps.iter().any(g => g.key == key) {
      gaps.push({
        key,
        weight: Blocking,
        message: "the listing of `\{shot.edition}` in `\{shot.locale}` names the screenshot `\{shot.scenario}`, which no scenario of the app declares: `release screenshots` cannot draw it",
        fix,
      })
    }
  }
  gaps
}

///|
/// What only a physical device, or the owner's account, can verify: it
/// stays pending whatever the project declares.
let device_pending : Array[(String, String)] = [
  (
    "device.launch", "the app's launch, safe areas, status bar and keyboard on an iPhone and an iPad: the iOS host runs iOS on this Mac with Apple silicon, which is no device, and the macOS host never draws its screens",
  ),
  (
    "device.performance", "the ADR 0002 budget on a device: `tide-xcode measure` times it on this Mac only",
  ),
  (
    "device.input", "touch, haptics, sensors, camera and notifications: nothing here drives or receives them",
  ),
  (
    "device.signing", "a signed archive installs and runs: no certificate or provisioning profile is used here",
  ),
  (
    "store.app_privacy", "the App Privacy answers in App Store Connect, which must agree with the privacy manifest",
  ),
]

///|
/// What each target of `m` needs to archive and sign, and every gap between
/// the project and its delivery. `yaml` is project.yml as it is,
/// `privacy` the privacy manifest's text, `icon` whether the app icon is
/// there, `sources` each Swift file's path and text, `listing` the
/// listing's gaps and `screenshots` the store screenshots', already read.
pub fn readiness(
  m : Manifest,
  yaml~ : String,
  privacy~ : String?,
  icon~ : Bool,
  sources~ : Array[(String, String)],
  listing~ : Array[Gap],
  screenshots~ : Array[Gap],
) -> (Array[Signing], Array[Gap]) {
  let gaps : Array[Gap] = []
  let signing = targets(m).map(t => {
    target: t.name,
    platform: t.platform,
    bundle_id: t.bundle_id,
    team: m.team,
    entitlements: None,
    capabilities: [],
  })
  match m.team {
    None =>
      gaps.push({
        key: "signing.team",
        weight: Blocking,
        message: "no development team: no archive can be signed for App Store Connect",
        fix: "set `team` in \{manifest_path} to the 10-character Team ID of the owner's Apple Developer account (its Membership details), then run `upgrade`",
      })
    Some(_) if !yaml.contains("DEVELOPMENT_TEAM:") =>
      gaps.push({
        key: "signing.team",
        weight: Blocking,
        message: "the manifest's team is not in project.yml",
        fix: "run `upgrade`, or resolve project.yml's conflict",
      })
    Some(_) => ()
  }
  let ids = []
  for t in signing {
    if !ids.contains(t.bundle_id) {
      ids.push(t.bundle_id)
      gaps.push({
        key: "signing.bundle_id.\{t.bundle_id}",
        weight: Pending,
        message: "`\{t.bundle_id}` must be registered to the team and given an app record in App Store Connect: nothing here reads the owner's account",
        fix: "the owner registers it (Xcode's automatic signing does on the first signed archive) and creates its app record",
      })
    }
  }
  match privacy {
    None =>
      gaps.push({
        key: "privacy.manifest",
        weight: Blocking,
        message: "no privacy manifest, \{privacy_path}",
        fix: "run `upgrade`: it writes one declaring no tracking, no data collected and no required-reason API; then declare what the app does",
      })
    Some(text) =>
      for used in used_categories(sources) {
        let (category, path, reason) = used
        if !text.contains("<string>\{category}</string>") {
          gaps.push({
            key: "privacy.api.\{category}",
            weight: Blocking,
            message: "\{path} uses a required-reason API of `\{category}`, which the privacy manifest does not declare: App Store Connect refuses the upload",
            fix: "add `\{category}` to `NSPrivacyAccessedAPITypes` in \{privacy_path} with the reason that applies, such as `\{reason}`",
          })
        }
      }
  }
  if !yaml.contains("INFOPLIST_KEY_ITSAppUsesNonExemptEncryption:") {
    gaps.push({
      key: "compliance.encryption",
      weight: Blocking,
      message: "the targets do not declare whether the app uses non-exempt encryption",
      fix: "run `upgrade`, or resolve project.yml's conflict: the template declares `NO`, as it uses none; set it `YES` once the app does",
    })
  }
  if !icon {
    gaps.push({
      key: "assets.icon",
      weight: Blocking,
      message: "no app icon",
      fix: "declare `accent` in the design system and run `upgrade`, or give the targets an icon of your own",
    })
  }
  gaps.append(listing)
  gaps.append(screenshots)
  for p in device_pending {
    gaps.push({
      key: p.0,
      weight: Pending,
      message: p.1,
      fix: "run it on a device, or in App Store Connect, before submitting",
    })
  }
  (signing, gaps)
}
