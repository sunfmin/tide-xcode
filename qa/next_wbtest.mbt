///|
/// A run of scripts/qa-trial-next.sh against a stand-in tide-xcode that
/// answers `version` to `--version`, a record holding a trial of each of
/// `trialed`, and a stand-in factorium whose tracker holds issues titled
/// `titles` (closed) and `open` (open); with `refuse`, its first `issue add`
/// is refused with that message as `maybe_duplicate`; with `down`, it
/// refuses every command. With `cut`, it runs as the cut's step runs it,
/// `--cut <cut>`. The repository it reads holds `releases`, oldest first: each
/// a version and the paths it changed, tagged, but the version of `cut`, whose
/// tag the cut has pushed to origin alone; with none, no repository answers.
/// Its stderr holds `says`. Answers its exit code, its stdout parsed, and the
/// arguments of each `issue add`, one line each, a blank line after each
/// call.
async fn next(
  version : String,
  trialed : Array[String],
  titles~ : Array[String] = [],
  open~ : Array[String] = [],
  refuse? : String,
  cut? : String,
  down~ : Bool = false,
  releases~ : Array[(String, Array[String])] = [],
  says~ : String = "",
) -> (Int32, Json, String) {
  @scratch.with_dir("qa", async fn(dir) {
    let tool = "\{dir}/tide-xcode"
    @fs.write_text(tool, "#!/bin/sh\necho 'tide-xcode \{version}'\n")
    let record = "\{dir}/trials.jsonl"
    @fs.write_text(
      record,
      trialed
      .map(v => "{\"version\": \"\{v}\", \"app\": \"a\", \"total_s\": 1}\n")
      .join(""),
    )
    @fs.write_text(
      "\{dir}/issues.json",
      Json::array(
        titles.map(t => {
          "number": 1,
          "title": Json::string(t),
          "status": "closed",
        }) +
        open.map(t => {
          "number": 2,
          "title": Json::string(t),
          "status": "ready",
        }),
      ).stringify(),
    )
    match refuse {
      Some(message) =>
        @fs.write_text(
          "\{dir}/refusal.json",
          (
            {
              "error": {
                "code": "maybe_duplicate",
                "message": Json::string(message),
              },
            } : Json).stringify(),
        )
      None => ()
    }
    @fs.write_text("\{dir}/added", "")
    let factorium = "\{dir}/factorium"
    @fs.write_text(
      factorium,
      (
        #|#!/bin/sh
        #|dir=$(dirname "$0")
        #|[ ! -f "$dir/down" ] || { echo 'database is locked'; exit 1; }
        #|case "$1 $2" in
        #|"issue list") cat "$dir/issues.json" ;;
        #|"issue add")
        #|    printf '%s\n' "$@" "" >>"$dir/added"
        #|    if [ -f "$dir/refusal.json" ]; then
        #|        mv "$dir/refusal.json" "$dir/refused"
        #|        cat "$dir/refused"
        #|        exit 1
        #|    fi
        #|    echo '{"number": 106}' ;;
        #|*) exit 2 ;;
        #|esac
      ),
    )
    if down {
      @fs.write_text("\{dir}/down", "")
    }
    @fs.mkdir("\{dir}/repo", permission=0o755)
    let _ = @process.run("chmod", ["+x", tool, factorium])
    for release in releases {
      let (v, paths) = release
      let tag = if cut == Some("v\{v}") { "" } else { "v\{v}" }
      let made = @process.run(
        "sh",
        [
          "-c",
          (
            #|set -eu
            #|cd "$1"; tag=$2; shift 2
            #|[ -d .git ] || git init --quiet
            #|for path; do
            #|    mkdir -p "$(dirname "$path")"
            #|    echo changed >>"$path"
            #|done
            #|git add --force -- "$@"
            #|git -c user.name=qa -c user.email=qa@localhost commit --quiet -m release
            #|[ -z "$tag" ] || git tag "$tag"
          ),
          "sh",
          "\{dir}/repo",
          tag,
          ..paths,
        ],
        extra_env={ "GIT_CONFIG_GLOBAL": "/dev/null" },
        stdin=Empty,
        stdout=Collect,
        stderr=Collect,
        accepted_exit_code=_ => true,
      )
      assert_eq(made.exit_code, 0, msg=made.stderr_text())
    }
    let args = match cut {
      Some(v) => ["scripts/qa-trial-next.sh", "--cut", v, record]
      None => ["scripts/qa-trial-next.sh", record]
    }
    let ran = @process.run(
      "sh",
      args,
      extra_env={
        "TIDE_XCODE": tool,
        "FACTORIUM": factorium,
        "GIT_DIR": "\{dir}/repo/.git",
      },
      stdin=Empty,
      stdout=Collect,
      stderr=Collect,
      accepted_exit_code=_ => true,
    )
    let out = ran.stdout_text()
    assert_true(ran.stderr_text().contains(says), msg=ran.stderr_text())
    let json = @json.parse(out) catch {
      _ => fail("not JSON, exit \{ran.exit_code}: \{out} \{ran.stderr_text()}")
    }
    let added = @fs.read_text("\{dir}/added")
    (ran.exit_code, json, added)
  })
}

///|
let none : Json = { "by": "tide-xcode qa-trial", "tasks": [] }

///|
async test "a released version newer than the last trial's is filed as its own issue, QA trial of it" {
  let (code, json, added) = next("0.1.17", ["0.1.5", "0.1.16", "0.1.9"])
  assert_eq((code, json), (0, none))
  let args = added.split("\n").map(s => s.to_owned()).to_array()
  assert_eq(args[0:3].to_owned(), ["issue", "add", "tide-xcode"])
  assert_eq(args[3], "QA trial of v0.1.17")
  assert_eq(args[4], "--body-file")
  assert_eq(args[6:9].to_owned(), ["--goal", "11", "--ahead"])
  assert_eq(added.split("\n\n").to_array().length(), 2) // one call
}

///|
async test "a version with an issue on the tracker, open or closed, files nothing" {
  let (code, json, added) = next("0.1.18", ["0.1.13"], titles=[
    "Mutants of a..b", "QA trial of v0.1.18",
  ])
  assert_eq((code, json, added), (0, none, ""))
}

///|
async test "an open trial of any version files nothing, so trials do not pile up" {
  for cut in [None, Some("v0.1.19")] {
    let (code, json, added) = next(
      "0.1.18",
      ["0.1.13"],
      open=["QA trial of v0.1.15"],
      cut?,
    )
    assert_eq((code, json, added), (0, none, ""))
  }
}

///|
async test "an open issue only titled like a trial does not stop the filing" {
  let (_, _, added) = next("0.1.18", ["0.1.13"], open=[
    "QA trial of each version is Task 32 of 32",
  ])
  assert_true(added.contains("QA trial of v0.1.18"))
}

///|
async test "the cut files its own version, newer than the one installed yet" {
  let (code, json, added) = next("0.1.26", ["0.1.22"], cut="v0.1.27")
  assert_eq((code, json), (0, none))
  assert_true(added.contains("QA trial of v0.1.27"), msg=added)
}

///|
async test "the cut is not turned red by a tracker that refuses" {
  let (code, json, added) = next("0.1.26", ["0.1.22"], cut="v0.1.27", down=true)
  assert_eq((code, json, added), (0, none, ""))
}

///|
async test "the tasks line is red on a tracker that refuses" {
  let (code, _, _) = next("0.1.26", ["0.1.22"], down=true) catch {
    _ => (1, none, "")
  }
  assert_true(code != 0)
}

///|
async test "an issue of another version does not stop the filing" {
  let (_, _, added) = next("0.1.18", ["0.1.13"], titles=["QA trial of v0.1.17"])
  assert_true(added.contains("QA trial of v0.1.18"))
}

///|
async test "maybe_duplicate is answered naming each listed issue distinct" {
  // factorium's maybe_duplicate message, as its duplicates.rs words it.
  let message = [
    "tide-xcode has open issues other workers filed in the last `duplicate_window`; one may be what you file. Answer each:",
    "- tide-xcode#98 \"A review request\", filed 2026-12-14 from tide-xcode#97:",
    "    Based on tide-xcode", "- tide-xcode#101 \"Warnings\", filed 2026-12-14 from tide-xcode#96:",
    "    Based on tide-xcode", "Either comment on it instead (`issue comment`); or file anyway naming each listed issue distinct, with why: `--distinct-from \"N: why\"`, once for each.",
  ].join("\n")
  let (code, json, added) = next("0.1.18", ["0.1.13"], refuse=message)
  assert_eq((code, json), (0, none))
  let calls = added.split("\n\n").to_array()
  assert_eq(calls.length(), 3) // two calls
  assert_false(calls[0].contains("--distinct-from"))
  assert_true(
    calls[1].contains("--distinct-from\n98: not a QA trial of v0.1.18"),
    msg=calls[1].to_owned(),
  )
  assert_true(
    calls[1].contains("--distinct-from\n101: not a QA trial of v0.1.18"),
  )
}

///|
async test "a version trialed already, or older, files nothing" {
  for case in [("0.1.16", ["0.1.16"]), ("0.1.10", ["0.1.9", "0.1.16"])] {
    let (code, json, added) = next(case.0, case.1)
    assert_eq((code, json, added), (0, none, ""))
  }
}

///|
async test "versions compare by number, not as text" {
  let (_, _, added) = next("0.1.10", ["0.1.9"])
  assert_true(added.contains("QA trial of v0.1.10"))
}

///|
async test "an empty record trials the installed version" {
  let (_, _, added) = next("0.2.0", [])
  assert_true(added.contains("QA trial of v0.2.0"))
}

///|
async test "a build that is no release files nothing" {
  let (code, json, added) = next("0.1.17+3.gabc1234", ["0.1.16"])
  assert_eq((code, json, added), (0, none, ""))
}

///|
async test "no tide-xcode installed is red, not silence" {
  let ran = @process.run(
    "sh",
    ["scripts/qa-trial-next.sh", "docs/qa/trials.jsonl"],
    extra_env={ "TIDE_XCODE": "/nonexistent/tide-xcode" },
    stdin=Empty,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  assert_true(ran.exit_code != 0)
}

///|
/// Releases as they were cut: 0.1.152 and 0.1.205 changed nothing that ships.
let cut_releases : Array[(String, Array[String])] = [
  ("0.1.151", ["review/rules.mbt"]),
  (
    "0.1.152",
    [".slimfit/baseline.json", ".slimfit/mutants/48ff1f3358021dc6.json"],
  ),
  (
    "0.1.153",
    ["cmd/main/main.mbt", "cmd/main/review_wbtest.mbt", "docs/qa/trials.jsonl"],
  ),
  ("0.1.204", ["project/strings.mbt"]),
  (
    "0.1.205",
    [
      ".slimfit/baseline.json", "project/strings_test.mbt", "review/review_test.mbt",
      "runtime/Tests/TideHostTests/EvidenceTests.swift",
    ],
  ),
]

///|
async test "a release that ships nothing new since the last trial files nothing, and says so" {
  for case in [("0.1.151", "0.1.152"), ("0.1.204", "0.1.205")] {
    let (trialed, version) = case
    let end = cut_releases.search_by(r => r.0 == version).unwrap() + 1
    for cut in [None, Some("v\{version}")] {
      let (code, json, added) = next(
        version,
        [trialed],
        cut?,
        releases=cut_releases[:end].to_owned(),
        says="v\{version} ships nothing new since v\{trialed}",
      )
      assert_eq((code, json, added), (0, none, ""))
    }
  }
}

///|
async test "a release is compared with the last one trialed, not with the tag before" {
  // 0.1.205 changed tests alone; 0.1.153 and 0.1.204, untrialed, shipped.
  let (_, _, added) = next("0.1.205", ["0.1.152"], releases=cut_releases)
  assert_true(added.contains("QA trial of v0.1.205"))
  let (_, _, added) = next(
    "0.1.153",
    ["0.1.151"],
    releases=cut_releases[:3].to_owned(),
  )
  assert_true(added.contains("QA trial of v0.1.153"))
}

///|
async test "help, a template, the runtime and a path nobody listed each file a trial" {
  for
    path in [
      "help/help.mbt", "templates/app/project.yml", "runtime/Sources/TideHost/Host.swift",
      "novel/thing", "scripts/novel.sh",
    ] {
    let (_, _, added) = next("0.1.2", ["0.1.1"], cut="v0.1.2", releases=[
      ("0.1.1", ["docs/a.md"]),
      ("0.1.2", ["docs/a.md", path]),
    ])
    assert_true(added.contains("QA trial of v0.1.2"), msg=path)
  }
}

///|
async test "every file the build takes ships" {
  let ran = @process.run(
    "sh",
    [
      "-c",
      (
        #|set -eu
        #|ships=$(scripts/shipped.sh "$(git hash-object -t tree /dev/null)" HEAD)
        #|takes=$(moon build --target native --release --dry-run cmd/main |
        #|    tr -s " '" '\n\n' | sed -n 's|^\./||p' | sort -u)
        #|# The trees and scripts the pre-builds read, which moon names bare.
        #|takes="$takes $(echo scripts/version.sh scripts/catalog.sh scripts/templates.sh scripts/moon-path)"
        #|takes="$takes $(git ls-files templates/app runtime/Package.swift runtime/Sources)"
        #|n=0
        #|for path in $(git ls-files -- $takes); do
        #|    n=$((n + 1))
        #|    printf '%s\n' "$ships" | grep -qxF "$path" || echo "$path is built, and left out"
        #|done
        #|[ "$n" -gt 100 ] || echo "only $n files read of the build"
      ),
    ],
    stdin=Empty,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  assert_eq((ran.exit_code, ran.stdout_text()), (0, ""), msg=ran.stderr_text())
}
