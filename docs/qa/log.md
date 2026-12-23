# A QA trial's log and record

What a QA trial (`docs/qa/trial.md`) writes when its app is done: the log, and its row in the record of trials. One commit holds both.

## The log, `docs/qa/v<X>.md`

- A header: the version, the app, platforms, locales, the start epoch, the app's path, and "Built from `tide-xcode new` alone".
- A table `| # | Step | Command | Wall s | Result | Friction |`, one row per step: each pre-flight its own, with its seconds; a queued run's splits queue wait and run; the last, `scripts/qa-copied.sh`'s answer.
- "Fixes verified": each fix the trial collected, verified or not, with its evidence.
- "Taste": the trial's judgement of its captures.
- "Sketches": their seconds (target under about 300 in all), beside them the wall time and what ran while the calls drew, the winner the judge or the owner chose, whether it was the author's own first idea and whether the words alone would have chosen another, and whether the built first screen matches its sketch. If they cost more and changed neither the winner nor the build, say so: the step is reconsidered (ADR 0115).
- "Not verifiable": what it could not show, and why.
- "Timing": reading and writing, pre-flights, heavy runs, reviewer, the end epoch (the last `review check`), what the clock prints with it as third argument, and the last revision (its commit) with its verdict.
- "Friction, ranked": costliest first, in time or ugliness.

Write no issue numbers in it: the comment on your issue names them (`docs/qa/trial.md`, What you file).

## The record, `docs/qa/trials.jsonl`

Append one line, a JSON object: `version`, `app`, `platforms`, `locales`, `kind` (its `help screens` kind), `start` (epoch), `total_s` and `queue_s` (the log's, from the clock), `runs_s` (heavy runs), `reviewer_s`, `shape` (the first screen with content, in its capture, not the opened item: what is on top, under it, and what leads a row), `captures` (the final evidence's), `review` (`pass` or `blocked`; `not reached` only when the host failed), `moonlight` (the project's name). Then the fields of its concepts (`tide-xcode help concepts`):

- `sketch_s`: the sketches' seconds, the calls that name, pick, draw, check and judge, and the draft; calls that ran at once count as the longest.
- `sketch_wall_s`: the wall time from the first of those calls' start to the last judge's answer. What it holds beyond `sketch_s` is the author's work and the queue; work done while the calls drew adds nothing to it.
- `concept_times`: three epochs from the records' file times, which must rise: the finish check's last answer, the last judge's, the first capture of a built screen. Where they do not, say why under "Sketches".
- `sketch_matched`: whether the built first screen matches its sketch.
- `concept_won`: the winner's letter.
- `concept_first`: `true` when it was the author's own first idea, `false` when another of theirs or a fresh call's (the plan's `Drawn from:`).
