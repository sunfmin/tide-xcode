///|
/// The fixtures: two revisions of captures, the design system, the
/// explanations and the stand-in reviewer.
let fixtures : String = "fixtures/review"

///|
/// What the real binary `exe` answers `args`, with `env` added to its
/// environment: its exit code and its stdout, parsed.
async fn tide(
  exe : String,
  args : Array[String],
  env~ : Map[String, String] = {},
) -> (Int32, Json) {
  let ran = @process.run(
    exe,
    args,
    extra_env=env,
    stdin=Empty,
    stdout=Collect,
    stderr=Collect,
    accepted_exit_code=_ => true,
  )
  let out = ran.stdout_text()
  let json = @json.parse(out) catch {
    _ => fail("not JSON, exit \{ran.exit_code}: \{out} \{ran.stderr_text()}")
  }
  (ran.exit_code, json)
}

///|
/// The field `key` of the object `json`.
fn field(json : Json, key : String) -> Json {
  guard json is Object(o) && o.get(key) is Some(v) else { Json::null() }
  v
}

///|
/// The `key` of each finding in the array `json`.
fn keys(json : Json) -> Array[String] {
  guard json is Array(items) else { [] }
  items.map(i => {
    guard field(i, "key") is String(k) else { "" }
    k
  })
}

///|
/// The first fault's code of a refusal.
fn code(json : Json) -> Json {
  guard field(json, "faults") is Array([fault, ..]) else { Json::null() }
  field(fault, "code")
}

///|
/// The arguments naming the change at `revision`, its evidence `evidence`
/// and, when given, the base `base`.
fn change(
  evidence : String,
  revision : String,
  base? : String,
) -> Array[String] {
  let args = [
    "--evidence",
    "\{fixtures}/\{evidence}.json",
    "--system",
    "\{fixtures}/design-system.json",
    "--revision",
    revision,
  ]
  match base {
    Some(b) => [..args, "--base", "\{fixtures}/\{b}.json"]
    None => args
  }
}

///|
/// The environment that makes the stand-in the reviewer, in `mode`.
fn reviewer(mode : String) -> Map[String, String] raise {
  guard @env.current_dir() is Some(dir) else { fail("no current directory") }
  {
    "TIDE_XCODE_REVIEWER": "\{dir}/\{fixtures}/reviewer.sh",
    "REVIEWER_MODE": mode,
  }
}

///|
/// Writes `json` to a new file in `dir` named `name`, and answers its path.
async fn save(dir : String, name : String, json : Json) -> String {
  let path = "\{dir}/\{name}"
  @fs.write_text(path, json.stringify())
  path
}

///|
async test "help design is the offline manual: the catalog's counts, kinds, severities and review" {
  let (code, out, err) = run(["help", "design"])
  assert_eq((code, err), (0, ""))
  for
    line in [
      "carries a catalog of 231 entries", "from 78 pages", "- `review_requirement`: A requirement of the App Review Guidelines",
      "- `technical_restriction`:", "- `error`: A deterministic violation of a mandatory rule",
      "- `review`: A subjective judgment by the independent reviewer", "- `stale`: The record answers another request",
      "`TIDE_XCODE_REVIEWER` names a program", "It is a `warning` when both hold: the `guidance` of an entry it cites",
      "It is a `review` when someone has to weigh it",
    ] {
    assert_true(out.contains(line), msg=line)
  }
  assert_true(!out.contains("{const:") && !out.contains("{table:"))
  let (_, verdicts, _) = run(["help", "verdicts"])
  assert_true(verdicts.contains("`TIDE_XCODE_REVIEWER` names a program"))
  let (_, layout, _) = run(["help", "layout"])
  for
    line in [
      "unfolded, the inner one, 951 × 669 upright, as it opens", "never by the idiom (`userInterfaceIdiom == .pad`), the orientation, a screen size or `UIScreen.main`",
      "A fold or an unfold keeps the opened item, the scroll place and what was typed (AD-209)",
      "it keeps their column, about 84 points at the display's right edge in either writing direction",
    ] {
    assert_true(layout.contains(line), msg=line)
  }
}

///|
async test "help design is the workflow a newcomer reads whole, under 40 KB: the plan, the design system, evidence and the review, each fine point a topic it names" {
  let (code, out, err) = run(["help", "design"])
  assert_eq((code, err), (0, ""))
  assert_true(out.length() < 40000, msg="\{out.length()} characters")
  for
    line in [
      "## The design plan", "## The design system", "## Evidence", "## The review of a change",
      "1. `tide-xcode tokens check design/design-system.json`", "2. `tide-xcode evidence .`",
      "3. `tide-xcode review request", "4. `tide-xcode review run", "5. `tide-xcode review check",
    ] {
    assert_true(out.contains(line), msg=line)
  }
  for
    topic in [
      "taste", "layout", "concepts", "captures", "rules", "scripts", "verdicts",
      "starting-points", "assumptions",
    ] {
    assert_true(out.contains("`tide-xcode help \{topic}`"), msg=topic)
    let (code, page, err) = run(["help", topic])
    assert_eq((code, err), (0, ""))
    assert_true(page.length() < 40000, msg="\{topic}: \{page.length()}")
  }
}

///|
/// The help topic of `rule`'s own page.
fn rule_page(rule : @review.Rule) -> String raise {
  manual().topic_help(@help.Table::code(rule.topic()))
}

///|
test "each rule is on one page of the rules' topics alone, read whole, the one its declaration names, and help rules leads to it" {
  let index = manual().topic_help("rules")
  let pages = [("rules", index)]
  for topic in @review.RuleTopic::all() {
    let name = @help.Table::code(topic)
    assert_true(index.contains("\n- `\{name}`: "), msg=name)
    pages.push((name, manual().topic_help(name)))
  }
  for page in pages {
    assert_true(page.1.length() < 40000, msg="\{page.0}: \{page.1.length()}")
  }
  for rule in @review.Rule::all() {
    let code = @help.Table::code(rule)
    let holding = pages
      .filter(page => page.1.contains("\n- `\{code}`: "))
      .map(page => page.0)
    assert_eq(holding, [@help.Table::code(rule.topic())], msg=code)
    assert_true(index.contains("`\{code}`"), msg=code)
  }
}

///|
async test "guidance answers the catalog offline, filtered, each entry with its source" {
  let exe = binary()
  let (code, json) = tide(exe, [
    "guidance", "--platform", "macos", "--kind", "review_requirement",
  ])
  assert_eq(code, 0)
  assert_eq((field(json, "count"), field(json, "total")), (22, 231))
  let (_, json) = tide(exe, ["guidance", "--id", "AD-075", "--id", "AD-121"])
  guard field(json, "entries") is Array([contrast, scaling]) else {
    fail("not two entries: \{json.stringify()}")
  }
  assert_eq(field(contrast, "kind"), "recommendation")
  assert_eq(field(contrast, "method"), "assisted")
  assert_eq(
    field(field(contrast, "source"), "url"),
    "https://developer.apple.com/design/human-interface-guidelines/accessibility",
  )
  assert_eq(field(scaling, "kind"), "technical_restriction")
  assert_eq(field(scaling, "platforms"), ["iOS", "iPadOS"])
  let (code, json) = tide(exe, ["guidance", "--method", "sometimes"])
  assert_eq((code, code_of(json)), (2, "usage"))
}

///|
/// The first fault's code, for a refusal.
fn code_of(json : Json) -> Json {
  code(json)
}

///|
async test "source regeneration: the catalog built in is apple.jsonl, regenerated the same" {
  @scratch.with_dir("catalog", async fn(dir) {
    let gen = async fn(input : String, output : String) -> String {
      let ran = @process.run(
        "sh",
        ["scripts/catalog.sh", input, output],
        stdout=Collect,
        stderr=Collect,
        accepted_exit_code=_ => true,
      )
      assert_eq(ran.exit_code, 0)
      @fs.read_text(output)
    }
    let once = gen("design/apple.jsonl", "\{dir}/a.mbt")
    assert_eq(gen("design/apple.jsonl", "\{dir}/b.mbt"), once)
    // The build's pre-build wrote the same bytes the binary carries.
    assert_eq(@fs.read_text("design/catalog.mbt"), once)
    // A new entry in the source reaches the generated catalog.
    let source = @fs.read_text("design/apple.jsonl")
    let entry =
      #|{"id":"AD-999","group":"g","topic":"t","platform":"通用","sourceKind":"技术","method":"自动","guidance":"new","check":"c","url":"https://developer.apple.com/x","section":"s"}
    @fs.write_text("\{dir}/apple.jsonl", source + entry + "\n")
    let grown = gen("\{dir}/apple.jsonl", "\{dir}/c.mbt")
    assert_eq(grown, once + "  #|" + entry + "\n")
    // And the catalog read from it holds the entry, every other unchanged.
    let (entries, problems) = @design.read(source + entry)
    assert_eq((entries.length(), problems), (232, []))
  })
}

///|
async test "tokens: the fixture's design system passes; one with an error blocks its Swift" {
  let exe = binary()
  let (code, json) = tide(exe, [
    "tokens",
    "check",
    "\{fixtures}/design-system.json",
  ])
  assert_eq((code, json), (0, { "design_system": "pass", "findings": [] }))
  @scratch.with_dir("tokens", async fn(dir) {
    let system = @json.parse(@fs.read_text("\{fixtures}/design-system.json"))
    guard system is Object(s) && s.get("colors") is Some(Object(colors)) else {
      fail("no colors")
    }
    colors["text.secondary"] = { "light": "#AEAEB2" }
    let path = save(dir, "bad.json", system)
    let (code, json) = tide(exe, ["tokens", "check", path])
    assert_eq(code, 20)
    assert_eq(field(json, "design_system"), "blocked")
    assert_eq(keys(field(json, "findings")), [
      "token_appearance:colors.text.secondary", "token_contrast:contrast.text.secondary/surface.base@light",
    ])
    let (code, json) = tide(exe, ["tokens", "swift", path])
    assert_eq((code, code_of(json)), (9, "design_system"))
    // No screen is reviewed on it either.
    let args = change("r2", "r2")
    args[3] = path
    let (code, json) = tide(exe, ["review", "request", ..args])
    assert_eq((code, code_of(json)), (9, "design_system"))
  })
}

///|
async test "an error fails deterministically: the same evidence, the same answer, exit 20" {
  let exe = binary()
  @scratch.with_dir("unlabelled", async fn(dir) {
    // r2 with the help button's label dropped, its captures changed.
    let evidence = @json.parse(@fs.read_text("\{fixtures}/r2.json"))
    guard evidence is Object(e) && e.get("captures") is Some(Array(captures)) else {
      fail("no captures")
    }
    for c in captures {
      guard c is Object(c) && c.get("elements") is Some(Array(elements)) else {
        continue
      }
      for el in elements {
        if el is Object(el) && el.get("id") is Some(String("help")) {
          el.remove("label")
          c["digest"] = "sha256:unlabelled"
        }
      }
    }
    let args = change("r2", "r2")
    args[1] = save(dir, "unlabelled.json", evidence)
    let (code, first) = tide(exe, ["review", "check", ..args])
    let (again, second) = tide(exe, ["review", "check", ..args])
    assert_eq((code, again), (20, 20))
    assert_eq(first, second)
    assert_eq(field(first, "status"), "blocked")
    assert_eq(keys(field(first, "errors")), ["label:SignIn/empty#help"])
  })
}

///|
async test "review run on a request with a rule's error is blocked, naming it, with no reviewer started" {
  let exe = binary()
  @scratch.with_dir("rule-error", async fn(dir) {
    let evidence = @json.parse(
      @fs.read_text("\{fixtures}/r2.json").replace_all(
        old="\"label\": \"Help\"",
        new="\"label\": null",
      ),
    )
    let args = change("r2", "r2")
    args[1] = save(dir, "unlabelled.json", evidence)
    let (_, request) = tide(exe, ["review", "request", ..args])
    // A reviewer that leaves a mark when it is started.
    let started = "\{dir}/started"
    let program = "\{dir}/reviewer"
    @fs.write_text(program, "#!/bin/sh\ntouch '\{started}'\nexit 1\n")
    @process.run("chmod", ["+x", program]) |> ignore
    let (code, json) = tide(
      exe,
      ["review", "run", "--request", save(dir, "request.json", request)],
      env={ "TIDE_XCODE_REVIEWER": program },
    )
    assert_eq((code, code_of(json)), (20, "rule_errors"))
    assert_false(@fs.exists(started))
    guard field(json, "faults") is Array([fault]) &&
      field(fault, "message") is String(message) &&
      field(fault, "fix") is String(fix) else {
      fail("not one fault: \{json.stringify()}")
    }
    // The finding, a capture it fired in, and the draft that confirms its fix.
    assert_true(
      message.contains("label:SignIn/empty#help") &&
      message.contains("SignIn/empty@iOS,390x844,light,en,large"),
      msg=message,
    )
    assert_true(
      fix.contains(
        "`tide-xcode evidence <dir> --scenario empty --variant iOS,390x844,light,en,large`",
      ),
      msg=fix,
    )
    // Saved in the record's place, it is no record, and says why.
    let (code, json) = tide(
      exe,
      ["review", "check", ..args, "--record", save(dir, "review.json", json)],
    )
    assert_eq((code, field(json, "reviewer")), (20, "missing"))
  })
}

///|
async test "stale evidence: evidence of another revision is refused" {
  let exe = binary()
  for verb in ["request", "check"] {
    let (code, json) = tide(exe, ["review", verb, ..change("r1", "r2")])
    assert_eq((code, code_of(json)), (8, "stale_evidence"))
  }
}

///|
async test "review request says how much of it the reviewer reads, beside the request" {
  let (code, out, err) = run(
    ["review", "request", ..change("r2", "r2", base="r1")],
  )
  assert_eq(code, 0)
  assert_true(@json.parse(out) is Object(_))
  assert_true(
    err.contains("review request: the reviewer reads a verdict request of "),
    msg=err,
  )
}

///|
async test "changed-screen scope: only the variants that changed since the base are reviewed" {
  let exe = binary()
  let (code, json) = tide(
    exe,
    ["review", "request", ..change("r2", "r2", base="r1")],
  )
  assert_eq(code, 0)
  assert_eq(field(json, "changed"), [
    "SignIn/empty@iOS,390x844,light,en,large", "SignIn/empty@iOS,390x844,dark,en,large",
    "SignIn/empty@iOS,390x844,light,zh-Hans,large", "SignIn/empty@iOS,390x844,light,en,accessibility3",
  ])
  assert_eq(field(json, "added"), [])
  guard field(json, "scope") is Array(scope) else { fail("no scope") }
  assert_true(scope.iter().all(c => field(c, "screen") == "SignIn"))
  // Home did not change: with r2 as its own base, nothing is in scope.
  let (code, json) = tide(
    exe,
    [
      "review",
      "check",
      ..change("r2", "r2", base="r2"),
      "--explanations",
      "\{fixtures}/explanations.json",
    ],
  )
  assert_eq((code, field(json, "reviewer")), (0, "not_needed"))
}

///|
async test "a fresh reviewer's record lets the change pass with warnings explained or corrected and review items carried" {
  let exe = binary()
  @scratch.with_dir("review", async fn(dir) {
    let (_, request) = tide(
      exe,
      ["review", "request", ..change("r2", "r2", base="r1")],
    )
    let request_path = save(dir, "request.json", request)
    let (code, record) = tide(
      exe,
      ["review", "run", "--request", request_path],
      env=reviewer("review"),
    )
    assert_eq(code, 0)
    assert_eq(field(record, "request"), field(request, "digest"))
    // Each of r2's four changed captures compared with r1's, in both orders.
    guard field(record, "preferences") is Array(preferences) else {
      fail("no preferences")
    }
    assert_eq(preferences.length(), 8)
    let record_path = save(dir, "review.json", record)
    // The help button's size is a warning: open, the change is blocked.
    let (code, json) = tide(
      exe,
      [
        "review",
        "check",
        ..change("r2", "r2", base="r1"),
        "--record",
        record_path,
      ],
    )
    assert_eq((code, field(json, "reviewer")), (20, "done"))
    assert_eq(field(json, "blocking"), [
      "1 open warning(s): correct each, or record an explanation naming its key",
    ])
    // Explained, it passes; r1's truncation, gone in r2, is corrected.
    let (code, json) = tide(
      exe,
      [
        "review",
        "check",
        ..change("r2", "r2", base="r1"),
        "--record",
        record_path,
        "--explanations",
        "\{fixtures}/explanations.json",
      ],
    )
    assert_eq((code, field(json, "status")), (0, "pass"))
    guard field(json, "warnings") is Array([warning]) else {
      fail("no warning")
    }
    assert_eq(field(warning, "resolution"), "explained")
    assert_eq(field(json, "corrected"), ["truncated:SignIn/empty#forgot"])
    // The stand-in prefers whichever it is shown first: four ties, the owner's.
    guard field(json, "compared") is Array(compared) else {
      fail("no compared")
    }
    assert_eq(compared.map(c => field(c, "result")), [
      "tie", "tie", "tie", "tie",
    ])
    assert_eq(field(compared[0], "decided_by"), "owner")
    // The reviewer's review item is carried, judged by the reviewer alone.
    guard field(json, "review") is Array([item]) else { fail("no review item") }
    assert_eq(field(item, "judged_by"), "reviewer")
    assert_eq(field(item, "guidance"), ["AD-006"])
    // A reviewer's warning blocks as any warning does.
    let (_, warned) = tide(
      exe,
      ["review", "run", "--request", request_path],
      env=reviewer("warning"),
    )
    let warned_path = save(dir, "warned.json", warned)
    let (code, json) = tide(
      exe,
      [
        "review",
        "check",
        ..change("r2", "r2", base="r1"),
        "--record",
        warned_path,
        "--explanations",
        "\{fixtures}/explanations.json",
      ],
    )
    assert_eq((code, field(json, "status")), (20, "blocked"))
  })
}

///|
async test "review run --last: a review item stands when the next reviewer calls it a warning; an edited last record is refused" {
  let exe = binary()
  @scratch.with_dir("last", async fn(dir) {
    let (_, request) = tide(exe, ["review", "request", ..change("r2", "r2")])
    let request_path = save(dir, "request.json", request)
    let run = async fn(mode : String, last : Array[String]) -> (Int32, Json) {
      tide(
        exe,
        ["review", "run", "--request", request_path, ..last],
        env=reviewer(mode),
      )
    }
    let check = async fn(record : Json) -> (Int32, Json) {
      let (code, json) = tide(
        exe,
        [
          "review",
          "check",
          ..change("r2", "r2"),
          "--record",
          save(dir, "record.json", record),
          "--explanations",
          "\{fixtures}/explanations.json",
        ],
      )
      (code, field(json, "status"))
    }
    let (_, first) = run("review", [])
    let last = ["--last", save(dir, "first.json", first)]
    let (_, alone) = run("warning", [])
    assert_eq(check(alone), (20, "blocked"))
    let (_, second) = run("warning", last)
    assert_eq(check(second), (0, "pass"))
    guard first is Object(edited) else { fail("no record") }
    edited["findings"] = []
    let (code, json) = run("warning", [
      "--last",
      save(dir, "edited.json", first),
    ])
    assert_eq((code, code_of(json)), (4, "bad_input"))
  })
}

///|
async test "review run --last: a review item called a warning on a capture redrawn elsewhere stays one, and blocks where its element was redrawn, unless it is what that item asked for; a finding that objects to its fix says so, with one that meets both" {
  let exe = binary()
  @scratch.with_dir("redrawn", async fn(dir) {
    let unanswered : Ref[String] = { val: "", }
    // `one-drawn` and `one-settled` read as bitmaps, differ in no column before the fifth.
    let reviewed = async fn(
      image : String,
      width : Int32,
      mode : String,
      last : Array[String],
    ) {
      let (path, bytes) = frame(image)
      let evidence = save(dir, "\{image}.json", {
        "kind": "tide-xcode.evidence",
        "version": 1,
        "revision": "a",
        "captures": Json::array(
          [("light", "en", "large"), ("dark", "zh-Hans", "accessibility3")].map(v => {
              "screen": "Line",
              "state": "open",
              "variant": {
                "platform": "iOS",
                "size": "100x88",
                "appearance": Json::string(v.0),
                "locale": Json::string(v.1),
                "text_size": Json::string(v.2),
              },
              "host": "iOS",
              "digest": Json::string("sha256:\{@approval.sha256_hex(bytes)}"),
              "image": Json::string(path),
              "elements": [
                {
                  "id": "submit",
                  "role": "image",
                  "label": "The line",
                  "frame": [0, 0, width, 88],
                },
              ],
            },
          ),
        ),
      })
      let (_, request) = tide(exe, [
        "review",
        "request",
        "--evidence",
        evidence,
        "--system",
        "\{fixtures}/design-system.json",
        "--revision",
        "a",
      ])
      let env = reviewer(mode)
      env["REVIEWER_BAD"] = unanswered.val
      let (code, record) = tide(
        exe,
        [
          "review",
          "run",
          "--request",
          save(dir, "request.json", request),
          ..last,
        ],
        env~,
      )
      guard code == 0 else { fail(record.stringify()) }
      record
    }
    for drawn in [(4, "review"), (100, "warning")] {
      let (width, severity) = drawn
      let first = reviewed("one-drawn", width, "review", [])
      let last = ["--last", save(dir, "first.json", first)]
      let second = reviewed("one-settled", width, "warning", last)
      guard field(second, "findings") is Array([finding]) else {
        fail("not one finding: \{second.stringify()}")
      }
      assert_eq(field(finding, "severity"), Json::string(severity))
    }
    let first = reviewed("one-drawn", 100, "review", [])
    let last = ["--last", save(dir, "first.json", first)]
    let second = reviewed("one-settled", 100, "undoes", last)
    assert_eq(field(second, "findings"), Json::null())
    guard field(second, "refuted") is Array([refuted]) else {
      fail("not let go: \{second.stringify()}")
    }
    assert_eq(field(refuted, "by"), "asked")
    // What `review check` answers of it: its status, and how many findings it
    // lists under `warnings` and `review`.
    let weighed = async fn(record : Json) {
      let (_, json) = tide(exe, [
        "review",
        "check",
        "--evidence",
        "\{dir}/one-settled.json",
        "--system",
        "\{fixtures}/design-system.json",
        "--revision",
        "a",
        "--record",
        save(dir, "second.json", record),
      ])
      (
        field(json, "status"),
        keys(field(json, "warnings")).length(),
        keys(field(json, "review")).length(),
      )
    }
    // A warning on no element, which objects to the fix all the same: a
    // review item, so that having done the fix blocks nothing (ADR 0159).
    let second = reviewed("one-settled", 100, "objects", last)
    assert_eq(weighed(second), ("pass", 0, 1))
    guard field(second, "findings") is Array([finding]) &&
      field(finding, "finding") is String(says) else {
      fail("not one finding: \{second.stringify()}")
    }
    let asked = "Set Forgot password? in the secondary text style."
    assert_true(
      says.contains("what an earlier review asked for: «\{asked}»"),
      msg=says,
    )
    let fix : Json = "Keep the secondary style, a size larger."
    assert_eq(field(finding, "fix"), fix)
    assert_eq(field(finding, "severity"), "review")
    assert_eq(field(second, "reconciled"), [
      {
        "finding": 0,
        "asked": Json::string(asked),
        "fix": fix,
        "why": "It asked for the quieter style.",
      },
    ])
    // The verdict keeps the reviewer's own words.
    guard field(field(second, "verdict"), "findings") is Array([own]) else {
      fail("the verdict is not whole")
    }
    assert_eq(field(own, "fix"), Json::string(asked))
    assert_eq(field(own, "severity"), "warning")
    // No answer that reads, twice: it is listed with its own fix, and blocks.
    unanswered.val = "tide-xcode.reconciliation"
    let second = reviewed("one-settled", 100, "objects", last)
    assert_eq(field(second, "reconciled"), Json::null())
    assert_eq(
      field(second, "findings"),
      field(field(second, "verdict"), "findings"),
    )
    assert_eq(weighed(second), ("blocked", 1, 0))
  })
}

///|
async test "review run --last: the reviewer is asked which findings restate standing ones, and one that does is listed once; unanswered, it is listed apart" {
  let exe = binary()
  @scratch.with_dir("restated", async fn(dir) {
    let (_, request) = tide(exe, ["review", "request", ..change("r2", "r2")])
    let path = save(dir, "request.json", request)
    let run = async fn(
      env : Map[String, String],
      last : Array[String],
    ) -> (Json, String) {
      let ran = @process.run(
        exe,
        ["review", "run", "--request", path, ..last],
        extra_env=env,
        stdin=Empty,
        stdout=Collect,
        stderr=Collect,
      )
      (@json.parse(ran.stdout_text()), ran.stderr_text())
    }
    let (first, _) = run(reviewer("review"), [])
    let last = ["--last", save(dir, "first.json", first)]
    // The fault again, a warning on no element: the standing item alone.
    let elsewhere = reviewer("elsewhere")
    let (record, _) = run(elsewhere, last)
    assert_eq(field(record, "findings"), field(first, "findings"))
    assert_eq(field(record, "restated"), [{ "finding": 0, "standing": 0 }])
    guard field(field(record, "verdict"), "findings") is Array([said]) else {
      fail("the verdict is not whole")
    }
    assert_eq(field(said, "severity"), "warning")
    // No answer that reads, twice: the verdict stands, its finding apart.
    elsewhere["REVIEWER_BAD"] = "tide-xcode.restatement"
    let (record, err) = run(elsewhere, last)
    assert_eq(field(record, "restated"), Json::null())
    assert_eq(keys(field(record, "findings")).length(), 2)
    assert_true(
      err.contains("left the restatement question unanswered"),
      msg=err,
    )
  })
}

///|
async test "review run: a review asked in parts asks which of their findings are one fault, and lists it once, every capture named; unanswered, apart; one they weigh differently is as the reviewer settles it" {
  let exe = binary()
  @scratch.with_dir("parts", async fn(dir) {
    // r2's screens in five states: more captures than one reviewer is given.
    let r2 = @json.parse(@fs.read_text("\{fixtures}/r2.json"))
    guard r2 is Object(evidence) &&
      evidence.get("captures") is Some(Array(drawn)) else {
      fail("no captures")
    }
    let captures = []
    for i in 0..<5 {
      for c in drawn {
        guard c is Object(c) else { continue }
        let c = c.copy()
        c["state"] = Json::string("state\{i}")
        captures.push(Json::object(c))
      }
    }
    evidence["captures"] = Json::array(captures)
    let change = [
      "--evidence",
      save(dir, "evidence.json", r2),
      "--system",
      "\{fixtures}/design-system.json",
      "--revision",
      "r2",
    ]
    let (_, request) = tide(exe, ["review", "request", ..change])
    let path = save(dir, "request.json", request)
    let reviewed = async fn(env : Map[String, String]) {
      let (code, record) = tide(exe, ["review", "run", "--request", path], env~)
      assert_eq(code, 0, msg=record.stringify())
      let saved = save(dir, "record.json", record)
      let (_, json) = tide(
        exe,
        ["review", "check", ..change, "--record", saved],
      )
      (record, json)
    }
    let env = reviewer("review")
    let (record, json) = reviewed(env)
    guard field(json, "review") is Array([item]) else { fail("not one item") }
    assert_eq(field(record, "settled"), Json::null())
    guard field(item, "captures") is Array([first, second]) &&
      field(item, "also") is Array([also]) else {
      fail("\{item.stringify()}")
    }
    assert_eq((field(item, "capture"), field(also, "capture")), (first, second))
    env["REVIEWER_BAD"] = "tide-xcode.restatement"
    assert_eq(keys(field(reviewed(env).1, "review")).length(), 2)
    // The parts weigh it differently: it is what the reviewer settles on, and
    // the warning one gave when that is unanswered.
    let env = reviewer("uneven")
    let gave : Json = [
      { "finding": 0, "severity": "review" },
      { "finding": 1, "severity": "warning" },
    ]
    for
      c in [
        ("review", "", "review"),
        ("warning", "", "warnings"),
        ("review", "tide-xcode.settlement", "warnings"),
      ] {
      let (severity, bad, listed) = c
      env["REVIEWER_SETTLED"] = severity
      env["REVIEWER_BAD"] = bad
      let (record, json) = reviewed(env)
      let mine = (list : String) => {
        keys(field(json, list)).filter(k => k.has_prefix("reviewer:"))
      }
      assert_eq(mine("review").length() + mine("warnings").length(), 1)
      assert_eq(mine(listed).length(), 1, msg="\{severity} \{bad}")
      let settled : Json = if bad == "" {
        [
          {
            "gave": gave,
            "severity": Json::string(severity),
            "why": "How far they compete is weighed.",
          },
        ]
      } else {
        Json::null()
      }
      assert_eq(field(record, "settled"), settled)
    }
  })
}

///|
async test "review run: a warning on a label the evidence contradicts is let go, the record saying why; a true one, or one left unanswered, blocks" {
  let exe = binary()
  @scratch.with_dir("recheck", async fn(dir) {
    let (_, request) = tide(exe, ["review", "request", ..change("r2", "r2")])
    let path = save(dir, "request.json", request)
    let warned = async fn(env : Map[String, String]) -> (Json, Array[String]) {
      let (_, record) = tide(exe, ["review", "run", "--request", path], env~)
      let saved = save(dir, "record.json", record)
      let (_, json) = tide(
        exe,
        ["review", "check", ..change("r2", "r2"), "--record", saved],
      )
      assert_eq(field(json, "reviewer"), "done")
      (
        record,
        keys(field(json, "warnings")).filter(k => k.has_prefix("reviewer:")),
      )
    }
    let env = reviewer("misread")
    let (record, open) = warned(env)
    assert_eq(open, [])
    assert_eq(field(record, "refuted"), [
      {
        "finding": 0,
        "by": "label",
        "holds": "Help",
        "why": "The label names the button.",
      },
    ])
    // The verdict stays as answered.
    assert_eq(keys(field(field(record, "verdict"), "findings")), [
      "reviewer:AD-082:SignIn/empty#help",
    ])
    let (record, open) = warned(reviewer("unlabelled"))
    assert_eq(open, ["reviewer:AD-082:SignIn/empty#submit"])
    assert_eq(field(record, "refuted"), Json::null())
    env["REVIEWER_BAD"] = "tide-xcode.recheck"
    let (_, open) = warned(env)
    assert_eq(open, ["reviewer:AD-082:SignIn/empty#help"])
  })
}

///|
async test "the author cannot assert the review: an edited or stale or partial record blocks" {
  let exe = binary()
  @scratch.with_dir("forged", async fn(dir) {
    let (_, request) = tide(
      exe,
      ["review", "request", ..change("r2", "r2", base="r1")],
    )
    let request_path = save(dir, "request.json", request)
    let (_, record) = tide(
      exe,
      ["review", "run", "--request", request_path],
      env=reviewer("review"),
    )
    let check = async fn(path : String) -> (Int32, Json) {
      let (code, json) = tide(
        exe,
        [
          "review",
          "check",
          ..change("r2", "r2", base="r1"),
          "--record",
          path,
          "--explanations",
          "\{fixtures}/explanations.json",
        ],
      )
      (code, field(json, "reviewer"))
    }
    // The author drops the reviewer's finding from the record.
    guard record is Object(r) && r.get("verdict") is Some(Object(v)) else {
      fail("no verdict")
    }
    let edited = r.copy()
    let v = v.copy()
    v["findings"] = []
    edited["verdict"] = Json::object(v)
    assert_eq(
      check(save(dir, "edited.json", Json::object(edited))),
      (20, "altered"),
    )
    // A record of r1's request does not review r2.
    let (_, old_request) = tide(
      exe,
      ["review", "request", ..change("r1", "r1")],
    )
    let (_, old) = tide(
      exe,
      ["review", "run", "--request", save(dir, "old-request.json", old_request)],
      env=reviewer("review"),
    )
    assert_eq(check(save(dir, "old.json", old)), (20, "stale"))
    // A reviewer that looked at one capture of four did not review the change.
    let (_, partial) = tide(
      exe,
      ["review", "run", "--request", request_path],
      env=reviewer("partial"),
    )
    assert_eq(check(save(dir, "partial.json", partial)), (20, "incomplete"))
    // A request edited before the run, to narrow what the reviewer sees.
    guard request is Object(q) else { fail("") }
    let narrowed = q.copy()
    narrowed["scope"] = []
    let (code, json) = tide(
      exe,
      [
        "review",
        "run",
        "--request",
        save(dir, "narrowed.json", Json::object(narrowed)),
      ],
      env=reviewer("review"),
    )
    assert_eq((code, code_of(json)), (4, "bad_input"))
  })
}

///|
async test "the request is the evidence's, however its path is spelled; a changed evidence is stale" {
  let exe = binary()
  guard @env.current_dir() is Some(here) else { fail("no current directory") }
  @scratch.with_dir("spelled", async fn(dir) {
    // Requested by absolute paths, checked by relative ones to the same files.
    let spelled = (evidence : String, base : String) => {
      [
        "--evidence",
        evidence,
        "--system",
        "\{fixtures}/design-system.json",
        "--revision",
        "r2",
        "--base",
        base,
      ]
    }
    let (_, request) = tide(
      exe,
      [
        "review",
        "request",
        ..spelled("\{here}/\{fixtures}/r2.json", "\{here}/\{fixtures}/r1.json"),
      ],
    )
    let (_, record) = tide(
      exe,
      ["review", "run", "--request", save(dir, "request.json", request)],
      env=reviewer("review"),
    )
    let record_path = save(dir, "review.json", record)
    let check = async fn(args : Array[String]) -> (Int32, Json) {
      let (code, json) = tide(
        exe,
        ["review", "check", ..args, "--record", record_path],
      )
      (code, field(json, "reviewer"))
    }
    assert_eq(
      check(spelled("\{fixtures}/r2.json", "\{fixtures}/../review/r1.json")),
      (20, "done"),
    )
    // The same evidence, changed: the record no longer answers it.
    @process.run("cp", ["-R", fixtures, "\{dir}/kept"]) |> ignore
    let kept = "\{dir}/kept/r2.json"
    let (_, request) = tide(
      exe,
      ["review", "request", ..spelled(kept, "\{fixtures}/r1.json")],
    )
    let (_, record) = tide(
      exe,
      ["review", "run", "--request", save(dir, "request.json", request)],
      env=reviewer("review"),
    )
    @fs.write_text(record_path, record.stringify())
    assert_eq(check(spelled(kept, "\{fixtures}/r1.json")), (20, "done"))
    @fs.write_text(
      kept,
      @fs.read_text(kept).replace(
        old="signin-r2-light-en-large",
        new="signin-r2-light-en-large-again",
      ),
    )
    assert_eq(check(spelled(kept, "\{fixtures}/r1.json")).1, "stale")
    // It says which input differs: the capture whose digest changed.
    let (_, json) = tide(
      exe,
      [
        "review",
        "check",
        ..spelled(kept, "\{fixtures}/r1.json"),
        "--record",
        record_path,
      ],
    )
    guard field(json, "blocking") is Array(blocking) &&
      blocking.iter().find_first(b => b is String(s) && s.contains("stale"))
      is Some(String(stale)) else {
      fail("no stale reason: \{json.stringify()}")
    }
    assert_true(
      stale.contains(
        "the captures of scope differ: SignIn/empty@iOS,390x844,light,en,large",
      ),
      msg=stale,
    )
  })
}

///|
async test "an unavailable reviewer is refused and the change stays blocked" {
  let exe = binary()
  @scratch.with_dir("unavailable", async fn(dir) {
    let (_, request) = tide(
      exe,
      ["review", "request", ..change("r2", "r2", base="r1")],
    )
    let request_path = save(dir, "request.json", request)
    let none = unset(dir)
    let refusals = []
    for
      env in [
        none,
        reviewer("fail"),
        reviewer("garbage"),
        reviewer("other"),
        reviewer("differ"),
      ] {
      let (code, json) = tide(
        exe,
        ["review", "run", "--request", request_path],
        env~,
      )
      assert_eq((code, code_of(json)), (10, "reviewer_unavailable"))
      refusals.push(json)
      // An answer that is no verdict is quoted, so what the reviewer said is
      // seen: a refusal as too long reads as such, not as JSON that ended;
      // two different verdicts on stdout are no verdict, both named.
      let quoted = match env.get("REVIEWER_MODE") {
        Some("garbage") =>
          [
            "it printed «I looked at it and it is fine.» on stdout and nothing on stderr",
          ]
        Some("differ") =>
          [
            "the verdict holds 2 JSON objects, and they differ", "object 1 is «{\"kind\":\"tide-xcode.verdict\"",
            "object 2 «{\"kind\":\"tide-xcode.verdict\"",
          ]
        _ => []
      }
      if !quoted.is_empty() {
        guard field(json, "faults") is Array([fault, ..]) &&
          field(fault, "message") is String(message) else {
          fail("no fault: \{json.stringify()}")
        }
        assert_true(quoted.iter().all(q => message.contains(q)), msg=message)
      }
    }
    let (code, json) = tide(
      exe,
      [
        "review",
        "check",
        ..change("r2", "r2", base="r1"),
        "--explanations",
        "\{fixtures}/explanations.json",
      ],
    )
    assert_eq((code, field(json, "reviewer")), (20, "missing"))
    // `review run … > review.json` leaves its refusal where the record would
    // be: `check` reads it as the review that did not happen, not as a file
    // of the wrong kind.
    guard refusals[2] is Object(refusal) &&
      refusal.get("faults") is Some(Array([Object(fault), ..])) &&
      fault.get("message") is Some(String(message)) &&
      fault.get("fix") is Some(String(fix)) else {
      fail("no refusal: \{refusals[2].stringify()}")
    }
    let check = async fn(record : Json) {
      tide(
        exe,
        [
          "review",
          "check",
          ..change("r2", "r2", base="r1"),
          "--record",
          save(dir, "review.json", record),
        ],
      )
    }
    let (code, json) = check(refusals[2])
    assert_eq((code, field(json, "reviewer")), (20, "missing"))
    guard field(json, "blocking") is Array(blocking) &&
      blocking.iter().find_first(b => b is String(s) && s.contains("missing"))
      is Some(String(missing)) else {
      fail("no missing reason: \{json.stringify()}")
    }
    assert_true(
      missing.contains("reviewer_unavailable: \{message}") &&
      missing.contains(fix),
      msg=missing,
    )
    // Any other JSON naming no `kind` is still a file of the wrong kind.
    let (code, json) = check({ "error": "not ours", "faults": "none" })
    assert_eq((code, code_of(json)), (5, "unknown_kind"))
  })
}

///|
async test "light/dark, text size and localization: the fixtures pass, with no false positive" {
  let exe = binary()
  // Each variant of r2 is captured: light and dark, English and Chinese,
  // the default and an accessibility size. Only the help button's size,
  // explained, is found.
  let (_, json) = tide(
    exe,
    [
      "review",
      "check",
      ..change("r2", "r2"),
      "--explanations",
      "\{fixtures}/explanations.json",
    ],
  )
  assert_eq(field(json, "errors"), [])
  assert_eq(keys(field(json, "warnings")), ["target_size:SignIn/empty#help"])
  // r1's long Chinese and English link is cut off at accessibility3.
  let (_, json) = tide(exe, ["review", "check", ..change("r1", "r1")])
  guard field(json, "warnings") is Array([w]) else { fail("no warning") }
  assert_eq(field(w, "key"), "truncated:SignIn/empty#forgot")
  assert_eq(field(w, "captures"), [
    "SignIn/empty@iOS,390x844,light,en,accessibility3",
  ])
}

///|
async test "help design lists the taste entries by platform, each with its method, basis, licence and source" {
  let (code, design, err) = run(["help", "design"])
  assert_eq((code, err), (0, ""))
  for
    line in [
      "## Taste", "- `taste`: Taste (`品味`)", "`tide-xcode help taste`",
    ] {
    assert_true(design.contains(line), msg=line)
  }
  let rules = rule_page(Repeated)
  for
    line in [
      "Left out: a text that scrolls under a bar or its scroll edge to the window's edge, wholly or partly, as `contrast` leaves it unjudged",
      "; a macOS window's title (`navigation-title`) beside the `text_field` that reads the same",
    ] {
    assert_true(rules.contains(line), msg=line)
  }
  let (code, out, err) = run(["help", "taste"])
  assert_eq((code, err), (0, ""))
  for
    line in [
      "- `captures`: Checkable from the captures and the view tree", "- `mac-design`: bama's mac-design rules",
      "; MIT, <https://github.com/daveebbelaar/bama/", "; Apache-2.0, <https://github.com/pbakaus/impeccable/>",
      "### Every platform", "### iOS and iPadOS", "### iPadOS", "### macOS", "- `AD-143` 一处一说: method `assisted`, basis `captures`, Apple, paraphrased, <https://developer.apple.com/videos/play/wwdc2026/250/>",
      "- `AD-166` 不要拉伸 iOS 布局: method `assisted`, basis `captures`, MIT, <https://github.com/daveebbelaar/bama/",
    ] {
    assert_true(out.contains(line), msg=line)
  }
  assert_true(
    out.find("### Every platform").unwrap() < out.find("### macOS").unwrap(),
  )
}

///|
async test "help design asks for the design plan before any screen is built, reviewed against the taste entries" {
  let (code, out, err) = run(["help", "design"])
  assert_eq((code, err), (0, ""))
  for
    line in [
      "## The design plan", "Before the first screen is built or rebuilt, write the app's design plan in `design/plan.md`",
      "`## The signature`", "\"None, because …\" is a valid answer", "The plan chooses the main screen's shape from the content",
      "review the plan against the brief and the taste entries (`tide-xcode help taste`)",
      "what size its window opens at", "what the main content does with more room",
      "what the first screen shows once it has content", "\"as the starter's\" is none",
      "a first screen that is the starter's list, with no reason given for keeping it, is a `warning`",
      "read `tide-xcode help screens`", "The plan's `## Reference` names the kind its first screen follows",
      "it writes 3 to 5 concepts under `## Concepts`, which differ in kind, not in look",
      "is a `review`, AD-152", "`tide-xcode help concepts`", "The plan names, under `## Core tasks` and before any screen",
      "the manifest's `core_flows`: these scenarios and no others", "A scenario ends on one state, so its captures show the after alone",
      "from `list-loaded`: `count-bead``", "The plan names, under `## Starting points`",
      "An app that syncs photos", "one that drives a lamp", "one on a wall tablet and a phone",
      "The plan lists, under `## Assumptions`", "a keyboard's app", "a plant is named right",
      "a lamp answers two phones",
    ] {
    assert_true(out.contains(line), msg=line)
  }
  assert_true(
    out.find("## Taste").unwrap() < out.find("## The design plan").unwrap(),
  )
  assert_true(
    out.find("## The design plan").unwrap() <
    out.find("## The design system").unwrap(),
  )
  assert_true(
    out.find("`## Concepts`").unwrap() < out.find("`## Reference`").unwrap(),
  )
}

///|
async test "help concepts takes the concepts before any is preferred, sketches them to one finish and judges the pairs by calls that wrote none" {
  let (code, out, err) = run(["help", "concepts"])
  assert_eq((code, err), (0, ""))
  for
    line in [
      "names 8 to 10 first screens in a line each, differing in kind", "add your own as lines alike, shuffled among them",
      "picks the three most worth drawing, told nothing of who wrote which", "the whole sample in its real words",
      "asks a fresh call a sketch, given that one's captures alone, for its faults, and no judge starts before they answer",
      "its main thing is undrawn or cut off, so that what it is cannot be told",
      "words that carry the screen are unreadable, broken or covered", "a placeholder, a blank or a stand-in stands where the main thing or its words belong",
      "A prop, a ground or a texture that is plain, flat or crude is no fault", "never against another",
      "the answer on a sketch not drawn again stands", "at most three faults, the worst first",
      "at most 12 edits, the whole answer at most 4000 characters", "If mending them needs more, answer {\"edits\": []}.",
      "An empty answer, or one past either bound, is left unapplied and the letter goes on `Finish:`",
      "What a second check still names goes there too", "The judges are told to leave the finish out",
      "`evidence` refuses any other scenario while a `sketch-<letter>` one is declared (ADR 0129)",
      "Each sketch is drawn by a call that has its concept and no other (ADR 0133)",
      "you write no screen of any concept, in the project or out of it, before the judges answer",
      "start the calls in the background", "## While they draw", "the first build: `tide-xcode evidence . --scenario list-loaded",
      "before a `sketch-<letter>` scenario is declared", "the model's tests", "the strings in the other locales",
      "the texts of the finish check's and the judges' calls", "A sketch that is back is compiled at once, not when the last is",
      "the project's minimum system versions (`platforms:` in its `Package.swift`)",
      "any API newer than those versions inside an `if #available` with a fallback",
      "a `GeometryReader`'s first pass may be 0 × 0, so draw nothing then", "a `Canvas` clips at its frame, so make it larger than what hangs past the button",
      "Answer your edits alone, {\"edits\": [{\"old\": \"...\", \"new\": \"...\"}]}",
      "its key object drawn from the concept's own viewpoint", "goes back to a call that has its concept alone",
      "`Picked:`, its line and the picking call's reason, as the calls gave them",
      "`Dropped:`, what of that line it leaves out and why", "`Opens:`, what opening a part is in this concept",
      "The losers' opened items are never drawn", "a line `Finish: <none, or the letters still at fault",
      "a line `Drawn from: ", "each pair judged twice, in both orders", "a pair whose two orders disagree is a tie",
      "of two tied at the top, the one that is not your own first idea", "why every other lost",
      "A field missing or under five words is written to lose: `check` refuses it",
      "sketch each one's first screen before judging (ADR 0115)", "on the first display of each platform the project targets",
      "`- Sketch: `design/sketches/a-ipad-13.png`, `design/sketches/a-mac.png``",
      "or fewer sketches than the project has platforms", "each with its sketch by its absolute path",
      "the owner's pick, or note on parts, wins over the judge's", "never by the agent that wrote them",
      "under letters shuffled anew", "a line `Judged by: <the call>`",
    ] {
    assert_true(out.contains(line), msg=line)
  }
}

///|
async test "the author is told a drawing is true to its numbers in the words the reviewer is given: help screens, a sketch's call and its finish check, an opened part's call" {
  guard @design.find(@design.catalog(), "AD-228") is Some(entry) else {
    fail("no AD-228")
  }
  let words = entry.guidance()
  let (_, screens, _) = run(["help", "screens"])
  assert_eq(screens.split(words).to_array().length(), 2)
  let at = screens.find("## The numbers of a drawing").unwrap()
  assert_true(at < screens.find(words).unwrap())
  let opened = screens[screens.find("## The opened part of a drawing").unwrap():]
  assert_true(opened.contains("the words of The numbers of a drawing"))
  let (_, concepts, _) = run(["help", "concepts"])
  assert_eq(concepts.split(words).to_array().length(), 2)
  assert_true(
    concepts.find(words).unwrap() < concepts.find("## While they draw").unwrap(),
  )
  assert_true(concepts.contains("it breaks the words on numbers below"))
  let (_, design, _) = run(["help", "design"])
  assert_true(
    design.contains("`tide-xcode help screens`, The numbers of a drawing"),
  )
}

///|
async test "the Swift help concepts gives for the sketches' scenarios declares sketch-a, sketch-b and sketch-c" {
  let (code, out, err) = run(["help", "concepts"])
  assert_eq((code, err), (0, ""))
  guard out.find("static var sketches") is Some(at) else {
    fail("help concepts declares no sketches' scenarios")
  }
  let rest = out[at:].to_owned()
  let sketches = rest[:rest.find("\n```").unwrap()]
  // The names it uses, as a new project's Model.swift and Scenarios.swift
  // declare them, `sketch` added as the help asks.
  let source =
    #|enum ListPhase { case loaded([String]) }
    #|struct AppState { var list: ListPhase; var sketch: String? }
    #|struct Scenario<App> {
    #|    let id: String
    #|    init(_ id: String, _ title: String, state: AppState, fixtures: Int) { self.id = id }
    #|}
    #|enum App { static let sample = ["one"], loadsSample = 0 }
    #|extension App {
    $|\{sketches}
    #|}
    #|print(App.sketches.map(\.id).joined(separator: " "))
  let ran = @process.run(
    "sh",
    ["-c", "printf '%s' \"$1\" | xcrun swift -", "sh", source],
    stdout=Collect,
    stderr=Collect,
  )
  assert_eq(
    (ran.stdout_text(), ran.stderr_text()),
    ("sketch-a sketch-b sketch-c\n", ""),
  )
}

///|
async test "help screens gives each kind of screen its measured numbers" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  for
    line in [
      "## A log", "## A collection", "## A collection of words", "## A plan of a place",
      "## A reference", "## A tool of one value", "## A conversation", "## An opened item",
      "## A form", "ui-craft", "MIT", "1032 × 1376", "880 × 560", "`## Reference`",
    ] {
    assert_true(out.contains(line), msg=line)
  }
}

///|
async test "help design and the reviewer name every kind help screens lays out" {
  let (code, screens, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let (code, design, err) = run(["help", "design"])
  assert_eq((code, err), (0, ""))
  let kinds = []
  for line in screens.split("\n") {
    let line = line.to_owned()
    if line.has_prefix("## A ") || line.has_prefix("## An ") {
      kinds.push("a" + line[4:].to_owned())
    }
  }
  assert_eq(kinds.length(), 9)
  for kind in kinds {
    assert_true(design.contains(kind), msg="help design: \{kind}")
    assert_true(@review.instructions.contains(kind), msg="reviewer: \{kind}")
  }
}

///|
async test "help design and help screens say an opened item is read, more than its row, its editing behind Edit" {
  let (code, out, err) = run(["help", "layout"])
  assert_eq((code, err), (0, ""))
  for
    line in [
      "An opened item is read", "its editing waits behind Edit in the bar or in a sheet",
      "A field whose text is the item's name is no detail", "whether it shows more than its row did",
      "(AD-147): a no is a `review`",
    ] {
    assert_true(out.contains(line), msg=line)
  }
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let at = out.find("## An opened item").unwrap()
  assert_true(
    out[at:].contains("Editing waits behind Edit in the bar or in a sheet"),
  )
  assert_true(!out.contains("editable where it is the item's name"))
}

///|
async test "help screens and help design say how a conversation's opened thread declares its docked reply field, which ScenarioTests allows" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let at = out.find("## A conversation").unwrap()
  let end = out.find("## An opened item").unwrap()
  let said = out[at:end]
  for
    line in [
      "declares its reply field in `semantics`", "one `field` after every turn, only its Send after it",
      "`ScenarioTests.swift` reads that as the next turn docked at the foot and passes unedited",
    ] {
    assert_true(said.contains(line), msg=line)
  }
  let (code, out, err) = run(["help", "layout"])
  assert_eq((code, err), (0, ""))
  assert_true(
    out.contains(
      "Its one field may be a conversation's next turn, docked at the thread's foot",
    ),
  )
  // The starter's test holds it so, and an editor inline still fails.
  let scenario = @project.template_text(
    "Tests/TideStarterAppTests/ScenarioTests.swift",
  )
  assert_true(
    scenario.contains(
      "XCTAssertNil(Self.unread(said, saying: [item.title, item.note]), item.id)",
    ),
  )
  assert_true(
    scenario.contains(
      "func testOnlyAConversationsDockedReplyIsAFieldOfAnOpenedItem()",
    ),
  )
}

///|
async test "help gives a quiet second button and a Mac's hard scroll edge, code that compiles at the starter's deployment targets" {
  let (_, screens, _) = run(["help", "screens"])
  let (_, layout, _) = run(["help", "layout"])
  for
    line in [
      "Not `.bordered` in the accent", "3.92:1 on its bordered button", "an accent under 6.5:1 on white",
      "Not borderless in `textPrimary`", "its fill is the system's, which `off_token` does not judge",
    ] {
    assert_true(screens.contains(line), msg=line)
  }
  assert_true(layout.contains("a grey smudge at rest"))
  // On a ground of the app's own the bar has none, and the content stops at it.
  for
    line in [
      "On a ground of the app's own", "`.clipped()` on each vertical `ScrollView` under the bar",
      "`.modifier(ClearTitlebar())`", "not `HardTopEdge`", "its captures draw the same",
      "in the app and in its captures",
      // A dark ground beside the pale one, and the ground under the bar.
       "one that stops at the bar leaves the band white", "A ground dark in the light appearance",
      "`.modifier(DarkTitlebar(ground: DesignTokens.Colors.clay))`", "a live window and its captures ignore it",
      "put `.environment(\\.colorScheme, .dark)` last on it",
    ] {
    assert_true(layout.contains(line), msg=line)
  }
  fn code(page : String, first : String) -> String {
    let rest = page[page.find(first).unwrap():].to_owned()
    rest[:rest.find("\n```").unwrap()].to_owned()
  }

  let source =
    $|import SwiftUI
    $|\{code(layout, "struct HardTopEdge")}
    $|\{code(layout, "struct ClearTitlebar")}
    $|\{code(layout, "struct DarkTitlebar")}
    #|enum DesignTokens {
    #|    enum Controls { static let minimumTarget: CGFloat = 44 }
    #|    enum Colors { static let textPrimary = Color.primary }
    #|}
    #|enum Action { case startAgain(id: String), setAside(id: String) }
    #|extension Bundle { static var module: Bundle { .main } }
    #|struct Quiet: View {
    #|    let item: (id: String, title: String)
    #|    let send: (Action) -> Void
    #|    var body: some View {
    $|\{code(screens, "Button { send(.startAgain")}
    $|\{code(screens, "Button { send(.setAside")}
    #|    }
    #|}
  for
    target in [
      ("macosx", "macos14.0"),
      ("iphonesimulator", "ios17.0-simulator"),
    ] {
    let (sdk, os) = target
    let ran = @process.run(
      "sh",
      [
        "-c", "printf '%s' \"$1\" | xcrun --sdk \"$2\" swiftc -typecheck -target \"arm64-apple-$3\" -",
        "sh", source, sdk, os,
      ],
      stdout=Collect,
      stderr=Collect,
    )
    assert_eq(ran.stderr_text(), "", msg=os)
  }
}

///|
async test "help screens says how a drawing goes to dark, part by part, and the topics that lead to its colours name it" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let at = out.find("## The colours of a drawing in dark").unwrap()
  let end = out.find("## The states of a drawing").unwrap()
  let said = out[at:end]
  for
    line in [
      "part by part, by what each part is for", "what the screen is about and what marks its state",
      "it does not go down with it, 3:1 at least", "stays the dark one, its greys and its shine as they are in light",
      "are opposite in dark too", "told anew by a lit edge", "Texture stays under all of these",
      "It is still night", "split it in two of one light value", "the opened part too",
    ] {
    assert_true(said.contains(line), msg=line)
  }
  for topic in ["design", "concepts"] {
    let (code, out, err) = run(["help", topic])
    assert_eq((code, err), (0, ""))
    assert_true(out.contains("The colours of a drawing in dark"), msg=topic)
  }
}

///|
async test "help screens opens a drawing's part in the drawing, and keeps the panel of rows for words" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let at = out.find("## The opened part of a drawing").unwrap()
  let end = out.find("## A form").unwrap()
  let said = out[at:end]
  for
    line in [
      "each fact written where it is true", "The panel of rows stays for collections of words, references and logs",
      "one scrolling column", "none of its words", "hidden from VoiceOver", ".keyboardShortcut(.cancelAction)",
      "the way back to the whole drawing",
      // A back button only where there is a level above; its command always.
       "in the toolbar only while a part is open", "in the View menu in every state, disabled with none open",
      "if opened != nil {\n        ToolbarItem(placement: .navigation)", ".disabled(state.path.isEmpty)",
      "ToolbarSpacer(.flexible)",
      // Every part is drawn close, not the one the capture shows (ADR 0136).
       "every part of the sample with its facts", "what a sketch's call is told of a `GeometryReader` and a `Canvas` (`tide-xcode help concepts`, Sketch them)",
      "a drawing each", "a call a part, at once", "Never split a note at its full stops",
      // A number points where its step is done, or at nothing (ADR 0142).
       "where the step is done and nowhere else", "draw that place too", "in the words alone, never on another place",
      "A part with one step has no number", "its 1 stays, with its line", "never a default",
      "Look at every part opened, in one draft on one variant, before the evidence",
      "--scenario opened-<id>", "`detail-other`",
    ] {
    assert_true(said.contains(line), msg=line)
  }
  for topic in ["design", "layout"] {
    let (code, out, err) = run(["help", topic])
    assert_eq((code, err), (0, ""))
    assert_true(out.contains("The opened part of a drawing"), msg=topic)
  }
}

///|
async test "help screens gives an opened item's property row as the starter's PropertyRow, and says why not LabeledContent" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let at = out.find("## An opened item").unwrap()
  let end = out.find("## A form").unwrap()
  let said = out[at:end]
  for
    line in [
      "PropertyRow(id: RideID.ridden, label: Text(\"Ridden\", bundle: .module), symbol: \"road.lanes\") {",
      "starts under the label's words", "`LabeledContent` starts it under the symbol",
      "AD-010", "the symbol stands over the label and the value under it", "`id` is its semantic ID",
      "the symbols share one column", "iOS wraps a `Label`'s title back under its icon",
      "the `truncated` warning at accessibility3", "the system's grey, `secondaryLabel`",
      "3.98:1 on the iPhone's rows", "a `contrast` error on every value", "the root's tint marks what can be pressed",
      "AD-159",
    ] {
    assert_true(said.contains(line), msg=line)
  }
  // The row it names is the starter's, with the style and the grey it says.
  let screens = @project.template_text("Sources/TideStarterApp/Screens.swift")
  for
    line in [
      "struct PropertyRow<Value: View>: View {\n    let id: String\n    let label: Text\n    let symbol: String\n",
      "struct WrappingLabelStyle: LabelStyle", "value.foregroundStyle(DesignTokens.Colors.textSecondary)",
      "Image(systemName: symbol).foregroundStyle(DesignTokens.Colors.textSecondary)",
    ] {
    assert_true(screens.contains(line), msg=line)
  }
}

///|
async test "help screens names a field whose name is hidden by its accessibilityLabel alone, as the starter's capability field on the Mac" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let said = out[out.find("## A form").unwrap():]
  let starter = @project.template_text(
    "Sources/TideStarterApp/Capability.swift",
  )
  let help = "axis: .vertical) { EmptyView() }\n    .labelsHidden()\n    .accessibilityLabel(Text(\"Your Line\", bundle: .module))"
  let own = "axis: .vertical) { EmptyView() }\n                .labelsHidden()\n                .accessibilityLabel(Text(field.prompt, bundle: .module))"
  assert_true(said.contains(help), msg=help)
  assert_true(starter.contains(own), msg=own)
}

///|
async test "help screens gives a log's range a segmented picker at extraLarge, a menu at the accessibility sizes, tinted accent, the Mac's segments a neutral tint" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let at = out.find("## A log").unwrap()
  let end = out.find("## A collection").unwrap()
  let said = out[at:end]
  for
    line in [
      ".pickerStyle(.segmented)", ".controlSize(.extraLarge)", "typeSize.isAccessibilitySize",
      ".pickerStyle(.menu)", ".tint(DesignTokens.Colors.accent)", "never the selection's `accent.fill`",
      "32 pt tall", "smaller than 44 pt on iPadOS", "2.85:1", "accessibility3", ".tint(.secondary)",
      "#else", "2.10:1", "AD-224", "Log Session", "11.15:1",
    ] {
    assert_true(said.contains(line), msg=line)
  }
  // The tokens it names are the starter's.
  let tokens = @project.template_text(
    "Sources/TideStarterApp/DesignTokens.swift",
  )
  assert_true(tokens.contains("public static let accent ="))
  assert_true(tokens.contains("public static let accentFill"))
}

///|
async test "help screens draws a log's axis labels as a Text given the format, as AxisValueLabel(format:) formats in the host's locale" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let at = out.find("## A log").unwrap()
  let end = out.find("## A collection").unwrap()
  let said = out[at:end]
  for
    line in [
      "Text(day, format: .dateTime.day().month(.abbreviated))", "never the format given to `AxisValueLabel`",
      "`Locale.current`", "`\\.locale`", "approximations",
    ] {
    assert_true(said.contains(line), msg=line)
  }
  let (_, design, _) = run(["help", "layout"])
  assert_true(design.contains("never `AxisValueLabel(format:)`"))
}

///|
async test "help design says, beside wide, which starter tests go with the list: StarterListTests.swift" {
  let (code, out, err) = run(["help", "layout"])
  assert_eq((code, err), (0, ""))
  let at = out.find("`beside` is a parameter the list screen gains").unwrap()
  let said = out[at:]
  assert_true(
    said.contains("`Tests/<Name>AppTests/StarterListTests.swift`"),
    msg="names the file",
  )
  assert_true(said.contains("delete it with the list"))
  assert_true(said.contains("compiles and passes under `wide` with no edit"))
  // And whichever item an app's `detail` opens: its tests read it.
  assert_true(said.contains("so `detail` may open any item of the sample"))
  // The file it names is one the template writes.
  assert_true(
    @project.template_text("Tests/TideStarterAppTests/StarterListTests.swift") !=
    "",
  )
}

///|
async test "guidance answers the taste entries, each with its basis and licence" {
  let exe = binary()
  let (code, json) = tide(exe, ["guidance", "--kind", "taste"])
  assert_eq((code, field(json, "count")), (0, 77))
  let (_, json) = tide(exe, ["guidance", "--id", "AD-196"])
  guard field(json, "entries") is Array([primary]) else {
    fail("not one entry: \{json.stringify()}")
  }
  assert_eq(field(primary, "basis"), "captures")
  assert_eq(field(field(primary, "source"), "licence"), "MIT")
}

///|
async test "NOTICE names every source but Apple's, with its licence" {
  let notice = @fs.read_text("NOTICE")
  for source in @design.sources {
    guard source.licence is Some(licence) else { continue }
    // The owner and repository of the prefix, `https://github.com/<o>/<r>/…`.
    let parts = source.prefix.split("/").to_array()
    let repo = "https://github.com/\{parts[3]}/\{parts[4]}"
    let licence = if licence == "MIT" {
      "MIT License"
    } else {
      "Apache License 2.0"
    }
    guard notice.find(repo) is Some(at) else { fail("NOTICE lacks \{repo}") }
    let after = notice[at:].to_owned()
    let next = after.find("\n\n").unwrap_or(after.length())
    assert_true(after[:next].contains("Licence: \{licence}"), msg=repo)
  }
  assert_true(
    @fs.read_text("LICENSES/Apache-2.0.txt").contains("Apache License"),
  )
}

///|
async test "taste: TodoTide's captures at 83b3ed7 name each defect its catalog issue saw" {
  // fixtures/review/todo-tide.json transcribes four of TodoTide's captures
  // (evidence/83b3ed7: iOS list-loaded and detail on iPhone, macOS
  // list-loaded and detail), their frames measured on the PNGs.
  let (code, json) = tide(binary(), [
    "review",
    "request",
    "--evidence",
    "\{fixtures}/todo-tide.json",
    "--system",
    "\{fixtures}/todo-tide-system.json",
    "--revision",
    "83b3ed7",
  ])
  assert_eq(code, 0)
  let found = keys(field(json, "findings"))
  for
    defect in [
      // "Plan the first screen" three times: navigation title, heading, field.
      "repeated_text:list/detail#detail.navigation-title",
      // `Save` grey at rest; `Add` grey at rest; the list's form has no
      // prominent action. The detail, pushed under Back, is no modal and
      // asks for none (ADR 0029).
       "primary_action:list/detail#detail.rename", "primary_action:list/list-loaded#items.add",
      "primary_action:list/list-loaded",
      // A white header band over a grey grouped background.
       "backgrounds:list/list-loaded",
      // Sample text "Review it on the host".
       "sample_content:list/list-loaded#item-second",
      // The iOS layout stretched on the Mac: an unbounded text field, no
      // sidebar, no toolbar, iOS targets, a card shell.
       "readable_width:list/list-loaded#items.draft", "mac_navigation:list/detail#detail.back",
      "mac_toolbar:list/list-loaded", "mac_sizing:list/list-loaded#items.add", "card:list/detail#detail.form",
    ] {
    assert_true(
      found.contains(defect),
      msg="\{defect} not in \{found.join(", ")}",
    )
  }
}

///|
async test "review run asks the reviewer its verdict and comparisons at once, in a bounded pool, saying how far it is" {
  let exe = binary()
  @scratch.with_dir("pool", async fn(dir) {
    let (_, request) = tide(
      exe,
      ["review", "request", ..change("r2", "r2", base="r1")],
    )
    let request_path = save(dir, "request.json", request)
    // Nine answers of a second each: the verdict and eight comparisons, nine
    // seconds one after another, one second or so in a pool.
    let env = reviewer("review")
    env["REVIEWER_DELAY"] = "1"
    let start = @async.now()
    let ran = @process.run(
      exe,
      ["review", "run", "--request", request_path],
      extra_env=env,
      stdin=Empty,
      stdout=Collect,
      stderr=Collect,
      accepted_exit_code=_ => true,
    )
    let took = @async.now() - start
    assert_eq(ran.exit_code, 0)
    guard field(@json.parse(ran.stdout_text()), "preferences")
      is Array(preferences) else {
      fail("no preferences")
    }
    assert_eq(preferences.length(), 8)
    assert_true(took < 5000L, msg="took \{took} ms")
    let err = ran.stderr_text()
    assert_true(
      err.contains("review run: asking 1 verdict and 8 comparisons,"),
      msg=err,
    )
    assert_true(err.contains("review run: compared 8 of 8"), msg=err)
    // The verdict request's size is said, each capture's detail file in it
    // there for the stand-in to find, or it would have exited 4.
    assert_true(
      err.contains("review run: the reviewer reads a verdict request of "),
      msg=err,
    )
  })
}

///|
async test "a verdict in many parts and the comparisons share one pool: never more reviewers at once than it holds" {
  let exe = binary()
  @scratch.with_dir("shared-pool", async fn(dir) {
    // Beside the change's captures, 88 new screens of four captures each: a
    // verdict in 12 parts, and the change's 8 comparisons.
    let evidence = @json.parse(@fs.read_text("\{fixtures}/r2.json"))
    guard evidence is Object(e) && e.get("captures") is Some(Array(all)) else {
      fail("no captures")
    }
    let home = all.filter(c => field(c, "screen") == "Home")
    let captures = all.copy()
    for i in 0..<88 {
      for c in home {
        guard c is Object(c) else { fail("no capture") }
        let c = c.copy()
        c["screen"] = Json::string("Home\{i}")
        captures.push(Json::object(c))
      }
    }
    e["captures"] = Json::array(captures)
    let args = change("r2", "r2", base="r1")
    args[1] = save(dir, "evidence.json", evidence)
    let (_, request) = tide(exe, ["review", "request", ..args])
    let running = "\{dir}/running"
    @fs.mkdir(running, permission=0o700)
    let env = reviewer("review")
    env["REVIEWER_DELAY"] = "1"
    env["REVIEWER_RUNNING"] = running
    let ran = @process.run(
      exe,
      ["review", "run", "--request", save(dir, "request.json", request)],
      extra_env=env,
      stdin=Empty,
      stdout=Collect,
      stderr=Collect,
      accepted_exit_code=_ => true,
    )
    let err = ran.stderr_text()
    assert_eq(ran.exit_code, 0, msg=err)
    assert_true(err.contains("asking 12 verdicts"), msg=err)
    assert_true(err.contains("and 8 comparisons,"), msg=err)
    let seen = [
      for l in @fs.read_text("\{running}/seen").split("\n") if l != "" => l
    ]
    assert_eq(seen.length(), 20)
    for n in seen {
      assert_true(
        @string.parse_int(n.trim()) <= @core.reviewer_pool,
        msg="\{n} at once",
      )
    }
  })
}

///|
async test "one comparison answered badly costs that comparison alone: a wrong id is its own, garbage is asked again and after the rest, garbage every time is named, exit 20, and `--last` asks it alone" {
  let exe = binary()
  @scratch.with_dir("slip", async fn(dir) {
    let (_, request) = tide(
      exe,
      ["review", "request", ..change("r2", "r2", base="r1")],
    )
    let request_path = save(dir, "request.json", request)
    let run = async fn(
      env : Map[String, String],
      last : Array[String],
    ) -> (Int32, Json, String) {
      let ran = @process.run(
        exe,
        ["review", "run", "--request", request_path, ..last],
        extra_env=env,
        stdin=Empty,
        stdout=Collect,
        stderr=Collect,
        accepted_exit_code=_ => true,
      )
      (ran.exit_code, @json.parse(ran.stdout_text()), ran.stderr_text())
    }
    let count = (record : Json) => {
      guard field(record, "preferences") is Array(p) else { -1 }
      p.length()
    }
    // Every comparison echoes the review request's digest, the id a reviewer
    // once copied in place of the comparison's: each answer is its own still.
    let env = reviewer("review")
    guard field(request, "digest") is String(request_digest) else {
      fail("no digest")
    }
    env["REVIEWER_ECHO"] = request_digest
    let (code, record, err) = run(env, [])
    assert_eq((code, count(record)), (0, 8), msg=err)
    let check = async fn(record : Json) -> (Int32, Json) {
      tide(
        exe,
        [
          "review",
          "check",
          ..change("r2", "r2", base="r1"),
          "--record",
          save(dir, "review.json", record),
          "--explanations",
          "\{fixtures}/explanations.json",
        ],
      )
    }
    let name = "`SignIn/empty@iOS,390x844,light,en,large` (new_first)"
    // One comparison answered with no JSON the first time is asked again.
    let bad = "\"capture\":\"SignIn/empty@iOS,390x844,light,en,large\",\"order\":\"new_first\""
    let env = reviewer("review")
    env["REVIEWER_BAD"] = bad
    env["REVIEWER_ONCE"] = dir
    let (code, record, err) = run(env, [])
    assert_eq((code, count(record)), (0, 8), msg=err)
    assert_true(err.contains("asking once more"), msg=err)
    // Unanswered both times it is first asked: asked again after the rest,
    // and the record is whole, which check does not name.
    let env = reviewer("review")
    env["REVIEWER_BAD"] = bad
    env["REVIEWER_ONCE"] = "\{dir}/twice"
    env["REVIEWER_TIMES"] = "2"
    @fs.mkdir("\{dir}/twice")
    let (code, record, err) = run(env, [])
    assert_eq((code, count(record)), (0, 8), msg=err)
    assert_true(
      err.contains("1 comparison unanswered, asking each once more"),
      msg=err,
    )
    assert_eq(field(record, "uncompared"), Json::null())
    // None left, none named left.
    assert_true(!err.contains("uncompared;"), msg=err)
    let (code, json) = check(record)
    assert_eq(
      (code, field(json, "reviewer")),
      (0, "done"),
      msg=json.stringify(),
    )
    assert_true(!json.stringify().contains(name), msg=json.stringify())
    // Never answered: the verdict and the other seven stay, the run names
    // the one left out and exits 20, and so does check.
    let env = reviewer("review")
    env["REVIEWER_BAD"] = bad
    let (code, partial, err) = run(env, [])
    assert_eq((code, count(partial)), (20, 7), msg=err)
    assert_true(field(partial, "verdict") is Object(_))
    assert_true(err.contains("left \{name} uncompared"), msg=err)
    guard field(partial, "uncompared") is Array([left]) else {
      fail("uncompared: \{partial.stringify()}")
    }
    assert_eq(field(left, "capture"), "SignIn/empty@iOS,390x844,light,en,large")
    assert_eq(field(left, "order"), "new_first")
    let (code, json) = check(partial)
    assert_eq((code, field(json, "reviewer")), (20, "incomplete"))
    assert_true(json.stringify().contains(name), msg=json.stringify())
    // Run again with that record as `--last` on the same request: only the
    // one comparison is asked, not the verdict (a reviewer that fails every
    // verdict answers it), and the record is whole, its verdict kept.
    let (code, whole, err) = run(reviewer("fail"), [
      "--last",
      save(dir, "partial.json", partial),
    ])
    assert_eq((code, count(whole)), (0, 8), msg=err)
    assert_true(err.contains("asking only the 1 comparisons it lacks"), msg=err)
    assert_eq(field(whole, "verdict"), field(partial, "verdict"))
    assert_eq(field(whole, "uncompared"), Json::null())
    let (code, json) = check(whole)
    assert_eq(
      (code, field(json, "reviewer")),
      (0, "done"),
      msg=json.stringify(),
    )
  })
}

///|
async test "a verdict printed twice, or with a sentence before or after it, is that verdict: recorded with no second ask" {
  let exe = binary()
  @scratch.with_dir("twice", async fn(dir) {
    let (_, request) = tide(
      exe,
      ["review", "request", ..change("r2", "r2", base="r1")],
    )
    let request_path = save(dir, "request.json", request)
    let (_, once) = tide(
      exe,
      ["review", "run", "--request", request_path],
      env=reviewer("review"),
    )
    for mode in ["twice", "before", "after"] {
      let ran = @process.run(
        exe,
        ["review", "run", "--request", request_path],
        extra_env=reviewer(mode),
        stdin=Empty,
        stdout=Collect,
        stderr=Collect,
        accepted_exit_code=_ => true,
      )
      let err = ran.stderr_text()
      let record = @json.parse(ran.stdout_text())
      assert_eq(
        (ran.exit_code, field(record, "kind")),
        (0, "tide-xcode.review"),
        msg="\{mode}: \{err}",
      )
      assert_true(
        !err.contains("no verdict") && !err.contains("once more"),
        msg="\{mode}: \{err}",
      )
      assert_eq(field(record, "verdict"), field(once, "verdict"), msg=mode)
    }
  })
}

///|
async test "a verdict and a comparison with a raw line break, tab and carriage return in a string are read as them, a sentence beside: recorded with no second ask" {
  let exe = binary()
  @scratch.with_dir("raw", async fn(dir) {
    let (_, request) = tide(
      exe,
      ["review", "request", ..change("r2", "r2", base="r1")],
    )
    let ran = @process.run(
      exe,
      ["review", "run", "--request", save(dir, "request.json", request)],
      extra_env=reviewer("raw"),
      stdin=Empty,
      stdout=Collect,
      stderr=Collect,
      accepted_exit_code=_ => true,
    )
    let err = ran.stderr_text()
    assert_eq(ran.exit_code, 0, msg=err)
    assert_true(
      !err.contains("no verdict") && !err.contains("once more"),
      msg=err,
    )
    let record = @json.parse(ran.stdout_text())
    guard field(field(record, "verdict"), "findings") is Array([finding, ..]) else {
      fail("no findings")
    }
    assert_eq(
      field(finding, "finding"),
      "Sign in and Forgot password? compete\nfor\tattention\rnow.",
    )
    guard field(record, "preferences") is Array(preferences) else {
      fail("no preferences")
    }
    assert_eq(preferences.length(), 8)
    for p in preferences {
      assert_eq(field(p, "reason"), "The first\nreads\tmore\rcalmly.")
    }
  })
}

///|
async test "evidence and a review request with a raw line break in a string are refused as no JSON" {
  let exe = binary()
  @scratch.with_dir("raw-files", async fn(dir) {
    let broken = "\{dir}/broken.json"
    let raw = "{\"kind\":\"a\nb\"}"
    @fs.write_text(broken, raw, create_mode=CreateOrTruncate)
    let args = change("r2", "r2")
    args[1] = broken
    for
      command in [
        ["review", "request", ..args],
        ["review", "run", "--request", broken],
      ] {
      let (code, answer) = tide(exe, command, env=reviewer("review"))
      let said = answer.stringify()
      assert_true(code != 0 && said.contains("is not JSON"), msg=said)
    }
  })
}

///|
async test "a verdict with a field of its own and captures left out makes an incomplete record, exit 20, and `--last` asks those captures alone" {
  let exe = binary()
  @scratch.with_dir("left-out", async fn(dir) {
    let (_, request) = tide(
      exe,
      ["review", "request", ..change("r2", "r2", base="r1")],
    )
    guard field(request, "scope") is Array(scope) else { fail("no scope") }
    let ids = scope.map(c => field(c, "capture"))
    let request_path = save(dir, "request.json", request)
    let run = async fn(mode : String, last : Array[String]) {
      let ran = @process.run(
        exe,
        ["review", "run", "--request", request_path, ..last],
        extra_env=reviewer(mode),
        stdin=Empty,
        stdout=Collect,
        stderr=Collect,
        accepted_exit_code=_ => true,
      )
      (ran.exit_code, @json.parse(ran.stdout_text()), ran.stderr_text())
    }
    // It examines the first capture it is asked, and so the second once
    // asked again of those left.
    let (code, partial, err) = run("noted", [])
    assert_eq((code, field(partial, "kind")), (20, "tide-xcode.review"))
    let verdict = field(partial, "verdict")
    assert_eq(field(verdict, "examined"), Json::array(ids[:2].to_owned()))
    assert_eq(field(verdict, "notes"), [
      "note: I opened one capture.", "note: I opened one capture.",
    ])
    assert_true(err.contains("noted: note: I opened one capture."), msg=err)
    guard ids[2] is String(left) else { fail("no id") }
    assert_true(err.contains(left), msg=err)
    let (code, whole, err) = run("review", [
      "--last",
      save(dir, "partial.json", partial),
    ])
    assert_eq(code, 0, msg=err)
    assert_true(
      err.contains("asking only the \{ids.length() - 2} captures"),
      msg=err,
    )
    assert_true(err.contains("and \{ids.length() - 2} detail files"), msg=err)
    assert_eq(field(field(whole, "verdict"), "examined"), Json::array(ids))
    assert_eq(field(whole, "preferences"), field(partial, "preferences"))
    let (_, json) = tide(
      exe,
      [
        "review",
        "check",
        ..change("r2", "r2", base="r1"),
        "--record",
        save(dir, "whole.json", whole),
      ],
    )
    assert_eq(field(json, "reviewer"), "done")
  })
}

///|
/// The path, and the bytes, of a frame cropped from a real capture: `one`
/// drawn and settled are one level of 255 apart, `two` two levels.
async fn frame(name : String) -> (String, Bytes) {
  guard @env.current_dir() is Some(here) else { fail("no current directory") }
  let path = "\{here}/fixtures/frame/\{name}.png"
  (path, @fs.read_binary(path))
}

///|
async test "a screen drawn again one colour level apart is unchanged, and two levels apart changed" {
  let exe = binary()
  @scratch.with_dir("review", async fn(dir) {
    // The evidence of `revision`, one capture of each screen, its image and
    // the image its digest is of.
    let evidence = async fn(
      revision : String,
      captures : Array[(String, String, String)],
    ) {
      let drawn = []
      for c in captures {
        let (screen, image, named) = c
        let json : Json = {
          "screen": Json::string(screen),
          "state": "open",
          "variant": {
            "platform": "iOS",
            "size": "393x852",
            "appearance": "light",
            "locale": "en",
            "text_size": "large",
          },
          "host": "iOS",
          "digest": Json::string(
            "sha256:\{@approval.sha256_hex(frame(named).1)}",
          ),
          "image": Json::string(frame(image).0),
          "elements": [],
        }
        drawn.push(json)
      }
      save(dir, "\{revision}.json", {
        "kind": "tide-xcode.evidence",
        "version": 1,
        "revision": Json::string(revision),
        "captures": Json::array(drawn),
      })
    }
    let base = evidence("a", [
      ("Settled", "one-drawn", "one-drawn"),
      ("Moved", "two-drawn", "two-drawn"),
      // Its picture was replaced since: it is compared with nothing.
      ("Replaced", "one-settled", "one-drawn"),
    ])
    let now = evidence("b", [
      ("Settled", "one-settled", "one-settled"),
      ("Moved", "two-settled", "two-settled"),
      ("Replaced", "one-settled", "one-settled"),
    ])
    let (code, json) = tide(exe, [
      "review",
      "request",
      "--evidence",
      now,
      "--base",
      base,
      "--system",
      "\{fixtures}/design-system.json",
      "--revision",
      "b",
    ])
    assert_eq(code, 0)
    assert_eq(field(json, "changed"), [
      "Moved/open@iOS,393x852,light,en,large", "Replaced/open@iOS,393x852,light,en,large",
    ])
  })
}

///|
async test "a review request carries the design plan beside the design system, and an edited plan makes another request" {
  let exe = binary()
  @scratch.with_dir("plan", async fn(dir) {
    @fs.write_text(
      "\{dir}/design-system.json",
      @fs.read_text("\{fixtures}/design-system.json"),
    )
    let ask = async fn() {
      let (code, json) = tide(exe, [
        "review",
        "request",
        "--evidence",
        "\{fixtures}/r1.json",
        "--system",
        "\{dir}/design-system.json",
        "--revision",
        "r1",
      ])
      assert_eq(code, 0)
      json
    }
    let none = ask()
    assert_eq(field(none, "plan"), Json::null())
    @fs.write_text("\{dir}/plan.md", "## The signature\n\nThe glaze swatch.\n")
    let named = ask()
    assert_eq(field(named, "plan"), "## The signature\n\nThe glaze swatch.\n")
    assert_true(field(named, "digest") != field(none, "digest"))
    // The reviewer is told to warn, and `review run` takes the request.
    guard field(named, "instructions") is String(told) else { fail("none") }
    assert_true(
      told.contains("neither a signature nor a reason for none") &&
      told.contains("Raise one `warning`"),
    )
    let (code, _) = tide(
      exe,
      ["review", "run", "--request", save(dir, "request.json", named)],
      env=reviewer("pass"),
    )
    assert_eq(code, 0)
  })
}

///|
async test "help design says a wide grid grows its cells first and its count second, with a fit to copy and what the room left holds" {
  let (code, out, err) = run(["help", "layout"])
  assert_eq((code, err), (0, ""))
  for
    line in [
      "its cells first and their count second", "struct Fit", "GeometryReader { room in",
      "GridItem(.fixed(fit.side)", "the drawing, its name and its spacing scaled with the cell",
      "The plan says what the room left holds",
    ] {
    assert_true(out.contains(line), msg=line)
  }
  assert_false(
    out.contains("a grid's `GridItem(.adaptive(minimum:))` fits more to a row"),
  )
}

///|
async test "help design's Fit sizes the grid by both dimensions and scrolls at the accessibility minimum" {
  let (code, out, err) = run(["help", "layout"])
  assert_eq((code, err), (0, ""))
  let start = out.find("struct Fit {").unwrap()
  let end = start + out[start:].find("\n}").unwrap() + 2
  let script =
    $|import Foundation
    $|\{out[start:end]}
    #|func grid(_ count: Int, _ height: CGFloat, least: CGFloat, tall: CGFloat) {
    #|    let fit = Fit(count: count, room: CGSize(width: 1000, height: height),
    #|                  least: least, most: 300, tall: tall, spacing: 8)
    #|    print(fit.columns, fit.side, fit.scale == 1)
    #|}
    #|grid(12, 1153.5, least: 116, tall: 1)
    #|grid(12, 1096, least: 116, tall: 1.5)
    #|grid(81, 1153.5, least: 116, tall: 1)
    #|grid(37, 1153.5, least: 160, tall: 1)
  let ran = @process.run(
    "swift",
    ["-e", script],
    stdout=Collect,
    stderr=Collect,
  )
  assert_eq(
    ran.stdout_text(),
    "3 282.375 false\n4 240.0 false\n8 118.0 true\n6 160.0 true\n",
  )
}

///|
async test "help screens keeps a drawing's parts in place, and help layout's Fit for one keeps its columns as an item opens or is added" {
  let (code, screens, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let at = screens.find("## The parts of a drawing\n").unwrap()
  let said = screens[at + 3:].to_owned()
  let parts = said[:said.find("\n## ").unwrap()].to_owned()
  for
    line in [
      "A part keeps its place", "it takes a free place", "the window's own size class or the text size",
      "`tide-xcode help layout`",
    ] {
    assert_true(parts.contains(line), msg=line)
  }
  let (_, out, _) = run(["help", "layout"])
  assert_true(out.contains("`tide-xcode help screens`, The parts of a drawing"))
  let code_from = start => {
    let at = out.find(start).unwrap()
    out[at:at + out[at:].find("\n}").unwrap() + 2].to_owned()
  }
  // The 13-inch iPad's room, the Mac's and the unfolded Duo's: a line each
  // of the columns with none open, one open, one more part, a row more.
  let script =
    $|import Foundation
    $|\{code_from("struct Fit {")}
    $|\{code_from("extension Fit {")}
    #|for (width, height, least) in [(1000.0, 1180.0, 112.0), (1088, 690, 112), (835, 560, 112), (1000, 1180, 240)] {
    #|    let beside = width - 360
    #|    func fit(_ count: Int, _ room: Double) -> Fit {
    #|        Fit(places: 12, count: count, closed: CGSize(width: width, height: height), beside: beside,
    #|            room: CGSize(width: room, height: height), least: least, most: 300, tall: 1.5, spacing: 12)
    #|    }
    #|    let fits = [fit(12, width), fit(12, beside), fit(13, beside), fit(30, beside)]
    #|    print(fits.map(\.columns), fits.allSatisfy { $0.side >= least }, fits[1].side < fits[0].side || fits[0].side == least)
    #|}
  let ran = @process.run(
    "swift",
    ["-e", script],
    stdout=Collect,
    stderr=Collect,
  )
  assert_eq(
    ran.stdout_text(),
    "[4, 4, 4, 4] true true\n[5, 5, 5, 5] true true\n[3, 3, 3, 3] true true\n[2, 2, 2, 2] true true\n",
  )
}

///|
async test "help design says, by `Fit`, how many items `list-many` holds so a Fit grid still scrolls on the 13-inch iPad" {
  let (code, out, err) = run(["help", "layout"])
  assert_eq((code, err), (0, ""))
  // A `Fit` grows its cells until every item fits, so a
  // `list-many` it can fit shows whole and `many_fits` warns.
  guard out.find("struct Fit") is Some(fit) else { fail("no Fit") }
  guard out.find(
      "`list-many` holds more items than the 13-inch iPad's room fits at `least`",
    )
    is Some(many) else {
    fail("no sentence on list-many by Fit")
  }
  assert_true(many > fit && many - fit < 4000)
  assert_true(
    out.contains("nine columns of 104 pt by eight rows, 72: 81 or more"),
  )
}

///|
async test "help design says which side of a wide window the content takes, with the inspector's layout worked from the starter" {
  let (code, out, err) = run(["help", "layout"])
  assert_eq((code, err), (0, ""))
  for
    line in [
      "Rows of words, as a to-do's, go in a split view's sidebar", "A drawing, a grid or a chart takes the wide place",
      "The plan's line on the first screen says which, and how wide the main content is",
      "a reason that speaks only of the empty pane does not answer it", "`wide` takes the place of `split`",
      ".inspector(isPresented:", "`beside` is a parameter the list screen gains",
      "an accent that reads 4.5:1 on white may not there", "shown `alone()`, which holds their lines to a readable length",
      ".onDeleteCommand { if let id = opened?.id { send(.delete(id: id)) } }", "the starter's Delete-key test presses it there",
      "`alone(on: DesignTokens.Colors.surfaceBase)`", "ItemDetailScreen(item: item, closes: true, send: send)",
      "`closes` is a parameter the detail screen gains", "ToolbarItem(placement: .cancellationAction)",
      "Image(systemName: \"xmark\")", "the inspector's size class is compact", "Image(systemName: \"sidebar.trailing\")",
      ".keyboardShortcut(.cancelAction)", "CommandGroup(after: .sidebar)", ".keyboardShortcut(\"i\", modifiers: [.command, .option])",
      "The Mac's Close is the toolbar's Hide Inspector", ".frame(minWidth: Self.least.width, minHeight: Self.least.height)",
      "plus the inspector's `min` beside it", "+ inspectorLeast", "`room.size.width` reads 672 beside the 360 pt inspector, `room.safeAreaInsets.trailing` 360",
      "the Mac (macOS 27.3), in a 900 pt window, reads 540", "Never subtract the inspector's width from that room",
      "size it by the width too", "`.clipped()` on its `ScrollView(.horizontal)` ends it at the room's edge",
      ".inspectorColumnWidth(min: Self.inspectorLeast", "or its item opens in a sheet",
      "it cannot tell a `least` that leaves the inspector out", "if let windowTitle { return Text(verbatim: windowTitle) }",
      "windowTitle: Self.windowTitle(in: state)", "changes the function, never the test",
      "The undo bar, `beside` or not, stands at the top on the Mac", "never in a scroll view's top inset",
      "Raise nothing about its name or its disabled state", "ToolbarItem(placement: .primaryAction) { edit.tint(closes ? DesignTokens.Colors.textPrimary : DesignTokens.Colors.accent) }",
      "the accent does not reach 4.5:1 there in dark", "if #available(iOS 26.0, *) { ToolbarSpacer(.fixed, placement: .primaryAction) }",
      "draws them as two capsules, Edit's and the trash's", "Edit and the toggle both take the root's accent",
      "Delete takes the label's colour, `text.primary`", @review.mac_detail_rule,
    ] {
    assert_true(out.contains(line), msg=line)
  }
}

///|
async test "help design says a chart and its list are not both whole, a chart is read by its labels, and a color means one thing" {
  let (code, out, err) = run(["help", "layout"])
  assert_eq((code, err), (0, ""))
  for
    line in [
      "A chart and a list of the same items are not both whole on one screen", "Either the chart is the way in, a mark pressed opening its item, and the list is short or a step away",
      "or the list is the screen and the chart a small header over it", "a label at the mark or line it explains, no caption saying how to read it",
      "One color means one thing on a screen", "A chart over a list stays a fair answer",
    ] {
    assert_true(out.contains(line), msg=line)
  }
  let (_, design, _) = run(["help", "design"])
  assert_true(
    design.contains(
      "The check is asked again where a chart or drawing on the screen already marks the same thing",
    ),
  )
}

///|
async test "chart_empty: Somn's v1 chart, its grid and rule alone, warns on the iPad's host and the Mac's; v2's bars do not" {
  let exe = binary()
  let found = async fn(evidence : String) -> Array[(String, Json)] {
    let (code, json) = tide(exe, [
      "review",
      "request",
      "--evidence",
      "fixtures/chart/\{evidence}.json",
      "--system",
      "\{fixtures}/design-system.json",
      "--revision",
      "somn",
    ])
    assert_eq(code, 0)
    guard field(json, "findings") is Array(findings) else { return [] }
    findings
    .filter(f => field(f, "rule") is String("chart_empty"))
    .map(f => {
      guard field(f, "key") is String(k) else { ("", Json::null()) }
      (k, field(f, "captures"))
    })
  }
  assert_eq(found("empty"), [
    (
      "chart_empty:list/list-loaded#nights.chart",
      [
        "list/list-loaded@iPadOS,1032x500,dark,en,large", "list/list-loaded@macOS,880x350,light,en,large",
      ],
    ),
  ])
  assert_eq(found("drawn"), [])
}

///|
async test "help design's chart_empty names both silent causes: height: on a numeric y, a .ratio width on a numeric scale" {
  guard rule_page(ChartEmpty)
    .split("\n")
    .find_first(l => l.has_prefix("- `chart_empty`: "))
    is Some(line) else {
    fail("its topic has no `chart_empty` paragraph")
  }
  let line = line.to_owned()
  assert_true(line.contains("`height:` on a numeric `y`"), msg=line)
  assert_true(line.contains("`.ratio(…)` on a numeric scale"), msg=line)
  assert_true(line.contains("`.fixed(6)`"), msg=line)
}

///|
async test "help design holds the review to two tiers: craft the gate, the bar measured or asked, and preferences judged by neither" {
  let (code, out, err) = run(["help", "design"])
  assert_eq((code, err), (0, ""))
  for
    line in [
      "The review holds a change to two tiers. The gate is craft", "The bar is excellence",
      "`record_list` (review)", "`form_detail` (review)", "`leading_marks` (review)",
      "`type_styles` (review)", "under `bar` in `review check`'s answer", "it blocks nothing",
      "The plan's `## Preferences` records the choices good designers split on",
    ] {
    assert_true(out.contains(line), msg=line)
  }
  for rule in [@review.Rule::RecordList, FormDetail, LeadingMarks, TypeStyles] {
    let line = "- `\{@help.Table::code(rule)}`: Review, the bar."
    assert_true(rule_page(rule).contains(line), msg=line)
  }
}

///|
async test "help design says `reference` leaves the row `Fit` may leave under its grid uncounted" {
  let (code, out, err) = run(["help", "layout"])
  assert_eq((code, err), (0, ""))
  assert_true(
    out.contains(
      "`reference` does not count that remainder as bare, a cell's height and its spacing under a grid",
    ),
  )
}

///|
async test "a design plan edited between `review request` and `review check` is named as what makes the record stale" {
  let exe = binary()
  @scratch.with_dir("plan-edited", async fn(dir) {
    @fs.write_text(
      "\{dir}/design-system.json",
      @fs.read_text("\{fixtures}/design-system.json"),
    )
    @fs.write_text("\{dir}/plan.md", "## The signature\n\nThe glaze swatch.\n")
    let args = [
      "--evidence",
      "\{fixtures}/r1.json",
      "--system",
      "\{dir}/design-system.json",
      "--revision",
      "r1",
    ]
    let (_, request) = tide(exe, ["review", "request", ..args])
    let (code, record) = tide(
      exe,
      ["review", "run", "--request", save(dir, "request.json", request)],
      env=reviewer("pass"),
    )
    assert_eq(code, 0)
    let record_path = save(dir, "review.json", record)
    // The next revision's notes, added while the review ran.
    @fs.write_text(
      "\{dir}/plan.md",
      "## The signature\n\nThe glaze swatch.\n\nNext: a kiln log.\n",
    )
    let (code, json) = tide(
      exe,
      ["review", "check", ..args, "--record", record_path],
    )
    assert_eq((code, field(json, "reviewer")), (20, "stale"))
    guard field(json, "blocking") is Array(blocking) &&
      blocking.iter().find_first(b => b is String(s) && s.contains("stale"))
      is Some(String(stale)) else {
      fail("no stale reason: \{json.stringify()}")
    }
    assert_true(
      stale.contains(
        "the revision and the captures of scope are the same, but the design plan differs",
      ) &&
      stale.contains(
        "read from the working tree at `request` and again at `check`",
      ) &&
      !stale.contains("findings, guidance"),
      msg=stale,
    )
  })
  let (_, out, _) = run(["help", "design"])
  assert_true(
    out.contains("is read from the working tree at step 3 and again at step 5"),
  )
}

///|
async test "a tide-xcode upgraded between `review run` and `review check` names both versions, and the record stands" {
  let exe = binary()
  @scratch.with_dir("upgraded", async fn(dir) {
    let args = [
      "--evidence",
      "\{fixtures}/r1.json",
      "--system",
      "\{fixtures}/design-system.json",
      "--revision",
      "r1",
    ]
    let (_, request) = tide(exe, ["review", "request", ..args])
    assert_eq(
      field(request, "made_by"),
      Json::string("\{@core.binary} \{version}"),
    )
    // The request as another version, of other instructions, asked it.
    guard request is Object(body) else { fail("no request") }
    body.remove("digest")
    body.remove("made_by")
    body["instructions"] = "Judge the captures."
    body["digest"] = Json::string(
      @review.digest(Json::object(body).stringify()),
    )
    body["made_by"] = "tide-xcode 0.0.1"
    let (code, record) = tide(
      exe,
      [
        "review",
        "run",
        "--request",
        save(dir, "request.json", Json::object(body)),
      ],
      env=reviewer("pass"),
    )
    assert_eq(code, 0)
    let (_, checked) = tide(
      exe,
      ["review", "check", ..args, "--record", save(dir, "review.json", record)],
    )
    assert_eq(field(checked, "reviewer"), "done")
    guard field(checked, "other_version") is String(said) else {
      fail("no versions: \{checked.stringify()}")
    }
    assert_true(
      said.contains("tide-xcode 0.0.1") && said.contains(version),
      msg=said,
    )
  })
  let (_, out, _) = run(["review", "--help"])
  assert_true(
    out.contains(
      "One whose request another version made and that differs in `instructions` alone is not stale",
    ),
  )
}

///|
async test "a tide-xcode whose catalog changed one entry since the record asks of it alone with `--last`, and the record then passes `check`" {
  let exe = binary()
  @scratch.with_dir("catalog-upgraded", async fn(dir) {
    let args = [
      "--evidence",
      "\{fixtures}/r1.json",
      "--system",
      "\{fixtures}/design-system.json",
      "--revision",
      "r1",
    ]
    let (_, request) = tide(exe, ["review", "request", ..args])
    // The request as another version asked it, one entry worded otherwise.
    guard request is Object(body) && body.get("guidance") is Some(Array(all)) else {
      fail("no request")
    }
    let body = body.copy()
    body.remove("digest")
    body.remove("made_by")
    body["guidance"] = Json::array(
      all.map(e => {
        guard e is Object(e) && e.get("id") == Some("AD-194") else { return e }
        let e = e.copy()
        e["guidance"] = "As it was."
        Json::object(e)
      }),
    )
    body["digest"] = Json::string(
      @review.digest(Json::object(body).stringify()),
    )
    body["made_by"] = "tide-xcode 0.0.1"
    let old = save(dir, "old.json", Json::object(body))
    let (code, record) = tide(
      exe,
      ["review", "run", "--request", old],
      env=reviewer("review"),
    )
    assert_eq(code, 0)
    let last = save(dir, "review.json", record)
    let (code, checked) = tide(
      exe,
      ["review", "check", ..args, "--record", last],
    )
    assert_eq((code, field(checked, "reviewer")), (20, "incomplete"))
    // The stand-in raises AD-006 whatever it is asked: judged before, so
    // the record keeps its first one alone.
    let ran = @process.run(
      exe,
      [
        "review",
        "run",
        "--request",
        save(dir, "request.json", request),
        "--last",
        last,
      ],
      extra_env=reviewer("warning"),
      stdin=Empty,
      stdout=Collect,
      stderr=Collect,
      accepted_exit_code=_ => true,
    )
    let err = ran.stderr_text()
    assert_eq(ran.exit_code, 0, msg=err)
    assert_true(
      err.contains(
        "an upgrade changed the guidance of AD-194 since the last record: asking only of it",
      ),
      msg=err,
    )
    let whole = @json.parse(ran.stdout_text())
    assert_eq(field(whole, "findings"), field(record, "findings"))
    let (_, checked) = tide(
      exe,
      ["review", "check", ..args, "--record", save(dir, "whole.json", whole)],
    )
    assert_eq(field(checked, "reviewer"), "done")
  })
}

///|
async test "help screens names, for each kind with no sidebar wide, the starter tests that go with the sidebar" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  fn section(kind : String) -> String {
    let at = out.find("## " + kind + "\n").unwrap()
    let rest = out[at + 3:].to_owned()
    let end = rest.find("\n## ").unwrap_or(rest.length())
    rest[:end].to_owned()
  }

  let every = section("Every kind")
  for
    line in [
      "`Tests/<Name>AppTests/StarterListTests.swift`", "`ItemListScreen(sidebar:)`",
      "`AppRoot.pane`", "`AppRoot.sidebarWidth`", "`TickableRow`", "`ScenarioTests.swift`",
    ] {
    assert_true(every.contains(line), msg=line)
  }
  for
    kind in [
      "A log", "A collection", "A plan of a place", "A tool of one value", "A conversation",
    ] {
    assert_true(
      section(kind).contains("`StarterListTests.swift` goes with the sidebar"),
      msg=kind,
    )
  }
  for kind in ["A collection of words", "A reference"] {
    assert_true(
      !section(kind).contains("`StarterListTests.swift` goes"),
      msg=kind,
    )
  }
  // The file and the names it holds are the template's.
  let file = @project.template_text(
    "Tests/TideStarterAppTests/StarterListTests.swift",
  )
  for
    name in ["sidebar:", "AppRoot.pane", "AppRoot.sidebarWidth", "TickableRow"] {
    assert_true(file.contains(name), msg=name)
  }
}

///|
async test "help screens names the starter's sidebar tests a reference changes: the to-do's row, and a sidebar grouped in sections" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  fn section(kind : String) -> String {
    let at = out.find("## " + kind + "\n").unwrap()
    let rest = out[at + 3:].to_owned()
    let end = rest.find("\n## ").unwrap_or(rest.length())
    rest[:end].to_owned()
  }

  let every = section("Every kind")
  for
    line in [
      "`testARowsWordsStartEveryLineAtOneEdge`", "`TickableRow(item:inset:toggle:open:)`",
      "`testTheSidebarHoldsARowWithNoItems`", "`Section`", "`sample.count + sections.count`",
    ] {
    assert_true(every.contains(line), msg=line)
  }
  let reference = section("A reference")
  for
    name in [
      "`testTheEmptyPaneBesideTheListSaysNoItemSelected`", "`testARowsWordsStartEveryLineAtOneEdge`",
      "`testTheSidebarHoldsARowWithNoItems`",
    ] {
    assert_true(reference.contains(name), msg=name)
  }
  // The names are the template's: the row test builds the to-do's row, and
  // the count is one table row an item.
  let file = @project.template_text(
    "Tests/TideStarterAppTests/StarterListTests.swift",
  )
  for
    name in [
      "func testARowsWordsStartEveryLineAtOneEdge()", "TickableRow(item: Item(\"item-1\", title), inset: 8, toggle: {}, open: {})",
      "func testTheSidebarHoldsARowWithNoItems()", "XCTAssertEqual(Self.rows(.loaded(TideStarter.sample)), TideStarter.sample.count)",
      "func testTheEmptyPaneBesideTheListSaysNoItemSelected()",
    ] {
    assert_true(file.contains(name), msg=name)
  }
  // Only the row test builds `TickableRow`: no other test a reference
  // without the check deletes.
  assert_eq(file.split("TickableRow(").count(), 2)
}

///|
async test "help screens says a Mac conversation's reply is docked at the window's foot, the one control kept there, and the reviewer is told so" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let at = out.find("## A conversation").unwrap()
  let end = out.find("## An opened item").unwrap()
  let said = out[at:end]
  for
    line in [
      "On the Mac too the thread's reply field and its Send are docked at the window's foot",
      "the reviewer is told so (AD-019, AD-184)", "anything else there",
    ] {
    assert_true(said.contains(line), msg=line)
  }
  // In the author's words: the reviewer's instruction stays the reviewer's.
  assert_true(!said.contains(@review.conversation_dock_rule))
}

///|
async test "help screens tells the author a conversation's tinted bubble once, in the author's words, and leaves the reviewer's instruction to the reviewer" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let at = out.find("## A conversation").unwrap()
  let conversation = out[at:].to_owned()
  let conversation = conversation[:conversation
  .find("## An opened item")
  .unwrap()].to_owned()
  for
    line in [
      "raise nothing", "Raise nothing", "Judge the bubble's words", "as `tide-xcode help screens` prescribes",
    ] {
    assert_true(!conversation.contains(line), msg=line)
  }
  assert_eq(
    conversation.split("not a second meaning of the accent").count() - 1,
    1,
  )
  for line in ["`accent.fill`", "AD-159", "the reviewer"] {
    assert_true(conversation.contains(line), msg=line)
  }
}

///|
async test "help screens says a tool of one value's empty state is its readout at zero, and deletes the starter's test of the to-do's" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let at = out.find("## A tool of one value\n").unwrap()
  let tool = out[at:].to_owned()
  let tool = tool[:tool.find("\n## ").unwrap_or(tool.length())].to_owned()
  for
    line in [
      "readout at zero", "`ItemListScreen(list: .loaded([]))`", "`testTheStackCentresAnEmptyListAsAFailure`",
      "no narrower than that content's least plus the inspector's `min`", "opens its item in a sheet instead",
      "never the phone's column scaled up", "the value with its control stand side by side",
      "a real column or shelf", "never a strip of 40 pt glyphs", "about two thirds of the window's width",
      "a `Departs:` line naming the iPad's window", "where the figure is a drawing of the thing",
      "in the frame it has loaded (The states of a drawing, above), and `testTheStackCentresAFailure` is deleted too",
      "where it is a figure and controls alone, they keep the starter's centred notice, and that test",
    ] {
    assert_true(tool.contains(line), msg=line)
  }
  // The template holds the to-do's empty state in that test alone, so
  // deleting it leaves every other test of ScenarioTests.swift unedited.
  let file = @project.template_text(
    "Tests/TideStarterAppTests/ScenarioTests.swift",
  )
  assert_true(file.contains("func testTheStackCentresAnEmptyListAsAFailure()"))
  assert_true(file.contains("func testTheStackCentresAFailure()"))
  assert_eq(file.split(".loaded([])").count(), 2)
  // And help design, which says the file passes with no edit, names it.
  let (_, design, _) = run(["help", "layout"])
  assert_true(design.contains("`testTheStackCentresAnEmptyListAsAFailure`"))
}

///|
async test "help screens says how a part of a drawing shows that it opens, on each display, and help design points there" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let at = out.find("## The parts of a drawing\n").unwrap()
  let said = out[at + 3:].to_owned()
  let parts = said[:said.find("\n## ").unwrap()].to_owned()
  for
    line in [
      @review.opening_name_sign, "`OpeningName(name: mark.name)`, `TideScene`'s",
      "- iPhone, and iPhone Duo folded:", "- iPad, Mac and iPhone Duo unfolded:",
      "never the only sign", "gone after the first press",
    ] {
    assert_true(parts.contains(line), msg=line)
  }
  let (_, design, _) = run(["help", "design"])
  assert_true(
    design.contains("`tide-xcode help screens`, The parts of a drawing"),
  )
}

///|
async test "help screens says how a part of a drawing shows that a press on it does something, in the words the reviewer is given, beside the sign of opening, and help design points there" {
  guard @design.find(@design.catalog(), "AD-229") is Some(entry) else {
    fail("no AD-229")
  }
  let (_, out, _) = run(["help", "screens"])
  assert_eq(out.split(entry.guidance()).to_array().length(), 2)
  let at = out.find("## The acts of a drawing\n").unwrap()
  assert_true(out.find("## The parts of a drawing\n").unwrap() < at)
  let said = out[at + 3:].to_owned()
  let acts = said[:said.find("\n## ").unwrap()].to_owned()
  for
    line in [
      entry.guidance(),
      "Press a bottle to pour a cup",
      "It stays after the first press",
      "a symbol alone",
      "keeps the chevron",
      "takes the last one back",
    ] {
    assert_true(acts.contains(line), msg=line)
  }
  let (_, design, _) = run(["help", "design"])
  assert_true(
    design.contains("`tide-xcode help screens`, The acts of a drawing"),
  )
}

///|
async test "help screens says how a drawing marks what is gone from it, in the words the reviewer is given and with no more contrast, and help design and help concepts say it before the first draft" {
  guard @design.find(@design.catalog(), "AD-230") is Some(entry) else {
    fail("no AD-230")
  }
  let (_, out, _) = run(["help", "screens"])
  assert_eq(out.split(entry.guidance()).to_array().length(), 2)
  let at = out.find("## What is gone from a drawing\n").unwrap()
  let said = out[at + 3:].to_owned()
  let gone = said[:said.find("\n## ").unwrap()].to_owned()
  for
    line in [
      entry.guidance(),
      "\"1 of 4 here\"",
      "it is not made brighter or thicker",
    ] {
    assert_true(gone.contains(line), msg=line)
  }
  let (_, design, _) = run(["help", "design"])
  assert_true(
    design.contains("`tide-xcode help screens`, What is gone from a drawing"),
  )
  let (_, concepts, _) = run(["help", "concepts"])
  assert_eq(concepts.split(entry.guidance()).to_array().length(), 2)
  assert_true(
    concepts.contains("how that lack is drawn and which words say it"),
  )
}

///|
async test "help screens says where a drawing longer than its window opens, in the words the reviewer is given, with the code for both axes, and help design names it" {
  guard @design.find(@design.catalog(), "AD-231") is Some(entry) else {
    fail("no AD-231")
  }
  let (_, out, _) = run(["help", "screens"])
  assert_eq(out.split(entry.guidance()).to_array().length(), 2)
  let at = out.find("## Where a long drawing opens\n").unwrap()
  let said = out[at + 3:].to_owned()
  let opens = said[:said.find("\n## ").unwrap()].to_owned()
  for
    line in [
      entry.guidance(),
      ".defaultScrollAnchor(anchor)",
      "scroll.scrollTo(\"drawing\", anchor: anchor)",
      "drawn whole, smaller",
      "are seen with it",
      "`opens_scrolled` leaves such a screen alone",
      "opens at its top",
    ] {
    assert_true(opens.contains(line), msg=line)
  }
  let (_, design, _) = run(["help", "design"])
  assert_true(
    design.contains("`tide-xcode help screens`, Where a long drawing opens"),
  )
}

///|
async test "help screens keeps the states of a first screen that is a drawing in that drawing, for each kind it holds for" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let section = heading => {
    let at = out.find("## \{heading}\n").unwrap()
    let said = out[at + 3:].to_owned()
    said[:said.find("\n## ").unwrap_or(said.length())].to_owned()
  }
  let states = section("The states of a drawing")
  for
    line in [
      "func beside(_ drawing: some View, room: CGFloat) -> some View", "func on(_ drawing: some View, plate: Color, height: CGFloat? = nil) -> some View",
      "func under(_ drawing: some View, ground: Color) -> some View", "The drawing leaves room",
      "The words must cross the drawing", "Neither holds", "never the colour of what lies behind the thing",
      "minHeight: height", "a tool of one value whose figure is the thing itself",
      "in the frame it has loaded", "a tool that is a figure and controls alone",
      "- Empty:", "- Loading:", "- Failed:", "A list of rows or words", "its ground stays",
      // The window's and the text size's, in every state (ADR 0165).
       "come from the window and the text size alone: never from the words, how many lines they run to, or the state",
      "by an act of theirs too: an answer kept", "One call draws it in every state",
      "Words longer than their room take more where the page scrolls", "At the accessibility sizes the drawing goes first and the words under it",
      "drawing.frame(height: window.whole * 0.3)",
    ] {
    assert_true(states.contains(line), msg=line)
  }
  assert_false(states.contains("minHeight: window"))
  // A plate in the ground's colour cuts a hole in the thing drawn.
  assert_false(states.contains("a plate of the drawing's ground"))
  assert_false(states.contains("riverBank"))
  for
    kind in [
      "A log", "A collection", "A collection of words", "A plan of a place", "A reference",
    ] {
    assert_true(
      section(kind).contains("(The states of a drawing, above)"),
      msg=kind,
    )
  }
  // Its ground goes on under iPhone Duo's column, said once, in the drawing.
  for
    line in [
      "A drawing that reaches one side of the window reaches the other as well",
      ".background { Weave().ignoresSafeArea(edges: inspected ? .leading : .horizontal) }",
      "its things, the words and the controls stay in the safe area", "Never a color given bare, `.background(DesignTokens.Colors.surfaceRow)`",
      "ignores every safe area edge",
    ] {
    assert_true(states.contains(line), msg=line)
  }
  let (_, layout, _) = run(["help", "layout"])
  let duo = "a drawing's ground alone goes on under it (`tide-xcode help screens`, The states of a drawing)"
  assert_true(layout.contains(duo), msg=duo)
  let fill = "Its fill stops at the bar and at the open inspector, by one line (`tide-xcode help screens`, The states of a drawing)"
  assert_true(layout.contains(fill), msg=fill)
  // What it deletes and what its code calls are the template's.
  let tests = @project.template_text(
    "Tests/TideStarterAppTests/ScenarioTests.swift",
  )
  for
    name in [
      "testTheStackCentresAFailure", "testTheStackCentresAnEmptyListAsAFailure",
    ] {
    assert_true(states.contains("`\{name}`"), msg=name)
    assert_true(tests.contains("func \{name}()"), msg=name)
  }
  let screens = @project.template_text("Sources/TideStarterApp/Screens.swift")
  for
    name in [
      "private func notice(", "private func action(_ label: Text, _ id: String, _ sent: AppAction)",
      "ListStatus(list: list, send: send).alone()", "static let readable: CGFloat",
    ] {
    assert_true(screens.contains(name), msg=name)
  }
}

///|
async test "help design says where a state's own picture goes, in the starter's ListStatus" {
  let (code, out, err) = run(["help", "layout"])
  assert_eq((code, err), (0, ""))
  for
    line in [
      "A state's picture of the app's own goes inside `ListStatus`", "in `.loading` over the `ProgressView`, both in one `VStack`",
      "as the icon of `stateHeading`'s `Label`", "That picture, in an app whose states stay in no drawing, is 210 pt tall at most",
      "`tide-xcode help screens`, The states of a drawing", "`ViewThatFits(in: .vertical)` around the whole `ContentUnavailableView`",
    ] {
    assert_true(out.contains(line), msg=line)
  }
  // The height is the one the starter's test measures.
  let tests = @project.template_text(
    "Tests/TideStarterAppTests/ScenarioTests.swift",
  )
  assert_true(tests.contains("static let tallestPicture: CGFloat = 210\n"))
  // The template has what it names.
  let screens = @project.template_text("Sources/TideStarterApp/Screens.swift")
  for
    name in ["struct ListStatus: View", "ProgressView {", "func stateHeading("] {
    assert_true(screens.contains(name), msg=name)
  }
}

///|
async test "help design says how a Tibetan locale is drawn larger under 28 pt on every platform, which script_size holds it to" {
  let (code, out, err) = run(["help", "scripts"])
  assert_eq((code, err), (0, ""))
  for
    line in [
      "## Scripts that read small", "the open space between its strokes is 2 pt where Latin's is 3 at 15 and 17 pt",
      "the iPhone's and iPad's 15 pt subheadline and 17 pt body", "macOS has no Dynamic Type, so `.dynamicTypeSize` changes no size there",
      "Draw a locale written in such a script 1.3 times the size at each text style under 28 pt",
      "struct ScriptSized: ViewModifier {", "_size = ScaledMetric(wrappedValue: Self.sizes[style] ?? 17, relativeTo: style)",
      "if locale.language.script == .tibetan, (Self.sizes[style] ?? 17) < 28 {",
      "return content.font(.system(size: (size * 1.3).rounded(), weight: weight))",
      "The root view ends `.scriptSized()`",
    ] {
    assert_true(out.contains(line), msg=line)
  }
  let rules = rule_page(ScriptSize)
  assert_true(
    rules.contains(
      "- `script_size`: Warning. Text in a script that reads small at the system's sizes (Tibetan) drawn at less than 1.3 times",
    ),
  )
}

///|
async test "help scripts names the scripts the system draws in one weight, the command that reads them and the heading a step larger" {
  let (code, out, err) = run(["help", "scripts"])
  assert_eq((code, err), (0, ""))
  for
    line in [
      "## Scripts drawn in one weight", "Khmer", "Lao", "N'Ko", "Thaana", "Tifinagh",
      "Tibetan has a bold on iOS and iPadOS and none on the Mac", "`swift weights.swift | sort`",
      "xcrun simctl spawn <udid>", "struct HeadingSized: ViewModifier {", ".headline: .title3",
    ] {
    assert_true(out.contains(line), msg=line)
  }
}

///|
async test "help scripts names the scripts with no serif, those with one on the Mac alone, and what to tell a voice apart by" {
  let (code, out, err) = run(["help", "scripts"])
  assert_eq((code, err), (0, ""))
  let at = out.find("## Scripts without a serif").unwrap()
  let said = out[at:]
  for
    line in [
      "Armenian", "Georgian", "Arabic", "Devanagari", "Thai", "A serif on the Mac alone: Simplified Chinese, Traditional Chinese, Khmer, Korean, Lao, Burmese, Sinhala, Yi. On iOS",
      "size, weight or place",
    ] {
    assert_true(said.contains(line), msg=line)
  }
}

///|
async test "help scripts says why what a person wrote is drawn in another language's face, and the line an app that exists adds, which help design leads to" {
  let (code, out, err) = run(["help", "scripts"])
  assert_eq((code, err), (0, ""))
  let said = out[out.find("## Scripts that share characters").unwrap():]
  for
    line in [
      "Urdu, Kashmiri and Punjabi in Pakistan write the Arabic script in Nastaliq",
      "Bulgarian, Serbian, Bashkir and Yakut", "`Text(verbatim:)`, what a person wrote, carries none",
      "End the root view with `.typesetInItsLocale()`", "an app that already exists adds that line after its `upgrade`",
      "`.typesettingLanguage(locale.language)`", "`Text(verbatim: name).typeset(in: locale) + Text(Image(systemName: \"star\"))`",
      "For Punjabi in Pakistan declare `pa-Aran`, not `pa-Arab`", "It gives Nastaliq its room too",
      "each line is 1.2 times as tall", "add no `.lineHeight`", "hold no Nastaliq text to a fixed height",
    ] {
    assert_true(said.contains(line), msg=line)
  }
  let (_, design, _) = run(["help", "design"])
  assert_true(
    design.contains(
      "in one whose language draws a shared script its own way (Chinese, Japanese, Korean, Urdu, Bulgarian …) the root says the language what a person wrote is drawn in: `tide-xcode help scripts`",
    ),
  )
}

///|
async test "help scripts says when a Mac cuts a window's title, and what an app does with a name taller than its line" {
  let (code, out, err) = run(["help", "scripts"])
  assert_eq((code, err), (0, ""))
  let said = out[out
    .find("## Scripts taller than a Mac window's title")
    .unwrap():]
  for
    line in [
      "the line of the person's first language", "`truncated` says so on `navigation-title`",
      "draw the name as a heading in the content", "Begin such a title with an en space, U+2002, on the Mac",
    ] {
    assert_true(said.contains(line), msg=line)
  }
}

///|
async test "help screens says the starter's EditorTests find an added item wherever the app puts it, so a log's newest first passes unedited" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let at = out.find("## Every kind\n").unwrap()
  let rest = out[at + 3:].to_owned()
  let every = rest[:rest.find("\n## ").unwrap_or(rest.length())].to_owned()
  assert_true(
    every.contains(
      "`EditorTests.swift` (which finds the item an add puts in the list by its id",
    ),
  )
  // The template's tests hold no place for the added item.
  let file = @project.template_text(
    "Tests/TideStarterAppTests/EditorTests.swift",
  )
  for place in ["dropLast", "items.last", "items.first?"] {
    assert_true(!file.contains(place), msg=place)
  }
  assert_true(file.contains("func added(_ items: [Item]) -> Item?"))
}

///|
async test "help screens gives a log's layout as its fallback, the lead the subject's own picture, and names the shape the reviewer is given" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let every = out[out.find("## Every kind").unwrap():out
    .find("## A log")
    .unwrap()]
  assert_true(every.contains("fallback, not its answer"))
  let at = out.find("## A log").unwrap()
  let end = out.find("## A collection").unwrap()
  let said = out[at:end]
  for
    line in [
      "the subject's own picture of its latest state and its trend",
      "a well's water drawn against its depth",
      "a creel's tally board",
      "a practice calendar",
      "fallback",
      @review.Kind::Log.shape().unwrap(),
      "AD-148",
      "tabular digits",
      "44 pt",
      "`Text`",
    ] {
    assert_true(said.contains(line), msg=line)
  }
  // No longer the one layout: the chart and its range are where one is drawn.
  assert_true(!said.contains("under it at most one chart"))
  assert_true(!said.contains("its range as a segmented control right under it"))
}

///|
async test "help screens titles a one-thread conversation's Mac window by its thread with a turn open, through AppRoot.windowTitle(in:)" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let at = out.find("## A conversation").unwrap()
  let end = out.find("## An opened item").unwrap()
  let said = out[at:end]
  for
    line in [
      "on the Mac its title is the thread's, the other voice's name, in every state, a turn open in the inspector or not",
      "`AppRoot.windowTitle(in:)` answers `state.items.first.map(name)`", "the starter's title test, which reads that function, passes unedited",
    ] {
    assert_true(said.contains(line), msg=line)
  }
}

///|
async test "help screens gives a collection of words' next-card-over-rows as its fallback, and what else its first screen may lead with" {
  let (code, out, err) = run(["help", "screens"])
  assert_eq((code, err), (0, ""))
  let at = out.find("## A collection of words").unwrap()
  let end = out.find("## A plan of a place").unwrap()
  let said = out[at:end]
  for
    line in [
      "a thing of parts drawn whole, its parts marked on it",
      "Swurd drew its barge",
      "the place where the things are kept",
      "fallback",
      @review.Kind::Words.shape().unwrap(),
      "AD-148",
      "why a list is that subject's own form",
      "0.1.156, 0.1.173 and 0.1.179",
    ] {
    assert_true(said.contains(line), msg=line)
  }
}
