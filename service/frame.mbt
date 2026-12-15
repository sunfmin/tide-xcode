///|
/// A PNG a record names: its path, and the SHA-256, hex, it must have to be
/// the one named.
priv struct Picture {
  sha256 : String
  path : String
}

///|
/// Whether the PNGs `a` and `b` are one version of a screen: the one place
/// two drawn frames are compared (ADR 0037). A file that is missing or no
/// longer the one its record names, or that `/usr/bin/sips` does not read,
/// tells nothing: they are then two.
async fn same_version(a : Picture, b : Picture) -> Bool {
  if a.sha256 == b.sha256 {
    return true
  }
  for picture in [a, b] {
    let bytes = @fs.read_binary(picture.path) catch { _ => return false }
    if @approval.sha256_hex(bytes) != picture.sha256 {
      return false
    }
  }
  @scratch.with_dir("frames-", async fn(dir) {
    let bitmap = (picture : Picture, name : String) => {
      let path = "\{dir}/\{name}.bmp"
      @process.run(
        "/usr/bin/sips",
        ["-s", "format", "bmp", picture.path, "--out", path],
        stdin=Empty,
        stdout=Discard,
        stderr=Discard,
      )
      |> ignore
      @fs.read_binary(path)
    }
    @frame.same_version(bitmap(a, "a"), bitmap(b, "b"))
  }) catch {
    _ => false
  }
}

///|
/// How many pairs of frames are compared at once.
let comparing : Int32 = 8

///|
/// `evidence` with each capture drawn anew that is still the version `base`
/// holds keeping its digest, so that it is outside the review's scope.
async fn unchanged(
  evidence : @review.Evidence,
  base : @review.Evidence,
) -> @review.Evidence {
  let picture = (of : @review.Evidence, id : String) => {
    guard of.captures().iter().find_first(c => c.id() == id) is Some(c) &&
      c.image is Some(path) &&
      c.digest.strip_prefix("sha256:") is Some(sha256) else {
      None
    }
    Some(Picture::{ sha256: sha256.to_owned(), path, })
  }
  let same = @async.all(
    @review.scope(evidence, Some(base)).changed
    .iter()
    .map(id => {
      async fn() {
        match (picture(base, id), picture(evidence, id)) {
          (Some(a), Some(b)) if same_version(a, b) => Some(id)
          _ => None
        }
      }
    })
    .collect(),
    max_concurrency=comparing,
  )
  evidence.keeping(base, same.filter_map(id => id))
}
