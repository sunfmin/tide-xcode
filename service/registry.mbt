// The registry of running providers (moonlight-protocol ADR 0010): the
// endpoint's own file in it, and the endpoints a reader finds running. What
// a file says and how one stands to a project is the pure package's.

///|
/// This process's id.
extern "c" fn getpid() -> Int32 = "tide_xcode_pid"

///|
/// Sends `signal` to the process `pid`, 0 to send none: 0 when the process
/// is there and this user's.
extern "c" fn kill(pid : Int32, signal : Int32) -> Int32 = "tide_xcode_kill"

///|
/// Whether the process `pid` runs and is this user's, as every provider in
/// their registry is: one that ended and waits for this process is gone.
extern "c" fn runs(pid : Int32) -> Bool = "tide_xcode_runs"

///|
/// Holds this endpoint's file in the registry while `serving` runs: written
/// whole under a name readers pass over, then renamed into place, and
/// removed however `serving` ends, a signal included. An endpoint that
/// cannot register says so on stderr and serves all the same.
async fn Provider::registered(
  self : Provider,
  serving : async () -> Unit,
) -> Unit {
  let file = self.register() catch {
    e => {
      say("webdriver: not registered, so no reader finds it: \{e}")
      None
    }
  }
  defer (if file is Some(path) {
    @fs.remove(path, allow_missing=true) catch {
      _ => ()
    }
  })
  serving()
}

///|
/// Writes this endpoint's file: its path, none without a home to keep it in.
async fn Provider::register(self : Provider) -> String? {
  guard @webdriver.registry(@env.get_env_vars()) is Some(dir) else {
    return None
  }
  let it = @webdriver.registration(
    self.url,
    pid=getpid(),
    provider=self.options.provider,
    measured=self.runtime,
    declared?=self.declared,
    app=self.app,
    package_dir=match self.options.package_dir {
      Some(dir) => Some(@fs.realpath(dir))
      None => None
    },
    started=@core.rfc3339(@env.now().reinterpret_as_int64() / 1000L),
  )
  let name = @webdriver.file_name(it)
  let partial = "\{dir}/.\{name}.partial"
  @fs.mkdir(dir, permission=0o700, recursive=true, allow_existing=true)
  @fs.write_text(
    partial,
    @json.to_json(@webdriver.Announced::{ it, pool: self.options.pool, }).stringify() +
    "\n",
    create_mode=CreateOrTruncate,
    permission=0o600,
  )
  @fs.rename(partial, "\{dir}/\{name}")
  Some("\{dir}/\{name}")
}

///|
/// Every provider of the registry that runs, of those `of` takes: its
/// process is there and its url answers Status as the provider its file
/// names. The file of one that is surely gone, its process ended or its port
/// refusing, is removed.
async fn running(
  of~ : (@webdriver.Announced) -> Bool = _ => true,
) -> Array[@webdriver.Announced] {
  guard @webdriver.registry(@env.get_env_vars()) is Some(dir) && @fs.exists(dir) else {
    return []
  }
  let names = @fs.readdir(dir, sort=true).filter(n => {
    n.has_suffix(".json") && !n.has_prefix(".")
  })
  @async.all(
    names.map(name => {
      () => {
        let path = "\{dir}/\{name}"
        let text = @fs.read_text(path) catch { _ => return None }
        guard @webdriver.registered(text) is Some({ it, .. } as announced) &&
          of(announced) else {
          return None
        }
        // The status, or curl's exit: 7 is a refused connection. No proxy, no
        // `.curlrc` and no redirect takes it off loopback.
        let status = @process.run(
          "/usr/bin/curl",
          ["-q", "-s", "--noproxy", "*", "--max-time", "5", "\{it.url}/status"],
          stdin=Empty,
          stdout=Collect,
          stderr=Discard,
          accepted_exit_code=_ => true,
        )
        if !runs(it.pid) || status.exit_code == 7 {
          @fs.remove(path, allow_missing=true)
          return None
        }
        let said = status.stdout_text() catch { _ => "" }
        if @webdriver.is_answered_by(it, said) {
          Some(announced)
        } else {
          None
        }
      }
    }),
  ).filter_map(it => it)
}
