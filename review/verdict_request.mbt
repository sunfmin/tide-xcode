///|
/// The bytes of a verdict request a reviewer's context is held to: about
/// 130k tokens of this JSON, at the 2.3 bytes a token that the 2.6 MB
/// request of 176 captures took in a trial, well inside a 1M-token
/// model's limit with the images it Reads.
pub let reviewer_budget : Int32 = 300_000

///|
/// The captures one reviewer is given, each a picture and a detail file it
/// opens: on one request of 416, four reviewers examined 38 to 81 and ended
/// (2026-12-20).
pub let reviewer_captures : Int32 = 32

///|
/// What `review run` gives the reviewer of a review request: the request
/// with each capture of `scope` cut to its id, its image and a `detail`
/// file of its own the reviewer Reads, which holds the rest of the capture,
/// its elements among it, and the findings the rules made on it; its
/// `findings` counted by rule; and no `approved` or `corrected`, which only
/// the comparisons show, or `made_by`. A request past `reviewer_budget` or of more than
/// `reviewer_captures` captures is split into parts, each a reviewer's, each with a share of `scope` and the rest whole. The
/// digest stays the request's, which each part's verdict answers.
pub struct VerdictRequest {
  /// The JSON each reviewer reads on stdin: one part, or several, each
  /// with its `part`, `{"number", "of"}`.
  parts : Array[String]
  /// Each detail file, its path and its JSON.
  details : Array[(String, String)]
}

///|
/// The fields of a capture its brief keeps: what the instructions name
/// before the detail is Read.
let brief_fields : Array[String] = ["capture", "image", "beyond", "mapless"]

///|
/// What a reviewer asked again of some guidance entries alone is told before
/// the request's instructions.
let entries_instructions : String =
  #|This request asks again of the entries in `guidance` alone: they changed since the captures were reviewed, and every other entry has been judged. Raise only a finding that cites one of them; pass over whatever the paragraphs below ask that cites none of them.

///|
/// The verdict request of `request`, a review request's JSON, its detail
/// files under `dir`: with `left`, on those captures of scope alone, each
/// still in the part the whole request puts it in, so that what is asked of
/// part 1 is asked again only where part 1 left a capture out. With
/// `entries` not empty, it holds those entries of the guidance and their
/// rubric alone, and says so.
pub fn VerdictRequest::new(
  request : Json,
  dir : String,
  left? : Array[String],
  entries~ : Array[String] = [],
) -> VerdictRequest {
  guard request is Object(fields) else {
    { parts: [request.stringify()], details: [], }
  }
  let findings = match fields.get("findings") {
    Some(Array(all)) => all
    _ => []
  }
  let details = []
  let scope = match fields.get("scope") {
    Some(Array(captures)) =>
      captures.mapi((i, c) => {
        guard c is Object(c) && c.get("capture") is Some(String(id)) else { c }
        let path = "\{dir}/capture-\{i + 1}.json"
        let detail : Map[String, Json] = { "capture": Json::string(id) }
        let brief : Map[String, Json] = Map([])
        for key, value in c {
          if brief_fields.contains(key) {
            brief[key] = value
          } else {
            detail[key] = value
          }
        }
        detail[elements_field] = c
          .get(elements_field)
          .unwrap_or(Json::array([]))
        detail["findings"] = Json::array(findings.filter_map(f => on(f, id)))
        if left is None || (left is Some(left) && left.contains(id)) {
          details.push((path, Json::object(detail).stringify()))
        }
        brief["detail"] = Json::string(path)
        Json::object(brief)
      })
    _ => []
  }
  let body = fields.copy()
  body["findings"] = by_rule(findings)
  body.remove("approved")
  body.remove("corrected")
  body.remove(made_by_field)
  if !entries.is_empty() {
    for of in [("guidance", "id"), ("rubric", "entry")] {
      if body.get(of.0) is Some(Array(all)) {
        body[of.0] = Json::array(
          all.filter(e => {
            e is Object(e) &&
            e.get(of.1) is Some(String(id)) &&
            entries.contains(id)
          }),
        )
      }
    }
    if body.get("instructions") is Some(String(told)) {
      body["instructions"] = Json::string("\{entries_instructions}\n\n\{told}")
    }
  }
  { parts: split(body, scope, left), details, }
}

///|
/// `body` with `scope` in parts, in order, each part's JSON within
/// `reviewer_budget` unless its one capture is past it, and of at most
/// `reviewer_captures`; one part, which says nothing of parts, when the
/// whole is within both. With `left`, each part holds those captures alone,
/// and one with none is left out.
fn split(
  body : Map[String, Json],
  scope : Array[Json],
  left : Array[String]?,
) -> Array[String] {
  let holding = (share : Array[Json], part : (Int32, Int32)?) => {
    let b = body.copy()
    b["scope"] = Json::array(share)
    if part is Some((number, of)) {
      b["part"] = {
        "number": Json::number(number.to_double()),
        "of": Json::number(of.to_double()),
      }
    }
    Json::object(b).stringify()
  }
  let kept = (share : Array[Json]) => {
    match left {
      None => share
      Some(left) =>
        share.filter(c => {
          c is Object({ "capture": String(id), .. }) && left.contains(id)
        })
    }
  }
  if scope.length() <= reviewer_captures {
    let whole = holding(scope, None)
    if bytes(whole) <= reviewer_budget {
      return [if left is None { whole } else { holding(kept(scope), None) }]
    }
  }
  // What a part holds besides its scope, with room for its `part`.
  let fixed = bytes(holding([], Some((1000, 1000))))
  let shares : Array[Array[Json]] = [[]]
  let mut used = fixed
  for c in scope {
    let size = bytes(c.stringify()) + 1
    let share = shares[shares.length() - 1]
    if share.length() >= reviewer_captures ||
      (!share.is_empty() && used + size > reviewer_budget) {
      shares.push([c])
      used = fixed + size
    } else {
      share.push(c)
      used += size
    }
  }
  let parts = []
  for k, share in shares {
    let share = kept(share)
    if !share.is_empty() {
      parts.push(holding(share, Some((k + 1, shares.length()))))
    }
  }
  parts
}

///|
/// The bytes of `text` as UTF-8.
fn bytes(text : String) -> Int32 {
  @utf8.encode(text).length()
}

///|
/// The finding `f` without its captures, when one of them is `capture`.
fn on(f : Json, capture : String) -> Json? {
  guard f is Object(o) &&
    o.get("captures") is Some(Array(captures)) &&
    captures.contains(Json::string(capture)) else {
    return None
  }
  let one = o.copy()
  one.remove("captures")
  Some(Json::object(one))
}

///|
/// The findings counted by rule, in the order each rule first appears: its
/// severity and guidance are its first finding's.
fn by_rule(findings : Array[Json]) -> Json {
  let rules : Map[String, (Json, Json, Int32)] = Map([])
  for f in findings {
    guard f is Object(o) && o.get("rule") is Some(String(rule)) else {
      continue
    }
    match rules.get(rule) {
      Some((severity, guidance, n)) => rules[rule] = (severity, guidance, n + 1)
      None =>
        rules[rule] = (
          o.get("severity").unwrap_or(Json::null()),
          o.get("guidance").unwrap_or(Json::array([])),
          1,
        )
    }
  }
  Json::array(
    rules
    .iter()
    .map(r => {
      let (rule, (severity, guidance, n)) = r
      (
        {
          "rule": Json::string(rule),
          "severity": severity,
          "guidance": guidance,
          "count": Json::number(n.to_double()),
        } : Json)
    })
    .collect(),
  )
}

///|
/// What `review request` and `review run` say of the verdict request's
/// size: its bytes, in how many parts, and its detail files', and a warning
/// when a part is past `reviewer_budget`, which only a part of one capture
/// can be.
pub fn VerdictRequest::size(self : VerdictRequest) -> String {
  let sizes = self.parts.map(bytes)
  let total = sizes.fold(init=0, (n, b) => n + b)
  let most = sizes.fold(init=0, @cmp.maximum)
  let largest = self.details.fold(init=0, (m, d) => @cmp.maximum(m, bytes(d.1)))
  let parts = if sizes.length() > 1 {
    " in \{sizes.length()} parts of at most \{kb(most)} (about \{most * 10 / 23 / 1000}k tokens), one reviewer each,"
  } else {
    " (about \{most * 10 / 23 / 1000}k tokens)"
  }
  let said = "the reviewer reads a verdict request of \{kb(total)}\{parts} and \{self.details.length()} detail files of at most \{kb(largest)}"
  if most > reviewer_budget {
    "\{said}: past the budget of \{kb(reviewer_budget)}, a reviewer may refuse it as too long; what every part holds besides its scope (the instructions, guidance, plan and findings) is past it whatever its scope"
  } else {
    said
  }
}

///|
/// `bytes` in KB, rounded up.
fn kb(bytes : Int32) -> String {
  "\{(bytes + 999) / 1000} KB"
}
