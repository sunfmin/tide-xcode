///|
/// The design system's token the app icon's glyph is drawn in.
let on_accent_token : String = "text.onAccent"

///|
/// The asset catalog's path, in the app targets' sources.
let catalog_path : String = "App/Assets.xcassets"

///|
/// The Icon Composer icon's path, in the app targets' sources: one file of
/// layers Xcode renders for every platform and size.
let icon_path : String = "App/AppIcon.icon"

///|
/// The fixed values, light then dark, of the color token `name` of `system`,
/// if it declares it; a system color is none, the system draws it.
fn color(
  system : @tokens.DesignSystem,
  name : String,
) -> (@tokens.Rgb?, @tokens.Rgb?) {
  match system.colors.iter().find_first(c => c.name == name) {
    Some(c) => (c.light.bind(v => v.hex()), c.dark.bind(v => v.hex()))
    None => (None, None)
  }
}

///|
/// Whether `system` declares a fixed accent color: the asset catalog carries
/// one, and the targets name it, only then. A system tint is the default.
pub fn has_accent(system : @tokens.DesignSystem) -> Bool {
  color(system, @tokens.accent_token).0 is Some(_)
}

///|
/// An asset catalog color of `rgb` on the devices of `idiom`, for the dark
/// appearance when `dark`.
fn catalog_color(
  rgb : @tokens.Rgb,
  dark~ : Bool,
  idiom~ : String = "universal",
) -> Json {
  let hex = rgb.hex()
  let channel = (i : Int32) => Json::string("0x" + hex[i:i + 2].to_owned())
  let entry : Map[String, Json] = {
    "color": {
      "color-space": "srgb",
      "components": {
        "alpha": "1.000",
        "blue": channel(5),
        "green": channel(3),
        "red": channel(1),
      },
    },
    "idiom": Json::string(idiom),
  }
  if dark {
    entry["appearances"] = [{ "appearance": "luminosity", "value": "dark" }]
  }
  Json::object(entry)
}

///|
/// The asset catalog's `info`, as Xcode writes it.
let catalog_info : Json = { "author": "xcode", "version": 1 }

///|
/// A channel 0 to 255 as Icon Composer writes it: `0.04314`.
fn unit(channel : Int32) -> String {
  let v = (channel * 100000 + 127) / 255
  let digits = (100000 + v % 100000).to_string()
  "\{v / 100000}.\{digits[1:]}"
}

///|
/// The asset catalog and the app icon of `m`, from `system`'s accent: the
/// catalog's accent color in each appearance, on a Mac the accent's fill, as
/// AppKit puts a selected row's white text on it, and an icon of the app's
/// initial on the accent. tide-xcode's until edited, as every file it writes
/// is: replace the icon's glyph with the app's own, and an upgrade keeps it.
pub fn assets(m : Manifest, system : @tokens.DesignSystem) -> Array[File] {
  let found : Array[File] = []
  let file = (path, json : Json) => {
    found.push({
      path,
      content: json.stringify(indent=2) + "\n",
      ownership: Owned,
    })
  }
  file("\{catalog_path}/Contents.json", { "info": catalog_info })
  guard color(system, @tokens.accent_token) is (Some(light), dark) else {
    return found
  }
  let colors = [catalog_color(light, dark=false)]
  if dark is Some(dark) && dark != light {
    colors.push(catalog_color(dark, dark=true))
  }
  let fill = color(system, @tokens.accent_fill_token)
  if fill is (Some(fill_light), fill_dark) && fill != (Some(light), dark) {
    colors.push(catalog_color(fill_light, dark=false, idiom="mac"))
    if fill_dark is Some(fill_dark) {
      colors.push(catalog_color(fill_dark, dark=true, idiom="mac"))
    }
  }
  file("\{catalog_path}/AccentColor.colorset/Contents.json", {
    "colors": Json::array(colors),
    "info": catalog_info,
  })
  let fill = "extended-srgb:\{unit(light.r)},\{unit(light.g)},\{unit(light.b)},1.00000"
  file("\{icon_path}/icon.json", {
    "fill": { "automatic-gradient": Json::string(fill) },
    "groups": [{ "layers": [{ "image-name": "glyph.svg", "name": "glyph" }] }],
    "supported-platforms": { "circles": ["watchOS"], "squares": "shared" },
  })
  let ink = match color(system, on_accent_token).0 {
    Some(c) => c.hex()
    None => "#FFFFFF"
  }
  let initial = m.name[0:1].to_owned()
  found.push({
    path: "\{icon_path}/Assets/glyph.svg",
    content: (
      #|<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">
      #|  <text x="512" y="672" font-family="-apple-system, Helvetica, sans-serif" font-size="520" font-weight="700" fill="INK" text-anchor="middle">INITIAL</text>
      #|</svg>
      #|
    )
    .replace(old="INK", new=ink)
    .replace(old="INITIAL", new=initial),
    ownership: Owned,
  })
  found
}
