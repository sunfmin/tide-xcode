///|
/// Where `release screenshots` writes a project's store screenshots, each
/// at `<edition>/<locale>/<display>/<nn>-<scenario>.png` under it.
pub let screenshots_dir : String = "store/screenshots"

///|
/// The record of the last `release screenshots`: each image's display,
/// locale, scenario, digest and approximations.
pub let screenshots_path : String = "store/screenshots/manifest.json"

///|
/// The record's kind, as its `kind` field writes it.
pub let screenshots_kind : String = "tide-xcode.screenshots"

///|
/// The most screenshots App Store Connect takes for one display and locale.
pub let screenshots_most : Int32 = 10

///|
/// A display size App Store Connect requires screenshots of, and the one
/// size of it the host draws: `width` by `height` points at `scale`.
#derive(Eq, Debug)
pub(all) struct Display {
  /// Its key in paths and gaps, such as `iphone-6.3`.
  id : String
  /// Its name in App Store Connect.
  name : String
  /// The platform the host's variant stands for: `iPhone`, `iPad` or `Mac`.
  platform : String
  width : Int32
  height : Int32
  scale : Int32
  /// Every size in pixels App Store Connect takes for it.
  accepted : FixedArray[(Int32, Int32)]
}

///|
pub impl ToJson for Display with fn to_json(self) {
  {
    "id": Json::string(self.id),
    "name": Json::string(self.name),
    "pixels": Json::string(
      "\{self.width * self.scale}x\{self.height * self.scale}",
    ),
  }
}

///|
/// The displays App Store Connect requires (Apple, “Screenshot
/// specifications”, read 2026-12-13, ADR 0010), by the platform that
/// requires each: an iPhone with Dynamic Island, medium display, portrait;
/// the 13-inch iPad, portrait; the Mac, 16:10.
let required_displays : Array[(@design.Platform, Display)] = [
  (
    IOS,
    {
      id: "iphone-6.3",
      name: "iPhone 6.3-inch display",
      platform: "iPhone",
      width: 393,
      height: 852,
      scale: 3,
      accepted: [(1179, 2556), (1206, 2622)],
    },
  ),
  (
    IPadOS,
    {
      id: "ipad-13",
      name: "iPad 13-inch display",
      platform: "iPad",
      width: 1032,
      height: 1376,
      scale: 2,
      accepted: [(2064, 2752), (2048, 2732)],
    },
  ),
  (
    MacOS,
    {
      id: "mac",
      name: "Mac",
      platform: "Mac",
      width: 1440,
      height: 900,
      scale: 2,
      accepted: [(1280, 800), (1440, 900), (2560, 1600), (2880, 1800)],
    },
  ),
]

///|
/// The displays `m`'s platforms require screenshots of.
pub fn displays(m : Manifest) -> Array[Display] {
  required_displays.filter(d => m.platforms.contains(d.0)).map(d => d.1)
}

///|
/// One screenshot the listing asks for: a scenario in an edition and
/// locale, on a display, at its path in the project.
#derive(Eq, Debug)
pub(all) struct Shot {
  edition : String
  locale : String
  display : Display
  scenario : String
  path : String
}

///|
/// The variant the host draws `self` in, as its `Variant` reads JSON: the
/// display's points, light, the default text size, the shot's locale.
pub fn Shot::variant(self : Shot) -> Json {
  {
    "id": Json::string("\{self.display.id}-\{self.locale}"),
    "platform": Json::string(self.display.platform),
    "width": Json::number(self.display.width.to_double()),
    "height": Json::number(self.display.height.to_double()),
    "dark": false,
    "textSize": "large",
    "locale": Json::string(self.locale),
  }
}

///|
/// Every screenshot the listing `json` names: each edition and locale of
/// `m` it holds, on each display `m` requires, each scenario in the order
/// it lists them. An edition or locale it lacks is a listing gap, not a
/// shot.
pub fn shots(m : Manifest, json : Json) -> Array[Shot] {
  let found = []
  guard json is Object(o) && o.get("editions") is Some(Object(editions)) else {
    return found
  }
  for e in m.editions {
    guard editions.get(e) is Some(Object(locales)) else { continue }
    for l in m.locales {
      guard locales.get(l) is Some(Object(text)) &&
        text.get("screenshots") is Some(Array(names)) else {
        continue
      }
      for display in displays(m) {
        for i, name in names {
          guard name is String(scenario) else { continue }
          let n = if i < 9 { "0\{i + 1}" } else { "\{i + 1}" }
          found.push({
            edition: e,
            locale: l,
            display,
            scenario,
            path: "\{screenshots_dir}/\{e}/\{l}/\{display.id}/\{n}-\{scenario}.png",
          })
        }
      }
    }
  }
  found
}

///|
/// A PNG's width, height and whether it carries alpha, as its header
/// says; `None` when `bytes` is no PNG.
pub fn png_size(bytes : Bytes) -> (Int32, Int32, Bool)? {
  if bytes.length() < 26 ||
    bytes[0:8].to_owned() != b"\x89PNG\r\n\x1a\n" ||
    bytes[12:16].to_owned() != b"IHDR" {
    return None
  }
  let int = (at : Int32) => {
    (bytes[at].to_int() << 24) |
    (bytes[at + 1].to_int() << 16) |
    (bytes[at + 2].to_int() << 8) |
    bytes[at + 3].to_int()
  }
  // Colour types 4 and 6 carry an alpha channel.
  let colour = bytes[25].to_int()
  Some((int(16), int(20), colour == 4 || colour == 6))
}

///|
/// Every gap between `shots` and what App Store Connect takes, `drawn`
/// answering each shot's path with its file's size and alpha, `None` when
/// there is no PNG there. `None` for `drawn` when no screenshots were ever
/// taken: one pending gap, to take them.
pub fn screenshot_gaps(
  shots : Array[Shot],
  drawn : ((String) -> (Int32, Int32, Bool)?)?,
) -> Array[Gap] {
  guard drawn is Some(drawn) else {
    return [
      {
        key: "store.screenshots",
        weight: Pending,
        message: "no store screenshots taken: \{screenshots_path} is missing",
        fix: "run `release screenshots` on the project: it draws each scenario the listing names on each display, in each locale",
      },
    ]
  }
  let gaps = []
  for shot in shots {
    let at = "\{shot.edition}.\{shot.locale}.\{shot.display.id}.\{shot.scenario}"
    let gap = (message : String) => {
      gaps.push({
        key: "store.screenshots.\{at}",
        weight: Blocking,
        message: "the \{shot.display.name} screenshot of `\{shot.scenario}` for `\{shot.edition}` in `\{shot.locale}`, \{shot.path}, \{message}",
        fix: "run `release screenshots` on the project again",
      })
    }
    match drawn(shot.path) {
      None => gap("is missing")
      Some((w, h, alpha)) => {
        let sizes = shot.display.accepted
          .iter()
          .map(s => "\{s.0}x\{s.1}")
          .collect()
        if !shot.display.accepted.contains((w, h)) {
          gap("is \{w}x\{h}: App Store Connect takes \{sizes.join(", ")}")
        } else if alpha {
          gap("has an alpha channel, which App Store Connect refuses")
        }
      }
    }
  }
  gaps
}

///|
/// One screenshot as the record keeps it: what it shows, where, its size,
/// digest, and what the host draws differently from the device (ADR 0002).
#derive(Eq, Debug, ToJson)
pub(all) struct Screenshot {
  edition : String
  locale : String
  /// The locale's name in App Store Connect.
  store_locale : String
  display : String
  scenario : String
  path : String
  width : Int32
  height : Int32
  sha256 : String
  approximations : FixedArray[String]
}

///|
/// The record's text: `revision`, the digest of the scenes' sources the
/// screenshots were drawn from, and each screenshot.
pub fn screenshots_record(
  revision : String,
  screenshots : Array[Screenshot],
) -> String {
  let json : Json = {
    "kind": Json::string(screenshots_kind),
    "version": 1,
    "revision": Json::string(revision),
    "screenshots": ToJson::to_json(screenshots),
  }
  json.stringify(indent=2) + "\n"
}

///|
/// The screenshots the record `json` keeps, refused as a document is.
pub fn read_screenshots(
  json : Json,
) -> Array[Screenshot] raise @input.InputError {
  let o = @input.Obj::stamped(
    json,
    "the screenshots' record",
    screenshots_kind,
    1,
    ["revision", "screenshots"],
  )
  o
  .items("screenshots")
  .mapi((i, item) => {
    let s = @input.Obj::new(item, "the screenshots' record's [\{i}]", [
      "edition", "locale", "store_locale", "display", "scenario", "path", "width",
      "height", "sha256", "approximations",
    ])
    {
      edition: s.string("edition"),
      locale: s.string("locale"),
      store_locale: s.string("store_locale"),
      display: s.string("display"),
      scenario: s.string("scenario"),
      path: s.string("path"),
      width: s.number("width").to_int(),
      height: s.number("height").to_int(),
      sha256: s.string("sha256"),
      approximations: FixedArray::from_array(s.strings("approximations")),
    }
  })
}

///|
/// The native host's package, as `release screenshots` writes it into a
/// project to build: each file by its path in it.
pub fn host_package() -> Array[(String, String)] {
  host_files
}
