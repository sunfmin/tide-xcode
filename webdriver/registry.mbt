// How the endpoint announces itself on its host, and how `tide-xcode live`
// judges those announced, pure (moonlight-protocol ADR 0010, ADR 0032): the
// effect package reads and writes the files (service/registry.mbt).

///|
/// The user's state directory in the environment `env`: none without a home.
/// XDG has a relative `XDG_STATE_HOME` ignored.
pub fn state_home(env : Map[String, String]) -> String? {
  match (env.get("XDG_STATE_HOME"), env.get("HOME")) {
    (Some(dir), _) if dir.has_prefix("/") => Some(dir)
    (_, Some(home)) if home != "" => Some("\{home}/.local/state")
    _ => None
  }
}

///|
/// The registry's directory in the environment `env`: none without a home.
pub fn registry(env : Map[String, String]) -> String? {
  state_home(env).map(state => "\{state}/\{@protocol.registry_directory}")
}

///|
/// What the endpoint at `url` says of itself: its process, the runtimes its
/// Status lists for a host that measured `measured` and a project that
/// `declared` its platforms, the app its sessions
/// show, once it is known, and the real path of the package it serves.
pub fn registration(
  url : String,
  pid~ : Int32,
  provider~ : String,
  measured~ : @protocol.Runtime,
  declared? : Array[@design.Platform],
  app~ : @protocol.App?,
  package_dir~ : String?,
  started~ : String,
) -> @protocol.Registration {
  {
    url,
    pid,
    profile: @protocol.profile_version,
    provider,
    runtimes: runtimes(measured, declared?),
    app,
    package_: package_dir,
    started,
  }
}

///|
/// A provider's file: its Registration and, beside its fields, the `pool`
/// its iOS host takes its identifier from, `host` when the file names none.
/// Other readers ignore the field, as the protocol has them do.
#derive(Eq, Debug)
pub(all) struct Announced {
  it : @protocol.Registration
  pool : @design.Pool
}

///|
pub impl ToJson for Announced with fn to_json(self) {
  let json = @json.to_json(self.it)
  if json is Object(fields) {
    fields["pool"] = Json::string(@help.Table::code(self.pool))
  }
  json
}

///|
/// The name of a provider's file, `<pid>-<port>.json`, which no two running
/// providers share.
pub fn file_name(registration : @protocol.Registration) -> String {
  let port = registration.url.split(":").last().unwrap_or("")
  "\{registration.pid}-\{port}.json"
}

///|
/// The provider `text` announces; none when it holds none, or one whose url
/// is not loopback by the letter, which no reader connects to.
pub fn registered(text : String) -> Announced? {
  let json = @json.parse(text) catch { _ => return None }
  let it : @protocol.Registration = @json.from_json(json) catch {
    _ => return None
  }
  guard it.pid > 0 &&
    it.url.strip_prefix("http://127.0.0.1:") is Some(port) &&
    port.length() is (1..<=5) &&
    port.iter().all(c => c is ('0'..<='9')) else {
    return None
  }
  let pool = match json {
    { "pool": String(code), .. } => @design.by_code(@design.Pool::all(), code)
    _ => None
  }
  Some({ it, pool: pool.unwrap_or(Host), })
}

///|
/// Whether a provider answering Status with `text` is the one
/// `registration` names.
pub fn is_answered_by(
  registration : @protocol.Registration,
  text : String,
) -> Bool {
  let json = @json.parse(text) catch { _ => return false }
  json is { "value": Object(status), .. } &&
  status.get("moonlight:provider") == Some(Json::string(registration.provider)) &&
  status.get("moonlight:profiles") is Some(Array(profiles)) &&
  profiles.contains(Json::string(registration.profile))
}

///|
/// What `tide-xcode live` does with a provider that runs.
#derive(Eq, Debug)
pub(all) enum Standing {
  /// Serves the project on the platform's host, by this tide-xcode.
  Reuse
  /// Does, by another version of tide-xcode: stopped, and started again.
  Replace
  /// Another project's, another host's, another tool's or, on the iOS host,
  /// another pool's: left alone.
  Other
}

///|
/// Whether the provider announced serves the project at `package_dir` on
/// `host`, as a tide-xcode of any version: `provider` names this one.
pub fn Announced::serves(
  self : Announced,
  package_dir~ : String,
  host~ : @design.Platform,
  provider~ : String,
) -> Bool {
  let tool = (name : String) => name.split("/").next()
  self.it.package_ == Some(package_dir) &&
  tool(self.it.provider) == tool(provider) &&
  self.it.runtimes
  .iter()
  .any(r => {
    @design.by_code(@design.Platform::all(), r.platform).map(p => p.host()) ==
    Some(host)
  })
}

///|
/// How the provider announced stands to the endpoint that `provider`, this
/// tide-xcode, would start for the project at `package_dir` on `host`, its
/// identifier of `pool`. The macOS host takes none, so its pool is nothing.
pub fn Announced::standing(
  self : Announced,
  package_dir~ : String,
  host~ : @design.Platform,
  pool~ : @design.Pool,
  provider~ : String,
) -> Standing {
  if !self.serves(package_dir~, host~, provider~) {
    Other
  } else if self.it.provider != provider {
    Replace
  } else if host is IOS && self.pool != pool {
    Other
  } else {
    Reuse
  }
}
