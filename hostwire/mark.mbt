///|
/// What a run of the host is doing (`Mark.Phase`).
#derive(Eq, Debug)
pub(all) enum Phase {
  /// `swift build` of a product.
  Build
  /// A kept simulator booting.
  Boot
  /// A kept simulator in use by another run.
  Wait
  /// The app launched, and its captures drawn.
  Draw
}

///|
pub impl ToJson for Phase with fn to_json(self) {
  match self {
    Build => "build"
    Boot => "boot"
    Wait => "wait"
    Draw => "draw"
  }
}

///|
pub impl @json.FromJson for Phase with fn from_json(json, path) {
  match json {
    String("build") => Build
    String("boot") => Boot
    String("wait") => Wait
    String("draw") => Draw
    _ => raise path.error("a phase is build, boot, wait or draw")
  }
}

///|
/// Where a run of the host is (`Mark`), a line of its log each time it
/// begins a phase and after each capture: the product or simulator it is
/// `of`, the seconds since the run began, and the captures drawn of the
/// total. A phase lasts until a mark of another.
#derive(Eq, Debug, ToJson, FromJson)
pub(all) struct Mark {
  phase : Phase
  of : String?
  at : Double
  drawn : Int32?
  total : Int32?
}

///|
/// The marks in `said`, a host's log, in order. A last line still being
/// written is none yet.
pub fn marks(said : String) -> Array[Mark] {
  let found = []
  for line in said.split("\n") {
    let line = line.trim()
    guard line.has_prefix("{") else { continue }
    let mark : Mark? = Some(read(line.to_owned(), "the host's mark")) catch {
      _ => None
    }
    if mark is Some(m) {
      found.push(m)
    }
  }
  found
}

///|
/// The seconds of a host's run by what it was doing; they add up to the
/// run's.
#derive(Eq, Debug, ToJson)
pub(all) struct Phases {
  build : Double
  boot : Double
  wait : Double
  draw : Double
}

///|
/// How a run of `seconds` that left `marks` divides: each phase from its
/// mark to the next, what came before the first mark the first's. A run that
/// left none never got past its build. In tenths, as `seconds` is, so no
/// rounding loses any.
pub fn Phases::of(marks : Array[Mark], seconds : Double) -> Phases {
  let tenths = (s : Double) => (s * 10.0).round().to_int()
  let end = tenths(seconds)
  let mut build = 0
  let mut boot = 0
  let mut wait = 0
  let mut draw = 0
  let mut phase = if marks is [first, ..] { first.phase } else { Build }
  let mut since = 0
  let spend = (until : Int32) => {
    let until = until.clamp(min=since, max=end)
    match phase {
      Build => build += until - since
      Boot => boot += until - since
      Wait => wait += until - since
      Draw => draw += until - since
    }
    since = until
  }
  for mark in marks {
    if mark.phase != phase {
      spend(tenths(mark.at))
      phase = mark.phase
    }
  }
  spend(end)
  let seconds = (tenths : Int32) => tenths.to_double() / 10.0
  {
    build: seconds(build),
    boot: seconds(boot),
    wait: seconds(wait),
    draw: seconds(draw),
  }
}

///|
/// The fewest seconds between two counts of the captures drawn that
/// `Telling` gives.
let count_every : Double = 10.0

///|
/// A host's run told to a person as its marks come: what it begins and has
/// ended, and how many captures are drawn, at most once in `count_every`
/// seconds.
pub struct Telling {
  /// What each line begins with.
  priv name : String
  /// The mark that began what the host is doing.
  priv mut doing : Mark?
  /// The last count of captures heard, and when one was last told.
  priv mut drawn : String
  priv mut told : Double?
}

///|
pub fn Telling::new(name : String) -> Telling {
  { name, doing: None, drawn: "", told: None, }
}

///|
/// The lines to say on `mark`, the host's next.
pub fn Telling::hear(self : Telling, mark : Mark) -> Array[String] {
  let lines = []
  let of = mark.of.unwrap_or("")
  if !(self.doing is Some(d) &&
    d.phase == mark.phase &&
    (mark.phase == Draw || d.of == mark.of)) {
    lines.append(self.ended(mark.at))
    self.doing = Some(mark)
    lines.push(
      "\{self.name}: " +
      (match mark.phase {
        Build => "building \{of}"
        Boot => "booting the simulator \{of}"
        Wait => "waiting for the simulator \{of}, which another run holds"
        Draw => "drawing"
      }),
    )
  }
  if (mark.drawn, mark.total) is (Some(drawn), Some(total)) {
    self.drawn = ", \{drawn} of \{total} captures drawn"
    if !(self.told is Some(told) && mark.at - told < count_every) {
      self.told = Some(mark.at)
      lines.push("\{self.name}: \{drawn} of \{total} captures drawn")
    }
  }
  lines
}

///|
/// The lines to say as the run ends after `seconds`, `failed` when it drew
/// nothing to keep.
pub fn Telling::end(
  self : Telling,
  seconds : Double,
  failed~ : Bool,
) -> Array[String] {
  if failed {
    ["\{self.name}: failed after \{tenth(seconds)} s"]
  } else {
    self.ended(seconds)
  }
}

///|
/// What the host was doing, ended at `at`.
fn Telling::ended(self : Telling, at : Double) -> Array[String] {
  guard self.doing is Some(mark) else { return [] }
  let of = mark.of.unwrap_or("")
  let took = "\{tenth(at - mark.at)} s"
  [
    "\{self.name}: " +
    (match mark.phase {
      Build => "built \{of} in \{took}"
      Boot => "booted the simulator \{of} in \{took}"
      Wait => "has the simulator \{of}, after \{took}"
      Draw => "drew for \{took}\{self.drawn}"
    }),
  ]
}

///|
/// `seconds` to a tenth.
fn tenth(seconds : Double) -> Double {
  (seconds * 10.0).round() / 10.0
}
