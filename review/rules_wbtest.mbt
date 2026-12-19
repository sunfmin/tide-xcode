///|
test "help names each rule's severity first and every catalog entry it rests on" {
  for rule in Rule::all() {
    let help = @help.Table::help(rule)
    let severity = match rule.severity() {
      Error => "Error."
      Warning => "Warning"
      Review => "Review"
    }
    assert_true(help.has_prefix(severity), msg=@help.Table::code(rule))
    for id in rule.guidance() {
      assert_true(help.contains(id), msg="\{@help.Table::code(rule)}: \{id}")
    }
  }
}

///|
test "every taste rule cites a taste entry of the catalog checkable from captures or code" {
  let catalog = @design.catalog()
  for rule in Rule::all() {
    guard @help.Table::help(rule).contains("taste") else { continue }
    assert_true(
      rule
      .guidance()
      .iter()
      .any(id => catalog.iter().any(e => e.id() == id && e.kind() is Taste)),
      msg=@help.Table::code(rule),
    )
  }
}

///|
test "the help of contrast says a finding on an element of no semantic id quotes its words" {
  assert_true(
    @help.Table::help(Contrast).contains(
      "one of no semantic id, its host's (its role numbered, `text-5`, which stands for other texts in other captures), by its words too, its first capture's",
    ),
  )
}
