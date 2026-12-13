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
  /// Each command's reply, by its id, until it comes.
  waiting : Map[Int32, @aqueue.Queue[Json]]
  mut next : Int32
  /// One command on the wire at a time: the host answers in order, and a
  /// reply read with the frame it shows is consistent.
  lock : @async.Mutex
  /// What the host said it shows when it started: every prototype's catalog.
  catalogs : Array[Json]
  /// The digest of the sources the loaded prototype was built from, then.
  mut revision : String
}

///|
/// Starts the host on `prototype`'s package and product (its own defaults
/// when not given) and waits for its first line, the catalog it built.
/// `unasked` gets each line it writes unasked.
async fn Host::start(
  group : @async.TaskGroup,
  tide_host : String,
  package_dir : String?,
  product : String?,
  unasked : async (Json) -> Unit,
) -> Host {
  let args = ["serve"]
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
  let host = {
    process,
    waiting: {},
    next: 1,
    lock: @async.Mutex(),
    catalogs: [],
    revision: "",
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
  if listed is Object(o) && o.get("catalogs") is Some(Array(all)) {
    for catalog in all {
      host.catalogs.push(catalog)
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
      Object(o) if o.get("id") is Some(Number(id, ..)) =>
        if self.waiting.get(id.to_int()) is Some(queue) {
          queue.put(reply)
        }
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
  let queue : @aqueue.Queue[Json] = @aqueue.Queue(kind=Unbounded)
  self.waiting[id] = queue
  defer self.waiting.remove(id)
  command["id"] = Json::number(id.to_double())
  self.process.stdin.text.write(Json::object(command).stringify() + "\n") catch {
    _ => raise HostFailed("the host stopped taking commands")
  }
  queue.get()
}

///|
/// Ends the host: it exits once its stdin closes.
fn Host::stop(self : Host) -> Unit {
  self.process.stdin.close()
}
