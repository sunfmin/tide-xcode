///|
/// The words of a plan line that answers a signature interaction with no
/// haptic, its reason after them (ADR 0096).
let no_haptic : String = "No haptic, because"

///|
/// What the signature interaction's own feedback lacks, read from the
/// app's Swift `sources` alone (ADR 0096): a sentence naming its scenario,
/// the state its actions change, and the haptic or motion no view gives
/// that change; empty when it has both, when the plan answers the haptic
/// with a line `No haptic, because …`, or when there is nothing to read (a
/// starter's Brief, no signature, a scenario that sends no action).
pub fn signature_warnings(
  plan : String,
  sources : Array[(String, String)],
) -> Array[String] {
  guard own_brief(plan) else { return [] }
  guard core_tasks(plan) is Some(tasks) else { return [] }
  guard tasks.search_by(t => t.has_prefix(signature_task)) is Some(i) &&
    task_scenario(tasks[i]) is Some(scenario) else {
    return []
  }
  let all = sources.map(s => s.1.to_array())
  let actions = sent_actions(all, scenario)
  guard !actions.is_empty() else { return [] }
  let fields = case_fields(all, actions)
  // Where no reducer case tells it, the action's name stands for its state.
  let names = if fields.is_empty() { actions } else { fields }
  let felt = plan.contains(no_haptic) ||
    all
    .iter()
    .any(text => {
      uses(text, "sensoryFeedback").iter().any(a => names_any(a, names))
    })
  let moved = all
    .iter()
    .any(text => {
      uses(text, ".animation")
      .iter()
      .any(a => a.contains("value:") && names_any(a, names)) ||
      uses(text, "withAnimation")
      .iter()
      .any(a => names_any(a, names) || names_any(a, actions)) ||
      (
        (
          !uses(text, ".contentTransition").is_empty() ||
          !uses(text, ".matchedGeometryEffect").is_empty()
        ) &&
        names_any(String::from_array(text), names)
      )
    })
  if felt && moved {
    return []
  }
  let state = names.map(n => "`\{n}`").join(", ")
  let lacks = []
  if !felt {
    lacks.push(
      "its own haptic, a `.sensoryFeedback(<feedback>, trigger: \{names[0]})` on the view it changes (or a plan line `\{no_haptic} …`)",
    )
  }
  if !moved {
    lacks.push(
      "its own motion, an `.animation(<curve>, value: \{names[0]})`, a `withAnimation` around the action, a `contentTransition` or a `matchedGeometryEffect` on it",
    )
  }
  let sent = actions.map(a => "`.\{a}`").join(", ")
  [
    "the signature interaction's scenario `\{scenario}` sends \{sent}, whose reducer case reads \{state}, and no view gives that state \{lacks.join(", nor ")} (`tide-xcode help design`, \"Signature interaction\")",
  ]
}

///|
/// Each place `what` starts in `text` that no identifier character runs
/// into from before, nor, when `whole`, from after.
fn places(text : Array[Char], what : String, whole~ : Bool) -> Array[Int32] {
  let w = what.to_array()
  let found = []
  for i in 0..<(text.length() - w.length() + 1) {
    guard text[i:i + w.length()] == w[:] else { continue }
    if word(w[0]) && i > 0 && word(text[i - 1]) {
      continue
    }
    let end = i + w.length()
    if whole && end < text.length() && word(text[end]) {
      continue
    }
    found.push(i)
  }
  found
}

///|
/// Whether `text` names any of `names` as a whole identifier.
fn names_any(text : String, names : Array[String]) -> Bool {
  let chars = text.to_array()
  names.iter().any(n => !places(chars, n, whole=true).is_empty())
}

///|
/// The index past the group that opens at `text[at]` (`(`, `[` or `{`),
/// skipping string literals; the text's end when it never closes.
fn group_end(text : Array[Char], at : Int32) -> Int32 {
  let mut depth = 0
  let mut quoted = false
  let mut escaped = false
  for i in at..<text.length() {
    let c = text[i]
    if escaped {
      escaped = false
    } else if quoted {
      if c == '\\' {
        escaped = true
      } else if c == '"' {
        quoted = false
      }
    } else if c == '"' {
      quoted = true
    } else if c == '(' || c == '[' || c == '{' {
      depth += 1
    } else if c == ')' || c == ']' || c == '}' {
      depth -= 1
      if depth == 0 {
        return i + 1
      }
    }
  }
  text.length()
}

///|
/// The index of the first character at or after `at` that is no space.
fn skip_space(text : Array[Char], at : Int32) -> Int32 {
  let mut i = at
  while i < text.length() &&
        (text[i] == ' ' || text[i] == '\n' || text[i] == '\t') {
    i += 1
  }
  i
}

///|
/// What each call of `name` in `text` is given: its arguments in
/// parentheses and its trailing closure, either or both.
fn uses(text : Array[Char], name : String) -> Array[String] {
  places(text, name, whole=true).filter_map(at => {
    let mut i = skip_space(text, at + name.length())
    let start = i
    if i < text.length() && text[i] == '(' {
      i = skip_space(text, group_end(text, i))
    }
    if i < text.length() && text[i] == '{' {
      i = group_end(text, i)
    }
    if i == start {
      None
    } else {
      Some(String::from_array(text[start:i]))
    }
  })
}

///|
/// The identifier that starts at `text[at]`, empty when none does.
fn ident_at(text : Array[Char], at : Int32) -> String {
  let mut end = at
  while end < text.length() && word(text[end]) {
    end += 1
  }
  String::from_array(text[at:end])
}

///|
/// The actions the scenario `id` sends, `.send(.<action>…)` in its steps,
/// each once, in order; none when no source declares it.
fn sent_actions(sources : Array[Array[Char]], id : String) -> Array[String] {
  let found = []
  for text in sources {
    for call in uses(text, "Scenario") {
      let args = call.to_array()
      let first = skip_space(args, 1)
      guard String::from_array(args[first:]).has_prefix("\"\{id}\"") else {
        continue
      }
      for at in places(args, ".send(", whole=false) {
        let i = skip_space(args, at + 6)
        guard i < args.length() && args[i] == '.' else { continue }
        let action = ident_at(args, i + 1)
        if action != "" && !found.contains(action) {
          found.push(action)
        }
      }
    }
  }
  found
}

///|
/// The state's fields the reducer's case of each of `actions` reads or
/// changes, each once: each `state.<field>` up to the next case, then each
/// member it changes on a copy (`items[index].days = 0`, `days`;
/// `items[index].done.toggle()`, `done`), which a view's trigger names as
/// `item.days`. A field it only reads widens
/// what a trigger may name, so it costs a warning, never makes one.
fn case_fields(
  sources : Array[Array[Char]],
  actions : Array[String],
) -> Array[String] {
  let found = []
  for text in sources {
    for action in actions {
      for at in places(text, "case .\{action}", whole=true) {
        let rest = text[at + 6 + action.length():].to_owned()
        // The next case starts its line: a `guard case .x` inside is none.
        let ends = (places(rest, "case .", whole=false) +
        places(rest, "default:", whole=false)).filter(p => {
          let mut i = p - 1
          while i >= 0 && (rest[i] == ' ' || rest[i] == '\t') {
            i -= 1
          }
          i < 0 || rest[i] == '\n'
        })
        let end = ends.fold(init=rest.length(), Int32::min)
        let body = rest[:end].to_owned()
        let read = places(body, "state.", whole=false).map(s => {
          ident_at(body, s + 6)
        })
        for field in read + changed_members(body) {
          if field != "" && !found.contains(field) {
            found.push(field)
          }
        }
      }
    }
  }
  found
}

///|
/// Each member `body` changes, in order: `<value>.<member>`, the receiver
/// ending in an identifier, `]` or `)`, so an enum case (`= .loaded(items)`)
/// is none, and what follows the member a change of it (`changed_at`). An
/// optional member changed through (`quote?.agreed = …`, `quote!.agreed = …`)
/// is changed too, as is the member after it.
fn changed_members(body : Array[Char]) -> Array[String] {
  places(body, ".", whole=false).filter_map(at => {
    guard at > 0 &&
      (
        word(body[at - 1]) ||
        body[at - 1] == ']' ||
        body[at - 1] == ')' ||
        unwraps(body, at - 1)
      ) else {
      return None
    }
    let field = ident_at(body, at + 1)
    guard field != "" && changed_at(body, at + 1 + field.length()) else {
      return None
    }
    Some(field)
  })
}

///|
/// Whether what follows the member that ends at `body[at]`, past its
/// subscripts and optional chains, changes it: `=`, a compound assignment
/// (`+=`, `-=`, `*=`, `/=`) or a call of a mutating method.
fn changed_at(body : Array[Char], at : Int32) -> Bool {
  let mut i = at
  while i < body.length() {
    if body[i] == '[' {
      i = group_end(body, i)
    } else if unwraps(body, i) {
      if mutates(body, i + 2) {
        return true
      }
      i += 2
      i += ident_at(body, i).length()
    } else {
      break
    }
  }
  i = skip_space(body, i)
  guard i < body.length() else { return false }
  if body[i] == '.' {
    return mutates(body, i + 1)
  }
  if body[i] == '+' || body[i] == '-' || body[i] == '*' || body[i] == '/' {
    i += 1
  }
  i < body.length() &&
  body[i] == '=' &&
  (i + 1 >= body.length() || body[i + 1] != '=')
}

///|
/// The mutating methods of Swift's own values (arrays, sets, dictionaries,
/// strings, numbers, `Bool`) and Foundation's. An app's own are not read.
let mutating_methods : Array[String] = [
  "addTimeInterval", "append", "formIntersection", "formSymmetricDifference", "formUnion",
  "insert", "merge", "move", "negate", "popFirst", "popLast", "remove", "removeAll",
  "removeFirst", "removeLast", "removeSubrange", "removeValue", "replaceSubrange",
  "reverse", "round", "shuffle", "sort", "subtract", "swapAt", "toggle", "update",
  "updateValue",
]

///|
/// Whether a call of one of `mutating_methods`, its arguments or its
/// trailing closure after it, starts at `text[at]`.
fn mutates(text : Array[Char], at : Int32) -> Bool {
  let name = ident_at(text, at)
  let next = skip_space(text, at + name.length())
  mutating_methods.contains(name) &&
  next < text.length() &&
  (text[next] == '(' || text[next] == '{')
}

///|
/// Whether `text[at]` reaches into an optional, the `?` of `?.` or the `!`
/// of `!.`.
fn unwraps(text : Array[Char], at : Int32) -> Bool {
  at + 1 < text.length() &&
  (text[at] == '?' || text[at] == '!') &&
  text[at + 1] == '.'
}
