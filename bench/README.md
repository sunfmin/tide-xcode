# The benchmark

Three apps held still, so that only tide-xcode varies from one version to the next. Each one is a project `tide-xcode new` made, copied in at a fixed commit of its trial and shrunk to the scenarios that keep it cheap; nothing in `<app>/app/` is edited after.

- `pantry`: macOS, en and de; its trial at a477eee.
- `plant-care`: iPhone and iPad, en and ja; a sheet, a Stepper in a Form; its trial at e364c67.
- `habit-streaks`: iPhone and macOS, en and es; a sheet, a Stepper in a Form; its trial at 111977d.

Beside each app, `explanations.json` explains its warnings for `review check`, and `findings.json` judges each finding a version reported, `{"key", "true", "why"}`: one not judged true is a false positive. `reviewer.sh` is the reviewer `review run` starts: it finds nothing, so a run costs no model and times tide-xcode alone.

## Run

`moon run --target native --release cmd/benchmark -- run` measures each app with the release build at `_build/native/release/build/cmd/main/main.exe` (`moon build --target native --release`): the host built, then `upgrade`, `check`, `evidence`, `review request`, `review run` and `review check` of a fresh copy, each timed; an app with a step slower than the version before is measured once more, each step's faster time kept. It appends one row per app and version to the record, `~/.local/state/tide-xcode/bench/record.json`, and keeps the last version's captures beside it to measure each capture's pixels against. A version already measured at its commit is not measured again.

`moon run --target native --release cmd/benchmark -- next` prints, as factorium's idle tasks line reads them, the regressions of each app's latest row against the one before: a step over 20 % and 2 s slower, fewer captures, a new uncovered variant, failed platform or crash, a new false positive, a review that no longer passes. A changed capture is no task: the row's `pixels` lists it. factorium runs both at idle (`factorium.toml`, `[idle]`).

`--record <dir>` keeps a trial run's record apart from the real one.

## Label a new finding

A false positive task names a finding a version newly reports. Judge it on its capture and add it to the app's `findings.json` with its why: true, and explain it in `explanations.json` if it is a warning; false, it is the tool's bug to fix.
