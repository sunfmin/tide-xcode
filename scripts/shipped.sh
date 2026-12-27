#!/bin/sh
# What of a change ships: prints each path between two commits that may reach
# a user of the installed tide-xcode (its program, help, rules, templates and
# runtime), one a line; nothing when none does. The one list of what does not
# ship is below; a path it does not name ships, so an unknown one counts.
#
# usage: scripts/shipped.sh <from> <to>
# A commit git cannot read exits 128, in git's words.
set -eu
cd "$(dirname "$0")/.."
from=${1:?usage: shipped.sh <from> <to>}
to=${2:?usage: shipped.sh <from> <to>}
# Left out, for `moon build cmd/main` reads none of it (qa/next_wbtest.mbt
# holds the list to the build) and packaging/release.sh packs none:
set --
# moon's tests and interface files, in any package
set -- "$@" '**/*_test.mbt' '**/*_wbtest.mbt' '**/pkg.generated.mbti'
# documents, the fits' records and settings, the gate
set -- "$@" 'docs/**' GLOSSARY.md '.docfit/**' '.slimfit/**' '.truefit/**' \
    docfit.toml slimfit.toml truefit.toml tide-cli.toml factorium.toml gate.sh .gitignore
# what tests, models and measures the tool
set -- "$@" 'acceptance/**' 'fixtures/**' 'models/**' 'qa/**' 'cmd/benchmark/**' \
    'bench/calibration/**' 'bench/habit-streaks/**' 'bench/pantry/**' 'bench/plant-care/**' \
    bench/README.md bench/pixels.swift bench/reviewer.sh
# the runtime beside what hostbuild/moon.pkg embeds, Package.swift and Sources
set -- "$@" 'runtime/Tests/**' 'runtime/Examples/**' runtime/sim.sh runtime/test-names.sh \
    runtime/default.profraw
# the scripts no build runs
for script in calibration-set.py measured.sh plan.jq procs-left.sh qa-clock.sh qa-copied.sh \
    qa-preflight.sh qa-trial-next.sh reviewer-held.sh scratch-left.sh shipped.sh \
    simulator-tests.sh spacing-marks.py test-names.sh; do
    set -- "$@" "scripts/$script"
done
for path; do
    set -- "$@" ":(exclude,glob)$path"
    shift
done
git diff --name-only --no-renames "$from" "$to" -- . "$@"
