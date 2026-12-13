// What profile 1.2 binds a session to (moonlight-protocol ADR 0006): the
// target a client names, the runtime the host draws on, and a frame's capture
// with the image's digest and pixel size.

///|
/// The target `json` names, as `moonlight:target` or a Select's `target`
/// write it; `invalid argument` when it is not `{platform, deviceFamily}`.
pub fn target(json : Json) -> @protocol.Target raise WireError {
  (@json.from_json(json) : @protocol.Target) catch {
    _ =>
      raise fail(
        InvalidArgument,
        "a target is {\"platform\", \"deviceFamily\"}, both strings, not \{json.stringify()}",
        UnsupportedFeature,
      )
  }
}

///|
/// New Session's refusal of `target`, which `runtime`, the one this
/// provider has, does not serve: `session not created` (`target-unavailable`),
/// naming the runtime and the provider to connect instead.
pub fn target_unavailable(
  target : @protocol.Target,
  runtime : @protocol.Runtime,
) -> WireError {
  let why = match runtime.environment {
    Compatibility =>
      ", an iOS app on a Mac, which serves no iPhone or iPad target"
    Simulator | VirtualMachine => ", which stands in for no device"
    Device => ""
  }
  WireError(
    SessionNotCreated,
    "no runtime here serves \{target.platform} on \{@design.a(target.device_family)}: this provider runs \{@design.runtime_name(runtime)}\{why}. Profile 1.2 serves a target from a device of its family alone: connect a provider running on \{@design.a(target.device_family)}; no simulator or other host stands in, and compatibility mode only once the profile lets a client accept it",
    Some({
      reason: TargetUnavailable,
      matches: None,
      generation: None,
      supported: None,
      runtimes: Some([runtime]),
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
