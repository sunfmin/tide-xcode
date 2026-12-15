///|
/// Why the host could not start or stopped answering: what it printed.
priv suberror HostFailed {
  HostFailed(String)
}

///|
/// How long a host may take to end once its stdin closes, ending its app and
/// giving back its identifier, in milliseconds, before it is signalled.
let host_end_ms : Int32 = 10_000

///|
/// The native host, `tide-host serve`: one child process whose stdin takes
/// one command per line and whose stdout answers each with its `id`, beside
/// the lines it writes unasked (a reload on a saved source). This file is
/// the one place that builds its command line.
priv struct Host {
  process : @process.Process
  /// Whether it has ended: it answers no more.
  mut ended : Bool
  /// The replies the host writes, in order. The lock lets one command at a
  /// time be waiting, so the next reply is its own; `next` numbers them.
  replies : @aqueue.Queue[@hostwire.Reply]
  mut next : Int32
  /// One command on the wire at a time: the host answers in order, and a
  /// reply read with the frame it shows is consistent.
  lock : @async.Mutex
  /// What the host said it shows when it started: every prototype's catalog.
  catalogs : Array[@webdriver.Catalog]
  /// The digest of the sources the loaded prototype was built from, then.
  mut revision : String
  /// The runtime it draws on, as it measured it at launch.
  runtime : @protocol.Runtime
}

///|
/// `verb` of the host `options` name, on their prototype's package and
/// product (its own defaults when not given).
fn host_args(options : WebdriverOptions, verb : String) -> Array[String] {
  let args = [verb, "--platform", options.platform.host().name()]
  if options.package_dir is Some(dir) {
    args.push("--package")
    args.push(dir)
  }
  if options.product is Some(name) {
    args.push("--product")
    args.push(name)
  }
  args
}

///|
/// The reply `line` is, which `verb` answers once it is ready, and the
/// runtime it names; raised with what the host said when it is a refusal, or
/// it said nothing.
fn readied(
  options : WebdriverOptions,
  verb : String,
  line : StringView?,
) -> (@hostwire.Reply, @protocol.Runtime) raise HostFailed {
  let command = "\{options.tide_host} \{verb}"
  guard line is Some(line) && line != "" else {
    raise HostFailed("\{command} ended before it answered")
  }
  guard @hostwire.reply(line.to_owned()) is Some(reply) && reply.error is None else {
    raise HostFailed("\{command} could not start: \{line}")
  }
  guard reply.runtime is Some(measured) else {
    raise HostFailed(
      "\{command} reported no runtime: build it again from this tide-xcode's runtime",
    )
  }
  (reply, @design.host_runtime(measured))
}

///|
/// Builds what the host of `options` runs, so it starts without a build,
/// and runs none of it (`tide-host build`): the runtime it will draw on, and
/// the prototypes it shows, none on the iOS host, whose app alone can say.
async fn built_host(
  options : WebdriverOptions,
) -> (@protocol.Runtime, Array[String]) {
  let ran = @process.run(
    options.tide_host,
    host_args(options, "build"),
    stdin=Empty,
    stdout=Collect,
    stderr=Inherit,
    accepted_exit_code=_ => true,
  )
  let last = ran.stdout_text().trim().split("\n").last()
  let (reply, runtime) = readied(options, "build", last)
  (runtime, reply.catalogs.unwrap_or([]).map(c => c.prototype))
}

///|
/// Starts the host of `options` and waits for its first line, then its
/// catalog, only the variants that host draws. `own`, when given, are the
/// variants the prototype is shown in, in place of those it declares.
/// `unasked` gets each line it writes unasked. One that does not start, or
/// whose start is cancelled, is ended.
async fn Host::start(
  group : @async.TaskGroup,
  options : WebdriverOptions,
  own : Array[@hostwire.Variant]?,
  unasked : async (@hostwire.Reply) -> Unit,
) -> Host {
  let process = @process.spawn(
    group,
    options.tide_host,
    host_args(options, "serve"),
    stdin=FeedFromParent,
    stdout=Collect,
    stderr=Inherit,
    accepted_exit_code=_ => true,
  )
  errdefer process.cancel()
  let line = process.stdout.text.read_line()
  let (_, runtime) = readied(options, "serve", line.map(l => l[:]))
  let host = {
    process,
    ended: false,
    replies: @aqueue.Queue(kind=Unbounded),
    next: 1,
    lock: @async.Mutex(),
    catalogs: [],
    revision: "",
    runtime,
  }
  // What the host says unasked is handled apart from the reader: handling a
  // reload asks the host again, and only the reader can bring its reply.
  let said : @aqueue.Queue[@hostwire.Reply] = @aqueue.Queue(kind=Unbounded)
  group.spawn_bg(no_wait=true, () => {
    for ;; {
      unasked(said.get() catch { _ => break })
    }
  })
  group.spawn_bg(() => {
    host.read(line => said.put(line))
    // Whoever waits for a reply is told there is none.
    host.ended = true
    host.replies.close(error=HostFailed("the host has ended"))
    said.close()
  })
  match host.ask(Catalog) {
    Ok(listed) => {
      // The loaded prototype's first, then those linked into the host, whose
      // variants are their own.
      for i, catalog in listed.catalogs.unwrap_or([]) {
        host.catalogs.push(
          @webdriver.Catalog::of(
            catalog,
            given?=if i == 0 { own } else { None },
          ),
        )
      }
      host.revision = listed.revision.unwrap_or("")
    }
    Err(fault) => raise HostFailed("the host shows no catalog: \{fault.error}")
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
/// Ends the host and waits until it is gone, its app and its identifier with
/// it: it exits once its stdin closes, or is signalled when it does not.
async fn Host::stop(self : Host) -> Unit {
  self.process.stdin.close()
  if @async.with_timeout_opt(host_end_ms, () => self.process.wait()) is None {
    self.process.cancel()
    self.process.wait() |> ignore
  }
}
