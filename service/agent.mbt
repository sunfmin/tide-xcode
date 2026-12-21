// The launchd agent that runs the service (docs/adr/0054-kept-live.md):
// installed, removed and shown. What its definition says is the pure
// package's (@live.Place::definition).

///|
/// This user's id.
extern "c" fn getuid() -> Int32 = "tide_xcode_uid"

///|
/// How long launchd may take to unload the agent, its service ending every
/// endpoint first, or the loaded service to run, in milliseconds.
let launchd_ms : Int32 = 40_000

///|
/// The service at `place` as it stands.
async fn service_state(place : @live.Place) -> @core.ServiceState {
  {
    label: place.label,
    file: place.agent,
    installed: @fs.exists(place.agent),
    running: service_running(place),
  }
}

///|
/// `launchctl` with `args`: whether it succeeded, and what it printed.
async fn launchctl(args : Array[String]) -> (Bool, String) {
  let ran = @process.run(
    "launchctl",
    args,
    stdin=Empty,
    stdout=Collect,
    stderr=DuplicateStdout,
    accepted_exit_code=_ => true,
  )
  (ran.exit_code == 0, ran.stdout_text().trim().to_owned())
}

///|
/// The user's desktop session, where the agent is loaded: the iOS host's app
/// opens in it.
fn domain() -> String {
  "gui/\{getuid()}"
}

///|
/// Whether launchd has the agent at `place` loaded.
async fn loaded(place : @live.Place) -> Bool {
  launchctl(["print", "\{domain()}/\{place.label}"]).0
}

///|
/// Waits until `done` answers true: whether it did within `launchd_ms`.
async fn eventually(done : async () -> Bool) -> Bool {
  @async.with_timeout_opt(launchd_ms, () => {
    while !done() {
      @async.sleep(100)
    }
  })
  is Some(_)
}

///|
/// Unloads the agent at `place`, waiting until its service is gone.
async fn unload(place : @live.Place) -> Unit {
  let (_, said) = launchctl(["bootout", "\{domain()}/\{place.label}"])
  if !eventually(() => !loaded(place)) {
    raise Stop(
      @core.Answer::refuse(
        NoService,
        "launchd did not unload \{place.label}: \{said}",
        "run `launchctl bootout \{domain()}/\{place.label}`, then this again",
      ),
    )
  }
}

///|
/// `service show`.
async fn agent_shown() -> @core.Answer {
  let place = placed()
  ServiceShown(service_state(place), definition=place.definition(program()))
}

///|
/// `service install`: the agent's definition written and loaded, unless it is
/// already so; answers once its service runs.
async fn agent_installed() -> @core.Answer {
  let place = placed()
  let definition = place.definition(program())
  let was_loaded = loaded(place)
  let changed = existing(place.agent) != Some(definition) || !was_loaded
  if changed {
    @fs.mkdir(place.root, permission=0o700, recursive=true, allow_existing=true)
    put(place.agent, definition)
    if was_loaded {
      unload(place)
    }
    let (ok, said) = launchctl(["bootstrap", domain(), place.agent])
    if !ok {
      return @core.Answer::refuse(
        NoService,
        "launchd did not load \{place.agent}: \{said}",
        "log in to this Mac's desktop as this user: launchd loads the agent at login",
      )
    }
  }
  if !eventually(() => service_running(place) is Some(_)) {
    return @core.Answer::refuse(
      NoService,
      "launchd loaded \{place.label}, and its service does not run",
      "read \{place.root}/service.log",
    )
  }
  ServiceSet(service_state(place), changed~, undo=Remove)
}

///|
/// `service remove`: the agent unloaded, its endpoints ended with it, and its
/// definition deleted. The list stays.
async fn agent_removed() -> @core.Answer {
  let place = placed()
  let was_loaded = loaded(place)
  let changed = was_loaded || @fs.exists(place.agent)
  if was_loaded {
    unload(place)
  }
  @fs.remove(place.agent, allow_missing=true)
  ServiceSet(service_state(place), changed~, undo=Install)
}
