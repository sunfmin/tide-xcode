///|
/// A module document the project owns and tide-xcode writes Swift from: the
/// OpenAPI document, the tracking plan. Each fault names the file and where
/// in it.
pub(all) suberror DocumentError {
  DocumentError(Array[String])
}

///|
/// The OpenAPI document's path in a project.
pub let openapi_path : String = "api/openapi.json"

///|
/// The tracking plan's path in a project.
pub let tracking_plan_path : String = "analytics/tracking-plan.json"

///|
/// The words Swift reserves: a name the document gives one of them is
/// written in backticks.
let swift_keywords : Array[String] = [
  "associatedtype", "class", "deinit", "enum", "extension", "fileprivate", "func",
  "import", "init", "inout", "internal", "let", "open", "operator", "private", "protocol",
  "public", "rethrows", "static", "struct", "subscript", "typealias", "var", "break",
  "case", "catch", "continue", "default", "defer", "do", "else", "fallthrough", "for",
  "guard", "if", "in", "repeat", "return", "throw", "switch", "where", "while", "as",
  "false", "is", "nil", "self", "Self", "super", "throws", "true", "try", "any",
  "some",
]

///|
/// `name` as a Swift identifier: in backticks when Swift reserves it.
fn swift_name(name : String) -> String {
  if swift_keywords.contains(name) {
    "`\{name}`"
  } else {
    name
  }
}

///|
/// Whether `s` is a letter or `_`, then letters, digits and `_`.
fn swift_identifier(s : String) -> Bool {
  let mut first = true
  let mut ok = s.length() > 0
  for c in s {
    let letter = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || c == '_'
    let digit = c >= '0' && c <= '9'
    if !(letter || (!first && digit)) {
      ok = false
    }
    first = false
  }
  ok
}

///|
/// A JSON pointer into the document, `#/paths/~1items/get`.
fn pointer(parts : Array[String]) -> String {
  "#/" +
  parts
  .map(p => p.replace_all(old="~", new="~0").replace_all(old="/", new="~1"))
  .join("/")
}

///|
/// A schema the generator writes Swift for.
priv enum Shape {
  Str
  Int
  Num
  Flag
  List(Shape)
  Named(String)
}

///|
fn Shape::swift(self : Shape) -> String {
  match self {
    Str => "String"
    Int => "Int"
    Num => "Double"
    Flag => "Bool"
    List(s) => "[\{s.swift()}]"
    Named(n) => "API.\{n}"
  }
}

///|
/// One parameter or property: its name, shape and whether it is required.
priv struct Field {
  name : String
  shape : Shape
  required : Bool
}

///|
fn Field::declared(self : Field) -> String {
  if self.required {
    self.shape.swift()
  } else {
    "\{self.shape.swift()}?"
  }
}

///|
/// One operation of the document.
priv struct Operation {
  id : String
  verb : String
  path : String
  summary : String
  path_params : Array[Field]
  query : Array[Field]
  body : Field?
  returns : Shape?
}

///|
/// The reader of one OpenAPI document: each fault it finds, by where.
priv struct Reader {
  faults : Array[String]
  schemas : Array[String]
}

///|
fn Reader::fault(self : Reader, at : Array[String], what : String) -> Unit {
  self.faults.push("\{openapi_path} \{pointer(at)}: \{what}")
}

///|
/// The shape of the schema `json` at `at`; `None`, with a fault, when it is
/// none the generator reads.
fn Reader::shape(self : Reader, json : Json, at : Array[String]) -> Shape? {
  guard json is Object(o) else {
    self.fault(at, "is not a schema object")
    return None
  }
  if o.get("$ref") is Some(String(r)) {
    let prefix = "#/components/schemas/"
    let name = if r.has_prefix(prefix) {
      r[prefix.length():].to_owned()
    } else {
      ""
    }
    if !self.schemas.contains(name) {
      self.fault(at, "`$ref` `\{r}` names no schema of `#/components/schemas`")
      return None
    }
    return Some(Named(name))
  }
  match o.get("type") {
    Some(String("string")) => Some(Str)
    Some(String("integer")) => Some(Int)
    Some(String("number")) => Some(Num)
    Some(String("boolean")) => Some(Flag)
    Some(String("array")) =>
      match o.get("items") {
        Some(items) => self.shape(items, [..at, "items"]).map(s => List(s))
        None => {
          self.fault(at, "an array schema without `items`")
          None
        }
      }
    Some(String("object")) => {
      self.fault(
        at, "an inline object schema: declare it under `#/components/schemas` and `$ref` it",
      )
      None
    }
    Some(t) => {
      self.fault(
        at,
        "the type \{t.stringify()} is none of string, integer, number, boolean, array",
      )
      None
    }
    None => {
      self.fault(
        at, "no `type` or `$ref`: `oneOf`, `anyOf`, `allOf` and untyped schemas are not read",
      )
      None
    }
  }
}

///|
/// The fields of the component schema `name`.
fn Reader::component(
  self : Reader,
  name : String,
  json : Json,
) -> (String, Array[Field]) {
  let at = ["components", "schemas", name]
  let fields = []
  guard json is Object(o) && o.get("type") is Some(String("object")) else {
    self.fault(at, "is not an object schema (`\"type\": \"object\"`)")
    return (name, fields)
  }
  let required = match o.get("required") {
    Some(Array(names)) =>
      names.filter_map(n => if n is String(s) { Some(s) } else { None })
    _ => []
  }
  match o.get("properties") {
    Some(Object(props)) =>
      for prop, schema in props {
        if !swift_identifier(prop) {
          self.fault(
            [..at, "properties", prop],
            "the property name is no Swift identifier: a letter or `_`, then letters, digits and `_`",
          )
          continue
        }
        if self.shape(schema, [..at, "properties", prop]) is Some(shape) {
          fields.push({ name: prop, shape, required: required.contains(prop), })
        }
      }
    Some(_) => self.fault([..at, "properties"], "is not an object")
    None => ()
  }
  (name, fields)
}

///|
/// The parameters of one operation, the path item's first.
fn Reader::parameters(
  self : Reader,
  lists : Array[(Json, Array[String])],
) -> (Array[Field], Array[Field]) {
  let path_params = []
  let query = []
  for entry in lists {
    let (json, at) = entry
    guard json is Array(items) else {
      self.fault(at, "is not an array")
      continue
    }
    for i, item in items {
      let here = [..at, i.to_string()]
      guard item is Object(p) else {
        self.fault(here, "is not a parameter object")
        continue
      }
      if p.get("$ref") is Some(_) {
        self.fault(here, "a parameter `$ref` is not read: declare it inline")
        continue
      }
      guard p.get("name") is Some(String(name)) && swift_identifier(name) else {
        self.fault(here, "has no `name` that is a Swift identifier")
        continue
      }
      let shape = match p.get("schema") {
        Some(schema) => self.shape(schema, [..here, "schema"])
        None => {
          self.fault(here, "has no `schema`")
          None
        }
      }
      guard shape is Some(shape) else { continue }
      match p.get("in") {
        Some(String("path")) =>
          path_params.push({ name, shape, required: true, })
        Some(String("query")) =>
          query.push({ name, shape, required: p.get("required") is Some(True), })
        Some(String(other)) =>
          self.fault(
            here,
            "a parameter in `\{other}` is not read: only `path` and `query` are",
          )
        _ => self.fault(here, "has no `in`")
      }
    }
  }
  (path_params, query)
}

///|
/// The names `{…}` in `path`, in order.
fn templated(path : String) -> Array[String] {
  let found = []
  for part in path.split("/") {
    if part.has_prefix("{") && part.has_suffix("}") {
      found.push(part[1:part.length() - 1].to_owned())
    }
  }
  found
}

///|
/// The JSON schema of `content`'s `application/json`, faulting any other
/// media type.
fn Reader::json_schema(
  self : Reader,
  holder : Map[String, Json],
  at : Array[String],
) -> Json? {
  match holder.get("content") {
    None => None
    Some(Object(content)) =>
      match content.get("application/json") {
        Some(Object(media)) =>
          match media.get("schema") {
            Some(schema) => Some(schema)
            None => {
              self.fault(
                [..at, "content", "application/json"],
                "has no `schema`",
              )
              None
            }
          }
        _ => {
          self.fault(
            [..at, "content"],
            "has no `application/json`: only JSON bodies are read",
          )
          None
        }
      }
    Some(_) => {
      self.fault([..at, "content"], "is not an object")
      None
    }
  }
}

///|
/// One operation, `method` of the path item `path`.
fn Reader::operation(
  self : Reader,
  path : String,
  verb : String,
  json : Json,
  shared : Json?,
  ids : Array[String],
) -> Operation? {
  let at = ["paths", path, verb]
  guard json is Object(o) else {
    self.fault(at, "is not an operation object")
    return None
  }
  guard o.get("operationId") is Some(String(id)) && swift_identifier(id) else {
    self.fault(
      at, "has no `operationId` that is a Swift identifier: it names the client's method",
    )
    return None
  }
  if ids.contains(id) {
    self.fault([..at, "operationId"], "`\{id}` is the id of another operation")
    return None
  }
  ids.push(id)
  let lists = []
  if shared is Some(list) {
    lists.push((list, ["paths", path, "parameters"]))
  }
  if o.get("parameters") is Some(list) {
    lists.push((list, [..at, "parameters"]))
  }
  let (path_params, query) = self.parameters(lists)
  let named = templated(path)
  for name in named {
    if !path_params.iter().any(p => p.name == name) {
      self.fault(
        at,
        "the path names `{\{name}}`, which no `in: path` parameter declares",
      )
    }
  }
  for p in path_params {
    if !named.contains(p.name) {
      self.fault(at, "the path parameter `\{p.name}` is not in the path")
    }
  }
  let body = match o.get("requestBody") {
    Some(Object(b)) =>
      self
      .json_schema(b, [..at, "requestBody"])
      .bind(schema => {
        self.shape(
          schema,
          [..at, "requestBody", "content", "application/json", "schema"],
        )
      })
      .map(shape => {
        name: "body",
        shape,
        required: b.get("required") is Some(True),
      })
    Some(_) => {
      self.fault([..at, "requestBody"], "is not an object")
      None
    }
    None => None
  }
  let codes = match o.get("responses") {
    Some(Object(r)) =>
      r.keys().filter(c => c.length() == 3 && c.has_prefix("2")).collect()
    _ => []
  }
  codes.sort()
  guard codes.get(0) is Some(code) else {
    self.fault(
      [..at, "responses"],
      "declares no success (2xx) response: the client's method answers it",
    )
    return None
  }
  let returns = match o.get("responses") {
    Some(Object(r)) =>
      match r.get(code) {
        Some(Object(response)) =>
          self
          .json_schema(response, [..at, "responses", code])
          .bind(schema => {
            self.shape(
              schema,
              [..at, "responses", code, "content", "application/json", "schema"],
            )
          })
        _ => None
      }
    _ => None
  }
  let summary = match o.get("summary") {
    Some(String(s)) => s.replace_all(old="\n", new=" ")
    _ => ""
  }
  Some({
    id,
    verb: verb.to_upper(),
    path,
    summary,
    path_params,
    query,
    body,
    returns,
  })
}

///|
/// The Swift `APIClient.swift` the OpenAPI document `text` generates, or a
/// fault for each thing it cannot read.
pub fn openapi_client(text : String) -> String raise DocumentError {
  let json = @json.parse(text) catch {
    e => raise DocumentError(["\{openapi_path}: is not JSON: \{e}"])
  }
  guard json is Object(doc) else {
    raise DocumentError(["\{openapi_path}: is not a JSON object"])
  }
  let schemas = match doc.get("components") {
    Some(Object(c)) =>
      match c.get("schemas") {
        Some(Object(s)) => s
        _ => Map([])
      }
    _ => Map([])
  }
  let reader : Reader = { faults: [], schemas: schemas.keys().collect(), }
  match doc.get("openapi") {
    Some(String(v)) if v.has_prefix("3.") => ()
    _ =>
      reader.fault(
        ["openapi"],
        "is not an OpenAPI 3 version, such as \"3.1.0\"",
      )
  }
  let (title, version) = match doc.get("info") {
    Some(Object(info)) =>
      match (info.get("title"), info.get("version")) {
        (Some(String(t)), Some(String(v))) => (t, v)
        _ => {
          reader.fault(["info"], "lacks a `title` or `version` string")
          ("", "")
        }
      }
    _ => {
      reader.fault(["info"], "is missing")
      ("", "")
    }
  }
  let types = schemas.to_array().map(kv => reader.component(kv.0, kv.1))
  for t in types {
    if !swift_identifier(t.0) || swift_keywords.contains(t.0) {
      reader.fault(
        ["components", "schemas", t.0],
        "the schema name is no Swift type name",
      )
    }
  }
  let ids = []
  let operations = []
  match doc.get("paths") {
    Some(Object(paths)) =>
      for path, item in paths {
        guard item is Object(methods) &&
          path.has_prefix("/") &&
          !path.contains("\"") &&
          !path.contains("\\") else {
          reader.fault(["paths", path], "is not a path item under a `/` path")
          continue
        }
        for verb, op in methods {
          if ["get", "put", "post", "delete", "patch"].contains(verb) {
            if reader.operation(path, verb, op, methods.get("parameters"), ids)
              is Some(o) {
              operations.push(o)
            }
          }
        }
      }
    _ => reader.fault(["paths"], "is missing or not an object")
  }
  if !reader.faults.is_empty() {
    raise DocumentError(reader.faults)
  }
  client_swift(title, version, types, operations)
}

///|
/// The Swift of `types` and `operations`.
fn client_swift(
  title : String,
  version : String,
  types : Array[(String, Array[Field])],
  operations : Array[Operation],
) -> String {
  let out = StringBuilder()
  out.write_string(
    (
      #|// Generated by tide-xcode from api/openapi.json: edit that file, then run
      #|// `tide-xcode upgrade`.
      #|import Foundation
      #|
      #|/// The types the document's components declare.
      #|public enum API {
      #|
    ),
  )
  for i, t in types {
    let (name, fields) = t
    if i > 0 {
      out.write_string("\n")
    }
    out.write_string(
      "    public struct \{name}: Codable, Equatable, Sendable {\n",
    )
    for f in fields {
      out.write_string(
        "        public var \{swift_name(f.name)}: \{f.declared()}\n",
      )
    }
    if fields.is_empty() {
      out.write_string("        public init() {}\n    }\n")
      continue
    }
    let params = fields.map(f => {
      let default = if f.required { "" } else { " = nil" }
      "\{swift_name(f.name)}: \{f.declared()}\{default}"
    })
    out.write_string("\n        public init(\{params.join(", ")}) {\n")
    for f in fields {
      out.write_string(
        "            self.\{swift_name(f.name)} = \{swift_name(f.name)}\n",
      )
    }
    out.write_string("        }\n    }\n")
  }
  out.write_string("}\n\n")
  out.write_string(
    "/// \{title} \{version}: each operation of the document, typed, through a transport.\n",
  )
  out.write_string(
    (
      #|public struct APIClient: Sendable {
      #|    public let transport: any HTTPTransport
      #|
      #|    public init(transport: any HTTPTransport) {
      #|        self.transport = transport
      #|    }
      #|
    ),
  )
  for op in operations {
    out.write_string("\n" + operation_swift(op))
  }
  out.write_string("}\n")
  out.to_string()
}

///|
/// One operation's method of `APIClient`.
fn operation_swift(op : Operation) -> String {
  let params = [..op.path_params, ..op.query]
  if op.body is Some(b) {
    params.push(b)
  }
  let signature = params.map(f => {
    let default = if f.required { "" } else { " = nil" }
    "\{swift_name(f.name)}: \{f.declared()}\{default}"
  })
  let path = op.path
    .split("/")
    .map(part => {
      if part.has_prefix("{") && part.has_suffix("}") {
        let name = part[1:part.length() - 1].to_owned()
        "\\(APIRequest.segment(\{swift_name(name)}))"
      } else {
        part.to_owned()
      }
    })
    .collect()
    .join("/")
  let args = [
    "operation: \"\{op.id}\"",
    "method: \"\{op.verb}\"",
    "path: \"\{path}\"",
  ]
  if !op.query.is_empty() {
    let items = op.query.map(f => "(\"\{f.name}\", \{swift_name(f.name)})")
    args.push("query: APIRequest.query(\{items.join(", ")})")
  }
  match op.body {
    Some({ required: true, .. }) => args.push("body: try APIRequest.json(body)")
    Some(_) => args.push("body: try body.map { try APIRequest.json($0) }")
    None => ()
  }
  let request = "APIRequest(\{args.join(", ")})"
  let summary = if op.summary == "" { "" } else { ": \{op.summary}" }
  let head = "    /// \{op.verb} \{op.path}\{summary}\n"
  match op.returns {
    Some(shape) =>
      head +
      "    public func \{swift_name(op.id)}(\{signature.join(", ")}) async throws -> \{shape.swift()} {\n" +
      "        try await transport.call(\{request}, returning: \{shape.swift()}.self)\n    }\n"
    None =>
      head +
      "    public func \{swift_name(op.id)}(\{signature.join(", ")}) async throws {\n" +
      "        try await transport.call(\{request})\n    }\n"
  }
}
