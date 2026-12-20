///|
/// Why a document was refused: each the code of a refusal of its own, so the
/// caller names the fix.
#derive(Eq, Debug)
pub(all) suberror InputError {
  /// Not JSON, or a field missing or of the wrong type.
  BadInput(String)
  /// The document names a kind other than the one expected.
  UnknownKind(String)
  /// The document's kind is known, its version is not.
  UnknownVersion(String)
  /// The document holds a field the reader does not know.
  UnknownField(String)
}

///|
/// The message an error carries.
pub fn InputError::message(self : InputError) -> String {
  match self {
    BadInput(m) | UnknownKind(m) | UnknownVersion(m) | UnknownField(m) => m
  }
}

///|
/// `text` parsed as JSON; `what` names the document in the refusal.
pub fn parse(text : String, what : String) -> Json raise InputError {
  @json.parse(text) catch {
    e => raise BadInput("\{what} is not JSON: \{e}")
  }
}

///|
/// One JSON object, its fields checked against those its reader knows.
pub struct Obj(Map[String, Json], String)

///|
/// `json` read as an object at `path`, holding no field but `known`.
pub fn Obj::new(
  json : Json,
  path : String,
  known : Array[String],
) -> Obj raise InputError {
  guard json is Object(fields) else {
    raise BadInput("\{path} is not an object")
  }
  for key, _ in fields {
    if !known.contains(key) {
      raise UnknownField(
        "\{path} has the field `\{key}`, which is none of \{known.map(k => "`\{k}`").join(", ")}",
      )
    }
  }
  Obj(fields, path)
}

///|
/// A document stamped with its kind and version: refused unless `kind` at
/// `version`, holding no field but `kind`, `version` and `known`.
pub fn Obj::stamped(
  json : Json,
  what : String,
  kind : String,
  version : Int32,
  known : Array[String],
) -> Obj raise InputError {
  guard json is Object(fields) else {
    raise BadInput("\{what} is not an object")
  }
  match fields.get("kind") {
    Some(String(k)) if k == kind => ()
    Some(String(k)) => raise UnknownKind("\{what} is a `\{k}`, not a `\{kind}`")
    _ => raise UnknownKind("\{what} names no `kind`; a `\{kind}` names it")
  }
  match fields.get("version") {
    Some(Number(n, ..)) if n == version.to_double() => ()
    Some(v) =>
      raise UnknownVersion(
        "\{what} is `\{kind}` version \{v.stringify()}; this reads version \{version}",
      )
    None => raise UnknownVersion("\{what} names no `version`")
  }
  Obj::new(json, what, ["kind", "version", ..known])
}

///|
/// The path of the field `key`, for a message.
pub fn Obj::at(self : Obj, key : String) -> String {
  "\{self.1}.\{key}"
}

///|
/// The field `key`, if present and not `null`.
pub fn Obj::get(self : Obj, key : String) -> Json? {
  match self.0.get(key) {
    None | Some(Null) => None
    some => some
  }
}

///|
/// The field `key`, a non-empty string.
pub fn Obj::string(self : Obj, key : String) -> String raise InputError {
  match self.string_or_none(key) {
    Some("") => raise BadInput("\{self.at(key)} is empty")
    Some(s) => s
    None => raise BadInput("\{self.1} lacks `\{key}`")
  }
}

///|
/// The field `key`, a string, or `None` when absent or `null`.
pub fn Obj::string_or_none(
  self : Obj,
  key : String,
) -> String? raise InputError {
  match self.get(key) {
    Some(String(s)) => Some(s)
    Some(_) => raise BadInput("\{self.at(key)} is not a string")
    None => None
  }
}

///|
/// The field `key`, a number.
pub fn Obj::number(self : Obj, key : String) -> Double raise InputError {
  match self.number_or_none(key) {
    Some(n) => n
    None => raise BadInput("\{self.1} lacks `\{key}`")
  }
}

///|
/// The field `key`, a number, or `None` when absent or `null`.
pub fn Obj::number_or_none(
  self : Obj,
  key : String,
) -> Double? raise InputError {
  match self.get(key) {
    Some(Number(n, ..)) => Some(n)
    Some(_) => raise BadInput("\{self.at(key)} is not a number")
    None => None
  }
}

///|
/// The field `key`, a whole number.
pub fn Obj::whole(self : Obj, key : String) -> Int32 raise InputError {
  let n = self.number(key)
  guard n.to_int().to_double() == n else {
    raise BadInput("\{self.at(key)} is no whole number")
  }
  n.to_int()
}

///|
/// The field `key`, a boolean, `default` when absent or `null`.
pub fn Obj::flag(
  self : Obj,
  key : String,
  default : Bool,
) -> Bool raise InputError {
  match self.get(key) {
    Some(True) => true
    Some(False) => false
    Some(_) => raise BadInput("\{self.at(key)} is not a boolean")
    None => default
  }
}

///|
/// The field `key`, an array, empty when absent or `null`.
pub fn Obj::items(self : Obj, key : String) -> Array[Json] raise InputError {
  match self.get(key) {
    Some(Array(a)) => a
    Some(_) => raise BadInput("\{self.at(key)} is not an array")
    None => []
  }
}

///|
/// The field `key`, an array of strings, empty when absent or `null`.
pub fn Obj::strings(self : Obj, key : String) -> Array[String] raise InputError {
  self
  .items(key)
  .mapi((i, item) => {
    guard item is String(s) else {
      raise BadInput("\{self.at(key)}[\{i}] is not a string")
    }
    s
  })
}

///|
/// The field `key`, an object of entries in key order, empty when absent.
pub fn Obj::entries(
  self : Obj,
  key : String,
) -> Array[(String, Json)] raise InputError {
  match self.get(key) {
    Some(Object(m)) => m.to_array()
    Some(_) => raise BadInput("\{self.at(key)} is not an object")
    None => []
  }
}
