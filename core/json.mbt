///|
/// `{"command": "doctor"}`: the command's name in snake case under
/// `command`, its fields beside it; a command with verbs, its verb under
/// `verb`.
pub impl ToJson for Request with fn to_json(self) {
  let code = (t : &@help.Table) => Json::string(t.code())
  match self {
    Doctor => { "command": "doctor" }
    Reviewer => { "command": "reviewer" }
    Guidance(platform~, kind~, how~, group~, topic~, ids~) =>
      {
        "command": "guidance",
        "platform": platform.map(p => code(p)).unwrap_or(Json::null()),
        "kind": kind.map(k => code(k)).unwrap_or(Json::null()),
        "method": how.map(m => code(m)).unwrap_or(Json::null()),
        "group": optional_json(group),
        "topic": optional_json(topic),
        "ids": ToJson::to_json(ids),
      }
    Tokens(verb~, system~) =>
      {
        "command": "tokens",
        "verb": match verb {
          Check => "check"
          Swift => "swift"
        },
        "system": Json::string(system),
      }
    Review(Ask(change)) => change_json("request", change)
    Review(Run(request~, last~)) =>
      {
        "command": "review",
        "verb": "run",
        "request": Json::string(request),
        "last": optional_json(last),
      }
    Review(Check(change, record~, explanations~)) => {
      guard change_json("check", change) is Object(o) else { Json::null() }
      o["record"] = optional_json(record)
      o["explanations"] = optional_json(explanations)
      Json::object(o)
    }
    New(dir~, options~) =>
      {
        "command": "new",
        "dir": Json::string(dir),
        "name": Json::string(options.name),
        "bundle_id": Json::string(options.bundle_id),
        "summary": Json::string(options.summary),
        "platforms": ToJson::to_json(options.platforms),
        "locales": ToJson::to_json(options.locales),
        "editions": ToJson::to_json(options.editions),
      }
    Inspect(dir~, verdicts~, captures~, approved~) =>
      {
        "command": "inspect",
        "dir": Json::string(dir),
        "verdicts": optional_json(verdicts),
        "captures": ToJson::to_json(captures),
        "approved": ToJson::to_json(approved),
      }
    Upgrade(dir~, verb=Apply(dry_run~, resolved~, replay~)) =>
      {
        "command": "upgrade",
        "verb": "apply",
        "dir": Json::string(dir),
        "dry_run": Json::boolean(dry_run),
        "resolved": ToJson::to_json(resolved),
        "replay": Json::boolean(replay),
      }
    Upgrade(dir~, verb=Rollback) =>
      { "command": "upgrade", "verb": "rollback", "dir": Json::string(dir) }
    Check(dir~, no_build~) =>
      {
        "command": "check",
        "dir": Json::string(dir),
        "no_build": Json::boolean(no_build),
      }
    Clean(dir~) => { "command": "clean", "dir": Json::string(dir) }
    Starts(dir~) => { "command": "starts", "dir": Json::string(dir) }
    Reconsider(dir~) => { "command": "reconsider", "dir": Json::string(dir) }
    Evidence(dir~, platforms~) =>
      {
        "command": "evidence",
        "dir": Json::string(dir),
        "platforms": ToJson::to_json(platforms.map(p => @help.Table::code(p))),
      }
    Draft(dir~, platforms~, scenarios~, variants~) =>
      {
        "command": "evidence",
        "dir": Json::string(dir),
        "platforms": ToJson::to_json(platforms.map(p => @help.Table::code(p))),
        "scenarios": ToJson::to_json(scenarios),
        "variants": ToJson::to_json(variants),
      }
    Measure(dir~, samples~) =>
      {
        "command": "measure",
        "dir": Json::string(dir),
        "samples": Json::number(samples.to_double()),
      }
    Host(dir~, verb~, args~) =>
      {
        "command": "host",
        "dir": Json::string(dir),
        "verb": Json::string(verb),
        "args": ToJson::to_json(args),
      }
    Release(verb~, dir~) =>
      { "command": "release", "verb": code(verb), "dir": Json::string(dir) }
    Version(dir~, bump~, to~, dry_run~, replay~) =>
      {
        "command": "version",
        "dir": Json::string(dir),
        "bump": bump.map(b => code(b)).unwrap_or(Json::null()),
        "to": optional_json(to),
        "dry_run": Json::boolean(dry_run),
        "replay": Json::boolean(replay),
      }
    Webdriver(
      port~,
      tide_host~,
      package_dir~,
      product~,
      idle~,
      platform~,
      pool~,
      parent~,
    ) =>
      {
        "command": "webdriver",
        "platform": code(platform),
        "pool": code(pool),
        "port": ToJson::to_json(port),
        "tide_host": ToJson::to_json(tide_host),
        "package": optional_json(package_dir),
        "product": optional_json(product),
        "idle": ToJson::to_json(idle),
        "parent": ToJson::to_json(parent),
      }
    Live(dir~, unbind~) =>
      {
        "command": "live",
        "dir": Json::string(dir),
        "unbind": Json::boolean(unbind),
      }
    LiveOff(dir~) =>
      { "command": "live", "verb": "off", "dir": Json::string(dir) }
    LiveList => { "command": "live", "verb": "list" }
    Service(verb) => { "command": "service", "verb": code(verb) }
    Add(dir~, capability~) =>
      {
        "command": "add",
        "dir": Json::string(dir),
        "module": Json::string(@help.Table::code(capability)),
      }
  }
}

///|
/// The string field `key` of a request's JSON.
fn field(
  object : Map[String, Json],
  key : String,
  path : @json.JsonPath,
) -> String raise @json.JsonDecodeError {
  guard object.get(key) is Some(String(s)) else {
    raise path.error("a request names its `\{key}`")
  }
  s
}

///|
/// A review verb's JSON with the change's files.
fn change_json(verb : String, change : Change) -> Json {
  {
    "command": "review",
    "verb": Json::string(verb),
    "evidence": Json::string(change.evidence),
    "base": optional_json(change.base),
    "system": Json::string(change.system),
    "revision": Json::string(change.revision),
    "critiques": optional_json(change.critiques),
  }
}

///|
/// The entry of `all` whose code is the string `json`, or `None` for
/// `null` or no field.
fn[T : @help.Table] coded(
  all : Array[T],
  json : Json?,
  path : @json.JsonPath,
) -> T? raise @json.JsonDecodeError {
  match json {
    None | Some(Null) => None
    Some(String(code)) =>
      match @design.by_code(all, code) {
        None => raise path.error("no code `\{code}`")
        found => found
      }
    Some(_) => raise path.error("a code is a string")
  }
}

///|
/// The change a review verb's JSON names.
fn change_from(
  object : Map[String, Json],
  path : @json.JsonPath,
) -> Change raise @json.JsonDecodeError {
  guard object.get("evidence") is Some(String(evidence)) &&
    object.get("system") is Some(String(system)) &&
    object.get("revision") is Some(String(revision)) else {
    raise path.error("a review names its `evidence`, `system` and `revision`")
  }
  {
    evidence,
    base: optional_from(object.get("base"), path),
    system,
    revision,
    critiques: optional_from(object.get("critiques"), path),
  }
}

///|
pub impl @json.FromJson for Request with fn from_json(json, path) {
  guard json is Object(object) && object.get("command") is Some(String(command)) else {
    raise path.error("a request is an object naming its `command`")
  }
  let verb = match object.get("verb") {
    Some(String(verb)) => verb
    _ => ""
  }
  match (command, verb) {
    ("doctor", _) => Doctor
    ("reviewer", _) => Reviewer
    ("guidance", _) =>
      Guidance(
        platform=coded(@design.Platform::all(), object.get("platform"), path),
        kind=coded(@design.Kind::all(), object.get("kind"), path),
        how=coded(@design.Method::all(), object.get("method"), path),
        group=optional_from(object.get("group"), path),
        topic=optional_from(object.get("topic"), path),
        ids=match object.get("ids") {
          Some(ids) => @json.from_json(ids, path~)
          None => []
        },
      )
    ("tokens", "check" | "swift") => {
      guard object.get("system") is Some(String(system)) else {
        raise path.error("`tokens` names its `system`")
      }
      Tokens(verb=if verb == "check" { Check } else { Swift }, system~)
    }
    ("review", "request") => Review(Ask(change_from(object, path)))
    ("review", "run") => {
      guard object.get("request") is Some(String(request)) else {
        raise path.error("`review run` names its `request`")
      }
      Review(Run(request~, last=optional_from(object.get("last"), path)))
    }
    ("review", "check") =>
      Review(
        Check(
          change_from(object, path),
          record=optional_from(object.get("record"), path),
          explanations=optional_from(object.get("explanations"), path),
        ),
      )
    ("new", _) =>
      New(dir=field(object, "dir", path), options={
        name: field(object, "name", path),
        bundle_id: field(object, "bundle_id", path),
        summary: field(object, "summary", path),
        platforms: @json.from_json(
          object.get("platforms").unwrap_or(Json::array([])),
          path~,
        ),
        locales: @json.from_json(
          object.get("locales").unwrap_or(Json::array([])),
          path~,
        ),
        editions: @json.from_json(
          object.get("editions").unwrap_or(Json::array([])),
          path~,
        ),
      })
    ("inspect", _) =>
      Inspect(
        dir=field(object, "dir", path),
        verdicts=optional_from(object.get("verdicts"), path),
        captures=@json.from_json(
          object.get("captures").unwrap_or(Json::array([])),
          path~,
        ),
        approved=@json.from_json(
          object.get("approved").unwrap_or(Json::array([])),
          path~,
        ),
      )
    ("upgrade", "apply") =>
      Upgrade(
        dir=field(object, "dir", path),
        verb=Apply(
          dry_run=object.get("dry_run") is Some(True),
          resolved=@json.from_json(
            object.get("resolved").unwrap_or(Json::array([])),
            path~,
          ),
          replay=object.get("replay") is Some(True),
        ),
      )
    ("upgrade", "rollback") =>
      Upgrade(dir=field(object, "dir", path), verb=Rollback)
    ("clean", _) => Clean(dir=field(object, "dir", path))
    ("starts", _) => Starts(dir=field(object, "dir", path))
    ("reconsider", _) => Reconsider(dir=field(object, "dir", path))
    ("check", _) =>
      Check(
        dir=field(object, "dir", path),
        no_build=object.get("no_build") is Some(True),
      )
    ("evidence", _) => {
      let codes : Array[Json] = @json.from_json(
        object.get("platforms").unwrap_or(Json::array([])),
        path~,
      )
      let platforms = codes.filter_map(code => {
        coded(@design.Platform::all(), Some(code), path)
      })
      let dir = field(object, "dir", path)
      let platforms = FixedArray::from_array(platforms)
      match (object.get("scenarios"), object.get("variants")) {
        (Some(scenarios), Some(variants)) =>
          Draft(
            dir~,
            platforms~,
            scenarios=@json.from_json(scenarios, path~),
            variants=@json.from_json(variants, path~),
          )
        _ => Evidence(dir~, platforms~)
      }
    }
    ("measure", _) =>
      Measure(
        dir=field(object, "dir", path),
        samples=match object.get("samples") {
          Some(Number(n, ..)) => n.to_int()
          _ => raise path.error("`measure` names its `samples`")
        },
      )
    ("host", _) =>
      Host(
        dir=field(object, "dir", path),
        verb=field(object, "verb", path),
        args=match object.get("args") {
          Some(args) => @json.from_json(args, path~)
          None => []
        },
      )
    ("release", _) =>
      match coded(ReleaseVerb::all(), object.get("verb"), path) {
        Some(verb) => Release(verb~, dir=field(object, "dir", path))
        None => raise path.error("`release` names its `verb`")
      }
    ("version", _) =>
      Version(
        dir=field(object, "dir", path),
        bump=coded(@project.Bump::all(), object.get("bump"), path),
        to=optional_from(object.get("to"), path),
        dry_run=object.get("dry_run") is Some(True),
        replay=object.get("replay") is Some(True),
      )
    ("webdriver", _) => {
      guard object.get("port") is Some(Number(port, ..)) &&
        object.get("tide_host") is Some(String(tide_host)) &&
        object.get("idle") is Some(Number(idle, ..)) else {
        raise path.error("webdriver takes `port`, `tide_host` and `idle`")
      }
      Webdriver(
        port=port.to_int(),
        tide_host~,
        package_dir=optional_from(object.get("package"), path),
        product=optional_from(object.get("product"), path),
        idle=idle.to_int(),
        platform=coded(@design.Platform::all(), object.get("platform"), path).unwrap_or(
          MacOS,
        ),
        pool=coded(@design.Pool::all(), object.get("pool"), path).unwrap_or(
          Host,
        ),
        parent=match object.get("parent") {
          Some(Number(pid, ..)) => pid.to_int()
          _ => 0
        },
      )
    }
    ("live", "off") => LiveOff(dir=field(object, "dir", path))
    ("live", "list") => LiveList
    ("service", _) =>
      match coded(ServiceVerb::all(), object.get("verb"), path) {
        Some(verb) => Service(verb)
        None => raise path.error("`service` names its `verb`")
      }
    ("live", _) =>
      Live(
        dir=field(object, "dir", path),
        unbind=object.get("unbind") is Some(True),
      )
    ("add", _) => {
      let code = field(object, "module", path)
      guard @project.Module::parse(code) is Some(capability) else {
        raise path.error("no module `\{code}`")
      }
      Add(dir=field(object, "dir", path), capability~)
    }
    _ => raise path.error("no command `\{command}` `\{verb}`")
  }
}

///|
pub impl ToJson for Finding with fn to_json(self) {
  { "finding": ToJson::to_json(self.finding), "fix": ToJson::to_json(self.fix) }
}

///|
pub impl @json.FromJson for Finding with fn from_json(json, path) {
  guard json is Object(object) &&
    object.get("finding") is Some(String(finding)) &&
    object.get("fix") is Some(String(fix)) else {
    raise path.error("a finding is `{\"finding\", \"fix\"}`")
  }
  { finding, fix, }
}

///|
pub impl ToJson for Refusal with fn to_json(self) {
  Json::string(@help.Table::code(self))
}

///|
pub impl @json.FromJson for Refusal with fn from_json(json, path) {
  guard json is String(code) else { raise path.error("a code is a string") }
  match
    Refusal::all().search_by(refusal => @help.Table::code(refusal) == code) {
    Some(i) => Refusal::all()[i]
    None => raise path.error("no refusal `\{code}`")
  }
}

///|
pub impl ToJson for Fault with fn to_json(self) {
  {
    "code": ToJson::to_json(self.code),
    "message": ToJson::to_json(self.message),
    "fix": ToJson::to_json(self.fix),
  }
}

///|
pub impl @json.FromJson for Fault with fn from_json(json, path) {
  guard json is Object(object) &&
    object.get("code") is Some(code) &&
    object.get("message") is Some(String(message)) &&
    object.get("fix") is Some(String(fix)) else {
    raise path.error("a fault is `{\"code\", \"message\", \"fix\"}`")
  }
  { code: @json.from_json(code, path~), message, fix, }
}

///|
pub impl ToJson for LivePlatform with fn to_json(self) {
  let platform = Json::string(@help.Table::code(self.platform))
  match self.endpoint {
    Served(reused~, url~, pid~) =>
      {
        "platform": platform,
        "status": Json::string(if reused { "reused" } else { "started" }),
        "url": Json::string(url),
        "pid": ToJson::to_json(pid),
      }
    Failed(why~) =>
      { "platform": platform, "status": "failed", "why": Json::string(why) }
  }
}

///|
/// A service's state, with the fields `more` after it.
fn ServiceState::with_fields(
  self : ServiceState,
  more : Map[String, Json],
) -> Json {
  let object : Map[String, Json] = {
    "service": Json::string(self.label),
    "file": Json::string(self.file),
    "installed": Json::boolean(self.installed),
    "running": Json::boolean(self.running is Some(_)),
  }
  if self.running is Some((pid, version)) {
    object["pid"] = ToJson::to_json(pid)
    object["version"] = Json::string(version)
  }
  for key, value in more {
    object[key] = value
  }
  Json::object(object)
}

///|
pub impl ToJson for KeptProject with fn to_json(self) {
  let object : Map[String, Json] = {
    "project": Json::string(self.project),
    "unbind": Json::boolean(self.unbind),
  }
  match self.lost {
    Some(Gone) => object["status"] = "gone"
    Some(Unread(why)) => {
      object["status"] = "down"
      object["why"] = Json::string(why)
    }
    None => object["platforms"] = ToJson::to_json(self.platforms)
  }
  Json::object(object)
}

///|
pub impl ToJson for KeptPlatform with fn to_json(self) {
  let object : Map[String, Json] = {
    "platform": Json::string(@help.Table::code(self.platform)),
    "status": Json::string(if self.up is Some(_) { "up" } else { "down" }),
  }
  if self.up is Some({ url, pid, version, }) {
    object["url"] = Json::string(url)
    object["pid"] = ToJson::to_json(pid)
    object["version"] = Json::string(version)
  }
  if self.why is Some(why) {
    object["why"] = Json::string(why)
  }
  Json::object(object)
}

///|
/// An answer prints its fields alone, with no tag naming it.
pub impl ToJson for Answer with fn to_json(self) {
  match self {
    Doctor(findings~, reviewer~) =>
      {
        "reviewer": optional_json(reviewer),
        "findings": ToJson::to_json(findings),
      }
    Replied(text) => reread(text)
    Stopped(url~, requests~) =>
      { "stopped": ToJson::to_json(url), "requests": ToJson::to_json(requests) }
    Live(project~, kept~, platforms~) =>
      {
        "live": Json::string(project),
        "kept": Json::boolean(kept),
        "platforms": ToJson::to_json(platforms),
      }
    LiveStopped(stopped~) => { "stopped": ToJson::to_json(stopped) }
    LiveOff(project~, unbind~, stopped~) => {
      let undo = match unbind {
        Some(true) => ["\{binary} live --unbind \{project}"]
        Some(false) => ["\{binary} live \{project}"]
        None => []
      }
      {
        "off": Json::string(project),
        "changed": Json::boolean(unbind is Some(_)),
        "stopped": ToJson::to_json(stopped),
        "undo": ToJson::to_json(undo),
      }
    }
    LiveList(service~, projects~) =>
      {
        "service": service.with_fields({}),
        "projects": ToJson::to_json(projects),
      }
    ServiceShown(service, definition~) =>
      service.with_fields({ "definition": Json::string(definition) })
    ServiceSet(service, changed~, undo~) => {
      let more : Map[String, Json] = { "changed": Json::boolean(changed) }
      if changed {
        let line = "\{binary} service \{@help.Table::code(undo)}"
        more["undo"] = ToJson::to_json([line])
      }
      service.with_fields(more)
    }
    Hosted(argv~, code~) =>
      { "host": ToJson::to_json(argv), "exit": ToJson::to_json(code) }
    Guidance(entries~, total~) =>
      {
        "count": Json::number(entries.length().to_double()),
        "total": Json::number(total.to_double()),
        "entries": ToJson::to_json(entries),
      }
    Tokens(findings~, blocked~) =>
      {
        "design_system": Json::string(if blocked { "blocked" } else { "pass" }),
        "findings": ToJson::to_json(findings),
      }
    Swift(swift~) => { "swift": Json::string(swift) }
    Asked(request) => ToJson::to_json(request)
    Recorded(record, ..) => ToJson::to_json(record)
    Checked(outcome, ..) => ToJson::to_json(outcome)
    Upgraded(
      dry_run~,
      steps~,
      checks~,
      app_version~,
      build~,
      replay~,
      untranslated~,
      undrawn~,
      warnings~,
      git~,
      blocked~,
    ) =>
      {
        "status": Json::string(
          if !conflicts(steps).is_empty() {
            "conflict"
          } else if blocked {
            "changed"
          } else {
            "current"
          },
        ),
        "dry_run": Json::boolean(dry_run),
        "skeleton": Json::number(@project.skeleton.to_double()),
        "app_version": Json::string(app_version),
        "build": Json::number(build.to_double()),
        "files": ToJson::to_json(steps),
        "conflicts": ToJson::to_json(conflicts(steps)),
        "checks": ToJson::to_json(checks),
        "untranslated": ToJson::to_json(untranslated),
        "undrawn": ToJson::to_json(undrawn),
        "warnings": ToJson::to_json(warnings),
        "replay": optional_json(replay),
        "git": optional_json(git),
        "no_longer_run": ToJson::to_json(
          @project.no_longer_run(Array::from_fixed_array(steps)),
        ),
      }
    Inspected(
      manifest~,
      skeleton~,
      steps~,
      checks~,
      untranslated~,
      undrawn~,
      integration~,
      assumptions~,
    ) =>
      {
        "project": ToJson::to_json(manifest),
        "skeleton": {
          "project": optional_json(skeleton),
          "tool": Json::number(@project.skeleton.to_double()),
        },
        "status": Json::string(project_status(steps)),
        "files": ToJson::to_json(steps),
        "conflicts": ToJson::to_json(conflicts(steps)),
        "untranslated": ToJson::to_json(untranslated),
        "undrawn": ToJson::to_json(undrawn),
        "core_flows": Json::array(
          Array::from_fixed_array(manifest.core_flows).map(f => {
            guard ToJson::to_json(f) is Object(o) else { Json::null() }
            let i = integration
              .iter()
              .find_first(i => i.flow == f.id)
              .unwrap_or({
                flow: f.id,
                open: false,
                why: [integration_closed],
                environments: [],
                text_sizes: [],
                review: [],
              })
            o["integration"] = if i.open { "open" } else { "closed" }
            o["why"] = ToJson::to_json(i.why)
            o["environments"] = ToJson::to_json(i.environments)
            o["text_sizes"] = ToJson::to_json(i.text_sizes)
            o["review"] = ToJson::to_json(i.review)
            Json::object(o)
          }),
        ),
        "modules": Json::array(
          Array::from_fixed_array(manifest.modules).map(module_json),
        ),
        "assumptions": reread(assumptions),
        "checks": ToJson::to_json(checks),
      }
    RolledBack(restored~, removed~, kept~) =>
      {
        "restored": ToJson::to_json(restored),
        "removed": ToJson::to_json(removed),
        "kept": ToJson::to_json(kept),
      }
    Built(steps~, strings~, samples~, warnings~) =>
      {
        "status": "pass",
        "steps": ToJson::to_json(steps),
        "strings": ToJson::to_json(strings),
        "samples": ToJson::to_json(samples),
        "warnings": ToJson::to_json(warnings),
      }
    Cleaned(removed~, tracked~) =>
      {
        "removed": ToJson::to_json(removed),
        "bytes": Json::number(removed.fold(init=0.0, (n, r) => n + r.bytes)),
        "tracked": ToJson::to_json(tracked),
      }
    Captured(
      evidence~,
      revision~,
      captures~,
      findings~,
      failing~,
      beyond~,
      mapless~,
      shared~,
      uncovered~,
      failed~,
      left_out~,
      steps~,
    ) => {
      let json : Map[String, Json] = {
        "evidence": Json::string(evidence),
        "revision": Json::string(revision),
        "captures": Json::number(captures.to_double()),
        "findings": ToJson::to_json(findings),
        "failing": ToJson::to_json(failing),
        "beyond": ToJson::to_json(beyond),
        "mapless": ToJson::to_json(mapless),
        "shared": ToJson::to_json(shared),
        "uncovered": ToJson::to_json(uncovered),
        "failed": ToJson::to_json(failed),
        "steps": ToJson::to_json(steps),
      }
      if left_out.length() > 0 {
        json["left_out"] = @review.platform_names(left_out)
      }
      Json::object(json)
    }
    Drafted(
      evidence~,
      revision~,
      captures~,
      findings~,
      failing~,
      uncovered~,
      failed~,
      steps~,
    ) =>
      {
        "evidence": Json::string(evidence),
        "revision": Json::string(revision),
        "captures": Json::number(captures.to_double()),
        "findings": ToJson::to_json(findings),
        "failing": ToJson::to_json(failing),
        "uncovered": ToJson::to_json(uncovered),
        "failed": ToJson::to_json(failed),
        "steps": ToJson::to_json(steps),
      }
    Measured(report~, over~, blocked~) =>
      {
        "status": Json::string(
          if blocked {
            "over_budget"
          } else {
            "within_budget"
          },
        ),
        "over": ToJson::to_json(over),
        "report": @json.parse(report) catch {
          _ => Json::string(report)
        },
      }
    Ready(signing~, gaps~, blocked~) =>
      {
        "status": Json::string(if blocked { "blocked" } else { "ready" }),
        "signing": ToJson::to_json(signing),
        "gaps": ToJson::to_json(gaps),
      }
    Drawn(record~, screenshots~, failing~, gaps~, steps~, blocked~) =>
      {
        "status": Json::string(if blocked { "blocked" } else { "drawn" }),
        "record": Json::string(record),
        "screenshots": ToJson::to_json(screenshots),
        "failing": ToJson::to_json(failing),
        "gaps": ToJson::to_json(gaps),
        "steps": ToJson::to_json(steps),
      }
    Rehearsed(gaps~, archives~, screenshots~, locales~, blocked~) =>
      {
        "status": Json::string(if blocked { "blocked" } else { "ready" }),
        "uploaded": false,
        "would_upload": ToJson::to_json(archives),
        "screenshots": ToJson::to_json(screenshots),
        "listing_locales": ToJson::to_json(locales),
        "gaps": ToJson::to_json(gaps),
      }
    Refused(error~, faults~) =>
      { "error": ToJson::to_json(error), "faults": ToJson::to_json(faults) }
  }
}

///|
/// A declared module as `inspect` answers it: what it needs, its
/// dependency, fixtures and scenarios, and where its integration stands.
fn module_json(m : @project.Module) -> Json {
  let code = @help.Table::code(m)
  let (dependency, live) = m.dependency()
  let environment = m.environment()
  let configured = if environment.is_empty() {
    ""
  } else {
    ", with \{environment.join(", ")} set in the environment"
  }
  {
    "module": Json::string(code),
    "requires": ToJson::to_json(m.requires().map(r => @help.Table::code(r))),
    "dependency": Json::string(dependency),
    "live": Json::string(live),
    "environment": ToJson::to_json(environment),
    "fixtures": ToJson::to_json(@project.fixtures),
    "scenarios": ToJson::to_json(@project.fixtures.map(f => "\{code}-\{f}")),
    "integration": "fixtures",
    "why": Json::string(
      "its flow runs on its fixtures; the app integrates it by passing `\{live}` where it takes a `\{dependency}`\{configured}",
    ),
  }
}

///|
/// The JSON an answer holds as `text`; the text itself when it is none.
fn reread(text : String) -> Json {
  @json.parse(text) catch {
    _ => Json::string(text)
  }
}

///|
/// Why a core flow's integration is closed when no verdicts were read.
pub let integration_closed : String = "no owner verdicts read: pass `--verdicts` with what `moonlight verdicts` answers and `--captures` with `tide-xcode host <dir> captures`'s manifest.json (docs/adr/0005-approval.md); until then it stays on fixtures"

///|
/// Where a project stands: `conflict` when a file is, `behind` when an
/// upgrade would write something, else `current`.
fn project_status(steps : FixedArray[@project.Step]) -> String {
  if !conflicts(steps).is_empty() {
    "conflict"
  } else if steps.iter().any(s => s.action is (Create | Update | Retire)) {
    "behind"
  } else {
    "current"
  }
}

///|
/// Reads the first variant whose fields fit. `guidance`, `tokens`,
/// `reviewer` and `review request` and `check` answers are read by no
/// command, and are
/// refused here; a review record reads back whole.
pub impl @json.FromJson for Answer with fn from_json(json, path) {
  guard json is Object(object) else {
    raise path.error("an answer is an object")
  }
  if object.get("kind") is Some(String(kind)) && kind == @review.record_kind {
    Answer::recorded(
      @review.Record::read(json) catch {
        e => raise path.error(e.message())
      },
    )
  } else if object.get("findings") is Some(findings) &&
    object.get("design_system") is None {
    Doctor(
      findings=@json.from_json(findings, path~),
      reviewer=optional_from(object.get("reviewer"), path),
    )
  } else if object.get("stopped") is Some(String(url)) &&
    object.get("requests") is Some(Number(requests, ..)) {
    Stopped(url~, requests=requests.to_int())
  } else if object.get("host") is Some(argv) &&
    object.get("exit") is Some(Number(code, ..)) {
    Hosted(argv=@json.from_json(argv, path~), code=code.to_int())
  } else if object.get("error") is Some(String(error)) &&
    object.get("faults") is Some(faults) {
    Refused(error~, faults=@json.from_json(faults, path~))
  } else {
    raise path.error("no answer read back has these fields")
  }
}

///|
/// An optional field, as JSON: its value, or `null`. `ToJson::to_json` on
/// the option itself writes MoonBit's own form, an array: `[4]`, `[]`.
pub fn[T : ToJson] optional_json(value : T?) -> Json {
  match value {
    Some(value) => ToJson::to_json(value)
    None => Json::null()
  }
}

///|
/// An optional field read back from `optional_json`: its value, or `None`
/// for `null` or no field at all. `json` is the object's field, as `get`
/// answers it.
pub fn[T : @json.FromJson] optional_from(
  json : Json?,
  path : @json.JsonPath,
) -> T? raise @json.JsonDecodeError {
  match json {
    None | Some(Null) => None
    Some(json) => Some(@json.from_json(json, path~))
  }
}

///|
/// The subject as Moonlight's `request` and the owner's review name it.
pub impl ToJson for ReviewSubject with fn to_json(self) {
  let json : Json = if self.kind == "flow" {
    {
      "kind": "flow",
      "project": Json::string(self.project),
      "flow": Json::string(self.flow),
    }
  } else {
    {
      "kind": Json::string(self.kind),
      "project": Json::string(self.project),
      "screen": Json::string(self.screen),
      "scenario": Json::string(self.scenario),
      "variant": Json::string(self.variant),
    }
  }
  if self.digest != "" && json is Object(o) {
    o["digest"] = Json::string(self.digest)
  }
  json
}
