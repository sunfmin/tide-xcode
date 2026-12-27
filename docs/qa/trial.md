# QA trial of a tide-xcode release

From the director's Rex pane, run this in bash or zsh when a trial is due. The script prints JSON. `jq` emits nothing if no release qualifies. On error it writes to stderr and sends no jobs.

```sh
set -o pipefail
scripts/qa-trial-next.sh | jq -j -f scripts/plan.jq | ringmaster plan --crew 'tide-xcode QA' --plan-file -
```

The director can use `ringmaster start` for another agent, `ringmaster log` for crew reports and `ringmaster changes --since <cursor>` to follow updates. Keep deferred work in GitHub issues.

As a first-time user, build a small app with the installed `tide-xcode`. Record friction, slowness and design faults with exact times.

## Before you start

- Check `tide-xcode --version` against the task. If older, run `brew upgrade sunfmin/tap/tide-xcode` and check again. If newer, trial it and name both versions in the log.
- Read `docs/qa/trials.jsonl` and the newest logs beside it (`docs/qa/v*.md`). Pick two platforms (of iPhone, iPad, Mac) and two locales no row holds yet, and a subject whose first screen follows another kind of `tide-xcode help screens` than the last three rows' `kind` (a row without one: its `shape`). One locale is non-Latin (ja, zh-Hans, ko, ar) or long (de, fr, es) every other trial.
- iPhone brings iPhone Duo, at the cost ADR 0070 measures: judge both its displays.
- The first screen is the one the subject asks for (`help design`, "The design plan"), its whole unlike the last three rows' `shape`s: another kind of chart over the same rows is the same shape.
- Then find the last row of the same `kind`, however old: kinds rotate, so a repeat within one kind shows only every 6 to 7 trials and no three rows hold it. The new first screen is unlike that row's `shape` too, led by a picture only its subject has, never the kind's fallback layout in `help screens` filled with other words (a log's figure, bars, segmented range and rows).
- Compare that row's skeleton, what is where and how much, not only what the drawing in it holds. In the log, name that row and say how the new first screen's skeleton differs from it.
- Use `gh issue list --state closed --limit 1000 --search "closed:>=YYYY-MM-DD"` with the previous trial's release date. Verify each user-visible fix.
- Start the clock: `date +%s` is the log's start epoch.

## The trial, `40 min` of its own work

Before each revision, read `scripts/qa-clock.sh <start epoch>`. Stop starting revisions at 2400 `work_s`. By default all elapsed time counts. Deduct only measured waits with `--runs` (see `scripts/qa-clock.sh --help`).

1. Create the app at `~/Developments/tide-trials/<app>` with `tide-xcode new` (read `tide-xcode new --help` first), never inside this repo, and build it from that and the tool's help alone: no other app's sources, earlier trials' least of all (ADR 0095). Local git only, its first commit kept: commit at milestones, never push.
2. Read the manual as a newcomer would: `tide-xcode --help`, `help all`, `help project`, `help design`, `guidance --kind taste`, `doctor`. Follow its workflow (check, evidence, look at your captures, review request, run, check) until `review check` passes or the budget is spent.
3. Run `<this repo>/scripts/qa-preflight.sh <app>` before every build. Build only when it passes. File any compile error it missed.
4. Run commands directly and time each step with `date +%s`. For iPhone and iPad evidence, the host leases simulators from `simhangar`.
5. The reviewer is the tool's own, as a first user's is: unset `TIDE_XCODE_REVIEWER` and `TIDE_XCODE_REVIEWER_ENGINE`. `tide-xcode reviewer` judges the concepts. Time the concepts' calls and draft, and the wall they span. Export `TIDE_XCODE_REVIEWER_LOG`, a directory of your own, which keeps each request and answer.
6. After each evidence run, read and judge your PNG captures before the reviewer does.
7. Even past the budget, finish the last revision through evidence, `review run` and `review check`.
8. Then `<this repo>/scripts/qa-copied.sh <app>`: a file it names is rewritten from the help, and 7 runs again. Only then write the log.

Touch no simulator, process or project you did not start. Never edit the tool's code: what it gets wrong is filed. An iOS host failure: record the exact error and its log path, check once whether the other platform's captures were kept, and try at most twice.

## Taste

Judge the final captures as a demanding platform designer: hierarchy, use of the width (iPad and Mac are not a stretched phone), native controls, type, colour, both appearances, every locale and the largest text size. Name what is good as well as what is wrong, each with its capture's path. Say which faults are the tool's and which the app's own.

## The log and its record

Write them as `docs/qa/log.md` says, and commit them together.

## The captures, Moonlight

Add the final captures to Moonlight, one project per platform, named `QA-<version>-<App>-<platform>`. Run `moonlight unbind <project>` first to keep reviews local. Then run `moonlight ingest <project> --variant <variant> --shot <scenario>=<png> …` once per variant over `.build/tide/evidence/<platform>/`, whose files are `<scenario>/<variant>.png`.

## What you file

For each tool problem, costliest first, search `gh issue list --search "<terms>"` in tide-xcode. If no open issue matches, use `gh issue create --title "<title>" --body-file <file>`. Include the version, paths, measurements, capture, command and output, omitting private data. If a closed fix fails, file what still fails.

## Clean up and report

Run `tide-xcode clean <app>` for each app or copy you built under `~/Developments/tide-trials`. Keep the app, evidence and logs.

Use `ringmaster ask` if you need the director's decision. In `ringmaster done`, list the issues filed or matched, each fix verified or not, the Moonlight projects, the log path and the clean result.
