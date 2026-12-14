///|
/// The bytes of a verdict request a reviewer's context is held to: about
/// 130k tokens of this JSON, at the 2.3 bytes a token that the 2.6 MB
/// request of 176 captures took in a trial, well inside a 1M-token
/// model's limit with the images it Reads.
pub let reviewer_budget : Int32 = 300_000

///|
/// What `review run` gives the reviewer of a review request: the request
/// with each capture of `scope`'s elements, and the findings the rules made
/// on it, moved into a `detail` file of its own the reviewer Reads; its
/// `findings` counted by rule; and no `approved`, which only the
/// comparisons show. The digest stays the request's, which the verdict
/// answers.
pub struct VerdictRequest {
  /// The JSON the reviewer reads on stdin.
  text : String
  /// Each detail file, its path and its JSON.
  details : Array[(String, String)]
}

///|
/// The verdict request of `request`, a review request's JSON, its detail
/// files under `dir`.
pub fn VerdictRequest::new(request : Json, dir : String) -> VerdictRequest {
  guard request is Object(fields) else {
    { text: request.stringify(), details: [], }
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
        let detail : Json = {
          "capture": Json::string(id),
          "elements": c.get("elements").unwrap_or(Json::array([])),
          "findings": Json::array(findings.filter_map(f => on(f, id))),
        }
        details.push((path, detail.stringify()))
        let brief = c.copy()
        brief.remove("elements")
        brief["detail"] = Json::string(path)
        Json::object(brief)
      })
    _ => []
  }
  let body = fields.copy()
  body["scope"] = Json::array(scope)
  body["findings"] = by_rule(findings)
  body.remove("approved")
  { text: Json::object(body).stringify(), details, }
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
/// size: its bytes and its detail files', and a warning past
/// `reviewer_budget`.
pub fn VerdictRequest::size(self : VerdictRequest) -> String {
  let bytes = utf8_bytes(self.text)
  let largest = self.details.fold(init=0, (m, d) => {
    @cmp.maximum(m, utf8_bytes(d.1))
  })
  let said = "the reviewer reads a verdict request of \{kb(bytes)} (about \{bytes * 10 / 23 / 1000}k tokens) and \{self.details.length()} detail files of at most \{kb(largest)}"
  if bytes > reviewer_budget {
    "\{said}: past the budget of \{kb(reviewer_budget)}, a reviewer may refuse it as too long; review fewer captures at once against a base"
  } else {
    said
  }
}

///|
/// `bytes` in KB, rounded up.
fn kb(bytes : Int32) -> String {
  "\{(bytes + 999) / 1000} KB"
}

///|
/// The bytes of `text` in UTF-8.
fn utf8_bytes(text : String) -> Int32 {
  text
  .iter()
  .fold(init=0, (n, c) => {
    let code = c.to_int()
    n +
    (if code < 0x80 {
      1
    } else if code < 0x800 {
      2
    } else if code < 0x10000 {
      3
    } else {
      4
    })
  })
}
