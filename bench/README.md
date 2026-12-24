# The benchmark

Three apps held still, so that only tide-xcode varies from one version to the next. Each one is a project `tide-xcode new` made, copied in at a fixed commit of its trial and shrunk to the scenarios that keep it cheap; nothing under an app's `app/` is edited after.

- `pantry`: macOS, en and de; its trial at a477eee.
- `plant-care`: iPhone and iPad, en and ja; a sheet, a Stepper in a Form; its trial at e364c67.
- `habit-streaks`: iPhone and macOS, en and es; a sheet, a Stepper in a Form; its trial at 111977d.

Beside each app, its explanations file (`bench/pantry/explanations.json`) explains its warnings for `review check`, and its findings file (`bench/pantry/findings.json`) judges each finding a version reported, `{"key", "true", "why"}`: one not judged true is a false positive. `bench/reviewer.sh` is the reviewer `review run` starts: it finds nothing, so a run costs no model and times tide-xcode alone.

## Run

`moon run --target native --release cmd/benchmark -- run` measures each app with the release build at `_build/native/release/build/cmd/main/main.exe` (`moon build --target native --release`): the host built, then `upgrade`, `check`, `evidence`, `review request`, `review run` and `review check` of a fresh copy, each timed.

Each step runs whatever the one before answered, so a newer tide-xcode measures an app an older one made. `upgrade` answers `conflict` on every app: its trial edited the sources `new` wrote, and nothing under `app/` is edited after, so they stay, the tool's text beside them as .tide-new, while the files tide-xcode alone writes are brought forward. Such a file names only what an older design system declares, or a token the tool supplies in its absence (`accent.fill`, the `caption` font).

`check` may refuse what a newer tide-xcode asks of an app (the plan's `## Concepts`, `## Core tasks`, `## Starting points` and `## Assumptions`, catalog keys naming one string symbol): the evidence is still drawn and reviewed, the refusal kept in `<record>/work/<app>/out/check.json`.

An app with a step slower than the version before is measured once more, each step's faster time kept. Each app's row is appended to the record, `~/.local/state/tide-xcode/bench/record.json`, with each capture's pixels against the last version's captures, kept beside it. A version already measured at its commit is not measured again.

`moon run --target native --release cmd/benchmark -- next` prints, as factorium's idle tasks line reads them, the regressions of each app's latest row against the one before: a step slower past the threshold `bench/bench.mbt` sets, fewer captures, a new uncovered variant, failed platform or crash, a new false positive, a review that no longer passes. A changed capture is no task: the row's `pixels` lists it. factorium runs both at idle, in the tasks line, which a busy host runs alone (`factorium.toml`, `[idle]`).

`--record <dir>` keeps a trial run's record apart from the real one.

## Calibrate the taste judge

The taste judge (ADR 0020) is measured on pairs whose better capture is known, before and after any change to it: its comparison's instructions, what a comparison shows, how two orders settle, or the reviewer. `bench/calibration/known.json` holds the pairs; `uv run scripts/calibration-set.py` writes it from the trials this host keeps and WiserUI-Bench, and its own help says what each pair is.

`moon run --target native cmd/benchmark -- calibrate` asks the reviewer in use (`tide-xcode doctor` names it) each pair in both orders, as `review run` does, and prints how often its orders preferred the same capture and how often it settled right, of all pairs and of each source; each run's summary is appended to the record's `calibration.jsonl`. A change to the judge lands with both runs' numbers in ADR 0020.

## Label a new finding

A false positive task names a finding a version newly reports. Judge it on its capture and add it to the app's findings file with its why: true, and explain it in the app's explanations file if it is a warning; false, it is the tool's bug to fix.
