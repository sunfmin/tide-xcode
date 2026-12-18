///|
/// A set of `n` known pairs of pictures, sources alternating `a` and `b`.
fn known_pairs(n : Int32) -> Array[@review.Known] raise {
  let pairs : Array[Json] = Array::makei(n, i => {
    "id": Json::string("p\{i}"),
    "source": Json::string(if i % 2 == 0 { "a" } else { "b" }),
    "why": "the later revision corrected what the review found",
    "better": { "image": Json::string("~/good-\{i}.png") },
    "worse": {
      "evidence": Json::string("~/v1/evidence.json"),
      "capture": Json::string("list/list-loaded@iOS"),
      "image": Json::string("~/shown/1.png"),
    },
  })
  @review.known_set({
    "kind": "tide-xcode.calibration-set",
    "version": 1,
    "pairs": Json::array(pairs),
  })
}

///|
/// The judge's answers to `set`: for each pair, the side it named in the
/// order that shows the changed capture first, then in the other.
fn answered_by(
  set : Array[@review.Known],
  choices : Array[(String, String)],
) -> Array[@review.Preference?] raise {
  let answers = []
  for i, k in set {
    let asked = k.asked(i, Json::string("better"), Json::string("worse"))
    for j, c in asked {
      answers.push(
        Some(
          @review.Preference::read(
            {
              "kind": "tide-xcode.preference",
              "version": 2,
              "margin": "clear",
              "preferred": Json::string(
                if j == 0 {
                  choices[i].0
                } else {
                  choices[i].1
                },
              ),
              "reason": "r",
            },
            c,
          ),
        ),
      )
    }
  }
  answers
}

///|
test "a known pair's sides are a picture or a capture of kept evidence" {
  let set = known_pairs(1)
  assert_eq(set[0].id(), "p0")
  assert_eq(
    set[0].sides(),
    (
      Pictured("~/good-0.png"),
      Captured(
        evidence="~/v1/evidence.json",
        capture="list/list-loaded@iOS",
        image="~/shown/1.png",
      ),
    ),
  )
}

///|
test "the better capture is shown as the changed one of an even pair, the approved one of an odd" {
  let set = known_pairs(2)
  let first_of = (c : @review.Comparison) => {
    guard @input.parse(c.text(), "the comparison") is Object(o) else {
      Json::null()
    }
    o.get("first").unwrap_or(Json::null())
  }
  let even = set[0].asked(0, Json::string("better"), Json::string("worse"))
  let odd = set[1].asked(1, Json::string("better"), Json::string("worse"))
  assert_eq(first_of(even[0]), Json::string("better"))
  assert_eq(first_of(odd[0]), Json::string("worse"))
  assert_eq(@review.expected(0), Better)
  assert_eq(@review.expected(1), Worse)
}

///|
test "a judge that follows the order agrees with itself on no pair and is right on none" {
  let set = known_pairs(4)
  let (all, _) = @review.calibrate(
    set,
    answered_by(set, Array::make(4, ("first", "first"))),
  )
  assert_eq(at(all, "orders_agreed"), Some(Json::number(0.0)))
  assert_eq(at(all, "ties"), Some(Json::number(4.0)))
  assert_eq(at(all, "accuracy"), Some(Json::number(0.0)))
}

///|
test "orders that agree on the known better capture are right; on the other, wrong; each source scored apart" {
  let set = known_pairs(4)
  // Pair 0 (better shown first in new_first): right. Pair 1 (better shown
  // second in new_first): right. Pair 2: wrong. Pair 3: a tie.
  let (all, by) = @review.calibrate(
    set,
    answered_by(set, [
      ("first", "second"),
      ("second", "first"),
      ("second", "first"),
      ("second", "second"),
    ]),
  )
  assert_eq(ToJson::to_json(all), {
    "pairs": Json::number(4),
    "orders_agreed": Json::number(3),
    "agreement": Json::number(0.75),
    "right": Json::number(2),
    "wrong": Json::number(1),
    "ties": Json::number(1),
    "accuracy": Json::number(0.5),
    "accuracy_decided": Json::number(0.666),
  })
  assert_eq(by.map(s => s.0), ["a", "b"])
  assert_eq(at(by[0].1, "wrong"), Some(Json::number(1.0)))
  assert_eq(at(by[1].1, "ties"), Some(Json::number(1.0)))
}

///|
test "a pair unanswered in either order is not counted" {
  let set = known_pairs(2)
  let answers = answered_by(set, [("first", "second"), ("second", "first")])
  answers[3] = None
  let (all, _) = @review.calibrate(set, answers)
  assert_eq(at(all, "pairs"), Some(Json::number(1.0)))
  assert_eq(at(@review.agreement(answers), "pairs"), Some(Json::number(1.0)))
}

///|
/// The field `key` of `x`'s JSON.
fn[T : ToJson] at(x : T, key : String) -> Json? {
  guard x.to_json() is Object(o) else { None }
  o.get(key)
}
