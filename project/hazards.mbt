///|
/// Something in a project's sources its platform's host is known not to
/// draw, found before any host runs: the file and line, what it is, and
/// what to write in its place.
#derive(Eq, Debug, ToJson)
pub(all) struct Hazard {
  file : String
  line : Int32
  warning : String
  fix : String
}

///|
/// The hazards of the Swift sources `files`, each `(path, text)`, of a
/// project on `platforms`: on iOS or iPadOS, each `Stepper` written inside a
/// `Form`'s braces, as iOS's SwiftUI on the Mac overflows the main thread's
/// stack drawing one and ends the iOS host's app (ADR 0021). What is in a
/// `//` comment is not read.
pub fn hazards(
  platforms : Array[@design.Platform],
  files : Array[(String, String)],
) -> Array[Hazard] {
  guard platforms.iter().any(p => p != MacOS) else { return [] }
  let found = []
  for file in files {
    let (path, text) = file
    // The depth of the outermost open `Form`'s braces.
    let mut form : Int32? = None
    let mut depth = 0
    let mut form_next = false
    for i, raw in text.split("\n").to_array() {
      let line = match raw.find("//") {
        Some(at) => raw[:at]
        None => raw
      }
      let chars = line.to_array()
      let mut named = false
      let mut j = 0
      while j < chars.length() {
        let c = chars[j]
        if ident(c) && !c.is_ascii_digit() {
          let from = j
          while j < chars.length() && ident(chars[j]) {
            j += 1
          }
          let word = String::from_array(chars[from:j])
          let mut next = j
          while next < chars.length() && chars[next] == ' ' {
            next += 1
          }
          let opens = next < chars.length() &&
            (chars[next] == '{' || chars[next] == '(')
          if word == "Form" && opens {
            form_next = true
          } else if word == "Stepper" && opens && form is Some(_) && !named {
            named = true
            found.push({
              file: path,
              line: i + 1,
              warning: "a `Stepper` inside a `Form`: iOS's SwiftUI on the Mac overflows the main thread's stack drawing it, so the iOS host's app ends on this screen and its scenario is left uncovered (ADR 0021)",
              fix: "put two buttons in its place, a − and a + beside the value (`Button { value -= 1 } label: { Image(systemName: \"minus\") }`), or move the Stepper out of the Form",
            })
          }
          continue
        }
        if c == '{' {
          depth += 1
          if form_next {
            if form is None {
              form = Some(depth)
            }
            form_next = false
          }
        } else if c == '}' {
          if form == Some(depth) {
            form = None
          }
          depth -= 1
        }
        j += 1
      }
    }
  }
  found
}

///|
/// Whether `c` may be in a Swift identifier.
fn ident(c : Char) -> Bool {
  c.is_ascii_alphabetic() || c.is_ascii_digit() || c == '_'
}
