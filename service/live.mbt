// `tide-xcode live` (docs/adr/0032-live.md): a project served on each host
// its platforms need, by the service (keeper.mbt) where there is one, else by
// an endpoint that runs already or a child of its own.

///|
/// How long an endpoint asked to stop may take, ending its sessions and its
/// host, in milliseconds.
let stop_ms : Int32 = 20_000

///|
/// Runs its arguments with the host's signing credentials, unless the caller
/// gave them: the program in place of the shell, so the pid is the
/// program's, and the values stay out of this process. Without them the iOS
/// host refuses, naming the fix.
let signed : String =
  #|[ -n "${APPLE_DEV_P12_B64:-}" ] || eval "$(optokens env apple-dev-signing)"
  #|exec "$0" "$@"

///|
/// `live`: puts the project at `dir` on the live list. With the service
/// installed, or running, it hands the project to it and answers once each
/// endpoint is up or has failed. With none, it serves the project on each
/// host its platforms need, reusing the endpoint of this tide-xcode (`tool`)
/// registered for it or starting one, in place of another version's, and
/// says where through `announce`. It answers at once when it started none;
/// else it serves until its stdin closes, or until none it started runs, and
/// ends those alone. A host that fails costs its own platforms.
async fn live(
  dir : String,
  unbind~ : Bool,
  tool~ : String,
  announce : async (Json) -> Unit,
) -> @core.Answer {
  let m = see(dir).manifest
  let project = @fs.realpath(dir)
  if unbind {
    unbind_app(m.name)
  }
  if place() is Some(place) {
    let served = @fs.exists(place.agent) || service_running(place) is Some(_)
    let entry = @live.Listed::{
      project,
      unbind,
      asked: @env.now().to_double(),
    }
    if served {
      return handed(place, entry, m, tool~)
    }
    enlist(place, entry)
  }
  say(
    "live: no service keeps it up, so this command serves it until its stdin closes; `\{@core.binary} service install` installs one",
  )
  let mut answer = None
  @async.with_task_group(group => {
    let found = running()
    let children : Array[@process.Process] = []
    let endpoints = @async.all(
      m
      .hosts()
      .map(host => {
        () => {
          endpoint(group, project, m, host, found, children, tool~) catch {
            HostFailed(why) => @core.LiveEndpoint::Failed(why~)
            e => Failed(why=e.to_string())
          }
        }
      }),
    )
    let (served, started) = live_answer(project, m, endpoints, kept=false)
    if started.is_empty() {
      answer = Some(served)
      return
    }
    announce(ToJson::to_json(served))
    @async.any([
      () => @stdio.stdin.drop_all() |> ignore,
      () => {
        for child in children {
          child.wait() |> ignore
        }
      },
    ])
    for child in children {
      child.stdin.close()
    }
    answer = Some(LiveStopped(stopped=FixedArray::from_array(started)))
  })
  answer.unwrap()
}

///|
/// What `live` answers of `project`, the endpoint of each of its hosts in
/// `endpoints`, and the urls started for it: `no_host` when one failed and
/// none was started.
fn live_answer(
  project : String,
  m : @project.Manifest,
  endpoints : Array[@core.LiveEndpoint],
  kept~ : Bool,
) -> (@core.Answer, Array[String]) {
  let started = []
  let failed = []
  for endpoint in endpoints {
    match endpoint {
      Served(reused=false, url~, ..) => started.push(url)
      Served(..) => ()
      Failed(why~) => failed.push(why)
    }
  }
  if started.is_empty() && !failed.is_empty() {
    let refused = @core.Answer::refuse(
      NoHost,
      failed.join("; "),
      "correct what the host says, then run the command again",
    )
    return (refused, started)
  }
  let hosts = m.hosts()
  let served = @core.Answer::Live(
    project~,
    kept~,
    platforms=m.platforms.map(platform => {
      let at = hosts.search(platform.host()).unwrap()
      @core.LivePlatform::{ platform, endpoint: endpoints[at], }
    }),
  )
  (served, started)
}

///|
/// The endpoint of `project` on `host`: one `found` running, or one started
/// in `group` and added to `children`, once any other version's has stopped.
async fn endpoint(
  group : @async.TaskGroup,
  project : String,
  m : @project.Manifest,
  host : @design.Platform,
  found : Array[@webdriver.Announced],
  children : Array[@process.Process],
  tool~ : String,
) -> @core.LiveEndpoint {
  let standing = (r : @webdriver.Announced) => {
    r.standing(package_dir=project, host~, pool=Live, provider=tool)
  }
  if found.iter().find_first(r => standing(r) is Reuse) is Some(r) {
    return Served(reused=true, url=r.it.url, pid=r.it.pid)
  }
  for r in found {
    if standing(r) is Replace {
      stop(r.it)
    }
  }
  let (child, url) = start_endpoint(group, project, m, host)
  children.push(child)
  Served(reused=false, url~, pid=child.pid)
}

///|
/// An endpoint of `project` on `host`, started in `group`, and where it
/// serves; raised when it ended before it did. It ends once its stdin
/// closes, or once this process does when it is the service's, `log` then
/// the file its stderr goes to.
async fn start_endpoint(
  group : @async.TaskGroup,
  project : String,
  m : @project.Manifest,
  host : @design.Platform,
  log? : String,
) -> (@process.Process, String) {
  let exe = @env.args()[0]
  let webdriver = [
    "webdriver",
    "--platform",
    @help.Table::code(host),
    "--pool",
    @help.Table::code(@design.Pool::Live),
    "--package",
    project,
    "--product",
    m.scenes(),
  ]
  if log is Some(_) {
    webdriver.append(["--parent", getpid().to_string()])
  }
  let (program, args) = if host is IOS {
    ("/bin/sh", ["-c", signed, exe, ..webdriver])
  } else {
    (exe, webdriver)
  }
  let child = @process.spawn(
    group,
    program,
    args,
    stdin=FeedFromParent,
    stdout=Collect,
    stderr=match log {
      Some(path) => ToFile(path)
      None => Inherit
    },
    cancel_handler=@process.graceful_cancel(timeout=stop_ms),
    accepted_exit_code=_ => true,
  )
  // Its first line is where it serves, or why it does not.
  let line = child.stdout.text.read_line().unwrap_or("")
  let said = @json.parse(line) catch { _ => Json::null() }
  match said {
    { "serving": String(url), .. } => (child, url)
    { "error": String(why), .. } => raise HostFailed(why)
    _ =>
      raise HostFailed(
        "the endpoint of the \{host.name()} host ended before it served, exit \{child.wait()}\{log.map_or("", path => "; its log is \{path}")}",
      )
  }
}

///|
/// Stops the endpoint `r` names, another tide-xcode's, and waits until its
/// process is gone, its host and what the host held with it.
async fn stop(r : @protocol.Registration) -> Unit {
  say("live: replacing \{r.provider} at \{r.url}, pid \{r.pid}")
  // SIGTERM.
  kill(r.pid, 15) |> ignore
  let gone = @async.with_timeout_opt(stop_ms, () => {
    while runs(r.pid) {
      @async.sleep(50)
    }
  })
  if gone is None {
    raise HostFailed(
      "\{r.provider} at \{r.url}, pid \{r.pid}, still runs \{stop_ms / 1000} s after SIGTERM: end it, then run the command again",
    )
  }
}

///|
/// Has Moonlight keep the app `name` out of Factorium (`moonlight unbind`):
/// nothing is served when it does not, as a live note would then register
/// the app's source.
async fn unbind_app(name : String) -> Unit {
  let refused = why => {
    Stop(
      @core.Answer::refuse(
        UnbindFailed,
        "`moonlight unbind \{name}` failed, so nothing is served: \{why}",
        "correct what it says (`moonlight unbind --help`), or run `live` without `--unbind` for an app whose notes may reach Factorium",
      ),
    )
  }
  let ran = @process.run(
    "moonlight",
    ["unbind", name],
    stdin=Empty,
    stdout=Collect,
    stderr=DuplicateStdout,
    accepted_exit_code=_ => true,
  ) catch {
    e => raise refused("\{e}")
  }
  if ran.exit_code != 0 {
    raise refused(ran.stdout_text().trim().to_owned())
  }
}
