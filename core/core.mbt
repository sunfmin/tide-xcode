///|
/// The binary's name, as its messages write it.
pub let binary : String = "tide-xcode"

///|
/// The environment variable naming the reviewer program `review run` starts.
pub let reviewer_variable : String = "TIDE_XCODE_REVIEWER"

///|
/// The environment variable naming the engine the built-in reviewer starts,
/// by its `Engine` code.
pub let engine_variable : String = "TIDE_XCODE_REVIEWER_ENGINE"

///|
/// The environment variable naming the directory the built-in reviewer keeps
/// its requests and answers in; service/reviewer.sh reads it.
pub let reviewer_log_variable : String = "TIDE_XCODE_REVIEWER_LOG"

///|
/// An agent the built-in reviewer starts, its code the program's name, in
/// the order they are looked for.
#derive(Eq, Debug)
pub(all) enum Engine {
  Claude
  Codex
  Agy
}

///|
pub fn Engine::all() -> Array[Engine] {
  [Claude, Codex, Agy]
}

///|
pub impl @help.Table for Engine with fn code(self) {
  match self {
    Claude => "claude"
    Codex => "codex"
    Agy => "agy"
  }
}

///|
pub impl @help.Table for Engine with fn help(self) {
  match self {
    Claude => "Claude Code, `claude -p`, in its sandbox."
    Codex => "Codex, `codex exec`, in its sandbox."
    Agy => "Antigravity, `agy -p`, refused every command and write."
  }
}

///|
/// The engine's name in stablehand's books.
pub fn Engine::in_stablehand(self : Engine) -> String {
  match self {
    Claude => "claude-code"
    _ => @help.Table::code(self)
  }
}

///|
/// The seconds `review run` waits for the reviewer before it counts it
/// unavailable.
pub let reviewer_limit : Int32 = 900

///|
/// The seconds a reviewer that has printed a whole JSON object and not ended
/// may print nothing before that object is its answer.
pub let reviewer_quiet : Int32 = 3

///|
/// How many reviewers `review run` keeps running at once: the verdict and the
/// comparisons share them. A base review of 64 changed captures, 128
/// comparisons of about 11 s each after a verdict of about 150 s, was on course
/// for 24 min one at a time; at 16 the comparisons end inside the verdict.
pub let reviewer_pool : Int32 = 16

///|
/// A command, as data: what the binary parsed.
#derive(Eq, Debug)
pub(all) enum Request {
  /// `tide-xcode doctor`.
  Doctor
  /// `tide-xcode reviewer`: asks the reviewer the question on stdin.
  Reviewer
  /// `tide-xcode guidance`: the catalog's entries matching every filter.
  Guidance(
    platform~ : @design.Platform?,
    kind~ : @design.Kind?,
    how~ : @design.Method?,
    group~ : String?,
    topic~ : String?,
    ids~ : FixedArray[String],
  )
  /// `tide-xcode tokens check|swift <file>`.
  Tokens(verb~ : TokensVerb, system~ : String)
  /// `tide-xcode review request|run|check`.
  Review(ReviewVerb)
  /// `tide-xcode new <dir>`: a new project, as its options declare it.
  New(dir~ : String, options~ : NewOptions)
  /// `tide-xcode inspect <dir> [--verdicts <path>] [--captures <path>] [--approved <png>]`.
  Inspect(
    dir~ : String,
    verdicts~ : String?,
    captures~ : Array[String],
    approved~ : Array[String],
  )
  /// `tide-xcode upgrade <dir>`.
  Upgrade(dir~ : String, verb~ : UpgradeVerb)
  /// `tide-xcode check <dir> [--no-build]`: runs the project's checks; with
  /// `no_build`, only its refusals that read the sources, before any build.
  Check(dir~ : String, no_build~ : Bool)
  /// `tide-xcode starts <dir>`: the starting points a fresh reviewer names,
  /// and those the design plan does not answer (ADR 0163).
  Starts(dir~ : String)
  /// `tide-xcode reconsider <dir>`: whether a fresh reviewer keeps, changes or
  /// drops each approach that failed its trial or met a second fault, kept in
  /// the design plan (ADR 0168).
  Reconsider(dir~ : String)
  /// `tide-xcode clean <dir>`: removes the project's build products.
  Clean(dir~ : String)
  /// `tide-xcode evidence <dir> [--platform <platform>]…`: captures the
  /// project's screens in every variant its design system requires, on each
  /// host its platforms need, and writes the evidence `review request` reads;
  /// of `platforms` alone when any is named.
  Evidence(dir~ : String, platforms~ : FixedArray[@design.Platform])
  /// `tide-xcode evidence <dir> --scenario <scenario>… --variant <variant>…`:
  /// captures those scenarios in those variants alone, every one where none
  /// is named, of `platforms` alone when any is, as a draft no review
  /// takes, and answers what the rules find on it.
  Draft(
    dir~ : String,
    platforms~ : FixedArray[@design.Platform],
    scenarios~ : FixedArray[String],
    variants~ : FixedArray[String],
  )
  /// `tide-xcode measure <dir>`: times the ADR 0002 budget on the project's
  /// scenes, `samples` of each warm measure.
  Measure(dir~ : String, samples~ : Int32)
  /// `tide-xcode host <dir> <verb> [args…]`: `verb` of the host this
  /// tide-xcode builds, run on the project at `dir`, `args` passed to it
  /// as given (docs/adr/0019-host-in-tide-xcode.md).
  Host(dir~ : String, verb~ : String, args~ : FixedArray[String])
  /// `tide-xcode version <dir>`: the next build, its app version raised as
  /// `bump` says or set `to`; with `replay`, its scenarios replayed before
  /// and after.
  Version(
    dir~ : String,
    bump~ : @project.Bump?,
    to~ : String?,
    dry_run~ : Bool,
    replay~ : Bool,
  )
  /// `tide-xcode release <verb> <dir>`.
  Release(verb~ : ReleaseVerb, dir~ : String)
  /// `tide-xcode webdriver`: serves the Moonlight profile on 127.0.0.1:`port`
  /// (0 takes a free one) with `tide_host serve` on the prototype's package
  /// and product, on the host of `platform`, its identifier of `pool`; a session unused for `idle`
  /// seconds ends (0: never). It serves until its stdin closes, or, with a
  /// `parent` other than 0, until that process, which started it, ends.
  Webdriver(
    port~ : Int32,
    tide_host~ : String,
    package_dir~ : String?,
    product~ : String?,
    idle~ : Int32,
    platform~ : @design.Platform,
    pool~ : @design.Pool,
    parent~ : Int32,
  )
  /// `tide-xcode live <dir>`: puts the project on the live list and serves it
  /// on each host its platforms need, by the service where one is installed,
  /// else itself; with `unbind`, its app kept out of Factorium first.
  Live(dir~ : String, unbind~ : Bool)
  /// `tide-xcode live <dir> --off`: takes the project off the live list and
  /// stops its endpoints.
  LiveOff(dir~ : String)
  /// `tide-xcode live`: the live list, and how each project stands.
  LiveList
  /// `tide-xcode service <verb>`.
  Service(ServiceVerb)
  /// `tide-xcode add <dir> <module>`.
  Add(dir~ : String, capability~ : @project.Module)
}

///|
/// What `service` does.
#derive(Eq, Debug)
pub(all) enum ServiceVerb {
  /// Writes the launchd agent and loads it.
  Install
  /// Unloads the agent and deletes it.
  Remove
  /// Answers the agent's definition and whether the service runs.
  Show
  /// The service itself, which the agent runs.
  Run
}

///|
/// Every verb of `service`, in the order the manual lists them.
pub fn ServiceVerb::all() -> Array[ServiceVerb] {
  [Install, Remove, Show, Run]
}

///|
pub impl @help.Table for ServiceVerb with fn code(self) {
  match self {
    Install => "install"
    Remove => "remove"
    Show => "show"
    Run => "run"
  }
}

///|
pub impl @help.Table for ServiceVerb with fn help(self) {
  match self {
    Install =>
      "Writes the agent to `~/Library/LaunchAgents` and loads it, in place of one that differs; answers once the service runs."
    Remove =>
      "Unloads the agent and deletes its file: every endpoint it kept ends, and the list stays."
    Show =>
      "Answers the agent's definition, as `install` would write it, and whether the service runs; changes nothing."
    Run =>
      "The service itself, in the foreground until a signal ends it: what the agent runs."
  }
}

///|
/// What `release` does.
#derive(Eq, Debug)
pub(all) enum ReleaseVerb {
  /// Answers what each target needs to sign, and every gap to delivery.
  Readiness
  /// Draws the store screenshots the listing names, on each display.
  Screenshots
  /// Archives each target unsigned and answers what an upload would send.
  Rehearse
  /// Refused: the owner submits.
  Submit
  /// Refused: the owner publishes.
  Publish
}

///|
/// Every verb of `release`, in the order the manual lists them.
pub fn ReleaseVerb::all() -> Array[ReleaseVerb] {
  [Readiness, Screenshots, Rehearse, Submit, Publish]
}

///|
pub impl @help.Table for ReleaseVerb with fn code(self) {
  match self {
    Readiness => "readiness"
    Screenshots => "screenshots"
    Rehearse => "rehearse"
    Submit => "submit"
    Publish => "publish"
  }
}

///|
pub impl @help.Table for ReleaseVerb with fn help(self) {
  match self {
    Readiness =>
      "Answers what each target needs to sign, and every gap between the project and its delivery."
    Screenshots =>
      "Draws each scenario the listing names, in each edition and locale, on each display App Store Connect requires, at a size it takes, through the native host. Uploads nothing."
    Rehearse =>
      "Archives each target unsigned, checks each archive, and answers what an upload would send. Sends nothing."
    Submit =>
      "Refused: the owner submits a build for review, in App Store Connect."
    Publish =>
      "Refused: the owner releases an approved version, in App Store Connect."
  }
}

///|
/// What `new` was given, unchecked: the manifest judges it.
#derive(Eq, Debug)
pub(all) struct NewOptions {
  name : String
  bundle_id : String
  summary : String
  platforms : FixedArray[String]
  locales : FixedArray[String]
  editions : FixedArray[String]
}

///|
/// What `upgrade` does.
#derive(Eq, Debug)
pub(all) enum UpgradeVerb {
  /// Brings the project to this build's files; with `dry_run`, only answers
  /// the plan. Each of `resolved` is a conflict the owner merged. With
  /// `replay`, the scenarios are replayed before it writes and after, and
  /// each whose semantics changed blocks.
  Apply(dry_run~ : Bool, resolved~ : FixedArray[String], replay~ : Bool)
  /// Undoes the last upgrade that wrote anything.
  Rollback
}

///|
/// What `tokens` does with the design system.
#derive(Eq, Debug)
pub(all) enum TokensVerb {
  /// Answers every finding.
  Check
  /// Answers the SwiftUI source.
  Swift
}

///|
/// The files a review reads: the evidence of this revision, the evidence
/// last reviewed, the design system, the revision the change is at, and
/// the owner's critiques.
#derive(Eq, Debug)
pub(all) struct Change {
  evidence : String
  base : String?
  system : String
  revision : String
  critiques : String?
}

///|
/// What `review` does.
#derive(Eq, Debug)
pub(all) enum ReviewVerb {
  /// Answers the review request of a change.
  Ask(Change)
  /// Starts the reviewer on a request and answers its record, the last
  /// record's findings on unchanged captures standing in it.
  Run(request~ : String, last~ : String?)
  /// Answers whether a change passes.
  Check(Change, record~ : String?, explanations~ : String?)
}

///|
/// What `doctor` found, and the line that fixes it.
#derive(Eq, Debug)
pub(all) struct Finding {
  finding : String
  fix : String
}

///|
/// One platform of a project `live` serves.
#derive(Eq, Debug)
pub(all) struct LivePlatform {
  platform : @design.Platform
  endpoint : LiveEndpoint
}

///|
/// The endpoint of a platform's host, as `live` found or made it.
#derive(Eq, Debug)
pub(all) enum LiveEndpoint {
  /// It serves: `reused` when it ran already and is left running, else
  /// `live` started it, and ends it.
  Served(reused~ : Bool, url~ : String, pid~ : Int32)
  /// It did not start, and why: its platforms are not served.
  Failed(why~ : String)
}

///|
/// The service that keeps the live list's projects up.
#derive(Eq, Debug)
pub(all) struct ServiceState {
  /// The agent's launchd label, and its definition's file.
  label : String
  file : String
  /// Whether that file is there.
  installed : Bool
  /// The service's process and its version; none while it does not run.
  running : (Int32, String)?
}

///|
/// A project on the live list.
#derive(Eq, Debug)
pub(all) struct KeptProject {
  project : String
  unbind : Bool
  /// Why none of it can be served: its directory is gone, or its manifest
  /// does not read.
  lost : Lost?
  platforms : FixedArray[KeptPlatform]
}

///|
/// Why a listed project has no platforms to show.
#derive(Eq, Debug)
pub(all) enum Lost {
  /// Its directory is gone: it is not tried until that is back.
  Gone
  /// Its manifest does not read, and why.
  Unread(String)
}

///|
/// One platform of a listed project: the endpoint that serves it, and why
/// none of the service's version does.
#derive(Eq, Debug)
pub(all) struct KeptPlatform {
  platform : @design.Platform
  up : KeptEndpoint?
  why : String?
}

///|
/// An endpoint that runs.
#derive(Eq, Debug)
pub(all) struct KeptEndpoint {
  url : String
  pid : Int32
  version : String
}

///|
/// Why `tide-xcode` refused a command.
#derive(Eq, Debug)
pub(all) enum Refusal {
  /// The arguments do not parse.
  Usage
  /// A file named could not be read.
  Unreadable
  /// A document is not JSON, or lacks a field or has one of the wrong type.
  BadInput
  /// A document is of another kind than the command reads.
  UnknownKind
  /// A document's version is not the one the command reads.
  UnknownVersion
  /// A document holds a field the command does not know.
  UnknownField
  /// The evidence was captured at another revision than the change's.
  StaleEvidence
  /// The design system has errors: no screen is reviewed on it.
  DesignSystem
  /// The review request holds errors the rules found: no reviewer is asked.
  RuleErrors
  /// The reviewer could not be started or answered no verdict.
  ReviewerUnavailable
  /// A manifest, or `new`'s options, declare what a project cannot have.
  BadProject
  /// `new`'s directory holds something already.
  NotEmpty
  /// The directory holds no project `new` made.
  NotAProject
  /// A newer tide-xcode last wrote the project.
  NewerSkeleton
  /// A file could not be written; the upgrade was undone.
  WriteFailed
  /// There is no upgrade to undo.
  NoRollback
  /// A check of the project failed.
  BuildFailed
  /// An irreversible store action, which only the owner takes.
  OwnerOnly
  /// The native host did not start.
  NoHost
  /// The endpoint could not listen on its port.
  ListenFailed
  /// A module needs another the project does not declare.
  MissingModule
  /// A module's document (the OpenAPI document, the tracking plan) does not
  /// read.
  ModuleDocument
  /// The project's scenes library speaks a module ABI older than the host
  /// reads: its TideScene predates this tide-xcode.
  OutdatedRuntime
  /// The project's scenes library speaks a module ABI newer than the host
  /// reads: a newer tide-xcode last wrote its TideScene.
  OutdatedTool
  /// Moonlight did not unbind the app, so nothing was served.
  UnbindFailed
  /// The service that keeps projects live is installed and does not run, or
  /// launchd did not load it.
  NoService
  /// A process works in the project whose build products `clean` would
  /// remove.
  Busy
}

///|
/// Every refusal, in the order the manual lists them.
pub fn Refusal::all() -> Array[Refusal] {
  [
    Usage,
    Unreadable,
    BadInput,
    UnknownKind,
    UnknownVersion,
    UnknownField,
    StaleEvidence,
    DesignSystem,
    RuleErrors,
    ReviewerUnavailable,
    BadProject,
    NotEmpty,
    NotAProject,
    NewerSkeleton,
    WriteFailed,
    NoRollback,
    BuildFailed,
    OwnerOnly,
    NoHost,
    ListenFailed,
    MissingModule,
    ModuleDocument,
    OutdatedRuntime,
    OutdatedTool,
    UnbindFailed,
    NoService,
    Busy,
  ]
}

///|
pub impl @help.Table for Refusal with fn code(self) {
  match self {
    Usage => "usage"
    Unreadable => "unreadable"
    BadInput => "bad_input"
    UnknownKind => "unknown_kind"
    UnknownVersion => "unknown_version"
    UnknownField => "unknown_field"
    StaleEvidence => "stale_evidence"
    DesignSystem => "design_system"
    RuleErrors => "rule_errors"
    ReviewerUnavailable => "reviewer_unavailable"
    BadProject => "bad_project"
    NotEmpty => "not_empty"
    NotAProject => "not_a_project"
    NewerSkeleton => "newer_skeleton"
    WriteFailed => "write_failed"
    NoRollback => "no_rollback"
    BuildFailed => "build_failed"
    OwnerOnly => "owner_only"
    NoHost => "no_host"
    ListenFailed => "listen_failed"
    MissingModule => "missing_module"
    ModuleDocument => "module_document"
    OutdatedRuntime => "outdated_runtime"
    OutdatedTool => "outdated_tool"
    UnbindFailed => "unbind_failed"
    NoService => "no_service"
    Busy => "busy"
  }
}

///|
pub impl @help.Table for Refusal with fn help(self) {
  match self {
    Usage =>
      "The arguments do not parse: the message names what is wrong, and the command's `--help` says what it takes."
    Unreadable =>
      "A file named could not be read: the message names it. Check the path."
    BadInput =>
      "A document is not JSON, or a field is missing or of the wrong type: the message names where."
    UnknownKind =>
      "A document names another `kind` than the command reads: pass the file the command's help names."
    UnknownVersion =>
      "A document's `version` is not the one this build reads: write it in the version the command's help gives, or use the build that wrote it."
    UnknownField =>
      "A document holds a field the command does not know: remove it, or correct its spelling."
    StaleEvidence =>
      "The evidence was captured at another revision than `--revision`: capture the screens again at the change's revision."
    DesignSystem =>
      "The design system has errors, each a fault: correct them with `tokens check` before any screen is reviewed or the Swift written."
    RuleErrors =>
      "The review request holds errors the rules found, each a fault: no verdict could pass the change, so `review run` started no reviewer. Correct each, confirm it on a draft (`evidence --scenario --variant`), then run `evidence` and the review again."
    ReviewerUnavailable =>
      "No independent review could be had: there is none, or it does not start, fails, runs past its limit, is at its account's usage limit, or answers no verdict on this request. The change stays blocked; nothing stands in for the review."
    BadProject =>
      "The manifest, or `new`'s options, declare what a project cannot have, or (`check`, `starts`, `reconsider`) the design plan's core tasks are not the app's own, its starting points or assumptions are not whole, or a core task is called integrated on an open assumption: each fault names one thing and what it may be."
    NotEmpty =>
      "`new`'s directory exists and holds something: `new` writes only into a directory that is missing or empty, so it never overwrites anything. Run `upgrade` on a project `new` made."
    NotAProject =>
      "The directory holds no `tide-xcode.json`: it is no project `new` made. Run `new` first."
    NewerSkeleton =>
      "A newer tide-xcode last wrote the project (its `.tide/ledger.json` records a newer skeleton): upgrade tide-xcode first."
    WriteFailed =>
      "A file could not be written: every file the upgrade had written was put back as it was, and the ledger with it. The message names the file and why."
    NoRollback =>
      "There is no upgrade to undo: none wrote anything since the last rollback, or `.tide/rollback/` was removed."
    BuildFailed =>
      "A check of the project failed: the message names the command, its exit code, its last error and its log. The checks after it did not run. Before any of them, `check` fails on each key the app's sources use that the string catalog has no entry for, each a fault naming the key as the catalog writes it and where it is used."
    OwnerOnly =>
      "Submitting for review and publishing cannot be undone: the owner takes them in App Store Connect, signed in to their own account. tide-xcode carries no client of it and sends nothing."
    NoHost =>
      "`tide-host serve` did not start or did not answer its catalog: the message has what it printed. Without `--tide-host`, tide-xcode builds the host itself from the runtime it carries (ADR 0019), and a build of it another command runs at the same time is waited for."
    ListenFailed =>
      "The endpoint could not listen on 127.0.0.1 at the port asked for, which another process may hold: pass another `--port`, or 0 for a free one."
    MissingModule =>
      "The module needs another the project does not declare: the message names it. Run `add` with that one first."
    ModuleDocument =>
      "A module's document does not read: each fault names the file and where in it (a JSON pointer for the OpenAPI document). Correct it, then run the command again; nothing was written."
    OutdatedRuntime =>
      "The project's scenes library speaks a module ABI older than the host this tide-xcode built reads (its TideScene predates it; ADR 0019): run `tide-xcode upgrade <dir>`, which brings TideScene current."
    OutdatedTool =>
      "The project's scenes library speaks a module ABI newer than the host this tide-xcode built reads (a newer tide-xcode wrote its TideScene; ADR 0019): upgrade tide-xcode, then run the command again."
    UnbindFailed =>
      "`live --unbind` could not have Moonlight keep the app out of Factorium, so it served nothing: the message says what `moonlight unbind` answered."
    NoService =>
      "The service that keeps projects live does not run though its agent is installed, or launchd did not load or unload that agent: the message says which. A project `live` was asked for stays on the list."
    Busy =>
      "A process works in the project (a build, an endpoint, a shell standing in it), so `clean` removed nothing: the message names each by its pid and command. Run it again once they have ended."
  }
}

///|
/// One check `check` ran, or one host's drawing: its command line, the
/// seconds it took, its log, and, of a host `evidence` ran, those seconds by
/// phase.
#derive(Eq, Debug, ToJson)
pub(all) struct Ran {
  command : String
  seconds : Double
  log : String
  phases : @project.Phases?
}

///|
/// A directory `clean` removed, by its path in the project, and the bytes
/// it took.
#derive(Eq, Debug, ToJson)
pub(all) struct Removed {
  path : String
  bytes : Double
}

///|
/// The scenarios replayed before an upgrade wrote and after: how many the
/// project declares after it, each whose semantics changed, and the
/// seconds both replays took.
#derive(Eq, Debug, ToJson)
pub(all) struct Replay {
  scenarios : Int32
  changed : Array[@project.Changed]
  seconds : Double
}

///|
/// What `new` did with Git: made the directory a repository and committed
/// the files it wrote (`initialized`), found it already inside a work tree
/// and left it to the user (`inside`), or could not run `git` to the end
/// (`failed`).
#derive(Eq, Debug)
pub(all) enum Git {
  Initialized
  Inside
  Failed
}

///|
pub impl ToJson for Git with fn to_json(self) {
  Json::string(
    match self {
      Initialized => "initialized"
      Inside => "inside"
      Failed => "failed"
    },
  )
}

///|
/// One target's archive, as `release rehearse` made and checked it, and
/// what an upload of it would send.
#derive(Eq, Debug, ToJson)
pub(all) struct Archive {
  target : String
  platform : String
  archive : String
  seconds : Double
  /// The file an upload would send: `<Name>.ipa` or `<Name>.pkg`.
  sends : String
  bundle_id : String
  app_version : String
  build : String
  kilobytes : Int32
}

///|
/// One reason a command was refused: its code, what happened, its fix.
#derive(Eq, Debug)
pub(all) struct Fault {
  code : Refusal
  message : String
  fix : String
}

///|
/// What a command answers: the one JSON object it prints. Its lists are
/// `FixedArray`s: `moon prove` 0.1.20261207 cannot read an `Array` in an
/// enum's payload.
#derive(Eq, Debug)
pub(all) enum Answer {
  /// `doctor`'s answer: each finding with its fix, and the reviewer
  /// `review run` starts, none when there is none.
  Doctor(findings~ : FixedArray[Finding], reviewer~ : String?)
  /// `reviewer`'s answer, the reviewer's own, `starts`' and `reconsider`'s,
  /// made of such answers, and `inspect`'s of a directory with no manifest:
  /// its JSON text (`moon prove` cannot read a `Json` here).
  Replied(String)
  /// `guidance`'s answer: the entries matched, of the catalog's total.
  Guidance(entries~ : FixedArray[@design.Entry], total~ : Int32)
  /// `tokens check`'s answer: every finding of the design system, blocked
  /// when one is an error. Made by `Answer::tokens`.
  Tokens(findings~ : FixedArray[@design.Finding], blocked~ : Bool)
  /// `tokens swift`'s answer: the SwiftUI source.
  Swift(swift~ : String)
  /// `review request`'s answer.
  Asked(@review.Request)
  /// `review run`'s answer.
  Recorded(@review.Record, blocked~ : Bool)
  /// `review check`'s answer, blocked unless it passes. Made by
  /// `Answer::checked`.
  Checked(@review.Outcome, blocked~ : Bool)
  /// `new`'s and `upgrade`'s answer: the plan, done unless `dry_run`, and
  /// the replay around it when one was asked and it wrote; blocked when a
  /// file is in conflict or a scenario's semantics changed. Made by
  /// `Answer::upgraded`, which derives `blocked`: `exit_code`, proved, may
  /// not.
  Upgraded(
    dry_run~ : Bool,
    steps~ : FixedArray[@project.Step],
    checks~ : FixedArray[String],
    app_version~ : String,
    build~ : Int32,
    replay~ : Replay?,
    /// Each locale whose strings the string catalog leaves to translate.
    untranslated~ : FixedArray[@project.Untranslated],
    /// Each string with a plural form a locale never draws.
    undrawn~ : FixedArray[@project.Undrawn],
    /// What is lost in each locale the platform has no data, no serif or
    /// no language on offer for.
    warnings~ : FixedArray[String],
    /// `new`'s only: what it did with Git.
    git~ : Git?,
    blocked~ : Bool,
  )
  /// `inspect`'s answer: the manifest, the skeleton that last wrote the
  /// project, the plan `upgrade` would carry out, and each core flow's
  /// integration.
  Inspected(
    manifest~ : @project.Manifest,
    skeleton~ : Int32?,
    steps~ : FixedArray[@project.Step],
    checks~ : FixedArray[String],
    /// Each locale whose strings the string catalog leaves to translate.
    untranslated~ : FixedArray[@project.Untranslated],
    /// Each string with a plural form a locale never draws.
    undrawn~ : FixedArray[@project.Undrawn],
    /// Each core flow's integration, as the approval package judged it.
    integration~ : FixedArray[Integration],
    /// Where the design plan's assumptions stand, as JSON text.
    assumptions~ : String,
  )
  /// `upgrade --rollback`'s answer: what was put back, removed, and kept
  /// because it was edited since.
  RolledBack(
    restored~ : FixedArray[String],
    removed~ : FixedArray[String],
    kept~ : FixedArray[String],
  )
  /// `check`'s answer: each check run, in order, all passed; each string
  /// the sources use that a locale lacks; what each locale's sample lacks;
  /// what the signature interaction's own feedback lacks (ADR 0096); and
  /// each listing screenshot that names no scenario of the app.
  Built(
    steps~ : FixedArray[Ran],
    strings~ : FixedArray[@project.MissingString],
    samples~ : FixedArray[@project.SampleGap],
    warnings~ : FixedArray[String],
  )
  /// `clean`'s answer: each build product removed, and those left whole
  /// because git tracks a file in them.
  Cleaned(removed~ : FixedArray[Removed], tracked~ : FixedArray[String])
  /// `evidence`'s answer: where it wrote the evidence, the revision it is
  /// of, how many captures it holds, what the rules find on them, the
  /// scenarios whose expectations did not hold, those whose screen runs past their captures and where, those
  /// whose live map was drawn without its tiles and where, each ID several
  /// elements of one capture share and where, those
  /// a host did not draw with why, the platforms whose host
  /// drew nothing with why, those partial evidence left out, and each host
  /// run.
  Captured(
    evidence~ : String,
    revision~ : String,
    captures~ : Int32,
    findings~ : FixedArray[@review.Found],
    failing~ : FixedArray[String],
    beyond~ : FixedArray[@review.StateVariants],
    mapless~ : FixedArray[@review.StateVariants],
    shared~ : FixedArray[@review.Shared],
    uncovered~ : FixedArray[@review.Uncovered],
    failed~ : FixedArray[@review.Failed],
    left_out~ : FixedArray[@design.Platform],
    steps~ : FixedArray[Ran],
  )
  /// `evidence`'s answer of a draft: where it wrote it, the revision it is
  /// of, how many captures it holds, what the rules find on them, the
  /// scenarios whose expectations did not hold, those a host did not draw,
  /// the platforms whose host drew nothing, and each host run.
  Drafted(
    evidence~ : String,
    revision~ : String,
    captures~ : Int32,
    findings~ : FixedArray[@review.Found],
    failing~ : FixedArray[String],
    uncovered~ : FixedArray[@review.Uncovered],
    failed~ : FixedArray[@review.Failed],
    steps~ : FixedArray[Ran],
  )
  /// `measure`'s answer: the host's report, its JSON text (`moon prove`
  /// cannot read a `Json` here), and each budget it found not met; blocked
  /// when one is not. Made by `Answer::measured`.
  Measured(report~ : String, over~ : FixedArray[String], blocked~ : Bool)
  /// `release readiness`'s answer, blocked while a gap blocks. Made by
  /// `Answer::ready`, which derives `blocked` from the gaps.
  Ready(
    signing~ : FixedArray[@project.Signing],
    gaps~ : FixedArray[@project.Gap],
    blocked~ : Bool,
  )
  /// `release screenshots`' answer: its record's path, each screenshot
  /// drawn, the scenarios whose expectations failed, the gaps left in them,
  /// and each step it ran; blocked while a gap blocks. Made by
  /// `Answer::drawn`.
  Drawn(
    record~ : String,
    screenshots~ : FixedArray[@project.Screenshot],
    failing~ : FixedArray[String],
    gaps~ : FixedArray[@project.Gap],
    steps~ : FixedArray[Ran],
    blocked~ : Bool,
  )
  /// `release rehearse`'s answer: each archive, what an upload would send
  /// of it, and every gap; blocked while a gap blocks. Made by
  /// `Answer::rehearsed`.
  Rehearsed(
    gaps~ : FixedArray[@project.Gap],
    archives~ : FixedArray[Archive],
    screenshots~ : FixedArray[@project.Screenshot],
    locales~ : FixedArray[String],
    blocked~ : Bool,
  )
  /// `webdriver`'s answer once its stdin closed: where it served and how many
  /// requests it answered.
  Stopped(url~ : String, requests~ : Int32)
  /// Where `live` serves the project at `project` (its real path), each of
  /// its platforms: said once all are up, and its answer when it started
  /// none or the service keeps them, `kept`.
  Live(project~ : String, kept~ : Bool, platforms~ : FixedArray[LivePlatform])
  /// `live`'s answer once it stopped: the endpoints it had started.
  LiveStopped(stopped~ : FixedArray[String])
  /// `live --off`'s answer: whether the project was on the list, with which
  /// `unbind`, and the endpoints stopped.
  LiveOff(project~ : String, unbind~ : Bool?, stopped~ : FixedArray[String])
  /// `live`'s answer with no project: the service and the list it keeps.
  LiveList(service~ : ServiceState, projects~ : FixedArray[KeptProject])
  /// `service show`'s answer: the definition `install` writes.
  ServiceShown(ServiceState, definition~ : String)
  /// `service install`'s and `remove`'s answer: whether it changed anything,
  /// and the verb that undoes it.
  ServiceSet(ServiceState, changed~ : Bool, undo~ : ServiceVerb)
  /// `host`'s answer, once the host it ran ended: its command line and its
  /// exit code, which the binary exits with.
  Hosted(argv~ : FixedArray[String], code~ : Int32)
  /// A refusal, naming every fault at once.
  Refused(error~ : String, faults~ : FixedArray[Fault])
}

///|
/// An exit code: 0 for an answer, 1 to 125 for a refusal, so it never reads
/// as a signal or a shell's own code. Its one constructor checks the bound.
#derive(Eq, Debug)
pub struct ExitCode {
  code : Int32
}

///|
/// The only way to make an exit code: `moon prove` refuses one past 125.
pub fn ExitCode::new(
  code : Int32,
) -> ExitCode where {
  proof_require: 0 <= code && code <= 125,
} {
  { code, }
}

///|
/// The code, for the process to exit with.
pub fn ExitCode::get(self : ExitCode) -> Int32 {
  self.code
}

///|
/// The exit code of a check that found its change blocked: `tokens check`
/// with an error, `review check` not passing.
pub fn blocked_exit() -> ExitCode where {
  proof_ensure: result => 0 <= result.code && result.code <= 125,
} {
  ExitCode::new(20)
}

///|
/// The exit code a command refused for this reason exits with.
pub fn Refusal::exit_code(
  self : Refusal,
) -> ExitCode where {
  proof_ensure: result => 0 <= result.code && result.code <= 125,
} {
  match self {
    Usage => ExitCode::new(2)
    Unreadable => ExitCode::new(3)
    BadInput => ExitCode::new(4)
    UnknownKind => ExitCode::new(5)
    UnknownVersion => ExitCode::new(6)
    UnknownField => ExitCode::new(7)
    StaleEvidence => ExitCode::new(8)
    DesignSystem => ExitCode::new(9)
    // The change is blocked, as `review check` would find it.
    RuleErrors => blocked_exit()
    ReviewerUnavailable => ExitCode::new(10)
    BadProject => ExitCode::new(11)
    NotEmpty => ExitCode::new(12)
    NotAProject => ExitCode::new(13)
    NewerSkeleton => ExitCode::new(14)
    WriteFailed => ExitCode::new(15)
    NoRollback => ExitCode::new(16)
    BuildFailed => ExitCode::new(17)
    OwnerOnly => ExitCode::new(18)
    NoHost => ExitCode::new(19)
    ListenFailed => ExitCode::new(21)
    MissingModule => ExitCode::new(22)
    ModuleDocument => ExitCode::new(23)
    OutdatedRuntime => ExitCode::new(24)
    OutdatedTool => ExitCode::new(25)
    UnbindFailed => ExitCode::new(26)
    NoService => ExitCode::new(27)
    Busy => ExitCode::new(28)
  }
}

///|
/// The answer when the arguments did not parse: `message` says why. Its fix
/// points at the help of `command`, when the refusal is of one, else at the
/// index.
pub fn Answer::usage(message : String, command? : String) -> Answer {
  let help = match command {
    Some(command) => "\{binary} \{command} --help"
    None => "\{binary} --help"
  }
  Answer::refuse(
    Usage,
    message,
    "run `\{help}`, then the command with what it takes",
  )
}

///|
/// The answer refusing for `code`: `message` says what happened, `fix` what
/// to do.
pub fn Answer::refuse(code : Refusal, message : String, fix : String) -> Answer {
  Refused(error=message, faults=[{ code, message, fix, }])
}

///|
/// `tokens check`'s answer: blocked when a finding is an error.
pub fn Answer::tokens(findings : Array[@design.Finding]) -> Answer {
  Tokens(
    findings=FixedArray::from_array(findings),
    blocked=findings.iter().any(f => f.severity() == Error),
  )
}

///|
/// `review run`'s answer: blocked when its record lacks comparisons or
/// captures.
pub fn Answer::recorded(record : @review.Record) -> Answer {
  Recorded(
    record,
    blocked=record.uncompared.length() > 0 || !record.unexamined().is_empty(),
  )
}

///|
/// `review check`'s answer: blocked unless the change passes.
pub fn Answer::checked(outcome : @review.Outcome) -> Answer {
  Checked(outcome, blocked=!outcome.pass())
}

///|
/// The exit code: derived here, from the first fault's refusal, or a
/// check's finding.
pub fn Answer::exit_code(
  self : Answer,
) -> ExitCode where {
  proof_ensure: result => 0 <= result.code && result.code <= 125,
} {
  match self {
    Refused(faults~, ..) =>
      if faults.length() > 0 {
        faults[0].code.exit_code()
      } else {
        ExitCode::new(1)
      }
    Tokens(blocked~, ..) =>
      if blocked {
        blocked_exit()
      } else {
        ExitCode::new(0)
      }
    Checked(_, blocked~) =>
      if blocked {
        blocked_exit()
      } else {
        ExitCode::new(0)
      }
    // A record that lacks comparisons or captures, asked for again, holds
    // what was answered, for `--last` to complete; the run did not.
    Recorded(_, blocked~) =>
      if blocked {
        blocked_exit()
      } else {
        ExitCode::new(0)
      }
    Hosted(code~, ..) =>
      if code > 0 && code <= 125 {
        ExitCode::new(code)
      } else if code == 0 {
        ExitCode::new(0)
      } else {
        ExitCode::new(1)
      }
    Upgraded(blocked~, ..)
    | Ready(blocked~, ..)
    | Rehearsed(blocked~, ..)
    | Drawn(blocked~, ..)
    | Measured(blocked~, ..) =>
      if blocked {
        blocked_exit()
      } else {
        ExitCode::new(0)
      }
    _ => ExitCode::new(0)
  }
}

///|
/// The refusal of a document that did not read: its code by why.
pub fn Answer::input(error : @input.InputError) -> Answer {
  let (code, fix) = match error {
    BadInput(_) =>
      (
        BadInput,
        "correct the document where the message says, then run the command again",
      )
    UnknownKind(_) =>
      (UnknownKind, "pass the file of the kind the command's `--help` names")
    UnknownVersion(_) =>
      (
        UnknownVersion,
        "write the document in the version the command's `--help` gives",
      )
    UnknownField(_) =>
      (
        UnknownField,
        "remove the field, or correct its spelling, as the command's `--help` lists its fields",
      )
  }
  Answer::refuse(code, error.message(), fix)
}

///|
/// The refusal of a design system with errors: one fault for each.
pub fn Answer::design_system(errors : Array[@design.Finding]) -> Answer {
  let faults = errors.map(f => {
    code: DesignSystem,
    message: "\{f.key()}: \{f.message()}",
    fix: f.fix(),
  })

  Refused(
    error="the design system has \{errors.length()} error(s): correct them before reviewing screens or writing Swift",
    faults=FixedArray::from_array(faults),
  )
}

///|
/// The refusal of a review of `request`, as `Request::read` took it, when
/// its rules found errors, none when they did not: one fault for each, its
/// fix naming the draft of the first capture it fired in that confirms it.
pub fn Answer::rule_errors(request : Json) -> Answer? {
  guard request is { "findings": Array(findings), .. } else { None }
  let faults = findings.filter_map(f => {
    guard f
      is {
        "severity": "error",
        "key": String(key),
        "message": String(message),
        "fix": String(fix),
        "captures": Array(captures),
        ..
      } else {
      return None
    }
    // A capture's id is `<screen>/<state>@<variant>`; `coverage` names no
    // variant, only the screen and state that lack one.
    let (fired, confirm) = if captures is [String(id), ..] &&
      id.split("@").collect() is [at, variant] &&
      at.split("/").collect() is [.., state] {
      (
        ", in \{captures.length()} capture(s), `\{id}` the first",
        "; confirm it with `\{binary} evidence <dir> --scenario \{state} --variant \{variant}`",
      )
    } else {
      ("", "")
    }
    Some({
      code: RuleErrors,
      message: "\{key}: \{message}\{fired}",
      fix: "\{fix}\{confirm}",
    })
  })
  guard !faults.is_empty() else { None }
  Some(
    Refused(
      error="the change is blocked: the review request holds \{faults.length()} error(s) the rules found, so no reviewer was started",
      faults=FixedArray::from_array(faults),
    ),
  )
}

///|
/// The paths of `steps` in conflict: an upgrade with any is blocked.
pub fn conflicts(steps : FixedArray[@project.Step]) -> Array[String] {
  steps.iter().filter(s => s.action == Conflict).map(s => s.path).collect()
}

///|
/// `new`'s and `upgrade`'s answer: blocked when a file is in conflict or
/// the replay found a scenario changed.
pub fn Answer::upgraded(
  steps : Array[@project.Step],
  dry_run~ : Bool,
  checks~ : Array[String],
  manifest~ : @project.Manifest,
  untranslated~ : Array[@project.Untranslated],
  undrawn~ : Array[@project.Undrawn],
  replay? : Replay,
  git? : Git,
) -> Answer {
  let steps = FixedArray::from_array(steps)
  Upgraded(
    git~,
    dry_run~,
    steps~,
    checks=FixedArray::from_array(checks),
    app_version=manifest.app_version,
    build=manifest.build,
    replay~,
    untranslated=FixedArray::from_array(untranslated),
    undrawn=FixedArray::from_array(undrawn),
    warnings=FixedArray::from_array(
      [
        ..@project.locale_warnings(manifest.locales),
        ..@project.serif_warning(manifest.locales, manifest.platforms).iter(),
      ],
    ),
    blocked=!conflicts(steps).is_empty() ||
      (replay is Some(r) && !r.changed.is_empty()),
  )
}

///|
/// `measure`'s answer: blocked when a budget is not met.
pub fn Answer::measured(report : Json, over : Array[String]) -> Answer {
  Measured(
    report=report.stringify(),
    over=FixedArray::from_array(over),
    blocked=!over.is_empty(),
  )
}

///|
/// The refusal of module documents that do not read: one fault for each.
pub fn Answer::module_document(faults : Array[String]) -> Answer {
  Refused(
    error="\{faults.length()} thing(s) in the module documents do not read: nothing was written",
    faults=FixedArray::from_array(
      faults.map(f => {
        code: ModuleDocument,
        message: f,
        fix: "correct the document where the message says (`\{binary} help modules` names what each reads), then run the command again",
      }),
    ),
  )
}

///|
/// The refusal of a manifest with problems: one fault for each, each with
/// `fix`.
pub fn Answer::bad_project(
  problems : Array[String],
  fix~ : String = "correct it in tide-xcode.json (or `new`'s options) as the message says",
) -> Answer {
  Refused(
    error="the project declares \{problems.length()} thing(s) it cannot have",
    faults=FixedArray::from_array(
      problems.map(p => { code: BadProject, message: p, fix, }),
    ),
  )
}

///|
/// Whether any of `gaps` blocks a delivery.
fn blocking(gaps : Array[@project.Gap]) -> Bool {
  gaps.iter().any(g => g.weight == Blocking)
}

///|
/// `release readiness`'s answer: blocked while a gap blocks.
pub fn Answer::ready(
  signing : Array[@project.Signing],
  gaps : Array[@project.Gap],
) -> Answer {
  Ready(
    signing=FixedArray::from_array(signing),
    gaps=FixedArray::from_array(gaps),
    blocked=blocking(gaps),
  )
}

///|
/// `release rehearse`'s answer: blocked while a gap blocks.
pub fn Answer::rehearsed(
  gaps : Array[@project.Gap],
  archives : Array[Archive],
  locales : Array[String],
  screenshots : Array[@project.Screenshot],
) -> Answer {
  Rehearsed(
    gaps=FixedArray::from_array(gaps),
    archives=FixedArray::from_array(archives),
    screenshots=FixedArray::from_array(screenshots),
    locales=FixedArray::from_array(locales),
    blocked=blocking(gaps),
  )
}

///|
/// `release screenshots`' answer: blocked while a gap blocks.
pub fn Answer::drawn(
  record : String,
  screenshots : Array[@project.Screenshot],
  failing~ : Array[String],
  gaps~ : Array[@project.Gap],
  steps~ : Array[Ran],
) -> Answer {
  Drawn(
    record~,
    screenshots=FixedArray::from_array(screenshots),
    failing=FixedArray::from_array(failing),
    gaps=FixedArray::from_array(gaps),
    steps=FixedArray::from_array(steps),
    blocked=blocking(gaps),
  )
}

///|
/// A core flow's integration, as `inspect` answers it: open only on the
/// owner's verified, current approval (ADR 0014).
#derive(Eq, Debug)
pub(all) struct Integration {
  flow : String
  open : Bool
  /// Why it is closed, each naming its subject.
  why : FixedArray[String]
  /// Each capture that counts though no device of its family drew it, its
  /// environment and limitations named.
  environments : FixedArray[String]
  /// Each capture or gap in a text size no runtime whose captures the owner
  /// can approve draws (ADR 0005).
  text_sizes : FixedArray[String]
  /// The subjects the owner is to review before it opens.
  review : FixedArray[ReviewSubject]
}

///|
/// A subject to ask the owner about in Moonlight: a capture (`visual`, its
/// screen, scenario, variant and PNG digest now, "" when unknown) or a
/// recorded `flow`.
#derive(Eq, Debug)
pub(all) struct ReviewSubject {
  kind : String
  project : String
  screen : String
  scenario : String
  variant : String
  flow : String
  digest : String
}

///|
/// The refusal a host's typed fault in `said`, what it printed, asks for,
/// when it printed one: `{"fault": "module_abi", "library": n, "host": [lo,
/// hi]}`, a project's library of a module ABI the host does not read
/// (ADR 0019). `outdated_runtime` below the range, fixed by upgrading the
/// project at `dir`; `outdated_tool` above it, by upgrading tide-xcode.
pub fn Answer::module_fault(said : String, dir : String) -> Answer? {
  guard @hostwire.module_fault(said) is Some({ library, host: [lo, hi], .. }) else {
    return None
  }
  let speaks = "the project's scenes library speaks module ABI \{library}, and the host this \{binary} built reads \{lo} to \{hi}"
  Some(
    if library < lo {
      Answer::refuse(
        OutdatedRuntime,
        "\{speaks}: its TideScene is older than this \{binary}",
        "run `\{binary} upgrade \{dir}`, which brings its TideScene current, then run the command again",
      )
    } else {
      Answer::refuse(
        OutdatedTool,
        "\{speaks}: a newer \{binary} wrote its TideScene",
        "upgrade \{binary} (`brew upgrade \{binary}`), then run the command again",
      )
    },
  )
}

///|
/// `self`, a refusal of `evidence`, saying the evidence before it is kept
/// at `path`: of `revision`, written `seconds` after the Unix epoch. Any
/// other answer is `self`.
pub fn Answer::keeping(
  self : Answer,
  path : String,
  revision : String,
  seconds : Int64,
) -> Answer {
  guard self is Refused(error~, faults~) else { return self }
  let kept = "; the previous evidence, of revision `\{revision}` written \{utc(seconds)}, is kept at \{path}"
  Refused(
    error=error + kept,
    faults=faults.map(f => { ..f, message: f.message + kept, }),
  )
}

///|
/// `seconds` after the Unix epoch, `YYYY-MM-DD HH:MM UTC`.
fn utc(seconds : Int64) -> String {
  let at = rfc3339(seconds)
  "\{at.clamped_view(end=10)} \{at.clamped_view(start=11, end=16)} UTC"
}

///|
/// `seconds` after the Unix epoch, `YYYY-MM-DDTHH:MM:SSZ` (proleptic
/// Gregorian, Hinnant's days-to-civil).
pub fn rfc3339(seconds : Int64) -> String {
  let days = (if seconds >= 0L { seconds } else { seconds - 86399L }) / 86400L
  let of_day = seconds - days * 86400L
  let z = days + 719468L
  let era = (if z >= 0L { z } else { z - 146096L }) / 146097L
  let doe = z - era * 146097L
  let yoe = (doe - doe / 1460L + doe / 36524L - doe / 146096L) / 365L
  let doy = doe - (365L * yoe + yoe / 4L - yoe / 100L)
  let mp = (5L * doy + 2L) / 153L
  let day = doy - (153L * mp + 2L) / 5L + 1L
  let month = if mp < 10L { mp + 3L } else { mp - 9L }
  let year = yoe + era * 400L + (if month <= 2L { 1L } else { 0L })
  let two = (n : Int64) => if n < 10L { "0\{n}" } else { "\{n}" }
  "\{year}-\{two(month)}-\{two(day)}T\{two(of_day / 3600L)}:\{two(of_day % 3600L / 60L)}:\{two(of_day % 60L)}Z"
}
