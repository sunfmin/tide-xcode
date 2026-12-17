# QA trial of a tide-xcode release

You work the issue "QA trial of v<X>", which `scripts/qa-trial-next.sh` files for a release newer than every row of `docs/qa/trials.jsonl`. As a careful first-time user, build a small app with the installed `tide-xcode` and find its friction, slowness and ugliness, with exact times.

## Before you start

- `tide-xcode --version` must print the issue's version. A newer one: trial it, and name both in the log. An older one: its cut has not installed its formula yet; `factorium worker exclusive -- brew upgrade sunfmin/tap/tide-xcode`.
- Read `docs/qa/trials.jsonl` and the newest logs beside it (`docs/qa/v*.md`). Pick two platforms (of iPhone, iPad, Mac) and two locales no row holds yet, and a subject of another kind than the last three rows' (not a diary of one number again: a reference, a place's plan, a thing of parts, a conversation, a tool of one value). One locale is non-Latin (ja, zh-Hans, ko, ar) or long (de, fr, es) every other trial.
- The first screen is the one the subject asks for (`help design`, "The design plan"), its whole unlike the last three rows' `shape`s: another kind of chart over the same rows is the same shape.
- Collect the issues closed since the last trial's version (`factorium issue list tide-xcode --closed`) whose fix the user can see, to verify each.
- Start the clock: `date +%s` is the log's start epoch.

## The trial, `40 min` of its own work

The host's queue is not its work: `scripts/qa-clock.sh <your issue's number> <start epoch>` prints `total_s`, `queue_s` and `work_s`; the budget is 2400 of `work_s`. Read it before each new revision of the app.

1. Create the app at `~/Developments/tide-trials/<app>` with `tide-xcode new` (read `tide-xcode new --help` first), never inside this repo. Local git only: commit at milestones, never push.
2. Read the manual as a newcomer would: `tide-xcode --help`, `help all`, `help project`, `help design`, `guidance --kind taste`, `doctor`. Follow its workflow (check, evidence, look at your captures, review request, run, check) until `review check` passes or the budget is spent.
3. Before each heavy run, outside the queue, `<this repo>/scripts/qa-preflight.sh <app>` finds compile errors in seconds. Queue only what passes. A compile error it missed is the script's fault: file it.
4. Every heavy command (anything that builds) runs in a script through `factorium worker exclusive -- <script>`; the script times each step with `date +%s`. A run's queue wait is its wall time less the answer's `took_ms`. Evidence for iPhone or iPad takes a `tide-simulator` slot, its script alone: `factorium worker exclusive --resource host --resource tide-simulator -- <this repo>/scripts/on-simulator.sh <script>`.
5. The reviewer is `scripts/qa-reviewer.sh` of this repo: export `TIDE_XCODE_REVIEWER` as its absolute path and `QA_REVIEWER_LOG` as a directory of your own.
6. After each evidence run, Read your PNG captures and judge them before the reviewer does.
7. Past the budget, start no new revision, but finish the last one, however long it queues, never withdrawing its run: evidence, `review run`, `review check`. Only then write the log.

Never touch a simulator, a process or a project you did not start. Never edit the tool's code: what it gets wrong is filed. An iOS host failure: record the exact error and its log path, check once whether the other platform's captures were kept, and try at most twice.

## Taste

Judge the final captures as a demanding platform designer: hierarchy, use of the width (iPad and Mac are not a stretched phone), native controls, type, colour, both appearances, every locale and the largest text size. Name what is good as well as what is wrong, each with its capture's path. Say which faults are the tool's and which the app's own.

## The log, `docs/qa/v<X>.md`

- A header: the version, the app, platforms, locales, the start epoch, the app's path.
- A table `| # | Step | Command | Wall s | Result | Friction |`, one row per step: each pre-flight its own, with its seconds; a queued run's splits queue wait and run.
- "Fixes verified": each fix collected above, verified or not, with its evidence.
- "Taste": the judgement above.
- "Not verifiable": what it could not show, and why.
- "Timing": reading and writing, pre-flights, heavy runs, reviewer, the end epoch (the last `review check`), what the clock prints with it as third argument, and the last revision (its commit) with its verdict.
- "Friction, ranked": costliest first, in time or ugliness.

Write no issue numbers in it: the comment on your issue (below) names them.

## The record, `docs/qa/trials.jsonl`

Append one line, a JSON object: `version`, `app`, `platforms`, `locales`, `start` (epoch), `total_s` and `queue_s` (the log's, from the clock), `runs_s` (heavy runs), `reviewer_s`, `shape` (the first screen with content, in its capture, not the opened item: what is on top, under it, and what leads a row), `captures` (the final evidence's), `review` (`pass` or `blocked`; `not reached` only when the host failed) and `moonlight` (the project's name). Commit the log and the row together.

## The captures, Moonlight

Add the final captures to Moonlight, one project per platform, named `QA-<version>-<App>-<platform>`. Before its first ingest run `moonlight unbind <project>`: a trial app is never a factorium checkout. Then, one call per variant, `moonlight ingest <project> --variant <variant> --shot <scenario>=<png> …` over `.build/tide/evidence/<platform>/`, whose files are `<scenario>/<variant>.png`.

## What you file

Each problem of the tool's the trial shows, ranked by cost, is an issue of `tide-xcode`: `factorium worker file tide-xcode "<title>" --body-file <f> --independent`, after reading `factorium issue add --help`. Its body holds the evidence: paths, numbers, the capture, the command and its output, the version. A fix collected above that does not hold is filed as a new issue naming what still fails.

Then comment on your issue (`factorium worker comment`): the issues filed and those it was the same as, each fix verified or not, the Moonlight projects, and the log's path.
