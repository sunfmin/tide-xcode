///|
/// A PNG a record names: its path, and the SHA-256, hex, it must have to be
/// the one named.
priv struct Picture {
  sha256 : String
  path : String
}

///|
/// The PNG at `path` that evidence gives the digest `digest`: none when that
/// is no SHA-256.
fn Picture::named(path : String, digest : String) -> Picture? {
  digest
  .strip_prefix("sha256:")
  .map(sha256 => { sha256: sha256.to_owned(), path, })
}

///|
/// The picture as a bitmap, by way of a file at `out`: none when its file is
/// missing or no longer the one named, or `sips` does not read it.
async fn Picture::bitmap(self : Picture, out : String) -> Bytes? {
  let bytes = @fs.read_binary(self.path) catch { _ => return None }
  guard @approval.sha256_hex(bytes) == self.sha256 else { None }
  Some(bitmap_of(self.path, out)) catch {
    _ => None
  }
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
  @scratch.with_dir("frames-", async fn(dir) {
    a.bitmap("\{dir}/a.bmp") is Some(a) &&
    b.bitmap("\{dir}/b.bmp") is Some(b) &&
    @review.one_version(a, b)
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
  let capture = (of : @review.Evidence, id : String) => {
    of.captures().iter().find_first(c => c.id() == id)
  }
  let picture = (c : @review.Capture) => {
    c.image.bind(path => Picture::named(path, c.digest))
  }
  let kept = @async.all(
    @review.scope(evidence, Some(base)).changed
    .iter()
    .map(id => {
      async fn() {
        guard capture(base, id) is Some(before) &&
          capture(evidence, id) is Some(now) &&
          picture(before) is Some(a) &&
          picture(now) is Some(b) &&
          same_version(a, b) else {
          None
        }
        Some((id, before.digest))
      }
    })
    .collect(),
    max_concurrency=comparing,
  )
  evidence.keeping(Map::from_iter(kept.iter().filter_map(k => k)))
}

///|
/// The PNG at `png` as an uncompressed 8-bit bitmap (BMP), which
/// `/usr/bin/sips` writes at `out`: the one way a picture's pixels are read.
async fn bitmap_of(png : String, out : String) -> Bytes {
  @process.run(
    "/usr/bin/sips",
    ["-s", "format", "bmp", png, "--out", out],
    stdin=Empty,
    stdout=Discard,
    stderr=Discard,
  )
  |> ignore
  let bytes = @fs.read_binary(out)
  @fs.remove(out, allow_missing=true)
  bytes
}

///|
/// The digest of each of `spots`, by its name, as its picture draws it now:
/// one whose picture is no longer the one the request names, or that `sips`
/// does not read, is left out.
async fn spot_digests(spots : Array[@review.Spot]) -> Array[(String, String)] {
  @scratch.with_dir("spots-", async fn(dir) {
    @async.all(
      spots.mapi((i, spot) => {
        async fn() {
          guard Picture::named(spot.image, spot.picture) is Some(picture) &&
            picture.bitmap("\{dir}/\{i}.bmp") is Some(bitmap) else {
            None
          }
          spot.digest(bitmap).map(d => (spot.name, d))
        }
      }),
      max_concurrency=comparing,
    ).filter_map(d => d)
  }) catch {
    _ => []
  }
}

///|
/// `evidence` with what the rules read off each capture's picture: its
/// charts, for `chart_empty`; the first screen's rows and texts, for
/// `reference`. A picture `sips` does not read is left unread.
async fn read_off(evidence : @review.Evidence) -> @review.Evidence {
  let pictured = evidence.pictured()
  if pictured.is_empty() {
    return evidence
  }
  @scratch.with_dir("pictures-", async fn(dir) {
    let read = @async.all(
      pictured.mapi((i, c) => {
        async fn() {
          guard c.image is Some(png) else { None }
          let bytes = bitmap_of(png, "\{dir}/\{i}.bmp") catch {
            _ => return None
          }
          Some(c.read_off(bytes))
        }
      }),
      max_concurrency=comparing,
    )
    evidence.read_off(read.iter().filter_map(c => c).collect())
  }) catch {
    _ => evidence
  }
}
