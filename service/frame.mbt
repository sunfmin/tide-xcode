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
    one_version(
      bitmap_of(a.path, "\{dir}/a.bmp"),
      bitmap_of(b.path, "\{dir}/b.bmp"),
    )
  }) catch {
    _ => false
  }
}

///|
/// How many pairs of frames are compared at once.
let comparing : Int32 = 8

///|
/// The most one channel of a pixel differs by, of 255, between two frames
/// of an unchanged screen: what Liquid Glass settles by after its window
/// shows (ADR 0037).
let settling : Int32 = 1

///|
/// Where a bitmap's pixels start: its header's four bytes from the tenth,
/// the lowest first.
fn pixels_start(bitmap : Bytes) -> Int32 {
  guard bitmap.length() >= 14 else { bitmap.length() }
  for i = 13, at = 0; i >= 10; i = i - 1 {
    continue i - 1, at * 256 + bitmap[i].to_int()
  } nobreak {
    if at < 0 || at > bitmap.length() {
      bitmap.length()
    } else {
      at
    }
  }
}

///|
/// Whether `a` and `b`, each a frame as an uncompressed 8-bit bitmap (BMP),
/// are one version of a screen: of one size and format, and no channel of a
/// pixel more than one level of 255 apart.
fn one_version(a : Bytes, b : Bytes) -> Bool {
  guard a.length() == b.length() else { return false }
  let start = pixels_start(a)
  for i in 0..<a.length() {
    let apart = (a[i].to_int() - b[i].to_int()).abs()
    if apart > (if i < start { 0 } else { settling }) {
      return false
    }
  }
  true
}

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
    guard c.image is Some(path) &&
      c.digest.strip_prefix("sha256:") is Some(sha256) else {
      None
    }
    Some(Picture::{ sha256: sha256.to_owned(), path, })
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
/// `evidence` with each chart read off its capture's picture, for
/// `chart_empty`. A picture `sips` does not read leaves its charts unread.
async fn plotted(evidence : @review.Evidence) -> @review.Evidence {
  let charted = evidence.charted()
  if charted.is_empty() {
    return evidence
  }
  @scratch.with_dir("charts-", async fn(dir) {
    let read = @async.all(
      charted.mapi((i, c) => {
        async fn() {
          guard c.image is Some(png) else { None }
          let bytes = bitmap_of(png, "\{dir}/\{i}.bmp") catch {
            _ => return None
          }
          Some(c.plotted(bytes))
        }
      }),
      max_concurrency=comparing,
    )
    evidence.plotted(read.iter().filter_map(c => c).collect())
  }) catch {
    _ => evidence
  }
}
