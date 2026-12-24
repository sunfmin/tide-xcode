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
/// Adds an approval of `subject` covering `covers`, signed by
/// `key`.
async fn Verdicts::sign(
  self : Verdicts,
  key : Passkey,
  subject : Json,
  covers : Json,
) -> Unit {
  let statement : Json = {
    "moonlight": "verdict/1",
    "decision": "approve",
    "subject": subject,
    "covers": covers,
    "source": "test",
    "previous": Json::string(self.last.get(subject.stringify()).unwrap_or("")),
  }
  let text = statement.stringify()
  let client : Json = {
    "type": "webauthn.get",
    "challenge": Json::string(
      @base64.encode(
        @approval.sha256(@utf8.encode(text)),
        padding=false,
        url_safe=true,
      ),
    ),
    "origin": "http://localhost:8123",
    "crossOrigin": false,
  }
  let client = @utf8.encode(client.stringify())
  let authenticator = Bytes::from_array(
    [
      ..@approval.sha256(@utf8.encode("localhost")).to_array(),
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
    Bytes::from_array(
      [..authenticator.to_array(), ..@approval.sha256(client).to_array()],
    ),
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
    "decision": "approve",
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
  self.last[subject.stringify()] = @approval.sha256_hex(@utf8.encode(text))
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
let flow_subject : Json = flow_of("complete-item")

///|
/// The Moonlight subject of the recorded flow `name`.
fn flow_of(name : String) -> Json {
  { "kind": "flow", "project": "Todo", "flow": Json::string(name) }
}

///|
/// The design system of the project at `dir`, requiring every screen in
/// `locales` alone.
async fn require_locales(dir : String, locales : Json) -> Unit {
  let path = "\{dir}/\{@project.design_system_path}"
  guard @json.parse(@fs.read_text(path)) is Object(o) &&
    o.get("variants") is Some(Object(variants)) else {
    fail("the design system requires no variants")
  }
  variants["locales"] = locales
  @fs.write_text(
    path,
    Json::object(o).stringify(),
    create_mode=CreateOrTruncate,
  )
}

///|
/// The project's revision as the host stamps it, from its sources as they
/// are: a project `new` wrote hides no file under them.
async fn revision_of(dir : String) -> String {
  let sources = []
  @fs.walk("\{dir}/Sources", (path, names) => {
    for name in names {
      let file = "\{path}/\{name}"
      if @fs.kind(file) == Regular {
        sources.push((file[dir.length():].to_owned(), @fs.read_binary(file)))
      }
    }
  })
  @approval.revision(@fs.read_binary("\{dir}/Package.swift"), sources)
}

///|
/// The iPhone's captures at the base text size, each its variant, PNG and
/// device.
let iphones : Array[(String, Bytes, String)] = [
  ("iphone-6.3-light-en-large", b"PNG iphone", "iPhone"),
  ("iphone-6.3-dark-en-large", b"PNG iphone dark", "iPhone"),
]

///|
/// The iPhone's and the iPad's.
let mobile : Array[(String, Bytes, String)] = [
  ..iphones,
  ("ipad-13-light-en-large", b"PNG ipad", "iPad"),
  ("ipad-13-dark-en-large", b"PNG ipad dark", "iPad"),
]

///|
/// Writes the captures of `complete-item` in `variants` (each its name,
/// PNG and device), as `host`'s `tide-xcode host <dir> captures` writes them, of the
/// sources as they are, and `uncovered`, the variants it left to another
/// host: the manifest's path. By default the macOS host's two Mac variants.
/// Each capture records `runtime`, as the host measured it, and
/// `approximations`, when given.
async fn capture(
  dir : String,
  out : String,
  host~ : String = "macOS",
  runtime~ : Json? = None,
  approximations~ : Array[String] = [],
  variants~ : Array[(String, Bytes, String)] = [
    ("mac-light-en-large", b"PNG light", "Mac"),
    ("mac-dark-en-large", b"PNG dark", "Mac"),
  ],
  uncovered~ : Array[Json] = [],
  runtimes~ : Map[String, Json] = {},
) -> String {
  let captures = []
  for variant in variants {
    let path = "\{out}/complete-item/\{variant.0}.png"
    @fs.mkdir("\{out}/complete-item", recursive=true, allow_existing=true)
    @fs.write_binary(path, variant.1, create_mode=CreateOrTruncate)
    let c : Map[String, Json] = {
      "path": Json::string(path),
      "sha256": Json::string(@approval.sha256_hex(variant.1)),
      "width": 2048,
      "height": 1440,
      "scale": 2,
      "session": Json::string("capture-complete-item-\{variant.0}"),
      "scenario": "complete-item",
      "screen": "detail",
      "variant": Json::string(variant.0),
      "platform": Json::string(variant.2),
      "host": Json::string(host),
      "presentation": {},
      "revision": Json::string(revision_of(dir)),
      "semantics": [],
      "approximations": ToJson::to_json(approximations),
    }
    let drew = match runtimes.get(variant.0) {
      Some(r) => Some(r)
      None => runtime
    }
    if drew is Some(r) {
      c["runtime"] = r
    }
    captures.push(Json::object(c))
  }
  let manifest : Json = {
    "prototype": "Todo",
    "revision": Json::string(revision_of(dir)),
    "host": Json::string(host),
    "captures": Json::array(captures),
    "uncovered": Json::array(uncovered),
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
/// Records the flow `name` in the project's trot-cli ledger, bound to
/// `target` (none: unbound) and last replayed with `verdict` on `runtime`
/// (by default a device of the target's family; no `verdict`: never
/// replayed). Every flow shares the script `e2e/complete-item.spec.ts`.
async fn record_flow(
  dir : String,
  name~ : String = "complete-item",
  target~ : (String, String)? = Some(("macos", "mac")),
  verdict~ : String? = Some("green"),
  runtime~ : Json? = None,
) -> Unit {
  @fs.mkdir("\{dir}/qa/flows/\{name}", recursive=true, allow_existing=true)
  @fs.mkdir("\{dir}/e2e", recursive=true, allow_existing=true)
  let bound = match target {
    Some((platform, family)) =>
      Some(
        (
          {
            "platform": Json::string(platform),
            "deviceFamily": Json::string(family),
          } : Json),
      )
    None => None
  }
  let flow : Map[String, Json] = {
    "kind": "trot-cli.flow",
    "version": 1,
    "name": Json::string(name),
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
        "state": "done",
      },
    ],
  }
  if bound is Some(t) {
    flow["target"] = t
  }
  @fs.write_text(
    "\{dir}/qa/flows/\{name}/flow.json",
    Json::object(flow).stringify(),
    create_mode=CreateOrTruncate,
  )
  let replay = "\{dir}/qa/flows/\{name}/replay.json"
  match verdict {
    None => if @fs.exists(replay) { @fs.remove(replay) }
    Some(verdict) => {
      let record : Map[String, Json] = {
        "kind": "trot-cli.replay",
        "version": 1,
        "commit": "f0eb7b1",
        "verdict": Json::string(verdict),
        "findings": [],
        "pictures": [],
      }
      if bound is Some(t) && target is Some((platform, family)) {
        record["target"] = t
        record["runtime"] = runtime.unwrap_or({
          "platform": Json::string(platform),
          "deviceFamily": Json::string(family),
          "environment": "device",
          "osVersion": "27.2",
        })
      }
      @fs.write_text(
        replay,
        Json::object(record).stringify(),
        create_mode=CreateOrTruncate,
      )
    }
  }
  @fs.write_text(
    "\{dir}/e2e/complete-item.spec.ts",
    "// press done, expect the list\n",
    create_mode=CreateOrTruncate,
  )
}

///|
/// The ledger's flow `name` as Moonlight covers it.
async fn flow_covers(dir : String, name~ : String = "complete-item") -> Json {
  let definition = @json.parse(
    @fs.read_text("\{dir}/qa/flows/\{name}/flow.json"),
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
  more~ : Array[String] = [],
  approved~ : Array[String] = [],
) -> Map[String, (String, Array[String], Int32)] {
  let args = ["inspect", dir, "--verdicts", verdicts, "--captures", captures]
  for m in more {
    args.append(["--captures", m])
  }
  for png in approved {
    args.append(["--approved", png])
  }
  let (code, out) = tide(exe, args)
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
async test "inspect opens a core flow only on the pinned owner's signed verdicts, and keeps it closed on forged, stale and insufficient ones" {
  let exe = binary()
  @scratch.with_dir("project", async fn(root) {
    let dir = todo(exe, root)
    require_locales(dir, ["en"])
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
    // A Mac app: the macOS host's captures are all its evidence.
    redeclare(dir, "platforms", ["macOS"])
    record_flow(dir)
    let captures = capture(dir, "\{root}/captures")
    let v : Verdicts = { root, rows: [], last: Map([]), }
    v.sign(owner, visual("mac-light-en-large"), {
      "version": 1,
      "digest": Json::string(@approval.sha256_hex(b"PNG light")),
    })
    v.sign(owner, visual("mac-dark-en-large"), {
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
    // Approved, and resting on what nobody has seen work: closed (ADR 0168).
    let plan = "\{dir}/design/plan.md"
    let text = @fs.read_text(plan)
    let write = text => @fs.write_text(plan, text, create_mode=CreateOrTruncate)
    write(
      text.replace(
        old="- Nothing assumed:",
        new="- Assumed [task]: a tick reaches the watch.\n- Rests on it: `complete-item`.\n- Was:",
      ),
    )
    guard integration(exe, dir, v.file(), captures).get("complete-item")
      is Some(("closed", [why], 0)) else {
      fail("open on an open assumption")
    }
    assert_true(why.contains("a tick reaches the watch"), msg=why)
    write(text)
    guard now.get("add-item") is Some(("closed", why, 1)) else {
      fail("add-item open: \{now.keys().collect().join(", ")}")
    }
    assert_eq(why, [
      "scenario `add-item` has no capture: run `tide-xcode host <dir> captures` on the project",
      "flow `add-item`, for macos/mac, is not recorded: record qa/flows/add-item/flow.json with trot-cli bound to macos/mac (`trot-cli explore begin --target macos/mac`), and name it in the core flow's `flows`",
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
    // The owner's own approval, as it was, opens it again.
    let v : Verdicts = { root, rows: kept, last, }
    let file = v.file()
    assert_eq(
      integration(exe, dir, file, captures).get("complete-item"),
      Some(("open", [], 0)),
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
    assert_true(
      stale.contains("run `tide-xcode host <dir> captures` again"),
      msg=stale,
    )
    let again = capture(dir, "\{root}/captures-3")
    assert_eq(
      integration(exe, dir, file, again).get("complete-item"),
      Some(("open", [], 0)),
    )
    // A corrected translation: captures of the old words are refused.
    let catalog = "\{dir}/Sources/TodoApp/Localizable.xcstrings"
    let words = @fs.read_text(catalog)
    @fs.write_text(catalog, "\{words}\n", create_mode=CreateOrTruncate)
    guard integration(exe, dir, file, again).get("complete-item")
      is Some(("closed", [stale], 0)) else {
      fail("captures of the old words judged")
    }
    assert_true(
      stale.contains("run `tide-xcode host <dir> captures` again"),
      msg=stale,
    )
    @fs.write_text(catalog, words, create_mode=CreateOrTruncate)
    // An edited image under an unchanged manifest judges nothing.
    @fs.write_binary(
      "\{root}/captures-3/complete-item/mac-dark-en-large.png",
      b"edited",
      create_mode=CreateOrTruncate,
    )
    guard integration(exe, dir, file, again).get("complete-item")
      is Some(("closed", [edited], 0)) else {
      fail("an edited image judged")
    }
    assert_true(edited.contains("is not the one its capture names"), msg=edited)
    // The app targets iOS too: its Mac approvals hold, and the iPhone
    // variants no manifest holds keep the flow closed, with the remedy.
    redeclare(dir, "platforms", ["iOS", "macOS"])
    let mixed = capture(dir, "\{root}/captures-4")
    assert_eq(
      integration(exe, dir, file, mixed).get("complete-item"),
      Some(
        (
          "closed",
          [
            "scenario `complete-item` has no capture in variant `iphone-6.3-light-en-large`: only an iOS host renders iOS: pass the iOS host's manifest too, `--captures` once per host",
            "scenario `complete-item` has no capture in variant `iphone-6.3-dark-en-large`: only an iOS host renders iOS: pass the iOS host's manifest too, `--captures` once per host",
            // The Mac's recorded flow judges no iPhone.
             "flow `complete-item`, for ios/iphone: it is bound to macos/mac, not ios/iphone: name the flow recorded for ios/iphone in the core flow's `flows`",
          ],
          0,
        ),
      ),
    )
    // A recorded flow whose script is gone is judged on nothing, and says so.
    @fs.remove("\{dir}/e2e/complete-item.spec.ts")
    guard integration(exe, dir, file, captures).get("complete-item")
      is Some(("closed", why, _)) else {
      fail("a flow without its script judged")
    }
    assert_true(
      why
      .iter()
      .any(w => {
        w.contains(
          "names the script `e2e/complete-item.spec.ts`, which is missing",
        )
      }),
      msg=why.join("; "),
    )
  })
}

///|
async test "inspect keeps an approval of a capture drawn again one colour level apart, given the approved picture, and not two" {
  let exe = binary()
  @scratch.with_dir("project", async fn(root) {
    let dir = todo(exe, root)
    require_locales(dir, ["en"])
    let owner = passkey(root, "owner")
    redeclare(dir, "platforms", ["macOS"])
    redeclare(dir, "owner_key", Json::string(@base64.encode(owner.der)))
    record_flow(dir)
    // What `inspect` answers once the light capture approved as `drawn` is
    // drawn as `now`, given the pictures `approved`.
    let judged = async fn(
      drawn : String,
      now : String,
      approved : Array[String],
    ) {
      let v : Verdicts = { root, rows: [], last: Map([]), }
      for
        shot in [
          ("mac-light-en-large", frame(drawn).1, 7),
          ("mac-dark-en-large", b"PNG dark", 8),
        ] {
        v.sign(owner, visual(shot.0), {
          "version": Json::number(shot.2.to_double()),
          "digest": Json::string(@approval.sha256_hex(shot.1)),
        })
      }
      v.sign(owner, flow_subject, flow_covers(dir))
      let captures = capture(dir, "\{root}/captures", variants=[
        ("mac-light-en-large", frame(now).1, "Mac"),
        ("mac-dark-en-large", b"PNG dark", "Mac"),
      ])
      integration(exe, dir, v.file(), captures, approved~).get("complete-item")
    }
    let one = frame("one-drawn").0
    let two = frame("two-drawn").0
    assert_eq(
      judged("one-drawn", "one-settled", [two, one]),
      Some(("open", [], 0)),
    )
    // Without the approved picture, the reason says how to pass it.
    guard judged("one-drawn", "one-settled", [two])
      is Some(("closed", [why], 1)) else {
      fail("judged without the approved picture")
    }
    assert_true(why.contains("`moonlight image 7 --out <png>`"), msg=why)
    guard judged("two-drawn", "two-settled", [two])
      is Some(("closed", [why], 1)) else {
      fail("two levels apart judged one version")
    }
    assert_true(
      why.has_suffix("its image changed since the owner approved it (#1)"),
      msg=why,
    )
  })
}

///|
async test "inspect opens an iOS and Mac flow on each host's manifest, and keeps it closed naming the host whose manifest is missing" {
  let exe = binary()
  @scratch.with_dir("project", async fn(root) {
    let dir = todo(exe, root)
    require_locales(dir, ["en"])
    let owner = passkey(root, "owner")
    redeclare(dir, "platforms", ["iOS", "macOS"])
    redeclare(dir, "owner_key", Json::string(@base64.encode(owner.der)))
    name_flows(dir, { "ios/iphone": "complete-item-iphone" })
    record_flow(dir)
    record_flow(
      dir,
      name="complete-item-iphone",
      target=Some(("ios", "iphone")),
    )
    let mac = capture(dir, "\{root}/mac")
    let ios = capture(dir, "\{root}/ios", host="iOS", variants=iphones)
    let v : Verdicts = { root, rows: [], last: Map([]), }
    for
      shot in [
        ("mac-light-en-large", b"PNG light"),
        ("mac-dark-en-large", b"PNG dark"),
        ("iphone-6.3-light-en-large", b"PNG iphone"),
        ("iphone-6.3-dark-en-large", b"PNG iphone dark"),
      ] {
      v.sign(owner, visual(shot.0), {
        "version": 1,
        "digest": Json::string(@approval.sha256_hex(shot.1)),
      })
    }
    v.sign(owner, flow_subject, flow_covers(dir))
    v.sign(
      owner,
      flow_of("complete-item-iphone"),
      flow_covers(dir, name="complete-item-iphone"),
    )
    let file = v.file()
    // Each capture approved on its own host, each host's manifest named: open.
    assert_eq(
      integration(exe, dir, file, mac, more=[ios]).get("complete-item"),
      Some(("open", [], 0)),
    )
    assert_eq(
      integration(exe, dir, file, ios, more=[mac]).get("complete-item"),
      Some(("open", [], 0)),
    )
    // Either dropped: closed, naming the host whose manifest is missing.
    guard integration(exe, dir, file, mac).get("complete-item")
      is Some(("closed", why, 0)) else {
      fail("open without the iOS host's manifest")
    }
    assert_eq(why.length(), 2)
    assert_true(
      why.iter().all(w => w.contains("pass the iOS host's manifest too")),
      msg=why.join("; "),
    )
    guard integration(exe, dir, file, ios).get("complete-item")
      is Some(("closed", why, 0)) else {
      fail("open without the macOS host's manifest")
    }
    assert_eq(why.length(), 2)
    assert_true(
      why.iter().all(w => w.contains("pass the macOS host's manifest too")),
      msg=why.join("; "),
    )
    // Drawn without one of the design system's locales: each variant of it
    // at the base text size is named, and no other.
    require_locales(dir, ["en", "zh-Hans"])
    guard integration(exe, dir, file, mac, more=[ios]).get("complete-item")
      is Some(("closed", why, 0)) else {
      fail("open without zh-Hans")
    }
    assert_eq(why.map(w => w.split("`").to_array()[3].to_owned()), [
      "iphone-6.3-light-zh-Hans-large", "iphone-6.3-dark-zh-Hans-large", "mac-light-zh-Hans-large",
      "mac-dark-zh-Hans-large",
    ])
    require_locales(dir, ["en"])
    // The macOS host's twice: refused, naming both hosts.
    guard integration(exe, dir, file, mac, more=[mac]).get("complete-item")
      is Some(("closed", [twice], 0)) else {
      fail("two macOS manifests judged")
    }
    assert_true(
      twice.contains("two manifests of the macOS host") &&
      twice.contains("none of the iOS host's"),
      msg=twice,
    )
    // A manifest that names no host is none a host wrote: refused.
    let bare = "\{root}/bare.json"
    guard @json.parse(@fs.read_text(ios)) is Object(o) else { fail("no ios") }
    o.remove("host")
    @fs.write_text(
      bare,
      Json::object(o).stringify(),
      create_mode=CreateOrTruncate,
    )
    guard integration(exe, dir, file, mac, more=[bare]).get("complete-item")
      is Some(("closed", [hostless], 0)) else {
      fail("a manifest naming no host judged")
    }
    assert_true(
      hostless.contains("bare.json is not what this tide-xcode's host writes") &&
      hostless.contains("host"),
      msg=hostless,
    )
  })
}

///|
/// A runtime as a host measures it at launch (`HostRuntime`), in a
/// simulator with `simulator`.
fn measured(
  system : String,
  idiom : String,
  on_mac : Bool,
  simulator~ : Bool = false,
) -> Json {
  let m : Map[String, Json] = {
    "pid": 1,
    "system": Json::string(system),
    "model": "Mac17,14",
    "iOSAppOnMac": Json::boolean(on_mac),
    "idiom": Json::string(idiom),
    "screenScale": 2,
    "screenWidth": 1512,
    "screenHeight": 982,
    "textScales": false,
  }
  if simulator {
    m["simulator"] = true
    m["textScales"] = true
  }
  Json::object(m)
}

///|
async test "inspect counts the iOS host's app on a Mac and a simulator of each family for iPhone and iPad, naming its environment, and keeps an iPhone capture the macOS host drew closed with the remedy" {
  let exe = binary()
  @scratch.with_dir("project", async fn(root) {
    let dir = todo(exe, root)
    require_locales(dir, ["en"])
    let owner = passkey(root, "owner")
    redeclare(dir, "platforms", ["iOS", "iPadOS"])
    redeclare(dir, "owner_key", Json::string(@base64.encode(owner.der)))
    name_flows(dir, {
      "ios/iphone": "complete-item-iphone",
      "ipados/ipad": "complete-item-ipad",
    })
    // Each replayed green by the iOS host's app on the Mac.
    let compatibility : Json = {
      "platform": "ipados",
      "deviceFamily": "mac",
      "environment": "compatibility",
      "osVersion": "27.2",
    }
    record_flow(
      dir,
      name="complete-item-iphone",
      target=Some(("ios", "iphone")),
      runtime=Some(compatibility),
    )
    record_flow(
      dir,
      name="complete-item-ipad",
      target=Some(("ipados", "ipad")),
      runtime=Some(compatibility),
    )
    let ios = capture(
      dir,
      "\{root}/ios",
      host="iOS",
      runtime=Some(measured("iPadOS 27.2", "pad", true)),
      approximations=["a safe area", "a software keyboard"],
      variants=mobile,
      uncovered=[
        {
          "variant": "iphone-6.3-light-en-accessibility3",
          "platform": "iPhone",
          "reason": "this runtime draws every text size as Large",
        },
      ],
    )
    let v : Verdicts = { root, rows: [], last: Map([]), }
    for shot in mobile {
      v.sign(owner, visual(shot.0), {
        "version": 1,
        "digest": Json::string(@approval.sha256_hex(shot.1)),
      })
    }
    for name in ["complete-item-iphone", "complete-item-ipad"] {
      v.sign(owner, flow_of(name), flow_covers(dir, name~))
    }
    let file = v.file()
    let flow = (captures : String) => {
      let (code, out) = tide(exe, [
        "inspect", dir, "--verdicts", file, "--captures", captures,
      ])
      guard code == 0 &&
        field(out, "core_flows") is Array(flows) &&
        flows.iter().find_first(f => field(f, "id") is String("complete-item"))
        is Some(f) else {
        fail("inspect exited \{code}: \{out.stringify()}")
      }
      f
    }
    // The iOS host's app on a Mac, in compatibility mode: it counts for both,
    // each capture's environment and what it does not show named.
    let counted = flow(ios)
    assert_eq(field(counted, "integration"), Json::string("open"))
    // The largest text, which no runtime the owner can approve draws, is
    // listed beside the open flow, by the iOS host's own reason.
    guard field(counted, "text_sizes") is Array([String(larger), ..] as all) else {
      fail("no text sizes: \{counted.stringify()}")
    }
    assert_eq(all.length(), 4)
    assert_eq(
      larger, "scenario `complete-item` has no capture in variant `iphone-6.3-light-en-accessibility3`: this runtime draws every text size as Large",
    )
    guard field(counted, "environments") is Array(named) && named.length() == 4 else {
      fail("no environments: \{counted.stringify()}")
    }
    for e in named {
      guard e is String(e) else { fail("not text") }
      assert_true(
        e.contains("drawn by ipados on a mac (compatibility, 27.2)") &&
        e.contains("a safe area; a software keyboard"),
        msg=e,
      )
    }
    // Each drawn in a simulator of its family (ADR 0017, 2026-12-14): it
    // counts, `inspect` naming the simulator that drew it.
    let simulated = capture(
      dir,
      "\{root}/simulators",
      host="iOS",
      approximations=["no touch, haptics or device sensors"],
      runtimes={
        "iphone-6.3-light-en-large": measured(
          "iOS 27.2",
          "phone",
          false,
          simulator=true,
        ),
        "iphone-6.3-dark-en-large": measured(
          "iOS 27.2",
          "phone",
          false,
          simulator=true,
        ),
        "ipad-13-light-en-large": measured(
          "iPadOS 27.2",
          "pad",
          false,
          simulator=true,
        ),
        "ipad-13-dark-en-large": measured(
          "iPadOS 27.2",
          "pad",
          false,
          simulator=true,
        ),
      },
      variants=mobile,
    )
    let in_simulators = flow(simulated)
    assert_eq(field(in_simulators, "integration"), Json::string("open"))
    guard field(in_simulators, "environments") is Array(named) &&
      named.map(e => e.stringify()).join("\n") is listed &&
      named.length() == 4 else {
      fail("no environments: \{in_simulators.stringify()}")
    }
    assert_true(
      listed.contains("drawn by ios on an iphone (simulator, 27.2)") &&
      listed.contains("drawn by ipados on an ipad (simulator, 27.2)"),
      msg=listed,
    )
    // An iPad screen drawn in the iPhone's simulator is no iPad's evidence.
    let crossed = capture(
      dir,
      "\{root}/crossed",
      host="iOS",
      runtime=Some(measured("iOS 27.2", "phone", false, simulator=true)),
      variants=mobile,
    )
    let wrong = flow(crossed)
    assert_eq(field(wrong, "integration"), Json::string("closed"))
    assert_true(
      field(wrong, "why").stringify().contains("which no iPadOS target accepts"),
      msg=wrong.stringify(),
    )
    // An iPhone capture the macOS host drew, approved digest and all: closed,
    // naming the iOS host as the remedy.
    let appkit = capture(
      dir,
      "\{root}/appkit",
      host="macOS",
      runtime=Some(measured("macOS 27.2", "mac", false)),
      variants=mobile,
    )
    let refused = flow(appkit)
    assert_eq(field(refused, "integration"), Json::string("closed"))
    guard field(refused, "why") is Array(why) && why.length() == 4 else {
      fail("not closed on all four: \{refused.stringify()}")
    }
    for w in why {
      guard w is String(w) else { fail("not text") }
      assert_true(
        w.contains("the macOS host drew") &&
        w.contains("historical") &&
        w.contains("`tide-xcode host <dir> captures --platform iOS`"),
        msg=w,
      )
    }
  })
}

///|
/// Names, in the manifest's core flow `complete-item`, the trot-cli flow
/// recorded for each target of `flows`.
async fn name_flows(dir : String, flows : Map[String, Json]) -> Unit {
  let path = "\{dir}/tide-xcode.json"
  guard @json.parse(@fs.read_text(path)) is Object(o) &&
    o.get("core_flows") is Some(Array(declared)) else {
    fail("the manifest has no core flows")
  }
  for f in declared {
    if f is Object(f) && f.get("id") is Some(String("complete-item")) {
      f["flows"] = Json::object(flows)
    }
  }
  @fs.write_text(
    path,
    Json::object(o).stringify(),
    create_mode=CreateOrTruncate,
  )
}

///|
async test "inspect opens a core flow over iPhone and Mac only with a verdict and a green replay on each target's flow, and keeps it closed on a flow bound to no target or another" {
  let exe = binary()
  @scratch.with_dir("project", async fn(root) {
    let dir = todo(exe, root)
    require_locales(dir, ["en"])
    let owner = passkey(root, "owner")
    redeclare(dir, "platforms", ["iOS", "macOS"])
    redeclare(dir, "owner_key", Json::string(@base64.encode(owner.der)))
    name_flows(dir, {
      "ios/iphone": "complete-item-iphone",
      "macos/mac": "complete-item-mac",
    })
    let iphone = () => {
      record_flow(
        dir,
        name="complete-item-iphone",
        target=Some(("ios", "iphone")),
      )
    }
    iphone()
    record_flow(dir, name="complete-item-mac")
    let mac = capture(dir, "\{root}/mac")
    let ios = capture(dir, "\{root}/ios", host="iOS", variants=iphones)
    let v : Verdicts = { root, rows: [], last: Map([]), }
    for
      shot in [
        ("mac-light-en-large", b"PNG light"),
        ("mac-dark-en-large", b"PNG dark"),
        ("iphone-6.3-light-en-large", b"PNG iphone"),
        ("iphone-6.3-dark-en-large", b"PNG iphone dark"),
      ] {
      v.sign(owner, visual(shot.0), {
        "version": 1,
        "digest": Json::string(@approval.sha256_hex(shot.1)),
      })
    }
    v.sign(
      owner,
      flow_of("complete-item-mac"),
      flow_covers(dir, name="complete-item-mac"),
    )
    let judged = () => {
      integration(exe, dir, v.file(), mac, more=[ios]).get("complete-item")
    }
    // The Mac's flow approved, the iPhone's not: closed, naming it.
    guard judged() is Some(("closed", [why], 1)) else {
      fail("open without the iPhone flow's verdict")
    }
    assert_eq(
      why, "flow `complete-item-iphone`: the owner has given no verdict on it",
    )
    v.sign(
      owner,
      flow_of("complete-item-iphone"),
      flow_covers(dir, name="complete-item-iphone"),
    )
    assert_eq(judged(), Some(("open", [], 0)))
    // Its verdict stands, but its last replay is not green or none, or the
    // flow names no target or another: closed, each naming why.
    for
      case in [
        (
          Some(("ios", "iphone")),
          Some("setup-failed"),
          "its last replay is setup-failed, not green",
        ),
        (Some(("ios", "iphone")), None, "it has never been replayed"),
        (None, Some("green"), "it is bound to no target"),
        (
          Some(("ipados", "ipad")),
          Some("green"),
          "it is bound to ipados/ipad, not ios/iphone",
        ),
      ] {
      let (target, verdict, expected) = case
      record_flow(dir, name="complete-item-iphone", target~, verdict~)
      guard judged() is Some(("closed", [why], 0)) else {
        fail("open: \{expected}")
      }
      assert_true(
        why.contains("flow `complete-item-iphone`, for ios/iphone") &&
        why.contains(expected),
        msg=why,
      )
    }
    // A core flow naming no flow for the iPhone falls back to its own id,
    // the Mac's flow here: closed.
    name_flows(dir, { "macos/mac": "complete-item-mac" })
    iphone()
    guard judged() is Some(("closed", [fallback], 1)) else {
      fail("open without the iPhone's flow named")
    }
    assert_true(
      fallback.contains("flow `complete-item`, for ios/iphone, is not recorded"),
      msg=fallback,
    )
  })
}
