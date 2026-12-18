///|
/// The fields every concept of the plan's `## Concepts` names, each on a
/// `- <field>: ` line of its own (ADR 0083, ADR 0089).
pub let concept_fields : Array[String] = [
  "Copies", "First screen", "Visual", "Colour", "Type", "Signature interaction",
  "Core tasks", "Follows",
]

///|
/// The fewest words a concept's field or a pair's reason holds: fewer is a
/// sketch, written to lose, and counts as missing.
let fewest_words = 5

///|
fn words(text : String) -> Int32 {
  text.split(" ").filter(w => w.trim(chars="\t") != "").count()
}

///|
/// A concept heading's letter, `A. The kettle's thermometer.` gives `A`.
fn concept_letter(line : String) -> String? {
  let chars = line.to_array()
  if chars.length() >= 3 &&
    chars[0] >= 'A' &&
    chars[0] <= 'Z' &&
    chars[1] == '.' &&
    chars[2] == ' ' {
    Some(chars[0].to_string())
  } else {
    None
  }
}

///|
/// Whether `line` is the judge's record of a pair, `- A against B: …`.
fn judge_line(line : String) -> Bool {
  let chars = line.to_array()
  chars.length() > 13 &&
  line.has_prefix("- ") &&
  chars[2] >= 'A' &&
  chars[2] <= 'Z' &&
  line[3:].has_prefix(" against ")
}

///|
/// What the design plan's concepts lack, each a sentence naming one thing
/// and what it may be (ADR 0089): 3 to 5 concepts, each naming every one of
/// `concept_fields` in five words or more, then a `Judged by:` line and, for
/// each pair, `- X against Y: <winner shown X first>, then <winner shown Y
/// first>. <reason>`.
pub fn concept_problems(plan : String) -> Array[String] {
  let how = "`tide-xcode help design`, \"Concepts\""
  guard section(plan, "## Concepts") is Some(lines) else {
    return [
      "the design plan has no `## Concepts`: write 3 to 5 concepts that differ in kind before the layout (\{how})",
    ]
  }
  let found = []
  // Each concept's letter and its fields, in order.
  let concepts : Array[(String, Map[String, String])] = []
  let judged = []
  let mut judge = false
  for line in lines {
    if concept_letter(line) is Some(letter) {
      concepts.push((letter, {}))
    } else if line.has_prefix("Judged by:") {
      judge = words(line[10:].to_owned()) >= fewest_words
    } else if judge_line(line) {
      judged.push(line[2:].to_owned())
    } else if line.has_prefix("- ") && !concepts.is_empty() {
      let parts = line[2:].split(": ").map(p => p.to_owned()).collect()
      if parts.length() >= 2 && concept_fields.contains(parts[0]) {
        concepts[concepts.length() - 1].1[parts[0]] = parts[1:]
          .iter()
          .join(": ")
      }
    }
  }
  if concepts.length() < 3 || concepts.length() > 5 {
    found.push(
      "the design plan's `## Concepts` holds \{concepts.length()} concepts: write 3 to 5 that differ in kind, each a line `<letter>. <its analogy>` and its fields (\{how})",
    )
  }
  for concept in concepts {
    let (letter, fields) = concept
    for field in concept_fields {
      match fields.get(field) {
        None =>
          found.push(
            "concept \{letter} names no `\{field}:`: every concept names all \{concept_fields.length()} fields, a line `- \{field}: …` apiece, as fully as the one you prefer (\{how})",
          )
        Some(text) if words(text) < fewest_words =>
          found.push(
            "concept \{letter}'s `\{field}:` is \{words(text)} words, a sketch: say it in \{fewest_words} or more, as fully as the concept you prefer",
          )
        Some(_) => ()
      }
    }
  }
  if concepts.length() < 2 {
    return found
  }
  if !judge {
    found.push(
      "the design plan's concepts name no `Judged by:`: the pairs are judged by a fresh call that wrote none of them, its labels shuffled, in both orders, and the line names that call (\{how})",
    )
  }
  for i in 0..<concepts.length() {
    for j in (i + 1)..<concepts.length() {
      let x = concepts[i].0
      let y = concepts[j].0
      let record = judged
        .iter()
        .find_first(l => {
          l.has_prefix("\{x} against \{y}: ") ||
          l.has_prefix("\{y} against \{x}: ")
        })
      guard record is Some(record) else {
        found.push(
          "the judge's record holds no line for \{x} against \{y}: add `- \{x} against \{y}: <the winner shown \{x} first>, then <the winner shown \{y} first>. <the judge's reason>`",
        )
        continue
      }
      let (first, second) = if record.has_prefix("\{x} against") {
        (x, y)
      } else {
        (y, x)
      }
      let after = record["\{first} against \{second}: ".length():].to_owned()
      let (orders, reason) = match after.find(". ") {
        Some(at) => (after[:at].to_owned(), after[at + 2:].to_owned())
        None => (after.trim_end(chars=".").to_owned(), "")
      }
      let winners = orders.split(", then ").map(w => w.to_owned()).collect()
      if winners.length() != 2 ||
        !winners.iter().all(w => w == first || w == second) {
        found.push(
          "the judge's record of \{first} against \{second} gives no winner in both orders: write `\{first}, then \{second}`-like, the winner shown \{first} first, then the winner shown \{second} first",
        )
      } else if words(reason) < fewest_words {
        found.push(
          "the judge's record of \{first} against \{second} gives no reason: end it with the judge's own reason in a line, \{fewest_words} words or more",
        )
      }
    }
  }
  found
}
