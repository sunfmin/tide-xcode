///|
/// Runs the system's openssl, failing the test unless it succeeds.
async fn openssl(args : Array[String]) -> Unit {
  let ran = @process.run(
    "/usr/bin/openssl",
    args,
    stdin=Empty,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  guard ran.exit_code == 0 else {
    fail("openssl \{args.join(" ")}: \{ran.stderr_text()}")
  }
}

///|
/// A passkey of the test's own, standing in for the owner's authenticator:
/// a P-256 key made for this run, never kept.
priv struct Passkey {
  pem : String
  der : Bytes
}

///|
async fn passkey(root : String, name : String) -> Passkey {
  let pem = "\{root}/\{name}.pem"
  openssl(["ecparam", "-name", "prime256v1", "-genkey", "-noout", "-out", pem])
  openssl([
    "ec",
    "-in",
    pem,
    "-pubout",
    "-outform",
    "DER",
    "-out",
    "\{root}/\{name}.der",
  ])
  { pem, der: @fs.read_binary("\{root}/\{name}.der"), }
}

///|
/// A Moonlight store's verdicts, as `moonlight verdicts` answers them: each
/// a statement chained to the one before it on its subject and signed as
/// the browser signs it, a WebAuthn assertion on http://localhost.
priv struct Verdicts {
  root : String
  rows : Array[Json]
  last : Map[String, String]
}

///|
fn sha256(data : Bytes) -> Bytes {
  Bytes::from_array(@crypto.sha256(data).iter().collect())
}

///|
fn hex(data : Bytes) -> String {
  data.iter().map(b => b.to_hex()).join("")
}

///|
/// Adds the verdict `decision` on `subject` covering `covers`, signed by
/// `key`.
async fn Verdicts::sign(
  self : Verdicts,
  key : Passkey,
  subject : Json,
  covers : Json,
  decision~ : String = "approve",
) -> Unit {
  let statement : Json = {
    "moonlight": "verdict/1",
    "decision": Json::string(decision),
    "subject": subject,
    "covers": covers,
    "source": "test",
    "previous": Json::string(self.last.get(subject.stringify()).unwrap_or("")),
  }
  let text = statement.stringify()
  let client : Json = {
    "type": "webauthn.get",
    "challenge": Json::string(
      @base64.encode(sha256(@utf8.encode(text)), padding=false, url_safe=true),
    ),
    "origin": "http://localhost:8123",
    "crossOrigin": false,
  }
  let client = @utf8.encode(client.stringify())
  let authenticator = Bytes::from_array(
    [
      ..sha256(@utf8.encode("localhost")).to_array(),
      b'\x05',
      b'\x00',
      b'\x00',
      b'\x00',
      b'\x07',
    ],
  )
  let message = "\{self.root}/message"
  @fs.write_binary(
    message,
    Bytes::from_array([..authenticator.to_array(), ..sha256(client).to_array()]),
    create_mode=CreateOrTruncate,
  )
  openssl([
    "dgst",
    "-sha256",
    "-sign",
    key.pem,
    "-out",
    "\{self.root}/signature",
    message,
  ])
  self.rows.push({
    "id": Json::number((self.rows.length() + 1).to_double()),
    "subject": subject,
    "decision": Json::string(decision),
    "verified": true,
    "current": true,
    "evidence": {
      "statement": Json::string(text),
      "credential": "owner",
      "authenticator": Json::string(@base64.encode(authenticator)),
      "client": Json::string(@base64.encode(client)),
      "signature": Json::string(
        @base64.encode(@fs.read_binary("\{self.root}/signature")),
      ),
    },
  })
  self.last[subject.stringify()] = hex(sha256(@utf8.encode(text)))
}

///|
/// Writes the verdicts where `--verdicts` reads them: their path.
async fn Verdicts::file(self : Verdicts) -> String {
  let path = "\{self.root}/verdicts.json"
  let answer : Json = {
    "owner": { "credential": "owner", "key": "", "enrolled": "" },
    "verdicts": Json::array(self.rows),
    "requests": [],
  }
  @fs.write_text(path, answer.stringify(), create_mode=CreateOrTruncate)
  path
}

///|
fn visual(variant : String) -> Json {
  {
    "kind": "visual",
    "project": "Todo",
    "screen": "detail",
    "scenario": "complete-item",
    "variant": Json::string(variant),
  }
}

///|
let flow_subject : Json = {
  "kind": "flow",
  "project": "Todo",
  "flow": "complete-item",
}

///|
/// The project's revision as the host stamps it, from its sources as they are.
async fn revision_of(dir : String) -> String {
  let sources = []
  @fs.walk("\{dir}/Sources", (path, names) => {
    for name in names {
      if name.has_suffix(".swift") {
        let file = "\{path}/\{name}"
        sources.push((file[dir.length():].to_owned(), @fs.read_binary(file)))
      }
    }
  })
  @approval.revision(@fs.read_binary("\{dir}/Package.swift"), sources)
}

///|
/// Writes the captures of `complete-item` in two variants, as `tide-host
/// captures` writes them, of the sources as they are: the manifest's path.
async fn capture(
  dir : String,
  out : String,
  dark~ : Bytes = b"PNG dark",
) -> String {
  let captures = []
  for variant in [("iphone-light", b"PNG light"), ("iphone-dark", dark)] {
    let path = "\{out}/complete-item/\{variant.0}.png"
    @fs.mkdir("\{out}/complete-item", recursive=true, allow_existing=true)
    @fs.write_binary(path, variant.1, create_mode=CreateOrTruncate)
    captures.push(
      (
        {
          "path": Json::string(path),
          "sha256": Json::string(@approval.sha256_hex(variant.1)),
          "scenario": "complete-item",
          "screen": "detail",
          "variant": Json::string(variant.0),
        } : Json),
    )
  }
  let manifest : Json = {
    "prototype": "Todo",
    "revision": Json::string(revision_of(dir)),
    "captures": Json::array(captures),
    "failing": {},
  }
  @fs.write_text(
    "\{out}/manifest.json",
    manifest.stringify(),
    create_mode=CreateOrTruncate,
  )
  "\{out}/manifest.json"
}

///|
/// Records the flow `complete-item` in the project's trot-cli ledger, its
/// last step reaching `last`.
async fn record_flow(dir : String, last~ : String = "done") -> Unit {
  @fs.mkdir(
    "\{dir}/qa/flows/complete-item",
    recursive=true,
    allow_existing=true,
  )
  @fs.mkdir("\{dir}/e2e", recursive=true, allow_existing=true)
  let flow : Json = {
    "kind": "trot-cli.flow",
    "version": 1,
    "name": "complete-item",
    "title": "Complete an item",
    "description": "Open an item, mark it done, return to the list",
    "engine": "scene",
    "script": "e2e/complete-item.spec.ts",
    "steps": [
      {
        "name": "Open",
        "description": "The item",
        "screen": "detail",
        "state": "open",
      },
      {
        "name": "Done",
        "description": "Marked done",
        "screen": "list",
        "state": last,
      },
    ],
  }
  @fs.write_text(
    "\{dir}/qa/flows/complete-item/flow.json",
    flow.stringify(),
    create_mode=CreateOrTruncate,
  )
  @fs.write_text(
    "\{dir}/e2e/complete-item.spec.ts",
    "// press done, expect the list\n",
    create_mode=CreateOrTruncate,
  )
}

///|
/// The ledger's flow `complete-item` as Moonlight covers it.
async fn flow_covers(dir : String) -> Json {
  let definition = @json.parse(
    @fs.read_text("\{dir}/qa/flows/complete-item/flow.json"),
  )
  guard @approval.recorded(
      definition,
      Some(@fs.read_binary("\{dir}/e2e/complete-item.spec.ts")),
    )
    is Ok(r) else {
    fail("the flow does not read")
  }
  { "steps": Json::string(r.steps), "script": Json::string(r.script) }
}

///|
/// Each core flow's integration and its reasons, as `inspect` answers.
async fn integration(
  exe : String,
  dir : String,
  verdicts : String,
  captures : String,
) -> Map[String, (String, Array[String], Int32)] {
  let (code, out) = tide(exe, [
    "inspect", dir, "--verdicts", verdicts, "--captures", captures,
  ])
  guard code == 0 && field(out, "core_flows") is Array(flows) else {
    fail("inspect exited \{code}: \{out.stringify()}")
  }
  let found = Map([])
  for f in flows {
    guard field(f, "id") is String(id) &&
      field(f, "integration") is String(state) &&
      field(f, "why") is Array(why) &&
      field(f, "review") is Array(review) else {
      fail("a core flow without its integration: \{f.stringify()}")
    }
    found[id] = (
      state,
      why.map(w => {
        guard w is String(w) else { "" }
        w
      }),
      review.length(),
    )
  }
  found
}

///|
async test "inspect opens a core flow only on the pinned owner's signed verdicts, and keeps it closed on forged, replayed, stale and insufficient ones" {
  let exe = binary()
  let root = scratch()
  let dir = todo(exe, root)
  let owner = passkey(root, "owner")
  let agent = passkey(root, "agent")
  // A second core flow, which the owner has not reviewed: it stays closed
  // whatever happens to the first, and the first opens without it.
  redeclare(dir, "core_flows", [
    {
      "id": "complete-item",
      "summary": "Open an item, mark it done, and return to the list.",
      "scenarios": ["complete-item"],
    },
    { "id": "add-item", "summary": "Add an item.", "scenarios": ["add-item"] },
  ])
  record_flow(dir)
  let captures = capture(dir, "\{root}/captures")
  let v : Verdicts = { root, rows: [], last: Map([]), }
  v.sign(owner, visual("iphone-light"), {
    "version": 1,
    "digest": Json::string(@approval.sha256_hex(b"PNG light")),
  })
  v.sign(owner, visual("iphone-dark"), {
    "version": 2,
    "digest": Json::string(@approval.sha256_hex(b"PNG dark")),
  })
  v.sign(owner, flow_subject, flow_covers(dir))
  // No key pinned: nothing verifies.
  let now = integration(exe, dir, v.file(), captures)
  guard now.get("complete-item") is Some(("closed", why, 3)) else {
    fail("open without a pinned key: \{now.keys().collect().join(", ")}")
  }
  assert_true(why[0].contains("no owner key is pinned"), msg=why[0])
  redeclare(dir, "owner_key", Json::string(@base64.encode(owner.der)))
  let now = integration(exe, dir, v.file(), captures)
  assert_eq(now.get("complete-item"), Some(("open", [], 0)))
  guard now.get("add-item") is Some(("closed", why, 1)) else {
    fail("add-item open: \{now.keys().collect().join(", ")}")
  }
  assert_eq(why, [
    "scenario `add-item` has no capture: run `tide-host captures` on the project",
    "flow `add-item` is not recorded: record qa/flows/add-item/flow.json with trot-cli (`trot-cli explore --help`)",
  ])
  // No captures named: insufficient.
  let (_, out) = tide(exe, ["inspect", dir, "--verdicts", v.file()])
  assert_true(
    out.stringify().contains("no captures named"),
    msg=out.stringify(),
  )
  // Forged: an approval another key signed, chained as the owner's would be.
  let kept = v.rows.copy()
  let last = Map::from_iter(v.last.iter())
  v.sign(agent, flow_subject, flow_covers(dir))
  assert_eq(
    integration(exe, dir, v.file(), captures).get("complete-item"),
    Some(
      (
        "closed",
        [
          "flow `complete-item`: its latest verdict (#4) is not signed by the pinned owner key",
        ],
        1,
      ),
    ),
  )
  // Replayed: the owner reopens it, and the old approval is copied after.
  let v : Verdicts = { root, rows: kept, last, }
  v.sign(owner, flow_subject, flow_covers(dir), decision="reopen")
  assert_eq(
    integration(exe, dir, v.file(), captures).get("complete-item"),
    Some(("closed", ["flow `complete-item`: the owner reopened it (#4)"], 1)),
  )
  guard v.rows[2] is Object(old) else { fail("no approval") }
  let replayed = Map::from_iter(old.iter())
  replayed["id"] = 5
  v.rows.push(Json::object(replayed))
  assert_eq(
    integration(exe, dir, v.file(), captures).get("complete-item"),
    Some(
      (
        "closed",
        [
          "flow `complete-item`: its latest verdict (#5) does not follow the one before it: a replayed or reordered statement counts for nothing",
        ],
        1,
      ),
    ),
  )
  // The owner approves it again.
  v.rows.pop() |> ignore
  v.sign(owner, flow_subject, flow_covers(dir))
  let file = v.file()
  assert_eq(
    integration(exe, dir, file, captures).get("complete-item"),
    Some(("open", [], 0)),
  )
  // A changed transition behind identical PNGs reopens the flow alone.
  record_flow(dir, last="archived")
  assert_eq(
    integration(exe, dir, file, captures).get("complete-item"),
    Some(
      (
        "closed",
        [
          "flow `complete-item`: its route or intermediate states changed since the owner approved it (#5); an unchanged image approves no behavior",
        ],
        1,
      ),
    ),
  )
  record_flow(dir)
  // One changed variant reopens that variant alone.
  let changed = capture(dir, "\{root}/captures-2", dark=b"PNG dark, moved")
  assert_eq(
    integration(exe, dir, file, changed).get("complete-item"),
    Some(
      (
        "closed",
        [
          "screen `detail` in scenario `complete-item`, variant `iphone-dark`: its image changed since the owner approved it (#2)",
        ],
        1,
      ),
    ),
  )
  // An unrelated source change: the old captures are stale, and the new
  // ones, the same PNGs, keep every decision.
  @fs.write_text(
    "\{dir}/Sources/TodoApp/Unrelated.swift",
    "let unrelated = 1\n",
    create_mode=CreateOrTruncate,
  )
  guard integration(exe, dir, file, captures).get("complete-item")
    is Some(("closed", [stale], 0)) else {
    fail("stale captures judged")
  }
  assert_true(stale.contains("run `tide-host captures` again"), msg=stale)
  let again = capture(dir, "\{root}/captures-3")
  assert_eq(
    integration(exe, dir, file, again).get("complete-item"),
    Some(("open", [], 0)),
  )
  // An edited image under an unchanged manifest judges nothing.
  @fs.write_binary(
    "\{root}/captures-3/complete-item/iphone-dark.png",
    b"edited",
    create_mode=CreateOrTruncate,
  )
  guard integration(exe, dir, file, again).get("complete-item")
    is Some(("closed", [edited], 0)) else {
    fail("an edited image judged")
  }
  assert_true(edited.contains("is not the one its capture names"), msg=edited)
}
