///|
/// The catalog line the tests below vary, as apple.jsonl writes one.
let line : String =
  #|{"id":"AD-900","group":"g","topic":"t","platform":"通用","sourceKind":"指南","method":"人工","guidance":"do","check":"look","url":"https://developer.apple.com/design/x","section":"X · y"}

///|
test "the built catalog reads whole: 231 entries from 78 pages: the survey, the taste entries, iPhone Duo, the bar and a drawing's numbers, acts, gaps and place" {
  // `jq -s '[length, (map(.url | split("#")[0]) | unique | length)]'
  // design/apple.jsonl` answered [142,52] on the survey, [207,67] with taste, [219,69] with iPhone Duo, [227,76] with the bar, [228,77] with a drawing true to its numbers, [229,77] with the acts of its parts, [230,77] with what is gone from it, [231,78] with the place it opens at.
  let entries = @design.catalog()
  assert_eq(@design.problems(), [])
  assert_eq(entries.length(), 231)
  assert_eq(@design.pages(entries), 78)
}

///|
test "recommendations, review requirements and technical restrictions stay apart" {
  // jq counts by sourceKind: 指南 117, 审核 22, 技术 15, 品味 77.
  let entries = @design.catalog()
  assert_eq(@design.select(entries, kind=Recommendation).length(), 117)
  assert_eq(@design.select(entries, kind=ReviewRequirement).length(), 22)
  assert_eq(@design.select(entries, kind=TechnicalRestriction).length(), 15)
  assert_eq(@design.select(entries, kind=Taste).length(), 77)
  assert_eq(
    @design.find(entries, "AD-100").map(e => e.kind()),
    Some(ReviewRequirement),
  )
  assert_eq(
    @design.find(entries, "AD-121").map(e => e.kind()),
    Some(TechnicalRestriction),
  )
}

///|
test "an id keeps its source: pinned entries cite the page and section they did" {
  let entries = @design.catalog()
  let source = id => {
    match @design.find(entries, id) {
      Some(e) => {
        let json = ToJson::to_json(e)
        guard json is Object(o) && o.get("source") is Some(source) else {
          return Json::null()
        }
        source
      }
      None => Json::null()
    }
  }
  assert_eq(source("AD-001"), {
    "url": "https://developer.apple.com/design/human-interface-guidelines/design-principles",
    "section": "Design principles · Purpose",
    "licence": Json::null(),
  })
  assert_eq(source("AD-100"), {
    "url": "https://developer.apple.com/app-store/review/guidelines/#data-collection-and-storage",
    "section": "App Review Guidelines · 5.1.1(i)",
    "licence": Json::null(),
  })
}

///|
test "an entry answers its platforms, release, kind, method, evidence and source" {
  let (entries, problems) = @design.read(line)
  assert_eq(problems, [])
  assert_eq(ToJson::to_json(entries[0]), {
    "id": "AD-900",
    "group": "g",
    "topic": "t",
    "platforms": ["iOS", "iPadOS", "macOS"],
    "since": Json::null(),
    "kind": "recommendation",
    "method": "manual",
    "basis": Json::null(),
    "guidance": "do",
    "evidence": "look",
    "question": Json::null(),
    "source": {
      "url": "https://developer.apple.com/design/x",
      "section": "X · y",
      "licence": Json::null(),
    },
  })
  let (entries, _) = @design.read(
    line.replace(
      old="\"通用\"",
      new="\"macOS·iPadOS\",\"since\":\"macOS 15\"",
    ),
  )
  guard ToJson::to_json(entries[0]) is Object(o) else { fail("not an object") }
  assert_eq(o.get("platforms"), Some(["iPadOS", "macOS"]))
  assert_eq(o.get("since"), Some("macOS 15"))
}

///|
test "a catalog line that breaks a rule is named by its line and its fault" {
  let lines = [
    line,
    line, // the same id again
    line.replace(old="AD-900", new="AD-9"),
    line
    .replace(old="AD-900", new="AD-901")
    .replace(
      old="https://developer.apple.com/",
      new="http://developer.apple.com/",
    ),
    line
    .replace(old="AD-900", new="AD-902")
    .replace(old="developer.apple.com", new="example.com"),
    line.replace(old="AD-900", new="AD-903").replace(old="指南", new="建议"),
    line.replace(old="AD-900", new="AD-904").replace(old="人工", new="随便"),
    line
    .replace(old="AD-900", new="AD-905")
    .replace(old="通用", new="watchOS"),
    line
    .replace(old="AD-900", new="AD-906")
    .replace(old="\"check\"", new="\"severity\":\"error\",\"check\""),
    line
    .replace(old="AD-900", new="AD-907")
    .replace(old="\"section\":\"X · y\"", new="\"section\":\"\""),
    "not json",
  ]
  let (entries, problems) = @design.read(lines.join("\n"))
  assert_eq(entries.map(e => e.id()), ["AD-900"])
  let lines = problems.map(p => {
    guard ToJson::to_json(p) is Object(o) &&
      o.get("line") is Some(Number(n, ..)) else {
      0
    }
    n.to_int()
  })
  assert_eq(lines, [2, 3, 4, 5, 6, 7, 8, 9, 10, 11])
  let messages = problems.map(p => {
    guard ToJson::to_json(p) is Object(o) && o.get("message") is Some(String(m)) else {
      ""
    }
    m
  })
  assert_true(messages[0].contains("repeats the id of line 1"), msg=messages[0])
  assert_true(messages[1].contains("`AD-9`"), msg=messages[1])
  assert_true(messages[2].contains("is not a page under"), msg=messages[2])
  assert_true(messages[3].contains("is not a page under"), msg=messages[3])
  assert_true(messages[4].contains("sourceKind"), msg=messages[4])
  assert_true(messages[5].contains("method"), msg=messages[5])
  assert_true(messages[6].contains("platform"), msg=messages[6])
  assert_true(messages[7].contains("`severity`"), msg=messages[7])
  assert_true(messages[8].contains("section"), msg=messages[8])
  assert_true(messages[9].contains("not JSON"), msg=messages[9])
}

///|
test "select narrows by platform, kind, method, group and id" {
  let entries = @design.catalog()
  // jq: 196 entries are 通用 or name macOS; 196 通用 or name iOS.
  let mac = @design.select(entries, platform=MacOS)
  assert_eq(mac.length(), 196)
  assert_true(@design.find(mac, "AD-069") is Some(_))
  assert_true(@design.find(mac, "AD-068") is None)
  assert_eq(@design.select(entries, platform=IOS).length(), 196)
  assert_eq(
    @design.select(entries, platform=MacOS, kind=ReviewRequirement).length(),
    22,
  )
  assert_eq(
    @design.select(entries, group="无障碍", how=Automated).map(e => e.id()),
    ["AD-084"],
  )
  assert_eq(
    @design.select(entries, ids=["AD-075", "AD-082", "AD-999"]).map(e => e.id()),
    ["AD-075", "AD-082"],
  )
}

///|
test "only a platform's own host makes evidence of its screens, and both hosts are driven" {
  assert_eq(@design.Platform::of_device("iPhone"), Some(IOS))
  assert_eq(@design.Platform::of_device("watch"), None)
  assert_eq(@design.Platform::provenance(MacOS, Some("macOS")), "")
  assert_eq(
    @design.Platform::provenance(IOS, Some("macOS")),
    "an iPhone screen the macOS host drew, where only an iOS host renders iOS: historical, evidence of nothing now. Capture it again on the iOS host (`tide-xcode host <dir> captures --platform iOS`)",
  )
  assert_eq(
    @design.Platform::provenance(IPadOS, None),
    "an iPad screen that names no host, so has no provenance: historical, evidence of nothing now. Capture it again on the iOS host (`tide-xcode host <dir> captures --platform iOS`)",
  )
  for platform in @design.Platform::all() {
    assert_eq(@design.Platform::unavailable(platform), "")
  }
}

///|
/// A taste line, as apple.jsonl writes one, citing an MIT source.
let taste_line : String =
  #|{"id":"AD-950","group":"g","topic":"t","platform":"macOS","sourceKind":"品味","method":"辅助","basis":"截图","guidance":"do","check":"look","url":"https://github.com/daveebbelaar/bama/blob/main/skills/design/mac-design/design-rules.md","section":"S"}

///|
test "a taste entry names its basis and its source's licence; only taste cites a source not Apple's" {
  let (entries, problems) = @design.read(taste_line)
  assert_eq(problems, [])
  guard ToJson::to_json(entries[0]) is Object(o) else { fail("not an object") }
  assert_eq(o.get("kind"), Some("taste"))
  assert_eq(o.get("basis"), Some("captures"))
  assert_eq(o.get("platforms"), Some(["macOS"]))
  guard o.get("source") is Some(Object(source)) else { fail("no source") }
  assert_eq(source.get("licence"), Some("MIT"))
  let lines = [
    taste_line.replace(old=",\"basis\":\"截图\"", new=""),
    taste_line.replace(old="\"截图\"", new="\"随便\""),
    taste_line.replace(old="品味", new="指南"),
    taste_line.replace(old="daveebbelaar/bama", new="someone/else"),
  ]
  let (entries, problems) = @design.read(lines.join("\n"))
  assert_eq(entries.length(), 0)
  let messages = problems.map(p => {
    guard ToJson::to_json(p) is Object(o) && o.get("message") is Some(String(m)) else {
      ""
    }
    m
  })
  assert_true(messages[0].contains("names its basis"), msg=messages[0])
  assert_true(messages[1].contains("basis `随便`"), msg=messages[1])
  assert_true(messages[2].contains("only a taste entry"), msg=messages[2])
  assert_true(messages[3].contains("is not a page under"), msg=messages[3])
}

///|
test "every taste entry of the built catalog has a basis and its licence, Apple's paraphrased" {
  for e in @design.select(@design.catalog(), kind=Taste) {
    guard ToJson::to_json(e) is Object(o) &&
      o.get("source") is Some(Object(source)) &&
      source.get("url") is Some(String(url)) else {
      fail("no source")
    }
    assert_true(!(o.get("basis") is Some(Null)), msg=e.id())
    let licence = source.get("licence")
    if url.has_prefix("https://developer.apple.com/") {
      assert_eq(licence, Some(Json::null()))
    } else {
      assert_true(
        licence == Some("MIT") || licence == Some("Apache-2.0"),
        msg=e.id(),
      )
    }
  }
}

///|
test "a runtime is the platform and device family its host measured, an iOS app on a Mac in compatibility mode" {
  let mac = @design.runtime(
    MacOS,
    system="macOS 27.2",
    idiom="mac",
    on_mac=false,
  )
  assert_eq(mac, {
    platform: "macos",
    device_family: "mac",
    environment: Device,
    os_version: "27.2",
  })
  let iphone = @design.runtime(
    IOS,
    system="iOS 27.2",
    idiom="phone",
    on_mac=false,
  )
  let ipad = @design.runtime(
    IOS,
    system="iPadOS 27.2",
    idiom="pad",
    on_mac=false,
  )
  let on_mac = @design.runtime(
    IOS,
    system="iPadOS 27.2",
    idiom="pad",
    on_mac=true,
  )
  assert_eq(on_mac.device_family, "mac")
  assert_eq(on_mac.environment, Compatibility)
  for platform in @design.Platform::all() {
    let served = [mac, iphone, ipad, on_mac].filter(r => {
      r.satisfies(platform.target())
    })
    assert_eq(served.length(), 1)
    assert_eq(served[0].device_family, platform.device().to_lower())
  }
}

///|
test "the catalog names each defect TodoTide's captures showed, on the platforms it holds for" {
  let entries = @design.catalog()
  let named = (id : String) => {
    guard @design.find(entries, id) is Some(e) && e.kind() is Taste else {
      return []
    }
    e.platforms()
  }
  // Repeated text; a primary action disabled at rest; developer-speak sample content.
  assert_eq(named("AD-143"), ["iOS", "iPadOS", "macOS"])
  assert_eq(named("AD-196"), ["iOS", "iPadOS", "macOS"])
  assert_eq(named("AD-188"), ["iOS", "iPadOS", "macOS"])
  // Mismatched backgrounds, on iOS and on the Mac.
  assert_eq(named("AD-162"), ["iOS", "iPadOS"])
  assert_eq(named("AD-171"), ["macOS"])
  // The iOS layout stretched on the Mac; an unbounded text-field width.
  assert_eq(named("AD-166"), ["macOS"])
  assert_eq(named("AD-168"), ["macOS"])
}

///|
test "AD-173 has a Mac toolbar's command that no symbol says show its words, and calls that met" {
  guard @design.find(@design.catalog(), "AD-173") is Some(entry) else {
    fail("no AD-173")
  }
  let said = ToJson::to_json(entry).stringify()
  for
    words in [
      "没有符号能一眼说清的命令", "直接显示文字标题", "只显示文字的按钮不算违反本条",
    ] {
    assert_true(said.contains(words), msg="\{words}: \{said}")
  }
}

///|
test "AD-228 names what a drawing of numbers must hold and what it is not for, on every platform, and asks no rubric question, whose no is a review" {
  guard @design.find(@design.catalog(), "AD-228") is Some(entry) else {
    fail("no AD-228")
  }
  assert_eq(entry.platforms(), ["iOS", "iPadOS", "macOS"])
  assert_eq(entry.question(), None)
  for
    words in [
      "同一屏的同一种数里", "较大的绝不画得比较小的低、短或小",
      "明显不同的数不画成一样", "标签相撞时挪标签", "记号留在它的数上",
      "差别小到画不出的数不算",
    ] {
    assert_true(entry.guidance().contains(words), msg=words)
  }
}

///|
test "AD-229 names the words that say what a press on a drawing's part changes, how long they stay and what it is not for, on every platform, and asks no rubric question, whose no is a review" {
  guard @design.find(@design.catalog(), "AD-229") is Some(entry) else {
    fail("no AD-229")
  }
  assert_eq(entry.platforms(), ["iOS", "iPadOS", "macOS"])
  assert_eq(entry.question(), None)
  for
    words in [
      "静止的屏上有看得见的字", "每种显示屏、每个字号", "第一次按过之后都在",
      "两者静止时就分得开", "没有字的小图形都不算", "系统标准控件",
      "按下只会打开的部分",
    ] {
    assert_true(entry.guidance().contains(words), msg=words)
  }
}

///|
test "AD-230 has a mark of what is not there drawn as a lack, seen by its shape and by words and never by more contrast, says what it is not for, on every platform, and asks no rubric question, whose no is a review" {
  guard @design.find(@design.catalog(), "AD-230") is Some(entry) else {
    fail("no AD-230")
  }
  assert_eq(entry.platforms(), ["iOS", "iPadOS", "macOS"])
  assert_eq(entry.question(), None)
  for
    words in [
      "画的是缺口", "洞、断续的轮廓或平涂的影子", "绝不画成一件完整的",
      "这样的字看得见", "方案说它是锈迹或印子也一样", "平涂的整块影子就是缺口",
      "不靠加亮、加粗、描清或提高对比", "整屏的总数", "只给 VoiceOver 的标签不算",
      "系统控件自己画的空位", "仍在的东西", "空状态",
    ] {
    assert_true(entry.guidance().contains(words), msg=words)
  }
  assert_true(
    ToJson::to_json(entry)
    .stringify()
    .contains("绝不是把记号画得更清楚、更亮"),
  )
}

///|
test "AD-231 has a drawing longer than its window open with the place its words speak of in view, or be drawn whole, says what it is not for, on every platform, and asks no rubric question, whose no is a review" {
  guard @design.find(@design.catalog(), "AD-231") is Some(entry) else {
    fail("no AD-231")
  }
  assert_eq(entry.platforms(), ["iOS", "iPadOS", "macOS"])
  assert_eq(entry.question(), None)
  for
    words in [
      "打开时那一处就在画面里", "画面跟着回到它", "把整幅画缩小，一屏画完",
      "说它的字和按钮也一起在", "从头打开的长列表", "特大字号下画只是没有字的插图",
    ] {
    assert_true(entry.guidance().contains(words), msg=words)
  }
}

///|
test "the manual lists taste entries by platform, in catalog order" {
  let (entries, _) = @design.read(
    [
      line,
      taste_line
      .replace(old="AD-950", new="AD-951")
      .replace(old="\"macOS\"", new="\"通用\"")
      .replace(
        old="https://github.com/daveebbelaar/bama/blob/main/skills/design/mac-design/design-rules.md",
        new="https://developer.apple.com/videos/play/wwdc2026/250/",
      ),
      taste_line,
    ].join("\n"),
  )
  assert_eq(
    @design.taste(entries),
    (
      #|### Every platform
      #|
      #|- `AD-951` t: method `assisted`, basis `captures`, Apple, paraphrased, <https://developer.apple.com/videos/play/wwdc2026/250/>
      #|
      #|### macOS
      #|
      #|- `AD-950` t: method `assisted`, basis `captures`, MIT, <https://github.com/daveebbelaar/bama/blob/main/skills/design/mac-design/design-rules.md>
    ),
  )
}

///|
test "an iPhone or iPad screen counts from a device or a simulator of its family or the iOS host's app on a Mac, never from another platform" {
  let iphone = @design.runtime(
    IOS,
    system="iOS 27.2",
    idiom="phone",
    on_mac=false,
  )
  let on_mac = @design.runtime(
    IOS,
    system="iPadOS 27.2",
    idiom="pad",
    on_mac=true,
  )
  let mac = @design.runtime(
    MacOS,
    system="macOS 27.2",
    idiom="mac",
    on_mac=false,
  )
  let simulator = @design.runtime(
    IOS,
    system="iOS 27.2",
    idiom="phone",
    on_mac=false,
    simulator=true,
  )
  assert_eq(simulator.environment, Simulator)
  assert_eq(simulator.device_family, "iphone")
  let ipad_simulator = @design.runtime(
    IOS,
    system="iPadOS 27.2",
    idiom="pad",
    on_mac=false,
    simulator=true,
  )
  assert_eq(
    @design.runtime_name(ipad_simulator),
    "ipados on an ipad (simulator, 27.2)",
  )
  assert_eq(@design.Platform::provenance(IOS, Some("iOS"), runtime=iphone), "")
  assert_eq(@design.Platform::provenance(IOS, Some("iOS"), runtime=on_mac), "")
  assert_eq(
    @design.Platform::provenance(IPadOS, Some("iOS"), runtime=on_mac),
    "",
  )
  assert_eq(@design.Platform::provenance(IPadOS, Some("iOS")), "")
  // Felix, 2026-12-14: a simulator of the screen's family counts (ADR 0017).
  assert_eq(
    @design.Platform::provenance(IOS, Some("iOS"), runtime=simulator),
    "",
  )
  assert_eq(
    @design.Platform::provenance(IPadOS, Some("iOS"), runtime=ipad_simulator),
    "",
  )
  assert_eq(
    @design.Platform::provenance(IPadOS, Some("iOS"), runtime=simulator),
    "an iPad screen drawn by ios on an iphone (simulator, 27.2), which no iPadOS target accepts: historical, evidence of nothing now. Capture it again on the iOS host (`tide-xcode host <dir> captures --platform iOS`)",
  )
  let vm = { ..iphone, environment: VirtualMachine, }
  assert_true(@design.Platform::provenance(IOS, Some("iOS"), runtime=vm) != "")
  assert_true(
    @design.Platform::provenance(MacOS, Some("macOS"), runtime=on_mac) != "",
  )
  assert_eq(@design.Platform::provenance(MacOS, Some("macOS"), runtime=mac), "")
  let measured : @hostwire.HostRuntime = {
    pid: 1,
    system: "iPadOS 27.2",
    model: "Mac16,10",
    ios_app_on_mac: true,
    simulator: None,
    idiom: "pad",
    screen_scale: 2,
    screen_width: 820,
    screen_height: 1180,
    text_scales: false,
  }
  assert_eq(@design.host_runtime(measured), on_mac)
  assert_eq(
    @design.host_runtime({
      ..measured,
      system: "macOS 27.2",
      idiom: "mac",
      ios_app_on_mac: false,
    }),
    mac,
  )
  assert_eq(
    @design.host_runtime({
      ..measured,
      model: "iPad19,2",
      ios_app_on_mac: false,
      simulator: Some(true),
    }),
    ipad_simulator,
  )
  // A device's record from before hosts said `simulator`: a device.
  assert_eq(
    @design.host_runtime({
      ..measured,
      model: "iPad19,2",
      ios_app_on_mac: false,
    }),
    @design.runtime(IOS, system="iPadOS 27.2", idiom="pad", on_mac=false),
  )
}

///|
test "a yes/no question puts a taste entry the reviewer judges in the rubric" {
  let asked = taste_line.replace(
    old="\"check\":\"look\"",
    new="\"check\":\"look\",\"question\":\"像原生应用吗？\"",
  )
  let (entries, problems) = @design.read(asked)
  assert_eq(problems, [])
  assert_eq(entries[0].question(), Some("像原生应用吗？"))
  guard ToJson::to_json(entries[0]) is Object(o) else { fail("not an object") }
  assert_eq(o.get("question"), Some("像原生应用吗？"))
  let refused = [
    asked
    .replace(old="品味", new="指南")
    .replace(old="daveebbelaar/bama", new="x"),
    asked.replace(old="\"辅助\"", new="\"自动\""),
    asked.replace(old="像原生应用吗？", new="像原生应用"),
  ]
  let (entries, problems) = @design.read(refused.join("\n"))
  assert_eq(entries.length(), 0)
  let messages = problems.map(p => p.message)
  assert_true(
    messages[1].contains("a question asks the reviewer"),
    msg=messages[1],
  )
  assert_true(messages[2].contains("ends in `？`"), msg=messages[2])
}

///|
test "the rubric asks whether a screen is native, not a ported website, and on the Mac not a stretched iOS layout" {
  let entries = @design.catalog()
  let asked = entries.filter(e => e.question() is Some(_))
  let on = (p : @design.Platform) => {
    asked.filter(e => e.applies(p)).map(e => e.id())
  }
  assert_true(on(IOS).contains("AD-165"))
  assert_true(!on(MacOS).contains("AD-165"))
  assert_true(on(MacOS).contains("AD-166"))
  assert_true(!on(IOS).contains("AD-166"))
}

///|
test "the rubric asks of an opened item whether it shows more than its row did, read, its editing behind Edit" {
  let entry = @design.catalog()
    .iter()
    .find_first(e => e.id() == "AD-147")
    .unwrap()
  let asked = entry.question().unwrap()
  for
    words in [
      "打开的一项给出的比列表里它那一行多吗", "编辑放在「编辑」或 sheet 后面",
      "一个名称输入框加一个按钮、其余留白",
    ] {
    assert_true(asked.contains(words), msg=words)
  }
  assert_true(
    entry.applies(IOS) && entry.applies(IPadOS) && entry.applies(MacOS),
  )
}
