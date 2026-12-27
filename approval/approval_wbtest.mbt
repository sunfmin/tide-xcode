///|
/// A store's verdicts as Moonlight's `verdicts` answers them, built one by
/// one: each statement names the one before it on its subject, unless the
/// test says otherwise. The assertions carry a ceremony that holds; whether
/// a signature verifies is the test's `signed`.
priv struct Store {
  rows : Array[Json]
  last : Map[String, String]
}

///|
fn Store::new() -> Store {
  { rows: [], last: Map([]), }
}

///|
fn subject_json(subject : Subject) -> Json {
  match subject {
    Visual(screen~, scenario~, variant~) =>
      {
        "kind": "visual",
        "project": "TodoTide",
        "screen": Json::string(screen),
        "scenario": Json::string(scenario),
        "variant": Json::string(variant),
      }
    Flow(flow) =>
      { "kind": "flow", "project": "TodoTide", "flow": Json::string(flow) }
  }
}

///|
fn b64(bytes : Bytes) -> String {
  @base64.encode(bytes)
}

///|
/// Authenticator data for `localhost`, the owner present and verified.
fn authenticator(flags~ : Int32 = 0x05) -> Bytes {
  Bytes::from_array(
    [
      ..sha256(@utf8.encode("localhost")).to_array(),
      flags.to_byte(),
      b'\x00',
      b'\x00',
      b'\x00',
      b'\x01',
    ],
  )
}

///|
fn client_data(
  statement : String,
  origin~ : String = "http://localhost:8123",
) -> Bytes {
  let challenge = @base64.encode(
    sha256(@utf8.encode(statement)),
    padding=false,
    url_safe=true,
  )
  let json : Json = {
    "type": "webauthn.get",
    "challenge": Json::string(challenge),
    "origin": Json::string(origin),
  }
  @utf8.encode(json.stringify())
}

///|
/// Adds a verdict on `subject`; `previous` stands for the chain's own, and
/// `group`, when given, is what the assertion signed in place of the
/// statement.
fn Store::add(
  self : Store,
  subject : Subject,
  covers : Json,
  decision~ : String = "approve",
  previous? : String,
  origin~ : String = "http://localhost:8123",
  group~ : String = "",
) -> String {
  let key = subject_json(subject).stringify()
  let statement : Json = {
    "moonlight": "verdict/1",
    "decision": Json::string(decision),
    "subject": subject_json(subject),
    "covers": covers,
    "source": "abc123",
    "previous": Json::string(
      previous.unwrap_or(self.last.get(key).unwrap_or("")),
    ),
  }
  let text = statement.stringify()
  self.rows.push({
    "id": Json::number((self.rows.length() + 1).to_double()),
    "subject": subject_json(subject),
    "verified": true,
    "current": true,
    "evidence": {
      "statement": Json::string(text),
      "group": Json::string(group),
      "credential": "owner",
      "authenticator": Json::string(b64(authenticator())),
      "client": Json::string(
        b64(client_data(if group == "" { text } else { group }, origin~)),
      ),
      "signature": Json::string(b64(b"\x30\x00")),
    },
  })
  self.last[key] = text_sha256(text)
  text
}

///|
/// Adds `row` again, as an agent replays an old statement and assertion.
fn Store::replay(self : Store, index : Int32) -> Unit {
  guard self.rows[index] is Object(o) else { abort("no row") }
  let copy = Map::from_iter(o.iter())
  copy["id"] = Json::number((self.rows.length() + 1).to_double())
  self.rows.push(Json::object(copy))
}

///|
fn Store::verdicts(self : Store) -> Array[Verdict] {
  match
    verdicts({ "owner": Json::null(), "verdicts": Json::array(self.rows) }) {
    Ok(list) => list
    Err(why) => abort(why)
  }
}

///|
let light : String = "iPhone-light-en"

///|
let dark : String = "iPhone-dark-en"

///|
fn shot(
  screen : String,
  scenario : String,
  variant : String,
  digest : String,
  platform~ : String = "iPhone",
  host~ : String? = Some("iOS"),
) -> Shot {
  {
    screen,
    scenario,
    variant,
    platform,
    host,
    runtime: None,
    limitations: [],
    digest,
    image: "",
  }
}

///|
fn image(digest : String) -> Json {
  { "version": 1, "digest": Json::string(digest) }
}

///|
let edit_flow : Recorded = {
  steps: "steps-1",
  script: "script-1",
  target: None,
  replay: None,
}

///|
/// `r` bound to `platform`'s target and last replayed green there, on a
/// device of its family.
fn on(r : Recorded, platform : @design.Platform) -> Recorded {
  let target = platform.target()
  {
    ..r,
    target: Some(target),
    replay: Some({
      verdict: "green",
      target: Some(target),
      runtime: Some({
        platform: target.platform,
        device_family: target.device_family,
        environment: Device,
        os_version: "27.2",
      }),
    }),
  }
}

///|
fn steps(r : Recorded) -> Json {
  { "steps": Json::string(r.steps), "script": Json::string(r.script) }
}

///|
let core : FixedArray[@project.Flow] = [
  {
    id: "edit-item",
    summary: "Edit an item and save it.",
    scenarios: ["edit-item"],
    flows: [],
  },
  {
    id: "complete-item",
    summary: "Complete an item.",
    scenarios: ["complete-item"],
    flows: [],
  },
]

///|
let shots : Array[Shot] = [
  shot("Editor", "edit-item", light, "png-edit-light"),
  shot("Editor", "edit-item", dark, "png-edit-dark"),
  shot("List", "complete-item", light, "png-done-light"),
]

///|
let complete_flow : Recorded = {
  steps: "steps-2",
  script: "script-2",
  target: None,
  replay: None,
}

///|
/// The owner's verdicts approving both core flows as they are.
fn approved() -> Store {
  let store = Store::new()
  for s in shots {
    store.add(
      Visual(screen=s.screen, scenario=s.scenario, variant=s.variant),
      image(s.digest),
    )
    |> ignore
  }
  store.add(Flow("edit-item"), steps(edit_flow)) |> ignore
  store.add(Flow("complete-item"), steps(complete_flow)) |> ignore
  store
}

///|
fn facts(
  store : Store,
  shots~ : Array[Shot] = shots,
  required~ : Array[@hostwire.Variant] = [],
  targets~ : Array[@design.Platform] = [IOS],
  edit~ : Recorded = edit_flow,
  unsigned~ : Array[Int32] = [],
  unpinned~ : String = "",
) -> Facts {
  let verdicts = store.verdicts()
  {
    project: "TodoTide",
    unpinned,
    signed: verdicts.map(v => v.id).filter(id => !unsigned.contains(id)),
    targets,
    required,
    captured: Ok(
      Map([(targets[0].host().name(), { shots, uncovered: [], crashed: {}, })]),
    ),
    compared: Map([]),
    ledger: Map([
      ("edit-item", Ok(on(edit, targets[0]))),
      ("complete-item", Ok(on(complete_flow, targets[0]))),
    ]),
    verdicts,
  }
}

///|
fn open_flows(decisions : Array[Decision]) -> Array[String] {
  decisions.filter(d => d.open).map(d => d.flow)
}

///|
fn reasons(decisions : Array[Decision], flow : String) -> Array[String] {
  decisions
  .iter()
  .filter(d => d.flow == flow)
  .flat_map(d => d.reasons.iter())
  .collect()
}

///|
test "approval opens a core flow only when the owner's verified verdicts cover each of its captures and its recorded flow" {
  let decisions = decide(core, facts(approved()))
  assert_eq(open_flows(decisions), ["edit-item", "complete-item"])
  assert_true(decisions.all(d => d.reasons.is_empty() && d.review.is_empty()))
}

///|
test "approval takes a verdict on the variant Moonlight labels by its words and id, and on no other id" {
  let labelled = (words : String) => {
    let store = Store::new()
    for s in shots {
      store.add(
        Visual(
          screen=s.screen,
          scenario=s.scenario,
          variant="\{words} · \{s.variant}",
        ),
        image(s.digest),
      )
      |> ignore
    }
    store.add(Flow("edit-item"), steps(edit_flow)) |> ignore
    store.add(Flow("complete-item"), steps(complete_flow)) |> ignore
    store
  }
  assert_eq(open_flows(decide(core, facts(labelled("en light 393×852")))), [
    "edit-item", "complete-item",
  ])
  // The same id at another size is a subject of its own in Moonlight, its
  // first verdict chained to none: the latest of both decides.
  let store = labelled("en light 393×852")
  let resized = Visual(
    screen="List",
    scenario="complete-item",
    variant="en light 402×874 · \{light}",
  )
  store.add(resized, image("png-done-light")) |> ignore
  assert_eq(open_flows(decide(core, facts(store))), [
    "edit-item", "complete-item",
  ])
  store.add(resized, image("png-done-light"), decision="reopen") |> ignore
  assert_eq(reasons(decide(core, facts(store)), "complete-item"), [
    "screen `List` in scenario `complete-item`, variant `iPhone-light-en`: the owner reopened it (#7)",
  ])
  // Another id, though it ends the same or begins the same, is another variant.
  let store = Store::new()
  for
    variant in [
      "en light 393×852 · big-\{light}",
      "en light 393×852 · \{light}-accessibility3",
    ] {
    store.add(
      Visual(screen="List", scenario="complete-item", variant~),
      image("png-done-light"),
    )
    |> ignore
  }
  store.add(Flow("complete-item"), steps(complete_flow)) |> ignore
  assert_eq(reasons(decide(core, facts(store)), "complete-item"), [
    "screen `List` in scenario `complete-item`, variant `iPhone-light-en`: the owner has given no verdict on it",
  ])
}

///|
test "approval keeps a core flow closed on missing evidence: no verdict, no capture, no recorded flow, each named" {
  let store = approved()
  // Only the complete-item flow's verdicts: edit-item has none.
  let partial = Store::new()
  partial.add(
    Visual(screen="List", scenario="complete-item", variant=light),
    image("png-done-light"),
  )
  |> ignore
  partial.add(Flow("complete-item"), steps(complete_flow)) |> ignore
  let decisions = decide(core, facts(partial))
  assert_eq(open_flows(decisions), ["complete-item"])
  assert_eq(reasons(decisions, "edit-item"), [
    "screen `Editor` in scenario `edit-item`, variant `iPhone-light-en`: the owner has given no verdict on it",
    "screen `Editor` in scenario `edit-item`, variant `iPhone-dark-en`: the owner has given no verdict on it",
    "flow `edit-item`: the owner has given no verdict on it",
  ])
  assert_eq(decisions[0].review.length(), 3)
  // No capture of its scenario, and no recorded flow.
  let f = facts(store, shots=shots.filter(s => s.scenario != "edit-item"))
  f.ledger.remove("edit-item")
  let decisions = decide(core, f)
  assert_eq(open_flows(decisions), ["complete-item"])
  assert_eq(reasons(decisions, "edit-item"), [
    "scenario `edit-item` has no capture: run `tide-xcode host <dir> captures` on the project",
    "flow `edit-item`, for ios/iphone, is not recorded: record qa/flows/edit-item/flow.json bound to ios/iphone, and name it in the core flow's `flows`",
  ])
  // Captures that are not of the sources as they are judge nothing.
  let decisions = decide(core, {
    ..facts(store),
    captured: Err("the captures are of revision aaa, the sources of bbb"),
  })
  assert_eq(open_flows(decisions), [])
}

///|
test "approval refuses stale evidence: a changed image reopens only its variant's visual approval" {
  let changed = shots.map(s => {
    if s.variant == dark {
      { ..s, digest: "png-edit-dark-2", }
    } else {
      s
    }
  })
  let decisions = decide(core, facts(approved(), shots=changed))
  assert_eq(open_flows(decisions), ["complete-item"])
  assert_eq(reasons(decisions, "edit-item"), [
    "screen `Editor` in scenario `edit-item`, variant `iPhone-dark-en`: its image changed since the owner approved it (#2), or the same screen was drawn one colour level apart: `moonlight image 1 --out <png>`, then pass it as `--approved` to tell",
  ])
  assert_eq(decisions[0].review, [
    {
      project: "TodoTide",
      subject: Visual(
        screen="Editor",
        scenario="edit-item",
        variant="iPhone-dark-en",
      ),
      digest: Some("png-edit-dark-2"),
    },
  ])
}

///|
test "approval refuses a changed transition behind an identical PNG: the flow approval reopens, the images stay approved" {
  let changed = { ..edit_flow, steps: "steps-1-save-discards", }
  let decisions = decide(core, facts(approved(), edit=changed))
  assert_eq(open_flows(decisions), ["complete-item"])
  assert_eq(reasons(decisions, "edit-item"), [
    "flow `edit-item`: its route or intermediate states changed since the owner approved it (#4); an unchanged image approves no behavior",
  ])
  let changed = { ..edit_flow, script: "script-1-expects-other", }
  assert_eq(
    reasons(decide(core, facts(approved(), edit=changed)), "edit-item"),
    [
      "flow `edit-item`: its actions or expected outcome changed since the owner approved it (#4); an unchanged image approves no behavior",
    ],
  )
}

///|
test "approval keeps decisions through an unrelated source change: new captures with the same images and flows stay open" {
  // The sources changed elsewhere: captured again, every PNG the same.
  let again = shots.map(s => { ..s, })
  assert_eq(open_flows(decide(core, facts(approved(), shots=again))), [
    "edit-item", "complete-item",
  ])
}

///|
test "approval refuses a forged verdict: unsigned by the pinned key, a bad ceremony, or no key pinned" {
  let decisions = decide(core, facts(approved(), unsigned=[4]))
  assert_eq(open_flows(decisions), ["complete-item"])
  assert_eq(reasons(decisions, "edit-item"), [
    "flow `edit-item`: its latest verdict (#4) is not signed by the pinned owner key",
  ])
  // Signed somewhere else than Moonlight on localhost.
  let store = approved()
  store.add(Flow("edit-item"), steps(edit_flow), origin="https://example.com")
  |> ignore
  assert_eq(reasons(decide(core, facts(store)), "edit-item"), [
    "flow `edit-item`: its latest verdict (#6) is no owner's: it was not made on Moonlight at http://localhost",
  ])
  let decisions = decide(
    core,
    facts(approved(), unpinned="no owner key is pinned"),
  )
  assert_eq(open_flows(decisions), [])
  assert_eq(
    reasons(decisions, "complete-item")[0],
    "screen `List` in scenario `complete-item`, variant `iPhone-light-en`: its latest verdict (#3) cannot be verified: no owner key is pinned",
  )
}

///|
test "approval takes a statement signed in a group only when what was signed is a verdict group naming it" {
  let statement = approved().add(Flow("edit-item"), steps(edit_flow))
  let members : Json = [Json::string(text_sha256(statement))]
  let signed_in = (group : Json) => {
    let store = approved()
    store.add(Flow("edit-item"), steps(edit_flow), group=group.stringify())
    |> ignore
    reasons(decide(core, facts(store)), "edit-item")
  }
  assert_eq(signed_in({ "moonlight": "verdict-group/1", "members": members }), [])
  // The owner's sign-in, or any other text the passkey signed, is no group.
  assert_eq(signed_in({ "moonlight": "sign-in/1", "nonce": "n" }), [
    "flow `edit-item`: its latest verdict (#6) is no owner's: what was signed is no group of verdicts",
  ])
  assert_eq(signed_in({ "moonlight": "verdict-group/1", "members": [] }), [
    "flow `edit-item`: its latest verdict (#6) is no owner's: its statement is not one of the group the owner signed: an edited or added member counts for nothing",
  ])
}

///|
test "approval refuses a replayed verdict: an old approval copied after the owner reopened it counts for nothing" {
  let store = approved()
  store.add(Flow("edit-item"), steps(edit_flow), decision="reopen") |> ignore
  assert_eq(reasons(decide(core, facts(store)), "edit-item"), [
    "flow `edit-item`: the owner reopened it (#6)",
  ])
  store.replay(3)
  assert_eq(reasons(decide(core, facts(store)), "edit-item"), [
    "flow `edit-item`: its latest verdict (#7) does not follow the one before it: a replayed or reordered statement counts for nothing",
  ])
  // A statement naming another chain than its own.
  let store = approved()
  store.add(Flow("edit-item"), steps(edit_flow), previous="") |> ignore
  assert_eq(open_flows(decide(core, facts(store))), ["complete-item"])
}

///|
test "approval refuses insufficient evidence: a flow approved without each variant, or verdicts on another project" {
  let store = Store::new()
  store.add(
    Visual(screen="Editor", scenario="edit-item", variant=light),
    image("png-edit-light"),
  )
  |> ignore
  store.add(Flow("edit-item"), steps(edit_flow)) |> ignore
  let decisions = decide(core, facts(store))
  assert_eq(open_flows(decisions), [])
  assert_eq(reasons(decisions, "edit-item"), [
    "screen `Editor` in scenario `edit-item`, variant `iPhone-dark-en`: the owner has given no verdict on it",
  ])
  let other = { ..facts(approved()), project: "OtherApp", }
  assert_eq(open_flows(decide(core, other)), [])
}

///|
test "approval reads Moonlight's verdicts answer and refuses one without statements" {
  assert_true(verdicts({ "owner": Json::null() }) is Err(_))
  assert_true(
    verdicts({ "verdicts": [{ "id": 1, "verified": true, "current": true }] })
    is Err(_),
  )
  // Moonlight's own `verified` is not read: an unparsable statement is no subject.
  let list = verdicts({
    "verdicts": [
      {
        "id": 1,
        "verified": true,
        "evidence": {
          "statement": "not json",
          "authenticator": "",
          "client": "",
          "signature": "",
        },
      },
    ],
  })
  guard list is Ok([v]) else { fail("one verdict") }
  assert_eq(v.subject, None)
}

///|
test "approval reads a pinned owner key and recomputes the host's source revision" {
  assert_true(owner_key("not a key") is Err(_))
  let key = Bytes::from_array(
    [..p256_prefix.to_array(), ..Array::make(65, b'\x04')],
  )
  guard owner_key(@base64.encode(key)) is Ok(read) else { fail("a key") }
  assert_eq(read, key)
  // Ordered by path as Swift orders it, not by length.
  let a = revision(b"m", [
    ("/Sources/B.swift", b"b"),
    ("/Sources/AA.swift", b"a"),
  ])
  let b = revision(b"m", [
    ("/Sources/AA.swift", b"a"),
    ("/Sources/B.swift", b"b"),
  ])
  assert_eq(a, b)
  assert_eq(a.length(), 12)
  assert_eq(
    a,
    sha256_hex(
      @utf8.encode("/Package.swiftm/Sources/AA.swifta/Sources/B.swiftb"),
    )[:12].to_owned(),
  )
}

///|
test "approval reads a trot-cli flow as Moonlight covers it" {
  let definition : Json = {
    "kind": "trot-cli.flow",
    "version": 1,
    "name": "edit-item",
    "script": "e2e/edit-item.spec.ts",
    "steps": [
      { "name": "Open", "description": "", "screen": "List", "state": "seeded" },
    ],
  }
  assert_eq(script_path(definition), "e2e/edit-item.spec.ts")
  assert_eq(script_path({ "script": "../x" }), "")
  guard recorded(definition, Some(b"spec")) is Ok(r) else { fail("a flow") }
  assert_eq(r.script, sha256_hex(b"spec"))
  assert_eq(
    r.steps,
    text_sha256(
      "[{\"name\":\"Open\",\"description\":\"\",\"screen\":\"List\",\"state\":\"seeded\"}]",
    ),
  )
  assert_true(
    recorded({ "kind": "other" }, None)
    is Err("must be a version 1 `trot-cli.flow` record with a `steps` array"),
  )
  assert_true(
    replay({ "kind": "other" })
    is Err("must be a `trot-cli.replay` record with a `verdict` string"),
  )
}

///|
test "approval takes no iPhone capture the macOS host drew, even with the approved image, and keeps Mac verdicts" {
  let mac = shot(
    "Editor",
    "edit-item",
    "mac-light",
    "png-edit-mac",
    platform="Mac",
    host=Some("macOS"),
  )
  let appkit = shots.map(s => { ..s, host: Some("macOS"), })
  let store = approved()
  store.add(
    Visual(screen="Editor", scenario="edit-item", variant="mac-light"),
    image("png-edit-mac"),
  )
  |> ignore
  let decisions = decide(
    core,
    facts(store, shots=[mac, ..appkit], targets=[IOS, MacOS]),
  )
  assert_eq(open_flows(decisions), [])
  assert_eq(reasons(decisions, "edit-item"), [
    "screen `Editor` in scenario `edit-item`, variant `iPhone-light-en`: an iPhone screen the macOS host drew, where only an iOS host renders iOS: historical, evidence of nothing now. Capture it again on the iOS host (`tide-xcode host <dir> captures --platform iOS`)",
    "screen `Editor` in scenario `edit-item`, variant `iPhone-dark-en`: an iPhone screen the macOS host drew, where only an iOS host renders iOS: historical, evidence of nothing now. Capture it again on the iOS host (`tide-xcode host <dir> captures --platform iOS`)",
    // One recorded flow judges one target: the Mac's is not named.
     "flow `edit-item`, for macos/mac: it is bound to ios/iphone, not macos/mac: name the flow recorded for macos/mac in the core flow's `flows`",
  ])
  // Nothing for the owner to approve: the evidence is wrong.
  assert_eq(decisions[0].review, [])
  // Without host provenance, the same.
  let unnamed = shots.map(s => { ..s, host: None, })
  assert_eq(open_flows(decide(core, facts(approved(), shots=unnamed))), [])
  // The Mac's own verdicts hold: a Mac-only project opens on them.
  let mac_only = facts(store, shots=[mac], targets=[MacOS])
  assert_eq(open_flows(decide([core[0]], mac_only)), ["edit-item"])
}

///|
/// A variant a design system requires, as `captures` names it.
fn needed(
  id : String,
  platform~ : String = "iPhone",
  text_size~ : String = "large",
) -> @hostwire.Variant {
  {
    id,
    platform,
    width: 393,
    height: 852,
    dark: false,
    text_size,
    locale: "en",
  }
}

///|
test "approval names each required variant no manifest holds by its own host's reason, and a conflicting variant" {
  let store = approved()
  let judged = (required : Array[@hostwire.Variant], captured) => {
    reasons(
      decide([core[0]], {
        ..facts(store, required~, targets=[IOS]),
        captured: Ok(captured),
      }),
      "edit-item",
    )
  }
  let required = [needed(light), needed(dark), needed("iphone-light-es")]
  let phone = { shots, uncovered: [], crashed: {}, }
  // Drawn without one of the design system's locales: its variant is named.
  assert_eq(judged(required, { "iOS": phone }), [
    "scenario `edit-item` has no capture in variant `iphone-light-es`: the design system requires it, and the iOS host's manifest was drawn without it: run `tide-xcode host <dir> captures --platform iOS` without `--variants`, which draws each variant it requires",
  ])
  // The macOS host's word on an iPhone variant is never the reason.
  let left = (reason : String) => {
    let u : @hostwire.Uncovered = {
      variant: "iphone-light-es",
      platform: "iPhone",
      reason,
    }
    [u]
  }
  let mac = { shots: [], uncovered: left("the macOS host's"), crashed: {}, }
  assert_eq(
    judged(required, {
      "macOS": mac,
      "iOS": { ..phone, uncovered: left("the iOS host's"), },
    }),
    [
      "scenario `edit-item` has no capture in variant `iphone-light-es`: the iOS host's",
    ],
  )
  // A crash of the scenario is the reason of each variant it cost.
  assert_eq(
    judged(required, {
      "iOS": {
        shots: [],
        uncovered: [],
        crashed: { "edit-item": "it crashed" },
      },
    }),
    required.map(v => {
      "scenario `edit-item` has no capture in variant `\{v.id}`: it crashed"
    }),
  )
  // A variant of a host whose manifest is missing names that host.
  assert_eq(judged([needed("mac-light", platform="Mac")], { "iOS": phone }), [
    "scenario `edit-item` has no capture in variant `mac-light`: only a macOS host renders macOS: pass the macOS host's manifest too, `--captures` once per host",
  ])
  // A capture of another device's under its id is no capture of it.
  assert_eq(
    judged([needed(light, platform="Mac")], { "iOS": phone }).length(),
    1,
  )
  let watch = shot(
    "Editor",
    "edit-item",
    "w",
    "png-w",
    platform="watch",
    host=Some("iOS"),
  )
  assert_eq(judged([], { "iOS": { ..phone, shots: [..shots, watch], } }), [
    "screen `Editor` in scenario `edit-item`, variant `w`: its platform `watch` is none of iPhone, iPad, Mac: no host can be judged its own",
  ])
}

///|
test "approval lists a text size no approvable runtime draws beside the flow, never as a reason, and asks no verdict on it" {
  let big = "iphone-light-accessibility3"
  let required = [needed(light), needed(big, text_size="accessibility3")]
  let judged = (shots : Array[Shot]) => {
    decide([core[0]], facts(approved(), shots~, required~))[0]
  }
  let without = judged(shots)
  assert_true(without.open, msg=without.reasons.join("; "))
  guard without.text_sizes is [named] else { fail("not named once") }
  assert_true(named.contains("variant `\{big}`"), msg=named)
  let on_iphone = (taken : Shot, environment : @protocol.Environment) => {
    ..taken,
    runtime: Some({
      platform: "ios",
      device_family: "iphone",
      environment,
      os_version: "27.2",
    }),
  }
  let drawn = (environment : @protocol.Environment) => {
    let taken = shot("Editor", "edit-item", big, "png-big")
    judged([..shots, on_iphone(taken, environment)])
  }
  // Drawn in a simulator, which Moonlight takes no approval of.
  let simulated = drawn(Simulator)
  assert_true(simulated.open, msg=simulated.reasons.join("; "))
  assert_eq(simulated.review, [])
  guard simulated.text_sizes is [named] else { fail("not named once") }
  assert_true(named.contains("ios on an iphone (simulator, 27.2)"), msg=named)
  // Drawn on a device, the owner can approve it: their verdict is asked.
  let device = drawn(Device)
  assert_false(device.open)
  assert_eq(device.review.length(), 1)
  assert_eq(device.text_sizes, [])
  // A simulator's capture at `large` is judged as any other, though the
  // design system requires a larger size too.
  let large = judged(shots.map(s => on_iphone(s, Simulator)))
  assert_eq(large.text_sizes, without.text_sizes)
}

///|
test "each host's manifest is taken once: a doubled one is refused, naming the host that has none" {
  let none = { shots: [], uncovered: [], crashed: {}, }
  let both : Array[@design.Platform] = [IOS, MacOS]
  assert_eq(
    by_host(both, [("macOS", none), ("iOS", none)]),
    Ok({ "macOS": none, "iOS": none }),
  )
  assert_eq(
    by_host(both, [("macOS", none), ("macOS", none)]),
    Err(
      "two manifests of the macOS host are named, and none of the iOS host's: pass `--captures` once per host",
    ),
  )
  // A host no target needs is not said to be missing.
  assert_eq(
    by_host([MacOS], [("macOS", none), ("macOS", none)]),
    Err(
      "two manifests of the macOS host are named: pass `--captures` once per host",
    ),
  )
}

///|
test "a recorded flow judges a target only bound to it and last replayed green on it, on a runtime its platform accepts" {
  let iphone = on(edit_flow, IOS)
  assert_eq(bound(IOS, iphone), "")
  assert_eq(
    bound(IOS, edit_flow),
    "it is bound to no target, so it judges none: record it again bound to ios/iphone",
  )
  assert_eq(
    bound(MacOS, iphone),
    "it is bound to ios/iphone, not macos/mac: name the flow recorded for macos/mac in the core flow's `flows`",
  )
  assert_eq(
    bound(IOS, { ..iphone, replay: None, }),
    "it has never been replayed: run the recorded flow on the iOS host and save the result in `replay.json`",
  )
  guard iphone.replay is Some(green) else { fail("no replay") }
  assert_true(
    bound(IOS, {
      ..iphone,
      replay: Some({ ..green, verdict: "setup-failed", }),
    }).has_prefix("its last replay is setup-failed, not green"),
  )
  assert_true(
    bound(IOS, { ..iphone, replay: Some({ ..green, target: None, }), }).has_prefix(
      "its last replay ran on no ios/iphone target",
    ),
  )
  // The iOS host's app on a Mac counts for iPhone and iPad (ADR 0017); the
  // macOS host and a simulator do not.
  let on_mac = @design.runtime(
    IOS,
    system="iPadOS 27.2",
    idiom="pad",
    on_mac=true,
  )
  let ran = (runtime : @protocol.Runtime) => {
    bound(IOS, { ..iphone, replay: Some({ ..green, runtime: Some(runtime), }), })
  }
  assert_eq(ran(on_mac), "")
  assert_eq(
    ran(@design.runtime(MacOS, system="macOS 27.2", idiom="mac", on_mac=false)),
    "its last replay ran on macos on a mac (device, 27.2), which no iOS target accepts: run the recorded flow on the iOS host and save the result in `replay.json`",
  )
  assert_true(ran({ ..on_mac, environment: Simulator, }) != "")
}

///|
test "a flow bound with the compatibility opt-in is bound to its target" {
  let on_mac = @design.runtime(
    IOS,
    system="iOS 27.2",
    idiom="phone",
    on_mac=true,
  )
  let ran_on = (target : @protocol.Target) => {
    let iphone = on(edit_flow, IOS)
    guard iphone.replay is Some(green) else { fail("no replay") }
    bound(IOS, {
      ..iphone,
      target: Some(target),
      replay: Some({ ..green, target: Some(target), runtime: Some(on_mac), }),
    })
  }
  let target = @design.Platform::IOS.target()
  assert_eq(ran_on({ ..target, accept: Some([Device, Compatibility]), }), "")
  assert_eq(ran_on({ ..target, accept: None, }), "")
}
