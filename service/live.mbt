// `tide-xcode live` (docs/adr/0031-live.md): a project served on each host
// its platforms need, by an endpoint that runs already or a child of its own.

///|
/// SIGTERM's number on macOS.
let sigterm : Int32 = 15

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
/// `live`: serves the project at `dir` on each host its platforms need,
/// reusing the endpoint of this tide-xcode (`tool`) registered for it or
/// starting one, in place of another version's, and says where through
/// `announce`. It answers at once when it started none; else it serves until
/// its stdin closes, or until none it started runs, and ends those alone.
/// A host that fails costs its own platforms.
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
  let mut answer = None
  @async.with_task_group(group => {
    let found = running()
    let children : Array[@process.Process] = []
    let hosts = m.hosts()
    let endpoints = @async.all(
      hosts.map(host => {
        () => {
          endpoint(group, project, m, host, found, tool~, started=p => {
            children.push(p)
          }) catch {
            HostFailed(why) => @core.LiveEndpoint::Failed(why~)
            e => Failed(why=e.to_string())
          }
        }
      }),
    )
    let served = @core.Answer::Live(
      project~,
      platforms=m.platforms.map(platform => {
        let at = hosts.search(platform.host()).unwrap()
        @core.LivePlatform::{ platform, endpoint: endpoints[at], }
      }),
    )
    let started = endpoints.filter_map(e => {
      if e is Started(url~, ..) {
        Some(url)
      } else {
        None
      }
    })
    if started.is_empty() {
      let failed = endpoints.filter_map(e => {
        if e is Failed(why~) {
          Some(why)
        } else {
          None
        }
      })
      answer = Some(
        if failed.is_empty() {
          served
        } else {
          @core.Answer::refuse(
            NoHost,
            failed.join("; "),
            "correct what the host says, then run the command again",
          )
        },
      )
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
/// The endpoint of `project` on `host`: one `found` running, or one started
/// in `group` and handed to `started`, once any other version's has stopped.
async fn endpoint(
  group : @async.TaskGroup,
  project : String,
  m : @project.Manifest,
  host : @design.Platform,
  found : Array[@protocol.Registration],
  tool~ : String,
  started~ : (@process.Process) -> Unit,
) -> @core.LiveEndpoint {
  let standing = r => {
    @webdriver.standing(r, package_dir=project, host~, provider=tool)
  }
  if found.iter().find_first(r => standing(r) is Reuse) is Some(r) {
    return Reused(url=r.url, pid=r.pid)
  }
  for r in found {
    if standing(r) is Replace {
      stop(r)
    }
  }
  let exe = @env.args()[0]
  let webdriver = [
    "webdriver",
    "--platform",
    @help.Table::code(host),
    "--package",
    project,
    "--product",
    m.scenes(),
  ]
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
    stderr=Inherit,
    cancel_handler=@process.graceful_cancel(timeout=stop_ms),
    accepted_exit_code=_ => true,
  )
  // Its first line is where it serves, or why it does not.
  let line = child.stdout.text.read_line().unwrap_or("")
  let said = @json.parse(line) catch { _ => Json::null() }
  match said {
    { "serving": String(url), .. } => {
      started(child)
      Started(url~, pid=child.pid)
    }
    { "error": String(why), .. } => raise HostFailed(why)
    _ =>
      raise HostFailed(
        "the endpoint of the \{host.name()} host ended before it served, exit \{child.wait()}",
      )
  }
}

///|
/// Stops the endpoint `r` names, another tide-xcode's, and waits until its
/// process is gone, its host and what the host held with it.
async fn stop(r : @protocol.Registration) -> Unit {
  say("live: replacing \{r.provider} at \{r.url}, pid \{r.pid}")
  kill(r.pid, sigterm) |> ignore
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
