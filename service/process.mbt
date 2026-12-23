// A process this one started, ended with all it started in turn: signalling
// it alone leaves those running, as a shell answers a signal only once the
// command it waits for has ended.

///|
/// How long the processes signalled may take to end before the next signal.
let grace_ms : Int32 = 5000

///|
/// Ends `root`, a child of this process not waited for, and every process
/// under it, and answers once none runs: by TERM, then, for those that stay,
/// KILL, `root` last so it can remove what it made. One that left the tree
/// before, its parent ended, is not found.
async fn end_tree(root : Int32) -> Unit {
  let tree = [root]
  for round in [(15, _ => true), (9, pid => pid != root), (9, _ => true)] {
    let (signal, takes) = round
    grow(tree)
    for pid in tree {
      if takes(pid) {
        kill(pid, signal) |> ignore
      }
    }
    let gone = @async.with_timeout_opt(grace_ms, () => {
      while tree.length() > 0 {
        @async.sleep(50)
        // Listed before the ended are dropped: a parent's end hides its
        // children.
        grow(tree)
        tree.retain(runs)
      }
    })
    if gone is Some(_) {
      return
    }
  }
}

///|
/// Adds to `tree` every process under one of its own. Where no `ps` lists
/// them, as on Windows, it stays as it is.
async fn grow(tree : Array[Int32]) -> Unit {
  let ran = @process.run(
    "/bin/ps",
    ["-A", "-o", "pid=,ppid="],
    stdout=Collect,
    stderr=Discard,
  ) catch {
    _ => return
  }
  let children : Map[Int32, Array[Int32]] = Map([])
  for line in ran.stdout_text().split("\n") {
    guard line.split(" ").filter(word => word != "").to_array() is [pid, parent] else {
      continue
    }
    let pid = @string.parse_int(pid) catch { _ => continue }
    let parent = @string.parse_int(parent) catch { _ => continue }
    children.get_or_init(parent, () => []).push(pid)
  }
  // `tree` grows as it is walked, so a child's children are met too.
  for i = 0; i < tree.length(); i = i + 1 {
    for pid in children.get(tree[i]).unwrap_or([]) {
      if !tree.contains(pid) {
        tree.push(pid)
      }
    }
  }
}
