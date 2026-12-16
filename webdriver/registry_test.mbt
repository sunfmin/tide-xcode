///|
/// An endpoint of `provider` on the iOS host's app on a Mac, for the project
/// at /p/Todo.
fn ios_endpoint(provider : String) -> @protocol.Registration {
  @webdriver.registration(
    "http://127.0.0.1:52001",
    pid=42,
    provider~,
    measured={
      platform: "ipados",
      device_family: "mac",
      environment: Compatibility,
      os_version: "27.2",
    },
    app=Some({ project: "Todo", origin: "file:///p/Todo", root: "", }),
    package_dir=Some("/p/Todo"),
    started="2026-12-15T08:00:00Z",
  )
}

///|
test "the registry is under XDG_STATE_HOME when that is absolute, else under the home, else nowhere" {
  let home = "/h/.local/state/moonlight-protocol/providers"
  assert_eq(
    @webdriver.registry({ "XDG_STATE_HOME": "/s", "HOME": "/h" }),
    Some("/s/moonlight-protocol/providers"),
  )
  for state in ["", "state"] {
    assert_eq(
      @webdriver.registry({ "XDG_STATE_HOME": state, "HOME": "/h" }),
      Some(home),
    )
  }
  assert_eq(@webdriver.registry({ "HOME": "/h" }), Some(home))
  assert_eq(@webdriver.registry({}), None)
}

///|
test "an endpoint's file is named by its pid and port and reads back; one off loopback is none" {
  let it = ios_endpoint("tide-xcode/2")
  assert_eq(@webdriver.file_name(it), "42-52001.json")
  let text = (r : @protocol.Registration) => @json.to_json(r).stringify()
  let live : @webdriver.Announced = { it, pool: Live, }
  assert_eq(@webdriver.registered(@json.to_json(live).stringify()), Some(live))
  assert_eq(
    @webdriver.registered(text(it)),
    Some({ it, pool: Host, }),
    msg="an older tide-xcode's names no pool",
  )
  for
    url in [
      "http://localhost:52001", "http://127.0.0.1:", "http://127.0.0.1:1@evil.example",
      "http://127.0.0.1:52001/x", "https://127.0.0.1:52001",
    ] {
    assert_eq(@webdriver.registered(text({ ..it, url, })), None)
  }
  assert_eq(@webdriver.registered(text({ ..it, pid: 0, })), None)
  assert_eq(@webdriver.registered("{"), None)
}

///|
test "a provider runs as its file says only when its Status names it and its profile" {
  let it = ios_endpoint("tide-xcode/2")
  let says = (provider : String, profile : String) => {
    @webdriver.is_answered_by(
      it,
      "{\"value\":{\"moonlight:provider\":\"\{provider}\",\"moonlight:profiles\":[\"\{profile}\"]}}",
    )
  }
  assert_true(says("tide-xcode/2", it.profile))
  assert_false(says("tide-xcode/1", it.profile))
  assert_false(says("tide-xcode/2", "0.9"))
  assert_false(@webdriver.is_answered_by(it, ""))
}

///|
test "live reuses its own version's endpoint of the project and host, replaces another version's and leaves every other" {
  let stands = (
    provider : String,
    package_dir : String,
    host : @design.Platform,
    pool : @design.Pool,
  ) => {
    let announced : @webdriver.Announced = { it: ios_endpoint(provider), pool, }
    announced.standing(package_dir~, host~, pool=Live, provider="tide-xcode/2")
  }
  assert_eq(stands("tide-xcode/2", "/p/Todo", IOS, Live), Reuse)
  assert_eq(stands("tide-xcode/2", "/p/Todo", IOS, Host), Other)
  assert_eq(stands("tide-xcode/1", "/p/Todo", IOS, Host), Replace)
  assert_eq(stands("tide-xcode/2", "/p/Todo", MacOS, Live), Other)
  assert_eq(stands("tide-xcode/1", "/p/Other", IOS, Live), Other)
  assert_eq(stands("device-farm/2", "/p/Todo", IOS, Live), Other)
  // The macOS host takes no identifier: whichever pool it names is reused.
  let mac : @webdriver.Announced = {
    it: {
      ..ios_endpoint("tide-xcode/2"),
      runtimes: [
        @design.runtime(MacOS, system="27.2", idiom="mac", on_mac=false),
      ],
    },
    pool: Host,
  }
  assert_eq(
    mac.standing(
      package_dir="/p/Todo",
      host=MacOS,
      pool=Live,
      provider="tide-xcode/2",
    ),
    Reuse,
  )
}

///|
test "a project's endpoint registers the runtimes of the platforms it declares alone" {
  let measured : @protocol.Runtime = {
    platform: "ipados",
    device_family: "mac",
    environment: Compatibility,
    os_version: "27.2",
  }
  let registered = (declared : Array[@design.Platform]) => {
    @webdriver.registration(
      "http://127.0.0.1:52001",
      pid=42,
      provider="tide-xcode/2",
      measured~,
      declared~,
      app=None,
      package_dir=Some("/p/Todo"),
      started="2026-12-15T08:00:00Z",
    ).runtimes.map(r => r.platform)
  }
  assert_eq(registered([IPadOS, MacOS]), ["ipados"])
  assert_eq(registered([IOS, MacOS]), ["ios"])
  assert_eq(registered([IOS, IPadOS, MacOS]), ["ipados", "ios"])
}
