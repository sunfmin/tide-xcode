///|
/// One element a scenario shows, as the host reads it from the model.
#derive(Eq, Debug)
pub struct Element {
  id : String
  role : String
  label : String
}

///|
/// One scenario as `tide-host replay` read it: what it means, never how it
/// looks. Its title is no part of its semantics.
#derive(Eq, Debug)
pub struct Replayed {
  id : String
  title : String
  screen : String
  ends : String
  /// The expectations, as the host writes them.
  expect : String
  failures : Array[String]
  /// The run reached, each value by its path: `state.draft`, `world.now`.
  run : Array[(String, String)]
  elements : Array[Element]
}

///|
/// What a change did to one scenario's semantics: each difference, in
/// words, before against after.
#derive(Eq, Debug, ToJson)
pub(all) struct Changed {
  scenario : String
  title : String
  what : Array[String]
}

///|
/// The scenarios of a replay record, as `tide-host replay` writes it:
/// `{"prototype", "revision", "host", "scenarios": [{"id", "title",
/// "screen", "ends", "expect", "failures", "run", "elements": [{"id",
/// "role", "label"}]}]}`. Refused unless `on`'s host replayed it: a record
/// of another host, or naming none (a tide-host older than its `--platform`
/// for replays), is no replay on it.
pub fn read_replay(
  json : Json,
  on~ : @design.Platform,
) -> Array[Replayed] raise @input.InputError {
  let what = "the replay"
  let o = @input.Obj::new(json, what, [
    "prototype", "revision", "host", "scenarios",
  ])
  let asked = on.host().name()
  match o.get("host") {
    Some(String(h)) if h == asked => ()
    found =>
      raise @input.InputError::BadInput(
        "\{what} was asked of the \{asked} host, and \{match found { Some(String(h)) => "the \{h} host replayed it" ; _ => "it names no host: the project's tide-host is older than replays on each platform's host" }}; nothing stands in for a replay on the \{asked} host",
      )
  }
  o
  .items("scenarios")
  .map(item => {
    let s = @input.Obj::new(item, "\{what}'s scenario", [
      "id", "title", "screen", "ends", "expect", "failures", "run", "elements",
    ])
    let elements = s
      .items("elements")
      .map(e => {
        let e = @input.Obj::new(e, "\{what}'s element", ["id", "role", "label"])
        {
          id: e.string("id"),
          role: e.string("role"),
          label: e.string("label"),
        }
      })
    {
      id: s.string("id"),
      title: s.string("title"),
      screen: s.string("screen"),
      ends: s.string("ends"),
      expect: s.get("expect").unwrap_or(Json::array([])).stringify(),
      failures: s.strings("failures"),
      run: {
        let run = []
        leaves(s.get("run").unwrap_or(Json::null()), "", run)
        run
      },
      elements,
    }
  })
}

///|
/// Each value under `json` pushed onto `found`, by its path; an empty
/// object or array is a value of its own.
fn leaves(json : Json, path : String, found : Array[(String, String)]) -> Unit {
  let under = (key : String) => if path == "" { key } else { "\{path}.\{key}" }
  match json {
    Object(o) if !o.is_empty() => {
      let keys = o.keys().collect()
      keys.sort()
      for k in keys {
        leaves(o[k], under(k), found)
      }
    }
    Array(a) if !a.is_empty() =>
      for i, item in a {
        leaves(item, "\{path}[\{i}]", found)
      }
    _ => found.push((path, json.stringify()))
  }
}

///|
/// Where the runs `before` and `after` differ, at most five, each as
/// `reaches <path>: <before> → <after>`.
fn run_changes(
  before : Array[(String, String)],
  after : Array[(String, String)],
) -> Array[String] {
  let value = (run : Array[(String, String)], path : String) => {
    run.iter().find_first(l => l.0 == path).map(l => l.1).unwrap_or("nothing")
  }
  let paths = before.map(l => l.0)
  paths.append(after.map(l => l.0).filter(p => !paths.contains(p)))
  paths
  .filter(p => value(before, p) != value(after, p))
  .map(p => "reaches \{p}: \{value(before, p)} → \{value(after, p)}")
  .iter()
  .take(5)
  .collect()
}

///|
/// What differs between the elements `before` and `after`: each added,
/// removed or relabeled, then their order.
fn element_changes(
  before : Array[Element],
  after : Array[Element],
) -> Array[String] {
  let found = []
  let by_id = (list : Array[Element], id : String) => {
    list.iter().find_first(e => e.id == id)
  }
  for e in before {
    match by_id(after, e.id) {
      None => found.push("element `\{e.id}` (\{e.role}) is no longer shown")
      Some(a) if a != e =>
        found.push(
          "element `\{e.id}` is \{a.role} \"\{a.label}\", was \{e.role} \"\{e.label}\"",
        )
      _ => ()
    }
  }
  for a in after {
    if by_id(before, a.id) is None {
      found.push("element `\{a.id}` (\{a.role} \"\{a.label}\") is shown")
    }
  }
  if found.is_empty() && before != after {
    found.push(
      "the elements are shown in another order: \{after.map(e => e.id).join(", ")}",
    )
  }
  found
}

///|
/// What changed in one scenario's semantics from `b` to `a`.
fn scenario_changes(b : Replayed, a : Replayed) -> Array[String] {
  let found = []
  if a.screen != b.screen {
    found.push("starts on `\{a.screen}`, was `\{b.screen}`")
  }
  if a.ends != b.ends {
    found.push("ends on `\{a.ends}`, was `\{b.ends}`")
  }
  if a.expect != b.expect {
    found.push("its expectations are \{a.expect}, were \{b.expect}")
  }
  for f in a.failures {
    if !b.failures.contains(f) {
      found.push("fails: \{f}")
    }
  }
  for f in b.failures {
    if !a.failures.contains(f) {
      found.push("no longer fails: \{f}")
    }
  }
  found.append(run_changes(b.run, a.run))
  found.append(element_changes(b.elements, a.elements))
  found
}

///|
/// What a change did to the scenarios on each host its replays were
/// partitioned by, `before` and `after` in the same order of hosts: with
/// several, each difference names its host.
pub fn compare_hosts(
  before : Array[(@design.Platform, Array[Replayed])],
  after : Array[(@design.Platform, Array[Replayed])],
) -> Array[Changed] {
  let found = []
  for i, (host, a) in after {
    let b = before.get(i).map(h => h.1).unwrap_or([])
    for c in compare_replays(b, a) {
      found.push(
        if after.length() > 1 {
          { ..c, what: c.what.map(w => "on the \{host.name()} host: \{w}"), }
        } else {
          c
        },
      )
    }
  }
  found
}

///|
/// Each scenario whose semantics differ between the replay `before` a
/// change and the one `after` it, in the order `after` declares them, then
/// those it no longer declares: empty when the change kept every one.
pub fn compare_replays(
  before : Array[Replayed],
  after : Array[Replayed],
) -> Array[Changed] {
  let found = []
  for a in after {
    let what = match before.iter().find_first(b => b.id == a.id) {
      None => ["is declared: no replay before had it"]
      Some(b) => scenario_changes(b, a)
    }
    if !what.is_empty() {
      found.push({ scenario: a.id, title: a.title, what, })
    }
  }
  for b in before {
    if !after.iter().any(a => a.id == b.id) {
      found.push({
        scenario: b.id,
        title: b.title,
        what: ["is no longer declared"],
      })
    }
  }
  found
}
