# 0129 · The sketches are judged before any screen is built

Accepted 2026-12-23, Claude for Felix, after the first trial of [ADR 0126](0126-concepts-are-taken-before-any-is-preferred.md), Tisreo (0.1.201). It amends that ADR.

Its winner was a fresh call's idea, but the second half of the step decided nothing. The run that drew the last sketches drew 35 captures of B's built screens too, before the judges answered. The finish check ran beside the judges and answered last, naming A and C less finished; B won all its pairs, for reasons that lean partly on A's broken labels. The picked line, "Life-size sand: … ten marks drawn at true size", was built at no real size, and neither the plan nor the judges were told.

## Decision

Nothing but the sketches is drawn until the judges have answered. `tide-xcode evidence` refuses with `bad_project`, before any host runs, to draw another scenario while the app's sources declare a `sketch-<letter>` one. What every concept needs (the model, the sample, the strings, the plan's Brief) may be written meanwhile.

The finish check answers before any judge starts. A sketch it names is drawn on and checked once more; one it still names is judged with the judges told to leave the finish out. `tide-xcode check` refuses an app's own plan with no `Finish:` line before its `Judged by:`, or one that names a letter while `Judged by:` does not say the finish was left out.

Each concept names `Picked:`, the line and the picking call's reason as the calls gave them, and `Dropped:`, what of that line it leaves out and why, or `nothing`. `tide-xcode check` refuses an app's own concept that lacks either, and the judges are given both.

A trial's row holds `concept_times`, the epochs of the finish check's answer, the judges' and the first built capture, so whether the order held is counted.

## Limits

One trial. The lines are the author's word: no file shows that `Picked:` is the call's own or that `Finish:` came first in time. A plan judged before this rule says so on the lines it lacks.

An author can still delete the sketches and draw a built screen before judging, but then has nothing to draw on when the finish check names one.

## Rejected

`check` alone, reading the plan: it runs after the screens are built, too late to stop them.

Refusing while the plan has no `Judged by:`: Tisreo's plan was drafted outside the project, so its own still read as the starter's.
