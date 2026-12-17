///|
async test "approval recomputes the revision the host stamps on fixtures/revision" {
  let root = if @fs.exists("fixtures/revision") {
    "fixtures/revision"
  } else {
    "../fixtures/revision"
  }
  let expected = @fs.read_text("\{root}/revision.txt").trim().to_owned()
  assert_eq(source_revision(root), expected)
}

///|
async test "a catalog's edited value is another revision, a hidden file none" {
  @scratch.with_dir("revision", async fn(dir) {
    let write = async fn(path : String, text : String) {
      @fs.write_text("\{dir}/\{path}", text, create_mode=CreateOrTruncate)
    }
    @fs.mkdir("\{dir}/Sources")
    write("Package.swift", "")
    write("Sources/Localizable.xcstrings", "Bản nhạc")
    let before = source_revision(dir)
    write("Sources/Localizable.xcstrings", "Các bản nhạc")
    let after = source_revision(dir)
    assert_true(after != before)
    write("Sources/.DS_Store", "Finder's")
    @fs.mkdir("\{dir}/Sources/.editor")
    write("Sources/.editor/Saved.swift", "let saved = 1")
    assert_eq(source_revision(dir), after)
  })
}

///|
async test "a platform picks its host as the host's own variants do: fixtures/platforms.json" {
  let path = if @fs.exists("fixtures/platforms.json") {
    "fixtures/platforms.json"
  } else {
    "../fixtures/platforms.json"
  }
  guard @json.parse(@fs.read_text(path)) is Object(o) &&
    o.get("devices") is Some(Array(rows)) else {
    fail("\{path} holds no devices")
  }
  let seen = []
  for row in rows {
    guard row is Object(r) &&
      r.get("device") is Some(String(device)) &&
      r.get("target") is Some(String(target)) &&
      r.get("host") is Some(String(host)) &&
      @design.Platform::of_device(device) is Some(platform) else {
      fail("\{row.stringify()} is no device of a platform")
    }
    assert_eq(platform.name(), target)
    assert_eq(platform.host().name(), host)
    seen.push(device)
  }
  assert_eq(seen, @design.Platform::all().map(p => p.devices()).flatten())
}

///|
/// fixtures/verdict-group: what `moonlight verdicts` answered after the
/// owner decided TodoTide's three screens and two flows one by one and
/// signed them with one press of a virtual authenticator (its make.mjs).
priv struct Group {
  dir : String
  answer : Map[String, Json]
  rows : Array[Json]
}

///|
async fn group_fixture() -> Group {
  let dir = if @fs.exists("fixtures/verdict-group") {
    "fixtures/verdict-group"
  } else {
    "../fixtures/verdict-group"
  }
  guard @json.parse(@fs.read_text("\{dir}/verdicts.json")) is Object(answer) &&
    answer.get("verdicts") is Some(Array(rows)) else {
    fail("\{dir}/verdicts.json holds no verdicts")
  }
  { dir, answer, rows: rows.copy(), }
}

///|
/// Row `i`'s evidence, with `key` set to `value`.
fn Group::evidence(
  self : Group,
  i : Int32,
  key : String,
  value : String,
) -> Json {
  guard self.rows[i] is Object(row) && row.get("evidence") is Some(Object(e)) else {
    abort("no evidence")
  }
  let evidence = Map::from_iter(e.iter())
  evidence[key] = Json::string(value)
  let copy = Map::from_iter(row.iter())
  copy["evidence"] = Json::object(evidence)
  Json::object(copy)
}

///|
/// Row `i`'s evidence field `key`.
fn Group::field(self : Group, i : Int32, key : String) -> String {
  guard self.rows[i] is Object(row) &&
    row.get("evidence") is Some(Object(e)) &&
    e.get(key) is Some(String(value)) else {
    abort("no \{key}")
  }
  value
}

///|
/// Adds `row` as Moonlight's next verdict.
fn Group::push(self : Group, row : Json) -> Unit {
  guard row is Object(o) else { abort("no row") }
  let copy = Map::from_iter(o.iter())
  copy["id"] = Json::number((self.rows.length() + 1).to_double())
  self.rows.push(Json::object(copy))
}

///|
/// Each core flow of TodoTide, judged on the group's rows as they are now,
/// its key pinned and its captures the digests the owner signed.
async fn Group::decide(self : Group) -> Array[@approval.Decision] {
  let answer = Map::from_iter(self.answer.iter())
  answer["verdicts"] = Json::array(self.rows)
  guard @approval.verdicts(Json::object(answer)) is Ok(verdicts) &&
    self.answer.get("owner") is Some(Object(owner)) &&
    owner.get("public_key") is Some(String(pinned)) &&
    @approval.owner_key(pinned) is Ok(key) else {
    fail("the fixture does not read")
  }
  let shot = (screen, scenario, variant, digest) => @approval.Shot::{
    screen,
    scenario,
    variant,
    platform: "iPhone",
    host: Some("iOS"),
    runtime: None,
    limitations: [],
    digest,
    image: "",
  }
  let ledger = Map([])
  for flow in ["edit-item", "complete-item"] {
    guard recorded(self.dir, flow) is Some(r) else { fail("no \{flow}") }
    ledger[flow] = r
  }
  @approval.decide(
    [
      { id: "edit-item", summary: "", scenarios: ["edit-item"], flows: [], },
      {
        id: "complete-item",
        summary: "",
        scenarios: ["complete-item"],
        flows: [],
      },
    ],
    {
      project: "TodoTide",
      unpinned: "",
      signed: signed_by(key, verdicts),
      targets: [IOS],
      required: [],
      captured: Ok(
        Map([
          (
            "iOS",
            {
              shots: [
                shot(
                  "Editor", "edit-item", "iPhone-light-en", "06d5fc1f67904a836c1962f26ddf8b7112977f66f4bfa6d28fa7b5f8196a6bec",
                ),
                shot(
                  "Editor", "edit-item", "iPhone-dark-en", "42258b434159ca8cce3a8fe2bcc10a62e046c46ff108108efc7d67908cb31614",
                ),
                shot(
                  "List", "complete-item", "iPhone-light-en", "523ae0196b8e2c445b9a30a7a762483bf6e92e791e8381054672c60b7985846b",
                ),
              ],
              uncovered: [],
              crashed: {},
            },
          ),
        ]),
      ),
      compared: Map([]),
      ledger,
      verdicts,
    },
  )
}

///|
fn closed(
  decisions : Array[@approval.Decision],
) -> Array[(String, Array[String])] {
  decisions.filter(d => !d.open).map(d => (d.flow, d.reasons))
}

///|
async test "verdicts the owner signed in a group with one press each count, as Moonlight answered them" {
  let group = group_fixture()
  assert_eq(closed(group.decide()), [])
}

///|
async test "a member of a signed group edited, added, replayed or not in it counts for nothing, and the others still count" {
  // Edited: the statement says another source than the one the owner signed.
  let edited = group_fixture()
  edited.rows[3] = edited.evidence(
    3,
    "statement",
    edited
    .field(3, "statement")
    .replace(old="\"source\":\"HEAD\"", new="\"source\":\"f682909\""),
  )
  assert_eq(closed(edited.decide()), [
    (
      "edit-item",
      [
        "flow `edit-item`: its latest verdict (#4) is no owner's: its statement is not one of the group the owner signed: an edited or added member counts for nothing",
      ],
    ),
  ])
  // Added: a new statement, chained to the owner's last, under the group's
  // signature.
  let added = group_fixture()
  let statement = added.field(4, "statement")
  added.push(
    added.evidence(
      4,
      "statement",
      statement.replace(
        old="\"previous\":\"\"",
        new="\"previous\":\"\{@approval.sha256_hex(@utf8.encode(statement))}\"",
      ),
    ),
  )
  assert_eq(closed(added.decide()), [
    (
      "complete-item",
      [
        "flow `complete-item`: its latest verdict (#6) is no owner's: its statement is not one of the group the owner signed: an edited or added member counts for nothing",
      ],
    ),
  ])
  // Replayed: a member copied after itself.
  let replayed = group_fixture()
  replayed.push(replayed.rows[0])
  assert_eq(closed(replayed.decide()), [
    (
      "edit-item",
      [
        "screen `Editor` in scenario `edit-item`, variant `iPhone-light-en`: its latest verdict (#6) does not follow the one before it: a replayed or reordered statement counts for nothing",
      ],
    ),
  ])
  // A group edited to name one more member than the owner signed.
  let grown = group_fixture()
  grown.rows[2] = grown.evidence(
    2,
    "group",
    grown
    .field(2, "group")
    .replace(old="\"members\":[", new="\"members\":[\"\{"0".repeat(64)}\","),
  )
  assert_eq(closed(grown.decide()), [
    (
      "complete-item",
      [
        "screen `List` in scenario `complete-item`, variant `iPhone-light-en`: its latest verdict (#3) is no owner's: its signature is over another statement",
      ],
    ),
  ])
}
