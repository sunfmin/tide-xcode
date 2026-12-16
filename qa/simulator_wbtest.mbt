///|
/// A run of scripts/on-simulator.sh on the shell line `command`, against a
/// stand-in xcrun whose `simctl` keeps each device's state in a file:
/// `booted` runs before it, the rest of three is shut down. `command` finds
/// it as `$XCRUN`, and claims a simulator under `$HOME`. Answers its exit code and the devices booted after.
async fn on_simulator(
  command : String,
  booted~ : Array[String] = [],
) -> (Int32, Array[String]) {
  @scratch.with_dir("simulator", async fn(dir) {
    let devices = ["tide-xcode iPhone", "tide-xcode iPad", "agent-xcode pool 1"]
    let udids = ["0000000A-0A", "0000000B-0B", "0000000C-0C"]
    for i, udid in udids {
      let state = if booted.contains(devices[i]) {
        "Booted"
      } else {
        "Shutdown"
      }
      @fs.write_text(
        "\{dir}/\{udid}",
        "    \{devices[i]} (\{udid}) (\{state}) \n",
      )
    }
    let xcrun = "\{dir}/xcrun"
    @fs.write_text(
      xcrun,
      (
        #|#!/bin/sh
        #|cd "$(dirname "$0")"
        #|case "$2" in
        #|list) echo "== Devices =="; cat 0* ;;
        #|boot) sed -i '' 's/(Shutdown)/(Booted)/' "$3" ;;
        #|shutdown) sed -i '' 's/(Booted)/(Shutdown)/' "$3" ;;
        #|*) exit 2 ;;
        #|esac
      ),
    )
    let _ = @process.run("chmod", ["+x", xcrun])
    let ran = @process.run(
      "sh",
      ["scripts/on-simulator.sh", "sh", "-c", command],
      extra_env={ "XCRUN": xcrun, "HOME": dir },
      stdin=Empty,
      stderr=Collect,
      accepted_exit_code=_ => true,
    )
    let after = []
    for i, udid in udids {
      if @fs.read_text("\{dir}/\{udid}").contains("(Booted)") {
        after.push(devices[i])
      }
    }
    (ran.exit_code, after)
  })
}

///|
let boots_all = "for d in 0000000A-0A 0000000B-0B 0000000C-0C; do \"$XCRUN\" simctl boot $d; done"

///|
async test "the kept simulators a command boots are shut down as it ends, green, red or by TERM, its exit code kept" {
  let pool = ["agent-xcode pool 1"]
  assert_eq(on_simulator(boots_all), (0, pool))
  assert_eq(on_simulator("\{boots_all}; exit 7"), (7, pool))
  // The heavy queue ends a run's whole process group.
  assert_eq(on_simulator("\{boots_all}; kill -TERM $PPID $$"), (143, pool))
}

///|
async test "a kept simulator booted before the command is another run's, and stays booted" {
  assert_eq(
    on_simulator(boots_all, booted=["tide-xcode iPad"]),
    (0, ["tide-xcode iPad", "agent-xcode pool 1"]),
  )
}

///|
async test "a kept simulator another run draws in stays booted, and one whose run has ended does not" {
  let claims = "$HOME/Library/Caches/tide-xcode/ios-host-owners"
  let claim = (udid, owner) => {
    "echo '{\"owner\":'\{owner}',\"app\":1}' > \{claims}/simulator.\{udid}.json"
  }
  // $PPID, the script, lives; no process has the pid 999999.
  let held = "mkdir -p \{claims}; \{claim("0000000A-0A", "$PPID")}; \{claim("0000000B-0B", "999999")}; \{boots_all}"
  assert_eq(
    on_simulator(held),
    (0, ["tide-xcode iPhone", "agent-xcode pool 1"]),
  )
}
