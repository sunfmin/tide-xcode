///|
/// Each core flow's integration, judged from the owner's verdicts that
/// `moonlight verdicts` answered into `verdicts`, the captures each host's
/// `tide-xcode host <dir> captures` wrote at `captures`, and the project's trot-cli ledger
/// (ADR 0005). Without `verdicts`, none: `inspect` answers each closed.
async fn integration(
  dir : String,
  m : @project.Manifest,
  verdicts~ : String?,
  captures~ : Array[String],
) -> Array[@approval.Decision] {
  guard verdicts is Some(path) else { return [] }
  let verdicts = read(path, "the verdicts", json => {
    match @approval.verdicts(json) {
      Ok(list) => list
      Err(why) =>
        raise @input.BadInput(
          "the verdicts \{why}: pass what `moonlight verdicts` answers",
        )
    }
  })
  let (unpinned, signed) = match m.owner_key {
    None =>
      (
        "no owner key is pinned: the owner writes their passkey's public key into \{@project.manifest_path}'s `owner_key`",
        [],
      )
    Some(pinned) =>
      match @approval.owner_key(pinned) {
        Err(why) => (why, [])
        Ok(key) => ("", signed_by(key, verdicts))
      }
  }
  let ledger = Map([])
  for f in m.core_flows {
    for p in m.platforms {
      let name = f.recorded(p.target())
      if !ledger.contains(name) && recorded(dir, name) is Some(r) {
        ledger[name] = r
      }
    }
  }
  let targets = Array::from_fixed_array(m.platforms)
  @approval.decide(m.core_flows, {
    project: m.name,
    unpinned,
    signed,
    targets,
    shots: shots(dir, targets, captures),
    ledger,
    verdicts,
  })
}

///|
/// The ids of the verdicts whose assertion `key` signed, each checked by
/// the system's `/usr/bin/openssl`, as Moonlight checks it.
async fn signed_by(
  key : Bytes,
  verdicts : Array[@approval.Verdict],
) -> Array[Int32] {
  let dir = @fs.tmpdir(prefix="tide-xcode-verdicts-")
  defer (@fs.remove(dir, recursive=true) catch { _ => () })
  let pem = "-----BEGIN PUBLIC KEY-----\n\{@base64.encode(key)}\n-----END PUBLIC KEY-----\n"
  @fs.write_text(dir + "/key.pem", pem, create_mode=CreateOrTruncate)
  let signed = []
  for v in verdicts {
    @fs.write_binary(
      dir + "/message",
      v.message(),
      create_mode=CreateOrTruncate,
    )
    @fs.write_binary(
      dir + "/signature",
      v.signature(),
      create_mode=CreateOrTruncate,
    )
    let result = @process.run(
      "/usr/bin/openssl",
      [
        "dgst",
        "-sha256",
        "-verify",
        dir + "/key.pem",
        "-signature",
        dir + "/signature",
        dir + "/message",
      ],
      inherit_env=false,
      stdin=Empty,
      stdout=Collect,
      stderr=Discard,
      accepted_exit_code=_ => true,
    )
    if result.exit_code == 0 && result.stdout_text().contains("Verified OK") {
      signed.push(v.id())
    }
  }
  signed
}

///|
/// The flow `flow` as the project's ledger holds it now, or none when it is
/// not recorded.
async fn recorded(
  dir : String,
  flow : String,
) -> Result[@approval.Recorded, String]? {
  let path = at(dir, "qa/flows/\{flow}/flow.json")
  guard existing(path) is Some(text) else { return None }
  let definition = @json.parse(text) catch {
    _ => return Some(Err("is not JSON"))
  }
  let script = match @approval.script_path(definition) {
    "" => None
    script => {
      if !@fs.exists(at(dir, script)) {
        return Some(Err("names the script `\{script}`, which is missing"))
      }
      Some(@fs.read_binary(at(dir, script)))
    }
  }
  let replay = match existing(at(dir, "qa/flows/\{flow}/replay.json")) {
    None => None
    Some(text) =>
      match
        (Ok(@json.parse(text)) catch { _ => Err("is not JSON") }).bind(
          @approval.replay,
        ) {
        Ok(r) => Some(r)
        Err(why) => return Some(Err("has a replay record that \{why}"))
      }
  }
  Some(@approval.recorded(definition, script, replay?))
}

///|
/// The captures each host's `tide-xcode host <dir> captures` wrote into `manifests`, as
/// one for a project targeting `targets` (`@approval.combine`), if each is
/// of the project's sources as they are and each image is the one it names;
/// else why they judge nothing.
async fn shots(
  dir : String,
  targets : Array[@design.Platform],
  manifests : Array[String],
) -> Result[@approval.Captured, String] {
  if manifests.is_empty() {
    return Err(
      "no captures named: pass `--captures` with the manifest.json each host's `tide-xcode host <dir> captures` wrote for the project, once per host",
    )
  }
  let read = []
  for path in manifests {
    match manifest(dir, path) {
      Ok(m) => read.push(m)
      Err(why) => return Err(why)
    }
  }
  @approval.combine(targets, read)
}

///|
/// The captures `tide-xcode host <dir> captures` wrote into the manifest at `path`, the
/// host it names, and the variants it left to another host, if they are of
/// the project's sources as they are and each image is the one it names;
/// else why they judge nothing.
async fn manifest(
  dir : String,
  path : String,
) -> Result[(String, String?, @approval.Captured), String] {
  let json = read(path, "the captures", json => json)
  guard json is Object(o) &&
    o.get("revision") is Some(String(revision)) &&
    o.get("captures") is Some(Array(list)) else {
    return Err(
      "\{path} is not the manifest `tide-xcode host <dir> captures` writes",
    )
  }
  let now = source_revision(dir)
  if revision != now {
    return Err(
      "the captures are of revision \{revision} and the project's sources of \{now}: run `tide-xcode host <dir> captures` again",
    )
  }
  let base = parent(path)
  let found = []
  for item in list {
    guard item is Object(c) &&
      c.get("screen") is Some(String(screen)) &&
      c.get("scenario") is Some(String(scenario)) &&
      c.get("variant") is Some(String(variant)) &&
      c.get("sha256") is Some(String(digest)) &&
      c.get("path") is Some(String(image)) else {
      return Err(
        "\{path} holds a capture without its screen, scenario, variant, image and digest",
      )
    }
    let image = if image.has_prefix("/") || base == "" {
      image
    } else {
      at(base, image)
    }
    let bytes = @fs.read_binary(image) catch {
      _ =>
        return Err(
          "the image of `\{scenario}` in `\{variant}`, \{image}, is missing",
        )
    }
    if @approval.sha256_hex(bytes) != digest {
      return Err("the image \{image} is not the one its capture names")
    }
    found.push(@approval.Shot::{
      screen,
      scenario,
      variant,
      platform: match c.get("platform") {
        Some(String(p)) => p
        _ => ""
      },
      host: match c.get("host") {
        Some(String(h)) => Some(h)
        _ => None
      },
      runtime: c.get("runtime").bind(@design.read_runtime),
      limitations: match c.get("approximations") {
        Some(Array(list)) =>
          list.filter_map(a => if a is String(a) { Some(a) } else { None })
        _ => []
      },
      digest,
    })
  }
  let uncovered = []
  if o.get("uncovered") is Some(Array(left)) {
    for item in left {
      guard item is Object(u) &&
        u.get("variant") is Some(String(variant)) &&
        u.get("platform") is Some(String(platform)) &&
        u.get("reason") is Some(String(reason)) else {
        return Err(
          "\{path} holds an uncovered variant without its variant, platform and reason",
        )
      }
      uncovered.push(@approval.Uncovered::{ variant, platform, reason, })
    }
  }
  let host = match o.get("host") {
    Some(String(h)) => Some(h)
    _ => None
  }
  Ok((path, host, { shots: found, uncovered, }))
}

///|
/// The project's source revision, as the host stamps its captures.
async fn source_revision(dir : String) -> String {
  let manifest = @fs.read_binary(at(dir, "Package.swift")) catch { _ => b"" }
  let sources = []
  if @fs.exists(at(dir, "Sources")) {
    @fs.walk(at(dir, "Sources"), (path, names) => {
      for name in names {
        if name.has_suffix(".swift") {
          let file = "\{path}/\{name}"
          sources.push((file[dir.length():].to_owned(), @fs.read_binary(file)))
        }
      }
    })
  }
  @approval.revision(manifest, sources)
}

///|
/// A decision as `inspect` answers it.
fn answered(d : @approval.Decision) -> @core.Integration {
  {
    flow: d.flow,
    open: d.open,
    why: FixedArray::from_array(d.reasons),
    environments: FixedArray::from_array(d.environments),
    review: FixedArray::from_array(
      d.review.map(r => {
        let (kind, screen, scenario, variant, flow) = match r.subject {
          Visual(screen~, scenario~, variant~) =>
            ("visual", screen, scenario, variant, "")
          Flow(flow) => ("flow", "", "", "", flow)
        }
        @core.ReviewSubject::{
          kind,
          project: r.project,
          screen,
          scenario,
          variant,
          flow,
          digest: r.digest.unwrap_or(""),
        }
      }),
    ),
  }
}
