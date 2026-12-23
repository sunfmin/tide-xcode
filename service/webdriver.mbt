// `tide-xcode webdriver` served (docs/adr/0011-webdriver-endpoint.md): the
// loopback HTTP server, each session's BiDi sockets and the host child.
// What a request means, what a session answers and which host command it
// takes is the pure package's (@webdriver); this file asks and sends.

///|
/// The process that started this one; 1 once that has ended.
extern "c" fn getppid() -> Int32 = "tide_xcode_parent"

///|
/// What `tide-xcode webdriver` serves: the port on 127.0.0.1 (0 takes a
/// free one), the host program and the prototype it loads, how long an
/// unused session lives, and the provider's name.
priv struct WebdriverOptions {
  port : Int32
  tide_host : String
  package_dir : String?
  product : String?
  /// Seconds a session lives without a command; 0 keeps it until deleted.
  idle : Int32
  provider : String
  /// The platform whose host serves every session: the iOS host for iOS
  /// and iPadOS, the macOS host for macOS (ADR 0016).
  platform : @design.Platform
  /// The pool its iOS host takes its identifier from.
  pool : @design.Pool
  /// The process that started it, whose end ends it; 0 for its stdin's.
  parent : Int32
}

///|
/// One client's session as served: its pure state, when it was last used,
/// and its BiDi sockets.
priv struct Scene {
  session : @webdriver.Session
  mut used : Int64
  sockets : Array[@websocket.Conn]
  /// One command of the session at a time, so what it answers is of one
  /// frame.
  lock : @async.Mutex
  /// One event on its sockets at a time.
  sending : @async.Mutex
}

///|
/// The endpoint as served. Its host runs only while a session needs it
/// (ADR 0033): started by the first New Session, ended once none has been
/// left for the grace.
priv struct Provider {
  options : WebdriverOptions
  /// The variants its project is shown in, in place of its prototype's.
  own : Array[@hostwire.Variant]?
  /// The platforms its project declares, which alone it serves; none for a
  /// package that is no project.
  declared : Array[@design.Platform]?
  /// What a host it starts runs in.
  group : @async.TaskGroup
  mut host : Host?
  /// Held while the host starts or ends.
  hosting : @async.Mutex
  /// The New Sessions being answered, which need the host before their
  /// session is in `scenes`.
  mut opening : Int32
  /// When a session last ended, or a New Session was last answered.
  mut left : Int64
  mut url : String
  scenes : Map[String, Scene]
  /// The prototype's revision: how many builds of different sources it has
  /// shown, from 1.
  revision : @webdriver.Revision
  /// The runtime the host draws on: as its build names it, then as each host
  /// started measured it.
  mut runtime : @protocol.Runtime
  /// The app every session shows (`moonlight:app`); none while only a
  /// prototype no host has loaded yet can name it.
  mut app : @protocol.App?
  subscriptions : Ref[Int32]
}

///|
/// The endpoint of `options` before it listens, no host running: its host
/// will draw on `runtime`, and its sessions show `app`, when known.
fn Provider::new(
  options : WebdriverOptions,
  own : Array[@hostwire.Variant]?,
  declared : Array[@design.Platform]?,
  group : @async.TaskGroup,
  runtime : @protocol.Runtime,
  app : @protocol.App?,
) -> Provider {
  {
    options,
    own,
    declared,
    group,
    host: None,
    hosting: @async.Mutex(),
    opening: 0,
    left: @async.now(),
    url: "",
    scenes: {},
    revision: @webdriver.Revision::new(),
    runtime,
    app,
    subscriptions: Ref(0),
  }
}

///|
/// Serves the Moonlight profile on 127.0.0.1 until stdin closes, or its
/// `parent` ends: announces
/// `{"serving": url, …}` through `announce` once it listens, and answers what
/// it stopped. What its host runs is built first; the host itself starts with
/// the first session.
async fn webdriver(
  options : WebdriverOptions,
  announce : async (Json) -> Unit,
) -> @core.Answer {
  let own = match options.package_dir {
    Some(dir) => own_variants(dir, options.platform)
    None => None
  }
  let declared = match options.package_dir {
    Some(dir) if @fs.exists(at(dir, @project.manifest_path)) =>
      Some(Array::from_fixed_array(see(dir).manifest.platforms))
    _ => None
  }
  let (runtime, prototypes) = built_host(options) catch {
    e =>
      return @core.Answer::refuse(
        NoHost,
        "the host did not build: \{host_failure(e)}",
        "check `--package` and `--product`, and for the iOS host its signing credentials (`rolesmith env apple-dev-signing -- …`); without `--tide-host`, tide-xcode builds the host itself (ADR 0019)",
      )
  }
  let app = shown_app(options.package_dir, prototypes.get(0))
  let mut served = 0
  let mut answer = None
  @async.with_task_group(group => {
    let provider = Provider::new(options, own, declared, group, runtime, app)
    // Loopback alone: the endpoint is reached from another machine only
    // through a forward the owner sets up (Rex), never by listening wider.
    let server = @http.Server(
      @socket.Addr::parse("127.0.0.1:\{options.port}"),
      reuse_addr=true,
    ) catch {
      e => {
        answer = Some(
          @core.Answer::refuse(
            ListenFailed,
            "could not listen on 127.0.0.1:\{options.port}: \{e}",
            "pass another `--port`, or 0 for a free one",
          ),
        )
        return
      }
    }
    provider.url = "http://\{server.local_addr()}"
    let serving = group.spawn(no_wait=true, () => {
      server.run_forever(
        (request, conn) => {
          served = served + 1
          provider.serve(request, conn)
        },
        allow_failure=true,
      )
    })
    group.spawn_bg(no_wait=true, () => provider.tend())
    // It is registered once it listens, so whoever reads its line or its
    // file can connect, and until whoever started it closes its stdin.
    provider.registered(() => {
      announce(
        @webdriver.serving(
          provider.url,
          provider=options.provider,
          host=options.platform.host().name(),
          prototypes~,
        ),
      )
      if options.parent == 0 {
        let _ = @stdio.stdin.drop_all() catch { _ => 0L }
      } else {
        while getppid() == options.parent {
          @async.sleep(500)
        }
      }
    })
    for id in provider.scenes.keys().collect() {
      provider.end(id)
    }
    server.close()
    // A New Session still starting the host gives up, and none follows it.
    serving.cancel()
    provider.rest()
    answer = Some(Stopped(url=provider.url, requests=served))
  })
  answer.unwrap()
}

///|
/// The variants the project at `dir` is captured in on `platform`'s host,
/// which its sessions show in place of its prototype's; none for a package
/// that is no project, or one that declares no platform of that host.
async fn own_variants(
  dir : String,
  platform : @design.Platform,
) -> Array[@hostwire.Variant]? {
  guard @fs.exists(at(dir, @project.manifest_path)) else { return None }
  let mine = matrix(dir, see(dir).manifest)
    .filter(v => v.0.platform.host() == platform.host())
    .map(v => v.1)
  if mine.is_empty() {
    None
  } else {
    Some(mine)
  }
}

///|
fn host_failure(e : Error) -> String {
  match e {
    HostFailed(why) => why
    e => "\{e}"
  }
}

///|
/// The host a session is shown by: none runs once the session has ended,
/// which a command that outlasted it finds.
fn Provider::host(self : Provider) -> Host raise @webdriver.WireError {
  guard self.host is Some(host) else {
    raise @webdriver.WireError(
      InvalidSessionId,
      "the session has ended, and its host",
      None,
    )
  }
  host
}

///|
/// The host, started now unless one runs: those who ask meanwhile wait for
/// it. One that does not start is `session not created`, saying why, as the
/// iOS host's refusal names who holds its identifiers.
async fn Provider::hosted(self : Provider) -> Host {
  self.hosting.acquire()
  defer self.hosting.release()
  if self.host is Some(host) && !host.ended {
    return host
  }
  let host = Host::start(self.group, self.options, self.own, line => {
    self.unasked(line)
  }) catch {
    e => raise @webdriver.WireError(SessionNotCreated, host_failure(e), None)
  }
  self.revision.built(host.revision)
  self.runtime = host.runtime
  if self.app is None {
    self.app = shown_app(
      self.options.package_dir,
      host.catalogs.get(0).map(c => c.prototype),
    )
  }
  self.host = Some(host)
  host
}

///|
/// Whether no session is open, nor being opened.
fn Provider::unused(self : Provider) -> Bool {
  self.scenes.is_empty() && self.opening == 0
}

///|
/// Ends the host, unless none runs or a session needs it, and waits until it
/// is gone: a New Session meanwhile starts the next.
async fn Provider::rest(self : Provider) -> Unit {
  self.hosting.acquire()
  defer self.hosting.release()
  if self.host is Some(host) && self.unused() {
    host.stop()
    self.host = None
  }
}

///|
/// Answers one HTTP request: a BiDi socket's upgrade, or a Classic command,
/// its value or its error as WebDriver writes them, and its line on stderr.
async fn Provider::serve(
  self : Provider,
  request : @http.RequestHeader,
  conn : @http.ServerConnection,
) -> Unit {
  let start = @async.now()
  let verb = request.meth.to_string()
  if request.headers.get("upgrade") is Some(_) {
    return self.socket(request, conn)
  }
  let raw = conn.read_all() catch { _ => b"" }
  let mut host_ms = 0.0
  let answered = try {
    let body = @webdriver.body(@utf8.decode_lossy(raw))
    let (value, ms) = self.answer(@webdriver.route(verb, request.path), body)
    host_ms = ms
    Ok(value)
  } catch {
    e => Err(e)
  }
  let (status, text) = @webdriver.response(answered)
  conn.send_response(status, if status == 200 { "OK" } else { "Error" }, extra_headers={
    "Content-Type": "application/json; charset=utf-8",
    "Cache-Control": "no-cache",
    "Content-Length": @utf8.encode(text).length().to_string(),
  })
  conn.write(@utf8.encode(text))
  conn.end_response()
  let line = @webdriver.logged(
    verb,
    request.path,
    status,
    ms=@async.now() - start,
    host_ms~,
  )
  @stdio.stderr.text.write(line + "\n") catch {
    _ => ()
  }
}

///|
/// What a session's command is asked of the host with: the command, the
/// session given by whoever holds it.
type Ask = async (@hostwire.Command) -> Result[
  @hostwire.Reply,
  @hostwire.HostFault,
]

///|
/// The value of a routed command, and the host's milliseconds in it.
async fn Provider::answer(
  self : Provider,
  routed : @webdriver.Routed,
  body : Json,
) -> (Json, Double) {
  match routed.command {
    Status =>
      return (
        @webdriver.status(
          self.options.provider,
          self.runtime,
          declared?=self.declared,
        ),
        0.0,
      )
    NewSession => return (self.new_session(body), 0.0)
    Unsupported(name) =>
      raise @webdriver.fail(
        UnsupportedOperation,
        "\{name} is outside the Moonlight profile",
        UnsupportedFeature,
      )
    _ => ()
  }
  let id = routed.session.unwrap_or("")
  guard self.scenes.get(id) is Some(scene) else {
    raise @webdriver.WireError(InvalidSessionId, "no session \{id}", None)
  }
  scene.lock.acquire()
  defer scene.lock.release()
  guard self.scenes.contains(id) else {
    raise @webdriver.WireError(InvalidSessionId, "no session \{id}", None)
  }
  scene.used = @async.now()
  let session = scene.session
  if session.read(routed.command, routed.element, body) is Some(value) {
    return (value, 0.0)
  }
  let mut host_ms = 0.0
  let ask = async fn(command : @hostwire.Command) {
    let answer = self.host().ask(command, session=id)
    if answer is Ok(reply) {
      host_ms = host_ms + reply.ms
    }
    answer
  }
  // The session's frame, or one control of it, at the scale its
  // observation names.
  let shoot = async fn(target : String?, index : Int32?) -> String {
    @webdriver.shot(
      ask(Shot(target~, index~, scale=Some(@webdriver.frame_scale))),
    )
  }
  let frame = async fn() -> String { shoot(None, None) }
  let element = () => session.element(routed.element.unwrap_or(""))
  let value : Json = match routed.command {
    DeleteSession => {
      self.end(id)
      Json::null()
    }
    ElementClick => {
      self.input(scene, ask, Click, element(), None)
      Json::null()
    }
    ElementClear => {
      self.input(scene, ask, Clear, element(), None)
      Json::null()
    }
    ElementSendKeys => {
      let text = @webdriver.keys(body)
      self.input(scene, ask, Type, element(), Some(text))
      Json::null()
    }
    PerformActions => {
      for step in @webdriver.steps(body) {
        self.step(scene, ask, step)
      }
      Json::null()
    }
    TakeScreenshot => Json::string(frame())
    Extension(Capture) =>
      @json.to_json(@webdriver.capture(self.state(scene), frame()))
    Pin => {
      let png = frame()
      { "state": @json.to_json(self.state(scene)), "png": Json::string(png) }
    }
    TakeElementScreenshot => {
      let index = element()
      Json::string(
        shoot(
          Some(session.controls[index].id),
          Some(@webdriver.nth_of(session.controls, index)),
        ),
      )
    }
    Extension(ListScenarios) =>
      @webdriver.scenarios(self.host().catalogs, target=session.target)
    Extension(GetState) => @json.to_json(self.state(scene))
    Extension(Inspect) => {
      look(scene, ask)
      @json.to_json(session.inspection(self.state(scene)))
    }
    Extension(Select) | Extension(Reset) => {
      let (scenario, variant) = if routed.command is Extension(Select) {
        session.selection(body)
      } else {
        (session.scenario, None)
      }
      self.select(scene, ask, scenario, variant)
      @json.to_json(self.state(scene))
    }
    Fold => {
      let (command, shown) = session.fold(self.host().catalogs, body)
      @webdriver.answered(ask(command)) |> ignore
      session.folded(shown)
      look(scene, ask)
      self.framed(scene)
      @json.to_json(self.state(scene))
    }
    Extension(Reload) => {
      let reply = @webdriver.answered(self.host().ask(Reload))
      guard reply.reload is Some(report) else {
        raise @webdriver.WireError(
          UnknownError,
          "the host did not reload: \{ToJson::to_json(reply).stringify()}",
          None,
        )
      }
      if report.error is Some(why) {
        raise @webdriver.WireError(
          UnknownError,
          "the reload failed: \{why}",
          None,
        )
      }
      self.reloaded(report, held=id)
      @json.to_json(self.state(scene))
    }
    _ => Json::null()
  }
  (session.named(value), host_ms)
}

///|
/// New Session: the session `@webdriver.Session::new` makes, its scene
/// opened in the host, which it starts when none runs. Its id is random:
/// holding it is what lets a client drive the session.
async fn Provider::new_session(self : Provider, body : Json) -> Json {
  // What no host here would serve is refused before one starts.
  @webdriver.requested(body, self.runtime, declared?=self.declared) |> ignore
  self.opening = self.opening + 1
  defer {
    self.opening = self.opening - 1
    self.left = @async.now()
  }
  let host = self.hosted()
  let asked = @webdriver.requested(body, host.runtime, declared?=self.declared)
  let id = random_id()
  let (session, open) = @webdriver.Session::new(id, asked, host.catalogs)
  if host.ask(open, session=id) is Err(fault) {
    raise @webdriver.WireError(SessionNotCreated, fault.error, None)
  }
  let scene : Scene = {
    session,
    used: @async.now(),
    sockets: [],
    lock: @async.Mutex(),
    sending: @async.Mutex(),
  }
  self.scenes[id] = scene
  look(scene, command => host.ask(command, session=id))
  session.created(
    asked,
    provider=self.options.provider,
    app=self.app.unwrap(),
    idle=self.options.idle,
    url=self.url,
  )
}

///|
/// Ends a session: its scene closed in the host, if that still answers, and
/// its sockets.
async fn Provider::end(self : Provider, id : String) -> Unit {
  guard self.scenes.get(id) is Some(scene) else { return }
  self.scenes.remove(id)
  self.left = @async.now()
  (self.host().ask(Close, session=id) |> ignore) catch {
    _ => ()
  }
  for socket in scene.sockets {
    socket.close()
  }
}

///|
/// Every `every` ms, ends each session unused for longer than its lifetime (0:
/// none), then the host once no session has needed it for `grace` ms, so a
/// client that ends one and opens the next, as a page loaded again does,
/// finds it running.
async fn Provider::tend(
  self : Provider,
  grace~ : Int64 = 10_000L,
  every~ : Int32 = 1000,
) -> Unit {
  let limit = self.options.idle.to_int64() * 1000L
  for ;; {
    @async.sleep(every)
    for id, scene in self.scenes {
      if limit > 0L && @async.now() - scene.used > limit {
        self.end(id)
      }
    }
    if self.unused() && @async.now() - self.left >= grace {
      self.rest()
    }
  }
}

///|
/// Reads the session's controls and focus as the host shows them now.
async fn look(scene : Scene, ask : Ask) -> Unit {
  scene.session.take(@webdriver.answered(ask(Controls)))
}

///|
/// One input on the control at `index`: the host runs it through the
/// session's views; a new frame follows, then the action with its outcome.
async fn Provider::input(
  self : Provider,
  scene : Scene,
  ask : Ask,
  kind : @protocol.ActionKind,
  index : Int32,
  text : String?,
) -> Unit {
  let session = scene.session
  let control = session.controls[index]
  let reply = match ask(session.input(kind, index, text)) {
    Ok(reply) => reply
    Err(fault) => raise @webdriver.refused(fault)
  }
  let changed = reply.changed.unwrap_or([])
  session.take(reply)
  self.acted(scene, @webdriver.action(kind, control, text), changed)
}

///|
/// Publishes the session's frame after an action, and the action's record:
/// what it did, and the controls it `changed`.
async fn Provider::acted(
  self : Provider,
  scene : Scene,
  action : @protocol.Action,
  changed : Array[String],
) -> Unit {
  self.framed(scene)
  publish(
    scene,
    @protocol.event_action,
    @json.to_json(
      (
        {
          state: self.state(scene),
          action,
          outcome: { changed, focus: scene.session.focus, },
        } : @protocol.ActionRecord),
    ),
  )
}

///|
/// One step of Perform Actions.
async fn Provider::step(
  self : Provider,
  scene : Scene,
  ask : Ask,
  step : @webdriver.Step,
) -> Unit {
  let session = scene.session
  match step {
    PointerMove(x~, y~, origin~) => session.point(x, y, origin)
    PointerUp => {
      let (x, y) = session.pointer
      self.input(
        scene,
        ask,
        Press,
        @webdriver.hit_test(session.controls, x, y),
        None,
      )
    }
    Key(key) => {
      guard session.focused() is Some(index) else {
        raise @webdriver.WireError(
          ElementNotInteractable,
          "no control has focus",
          None,
        )
      }
      self.input(scene, ask, Key, index, Some(key))
    }
    Scroll(x~, y~, dx~, dy~, origin~) => {
      let (x, y) = session.at(x, y, origin)
      // A point on no control is no such element, as for a press.
      @webdriver.hit_test(session.controls, x, y) |> ignore
      let container = @webdriver.scroll_container(session.controls, x, y)
      let before = session.controls.map(c => c.rect)
      let reply = match
        ask(
          Wheel(
            x=x.to_double(),
            y=y.to_double(),
            dx=dx.to_double(),
            dy=dy.to_double(),
          ),
        ) {
        Ok(reply) => reply
        Err(fault) =>
          raise @webdriver.fail(
            ElementNotInteractable,
            fault.error,
            NotScrollable,
          )
      }
      session.take(reply)
      // The container changed when anything in it moved.
      let moved = session.controls.map(c => c.rect) != before
      self.acted(
        scene,
        @webdriver.scroll_action(container, dx, dy),
        if moved {
          container.map(c => [c]).unwrap_or([])
        } else {
          []
        },
      )
    }
  }
}

///|
/// Select, and Reset: shows `scenario` after its steps in `variant`, as
/// `@webdriver.Session::select` plans it. A new generation starts: earlier
/// handles are stale.
async fn Provider::select(
  self : Provider,
  scene : Scene,
  ask : Ask,
  scenario : String,
  variant : @webdriver.Wanted?,
) -> Unit {
  let selected = scene.session.select(self.host().catalogs, scenario, variant)
  for command in selected.commands {
    @webdriver.answered(ask(command)) |> ignore
  }
  scene.session.selected(selected)
  look(scene, ask)
  self.framed(scene)
}

///|
/// A reload the host did, asked or on a saved source: every session starts a
/// new generation, reads its controls again and is told. `held` names the
/// session whose command is running, whose lock is already held.
async fn Provider::reloaded(
  self : Provider,
  report : @hostwire.ReloadReport,
  held? : String,
) -> Unit {
  if report.error is Some(_) {
    return
  }
  // A build of other sources is the prototype's next revision.
  self.revision.built(report.revision)
  for id, scene in self.scenes {
    let mine = held is Some(h) && h == id
    if !mine {
      scene.lock.acquire()
    }
    let previous = scene.session.reloaded()
    look(scene, command => self.host().ask(command, session=id)) catch {
      _ => ()
    }
    self.framed(scene)
    publish(
      scene,
      @protocol.event_reloaded,
      @json.to_json(
        (
          { state: self.state(scene), previous_generation: previous, } :
          @protocol.ReloadEvent),
      ),
    )
    if !mine {
      scene.lock.release()
    }
  }
}

///|
/// A line the host wrote unasked: a reload on a saved source.
async fn Provider::unasked(self : Provider, line : @hostwire.Reply) -> Unit {
  if line.reload is Some(report) {
    self.reloaded(report) catch {
      _ => ()
    }
  }
}

///|
/// The session's next frame, announced to its subscribers.
async fn Provider::framed(self : Provider, scene : Scene) -> Unit {
  scene.session.framed()
  publish(scene, @protocol.event_frame, @json.to_json(self.state(scene)))
}

///|
/// Sends `event` to each socket of the session subscribed to it.
async fn publish(scene : Scene, event : String, params : Json) -> Unit {
  guard scene.session.event(event, params) is Some(text) else { return }
  scene.sending.acquire()
  defer scene.sending.release()
  for socket in scene.sockets {
    socket.send_text(text) catch {
      _ => ()
    }
  }
}

///|
/// A BiDi socket on `/session/<id>`: the session's `session.*` commands and
/// its events, nothing of any other session.
async fn Provider::socket(
  self : Provider,
  request : @http.RequestHeader,
  conn : @http.ServerConnection,
) -> Unit {
  let id = request.path.replace(old="/session/", new="")
  guard request.path.has_prefix("/session/") &&
    self.scenes.get(id) is Some(scene) else {
    conn.send_response(404, "Not Found")
    conn.end_response()
    return
  }
  let ws = @websocket.Conn::from_http_server(request, conn) catch {
    _ => return
  }
  // The connection is the socket's now: no HTTP request follows on it.
  defer conn.close()
  scene.sockets.push(ws)
  defer (if scene.sockets.search_by(s => physical_equal(s, ws)) is Some(i) {
    scene.sockets.remove(i) |> ignore
  })
  for ;; {
    let message = ws.recv() catch { _ => break }
    let text = message.text.read_all() catch { _ => break }
    let reply = scene.session.message(text, self.subscriptions)
    scene.sending.acquire()
    ws.send_text(reply.stringify()) catch {
      _ => ()
    }
    scene.sending.release()
  }
}

///|
/// The session's state, as of the prototype's revision.
fn Provider::state(self : Provider, scene : Scene) -> @protocol.SceneState {
  scene.session.state(
    provider=self.options.provider,
    revision=self.revision.count,
  )
}

///|
/// 128 random bits from the system, as hex: a session id no one guesses.
async fn random_id() -> String {
  let file = @fs.open("/dev/urandom", mode=ReadOnly)
  defer file.close()
  @webdriver.hex(file.read_exactly(16))
}

///|
/// The app the prototype at `package_dir` is (`@webdriver.app`): the name
/// its `tide-xcode.json` gives, when it has one that reads, else the
/// `prototype` the host loads; none while neither is known. With it the Git
/// root and origin of the package, none outside a repository or without a
/// remote.
async fn shown_app(
  package_dir : String?,
  prototype : String?,
) -> @protocol.App? {
  let (named, root) = match package_dir {
    Some(dir) =>
      (
        named(at(dir, @project.manifest_path)),
        git_says(dir, ["rev-parse", "--show-toplevel"]),
      )
    None => (None, "")
  }
  if named is None && prototype is None {
    return None
  }
  Some(
    @webdriver.app(
      named~,
      prototype=prototype.unwrap_or(""),
      dir=package_dir,
      root~,
      remote=if root == "" {
        ""
      } else {
        git_says(root, ["remote", "get-url", "origin"])
      },
    ),
  )
}

///|
/// The project name the manifest at `path` gives; none when it is absent
/// or does not read.
async fn named(path : String) -> String? {
  Some(@project.Manifest::read(@json.parse(@fs.read_text(path))).name) catch {
    _ => None
  }
}

///|
/// What `git -C dir args` prints, trimmed; "" when it fails.
async fn git_says(dir : String, args : Array[String]) -> String {
  @process.run("git", ["-C", dir, ..args], stdout=Collect, stderr=Discard, accepted_exit_code=code => {
    code == 0
  })
  .stdout_text()
  .trim()
  .to_owned() catch {
    _ => ""
  }
}
