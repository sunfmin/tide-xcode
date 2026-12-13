// The owner's taste memory: each capture they rejected or commented on,
// with their one-line reason, recalled for the captures most like it and
// put before the reviewer. A reason said again is a rule to propose.

///|
/// The kind of a file of the owner's critiques.
pub let critiques_kind : String = "tide-xcode.critiques"

///|
/// The fewest shared features, as a share of both captures', for a
/// critique to be recalled for a capture.
let recall_least : Double = 0.3

///|
/// The most critiques recalled for one capture.
let recall_most : Int32 = 3

///|
/// Reasons this alike, by their pairs of letters, say one thing.
let alike_least : Double = 0.5

///|
/// One reason the owner gave for rejecting or commenting on a capture.
#derive(Eq, Debug)
pub struct Critique {
  capture : Capture
  verdict : String
  reason : String
  by : String
}

///|
pub impl ToJson for Critique with fn to_json(self) {
  {
    "capture": Json::string(self.capture.id()),
    "image": match self.capture.image {
      Some(i) => Json::string(i)
      None => Json::null()
    },
    "verdict": Json::string(self.verdict),
    "reason": Json::string(self.reason),
    "by": Json::string(self.by),
  }
}

///|
/// A file of critiques read: each a capture as evidence holds one, the
/// owner's verdict, `rejected` or `commented`, and a reason of one line.
pub fn critiques(json : Json) -> Array[Critique] raise @input.InputError {
  let o = @input.Obj::stamped(json, "the critiques", critiques_kind, 1, [
    "critiques",
  ])
  o
  .items("critiques")
  .mapi((i, c) => {
    let path = "the critiques[\{i}]"
    let c = @input.Obj::new(c, path, ["capture", "verdict", "reason", "by"])
    let verdict = c.string("verdict")
    guard verdict == "rejected" || verdict == "commented" else {
      raise @input.BadInput(
        "\{c.at("verdict")} is `\{verdict}`: `rejected` or `commented`",
      )
    }
    let reason = c.string("reason").trim().to_owned()
    guard reason != "" && !reason.contains("\n") else {
      raise @input.BadInput(
        "\{c.at("reason")} is not one line: ask the owner why, in one line, and keep that",
      )
    }
    guard c.get("capture") is Some(shown) else {
      raise @input.BadInput("\{path} lacks `capture`")
    }
    {
      capture: capture(shown, c.at("capture")),
      verdict,
      reason,
      by: c.string("by"),
    }
  })
}

///|
/// What a capture shows, as features compared between captures: its screen,
/// state and platform, and each element's id and role.
fn features(c : Capture) -> Array[String] {
  let out = [
    "screen:\{c.screen}",
    "state:\{c.state}",
    "platform:\{c.variant.platform.name()}",
  ]
  for e in c.elements {
    let id = "id:\{e.id}"
    let role = "role:\{e.role}"
    if !out.contains(id) {
      out.push(id)
    }
    if !out.contains(role) {
      out.push(role)
    }
  }
  out
}

///|
/// The share of features two sets hold in common: 0 to 1.
fn overlap(a : Array[String], b : Array[String]) -> Double {
  let both = a.filter(x => b.contains(x)).length()
  let either = a.length() + b.length() - both
  if either == 0 {
    0.0
  } else {
    both.to_double() / either.to_double()
  }
}

///|
/// The critiques most like `capture`, most alike first: at most
/// `recall_most`, each sharing `recall_least` of the features at least.
fn recall(capture : Capture, critiques : Array[Critique]) -> Array[Critique] {
  let mine = features(capture)
  let scored = critiques
    .mapi((i, c) => (overlap(mine, features(c.capture)), i, c))
    .filter(s => s.0 >= recall_least)
  scored.sort_by((a, b) => {
    if a.0 != b.0 {
      b.0.compare(a.0)
    } else {
      a.1.compare(b.1)
    }
  })
  scored.iter().take(recall_most).map(s => s.2).collect()
}

///|
/// The critiques recalled for one capture of scope.
#derive(Eq, Debug)
pub struct Recalled {
  capture : String
  critiques : FixedArray[Critique]
}

///|
pub impl ToJson for Recalled with fn to_json(self) {
  {
    "capture": Json::string(self.capture),
    "critiques": ToJson::to_json(self.critiques),
  }
}

///|
/// The critiques recalled for each capture of `captures` that recalls any.
fn recalled(
  captures : Array[Capture],
  critiques : Array[Critique],
) -> Array[Recalled] {
  let out = []
  for c in captures {
    let found = recall(c, critiques)
    if !found.is_empty() {
      out.push({ capture: c.id(), critiques: FixedArray::from_array(found), })
    }
  }
  out
}

///|
/// A reason's pairs of adjacent letters, spaces and punctuation aside, so
/// Chinese and English compare alike: Latin letters, digits and CJK
/// ideographs are kept.
fn bigrams(text : String) -> Array[String] {
  let letters = text
    .to_lower()
    .iter()
    .filter(c => {
      (c >= 'a' && c <= 'z') ||
      (c >= '0' && c <= '9') ||
      (c.to_int() >= 0x4E00 && c.to_int() <= 0x9FFF)
    })
    .collect()
  let out = []
  for i = 0; i + 1 < letters.length(); i = i + 1 {
    let pair = "\{letters[i]}\{letters[i + 1]}"
    if !out.contains(pair) {
      out.push(pair)
    }
  }
  out
}

///|
/// A reason the owner gave more than once, on the captures they gave it.
#derive(Eq, Debug)
pub struct Recurring {
  reason : String
  captures : FixedArray[String]
}

///|
pub impl ToJson for Recurring with fn to_json(self) {
  {
    "reason": Json::string(self.reason),
    "count": Json::number(self.captures.length().to_double()),
    "captures": ToJson::to_json(self.captures),
  }
}

///|
/// The reasons said again: each critique grouped with the earlier ones
/// whose reason is alike, every group of two or more, under its first
/// reason. Each is a review rule to propose in an issue.
pub fn recurring(critiques : Array[Critique]) -> Array[Recurring] {
  let groups : Array[(Array[String], String, Array[String])] = []
  for c in critiques {
    let mine = bigrams(c.reason)
    match groups.iter().find_first(g => overlap(g.0, mine) >= alike_least) {
      Some(g) => g.2.push(c.capture.id())
      None => groups.push((mine, c.reason, [c.capture.id()]))
    }
  }
  groups
  .filter(g => g.2.length() >= 2)
  .map(g => { reason: g.1, captures: FixedArray::from_array(g.2), })
}
