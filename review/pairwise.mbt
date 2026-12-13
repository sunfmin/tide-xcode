// Taste judged in pairs: each changed capture against the one last
// reviewed of its id, asked of the reviewer in both orders. Orders that
// disagree are a tie, for the owner. ADR 0003 records why.

///|
/// The kind of a comparison `review run` asks the reviewer.
pub let comparison_kind : String = "tide-xcode.comparison"

///|
/// The kind of the reviewer's answer to a comparison.
pub let preference_kind : String = "tide-xcode.preference"

///|
/// What the reviewer is told of a comparison, before its data.
pub let comparison_instructions : String =
  #|You compare two captures of one screen, in one state and variant: `first` and `second`, each its `image` and its `elements`. Judge which is the better design as a skilled designer of the platform would: hierarchy, restraint, spacing, type, and whether it feels native. Weigh the owner's `critiques` of similar screens. Say which you prefer even when they are close; order tells you nothing.
  #|
  #|Answer one JSON object and nothing else: {"kind": "tide-xcode.preference", "version": 1, "comparison": "<this comparison's digest>", "preferred": "first" | "second", "reason": "<one line: what in the captures decided it>"}.

///|
/// Which capture a comparison shows first.
#derive(Eq, Debug)
pub(all) enum Order {
  /// The changed capture first, the approved one second.
  NewFirst
  /// The approved capture first, the changed one second.
  ApprovedFirst
}

///|
fn Order::code(self : Order) -> String {
  match self {
    NewFirst => "new_first"
    ApprovedFirst => "approved_first"
  }
}

///|
/// The capture a reviewer preferred, by its place in the comparison.
#derive(Eq, Debug)
pub(all) enum Side {
  First
  Second
}

///|
fn Side::code(self : Side) -> String {
  match self {
    First => "first"
    Second => "second"
  }
}

///|
/// What two orders of one pair settle.
#derive(Eq, Debug)
pub(all) enum Taste {
  /// Preferred over the approved capture in both orders.
  Better
  /// The approved capture preferred in both orders: a warning.
  Worse
  /// The orders disagree: the owner decides.
  Tie
}

///|
fn Taste::code(self : Taste) -> String {
  match self {
    Better => "better"
    Worse => "worse"
    Tie => "tie"
  }
}

///|
/// What the reviewer's answers in the two orders settle: the changed
/// capture is better only when preferred in both, worse only when the
/// approved one is; otherwise its position decided, and that is a tie.
pub fn settle(new_first : Side, approved_first : Side) -> Taste {
  match (new_first, approved_first) {
    (First, Second) => Better
    (Second, First) => Worse
    _ => Tie
  }
}

///|
/// One comparison asked of the reviewer: a changed capture and its
/// approved one, in one order, sealed by a digest; `text` is its JSON as the
/// reviewer reads it.
#derive(Eq, Debug)
pub struct Comparison {
  capture : String
  order : Order
  digest : String
  text : String
}

///|
/// The comparison's digest.
pub fn Comparison::digest(self : Comparison) -> String {
  self.digest
}

///|
/// The comparison's JSON, its digest last, as the reviewer reads it.
pub fn Comparison::text(self : Comparison) -> String {
  self.text
}

///|
/// The comparisons of a review request's JSON: each changed capture against
/// its approved one, in both orders, with the critiques recalled for it.
pub fn comparisons(request : Json) -> Array[Comparison] {
  guard request is Object(r) &&
    r.get("digest") is Some(String(request_digest)) &&
    r.get("scope") is Some(Array(scope)) &&
    r.get("approved") is Some(Array(approved)) else {
    return []
  }
  let id = (c : Json) => {
    guard c is Object(c) && c.get("capture") is Some(String(id)) else { "" }
    id
  }
  let recalled = match r.get("critiques") {
    Some(Array(all)) => all
    _ => []
  }
  let asked = []
  for old in approved {
    let capture = id(old)
    guard scope.iter().find_first(c => id(c) == capture) is Some(new) else {
      continue
    }
    let critiques = match recalled.iter().find_first(c => id(c) == capture) {
      Some(Object(c)) => c.get("critiques").unwrap_or(Json::array([]))
      _ => Json::array([])
    }
    for order in [NewFirst, ApprovedFirst] {
      let (first, second) = match order {
        NewFirst => (new, old)
        ApprovedFirst => (old, new)
      }
      let body : Map[String, Json] = {
        "kind": Json::string(comparison_kind),
        "version": Json::number(1.0),
        "request": Json::string(request_digest),
        "capture": Json::string(capture),
        "order": Json::string(order.code()),
        "instructions": Json::string(comparison_instructions),
        "first": first,
        "second": second,
        "critiques": critiques,
      }
      let sealed_by = digest(Json::object(body).stringify())
      body["digest"] = Json::string(sealed_by)
      asked.push({
        capture,
        order,
        digest: sealed_by,
        text: Json::object(body).stringify(),
      })
    }
  }
  asked
}

///|
/// The reviewer's answer to one comparison.
#derive(Eq, Debug)
pub struct Preference {
  comparison : String
  capture : String
  order : Order
  preferred : Side
  reason : String
}

///|
pub impl ToJson for Preference with fn to_json(self) {
  {
    "comparison": Json::string(self.comparison),
    "capture": Json::string(self.capture),
    "order": Json::string(self.order.code()),
    "preferred": Json::string(self.preferred.code()),
    "reason": Json::string(self.reason),
  }
}

///|
/// The reviewer's answer to `asked` read, refused unless it answers that
/// comparison with a side.
pub fn Preference::read(
  json : Json,
  asked : Comparison,
) -> Preference raise @input.InputError {
  let o = @input.Obj::stamped(json, "the preference", preference_kind, 1, [
    "comparison", "preferred", "reason",
  ])
  let comparison = o.string("comparison")
  guard comparison == asked.digest else {
    raise @input.BadInput(
      "the preference answers comparison \{comparison}, not \{asked.digest}",
    )
  }
  let preferred = match o.string("preferred") {
    "first" => First
    "second" => Second
    s =>
      raise @input.BadInput(
        "the preference's `preferred` is `\{s}`: it is `first` or `second`, a choice even when close",
      )
  }
  {
    comparison,
    capture: asked.capture,
    order: asked.order,
    preferred,
    reason: o.string("reason"),
  }
}

///|
/// A preference as a record holds it.
fn preference(json : Json, path : String) -> Preference raise @input.InputError {
  let o = @input.Obj::new(json, path, [
    "comparison", "capture", "order", "preferred", "reason",
  ])
  let order = match o.string("order") {
    "new_first" => NewFirst
    "approved_first" => ApprovedFirst
    s => raise @input.BadInput("\{o.at("order")} `\{s}` is no order")
  }
  let preferred = match o.string("preferred") {
    "first" => First
    "second" => Second
    s => raise @input.BadInput("\{o.at("preferred")} `\{s}` is no side")
  }
  {
    comparison: o.string("comparison"),
    capture: o.string("capture"),
    order,
    preferred,
    reason: o.string("reason"),
  }
}

///|
/// A changed capture judged against its approved one, in both orders.
#derive(Eq, Debug)
pub struct Compared {
  capture : String
  taste : Taste
  reasons : FixedArray[String]
}

///|
/// The key an explanation names: `taste:<capture id>`.
pub fn Compared::key(self : Compared) -> String {
  "taste:\{self.capture}"
}

///|
pub impl ToJson for Compared with fn to_json(self) {
  {
    "key": Json::string(self.key()),
    "capture": Json::string(self.capture),
    "result": Json::string(self.taste.code()),
    "reasons": ToJson::to_json(self.reasons),
    "decided_by": Json::string(
      if self.taste == Tie {
        "owner"
      } else {
        "reviewer"
      },
    ),
  }
}

///|
/// What the preferences settle for each comparison pair of `asked`; a pair
/// missing an order is left out, as `judge` blocks it.
fn compared(
  asked : Array[Comparison],
  preferences : FixedArray[Preference],
) -> Array[Compared] {
  let answer = (c : Comparison) => {
    preferences.iter().find_first(p => p.comparison == c.digest)
  }
  let out = []
  for c in asked {
    guard c.order == NewFirst else { continue }
    guard answer(c) is Some(first) &&
      asked
      .iter()
      .find_first(a => a.capture == c.capture && a.order == ApprovedFirst)
      is Some(other) &&
      answer(other) is Some(second) else {
      continue
    }
    out.push({
      capture: c.capture,
      taste: settle(first.preferred, second.preferred),
      reasons: [first.reason, second.reason],
    })
  }
  out
}
