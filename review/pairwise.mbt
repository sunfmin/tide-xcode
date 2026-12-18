// Taste judged in pairs: changed captures, a sample of each scenario's
// variants, each against the one last reviewed of its id, asked of the
// reviewer in both orders. Orders that disagree, or a margin either calls
// slight, are a tie, for the owner. ADR 0003 and ADR 0020 record why, ADR
// 0078 why a sample.

///|
/// The kind of a comparison `review run` asks the reviewer.
pub let comparison_kind : String = "tide-xcode.comparison"

///|
/// The kind of the reviewer's answer to a comparison.
pub let preference_kind : String = "tide-xcode.preference"

///|
/// What the reviewer is told of a comparison, before its data.
pub let comparison_instructions : String =
  #|You compare two captures of one screen, in one state and variant: `first` and `second`, each its `image` and its `elements`. Judge which is the better design as a skilled designer of the platform would: hierarchy, restraint, spacing, type, and whether it feels native. Weigh the owner's `critiques` of similar screens. Say which you prefer even when they are close; order tells you nothing. Then say by how much: `clear` only when a skilled designer would not hesitate, as when one shows a fault the other corrects (text cut or overlapping, a broken hierarchy, a control that is not the platform's) or is plainly calmer and more legible; `slight` when they are close, or differ in taste alone. A clear answer can block the change, so give it only for a large gap.
  #|
  #|`asked`, when given, holds what the change between them was asked to do: `corrected`, the faults the tool's rules found before that one capture no longer shows (an `error` or `warning`, its `message` and `fix`), and `notes`, what the last review asked of these screens (`finding` and `fix`). A difference that does what one of them asks counts for the capture that does it, never against it: judge it only on how well it does it. The rules settle what they find, not taste: text drawn darker to read above its contrast floor is right where the paler one looked quieter, and rows or a drawing grown as a note asked are right where the smaller ones looked more native.
  #|
  #|Answer one JSON object and nothing else: {"kind": "tide-xcode.preference", "version": 2, "preferred": "first" | "second", "margin": "clear" | "slight", "reason": "<one line: what in the captures decided it>"}.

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
/// By how much the reviewer preferred one capture: a judge is right on
/// large gaps and near chance on close ones (ADR 0020), so only a clear
/// margin, in both orders, settles a pair.
#derive(Eq, Debug)
pub(all) enum Margin {
  /// A gap a skilled designer would not hesitate on.
  Clear
  /// Close, or a difference of taste alone.
  Slight
}

///|
fn Margin::code(self : Margin) -> String {
  match self {
    Clear => "clear"
    Slight => "slight"
  }
}

///|
/// What two orders of one pair settle.
#derive(Eq, Debug)
pub(all) enum Taste {
  /// Preferred over the approved capture in both orders, by a clear margin.
  Better
  /// The approved capture preferred in both orders, by a clear margin: a
  /// warning.
  Worse
  /// The orders disagree, or either calls the margin slight: the owner
  /// decides, and nothing blocks.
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
pub impl ToJson for Taste with fn to_json(self) {
  Json::string(self.code())
}

///|
/// What the reviewer's answers in the two orders settle, each the side it
/// preferred and by how much: the changed capture is better only when
/// preferred in both by a clear margin, worse only when the approved one
/// is; otherwise its position decided, or the gap is too small to trust,
/// and that is a tie.
pub fn settle(
  new_first : (Side, Margin),
  approved_first : (Side, Margin),
) -> Taste {
  match (new_first, approved_first) {
    ((First, Clear), (Second, Clear)) => Better
    ((Second, Clear), (First, Clear)) => Worse
    _ => Tie
  }
}

///|
/// Whether the two orders of one pair preferred the same capture, whatever
/// the margin.
pub fn orders_agree(
  new_first : Preference,
  approved_first : Preference,
) -> Bool {
  new_first.preferred != approved_first.preferred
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
/// The comparison as a record names it left unanswered.
pub fn Comparison::uncompared(self : Comparison) -> Uncompared {
  { comparison: self.digest, capture: self.capture, order: self.order, }
}

///|
/// A comparison `review run` asked and the reviewer left unanswered, as
/// its record keeps it: a rerun with `--last` on the same request asks it
/// again, alone.
#derive(Eq, Debug)
pub struct Uncompared {
  comparison : String
  capture : String
  order : Order
}

///|
/// The comparison in words: its capture and its order.
pub fn Uncompared::name(self : Uncompared) -> String {
  "`\{self.capture}` (\{self.order.code()})"
}

///|
pub impl ToJson for Uncompared with fn to_json(self) {
  {
    "comparison": Json::string(self.comparison),
    "capture": Json::string(self.capture),
    "order": Json::string(self.order.code()),
  }
}

///|
/// An unanswered comparison as a record holds it.
fn uncompared(json : Json, path : String) -> Uncompared raise @input.InputError {
  let o = @input.Obj::new(json, path, ["comparison", "capture", "order"])
  {
    comparison: o.string("comparison"),
    capture: o.string("capture"),
    order: order(o),
  }
}

///|
/// The comparisons of a review request's JSON: each changed capture of the
/// sample (`sampled`) against its approved one, in both orders, with the
/// critiques recalled for it and, as `asked`, what the change was asked to
/// do: the request's `corrected` and `notes`, the last review's findings
/// on captures drawn anew since.
pub fn comparisons(
  request : Json,
  notes~ : Array[Judged] = [],
) -> Array[Comparison] {
  guard request is Object(r) &&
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
  let corrected = match r.get("corrected") {
    Some(Array(all)) => all
    _ => []
  }
  let asked_of = if corrected.is_empty() && notes.is_empty() {
    None
  } else {
    Some(
      (
        { "corrected": Json::array(corrected), "notes": ToJson::to_json(notes) } :
        Json),
    )
  }
  let asked = []
  for pair in sampled(approved, scope, id) {
    let (capture, new, old) = pair
    let critiques = match recalled.iter().find_first(c => id(c) == capture) {
      Some(Object(c)) => c.get("critiques").unwrap_or(Json::array([]))
      _ => Json::array([])
    }
    asked.append(both_orders(capture, new, old, critiques, asked?=asked_of))
  }
  asked
}

///|
/// The two comparisons of `capture`'s changed capture `new` with its
/// approved one `old`, the changed one first, each sealed apart, with
/// `asked`, what the change was asked to do, when there is any.
pub fn both_orders(
  capture : String,
  new : Json,
  old : Json,
  critiques : Json,
  asked? : Json,
) -> Array[Comparison] {
  [NewFirst, ApprovedFirst].map(order => {
    let (first, second) = match order {
      NewFirst => (new, old)
      ApprovedFirst => (old, new)
    }
    let body : Map[String, Json] = {
      "kind": Json::string(comparison_kind),
      "version": Json::number(1.0),
      "capture": Json::string(capture),
      "order": Json::string(order.code()),
      "instructions": Json::string(comparison_instructions),
      "first": first,
      "second": second,
      "critiques": critiques,
    }
    if asked is Some(asked) {
      body["asked"] = asked
    }
    let sealed_by = digest(Json::object(body).stringify())
    body["digest"] = Json::string(sealed_by)
    { capture, order, digest: sealed_by, text: Json::object(body).stringify(), }
  })
}

///|
/// The changed captures a request's taste is compared in, each with its
/// approved one, in `approved`'s order: of each screen, state and platform,
/// the fewest, picked greedily and first in order on a tie, that show each
/// value of each other axis of its variants (size, appearance, locale, text
/// size) at least once. Taste is the scenario's, alike in its variants, so
/// one small change does not cost a comparison per variant; a fault of one
/// variant is the rules' and the verdict's, which see every capture of
/// scope.
fn sampled(
  approved : Array[Json],
  scope : Array[Json],
  id : (Json) -> String,
) -> Array[(String, Json, Json)] {
  let pairs = approved.filter_map(old => {
    let capture = id(old)
    scope
    .iter()
    .find_first(c => id(c) == capture)
    .map(new => (capture, new, old))
  })
  let families : Map[String, Array[Int32]] = Map([])
  for i, pair in pairs {
    let key = family(pair.1)
    match families.get(key) {
      Some(members) => members.push(i)
      None => families[key] = [i]
    }
  }
  let picked = []
  for _, members in families {
    let shows = members.map(i => axes(pairs[i].1))
    let unseen = []
    for values in shows {
      for v in values {
        if !unseen.contains(v) {
          unseen.push(v)
        }
      }
    }
    // At least one, though its variants have no axis: a capture picked
    // already shows nothing unseen, so it is never picked again.
    while true {
      let mut best = 0
      let mut most = -1
      for m, values in shows {
        let n = values.filter(v => unseen.contains(v)).length()
        if n > most {
          best = m
          most = n
        }
      }
      picked.push(members[best])
      unseen.retain(v => !shows[best].contains(v))
      if unseen.is_empty() {
        break
      }
    }
  }
  picked.sort()
  picked.map(i => pairs[i])
}

///|
/// A capture's screen, state and platform: what its variants share.
fn family(c : Json) -> String {
  guard c is Object(o) else { "" }
  let field = (j : Json?) => {
    guard j is Some(String(s)) else { "" }
    s
  }
  let platform = match o.get("variant") {
    Some(Object(v)) => field(v.get("platform"))
    _ => ""
  }
  "\{field(o.get("screen"))}/\{field(o.get("state"))}@\{platform}"
}

///|
/// Each value of a capture's variant but its platform, as `axis=value`.
fn axes(c : Json) -> Array[String] {
  guard c is Object(o) && o.get("variant") is Some(Object(v)) else { [] }
  v
  .iter()
  .filter(kv => kv.0 != "platform")
  .map(kv => "\{kv.0}=\{kv.1.stringify()}")
  .collect()
}

///|
/// The reviewer's answer to one comparison.
#derive(Eq, Debug)
pub struct Preference {
  comparison : String
  capture : String
  order : Order
  preferred : Side
  margin : Margin
  reason : String
}

///|
/// The side the reviewer preferred and by how much.
pub fn Preference::choice(self : Preference) -> (Side, Margin) {
  (self.preferred, self.margin)
}

///|
pub impl ToJson for Preference with fn to_json(self) {
  {
    "comparison": Json::string(self.comparison),
    "capture": Json::string(self.capture),
    "order": Json::string(self.order.code()),
    "preferred": Json::string(self.preferred.code()),
    "margin": Json::string(self.margin.code()),
    "reason": Json::string(self.reason),
  }
}

///|
/// The reviewer's answer to `asked` read, refused unless it names a side
/// and a margin.
/// Each comparison is one reviewer started on it alone, so its answer is
/// that comparison's: a `comparison` it echoes, right or wrong, is ignored.
pub fn Preference::read(
  json : Json,
  asked : Comparison,
) -> Preference raise @input.InputError {
  let o = @input.Obj::stamped(json, "the preference", preference_kind, 2, [
    "comparison", "preferred", "margin", "reason",
  ])
  let preferred = side(o)
  let margin = margin(o, missing=None)
  {
    comparison: asked.digest,
    capture: asked.capture,
    order: asked.order,
    preferred,
    margin,
    reason: o.string("reason"),
  }
}

///|
/// The side `o` names as `preferred`, refused unless one of the two.
fn side(o : @input.Obj) -> Side raise @input.InputError {
  match o.string("preferred") {
    "first" => First
    "second" => Second
    s =>
      raise @input.BadInput(
        "\{o.at("preferred")} is `\{s}`: it is `first` or `second`, a choice even when close",
      )
  }
}

///|
/// The margin `o` names, refused unless `clear` or `slight`; `missing`
/// when it names none, refused where that is none.
fn margin(o : @input.Obj, missing~ : Margin?) -> Margin raise @input.InputError {
  match (o.string_or_none("margin"), missing) {
    (Some("clear"), _) => Clear
    (Some("slight"), _) => Slight
    (None, Some(m)) => m
    (s, _) =>
      raise @input.BadInput(
        "\{o.at("margin")} is `\{s.unwrap_or("")}`: it is `clear` for a gap a skilled designer would not hesitate on, else `slight`",
      )
  }
}

///|
/// The order `o` names, refused unless one of the two.
fn order(o : @input.Obj) -> Order raise @input.InputError {
  match o.string("order") {
    "new_first" => NewFirst
    "approved_first" => ApprovedFirst
    s => raise @input.BadInput("\{o.at("order")} `\{s}` is no order")
  }
}

///|
/// A preference as a record holds it; one a record from before margins
/// holds is slight, as it claimed no large gap.
fn preference(json : Json, path : String) -> Preference raise @input.InputError {
  let o = @input.Obj::new(json, path, [
    "comparison", "capture", "order", "preferred", "margin", "reason",
  ])
  let order = order(o)
  let preferred = side(o)
  let margin = margin(o, missing=Some(Slight))
  {
    comparison: o.string("comparison"),
    capture: o.string("capture"),
    order,
    preferred,
    margin,
    reason: o.string("reason"),
  }
}

///|
/// A changed capture judged against its approved one, in both orders.
#derive(Eq, Debug)
pub struct Compared {
  capture : String
  taste : Taste
  /// Whether both orders preferred the same capture, whatever the margin.
  agreed : Bool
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
    "orders": Json::string(if self.agreed { "agreed" } else { "disagreed" }),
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
/// The record's answer to each comparison of `asked`, by its digest; none
/// where it has none.
fn answered(asked : Array[Comparison], record : Record?) -> Array[Preference?] {
  asked.map(c => {
    record.bind(r => {
      r.preferences.iter().find_first(p => p.comparison == c.digest)
    })
  })
}

///|
/// The comparisons of `asked` that `answers`, in its order, leave
/// unanswered.
fn unanswered(
  asked : Array[Comparison],
  answers : Array[Preference?],
) -> Array[Comparison] {
  let left = []
  for i, c in asked {
    if answers[i] is None {
      left.push(c)
    }
  }
  left
}

///|
/// The line `review run` says when `done` of `total` comparisons are
/// answered, `ms` after it began, `done` at least 1: how far, and about
/// how long the rest take at the pace so far.
pub fn progress(done : Int32, total : Int32, ms : Int64) -> String {
  let left = ms * (total - done).to_int64() / done.to_int64() / 1000L
  "review run: compared \{done} of \{total} in \{ms / 1000L} s, about \{left} s left"
}
