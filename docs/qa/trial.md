# QA trial of a tide-xcode release

You are the worker of the issue "QA trial of v<X>", which `scripts/qa-trial-next.sh` files for a release newer than every row of `docs/qa/trials.jsonl`. You trial the tool, not the app: build a small new app from scratch with the installed `tide-xcode`, as a careful first-time user, and find its friction, slowness and ugliness, with exact times.

## Before you start

- `tide-xcode --version` must print the issue's version. A newer one installed since: trial the newer, and name both in the log. An older one: the cut that filed it has not installed its formula yet; `factorium worker exclusive -- brew upgrade sunfmin/tap/tide-xcode`.
- Read `docs/qa/trials.jsonl` and the newest logs beside it (`docs/qa/v*.md`). Pick a subject, a platform mix (iPhone, iPad, Mac; two of them) and two locales that no row holds yet. One locale is non-Latin (ja, zh-Hans, ko, ar) or long (de, fr, es) every other trial.
- Collect the issues closed since the last trial's version (`factorium issue list tide-xcode --closed`) whose fix the user can see. Each is verified in this trial.
- Start the clock: `date +%s` is the log's start epoch.

## The trial, `40 min` of wall time

1. Create the app at `~/Developments/tide-trials/<app>` with `tide-xcode new` (read `tide-xcode new --help` first), never inside this repo. Local git only: commit at milestones, no remote, never push.
2. Read the manual as a newcomer would: `tide-xcode --help`, `help all`, `help project`, `help design`, `guidance --kind taste`, `doctor`. Follow its workflow: check, evidence, look at your captures, review request, review run, review check, until `review check` passes or the budget ends.
3. Before each heavy run, run the pre-flight, outside the queue: `<this repo>/scripts/qa-preflight.sh <app>` finds compile errors in seconds, building nothing, and prints `preflight: <platform> <pass|fail> in <n>s`. Queue only what passes. A compile error that check finds and it did not is a fault of the script: file it.
4. Every heavy command (check, evidence, `swift build`, anything that builds) runs in a script through `factorium worker exclusive -- <script>`; the script times each step with `date +%s`. Its queue wait is the wall time less the answer's `took_ms`. Evidence for iPhone or iPad needs signing: `rolesmith env apple-dev-signing -- tide-xcode evidence .`. Its script runs alone, in the host's one simulator slot: `factorium worker exclusive --resource host --resource ios-simulator -- <this repo>/scripts/on-simulator.sh <script>`.
5. The reviewer is `scripts/qa-reviewer.sh` of this repo: export `TIDE_XCODE_REVIEWER` as its absolute path and `QA_REVIEWER_LOG` as a directory of your own.
6. After each evidence run, Read your PNG captures and judge them before the reviewer does.
7. At the budget, stop wherever you are and write the log.

Never touch a simulator, a process or a project you did not start: `evidence` uses its kept simulators by itself. Never edit the tool's code in this trial: what it gets wrong is filed. An iOS host failure: record the exact error and its log path, check once whether the other platform's captures were kept, and try at most twice.

## Taste

Look at the final captures as a demanding platform designer: hierarchy, use of the width (iPad and Mac are not a stretched phone), native controls, type, colour, both appearances, every locale and the largest text size. Name what is good as well as what is wrong, each with its capture's path. Say which faults are the tool's (template, host, rules, reviewer) and which the app's own.

## The log, `docs/qa/v<X>.md`

- A header: the version, the app, platforms, locales, the start epoch, the app's path.
- A table `| # | Step | Command | Wall s | Result | Friction |`, one row per step: each pre-flight its own, with its seconds; a queued run's splits queue wait and run.
- "Fixes verified": each fix collected above, verified or not, with the evidence (a path, a number, a capture).
- "Taste": the judgement above.
- "Not verifiable": what this trial could not show, and why.
- "Timing": reading and writing, pre-flights, queue waits, heavy runs, reviewer, the end epoch and the total.
- "Friction, ranked": by what it costs in time or ugliness, most first.

Write no issue numbers in it: the repo keeps no pointer into the tracker. The issues are named in the comment on your issue (below).

## The record, `docs/qa/trials.jsonl`

Append one line, a JSON object: `version`, `app`, `platforms`, `locales`, `start` (epoch), `total_s`, `queue_s`, `runs_s` (heavy runs), `reviewer_s`, `captures` (the final evidence's), `review` (`pass`, `blocked` or `not reached`) and `moonlight` (the project's name). It is what makes trials comparable over versions, and what `scripts/qa-trial-next.sh` reads: a version with a row is trialed. Commit the log and the row together.

## The captures, Moonlight

Add the final captures to Moonlight, one project per platform, named `QA-<version>-<App>-<platform>` (such as `QA-0.1.17-SplitBill-iPad`). Before its first ingest run `moonlight unbind <project>`: a trial app is never a factorium checkout. Then, one call per variant, `moonlight ingest <project> --variant <variant> --shot <scenario>=<png> …` over `.build/tide/evidence/<platform>/`, whose files are `<scenario>/<variant>.png`. The owner marks them there.

## What you file

Each problem the trial or its captures show that the tool causes, ranked by its cost, is an issue of `tide-xcode`: `factorium worker file tide-xcode "<title>" --body-file <f> --independent`, after reading `factorium issue add --help`. Its body holds the evidence: paths, numbers, the capture, the command and what it printed, and the version. Answer `maybe_duplicate` as its help says: the same defect is `--same-as`, which adds your evidence to it. A fix collected above that does not hold is filed as a new issue naming what still fails.

Then comment on your issue (`factorium worker comment`): the issues filed and those it was the same as, each fix verified or not, the Moonlight projects, and the log's path.
