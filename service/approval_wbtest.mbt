///|
async test "approval recomputes the revision the host stamps on fixtures/revision" {
  let root = if @fs.exists("fixtures/revision") {
    "fixtures/revision"
  } else {
    "../fixtures/revision"
  }
  let expected = @fs.read_text("\{root}/revision.txt").trim().to_owned()
  assert_eq(source_revision(root), expected)
}

///|
async test "a catalog's edited value is another revision, a hidden file none" {
  @scratch.with_dir("revision", async fn(dir) {
    let write = async fn(path : String, text : String) {
      @fs.write_text("\{dir}/\{path}", text, create_mode=CreateOrTruncate)
    }
    @fs.mkdir("\{dir}/Sources")
    write("Package.swift", "")
    write("Sources/Localizable.xcstrings", "Bản nhạc")
    let before = source_revision(dir)
    write("Sources/Localizable.xcstrings", "Các bản nhạc")
    let after = source_revision(dir)
    assert_true(after != before)
    write("Sources/.DS_Store", "Finder's")
    @fs.mkdir("\{dir}/Sources/.editor")
    write("Sources/.editor/Saved.swift", "let saved = 1")
    assert_eq(source_revision(dir), after)
  })
}

///|
async test "a platform picks its host as the host's own variants do: fixtures/platforms.json" {
  let path = if @fs.exists("fixtures/platforms.json") {
    "fixtures/platforms.json"
  } else {
    "../fixtures/platforms.json"
  }
  guard @json.parse(@fs.read_text(path)) is Object(o) &&
    o.get("devices") is Some(Array(rows)) else {
    fail("\{path} holds no devices")
  }
  let seen = []
  for row in rows {
    guard row is Object(r) &&
      r.get("device") is Some(String(device)) &&
      r.get("target") is Some(String(target)) &&
      r.get("host") is Some(String(host)) &&
      @design.Platform::of_device(device) is Some(platform) else {
      fail("\{row.stringify()} is no device of a platform")
    }
    assert_eq(platform.name(), target)
    assert_eq(platform.host().name(), host)
    seen.push(device)
  }
  assert_eq(seen, @design.Platform::all().map(p => p.devices()).flatten())
}
