# QA trial of a tide-xcode release

You work the issue "QA trial of v<X>", which `scripts/qa-trial-next.sh` files for a release newer than every row of `docs/qa/trials.jsonl`. As a careful first-time user, build a small app with the installed `tide-xcode` and find its friction, slowness and ugliness, with exact times.

## Before you start

- `tide-xcode --version` must print the issue's version. A newer one: trial it, and name both in the log. An older one: its cut has not installed its formula yet; `factorium worker exclusive -- brew upgrade sunfmin/tap/tide-xcode`.
- Read `docs/qa/trials.jsonl` and the newest logs beside it (`docs/qa/v*.md`). Pick two platforms (of iPhone, iPad, Mac) and two locales no row holds yet, and a subject whose first screen follows another kind of `tide-xcode help screens` than the last three rows' `kind` (a row without one: its `shape`). One locale is non-Latin (ja, zh-Hans, ko, ar) or long (de, fr, es) every other trial.
- iPhone brings iPhone Duo, at the cost ADR 0070 measures: judge both its displays.
- The first screen is the one the subject asks for (`help design`, "The design plan"), its whole unlike the last three rows' `shape`s: another kind of chart over the same rows is the same shape.
- Then find the last row of the same `kind`, however old: kinds rotate, so a repeat within one kind shows only every 6 to 7 trials and no three rows hold it. The new first screen is unlike that row's `shape` too, led by a picture only its subject has, never the kind's fallback layout in `help screens` filled with other words (a log's figure, bars, segmented range and rows).
- Compare that row's skeleton, what is where and how much, not only what the drawing in it holds. In the log, name that row and say how the new first screen's skeleton differs from it.
- Collect the issues closed since the last trial's version (`factorium issue list tide-xcode --closed`) whose fix the user can see, to verify each.
- Start the clock: `date +%s` is the log's start epoch.

## The trial, `40 min` of its own work

The host's queue is not its work: `scripts/qa-clock.sh <your issue's number> <start epoch>` prints `total_s`, `queue_s` and `work_s`; the budget is 2400 of `work_s`. Read it before each new revision of the app.

1. Create the app at `~/Developments/tide-trials/<app>` with `tide-xcode new` (read `tide-xcode new --help` first), never inside this repo, and build it from that and the tool's help alone: no other app's sources, earlier trials' least of all (ADR 0095). Local git only, its first commit kept: commit at milestones, never push.
2. Read the manual as a newcomer would: `tide-xcode --help`, `help all`, `help project`, `help design`, `guidance --kind taste`, `doctor`. Follow its workflow (check, evidence, look at your captures, review request, run, check) until `review check` passes or the budget is spent.
3. Before each heavy run, outside the queue, `<this repo>/scripts/qa-preflight.sh <app>` finds compile errors in seconds. Queue only what passes. A compile error it missed is the script's fault: file it.
4. Every heavy command (anything that builds) runs in a script through `factorium worker exclusive -- <script>`; the script times each step with `date +%s`. A run's queue wait is its wall time less the answer's `took_ms`. Evidence for iPhone or iPad takes a slot of `simhangar`, the pool its simulators are leased from, its script alone: `factorium worker exclusive --resource host --resource simhangar -- <script>`.
5. The reviewer is the tool's own, as a first user's is: unset `TIDE_XCODE_REVIEWER` and `TIDE_XCODE_REVIEWER_ENGINE`. `tide-xcode reviewer` judges the concepts. Time the concepts' calls and draft, and the wall they span. Export `TIDE_XCODE_REVIEWER_LOG`, a directory of your own, which keeps each request and answer.
6. After each evidence run, Read and judge your PNG captures before the reviewer does.
7. Past the budget, start no new revision, but finish the last one, however long it queues, never withdrawing its run: evidence, `review run`, `review check`.
8. Then `<this repo>/scripts/qa-copied.sh <app>`: a file it names is rewritten from the help, and 7 runs again. Only then write the log.

Touch no simulator, process or project you did not start. Never edit the tool's code: what it gets wrong is filed. An iOS host failure: record the exact error and its log path, check once whether the other platform's captures were kept, and try at most twice.

## Taste

Judge the final captures as a demanding platform designer: hierarchy, use of the width (iPad and Mac are not a stretched phone), native controls, type, colour, both appearances, every locale and the largest text size. Name what is good as well as what is wrong, each with its capture's path. Say which faults are the tool's and which the app's own.

## The log and its record

Write them as `docs/qa/log.md` says, and commit them together.

## The captures, Moonlight

Add the final captures to Moonlight, one project per platform, named `QA-<version>-<App>-<platform>`. First run `moonlight unbind <project>`: a trial app is no factorium checkout. Then, one call per variant, `moonlight ingest <project> --variant <variant> --shot <scenario>=<png> …` over `.build/tide/evidence/<platform>/`, whose files are `<scenario>/<variant>.png`.

## What you file

Each problem of the tool's the trial shows, ranked by cost, is an issue of `tide-xcode`: `factorium worker file tide-xcode "<title>" --body-file <f> --independent`, after reading `factorium issue add --help`. Its body holds the evidence: paths, numbers, the capture, the command and its output, the version. A fix collected above that does not hold is filed as a new issue naming what still fails.

Then comment on your issue (`factorium worker comment`): the issues filed or matched, each fix verified or not, the Moonlight projects, and the log's path.

## Last, the build products

`tide-xcode clean <app>` (its `--help`), its answer in that comment: a trial leaves app, evidence and logs. Any other issue does the same, before it is handed in, for each app or copy under `~/Developments/tide-trials` it built.
