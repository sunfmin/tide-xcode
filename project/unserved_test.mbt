///|
test "locale_warnings: a locale the platform has no data for is named, with what falls back and the nearest it has" {
  assert_eq(@project.locale_warnings(["en", "de", "ar-EG", "zh-Hans", "deu"]), [])
  // By its language, whatever its script and region.
  let falls = "its dates and numbers are written as English and its screens laid out left to right, whatever its script"
  assert_eq(@project.locale_warnings(["en", "arz-Arab-EG", "tlh"]), [
    "the platform has no data for the locale `arz-Arab-EG`: \{falls}; `ar-EG` is the nearest the platform has data for: name it in place of `arz-Arab-EG` for its dates, numbers and direction",
    "the platform has no data for the locale `tlh`: \{falls}; keep it if that suits the language, or name a locale the platform has data for",
  ])
}
