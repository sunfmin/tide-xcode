///|
/// Writes `text` at `path`, its directories made first.
async fn written(path : String, text : String) -> Unit {
  @fs.mkdir(
    path[:path.rev_find("/").unwrap()].to_owned(),
    recursive=true,
    allow_existing=true,
  )
  @fs.write_text(path, text, create_mode=CreateOrTruncate)
}

///|
async test "clean removes a project's build products alone, says how much, finds nothing the second time, and refuses while a process works there" {
  let exe = binary()
  @scratch.with_dir("clean", async fn(scratch) {
    let dir = todo(exe, scratch)
    let built = [
      ".build/out/Products/Debug/Todo.o", ".build/tide/DerivedData/Build/Todo.app/Todo",
      ".build/tide/scenes/evidence/out/a.pcm", ".build/tide/preflight/iOS/TodoApp.swiftmodule",
    ]
    let kept = [
      ".build/review-v2.json", ".build/evidence-v1/evidence.json", ".build/tide/notes.md",
      ".build/tide/evidence/iOS/list.png", ".build/tide/evidence.draft/evidence.json",
      ".build/tide/evidence.reviewed/evidence.json", ".build/tide/logs/1-swift.log",
      "Sources/TodoApp/Model.swift",
    ]
    for path in built {
      written("\{dir}/\{path}", "x".repeat(9000))
    }
    for path in kept {
      if !@fs.exists("\{dir}/\{path}") {
        written("\{dir}/\{path}", "mine")
      }
    }
    let all_there = async fn(paths : Array[String]) {
      for path in paths {
        assert_true(@fs.exists("\{dir}/\{path}"), msg=path)
      }
    }
    // One that started in the project, as a build does, then one that names
    // it, as an endpoint does.
    let workers : Array[(Array[String], StringView?)] = [
      (["-c", "exec sleep 60"], Some(dir)),
      (["-c", "sleep 60; :", "webdriver", "--package", dir], None),
    ]
    for worker in workers {
      @async.with_task_group(async fn(group) {
        group.spawn_bg(no_wait=true, () => {
          @process.run("sh", worker.0, cwd?=worker.1, accepted_exit_code=_ => {
            true
          })
          |> ignore
        })
        @async.sleep(500)
        let (code, out) = tide(exe, ["clean", dir])
        assert_eq((code, code_of(out)), (28, "busy"), msg=out.stringify())
        assert_true(out.stringify().contains("sleep 60"), msg=out.stringify())
      })
    }
    all_there(built)
    // A directory git tracks a file of is left whole.
    assert_true(git_in(dir, ["add", "-f", built[0]]).0)
    let (code, out) = tide(exe, ["clean", dir])
    assert_eq(code, 0, msg=out.stringify())
    assert_eq(field(out, "tracked"), [".build/out"])
    all_there([built[0]])
    assert_true(git_in(dir, ["rm", "-q", "--cached", built[0]]).0)
    let (code, last) = tide(exe, ["clean", dir])
    assert_eq(code, 0, msg=last.stringify())
    let mut bytes = 0.0
    let removed = []
    for answer in [last, out] {
      guard field(answer, "removed") is Array(them) &&
        field(answer, "bytes") is Number(sum, ..) else {
        fail("no removed or bytes: \{answer.stringify()}")
      }
      bytes += sum
      for r in them {
        removed.push(field(r, "path"))
      }
    }
    assert_eq(removed, [
      ".build/out", ".build/tide/DerivedData", ".build/tide/scenes", ".build/tide/preflight",
    ])
    assert_true(bytes >= 36000.0, msg=bytes.to_string())
    for path in removed {
      guard path is String(path) else { fail("no path") }
      assert_false(@fs.exists("\{dir}/\{path}"), msg=path)
    }
    all_there(kept)
    let (code, again) = tide(exe, ["clean", dir])
    assert_eq(code, 0)
    assert_eq(again, { "removed": [], "bytes": 0, "tracked": [] })
    let (code, out) = tide(exe, ["clean", scratch])
    assert_eq((code, code_of(out)), (13, "not_a_project"))
  })
}
