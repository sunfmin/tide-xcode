// A session as the endpoint decides it, pure: what a client asked New
// Session for, the scene it drives as the host last showed it, what each
// Classic command answers from that scene, the host command an input or a
// Select is, and the BiDi subscriptions its events go to. The effect package
// (service/webdriver.mbt) asks the host what these name and serves the wire.

///|
/// One prototype the host shows, read once from its catalog: its scenarios,
/// id and title, and the variants it offers.
#derive(Eq, Debug)
pub(all) struct Catalog {
  prototype : String
  scenarios : Array[(String, String)]
  variants : Array[Offered]
}

///|
/// A variant a catalog offers: its id, as the captures name it, the platform
/// of the device it is drawn for, and how the profile writes it. `store` is
/// the variant itself when the host's catalog does not declare it, being the
/// project's own: the host is then given it whole, as captures give it.
#derive(Eq, Debug)
pub(all) struct Offered {
  id : String
  platform : @design.Platform
  variant : @protocol.Variant
  store : @hostwire.Variant?
}

///|
/// A variant as a client names it: the profile's fields, and beside them the
/// `id` the endpoint lists a project's own with. None from a client that
/// writes the profile's fields alone.
#derive(Eq, Debug)
pub(all) struct Wanted {
  id : String?
  variant : @protocol.Variant
}

///|
/// Whether `wanted` names this variant: by every field, its text size and
/// its id only where `wanted` says one.
fn Offered::is_named(self : Offered, wanted : Wanted) -> Bool {
  let text_category = match wanted.variant.text_category {
    None => self.variant.text_category
    said => said
  }
  self.variant == { ..wanted.variant, text_category, } &&
  wanted.id.unwrap_or(self.id) == self.id
}

///|
/// The variant as the endpoint writes it wherever the profile has a
/// Variant: the profile's fields, and a project's own its `id` too. One its
/// prototype declares has the fields alone, as the shared conformance suite
/// holds its scene's to.
fn Offered::wire(self : Offered) -> Json {
  guard @json.to_json(self.variant) is Object(o) else { Json::null() }
  if self.store is Some(_) {
    o["id"] = Json::string(self.id)
  }
  Json::object(o)
}

///|
/// The catalog the host answered, its variants only those the profile can
/// write; `given`, the project's own, in place of those it declares. Only
/// the project's own say their text size (ADR 0028).
pub fn Catalog::of(
  catalog : @hostwire.Catalog,
  given? : Array[@hostwire.Variant],
) -> Catalog {
  {
    prototype: catalog.prototype,
    scenarios: catalog.scenarios.map(s => (s.id, s.title)),
    variants: given
    .unwrap_or(catalog.variants)
    .filter_map(v => {
      wire_variant(v).map(o => {
        ..o,
        variant: { ..o.variant, text_category: given.map(_ => v.text_size), },
        store: given.map(_ => v),
      })
    }),
  }
}

///|
/// The variants of the catalog a session bound to `target` may show: those
/// drawn for its device, whatever runtime draws them; all, bound to none.
pub fn Catalog::offered(
  self : Catalog,
  target : @protocol.Target?,
) -> Array[Offered] {
  guard target is Some(t) else { return self.variants }
  self.variants.filter(o => {
    let mine = o.platform.target()
    mine.platform == t.platform && mine.device_family == t.device_family
  })
}

///|
/// Every scenario of every prototype the host shows, each in the variants a
/// session bound to `target` may show: the profile's ScenarioList, each
/// variant as `wire` writes it.
pub fn scenarios(
  catalogs : Array[Catalog],
  target~ : @protocol.Target?,
) -> Json {
  let scenarios = catalogs
    .iter()
    .flat_map(catalog => {
      let variants = Json::array(catalog.offered(target).map(Offered::wire))
      catalog.scenarios
      .iter()
      .map(s => {
        Json::object({
          "id": Json::string(s.0),
          "title": Json::string(s.1),
          "variants": variants,
        })
      })
    })
    .collect()
  { "scenarios": Json::array(scenarios) }
}

///|
/// The catalog of the prototype that shows `scenario`.
pub fn catalog_of(catalogs : Array[Catalog], scenario : String) -> Catalog? {
  catalogs
  .search_by(c => c.scenarios.iter().any(s => s.0 == scenario))
  .map(i => catalogs[i])
}

///|
/// What `tide-xcode webdriver` prints once it listens: where, as whom, the
/// profile, the host and the prototypes it shows.
pub fn serving(
  url : String,
  provider~ : String,
  host~ : String,
  prototypes~ : Array[String],
) -> Json {
  let said : Map[String, Json] = {
    "serving": Json::string(url),
    "provider": Json::string(provider),
    "profile": Json::string(@protocol.profile_version),
    "host": Json::string(host),
  }
  if !prototypes.is_empty() {
    said["prototypes"] = @json.to_json(prototypes)
  }
  Json::object(said)
}

///|
/// Status: ready, as `provider`, on the runtimes a host measured as
/// `measured` serves for a project that `declared` its platforms.
pub fn status(
  provider : String,
  measured : @protocol.Runtime,
  declared? : Array[@design.Platform],
) -> Json {
  {
    "ready": true,
    "message": "ready",
    "moonlight:provider": Json::string(provider),
    "moonlight:profiles": [Json::string(@protocol.profile_version)],
    "moonlight:runtimes": @json.to_json(runtimes(measured, declared?)),
  }
}

///|
/// A request's body: none is `null`, anything else must be JSON.
pub fn body(text : String) -> Json raise WireError {
  if text.is_empty() {
    return Json::null()
  }
  @json.parse(text) catch {
    _ => raise fail(InvalidArgument, "the body is not JSON", UnsupportedFeature)
  }
}

///|
/// What a Classic request answers: its status and its body, `{"value": …}`.
pub fn response(value : Result[Json, Error]) -> (Int32, String) {
  let (status, value) = match value {
    Ok(v) => (200, v)
    Err(WireError(_) as e) => (e.status(), e.value())
    Err(e) => (500, WireError(UnknownError, "\{e}", None).value())
  }
  (status, Json::object({ "value": value }).stringify())
}

///|
/// The line a request leaves on stderr: method, path, status, its
/// milliseconds and the host's, never a body.
pub fn logged(
  verb : String,
  path : String,
  status : Int32,
  ms~ : Int64,
  host_ms~ : Double,
) -> String {
  Json::object({
    "method": Json::string(verb),
    "path": Json::string(path),
    "status": Json::number(status.to_double()),
    "ms": Json::number(ms.to_double()),
    "host_ms": Json::number(host_ms),
  }).stringify()
}

///|
/// What a New Session asks for: the profile version it negotiated, the
/// target it binds to and the runtime that serves it, its scenario when it
/// names one, and whether it wants a BiDi socket.
#derive(Eq, Debug)
pub(all) struct Requested {
  version : String
  target : @protocol.Target?
  runtime : @protocol.Runtime
  scenario : String?
  socket : Bool
}

///|
/// New Session's body read: `alwaysMatch`, then `firstMatch`'s first entry
/// over it, negotiated and bound on a host measured as `measured`, for a
/// project that `declared` its platforms.
pub fn requested(
  body : Json,
  measured : @protocol.Runtime,
  declared? : Array[@design.Platform],
) -> Requested raise WireError {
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
  let version = negotiate(caps.get(@protocol.capability_profile))
  let target = match caps.get(@protocol.capability_target) {
    Some(Null) | None => None
    Some(t) => Some(target(t))
  }
  {
    version,
    target,
    runtime: bind(measured, target, declared?),
    scenario: match caps.get(@protocol.capability_scenario) {
      Some(String(s)) => Some(s)
      _ => None
    },
    socket: caps.get("webSocketUrl") is Some(True),
  }
}

///|
/// The host command that opens a session's scene on `scenario` after its
/// steps, as the host's captures draw it, in `shown`: by its id when the
/// host declares it, else given whole.
pub fn open(scenario : String, shown : Offered) -> @hostwire.Command {
  Open(
    scenario~,
    finished=Some(true),
    variant=if shown.store is None { Some(shown.id) } else { None },
    restore=None,
    store=shown.store,
  )
}

///|
/// The host's reply; its fault refused as an unknown error, with what the
/// host said.
pub fn answered(
  answer : Result[@hostwire.Reply, @hostwire.HostFault],
) -> @hostwire.Reply raise WireError {
  match answer {
    Ok(reply) => reply
    Err(fault) => raise WireError(UnknownError, fault.error, None)
  }
}

///|
/// The frame a Shot answered, base64; a reply with none is an unknown error.
pub fn shot(
  answer : Result[@hostwire.Reply, @hostwire.HostFault],
) -> String raise WireError {
  let why = match answer {
    Ok({ png: Some(png), .. }) => return png
    Ok(reply) => ToJson::to_json(reply).stringify()
    Err(fault) => fault.error
  }
  raise WireError(UnknownError, "the host drew no frame: \{why}", None)
}

///|
/// What an input the host refused is: a control it cannot act on `element
/// not interactable`, one it no longer shows `no such element`.
pub fn refused(fault : @hostwire.HostFault) -> WireError {
  match fault.refusal {
    Some(NotInteractable) =>
      WireError(ElementNotInteractable, fault.error, None)
    Some(MissingTarget) => fail(NoSuchElement, fault.error, MissingTarget)
    None => WireError(UnknownError, fault.error, None)
  }
}

///|
/// `bytes` as lowercase hex: a session id from random bytes.
pub fn hex(bytes : Bytes) -> String {
  let digits = "0123456789abcdef"
  let out = StringBuilder()
  for b in bytes {
    let n = b.to_int()
    out.write_char(digits[n / 16].to_int().unsafe_to_char())
    out.write_char(digits[n % 16].to_int().unsafe_to_char())
  }
  out.to_string()
}

///|
/// How many builds of different sources the prototype has shown, from 1, and
/// the digest of the last.
pub struct Revision {
  mut count : Int32
  mut digest : String
}

///|
/// No build shown yet: the first `built` is revision 1.
pub fn Revision::new() -> Revision {
  { count: 0, digest: "", }
}

///|
/// A build of `digest`: the next revision when its sources differ.
pub fn Revision::built(self : Revision, digest : String) -> Unit {
  if digest != self.digest {
    self.count = self.count + 1
    self.digest = digest
  }
}

///|
/// One client's session: its scene in the host, the generation and frame it
/// is at, the controls last read, its timeouts and its BiDi subscriptions.
/// Only its methods change it.
pub struct Session {
  id : String
  mut prototype : String
  mut scenario : String
  /// The variant it is shown in.
  mut shown : Offered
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
  /// The runtime that serves the session, for its whole life.
  runtime : @protocol.Runtime
  mut generation : Int32
  mut frame : Int32
  mut controls : Array[@hostwire.Control]
  mut focus : String?
  mut pointer : (Int32, Int32)
  timeouts : Map[String, Json]
  subscriptions : Map[String, Array[String]]
}

///|
/// A new session `id` on what `asked` names: its scenario, or the first
/// prototype's first when it names none, in that prototype's first variant
/// for its target's device; and the host command that opens it. A scenario
/// no catalog shows, or shows in no variant of that device, is `session not
/// created` (`unknown-scenario`).
pub fn Session::new(
  id : String,
  asked : Requested,
  catalogs : Array[Catalog],
) -> (Session, @hostwire.Command) raise WireError {
  let scenario = match (asked.scenario, catalogs) {
    (Some(s), _) => s
    (None, [{ scenarios: [(s, _), ..], .. }, ..]) => s
    (None, _) => ""
  }
  guard catalog_of(catalogs, scenario) is Some(catalog) &&
    catalog.offered(asked.target) is [shown, ..] else {
    raise fail(SessionNotCreated, "no scenario \{scenario}", UnknownScenario)
  }
  let session = {
    id,
    prototype: catalog.prototype,
    scenario,
    shown,
    bounds: {
      x: 0,
      y: 0,
      width: shown.variant.width,
      height: shown.variant.height,
    },
    text_category: "large",
    limitations: [],
    target: asked.target,
    runtime: asked.runtime,
    generation: 1,
    frame: 1,
    controls: [],
    focus: None,
    pointer: (0, 0),
    timeouts: { "script": 30000, "pageLoad": 300000, "implicit": 0 },
    subscriptions: {},
  }
  (session, open(scenario, shown))
}

///|
/// The app the endpoint's sessions show (`moonlight:app`, profile 1.4,
/// moonlight-protocol ADR 0008): its project, the `name` of the package's
/// `tide-xcode.json` (`named`), else the prototype the host loaded; and its
/// source, the package's Git `root` and `remote` origin. The origin is never
/// empty, as a client files a note only on an app that names one: a
/// repository with no remote is its own origin (`file://<root>`), a package
/// in none is (`file://<dir>`), and without a package the host's reference
/// prototype is this tool's.
pub fn app(
  named~ : String?,
  prototype~ : String,
  dir~ : String?,
  root~ : String,
  remote~ : String,
) -> @protocol.App {
  let origin = match (remote, root, dir) {
    ("", "", Some(dir)) => "file://\{dir}"
    ("", "", None) => "https://github.com/sunfmin/tide-xcode.git"
    ("", root, _) => "file://\{root}"
    (remote, _, _) => remote
  }
  { project: named.unwrap_or(prototype), origin, root, }
}

///|
/// New Session's value: the id and the capabilities it was given. `url` is
/// where the endpoint serves and `app` the app its sessions show; a session
/// that asked for a socket is told where its own is.
pub fn Session::created(
  self : Session,
  asked : Requested,
  provider~ : String,
  app~ : @protocol.App,
  idle~ : Int32,
  url~ : String,
) -> Json {
  let capabilities : Map[String, Json] = Map([
    ("browserName", "moonlight"),
    (@protocol.capability_profile, Json::string(asked.version)),
    (
      @protocol.capability_features,
      Json::array(@protocol.features.iter().map(f => Json::string(f)).collect()),
    ),
    (@protocol.capability_provider, Json::string(provider)),
    ("moonlight:scenario", Json::string(self.scenario)),
    (@protocol.capability_runtime, @json.to_json(self.runtime)),
    (@protocol.capability_app, @json.to_json(app)),
    ("tide-xcode:idle", Json::number(idle.to_double())),
  ])
  if self.target is Some(t) {
    capabilities[@protocol.capability_target] = @json.to_json(t)
  }
  if asked.socket {
    capabilities["webSocketUrl"] = Json::string(
      url.replace(old="http://", new="ws://") + "/session/\{self.id}",
    )
  }
  {
    "sessionId": Json::string(self.id),
    "capabilities": Json::object(capabilities),
  }
}

///|
/// Takes a host reply's controls and focus as the session's: those it
/// shows, as a person sees them. A control scrolled out of its container, or
/// drawn nowhere, is in no Inspect, Find or hit test until it shows.
pub fn Session::take(self : Session, reply : @hostwire.Reply) -> Unit {
  if reply.controls is Some(controls) {
    self.controls = controls.filter(c => !c.has("offscreen"))
  }
  if reply.bounds is Some(bounds) {
    self.bounds = bounds
  }
  if reply.text_size is Some(size) {
    self.text_category = size
  }
  if reply.approximations is Some(limitations) {
    self.limitations = limitations
  }
  if reply.session is Some(session) {
    self.focus = session.presentation.focus
  }
}

///|
/// The session's identity now: provider, session, scenario, variant,
/// generation, revision and frame, and the observation of its frame: the
/// target it is bound to, the runtime that draws it, and the text size,
/// bounds, scale and limitations it is drawn with.
pub fn Session::state(
  self : Session,
  provider~ : String,
  revision~ : Int32,
) -> @protocol.SceneState {
  {
    provider,
    session: self.id,
    scenario: self.scenario,
    variant: self.shown.variant,
    generation: self.generation,
    revision,
    frame: self.frame,
    observation: Some({
      target: self.target,
      runtime: self.runtime,
      text_category: self.text_category,
      bounds: self.bounds,
      scale: frame_scale.to_double(),
      limitations: self.limitations,
    }),
  }
}

///|
/// `answer`, what a command or an event says of the session now, its
/// SceneState's variant (its own, or its `state`'s) written as
/// List Scenarios writes it: a client finds the one shown in that list.
pub fn Session::named(self : Session, answer : Json) -> Json {
  guard answer is Object(o) else { answer }
  let named = o.copy()
  if o.contains("variant") {
    named["variant"] = self.shown.wire()
  } else if o.get("state") is Some(state) {
    named["state"] = self.named(state)
  }
  Json::object(named)
}

///|
/// The next frame: what a `frame` event announces.
pub fn Session::framed(self : Session) -> Unit {
  self.frame = self.frame + 1
}

///|
/// A reload: a new generation starts, earlier handles are stale. Answers
/// the generation before it.
pub fn Session::reloaded(self : Session) -> Int32 {
  let previous = self.generation
  self.generation = previous + 1
  previous
}

///|
/// The handle of the control at `index`, in this generation.
pub fn Session::handle(self : Session, index : Int32) -> String {
  let handle : Handle = {
    session: self.id,
    generation: self.generation,
    nth: nth_of(self.controls, index),
    semantic_id: self.controls[index].id,
  }
  handle.to_string()
}

///|
/// The index of the control the handle `text` names, still shown; one no
/// longer shown is `no such element` (`missing-target`).
pub fn Session::element(self : Session, text : String) -> Int32 raise WireError {
  let handle = resolve(text, session=self.id, generation=self.generation)
  guard find_nth(self.controls, handle.semantic_id, handle.nth) is Some(index) else {
    raise fail(
      NoSuchElement,
      "\{handle.semantic_id} is no longer shown",
      MissingTarget,
    )
  }
  index
}

///|
/// The index of the control with focus, if one has it and is shown.
pub fn Session::focused(self : Session) -> Int32? {
  match self.focus {
    Some(focus) => find_nth(self.controls, focus, 0)
    None => None
  }
}

///|
/// The point `(x, y)` names: in the scene, or from the centre of the control
/// whose handle is `origin`.
pub fn Session::at(
  self : Session,
  x : Int32,
  y : Int32,
  origin : String?,
) -> (Int32, Int32) raise WireError {
  match origin {
    None => (x, y)
    Some(handle) => {
      let r = self.controls[self.element(handle)].rect
      (r.x + r.width / 2 + x, r.y + r.height / 2 + y)
    }
  }
}

///|
/// A pointer move: the pointer at the point `(x, y)` names.
pub fn Session::point(
  self : Session,
  x : Int32,
  y : Int32,
  origin : String?,
) -> Unit raise WireError {
  self.pointer = self.at(x, y, origin)
}

///|
/// What a Classic command answers from the session as it is, asking the
/// host nothing: its timeouts, window, the elements a locator or focus
/// finds, and what an element shows. None for a command the host must
/// answer.
pub fn Session::read(
  self : Session,
  command : Command,
  element : String?,
  body : Json,
) -> Json? raise WireError {
  let control = () => self.controls[self.element(element.unwrap_or(""))]
  let value : Json = match command {
    GetTimeouts => Json::object(self.timeouts)
    SetTimeouts => {
      if body is Object(o) {
        for key, value in o {
          self.timeouts[key] = value
        }
      }
      Json::null()
    }
    GetWindowHandle => Json::string("scene-\{self.id}")
    GetWindowHandles => [Json::string("scene-\{self.id}")]
    GetActiveElement => {
      guard self.focused() is Some(index) else {
        raise fail(NoSuchElement, "no control has focus", MissingTarget)
      }
      reference(self.handle(index))
    }
    FindElement => {
      let (strategy, value) = locator(body)
      reference(self.handle(locate_one(self.controls, strategy, value)))
    }
    FindElements => {
      let (strategy, value) = locator(body)
      Json::array(
        locate(self.controls, strategy, value).map(i => {
          reference(self.handle(i))
        }),
      )
    }
    IsElementSelected => Json::boolean(control().has("selected"))
    IsElementEnabled => Json::boolean(!control().has("disabled"))
    GetElementText => Json::string(control().text())
    GetElementRect => @json.to_json(control().rect)
    GetComputedRole => Json::string(control().role)
    GetComputedLabel => Json::string(control().label)
    ReleaseActions => Json::null()
    _ => return None
  }
  Some(value)
}

///|
fn locator(body : Json) -> (String, String) raise WireError {
  guard body is Object(o) &&
    o.get("using") is Some(String(strategy)) &&
    o.get("value") is Some(String(value)) else {
    raise fail(
      InvalidArgument,
      "a locator is `{\"using\", \"value\"}`",
      UnsupportedFeature,
    )
  }
  (strategy, value)
}

///|
/// The text Element Send Keys types.
pub fn keys(body : Json) -> String raise WireError {
  guard body is Object(o) && o.get("text") is Some(String(text)) else {
    raise fail(InvalidArgument, "text must be a string", UnsupportedFeature)
  }
  text
}

///|
/// The host command that runs `kind` on the control at `index` through the
/// session's views. A scroll is a wheel at a point, never one of these.
pub fn Session::input(
  self : Session,
  kind : @protocol.ActionKind,
  index : Int32,
  text : String?,
) -> @hostwire.Command raise WireError {
  let target = self.controls[index].id
  let nth = Some(nth_of(self.controls, index))
  match kind {
    Type | Key => Type(target~, index=nth, text=text.unwrap_or(""))
    Clear => Clear(target~, index=nth)
    Click | Press => Press(target~, index=nth)
    Scroll =>
      raise WireError(
        UnknownError,
        "a scroll is a wheel at a point, never an input on a control",
        None,
      )
  }
}

///|
/// The inspection of the session: its state and every control it shows,
/// each with its handle.
pub fn Session::inspection(
  self : Session,
  state : @protocol.SceneState,
) -> @protocol.Inspection {
  let controls = []
  for i, control in self.controls {
    controls.push(to_wire(control, self.handle(i)))
  }
  { state, controls, }
}

///|
/// What a Select's body asks: a scenario, and a variant when it names one,
/// by its `id` too when the client hands back what the endpoint listed. A
/// target other than the session's is refused: a session keeps its target.
pub fn Session::selection(
  self : Session,
  body : Json,
) -> (String, Wanted?) raise WireError {
  guard body is Object(o) && o.get("scenario") is Some(String(scenario)) else {
    raise fail(InvalidArgument, "select takes a scenario", UnknownScenario)
  }
  match o.get("target") {
    Some(Null) | None => ()
    Some(t) =>
      if self.target != Some(target(t)) {
        raise target_switch(self.target)
      }
  }
  (scenario, wanted(o.get("variant")))
}

///|
/// The variant a body's `variant` names, by its `id` too when the client
/// hands back what the endpoint listed; none when it names none.
fn wanted(given : Json?) -> Wanted? raise WireError {
  guard given is Some(v) && !(v is Null) else { return None }
  let variant : @protocol.Variant = @json.from_json(v) catch {
    _ =>
      raise fail(
        InvalidArgument,
        "not a variant: \{v.stringify()}",
        UnsupportedFeature,
      )
  }
  let id = match v {
    { "id": String(id), .. } => Some(id)
    _ => None
  }
  Some({ id, variant, })
}

///|
/// A Fold planned (tide-xcode's own extension): the host command that shows
/// the session's scene in the variant its body names, another display of
/// the session's device, and the variant it is then shown in. Its run,
/// presentation and view are kept, and its generation with them, as a
/// device folded or unfolded keeps the app's: an iPhone Duo's inner display
/// and its outer one. A variant of another device, locale, appearance or
/// text size is `invalid argument` (`unsupported-feature`): Select shows it.
pub fn Session::fold(
  self : Session,
  catalogs : Array[Catalog],
  body : Json,
) -> (@hostwire.Command, Offered) raise WireError {
  guard body is Object(o) && wanted(o.get("variant")) is Some(wanted) else {
    raise fail(
      InvalidArgument,
      "fold takes the variant to show, as the scenarios list it",
      UnsupportedFeature,
    )
  }
  let mine = catalogs.search_by(c => c.prototype == self.prototype)
  guard mine.map(i => catalogs[i].offered(self.target)) is Some(offered) &&
    offered.iter().find_first(o => o.is_named(wanted)) is Some(shown) else {
    raise fail(
      InvalidArgument,
      "\{self.scenario} is offered in no variant \{@json.to_json(wanted.variant).stringify()}",
      UnsupportedFeature,
    )
  }
  let device = (o : Offered) => (o.platform, o.store.map(v => v.platform))
  let now = self.shown.variant
  guard device(shown) == device(self.shown) &&
    shown.variant ==
    { ..now, width: shown.variant.width, height: shown.variant.height, } else {
    raise fail(
      InvalidArgument,
      "a fold shows the scene on another display of its device, in its locale, appearance and text size: \{shown.wire().stringify()} is not one of \{self.shown.wire().stringify()}'s. Select it instead",
      UnsupportedFeature,
    )
  }
  (
    Variant(
      variant=if shown.store is None { Some(shown.id) } else { None },
      store=shown.store,
    ),
    shown,
  )
}

///|
/// The session once the host has folded it to `shown`: the same
/// generation, its handles holding where their controls are still shown.
pub fn Session::folded(self : Session, shown : Offered) -> Unit {
  self.shown = shown
}

///|
/// A Select or Reset planned: the host commands that show the scenario after
/// its steps, as the host's captures draw it, and what the session is once
/// they have.
#derive(Eq, Debug)
pub(all) struct Selected {
  commands : Array[@hostwire.Command]
  prototype : String
  scenario : String
  shown : Offered
}

///|
/// Plans showing `scenario` in the first variant `wanted` names: the current
/// one when none is named, or the prototype's first for the session's target when the
/// prototype changes. The scene is closed and opened anew on the scenario
/// finished: a new view, settled and focused as a shown window is, the path
/// the host's captures draw by, so a capture of it is theirs. A variant
/// drawn for another device than the session's target's is `invalid
/// argument` (`target-mismatch`).
pub fn Session::select(
  self : Session,
  catalogs : Array[Catalog],
  scenario : String,
  wanted : Wanted?,
) -> Selected raise WireError {
  guard catalog_of(catalogs, scenario) is Some(catalog) else {
    raise fail(InvalidArgument, "no scenario \{scenario}", UnknownScenario)
  }
  let same = catalog.prototype == self.prototype
  let offered = catalog.offered(self.target)
  let wanted : Wanted = match wanted {
    Some(w) => w
    None => {
      let kept = if same {
        self.shown
      } else {
        offered.get(0).unwrap_or(catalog.variants[0])
      }
      { id: Some(kept.id), variant: kept.variant, }
    }
  }
  guard offered.iter().find_first(o => o.is_named(wanted)) is Some(shown) else {
    if self.target is Some(t) &&
      catalog.variants.iter().find_first(o => o.is_named(wanted)) is Some(other) {
      raise mismatch(t, other)
    }
    let id = wanted.id.map(id => " `\{id}`").unwrap_or("")
    raise fail(
      InvalidArgument,
      "\{scenario} is offered in no variant\{id} \{@json.to_json(wanted.variant).stringify()}",
      UnsupportedFeature,
    )
  }
  {
    commands: [Close, open(scenario, shown)],
    prototype: catalog.prototype,
    scenario,
    shown,
  }
}

///|
/// A Select of `wanted`, drawn for another device than `target`'s:
/// `invalid argument` (`target-mismatch`), naming both.
fn mismatch(target : @protocol.Target, wanted : Offered) -> WireError {
  let platform = wanted.platform
  fail(
    InvalidArgument,
    "variant \{wanted.wire().stringify()} is drawn for \{@design.a(platform.device())}, and the session is bound to \{target.platform}/\{target.device_family}: a frame drawn for one device is never a version of another's screen. Select one of its own device's variants, or start a session bound to \{platform.target().platform}/\{platform.target().device_family}",
    TargetMismatch,
  )
}

///|
/// The session once the host has shown what `selected` planned: a new
/// generation, earlier handles stale.
pub fn Session::selected(self : Session, selected : Selected) -> Unit {
  self.prototype = selected.prototype
  self.scenario = selected.scenario
  self.shown = selected.shown
  self.generation = self.generation + 1
}

///|
/// The text of event `event` with `params` for the session's sockets, when
/// a subscription of the session names it or its module.
pub fn Session::event(self : Session, event : String, params : Json) -> String? {
  let module_ = match event.rev_find(".") {
    Some(at) => event.clamped_view(end=at).to_owned()
    None => event
  }
  let wanted = self.subscriptions
    .values()
    .any(events => events.contains(event) || events.contains(module_))
  guard wanted else { return None }
  Some(
    Json::object({
      "type": "event",
      "method": Json::string(event),
      "params": self.named(params),
    }).stringify(),
  )
}

///|
/// The reply to one message on the session's BiDi socket: `session.status`,
/// `subscribe` and `unsubscribe` to the profile's events; any other is
/// `unknown command`, anything but a JSON object `invalid argument`.
/// `counter` numbers the endpoint's subscriptions.
pub fn Session::message(
  self : Session,
  text : String,
  counter : Ref[Int32],
) -> Json {
  let parsed = Some(@json.parse(text)) catch { _ => None }
  guard parsed is Some(Object(m)) else {
    return {
      "type": "error",
      "id": Json::null(),
      "error": "invalid argument",
      "message": "not JSON",
    }
  }
  let id = m.get("id").unwrap_or(Json::null())
  try {
    let result = self.bidi(m.get("method"), m.get("params"), counter)
    Json::object({ "type": "success", "id": id, "result": result })
  } catch {
    WireError(code, why, _) =>
      Json::object({
        "type": "error",
        "id": id,
        "error": Json::string(code.wire()),
        "message": Json::string(why),
      })
  }
}

///|
fn Session::bidi(
  self : Session,
  command : Json?,
  params : Json?,
  counter : Ref[Int32],
) -> Json raise WireError {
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
        raise WireError(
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
          raise WireError(
            InvalidArgument,
            "no event \{name} in the profile",
            None,
          )
        }
      }
      counter.val = counter.val + 1
      let subscription = "sub-\{counter.val}"
      self.subscriptions[subscription] = events
      { "subscription": Json::string(subscription) }
    }
    Some(String("session.unsubscribe")) => {
      let ids = names("subscriptions")
      if !ids.is_empty() {
        for s in ids {
          if !self.subscriptions.contains(s) {
            raise WireError(InvalidArgument, "no subscription \{s}", None)
          }
        }
        for s in ids {
          self.subscriptions.remove(s)
        }
        return {}
      }
      let events = names("events")
      let holding = self.subscriptions
        .iter()
        .filter(e => events.iter().any(n => e.1.contains(n)))
        .collect()
      if events.is_empty() || holding.is_empty() {
        raise WireError(InvalidArgument, "not subscribed to those events", None)
      }
      for entry in holding {
        let left = entry.1.filter(n => !events.contains(n))
        if left.is_empty() {
          self.subscriptions.remove(entry.0)
        } else {
          self.subscriptions[entry.0] = left
        }
      }
      {}
    }
    Some(String(other)) =>
      raise WireError(
        UnknownCommand,
        "\{other} is outside the Moonlight profile",
        None,
      )
    _ => raise WireError(InvalidArgument, "a command names its method", None)
  }
}
