///|
/// The fields every concept of the plan's `## Concepts` names, each on a
/// `- <field>: ` line of its own (ADR 0083, ADR 0089).
let concept_fields : Array[String] = [
  "Copies", "First screen", "Visual", "Colour", "Type", "Signature interaction",
  "Core tasks", "Follows",
]

///|
/// The field of a concept naming the capture of its sketched first screen, a
/// PNG the project holds under `sketches_dir` (ADR 0115).
let sketch_field : String = "Sketch"

///|
/// Where a project keeps its concepts' sketches, each a PNG.
pub let sketches_dir : String = "design/sketches"

///|
/// The fewest words a concept's field or a pair's reason holds: fewer is a
/// stub, written to lose, and counts as missing.
let fewest_words = 5

///|
fn words(text : String) -> Int32 {
  text.split(" ").filter(w => w.trim(chars="\t") != "").count()
}

///|
/// The text inside each pair of backticks of `text`, in order; with none,
/// the whole of it, but a closing full stop.
fn backticked(text : String) -> Array[String] {
  let parts = text.split("`").map(p => p.to_owned()).collect()
  if parts.length() == 1 {
    let whole = text.trim(chars=" .").to_owned()
    return if whole == "" { [] } else { [whole] }
  }
  let found = []
  for i in 0..<parts.length() {
    if i % 2 == 1 && i + 1 < parts.length() && parts[i].trim() != "" {
      found.push(parts[i].trim().to_owned())
    }
  }
  found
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
/// The judge's record of `x` and `y` among the plan's `bullets`, in the
/// order it names them, and what follows its `: `.
fn pair_record(
  bullets : Array[String],
  x : String,
  y : String,
) -> (String, String, String)? {
  for bullet in bullets {
    for pair in [(x, y), (y, x)] {
      let prefix = "\{pair.0} against \{pair.1}: "
      if bullet.has_prefix(prefix) {
        return Some((pair.0, pair.1, bullet[prefix.length():].to_owned()))
      }
    }
  }
  None
}

///|
/// What the design plan's concepts lack, each a sentence naming one thing
/// and what it may be (ADR 0089): 3 to 5 concepts, each naming every one of
/// `concept_fields` in five words or more, then a `Judged by:` line and, for
/// each pair, `- X against Y: <winner shown X first>, then <winner shown Y
/// first>. <reason>`. Once the Brief is the app's own (ADR 0115), each
/// concept names `- Sketch: `<png>``, one of `drawn` (the files under
/// `sketches_dir`), one apiece for each of `platforms`, the project's, its
/// first screen on that platform's first display (ADR 0117), and `Judged
/// by:` says the call saw the sketches.
pub fn concept_problems(
  plan : String,
  drawn~ : Array[String],
  platforms~ : Array[@design.Platform] = [],
) -> Array[String] {
  let how = "`tide-xcode help design`, \"Concepts\""
  guard section(plan, "## Concepts") is Some(lines) else {
    return [
      "the design plan has no `## Concepts`: write 3 to 5 concepts that differ in kind before the layout (\{how})",
    ]
  }
  let found = []
  // Each concept's letter and its fields, in order.
  let concepts : Array[(String, Map[String, String])] = []
  let judged : Array[String] = []
  let mut judge = false
  let mut judge_saw = false
  for line in lines {
    if concept_letter(line) is Some(letter) {
      concepts.push((letter, {}))
    } else if line.has_prefix("Judged by:") {
      judge = words(line[10:].to_owned()) >= fewest_words
      judge_saw = line.to_lower().contains("sketch")
    } else if line.has_prefix("- ") {
      let bullet = line[2:].to_owned()
      judged.push(bullet)
      if bullet.find(": ") is Some(at) && !concepts.is_empty() {
        concepts[concepts.length() - 1].1[bullet[:at].to_owned()] = bullet[at +
        2:].to_owned()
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
            "concept \{letter}'s `\{field}:` is \{words(text)} words, a stub: say it in \{fewest_words} or more, as fully as the concept you prefer",
          )
        Some(_) => ()
      }
    }
  }
  let sketched = own_brief(plan)
  if sketched {
    for concept in concepts {
      let (letter, fields) = concept
      // The paths the field names, each in backticks.
      match fields.get(sketch_field).map(backticked) {
        None | Some([]) =>
          found.push(
            "concept \{letter} names no `\{sketch_field}:`: sketch each concept's first screen, `list-loaded`, as throwaway SwiftUI, draw it in a draft on the first display of each platform the project targets, and name each capture, a line `- \{sketch_field}: `\{sketches_dir}/\{letter.to_lower()}.png`` (\{how})",
          )
        Some(paths) => {
          for path in paths {
            if !path.has_suffix(".png") || !drawn.contains(path) {
              found.push(
                "concept \{letter}'s sketch `\{path}` is no PNG the project holds under `\{sketches_dir}/`: copy the draft's capture of its first screen there, or name the one it is (\{how})",
              )
            }
          }
          if paths.length() < platforms.length() {
            let names = platforms.map(p => p.name()).join(", ")
            found.push(
              "concept \{letter} names \{paths.length()} sketch of its first screen for the project's \{platforms.length()} platforms (\{names}): draw it on the first display of each, in one draft, and name every capture on its `\{sketch_field}:` line, so it is judged at each width it ships at (\{how})",
            )
          }
        }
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
  } else if sketched &&
    !judge_saw &&
    concepts.iter().any(c => c.1.contains(sketch_field)) {
    found.push(
      "the design plan's `Judged by:` does not say the call saw the sketches: give it each pair's sketches beside their words, and say so on the line (\{how})",
    )
  }
  for i in 0..<concepts.length() {
    for j in (i + 1)..<concepts.length() {
      let x = concepts[i].0
      let y = concepts[j].0
      let found_record = pair_record(judged, x, y)
      guard found_record is Some((first, second, after)) else {
        found.push(
          "the judge's record holds no line for \{x} against \{y}: add `- \{x} against \{y}: <the winner shown \{x} first>, then <the winner shown \{y} first>. <the judge's reason>`",
        )
        continue
      }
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
