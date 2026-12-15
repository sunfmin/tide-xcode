///|
/// A web element reference: one control, valid in one session and one
/// generation. It names the control by its semantic ID and which of the
/// controls carrying that ID it is, never by position, so it outlives a
/// reorder within its generation. Written `<session>.g<generation>.<nth>.<id>`.
#derive(Eq, Debug)
pub(all) struct Handle {
  session : String
  generation : Int32
  nth : Int32
  semantic_id : String
}

///|
pub fn Handle::to_string(self : Handle) -> String {
  "\{self.session}.g\{self.generation}.\{self.nth}.\{percent_encode(self.semantic_id)}"
}

///|
/// The handle `text` writes, or nothing when it is no handle this provider
/// made.
pub fn Handle::parse(text : String) -> Handle? {
  let parts = text.split(".").collect()
  guard parts.length() >= 4 && parts[1].has_prefix("g") else { return None }
  guard parse_number(parts[1].clamped_view(start=1).to_owned())
    is Some(generation) &&
    parse_number(parts[2].to_owned()) is Some(nth) else {
    return None
  }
  let id = parts[3:].iter().map(p => p.to_owned()).collect().join(".")
  Some({
    session: parts[0].to_owned(),
    generation,
    nth,
    semantic_id: percent_decode(id),
  })
}

///|
/// The handle `text` names, checked against the session asking and its
/// generation: another session's is `no such element` (`foreign-handle`), an
/// earlier generation's `stale element reference` (`stale-generation`).
pub fn resolve(
  text : String,
  session~ : String,
  generation~ : Int32,
) -> Handle raise WireError {
  guard Handle::parse(text) is Some(handle) && handle.session == session else {
    raise fail(
      NoSuchElement,
      "no element \{text} in session \{session}",
      ForeignHandle,
    )
  }
  guard handle.generation == generation else {
    raise WireError(
      StaleElementReference,
      "element \{text} is from generation \{handle.generation}; the scene is at \{generation}",
      Some({
        reason: StaleGeneration,
        matches: None,
        generation: Some(generation),
        supported: None,
        runtimes: None,
      }),
    )
  }
  handle
}

///|
/// Which of the controls carrying its semantic ID `controls[index]` is.
pub fn nth_of(controls : Array[@hostwire.Control], index : Int32) -> Int32 {
  let mut nth = 0
  for i in 0..<index {
    if controls[i].id == controls[index].id {
      nth = nth + 1
    }
  }
  nth
}

///|
/// The index of the `nth` control carrying `id`, if there is one.
pub fn find_nth(
  controls : Array[@hostwire.Control],
  id : String,
  nth : Int32,
) -> Int32? {
  let mut seen = 0
  for i, control in controls {
    if control.id == id {
      if seen == nth {
        return Some(i)
      }
      seen = seen + 1
    }
  }
  None
}

///|
/// The controls a locator finds: the profile's one strategy, an exact
/// semantic ID. Any other strategy is `invalid argument`.
pub fn locate(
  controls : Array[@hostwire.Control],
  strategy : String,
  value : String,
) -> Array[Int32] raise WireError {
  guard strategy == @protocol.semantic_id_strategy else {
    raise fail(
      InvalidArgument,
      "locator strategy \{strategy} is not in the Moonlight profile; use \{@protocol.semantic_id_strategy}",
      UnsupportedFeature,
    )
  }
  let found = []
  for i, control in controls {
    if control.id == value {
      found.push(i)
    }
  }
  found
}

///|
/// Find Element's one control: none is `no such element` (`missing-target`),
/// several `invalid selector` (`ambiguous-target`).
pub fn locate_one(
  controls : Array[@hostwire.Control],
  strategy : String,
  value : String,
) -> Int32 raise WireError {
  let found = locate(controls, strategy, value)
  match found.length() {
    0 =>
      raise fail(
        NoSuchElement,
        "no control carries semantic ID \{value}",
        MissingTarget,
      )
    1 => found[0]
    n =>
      raise WireError(
        InvalidSelector,
        "\{n} controls carry semantic ID \{value}",
        Some({
          reason: AmbiguousTarget,
          matches: Some(n),
          generation: None,
          supported: None,
          runtimes: None,
        }),
      )
  }
}

///|
/// The control a pointer at `x, y` (scene points) lands on: the smallest
/// drawn one whose rect holds the point; `no such element`
/// (`missing-target`) over none.
pub fn hit_test(
  controls : Array[@hostwire.Control],
  x : Int32,
  y : Int32,
) -> Int32 raise WireError {
  let mut best = None
  for i, control in controls {
    let r = control.rect
    if control.has("offscreen") ||
      x < r.x ||
      y < r.y ||
      x >= r.x + r.width ||
      y >= r.y + r.height {
      continue
    }
    match best {
      Some(b) =>
        if r.width * r.height < controls[b].rect.width * controls[b].rect.height {
          best = Some(i)
        }
      None => best = Some(i)
    }
  }
  guard best is Some(i) else {
    raise fail(NoSuchElement, "no control at \{x},\{y}", MissingTarget)
  }
  i
}

///|
/// The control as Inspect answers it. A secure field's text never leaves the
/// provider.
pub fn to_wire(
  control : @hostwire.Control,
  element : String,
) -> @protocol.Control {
  {
    element,
    semantic_id: control.id,
    role: control.role,
    label: control.label,
    traits: control.traits,
    rect: control.rect,
    value: if control.has("secure") {
      None
    } else {
      control.value
    },
  }
}

///|
/// The stable action a replay repeats: kind, semantic ID and the text typed,
/// which a secure field's action never carries (`redacted`).
pub fn action(
  kind : @protocol.ActionKind,
  control : @hostwire.Control,
  text : String?,
) -> @protocol.Action {
  let secure = control.has("secure")
  {
    kind,
    semantic_id: Some(control.id),
    text: if secure {
      None
    } else {
      text
    },
    delta_x: None,
    delta_y: None,
    redacted: secure && text is Some(_),
  }
}

///|
/// The stable action of a wheel scroll: the scroll container it scrolled, by
/// its semantic ID when it carries one, and the deltas asked for.
pub fn scroll_action(
  container : String?,
  dx : Int32,
  dy : Int32,
) -> @protocol.Action {
  {
    kind: Scroll,
    semantic_id: container,
    text: None,
    delta_x: Some(dx),
    delta_y: Some(dy),
    redacted: false,
  }
}

///|
/// A variant of the host's catalog as the profile writes it, with the id
/// it is known by and its device's platform; none for a variant no host
/// here renders.
pub fn wire_variant(variant : @hostwire.Variant) -> Offered? {
  // Only a variant of a platform whose host this tide-xcode drives: the
  // endpoint offers no session another host owes (ADR 0002).
  guard @design.Platform::of_device(variant.platform) is Some(platform) &&
    platform.unavailable() == "" else {
    return None
  }
  Some({
    id: variant.id,
    platform,
    variant: {
      locale: variant.locale,
      width: variant.width.to_int(),
      height: variant.height.to_int(),
      appearance: if variant.dark {
        Dark
      } else {
        Light
      },
      // Two of a project's that differ in text size are told apart by the
      // `id` beside the fields (ADR 0028).
      text_category: None,
    },
    store: None,
  })
}

///|
/// One step of Perform Actions, in the order the sources give them.
#derive(Eq, Debug)
pub(all) enum Step {
  /// The pointer moves to `x, y`, from the scene's top left or from the
  /// centre of the element `origin`.
  PointerMove(x~ : Int32, y~ : Int32, origin~ : String?)
  /// The pointer is released: a press on what is under it.
  PointerUp
  /// A key is typed into the focused field.
  Key(String)
  /// A wheel scrolls by `dx, dy` what is under `x, y`.
  Scroll(x~ : Int32, y~ : Int32, dx~ : Int32, dy~ : Int32, origin~ : String?)
}

///|
/// Perform Actions' body as steps: a pointer's moves and releases, a key
/// source's key downs and a wheel's scrolls. Pauses, pointer downs and key
/// ups change nothing a scene shows.
pub fn steps(body : Json) -> Array[Step] raise WireError {
  guard body is Object(o) && o.get("actions") is Some(Array(sources)) else {
    raise fail(InvalidArgument, "actions must be an array", UnsupportedFeature)
  }
  let out = []
  for source in sources {
    guard source is Object(s) &&
      s.get("type") is Some(String(kind)) &&
      s.get("actions") is Some(Array(actions)) else {
      raise fail(
        InvalidArgument,
        "an action source needs a type and actions",
        UnsupportedFeature,
      )
    }
    for a in actions {
      guard a is Object(a) && a.get("type") is Some(String(type_)) else {
        continue
      }
      // A coordinate or a delta is a whole number of points, as WebDriver
      // writes it; any other is `invalid argument`.
      let int = (name : String) => {
        match a.get(name) {
          None => 0
          Some(Number(n, ..)) if n == n.to_int().to_double() => n.to_int()
          Some(v) =>
            raise fail(
              InvalidArgument,
              "\{name} must be an integer, not \{v.stringify()}",
              UnsupportedFeature,
            )
        }
      }
      let origin = match a.get("origin") {
        Some(Object(e)) =>
          match e.get(element_key) {
            Some(String(handle)) => Some(handle)
            _ => None
          }
        _ => None
      }
      match (kind, type_) {
        ("pointer", "pointerMove") =>
          out.push(PointerMove(x=int("x"), y=int("y"), origin~))
        ("pointer", "pointerUp") => out.push(PointerUp)
        ("key", "keyDown") =>
          if a.get("value") is Some(String(v)) {
            out.push(Key(v))
          }
        ("wheel", "scroll") =>
          out.push(
            Scroll(
              x=int("x"),
              y=int("y"),
              dx=int("deltaX"),
              dy=int("deltaY"),
              origin~,
            ),
          )
        _ => ()
      }
    }
  }
  out
}

///|
/// WebDriver's web element identifier: the key of an element reference.
pub let element_key : String = "element-6066-11e4-a52e-4f735466cecf"

///|
/// An element reference, as a command answers one.
pub fn reference(handle : String) -> Json {
  Json::object(Map::from_array([(element_key, Json::string(handle))]))
}

///|
/// Pixels a point of every frame the endpoint asks the host for: a
/// screenshot's, a pinned frame's, a capture's, and its observation's scale.
pub let frame_scale : Int32 = 2

///|
/// The scroll container under `x, y`: the smallest control there that is
/// `scrollable`, by its semantic ID, if one carries one.
pub fn scroll_container(
  controls : Array[@hostwire.Control],
  x : Int32,
  y : Int32,
) -> String? {
  let mut best : @hostwire.Control? = None
  for control in controls {
    let r = control.rect
    if !control.has("scrollable") ||
      x < r.x ||
      y < r.y ||
      x >= r.x + r.width ||
      y >= r.y + r.height {
      continue
    }
    if best is Some(b) && b.rect.width * b.rect.height <= r.width * r.height {
      continue
    }
    best = Some(control)
  }
  best.map(c => c.id)
}
