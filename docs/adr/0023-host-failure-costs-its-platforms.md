# 0023 · A failing host costs only its own platforms

Accepted 2026-12-14. Claude, for Felix, from the recipe-box trial of 2026-12-14 (tide-xcode#74): on an iPadOS and macOS project the iOS host failed at launch four times, and each run wrote no evidence, the Mac's captures with it, though the macOS host drew them in under a minute. It amends [ADR 0021](0021-captures.md), as a crashed scenario already costs only itself.

## Decision

`evidence` runs every host its platforms need, whatever an earlier one did. A host that captures nothing leaves each of its platforms `failed` in the evidence and in `evidence`'s answer, with the host's last error and its log; the other hosts' captures are written and reviewable as ever. `review request` carries the failed platforms, and `review check` stays blocked, naming each one not covered, until its host draws it. `evidence` is refused only when no host captures anything: there is then no evidence to write.

## Consequences

A review of the Mac's screens no longer waits on the iOS host.
