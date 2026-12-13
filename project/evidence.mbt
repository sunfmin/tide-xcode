///|
/// Where `evidence` writes a project's evidence, `evidence.json`, and each
/// host's captures under `<host>/`.
pub let evidence_dir : String = ".build/tide/evidence"

///|
/// One variant a project's evidence is captured in: a display its
/// platforms require, in one appearance, locale and text size its design
/// system requires.
#derive(Eq, Debug)
pub(all) struct EvidenceVariant {
  display : Display
  appearance : String
  locale : String
  text_size : String
}

///|
/// Its id, as the host names its captures:
/// `<display>-<appearance>-<locale>-<text size>`.
pub fn EvidenceVariant::id(self : EvidenceVariant) -> String {
  "\{self.display.id}-\{self.appearance}-\{self.locale}-\{self.text_size}"
}

///|
/// The variant as the host draws it.
pub fn EvidenceVariant::to_host(self : EvidenceVariant) -> @hostwire.Variant {
  {
    id: self.id(),
    platform: self.display.platform.device(),
    width: self.display.width.to_double(),
    height: self.display.height.to_double(),
    dark: self.appearance == "dark",
    text_size: self.text_size,
    locale: self.locale,
  }
}

///|
/// Every variant `m`'s screens are captured in for review: on each display
/// its platforms require, each appearance, locale and text size `system`
/// requires, crossed, the text sizes only where text scales (a Mac keeps
/// `large`, as macOS has no Dynamic Type). What the review's coverage rule
/// asks of each screen and state, and the scaling rule's pairs.
pub fn evidence_variants(
  m : Manifest,
  system : @tokens.DesignSystem,
) -> Array[EvidenceVariant] {
  let found = []
  for display in displays(m) {
    let sizes = if display.platform.dynamic_type() {
      system.text_sizes()
    } else {
      ["large"]
    }
    for appearance in system.appearances() {
      for locale in system.locales() {
        for text_size in sizes {
          found.push({ display, appearance, locale, text_size, })
        }
      }
    }
  }
  found
}

///|
/// The evidence of `revision`, `{"kind": "tide-xcode.evidence", …}` as
/// `review request` reads it, from the manifests the hosts' `captures`
/// wrote in `variants`: each capture's screen, its scenario as the state,
/// its variant's platform, size, appearance, locale and text size, the host
/// that drew it, its image and digest, and each semantic item the host read.
/// A capture of a variant `variants` does not name is refused.
pub fn evidence(
  revision : String,
  manifests : Array[@hostwire.CapturesManifest],
  variants : Array[EvidenceVariant],
) -> Json raise @input.InputError {
  let drawn : Array[@review.Drawn] = []
  for manifest in manifests {
    for c in manifest.captures {
      guard variants.iter().find_first(v => v.id() == c.variant) is Some(v) else {
        raise @input.BadInput(
          "the \{manifest.host} host captured `\{c.scenario}` in the variant `\{c.variant}`, none asked for",
        )
      }
      drawn.push({
        screen: c.screen,
        state: c.scenario,
        variant: {
          platform: v.display.platform,
          size: "\{v.display.width}x\{v.display.height}",
          appearance: v.appearance,
          locale: v.locale,
          text_size: v.text_size,
        },
        host: c.host,
        sha256: c.sha256,
        image: c.path,
        semantics: c.semantics.map(s => (s.id, s.role, s.label)),
      })
    }
  }
  @review.drawn(revision, drawn)
}
