///|
/// A run of scripts/qa-trial-next.sh against a stand-in tide-xcode that
/// answers `version` to `--version`, a record holding a trial of each of
/// `trialed`, and a stand-in gh listing the issues titled `titles` (closed)
/// and `open` (open). With `down`, the query fails. With `cut`, the release
/// is at HEAD and has no local tag. The repository holds `releases`, oldest
/// first, each a version and the paths it changed. Its stderr holds `says`.
/// Answers the exit code, the tasks as JSON and their Ringmaster plan.
async fn next(
  version : String,
  trialed : Array[String],
  titles~ : Array[String] = [],
  open~ : Array[String] = [],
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
        titles.map(t => { "title": Json::string(t), "state": "CLOSED" }) +
        open.map(t => { "title": Json::string(t), "state": "OPEN" }),
      ).stringify(),
    )
    let gh = "\{dir}/gh"
    @fs.write_text(
      gh,
      (
        #|#!/bin/sh
        #|dir=$(dirname "$0")
        #|[ "$1 $2" = "issue list" ] || exit 2
        #|case "$*" in *"--state all"*'"QA trial of" in:title'*"--json title,state"*) ;; *) exit 2 ;; esac
        #|[ ! -f "$dir/down" ] || { echo 'unavailable' >&2; exit 1; }
        #|cat "$dir/issues.json"
      ),
    )
    if down {
      @fs.write_text("\{dir}/down", "")
    }
    @fs.mkdir("\{dir}/repo", permission=0o755)
    let _ = @process.run("chmod", ["+x", tool, gh])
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
    let run = async fn(args : Array[String]) {
      @process.run(
        "sh",
        args,
        extra_env={
          "TIDE_XCODE": tool,
          "PATH": "\{dir}:\{@env.get_env_var("PATH").unwrap_or("")}",
          "GIT_DIR": "\{dir}/repo/.git",
        },
        stdin=Empty,
        stdout=Collect,
        stderr=Collect,
        accepted_exit_code=_ => true,
      )
    }
    let ran = run(args)
    let plan = run(["scripts/qa-trial-next.sh", "--plan", ..args[1:]])
    assert_eq(plan.exit_code, ran.exit_code, msg=plan.stderr_text())
    assert_true(plan.stderr_text().contains(says), msg=plan.stderr_text())
    let json = if ran.exit_code == 0 {
      @json.parse(ran.stdout_text())
    } else {
      assert_eq(ran.stdout_text(), "")
      Json::null()
    }
    (ran.exit_code, json, plan.stdout_text())
  })
}

///|
let none : Json = { "by": "tide-xcode qa-trial", "tasks": [] }

///|
async test "a newer release yields one standalone QA trial in both formats" {
  let (code, json, plan) = next("0.1.17", ["0.1.5", "0.1.16", "0.1.9"])
  assert_eq(code, 0)
  guard json
    is {
      "by": "tide-xcode qa-trial",
      "tasks": [
        {
          "summary": String(title),
          "steps": String(steps),
          "accept": String(accept),
          ..
        },
      ],
      ..
    } else {
    fail(json.stringify())
  }
  assert_eq(title, "QA trial of v0.1.17")
  assert_true(steps.contains("docs/qa/trial.md"))
  assert_true(steps.contains("docs/qa/log.md"))
  assert_true(accept.contains("scripts/qa-copied.sh"))
  assert_true(accept.contains("Moonlight"))
  assert_true(accept.contains("GitHub"))
  assert_eq(
    plan,
    "=== qa-trial-1\nfiles: docs/qa/v0.1.17.md, docs/qa/trials.jsonl\nkind: qa-trial\n\n\{title}\n\n\{steps}\n\nDone when \{accept}\n",
  )
}

///|
async test "a closed GitHub issue for this trial yields no task" {
  let (code, json, plan) = next("0.1.18", ["0.1.13"], titles=[
    "Mutants of a..b", "QA trial of v0.1.18",
  ])
  assert_eq((code, json, plan), (0, none, ""))
}

///|
async test "an open trial of any version yields no task, so trials do not pile up" {
  for cut in [None, Some("v0.1.19")] {
    let (code, json, plan) = next(
      "0.1.18",
      ["0.1.13"],
      open=["QA trial of v0.1.15"],
      cut?,
    )
    assert_eq((code, json, plan), (0, none, ""))
  }
}

///|
async test "an open issue only titled like a trial leaves the trial in the plan" {
  let (_, _, plan) = next("0.1.18", ["0.1.13"], open=[
    "QA trial of each version is Task 32 of 32",
  ])
  assert_true(plan.contains("QA trial of v0.1.18"))
}

///|
async test "an explicit release can be newer than the one installed" {
  let (code, _, plan) = next("0.1.26", ["0.1.22"], cut="v0.1.27")
  assert_eq(code, 0)
  assert_true(plan.contains("QA trial of v0.1.27"), msg=plan)
}

///|
async test "a failed GitHub lookup never produces a plan, even for an explicit release" {
  for cut in [None, Some("v0.1.27")] {
    let (code, _, plan) = next("0.1.26", ["0.1.22"], cut?, down=true)
    assert_true(code != 0)
    assert_eq(plan, "")
  }
}

///|
async test "an issue of another version leaves the trial in the plan" {
  let (_, _, plan) = next("0.1.18", ["0.1.13"], titles=["QA trial of v0.1.17"])
  assert_true(plan.contains("QA trial of v0.1.18"))
}

///|
async test "an open GitHub issue for this trial yields no task" {
  let result = next("0.1.18", ["0.1.13"], open=["QA trial of v0.1.18"])
  assert_eq(result, (0, none, ""))
}

///|
async test "a version trialed already, or older, yields no task" {
  for case in [("0.1.16", ["0.1.16"]), ("0.1.10", ["0.1.9", "0.1.16"])] {
    let (code, json, plan) = next(case.0, case.1)
    assert_eq((code, json, plan), (0, none, ""))
  }
}

///|
async test "versions compare by number, not as text" {
  let (_, _, plan) = next("0.1.10", ["0.1.9"])
  assert_true(plan.contains("QA trial of v0.1.10"))
}

///|
async test "an empty record trials the installed version" {
  let (_, _, plan) = next("0.2.0", [])
  assert_true(plan.contains("QA trial of v0.2.0"))
}

///|
async test "a build that is no release yields no task" {
  let (code, json, plan) = next("0.1.17+3.gabc1234", ["0.1.16"])
  assert_eq((code, json, plan), (0, none, ""))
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
async test "a release that ships nothing new since the last trial yields no task, and says so" {
  for case in [("0.1.151", "0.1.152"), ("0.1.204", "0.1.205")] {
    let (trialed, version) = case
    let end = cut_releases.search_by(r => r.0 == version).unwrap() + 1
    for cut in [None, Some("v\{version}")] {
      let (code, json, plan) = next(
        version,
        [trialed],
        cut?,
        releases=cut_releases[:end].to_owned(),
        says="v\{version} ships nothing new since v\{trialed}",
      )
      assert_eq((code, json, plan), (0, none, ""))
    }
  }
}

///|
async test "a release is compared with the last one trialed, not with the tag before" {
  // 0.1.205 changed tests alone; 0.1.153 and 0.1.204, untrialed, shipped.
  let (_, _, plan) = next("0.1.205", ["0.1.152"], releases=cut_releases)
  assert_true(plan.contains("QA trial of v0.1.205"))
  let (_, _, plan) = next(
    "0.1.153",
    ["0.1.151"],
    releases=cut_releases[:3].to_owned(),
  )
  assert_true(plan.contains("QA trial of v0.1.153"))
}

///|
async test "changes to task reporting alone ship nothing to trial" {
  let (code, json, plan) = next("0.1.2", ["0.1.1"], releases=[
    ("0.1.1", ["docs/a.md"]),
    ("0.1.2", ["scripts/plan.jq", "scripts/simulator-tests.sh"]),
  ])
  assert_eq((code, json, plan), (0, none, ""))
}

///|
async test "help, a template, the runtime and a path nobody listed each warrant a trial" {
  for
    path in [
      "help/help.mbt", "templates/app/project.yml", "runtime/Sources/TideHost/Host.swift",
      "novel/thing", "scripts/novel.sh",
    ] {
    let (_, _, plan) = next("0.1.2", ["0.1.1"], cut="v0.1.2", releases=[
      ("0.1.1", ["docs/a.md"]),
      ("0.1.2", ["docs/a.md", path]),
    ])
    assert_true(plan.contains("QA trial of v0.1.2"), msg=path)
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
