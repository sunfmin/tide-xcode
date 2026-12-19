///|
/// The words of a plan line that answers a signature interaction with no
/// haptic, its reason after them (ADR 0096).
pub let no_haptic : String = "No haptic, because"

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
  let fields = []
  for action in actions {
    for field in assigned_fields(all, action) {
      if !fields.contains(field) {
        fields.push(field)
      }
    }
  }
  // Where no reducer case tells it, the action's name stands for its state.
  let names = if fields.is_empty() { actions } else { fields }
  let answered = plan.split("\n").any(l => l.contains(no_haptic))
  let felt = answered ||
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
    "the signature interaction's scenario `\{scenario}` sends \{sent}, which changes \{state}, and no view gives that change \{lacks.join(", nor ")} (`tide-xcode help design`, \"Signature interaction\")",
  ]
}

///|
/// Each place `what` starts in `text` that no identifier character runs
/// into from before, nor, when `whole`, from after.
fn places(text : Array[Char], what : String, whole~ : Bool) -> Array[Int32] {
  let w = what.to_array()
  let found = []
  for i in 0..<(text.length() - w.length() + 1) {
    let mut same = true
    for j in 0..<w.length() {
      if text[i + j] != w[j] {
        same = false
        break
      }
    }
    guard same else { continue }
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
/// The calls that change the value they are made on.
let mutating : Array[String] = [
  "append", "insert", "remove", "removeAll", "removeFirst", "removeLast", "toggle",
  "sort", "reverse", "shuffle", "formUnion", "subtract",
]

///|
/// The state's fields the reducer's `case .<action>` changes: each
/// `state.<field>` assigned, compound-assigned or called a mutating method
/// on, through any member or subscript, up to the next case.
fn assigned_fields(
  sources : Array[Array[Char]],
  action : String,
) -> Array[String] {
  let found = []
  for text in sources {
    for at in places(text, "case .\{action}", whole=true) {
      // Its body runs to the next case of the switch.
      let rest = text[at + 6 + action.length():]
      let mut end = rest.length()
      for i in 0..<rest.length() {
        if rest[i] == '\n' {
          let line = String::from_array(
            rest[i + 1:if i + 40 < rest.length() {
              i + 40
            } else {
              rest.length()
            }],
          ).trim_start(chars=" \t")
          if line.has_prefix("case ") ||
            line.has_prefix("default:") ||
            line.has_prefix("@unknown") {
            end = i
            break
          }
        }
      }
      let body = rest[:end].to_owned()
      for s in places(body, "state.", whole=false) {
        let field = ident_at(body, s + 6)
        guard field != "" else { continue }
        let mut i = s + 6 + field.length()
        let mut last = field
        while i < body.length() {
          let c = body[i]
          if c == '.' {
            last = ident_at(body, i + 1)
            i += 1 + last.length()
          } else if c == '[' {
            i = group_end(body, i)
          } else if c == '?' ||
            (c == '!' && i + 1 < body.length() && body[i + 1] != '=') {
            i += 1
          } else {
            break
          }
        }
        let j = skip_space(body, i)
        let next = String::from_array(body[j:])
        let changed = (next.has_prefix("=") && !next.has_prefix("==")) ||
          ["+=", "-=", "*=", "/="].iter().any(op => next.has_prefix(op)) ||
          (next.has_prefix("(") && last != field && mutating.contains(last))
        if changed && !found.contains(field) {
          found.push(field)
        }
      }
    }
  }
  found
}
