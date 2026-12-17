///|
let mac : @protocol.Runtime = {
  platform: "macos",
  device_family: "mac",
  environment: Device,
  os_version: "27.2",
}

///|
let light : @protocol.Variant = {
  locale: "en",
  width: 1024,
  height: 720,
  appearance: Light,
  text_category: None,
}

///|
let dark : @protocol.Variant = { ..light, appearance: Dark, }

///|
/// Two prototypes: Tasks, in light and dark, with two scenarios; Notes, in
/// light, with one.
let catalogs : Array[@webdriver.Catalog] = [
  {
    prototype: "Tasks",
    scenarios: [("list-two", "Two tasks"), ("empty", "No tasks")],
    variants: [
      { id: "mac-light", platform: MacOS, variant: light, store: None, },
      { id: "mac-dark", platform: MacOS, variant: dark, store: None, },
    ],
  },
  {
    prototype: "Notes",
    scenarios: [("notes", "Notes")],
    variants: [
      { id: "notes-light", platform: MacOS, variant: light, store: None, },
    ],
  },
]

///|
fn row(
  id : String,
  x : Int32,
  y : Int32,
  traits~ : Array[String] = [],
) -> @hostwire.Control {
  {
    id,
    role: "row",
    label: "Row \{id}",
    value: Some("v-\{id}"),
    traits,
    rect: { x, y, width: 100, height: 40, },
  }
}

///|
/// A reply of the host's showing `controls`, `focus` focused.
fn shows(
  controls : Array[@hostwire.Control],
  focus? : String,
) -> @hostwire.Reply {
  {
    id: Some(1),
    error: None,
    refusal: None,
    session: Some({
      id: "s",
      prototype: "Tasks",
      scenario: "list-two",
      screen: "list",
      variant: "mac-light",
      presentation: { focus, scroll: None, },
      semantics: [],
      run: Json::null(),
    }),
    capture: None,
    reload: None,
    catalog: None,
    catalogs: None,
    revision: None,
    controls: Some(controls),
    bounds: Some({ x: 0, y: 0, width: 800, height: 600, }),
    text_size: Some("xxLarge"),
    approximations: Some(["no Dynamic Type on the Mac"]),
    changed: None,
    actions: None,
    uncovered: None,
    runtime: None,
    png: None,
    ms: 3.0,
  }
}

///|
fn asked(body : Json) -> @webdriver.Requested raise @webdriver.WireError {
  @webdriver.requested(body, mac)
}

///|
/// A session `s` on the first scenario, showing two rows, a twin pair and a
/// hidden one, `b` focused.
fn opened() -> @webdriver.Session raise @webdriver.WireError {
  let (session, _) = @webdriver.Session::new("s", asked(Json::null()), catalogs)
  session.take(
    shows(
      [
        row("a", 0, 0),
        row("b", 0, 50, traits=["selected"]),
        row("twin", 0, 100),
        row("twin", 0, 150, traits=["disabled"]),
        row("gone", 0, 900, traits=["offscreen"]),
      ],
      focus="b",
    ),
  )
  session
}

///|
fn error_of(f : () -> Unit raise @webdriver.WireError) -> Json {
  try {
    f()
    Json::null()
  } catch {
    e =>
      match e.value() {
        Object(o) =>
          {
            "error": o.get("error").unwrap_or(Json::null()),
            "data": o.get("data").unwrap_or(Json::null()),
          }
        v => v
      }
  }
}

///|
/// The scenarios List Scenarios answers, each with its variants as written.
fn listed(
  catalogs : Array[@webdriver.Catalog],
  target : @protocol.Target?,
) -> Array[(String, Array[Json])] {
  guard @webdriver.scenarios(catalogs, target~)
    is { "scenarios": Array(scenarios), .. } else {
    abort("no scenarios")
  }
  scenarios.map(s => {
    guard s is { "id": String(id), "variants": Array(variants), .. } else {
      abort("no scenario")
    }
    (id, variants)
  })
}

///|
test "a catalog keeps the variants the profile writes, and a scenario finds its prototype" {
  let host : @hostwire.Catalog = {
    abi: 2,
    prototype: "Tasks",
    screens: ["list"],
    variants: [
      {
        id: "mac-light",
        platform: "Mac",
        locale: "en",
        width: 1024,
        height: 720,
        dark: false,
        text_size: "large",
      },
      {
        id: "watch",
        platform: "watch",
        locale: "en",
        width: 1,
        height: 1,
        dark: false,
        text_size: "large",
      },
    ],
    scenarios: [
      {
        id: "list-two",
        title: "Two tasks",
        screen: "list",
        ends: "list",
        steps: [],
        expect: [],
        failures: [],
        scroll: None,
      },
    ],
  }
  let read = @webdriver.Catalog::of(host)
  assert_eq(read.scenarios, [("list-two", "Two tasks")])
  assert_eq(read.variants.map(v => v.id), ["mac-light"])
  assert_eq(
    @webdriver.catalog_of(catalogs, "notes").map(c => c.prototype),
    Some("Notes"),
  )
  assert_eq(@webdriver.catalog_of(catalogs, "nowhere"), None)
  // A variant the prototype declares has the profile's fields alone.
  let both = [@json.to_json(light), @json.to_json(dark)]
  assert_eq(listed(catalogs, None), [
    ("list-two", both),
    ("empty", both),
    ("notes", [both[0]]),
  ])
}

///|
test "New Session reads alwaysMatch under firstMatch, and binds the measured runtime" {
  let body : Json = {
    "capabilities": {
      "alwaysMatch": { "moonlight:scenario": "empty", "webSocketUrl": true },
      "firstMatch": [{ "moonlight:scenario": "notes" }],
    },
  }
  let read = asked(body)
  assert_eq(read.scenario, Some("notes"))
  assert_true(read.socket)
  assert_eq(read.target, None)
  assert_eq(read.runtime, mac)
  assert_eq(read.version, @protocol.profile_version)
  assert_eq(asked(Json::null()).socket, false)
  assert_eq(
    error_of(() => {
      ignore(
        asked({
          "capabilities": { "alwaysMatch": { "moonlight:target": "mac" } },
        }),
      )
    }),
    { "error": "invalid argument", "data": { "reason": "unsupported-feature" } },
  )
}

///|
test "a session opens its scenario, or the first, in its prototype's first variant" {
  let (first, open) = @webdriver.Session::new(
    "s",
    asked(Json::null()),
    catalogs,
  )
  assert_eq(first.scenario, "list-two")
  assert_eq(first.prototype, "Tasks")
  assert_eq(first.shown.variant, light)
  assert_eq(first.bounds, { x: 0, y: 0, width: 1024, height: 720, })
  assert_eq(
    open,
    Open(
      scenario="list-two",
      finished=Some(true),
      variant=Some("mac-light"),
      restore=None,
      store=None,
    ),
  )
  let named = asked({
    "capabilities": { "alwaysMatch": { "moonlight:scenario": "notes" } },
  })
  let (notes, _) = @webdriver.Session::new("t", named, catalogs)
  assert_eq(notes.prototype, "Notes")
  let unknown = asked({
    "capabilities": { "alwaysMatch": { "moonlight:scenario": "nowhere" } },
  })
  assert_eq(
    error_of(() => ignore(@webdriver.Session::new("u", unknown, catalogs))),
    { "error": "session not created", "data": { "reason": "unknown-scenario" } },
  )
  assert_eq(
    error_of(() => ignore(@webdriver.Session::new("u", asked(Json::null()), []))),
    { "error": "session not created", "data": { "reason": "unknown-scenario" } },
  )
}

///|
test "New Session's value names the session, its runtime and its own socket when asked" {
  let read = asked({
    "capabilities": { "alwaysMatch": { "webSocketUrl": true } },
  })
  let (session, _) = @webdriver.Session::new("s", read, catalogs)
  let app : @protocol.App = { project: "Tasks", origin: "o", root: "/r", }
  guard session.created(
      read,
      provider="p",
      app~,
      idle=60,
      url="http://127.0.0.1:9",
    )
    is Object(o) &&
    o.get("capabilities") is Some(Object(caps)) else {
    abort("no capabilities")
  }
  assert_eq(o.get("sessionId"), Some(Json::string("s")))
  assert_eq(
    caps.get("webSocketUrl"),
    Some(Json::string("ws://127.0.0.1:9/session/s")),
  )
  assert_eq(caps.get("moonlight:scenario"), Some(Json::string("list-two")))
  assert_eq(caps.get(@protocol.capability_runtime), Some(@json.to_json(mac)))
  assert_eq(caps.get("tide-xcode:idle"), Some(Json::number(60.0)))
  assert_eq(caps.get(@protocol.capability_target), None)
  assert_eq(caps.get(@protocol.capability_app), Some(@json.to_json(app)))
  let quiet = asked(Json::null())
  guard session.created(quiet, provider="p", app~, idle=0, url="http://x")
    is Object(q) &&
    q.get("capabilities") is Some(Object(qcaps)) else {
    abort("no capabilities")
  }
  assert_eq(qcaps.get("webSocketUrl"), None)
}

///|
test "a reply's controls are taken as shown: off screen ones left out, with focus, bounds and text size" {
  let session = opened()
  assert_eq(session.controls.map(c => c.id), ["a", "b", "twin", "twin"])
  assert_eq(session.focus, Some("b"))
  assert_eq(session.focused(), Some(1))
  assert_eq(session.bounds, { x: 0, y: 0, width: 800, height: 600, })
  let state = session.state(provider="p", revision=4)
  assert_eq(state.revision, 4)
  assert_eq(state.generation, 1)
  guard state.observation is Some(seen) else { abort("no observation") }
  assert_eq(seen.text_category, "xxLarge")
  assert_eq(seen.limitations, ["no Dynamic Type on the Mac"])
  assert_eq(seen.runtime, mac)
  // A reply with no controls keeps those last read.
  session.take({ ..shows([]), controls: None, session: None, })
  assert_eq(session.controls.length(), 4)
  assert_eq(session.focus, Some("b"))
}

///|
test "an element command answers from the controls its handle names in this generation" {
  let session = opened()
  let handle = session.handle(3)
  assert_eq(handle, "s.g1.1.twin")
  let read = (command : @webdriver.Command, element : String?, body : Json) => {
    session.read(command, element, body)
  }
  assert_eq(
    read(IsElementSelected, Some(session.handle(1)), Json::null()),
    Some(true),
  )
  assert_eq(read(IsElementEnabled, Some(handle), Json::null()), Some(false))
  assert_eq(
    read(GetElementText, Some(session.handle(0)), Json::null()),
    Some(Json::string("v-a")),
  )
  assert_eq(
    read(GetComputedRole, Some(handle), Json::null()),
    Some(Json::string("row")),
  )
  assert_eq(
    read(GetComputedLabel, Some(handle), Json::null()),
    Some(Json::string("Row twin")),
  )
  assert_eq(
    read(GetElementRect, Some(handle), Json::null()),
    Some({ "x": 0, "y": 150, "width": 100, "height": 40 }),
  )
  assert_eq(
    read(GetActiveElement, None, Json::null()),
    Some(@webdriver.reference("s.g1.0.b")),
  )
  assert_eq(
    read(FindElements, None, {
      "using": @protocol.semantic_id_strategy,
      "value": "twin",
    }),
    Some([
      @webdriver.reference("s.g1.0.twin"),
      @webdriver.reference("s.g1.1.twin"),
    ]),
  )
  assert_eq(
    read(FindElement, None, {
      "using": @protocol.semantic_id_strategy,
      "value": "a",
    }),
    Some(@webdriver.reference("s.g1.0.a")),
  )
  assert_eq(error_of(() => ignore(read(FindElement, None, { "using": 1 }))), {
    "error": "invalid argument",
    "data": { "reason": "unsupported-feature" },
  })
  assert_eq(
    error_of(() => {
      ignore(read(GetElementText, Some("s.g1.0.gone"), Json::null()))
    }),
    { "error": "no such element", "data": { "reason": "missing-target" } },
  )
  // What the host must answer is not read here.
  assert_eq(read(ElementClick, Some(handle), Json::null()), None)
  assert_eq(read(TakeScreenshot, None, Json::null()), None)
  // A reload starts a generation: the handle is stale.
  assert_eq(session.reloaded(), 1)
  assert_eq(
    error_of(() => ignore(read(GetElementText, Some(handle), Json::null()))),
    {
      "error": "stale element reference",
      "data": { "reason": "stale-generation", "generation": 2 },
    },
  )
}

///|
test "timeouts and the window are the session's own" {
  let session = opened()
  assert_eq(
    session.read(GetTimeouts, None, Json::null()),
    Some({ "script": 30000, "pageLoad": 300000, "implicit": 0 }),
  )
  session.read(SetTimeouts, None, { "implicit": 500 }) |> ignore
  assert_eq(
    session.read(GetTimeouts, None, Json::null()),
    Some({ "script": 30000, "pageLoad": 300000, "implicit": 500 }),
  )
  assert_eq(
    session.read(GetWindowHandle, None, Json::null()),
    Some(Json::string("scene-s")),
  )
  assert_eq(
    session.read(GetWindowHandles, None, Json::null()),
    Some([Json::string("scene-s")]),
  )
  let blurred = opened()
  blurred.take({
    ..shows(blurred.controls),
    session: Some({
      ..shows([]).session.unwrap(),
      presentation: { focus: None, scroll: None, },
    }),
  })
  assert_eq(
    error_of(() => ignore(blurred.read(GetActiveElement, None, Json::null()))),
    { "error": "no such element", "data": { "reason": "missing-target" } },
  )
}

///|
test "an input is the host command on the control's ID and occurrence; a scroll is never one" {
  let session = opened()
  assert_eq(session.input(Click, 3, None), Press(target="twin", index=Some(1)))
  assert_eq(session.input(Press, 0, None), Press(target="a", index=Some(0)))
  assert_eq(session.input(Clear, 2, None), Clear(target="twin", index=Some(0)))
  assert_eq(
    session.input(Type, 1, Some("hi")),
    Type(target="b", index=Some(0), text="hi"),
  )
  assert_eq(
    session.input(Key, 1, None),
    Type(target="b", index=Some(0), text=""),
  )
  assert_eq(error_of(() => ignore(session.input(Scroll, 0, None))), {
    "error": "unknown error",
    "data": Json::null(),
  })
  assert_eq(@webdriver.keys({ "text": "abc" }), "abc")
  assert_eq(error_of(() => ignore(@webdriver.keys({ "text": 1 }))), {
    "error": "invalid argument",
    "data": { "reason": "unsupported-feature" },
  })
}

///|
test "a refused input is not interactable or no such element, anything else unknown" {
  let code = (refusal : @hostwire.InputRefusal?) => {
    @webdriver.refused({ error: "why", refusal, }).value()
  }
  guard code(Some(NotInteractable)) is Object(o) else { abort("no value") }
  assert_eq(o.get("error"), Some(Json::string("element not interactable")))
  guard code(Some(MissingTarget)) is Object(o) else { abort("no value") }
  assert_eq(o.get("error"), Some(Json::string("no such element")))
  assert_eq(o.get("data"), Some({ "reason": "missing-target" }))
  guard code(None) is Object(o) else { abort("no value") }
  assert_eq(o.get("error"), Some(Json::string("unknown error")))
  assert_eq(o.get("message"), Some(Json::string("why")))
}

///|
test "a pointer moves to a point, or from the centre of the control its origin names" {
  let session = opened()
  session.point(5, 7, None)
  assert_eq(session.pointer, (5, 7))
  session.point(10, -5, Some(session.handle(1)))
  assert_eq(session.pointer, (60, 65))
  assert_eq(error_of(() => session.point(0, 0, Some("t.g1.0.a"))), {
    "error": "no such element",
    "data": { "reason": "foreign-handle" },
  })
}

///|
test "Select reads its scenario and variant, and refuses another target" {
  let session = opened()
  assert_eq(session.selection({ "scenario": "empty" }), ("empty", None))
  assert_eq(
    session.selection({
      "scenario": "empty",
      "variant": @json.to_json(dark),
      "target": Json::null(),
    }),
    ("empty", Some({ id: None, variant: dark, })),
  )
  assert_eq(error_of(() => ignore(session.selection({ "variant": 1 }))), {
    "error": "invalid argument",
    "data": { "reason": "unknown-scenario" },
  })
  assert_eq(
    error_of(() => {
      ignore(session.selection({ "scenario": "empty", "variant": 1 }))
    }),
    { "error": "invalid argument", "data": { "reason": "unsupported-feature" } },
  )
  let target : Json = { "platform": "ios", "deviceFamily": "iphone" }
  guard error_of(() => {
      ignore(session.selection({ "scenario": "empty", "target": target }))
    })
    is Object(o) else {
    abort("not refused")
  }
  assert_eq(o.get("error"), Some(Json::string("invalid argument")))
}

///|
test "Select opens the scene anew on the scenario finished, as captures draw it, in the prototype's variant or another prototype's first" {
  let session = opened()
  let same = session.select(catalogs, "empty", None)
  assert_eq(same.commands, [
    Close,
    Open(
      scenario="empty",
      finished=Some(true),
      variant=Some("mac-light"),
      restore=None,
      store=None,
    ),
  ])
  assert_eq(same.shown.variant, light)
  let darker = session.select(
    catalogs,
    "empty",
    Some({ id: None, variant: dark, }),
  )
  assert_eq(
    darker.commands[1],
    @webdriver.open("empty", catalogs[0].variants[1]),
  )
  // Not applied until the host has shown it.
  assert_eq(session.scenario, "list-two")
  session.selected(darker)
  assert_eq(
    (session.scenario, session.shown.variant, session.generation),
    ("empty", dark, 2),
  )
  // Another prototype: its first variant, whatever the session showed.
  let other = session.select(catalogs, "notes", None)
  assert_eq(other.commands, [
    Close,
    Open(
      scenario="notes",
      finished=Some(true),
      variant=Some("notes-light"),
      restore=None,
      store=None,
    ),
  ])
  assert_eq(other.prototype, "Notes")
  assert_eq(
    error_of(() => {
      ignore(
        session.select(catalogs, "notes", Some({ id: None, variant: dark, })),
      )
    }),
    { "error": "invalid argument", "data": { "reason": "unsupported-feature" } },
  )
  assert_eq(error_of(() => ignore(session.select(catalogs, "nowhere", None))), {
    "error": "invalid argument",
    "data": { "reason": "unknown-scenario" },
  })
}

///|
test "the inspection hands each shown control with its handle" {
  let session = opened()
  let inspection = session.inspection(session.state(provider="p", revision=1))
  assert_eq(inspection.controls.length(), 4)
  assert_eq(inspection.state.session, "s")
}

///|
test "BiDi subscribes to the profile's events or their module, and an event reaches only a subscriber" {
  let session = opened()
  let counter = Ref(0)
  let say = (message : Json) => session.message(message.stringify(), counter)
  assert_eq(session.event(@protocol.event_frame, Json::null()), None)
  assert_eq(
    say({
      "id": 1,
      "method": "session.subscribe",
      "params": { "events": ["moonlight:scene"] },
    }),
    { "type": "success", "id": 1, "result": { "subscription": "sub-1" } },
  )
  assert_eq(
    session.event(@protocol.event_frame, { "frame": 2 }),
    Some(
      Json::object({
        "type": "event",
        "method": Json::string(@protocol.event_frame),
        "params": { "frame": 2 },
      }).stringify(),
    ),
  )
  assert_eq(
    say({
      "id": 2,
      "method": "session.subscribe",
      "params": { "events": [@protocol.event_action] },
    }),
    { "type": "success", "id": 2, "result": { "subscription": "sub-2" } },
  )
  // By subscription: sub-1 ends, the module's frames with it.
  assert_eq(
    say({
      "id": 3,
      "method": "session.unsubscribe",
      "params": { "subscriptions": ["sub-1"] },
    }),
    { "type": "success", "id": 3, "result": {} },
  )
  assert_eq(session.event(@protocol.event_frame, Json::null()), None)
  assert_true(session.event(@protocol.event_action, Json::null()) is Some(_))
  // By event: the last one ends sub-2.
  assert_eq(
    say({
      "id": 4,
      "method": "session.unsubscribe",
      "params": { "events": [@protocol.event_action] },
    }),
    { "type": "success", "id": 4, "result": {} },
  )
  assert_eq(session.event(@protocol.event_action, Json::null()), None)
  assert_eq(counter.val, 2)
}

///|
test "BiDi refuses what the profile has not: unknown events, contexts, methods and non-JSON" {
  let session = opened()
  let counter = Ref(0)
  let error = (text : String) => {
    guard session.message(text, counter) is Object(o) else {
      return Json::null()
    }
    {
      "id": o.get("id").unwrap_or(Json::null()),
      "error": o.get("error").unwrap_or(Json::null()),
    }
  }
  let refusals : Array[(String, Json)] = [
    ("not json", { "id": Json::null(), "error": "invalid argument" }),
    (
      "{\"id\":1,\"method\":\"session.subscribe\",\"params\":{\"events\":[\"log.entryAdded\"]}}",
      { "id": 1, "error": "invalid argument" },
    ),
    (
      "{\"id\":2,\"method\":\"session.subscribe\",\"params\":{\"events\":[\"moonlight:scene\"],\"contexts\":[]}}",
      { "id": 2, "error": "invalid argument" },
    ),
    (
      "{\"id\":3,\"method\":\"session.unsubscribe\",\"params\":{\"subscriptions\":[\"sub-9\"]}}",
      { "id": 3, "error": "invalid argument" },
    ),
    (
      "{\"id\":4,\"method\":\"session.unsubscribe\",\"params\":{\"events\":[\"moonlight:scene.frame\"]}}",
      { "id": 4, "error": "invalid argument" },
    ),
    (
      "{\"id\":5,\"method\":\"browsingContext.navigate\"}",
      { "id": 5, "error": "unknown command" },
    ),
    ("{\"id\":6}", { "id": 6, "error": "invalid argument" }),
  ]
  for refusal in refusals {
    assert_eq(error(refusal.0), refusal.1, msg=refusal.0)
  }
  assert_eq(
    session.message("{\"id\":7,\"method\":\"session.status\"}", counter),
    {
      "type": "success",
      "id": 7,
      "result": { "ready": true, "message": "ready" },
    },
  )
  assert_eq(counter.val, 0)
}

///|
test "a request's body is JSON or nothing, and its response is the value or the error's" {
  assert_eq(@webdriver.body(""), Json::null())
  assert_eq(@webdriver.body("{\"a\":1}"), { "a": 1 })
  assert_eq(error_of(() => ignore(@webdriver.body("{"))), {
    "error": "invalid argument",
    "data": { "reason": "unsupported-feature" },
  })
  assert_eq(@webdriver.response(Ok(Json::null())), (200, "{\"value\":null}"))
  let (status, text) = @webdriver.response(
    Err(@webdriver.WireError(InvalidSessionId, "no session x", None)),
  )
  assert_eq(status, 404)
  assert_true(text.contains("\"invalid session id\""), msg=text)
  let (status, text) = @webdriver.response(Err(Failure("boom")))
  assert_eq(status, 500)
  assert_true(text.contains("\"unknown error\""), msg=text)
  assert_eq(
    @webdriver.logged("GET", "/status", 200, ms=12L, host_ms=1.5),
    "{\"method\":\"GET\",\"path\":\"/status\",\"status\":200,\"ms\":12,\"host_ms\":1.5}",
  )
}

///|
test "the host's reply is its frame or its fault, and Open names scenario and variant" {
  let empty = shows([])
  assert_eq(@webdriver.shot(Ok({ ..empty, png: Some("iVBOR"), })), "iVBOR")
  assert_eq(error_of(() => ignore(@webdriver.shot(Ok(empty)))), {
    "error": "unknown error",
    "data": Json::null(),
  })
  assert_eq(
    error_of(() => ignore(@webdriver.shot(Err({ error: "x", refusal: None, })))),
    { "error": "unknown error", "data": Json::null() },
  )
  assert_eq(@webdriver.answered(Ok(empty)), empty)
  assert_eq(
    error_of(() => {
      ignore(@webdriver.answered(Err({ error: "x", refusal: None, })))
    }),
    { "error": "unknown error", "data": Json::null() },
  )
}

///|
test "a session id is its random bytes in hex, and a revision counts builds of other sources" {
  assert_eq(@webdriver.hex(b"\x00\x0f\xa5\xff"), "000fa5ff")
  let revision = @webdriver.Revision::new()
  revision.built("d1")
  revision.built("d1")
  assert_eq(revision.count, 1)
  revision.built("d2")
  assert_eq((revision.count, revision.digest), (2, "d2"))
}

///|
test "Status and the serving line name the provider, the profile and what the host shows" {
  guard @webdriver.status("p", mac) is Object(o) else { abort("no status") }
  assert_eq(o.get("moonlight:provider"), Some(Json::string("p")))
  assert_eq(o.get("moonlight:runtimes"), Some([@json.to_json(mac)]))
  assert_eq(
    @webdriver.serving("http://127.0.0.1:9", provider="p", host="macOS", prototypes=[
      "Tasks", "Notes",
    ]),
    {
      "serving": "http://127.0.0.1:9",
      "provider": "p",
      "profile": Json::string(@protocol.profile_version),
      "host": "macOS",
      "prototypes": ["Tasks", "Notes"],
    },
  )
}

///|
let phone_light : @protocol.Variant = {
  locale: "en",
  width: 393,
  height: 852,
  appearance: Light,
  text_category: None,
}

///|
let phone_dark : @protocol.Variant = { ..phone_light, appearance: Dark, }

///|
let pad_light : @protocol.Variant = {
  locale: "en",
  width: 820,
  height: 1180,
  appearance: Light,
  text_category: None,
}

///|
/// The iOS host's catalog: Tasks in the iPhone's two variants and the
/// iPad's one, as the host lists them, the iPhone's first.
let ios_catalogs : Array[@webdriver.Catalog] = [
  {
    prototype: "Tasks",
    scenarios: [("list-two", "Two tasks"), ("empty", "No tasks")],
    variants: [
      { id: "iphone-light", platform: IOS, variant: phone_light, store: None, },
      { id: "iphone-dark", platform: IOS, variant: phone_dark, store: None, },
      { id: "ipad-light", platform: IPadOS, variant: pad_light, store: None, },
    ],
  },
]

///|
/// A session on the iOS host, run as an iOS app on a Mac, bound to `target`.
fn bound(
  target : @protocol.Target?,
) -> (@webdriver.Session, @hostwire.Command) raise @webdriver.WireError {
  let runtime : @protocol.Runtime = {
    platform: "ipados",
    device_family: "mac",
    environment: Compatibility,
    os_version: "27.2",
  }
  @webdriver.Session::new(
    "s",
    {
      version: @protocol.profile_version,
      target,
      runtime,
      scenario: None,
      socket: false,
    },
    ios_catalogs,
  )
}

///|
fn message_of(f : () -> Unit raise @webdriver.WireError) -> (Json, String) {
  try {
    f()
    (Json::null(), "")
  } catch {
    @webdriver.WireError(_, why, _) as e =>
      match e.value() {
        Object(o) =>
          (
            {
              "error": o.get("error").unwrap_or(Json::null()),
              "data": o.get("data").unwrap_or(Json::null()),
            },
            why,
          )
        v => (v, why)
      }
  }
}

///|
test "a session bound to a target lists, opens and selects only its device's variants" {
  let ipad = @design.Platform::IPadOS.target()
  let iphone = @design.Platform::IOS.target()
  let listed = (target : @protocol.Target?) => {
    listed(ios_catalogs, target).map(s => s.1)
  }
  let pads = [@json.to_json(pad_light)]
  let phones = [@json.to_json(phone_light), @json.to_json(phone_dark)]
  assert_eq(listed(Some(ipad)), [pads, pads])
  assert_eq(listed(Some(iphone)), [phones, phones])
  // A target's `accept` does not change its device.
  assert_eq(listed(Some({ ..ipad, accept: Some([Device, Compatibility]), })), [
    pads, pads,
  ])
  // A session bound to none lists every variant the host draws.
  assert_eq(listed(None)[0], [..phones, ..pads])
  // Opened in its device's first variant, not the catalog's.
  let (pad, open) = bound(Some(ipad))
  assert_eq(pad.shown.variant, pad_light)
  assert_true(open is Open(variant=Some("ipad-light"), ..))
  let (phone, _) = bound(Some(iphone))
  assert_eq(phone.shown.variant, phone_light)
  let (any, _) = bound(None)
  assert_eq(any.shown.variant, phone_light)
  // Another device's variant is refused, naming the target and its device.
  let (error, why) = message_of(() => {
    ignore(
      pad.select(
        ios_catalogs,
        "empty",
        Some({ id: None, variant: phone_light, }),
      ),
    )
  })
  assert_eq(error, {
    "error": "invalid argument",
    "data": { "reason": "target-mismatch" },
  })
  assert_true(why.contains("ipados/ipad") && why.contains("iPhone"), msg=why)
  let (error, why) = message_of(() => {
    ignore(
      phone.select(
        ios_catalogs,
        "empty",
        Some({ id: None, variant: pad_light, }),
      ),
    )
  })
  assert_eq(error, {
    "error": "invalid argument",
    "data": { "reason": "target-mismatch" },
  })
  assert_true(why.contains("ios/iphone") && why.contains("iPad"), msg=why)
  // Its own device's variants are selected; an unbound session selects any.
  assert_eq(
    pad.select(ios_catalogs, "empty", Some({ id: None, variant: pad_light, })).shown.variant,
    pad_light,
  )
  assert_eq(
    phone.select(
      ios_catalogs,
      "empty",
      Some({ id: None, variant: phone_dark, }),
    ).commands[1],
    @webdriver.open("empty", ios_catalogs[0].variants[1]),
  )
  assert_eq(
    any.select(ios_catalogs, "empty", Some({ id: None, variant: pad_light, })).shown.variant,
    pad_light,
  )
}

///|
test "the app a session shows: the manifest's name, the package's Git origin and root" {
  assert_eq(
    @webdriver.app(
      named=Some("Pantry"),
      prototype="Pantry",
      dir=Some("/a/pantry"),
      root="/a/pantry",
      remote="git@github.com:o/pantry.git",
    ),
    {
      project: "Pantry",
      origin: "git@github.com:o/pantry.git",
      root: "/a/pantry",
    },
  )
}

///|
test "an app with no origin names its local repository as its origin or its package outside one" {
  assert_eq(
    @webdriver.app(
      named=Some("Pantry"),
      prototype="Pantry",
      dir=Some("/a/pantry"),
      root="/a/pantry",
      remote="",
    ),
    { project: "Pantry", origin: "file:///a/pantry", root: "/a/pantry", },
  )
  assert_eq(
    @webdriver.app(
      named=None,
      prototype="Tasks",
      dir=Some("/a/tasks"),
      root="",
      remote="",
    ),
    { project: "Tasks", origin: "file:///a/tasks", root: "", },
  )
}

///|
test "without a package the app is the host's reference prototype of tide-xcode's repository" {
  assert_eq(
    @webdriver.app(named=None, prototype="Tasks", dir=None, root="", remote=""),
    {
      project: "Tasks",
      origin: "https://github.com/sunfmin/tide-xcode.git",
      root: "",
    },
  )
}

///|
/// Two variants of a project's that only their text size tells apart.
let own : Array[@hostwire.Variant] = ["large", "accessibility3"].map(text_size => {
  id: "iphone-6.3-light-es-\{text_size}",
  platform: "iPhone",
  width: 393,
  height: 852,
  dark: false,
  text_size,
  locale: "es",
})

///|
test "a project's own variants replace its prototype's: each listed apart by its text size, selected by it, and drawn as captures draw it" {
  let host : @hostwire.Catalog = {
    abi: 2,
    prototype: "Habits",
    screens: [],
    variants: [{ ..own[0], id: "iphone-light", locale: "en_US", }],
    scenarios: [
      {
        id: "list",
        title: "List",
        screen: "list",
        ends: "list",
        steps: [],
        expect: [],
        failures: [],
        scroll: None,
      },
    ],
  }
  let catalogs = [@webdriver.Catalog::of(host, given=own)]
  assert_eq(listed(catalogs, Some(@design.Platform::IOS.target())), [
    (
      "list",
      own.map(v => {
        "locale": "es",
        "width": 393,
        "height": 852,
        "appearance": "light",
        "textCategory": Json::string(v.text_size),
        "id": Json::string(v.id),
      }),
    ),
  ])
  let (session, open) = @webdriver.Session::new(
    "s",
    asked(Json::null()),
    catalogs,
  )
  let drawn = (v : @hostwire.Variant) => {
    @hostwire.Command::Open(
      scenario="list",
      finished=Some(true),
      variant=None,
      restore=None,
      store=Some(v),
    )
  }
  assert_eq(open, drawn(own[0]))
  guard @webdriver.scenarios(catalogs, target=None)
    is { "scenarios": [{ "variants": Array(variants), .. }], .. } else {
    abort("no variants")
  }
  for i, v in variants {
    let (scenario, wanted) = session.selection({
      "scenario": "list",
      "variant": v,
    })
    let selected = session.select(catalogs, scenario, wanted)
    assert_eq(selected.commands, [Close, drawn(own[i])])
    session.selected(selected)
    // The state names the variant as the list does, wherever it is answered.
    let state = @json.to_json(session.state(provider="p", revision=1))
    assert_true(session.named(state) is { "variant": w, .. } && w == v)
    assert_true(
      session.named({ "state": state, "png": "" })
      is { "state": { "variant": w, .. }, "png": "", .. } &&
      w == v,
    )
    // A client on the generated bindings holds the profile's fields alone:
    // they name the same variant, and the state's fields answer it.
    let fields : @protocol.Variant = @json.from_json(v)
    assert_eq(fields.text_category, Some(own[i].text_size))
    assert_eq(
      session.select(catalogs, "list", Some({ id: None, variant: fields, })),
      selected,
    )
    assert_eq(session.state(provider="p", revision=1).variant, fields)
    // With none named, the one shown is kept.
    assert_eq(session.select(catalogs, "list", None).shown, selected.shown)
  }
  // Without a text size, the first the other fields fit, or the one its id
  // names; an id the fields do not fit, or a size not offered, names no
  // variant.
  let spanish : @protocol.Variant = {
    locale: "es",
    width: 393,
    height: 852,
    appearance: Light,
    text_category: None,
  }
  assert_eq(
    session.select(catalogs, "list", Some({ id: None, variant: spanish, })).commands[1],
    drawn(own[0]),
  )
  assert_eq(
    session.select(
      catalogs,
      "list",
      Some({ id: Some(own[1].id), variant: spanish, }),
    ).commands[1],
    drawn(own[1]),
  )
  let unfit : Array[@webdriver.Wanted] = [
    { id: Some(own[0].id), variant: { ..spanish, locale: "en", }, },
    { id: None, variant: { ..spanish, text_category: Some("xxLarge"), }, },
  ]
  for wanted in unfit {
    assert_eq(
      error_of(() => ignore(session.select(catalogs, "list", Some(wanted)))),
      {
        "error": "invalid argument",
        "data": { "reason": "unsupported-feature" },
      },
    )
  }
  // A variant its prototype declares says no text size.
  assert_eq(
    @webdriver.Catalog::of(host).variants.map(o => o.variant.text_category),
    [None],
  )
}

///|
/// iPhone Duo's displays as a project gives them, folded and unfolded, a
/// dark unfolded one, and an iPhone's.
let duo : Array[@hostwire.Variant] = [
  ("iphone-duo-outer-light", "iPhone Duo", 466.0, 678.0, false),
  ("iphone-duo-inner-light", "iPhone Duo", 669, 951, false),
  ("iphone-duo-inner-dark", "iPhone Duo", 669, 951, true),
  ("iphone-6.3-light", "iPhone", 669, 951, false),
].map(v => {
  id: v.0,
  platform: v.1,
  width: v.2,
  height: v.3,
  dark: v.4,
  text_size: "large",
  locale: "en",
})

///|
test "a fold shows the scene on its device's other display, its run, view and handles kept, and nothing else" {
  let host : @hostwire.Catalog = {
    abi: 2,
    prototype: "Habits",
    screens: [],
    variants: [],
    scenarios: [
      {
        id: "list",
        title: "List",
        screen: "list",
        ends: "list",
        steps: [],
        expect: [],
        failures: [],
        scroll: None,
      },
    ],
  }
  let catalogs = [@webdriver.Catalog::of(host, given=duo)]
  let (session, _) = @webdriver.Session::new("s", asked(Json::null()), catalogs)
  // Each as the scenarios list it, as a client hands it back.
  let wire = (i : Int32) => listed(catalogs, None)[0].1[i]
  let generation = session.generation
  for i in [1, 0, 1] {
    let (command, shown) = session.fold(catalogs, { "variant": wire(i) })
    assert_eq(command, Variant(variant=None, store=Some(duo[i])))
    session.folded(shown)
    assert_true(
      session.named(@json.to_json(session.state(provider="p", revision=1)))
      is { "variant": v, .. } &&
      v == wire(i),
    )
  }
  assert_eq(session.generation, generation)
  // Another appearance or another device is no fold, nor is a body without
  // a variant: Select shows those.
  let bodies : Array[Json] = [
    { "variant": wire(2) },
    { "variant": wire(3) },
    {},
  ]
  for body in bodies {
    assert_eq(error_of(() => ignore(session.fold(catalogs, body))), {
      "error": "invalid argument",
      "data": { "reason": "unsupported-feature" },
    })
  }
  assert_eq(@webdriver.route("POST", "/session/s/tide-xcode/fold"), {
    command: Fold,
    session: Some("s"),
    element: None,
  })
}
