///|
/// Metok's `detail.note`, in Tibetan.
let tibetan : String = "གསེག་མ་མཐོ་པོའི་བྲག་བར་དུ་ཁེར་རྐྱང་སྐྱེ།"

///|
/// The texts of Metok's opened flower on the Mac, in `words`: three labels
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
  [..labels, note]
}

///|
/// The keys of the `script_size` findings on Metok's opened flower on the
/// Mac, in English at 13 pt and in Tibetan at `points`, with the captures
/// each fired in.
fn script_size(
  points : Double,
  platform~ : String = "macOS",
  english~ : Bool = true,
) -> Array[(String, Array[String])] raise {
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
  @review.run(e.captures(), [], system())
  .filter(f => f.finding().key().has_prefix("script_size:"))
  .map(f => (f.finding().key(), f.captures()))
}

///|
test "script_size: Metok's Tibetan on the Mac at the English's 13 pt warns, naming the capture and the locale" {
  assert_eq(script_size(13.0), [
    ("script_size:list/detail", ["list/detail@macOS,880x560,light,bo,large"]),
  ])
  let e = evidence("r1", [
    capture(
      "list",
      "detail",
      flower(tibetan, 13.0),
      locale="bo",
      platform="macOS",
      host="macOS",
      size="880x560",
    ),
    capture(
      "list",
      "detail",
      flower("Latin Name", 13.0),
      platform="macOS",
      host="macOS",
      size="880x560",
    ),
  ])
  let said = ToJson::to_json(
    @review.run(e.captures(), [], system()).filter(f => {
      f.finding().key().has_prefix("script_size:")
    })[0].finding(),
  ).stringify()
  for
    words in [
      "\"severity\":\"warning\"", "`bo`", "Tibetan", "13 pt", "`en`", "1.3 times",
      "tide-xcode help design",
    ] {
    assert_true(said.contains(words), msg=said)
  }
}

///|
test "script_size: Tibetan drawn 1.3 times larger on the Mac, as help design says, is no finding, nor English, nor the iPhone" {
  // Body 13 pt at 1.3 times, rounded, as help design's `ScriptSized` draws it.
  assert_eq(script_size(17.0), [])
  // Short of the scale by more than its rounding still warns.
  assert_eq(script_size(14.0).length(), 1)
  // The iPhone's 17 pt body reads well in Tibetan: not judged.
  assert_eq(script_size(13.0, platform="iOS"), [])
  // No capture of Latin text to hold it to: not judged.
  assert_eq(script_size(13.0, english=false), [])
}
