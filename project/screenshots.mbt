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
  /// The platform that requires it, whose own host alone draws it.
  platform : @design.Platform
  /// The device a host's variant of it names, one of the platform's
  /// `devices`: it picks the simulator that draws it.
  device : String
  width : Int32
  height : Int32
  scale : Int32
  /// Every size in pixels App Store Connect takes for it.
  accepted : FixedArray[(Int32, Int32)]
  /// The day, `YYYY-MM-DD`, from which App Store Connect requires it;
  /// `None` when it does already. Before it, a gap of it is `advised`.
  required_from : String?
  /// Whether a core flow's approval waits for the owner's verdict on its
  /// captures. iPhone Duo's wait for none: no simulator unfolds, so its
  /// inner display is drawn as no device shows it, and the review judges
  /// both from the evidence (ADR 0070).
  approved : Bool
}

///|
/// The displays App Store Connect requires (Apple, “Screenshot
/// specifications”, read 2026-12-13, ADR 0010), by the platform that
/// requires each: an iPhone with Dynamic Island, medium display, portrait;
/// iPhone Duo folded, its outer display, and unfolded, its inner one (read
/// 2026-12-17: "Starting in April 2027, screenshots will be required for
/// any app using the iOS 27.1 SDK or later", ADR 0070); the 13-inch iPad,
/// portrait; the Mac, 16:10.
let required_displays : Array[Display] = [
  {
    id: "iphone-6.3",
    name: "iPhone 6.3-inch display",
    platform: IOS,
    device: "iPhone",
    width: 393,
    height: 852,
    scale: 3,
    accepted: [(1179, 2556), (1206, 2622)],
    required_from: None,
    approved: true,
  },
  {
    id: "iphone-duo-outer",
    name: "iPhone Duo outer display",
    platform: IOS,
    device: "iPhone Duo",
    width: 466,
    height: 678,
    scale: 3,
    accepted: [(1398, 2034), (2034, 1398)],
    required_from: Some("2027-04-01"),
    approved: false,
  },
  {
    id: "iphone-duo-inner",
    name: "iPhone Duo inner display",
    platform: IOS,
    device: "iPhone Duo",
    width: 669,
    height: 951,
    scale: 3,
    accepted: [(2007, 2853), (2853, 2007)],
    required_from: Some("2027-04-01"),
    approved: false,
  },
  {
    id: "ipad-13",
    name: "iPad 13-inch display",
    platform: IPadOS,
    device: "iPad",
    width: 1032,
    height: 1376,
    scale: 2,
    accepted: [(2064, 2752), (2048, 2732)],
    required_from: None,
    approved: true,
  },
  {
    id: "mac",
    name: "Mac",
    platform: MacOS,
    device: "Mac",
    width: 1440,
    height: 900,
    scale: 2,
    accepted: [(1280, 800), (1440, 900), (2560, 1600), (2880, 1800)],
    required_from: None,
    approved: true,
  },
]

///|
/// Whether App Store Connect requires `self` on `today`, `YYYY-MM-DD`: a
/// display it does not yet is drawn and reviewed, but its screenshot gap is
/// `advised` until the day it does.
pub fn Display::required(self : Display, today~ : String) -> Bool {
  match self.required_from {
    Some(from) => today >= from
    None => true
  }
}

///|
/// The displays `m`'s platforms require screenshots of.
pub fn displays(m : Manifest) -> Array[Display] {
  required_displays.filter(d => m.platforms.contains(d.platform))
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
/// Why no host here draws `self`, or "" when the macOS host does: only its
/// platform's own host draws a screenshot (ADR 0002).
pub fn Shot::undrawable(self : Shot) -> String {
  self.display.platform.unavailable()
}

///|
/// The variant the host draws `self` in: the display's device, points,
/// light, the default text size, the shot's locale.
pub fn Shot::variant(self : Shot) -> @hostwire.Variant {
  {
    id: "\{self.display.id}-\{self.locale}",
    platform: self.display.device,
    width: self.display.width.to_double(),
    height: self.display.height.to_double(),
    dark: false,
    text_size: "large",
    locale: self.locale,
  }
}

///|
/// The screenshots edition `e` lists in locale `l`, `names` in order, on
/// each display `m` requires.
fn shots_of(
  m : Manifest,
  e : String,
  l : String,
  names : Array[String],
) -> Array[Shot] {
  displays(m)
  .iter()
  .flat_map(display => {
    names
    .iter()
    .mapi((i, scenario) => {
      let n = if i < 9 { "0\{i + 1}" } else { "\{i + 1}" }
      {
        edition: e,
        locale: l,
        display,
        scenario,
        path: "\{screenshots_dir}/\{e}/\{l}/\{display.id}/\{n}-\{scenario}.png",
      }
    })
  })
  .collect()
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
/// answering each shot's path with its file's size and alpha and the host
/// the record says drew it, `None` when there is no PNG there. A shot no
/// host here draws blocks, whatever file is at its path, and so does one
/// its platform's own host did not draw (ADR 0016): an older AppKit drawing
/// of an iPhone is no screenshot of one. `None` for `drawn` when no
/// screenshots were ever taken: one pending gap, to take them. A gap of a
/// display App Store Connect does not require on `today`, `YYYY-MM-DD`, is
/// `advised`, and blocks from the day it does.
pub fn screenshot_gaps(
  shots : Array[Shot],
  drawn : ((String) -> (Int32, Int32, Bool, String?)?)?,
  today~ : String,
) -> Array[Gap] {
  let undrawn = []
  let drawable = []
  let gap = (into : Array[Gap], shot : Shot, message : String, fix : String) => {
    let (weight, until) = match shot.display.required_from {
      Some(from) if !shot.display.required(today~) =>
        (Advised, " (App Store Connect takes it, and requires it from \{from})")
      _ => (Blocking, "")
    }
    into.push({
      key: "store.screenshots.\{shot.edition}.\{shot.locale}.\{shot.display.id}.\{shot.scenario}",
      weight,
      message: "the \{shot.display.name} screenshot of `\{shot.scenario}` for `\{shot.edition}` in `\{shot.locale}`\{message}\{until}",
      fix,
    })
  }
  for shot in shots {
    match shot.undrawable() {
      "" => drawable.push(shot)
      why =>
        gap(
          undrawn,
          shot,
          " has no host to draw it: \{why}",
          "draw it on an \{shot.display.platform.host().name()} host; none stands in for one",
        )
    }
  }
  guard drawn is Some(drawn) else {
    return [
      ..undrawn,
      {
        key: "store.screenshots",
        weight: Pending,
        message: "no store screenshots taken: \{screenshots_path} is missing",
        fix: "run `release screenshots` on the project: it draws each scenario the listing names on each display, in each locale",
      },
    ]
  }
  for shot in drawable {
    let again = (message : String) => {
      gap(
        undrawn,
        shot,
        ", \{shot.path}, \{message}",
        "run `release screenshots` on the project again",
      )
    }
    match drawn(shot.path) {
      None => again("is missing")
      Some((w, h, alpha, host)) => {
        let sizes = shot.display.accepted
          .iter()
          .map(s => "\{s.0}x\{s.1}")
          .collect()
        let historical = shot.display.platform.provenance(host)
        if historical != "" {
          again("is \{historical}")
        } else if !shot.display.accepted.contains((w, h)) {
          again("is \{w}x\{h}: App Store Connect takes \{sizes.join(", ")}")
        } else if alpha {
          again("has an alpha channel, which App Store Connect refuses")
        }
      }
    }
  }
  undrawn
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
  /// The host that drew it: its provenance.
  host : String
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
      "height", "sha256", "host", "approximations",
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
      host: s.string_or_none("host").unwrap_or(""),
      approximations: FixedArray::from_array(s.strings("approximations")),
    }
  })
}
