///|
/// What `tide-xcode webdriver` serves: the port on 127.0.0.1 (0 takes a
/// free one), the host program and the prototype it loads, how long an
/// unused session lives, and the provider's name.
pub(all) struct WebdriverOptions {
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
}

///|
/// One client's session: its scene in the host, the generation and frame it
/// is at, the controls last read, and its BiDi sockets and subscriptions.
priv struct Scene {
  id : String
  mut prototype : String
  mut scenario : String
  mut variant : @protocol.Variant
  /// The scene's bounds in points, as the host last read them: what a frame
  /// covers.
  mut bounds : @protocol.Rect
  /// The variant's text size and what a frame does not show as the
  /// platform would, as the host last read them: an observation's text
  /// category and limitations.
  mut text_category : String
  mut limitations : Array[String]
  /// The target the session is bound to, for its whole life: only a
  /// runtime that satisfies it serves the session. None for a session
  /// started without one, which satisfies no target.
  target : @protocol.Target?
  /// The runtime that serves the session, for its whole life: one of the
  /// host's that satisfies its target, the host's measured one without.
  runtime : @protocol.Runtime
  mut generation : Int32
  mut frame : Int32
  mut controls : Array[@webdriver.HostControl]
  mut focus : String?
  mut pointer : (Int32, Int32)
  timeouts : Map[String, Json]
  mut used : Int64
  subscriptions : Map[String, Array[String]]
  sockets : Array[@websocket.Conn]
  /// One command of the session at a time, so what it answers is of one
  /// frame.
  lock : @async.Mutex
  /// One event on its sockets at a time.
  sending : @async.Mutex
}

///|
priv struct Provider {
  options : WebdriverOptions
  mut host : Host?
  mut url : String
  scenes : Map[String, Scene]
  /// The prototype's revision: how many builds of different sources it has
  /// shown, from 1.
  mut revision : Int32
  mut digest : String
  mut subscriptions : Int32
  /// Per request: its total milliseconds and the host's.
}

///|
/// Serves the Moonlight profile on 127.0.0.1 until stdin closes: announces
/// `{"serving": url, …}` through `announce` once it listens, and answers what
/// it stopped. The host child is started first and ended last.
pub async fn webdriver(
  options : WebdriverOptions,
  announce : async (Json) -> Unit,
) -> @core.Answer {
  let provider : Provider = {
    options,
    host: None,
    url: "",
    scenes: {},
    revision: 1,
    digest: "",
    subscriptions: 0,
  }
  let mut served = 0
  let mut refused = None
  @async.with_task_group(group => {
    let host = Host::start(
      group,
      options.tide_host,
      options.package_dir,
      options.product,
      options.platform,
      line => provider.unasked(line),
    ) catch {
      e => {
        refused = Some(
          @core.Answer::refuse(
            NoHost,
            "\{options.tide_host} serve did not start: \{host_failure(e)}",
            "build it with `swift build --package-path runtime` and pass its path as `--tide-host`; check `--package` and `--product`, and for the iOS host its signing credentials (`rolesmith env apple-dev-signing -- …`)",
          ),
        )
        return
      }
    }
    provider.host = Some(host)
    provider.digest = host.revision
    // Loopback alone: the endpoint is reached from another machine only
    // through a forward the owner sets up (Rex), never by listening wider.
    let server = @http.Server(
      @socket.Addr::parse("127.0.0.1:\{options.port}"),
      reuse_addr=true,
    ) catch {
      e => {
        refused = Some(
          @core.Answer::refuse(
            ListenFailed,
            "could not listen on 127.0.0.1:\{options.port}: \{e}",
            "pass another `--port`, or 0 for a free one",
          ),
        )
        host.stop()
        return
      }
    }
    provider.url = "http://\{server.local_addr()}"
    announce({
      "serving": Json::string(provider.url),
      "provider": Json::string(options.provider),
      "profile": Json::string(@protocol.profile_version),
      "host": Json::string(options.platform.host().name()),
      "prototypes": Json::array(
        host.catalogs.map(c => Json::string(c.prototype)),
      ),
    })
    group.spawn_bg(no_wait=true, () => {
      server.run_forever(
        (request, conn) => {
          served = served + 1
          provider.serve(request, conn)
        },
        allow_failure=true,
      )
    })
    if options.idle > 0 {
      group.spawn_bg(no_wait=true, () => provider.expire())
    }
    // The provider runs until whoever started it closes its stdin.
    let _ = @stdio.stdin.drop_all() catch { _ => 0L }
    for id in provider.scenes.keys().collect() {
      provider.end(id)
    }
    server.close()
    host.stop()
  })
  match refused {
    Some(answer) => answer
    None => Stopped(url=provider.url, requests=served)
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
fn Provider::host(self : Provider) -> Host {
  self.host.unwrap()
}

///|
/// Answers one HTTP request: a BiDi socket's upgrade, or a Classic command,
/// its value or its error as WebDriver writes them. Each request is one line
/// on stderr: method, path, status, its milliseconds and the host's, never a
/// body.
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
  let (status, value) = try {
    let body = if raw.length() == 0 {
      Json::null()
    } else {
      @json.parse(@utf8.decode_lossy(raw)) catch {
        _ =>
          raise @webdriver.fail(
            InvalidArgument,
            "the body is not JSON",
            UnsupportedFeature,
          )
      }
    }
    let routed = @webdriver.route(verb, request.path)
    let (value, ms) = self.answer(routed, body)
    host_ms = ms
    (200, value)
  } catch {
    @webdriver.WireError(_) as e => (e.status(), e.value())
    e => (500, @webdriver.WireError(UnknownError, "\{e}", None).value())
  }
  let text = Json::object({ "value": value }).stringify()
  conn.send_response(status, if status == 200 { "OK" } else { "Error" }, extra_headers={
    "Content-Type": "application/json; charset=utf-8",
    "Cache-Control": "no-cache",
    "Content-Length": @utf8.encode(text).length().to_string(),
  })
  conn.write(@utf8.encode(text))
  conn.end_response()
  let ms = @async.now() - start
  @stdio.stderr.text.write(
    Json::object({
      "method": Json::string(verb),
      "path": Json::string(request.path),
      "status": Json::number(status.to_double()),
      "ms": Json::number(ms.to_double()),
      "host_ms": Json::number(host_ms),
    }).stringify() +
    "\n",
  ) catch {
    _ => ()
  }
}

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
        {
          "ready": true,
          "message": "ready",
          "moonlight:provider": Json::string(self.options.provider),
          "moonlight:profiles": [Json::string(@protocol.profile_version)],
          "moonlight:runtimes": @json.to_json(
            @webdriver.runtimes(self.host().runtime),
          ),
        },
        0.0,
      )
    NewSession => return self.new_session(body)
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
  let mut host_ms = 0.0
  let ask = async fn(command : Map[String, Json]) -> Json {
    command["session"] = Json::string(id)
    let reply = self.host().ask(command)
    if reply is Object(o) && o.get("ms") is Some(Number(ms, ..)) {
      host_ms = host_ms + ms
    }
    reply
  }
  // The session's frame, or one control of it, at the scale its
  // observation names.
  let shoot = async fn(of : Map[String, Json]) -> String {
    of["command"] = "shot"
    of["scale"] = Json::number(@webdriver.frame_scale.to_double())
    shot(ask(of))
  }
  let frame = async fn() -> String { shoot({}) }
  let element = () => {
    let handle = @webdriver.resolve(
      routed.element.unwrap_or(""),
      session=id,
      generation=scene.generation,
    )
    guard @webdriver.find_nth(scene.controls, handle.semantic_id, handle.nth)
      is Some(index) else {
      raise @webdriver.fail(
        NoSuchElement,
        "\{handle.semantic_id} is no longer shown",
        MissingTarget,
      )
    }
    index
  }
  let value : Json = match routed.command {
    DeleteSession => {
      self.end(id)
      Json::null()
    }
    GetTimeouts => Json::object(scene.timeouts)
    SetTimeouts => {
      if body is Object(o) {
        for key, value in o {
          scene.timeouts[key] = value
        }
      }
      Json::null()
    }
    GetWindowHandle => Json::string("scene-\{id}")
    GetWindowHandles => [Json::string("scene-\{id}")]
    GetActiveElement => {
      guard scene.focus is Some(focus) &&
        @webdriver.find_nth(scene.controls, focus, 0) is Some(index) else {
        raise @webdriver.fail(
          NoSuchElement,
          "no control has focus",
          MissingTarget,
        )
      }
      self.reference(scene, index)
    }
    FindElement => {
      let (strategy, value) = locator(body)
      self.reference(
        scene,
        @webdriver.locate_one(scene.controls, strategy, value),
      )
    }
    FindElements => {
      let (strategy, value) = locator(body)
      Json::array(
        @webdriver.locate(scene.controls, strategy, value).map(i => {
          self.reference(scene, i)
        }),
      )
    }
    IsElementSelected =>
      Json::boolean(scene.controls[element()].has("selected"))
    IsElementEnabled =>
      Json::boolean(!scene.controls[element()].has("disabled"))
    GetElementText => Json::string(scene.controls[element()].text())
    GetElementRect => @json.to_json(scene.controls[element()].rect)
    GetComputedRole => Json::string(scene.controls[element()].role)
    GetComputedLabel => Json::string(scene.controls[element()].label)
    ElementClick => {
      self.input(scene, ask, Click, element(), None)
      Json::null()
    }
    ElementClear => {
      self.input(scene, ask, Clear, element(), None)
      Json::null()
    }
    ElementSendKeys => {
      guard body is Object(o) && o.get("text") is Some(String(text)) else {
        raise @webdriver.fail(
          InvalidArgument,
          "text must be a string",
          UnsupportedFeature,
        )
      }
      self.input(scene, ask, Type, element(), Some(text))
      Json::null()
    }
    PerformActions => {
      for step in @webdriver.steps(body) {
        self.step(scene, ask, step)
      }
      Json::null()
    }
    ReleaseActions => Json::null()
    TakeScreenshot => Json::string(frame())
    Extension(Capture) =>
      @json.to_json(@webdriver.capture(self.state(scene), frame()))
    Pin => {
      let png = frame()
      { "state": @json.to_json(self.state(scene)), "png": Json::string(png) }
    }
    TakeElementScreenshot => {
      let index = element()
      let control = scene.controls[index]
      Json::string(
        shoot({
          "target": Json::string(control.id),
          "index": Json::number(
            @webdriver.nth_of(scene.controls, index).to_double(),
          ),
        }),
      )
    }
    Extension(ListScenarios) => @json.to_json(self.scenarios())
    Extension(GetState) => @json.to_json(self.state(scene))
    Extension(Inspect) => {
      self.look(scene, ask)
      let controls = []
      for i, control in scene.controls {
        controls.push(control.to_wire(self.handle(scene, i)))
      }
      @json.to_json(
        ({ state: self.state(scene), controls, } : @protocol.Inspection),
      )
    }
    Extension(Select) => {
      guard body is Object(o) && o.get("scenario") is Some(String(scenario)) else {
        raise @webdriver.fail(
          InvalidArgument,
          "select takes a scenario",
          UnknownScenario,
        )
      }
      match o.get("target") {
        Some(Null) | None => ()
        Some(t) =>
          if scene.target != Some(@webdriver.target(t)) {
            raise @webdriver.target_switch(scene.target)
          }
      }
      let variant = match o.get("variant") {
        Some(Null) | None => None
        Some(v) =>
          Some(
            (@json.from_json(v) : @protocol.Variant) catch {
              _ =>
                raise @webdriver.fail(
                  InvalidArgument,
                  "not a variant: \{v.stringify()}",
                  UnsupportedFeature,
                )
            },
          )
      }
      self.select(scene, ask, scenario, variant)
      @json.to_json(self.state(scene))
    }
    Extension(Reset) => {
      self.select(scene, ask, scene.scenario, Some(scene.variant))
      @json.to_json(self.state(scene))
    }
    Extension(Reload) => {
      let reply = self.host().ask({ "command": "reload" })
      guard reply is Object(o) && o.get("reload") is Some(report) else {
        raise @webdriver.WireError(
          UnknownError,
          "the host did not reload: \{reply.stringify()}",
          None,
        )
      }
      if report is Object(r) && r.get("error") is Some(String(why)) {
        raise @webdriver.WireError(
          UnknownError,
          "the reload failed: \{why}",
          None,
        )
      }
      self.reloaded(report, held=id)
      @json.to_json(self.state(scene))
    }
    Status | NewSession | Unsupported(_) => Json::null()
  }
  (value, host_ms)
}

///|
fn locator(body : Json) -> (String, String) raise @webdriver.WireError {
  guard body is Object(o) &&
    o.get("using") is Some(String(strategy)) &&
    o.get("value") is Some(String(value)) else {
    raise @webdriver.fail(
      InvalidArgument,
      "a locator is `{\"using\", \"value\"}`",
      UnsupportedFeature,
    )
  }
  (strategy, value)
}

///|
fn shot(reply : Json) -> String raise @webdriver.WireError {
  guard reply is Object(o) && o.get("png") is Some(String(png)) else {
    raise @webdriver.WireError(
      UnknownError,
      "the host drew no frame: \{error_of(reply)}",
      None,
    )
  }
  png
}

///|
fn error_of(reply : Json) -> String {
  if reply is Object(o) && o.get("error") is Some(String(why)) {
    why
  } else {
    reply.stringify()
  }
}

///|
/// New Session: negotiates the profile, opens the scenario asked for (the
/// loaded prototype's first when none is) in its first variant, and answers
/// the session's capabilities. Its id is random: holding it is what lets a
/// client drive the session.
async fn Provider::new_session(self : Provider, body : Json) -> (Json, Double) {
  let caps : Map[String, Json] = Map([])
  if body is Object(o) && o.get("capabilities") is Some(Object(c)) {
    if c.get("alwaysMatch") is Some(Object(always)) {
      for k, v in always {
        caps[k] = v
      }
    }
    if c.get("firstMatch") is Some(Array([Object(first), ..])) {
      for k, v in first {
        caps[k] = v
      }
    }
  }
  let version = @webdriver.negotiate(caps.get(@protocol.capability_profile))
  let target = match caps.get(@protocol.capability_target) {
    Some(Null) | None => None
    Some(t) => Some(@webdriver.target(t))
  }
  let runtime = @webdriver.bind(self.host().runtime, target)
  let scenario = match caps.get(@protocol.capability_scenario) {
    Some(String(s)) => s
    _ => self.first_scenario()
  }
  guard self.catalog_of(scenario) is Some(catalog) else {
    raise @webdriver.WireError(
      SessionNotCreated,
      "no scenario \{scenario}",
      Some({
        reason: UnknownScenario,
        matches: None,
        generation: None,
        supported: None,
        runtimes: None,
      }),
    )
  }
  let (variant_id, variant) = catalog.variants[0]
  let id = random_id()
  let opened = self
    .host()
    .ask({
      "command": "open",
      "session": Json::string(id),
      "scenario": Json::string(scenario),
      "variant": Json::string(variant_id),
    })
  if opened is Object(o) && o.get("error") is Some(String(why)) {
    raise @webdriver.WireError(SessionNotCreated, why, None)
  }
  let scene : Scene = {
    id,
    prototype: catalog.prototype,
    scenario,
    variant,
    bounds: { x: 0, y: 0, width: variant.width, height: variant.height, },
    text_category: "large",
    limitations: [],
    target,
    runtime,
    generation: 1,
    frame: 1,
    controls: [],
    focus: None,
    pointer: (0, 0),
    timeouts: { "script": 30000, "pageLoad": 300000, "implicit": 0 },
    used: @async.now(),
    subscriptions: {},
    sockets: [],
    lock: @async.Mutex(),
    sending: @async.Mutex(),
  }
  self.scenes[id] = scene
  self.look(scene, command => {
    command["session"] = Json::string(id)
    self.host().ask(command)
  })
  let capabilities : Map[String, Json] = Map([
    ("browserName", "moonlight"),
    (@protocol.capability_profile, Json::string(version)),
    (
      @protocol.capability_features,
      Json::array(@protocol.features.iter().map(f => Json::string(f)).collect()),
    ),
    (@protocol.capability_provider, Json::string(self.options.provider)),
    ("moonlight:scenario", Json::string(scenario)),
    (@protocol.capability_runtime, @json.to_json(runtime)),
    ("tide-xcode:idle", Json::number(self.options.idle.to_double())),
  ])
  if target is Some(t) {
    capabilities[@protocol.capability_target] = @json.to_json(t)
  }
  if caps.get("webSocketUrl") is Some(True) {
    capabilities["webSocketUrl"] = Json::string(
      self.url.replace(old="http://", new="ws://") + "/session/\{id}",
    )
  }
  (
    {
      "sessionId": Json::string(id),
      "capabilities": Json::object(capabilities),
    },
    0.0,
  )
}

///|
/// Ends a session: its scene closed in the host, its sockets closed.
async fn Provider::end(self : Provider, id : String) -> Unit {
  guard self.scenes.get(id) is Some(scene) else { return }
  self.scenes.remove(id)
  let _ = self.host().ask({ "command": "close", "session": Json::string(id) })
  for socket in scene.sockets {
    socket.close()
  }
}

///|
/// Ends each session unused for longer than its lifetime, every second.
async fn Provider::expire(self : Provider) -> Unit {
  let limit = self.options.idle.to_int64() * 1000L
  for ;; {
    @async.sleep(1000)
    let now = @async.now()
    for id, scene in self.scenes {
      if now - scene.used > limit {
        self.end(id)
      }
    }
  }
}

///|
/// Reads the session's controls and focus as the host shows them now.
async fn Provider::look(
  self : Provider,
  scene : Scene,
  ask : async (Map[String, Json]) -> Json,
) -> Unit {
  ignore(self)
  take(scene, ask({ "command": "controls" }))
}

///|
/// Takes a host reply's controls and focus as the session's: those it
/// shows, as a person sees them. A control scrolled out of its container, or
/// drawn nowhere, is in no Inspect, Find or hit test until it shows.
fn take(scene : Scene, reply : Json) -> Unit raise {
  guard reply is Object(o) else { return }
  if o.get("controls") is Some(Array(controls)) {
    scene.controls = controls
      .map(c => (@json.from_json(c) : @webdriver.HostControl))
      .filter(c => !c.has("offscreen"))
  }
  if o.get("bounds") is Some(bounds) {
    scene.bounds = @json.from_json(bounds)
  }
  if o.get("textSize") is Some(String(size)) {
    scene.text_category = size
  }
  if o.get("approximations") is Some(limitations) {
    scene.limitations = @json.from_json(limitations)
  }
  if o.get("session") is Some(Object(session)) {
    scene.focus = match session.get("presentation") {
      Some(Object(p)) =>
        match p.get("focus") {
          Some(String(f)) => Some(f)
          _ => None
        }
      _ => None
    }
  }
}

///|
/// One input on the control at `index`: the host runs it through the
/// session's views; a new frame follows, then the action with its outcome.
async fn Provider::input(
  self : Provider,
  scene : Scene,
  ask : async (Map[String, Json]) -> Json,
  kind : @protocol.ActionKind,
  index : Int32,
  text : String?,
) -> Unit {
  let control = scene.controls[index]
  let command : Map[String, Json] = {
    "command": Json::string(
      match kind {
        Type | Key => "type"
        Clear => "clear"
        Click | Press => "press"
        Scroll => "wheel"
      },
    ),
    "target": Json::string(control.id),
    "index": Json::number(@webdriver.nth_of(scene.controls, index).to_double()),
  }
  if text is Some(text) {
    command["text"] = Json::string(text)
  }
  let reply = ask(command)
  if reply is Object(o) && o.get("error") is Some(String(why)) {
    raise match o.get("refusal") {
      Some(String("not-interactable")) =>
        @webdriver.WireError(ElementNotInteractable, why, None)
      Some(String("missing-target")) =>
        @webdriver.fail(NoSuchElement, why, MissingTarget)
      _ => @webdriver.WireError(UnknownError, why, None)
    }
  }
  let changed = match reply {
    Object(o) =>
      match o.get("changed") {
        Some(Array(ids)) =>
          ids.filter_map(i => if i is String(i) { Some(i) } else { None })
        _ => []
      }
    _ => []
  }
  take(scene, reply)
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
  self.publish(
    scene,
    @protocol.event_action,
    @json.to_json(
      (
        {
          state: self.state(scene),
          action,
          outcome: { changed, focus: scene.focus, },
        } : @protocol.ActionRecord),
    ),
  )
}

///|
/// One step of Perform Actions.
async fn Provider::step(
  self : Provider,
  scene : Scene,
  ask : async (Map[String, Json]) -> Json,
  step : @webdriver.Step,
) -> Unit {
  let at = (x : Int32, y : Int32, origin : String?) => {
    match origin {
      None => (x, y)
      Some(handle) => {
        let h = @webdriver.resolve(
          handle,
          session=scene.id,
          generation=scene.generation,
        )
        guard @webdriver.find_nth(scene.controls, h.semantic_id, h.nth)
          is Some(i) else {
          raise @webdriver.fail(
            NoSuchElement,
            "\{h.semantic_id} is no longer shown",
            MissingTarget,
          )
        }
        let r = scene.controls[i].rect
        (r.x + r.width / 2 + x, r.y + r.height / 2 + y)
      }
    }
  }
  match step {
    PointerMove(x~, y~, origin~) => scene.pointer = at(x, y, origin)
    PointerUp => {
      let (x, y) = scene.pointer
      self.input(
        scene,
        ask,
        Press,
        @webdriver.hit_test(scene.controls, x, y),
        None,
      )
    }
    Key(key) => {
      guard scene.focus is Some(focus) &&
        @webdriver.find_nth(scene.controls, focus, 0) is Some(index) else {
        raise @webdriver.WireError(
          ElementNotInteractable,
          "no control has focus",
          None,
        )
      }
      self.input(scene, ask, Key, index, Some(key))
    }
    Scroll(x~, y~, dx~, dy~, origin~) => {
      let (x, y) = at(x, y, origin)
      // A point on no control is no such element, as for a press.
      @webdriver.hit_test(scene.controls, x, y) |> ignore
      let container = @webdriver.scroll_container(scene.controls, x, y)
      let before = scene.controls.map(c => c.rect)
      let reply = ask({
        "command": "wheel",
        "x": Json::number(x.to_double()),
        "y": Json::number(y.to_double()),
        "dx": Json::number(dx.to_double()),
        "dy": Json::number(dy.to_double()),
      })
      if reply is Object(o) && o.get("error") is Some(String(why)) {
        raise @webdriver.fail(ElementNotInteractable, why, NotScrollable)
      }
      take(scene, reply)
      // The container changed when anything in it moved.
      let moved = scene.controls.map(c => c.rect) != before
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
/// Select, and Reset: shows `scenario` from its start in `variant` (the
/// current one, or the prototype's first when the prototype changes). A new
/// generation starts: earlier handles are stale.
async fn Provider::select(
  self : Provider,
  scene : Scene,
  ask : async (Map[String, Json]) -> Json,
  scenario : String,
  variant : @protocol.Variant?,
) -> Unit {
  guard self.catalog_of(scenario) is Some(catalog) else {
    raise @webdriver.fail(
      InvalidArgument,
      "no scenario \{scenario}",
      UnknownScenario,
    )
  }
  let offered = catalog.variants
  let wanted = match variant {
    Some(v) => v
    None =>
      if catalog.prototype == scene.prototype {
        scene.variant
      } else {
        offered[0].1
      }
  }
  guard offered.search_by(o => o.1 == wanted) is Some(found) else {
    raise @webdriver.fail(
      InvalidArgument,
      "\{scenario} is offered in no variant \{@json.to_json(wanted).stringify()}",
      UnsupportedFeature,
    )
  }
  let (variant_id, variant) = offered[found]
  let check = (reply : Json) => {
    if reply is Object(o) && o.get("error") is Some(String(why)) {
      raise @webdriver.WireError(UnknownError, why, None)
    }
  }
  if catalog.prototype == scene.prototype {
    check(ask({ "command": "scenario", "scenario": Json::string(scenario) }))
    check(ask({ "command": "variant", "variant": Json::string(variant_id) }))
    check(ask({ "command": "focus" }))
  } else {
    check(ask({ "command": "close" }))
    check(
      ask({
        "command": "open",
        "scenario": Json::string(scenario),
        "variant": Json::string(variant_id),
      }),
    )
    scene.prototype = catalog.prototype
  }
  scene.scenario = scenario
  scene.variant = variant
  scene.generation = scene.generation + 1
  self.look(scene, ask)
  self.framed(scene)
}

///|
/// A reload the host did, asked or on a saved source: every session starts a
/// new generation, reads its controls again and is told. `held` names the
/// session whose command is running, whose lock is already held.
async fn Provider::reloaded(
  self : Provider,
  report : Json,
  held? : String,
) -> Unit {
  if report is Object(r) {
    if r.get("error") is Some(_) {
      return
    }
    // A build of other sources is the prototype's next revision.
    if r.get("revision") is Some(String(digest)) && digest != self.digest {
      self.revision = self.revision + 1
      self.digest = digest
    }
  }
  for id, scene in self.scenes {
    let mine = held is Some(h) && h == id
    if !mine {
      scene.lock.acquire()
    }
    let previous = scene.generation
    scene.generation = previous + 1
    self.look(scene, command => {
      command["session"] = Json::string(id)
      self.host().ask(command)
    }) catch {
      _ => ()
    }
    self.framed(scene)
    self.publish(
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
async fn Provider::unasked(self : Provider, line : Json) -> Unit {
  if line is Object(o) && o.get("reload") is Some(report) {
    self.reloaded(report) catch {
      _ => ()
    }
  }
}

///|
/// The session's next frame, announced to its subscribers.
async fn Provider::framed(self : Provider, scene : Scene) -> Unit {
  scene.frame = scene.frame + 1
  self.publish(scene, @protocol.event_frame, @json.to_json(self.state(scene)))
}

///|
/// Sends `method` to each socket of the session subscribed to it or to its
/// module.
async fn Provider::publish(
  self : Provider,
  scene : Scene,
  event : String,
  params : Json,
) -> Unit {
  ignore(self)
  let module_ = match event.rev_find(".") {
    Some(at) => event.clamped_view(end=at).to_owned()
    None => event
  }
  let wanted = scene.subscriptions
    .values()
    .any(events => events.contains(event) || events.contains(module_))
  if !wanted {
    return
  }
  let text = Json::object({
    "type": "event",
    "method": Json::string(event),
    "params": params,
  }).stringify()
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
    let parsed = Some(@json.parse(text)) catch { _ => None }
    let reply = match parsed {
      Some(Object(m)) => {
        let id = m.get("id").unwrap_or(Json::null())
        try {
          let result = self.bidi(scene, m.get("method"), m.get("params"))
          Json::object({ "type": "success", "id": id, "result": result })
        } catch {
          @webdriver.WireError(code, why, _) =>
            Json::object({
              "type": "error",
              "id": id,
              "error": Json::string(code.wire()),
              "message": Json::string(why),
            })
        }
      }
      _ =>
        Json::object({
          "type": "error",
          "id": Json::null(),
          "error": "invalid argument",
          "message": "not JSON",
        })
    }
    scene.sending.acquire()
    ws.send_text(reply.stringify()) catch {
      _ => ()
    }
    scene.sending.release()
  }
}

///|
/// A BiDi command of the session: `session.status`, `subscribe` and
/// `unsubscribe` to the profile's events; any other is `unknown command`.
fn Provider::bidi(
  self : Provider,
  scene : Scene,
  command : Json?,
  params : Json?,
) -> Json raise @webdriver.WireError {
  let params = match params {
    Some(Object(p)) => p
    _ => {}
  }
  let names = (key : String) => {
    match params.get(key) {
      Some(Array(items)) =>
        items.filter_map(i => if i is String(s) { Some(s) } else { None })
      _ => []
    }
  }
  match command {
    Some(String("session.status")) => { "ready": true, "message": "ready" }
    Some(String("session.subscribe")) => {
      let events = names("events")
      if events.is_empty() ||
        params.contains("contexts") ||
        params.contains("userContexts") {
        raise @webdriver.WireError(
          InvalidArgument,
          "events are required; this profile has no browsing contexts",
          None,
        )
      }
      let known = [
        @protocol.event_frame, @protocol.event_reloaded, @protocol.event_action,
      ]
      for name in events {
        if !known.contains(name) &&
          !known.iter().any(k => k.has_prefix(name + ".")) {
          raise @webdriver.WireError(
            InvalidArgument,
            "no event \{name} in the profile",
            None,
          )
        }
      }
      self.subscriptions = self.subscriptions + 1
      let subscription = "sub-\{self.subscriptions}"
      scene.subscriptions[subscription] = events
      { "subscription": Json::string(subscription) }
    }
    Some(String("session.unsubscribe")) => {
      let ids = names("subscriptions")
      if !ids.is_empty() {
        for s in ids {
          if !scene.subscriptions.contains(s) {
            raise @webdriver.WireError(
              InvalidArgument,
              "no subscription \{s}",
              None,
            )
          }
        }
        for s in ids {
          scene.subscriptions.remove(s)
        }
        return {}
      }
      let events = names("events")
      let holding = scene.subscriptions
        .iter()
        .filter(e => events.iter().any(n => e.1.contains(n)))
        .collect()
      if events.is_empty() || holding.is_empty() {
        raise @webdriver.WireError(
          InvalidArgument,
          "not subscribed to those events",
          None,
        )
      }
      for entry in holding {
        let left = entry.1.filter(n => !events.contains(n))
        if left.is_empty() {
          scene.subscriptions.remove(entry.0)
        } else {
          scene.subscriptions[entry.0] = left
        }
      }
      {}
    }
    Some(String(other)) =>
      raise @webdriver.WireError(
        UnknownCommand,
        "\{other} is outside the Moonlight profile",
        None,
      )
    _ =>
      raise @webdriver.WireError(
        InvalidArgument,
        "a command names its method",
        None,
      )
  }
}

///|
/// The session's identity now: provider, session, scenario, variant,
/// generation, revision and frame, and the observation of its frame: the
/// target it is bound to, the runtime that draws it, and the text size,
/// bounds, scale and limitations it is drawn with.
fn Provider::state(self : Provider, scene : Scene) -> @protocol.SceneState {
  {
    provider: self.options.provider,
    session: scene.id,
    scenario: scene.scenario,
    variant: scene.variant,
    generation: scene.generation,
    revision: self.revision,
    frame: scene.frame,
    observation: Some({
      target: scene.target,
      runtime: scene.runtime,
      text_category: scene.text_category,
      bounds: scene.bounds,
      scale: @webdriver.frame_scale.to_double(),
      limitations: scene.limitations,
    }),
  }
}

///|
fn Provider::handle(self : Provider, scene : Scene, index : Int32) -> String {
  ignore(self)
  let handle : @webdriver.Handle = {
    session: scene.id,
    generation: scene.generation,
    nth: @webdriver.nth_of(scene.controls, index),
    semantic_id: scene.controls[index].id,
  }
  handle.to_string()
}

///|
fn Provider::reference(self : Provider, scene : Scene, index : Int32) -> Json {
  @webdriver.reference(self.handle(scene, index))
}

///|
/// Every scenario of every prototype the host shows, each in its variants.
fn Provider::scenarios(self : Provider) -> @protocol.ScenarioList {
  let scenarios = []
  for catalog in self.host().catalogs {
    let variants = catalog.variants.map(v => v.1)
    for scenario in catalog.scenarios {
      scenarios.push(
        ({ id: scenario.0, title: scenario.1, variants, } : @protocol.Scenario),
      )
    }
  }
  { scenarios, }
}

///|
fn Provider::catalog_of(self : Provider, scenario : String) -> Catalog? {
  self.host().catalogs
  .search_by(c => c.scenarios.iter().any(s => s.0 == scenario))
  .map(i => self.host().catalogs[i])
}

///|
fn Provider::first_scenario(self : Provider) -> String {
  match self.host().catalogs {
    [{ scenarios: [(id, _), ..], .. }, ..] => id
    _ => ""
  }
}

///|
/// 128 random bits from the system, as hex: a session id no one guesses.
async fn random_id() -> String {
  let file = @fs.open("/dev/urandom", mode=ReadOnly)
  defer file.close()
  let bytes = file.read_exactly(16)
  let hex = StringBuilder()
  for b in bytes {
    let n = b.to_int()
    hex.write_char("0123456789abcdef"[n / 16].to_int().unsafe_to_char())
    hex.write_char("0123456789abcdef"[n % 16].to_int().unsafe_to_char())
  }
  hex.to_string()
}
