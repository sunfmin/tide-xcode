// How the endpoint announces itself on its host, and how `tide-xcode live`
// judges those announced, pure (moonlight-protocol ADR 0010, ADR 0032): the
// effect package reads and writes the files (service/registry.mbt).

///|
/// The registry's directory in the environment `env`: none without a home.
/// XDG has a relative `XDG_STATE_HOME` ignored.
pub fn registry(env : Map[String, String]) -> String? {
  let state = match (env.get("XDG_STATE_HOME"), env.get("HOME")) {
    (Some(dir), _) if dir.has_prefix("/") => dir
    (_, Some(home)) if home != "" => "\{home}/.local/state"
    _ => return None
  }
  Some("\{state}/\{@protocol.registry_directory}")
}

///|
/// What the endpoint at `url` says of itself: its process, the runtimes its
/// Status lists for a host that measured `measured`, the app its sessions
/// show, once it is known, and the real path of the package it serves.
pub fn registration(
  url : String,
  pid~ : Int32,
  provider~ : String,
  measured~ : @protocol.Runtime,
  app~ : @protocol.App?,
  package_dir~ : String?,
  started~ : String,
) -> @protocol.Registration {
  {
    url,
    pid,
    profile: @protocol.profile_version,
    provider,
    runtimes: runtimes(measured),
    app,
    package_: package_dir,
    started,
  }
}

///|
/// The name of a provider's file, `<pid>-<port>.json`, which no two running
/// providers share.
pub fn file_name(registration : @protocol.Registration) -> String {
  let port = registration.url.split(":").last().unwrap_or("")
  "\{registration.pid}-\{port}.json"
}

///|
/// The Registration `text` holds; none when it holds none, or one whose url
/// is not loopback by the letter, which no reader connects to.
pub fn registered(text : String) -> @protocol.Registration? {
  let it : @protocol.Registration = @json.from_json(@json.parse(text)) catch {
    _ => return None
  }
  guard it.pid > 0 &&
    it.url.strip_prefix("http://127.0.0.1:") is Some(port) &&
    port.length() is (1..<=5) &&
    port.iter().all(c => c is ('0'..<='9')) else {
    return None
  }
  Some(it)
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
  /// Another project's, another host's or another tool's: left alone.
  Other
}

///|
/// How the provider `registration` names stands to the endpoint that
/// `provider`, this tide-xcode, would start for the project at
/// `package_dir` on `host`.
pub fn standing(
  registration : @protocol.Registration,
  package_dir~ : String,
  host~ : @design.Platform,
  provider~ : String,
) -> Standing {
  let tool = (name : String) => name.split("/").next()
  let on_host = registration.runtimes
    .iter()
    .any(r => {
      @design.by_code(@design.Platform::all(), r.platform).map(p => p.host()) ==
      Some(host)
    })
  if registration.package_ != Some(package_dir) ||
    !on_host ||
    tool(registration.provider) != tool(provider) {
    Other
  } else if registration.provider == provider {
    Reuse
  } else {
    Replace
  }
}
