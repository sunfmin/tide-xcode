///|
fn mark(
  phase : @hostwire.Phase,
  at : Double,
  of? : String,
  drawn? : Int32,
) -> @hostwire.Mark {
  { phase, of, at, drawn, total: drawn.map(_ => 120), }
}

///|
/// An iPhone and iPad run: the iPad's simulator boots, and is waited for,
/// once the iPhone's has drawn.
let run : Array[@hostwire.Mark] = [
  mark(Boot, 0.1, of="tide-xcode iPhone"),
  mark(Build, 17.1, of="TodoScenes"),
  mark(Build, 40.0, of="tide-ios-host"),
  mark(Draw, 60.2),
  mark(Draw, 62.0, drawn=0),
  mark(Draw, 63.0, drawn=1),
  mark(Boot, 63.1, of="tide-xcode iPad"),
  mark(Wait, 70.1, of="tide-xcode iPad"),
  mark(Build, 90.1, of="TodoScenes"),
  mark(Draw, 91.1),
  mark(Draw, 92.0, drawn=2),
  mark(Draw, 93.0, drawn=3),
  mark(Draw, 102.1, drawn=119),
  mark(Draw, 103.0, drawn=120),
]

///|
test "a run's phases add up to its seconds, each from its mark to the next" {
  assert_eq(@hostwire.Phases::of(run, 104.5), {
    build: 44.1,
    boot: 24.1,
    wait: 20.0,
    draw: 16.3,
  })
  // One that ended before it marked anything never got past its build.
  assert_eq(@hostwire.Phases::of([], 3.2), {
    build: 3.2,
    boot: 0.0,
    wait: 0.0,
    draw: 0.0,
  })
  // A mark past the run's end, by the two clocks' difference, adds nothing.
  assert_eq(
    @hostwire.Phases::of([mark(Build, 0.0), mark(Draw, 5.1)], 5.0).draw,
    0.0,
  )
}

///|
test "a run is told as it goes: each phase begun and ended, the captures counted at most every 10 s" {
  let telling = @hostwire.Telling::new("iOS")
  let said = []
  for m in run {
    said.append(telling.hear(m))
  }
  said.append(telling.end(104.5, failed=false))
  assert_eq(said, [
    "iOS: booting the simulator tide-xcode iPhone", "iOS: booted the simulator tide-xcode iPhone in 17 s",
    "iOS: building TodoScenes", "iOS: built TodoScenes in 22.9 s", "iOS: building tide-ios-host",
    "iOS: built tide-ios-host in 20.2 s", "iOS: drawing", "iOS: 0 of 120 captures drawn",
    "iOS: drew for 2.9 s, 1 of 120 captures drawn", "iOS: booting the simulator tide-xcode iPad",
    "iOS: booted the simulator tide-xcode iPad in 7 s", "iOS: waiting for the simulator tide-xcode iPad, which another run holds",
    "iOS: has the simulator tide-xcode iPad, after 20 s", "iOS: building TodoScenes",
    "iOS: built TodoScenes in 1 s", "iOS: drawing", "iOS: 2 of 120 captures drawn",
    "iOS: 119 of 120 captures drawn", "iOS: drew for 13.4 s, 120 of 120 captures drawn",
  ])
  assert_eq(@hostwire.Telling::new("macOS").end(3.24, failed=true), [
    "macOS: failed after 3.2 s",
  ])
}

///|
test "marks are read among what else a log holds, a line half written none yet" {
  let whole = "{\"at\":1.5,\"phase\":\"draw\"}"
  assert_eq(
    @hostwire.marks(
      "Building\n\{whole}\n{\"fault\":\"module_abi\"}\n{\"at\":2,\"phase\":\"dr",
    ),
    [mark(Draw, 1.5)],
  )
}
