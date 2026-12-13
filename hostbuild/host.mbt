///|
/// The host a record was made by: this tide-xcode's version and the digest
/// of the runtime it built the host from. Never `runtime`, which names the
/// target's runtime (ADR 0006).
#derive(Eq, Debug, ToJson)
pub(all) struct Build {
  tool : String
  digest : String
}

///|
/// The macOS host, built: its executable and what it was built from.
pub(all) struct Host {
  exe : String
  build : Build
}

///|
/// The runtime the hosts build from, each file by its path: what
/// `runtime_digest` names.
pub fn runtime() -> Array[(String, String)] {
  runtime_files
}

///|
/// What a failed build's `log` says: its last lines that say `error:`,
/// else its last line.
pub fn failure(log : String) -> String {
  let lines = log
    .split("\n")
    .map(l => l.to_owned())
    .filter(l => l != "")
    .collect()
  let errors = lines.filter(l => l.contains("error:"))
  if !errors.is_empty() {
    errors[:if errors.length() > 5 { 5 } else { errors.length() }]
    .to_owned()
    .join("\n")
  } else {
    lines.last().unwrap_or("it printed nothing")
  }
}
