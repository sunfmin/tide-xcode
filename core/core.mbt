///|
/// The binary's name, as its messages write it.
pub let binary : String = "tide-xcode"

///|
/// The environment variable naming the reviewer program `review run` starts.
pub let reviewer_variable : String = "TIDE_XCODE_REVIEWER"

///|
/// The seconds `review run` waits for the reviewer before it counts it
/// unavailable.
pub let reviewer_limit : Int32 = 900

///|
/// A command, as data: what the binary parsed.
#derive(Eq, Debug)
pub(all) enum Request {
  /// `tide-xcode doctor`.
  Doctor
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
/// last reviewed, the design system, and the revision the change is at.
#derive(Eq, Debug)
pub(all) struct Change {
  evidence : String
  base : String?
  system : String
  revision : String
}

///|
/// What `review` does.
#derive(Eq, Debug)
pub(all) enum ReviewVerb {
  /// Answers the review request of a change.
  Ask(Change)
  /// Starts the reviewer on a request and answers its record.
  Run(request~ : String)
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
  /// The reviewer could not be started or answered no verdict.
  ReviewerUnavailable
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
    ReviewerUnavailable,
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
    ReviewerUnavailable => "reviewer_unavailable"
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
    ReviewerUnavailable =>
      "No independent review could be had: the reviewer program is not set, does not start, fails, runs past its limit, or answers no verdict on this request. The change stays blocked; nothing stands in for the review."
  }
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
  /// `doctor`'s answer: each finding with its fix.
  Doctor(findings~ : FixedArray[Finding])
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
  Recorded(@review.Record)
  /// `review check`'s answer, blocked unless it passes. Made by
  /// `Answer::checked`.
  Checked(@review.Outcome, blocked~ : Bool)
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
    ReviewerUnavailable => ExitCode::new(10)
  }
}

///|
/// The answer when the arguments did not parse: `message` says why.
pub fn Answer::usage(message : String) -> Answer {
  Answer::refuse(
    Usage,
    message,
    "run `\{binary} --help`, then the command with what it takes",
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
    guard ToJson::to_json(f) is Object(o) &&
      o.get("message") is Some(String(message)) &&
      o.get("fix") is Some(String(fix)) else {
      {
        code: DesignSystem,
        message: f.key(),
        fix: "run `\{binary} tokens check`",
      }
    }
    { code: DesignSystem, message: "\{f.key()}: \{message}", fix, }
  })
  Refused(
    error="the design system has \{errors.length()} error(s): correct them before reviewing screens or writing Swift",
    faults=FixedArray::from_array(faults),
  )
}
