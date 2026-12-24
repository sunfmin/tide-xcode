#!/bin/sh
# The iOS host's tests that lease simulators, which no gate runs (ADR 0002)
# and `swift test` skips: run in factorium's [idle] tasks line, so that a red
# one is seen. Each test of SimulatorTests runs in a process of its own, as
# one may leave a stand-in for `xcrun` behind it, <jobs> at once.
#
# usage: scripts/simulator-tests.sh [<jobs>] [<test>...]
#   <jobs>   how many run at once (default 4), each leasing its simulators
#            from simhangar, which holds more back
#   <test>   the tests to run, by method (default every one)
# Prints the red ones as the tasks line reads them, `{"by": "tide-xcode
# simulator tests", "tasks": [...]}`, a task per test, and on stderr each
# test's result and seconds. Exits 1, printing nothing on stdout, where the
# tests do not build or none is found.
#
# The answer of every test is kept, and printed again without a run while
# the runtime, the app template, `help screens` (whose code some of them
# build), Xcode and the simulator runtimes are the same: idle comes round
# every few hours whether or not they changed.
set -eu
cd "$(dirname "$0")/.."
jobs=${1:-4}
[ $# -eq 0 ] || shift
kept=
if [ $# -eq 0 ]; then
    name=$({
        git rev-parse HEAD:runtime HEAD:templates/app HEAD:cmd/main/screens.mbt HEAD:scripts/simulator-tests.sh
        xcodebuild -version
        xcrun simctl list runtimes
    } | shasum -a 256 | cut -d' ' -f1)
    kept=${XDG_CACHE_HOME:-${HOME:?}/.cache}/tide-xcode-simulator-tests/$name.json
    if [ -f "$kept" ]; then
        echo "simulator-tests: nothing they test has changed since they ran" >&2
        cat "$kept"
        exit 0
    fi
    # shellcheck disable=SC2046
    set -- $(sh runtime/test-names.sh | sed -n 's|^SimulatorTests/||p')
fi
[ $# -gt 0 ] || { echo "simulator-tests: runtime/test-names.sh names no test of SimulatorTests" >&2; exit 1; }
out=$(mktemp -d)
trap 'rm -rf "$out"' EXIT
swift build --package-path runtime --build-tests >"$out/build.log" 2>&1 || { tail -n 20 "$out/build.log" >&2; exit 1; }
bundle=$(swift build --package-path runtime --show-bin-path)/TideHostTests.xctest
export out bundle
start=$(date +%s)
# A test's own exit code is its result, read below: xargs goes on past a red.
# shellcheck disable=SC2016
printf '%s\n' "$@" | xargs -P "$jobs" -I{} sh -c '
    start=$(date +%s)
    if TIDE_SIMULATOR_TESTS=1 xcrun xctest -XCTest "TideHostTests.SimulatorTests/$1" "$bundle" >"$out/$1.log" 2>&1 &&
        grep -q "Executed 1 test, with 0 failures" "$out/$1.log"; then said=green; else said=red; mv "$out/$1.log" "$out/$1.red"; fi
    echo "simulator-tests: $said in $(($(date +%s) - start)) s: $1" >&2
' sh {}
echo "simulator-tests: $# tests in $(($(date +%s) - start)) s, $jobs at once" >&2
for red in "$out"/*.red; do
    [ -f "$red" ] || continue
    test=$(basename "$red" .red)
    # The first failure, its elements cut short; a test ended by a signal
    # says its last line.
    why=$({ grep -m1 'error: ' "$red" || tail -n 1 "$red"; } | cut -c1-600)
    jq -n --arg test "$test" --arg why "$why" '{
        kind: "simulator-test", files: ["runtime/Tests/TideHostTests/SimulatorTests.swift"],
        summary: "SimulatorTests/\($test) is red in a leased simulator: \($why)",
        steps: ["Run it: scripts/simulator-tests.sh 1 \($test)", "Say whether the host or the test is wrong, and fix that one"],
        accept: "It passes 5 runs of 5"}'
done | jq -cs '{by: "tide-xcode simulator tests", tasks: .}' >"$out/answer.json"
if [ -n "$kept" ]; then
    mkdir -p "$(dirname "$kept")"
    find "$(dirname "$kept")" -type f -mtime +30 -delete
    cp "$out/answer.json" "$kept.$$" && mv "$kept.$$" "$kept"
fi
cat "$out/answer.json"
