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
    @fs.symlink("\{root}/bin/tide-xcode", target=@fs.realpath(exe))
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
    assert_true(
      out.stringify().contains("keep reviews local"),
      msg=out.stringify(),
    )
    assert_eq(world.registered(), [])
  })
}

///|
/// The stand-in `launchctl`, which runs the one agent it loads as launchd
/// does: with the environment its definition names and none of the caller's,
/// but the host's stand-in. Its pid is in `agent`.
let launchctl : String =
  #|#!/bin/sh
  #|at=$(dirname "$0")
  #|said() { /usr/bin/plutil -extract "$1" raw -o - "$plist"; }
  #|case "$1" in
  #|print) [ -f "$at/agent" ] ;;
  #|bootout) kill "$(cat "$at/agent")"; rm "$at/agent" ;;
  #|bootstrap)
  #|  plist=$3
  #|  /usr/bin/env -i HOME="$HOME" TIDE_XCODE_TIDE_HOST="$TIDE_XCODE_TIDE_HOST" \
  #|    PATH="$(said EnvironmentVariables.PATH)" XDG_STATE_HOME="$(said EnvironmentVariables.XDG_STATE_HOME)" \
  #|    "$(said ProgramArguments.0)" service run </dev/null >/dev/null 2>&1 &
  #|  echo $! >"$at/agent" ;;
  #|esac

///|
/// Starts the service of the world's own list in `group`, by its installed
/// program, as its agent does.
async fn LiveWorld::service(
  self : LiveWorld,
  group : @async.TaskGroup,
) -> @process.Process {
  let before = field(field(self.list(), "service"), "pid")
  let service = @process.spawn(
    group,
    "\{self.root}/bin/tide-xcode",
    ["service", "run"],
    extra_env=self.env,
    stdin=Empty,
    stdout=Discard,
    stderr=ToFile("\{self.root}/service.log"),
    accepted_exit_code=_ => true,
  )
  self.until("the service to run", list => {
    field(field(list, "service"), "running") == Json::boolean(true) &&
    field(field(list, "service"), "pid") != before
  })
  |> ignore
  service
}

///|
/// What `live` answers with no project.
async fn LiveWorld::list(self : LiveWorld) -> Json {
  tide(self.exe, ["live"], env=self.env).1
}

///|
/// The list once `done` holds of it, within a minute.
async fn LiveWorld::until(
  self : LiveWorld,
  what : String,
  done : async (Json) -> Bool,
) -> Json {
  let mut last = Json::null()
  let found = @async.with_timeout_opt(60_000, () => {
    for ;; {
      last = self.list()
      if done(last) {
        break last
      }
      @async.sleep(100)
    }
  })
  guard found is Some(list) else {
    let log = "\{self.root}/service.log"
    let said = if @fs.exists(log) { @fs.read_text(log) } else { "" }
    fail("waited a minute for \{what}: \{last.stringify()}\n\{said}")
  }
  list
}

///|
/// The field `key` of each platform of the list's project `at`.
fn listed(list : Json, at : Int32, key : String) -> Array[Json] {
  guard field(list, "projects") is Array(projects) &&
    projects.get(at) is Some(project) else {
    return []
  }
  each(project, key)
}

///|
/// Ends the process `pid` with no chance to clean up.
async fn killed(pid : Json) -> Unit {
  @process.run("/bin/kill", ["-9", pid.stringify()]) |> ignore
}

///|
async test "the service brings a killed endpoint back, and after its own end every project; one taken off stays off, and one whose directory is gone waits for it" {
  guard !mutated() else { return }
  live_world(world => {
    let other = "\{world.root}/OtherMac"
    let (made, _) = tide(world.exe, [
      "new", other, "--name", "OtherMac", "--bundle-id", "com.example.othermac",
      "--platforms", "macos",
    ])
    assert_eq(made, 0)
    @async.with_task_group(group => {
      let service = world.service(group)
      let live = async fn(dir : String) {
        tide(world.exe, ["live", dir], env=world.env)
      }
      let (code, said) = live(world.project)
      assert_eq(code, 0, msg=said.stringify())
      assert_eq(field(said, "kept"), Json::boolean(true))
      assert_eq(each(said, "status"), ["started", "started"])
      assert_eq(each(live(other).1, "status"), ["started"])
      let (code, again) = live(world.project)
      assert_eq(code, 0)
      assert_eq(each(again, "status"), ["reused", "reused"])
      assert_eq(each(again, "pid"), each(said, "pid"))

      let first = each(said, "pid")
      killed(first[0])
      let list = world.until("the killed endpoint", list => {
        let pids = listed(list, 0, "pid")
        listed(list, 0, "status") == ["up", "up"] && pids[0] != first[0]
      })
      assert_eq(listed(list, 0, "pid")[1], first[1])

      killed(ToJson::to_json(service.pid))
      service.wait() |> ignore
      world.until("its endpoints to end with it", _ => {
        world.registered().is_empty()
      })
      |> ignore
      let service = world.service(group)
      let old = listed(list, 0, "pid") + listed(list, 1, "pid")
      world.until("both projects after the service's end", list => {
        let now = listed(list, 0, "pid") + listed(list, 1, "pid")
        now.length() == 3 && now.iter().all(pid => !old.contains(pid))
      })
      |> ignore

      let (code, off) = tide(
        world.exe,
        ["live", world.project, "--off"],
        env=world.env,
      )
      assert_eq(code, 0)
      assert_eq(field(off, "changed"), Json::boolean(true))
      assert_eq(
        field(off, "undo"),
        Json::array(["tide-xcode live \{world.project}"]),
      )
      assert_eq(world.registered().length(), 1)

      @fs.rename(other, "\{other}.away")
      let status = (list : Json) => {
        guard field(list, "projects") is Array([project]) else {
          return Json::null()
        }
        field(project, "status")
      }
      world.until("nothing to be served", list => {
        status(list) == "gone" && world.registered().is_empty()
      })
      |> ignore
      @fs.rename("\{other}.away", other)
      let back = world.until("the directory's return", list => {
        listed(list, 0, "status") == ["up"]
      })
      // Long enough for a project off the list to have come back.
      assert_eq(field(back, "projects") is Array([_]), true)
      assert_eq(world.registered().length(), 1)
      service.cancel()
      service.wait() |> ignore
      assert_eq(world.registered(), [])
    })
  })
}

///|
async test "once another version is installed the service becomes it, in the same process, and no endpoint is away meanwhile" {
  guard !mutated() else { return }
  live_world(world => {
    @async.with_task_group(group => {
      let service = world.service(group)
      let (code, said) = tide(world.exe, ["live", world.project], env=world.env)
      assert_eq(code, 0, msg=said.stringify())
      let first = each(said, "pid")
      // The next version: this one, saying it is another.
      let real = @fs.realpath(world.exe)
      let installed = "\{world.root}/bin/tide-xcode"
      let next =
        $|#!/bin/sh
        $|[ "$1" = --version ] && { echo "tide-xcode 9.9.9"; exit; }
        $|echo "$*" >>"\{world.root}/became"
        $|exec "\{real}" "$@"
        $|
      world.program("next", next)
      @fs.rename("\{world.root}/bin/next", installed, replace=true)
      let list = world.until("every endpoint replaced", list => {
        assert_eq(listed(list, 0, "status"), ["up", "up"], msg=list.stringify())
        let pids = listed(list, 0, "pid")
        world.registered().length() == 2 &&
        pids.iter().all(pid => !first.contains(pid))
      })
      assert_eq(@fs.read_text("\{world.root}/became"), "service run\n")
      assert_eq(
        field(field(list, "service"), "pid"),
        ToJson::to_json(service.pid),
      )
      service.cancel()
      service.wait() |> ignore
      assert_eq(world.registered(), [])
    })
  })
}

///|
async test "a host that fails costs its own platforms, says why on the list, and is tried at once when live asks again" {
  guard !mutated() else { return }
  live_world(world => {
    let optokens = @fs.read_text("\{world.root}/bin/optokens")
    world.program("optokens", "#!/bin/sh\nexit 1\n")
    @async.with_task_group(group => {
      let service = world.service(group)
      let live = async fn() {
        tide(world.exe, ["live", world.project], env=world.env)
      }
      let (code, said) = live()
      assert_eq(code, 0)
      assert_eq(each(said, "status"), ["failed", "started"])
      let list = world.until("the reason", list => {
        listed(list, 0, "status") == ["down", "up"]
      })
      let why = listed(list, 0, "why")[0].stringify()
      assert_true(why.contains("APPLE_DEV_P12_B64"), msg=why)
      world.program("optokens", optokens)
      let (code, said) = live()
      assert_eq(code, 0)
      assert_eq(each(said, "status"), ["started", "reused"])
      service.cancel()
      service.wait() |> ignore
    })
  })
}

///|
async test "service install loads an agent that serves the iOS host with nothing of the caller's environment, once; remove ends it and keeps the list" {
  guard !mutated() else { return }
  live_world(world => {
    world.program("launchctl", launchctl)
    world.env["HOME"] = "\{world.root}/home"
    let service = async fn(verb : String) {
      let (code, said) = tide(
        "\{world.root}/bin/tide-xcode",
        ["service", verb],
        env=world.env,
      )
      assert_eq(code, 0, msg=said.stringify())
      said
    }
    let installed = service("install")
    assert_eq(field(installed, "changed"), Json::boolean(true))
    assert_eq(field(installed, "running"), Json::boolean(true))
    guard field(installed, "file") is String(file) else { fail("no file") }
    assert_true(file.has_prefix("\{world.root}/home/"), msg=file)
    let again = service("install")
    assert_eq(field(again, "changed"), Json::boolean(false))
    assert_eq(field(again, "pid"), field(installed, "pid"))
    assert_eq(
      field(service("show"), "definition"),
      Json::string(@fs.read_text(file)),
    )
    let (code, said) = tide(world.exe, ["live", world.project], env=world.env)
    assert_eq(code, 0)
    assert_eq(each(said, "status"), ["started", "started"])
    let removed = service("remove")
    assert_eq(
      field(removed, "undo"),
      Json::array(["tide-xcode service install"]),
    )
    assert_false(@fs.exists(file))
    world.until("the agent's end", list => {
      field(field(list, "service"), "running") == Json::boolean(false) &&
      listed(list, 0, "status") == ["down", "down"] &&
      world.registered().is_empty()
    })
    |> ignore
  })
}
