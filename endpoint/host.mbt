///|
/// Why the host could not start or stopped answering: what it printed.
priv suberror HostFailed {
  HostFailed(String)
}

///|
/// The native host, `tide-host serve`: one child process whose stdin takes
/// one command per line and whose stdout answers each with its `id`, beside
/// the lines it writes unasked (a reload on a saved source). It is the one
/// place that builds tide-host's command line.
priv struct Host {
  process : @process.Process
  /// The replies the host writes, in order. The lock lets one command at a
  /// time be waiting, so the next reply is its own; `next` numbers them.
  replies : @aqueue.Queue[Json]
  mut next : Int32
  /// One command on the wire at a time: the host answers in order, and a
  /// reply read with the frame it shows is consistent.
  lock : @async.Mutex
  /// What the host said it shows when it started: every prototype's catalog.
  catalogs : Array[Catalog]
  /// The digest of the sources the loaded prototype was built from, then.
  mut revision : String
  /// The runtime it draws on, as it measured it at launch.
  runtime : @protocol.Runtime
  /// Each variant it draws, by id: its text size and what its frames do
  /// not show as its platform would, an observation's text category and
  /// limitations.
  drawn : Map[String, (String, Array[String])]
}

///|
/// One prototype the host shows, read once from its catalog: its scenarios,
/// id and title, and its variants, as the host names them and as the profile
/// writes them.
priv struct Catalog {
  prototype : String
  scenarios : Array[(String, String)]
  variants : Array[(String, @protocol.Variant)]
}

///|
fn Catalog::read(json : Json) -> Catalog? {
  guard json is Object(o) && o.get("prototype") is Some(String(prototype)) else {
    return None
  }
  let scenarios = match o.get("scenarios") {
    Some(Array(entries)) =>
      entries.filter_map(e => {
        match e {
          Object(e) =>
            match (e.get("id"), e.get("title")) {
              (Some(String(id)), Some(String(title))) => Some((id, title))
              _ => None
            }
          _ => None
        }
      })
    _ => []
  }
  let variants = match o.get("variants") {
    Some(Array(all)) => all.filter_map(@webdriver.wire_variant)
    _ => []
  }
  Some({ prototype, scenarios, variants, })
}

///|
/// Starts the host of `platform` on `prototype`'s package and product (its
/// own defaults when not given) and waits for its first line: the catalog
/// it built, only the variants that host draws, and the runtime it draws
/// on. `unasked` gets each line it writes
/// unasked.
async fn Host::start(
  group : @async.TaskGroup,
  tide_host : String,
  package_dir : String?,
  product : String?,
  platform : @design.Platform,
  unasked : async (Json) -> Unit,
) -> Host {
  let args = ["serve", "--platform", platform.host().name()]
  if package_dir is Some(dir) {
    args.push("--package")
    args.push(dir)
  }
  if product is Some(name) {
    args.push("--product")
    args.push(name)
  }
  let process = @process.spawn(
    group,
    tide_host,
    args,
    stdin=FeedFromParent,
    stdout=Collect,
    stderr=Inherit,
    accepted_exit_code=_ => true,
  )
  guard process.stdout.text.read_line() is Some(first) else {
    raise HostFailed("\{tide_host} serve ended before it answered its catalog")
  }
  let started = @json.parse(first) catch {
    _ =>
      raise HostFailed("\{tide_host} serve answered what is not JSON: \{first}")
  }
  guard started is Object(o) && o.get("catalog") is Some(_) else {
    raise HostFailed("\{tide_host} serve could not start: \{first}")
  }
  guard o.get("runtime") is Some(Object(r)) &&
    r.get("system") is Some(String(system)) &&
    r.get("idiom") is Some(String(idiom)) &&
    r.get("iOSAppOnMac") is Some(on_mac) else {
    raise HostFailed(
      "\{tide_host} serve reported no runtime: it predates profile 1.2; build it again from this tide-xcode's runtime",
    )
  }
  let host = {
    process,
    replies: @aqueue.Queue(kind=Unbounded),
    next: 1,
    lock: @async.Mutex(),
    catalogs: [],
    revision: "",
    runtime: @design.runtime(
      platform.host(),
      system~,
      idiom~,
      on_mac=on_mac is True,
    ),
    drawn: {},
  }
  // What the host says unasked is handled apart from the reader: handling a
  // reload asks the host again, and only the reader can bring its reply.
  let said : @aqueue.Queue[Json] = @aqueue.Queue(kind=Unbounded)
  group.spawn_bg(no_wait=true, () => {
    for ;; {
      unasked(said.get())
    }
  })
  group.spawn_bg(() => host.read(line => said.put(line)))
  let listed = host.ask({ "command": "catalog" })
  let approximations = match listed {
    Object(o) =>
      match o.get("approximations") {
        Some(Object(by_id)) => by_id
        _ => {}
      }
    _ => {}
  }
  if listed is Object(o) && o.get("catalogs") is Some(Array(all)) {
    for catalog in all {
      if Catalog::read(catalog) is Some(read) {
        host.catalogs.push(read)
      }
      if catalog is Object(c) && c.get("variants") is Some(Array(variants)) {
        for v in variants {
          guard v is Object(v) && v.get("id") is Some(String(id)) else {
            continue
          }
          let text_size = match v.get("textSize") {
            Some(String(size)) => size
            _ => "large"
          }
          let limitations = match approximations.get(id) {
            Some(Array(lines)) =>
              lines.filter_map(l => if l is String(l) { Some(l) } else { None })
            _ => []
          }
          host.drawn[id] = (text_size, limitations)
        }
      }
    }
  }
  if listed is Object(o) && o.get("revision") is Some(String(digest)) {
    host.revision = digest
  }
  host
}

///|
/// Reads every line the host writes, handing each reply to its command and
/// the rest to `unasked`.
async fn Host::read(self : Host, unasked : async (Json) -> Unit) -> Unit {
  while self.process.stdout.text.read_line() is Some(line) {
    let reply = @json.parse(line) catch { _ => continue }
    match reply {
      Object(o) if o.get("id") is Some(_) => self.replies.put(reply)
      _ => unasked(reply)
    }
  }
}

///|
/// The host's reply to `command`, its `id` set here.
async fn Host::ask(self : Host, command : Map[String, Json]) -> Json {
  self.lock.acquire()
  defer self.lock.release()
  let id = self.next
  self.next = id + 1
  command["id"] = Json::number(id.to_double())
  self.process.stdin.text.write(Json::object(command).stringify() + "\n") catch {
    _ => raise HostFailed("the host stopped taking commands")
  }
  // A reply to an earlier command, abandoned when its caller was cancelled,
  // is passed over.
  for ;; {
    let reply = self.replies.get()
    if reply is Object(o) &&
      o.get("id") is Some(Number(n, ..)) &&
      n.to_int() == id {
      return reply
    }
  }
}

///|
/// Ends the host: it exits once its stdin closes.
fn Host::stop(self : Host) -> Unit {
  self.process.stdin.close()
}
