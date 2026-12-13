///|
/// What kind of source an entry paraphrases: the distinction a reader keeps,
/// as advice, App Review's requirements and a technical restriction weigh
/// differently.
#derive(Eq, Debug)
pub(all) enum Kind {
  /// Human Interface Guidelines advice (`指南` in the catalog).
  Recommendation
  /// An App Review Guidelines requirement (`审核`).
  ReviewRequirement
  /// A restriction of the platform's technology or tools (`技术`).
  TechnicalRestriction
}

///|
/// Every kind, in the order the manual lists them.
pub fn Kind::all() -> Array[Kind] {
  [Recommendation, ReviewRequirement, TechnicalRestriction]
}

///|
/// The word the catalog writes for the kind.
fn Kind::word(self : Kind) -> String {
  match self {
    Recommendation => "指南"
    ReviewRequirement => "审核"
    TechnicalRestriction => "技术"
  }
}

///|
pub impl @help.Table for Kind with fn code(self) {
  match self {
    Recommendation => "recommendation"
    ReviewRequirement => "review_requirement"
    TechnicalRestriction => "technical_restriction"
  }
}

///|
pub impl @help.Table for Kind with fn help(self) {
  match self {
    Recommendation =>
      "Advice of Apple's Human Interface Guidelines (`指南` in the catalog): a reason to depart from it is recorded, not forbidden."
    ReviewRequirement =>
      "A requirement of the App Review Guidelines (`审核`): an app that breaks it is expected to be rejected."
    TechnicalRestriction =>
      "A restriction of Apple's frameworks or tools (`技术`): what the platform does or does not support."
  }
}

///|
/// How evidence for an entry is gathered. It sets no severity: a rule does.
#derive(Eq, Debug)
pub(all) enum Method {
  /// A person or reviewer judges it (`人工`).
  Manual
  /// A tool gathers the evidence, a reviewer judges it (`辅助`).
  Assisted
  /// A tool can decide it alone (`自动`).
  Automated
}

///|
/// Every method, in the order the manual lists them.
pub fn Method::all() -> Array[Method] {
  [Manual, Assisted, Automated]
}

///|
fn Method::word(self : Method) -> String {
  match self {
    Manual => "人工"
    Assisted => "辅助"
    Automated => "自动"
  }
}

///|
pub impl @help.Table for Method with fn code(self) {
  match self {
    Manual => "manual"
    Assisted => "assisted"
    Automated => "automated"
  }
}

///|
pub impl @help.Table for Method with fn help(self) {
  match self {
    Manual => "Judged by a person or a reviewer (`人工`)."
    Assisted =>
      "A tool gathers the evidence (captures, the accessibility tree), a reviewer judges it (`辅助`)."
    Automated =>
      "A tool can decide it from the evidence alone (`自动`), once a rule implements it."
  }
}

///|
/// The entry of `all` whose code is `code`.
pub fn[T : @help.Table] by_code(all : Array[T], code : String) -> T? {
  all.search_by(t => t.code() == code).map(i => all[i])
}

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
/// The device a host's variant names for `self`: `iPhone`, `iPad`, `Mac`.
pub fn Platform::device(self : Platform) -> String {
  match self {
    IOS => "iPhone"
    IPadOS => "iPad"
    MacOS => "Mac"
  }
}

///|
/// The platform of the device `name` a host's variant names, if any.
pub fn Platform::of_device(name : String) -> Platform? {
  for platform in Platform::all() {
    if platform.device() == name {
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
  }
}

///|
/// The runtime a host of `host` draws on, as its process measured it at
/// launch: the system it runs (`iPadOS 27.2`), its idiom (`phone`, `pad`,
/// `mac`) and whether it is an iOS app on a Mac. The macOS host runs on a
/// Mac. The iOS host's app runs on the device of its idiom, or on a Mac in
/// compatibility mode, which profile 1.2 serves for no iPhone or iPad
/// target, though its captures count for them here (ADR 0017).
pub fn runtime(
  host : Platform,
  system~ : String,
  idiom~ : String,
  on_mac~ : Bool,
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
        { platform, device_family, environment: Device, os_version, }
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
/// The runtime `json` writes as a host measured it at launch (`HostRuntime`:
/// `system`, `idiom`, `iOSAppOnMac`): the macOS host's when its idiom is
/// `mac` and it is no iOS app, else the iOS host's app's; none when `json`
/// is no runtime.
pub fn read_runtime(json : Json) -> @protocol.Runtime? {
  guard json is Object(r) &&
    r.get("system") is Some(String(system)) &&
    r.get("idiom") is Some(String(idiom)) &&
    r.get("iOSAppOnMac") is Some(on_mac) else {
    return None
  }
  let on_mac = on_mac is True
  let host = if idiom == "mac" && !on_mac { MacOS } else { IOS }
  Some(runtime(host, system~, idiom~, on_mac~))
}

///|
/// Whether a frame `runtime` drew counts as evidence of `self`'s screens:
/// a runtime that satisfies its target, a device of its family, or, for
/// iPhone and iPad, the iOS host's app on a Mac in compatibility mode. Felix,
/// 2026-12-13, control session: "Mac 上的 iOS host 算数" (ADR 0017). A
/// simulator, a virtual machine or another platform's runtime never counts.
pub fn Platform::accepts(self : Platform, runtime : @protocol.Runtime) -> Bool {
  runtime.satisfies(self.target()) ||
  (
    self.host() is IOS &&
    runtime.environment is Compatibility &&
    runtime.device_family == "mac" &&
    (runtime.platform == "ios" || runtime.platform == "ipados")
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
  match (host, runtime) {
    (Some(h), _) if h != mine =>
      "\{a(self.device())} screen the \{h} host drew, where only \{a(mine)} host renders \{self.name()}: historical, evidence of nothing now. Capture it again on the \{mine} host (`tide-host captures --platform \{mine}`)"
    (None, _) =>
      "\{a(self.device())} screen that names no host: without provenance it is historical, evidence of nothing now. Capture it again on the \{mine} host (`tide-host captures --platform \{mine}`)"
    (Some(_), Some(r)) if !self.accepts(r) =>
      "\{a(self.device())} screen drawn by \{runtime_name(r)}, which no \{self.name()} target accepts: historical, evidence of nothing now. Capture it again on the \{mine} host (`tide-host captures --platform \{mine}`)"
    (Some(_), _) => ""
  }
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

///|
/// How much a finding weighs. A rule sets it, never the catalog's method.
#derive(Eq, Debug)
pub(all) enum Severity {
  /// A deterministic violation of a mandatory rule: it blocks the change.
  Error
  /// Corrected, or explained in a recorded explanation, before the change
  /// passes.
  Warning
  /// A judgment the reviewer makes, with the evidence it rests on; no tool
  /// decides it.
  Review
}

///|
/// Every severity, in the order the manual lists them.
pub fn Severity::all() -> Array[Severity] {
  [Error, Warning, Review]
}

///|
pub impl @help.Table for Severity with fn code(self) {
  match self {
    Error => "error"
    Warning => "warning"
    Review => "review"
  }
}

///|
pub impl @help.Table for Severity with fn help(self) {
  match self {
    Error =>
      "A deterministic violation of a mandatory rule, decided by `tide-xcode` from the evidence alone: it blocks the change, and no explanation clears it."
    Warning =>
      "Blocks until it is corrected (the next revision's evidence no longer shows it) or explained by a recorded explanation naming the finding."
    Review =>
      "A subjective judgment by the independent reviewer, carried with the evidence it cites: no tool judges or clears it."
  }
}

///|
pub impl ToJson for Severity with fn to_json(self) {
  Json::string(@help.Table::code(self))
}

///|
/// One entry of the catalog: Apple's guidance paraphrased, where it applies,
/// how to gather evidence for it, and the page it comes from.
#derive(Eq, Debug)
pub struct Entry {
  /// `AD-` and three or more digits; never reused for another meaning.
  id : String
  group : String
  topic : String
  /// The platforms it applies to; the catalog's `通用` is all three.
  ios : Bool
  ipados : Bool
  macos : Bool
  /// The first release it applies to, when the source names one.
  since : String?
  kind : Kind
  how : Method
  guidance : String
  /// How to gather the evidence (the catalog's `check`).
  evidence : String
  url : String
  section : String
}

///|
/// The entry's id.
pub fn Entry::id(self : Entry) -> String {
  self.id
}

///|
/// The entry's kind.
pub fn Entry::kind(self : Entry) -> Kind {
  self.kind
}

///|
/// The entry's method.
pub fn Entry::how(self : Entry) -> Method {
  self.how
}

///|
/// Whether the entry applies on `platform`.
pub fn Entry::applies(self : Entry, platform : Platform) -> Bool {
  match platform {
    IOS => self.ios
    IPadOS => self.ipados
    MacOS => self.macos
  }
}

///|
/// The platforms the entry applies to, as Apple names them.
pub fn Entry::platforms(self : Entry) -> Array[String] {
  Platform::all().filter(p => self.applies(p)).map(p => p.name())
}

///|
pub impl ToJson for Entry with fn to_json(self) {
  {
    "id": Json::string(self.id),
    "group": Json::string(self.group),
    "topic": Json::string(self.topic),
    "platforms": ToJson::to_json(self.platforms()),
    "since": match self.since {
      Some(since) => Json::string(since)
      None => Json::null()
    },
    "kind": Json::string(@help.Table::code(self.kind)),
    "method": Json::string(@help.Table::code(self.how)),
    "guidance": Json::string(self.guidance),
    "evidence": Json::string(self.evidence),
    "source": {
      "url": Json::string(self.url),
      "section": Json::string(self.section),
    },
  }
}

///|
/// A line of the catalog that does not read, and why.
#derive(Eq, Debug)
pub struct Problem {
  /// The line, from 1.
  line : Int32
  message : String
}

///|
pub impl ToJson for Problem with fn to_json(self) {
  {
    "line": Json::number(self.line.to_double()),
    "message": Json::string(self.message),
  }
}

///|
/// The prefix every source link has: Apple's developer site, over HTTPS.
pub let source_prefix : String = "https://developer.apple.com/"

///|
/// The fields a catalog line may hold.
let fields : Array[String] = [
  "id", "group", "topic", "platform", "sourceKind", "method", "guidance", "check",
  "url", "section", "since",
]

///|
/// Whether `id` is `AD-` and three or more digits.
fn well_formed(id : String) -> Bool {
  guard id.strip_prefix("AD-") is Some(digits) else { return false }
  digits.length() >= 3 && digits.iter().all(c => c >= '0' && c <= '9')
}

///|
/// The catalog's platform text read: `通用`, or names joined by `·`.
fn platforms(text : String) -> (Bool, Bool, Bool)? {
  if text == "通用" {
    return Some((true, true, true))
  }
  let mut ios = false
  let mut ipados = false
  let mut macos = false
  for name in text.split("·") {
    match Platform::parse(name.to_owned()) {
      Some(IOS) => ios = true
      Some(IPadOS) => ipados = true
      Some(MacOS) => macos = true
      None => return None
    }
  }
  Some((ios, ipados, macos))
}

///|
/// One line of the catalog read as an entry.
fn entry(json : Json) -> Entry raise @input.InputError {
  let o = @input.Obj::new(json, "the entry", fields)
  let id = o.string("id")
  guard well_formed(id) else {
    raise @input.BadInput("id `\{id}` is not `AD-` and three or more digits")
  }
  let url = o.string("url")
  guard url.has_prefix(source_prefix) &&
    !url.contains(" ") &&
    url.length() > source_prefix.length() else {
    raise @input.BadInput(
      "\{id}: url `\{url}` is not a page under \{source_prefix}",
    )
  }
  let platform = o.string("platform")
  guard platforms(platform) is Some((ios, ipados, macos)) else {
    raise @input.BadInput(
      "\{id}: platform `\{platform}` is neither `通用` nor iOS, iPadOS, macOS joined by `·`",
    )
  }
  let word = o.string("sourceKind")
  guard Kind::all().search_by(k => k.word() == word) is Some(k) else {
    raise @input.BadInput(
      "\{id}: sourceKind `\{word}` is none of 指南, 审核, 技术",
    )
  }
  let word = o.string("method")
  guard Method::all().search_by(m => m.word() == word) is Some(m) else {
    raise @input.BadInput(
      "\{id}: method `\{word}` is none of 人工, 辅助, 自动",
    )
  }
  {
    id,
    group: o.string("group"),
    topic: o.string("topic"),
    ios,
    ipados,
    macos,
    since: o.string_or_none("since"),
    kind: Kind::all()[k],
    how: Method::all()[m],
    guidance: o.string("guidance"),
    evidence: o.string("check"),
    url,
    section: o.string("section"),
  }
}

///|
/// A catalog's text read, one entry per line: the entries that read, and a
/// problem for each line that does not or repeats an earlier id.
pub fn read(text : String) -> (Array[Entry], Array[Problem]) {
  let entries = []
  let problems = []
  let seen = Map([])
  for i, line in text.split("\n").to_array() {
    let line = line.trim().to_owned()
    if line == "" {
      continue
    }
    let number = i + 1
    let read : Result[Entry, @input.InputError] = Ok(
      entry(@input.parse(line, "line \{number}")),
    ) catch {
      e => Err(e)
    }
    match read {
      Ok(entry) =>
        match seen.get(entry.id) {
          Some(first) =>
            problems.push({
              line: number,
              message: "\{entry.id} repeats the id of line \{first}",
            })
          None => {
            seen.set(entry.id, number)
            entries.push(entry)
          }
        }
      Err(e) => problems.push({ line: number, message: e.message(), })
    }
  }
  (entries, problems)
}

///|
/// The catalog built into the binary: its entries.
pub fn catalog() -> Array[Entry] {
  read(source).0
}

///|
/// The problems of the catalog built into the binary; none when it reads.
pub fn problems() -> Array[Problem] {
  read(source).1
}

///|
/// The entry `id` of `entries`.
pub fn find(entries : Array[Entry], id : String) -> Entry? {
  entries.search_by(e => e.id == id).map(i => entries[i])
}

///|
/// The entries matching every filter given: on `platform`, of `kind`, by
/// `method`, in `group` or `topic`, or among `ids`.
pub fn select(
  entries : Array[Entry],
  platform? : Platform,
  kind? : Kind,
  how? : Method,
  group? : String,
  topic? : String,
  ids~ : Array[String] = [],
) -> Array[Entry] {
  entries.filter(e => {
    (platform is None || e.applies(platform.unwrap())) &&
    (kind is None || kind == Some(e.kind)) &&
    (how is None || how == Some(e.how)) &&
    (group is None || group == Some(e.group)) &&
    (topic is None || topic == Some(e.topic)) &&
    (ids.is_empty() || ids.contains(e.id))
  })
}

///|
/// How many distinct pages the entries cite, a link's `#fragment` aside.
pub fn pages(entries : Array[Entry]) -> Int32 {
  let seen = @hashset.HashSet([])
  for e in entries {
    let page = match e.url.find("#") {
      Some(i) => e.url[:i].to_owned()
      None => e.url
    }
    seen.insert(page)
  }
  seen.length()
}

///|
/// What a rule found: which rule, how much it weighs, where, why and the
/// fix, with the catalog entries it rests on. `key` names it across
/// revisions, so an explanation or a correction is matched to it.
#derive(Eq, Debug)
pub struct Finding {
  rule : String
  severity : Severity
  key : String
  at : String
  message : String
  fix : String
  guidance : FixedArray[String]
}

///|
/// A finding of `rule`, at `at`, keyed by the rule and `at`.
pub fn Finding::new(
  rule : String,
  severity : Severity,
  at~ : String,
  message~ : String,
  fix~ : String,
  guidance~ : FixedArray[String],
) -> Finding {
  { rule, severity, key: "\{rule}:\{at}", at, message, fix, guidance, }
}

///|
/// The finding's key: the rule and where it fired.
pub fn Finding::key(self : Finding) -> String {
  self.key
}

///|
/// What the finding says is wrong.
pub fn Finding::message(self : Finding) -> String {
  self.message
}

///|
/// What fixes it.
pub fn Finding::fix(self : Finding) -> String {
  self.fix
}

///|
/// The finding's severity.
pub fn Finding::severity(self : Finding) -> Severity {
  self.severity
}

///|
/// The finding's rule code.
pub fn Finding::rule(self : Finding) -> String {
  self.rule
}

///|
pub impl ToJson for Finding with fn to_json(self) {
  {
    "key": Json::string(self.key),
    "rule": Json::string(self.rule),
    "severity": ToJson::to_json(self.severity),
    "at": Json::string(self.at),
    "message": Json::string(self.message),
    "fix": Json::string(self.fix),
    "guidance": ToJson::to_json(self.guidance),
  }
}
