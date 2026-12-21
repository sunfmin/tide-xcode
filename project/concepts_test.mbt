///|
/// A tea shelf's concepts, each with all eight fields and the capture of its
/// sketched first screen, judged on words and sketches in both orders by a
/// call that wrote none of them.
let shelf_concepts : String =
  #|# Design plan
  #|
  #|## Concepts
  #|
  #|A. The kettle's thermometer.
  #|- Copies: a kitchen thermometer's scale, cool green to boiling red.
  #|- First screen: the whole shelf as ticks on one scale, hottest first.
  #|- Visual: the scale's gradient, a brew's own short bar in its colour.
  #|- Colour: heat, one meaning, how hot the water is.
  #|- Type: title 3 bold tabular for a temperature, body for a name.
  #|- Signature interaction: a row opened shows its water and steep first.
  #|- Core tasks: find how hot the water is, see the steep, add a tea.
  #|- Follows: Apple's Weather list, its leading figure and range bar.
  #|- Sketch: `design/sketches/a.png`
  #|
  #|B. A tin shelf.
  #|- Copies: the tins on a kitchen shelf, each with its label.
  #|- First screen: a grid of drawn tins, one for each tea.
  #|- Visual: drawn tins, each in the colour of its kind.
  #|- Colour: the kind of tea, green, black, oolong and white.
  #|- Type: a caption under each tin and a large title.
  #|- Signature interaction: a tin tapped lifts its lid with a haptic.
  #|- Core tasks: see what is in the tins, add a tin, open one.
  #|- Follows: Apple Books' grid of covers, its shelf of fronts.
  #|- Sketch: `design/sketches/b.png`
  #|
  #|C. The kettle alone.
  #|- Copies: a variable-temperature kettle's dial and its readout.
  #|- First screen: one large readout, the temperature of the brew chosen.
  #|- Visual: the dial's arc, filled to the brew's temperature.
  #|- Colour: the dial's fill, from cool to hot, one meaning.
  #|- Type: a hero numeral in monospaced digits, a caption under it.
  #|- Signature interaction: turning the dial steps through brews with a tick.
  #|- Core tasks: choose a brew, read its temperature, read its steep.
  #|- Follows: Dropset's one readout, its single number at hero size.
  #|- Sketch: `design/sketches/c.png`
  #|
  #|Judged by: a fresh call of the reviewer that wrote none of them, given the words and the sketches, labels shuffled, both orders.
  #|- A against B: A, then A. Tins say what a person owns, not how hot its water is.
  #|- A against C: A, then A. One value at a time hides the rest of the shelf.
  #|- B against C: B, then C. A tie: each answers a question the brief asks less.
  #|- B lost: tins say what a person owns, not how hot its water is.
  #|- C lost: one value at a time hides the rest of the shelf.
  #|- Built: A, its sketch `design/sketches/a.png`, with B's drawn tins as its rows' glyphs.
  #|
  #|## Core tasks
  #|

///|
/// The shelf's sketches, as its project holds them.
let all_drawn : Array[String] = [
  "design/sketches/a.png", "design/sketches/b.png", "design/sketches/c.png",
]

///|
test "a plan whose concepts are three, each whole and judged in both orders, passes" {
  assert_eq(@project.concept_problems(shelf_concepts, drawn=all_drawn), [])
}

///|
test "the starter's plan writes its concepts whole, each pair judged in both orders" {
  assert_eq(
    @project.concept_problems(@project.template_text(@project.plan_path), drawn=[]),
    [],
  )
}

///|
test "a concept missing a field is refused, naming the concept and the field" {
  // Vedi's C, which had no colour.
  let plan = shelf_concepts.replace(
    old="- Colour: the dial's fill, from cool to hot, one meaning.\n",
    new="",
  )
  let found = @project.concept_problems(plan, drawn=all_drawn)
  assert_eq(found.length(), 1)
  assert_true(found[0].contains("concept C"), msg=found[0])
  assert_true(found[0].contains("`Colour:`"), msg=found[0])
}

///|
test "a field of fewer than five words is a stub, refused as missing" {
  let plan = shelf_concepts.replace(
    old="- First screen: a grid of drawn tins, one for each tea.",
    new="- First screen: a grid of tins.",
  )
  let found = @project.concept_problems(plan, drawn=all_drawn)
  assert_eq(found.length(), 1)
  assert_true(found[0].contains("concept B"), msg=found[0])
  assert_true(found[0].contains("`First screen:`"), msg=found[0])
  assert_true(found[0].contains("4 words"), msg=found[0])
}

///|
test "fewer than three concepts, or no Concepts, is refused" {
  let two = shelf_concepts
    .split("C. The kettle alone.")
    .next()
    .unwrap()
    .to_owned() +
    "\n## Core tasks\n"
  assert_true(
    @project.concept_problems(two, drawn=all_drawn)
    .iter()
    .any(p => p.contains("2 concepts")),
  )
  let none = @project.concept_problems(
    "# Design plan\n\n## Core tasks\n",
    drawn=all_drawn,
  )
  assert_eq(none.length(), 1)
  assert_true(none[0].contains("`## Concepts`"), msg=none[0])
}

///|
test "a comparison with no judge, a pair unjudged or one order missing is refused" {
  let unjudged = shelf_concepts.replace(
    old="Judged by: a fresh call of the reviewer that wrote none of them, given the words and the sketches, labels shuffled, both orders.\n",
    new="",
  )
  let found = @project.concept_problems(unjudged, drawn=all_drawn)
  assert_eq(found.length(), 1)
  assert_true(found[0].contains("`Judged by:`"), msg=found[0])
  let pair = shelf_concepts.replace(
    old="- A against C: A, then A. One value at a time hides the rest of the shelf.\n",
    new="",
  )
  let found = @project.concept_problems(pair, drawn=all_drawn)
  assert_eq(found.length(), 1)
  assert_true(found[0].contains("A against C"), msg=found[0])
  let once = shelf_concepts.replace(
    old="- A against B: A, then A.",
    new="- A against B: A.",
  )
  let found = @project.concept_problems(once, drawn=all_drawn)
  assert_eq(found.length(), 1)
  assert_true(found[0].contains("both orders"), msg=found[0])
  let reasonless = shelf_concepts.replace(
    old="- B against C: B, then C. A tie: each answers a question the brief asks less.",
    new="- B against C: B, then C.",
  )
  let found = @project.concept_problems(reasonless, drawn=all_drawn)
  assert_eq(found.length(), 1)
  assert_true(found[0].contains("reason"), msg=found[0])
}

///|
test "an app's own concepts with no sketch of their first screens are refused, each concept named" {
  let plan = shelf_concepts
    .replace(old="- Sketch: `design/sketches/a.png`\n", new="")
    .replace(old="- Sketch: `design/sketches/b.png`\n", new="")
    .replace(old="- Sketch: `design/sketches/c.png`\n", new="")
  let found = @project.concept_problems(plan, drawn=all_drawn)
  assert_eq(found.length(), 3, msg=found.join(" | "))
  for i, letter in ["A", "B", "C"] {
    assert_true(found[i].contains("concept \{letter}"), msg=found[i])
    assert_true(found[i].contains("`Sketch:`"), msg=found[i])
  }
}

///|
test "a sketch the project does not hold, or not a PNG, is refused, naming its path" {
  let found = @project.concept_problems(shelf_concepts, drawn=[
    "design/sketches/a.png", "design/sketches/c.png",
  ])
  assert_eq(found.length(), 1, msg=found.join(" | "))
  assert_true(found[0].contains("concept B"), msg=found[0])
  assert_true(found[0].contains("design/sketches/b.png"), msg=found[0])
  let jpeg = shelf_concepts.replace(
    old="`design/sketches/c.png`",
    new="`design/sketches/c.jpg`",
  )
  let found = @project.concept_problems(
    jpeg,
    drawn=[..all_drawn, "design/sketches/c.jpg"],
  )
  assert_eq(found.length(), 1, msg=found.join(" | "))
  assert_true(found[0].contains("concept C"), msg=found[0])
}

///|
test "a judge's record that does not say it saw the sketches is refused" {
  let words_alone = shelf_concepts.replace(
    old="given the words and the sketches, ",
    new="",
  )
  let found = @project.concept_problems(words_alone, drawn=all_drawn)
  assert_eq(found.length(), 1, msg=found.join(" | "))
  assert_true(found[0].contains("`Judged by:`"), msg=found[0])
  assert_true(found[0].contains("sketch"), msg=found[0])
}

///|
test "a concept of a project of several platforms names a sketch on the first display of each" {
  let platforms : Array[@design.Platform] = [IPadOS, MacOS]
  let found = @project.concept_problems(
    shelf_concepts,
    drawn=all_drawn,
    platforms~,
  )
  assert_eq(found.length(), 3, msg=found.join(" | "))
  for i, letter in ["A", "B", "C"] {
    assert_true(
      found[i].contains("concept \{letter} names 1 sketch"),
      msg=found[i],
    )
    assert_true(found[i].contains("iPadOS, macOS"), msg=found[i])
  }
  let each = shelf_concepts
    .replace(
      old="- Sketch: `design/sketches/a.png`",
      new="- Sketch: `design/sketches/a-ipad-13.png`, `design/sketches/a-mac.png`",
    )
    .replace(
      old="- Sketch: `design/sketches/b.png`",
      new="- Sketch: `design/sketches/b-ipad-13.png`, `design/sketches/b-mac.png`",
    )
    .replace(
      old="- Sketch: `design/sketches/c.png`",
      new="- Sketch: `design/sketches/c-ipad-13.png`, `design/sketches/c-mac.png`",
    )
  let drawn = ["a", "b", "c"]
    .map(l => {
      ["design/sketches/\{l}-ipad-13.png", "design/sketches/\{l}-mac.png"]
    })
    .fold(init=[], (all, two) => [..all, ..two])
  assert_eq(@project.concept_problems(each, drawn~, platforms~), [])
  // A capture named but not held is refused by its path, the rest kept.
  let found = @project.concept_problems(
    each,
    drawn=drawn.filter(p => p != "design/sketches/b-mac.png"),
    platforms~,
  )
  assert_eq(found.length(), 1, msg=found.join(" | "))
  assert_true(found[0].contains("design/sketches/b-mac.png"), msg=found[0])
}
