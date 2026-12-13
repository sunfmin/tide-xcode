///|
fn control(
  id : String,
  x : Int32,
  y : Int32,
  w : Int32,
  h : Int32,
) -> @webdriver.HostControl {
  {
    id,
    role: "row",
    label: id,
    value: None,
    traits: ["row"],
    rect: { x, y, width: w, height: h, },
  }
}

///|
/// The error code and data `f` is refused with, as the wire writes them;
/// `null` when it is not refused.
fn refusal(f : () -> Unit raise @webdriver.WireError) -> Json {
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
test "a path is routed to its command, its session and its element decoded" {
  let routed = @webdriver.route(
    "POST", "/session/abc/element/abc.g1.0.row%3A42/click",
  )
  assert_eq(routed.command, ElementClick)
  assert_eq(routed.session, Some("abc"))
  assert_eq(routed.element, Some("abc.g1.0.row:42"))
  assert_eq(
    @webdriver.route("GET", "/session/abc/moonlight/inspect").command,
    Extension(Inspect),
  )
  assert_eq(
    @webdriver.route("POST", "/session/abc/url").command,
    Unsupported("Navigate To"),
  )
  assert_eq(refusal(() => ignore(@webdriver.route("GET", "/nowhere"))), {
    "error": "unknown command",
    "data": Json::null(),
  })
}

///|
test "a handle names its session, generation and occurrence, and reads back" {
  let handle : @webdriver.Handle = {
    session: "s",
    generation: 3,
    nth: 1,
    semantic_id: "a.b/c%d",
  }
  assert_eq(@webdriver.Handle::parse(handle.to_string()), Some(handle))
  assert_eq(@webdriver.Handle::parse("nonsense"), None)
}

///|
test "another session's handle is foreign, an earlier generation's stale" {
  let text = "s.g1.0.name"
  assert_eq(
    @webdriver.resolve(text, session="s", generation=1).semantic_id,
    "name",
  )
  assert_eq(
    refusal(() => ignore(@webdriver.resolve(text, session="t", generation=1))),
    { "error": "no such element", "data": { "reason": "foreign-handle" } },
  )
  assert_eq(
    refusal(() => ignore(@webdriver.resolve(text, session="s", generation=2))),
    {
      "error": "stale element reference",
      "data": { "reason": "stale-generation", "generation": 2 },
    },
  )
}

///|
test "a pointer lands on the smallest control under it, and an ID's occurrences are counted" {
  let controls = [
    control("list", 0, 0, 390, 800),
    control("row:7", 0, 436, 390, 56),
    control("twin", 16, 500, 170, 44),
    control("twin", 204, 500, 170, 44),
  ]
  assert_eq(@webdriver.hit_test(controls, 10, 446), 1)
  assert_eq(@webdriver.hit_test(controls, 210, 510), 3)
  assert_eq(@webdriver.nth_of(controls, 3), 1)
  assert_eq(@webdriver.find_nth(controls, "twin", 1), Some(3))
  assert_eq(
    refusal(() => {
      ignore(@webdriver.locate_one(controls, "moonlight:semantic-id", "twin"))
    }),
    {
      "error": "invalid selector",
      "data": { "reason": "ambiguous-target", "matches": 2 },
    },
  )
  assert_eq(refusal(() => ignore(@webdriver.hit_test(controls, 1000, 1000))), {
    "error": "no such element",
    "data": { "reason": "missing-target" },
  })
}

///|
test "secure text is never in an action record" {
  let secret = {
    ..control("secret", 16, 160, 358, 44),
    traits: ["textField", "secure"],
    value: Some("hunter2"),
  }
  let action = @webdriver.action(Type, secret, Some("hunter2"))
  assert_eq(action.text, None)
  assert_true(action.redacted)
  assert_eq(secret.text(), "")
  assert_eq(secret.to_wire("h").value, None)
}

///|
test "perform actions reads moves, releases, keys and scrolls in order" {
  let steps = @webdriver.steps({
    "actions": [
      {
        "type": "pointer",
        "id": "p",
        "actions": [
          { "type": "pointerMove", "x": 10, "y": 446 },
          { "type": "pointerDown", "button": 0 },
          { "type": "pointerUp", "button": 0 },
        ],
      },
      {
        "type": "key",
        "id": "k",
        "actions": [
          { "type": "keyDown", "value": "a" },
          { "type": "keyUp", "value": "a" },
        ],
      },
      {
        "type": "wheel",
        "id": "w",
        "actions": [
          { "type": "scroll", "x": 1, "y": 2, "deltaX": 0, "deltaY": 300 },
        ],
      },
    ],
  })
  assert_eq(steps, [
    PointerMove(x=10, y=446, origin=None),
    PointerUp,
    Key("a"),
    Scroll(x=1, y=2, dx=0, dy=300, origin=None),
  ])
}

///|
test "the endpoint offers a variant of a platform whose host is driven here, never one of a device no table names" {
  let mac : Json = {
    "id": "mac-dark",
    "platform": "Mac",
    "locale": "en",
    "width": 1024,
    "height": 720,
    "dark": true,
  }
  assert_true(@webdriver.wire_variant(mac) is Some(("mac-dark", _)))
  guard mac is Object(o) else { abort("an object") }
  for device in ["iPhone", "iPad"] {
    let mobile = o.copy()
    mobile["platform"] = Json::string(device)
    assert_true(@webdriver.wire_variant(Json::object(mobile)) is Some(_))
  }
  let watch = o.copy()
  watch["platform"] = Json::string("watch")
  assert_eq(@webdriver.wire_variant(Json::object(watch)), None)
  let unnamed = o.copy()
  unnamed.remove("platform")
  assert_eq(@webdriver.wire_variant(Json::object(unnamed)), None)
}
