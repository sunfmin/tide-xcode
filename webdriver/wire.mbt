///|
/// A WebDriver command, as the profile names it: those this provider answers,
/// and those of WebDriver Classic it knows and refuses (`Unsupported`).
#derive(Eq, Debug)
pub(all) enum Command {
  Status
  NewSession
  DeleteSession
  GetTimeouts
  SetTimeouts
  GetWindowHandle
  GetWindowHandles
  GetActiveElement
  FindElement
  FindElements
  IsElementSelected
  GetElementText
  GetElementRect
  IsElementEnabled
  GetComputedRole
  GetComputedLabel
  ElementClick
  ElementClear
  ElementSendKeys
  PerformActions
  ReleaseActions
  TakeScreenshot
  TakeElementScreenshot
  Extension(@protocol.Extension)
  /// tide-xcode's own extension: one frame pinned, its PNG and the state it
  /// was drawn at (session, scenario, variant, generation, revision, frame)
  /// answered together, so no other frame comes between them. Pinning keeps
  /// it in the answer only: it becomes durable when the client captures it.
  Pin
  /// tide-xcode's own extension: the session's scene shown on another
  /// display of its device, its run, view and handles kept, as a device
  /// folded or unfolded shows the app (`Session::fold`).
  Fold
  /// A Classic command outside the profile, by its name in the W3C text.
  Unsupported(String)
}

///|
/// Every endpoint the profile's support matrix lists (profile/SUPPORT.md):
/// verb, URI template, command.
let endpoints : Array[(String, String, Command)] = [
  ("POST", "/session", NewSession),
  ("DELETE", "/session/{sessionId}", DeleteSession),
  ("GET", "/status", Status),
  ("GET", "/session/{sessionId}/timeouts", GetTimeouts),
  ("POST", "/session/{sessionId}/timeouts", SetTimeouts),
  ("POST", "/session/{sessionId}/url", Unsupported("Navigate To")),
  ("GET", "/session/{sessionId}/url", Unsupported("Get Current URL")),
  ("POST", "/session/{sessionId}/back", Unsupported("Back")),
  ("POST", "/session/{sessionId}/forward", Unsupported("Forward")),
  ("POST", "/session/{sessionId}/refresh", Unsupported("Refresh")),
  ("GET", "/session/{sessionId}/title", Unsupported("Get Title")),
  ("GET", "/session/{sessionId}/window", GetWindowHandle),
  ("DELETE", "/session/{sessionId}/window", Unsupported("Close Window")),
  ("POST", "/session/{sessionId}/window", Unsupported("Switch To Window")),
  ("GET", "/session/{sessionId}/window/handles", GetWindowHandles),
  ("POST", "/session/{sessionId}/window/new", Unsupported("New Window")),
  ("POST", "/session/{sessionId}/frame", Unsupported("Switch To Frame")),
  (
    "POST",
    "/session/{sessionId}/frame/parent",
    Unsupported("Switch To Parent Frame"),
  ),
  ("GET", "/session/{sessionId}/window/rect", Unsupported("Get Window Rect")),
  ("POST", "/session/{sessionId}/window/rect", Unsupported("Set Window Rect")),
  (
    "POST",
    "/session/{sessionId}/window/maximize",
    Unsupported("Maximize Window"),
  ),
  (
    "POST",
    "/session/{sessionId}/window/minimize",
    Unsupported("Minimize Window"),
  ),
  (
    "POST",
    "/session/{sessionId}/window/fullscreen",
    Unsupported("Fullscreen Window"),
  ),
  ("GET", "/session/{sessionId}/element/active", GetActiveElement),
  (
    "GET",
    "/session/{sessionId}/element/{elementId}/shadow",
    Unsupported("Get Element Shadow Root"),
  ),
  ("POST", "/session/{sessionId}/element", FindElement),
  ("POST", "/session/{sessionId}/elements", FindElements),
  (
    "POST",
    "/session/{sessionId}/element/{elementId}/element",
    Unsupported("Find Element From Element"),
  ),
  (
    "POST",
    "/session/{sessionId}/element/{elementId}/elements",
    Unsupported("Find Elements From Element"),
  ),
  (
    "POST",
    "/session/{sessionId}/shadow/{shadowId}/element",
    Unsupported("Find Element From Shadow Root"),
  ),
  (
    "POST",
    "/session/{sessionId}/shadow/{shadowId}/elements",
    Unsupported("Find Elements From Shadow Root"),
  ),
  (
    "GET",
    "/session/{sessionId}/element/{elementId}/selected",
    IsElementSelected,
  ),
  (
    "GET",
    "/session/{sessionId}/element/{elementId}/attribute/{name}",
    Unsupported("Get Element Attribute"),
  ),
  (
    "GET",
    "/session/{sessionId}/element/{elementId}/property/{name}",
    Unsupported("Get Element Property"),
  ),
  (
    "GET",
    "/session/{sessionId}/element/{elementId}/css/{propertyName}",
    Unsupported("Get Element CSS Value"),
  ),
  ("GET", "/session/{sessionId}/element/{elementId}/text", GetElementText),
  (
    "GET",
    "/session/{sessionId}/element/{elementId}/name",
    Unsupported("Get Element Tag Name"),
  ),
  ("GET", "/session/{sessionId}/element/{elementId}/rect", GetElementRect),
  ("GET", "/session/{sessionId}/element/{elementId}/enabled", IsElementEnabled),
  (
    "GET",
    "/session/{sessionId}/element/{elementId}/computedrole",
    GetComputedRole,
  ),
  (
    "GET",
    "/session/{sessionId}/element/{elementId}/computedlabel",
    GetComputedLabel,
  ),
  ("POST", "/session/{sessionId}/element/{elementId}/click", ElementClick),
  ("POST", "/session/{sessionId}/element/{elementId}/clear", ElementClear),
  ("POST", "/session/{sessionId}/element/{elementId}/value", ElementSendKeys),
  ("GET", "/session/{sessionId}/source", Unsupported("Get Page Source")),
  ("POST", "/session/{sessionId}/execute/sync", Unsupported("Execute Script")),
  (
    "POST",
    "/session/{sessionId}/execute/async",
    Unsupported("Execute Async Script"),
  ),
  ("GET", "/session/{sessionId}/cookie", Unsupported("Get All Cookies")),
  ("GET", "/session/{sessionId}/cookie/{name}", Unsupported("Get Named Cookie")),
  ("POST", "/session/{sessionId}/cookie", Unsupported("Add Cookie")),
  ("DELETE", "/session/{sessionId}/cookie/{name}", Unsupported("Delete Cookie")),
  ("DELETE", "/session/{sessionId}/cookie", Unsupported("Delete All Cookies")),
  ("POST", "/session/{sessionId}/actions", PerformActions),
  ("DELETE", "/session/{sessionId}/actions", ReleaseActions),
  ("POST", "/session/{sessionId}/alert/dismiss", Unsupported("Dismiss Alert")),
  ("POST", "/session/{sessionId}/alert/accept", Unsupported("Accept Alert")),
  ("GET", "/session/{sessionId}/alert/text", Unsupported("Get Alert Text")),
  ("POST", "/session/{sessionId}/alert/text", Unsupported("Send Alert Text")),
  ("GET", "/session/{sessionId}/screenshot", TakeScreenshot),
  (
    "GET",
    "/session/{sessionId}/element/{elementId}/screenshot",
    TakeElementScreenshot,
  ),
  ("POST", "/session/{sessionId}/print", Unsupported("Print Page")),
  ("GET", "/session/{sessionId}/tide-xcode/pin", Pin),
  ("POST", "/session/{sessionId}/tide-xcode/fold", Fold),
]

///|
/// The profile's extension commands, from its binding.
let extensions : Array[@protocol.Extension] = [
  ListScenarios,
  Select,
  Reset,
  Reload,
  GetState,
  Inspect,
  Capture,
]

///|
/// Every route: the support matrix's endpoints, then the extensions'.
let routes : Array[(String, String, Command)] = [
  ..endpoints,
  ..extensions.map(x => (x.http_method(), x.path(), Extension(x))),
]

///|
/// A request, routed: its command and the session and element its path
/// names.
#derive(Eq, Debug)
pub(all) struct Routed {
  command : Command
  session : String?
  element : String?
}

///|
/// The command `verb` on `path` asks for; `unknown command` when no
/// endpoint of the profile, supported or not, has that verb and path.
pub fn route(verb : String, path : String) -> Routed raise WireError {
  let path = trim_slash(path)
  let given = path.split("/").collect()
  for candidate in routes {
    let (want, template, command) = candidate
    if want != verb {
      continue
    }
    let parts = template.split("/").collect()
    if parts.length() != given.length() {
      continue
    }
    let mut session = None
    let mut element = None
    let mut matches = true
    for i in 0..<parts.length() {
      let part = parts[i]
      if part.has_prefix("{") {
        if given[i].length() == 0 {
          matches = false
          break
        }
        // A path segment as the client percent-encoded it.
        let value = @percent.decode_lossy(given[i])
        if part == "{sessionId}" {
          session = Some(value)
        } else if part == "{elementId}" {
          element = Some(value)
        }
      } else if part != given[i] {
        matches = false
        break
      }
    }
    if matches {
      return { command, session, element, }
    }
  }
  raise WireError(
    UnknownCommand,
    "\{verb} \{path} is not a command of the Moonlight profile",
    None,
  )
}

///|
fn trim_slash(path : String) -> String {
  let mut end = path.length()
  while end > 1 && path[end - 1] == '/' {
    end = end - 1
  }
  let trimmed = path.clamped_view(end~).to_owned()
  match trimmed.find("?") {
    Some(at) => trimmed.clamped_view(end=at).to_owned()
    None => trimmed
  }
}

///|
/// Why a command failed, as WebDriver answers it: the code, its message and
/// the profile's data (`data.reason`).
pub(all) suberror WireError {
  WireError(@protocol.ErrorCode, String, @protocol.ErrorData?)
}

///|
/// The HTTP status the error answers with.
pub fn WireError::status(self : WireError) -> Int32 {
  let WireError(code, _, _) = self
  code.http_status()
}

///|
/// The error's value: `{"error", "message", "stacktrace", "data"?}`.
pub fn WireError::value(self : WireError) -> Json {
  let WireError(code, message, data) = self
  @json.to_json(
    (
      { error: code.wire(), message, stacktrace: "", data, } :
      @protocol.ErrorValue),
  )
}

///|
/// The error a reason names, with no more data.
pub fn fail(
  code : @protocol.ErrorCode,
  message : String,
  reason : @protocol.Reason,
) -> WireError {
  WireError(
    code,
    message,
    Some({
      reason,
      matches: None,
      generation: None,
      supported: None,
      runtimes: None,
    }),
  )
}

///|
/// The profile version a client's `moonlight:profile` asks for, as the
/// negotiation rule answers it: MAJOR or MAJOR.MINOR, MAJOR equal and MINOR
/// at most the provider's; none asks for the newest.
pub fn negotiate(asked : Json?) -> String raise WireError {
  let served = @protocol.profile_version
  let skew = () => {
    WireError(
      SessionNotCreated,
      "profile \{asked.map(j => j.stringify()).unwrap_or("?")} is not served; this provider serves \{served}",
      Some({
        reason: VersionSkew,
        matches: None,
        generation: None,
        supported: Some([served]),
        runtimes: None,
      }),
    )
  }
  let text = match asked {
    None | Some(Null) => return served
    Some(String(text)) => text
    Some(Number(n, ..)) => n.to_string()
    Some(_) => raise skew()
  }
  let have = served.split(".").collect()
  let want = text.split(".").collect()
  guard want.length() >= 1 && want.length() <= 2 else { raise skew() }
  let major = parse_number(want[0].to_owned())
  let minor = if want.length() == 2 {
    parse_number(want[1].to_owned())
  } else {
    Some(0)
  }
  guard major is Some(major) &&
    minor is Some(minor) &&
    parse_number(have[0].to_owned()) is Some(served_major) &&
    parse_number(have[1].to_owned()) is Some(served_minor) &&
    major == served_major &&
    minor <= served_minor else {
    raise skew()
  }
  served
}

///|
/// A non-negative decimal number, or nothing.
fn parse_number(text : String) -> Int32? {
  if text.length() == 0 || text.length() > 6 {
    return None
  }
  let mut n = 0
  for c in text {
    guard c >= '0' && c <= '9' else { return None }
    n = n * 10 + (c.to_int() - '0'.to_int())
  }
  Some(n)
}

///|
fn percent_decode(text : String) -> String {
  text.replace_all(old="%2F", new="/").replace_all(old="%25", new="%")
}

///|
fn percent_encode(text : String) -> String {
  text.replace_all(old="%", new="%25").replace_all(old="/", new="%2F")
}
