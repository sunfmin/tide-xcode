///|
/// Metok's `detail.note`, in Tibetan.
let tibetan : String = "གསེག་མ་མཐོ་པོའི་བྲག་བར་དུ་ཁེར་རྐྱང་སྐྱེ།"

///|
/// The texts of Metok's opened flower on the Mac, in `words`: the window's
/// title at the 15 pt macOS sets it in, whatever its script, three labels
/// at `points` and a note whose size its host could not tell.
fn flower(words : String, points : Double) -> Array[Map[String, Json]] {
  let labels : Array[Map[String, Json]] = ["text", "text-2", "text-4"].map(id => {
    "id": Json::string(id),
    "role": "text",
    "text": Json::string(words),
    "points": Json::number(points),
  })
  let note : Map[String, Json] = {
    "id": "detail.note",
    "role": "text",
    "text": Json::string(words),
  }
  let title : Map[String, Json] = {
    "id": "navigation-title",
    "role": "text",
    "text": Json::string(words),
    "points": 15.0,
  }
  [title, ..labels, note]
}

///|
/// The `script_size` findings on Metok's opened flower on the Mac, in
/// English at 13 pt and in Tibetan at `points`.
fn script_size(
  points : Double,
  platform~ : String = "macOS",
  english~ : Bool = true,
) -> Array[@review.Found] raise {
  let host = if platform == "macOS" { "macOS" } else { "iOS" }
  let bo = capture(
    "list",
    "detail",
    flower(tibetan, points),
    locale="bo",
    platform~,
    host~,
    size="880x560",
  )
  let en = capture(
    "list",
    "detail",
    flower("Latin Name", 13.0),
    platform~,
    host~,
    size="880x560",
  )
  let e = evidence("r1", if english { [en, bo] } else { [bo] })
  @review.run(e.captures(), [], system()).filter(f => {
    f.finding().key().has_prefix("script_size:")
  })
}

///|
test "script_size: Metok's Tibetan on the Mac at the English's 13 pt warns, naming the capture and the locale" {
  let found = script_size(13.0)
  assert_eq(found.map(f => (f.finding().key(), f.captures())), [
    ("script_size:list/detail", ["list/detail@macOS,880x560,light,bo,large"]),
  ])
  let said = ToJson::to_json(found[0].finding()).stringify()
  for
    words in [
      "\"severity\":\"warning\"", "`bo`", "Tibetan", "13 pt", "`en`", "1.3 times",
      "tide-xcode help scripts",
    ] {
    assert_true(said.contains(words), msg=said)
  }
}

///|
test "script_size: Tibetan drawn 1.3 times larger on the Mac, as help scripts says, is no finding, nor English" {
  // Body 13 pt at 1.3 times, rounded, as help scripts' `ScriptSized` draws it.
  assert_eq(script_size(17.0), [])
  // Short of the scale by more than its rounding still warns.
  assert_eq(script_size(14.0).length(), 1)
  // No capture of Latin text to hold it to: not judged.
  assert_eq(script_size(13.0, english=false), [])
}

///|
test "script_size: the smallest of a capture's sizes, not its largest, is the size it draws" {
  // Tibetan at 12, 13 and 20 pt draws 12 pt at the least, short of 1.3 times English's 13.
  let bo : Array[Map[String, Json]] = [12.0, 13.0, 20.0].mapi((i, p) => {
    "id": Json::string("text-\{i}"),
    "role": "text",
    "text": Json::string(tibetan),
    "points": Json::number(p),
  })
  let host = "macOS"
  let e = evidence("r1", [
    capture(
      "list",
      "detail",
      flower("Latin Name", 13.0),
      platform=host,
      host~,
      size="880x560",
    ),
    capture(
      "list",
      "detail",
      bo,
      locale="bo",
      platform=host,
      host~,
      size="880x560",
    ),
  ])
  let found = @review.run(e.captures(), [], system()).filter(f => {
    f.finding().key().has_prefix("script_size:")
  })
  assert_eq(found.length(), 1)
}

///|
/// The `script_size` findings on Bangchung's list on the iPhone, in
/// English and in Dzongkha: its title at 34 pt and its subtitle at 15 pt in
/// English, at `title` and `subtitle` in Dzongkha.
fn bangchung(title : Double, subtitle : Double) -> Array[@review.Found] raise {
  fn texts(words : String, title : Double, subtitle : Double) {
    [("navigation-title", title), ("list.subtitle", subtitle)].map(t => {
      let (id, points) = t
      let text : Map[String, Json] = {
        "id": Json::string(id),
        "role": "text",
        "text": Json::string(words),
        "points": Json::number(points),
      }
      text
    })
  }
  let size = "393x852"
  let e = evidence("r1", [
    capture("list", "list-loaded", texts("Baskets", 34.0, 15.0), size~),
    capture(
      "list",
      "list-loaded",
      texts(
        "ཚེས་བཅུའི་ཧེ་མ་ ཁ་ཐག་ ༢ ལོག་བསྒྲིགས་དགོ།",
        title, subtitle,
      ),
      locale="dz",
      size~,
    ),
  ])
  @review.run(e.captures(), [], system()).filter(f => {
    f.finding().key().has_prefix("script_size:")
  })
}

///|
test "script_size: Bangchung's Dzongkha on the iPhone at the English's sizes warns; its subtitle 1.3 times larger, its title kept, is no finding" {
  let found = bangchung(34.0, 15.0)
  assert_eq(found.map(f => (f.finding().key(), f.captures())), [
    (
      "script_size:list/list-loaded",
      ["list/list-loaded@iOS,393x852,light,dz,large"],
    ),
  ])
  let said = ToJson::to_json(found[0].finding()).stringify()
  for words in ["`dz`", "15 pt", "on iOS"] {
    assert_true(said.contains(words), msg=said)
  }
  // help scripts' `ScriptSized`: a subheadline's 15 pt at 1.3 times, rounded;
  // a title of 28 pt or more as Latin's.
  assert_eq(bangchung(34.0, 20.0), [])
  // A screen whose smallest text is a title, 28 pt or more, as Metok's list:
  // not judged.
  assert_eq(bangchung(34.0, 34.0), [])
}
