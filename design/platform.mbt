///|
/// A platform an entry applies to.
#derive(Eq, Debug)
pub(all) enum Platform {
  IOS
  IPadOS
  MacOS
}

///|
/// Every platform, in the order the manual lists them.
pub fn Platform::all() -> Array[Platform] {
  [IOS, IPadOS, MacOS]
}

///|
/// The platform's name as Apple writes it.
pub fn Platform::name(self : Platform) -> String {
  match self {
    IOS => "iOS"
    IPadOS => "iPadOS"
    MacOS => "macOS"
  }
}

///|
pub impl @help.Table for Platform with fn code(self) {
  match self {
    IOS => "ios"
    IPadOS => "ipados"
    MacOS => "macos"
  }
}

///|
pub impl @help.Table for Platform with fn help(self) {
  match self {
    IOS => "iPhone. The catalog's `通用` (every platform) includes it."
    IPadOS => "iPad. The catalog's `通用` includes it."
    MacOS => "Mac. The catalog's `通用` includes it."
  }
}

///|
/// Who a host draws for, as `tide-host --pool` takes it: the iOS host's app
/// takes an identifier of that pool alone (docs/adr/0034-identifier-pools.md).
#derive(Eq, Debug)
pub(all) enum Pool {
  Host
  Live
}

///|
/// Every pool, in the order the manual lists them.
pub fn Pool::all() -> Array[Pool] {
  [Host, Live]
}

///|
pub impl @help.Table for Pool with fn code(self) {
  match self {
    Host => "host"
    Live => "live"
  }
}

///|
pub impl @help.Table for Pool with fn help(self) {
  match self {
    Host =>
      "Identifiers `dev.tidexcode.host` and `dev.tidexcode.host.<n>`: a worker's, as are those of evidence, captures and every other command."
    Live =>
      "Identifiers `dev.tidexcode.live.<n>`: for what a person looks at, as `tide-xcode live` serves."
  }
}

///|
/// The platforms whose hosts this tide-xcode drives: the macOS host and
/// the iOS host (ADR 0017). Taking one out stops its platforms with the
/// remedy, and nothing stands in for it (ADR 0016).
pub let hosts : Array[Platform] = [MacOS, IOS]

///|
/// The platform whose host renders `self`'s screens (ADR 0016), as
/// fixtures/platforms.json holds it for both sides: iOS for iOS and
/// iPadOS, macOS for macOS; its `name` is the host's. Nothing else, not a
/// size, a name, a phase or which host is at hand, moves a platform to
/// another host.
pub fn Platform::host(self : Platform) -> Platform {
  match self {
    IOS | IPadOS => IOS
    MacOS => MacOS
  }
}

///|
/// Whether `self` scales text with Dynamic Type: iOS and iPadOS do; macOS
/// does not, so a Mac variant keeps the default text size, `large`, as the
/// host's `Variant.refusal` holds it.
pub fn Platform::dynamic_type(self : Platform) -> Bool {
  self.host() is IOS
}

///|
/// The device a host's variant names for `self`: `iPhone`, `iPad`, `Mac`.
pub fn Platform::device(self : Platform) -> String {
  match self {
    IOS => "iPhone"
    IPadOS => "iPad"
    MacOS => "Mac"
  }
}

///|
/// Every device a host's variant names for `self`, `device` first: iOS
/// runs on the iPhone and on iPhone Duo, which draws in a simulator of its
/// own (fixtures/platforms.json).
pub fn Platform::devices(self : Platform) -> Array[String] {
  match self {
    IOS => [self.device(), "iPhone Duo"]
    IPadOS | MacOS => [self.device()]
  }
}

///|
/// The platform of the device `name` a host's variant names, if any.
pub fn Platform::of_device(name : String) -> Platform? {
  for platform in Platform::all() {
    if platform.devices().contains(name) {
      return Some(platform)
    }
  }
  None
}

///|
/// `word` after its indefinite article, as a platform's names take one.
pub fn a(word : String) -> String {
  if word.has_prefix("i") {
    "an \{word}"
  } else {
    "a \{word}"
  }
}

///|
/// The Moonlight target `self` names: its platform's code on its device's
/// family, `ios` on an `iphone` (moonlight-protocol ADR 0006).
pub fn Platform::target(self : Platform) -> @protocol.Target {
  {
    platform: @help.Table::code(self),
    device_family: self.device().to_lower(),
    accept: None,
  }
}

///|
/// The runtime a host of `host` draws on, as its process measured it at
/// launch: the system it runs (`iPadOS 27.2`), its idiom (`phone`, `pad`,
/// `mac`) and whether it is an iOS app on a Mac. The macOS host runs on a
/// Mac. The iOS host's app runs on the device of its idiom, or on a Mac in
/// compatibility mode, which serves an iPhone or iPad target to a client
/// that accepts compatibility mode for it (ADR 0018), and whose captures
/// count for them here (ADR 0017). With `simulator`, it runs in an iOS
/// simulator of the device of its idiom, whose captures count here too.
pub fn runtime(
  host : Platform,
  system~ : String,
  idiom~ : String,
  on_mac~ : Bool,
  simulator~ : Bool = false,
) -> @protocol.Runtime {
  let os_version = match system.rev_find(" ") {
    Some(at) => system.clamped_view(start=at + 1).to_owned()
    None => system
  }
  match host {
    MacOS =>
      {
        platform: "macos",
        device_family: "mac",
        environment: Device,
        os_version,
      }
    IOS | IPadOS => {
      let platform = if idiom == "pad" { "ipados" } else { "ios" }
      if on_mac {
        {
          platform,
          device_family: "mac",
          environment: Compatibility,
          os_version,
        }
      } else {
        let device_family = match idiom {
          "pad" => "ipad"
          "phone" => "iphone"
          other => other
        }
        let environment : @protocol.Environment = if simulator {
          Simulator
        } else {
          Device
        }
        { platform, device_family, environment, os_version, }
      }
    }
  }
}

///|
/// How `runtime` reads to an owner: `ios on a mac (compatibility, 27.2)`.
pub fn runtime_name(runtime : @protocol.Runtime) -> String {
  "\{runtime.platform} on \{a(runtime.device_family)} (\{runtime.environment.wire()}, \{runtime.os_version})"
}

///|
/// The runtime a host measured at launch, as the profile names it: the
/// macOS host's when its idiom is `mac` and it is no iOS app, else the iOS
/// host's app's, in a simulator when it says so.
pub fn host_runtime(measured : @hostwire.HostRuntime) -> @protocol.Runtime {
  let on_mac = measured.ios_app_on_mac
  let host = if measured.idiom == "mac" && !on_mac { MacOS } else { IOS }
  runtime(
    host,
    system=measured.system,
    idiom=measured.idiom,
    on_mac~,
    simulator=measured.simulator.unwrap_or(false),
  )
}

///|
/// Whether a frame `runtime` drew counts as evidence of `self`'s screens:
/// a runtime that satisfies its target, a device of its family, or, for
/// iPhone and iPad, the iOS host's app on a Mac in compatibility mode. Felix,
/// 2026-12-13, control session: "Mac 上的 iOS host 算数" (ADR 0017). Felix,
/// 2026-12-14: a simulator of its family counts too, for captures (ADR
/// 0017). A virtual machine, a simulator of another family or another
/// platform's runtime never counts. How a Moonlight client takes a
/// runtime stays the protocol's (`Runtime::satisfies`).
pub fn Platform::accepts(self : Platform, runtime : @protocol.Runtime) -> Bool {
  let target = self.target()
  runtime.satisfies(target) ||
  (
    self.host() is IOS &&
    runtime.environment is Compatibility &&
    runtime.device_family == "mac" &&
    (runtime.platform == "ios" || runtime.platform == "ipados")
  ) ||
  (
    runtime.environment is Simulator &&
    runtime.platform == target.platform &&
    runtime.device_family == target.device_family
  )
}

///|
/// Why a capture of `self`'s screens drawn by `host` on `runtime` is no
/// evidence of them, or "" when it is: only the platform's own host's are,
/// and, with a runtime recorded, only one the platform accepts. One another
/// host drew, or naming none, is historical, even when its image is one an
/// owner approved.
pub fn Platform::provenance(
  self : Platform,
  host : String?,
  runtime? : @protocol.Runtime,
) -> String {
  let mine = self.host().name()
  let why = match (host, runtime) {
    (Some(h), _) if h != mine =>
      "the \{h} host drew, where only \{a(mine)} host renders \{self.name()}"
    (None, _) => "that names no host, so has no provenance"
    (Some(_), Some(r)) if !self.accepts(r) =>
      "drawn by \{runtime_name(r)}, which no \{self.name()} target accepts"
    (Some(_), _) => return ""
  }
  "\{a(self.device())} screen \{why}: historical, evidence of nothing now. Capture it again on the \{mine} host (`tide-xcode host <dir> captures --platform \{mine}`)"
}

///|
/// Why `self`'s screens cannot be rendered here, or "" when they can: the
/// remedy when its host is not one this tide-xcode drives.
pub fn Platform::unavailable(self : Platform) -> String {
  let host = self.host()
  if hosts.contains(host) {
    return ""
  }
  "\{self.name()} screens are rendered only by \{a(host.name())} host, and this tide-xcode drives none: \{self.device()} coverage stays missing until \{a(host.name())} host runs them. No other host stands in for it"
}

///|
/// The platform named `name` as Apple writes it (`iOS`) or by its code
/// (`ios`).
pub fn Platform::parse(name : String) -> Platform? {
  for platform in Platform::all() {
    if platform.name() == name || @help.Table::code(platform) == name {
      return Some(platform)
    }
  }
  None
}
