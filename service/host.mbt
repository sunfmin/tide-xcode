///|
/// The macOS host this tide-xcode built from the runtime it carries, `tool`
/// naming it: built now in the user's cache when absent (ADR 0019), refused
/// as `build_failed` when it does not build.
async fn host_built(tool : String) -> @hostbuild.Host {
  @hostbuild.ensure(tool~) catch {
    @hostbuild.BuildFailed(why) =>
      raise Stop(
        @core.Answer::refuse(
          BuildFailed,
          "the host this \{@core.binary} carries did not build: \{why}",
          "check that `swift build` works on this Mac (`xcode-select -p`, the license accepted), then run the command again; the build log says what failed",
        ),
      )
    e => raise e
  }
}

///|
/// The command that runs `verb` of the host this tide-xcode built, `tool`
/// naming it, on the project at `dir`, as `@project.host` spells it.
async fn host_command(
  tool : String,
  dir : String,
  m : @project.Manifest,
  verb : String,
  on~ : @design.Platform,
  extra~ : Array[String] = [],
) -> Array[String] {
  let built = host_built(tool)
  @project.host(
    built.exe,
    ToJson::to_json(built.build),
    dir,
    m,
    verb,
    on~,
    extra~,
  )
}

///|
/// `host`: `verb` of the host this tide-xcode built, run on the project at
/// `dir`, on the host of the project's first platform unless `args` names
/// another with `--platform`, with this process's stdin, stdout and stderr;
/// answers once it ends, with its exit code.
async fn hosted(
  dir : String,
  verb : String,
  args : Array[String],
  tool~ : String,
) -> @core.Answer {
  let m = see(dir).manifest
  let argv = host_command(tool, dir, m, verb, on=m.hosts()[0]) + args
  let code = @process.run(
      argv[0],
      argv[1:],
      stdin=Inherit,
      stdout=Inherit,
      stderr=Inherit,
      accepted_exit_code=_ => true,
    ).exit_code
  Hosted(argv=FixedArray::from_array(argv), code~)
}
