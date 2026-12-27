///|
async test "keeping captures reads each image relative to evidence.json, not to the cwd" {
  @scratch.with_dir("bench-keep", async fn(root) {
    let out = "\{root}/app/.build/tide/evidence"
    let file : Json = {
      "kind": "tide-xcode.evidence",
      "version": 1,
      "revision": "r1",
      "captures": [
        {
          "screen": "list",
          "state": "list-loaded",
          "variant": {
            "platform": "iOS",
            "size": "iphone-6.3",
            "appearance": "light",
            "locale": "en",
            "text_size": "large",
          },
          "host": "iOS",
          "digest": "sha256:ab12",
          "image": "iOS/list/iphone-6.3-light-en-large.png",
          "elements": [],
        },
      ],
    }
    put("\{out}/evidence.json", file.stringify())
    put("\{out}/iOS/list/iphone-6.3-light-en-large.png", "png")
    let kept = "\{root}/kept"
    // No capture kept before: nothing to compare, so no fixtures are run.
    let changed = pixels("\{out}/evidence.json", kept, "\{root}/fixtures")
    assert_eq(changed.length(), 0)
    assert_eq(@fs.read_text("\{kept}/0.png"), "png")
    guard json_at("\{kept}/index.json") is Object(index) else {
      fail("no index")
    }
    assert_eq(index.length(), 1)
    @fs.remove(root, recursive=true)
  })
}

///|
async test "a malformed plan is an error even when the formatter prints nothing" {
  let bad : Json = { "kind": "bench-slower", "files": ["bench/bad,name"] }
  let text = benchmark_plan({ "tasks": [bad] }) catch { _ => return }
  fail("accepted a malformed plan: \{text}")
}

///|
async test "a plan prints each regression once, with distinct names even for two slower steps" {
  let task = fn(summary : String) -> Json {
    {
      "kind": "bench-slower",
      "files": ["bench/pantry"],
      "summary": Json::string(summary),
      "steps": "Read bench/README.md and fix this regression.",
      "accept": "the step takes under 10 s.",
    }
  }
  assert_eq(benchmark_plan({ "tasks": [] }), "")
  let text = benchmark_plan({
    "tasks": [task("check"), task("evidence\n=== diagnostic")],
  })
  assert_eq(
    text,
    [
      "=== bench-slower-1", "files: bench/pantry", "kind: bench-slower", "", "check",
      "", "Read bench/README.md and fix this regression.", "", "Done when the step takes under 10 s.",
      "", "=== bench-slower-2", "files: bench/pantry", "kind: bench-slower", "",
      "evidence", "> === diagnostic", "", "Read bench/README.md and fix this regression.",
      "", "Done when the step takes under 10 s.", "",
    ].join("\n"),
  )
}
