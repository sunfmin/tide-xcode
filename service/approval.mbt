///|
/// Each core flow's integration, judged from the owner's verdicts that
/// `moonlight verdicts` answered into `verdicts`, the captures each host's
/// `tide-xcode host <dir> captures` wrote at `captures`, and the project's trot-cli ledger
/// (ADR 0005). `approved` names the PNGs of approved versions, as `moonlight
/// image` writes them, which a capture of another digest is compared with
/// (ADR 0037). Without `verdicts`, none: `inspect` answers each closed.
async fn integration(
  dir : String,
  m : @project.Manifest,
  verdicts~ : String?,
  captures~ : Array[String],
  approved~ : Array[String],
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
  // A display App Store Connect does not require yet (iPhone Duo's) is
  // reviewed from the evidence, and no approval waits for it until then.
  let today = today()
  let variants = matrix(dir, m)
  let later = variants.filter(v => !v.0.required(today~)).map(v => v.1.id)
  let captured = captured(dir, targets, captures).map(hosts => {
    hosts.map((_, c) => {
      ..c,
      shots: c.shots.filter(s => !later.contains(s.variant)),
    })
  })
  let pictures : Array[Picture] = []
  for path in approved {
    let bytes = bytes(
      path,
      "give the approved picture's file",
      "write the approved version there with `moonlight image <version> --out \{path}`",
    )
    pictures.push({ sha256: @approval.sha256_hex(bytes), path, })
  }
  let compared = Map([])
  for pair in @approval.redrawn(m.name, verdicts, captured) {
    let (digest, shot) = pair
    if pictures.iter().find_first(p => p.sha256 == digest) is Some(picture) {
      compared[(digest, shot.digest)] = same_version(picture, {
        sha256: shot.digest,
        path: shot.image,
      })
    }
  }
  @approval.decide(m.core_flows, {
    project: m.name,
    unpinned,
    signed,
    targets,
    required: variants.filter(v => v.0.required(today~)).map(v => v.1),
    captured,
    compared,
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
  @scratch.with_dir("verdicts-", async fn(dir) {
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
  })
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
/// What each host's `tide-xcode host <dir> captures` wrote into `manifests`,
/// by the host's name, for a project targeting `targets`, if each is of the
/// project's sources as they are and each image is the one it names; else
/// why they judge nothing.
async fn captured(
  dir : String,
  targets : Array[@design.Platform],
  manifests : Array[String],
) -> Result[Map[String, @approval.Captured], String] {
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
  @approval.by_host(targets, read)
}

///|
/// What `tide-xcode host <dir> captures` wrote into the manifest at `path`,
/// with the host it names, if it is of the project's sources as they are and
/// each image is the one it names; else why it judges nothing.
async fn manifest(
  dir : String,
  path : String,
) -> Result[(String, @approval.Captured), String] {
  let raw = text(path)
  let m : @hostwire.CapturesManifest = @hostwire.read(raw, path) catch {
    e => return Err(e.message())
  }
  let now = source_revision(dir)
  if m.revision != now {
    return Err(
      "the captures are of revision \{m.revision} and the project's sources of \{now}: run `tide-xcode host <dir> captures` again",
    )
  }
  let base = parent(path)
  let found = []
  for c in m.captures {
    let image = if c.path.has_prefix("/") || base == "" {
      c.path
    } else {
      at(base, c.path)
    }
    let bytes = @fs.read_binary(image) catch {
      _ =>
        return Err(
          "the image of `\{c.scenario}` in `\{c.variant}`, \{image}, is missing",
        )
    }
    if @approval.sha256_hex(bytes) != c.sha256 {
      return Err("the image \{image} is not the one its capture names")
    }
    found.push(@approval.Shot::of(c, image~))
  }
  Ok(
    (
      m.host,
      {
        shots: found,
        uncovered: m.uncovered,
        crashed: m.crashed.unwrap_or({}),
      },
    ),
  )
}

///|
/// The project's source revision, as the host stamps its captures: what it
/// covers is said at the host's own, `SceneHost.digest`
/// (runtime/Sources/TideHost/Host.swift).
async fn source_revision(dir : String) -> String {
  let manifest = @fs.read_binary(at(dir, "Package.swift")) catch { _ => b"" }
  let sources = []
  if @fs.exists(at(dir, "Sources")) {
    let root = at(dir, "Sources")
    @fs.walk(
      root,
      (path, names) => {
        for name in names {
          let file = "\{path}/\{name}"
          // A link is what it leads to; one that leads nowhere is no file.
          if !name.has_prefix(".") &&
            (@fs.kind(file) catch { _ => Unknown }) == Regular {
            sources.push(
              (file[dir.length():].to_owned(), @fs.read_binary(file)),
            )
          }
        }
      },
      exclude=path => path[root.length():].contains("/."),
    )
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
    text_sizes: FixedArray::from_array(d.text_sizes),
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
