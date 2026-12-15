///|
/// A world of its own for `live`: a project for iPad and Mac, its registry,
/// and stand-ins for the programs `live` runs.
struct LiveWorld {
  exe : String
  root : String
  project : String
  env : Map[String, String]
}

///|
/// The stand-in `tide-host`: what `tide-host build` answers on the platform it
/// is started for. As the real one, the iOS host refuses without its signing
/// credentials. A host asked to run leaves the file `ran` beside it.
let live_host : String =
  #|#!/bin/sh
  #|[ "$1" = build ] || { : >"$(dirname "$0")/ran"; exit 1; }
  #|echo "$*" >>"$(dirname "$0")/built"
  #|shown='"catalogs":[{"abi":2,"prototype":"LivePad","screens":[],"variants":[],"scenarios":[]}],'
  #|runtime='"system":"macOS 27.2","model":"Mac","iOSAppOnMac":false,"idiom":"mac"'
  #|case "$*" in *'--platform iOS'*)
  #|  [ "${APPLE_DEV_P12_B64:-}" = from-optokens ] || { echo 'error: APPLE_DEV_P12_B64 is not set'; exit 1; }
  #|  shown=
  #|  runtime='"system":"iPadOS 27.2","model":"iPad","iOSAppOnMac":true,"idiom":"pad"';;
  #|esac
  #|echo "{\"ms\":0,$shown\"runtime\":{\"pid\":1,$runtime,\"screenScale\":2,\"screenWidth\":1,\"screenHeight\":1,\"textScales\":false}}"

///|
/// Runs `f` in a world of its own.
async fn live_world(f : async (LiveWorld) -> Unit) -> Unit {
  let exe = binary()
  @scratch.with_dir("live", async fn(scratch) {
    let root = @fs.realpath(scratch)
    let project = "\{root}/LivePad"
    let (code, out) = tide(exe, [
      "new", project, "--name", "LivePad", "--bundle-id", "com.example.livepad",
      "--platforms", "ipados,macos",
    ])
    guard code == 0 else { fail("new exited \{code}: \{out.stringify()}") }
    let world = {
      exe,
      root,
      project,
      env: {
        "PATH": "\{root}/bin:/usr/bin:/bin",
        "XDG_STATE_HOME": "\{root}/state",
        "TIDE_XCODE_TIDE_HOST": "\{root}/bin/tide-host",
        "APPLE_DEV_P12_B64": "",
      },
    }
    @fs.mkdir("\{root}/bin")
    world.program("tide-host", live_host)
    world.program(
      "optokens", "#!/bin/sh\n[ \"$*\" = 'env apple-dev-signing' ] && echo \"export APPLE_DEV_P12_B64='from-optokens'\"\n",
    )
    f(world)
  })
}

///|
/// Writes the program `name` first on the world's PATH.
async fn LiveWorld::program(
  self : LiveWorld,
  name : String,
  text : String,
) -> Unit {
  let path = "\{self.root}/bin/\{name}"
  @fs.write_text(path, text, create_mode=CreateOrTruncate)
  @fs.chmod(path, 0o755)
}

///|
/// The names of the files in the world's registry.
async fn LiveWorld::registered(self : LiveWorld) -> Array[String] {
  let dir = "\{self.root}/state/moonlight-protocol/providers"
  if @fs.exists(dir) {
    @fs.readdir(dir, include_hidden=true, sort=true)
  } else {
    []
  }
}

///|
/// Starts `tide-xcode live` on the project in `group`, its stdin held open:
/// the process, and the line it says where it serves with.
async fn LiveWorld::start(
  self : LiveWorld,
  group : @async.TaskGroup,
) -> (@process.Process, Json) {
  let live = @process.spawn(
    group,
    self.exe,
    ["live", self.project],
    extra_env=self.env,
    stdin=FeedFromParent,
    stdout=Collect,
    stderr=Discard,
  )
  guard live.stdout.text.read_line() is Some(line) else {
    fail("live said nothing, exit \{live.wait()}")
  }
  (live, @json.parse(line))
}

///|
/// Each platform's field `key` in what `live` said.
fn each(said : Json, key : String) -> Array[Json] {
  guard field(said, "platforms") is Array(platforms) else { return [] }
  platforms.map(p => field(p, key))
}

///|
async test "live starts a project's hosts, each registered and the iOS one signed unasked; a second live reuses both and exits 0; stopped, the first ends its own" {
  guard !mutated() else { return }
  live_world(world => {
    @async.with_task_group(group => {
      let (live, said) = world.start(group)
      assert_eq(field(said, "live"), Json::string(world.project))
      assert_eq(each(said, "platform"), ["ipados", "macos"])
      assert_eq(
        each(said, "status"),
        ["started", "started"],
        msg=said.stringify(),
      )
      let urls = each(said, "url")
      assert_true(urls[0] != urls[1])
      assert_eq(world.registered().length(), 2)
      // Each registered as of the pool for people (ADR 0034).
      for name in world.registered() {
        let file = "\{world.root}/state/moonlight-protocol/providers/\{name}"
        assert_eq(field(@json.parse(@fs.read_text(file)), "pool"), "live")
      }
      // What each host is built for, and will run as.
      let built = @fs.read_text("\{world.root}/bin/built")
      assert_true(
        built.contains("build --platform iOS --pool live "),
        msg=built,
      )
      // Registered, and no session: neither runs its host (ADR 0033).
      assert_false(@fs.exists("\{world.root}/bin/ran"))

      let (code, again) = tide(
        world.exe,
        ["live", world.project],
        env=world.env,
      )
      assert_eq(code, 0)
      assert_eq(each(again, "status"), ["reused", "reused"])
      assert_eq(each(again, "url"), urls)
      assert_eq(each(again, "pid"), each(said, "pid"))
      assert_eq(world.registered().length(), 2)

      live.stdin.close()
      guard live.stdout.text.read_line() is Some(last) else {
        fail("live ended with no answer")
      }
      assert_eq(@json.parse(last), { "stopped": Json::array(urls) })
      assert_eq(live.wait(), 0)
      assert_eq(world.registered(), [])
    })
  })
}

///|
async test "live replaces another version's endpoint, removes a dead one's file, and serves the Mac when the iOS host fails" {
  guard !mutated() else { return }
  live_world(world => {
    // An older tide-xcode's endpoint for the project's Mac host, and the
    // file of one whose process is gone.
    let registry = "\{world.root}/state/moonlight-protocol/providers"
    @fs.mkdir(registry, recursive=true)
    let older =
      #|const http = require('http'), fs = require('fs'), [, , dir, pkg] = process.argv
      #|const provider = 'tide-xcode/0.0.1'
      #|const status = JSON.stringify({ value: { 'moonlight:provider': provider, 'moonlight:profiles': ['1.4'] } })
      #|const server = http.createServer((_, res) => res.end(status)).listen(0, '127.0.0.1', () => {
      #|  const port = server.address().port, url = `http://127.0.0.1:${port}`
      #|  const runtimes = [{ platform: 'macos', deviceFamily: 'mac', environment: 'device', osVersion: '27.2' }]
      #|  const it = { url, pid: process.pid, profile: '1.4', provider, runtimes, package: pkg, started: '2026-12-15T08:00:00Z' }
      #|  const file = `${dir}/${process.pid}-${port}.json`
      #|  fs.writeFileSync(file, JSON.stringify(it))
      #|  process.on('SIGTERM', () => { fs.rmSync(file); process.exit(0) })
      #|  fs.writeFileSync(`${dir}/999999-1.json`, JSON.stringify({ ...it, pid: 999999, url: 'http://127.0.0.1:1' }))
      #|  console.log('up')
      #|})
      #|
    @fs.write_text("\{world.root}/older.js", older)
    // No credentials to be found: the iOS host refuses.
    world.program("optokens", "#!/bin/sh\nexit 1\n")
    @async.with_task_group(group => {
      let old = @process.spawn(
        group,
        "node",
        ["\{world.root}/older.js", registry, world.project],
        stdout=Collect,
      )
      assert_eq(old.stdout.text.read_line(), Some("up"))
      let before = world.registered()
      assert_eq(before.length(), 2)

      let (live, said) = world.start(group)
      assert_eq(
        each(said, "status"),
        ["failed", "started"],
        msg=said.stringify(),
      )
      assert_true(
        each(said, "why")[0].stringify().contains("APPLE_DEV_P12_B64"),
        msg=said.stringify(),
      )
      old.wait() |> ignore
      let now = world.registered()
      assert_eq(now.length(), 1)
      assert_false(before.contains(now[0]))

      // SIGTERM ends live, and with it the endpoint it started.
      live.cancel()
      let _ = live.wait() catch { _ => 0 }
      assert_eq(world.registered(), [])
    })
  })
}

///|
async test "live --unbind has Moonlight unbind the app before it serves, and serves nothing when that fails" {
  guard !mutated() else { return }
  live_world(world => {
    let asked = "\{world.root}/asked"
    world.program(
      "moonlight",
      "#!/bin/sh\necho \"$*\" > '\{asked}'\necho 'no store'\nexit 3\n",
    )
    let (exit, out) = tide(
      world.exe,
      ["live", world.project, "--unbind"],
      env=world.env,
    )
    assert_eq((exit, code(out)), (26, "unbind_failed"))
    assert_eq(@fs.read_text(asked), "unbind LivePad\n")
    assert_true(out.stringify().contains("no store"), msg=out.stringify())
    assert_eq(world.registered(), [])
  })
}
