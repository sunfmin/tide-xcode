///|
test "each state directory has a list and an agent of its own, the default one the plain label" {
  let of = (env : Map[String, String]) => @live.Place::of(env).unwrap()
  let mine = of({ "HOME": "/h" })
  assert_eq(mine.root, "/h/.local/state/tide-xcode/live")
  assert_eq(mine.label, "com.github.sunfmin.tide-xcode")
  assert_eq(
    mine.agent,
    "/h/Library/LaunchAgents/com.github.sunfmin.tide-xcode.plist",
  )
  assert_eq(of({ "HOME": "/h", "XDG_STATE_HOME": "/h/.local/state" }), mine)
  let a = of({ "HOME": "/h", "XDG_STATE_HOME": "/a" })
  let b = of({ "HOME": "/h", "XDG_STATE_HOME": "/b" })
  assert_eq(a.root, "/a/tide-xcode/live")
  assert_true(a.label != b.label && a.label != mine.label)
  assert_true(a.agent.contains(a.label))
  assert_true(@live.Place::of({ "XDG_STATE_HOME": "/a" }) is None)
}

///|
test "the agent's definition runs the service by its installed path, on a PATH of its own, for its own list" {
  let of = (env : Map[String, String]) => @live.Place::of(env).unwrap()
  let text = of({ "HOME": "/h", "PATH": "/person/bin" }).definition(
    "/h/homebrew/bin/tide-xcode",
  )
  assert_true(
    text.contains(
      "<string>/h/homebrew/bin:/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin</string>",
    ),
    msg=text,
  )
  assert_true(text.contains("<string>/h/homebrew/bin/tide-xcode</string>"))
  assert_false(text.contains("XDG_STATE_HOME"))
  let own = of({ "HOME": "/h", "XDG_STATE_HOME": "/a&b" }).definition("/x/t")
  assert_true(own.contains("<string>/a&amp;b</string>"), msg=own)
}

///|
test "a listed project and its condition read back from their files" {
  let it : @live.Listed = { project: "/p", unbind: true, asked: 1.0e12, }
  assert_eq(@json.from_json(ToJson::to_json(it)), it)
  for unread in [None, Some("no")] {
    let c : @live.Condition = {
      asked: 2,
      unread,
      down: [{ host: "ios", why: "why", }],
    }
    assert_eq(@json.from_json(@json.parse(ToJson::to_json(c).stringify())), c)
  }
}

///|
test "an endpoint that keeps failing waits twice as long each time, at most ten minutes" {
  let waits = []
  let mut last = 0
  for _ in 0..<12 {
    last = @live.next_wait(last)
    waits.push(last / 1000)
  }
  assert_eq(waits, [1, 2, 4, 8, 16, 32, 64, 128, 256, 512, 600, 600])
}
