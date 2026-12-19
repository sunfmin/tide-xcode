///|
/// A screen of `name`'s: two lines naming it, then `n` lines of `kind`,
/// each long enough to be compared, then a comment and a brace, never
/// compared.
fn screen(name : String, kind : String, n~ : Int32 = 30) -> String {
  let lines = ["struct \{name}Screen: View {", "    let items: [\{name}Item]"]
  for i in 0..<n {
    lines.push("        Text(\"\{kind} number \{i} of the shelf\")")
  }
  lines.push("    // a comment that is never compared at all")
  lines.push("}")
  lines.join("\n") + "\n"
}

///|
/// scripts/qa-copied.sh on the app `app` of a trials directory whose apps
/// each hold their files: a path from the app's directory and its text,
/// the first `started` of them committed as `tide-xcode new` (none when
/// `started` is None) and the rest written after it, against a stand-in
/// tide-xcode whose `help all` is `help`. Answers its exit code and its
/// stdout parsed.
async fn copied(
  app : String,
  apps : Array[(String, Array[(String, String)])],
  started~ : Int32? = Some(1),
  help~ : String = "",
) -> (Int32, Json) {
  @scratch.with_dir("copied", async fn(dir) {
    @fs.write_text("\{dir}/help.md", help)
    let tool = "\{dir}/tide-xcode"
    @fs.write_text(
      tool,
      "#!/bin/sh\n[ \"$*\" = 'help all' ] || exit 2\ncat '\{dir}/help.md'\n",
    )
    let _ = @process.run("chmod", ["+x", tool])
    let git = (at : String, args : Array[String]) => {
      @process.run(
        "git",
        ["-C", at, "-c", "user.name=t", "-c", "user.email=t@t"] + args,
        stdin=Empty,
        stdout=Collect,
        stderr=Collect,
      )
    }
    for entry in apps {
      let (name, files) = entry
      let at = "\{dir}/trials/\{name}"
      for i, file in files {
        let (path, text) = file
        let parent = path.rev_find("/").map(n => "/" + path[:n].to_owned())
        let _ = @process.run("mkdir", ["-p", at + parent.unwrap_or("")])
        @fs.write_text("\{at}/\{path}", text)
        if i + 1 == started.unwrap_or(-1) {
          let _ = git(at, ["init", "-q"])
          let _ = git(at, ["add", "-A"])
          let _ = git(at, ["commit", "-qm", "tide-xcode new"])
        }
      }
    }
    let ran = @process.run(
      "sh",
      ["scripts/qa-copied.sh", "\{dir}/trials/\{app}"],
      extra_env={ "TIDE_XCODE": tool },
      stdin=Empty,
      stdout=Collect,
      stderr=Collect,
      accepted_exit_code=_ => true,
    )
    let out = ran.stdout_text()
    (ran.exit_code, if out == "" { Json::null() } else { @json.parse(out) })
  })
}

///|
let starter : (String, String) = (
  "Sources/TideScene/Scene.swift",
  screen("Tide", "starter"),
)

///|
async test "a screen copied from an earlier trial and renamed is named with the app it came from" {
  json_inspect(
    copied("hgieg", [
      (
        "hgieg",
        [starter, ("Sources/HgiegApp/Screens.swift", screen("Hgieg", "glass"))],
      ),
      (
        "pisanki",
        [("Sources/PisankiApp/Screens.swift", screen("Pisanki", "glass"))],
      ),
      ("vaji", [("App/Vaji.swift", screen("Vaji", "drum"))]),
    ]),
    content=[
      1,
      {
        "app": "hgieg",
        "own": 32,
        "nearest": { "app": "pisanki", "shared": 32 },
        "copied": [
          {
            "file": "Sources/HgiegApp/Screens.swift",
            "from": "pisanki",
            "shared": 32,
            "own": 32,
          },
        ],
      },
    ],
  )
}

///|
async test "twenty of a file's own lines and a fifth of them are a copy, one fewer of either is not" {
  json_inspect(
    copied("eger", [
      (
        "eger",
        [
          starter,
          ("Sources/EgerApp/A.swift", screen("Eger", "alpha", n=98)),
          ("Sources/EgerApp/B.swift", screen("Eger", "beta", n=99)),
          ("Sources/EgerApp/C.swift", screen("Eger", "gamma", n=17)),
        ],
      ),
      (
        "tassa",
        [
          ("Sources/TassaApp/A.swift", screen("Tassa", "alpha", n=18)),
          ("Sources/TassaApp/B.swift", screen("Tassa", "beta", n=18)),
          ("Sources/TassaApp/C.swift", screen("Tassa", "gamma", n=17)),
        ],
      ),
    ]),
    content=[
      1,
      {
        "app": "eger",
        "own": 216,
        "nearest": { "app": "tassa", "shared": 55 },
        "copied": [
          {
            "file": "Sources/EgerApp/A.swift",
            "from": "tassa",
            "shared": 20,
            "own": 100,
          },
        ],
      },
    ],
  )
}

///|
async test "what the starter, the help or eight other apps wrote, any app holds, and an app of its own copies nothing" {
  let idiom = (name : String) => {
    ("App/\{name}.swift", screen("Shared", "idiom"))
  }
  let idioms = ["anise", "basil", "cumin", "dill", "elder", "fennel", "ginger"].map(name => {
      (name, [idiom(name)])
    },
  )
  json_inspect(
    copied(
      "speek",
      [
        (
          "speek",
          [
            starter,
            ("Sources/SpeekApp/Screens.swift", screen("Speek", "part")),
            ("Sources/SpeekApp/Wide.swift", screen("Speek", "help")),
            idiom("Speek"),
          ],
        ),
        (
          "chaynek",
          [("Sources/ChaynekApp/Wide.swift", screen("Chaynek", "help"))],
        ),
        ("hyssop", [starter, idiom("Hyssop")]),
      ] +
      idioms,
      help=screen("Tide", "help"),
    ),
    content=[
      0,
      {
        "app": "speek",
        "own": 32,
        "nearest": { "app": "chaynek", "shared": 2 },
        "copied": [],
      },
    ],
  )
}

///|
async test "an app not made by tide-xcode new is refused" {
  json_inspect(copied("eggs", [("eggs", [starter])], started=None), content=[
    2, null,
  ])
}
