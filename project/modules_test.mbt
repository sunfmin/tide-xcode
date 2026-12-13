///|
/// The starter's manifest with `modules` declared.
fn with_modules(modules : Array[@project.Module]) -> @project.Manifest {
  @project.Manifest::{ ..manifest(), modules: FixedArray::from_array(modules), }
}

///|
/// The faults `run` raises, one per line; empty when it reads.
fn faults(run : () -> String raise @project.DocumentError) -> String {
  try {
    let _ = run()
    ""
  } catch {
    DocumentError(found) => found.join("\n")
  }
}

///|
test "a project without modules gets none of their files, nor their lines of Package.swift" {
  let files = @project.files(manifest(), system())
  assert_true(files.iter().all(f => @project.module_of(f.path) is None))
  assert_false(files.iter().any(f => f.path.has_prefix("api/")))
  let pkg = files.filter(f => f.path == "Package.swift")[0].content
  assert_false(pkg.contains("// tide-module: "))
  assert_false(pkg.contains("\"Data\", // tide-module"))
  assert_true(pkg.contains("\"TodoScenes\""))
}

///|
test "each declared module brings its files, its scenes library and nothing of the others" {
  for m in @project.Module::all() {
    let modules = [..m.requires(), m]
    let files = @project.files(with_modules(modules), system())
    let tag = m.tag()
    assert_true(
      files.iter().any(f => f.path.has_prefix("Sources/TodoApp/\{tag}/")),
      msg=tag,
    )
    assert_true(
      files.iter().any(f => f.path == "Tests/TodoAppTests/\{tag}Tests.swift"),
      msg=tag,
    )
    let pkg = files.filter(f => f.path == "Package.swift")[0].content
    assert_true(pkg.contains("\"\{tag}\", // tide-module"), msg=tag)
    for f in files {
      if @project.module_of(f.path.replace_all(old="Todo", new="TideStarter"))
        is Some(owner) {
        assert_true(modules.contains(owner), msg=f.path)
      }
    }
  }
}

///|
test "each module's Swift has a fixture and a scenario for success, cancellation, denial and recovery" {
  let all = @project.files(with_modules(@project.Module::all()), system())
  for m in @project.Module::all() {
    let code = @help.Table::code(m)
    let swift = all
      .filter(f => f.path.has_prefix("Sources/TodoApp/\{m.tag()}/"))
      .map(f => f.content)
      .join("\n")
    for fixture in @project.fixtures {
      assert_true(
        swift.contains("static let \{fixture} = "),
        msg="\{code} \{fixture}",
      )
      assert_true(
        swift.contains("\"\{code}-\{fixture}\""),
        msg="\{code} \{fixture}",
      )
    }
    let (dependency, live) = m.dependency()
    assert_true(swift.contains("protocol \{dependency}"), msg=code)
    assert_true(swift.contains(" \{live}:"), msg=code)
  }
}

///|
test "a module needing one the manifest lacks is a problem naming it" {
  assert_eq(with_modules([Consent, Analytics]).problems(), [])
  let problems = with_modules([Push]).problems()
  assert_eq(problems.length(), 2, msg=problems.join("\n"))
  assert_true(problems[0].contains("`push` needs `consent`"))
  assert_eq(with_modules([Data, Data]).problems().length(), 1)
}

///|
test "the manifest's modules read back, and an unknown module is refused naming it" {
  let m = with_modules([Data, Consent])
  assert_eq(@project.Manifest::read(@json.parse(m.text())), m)
  guard @json.parse(m.text()) is Object(o) else { fail("no object") }
  o["modules"] = ["teleport"]
  let refused = try {
    let _ = @project.Manifest::read(Json::object(o))
    ""
  } catch {
    e => e.message()
  }
  assert_true(refused.contains("`teleport`"), msg=refused)
  // A manifest written before modules existed reads with none.
  o.remove("modules")
  assert_eq(@project.Manifest::read(Json::object(o)).modules, [])
}

///|
test "the template's APIClient.swift is what its OpenAPI document generates" {
  assert_eq(
    @project.openapi_client(@project.template_text(@project.openapi_path)),
    @project.template_text("Sources/TideStarterApp/API/APIClient.swift"),
  )
}

///|
test "the template's Events.swift is what its tracking plan generates" {
  assert_eq(
    @project.tracking_events(
      @project.template_text(@project.tracking_plan_path),
    ),
    @project.template_text("Sources/TideStarterApp/Analytics/Events.swift"),
  )
}

///|
test "a malformed OpenAPI document is refused, every fault naming where" {
  let found = faults(() => @project.openapi_client("{\"openapi\": "))
  assert_true(found.has_prefix("api/openapi.json: is not JSON"), msg=found)
  let doc =
    #|{"openapi": "2.0", "info": {"title": "T", "version": "1"},
    #| "paths": {"/items/{id}": {"get": {"summary": "no id",
    #|   "responses": {"200": {"description": "ok"}}},
    #|  "post": {"operationId": "make", "parameters": [{"name": "x", "in": "header", "schema": {"type": "string"}}],
    #|   "requestBody": {"content": {"application/json": {"schema": {"type": "object"}}}},
    #|   "responses": {"201": {"description": "ok", "content": {"application/json": {"schema": {"$ref": "#/components/schemas/Gone"}}}}}}}},
    #| "components": {"schemas": {"Odd": {"type": "object", "properties": {"two words": {"type": "string"}, "u": {"oneOf": []}}}}}}
  let found = faults(() => @project.openapi_client(doc)).split("\n").to_array()
  let want = [
    "api/openapi.json #/openapi: is not an OpenAPI 3 version", "api/openapi.json #/components/schemas/Odd/properties/two words: the property name is no Swift identifier",
    "api/openapi.json #/components/schemas/Odd/properties/u: no `type` or `$ref`",
    "api/openapi.json #/paths/~1items~1{id}/get: has no `operationId`", "api/openapi.json #/paths/~1items~1{id}/post/parameters/0: a parameter in `header` is not read",
    "api/openapi.json #/paths/~1items~1{id}/post: the path names `{id}`, which no `in: path` parameter declares",
    "api/openapi.json #/paths/~1items~1{id}/post/requestBody/content/application~1json/schema: an inline object schema",
    "api/openapi.json #/paths/~1items~1{id}/post/responses/201/content/application~1json/schema: `$ref` `#/components/schemas/Gone` names no schema",
  ]
  assert_eq(found.length(), want.length(), msg=found.join("\n"))
  for i, w in want {
    assert_true(found[i].has_prefix(w), msg="\{found[i]}\n  is not\n\{w}")
  }
}

///|
test "an operation without a success response, or reusing an id, is refused" {
  let doc =
    #|{"openapi": "3.0.3", "info": {"title": "T", "version": "1"}, "paths": {
    #| "/a": {"get": {"operationId": "same", "responses": {"404": {"description": "no"}}}},
    #| "/b": {"get": {"operationId": "same", "responses": {"204": {"description": "ok"}}}}}}
  let found = faults(() => @project.openapi_client(doc))
  assert_true(
    found.contains("#/paths/~1a/get/responses: declares no success"),
    msg=found,
  )
  assert_true(
    found.contains(
      "#/paths/~1b/get/operationId: `same` is the id of another operation",
    ),
    msg=found,
  )
}

///|
test "a Swift keyword the document names is written in backticks" {
  let doc =
    #|{"openapi": "3.1.0", "info": {"title": "T", "version": "1"}, "paths": {
    #| "/x/{in}": {"delete": {"operationId": "drop", "parameters": [
    #|   {"name": "in", "in": "path", "required": true, "schema": {"type": "string"}},
    #|   {"name": "default", "in": "query", "schema": {"type": "boolean"}}],
    #|  "responses": {"204": {"description": "gone"}}}}},
    #| "components": {"schemas": {"Empty": {"type": "object"}}}}
  let swift = @project.openapi_client(doc)
  assert_true(
    swift.contains(
      "public func drop(`in`: String, `default`: Bool? = nil) async throws {",
    ),
    msg=swift,
  )
  assert_true(
    swift.contains("path: \"/x/\\(APIRequest.segment(`in`))\""),
    msg=swift,
  )
  assert_true(
    swift.contains(
      "public struct Empty: Codable, Equatable, Sendable {\n        public init() {}\n    }",
    ),
    msg=swift,
  )
}

///|
test "a tracking plan that does not read is refused naming where" {
  let plan = (events : String) => {
    "{\"kind\": \"tide-xcode.tracking-plan\", \"version\": 1, \"events\": \{events}}"
  }
  let found = faults(() => {
    @project.tracking_events(plan("[{\"name\": \"ItemDone\"}]"))
  })
  assert_true(
    found.contains(
      "analytics/tracking-plan.json: the tracking plan's events[0].name `ItemDone` is not snake case",
    ),
    msg=found,
  )
  let found = faults(() => {
    @project.tracking_events(
      plan("[{\"name\": \"done\", \"properties\": {\"at\": \"date\"}}]"),
    )
  })
  assert_true(
    found.contains(
      "events[0].properties.at is \"date\", none of string, integer, number, boolean",
    ),
    msg=found,
  )
  let found = faults(() => {
    @project.tracking_events(
      "{\"kind\": \"tide-xcode.design-system\", \"version\": 1}",
    )
  })
  assert_true(
    found.contains(
      "is a `tide-xcode.design-system`, not a `tide-xcode.tracking-plan`",
    ),
    msg=found,
  )
  let swift = @project.tracking_events(plan("[]"))
  assert_true(swift.contains("public enum AnalyticsEvent"), msg=swift)
}

///|
test "a malformed document of an undeclared module refuses nothing" {
  let docs = Map([(@project.openapi_path, "not json")])
  let _ = @project.files(manifest(), system(), docs~)
  let system = system()
  let found = faults(() => {
    let _ = @project.files(with_modules([Api]), system, docs~)
    ""
  })
  assert_true(found.contains("api/openapi.json: is not JSON"), msg=found)
}

///|
test "the purchase module's StoreKit tests are a macOS target of project.yml, signed to run locally" {
  assert_false(@project.project_yaml(manifest()).contains("StoreKit"))
  let yaml = @project.project_yaml(with_modules([Account, Purchase]))
  assert_true(
    yaml.contains(
      "\n  TodoStoreKitTests:\n    type: bundle.unit-test\n    platform: macOS\n",
    ),
    msg=yaml,
  )
  assert_true(
    yaml.contains(
      "TEST_HOST: \"$(BUILT_PRODUCTS_DIR)/TodoStoreKitHost.app/Contents/MacOS/TodoStoreKitHost\"",
    ),
  )
  assert_true(yaml.contains("CODE_SIGN_IDENTITY: \"-\""))
  assert_eq(@project.storekit_scheme(manifest()), "TodoStoreKitTests")
}
