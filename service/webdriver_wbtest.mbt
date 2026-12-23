///|
/// A stand-in `tide-host serve` that shows one scenario in one variant and
/// answers every command alike. Beside it, it writes a line to `log` as it
/// starts and as it ends at the end of its stdin, and its pid to `pid`; it
/// refuses to start while `refusal` is there, saying what that holds.
let host_script : String =
  #|#!/bin/sh
  #|cd "$(dirname "$0")"
  #|[ -f refusal ] && { echo "{\"error\":\"$(cat refusal)\"}"; exit 1; }
  #|echo start >>log
  #|echo $$ >pid
  #|runtime='{"pid":1,"system":"macOS 27.2","model":"Mac","iOSAppOnMac":false,"idiom":"mac","screenScale":2,"screenWidth":1,"screenHeight":1,"textScales":false}'
  #|variant='{"id":"mac-light","platform":"Mac","width":800,"height":600,"dark":false,"textSize":"large","locale":"en"}'
  #|scenario='{"id":"list","title":"List","screen":"list","ends":"","steps":[],"expect":[],"failures":[]}'
  #|echo "{\"ms\":0,\"runtime\":$runtime}"
  #|while read -r asked; do
  #|  id=$(printf '%s' "$asked" | sed 's/.*"id":\([0-9]*\).*/\1/')
  #|  echo "{\"id\":$id,\"ms\":0,\"revision\":\"r\",\"controls\":[],\"catalogs\":[{\"abi\":2,\"prototype\":\"P\",\"screens\":[],\"variants\":[$variant],\"scenarios\":[$scenario]}]}"
  #|done
  #|echo end >>log

///|
/// An endpoint on the stand-in host, and the directory that holds it.
struct Served {
  provider : Provider
  dir : String
}

///|
/// Runs `f` on an endpoint of its own whose sessions never expire; ends
/// what it left running.
async fn with_endpoint(f : async (Served) -> Unit) -> Unit {
  @scratch.with_dir("endpoint", async fn(dir) {
    let tide_host = "\{dir}/tide-host"
    @fs.write_text(tide_host, host_script)
    @fs.chmod(tide_host, 0o755)
    @async.with_task_group(group => {
      let provider = Provider::new(
        {
          port: 0,
          tide_host,
          package_dir: None,
          product: None,
          idle: 0,
          provider: "t",
          platform: MacOS,
          pool: Host,
          parent: 0,
        },
        None,
        None,
        group,
        @design.runtime(MacOS, system="macOS 27.2", idiom="mac", on_mac=false),
        None,
      )
      f({ provider, dir, })
      group.return_immediately()
    })
  })
}

///|
/// What the stand-in host wrote as it started and ended.
async fn Served::log(self : Served) -> Array[String] {
  let path = "\{self.dir}/log"
  if !@fs.exists(path) {
    return []
  }
  @fs.read_text(path).trim().split("\n").map(line => line.to_owned()).to_array()
}

///|
/// Opens a session: its id.
async fn Served::open(self : Served) -> String {
  guard self.provider.new_session(Json::null())
    is { "sessionId": String(id), .. } else {
    fail("New Session answered no id")
  }
  id
}

///|
/// Tends the endpoint for many looks and holds that its host still runs. The
/// first look is due long before the time is up, so it comes first however
/// late both are; a host it began to end takes no command.
async fn Served::stays(self : Served, grace~ : Int64) -> Unit {
  @async.with_timeout_opt(100, () => self.provider.tend(grace~, every=1))
  |> ignore
  self.provider.host().ask(Controls) |> ignore
}

///|
/// Tends the endpoint until its host has ended, however long that takes on a
/// busy machine; fails when it has not in a minute.
async fn Served::ends(self : Served, grace~ : Int64) -> Unit {
  @async.with_timeout_opt(60_000, () => {
    @async.with_task_group(group => {
      group.spawn_bg(no_wait=true, () => self.provider.tend(grace~, every=1))
      while self.provider.host is Some(_) {
        @async.sleep(5)
      }
    })
  })
  |> ignore
  assert_true(self.provider.host is None, msg="the host never ended")
}

///|
async test "a client the endpoint could never serve is refused before a host starts" {
  with_endpoint(served => {
    for
      asked in (
        [
          { "moonlight:profile": "9.0" },
          {
            "moonlight:target": { "platform": "ios", "deviceFamily": "iphone" },
          },
        ] : Array[Json]) {
      let refused = try
        served.provider.new_session({ "capabilities": { "alwaysMatch": asked } })
      catch {
        @webdriver.WireError(SessionNotCreated, _, _) => true
        e => fail("not a refusal: \{e}")
      } noraise {
        _ => false
      }
      assert_true(refused, msg=asked.stringify())
    }
    assert_eq(served.log(), [])
  })
}

///|
async test "a host starts with the first session, whoever asks meanwhile waiting for it, and ends once none has needed it for the grace" {
  with_endpoint(served => {
    let { provider, .. } = served
    provider.rest()
    assert_eq(served.log(), [])

    let ids = @async.all([() => served.open(), () => served.open()])
    assert_eq(served.log(), ["start"])
    assert_eq(provider.app.map(a => a.project), Some("P"))

    // One of the two sessions is left: the host stays, whatever the grace.
    provider.end(ids[0])
    served.stays(grace=0L)

    // None is left: it stays for the grace, then ends.
    provider.end(ids[1])
    served.stays(grace=60_000L)
    served.ends(grace=0L)
    assert_eq(served.log(), ["start", "end"])

    // The next session starts it again, on the same build.
    served.open() |> ignore
    assert_eq(served.log(), ["start", "end", "start"])
    assert_eq(provider.revision.count, 1)
  })
}

///|
async test "New Session answers why its host does not start, and starts another in place of one that has ended" {
  with_endpoint(served => {
    let held = "every identifier is held (dev.tidexcode.host by tide-host pid 7)"
    @fs.write_text("\{served.dir}/refusal", held)
    let refused = served.open() catch {
      @webdriver.WireError(SessionNotCreated, why, _) => why
      e => fail("not a refusal: \{e}")
    }
    assert_true(refused.contains(held), msg=refused)
    assert_true(served.provider.unused())
    @fs.remove("\{served.dir}/refusal")

    let id = served.open()
    let pid = @fs.read_text("\{served.dir}/pid").trim().to_owned()
    @process.run("kill", ["-9", pid]) |> ignore
    // Its session's commands say so; none waits for a reply.
    let said = @async.with_timeout(5000, () => {
      try served.provider.host().ask(Controls, session=id) catch {
        e => host_failure(e)
      } noraise {
        _ => "answered"
      }
    })
    assert_true(said != "answered")
    served.open() |> ignore
    assert_eq(served.log(), ["start", "start"])
  })
}
