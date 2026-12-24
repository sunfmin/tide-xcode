///|
fn mark(
  phase : @hostwire.Phase,
  at : Double,
  of? : String,
  drawn? : Int32,
  crash? : String,
) -> @hostwire.Mark {
  { phase, of, at, drawn, total: drawn.map(_ => 120), crash, }
}

///|
/// An iPhone and iPad run: the iPad's simulator is leased, waiting for the
/// pool, once the iPhone's has drawn; the iOS host's app is waited for while
/// another run builds it. A product marked again is still one build.
let run : Array[@hostwire.Mark] = [
  mark(Lease, 0.1, of="iPhone"),
  mark(Build, 17.1, of="TodoScenes"),
  mark(Wait, 30.0, of="the build of tide-ios-host"),
  mark(Build, 40.0, of="tide-ios-host"),
  mark(Build, 41.0, of="tide-ios-host"),
  mark(Draw, 60.2),
  mark(Draw, 62.0, drawn=0),
  mark(Draw, 63.0, drawn=1),
  mark(Lease, 63.1, of="iPad"),
  mark(Build, 90.1, of="TodoScenes"),
  mark(Draw, 91.1),
  mark(Draw, 92.0, drawn=2),
  mark(Draw, 93.0, drawn=3),
  mark(Draw, 102.1, drawn=119),
  mark(Draw, 103.0, drawn=120),
]

///|
test "a run is told as it goes: each phase begun and ended, the captures counted at most every 10 s" {
  let telling = @hostwire.Telling::new("iOS")
  let said = []
  for m in run {
    said.append(telling.hear(m))
  }
  said.append(telling.end(104.5, failed=false))
  assert_eq(said, [
    "iOS: leasing an iPhone simulator", "iOS: leased an iPhone simulator in 17 s",
    "iOS: building TodoScenes", "iOS: built TodoScenes in 12.9 s", "iOS: waiting for the build of tide-ios-host, which other runs hold",
    "iOS: waited 10 s for the build of tide-ios-host", "iOS: building tide-ios-host",
    "iOS: built tide-ios-host in 20.2 s", "iOS: drawing", "iOS: 0 of 120 captures drawn",
    "iOS: drew for 2.9 s, 1 of 120 captures drawn", "iOS: leasing an iPad simulator",
    "iOS: leased an iPad simulator in 27 s", "iOS: building TodoScenes", "iOS: built TodoScenes in 1 s",
    "iOS: drawing", "iOS: 2 of 120 captures drawn", "iOS: 119 of 120 captures drawn",
    "iOS: drew for 13.4 s, 120 of 120 captures drawn",
  ])
  assert_eq(@hostwire.Telling::new("macOS").end(3.24, failed=true), [
    "macOS: failed after 3.2 s",
  ])
}

///|
test "a crash is told at once, whatever was told of the captures last" {
  let telling = @hostwire.Telling::new("mac")
  let said = []
  for
    m in [
      mark(Draw, 1.0, drawn=0),
      mark(Draw, 1.2, crash="scenario list, variant mac, Mac: crashed"),
      mark(Draw, 2.0, drawn=1),
    ] {
    said.append(telling.hear(m))
  }
  assert_eq(said, [
    "mac: drawing", "mac: 0 of 120 captures drawn", "mac: scenario list, variant mac, Mac: crashed",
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
