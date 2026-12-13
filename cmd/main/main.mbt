///|
/// Who runs a command: the agent.
let by_the_agent : String = "Run by the agent"

///|
/// The binary's commands, each answering its help.
enum Command {
  Doctor
  Webdriver
  Help
}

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
          #|Answers `{"findings": [{"finding": "…", "fix": "…"}]}`, empty when there is nothing to fix.
        ),
      )
    Webdriver =>
      @help.CommandHelp::new(
        "webdriver",
        group=by_the_agent,
        stream=true,
        text=(
          #|Serves isolated SwiftUI sessions over the Moonlight WebDriver profile (W3C WebDriver Classic and a BiDi socket per session) on 127.0.0.1, with no desktop driver and no Appium. It starts `tide-host serve` as its child and drives each session's views through it.
          #|
          #|Once it listens it prints `{"serving": "<url>", "provider", "profile", "prototypes"}` on a line of its own; a client (WebdriverIO, the Moonlight conformance suite) connects to that URL. It serves until its stdin closes, then ends every session and the host and answers `{"stopped": "<url>", "requests": <n>}`.
          #|
          #|A session's id, which New Session answers, is 128 random bits: the one capability to drive that session, read its frames or subscribe to its events. A session unused for `--idle` seconds ends, as Delete Session ends it. Frames are answered in memory and written nowhere. Each request is one JSON line on stderr, `{"method", "path", "status", "ms", "host_ms"}`, never a body.
        ),
        args=[
          @help.Arg::option(
            "port",
            help="The port on 127.0.0.1; 0 takes a free one.",
            value_name="PORT",
            default="0",
          ),
          @help.Arg::option(
            "tide-host",
            help="The `tide-host` program to start (`swift build --package-path runtime` builds it).",
            value_name="PATH",
            default="tide-host",
            env="TIDE_XCODE_TIDE_HOST",
          ),
          @help.Arg::option(
            "package",
            help="The Swift package of the prototype the host loads; the host's own default when not given.",
            value_name="DIR",
          ),
          @help.Arg::option(
            "product",
            help="The prototype's library product in that package.",
            value_name="NAME",
          ),
          @help.Arg::option(
            "idle",
            help="Seconds a session lives without a command; 0 keeps it until it is deleted.",
            value_name="SECONDS",
            default="600",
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
  @help.Help::new(
    @core.binary,
    text=(
      #|Helps agents build SwiftUI apps from screen review through release: it serves a prototype's sessions to WebDriver clients, and answers diagnostics and help.
      #|
      #|Every command answers one JSON object on stdout. A refusal is `{"error": "…", "faults": [{"code": "…", "message": "…", "fix": "…"}]}`, its exit code the first fault's; each code is one of:
      #|
      #|{table:refusal}
      #|
      #|Run `tide-xcode doctor` first on a new host.
    ),
    commands=[Doctor, Webdriver, Help],
  ).table("refusal", @core.Refusal::all())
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
    Run(Doctor, _) => finish(@service.handle(Doctor))
    Run(Webdriver, args) =>
      match webdriver(args) {
        Ok(request) =>
          finish(
            @service.handle(
              request,
              emit=line => @stdio.stdout.text.write(line.stringify() + "\n"),
              provider="\{@core.binary}/\{version}",
            ),
          )
        Err(why) => finish(@core.Answer::usage(why))
      }
    Run(Help, args) => help(manual, args)
  }
}

///|
/// `webdriver`'s request from its arguments, or why they do not make one.
fn webdriver(args : @argparse.Matches) -> Result[@core.Request, String] {
  let number = (name : String) => {
    let text = value(args, name)
    let n = @string.parse_int(text) catch { _ => -1 }
    if n < 0 || (n > 65535 && name == "port") {
      Err("--\{name} takes a number, not `\{text}`")
    } else {
      Ok(n)
    }
  }
  let given = (name : String) => {
    match value(args, name) {
      "" => None
      v => Some(v)
    }
  }
  let port = number("port")
  let idle = number("idle")
  match (port, idle) {
    (Ok(port), Ok(idle)) =>
      Ok(
        Webdriver(
          port~,
          tide_host=value(args, "tide-host"),
          package_dir=given("package"),
          product=given("product"),
          idle~,
        ),
      )
    (Err(why), _) | (_, Err(why)) => Err(why)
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
