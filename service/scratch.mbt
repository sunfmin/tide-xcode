///|
/// How every scratch directory's name starts, in the system's temporary
/// directory (scripts/scratch-left.sh reads it here).
pub let scratch_prefix : String = "tide-xcode-"

///|
/// The variable naming the run a scratch directory is made in: set, its
/// value ends the directory's name, so gate.sh finds what its own tests
/// left and no other run's (scripts/scratch-left.sh reads it here).
pub let scratch_run_variable : String = "TIDE_XCODE_SCRATCH_RUN"

///|
/// `body` run on a new, empty directory of its own,
/// `<tmp>/tide-xcode-<name>[-<run>].<pid>.<random>`, which is removed with all
/// it holds when `body` ends, whether it returns or raises: a test's or a
/// command's scratch directory, the only kind tide-xcode makes.
pub async fn[T] with_scratch(
  name : StringView,
  body : async (String) -> T,
) -> T {
  let run = match @env.get_env_var(scratch_run_variable) {
    Some(run) if run != "" => "-\{run}"
    _ => ""
  }
  let dir = @fs.tmpdir(prefix="\{scratch_prefix}\{name}\{run}")
  defer (@fs.remove(dir, recursive=true, allow_missing=true) catch { _ => () })
  body(dir)
}
