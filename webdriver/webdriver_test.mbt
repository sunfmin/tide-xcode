///|
fn control(
  id : String,
  x : Int32,
  y : Int32,
  w : Int32,
  h : Int32,
) -> @hostwire.Control {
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
  assert_eq(@webdriver.to_wire(secret, "h").value, None)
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
  let mac : @hostwire.Variant = {
    id: "mac-dark",
    platform: "Mac",
    locale: "en",
    width: 1024,
    height: 720,
    dark: true,
    text_size: "large",
  }
  assert_true(
    @webdriver.wire_variant(mac)
    is Some({ id: "mac-dark", platform: MacOS, .. }),
  )
  for device in ["iPhone", "iPad"] {
    assert_true(
      @webdriver.wire_variant({ ..mac, platform: device, }) is Some(_),
    )
  }
  assert_eq(@webdriver.wire_variant({ ..mac, platform: "watch", }), None)
  assert_eq(@webdriver.wire_variant({ ..mac, platform: "", }), None)
}

///|
/// A 2 by 3 pixel PNG's first bytes: signature and IHDR.
let png_head : Bytes = b"\x89PNG\r\n\x1a\n\x00\x00\x00\x0dIHDR\x00\x00\x00\x02\x00\x00\x00\x03\x08\x06\x00\x00\x00"

///|
test "a capture carries its image's digest and pixel size beside the state it was drawn at" {
  let state : @protocol.SceneState = {
    provider: "p",
    session: "s",
    scenario: "a",
    variant: {
      locale: "en",
      width: 1,
      height: 1,
      appearance: Light,
      text_category: None,
    },
    generation: 1,
    revision: 1,
    frame: 3,
    observation: None,
  }
  let png = @base64.encode(png_head)
  let capture = @webdriver.capture(state, png)
  assert_eq((capture.pixel_width, capture.pixel_height), (2, 3))
  assert_eq(
    capture.digest,
    "sha256:" + @crypto.sha256(png_head).iter().map(b => b.to_hex()).join(""),
  )
  assert_eq(capture.state, state)
  assert_eq(refusal(() => @webdriver.capture(state, "aGVsbG8=") |> ignore), {
    "error": "unknown error",
    "data": Json::null(),
  })
}

///|
test "a target is read as the profile writes it, its accepted environments with it, else invalid argument" {
  assert_eq(
    @webdriver.target({ "platform": "ios", "deviceFamily": "iphone" }),
    { platform: "ios", device_family: "iphone", accept: None, },
  )
  assert_eq(
    @webdriver.target({
      "platform": "ios",
      "deviceFamily": "iphone",
      "accept": ["device", "compatibility"],
    }),
    {
      platform: "ios",
      device_family: "iphone",
      accept: Some([Device, Compatibility]),
    },
  )
  for
    wrong in [
      Json::object({ "platform": "ios" }),
      { "platform": "ios", "deviceFamily": "iphone", "accept": ["emulated"] },
    ] {
    assert_eq(refusal(() => @webdriver.target(wrong) |> ignore), {
      "error": "invalid argument",
      "data": { "reason": "unsupported-feature" },
    })
  }
}

///|
test "the iOS host's app on a Mac serves iPhone and iPad targets in compatibility mode, only to a client that accepts it" {
  let on_mac = @design.runtime(
    IOS,
    system="iPadOS 27.2",
    idiom="pad",
    on_mac=true,
  )
  let as_ios = { ..on_mac, platform: "ios", }
  assert_eq(@webdriver.runtimes(on_mac), [on_mac, as_ios])
  let opt_in = Some([@protocol.Environment::Device, Compatibility])
  let iphone : @protocol.Target = {
    platform: "ios",
    device_family: "iphone",
    accept: opt_in,
  }
  let ipad : @protocol.Target = {
    platform: "ipados",
    device_family: "ipad",
    accept: opt_in,
  }
  assert_eq(@webdriver.bind(on_mac, Some(iphone)), as_ios)
  assert_eq(@webdriver.bind(on_mac, Some(ipad)), on_mac)
  assert_eq(@webdriver.bind(on_mac, None), on_mac)
  for
    refused in [
      { ..iphone, accept: None, },
      { ..ipad, accept: Some([Device, Simulator]), },
      { platform: "macos", device_family: "mac", accept: opt_in, },
    ] {
    let (code, message, data) = try {
      @webdriver.bind(on_mac, Some(refused)) |> ignore
      abort("\{@json.to_json(refused).stringify()} was served")
    } catch {
      @webdriver.WireError(code, message, data) => (code, message, data)
    }
    assert_eq(code, SessionNotCreated)
    assert_eq(
      data.map(d => (d.reason, d.runtimes)),
      Some((TargetUnavailable, Some([on_mac, as_ios]))),
    )
    assert_true(message.contains(@design.a(refused.device_family)))
    assert_true(message.contains("(compatibility, 27.2)"))
    assert_true(message.contains("accepts compatibility mode"))
  }
}

///|
test "a device runtime serves its own target alone, and a target switch is refused" {
  let iphone = @design.runtime(
    IOS,
    system="iOS 27.2",
    idiom="phone",
    on_mac=false,
  )
  assert_eq(@webdriver.runtimes(iphone), [iphone])
  let target : @protocol.Target = {
    platform: "ios",
    device_family: "iphone",
    accept: None,
  }
  assert_eq(@webdriver.bind(iphone, Some(target)), iphone)
  assert_eq(
    refusal(() => {
      @webdriver.bind(iphone, Some({ ..target, device_family: "ipad", }))
      |> ignore
    }),
    {
      "error": "session not created",
      "data": {
        "reason": "target-unavailable",
        "runtimes": [@json.to_json(iphone)],
      },
    },
  )
  assert_eq(refusal(() => raise @webdriver.target_switch(None)), {
    "error": "invalid argument",
    "data": { "reason": "target-switch" },
  })
}

///|
test "a wheel's deltas are whole points, and its container is the smallest scrollable control under it" {
  let wheel = fn(dy : Json) -> Json {
    {
      "actions": [
        {
          "type": "wheel",
          "id": "w",
          "actions": [
            { "type": "scroll", "x": 1, "y": 2, "deltaX": 0, "deltaY": dy },
          ],
        },
      ],
    }
  }
  assert_eq(@webdriver.steps(wheel(112)), [
    Scroll(x=1, y=2, dx=0, dy=112, origin=None),
  ])
  assert_eq(refusal(() => @webdriver.steps(wheel(0.5)) |> ignore), {
    "error": "invalid argument",
    "data": { "reason": "unsupported-feature" },
  })
  let feed = { ..control("feed", 0, 100, 100, 100), traits: ["scrollable"], }
  let inner = { ..control("inner", 0, 100, 50, 50), traits: ["scrollable"], }
  let controls = [feed, inner, control("row", 0, 120, 100, 20)]
  assert_eq(@webdriver.scroll_container(controls, 10, 120), Some("inner"))
  assert_eq(@webdriver.scroll_container(controls, 80, 180), Some("feed"))
  assert_eq(@webdriver.scroll_container(controls, 10, 10), None)
  assert_eq(@webdriver.scroll_action(Some("feed"), 0, 112), {
    kind: Scroll,
    semantic_id: Some("feed"),
    text: None,
    delta_x: Some(0),
    delta_y: Some(112),
    redacted: false,
  })
}

///|
test "the iOS host's app on a Mac serves only the platforms its project declares" {
  let on_mac = @design.runtime(
    IOS,
    system="iPadOS 27.2",
    idiom="pad",
    on_mac=true,
  )
  let as_ios = { ..on_mac, platform: "ios", }
  let runtimes = (declared : Array[@design.Platform]) => {
    @webdriver.runtimes(on_mac, declared~)
  }
  assert_eq(runtimes([IPadOS, MacOS]), [on_mac])
  assert_eq(runtimes([IOS, MacOS]), [as_ios])
  assert_eq(runtimes([IOS, IPadOS, MacOS]), [on_mac, as_ios])
  // A package that is no project declares nothing, and is served as it was.
  assert_eq(@webdriver.runtimes(on_mac), [on_mac, as_ios])
  let iphone : @protocol.Target = {
    platform: "ios",
    device_family: "iphone",
    accept: Some([Device, Compatibility]),
  }
  assert_eq(
    @webdriver.bind(on_mac, Some(iphone), declared=[IOS, MacOS]),
    as_ios,
  )
  let (code, message, data) = try {
    @webdriver.bind(on_mac, Some(iphone), declared=[IPadOS, MacOS]) |> ignore
    abort("an iPhone target was served by an iPad and Mac project")
  } catch {
    @webdriver.WireError(code, message, data) => (code, message, data)
  }
  assert_eq(code, SessionNotCreated)
  assert_eq(
    data.map(d => (d.reason, d.runtimes)),
    Some((TargetUnavailable, Some([on_mac]))),
  )
  assert_true(message.contains("declares iPadOS and macOS"))
  guard @webdriver.status("tide-xcode/2", on_mac, declared=[IPadOS, MacOS])
    is Object(status) else {
    abort("Status is no object")
  }
  assert_eq(status.get("moonlight:runtimes"), Some(@json.to_json([on_mac])))
}
