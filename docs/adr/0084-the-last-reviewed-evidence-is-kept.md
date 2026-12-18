# 0084 · The last reviewed evidence is kept, and `--base last` names it

Accepted 2026-12-18, Claude for Felix, from the QA trial of 0.1.101 (app Shamba, iPhone and iPad): a newcomer's second review passed `--base` the first one's revision, but `evidence` had replaced `.build/tide/evidence/`, the only copy, and nothing said to copy it first. The review took every capture again: 416 in scope, a 359 KB verdict request over the 300 KB budget, 125 s, where a base would have scoped the changed screens. It amends [ADR 0042](0042-partial-evidence.md).

## Decision

A `review check` that passes writes a mark, reviewed.json, beside the evidence.json it judged. The next `evidence` run, setting that directory aside, moves it whole, images with it, to `.build/tide/evidence.reviewed/`, in place of the one there; evidence no check passed on is replaced as before. A host that fails in that run takes its earlier captures from a copy, leaving the reviewed evidence whole.

`review request` and `review check` take `--base last`: beside `--evidence`, the whole evidence when it is marked and is not `--evidence` itself, as for partial evidence; else `.build/tide/evidence.reviewed/`; else no base, every capture in scope, as on a first review. A check run again on the same evidence reads the same base, so its request is the same.

## Rejected

Copying at `review check`: a second check of the same evidence would then read that evidence as its own base, and its record would be stale.
