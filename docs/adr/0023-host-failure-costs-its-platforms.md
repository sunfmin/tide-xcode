# 0023 · A failing host costs only its own platforms

Accepted 2026-12-14. Claude, for Felix, from the recipe-box trial of 2026-12-14: on an iPadOS and macOS project the iOS host failed at launch four times, and each run wrote no evidence, the Mac's captures with it, though the macOS host drew them in under a minute. It amends [ADR 0021](0021-captures.md), as a crashed scenario already costs only itself.

## Decision

`evidence` runs every host its platforms need, whatever an earlier one did. A host that captures nothing leaves each of its platforms `failed` in the evidence and in `evidence`'s answer, with the host's last error and its log; the other hosts' captures are written and reviewable as ever. `review request` carries the failed platforms, and `review check` stays blocked, naming each one not covered, until its host draws it. `evidence` is refused only when no host captures anything: there is then no evidence to write.

## Consequences

A review of the Mac's screens no longer waits on the iOS host.

## Amended 2026-12-14: a failed run keeps the last good evidence

From the PlantCare trial of 2026-12-14: a refused `evidence` run had deleted the 56 iOS captures of the run before it. `evidence` now sets the evidence it finds aside, beside it as evidence.kept, and draws into an empty directory. Refused, for whatever reason, it puts the evidence before it back whole, byte for byte, and its refusal names that evidence's revision and time; written, it keeps each failed host's earlier captures (where, amended below). A run stopped part-way leaves the set-aside evidence, which the next run puts back first.

## Amended 2026-12-14: a hung session is drawn once more

From the KanjiDeck trial of 2026-12-14: one session of 192, unanswered for 60 s under load, discarded 135 s of captures; the next run passed. `captures` now ends the hung app, launches it again and draws that session once more. Unanswered again, it costs itself alone ([ADR 0030](0030-mac-captures-in-their-own-process.md)). Each session's start and end (scenario, variant, device, seconds) and each retry go to stderr, kept in `evidence`'s log.

## Amended 2026-12-15: a failed host's earlier captures are kept apart

From the plant-diary trial of 2026-12-15: the macOS host failed at two revisions running, and the first one's pictures were moved back into the new evidence's directory, beside its evidence.json, in place of those the second run had finished. Every picture in the evidence's directory is now of its evidence.json's revision: a failed host's directory holds what that run finished. The last captures the host completed, those with the manifest it writes last, go to evidence.earlier beside it, where a failed run never displaces them and the host's next completed run removes them.
