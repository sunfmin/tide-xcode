// What profile 1.3 binds a session to (moonlight-protocol ADR 0006): the
// target a client names, the runtime the host draws on, and a frame's capture
// with the image's digest and pixel size.

///|
/// The target `json` names, as `moonlight:target` or a Select's `target`
/// write it; `invalid argument` when it is not `{platform, deviceFamily}`
/// with, optionally, the environments its client accepts.
pub fn target(json : Json) -> @protocol.Target raise WireError {
  (@json.from_json(json) : @protocol.Target) catch {
    _ =>
      raise fail(
        InvalidArgument,
        "a target is {\"platform\", \"deviceFamily\"}, both strings, and optionally \"accept\", a list of device, simulator, compatibility and virtual-machine; not \{json.stringify()}",
        UnsupportedFeature,
      )
  }
}

///|
/// The runtimes a host measured as `measured` serves, in this order:
/// itself, and for the iOS host's app on a Mac, that app as each platform
/// the iOS host renders, iPadOS and iOS, both in compatibility mode on the
/// Mac (ADR 0018); of those, only the platforms a project `declared`, every
/// one for a package that is no project (ADR 0032).
pub fn runtimes(
  measured : @protocol.Runtime,
  declared? : Array[@design.Platform],
) -> Array[@protocol.Runtime] {
  let rendered = if measured.environment is Compatibility {
    let others = ["ipados", "ios"]
      .filter(p => p != measured.platform)
      .map(p => { ..measured, platform: p, })
    [measured, ..others]
  } else {
    [measured]
  }
  guard declared is Some(platforms) else { return rendered }
  let codes = platforms.map(p => @help.Table::code(p))
  rendered.filter(r => codes.contains(r.platform))
}

///|
/// The runtime that serves a session bound to `target` on a host measured as
/// `measured`, for a project that `declared` its platforms: the first of its
/// runtimes that satisfies it, the measured one for a session bound to none.
/// A target none satisfies is refused `session not created`
/// (`target-unavailable`), naming the runtimes there are, the platforms the
/// project declares and the opt-in a compatibility mode needs.
pub fn bind(
  measured : @protocol.Runtime,
  target : @protocol.Target?,
  declared? : Array[@design.Platform],
) -> @protocol.Runtime raise WireError {
  let served = runtimes(measured, declared?)
  guard target is Some(t) else { return measured }
  for r in served {
    if r.satisfies(t) {
      return r
    }
  }
  let why = match measured.environment {
    Compatibility =>
      ", an iOS app on a Mac, which serves an iPhone or iPad target only to a client that accepts compatibility mode for it: ask with `\"accept\": [\"device\", \"compatibility\"]` in the target"
    Simulator | VirtualMachine => ", which stands in for no device"
    Device => ""
  }
  let project = match declared {
    Some(platforms) =>
      " Its project declares \{platforms.map(p => p.name()).join(" and ")}, and is served on those alone."
    None => ""
  }
  let names = if served.is_empty() {
    "nothing its project declares"
  } else {
    served.map(@design.runtime_name).join(" or ")
  }
  raise WireError(
    SessionNotCreated,
    "no runtime here serves \{t.platform} on \{@design.a(t.device_family)}: this provider runs \{names}\{why}. A target is served by a device of its family, or by its platform's compatibility mode where the client accepts compatibility for it; no simulator or other host stands in.\{project}",
    Some({
      reason: TargetUnavailable,
      matches: None,
      generation: None,
      supported: None,
      runtimes: Some(served),
    }),
  )
}

///|
/// A Select naming a target other than the session's: `invalid argument`
/// (`target-switch`).
pub fn target_switch(bound : @protocol.Target?) -> WireError {
  let named = match bound {
    Some(t) => "\{t.platform} on \{@design.a(t.device_family)}"
    None => "none"
  }
  fail(
    InvalidArgument,
    "the session's target is \{named}, for the whole session; start a new session for another",
    TargetSwitch,
  )
}

///|
/// One frame's capture: its PNG, base64 as the host answers it, bound to the
/// state it was drawn at, with the image's SHA-256 and its pixel size read
/// from its header.
pub fn capture(
  state : @protocol.SceneState,
  png : String,
) -> @protocol.Capture raise WireError {
  let bytes = @base64.decode(png) catch {
    _ => raise WireError(UnknownError, "the host's frame is not base64", None)
  }
  guard bytes.length() >= 24 &&
    bytes[1] == b'P' &&
    bytes[2] == b'N' &&
    bytes[3] == b'G' else {
    raise WireError(UnknownError, "the host's frame is not a PNG", None)
  }
  let word = (at : Int32) => {
    (bytes[at].to_int() << 24) |
    (bytes[at + 1].to_int() << 16) |
    (bytes[at + 2].to_int() << 8) |
    bytes[at + 3].to_int()
  }
  let digest = @crypto.sha256(bytes).iter().map(b => b.to_hex()).join("")
  {
    state,
    image: png,
    digest: "sha256:\{digest}",
    pixel_width: word(16),
    pixel_height: word(20),
  }
}
