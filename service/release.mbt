///|
/// Each Swift file under the project's app sources, by path and text.
async fn swift_sources(dir : String) -> Array[(String, String)] {
  let found = []
  for top in ["Sources", "App"] {
    if !@fs.exists(at(dir, top)) {
      continue
    }
    @fs.walk(at(dir, top), (path, names) => {
      for name in names {
        if name.has_suffix(".swift") {
          let file = "\{path}/\{name}"
          if existing(file) is Some(text) {
            found.push((file[dir.length() + 1:].to_owned(), text))
          }
        }
      }
    })
  }
  found.sort_by((a, b) => a.0.compare(b.0))
  found
}

///|
/// What each target needs to sign, and every gap between the project at
/// `dir` and its delivery.
async fn ready(
  dir : String,
) -> (Seen, Array[@project.Signing], Array[@project.Gap]) {
  let seen = see(dir)
  let m = seen.manifest
  let listing = match existing(at(dir, @project.listing_path)) {
    None =>
      [
        @project.Gap::{
          key: "listing",
          weight: Blocking,
          message: "no store listing, \{@project.listing_path}",
          fix: "run `\{@core.binary} upgrade \{dir}`: it writes one for each edition and locale, for you to fill in",
        },
      ]
    Some(text) =>
      @project.listing_gaps(m, @input.parse(text, "the listing")) catch {
        e => raise Stop(@core.Answer::input(e))
      }
  }
  let (signing, gaps) = @project.readiness(
    m,
    yaml=existing(at(dir, "project.yml")).unwrap_or(""),
    privacy=existing(at(dir, @project.privacy_path)),
    icon=@fs.exists(at(dir, "App/AppIcon.icon/icon.json")) ||
      @fs.exists(at(dir, "App/Assets.xcassets/AppIcon.appiconset")),
    sources=swift_sources(dir),
    listing~,
  )
  (seen, signing, gaps)
}

///|
/// The JSON of `key` in the property list at `path`, read by `plutil`;
/// `Null` when it does not read.
async fn plist(path : String, key : String) -> Json {
  let ran = @process.run(
    "plutil",
    ["-extract", key, "json", "-o", "-", path],
    stdin=Empty,
    stdout=Collect,
    stderr=Discard,
    accepted_exit_code=_ => true,
  )
  if ran.exit_code != 0 {
    return Json::null()
  }
  @json.parse(ran.stdout_text()) catch {
    _ => Json::null()
  }
}

///|
/// The kilobytes under `path`, as `du` counts them.
async fn kilobytes(path : String) -> Int32 {
  let ran = @process.run(
    "du",
    ["-sk", path],
    stdin=Empty,
    stdout=Collect,
    stderr=Discard,
    accepted_exit_code=_ => true,
  )
  let text = ran.stdout_text() catch { _ => "" }
  text
  .iter()
  .take_while(c => c >= '0' && c <= '9')
  .fold(init=0, (n, c) => n * 10 + (c.to_int() - '0'.to_int()))
}

///|
/// `release rehearse`: archives each target unsigned, checks what each
/// archive holds against the manifest, and answers what an upload would
/// send. It sends nothing.
async fn rehearse(dir : String) -> @core.Answer {
  let (seen, _, gaps) = ready(dir)
  let m = seen.manifest
  let logs = at(dir, "\{@project.check_dir}/logs")
  let generate = @project.checks(dir, m)[1]
  let (_, code) = step(generate, "\{logs}/rehearse-xcodegen.log")
  if code != 0 {
    raise Stop(
      failed(dir, generate, code, 0.0, "\{logs}/rehearse-xcodegen.log"),
    )
  }
  let archives : Array[@core.Archive] = []
  for t in @project.targets(m) {
    let path = at(dir, "\{@project.check_dir}/archives/\{t.name}.xcarchive")
    @fs.remove(path, recursive=true, allow_missing=true)
    let argv = [
      "xcodebuild",
      "archive",
      "-project",
      "\{dir}/\{m.name}.xcodeproj",
      "-scheme",
      t.name,
      "-destination",
      "generic/platform=\{t.platform}",
      "-derivedDataPath",
      "\{dir}/\{@project.check_dir}/DerivedData",
      "-archivePath",
      path,
      "CODE_SIGNING_ALLOWED=NO",
    ]
    let log = "\{logs}/archive-\{t.name}.log"
    let (seconds, code) = step(argv, log)
    if code != 0 {
      raise Stop(failed(dir, argv, code, seconds, log))
    }
    let props = match plist("\{path}/Info.plist", "ApplicationProperties") {
      Object(p) => p
      _ => Map([])
    }
    let value = (key : String) => {
      match props.get(key) {
        Some(String(s)) => s
        _ => ""
      }
    }
    let app = "\{path}/Products/\{value("ApplicationPath")}"
    let gap = (key, message) => {
      gaps.push(@project.Gap::{
        key: "export.\{t.name}.\{key}",
        weight: Blocking,
        message: "the archive of `\{t.name}` \{message}",
        fix: "run `\{@core.binary} upgrade \{dir}` and resolve its conflicts, then rehearse again",
      })
    }
    if value("CFBundleIdentifier") != t.bundle_id {
      gap(
        "bundle_id",
        "is `\{value("CFBundleIdentifier")}`, not `\{t.bundle_id}`",
      )
    }
    if value("CFBundleShortVersionString") != m.app_version ||
      value("CFBundleVersion") != m.build.to_string() {
      gap(
        "version",
        "is \{value("CFBundleShortVersionString")} (\{value("CFBundleVersion")}), not the manifest's \{m.app_version} (\{m.build})",
      )
    }
    let (resources, icon) = if t.platform == "macOS" {
      ("\{app}/Contents/Resources", "AppIcon.icns")
    } else {
      (app, "AppIcon60x60@2x.png")
    }
    if !@fs.exists("\{resources}/PrivacyInfo.xcprivacy") {
      gap("privacy", "carries no PrivacyInfo.xcprivacy")
    }
    if t.family != Some("2") && !@fs.exists("\{resources}/\{icon}") {
      gap("icon", "carries no app icon, \{icon}")
    }
    archives.push({
      target: t.name,
      platform: t.platform,
      archive: path,
      seconds,
      sends: if t.platform == "macOS" {
        "\{m.name}.pkg"
      } else {
        "\{m.name}.ipa"
      },
      bundle_id: value("CFBundleIdentifier"),
      app_version: value("CFBundleShortVersionString"),
      build: value("CFBundleVersion"),
      kilobytes: kilobytes(app),
    })
  }
  @core.Answer::rehearsed(
    gaps,
    archives,
    Array::from_fixed_array(m.locales).map(@project.store_locale),
  )
}

///|
/// `release submit` and `publish`: refused here, always. An irreversible
/// step is the owner's own, in App Store Connect: this build carries no
/// client of it, so no request can leave it.
fn owner_only(verb : String) -> @core.Answer {
  let worker = @env.get_env_vars().get("FACTORIUM_WORKER") is Some(_)
  let why = if worker {
    "`release \{verb}` runs under a factorium worker (FACTORIUM_WORKER is set): an irreversible store action is never an agent's"
  } else {
    "`release \{verb}` is the owner's own action: \{@core.binary} carries no App Store Connect client and sends nothing"
  }
  let fix = if verb == "submit" {
    "the owner uploads the archive `release rehearse` names with Xcode's Organizer, then submits the build for review in App Store Connect, signed in to their own account"
  } else {
    "the owner releases the approved version in App Store Connect, signed in to their own account"
  }
  @core.Answer::refuse(OwnerOnly, why, fix)
}
