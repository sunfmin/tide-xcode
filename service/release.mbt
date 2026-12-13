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
  let listing_path = at(dir, @project.listing_path)
  let (listing, shots) = if @fs.exists(listing_path) {
    read(listing_path, "the listing", json => @project.read_listing(m, json))
  } else {
    let none : Array[@project.Shot] = []
    let gaps = [
      @project.Gap::{
        key: "listing",
        weight: Blocking,
        message: "no store listing, \{@project.listing_path}",
        fix: "run `\{@core.binary} upgrade \{dir}`: it writes one for each edition and locale, for you to fill in",
      },
    ]
    (gaps, none)
  }
  let (signing, gaps) = @project.readiness(
    m,
    yaml=existing(at(dir, "project.yml")).unwrap_or(""),
    privacy=existing(at(dir, @project.privacy_path)),
    icon=@fs.exists(at(dir, "App/AppIcon.icon/icon.json")) ||
      @fs.exists(at(dir, "App/Assets.xcassets/AppIcon.appiconset")),
    sources=swift_sources(dir),
    listing~,
    screenshots=@project.screenshot_gaps(shots, drawn(dir, shots)),
  )
  (seen, signing, gaps)
}

///|
/// What each of `shots` is in the project at `dir`, its size and alpha as
/// its PNG's header says and the host its record says drew it, by path;
/// `None` when no screenshots were taken.
async fn drawn(
  dir : String,
  shots : Array[@project.Shot],
) -> ((String) -> (Int32, Int32, Bool, String?)?)? {
  if !@fs.exists(at(dir, @project.screenshots_path)) {
    return None
  }
  let hosts : Map[String, String] = Map([])
  for s in screenshots_taken(dir) {
    if s.host != "" {
      hosts[s.path] = s.host
    }
  }
  let sizes = Map([])
  for shot in shots {
    let path = at(dir, shot.path)
    if @fs.exists(path) &&
      @project.png_size(@fs.read_binary(path)) is Some((w, h, alpha)) {
      sizes[shot.path] = (w, h, alpha, hosts.get(shot.path))
    }
  }
  Some(path => sizes.get(path))
}

///|
/// The store screenshots of the project at `dir`, as its record keeps
/// them; none before `release screenshots`.
async fn screenshots_taken(dir : String) -> Array[@project.Screenshot] {
  let path = at(dir, @project.screenshots_path)
  if !@fs.exists(path) {
    return []
  }
  read(path, "the screenshots' record", @project.read_screenshots)
}

///|
/// `release screenshots`: for each edition, builds the scenes library with
/// the edition's compilation condition, and draws each shot the listing names
/// into a staging directory. Only once every edition is drawn does it take
/// the place of the project's screenshots, with their record.
async fn screenshots(dir : String) -> @core.Answer {
  let seen = see(dir)
  let m = seen.manifest
  let listing_path = at(dir, @project.listing_path)
  if !@fs.exists(listing_path) {
    raise Stop(
      @core.Answer::refuse(
        BadProject,
        "no store listing, \{@project.listing_path}: it names the scenarios the screenshots show",
        "run `\{@core.binary} upgrade \{dir}`: it writes one for each edition and locale",
      ),
    )
  }
  let (_, shots) = read(listing_path, "the listing", json => {
    @project.read_listing(m, json)
  })
  let work = at(dir, @project.check_dir)
  let staging = "\{work}/screenshots"
  @fs.remove(staging, recursive=true, allow_missing=true)
  let ran : Array[@core.Ran] = []
  let taken : Array[@project.Screenshot] = []
  let failing : Array[String] = []
  let mut revision = ""
  // Each edition's shots, drawn by each platform's own host apart: the iOS
  // host's for iPhone and iPad displays, the macOS host's for Mac ones
  // (ADR 0016). A host this tide-xcode does not drive leaves its displays
  // a readiness gap, never drawn by another.
  for edition in m.editions {
    for host in m.hosts() {
      let mine = shots.filter(s => {
        s.edition == edition &&
        s.display.platform.host() == host &&
        s.undrawable() == ""
      })
      if mine.is_empty() {
        continue
      }
      let drawn_by = "\{edition}-\{host.name()}"
      let plan : Json = {
        "shots": Json::array(
          mine.map(s => {
            "path": Json::string("\{staging}/\{s.path}"),
            "scenario": Json::string(s.scenario),
            "variant": s.variant(),
            "scale": Json::number(s.display.scale.to_double()),
          }),
        ),
      }
      let plan_path = "\{staging}/\{drawn_by}.plan.json"
      put(plan_path, plan.stringify())
      // The host the project carries (ADR 0012) draws the edition's shots;
      // a project older than the template that gave it `screenshots` is
      // told to upgrade.
      let argv = @project.host(dir, m, "screenshots", on=host, extra=[
        "--plan",
        plan_path,
        "--define",
        "EDITION_\{edition.to_upper()}",
        "--scratch-path",
        "\{work}/scenes/\{edition}",
        "--out",
        "\{staging}/\{drawn_by}.json",
      ])
      let log = "\{work}/logs/screenshots-\{drawn_by}.log"
      let (seconds, code) = step(argv, log)
      ran.push({ command: argv.join(" "), seconds, log, })
      if code != 0 {
        raise Stop(
          failed(
            dir,
            argv,
            code,
            seconds,
            log,
            failure=(
              "the \{host.name()} host drew nothing for `\{edition}`",
              "correct what the log names; a project whose tide-host has no `screenshots` is older than this tide-xcode: run `\{@core.binary} upgrade \{dir}` first",
            ),
          ),
        )
      }
      let text = existing("\{staging}/\{drawn_by}.json").unwrap_or("")
      let answer = @input.parse(text, "the host's answer") catch {
        e => raise Stop(@core.Answer::input(e))
      }
      if refusal(answer, edition~, dir~, project=m.name) is Some(refused) {
        raise Stop(refused)
      }
      let o = match answer {
        Object(o) => o
        _ => Map([])
      }
      if o.get("revision") is Some(String(r)) {
        revision = r
      }
      if o.get("failing") is Some(Object(f)) {
        for scenario, _ in f {
          if !failing.contains(scenario) {
            failing.push(scenario)
          }
        }
      }
      guard o.get("captures") is Some(Array(captures)) else { continue }
      for i, s in mine {
        guard captures.get(i) is Some(Object(c)) else { continue }
        let number = (key : String) => {
          match c.get(key) {
            Some(Number(n, ..)) => n.to_int()
            _ => 0
          }
        }
        taken.push({
          edition: s.edition,
          locale: s.locale,
          store_locale: @project.store_locale(s.locale),
          display: s.display.id,
          scenario: s.scenario,
          path: s.path,
          width: number("width"),
          height: number("height"),
          sha256: match c.get("sha256") {
            Some(String(d)) => d
            _ => ""
          },
          host: match c.get("host") {
            Some(String(h)) => h
            _ => ""
          },
          approximations: FixedArray::from_array(
            strings(c.get("approximations")),
          ),
        })
      }
    }
  }
  // Every edition drew: the staged tree, its record in it, takes the place
  // of the screenshots at once.
  put(
    "\{staging}/\{@project.screenshots_path}",
    @project.screenshots_record(revision, taken),
  )
  let target = at(dir, @project.screenshots_dir)
  @fs.remove(target, recursive=true, allow_missing=true)
  @fs.rename("\{staging}/\{@project.screenshots_dir}", target)
  let record = at(dir, @project.screenshots_path)
  @core.Answer::drawn(
    record,
    taken,
    failing~,
    gaps=@project.screenshot_gaps(shots, drawn(dir, shots)),
    steps=ran,
  )
}

///|
/// The strings of `json`, an array the host answered; none when it is not.
fn strings(json : Json?) -> Array[String] {
  guard json is Some(Array(a)) else { return [] }
  a.filter_map(x => if x is String(x) { Some(x) } else { None })
}

///|
/// The refusal of the host's screenshots `answer` for `edition` of
/// `project`, at `dir`, if it is one: no captures, a scenario the project does not
/// declare, or a shot refused as another platform's.
fn refusal(
  answer : Json,
  edition~ : String,
  dir~ : String,
  project~ : String,
) -> @core.Answer? {
  let o = match answer {
    Object(o) => o
    _ => Map([])
  }
  if o.get("captures") is None {
    return Some(
      @core.Answer::refuse(
        BuildFailed,
        "the host answered no captures for `\{edition}`: \{answer.stringify()}",
        "run `\{@core.binary} upgrade \{dir}`: its tide-host is older than this tide-xcode",
      ),
    )
  }
  let unknown = strings(o.get("unknown"))
  if !unknown.is_empty() {
    return Some(
      @core.Answer::refuse(
        BadProject,
        "the listing names \{unknown.map(n => "`\{n}`").join(", ")}, which `\{project}` declares no scenario of; it declares \{strings(o.get("declared")).join(", ")}",
        "name only declared scenarios under `screenshots` in \{@project.listing_path}, or declare the scenario in Sources/\{project}App",
      ),
    )
  }
  if o.get("uncovered") is Some(Array([_, ..])) {
    return Some(
      @core.Answer::refuse(
        BuildFailed,
        "the host refused shots of `\{edition}` as another platform's: \{o.get("uncovered").unwrap().stringify()}",
        "only the platform's own host draws its screenshots: nothing is taken in their place",
      ),
    )
  }
  None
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
  let generate = @project.xcodegen(dir)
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
    let argv = @project.xcodebuild(dir, m, t, "archive", extra=[
      "-archivePath", path,
    ])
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
    screenshots_taken(dir),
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
