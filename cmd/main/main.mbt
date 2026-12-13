///|
/// Who runs a command: the agent.
let by_the_agent : String = "Run by the agent"

///|
/// Who runs a command: the agent, for every UI change, before it lands.
let for_each_change : String = "Run for every UI change"

///|
/// The binary's commands, each answering its help.
enum Command {
  Doctor
  Guidance
  Tokens
  Review
  Help
}

///|
/// The help's own topic on design guidance and review.
let design_topic : @help.Topic = @help.Topic::new(
  "design",
  (
    #|Apple's design guidance, offline, and the independent review every UI change passes before it lands.
    #|
    #|## The catalog
    #|
    #|`tide-xcode` carries a catalog of {const:entries} entries paraphrasing Apple's Human Interface Guidelines, App Review Guidelines and developer documentation, from {const:pages} pages. Each entry has a stable id (`AD-` and three or more digits, never reused for another meaning), its group and topic, the platforms it applies to, the first release when its source names one (`since`, else `null`: recheck the source for each release), its kind, its method, the guidance, how to gather its `evidence`, and its `source`: the page under `https://developer.apple.com/` and its section. Run `tide-xcode guidance` to read entries, filtered.
    #|
    #|Its kinds keep three things apart:
    #|
    #|{table:kind}
    #|
    #|Its method says how evidence is gathered. It sets no severity: a rule does.
    #|
    #|{table:method}
    #|
    #|The platforms, as `--platform` takes them:
    #|
    #|{table:platform}
    #|
    #|## The design system
    #|
    #|Before any screen is built, the project declares its design system in one JSON file, `{"kind": "tide-xcode.design-system", "version": 1, …}`, and `tokens check` holds it to the rules below; `tokens swift` writes the SwiftUI the views read every color, font, spacing, control size and animation from. `review` refuses to judge screens on a design system with an error. Its fields:
    #|
    #|- `platforms`: those it is built for, of `iOS`, `iPadOS`, `macOS`.
    #|- `variants`: what every screen's evidence covers: `locales` (the development locale first), `appearances` (`light` and `dark`) and `text_sizes` (SwiftUI's `DynamicTypeSize` names: `large`, the default, and an accessibility size such as `accessibility3`).
    #|- `colors`: `{"<name>": {"light": "#RRGGBB", "dark": "#RRGGBB"}}`. A name is lowercase-led parts of letters and digits joined by `.`; `text.primary` is `DesignTokens.Colors.textPrimary`.
    #|- `contrast`: the text and background pairs the views use, `[{"foreground": "<color>", "background": "<color>", "text": "<type>"}]`, each judged in both appearances.
    #|- `typography`: `{"<name>": {"style": "body", "weight": "regular"}}`, a Dynamic Type text style, or `{"family": "<font>", "size": 13, "relative_to": "caption"}`, a custom font that scales with one.
    #|- `spacing`: `{"<name>": <points>}`. `controls`: `{"minimum_target": <points>}`. `motion`: `{"<name>": {"duration_ms": <ms>}}`.
    #|
    #|{table:token_rule}
    #|
    #|## Evidence
    #|
    #|The host captures each screen and state in each variant it reviews, at one source revision, and writes the evidence: `{"kind": "tide-xcode.evidence", "version": 1, "revision": "<commit>", "captures": [{"screen": "SignIn", "state": "empty", "variant": {"platform": "iOS", "size": "390x844", "appearance": "dark", "locale": "zh-Hans", "text_size": "accessibility3"}, "digest": "sha256:…", "image": "<path>", "elements": […]}]}`. A capture's id is `<screen>/<state>@<platform>,<size>,<appearance>,<locale>,<text size>`; a capture whose `digest` changed is a changed variant. Each element is what the host read from the rendered view and its accessibility tree: `{"id", "role", "text", "label", "localized", "verbatim", "points", "weight", "foreground", "background", "frame": [x, y, width, height], "truncated", "hidden", "enabled"}`, all but `id` and `role` optional; `role` is one of `text`, `image`, `button`, `link`, `toggle`, `text_field`, `slider`, `tab`, `menu`, `picker`, `container`; `localized` is `false` only when the locale's strings lack the text.
    #|
    #|## Severities
    #|
    #|{table:severity}
    #|
    #|The rules `tide-xcode` decides from the evidence alone:
    #|
    #|{table:review_rule}
    #|
    #|## The review of a change
    #|
    #|1. `tide-xcode review request --evidence <this revision's> --base <the last reviewed> --system <design system> --revision <commit> > request.json`: the captures added or changed since the base (every one without a base), every rule's findings, the entries a reviewer judges, all sealed by a digest.
    #|2. `tide-xcode review run --request request.json > review.json`: `tide-xcode` starts the reviewer program `{const:reviewer}` names, fresh, with the request alone on stdin, and records its verdict. Only this command writes a record; the author never does.
    #|3. `tide-xcode review check … --record review.json --explanations explanations.json`: whether the change passes, exit {const:blocked} when not.
    #|
    #|A change passes when no rule finds an error, every warning is corrected (gone from the evidence) or explained, and the review is done. A Review item is carried with the reviewer's evidence for the owner to weigh; no tool judges it. Where the independent review stands:
    #|
    #|{table:reviewer}
    #|
    #|An explanations file is `{"kind": "tide-xcode.explanations", "version": 1, "explanations": [{"finding": "<key>", "reason": "<why it may stay>", "by": "<who>"}]}`, each naming a warning's `key` as `review check` answers it. An explanation of an error clears nothing and is answered under `unused_explanations`.
    #|
    #|## The reviewer
    #|
    #|`{const:reviewer}` names a program that reads one review request on stdin and answers one verdict on stdout, as the request's `instructions` give it: an AI agent started fresh for each request, with no context of the author's. A wrapper around an agent's non-interactive mode serves. `tide-xcode` refuses a request edited after `review request` answered it, waits {const:reviewer_limit} s, and refuses with `reviewer_unavailable` when the program is not set, fails, runs past the limit, or answers no verdict on this request; the change then stays blocked.
    #|
    #|A record carries a digest of what it holds, so an edit is found; the digest is no signature, and a record forged whole with it recomputed is not told apart from one `review run` wrote.
  ),
)

///|
impl @help.Command for Command with fn help(self) {
  match self {
    Doctor =>
      @help.CommandHelp::new(
        "doctor",
        group=by_the_agent,
        text=(
          #|Says whether this machine can run `tide-xcode`: reads everything, changes nothing.
          #|
          #|Answers `{"findings": [{"finding": "…", "fix": "…"}]}`, empty when there is nothing to fix. It names each line of the built-in design catalog that does not read.
        ),
      )
    Guidance =>
      @help.CommandHelp::new(
        "guidance",
        group=by_the_agent,
        text=(
          #|Answers the design catalog's entries matching every filter given, offline: run it before designing a screen, and to read what a finding cites.
          #|
          #|It reads only the catalog built into the binary. It answers `{"count": 2, "total": 142, "entries": [{"id": "AD-075", "group": "无障碍", "topic": "文字对比度", "platforms": ["iOS", "iPadOS", "macOS"], "since": null, "kind": "recommendation", "method": "assisted", "guidance": "…", "evidence": "…", "source": {"url": "https://developer.apple.com/…", "section": "…"}}]}`; with no filter, every entry. `kind`, `method` and the platforms are explained in the topic [design](help:design). A filter that matches nothing answers `"count": 0`.
        ),
        args=[
          @help.Arg::option(
            "platform",
            help="Only entries that apply on this platform; those for every platform included.",
            values=@design.Platform::all().map(p => {
              (@help.Table::code(p), @help.Table::help(p))
            }),
          ),
          @help.Arg::option(
            "kind",
            help="Only entries of this kind.",
            values=@design.Kind::all().map(k => {
              (@help.Table::code(k), @help.Table::help(k))
            }),
          ),
          @help.Arg::option(
            "method",
            help="Only entries gathered this way.",
            values=@design.Method::all().map(m => {
              (@help.Table::code(m), @help.Table::help(m))
            }),
          ),
          @help.Arg::option(
            "group",
            help="Only entries of this group, as an entry writes it (`无障碍`).",
          ),
          @help.Arg::option(
            "topic",
            help="Only entries of this topic, as an entry writes it (`文字对比度`).",
          ),
          @help.Arg::option(
            "id",
            help="Only this entry; given again, each entry named.",
            repeatable=true,
          ),
        ],
      )
    Tokens =>
      @help.CommandHelp::new(
        "tokens",
        group=by_the_agent,
        text=(
          #|Checks a project's design system, or writes it as SwiftUI: run `check` before any screen is built, and `swift` whenever the file changes.
          #|
          #|It reads the design system file, `{"kind": "tide-xcode.design-system", "version": 1, …}`, whose fields the topic [design](help:design) gives; it writes nothing. `check` answers `{"design_system": "pass", "findings": [{"key": "token_contrast:contrast.text.primary/surface.base@dark", "rule": "token_contrast", "severity": "error", "at": "…", "message": "…", "fix": "…", "guidance": ["AD-075"]}]}` and exits {const:blocked}, `"design_system": "blocked"`, when a finding is an error. `swift` answers `{"swift": "<source>"}`, one `DesignTokens` namespace to save as a `.swift` file in the app (`jq -r .swift`), and refuses with `design_system` while an error stands. A warning does not block here: `review check` carries it until it is corrected or explained.
        ),
        args=[
          @help.Arg::positional("verb", help="What to do.", values=[
            ("check", "Answers every finding of the design system."),
            ("swift", "Answers the design system as SwiftUI source."),
          ]),
          @help.Arg::positional(
            "system",
            help="The design system file, `-` for stdin.",
          ),
        ],
      )
    Review =>
      @help.CommandHelp::new(
        "review",
        group=for_each_change,
        text=(
          #|Reviews a UI change: asks for the independent review of the variants it changed, has a fresh reviewer give it, and decides whether the change passes. Read the topic [design](help:design) first.
          #|
          #|- `request` reads `--evidence`, `--base` when given, `--system` and `--revision`, and answers the review request, `{"kind": "tide-xcode.review-request", "version": 1, "revision", "instructions", "scope": [<capture>…], "added", "changed", "removed", "findings", "guidance", "digest"}`. It refuses with `stale_evidence` when the evidence was captured at another revision than `--revision`, and with `design_system` while the design system has an error.
          #|- `run` reads `--request` and starts the reviewer `{const:reviewer}` names, with the request alone on stdin; it answers the record, `{"kind": "tide-xcode.review", "version": 1, "request": "<digest>", "revision", "reviewer", "verdict": {…}, "digest"}`. Save it for `check`. It refuses with `reviewer_unavailable` when there is no verdict to record, and with `bad_input` when the request was edited.
          #|- `check` reads what `request` reads, `--record` and `--explanations` when given, and answers `{"status": "pass" | "blocked", "revision", "request", "scope", "removed", "reviewer": "done", "errors": […], "warnings": [{…, "resolution": "open" | "explained"}], "corrected": ["<key>"], "review": [{…, "judged_by": "reviewer"}], "unused_explanations": […], "blocking": ["<reason and what to do>"]}`, exit {const:blocked} when blocked. A warning the base evidence showed and this revision does not is `corrected`.
          #|
          #|Each reads only files: the evidence the host wrote, never a simulator. Pass the same `--evidence`, `--base`, `--system` and `--revision` to `request` and `check`: a record answers only the request they make, and any change to them makes it `stale`.
        ),
        args=[
          @help.Arg::positional("verb", help="What to do.", values=[
            ("request", "Answers the review request of the change."),
            (
              "run", "Starts the reviewer on a request and answers the record of its verdict.",
            ),
            ("check", "Answers whether the change passes."),
          ]),
          @help.Arg::option(
            "evidence",
            help="The evidence captured at `--revision`.",
            value_name="FILE",
          ),
          @help.Arg::option(
            "base",
            help="The evidence last reviewed; none puts every capture in scope.",
            value_name="FILE",
          ),
          @help.Arg::option(
            "system",
            help="The design system file.",
            value_name="FILE",
          ),
          @help.Arg::option(
            "revision",
            help="The source revision the change is at, such as `git rev-parse HEAD` prints.",
          ),
          @help.Arg::option(
            "request",
            help="`run`: the review request, `-` for stdin.",
            value_name="FILE",
          ),
          @help.Arg::option(
            "record",
            help="`check`: the record `run` answered.",
            value_name="FILE",
          ),
          @help.Arg::option(
            "explanations",
            help="`check`: the explanations of warnings that may stay.",
            value_name="FILE",
          ),
        ],
      )
    Help =>
      @help.CommandHelp::new(
        "help",
        group=by_the_agent,
        text="Shows one topic of this manual, or all of it.",
        args=[
          @help.Arg::positional(
            "topic",
            help="The topic, or `all` for the whole manual; none answers the index.",
            required=false,
          ),
        ],
      )
  }
}

///|
/// The binary's manual, assembled from the help written on each type.
fn manual() -> @help.Help[Command] {
  let catalog = @design.catalog()
  @help.Help::new(
    @core.binary,
    text=(
      #|Helps agents build SwiftUI apps from screen review through release: Apple's design guidance offline, a checked design system, and the independent review of every UI change.
      #|
      #|Every command answers one JSON object on stdout. A refusal is `{"error": "…", "faults": [{"code": "…", "message": "…", "fix": "…"}]}`, its exit code the first fault's; each code is one of:
      #|
      #|{table:refusal}
      #|
      #|A check that finds its change blocked (`tokens check`, `review check`) answers as usual and exits {const:blocked}.
      #|
      #|Run `tide-xcode doctor` first on a new host, and `tide-xcode <command> --help` before a command's first run.
    ),
    commands=[Doctor, Guidance, Tokens, Review, Help],
  )
  .topic(design_topic)
  .table("refusal", @core.Refusal::all())
  .table("kind", @design.Kind::all())
  .table("method", @design.Method::all())
  .table("platform", @design.Platform::all())
  .table("severity", @design.Severity::all())
  .table("token_rule", @tokens.Rule::all())
  .table("review_rule", @review.Rule::all())
  .table("reviewer", @review.Reviewer::all())
  .constant("entries", catalog.length())
  .constant("pages", @design.pages(catalog))
  .constant("reviewer", @core.reviewer_variable)
  .constant("reviewer_limit", @core.reviewer_limit)
  .constant("blocked", @core.blocked_exit().get())
}

///|
/// Prints `answer` and exits with its code.
fn finish(answer : @core.Answer) -> Unit {
  @output.answer(ToJson::to_json(answer))
  exit(answer)
}

///|
/// Exits with `answer`'s code, once it is printed.
fn exit(answer : @core.Answer) -> Unit {
  let code = answer.exit_code().get()
  if code != 0 {
    @env.exit(code)
  }
}

///|
/// Answers `help`: the index with no topic, else the topic, `all` the whole
/// manual.
fn help(manual : @help.Help[Command], args : @argparse.Matches) -> Unit {
  let topic = value(args, "topic")
  let answer = try {
    if topic == "" {
      manual.index()
    } else {
      manual.topic_help(topic)
    }
  } catch {
    Faults(faults) => return finish(@core.Answer::usage(faults.join("; ")))
  }
  @output.markdown(answer)
}

///|
/// Entry point: parse argv into a `Request`, carry it to `handle`, print its
/// `Answer` with the exit code it derives.
async fn main {
  let argv = @env.args()[1:].to_owned()
  if argv == ["--version"] {
    @output.markdown("\{@core.binary} \{version}")
    return
  }
  let manual = manual()
  match manual.parse(argv, env=@env.get_env_vars()) {
    Answer(text) => @output.markdown(text)
    Refused(why) => finish(@core.Answer::usage(why))
    Run(Help, args) => help(manual, args)
    Run(command, args) =>
      match request(command, args) {
        Ok(request) => finish(@service.handle(request))
        Err(why) => finish(@core.Answer::usage(why))
      }
  }
}

///|
/// `Run(command, args)` as its `Request`, or a `usage` refusal's message.
fn request(
  command : Command,
  args : @argparse.Matches,
) -> Result[@core.Request, String] {
  let some = (name : String) => {
    let v = value(args, name)
    if v == "" {
      None
    } else {
      Some(v)
    }
  }
  match command {
    Doctor | Help => Ok(Doctor)
    Guidance => {
      let coded = (all : Array[&@help.Table], name : String) => {
        match some(name) {
          Some(code) => all.search_by(t => t.code() == code)
          None => None
        }
      }
      Ok(
        Guidance(
          platform=coded(
            @design.Platform::all().map(p => p as &@help.Table),
            "platform",
          ).map(i => @design.Platform::all()[i]),
          kind=coded(@design.Kind::all().map(k => k as &@help.Table), "kind").map(i => {
              @design.Kind::all()[i]
            },
          ),
          how=coded(@design.Method::all().map(m => m as &@help.Table), "method").map(i => {
              @design.Method::all()[i]
            },
          ),
          group=some("group"),
          topic=some("topic"),
          ids=FixedArray::from_array(args.values.get("id").unwrap_or([])),
        ),
      )
    }
    Tokens =>
      match (value(args, "verb"), some("system")) {
        ("check", Some(system)) => Ok(Tokens(verb=Check, system~))
        ("swift", Some(system)) => Ok(Tokens(verb=Swift, system~))
        _ =>
          Err("`tokens` takes `check` or `swift`, then the design system file")
      }
    Review => {
      let change = () => {
        match (some("evidence"), some("system"), some("revision")) {
          (Some(evidence), Some(system), Some(revision)) => {
            let c : @core.Change = {
              evidence,
              base: some("base"),
              system,
              revision,
            }
            Ok(c)
          }
          _ =>
            Err(
              "`review \{value(args, "verb")}` takes `--evidence <FILE>`, `--system <FILE>` and `--revision <REVISION>`",
            )
        }
      }
      match value(args, "verb") {
        "request" => change().map(c => @core.Request::Review(Ask(c)))
        "run" =>
          match some("request") {
            Some(request) => Ok(Review(Run(request~)))
            None => Err("`review run` takes `--request <FILE>`, `-` for stdin")
          }
        _ =>
          change().map(c => {
            @core.Request::Review(
              Check(c, record=some("record"), explanations=some("explanations")),
            )
          })
      }
    }
  }
}

///|
/// The one value an argument was given; empty when it was given none.
fn value(args : @argparse.Matches, name : String) -> String {
  match args.values.get(name) {
    Some([value, ..]) => value
    _ => ""
  }
}
