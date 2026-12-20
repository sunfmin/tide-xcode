///|
/// The ledger's kind, as its `kind` field writes it.
pub let ledger_kind : String = "tide-xcode.ledger"

///|
/// The ledger's path in a project.
pub let ledger_path : String = ".tide/ledger.json"

///|
/// What tide-xcode last wrote into a project: the skeleton, and each file's
/// digest as it was written. A file whose digest on disk differs was edited
/// since; `upgrade` keeps it.
#derive(Eq, Debug)
struct Ledger {
  skeleton : Int32
  /// By path. A list, not a map: `moon prove` reads no map in a public type.
  files : FixedArray[Written]
}

///|
/// One file as tide-xcode wrote it.
#derive(Eq, Debug)
struct Written {
  path : String
  digest : String
}

///|
/// The ledger of `files`, by path.
fn Ledger::of(skeleton : Int32, files : Map[String, String]) -> Ledger {
  let written = files.to_array().map(kv => { path: kv.0, digest: kv.1, })
  written.sort_by((a, b) => a.path.compare(b.path))
  { skeleton, files: FixedArray::from_array(written), }
}

///|
/// The files the ledger records, path to digest.
fn Ledger::map(self : Ledger) -> Map[String, String] {
  let found = Map([])
  for w in self.files {
    found[w.path] = w.digest
  }
  found
}

///|
/// The digest tide-xcode wrote `path` with, if it did.
pub fn Ledger::digest_of(self : Ledger, path : String) -> String? {
  for w in self.files {
    if w.path == path {
      return Some(w.digest)
    }
  }
  None
}

///|
/// Every path the ledger records.
pub fn Ledger::paths(self : Ledger) -> Array[String] {
  self.files.iter().map(w => w.path).collect()
}

///|
pub fn Ledger::skeleton(self : Ledger) -> Int32 {
  self.skeleton
}

///|
pub impl ToJson for Ledger with fn to_json(self) {
  {
    "kind": Json::string(ledger_kind),
    "version": Json::number(1),
    "skeleton": Json::number(self.skeleton.to_double()),
    "files": Json::object(self.map().map((_, d) => Json::string(d))),
  }
}

///|
/// The ledger's text, as `upgrade` writes it.
pub fn Ledger::text(self : Ledger) -> String {
  ToJson::to_json(self).stringify(indent=2) + "\n"
}

///|
/// The ledger `json` reads as.
pub fn Ledger::read(json : Json) -> Ledger raise @input.InputError {
  let o = @input.Obj::stamped(json, "the ledger", ledger_kind, 1, [
    "skeleton", "files",
  ])
  let files : Map[String, String] = Map([])
  for entry in o.entries("files") {
    guard entry.1 is String(d) else {
      raise @input.BadInput("the ledger's files.\{entry.0} is not a digest")
    }
    files[entry.0] = d
  }
  Ledger::of(o.number("skeleton").to_int(), files)
}

///|
/// The digest a ledger records of a file's text.
pub fn digest(text : String) -> String {
  @review.digest(text)
}

///|
/// What `upgrade` does to one file.
#derive(Eq, Debug)
pub(all) enum Action {
  /// Missing, never written: written.
  Create
  /// As tide-xcode last wrote it, and this build writes it otherwise:
  /// rewritten.
  Update
  /// Already what this build writes.
  Unchanged
  /// Edited since tide-xcode wrote it, or a seed: left as it is.
  Kept
  /// Edited, and this build writes it otherwise; or a file tide-xcode did
  /// not write stands in the way. Left as it is, this build's text beside
  /// it.
  Conflict
  /// Deleted since tide-xcode wrote it: left deleted.
  Deleted
  /// Written by an older build that no longer writes it, and not edited
  /// since: removed.
  Retire
}

///|
/// Every action, in the order the manual lists them.
pub fn Action::all() -> Array[Action] {
  [Create, Update, Unchanged, Kept, Conflict, Deleted, Retire]
}

///|
pub impl @help.Table for Action with fn code(self) {
  match self {
    Create => "create"
    Update => "update"
    Unchanged => "unchanged"
    Kept => "kept"
    Conflict => "conflict"
    Deleted => "deleted"
    Retire => "retire"
  }
}

///|
pub impl @help.Table for Action with fn help(self) {
  match self {
    Create => "Missing and never written: written."
    Update =>
      "As tide-xcode last wrote it, and this build writes it otherwise: rewritten."
    Unchanged => "Already what this build writes: left."
    Kept =>
      "Edited since tide-xcode wrote it while this build writes it as before, or one of the project's own files (the design plan, the store listing): left as it is. The design system and the string catalog are the project's too: `upgrade` adds to them only a locale the manifest declares and they lack, every edit kept (an `update`)."
    Conflict =>
      "Edited, and this build writes it otherwise; or a file tide-xcode did not write is in its place. Left as it is, this build's text written beside it as `<path>.tide-new`. Merge what you want of it, delete it, then run `upgrade --resolved <path>`."
    Deleted =>
      "Deleted since tide-xcode wrote it: left deleted. Restore it from git to have it again."
    Retire =>
      "Written by an older tide-xcode that no longer writes it, and not edited since: removed. An edited one is kept and forgotten."
  }
}

///|
pub impl ToJson for Action with fn to_json(self) {
  Json::string(@help.Table::code(self))
}

///|
/// One file's step of the plan.
#derive(Eq, Debug)
pub struct Step {
  path : String
  action : Action
  /// What this build writes, for `Create`, `Update` and `Conflict`.
  content : String?
}

///|
pub impl ToJson for Step with fn to_json(self) {
  { "path": Json::string(self.path), "action": ToJson::to_json(self.action) }
}

///|
/// The suffix of the file a conflict writes this build's text into.
pub let offered_suffix : String = ".tide-new"

///|
/// The plan that brings a project to `files` and the ledger it leaves.
/// `ledger` is what tide-xcode last wrote, `None` for a new project; `disk`
/// holds the digest of each path of `files` and the ledger found on disk,
/// absent when missing.
pub fn plan(
  files : Array[File],
  ledger : Ledger?,
  disk : Map[String, String],
) -> (Array[Step], Ledger) {
  let had = match ledger {
    Some(l) => l.map()
    None => Map([])
  }
  let next : Map[String, String] = Map([])
  let steps : Array[Step] = []
  let step = (path, action, content : String?, record : String?) => {
    steps.push({ path, action, content, })
    if record is Some(d) {
      next[path] = d
    }
  }
  for f in files {
    let want = digest(f.content)
    let was = had.get(f.path)
    match (disk.get(f.path), was) {
      (None, None) => step(f.path, Create, Some(f.content), Some(want))
      (None, Some(_)) => step(f.path, Deleted, None, was)
      (Some(now), _) if now == want => step(f.path, Unchanged, None, Some(want))
      (Some(_), _) if f.ownership == Seed =>
        step(f.path, Kept, None, Some(was.unwrap_or(want)))
      // As tide-xcode wrote it; or the project's own text with what it
      // lacked added, nothing lost.
      (Some(now), _) if f.ownership == Merged || was == Some(now) =>
        step(f.path, Update, Some(f.content), Some(want))
      (Some(_), None) => step(f.path, Conflict, Some(f.content), None)
      (Some(_), Some(w)) if w == want => step(f.path, Kept, None, Some(w))
      (Some(_), Some(_)) => step(f.path, Conflict, Some(f.content), was)
    }
  }
  for path, w in had {
    if files.iter().any(f => f.path == path) {
      continue
    }
    match disk.get(path) {
      Some(now) if now == w => step(path, Retire, None, None)
      Some(_) => step(path, Kept, None, None)
      None => ()
    }
  }
  steps.sort_by((a, b) => a.path.compare(b.path))
  (steps, Ledger::of(skeleton, next))
}

///|
/// The ledger with `path` recorded as this build writes it: a conflict the
/// owner resolved, kept as their edit from now on.
pub fn Ledger::resolve(
  self : Ledger,
  files : Array[File],
  path : String,
) -> Ledger? {
  for f in files {
    if f.path == path {
      let next = self.map()
      next[path] = digest(f.content)
      return Some(Ledger::of(self.skeleton, next))
    }
  }
  None
}

///|
/// An empty ledger: what `--resolved` starts from in a project none was
/// written for.
pub fn Ledger::empty() -> Ledger {
  { skeleton, files: [], }
}

///|
/// The directories of the hosts a project carried before tide-xcode ran its
/// own (ADR 0019): no build writes them, and no project builds them.
pub let retired_hosts : Array[String] = [
  "Sources/TideConformance/", "Sources/TideHost/", "Sources/tide-host/", "Sources/tide-ios-host/",
]

///|
/// The files of `steps` an upgrade keeps in a retired host's directory, as
/// they were edited: nothing runs them now, as tide-xcode's own host runs in
/// their place.
pub fn no_longer_run(steps : Array[Step]) -> Array[String] {
  steps
  .filter(s => {
    s.action == Kept && retired_hosts.iter().any(d => s.path.has_prefix(d))
  })
  .map(s => s.path)
}

///|
/// What `check`, `evidence` and `review request` say of a project at `dir`
/// whose plan is `steps`, while `upgrade` would write something (`inspect`'s
/// `behind`): each file it would create, update or retire, and the fix. The
/// app builds, draws and tests what the last upgrade wrote, so an edit of
/// the design system or the manifest shows nowhere until then. None when an
/// upgrade would write nothing.
pub fn behind(steps : Array[Step], dir : String, binary : String) -> String? {
  let parts = []
  for action in [Update, Create, Retire] {
    let paths = steps.filter(s => s.action == action).map(s => "`\{s.path}`")
    if !paths.is_empty() {
      parts.push("\{@help.Table::code(action)} \{paths.join(", ")}")
    }
  }
  guard !parts.is_empty() else { return None }
  Some(
    "`\{dir}` is behind its design system, manifest or this \{binary}: `upgrade` would \{parts.join("; ")}, and until it does the app builds, draws and tests what the last upgrade wrote; run `\{binary} upgrade \{dir}`",
  )
}
