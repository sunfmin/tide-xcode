///|
test "unserved: a locale the platform has no data for is named, with the nearest it has" {
  assert_eq(@project.unserved(["en", "de", "ar-EG", "zh-Hans", "deu"]), [])
  // By its language, whatever its script and region.
  assert_eq(@project.unserved(["en", "arz", "arz-Arab-EG", "tlh"]), [
    { locale: "arz", nearest: Some("ar-EG"), },
    { locale: "arz-Arab-EG", nearest: Some("ar-EG"), },
    { locale: "tlh", nearest: None, },
  ])
  let said = @project.unserved(["arz", "tlh"]).map(u => u.warning())
  for w in said {
    assert_true(w.contains("dates and numbers are written as English"), msg=w)
    assert_true(w.contains("left to right"), msg=w)
  }
  assert_true(said[0].contains("`arz`") && said[0].contains("`ar-EG`"))
}
