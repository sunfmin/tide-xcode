///|
test "the service keeps and replaces a project's endpoints of the live pool, of any version, and never a worker's" {
  let runs_on = (runtime : @protocol.Runtime) => {
    @webdriver.registration(
      "http://127.0.0.1:52001",
      pid=42,
      provider="tide-xcode/1",
      measured=runtime,
      app=None,
      package_dir=Some("/p/Todo"),
      started="2026-12-15T08:00:00Z",
    )
  }
  let mac = runs_on({
    platform: "macos",
    device_family: "mac",
    environment: Device,
    os_version: "27.2",
  })
  let tool = "tide-xcode/2"
  assert_true(is_live({ it: mac, pool: Live, }, "/p/Todo", tool))
  assert_true(is_live({ it: mac, pool: Live, }, "/p/Todo", tool, host=MacOS))
  assert_false(is_live({ it: mac, pool: Live, }, "/p/Todo", tool, host=IOS))
  assert_false(is_live({ it: mac, pool: Live, }, "/p/Other", tool))
  assert_false(is_live({ it: mac, pool: Host, }, "/p/Todo", tool))
  assert_false(is_live({ it: mac, pool: Live, }, "/p/Todo", "other/2"))
}
