///|
/// What a client asks the host: one constructor per `HostCommand.Name`,
/// each with the fields that command reads.
#derive(Eq, Debug)
pub(all) enum Command {
  /// Opens the session on `scenario` (its end when `finished`), in
  /// `variant`, or as the store screenshot `store`; `restore` is the run a
  /// previous build left.
  Open(
    scenario~ : String,
    finished~ : Bool?,
    variant~ : String?,
    restore~ : Json?,
    store~ : Variant?,
  )
  /// Switches the session to `scenario`.
  Scenario(scenario~ : String, finished~ : Bool?)
  /// Sends `action`, a typed action as JSON.
  Send(action~ : Json)
  /// Moves the session's clock on.
  Advance(milliseconds~ : Int32)
  /// Focuses the field `target` (none: nothing).
  Focus(target~ : String?)
  /// Scrolls to the item `target` (none: the top).
  Scroll(target~ : String?)
  /// Shows the session in `variant`, or in the project's own variant
  /// `store`, given whole: its run, presentation and view kept, as a device
  /// folded or unfolded shows them on its other display.
  Variant(variant~ : String?, store~ : Variant?)
  /// Writes the session's frame to `path` as a PNG, at `scale`.
  Capture(path~ : String, scale~ : Int32?)
  /// Answers the session as it is.
  Inspect
  /// Rebuilds and reloads the library.
  Reload
  /// Closes the session.
  Close
  /// Answers the catalog.
  Catalog
  /// Answers the session's controls.
  Controls
  /// Presses the `index`th control carrying `target`.
  Press(target~ : String, index~ : Int32?)
  /// Types `text` into the field `target`.
  Type(target~ : String, index~ : Int32?, text~ : String)
  /// Empties the field `target`.
  Clear(target~ : String, index~ : Int32?)
  /// Scrolls what is under `x, y` by `dx, dy`.
  Wheel(x~ : Double, y~ : Double, dx~ : Double, dy~ : Double)
  /// Answers the session's frame as a PNG, of the control `target` when
  /// given.
  Shot(target~ : String?, index~ : Int32?, scale~ : Int32?)
}

///|
/// Every command's name, as `HostCommand.Name` spells it: each has its
/// fixture, fixtures/wire/command-<name>.json.
pub let command_names : Array[String] = [
  "open", "scenario", "send", "advance", "focus", "scroll", "variant", "capture",
  "inspect", "reload", "close", "catalog", "controls", "press", "type", "clear",
  "wheel", "shot",
]

///|
/// The command's name on the wire.
pub fn Command::name(self : Command) -> String {
  match self {
    Open(..) => "open"
    Scenario(..) => "scenario"
    Send(..) => "send"
    Advance(..) => "advance"
    Focus(..) => "focus"
    Scroll(..) => "scroll"
    Variant(..) => "variant"
    Capture(..) => "capture"
    Inspect => "inspect"
    Reload => "reload"
    Close => "close"
    Catalog => "catalog"
    Controls => "controls"
    Press(..) => "press"
    Type(..) => "type"
    Clear(..) => "clear"
    Wheel(..) => "wheel"
    Shot(..) => "shot"
  }
}

///|
/// A command as it goes on the wire, one line: the `id` the host echoes in
/// its reply, and the session it is for (none for `catalog` and `reload`).
#derive(Eq, Debug)
pub(all) struct Asked {
  id : Int32?
  session : String?
  command : Command
}

///|
pub impl ToJson for Asked with fn to_json(self) {
  let o : Map[String, Json] = { "command": Json::string(self.command.name()) }
  let put = (key : String, value : Json?) => if value is Some(v) { o[key] = v }
  let string = (s : String?) => s.map(Json::string)
  let int = (n : Int32?) => n.map(n => Json::number(n.to_double()))
  put("id", int(self.id))
  put("session", string(self.session))
  match self.command {
    Open(scenario~, finished~, variant~, restore~, store~) => {
      o["scenario"] = Json::string(scenario)
      put("finished", finished.map(Json::boolean))
      put("variant", string(variant))
      put("restore", restore)
      put("store", store.map(ToJson::to_json))
    }
    Scenario(scenario~, finished~) => {
      o["scenario"] = Json::string(scenario)
      put("finished", finished.map(Json::boolean))
    }
    Send(action~) => o["action"] = action
    Advance(milliseconds~) =>
      o["milliseconds"] = Json::number(milliseconds.to_double())
    Focus(target~) | Scroll(target~) => put("target", string(target))
    Variant(variant~, store~) => {
      put("variant", string(variant))
      put("store", store.map(ToJson::to_json))
    }
    Capture(path~, scale~) => {
      o["path"] = Json::string(path)
      put("scale", int(scale))
    }
    Inspect | Reload | Close | Catalog | Controls => ()
    Press(target~, index~) | Clear(target~, index~) => {
      o["target"] = Json::string(target)
      put("index", int(index))
    }
    Type(target~, index~, text~) => {
      o["target"] = Json::string(target)
      put("index", int(index))
      o["text"] = Json::string(text)
    }
    Wheel(x~, y~, dx~, dy~) => {
      o["x"] = Json::number(x)
      o["y"] = Json::number(y)
      o["dx"] = Json::number(dx)
      o["dy"] = Json::number(dy)
    }
    Shot(target~, index~, scale~) => {
      put("target", string(target))
      put("index", int(index))
      put("scale", int(scale))
    }
  }
  Json::object(o)
}

///|
pub impl @json.FromJson for Asked with fn from_json(json, path) {
  guard json is Object(o) && o.get("command") is Some(String(name)) else {
    raise path.error("a command is `{\"command\": <name>, …}`")
  }
  let command : Command = match name {
    "open" =>
      Open(
        scenario=needed(o, path, name, "scenario"),
        finished=field(o, path, "finished"),
        variant=field(o, path, "variant"),
        restore=o.get("restore"),
        store=field(o, path, "store"),
      )
    "scenario" =>
      Scenario(
        scenario=needed(o, path, name, "scenario"),
        finished=field(o, path, "finished"),
      )
    "send" => Send(action=needed(o, path, name, "action"))
    "advance" => Advance(milliseconds=needed(o, path, name, "milliseconds"))
    "focus" => Focus(target=field(o, path, "target"))
    "scroll" => Scroll(target=field(o, path, "target"))
    "variant" =>
      Variant(variant=field(o, path, "variant"), store=field(o, path, "store"))
    "capture" =>
      Capture(path=needed(o, path, name, "path"), scale=field(o, path, "scale"))
    "inspect" => Inspect
    "reload" => Reload
    "close" => Close
    "catalog" => Catalog
    "controls" => Controls
    "press" =>
      Press(
        target=needed(o, path, name, "target"),
        index=field(o, path, "index"),
      )
    "type" =>
      Type(
        target=needed(o, path, name, "target"),
        index=field(o, path, "index"),
        text=needed(o, path, name, "text"),
      )
    "clear" =>
      Clear(
        target=needed(o, path, name, "target"),
        index=field(o, path, "index"),
      )
    "wheel" =>
      Wheel(
        x=needed(o, path, name, "x"),
        y=needed(o, path, name, "y"),
        dx=needed(o, path, name, "dx"),
        dy=needed(o, path, name, "dy"),
      )
    "shot" =>
      Shot(
        target=field(o, path, "target"),
        index=field(o, path, "index"),
        scale=field(o, path, "scale"),
      )
    other =>
      raise path.error(
        "`\{other}` is no command; commands are \{command_names.join(", ")}",
      )
  }
  { id: field(o, path, "id"), session: field(o, path, "session"), command, }
}

///|
/// The field `key` of a command, read as `T`; none when it is not there.
fn[T : @json.FromJson] field(
  o : Map[String, Json],
  path : @json.JsonPath,
  key : String,
) -> T? raise @json.JsonDecodeError {
  match o.get(key) {
    None => None
    Some(v) => Some(@json.from_json(v, path=path.add_key(key)))
  }
}

///|
/// The field `key` that the command `name` takes.
fn[T : @json.FromJson] needed(
  o : Map[String, Json],
  path : @json.JsonPath,
  name : String,
  key : String,
) -> T raise @json.JsonDecodeError {
  match field(o, path, key) {
    Some(v) => v
    None => raise path.error("`\{name}` takes `\{key}`")
  }
}
