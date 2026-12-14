///|
/// The paths an `add` or `upgrade` answer wrote: each not `unchanged` or
/// `kept`.
fn wrote(json : Json) -> Array[String] {
  actions(json)
  .to_array()
  .filter(kv => kv.1 != "unchanged" && kv.1 != "kept")
  .map(kv => kv.0)
}

///|
async test "add writes a module once: the manifest declares it, inspect lists it, a rerun writes nothing" {
  let exe = binary()
  @service.with_scratch("project", async fn(scratch) {
    let dir = todo(exe, scratch)
    let (code, out) = tide(exe, ["add", dir, "consent"])
    assert_eq((code, field(out, "status")), (0, "current"), msg=out.stringify())
    assert_eq(
      actions(out).get("Sources/TodoApp/Consent/ConsentFlow.swift"),
      Some("create"),
    )
    assert_eq(actions(out).get("Package.swift"), Some("update"))
    assert_true(
      @fs.read_text("\{dir}/Package.swift").contains(
        "\"Consent\", // tide-module: consent",
      ),
    )
    guard @json.parse(@fs.read_text("\{dir}/tide-xcode.json")) is Object(m) else {
      fail("manifest")
    }
    assert_eq(m.get("modules"), Some(["consent"]))
    let ledger = @fs.read_text("\{dir}/.tide/ledger.json")
    let (code, again) = tide(exe, ["add", dir, "consent"])
    assert_eq(code, 0)
    assert_eq(wrote(again), [], msg=again.stringify())
    assert_eq(@fs.read_text("\{dir}/.tide/ledger.json"), ledger)
    let (_, inspected) = tide(exe, ["inspect", dir])
    assert_eq(field(inspected, "status"), "current")
    guard field(inspected, "modules") is Array([module_]) else {
      fail("not one module: \{inspected.stringify()}")
    }
    assert_eq(field(module_, "module"), "consent")
    assert_eq(field(module_, "integration"), "fixtures")
    assert_eq(field(module_, "fixtures"), [
      "success", "cancellation", "denial", "recovery",
    ])
    assert_eq(field(module_, "scenarios"), [
      "consent-success", "consent-cancellation", "consent-denial", "consent-recovery",
    ])
  })
}

///|
async test "add refuses a module whose prerequisite is missing, writing nothing" {
  let exe = binary()
  @service.with_scratch("project", async fn(scratch) {
    let dir = todo(exe, scratch)
    let manifest = @fs.read_text("\{dir}/tide-xcode.json")
    let (code, out) = tide(exe, ["add", dir, "purchase"])
    assert_eq((code, code_of(out)), (22, "missing_module"))
    assert_true(field(out, "error").stringify().contains("needs `account`"))
    assert_eq(@fs.read_text("\{dir}/tide-xcode.json"), manifest)
    assert_false(@fs.exists("\{dir}/Sources/TodoApp/Purchase"))
    let (code, out) = tide(exe, ["add", dir, "teleport"])
    assert_eq((code, code_of(out)), (2, "usage"))
  })
}

///|
async test "an edited module file survives upgrade, and rollback undoes an add, manifest and all" {
  let exe = binary()
  @service.with_scratch("project", async fn(scratch) {
    let dir = todo(exe, scratch)
    let manifest = @fs.read_text("\{dir}/tide-xcode.json")
    let package_swift = @fs.read_text("\{dir}/Package.swift")
    let (code, _) = tide(exe, ["add", dir, "data"])
    assert_eq(code, 0)
    let flow = "\{dir}/Sources/TodoApp/Data/DataFlow.swift"
    let mine = @fs.read_text(flow) + "// my own change\n"
    @fs.write_text(flow, mine, create_mode=CreateOrTruncate)
    redeclare(dir, "build", 5)
    let (code, out) = tide(exe, ["upgrade", dir])
    assert_eq(code, 0, msg=out.stringify())
    assert_eq(
      actions(out).get("Sources/TodoApp/Data/DataFlow.swift"),
      Some("kept"),
    )
    assert_eq(@fs.read_text(flow), mine)
    // Undo that upgrade, then the add: the module's untouched files go, the
    // edited one stays, and the manifest declares no module again.
    let (code, _) = tide(exe, ["upgrade", dir, "--rollback"])
    assert_eq(code, 0)
    redeclare(dir, "build", 1)
    let (code, _) = tide(exe, ["add", dir, "api"])
    assert_eq(code, 0)
    let (code, out) = tide(exe, ["upgrade", dir, "--rollback"])
    assert_eq(code, 0, msg=out.stringify())
    assert_true(field(out, "restored").stringify().contains("tide-xcode.json"))
    assert_false(@fs.exists("\{dir}/Sources/TodoApp/API/APIClient.swift"))
    assert_false(@fs.exists("\{dir}/api/openapi.json"))
    guard @json.parse(@fs.read_text("\{dir}/tide-xcode.json")) is Object(m) else {
      fail("manifest")
    }
    assert_eq(m.get("modules"), Some(["data"]))
    // Taking a module out of the manifest retires its untouched files and
    // keeps the edited one.
    redeclare(dir, "modules", [])
    let (code, out) = tide(exe, ["upgrade", dir])
    assert_eq(code, 0, msg=out.stringify())
    assert_eq(
      actions(out).get("Sources/TodoApp/Data/DataStore.swift"),
      Some("retire"),
    )
    assert_false(@fs.exists("\{dir}/Sources/TodoApp/Data/DataStore.swift"))
    assert_eq(@fs.read_text(flow), mine)
    assert_eq(@fs.read_text("\{dir}/Package.swift"), package_swift)
    ignore(manifest)
  })
}

///|
async test "an OpenAPI document that does not read is refused naming where; a valid edit regenerates the client" {
  let exe = binary()
  @service.with_scratch("project", async fn(scratch) {
    let dir = todo(exe, scratch)
    let (code, _) = tide(exe, ["add", dir, "api"])
    assert_eq(code, 0)
    let doc = "\{dir}/api/openapi.json"
    let client = "\{dir}/Sources/TodoApp/API/APIClient.swift"
    let before = @fs.read_text(client)
    @fs.write_text(
      doc,
      @fs.read_text(doc).replace_all(
        old="\"operationId\": \"getItem\",",
        new="",
      ),
      create_mode=CreateOrTruncate,
    )
    let (code, out) = tide(exe, ["upgrade", dir])
    assert_eq(
      (code, code_of(out)),
      (23, "module_document"),
      msg=out.stringify(),
    )
    assert_true(
      out
      .stringify()
      .contains(
        "api/openapi.json #/paths/~1items~1{itemId}/get: has no `operationId`",
      ),
      msg=out.stringify(),
    )
    assert_eq(@fs.read_text(client), before)
    @fs.write_text(
      doc,
      @fs.read_text(doc).replace_all(
        old="\"summary\": \"One item.\"",
        new="\"operationId\": \"fetchItem\"",
      ),
      create_mode=CreateOrTruncate,
    )
    let (code, out) = tide(exe, ["upgrade", dir])
    assert_eq(code, 0, msg=out.stringify())
    assert_eq(actions(out).get("api/openapi.json"), Some("kept"))
    assert_true(
      @fs.read_text(client).contains("public func fetchItem(itemId: String)"),
    )
  })
}

///|
async test "inspect answers the StoreKit test check of the purchase module, and no check boots a simulator" {
  let exe = binary()
  @service.with_scratch("project", async fn(scratch) {
    let dir = todo(exe, scratch)
    for m in ["account", "purchase"] {
      let (code, out) = tide(exe, ["add", dir, m])
      assert_eq(code, 0, msg=out.stringify())
    }
    let (_, out) = tide(exe, ["inspect", dir])
    let checks = field(out, "checks").stringify()
    assert_true(
      checks.contains("-scheme TodoStoreKitTests -destination platform=macOS"),
      msg=checks,
    )
    assert_false(checks.contains("simulator"), msg=checks)
    assert_true(@fs.exists("\{dir}/StoreKit/Products.storekit"))
  })
}
