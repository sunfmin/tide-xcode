///|
/// The relying party the owner's passkey is bound to: Moonlight opens on
/// `http://localhost:<port>` (Moonlight ADR 0005).
let rp_id : String = "localhost"

///|
/// A DER SubjectPublicKeyInfo of a P-256 key starts with these bytes; the
/// 65 that follow are the uncompressed point.
let p256_prefix : Bytes = b"\x30\x59\x30\x13\x06\x07\x2a\x86\x48\xce\x3d\x02\x01\x06\x08\x2a\x86\x48\xce\x3d\x03\x01\x07\x03\x42\x00"

///|
/// The SHA-256 of `data`, lowercase hex.
pub fn sha256_hex(data : Bytes) -> String {
  sha256(data).iter().map(b => b.to_hex()).join("")
}

///|
/// The SHA-256 of `data`.
pub fn sha256(data : Bytes) -> Bytes {
  Bytes::from_array(@crypto.sha256(data).iter().collect())
}

///|
fn text_sha256(text : String) -> String {
  sha256_hex(@utf8.encode(text))
}

///|
/// Base64 in either alphabet, padded or not, as WebAuthn and JSON carry it.
fn decode(text : String) -> Bytes? {
  let url = text
    .trim_end(chars="=")
    .to_owned()
    .replace_all(old="+", new="-")
    .replace_all(old="/", new="_")
  let padded = url + "=".repeat((4 - url.length() % 4) % 4)
  Some(@base64.decode(padded, url_safe=true)) catch {
    _ => None
  }
}

///|
/// The owner's public key as the manifest pins it, a base64 DER
/// SubjectPublicKeyInfo of a P-256 key, or why it is none.
pub fn owner_key(pinned : String) -> Result[Bytes, String] {
  match decode(pinned) {
    Some(key) if key.length() == 91 && key[0:26] == p256_prefix[:] => Ok(key)
    _ =>
      Err(
        "the manifest's owner_key is no P-256 public key: it is the base64 DER SubjectPublicKeyInfo of the owner's passkey",
      )
  }
}

///|
/// What a verdict is about: one screen in one scenario and variant, or one
/// flow of the project's trot-cli ledger.
#derive(Eq, Debug)
pub(all) enum Subject {
  Visual(screen~ : String, scenario~ : String, variant~ : String)
  Flow(String)
}

///|
/// The subject as a reason names it.
fn Subject::describe(self : Subject) -> String {
  match self {
    Visual(screen~, scenario~, variant~) =>
      "screen `\{screen}` in scenario `\{scenario}`, variant `\{variant}`"
    Flow(flow) => "flow `\{flow}`"
  }
}

///|
/// Whether `self`, a verdict's subject as Moonlight names it, is `now`, one
/// of the project's. Moonlight labels a variant with an id by its locale,
/// appearance and size, then the id whole, `en light 393×852 · <id>` (its
/// ADR 0012); a capture names it by the id alone.
fn Subject::names(self : Subject, now : Subject) -> Bool {
  match (self, now) {
    (Visual(screen~, scenario~, variant~), Visual(variant=id, ..)) =>
      Visual(
        screen~,
        scenario~,
        variant=if variant.has_suffix(" · \{id}") { id } else { variant },
      ) ==
      now
    _ => self == now
  }
}

///|
/// One verdict as Moonlight keeps it: the statement the owner decided, read
/// here from its text alone, and the WebAuthn assertion over it or over the
/// group the owner signed it in with one press (`moonlight verdicts --help`).
#derive(Debug)
pub struct Verdict {
  id : Int32
  /// The statement's text, exactly as signed.
  statement : String
  /// The group's text, exactly as signed, when one press signed the
  /// statement among others; "" for a statement signed alone.
  group : String
  /// Its project and subject, or none when the statement does not read.
  project : String
  subject : Subject?
  decision : String
  /// What it covers, as its statement's `covers` names it: a capture's
  /// digest, or a flow's steps and script; "" where it names none.
  digest : String
  /// The version a visual verdict covers, as Moonlight numbers it; "" where
  /// it names none.
  version : String
  steps : String
  script : String
  previous : String
  authenticator : Bytes
  client : Bytes
  signature : Bytes
}

///|
/// The verdict's id, as Moonlight numbers it.
pub fn Verdict::id(self : Verdict) -> Int32 {
  self.id
}

///|
/// What the owner's key signs in a WebAuthn assertion: the authenticator
/// data followed by the SHA-256 of the client data.
pub fn Verdict::message(self : Verdict) -> Bytes {
  Bytes::from_array(
    [..self.authenticator.to_array(), ..sha256(self.client).to_array()],
  )
}

///|
/// The verdict's ECDSA signature, DER, as the authenticator made it.
pub fn Verdict::signature(self : Verdict) -> Bytes {
  self.signature
}

///|
fn field(o : Map[String, Json], key : String) -> String {
  match o.get(key) {
    Some(String(value)) => value
    _ => ""
  }
}

///|
/// The statement's subject, as Moonlight's `verdict/1` writes it.
fn read_subject(json : Json?) -> (String, Subject?) {
  guard json is Some(Object(o)) else { return ("", None) }
  let project = field(o, "project")
  let subject = match o.get("kind") {
    Some(String("visual")) =>
      Some(
        Subject::Visual(
          screen=field(o, "screen"),
          scenario=field(o, "scenario"),
          variant=field(o, "variant"),
        ),
      )
    Some(String("flow")) => Some(Subject::Flow(field(o, "flow")))
    _ => None
  }
  (project, subject)
}

///|
/// Every verdict of Moonlight's `verdicts` answer, in the order it keeps
/// them. Only each statement's text and the assertion are read: Moonlight's
/// own `verified`, `current` and `reason` are its opinion, and a consumer
/// judges for itself (Moonlight ADR 0005).
pub fn verdicts(json : Json) -> Result[Array[Verdict], String] {
  guard json is Object(answer) && answer.get("verdicts") is Some(Array(rows)) else {
    return Err(
      "is not what `moonlight verdicts` answers: it holds no `verdicts`",
    )
  }
  let list = []
  for i, row in rows {
    guard row is Object(o) &&
      o.get("id") is Some(Number(id, ..)) &&
      o.get("evidence") is Some(Object(e)) &&
      e.get("statement") is Some(String(statement)) &&
      e.get("group") is (None | Some(String(_))) &&
      decode(field(e, "authenticator")) is Some(authenticator) &&
      decode(field(e, "client")) is Some(client) &&
      decode(field(e, "signature")) is Some(signature) else {
      return Err("its verdicts[\{i}] has no statement and assertion to check")
    }
    let parsed = Some(@json.parse(statement)) catch { _ => None }
    let fields : Map[String, Json] = match parsed {
      Some(Object(s)) if s.get("moonlight") == Some(Json::string("verdict/1")) =>
        s
      _ => Map([])
    }
    let (project, subject) = read_subject(fields.get("subject"))
    let covers = match fields.get("covers") {
      Some(Object(c)) => c
      _ => Map([])
    }
    list.push({
      id: id.to_int(),
      statement,
      group: field(e, "group"),
      project,
      subject,
      decision: field(fields, "decision"),
      digest: field(covers, "digest"),
      version: match covers.get("version") {
        Some(Number(n, ..)) => n.to_int().to_string()
        _ => ""
      },
      steps: field(covers, "steps"),
      script: field(covers, "script"),
      previous: field(fields, "previous"),
      authenticator,
      client,
      signature,
    })
  }
  list.sort_by_key(v => v.id)
  Ok(list)
}

///|
/// Why the verdict's WebAuthn ceremony does not hold, or "" when it does:
/// an assertion (`webauthn.get`) whose challenge is the SHA-256 of what was
/// signed, made on `http://localhost`, for the relying party `localhost`, the
/// owner present and verified on their device. What was signed is the
/// statement, or a Moonlight group (`verdict-group/1`) naming the
/// statement's SHA-256 among its members.
pub fn Verdict::ceremony(self : Verdict) -> String {
  let data = Some(@json.parse(@utf8.decode(self.client))) catch { _ => None }
  guard data is Some(Object(o)) else { return "its client data is not JSON" }
  let signed = if self.group == "" { self.statement } else { self.group }
  let challenge = @base64.encode(
    sha256(@utf8.encode(signed)),
    padding=false,
    url_safe=true,
  )
  if field(o, "type") != "webauthn.get" {
    return "it is no passkey assertion"
  }
  if field(o, "challenge").trim_end(chars="=").to_owned() != challenge {
    return "its signature is over another statement"
  }
  if self.group != "" {
    let group = Some(@json.parse(self.group)) catch { _ => None }
    guard group is Some(Object(g)) &&
      g.get("moonlight") == Some(Json::string("verdict-group/1")) &&
      g.get("members") is Some(Array(members)) else {
      return "what was signed is no group of verdicts"
    }
    if !members.contains(Json::string(text_sha256(self.statement))) {
      return "its statement is not one of the group the owner signed: an edited or added member counts for nothing"
    }
  }
  let origin = field(o, "origin")
  guard origin.strip_prefix("http://localhost:") is Some(port) &&
    port.length() > 0 &&
    port.iter().all(c => c >= '0' && c <= '9') &&
    o.get("crossOrigin") is (None | Some(False)) else {
    return "it was not made on Moonlight at http://localhost"
  }
  let rp = sha256(@utf8.encode(rp_id))
  guard self.authenticator.length() >= 37 &&
    self.authenticator[0:32] == rp[:] &&
    (self.authenticator[32].to_int() & 0x05) == 0x05 else {
    return "the owner was not present and verified on their passkey"
  }
  ""
}

///|
/// A capture the host made of the project now: what a visual verdict must
/// still cover.
#derive(Eq, Debug)
pub(all) struct Shot {
  screen : String
  scenario : String
  variant : String
  /// The variant's device, as the host names it: `iPhone`, `iPad`, `Mac`.
  platform : String
  /// The host that drew it, as its capture names it; none named, none.
  host : String?
  /// The runtime that drew it, as its capture records it; none in a capture
  /// recorded before captures carried it.
  runtime : @protocol.Runtime?
  /// What the frame does not show as the platform's device would.
  limitations : Array[String]
  /// The PNG's SHA-256, hex.
  digest : String
  /// The PNG's path.
  image : String
}

///|
/// The capture as a visual verdict must cover it: the one place a capture
/// the host wrote, its PNG at `image`, becomes a shot.
pub fn Shot::of(capture : @hostwire.Capture, image~ : String) -> Shot {
  {
    screen: capture.screen,
    scenario: capture.scenario,
    variant: capture.variant,
    platform: capture.platform,
    host: Some(capture.host),
    runtime: capture.runtime.map(@design.host_runtime),
    limitations: capture.approximations,
    digest: capture.sha256,
    image,
  }
}

///|
/// The subject of the owner's visual verdict on the shot.
fn Shot::subject(self : Shot) -> Subject {
  Visual(screen=self.screen, scenario=self.scenario, variant=self.variant)
}

///|
/// Each shot of `captured` whose digest is not the one the owner's latest
/// verdict on it covers, with that digest: what `Facts.compared` is to say
/// of, once their pictures are compared.
pub fn redrawn(
  project : String,
  verdicts : Array[Verdict],
  captured : Result[Map[String, Captured], String],
) -> Array[(String, Shot)] {
  guard captured is Ok(hosts) else { return [] }
  hosts
  .values()
  .flat_map(c => c.shots.iter())
  .filter_map(shot => {
    guard verdicts_on(project, verdicts, shot.subject()).last() is Some(latest) &&
      latest.digest != shot.digest else {
      None
    }
    Some((latest.digest, shot))
  })
  .collect()
}

///|
/// The verdicts on `subject` of `project`, in the order Moonlight keeps them.
fn verdicts_on(
  project : String,
  verdicts : Array[Verdict],
  subject : Subject,
) -> Array[Verdict] {
  verdicts.filter(v => {
    v.project == project && v.subject is Some(s) && s.names(subject)
  })
}

///|
/// What one host's `tide-xcode host <dir> captures` wrote of the project now.
#derive(Eq, Debug)
pub(all) struct Captured {
  shots : Array[Shot]
  /// The variants it did not draw, and why.
  uncovered : Array[@hostwire.Uncovered]
  /// Each scenario not drawn whole, and why.
  crashed : Map[String, String]
}

///|
/// What each host wrote of a project targeting `targets`, by the host's
/// name, from its manifests, each the host it names and what it holds; no
/// two may be the same one's.
pub fn by_host(
  targets : Array[@design.Platform],
  manifests : Array[(String, Captured)],
) -> Result[Map[String, Captured], String] {
  let hosts : Map[String, Captured] = Map([])
  for m in manifests {
    let (host, captured) = m
    if hosts.contains(host) {
      let none = @design.hosts
        .filter(p => {
          !hosts.contains(p.name()) && targets.any(t => t.host() == p)
        })
        .map(p => ", and none of the \{p.name()} host's")
      return Err(
        "two manifests of the \{host} host are named\{none.join("")}: pass `--captures` once per host",
      )
    }
    hosts[host] = captured
  }
  Ok(hosts)
}

///|
/// Why no capture of `scenario` in `variant`, one the design system
/// requires, is among `hosts`' captures, as its own platform's host says.
fn gap(
  hosts : Map[String, Captured],
  scenario : String,
  variant : @hostwire.Variant,
) -> String {
  guard @design.Platform::of_device(variant.platform) is Some(platform) else {
    return "no host renders \{@design.a(variant.platform)}"
  }
  let host = platform.host().name()
  guard hosts.get(host) is Some(own) else {
    return "only \{@design.a(host)} host renders \{platform.name()}: pass the \{host} host's manifest too, `--captures` once per host"
  }
  if own.uncovered.iter().find_first(u => u.variant == variant.id) is Some(u) {
    return u.reason
  }
  if own.crashed.get(scenario) is Some(why) {
    return why
  }
  "the design system requires it, and the \{host} host's manifest was drawn without it: run `tide-xcode host <dir> captures --platform \{host}` without `--variants`, which draws each variant it requires"
}

///|
/// A flow as the project's trot-cli ledger holds it now, as Moonlight
/// covers it: its steps (the route and each state on it) and its script
/// (the actions and the outcome it expects), each by its SHA-256.
#derive(Eq, Debug)
pub(all) struct Recorded {
  steps : String
  script : String
  /// The target its `flow.json` binds it to (trot-cli ADR 0012); none for
  /// a flow recorded unbound.
  target : @protocol.Target?
  /// Its last replay, as `qa/flows/<flow>/replay.json` records it; none
  /// before its first.
  replay : Replay?
}

///|
/// A flow's last replay: its verdict (`green` when every finding held) and
/// the target and runtime it ran on.
#derive(Eq, Debug)
pub(all) struct Replay {
  verdict : String
  target : @protocol.Target?
  runtime : @protocol.Runtime?
}

///|
/// `json` decoded as the profile's `T`; none when it is not one.
fn[T : @json.FromJson] decoded(json : Json) -> T? {
  Some(@json.from_json(json)) catch {
    _ => None
  }
}

///|
/// The replay record `json`, as trot-cli writes `replay.json`, or why it is
/// none of its.
pub fn replay(json : Json) -> Result[Replay, String] {
  guard json is Object(o) &&
    o.get("kind") == Some(Json::string("trot-cli.replay")) &&
    o.get("verdict") is Some(String(verdict)) else {
    return Err("is not a trot-cli replay record (`trot-cli help ledger`)")
  }
  Ok({
    verdict,
    target: o.get("target").bind(decoded),
    runtime: o.get("runtime").bind(decoded),
  })
}

///|
/// The path of a flow's replay script, from the repository's root, as its
/// `qa/flows/<flow>/flow.json` names it: "" until the flow is explored.
pub fn script_path(definition : Json) -> String {
  guard definition is Object(o) else { return "" }
  match field(o, "script") {
    path if path.contains("..") => ""
    path => path
  }
}

///|
/// A flow's definition and its script's bytes, as Moonlight covers them,
/// with the target it binds and its last `replay`, or why the definition is
/// none of trot-cli's.
pub fn recorded(
  definition : Json,
  script : Bytes?,
  replay? : Replay,
) -> Result[Recorded, String] {
  guard definition is Object(o) &&
    o.get("kind") == Some(Json::string("trot-cli.flow")) &&
    o.get("version") == Some(Json::number(1)) &&
    o.get("steps") is Some(Array(steps)) else {
    return Err("is not a trot-cli flow (`trot-cli help ledger`)")
  }
  Ok({
    steps: text_sha256(Json::array(steps).stringify()),
    script: match script {
      Some(bytes) => sha256_hex(bytes)
      None => ""
    },
    target: o.get("target").bind(decoded),
    replay,
  })
}

///|
/// The host's source revision of a package: the first six bytes of the
/// SHA-256 over each file's path from the package's root (`/Package.swift`
/// first, then each of `sources` in order of path, by UTF-16) followed by its
/// bytes, as `tide-xcode host <dir> captures` stamps its manifest.
pub fn revision(manifest : Bytes, sources : Array[(String, Bytes)]) -> String {
  let sorted = sources.copy()
  sorted.sort_by((a, b) => String::lexical_compare(a.0, b.0))
  let all = [..@utf8.encode("/Package.swift").to_array(), ..manifest.to_array()]
  for file in sorted {
    all.append(@utf8.encode(file.0).to_array())
    all.append(file.1.to_array())
  }
  sha256(Bytes::from_array(all)).iter().take(6).map(b => b.to_hex()).join("")
}

///|
/// What the project is now, and what Moonlight holds of the owner's verdicts
/// on it: all a core flow's integration is judged on.
pub(all) struct Facts {
  /// The project's name, as its Moonlight subjects name it.
  project : String
  /// Why no verdict can be trusted, "" once an owner key is pinned.
  unpinned : String
  /// The ids of the verdicts whose signature verifies under the pinned key.
  signed : Array[Int32]
  /// The platforms the project targets, as its manifest names them.
  targets : Array[@design.Platform]
  /// The variants the design system requires every screen in.
  required : Array[@hostwire.Variant]
  /// What each host captured of the sources as they are, by its name, or
  /// why there are none.
  captured : Result[Map[String, Captured], String]
  /// Each flow of the project's ledger, or why it cannot be read.
  ledger : Map[String, Result[Recorded, String]]
  /// Whether an approved picture and a capture, by their digests, are one
  /// version (ADR 0037); a pair not compared is none.
  compared : Map[(String, String), Bool]
  verdicts : Array[Verdict]
}

///|
/// A core flow's integration: open only when the owner's verified, current
/// approval covers every capture of its scenarios and its recorded flow.
#derive(Eq, Debug)
pub(all) struct Decision {
  flow : String
  open : Bool
  /// Why it is closed, each naming its subject; none when open.
  reasons : Array[String]
  /// Each capture that counts though no device of its family drew it: the
  /// iOS host's app on a Mac (ADR 0017), its environment and limitations.
  environments : Array[String]
  /// Each capture or gap in a text size no runtime Moonlight takes an
  /// approval of draws: judged by the review, never a reason (ADR 0005).
  text_sizes : Array[String]
  /// The subjects the owner is to review before it opens.
  review : Array[Review]
}

///|
/// A subject the owner is to review, with the PNG digest of a capture as
/// it is now.
#derive(Eq, Debug)
pub(all) struct Review {
  project : String
  subject : Subject
  digest : String?
}

///|
/// What a subject is now, compared with what a verdict covers.
priv enum Now {
  Image(String)
  Steps(Recorded)
}

///|
/// Why the owner's approval of `subject` does not hold, or "" when it does:
/// the latest verdict on it must follow the one before it, its ceremony and
/// signature hold under the pinned key, approve it, and cover it as it is now.
fn judge(facts : Facts, subject : Subject, now : Now) -> String {
  let what = subject.describe()
  let mine = verdicts_on(facts.project, facts.verdicts, subject)
  guard mine.last() is Some(latest) else {
    return "\{what}: the owner has given no verdict on it"
  }
  // Moonlight chains each subject it names by itself: one variant's id at
  // two sizes is two.
  let rows = mine.filter(v => v.subject == latest.subject)
  let previous = if rows.length() > 1 {
    text_sha256(rows[rows.length() - 2].statement)
  } else {
    ""
  }
  if latest.previous != previous {
    return "\{what}: its latest verdict (#\{latest.id}) does not follow the one before it: a replayed or reordered statement counts for nothing"
  }
  if facts.unpinned != "" {
    return "\{what}: its latest verdict (#\{latest.id}) cannot be verified: \{facts.unpinned}"
  }
  match latest.ceremony() {
    "" => ()
    why =>
      return "\{what}: its latest verdict (#\{latest.id}) is no owner's: \{why}"
  }
  if !facts.signed.contains(latest.id) {
    return "\{what}: its latest verdict (#\{latest.id}) is not signed by the pinned owner key"
  }
  if latest.decision != "approve" {
    return "\{what}: the owner reopened it (#\{latest.id})"
  }
  match now {
    Image(digest) =>
      if latest.digest == digest {
        ""
      } else {
        let changed = "\{what}: its image changed since the owner approved it (#\{latest.id})"
        match facts.compared.get((latest.digest, digest)) {
          Some(true) => ""
          None if latest.version != "" =>
            "\{changed}, or the same screen was drawn one colour level apart: `moonlight image \{latest.version} --out <png>`, then pass it as `--approved` to tell"
          _ => changed
        }
      }
    Steps(recorded) => {
      let changed = []
      if latest.steps != recorded.steps {
        changed.push("its route or intermediate states")
      }
      if latest.script != recorded.script {
        changed.push("its actions or expected outcome")
      }
      if changed.is_empty() {
        ""
      } else {
        "\{what}: \{changed.join(" and ")} changed since the owner approved it (#\{latest.id}); an unchanged image approves no behavior"
      }
    }
  }
}

///|
/// The platform of a variant of the device `device`, or why it conflicts
/// with the project's `targets`: its platform must be one they name.
fn targeted(
  targets : Array[@design.Platform],
  device : String,
) -> Result[@design.Platform, String] {
  guard @design.Platform::of_device(device) is Some(p) else {
    return Err(
      "its platform `\{device}` is none of iPhone, iPad, Mac: no host can be judged its own",
    )
  }
  if !targets.contains(p) {
    return Err(
      "\{@design.a(device)} variant, and the project does not target \{p.name()}: remove the variant from the prototype, or add \{p.name()} to the manifest's platforms",
    )
  }
  Ok(p)
}

///|
/// Why `recorded` is no evidence of a flow on `platform`'s target, or ""
/// when it is: it must be bound to that target, and its last replay green
/// on it, on a runtime the platform accepts (on iPhone and iPad, the iOS
/// host's app on a Mac counts, ADR 0017). A target is judged by its name,
/// platform and device family: its `accept`, the runtimes it opts into, is
/// the runtime's to judge, below.
fn bound(platform : @design.Platform, recorded : Recorded) -> String {
  let target = platform.target()
  let wire = @project.target_name(target)
  let replay = "`trot-cli replay --flow <flow>` on the \{platform.host().name()} host"
  match recorded.target {
    None =>
      return "it is bound to no target, so it judges none: record it again bound to \{wire} (`trot-cli explore begin --target \{wire}`)"
    Some(t) if @project.target_name(t) != wire =>
      return "it is bound to \{@project.target_name(t)}, not \{wire}: name the flow recorded for \{wire} in the core flow's `flows`"
    Some(_) => ()
  }
  guard recorded.replay is Some(last) else {
    return "it has never been replayed: run \{replay}"
  }
  if last.verdict != "green" {
    return "its last replay is \{last.verdict}, not green: fix it, then run \{replay}"
  }
  if last.target.map(@project.target_name) != Some(wire) {
    return "its last replay ran on no \{wire} target: run \{replay}"
  }
  match last.runtime {
    None => "its last replay records no runtime: run \{replay}"
    Some(r) if !platform.accepts(r) =>
      "its last replay ran on \{@design.runtime_name(r)}, which no \{platform.name()} target accepts: run \{replay}"
    Some(_) => ""
  }
}

///|
/// Each core flow's integration, judged by itself: a flow whose evidence is
/// missing, stale, forged, replayed or insufficient stays closed with the
/// reason and what the owner is to review, and leaves every other flow as
/// it is. Nothing here can supply an approval: only the owner's signed
/// verdict does.
pub fn decide(
  flows : FixedArray[@project.Flow],
  facts : Facts,
) -> Array[Decision] {
  flows
  .iter()
  .map(f => {
    let reasons = []
    let review = []
    let environments = []
    let text_sizes = []
    let fail = (why : String, subject : Subject, digest : String?) => {
      reasons.push(why)
      review.push({ project: facts.project, subject, digest, })
    }
    let check = (subject : Subject, now : Now, digest : String?) => {
      if judge(facts, subject, now) is why && why != "" {
        fail(why, subject, digest)
      }
    }
    // Whether `v` is at a text size other than the one every runtime draws.
    let resized = (v : @hostwire.Variant) => v.text_size != "large"
    match facts.captured {
      Err(why) => reasons.push("its screens cannot be judged: \{why}")
      Ok(hosts) =>
        for scenario in f.scenarios {
          let mine = hosts
            .values()
            .flat_map(c => c.shots.iter())
            .filter(s => s.scenario == scenario)
            .collect()
          if mine.is_empty() &&
            !hosts.values().any(c => c.crashed.contains(scenario)) {
            reasons.push(
              "scenario `\{scenario}` has no capture: run `tide-xcode host <dir> captures` on the project",
            )
            continue
          }
          for v in facts.required {
            if mine.any(s => s.variant == v.id && s.platform == v.platform) {
              continue
            }
            let why = "scenario `\{scenario}` has no capture in variant `\{v.id}`: \{gap(hosts, scenario, v)}"
            if resized(v) {
              text_sizes.push(why)
            } else {
              reasons.push(why)
            }
          }
          for shot in mine {
            // Only a targeted platform's own host makes evidence (ADR 0016).
            let why = match targeted(facts.targets, shot.platform) {
              Ok(p) => p.provenance(shot.host, runtime?=shot.runtime)
              Err(why) => why
            }
            let subject = shot.subject()
            if why != "" {
              reasons.push("\{subject.describe()}: \{why}")
              continue
            }
            if shot.runtime is Some(r) && !(r.environment is Device) {
              let limits = if shot.limitations.is_empty() {
                ""
              } else {
                "; it does not show \{shot.limitations.join("; ")}"
              }
              environments.push(
                "\{subject.describe()}: drawn by \{@design.runtime_name(r)}\{limits}",
              )
            }
            // Moonlight takes no approval of a simulator's capture, and
            // the text grows nowhere else.
            if shot.runtime is Some({ environment: Simulator, .. } as r) &&
              facts.required.any(v => v.id == shot.variant && resized(v)) {
              text_sizes.push(
                "\{subject.describe()}: drawn by \{@design.runtime_name(r)}, whose captures Moonlight takes no approval of: `review` judges it",
              )
              continue
            }
            check(subject, Image(shot.digest), Some(shot.digest))
          }
        }
    }
    for platform in facts.targets {
      let target = platform.target()
      let wire = @project.target_name(target)
      let name = f.recorded(target)
      match facts.ledger.get(name) {
        Some(Ok(recorded)) =>
          match bound(platform, recorded) {
            "" => check(Flow(name), Steps(recorded), None)
            why => reasons.push("flow `\{name}`, for \{wire}: \{why}")
          }
        Some(Err(why)) =>
          fail(
            "flow `\{name}`, for \{wire}: qa/flows/\{name}/flow.json \{why}",
            Flow(name),
            None,
          )
        None =>
          fail(
            "flow `\{name}`, for \{wire}, is not recorded: record qa/flows/\{name}/flow.json with trot-cli bound to \{wire} (`trot-cli explore begin --target \{wire}`), and name it in the core flow's `flows`",
            Flow(name),
            None,
          )
      }
    }
    {
      flow: f.id,
      open: reasons.is_empty(),
      reasons,
      review,
      environments,
      text_sizes,
    }
  })
  .collect()
}
