// The live list and the service that keeps its projects up
// (docs/adr/0054-kept-live.md): what `live` asks of it, and the service
// itself, `tide-xcode service run`. The list and each project's condition
// are files; what they say is the pure package's (@live).

///|
/// How long `live` waits for an installed service that does not run, in
/// milliseconds: launchd starts it again within ten seconds of its end.
let absent_ms : Int64 = 30_000

///|
/// How many endpoints the service starts at once: each builds with swift.
let starting_most : Int32 = 4

///|
/// How often the service reads the list and looks for another version.
let tick_ms : Int32 = 1_000

///|
/// Where this user's live list is; none without a home.
fn place() -> @live.Place? {
  @live.Place::of(@env.get_env_vars())
}

///|
/// Where this user's live list is, refused without a home.
fn placed() -> @live.Place raise Stop {
  guard place() is Some(place) else {
    raise Stop(
      @core.Answer::refuse(
        NoService,
        "HOME is not set, so there is no live list",
        "run the command with HOME set",
      ),
    )
  }
  place
}

///|
/// What the file at `path` says; none when there is none, or it says
/// something else.
async fn[T : FromJson] file_says(path : String) -> T? {
  Some(@json.from_json(json_at(path))) catch {
    _ => None
  }
}

///|
/// Puts `entry` on the list, in place of its project's last.
async fn enlist(place : @live.Place, entry : @live.Listed) -> Unit {
  @fs.mkdir(place.root, permission=0o700, recursive=true, allow_existing=true)
  put_whole(place.listed(entry.project), ToJson::to_json(entry).stringify())
}

///|
/// Every project on the list, by its path.
async fn listed(place : @live.Place) -> Array[@live.Listed] {
  let entries : Array[@live.Listed] = []
  if @fs.exists(place.root) {
    for name in @fs.readdir(place.root) {
      if name.has_suffix(".json") &&
        file_says("\{place.root}/\{name}") is Some(entry) {
        entries.push(entry)
      }
    }
  }
  entries.sort_by((a, b) => a.project.compare(b.project))
  entries
}

///|
/// The service's process and version, read from its file; none when no
/// process holds that locked.
async fn service_running(place : @live.Place) -> (Int32, String)? {
  guard @fs.exists(place.service()) else { return None }
  let file = @fs.open(place.service(), mode=ReadOnly)
  defer file.close()
  if file.try_lock(Shared) {
    return None
  }
  match json_at(place.service()) {
    { "pid": Number(pid, ..), "provider": String(provider), .. } =>
      Some((pid.to_int(), version_of(provider)))
    // Locked, and not written yet.
    _ => None
  }
}

///|
/// The version in a provider's name, `tide-xcode/0.1.70`.
fn version_of(provider : String) -> String {
  provider.split("/").last().unwrap_or("").to_owned()
}

///|
/// Whether the provider announced is an endpoint of the `live` pool for
/// `project`, on `host` when given: what the service keeps and replaces. A
/// worker's, of the other pool, is never one.
fn is_live(
  r : @webdriver.Announced,
  project : String,
  tool : String,
  host? : @design.Platform,
) -> Bool {
  let hosts : Array[@design.Platform] = match host {
    Some(host) => [host]
    None => [IOS, MacOS]
  }
  r.pool == Live &&
  hosts.iter().any(host => r.serves(package_dir=project, host~, provider=tool))
}

///|
/// Hands the project `entry` names to the service and answers once each of
/// its endpoints is up or has failed.
async fn handed(
  place : @live.Place,
  entry : @live.Listed,
  m : @project.Manifest,
  tool~ : String,
) -> @core.Answer {
  let project = entry.project
  let before = running(of=r => is_live(r, project, tool)).map(r => r.it.pid)
  enlist(place, entry)
  let mut seen = @async.now()
  let condition = for ;; {
    let said : @live.Condition? = file_says(place.condition(project))
    if said is Some(it) && it.asked >= entry.asked {
      break it
    }
    if !@fs.exists(place.listed(project)) {
      return @core.Answer::refuse(
        NoHost,
        "`\{project}` was taken off the live list before it was up",
        "run the command again to put it back",
      )
    }
    if service_running(place) is Some(_) {
      seen = @async.now()
    } else if @async.now() - seen > absent_ms {
      return @core.Answer::refuse(
        NoService,
        "the service is installed (\{place.agent}) and has not run for \{absent_ms / 1000L} s",
        "read \{place.root}/service.log, then run `\{@core.binary} service install`, or `service remove` to serve by hand",
      )
    }
    @async.sleep(200)
  }
  let up = running(of=r => is_live(r, project, tool))
  let endpoints = m
    .hosts()
    .map(host => {
      match up.iter().find_first(r => is_live(r, project, tool, host~)) {
        Some({ it, .. }) =>
          @core.LiveEndpoint::Served(
            reused=before.contains(it.pid),
            url=it.url,
            pid=it.pid,
          )
        None => Failed(why=down(condition, host).unwrap_or("it has just ended"))
      }
    })
  live_answer(project, m, endpoints, kept=true).0
}

///|
/// Why `condition` says `host` is down; none when it does not.
fn down(condition : @live.Condition, host : @design.Platform) -> String? {
  match
    condition.down.iter().find_first(d => d.host == @help.Table::code(host)) {
    Some(d) => Some(d.why)
    None => condition.unread
  }
}

///|
/// `live --off`: takes the project at `dir` off the list and stops its live
/// endpoints, whoever started them. Its directory may be gone.
async fn live_off(dir : String, tool~ : String) -> @core.Answer {
  let place = placed()
  let project = @fs.realpath(dir) catch { _ => dir }
  let file = place.listed(project)
  let entry : @live.Listed? = file_says(file)
  let before = running(of=r => is_live(r, project, tool)).map(r => r.it)
  @fs.remove(file, allow_missing=true)
  // The service ends what it keeps of it, then removes its condition.
  let _ = @async.with_timeout_opt(stop_ms + 10_000, () => {
    while @fs.exists(place.condition(project)) &&
          service_running(place) is Some(_) {
      @async.sleep(100)
    }
  })
  for r in running(of=r => is_live(r, project, tool)) {
    stop(r.it) catch {
      HostFailed(why) =>
        raise Stop(
          @core.Answer::refuse(NoHost, why, "end it, then run this again"),
        )
      e => raise e
    }
  }
  @fs.remove(place.condition(project), allow_missing=true)
  LiveOff(
    project~,
    unbind=entry.map(e => e.unbind),
    stopped=FixedArray::from_array(before.map(it => it.url)),
  )
}

///|
/// `live` with no project: the service, and each listed project's endpoints.
async fn live_list(tool~ : String) -> @core.Answer {
  let place = placed()
  let service = service_state(place)
  let up = running(of=r => r.pool == Live)
  let projects = []
  for entry in listed(place) {
    let { project, unbind, .. } = entry
    let condition : @live.Condition? = file_says(place.condition(project))
    let (lost, platforms) : (@core.Lost?, FixedArray[@core.KeptPlatform]) = if !@fs.exists(
        project,
      ) {
      (Some(Gone), [])
    } else {
      try see(project).manifest catch {
        e => (Some(Unread(refusal_of(e))), [])
      } noraise {
        m =>
          (
            None,
            m.platforms.map(platform => {
              let host = platform.host()
              let endpoint = up
                .iter()
                .find_first(r => is_live(r, project, tool, host~))
              let why = condition.bind(c => down(c, host))
              @core.KeptPlatform::{
                platform,
                up: endpoint.map(r => @core.KeptEndpoint::{
                  url: r.it.url,
                  pid: r.it.pid,
                  version: version_of(r.it.provider),
                }),
                why: if service.running is None {
                  if endpoint is Some(_) {
                    None
                  } else {
                    Some("the service does not run, so nothing starts it")
                  }
                } else if why is None && endpoint is None {
                  Some("starting")
                } else {
                  why
                },
              }
            }),
          )
      }
    }
    projects.push(@core.KeptProject::{ project, unbind, lost, platforms, })
  }
  LiveList(service~, projects=FixedArray::from_array(projects))
}

///|
/// What an error says: a refusal's message, or a host's.
fn refusal_of(e : Error) -> String {
  match e {
    Stop(Refused(error~, ..)) => error
    e => host_failure(e)
  }
}

///|
/// One host of a listed project, as the service holds it.
priv struct Held {
  mut lap : Lap
  mut task : @async.Task[Unit]?
}

///|
/// Where an endpoint the service holds stands.
priv enum Lap {
  Starting
  Up
  /// It ended or did not start, and why: it is started again once its wait
  /// is over.
  Down(String)
}

///|
/// One listed project, as the service holds it.
priv struct Kept {
  mut entry : @live.Listed
  /// Its hosts' endpoints, by each host's code.
  held : Map[String, Held]
  mut unread : String?
  /// What its condition's file says.
  mut said : @live.Condition?
}

///|
/// The service while it runs.
priv struct Keeper {
  place : @live.Place
  tool : String
  group : @async.TaskGroup
  starting : @semaphore.Semaphore
  kept : Map[String, Kept]
}

///|
/// `service run`: keeps an endpoint of this tide-xcode (`tool`) up for each
/// host of each listed project, until a signal ends it and them. Once the
/// program it was started by is another version's, that one's service takes
/// this process over, its endpoints still serving until the new one's do. A
/// second waits for the first to end.
async fn keep_live(tool~ : String) -> @core.Answer {
  let place = placed()
  let exe = program()
  @fs.mkdir(place.root, permission=0o700, recursive=true, allow_existing=true)
  let lock = @fs.open(
    place.service(),
    mode=ReadOnly,
    create_mode=OpenOrCreate,
    permission=0o600,
  )
  defer lock.close()
  lock.lock(Exclusive)
  let own : Json = { "pid": ToJson::to_json(getpid()), "provider": tool }
  // In place: a rename would leave the lock on the file it replaced.
  @fs.write_text(place.service(), own.stringify(), create_mode=CreateOrTruncate)
  say("service: \{tool} keeps \{place.root}, pid \{getpid()}")
  @async.with_task_group(group => {
    let keeper = Keeper::{
      place,
      tool,
      group,
      starting: @semaphore.Semaphore(starting_most),
      kept: {},
    }
    let mut installed = identity(exe)
    for ;; {
      let now = identity(exe)
      // One that cannot say its version yet is asked again at the next tick.
      if now is Some(_) && now != installed && version_at(exe) is Some(version) {
        if version != version_of(tool) {
          say("service: \{exe} is \{version} now, and takes over from \{tool}")
          become(@utf8.encode("\{exe}\u{0}"))
          say("service: \{exe} did not start; \{tool} runs on")
        }
        installed = now
      }
      keeper.reconcile() catch {
        e => say("service: \{refusal_of(e)}")
      }
      @async.sleep(tick_ms)
    }
  })
  // Not reached: a signal ends the loop by cancelling it.
  Stopped(url="", requests=0)
}

///|
/// `exe service run` in this process's place, `exe` ended by a NUL: returns
/// only when it did not start.
#borrow(exe)
extern "c" fn become(exe : Bytes) -> Unit = "tide_xcode_become"

///|
/// The program this process was started by, as an absolute path its upgrades
/// keep: a bare name found on PATH, its links not followed.
async fn program() -> String {
  let name = @env.args()[0]
  if name.has_prefix("/") {
    return name
  }
  if name.contains("/") {
    return "\{@env.current_dir().unwrap_or(".")}/\{name}"
  }
  for dir in @env.get_env_vars().get("PATH").unwrap_or("").split(":") {
    if dir != "" && @fs.exists("\{dir}/\{name}") {
      return "\{dir}/\{name}"
    }
  }
  name
}

///|
/// What tells the program at `exe` from the one installed there before: the
/// file its links lead to and when that was written; none while it is away.
async fn identity(exe : String) -> String? {
  try {
    let file = @fs.realpath(exe)
    let written = @fs.mtime(file)
    Some("\{file} \{written.msec()}")
  } catch {
    _ => None
  }
}

///|
/// The version the program at `exe` says it is; none when it does not say.
async fn version_at(exe : String) -> String? {
  let ran = @process.run(
    exe,
    ["--version"],
    stdin=Empty,
    stdout=Collect,
    stderr=Discard,
    accepted_exit_code=_ => true,
  ) catch {
    _ => return None
  }
  let said = ran.stdout_text().trim() catch { _ => "" }
  guard ran.exit_code == 0 &&
    said.strip_prefix("\{@core.binary} ") is Some(version) else {
    return None
  }
  Some(version.to_owned())
}

///|
/// Brings what it holds to the list: a project put on it is started, one
/// taken off ended, and one asked for again has its failed hosts tried at
/// once. One whose directory is gone is ended, and started when it is back.
async fn Keeper::reconcile(self : Keeper) -> Unit {
  let entries = listed(self.place)
  for project, kept in self.kept.copy() {
    if !entries.iter().any(e => e.project == project) {
      kept.end()
      self.kept.remove(project)
      @fs.remove(self.place.condition(project), allow_missing=true)
    }
  }
  for entry in entries {
    let kept = match self.kept.get(entry.project) {
      Some(kept) => kept
      None => {
        let kept = Kept::{ entry, held: {}, unread: None, said: None, }
        self.kept[entry.project] = kept
        self.state(kept, { asked: 0, unread: None, down: [], })
        kept
      }
    }
    if !@fs.exists(entry.project) {
      kept.end()
      continue
    }
    if kept.held.is_empty() || entry.asked != kept.entry.asked {
      self.start(kept, entry.project)
    }
    kept.entry = entry
    if kept.held.values().all(h => !(h.lap is Starting)) {
      let down = []
      for host, held in kept.held {
        if held.lap is Down(why) {
          down.push(@live.Down::{ host, why, })
        }
      }
      self.state(kept, {
        asked: entry.asked,
        unread: kept.unread,
        down: FixedArray::from_array(down),
      })
    }
  }
}

///|
/// Writes `condition` as `kept`'s, unless its file says so already.
async fn Keeper::state(
  self : Keeper,
  kept : Kept,
  condition : @live.Condition,
) -> Unit {
  if kept.said != Some(condition) {
    put_whole(
      self.place.condition(kept.entry.project),
      ToJson::to_json(condition).stringify(),
    )
    kept.said = Some(condition)
  }
}

///|
/// Holds an endpoint for each host `project`'s manifest needs now: one that
/// waits to be started again is started at once, one that runs stays.
async fn Keeper::start(self : Keeper, kept : Kept, project : String) -> Unit {
  let m = see(project).manifest catch {
      e => {
        kept.unread = Some(refusal_of(e))
        return
      }
    }
  kept.unread = None
  let hosts = Map::from_array(m.hosts().map(h => (@help.Table::code(h), h)))
  for code, held in kept.held.copy() {
    if !hosts.contains(code) || held.lap is Down(_) {
      held.end()
      kept.held.remove(code)
    }
  }
  for code, host in hosts {
    if !kept.held.contains(code) {
      let held = Held::{ lap: Starting, task: None, }
      held.task = Some(
        self.group.spawn(allow_failure=true, () => {
          self.hold(held, project, m, host)
        }),
      )
      kept.held[code] = held
    }
  }
}

///|
/// Ends every endpoint held for it.
async fn Kept::end(self : Kept) -> Unit {
  for held in self.held.values() {
    held.end()
  }
  self.held.clear()
}

///|
/// Ends its endpoint, and waits until it is gone.
async fn Held::end(self : Held) -> Unit {
  if self.task is Some(task) {
    task.cancel()
    task.wait() catch {
      _ => ()
    }
  }
}

///|
/// Keeps `held`'s endpoint up for `project` on `host`, until cancelled: each
/// that ends is started again after a wait that grows while it keeps failing.
async fn Keeper::hold(
  self : Keeper,
  held : Held,
  project : String,
  m : @project.Manifest,
  host : @design.Platform,
) -> Unit {
  let mut wait = 0
  for ;; {
    held.lap = Starting
    let mut since = None
    let why = try {
      @async.with_task_group(group => {
        self.starting.acquire()
        let (child, _) = {
          defer self.starting.release()
          start_endpoint(
            group,
            project,
            m,
            host,
            log=self.place.log(project, host.name()),
          )
        }
        since = Some(@async.now())
        // Only now that this one serves do the others end: another
        // version's, one a person started, or an ended service's.
        let others = running(of=r => {
          is_live(r, project, self.tool, host~) && r.it.pid != child.pid
        })
        for r in others {
          stop(r.it) catch {
            e => say("service: \{refusal_of(e)}")
          }
        }
        held.lap = Up
        let code = child.wait()
        raise HostFailed("its endpoint ended, exit \{code}")
      })
      ""
    } catch {
      e => refusal_of(e)
    }
    if since is Some(at) && @async.now() - at >= @live.steady_ms {
      wait = 0
    }
    wait = @live.next_wait(wait)
    held.lap = Down(why)
    say(
      "service: \{project} on the \{host.name()} host: \{why}; again in \{wait / 1000} s",
    )
    @async.sleep(wait)
  }
}
