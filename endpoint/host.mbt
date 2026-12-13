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
  replies : @aqueue.Queue[@hostwire.Reply]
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
fn Catalog::of(catalog : @hostwire.Catalog) -> Catalog {
  {
    prototype: catalog.prototype,
    scenarios: catalog.scenarios.map(s => (s.id, s.title)),
    variants: catalog.variants.filter_map(@webdriver.wire_variant),
  }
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
  unasked : async (@hostwire.Reply) -> Unit,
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
  guard @hostwire.reply(first) is Some(started) && started.catalog is Some(_) else {
    raise HostFailed("\{tide_host} serve could not start: \{first}")
  }
  guard started.runtime is Some(measured) else {
    raise HostFailed(
      "\{tide_host} serve reported no runtime: build it again from this tide-xcode's runtime",
    )
  }
  let host = {
    process,
    replies: @aqueue.Queue(kind=Unbounded),
    next: 1,
    lock: @async.Mutex(),
    catalogs: [],
    revision: "",
    runtime: @design.host_runtime(measured),
  }
  // What the host says unasked is handled apart from the reader: handling a
  // reload asks the host again, and only the reader can bring its reply.
  let said : @aqueue.Queue[@hostwire.Reply] = @aqueue.Queue(kind=Unbounded)
  group.spawn_bg(no_wait=true, () => {
    for ;; {
      unasked(said.get())
    }
  })
  group.spawn_bg(() => host.read(line => said.put(line)))
  if host.ask(Catalog) is Ok(listed) {
    for catalog in listed.catalogs.unwrap_or([]) {
      host.catalogs.push(Catalog::of(catalog))
    }
    host.revision = listed.revision.unwrap_or("")
  }
  host
}

///|
/// Reads every line the host writes, handing each reply to its command and
/// the rest to `unasked`. A line that is no reply is passed over.
async fn Host::read(
  self : Host,
  unasked : async (@hostwire.Reply) -> Unit,
) -> Unit {
  while self.process.stdout.text.read_line() is Some(line) {
    guard @hostwire.reply(line) is Some(reply) else { continue }
    match reply.id {
      Some(_) => self.replies.put(reply)
      None => unasked(reply)
    }
  }
}

///|
/// The host's reply to `command`, for `session` when given, its `id` set
/// here; the fault it answers when it names an error.
async fn Host::ask(
  self : Host,
  command : @hostwire.Command,
  session? : String,
) -> Result[@hostwire.Reply, @hostwire.HostFault] {
  self.lock.acquire()
  defer self.lock.release()
  let id = self.next
  self.next = id + 1
  let line : @hostwire.Asked = { id: Some(id), session, command, }
  self.process.stdin.text.write(ToJson::to_json(line).stringify() + "\n") catch {
    _ => raise HostFailed("the host stopped taking commands")
  }
  // A reply to an earlier command, abandoned when its caller was cancelled,
  // is passed over.
  for ;; {
    let reply = self.replies.get()
    if reply.id == Some(id) {
      return reply.fault()
    }
  }
}

///|
/// Ends the host: it exits once its stdin closes.
fn Host::stop(self : Host) -> Unit {
  self.process.stdin.close()
}
