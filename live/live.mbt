///|
/// Where one user's live list, its service and its agent are. Each state
/// directory has a list of its own, and an agent of its own for it, so a
/// test's never meets the user's.
#derive(Eq, Debug)
pub struct Place {
  /// The directory of the list, the service's files and its logs.
  root : String
  /// The agent's launchd label.
  label : String
  /// The agent's definition, where launchd reads it at login.
  agent : String
  /// The agent's `XDG_STATE_HOME`; none for the default one.
  state : String?
  home : String
}

///|
/// The place the environment `env` names; none without a home.
pub fn Place::of(env : Map[String, String]) -> Place? {
  guard @webdriver.state_home(env) is Some(state) &&
    env.get("HOME") is Some(home) &&
    home != "" else {
    return None
  }
  let own = state != "\{home}/.local/state"
  let name = "com.github.sunfmin.tide-xcode"
  let label = if own { "\{name}.\{short(state)}" } else { name }
  Some({
    root: "\{state}/tide-xcode/live",
    label,
    agent: "\{home}/Library/LaunchAgents/\{label}.plist",
    state: if own {
      Some(state)
    } else {
      None
    },
    home,
  })
}

///|
/// A name for `text` no other has: its digest's sixteen digits.
fn short(text : String) -> String {
  let digest = @project.digest(text)
  digest[digest.length() - 16:].to_owned()
}

///|
/// The file that puts `project` on the list.
pub fn Place::listed(self : Place, project : String) -> String {
  "\{self.root}/\{short(project)}.json"
}

///|
/// The file the service keeps `project`'s condition in.
pub fn Place::condition(self : Place, project : String) -> String {
  "\{self.root}/\{short(project)}.condition"
}

///|
/// The log of `project`'s endpoint on `host`.
pub fn Place::log(self : Place, project : String, host : String) -> String {
  "\{self.root}/\{short(project)}-\{host}.log"
}

///|
/// The file the service holds locked while it runs, its pid and version in it.
pub fn Place::service(self : Place) -> String {
  "\{self.root}/service"
}

///|
/// The definition of the agent that runs `exe`: at login, and again whenever
/// it ends. Its PATH is made here, never the installing shell's: `exe`'s own
/// directory, Homebrew's and the system's.
pub fn Place::definition(self : Place, exe : String) -> String {
  let bin = match exe.rev_find("/") {
    Some(i) => exe[:i].to_owned()
    None => "/usr/bin"
  }
  let path = []
  for
    dir in [
      bin,
      "\{self.home}/homebrew/bin",
      "/opt/homebrew/bin",
      "/usr/local/bin",
      "/usr/bin",
      "/bin",
      "/usr/sbin",
      "/sbin",
    ] {
    if !path.contains(dir) {
      path.push(dir)
    }
  }
  let state = match self.state {
    Some(dir) =>
      "\n\t\t<key>XDG_STATE_HOME</key>\n\t\t<string>\{escaped(dir)}</string>"
    None => ""
  }
  let log = escaped("\{self.root}/service.log")
  (
    $|<?xml version="1.0" encoding="UTF-8"?>
    $|<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
    $|<plist version="1.0">
    $|<dict>
    $|	<key>Label</key>
    $|	<string>\{self.label}</string>
    $|	<key>ProgramArguments</key>
    $|	<array>
    $|		<string>\{escaped(exe)}</string>
    $|		<string>service</string>
    $|		<string>run</string>
    $|	</array>
    $|	<key>EnvironmentVariables</key>
    $|	<dict>
    $|		<key>PATH</key>
    $|		<string>\{escaped(path.join(":"))}</string>\{state}
    $|	</dict>
    $|	<key>RunAtLoad</key>
    $|	<true/>
    $|	<key>KeepAlive</key>
    $|	<true/>
    $|	<key>ExitTimeOut</key>
    $|	<integer>30</integer>
    $|	<key>ProcessType</key>
    $|	<string>Interactive</string>
    $|	<key>StandardOutPath</key>
    $|	<string>\{log}</string>
    $|	<key>StandardErrorPath</key>
    $|	<string>\{log}</string>
    $|</dict>
    $|</plist>
    $|
  )
}

///|
/// `text` as a property list's string holds it.
fn escaped(text : String) -> String {
  text
  .replace_all(old="&", new="&amp;")
  .replace_all(old="<", new="&lt;")
  .replace_all(old=">", new="&gt;")
}

///|
/// A project on the list: its directory's real path, whether its app is kept
/// out of Factorium, and when `live` last asked for it, in milliseconds.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Listed {
  project : String
  unbind : Bool
  asked : Double
}

///|
/// A host, by its platform's code, with no endpoint of this version, and why.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Down {
  host : String
  why : String
}

///|
/// What the service says of a project it keeps: the last `asked` each of its
/// endpoints was tried for, why its manifest does not read, and each host
/// that is down.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Condition {
  asked : Double
  unread : String?
  down : FixedArray[Down]
}

///|
/// How long an endpoint that served this long, in milliseconds, has not been
/// failing: its next failure waits the least again.
pub let steady_ms : Int64 = 60_000

///|
/// How long an endpoint waits before it is started again, in milliseconds,
/// when it last waited `last`, 0 for not at all: a second, then twice the
/// last, at most ten minutes.
pub fn next_wait(
  last : Int32,
) -> Int32 where {
  proof_require: 0 <= last && last <= 600_000,
  proof_ensure: result => {
    1_000 <= result && result <= 600_000 && (last < result || result == 600_000)
  },
} {
  if last < 500 {
    1_000
  } else if last >= 300_000 {
    600_000
  } else {
    last * 2
  }
}
