///|
async test "runtime.mbt is runtime/Package.swift and runtime/Sources as scripts/templates.sh writes them" {
  let out = @fs.tmpdir(prefix="tide-xcode-runtime") + "/runtime.mbt"
  let _ = @process.run("sh", [
    "scripts/templates.sh", "runtime", out, "runtime_files", "Package.swift", "Sources",
  ])
  if @fs.read_text(out) != @fs.read_text("hostbuild/runtime.mbt") {
    fail(
      "hostbuild/runtime.mbt is stale: run `sh scripts/templates.sh runtime hostbuild/runtime.mbt runtime_files Package.swift Sources`",
    )
  }
}

///|
/// A package whose `tide-host` prints `said`.
fn tiny(said : String) -> Array[(String, String)] {
  [
    (
      "Package.swift", "// swift-tools-version: 5.9\nimport PackageDescription\nlet package = Package(name: \"Tiny\", targets: [.executableTarget(name: \"tide-host\")])\n",
    ),
    ("Sources/tide-host/main.swift", "print(\"\{said}\")\n"),
  ]
}

///|
async test "ensure builds a digest once, stamps it, and removes every other digest" {
  let root = @fs.tmpdir(prefix="tide-xcode-hostbuild")
  @fs.mkdir("\{root}/old", recursive=true)
  @fs.write_text("\{root}/old/stamp", "gone\n")
  let first = ensure_files(tiny("one"), "d1", tool="tide-xcode/test", root~)
  assert_eq(first.build, { tool: "tide-xcode/test", digest: "d1", })
  let ran = @process.run(first.exe, [], stdout=Collect)
  assert_eq(ran.stdout_text().trim(), "one")
  assert_true(@fs.exists("\{root}/d1/stamp"))
  assert_false(@fs.exists("\{root}/old"))
  // Stamped: the same digest is not built again, whatever the files say.
  let again = ensure_files(tiny("two"), "d1", tool="tide-xcode/test", root~)
  assert_eq(again.exe, first.exe)
  let ran = @process.run(again.exe, [], stdout=Collect)
  assert_eq(ran.stdout_text().trim(), "one")
  // A build without its stamp, as an interrupted one leaves, is redone.
  @fs.remove("\{root}/d1/stamp")
  let redone = ensure_files(tiny("three"), "d1", tool="tide-xcode/test", root~)
  let ran = @process.run(redone.exe, [], stdout=Collect)
  assert_eq(ran.stdout_text().trim(), "three")
  @fs.remove(root, recursive=true)
}

///|
async test "ensure refuses a runtime that does not build, naming its log" {
  let root = @fs.tmpdir(prefix="tide-xcode-hostbuild")
  let broken = tiny("x")
  broken[1] = ("Sources/tide-host/main.swift", "this is not swift\n")
  let said = try {
    let _ = ensure_files(broken, "bad", tool="t", root~)
    "built"
  } catch {
    BuildFailed(why) => why
    e => e.to_string()
  }
  assert_true(said.contains("\{root}/bad/build.log"), msg=said)
  assert_true(said.contains("error:"), msg=said)
  assert_false(@fs.exists("\{root}/bad/stamp"))
  @fs.remove(root, recursive=true)
}
