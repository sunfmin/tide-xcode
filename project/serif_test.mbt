///|
test "serif_warning: one line names each locale the system's serif draws in its sans, by script, on the app's platforms" {
  let warned = (locales : FixedArray[String], platforms) => {
    @project.serif_warning(locales, platforms)
  }
  // Latin, Greek, Cyrillic, Hebrew and Japanese have one everywhere.
  assert_eq(warned(["en", "el", "ru", "he", "ja"], [IOS, MacOS]), None)
  guard warned(["en", "hyw", "el", "ar-EG"], [MacOS]) is Some(line) else {
    fail("no warning")
  }
  assert_true(line.contains("`hyw`, `ar-EG`") && !line.contains("`el`"))
  assert_true(line.contains("`tide-xcode help scripts`"), msg=line)
  // Chinese and Korean have one on the Mac alone.
  assert_eq(warned(["ko", "zh-Hant"], [MacOS]), None)
  assert_true(warned(["ko"], [IPadOS, MacOS]) is Some(_))
  assert_true(warned(["zh-Hant"], [IOS]) is Some(_))
  // The script a locale names is before its language's; a variety Foundation
  // has no data for is written as the language it has.
  assert_true(warned(["uz-Arab"], [MacOS]) is Some(_))
  assert_eq(warned(["az", "pa-Latn"], [MacOS]), None)
  assert_true(warned(["arz"], [MacOS]) is Some(_))
}
