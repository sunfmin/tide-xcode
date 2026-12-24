///|
/// The `mac_title_bar` findings on a Mac window of 100 points by 80 under a
/// title bar 52 tall: its picture's ground is `ground`, its bar `bar`, drawn
/// `wide` points across, the host telling `cleared` of it. With `foot`, a
/// window with no toolbar, whose bar the host told ends there.
fn title_bar(
  bar : (Int32, Int32, Int32),
  ground : (Int32, Int32, Int32),
  cleared? : Bool,
  foot? : Double,
  wide~ : Int32 = 100,
  appearance~ : String = "light",
  platform~ : String = "macOS",
  above~ : Double = 0.0,
  sheet~ : Bool = false,
) -> Array[@review.Found] raise {
  let elements = if foot is None {
    [el("toolbar", "toolbar", [0, 0, 100, 52])]
  } else {
    [el("ground", "container", [0, 0, 100, 80])]
  }
  if sheet {
    elements.push(el("sheet", "container", [20, 52, 60, 20]))
  }
  guard capture(
      "list",
      "detail",
      elements,
      platform~,
      host=if platform == "macOS" { "macOS" } else { "iOS" },
      appearance~,
      size="100x80",
    )
    is Object(o) else {
    fail("no capture")
  }
  o["image"] = "detail.png"
  if cleared is Some(cleared) {
    o["bar_cleared"] = Json::boolean(cleared)
  }
  if foot is Some(foot) {
    o["bar_foot"] = Json::number(foot)
  }
  if above > 0.0 {
    o["beyond"] = { "above": Json::number(above), "below": 0 }
  }
  let e = evidence("r1", [Json::object(o)])
  let drawn = picture(ground, [
    ((0, 0, wide * 2, (foot.unwrap_or(52.0) * 2.0).to_int()), bar),
  ])
  let e = e.read_off(e.pictured().map(c => c.read_off(drawn)))
  @review.run(e.captures(), [], system()).filter(f => {
    f.finding().key().has_prefix("mac_title_bar:")
  })
}

///|
test "mac_title_bar: the system's bar over the app's own ground warns, light and dark, told by the host or by its grey, and the fix names both modifiers" {
  // Ummira's floor and Kuein's table, light and dark.
  for
    shown in [
      ("light", (0xF7, 0xEF, 0xED), (0xA0, 0x47, 0x2B)),
      ("dark", (0x21, 0x1E, 0x1D), (0x43, 0x20, 0x0F)),
      ("light", (0xF6, 0xEF, 0xE4), (0xED, 0xDF, 0xC9)),
      ("dark", (0x23, 0x1E, 0x1B), (0x2A, 0x1F, 0x18)),
    ] {
    let (appearance, bar, ground) = shown
    assert_eq(title_bar(bar, ground, appearance~).length(), 1)
    assert_eq(title_bar(bar, ground, appearance~, cleared=false).length(), 1)
  }
  let found = title_bar((0xF7, 0xEF, 0xED), (0xA0, 0x47, 0x2B))[0].finding()
  assert_eq(found.key(), "mac_title_bar:list/detail")
  let said = ToJson::to_json(found).stringify()
  for
    words in [
      "\"severity\":\"warning\"", "ClearTitlebar", "DarkTitlebar", "tide-xcode help layout",
    ] {
    assert_true(said.contains(words), msg=said)
  }
}

///|
test "mac_title_bar: a bar the app cleared, the drawing's own edge, a window on the system's ground and a band of half the window do not" {
  let pale = (0xF7, 0xEF, 0xED)
  let clay = (0xA0, 0x47, 0x2B)
  // Cleared: a pale ground of the app's over a frame it draws.
  assert_eq(title_bar(pale, clay, cleared=true), [])
  // Kelir's red hem under its cleared bar, in evidence that does not tell.
  assert_eq(title_bar((0xE6, 0xC5, 0x84), (0x9C, 0x2A, 0x1B)), [])
  // The bar the ground's own color, or a shade no one sees.
  assert_eq(title_bar(clay, clay), [])
  assert_eq(title_bar(pale, (0xF5, 0xED, 0xEB)), [])
  // The system's window, light and dark.
  assert_eq(title_bar((0xF0, 0xF0, 0xF0), (255, 255, 255)), [])
  assert_eq(
    title_bar((0x2E, 0x2E, 0x2E), (0x1E, 0x1E, 0x1E), appearance="dark"),
    [],
  )
  // Most of the window's width, and half of it.
  assert_eq(title_bar(pale, clay, wide=60).length(), 1)
  assert_eq(title_bar(pale, clay, wide=50), [])
  // Content scrolled under the bar, a sheet over the window, an iPad's bar.
  assert_eq(title_bar(pale, clay, above=24.0), [])
  assert_eq(title_bar(pale, clay, sheet=true), [])
  assert_eq(title_bar(pale, clay, platform="iPadOS"), [])
}

///|
test "mac_title_bar: a window with no toolbar item is judged by the bar's foot its host tells" {
  // A concept's sketch: a bare view on its own ground.
  let (bar, ground) = ((249, 248, 246), (219, 214, 204))
  assert_eq(title_bar(bar, ground, cleared=false, foot=32.0).length(), 1)
  // With `ClearTitlebar`, an edge there is the drawing's own.
  assert_eq(title_bar(bar, ground, cleared=true, foot=32.0), [])
}
