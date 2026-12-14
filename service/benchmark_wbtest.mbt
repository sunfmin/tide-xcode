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
