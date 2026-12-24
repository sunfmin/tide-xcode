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

///|
test "locale_warnings: the nearest is of the script the locale names, or its region writes" {
  let nearest = [
    ("nan-Hant", "zh-Hant"),
    ("nan-TW", "zh-Hant"),
    ("nan-Hant-TW", "zh-Hant"),
    ("hak-Hant", "zh-Hant"),
    ("hak-HK", "zh-Hant"),
    ("lzh-Hans", "zh-CN"),
    // The script named wins over the region's.
    ("nan-Hans-TW", "zh-CN"),
    ("gan-Hans", "zh-CN"),
    // With neither named: most who read these are in mainland China, in
    // simplified characters, where the platform takes them to be of too.
    ("nan", "zh-CN"),
    ("hak", "zh-CN"),
    ("fuf-Adlm", "ff-Adlm-GN"),
    ("kxd-Arab", "ms-Arab-BN"),
    // The platform has no Malay of Indonesia in Arabic script.
    ("min-Arab", "ms-Arab-MY"),
    ("min-Latn", "ms-ID"),
    ("uzs-Cyrl", "uz-Cyrl-UZ"),
    ("uzs-Latn", "uz-UZ"),
    ("uzs-Arab", "uz-AF"),
  ]
  let named = nearest.map(n => {
    let warned = @project.locale_warnings([n.0])
    (n.0, warned.map(w => w.split("`").to_array()[3].to_owned()).join(" "))
  })
  assert_eq(named, nearest)
}

///|
test "locale_warnings: a locale in Naskh of a language the system offers in Nastaliq names the one offered, and what is lost" {
  let naskh = "drawn in Naskh, not in the Nastaliq they read"
  assert_eq(@project.locale_warnings(["en", "pa-Arab", "ur-Arab-PK"]), [
    "the system offers no language `pa-Arab`, but `pa-Aran`, the same language and writing: for a person who chose that, the app opens in English, and the words of `pa-Arab` are \{naskh}; name `pa-Aran` in place of `pa-Arab` (`tide-xcode help scripts`)",
    "the system offers no language `ur-Arab-PK`, but `ur`, the same language and writing: for a person who chose that, the words of `ur-Arab-PK` are \{naskh}; name `ur` in place of `ur-Arab-PK` (`tide-xcode help scripts`)",
  ])
  // Punjabi's other writing is no stand-in for the one offered.
  assert_eq(@project.locale_warnings(["en", "pa", "pa-Arab"]).length(), 1)
  let silent : Array[FixedArray[String]] = [
    ["en", "pa-Aran"],
    ["en", "pa-Aran-PK"],
    ["en", "pa"],
    ["en", "ar"],
    ["en", "ur"],
    ["en", "sd-Arab"],
    // Whoever chose the one offered has it.
    ["en", "pa-Arab", "pa-Aran"],
  ]
  for locales in silent {
    assert_eq(@project.locale_warnings(locales), [])
  }
}
