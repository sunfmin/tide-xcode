// The taste judge measured on pairs whose better capture is known
// (ADR 0020): each pair asked in both orders as `review run` asks, the
// orders' agreement and the settled answers' accuracy counted. Its set is
// data (bench/calibration/), its run the benchmark's.

///|
/// The kind of a set of known pairs.
pub let calibration_kind : String = "tide-xcode.calibration-set"

///|
/// One side of a known pair, its image a copy whose path says nothing of
/// the answer: a capture of kept evidence, by its id, or a picture alone,
/// with no view tree.
#derive(Eq, Debug)
pub(all) enum Shown {
  Captured(evidence~ : String, capture~ : String, image~ : String)
  Pictured(String)
}

///|
/// A pair of captures of one screen whose better one is known, and why.
#derive(Eq, Debug)
pub struct Known {
  id : String
  source : String
  why : String
  better : Shown
  worse : Shown
}

///|
/// The pair's id.
pub fn Known::id(self : Known) -> String {
  self.id
}

///|
/// The pair's better side and its worse one.
pub fn Known::sides(self : Known) -> (Shown, Shown) {
  (self.better, self.worse)
}

///|
/// The known pairs of a set's JSON.
pub fn known_set(json : Json) -> Array[Known] raise @input.InputError {
  let o = @input.Obj::stamped(
    json,
    "the calibration set",
    calibration_kind,
    1,
    ["about", "pairs"],
  )
  o
  .items("pairs")
  .mapi((i, p) => {
    let at = "the calibration set's pairs[\{i}]"
    let p = @input.Obj::new(p, at, ["id", "source", "why", "better", "worse"])
    let shown = (key : String) => {
      let s = @input.Obj::new(p.get(key).unwrap_or(Json::null()), p.at(key), [
        "evidence", "capture", "image",
      ])
      let image = s.string("image")
      match s.string_or_none("evidence") {
        None => Shown::Pictured(image)
        Some(evidence) =>
          Captured(evidence~, capture=s.string("capture"), image~)
      }
    }
    {
      id: p.string("id"),
      source: p.string("source"),
      why: p.string("why"),
      better: shown("better"),
      worse: shown("worse"),
    }
  })
}

///|
/// A picture alone as a comparison shows it: its id the pair's, no view
/// tree.
pub fn pictured(id : String, image : String) -> Json {
  { "capture": Json::string(id), "image": Json::string(image), "elements": [] }
}

///|
/// What the judge should settle the `i`th pair of a set to: its better
/// capture is shown as the changed one of an even pair, as the approved
/// one of an odd, so that a judge leaning to either is not counted right.
pub fn expected(i : Int32) -> Taste {
  if i % 2 == 0 {
    Better
  } else {
    Worse
  }
}

///|
/// The two comparisons asked of the `i`th pair, its sides as comparisons
/// show them (`better`, `worse`).
pub fn Known::asked(
  self : Known,
  i : Int32,
  better : Json,
  worse : Json,
) -> Array[Comparison] {
  let (new, old) = if expected(i) == Better {
    (better, worse)
  } else {
    (worse, better)
  }
  both_orders(self.id, new, old, Json::array([]))
}

///|
/// How often a judge's two orders of a pair named the same capture: of
/// `pairs` answered in both, `agreed`.
#derive(Eq, Debug)
pub struct Agreement {
  pairs : Int32
  agreed : Int32
}

///|
pub impl ToJson for Agreement with fn to_json(self) {
  {
    "pairs": Json::number(self.pairs.to_double()),
    "agreed": Json::number(self.agreed.to_double()),
    "rate": ratio(self.agreed, self.pairs),
  }
}

///|
/// `n` of `of`, to three places; `null` of none.
fn ratio(n : Int32, of : Int32) -> Json {
  if of == 0 {
    Json::null()
  } else {
    Json::number((n * 1000 / of).to_double() / 1000.0)
  }
}

///|
/// Whether the two orders of one pair named the same capture.
fn same_capture(new_first : Preference, approved_first : Preference) -> Bool {
  new_first.preferred != approved_first.preferred
}

///|
/// The agreement of answers to comparisons asked a pair at a time, its two
/// orders adjacent: a pair is counted when both are answered.
pub fn agreement(answers : Array[Preference?]) -> Agreement {
  let mut pairs = 0
  let mut agreed = 0
  for i = 0; i + 1 < answers.length(); i = i + 2 {
    guard answers[i] is Some(a) && answers[i + 1] is Some(b) else { continue }
    pairs += 1
    if same_capture(a, b) {
      agreed += 1
    }
  }
  { pairs, agreed, }
}

///|
/// How the judge did on known pairs: answered in both orders, the orders'
/// agreement, and the settled answers, right or wrong or a tie.
#derive(Eq, Debug)
pub struct Calibration {
  orders : Agreement
  right : Int32
  wrong : Int32
  ties : Int32
}

///|
pub impl ToJson for Calibration with fn to_json(self) {
  let decided = self.right + self.wrong
  {
    "pairs": Json::number(self.orders.pairs.to_double()),
    "orders_agreed": Json::number(self.orders.agreed.to_double()),
    "agreement": ratio(self.orders.agreed, self.orders.pairs),
    "right": Json::number(self.right.to_double()),
    "wrong": Json::number(self.wrong.to_double()),
    "ties": Json::number(self.ties.to_double()),
    "accuracy": ratio(self.right, self.orders.pairs),
    "accuracy_decided": ratio(self.right, decided),
  }
}

///|
/// The judge's answers to a set's comparisons scored, by the set's own
/// order: `answers` holds two a pair, the changed capture first; a pair
/// left unanswered in either order is not counted. Answers the whole set's
/// score, then each source's.
pub fn calibrate(
  set : Array[Known],
  answers : Array[Preference?],
) -> (Calibration, Array[(String, Calibration)]) {
  let score = (keep : (Known) -> Bool) => {
    let kept = []
    let mut right = 0
    let mut wrong = 0
    let mut ties = 0
    for i, known in set {
      guard keep(known) &&
        answers.get(2 * i) is Some(Some(a)) &&
        answers.get(2 * i + 1) is Some(Some(b)) else {
        continue
      }
      kept.push(Some(a))
      kept.push(Some(b))
      let taste = settle(a.preferred, b.preferred)
      if taste == Tie {
        ties += 1
      } else if taste == expected(i) {
        right += 1
      } else {
        wrong += 1
      }
    }
    { orders: agreement(kept), right, wrong, ties, }
  }
  let sources = []
  for known in set {
    if !sources.contains(known.source) {
      sources.push(known.source)
    }
  }
  (score(_ => true), sources.map(s => (s, score(k => k.source == s))))
}
