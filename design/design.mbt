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
  /// Taste: what makes a screen good beyond conformance (`品味`).
  Taste
}

///|
/// Every kind, in the order the manual lists them.
pub fn Kind::all() -> Array[Kind] {
  [Recommendation, ReviewRequirement, TechnicalRestriction, Taste]
}

///|
/// The word the catalog writes for the kind.
fn Kind::word(self : Kind) -> String {
  match self {
    Recommendation => "指南"
    ReviewRequirement => "审核"
    TechnicalRestriction => "技术"
    Taste => "品味"
  }
}

///|
pub impl @help.Table for Kind with fn code(self) {
  match self {
    Recommendation => "recommendation"
    ReviewRequirement => "review_requirement"
    TechnicalRestriction => "technical_restriction"
    Taste => "taste"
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
    Taste =>
      "Taste (`品味`): what makes a screen good beyond conformance, its hierarchy, redundancy, platform idiom, copy, sample content and motion, from Apple's design principles and sessions and the open sources below. A departure is argued in the review, not forbidden."
  }
}

///|
/// What a taste entry can be checked from: the candidate review rules are
/// those checkable from captures.
#derive(Eq, Debug)
pub(all) enum Basis {
  /// The captures and the view tree the host reads (`截图`).
  Captures
  /// The project's source (`代码`).
  Code
  /// A reviewer's judgement only (`判断`).
  Judgement
}

///|
/// Every basis, in the order the manual lists them.
pub fn Basis::all() -> Array[Basis] {
  [Captures, Code, Judgement]
}

///|
fn Basis::word(self : Basis) -> String {
  match self {
    Captures => "截图"
    Code => "代码"
    Judgement => "判断"
  }
}

///|
pub impl @help.Table for Basis with fn code(self) {
  match self {
    Captures => "captures"
    Code => "code"
    Judgement => "judgement"
  }
}

///|
pub impl @help.Table for Basis with fn help(self) {
  match self {
    Captures =>
      "Checkable from the captures and the view tree the host reads (`截图`): a candidate review rule."
    Code => "Checkable from the project's source (`代码`)."
    Judgement => "Judged by a reviewer only (`判断`)."
  }
}

///|
/// A source the catalog paraphrases: its links share `prefix`, and its
/// licence (an SPDX id, none for Apple's, paraphrased and never quoted) is
/// the source's, never an entry's. Each with a licence is named in NOTICE
/// with what was taken.
#derive(Eq, Debug)
pub struct Source {
  code : String
  prefix : String
  licence : String?
  what : String
}

///|
/// Every source, in the order the manual lists them; Apple's first.
pub let sources : Array[Source] = [
  {
    code: "apple",
    prefix: "https://developer.apple.com/",
    licence: None,
    what: "Apple's Human Interface Guidelines, App Review Guidelines, documentation and WWDC sessions, paraphrased with links, never quoted",
  },
  {
    code: "impeccable",
    prefix: "https://github.com/pbakaus/impeccable/",
    licence: Some("Apache-2.0"),
    what: "Impeccable's native layer by Paul Bakaus: the iOS and iPadOS rules, the \"ported from a website\" test, the five-dimension native audit",
  },
  {
    code: "mac-design",
    prefix: "https://github.com/daveebbelaar/bama/blob/main/skills/design/mac-design/",
    licence: Some("MIT"),
    what: "bama's mac-design rules by Dave Ebbelaar: the Mac source, on structure, toolbars, menus, settings and windows",
  },
  {
    code: "apple-design",
    prefix: "https://github.com/emilkowalski/skills/blob/main/skills/apple-design/",
    licence: Some("MIT"),
    what: "Emil Kowalski's apple-design: motion and gestures after WWDC18 Designing Fluid Interfaces, in SwiftUI terms here",
  },
  {
    code: "web-interface-guidelines",
    prefix: "https://github.com/vercel-labs/web-interface-guidelines/",
    licence: Some("MIT"),
    what: "Vercel's Web Interface Guidelines, only the platform-neutral rules on states, errors, recovery, undo and copy",
  },
  {
    code: "frontend-design",
    prefix: "https://github.com/anthropics/skills/blob/main/skills/frontend-design/",
    licence: Some("Apache-2.0"),
    what: "Anthropic's frontend-design skill, only its plan-then-critique process, \"spend boldness in one place\", its copy guidance and its list of generated-design defaults",
  },
  {
    code: "swiftui-design-principles",
    prefix: "https://github.com/arjitj2/swiftui-design-principles/",
    licence: Some("MIT"),
    what: "arjitj2's swiftui-design-principles: one headline without repeated explanation, the spacing scale",
  },
  {
    code: "macos-golden-gate-design",
    prefix: "https://github.com/gambadio/macos-golden-gate-design/",
    licence: Some("MIT"),
    what: "gambadio's macos-golden-gate-design: the window is the container, no cards in it",
  },
]

///|
/// The source whose prefix `url` has, if any.
fn Source::of_url(url : String) -> Source? {
  sources
  .search_by(s => url.has_prefix(s.prefix) && url.length() > s.prefix.length())
  .map(i => sources[i])
}

///|
pub impl @help.Table for Source with fn code(self) {
  self.code
}

///|
pub impl @help.Table for Source with fn help(self) {
  "\{self.what}; \{self.licence.unwrap_or("paraphrased")}, <\{self.prefix}>."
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
  /// What a taste entry can be checked from; required of taste.
  basis : Basis?
  guidance : String
  /// How to gather the evidence (the catalog's `check`).
  evidence : String
  /// The rubric's yes/no question, a yes meaning the screen holds to it:
  /// only of a taste entry a reviewer judges.
  question : String?
  url : String
  /// The licence of the source `url` belongs to; none for Apple.s.
  licence : String?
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
/// The entry's rubric question, when it has one.
pub fn Entry::question(self : Entry) -> String? {
  self.question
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
    "basis": match self.basis {
      Some(basis) => Json::string(@help.Table::code(basis))
      None => Json::null()
    },
    "question": match self.question {
      Some(q) => Json::string(q)
      None => Json::null()
    },
    "source": {
      "url": Json::string(self.url),
      "section": Json::string(self.section),
      "licence": match self.licence {
        Some(licence) => Json::string(licence)
        None => Json::null()
      },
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
/// The fields a catalog line may hold.
let fields : Array[String] = [
  "id", "group", "topic", "platform", "sourceKind", "method", "guidance", "check",
  "url", "section", "since", "basis", "question",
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
  guard Source::of_url(url) is Some(source) && !url.contains(" ") else {
    let under = sources.map(s => s.prefix).join(", ")
    raise @input.BadInput(
      "\{id}: url `\{url}` is not a page under any of \{under}",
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
      "\{id}: sourceKind `\{word}` is none of 指南, 审核, 技术, 品味",
    )
  }
  let kind = Kind::all()[k]
  guard source.licence is None || kind is Taste else {
    raise @input.BadInput(
      "\{id}: only a taste entry (`品味`) cites a source other than Apple's, and `\{url}` is not Apple's",
    )
  }
  let basis = match o.string_or_none("basis") {
    None => None
    Some(word) =>
      match Basis::all().search_by(b => b.word() == word) {
        Some(b) => Some(Basis::all()[b])
        None =>
          raise @input.BadInput(
            "\{id}: basis `\{word}` is none of 截图, 代码, 判断",
          )
      }
  }
  guard basis is Some(_) || !(kind is Taste) else {
    raise @input.BadInput(
      "\{id}: a taste entry names its basis, one of 截图, 代码, 判断",
    )
  }
  let word = o.string("method")
  guard Method::all().search_by(m => m.word() == word) is Some(m) else {
    raise @input.BadInput(
      "\{id}: method `\{word}` is none of 人工, 辅助, 自动",
    )
  }
  let how = Method::all()[m]
  let question = o.string_or_none("question")
  if question is Some(q) {
    guard kind is Taste && how != Automated else {
      raise @input.BadInput(
        "\{id}: only a taste entry asks a question: a question asks the reviewer, and no rule answers it, so its method is 人工 or 辅助",
      )
    }
    guard q.has_suffix("？") || q.has_suffix("?") else {
      raise @input.BadInput(
        "\{id}: question `\{q}` is not one a yes or no answers: it ends in `？`",
      )
    }
  }
  {
    id,
    group: o.string("group"),
    topic: o.string("topic"),
    ios,
    ipados,
    macos,
    since: o.string_or_none("since"),
    kind,
    how,
    basis,
    guidance: o.string("guidance"),
    evidence: o.string("check"),
    question,
    url,
    licence: source.licence,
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
/// The taste entries of `entries` as the manual lists them: under a heading
/// for each set of platforms they hold for, in catalog order, each with
/// its topic, method, basis, licence and source.
pub fn taste(entries : Array[Entry]) -> String {
  let lines : Map[String, Array[String]] = Map([])
  for e in select(entries, kind=Taste) {
    let platforms = e.platforms()
    let heading = if platforms.length() == Platform::all().length() {
      "Every platform"
    } else {
      platforms.join(" and ")
    }
    let basis = e.basis.map(b => @help.Table::code(b)).unwrap_or("none")
    let licence = e.licence.unwrap_or("Apple, paraphrased")
    let line = "- `\{e.id}` \{e.topic}: method `\{@help.Table::code(e.how)}`, basis `\{basis}`, \{licence}, <\{e.url}>"
    match lines.get(heading) {
      Some(l) => l.push(line)
      None => lines.set(heading, [line])
    }
  }
  lines.iter().map(hl => "### \{hl.0}\n\n" + hl.1.join("\n")).join("\n\n")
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
