# 0103 · A first review of hundreds of captures finishes

Accepted 2026-12-21, Claude for Felix, from the QA trial of 0.1.163 (app Neer, iPhone, Duo and iPad, two locales). Its first review held 416 captures in one verdict request. Four runs of the built-in claude examined 38 to 81 of them and ended. One was refused whole for a field `note` that said so. A rerun asked all 416 again, so the change could never pass.

It amends [ADR 0078](0078-a-small-change-costs-a-small-review.md), [ADR 0088](0088-a-review-run-names-what-it-left-uncompared.md) and [ADR 0102](0102-the-tool-ships-its-reviewer.md).

## Decision

A part of a verdict request holds at most `reviewer_captures` captures, 32, as well as at most `reviewer_budget` bytes.

`review run` asks once more, fresh, on the captures no verdict lists in `examined`, each in the part that held it. A part answered by no verdict counts as left out, when another part was answered. What is still left out is named on stderr, and the run exits 20 with its record. `--last` with that record, on the same request, asks the captures left out alone and keeps every finding.

A field a verdict or its finding has beside those asked for is kept as a note in the record and said on stderr. It decides nothing: `examined` alone says what was seen.

The built-in claude may write, by its tools and by commands, in its scratch directory alone: its Write by a rule on that path, its commands by the sandbox, without which it does not start.

## Evidence

The trial's 416 captures, no variable set, 2026-12-21: 13 parts, 103 s, every capture examined. By their transcripts, 7 of the 13 reviewers opened all 32 pictures one by one; 6 read contact sheets they drew.

`scripts/reviewer-held.sh` asks the real engine to write inside and outside. On claude 2.1.353 both writes inside were done and both outside refused.

## Rejected

Contact sheets drawn by `review run`: the tool would need to lay out and scale images, and a part of 32 is read whole without them, by agy too.

`bypassPermissions`, as ADR 0102 says.

## Limits

Each part carries the instructions, guidance and plan whole: 13 parts sent 2.2 MB where one sent 284 KB. Parts do not see each other's findings, so two may name one fault.

A completed record's new findings are matched to its own only by element, screen, state and guidance; no restatement is asked.

A command the user's own settings exclude from claude's sandbox runs outside it.
