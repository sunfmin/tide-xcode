# 0095 · A QA trial builds from new alone

Accepted 2026-12-20, Claude for Felix: QA trials 0.1.137 and 0.1.143 copied an earlier trial app's sources ("Bandha's `Model`, `Scenarios`, `Screens` copied and renamed"; "Pisanki's … copied, renamed and made glass"), so Bandha, Pisanki and Hgieg are one collection grid re-skinned three times. A copied app measures neither the starter's time nor its taste: each regression of the starter, the plan and the concept hides behind code that already passed review, and every new app looks like the last.

## Decision

A trial builds its app from `tide-xcode new` and the installed tool's help alone, and reads no other app's sources, earlier trials' above all (docs/qa/trial.md). `scripts/qa-copied.sh` checks it on the app's Swift files, after the last `review check`, against every app beside it in `~/Developments/tide-trials`; its header says how it judges and the numbers it was set from.

The log's step table holds its answer, which must exit 0. Each trial's record names the `kind` of `help screens` its first screen follows, which differs from the last three rows', so the concept step meets a new shape each time.

## Rejected

Hashes of whole files: a copy renames every type and word, so no hash matches. A directory where earlier apps are unreadable: the trials run as the one user who owns them all, and the next trial's comparisons, Moonlight and the owner read them there. A check of the step table's words alone: 0.1.143's table said what it copied, and nothing read it.
