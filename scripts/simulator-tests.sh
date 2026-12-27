#!/bin/sh
# The iOS host's tests that lease simulators, which no gate runs (ADR 0002)
# and `swift test` skips. Each runs in a process of its own, as one may
# leave a stand-in for `xcrun` behind it. Cache the results until the runtime,
# app template, `help screens`, Xcode or simulator runtimes change.
set -eu
cd "$(dirname "$0")/.."
usage() {
    cat <<'USAGE'
usage: scripts/simulator-tests.sh [--plan] [<jobs>] [<test>...]
Run SimulatorTests by method, or all of them, leasing from simhangar.
Default concurrency is 4. Each result and its timing go to stderr.
Print a JSON task list with one task per failure. With --plan print the
same work as a Ringmaster plan, empty when every test passes.

scripts/simulator-tests.sh --plan | ringmaster plan --crew 'tide-xcode simulator fixes' --plan-file -
USAGE
}
plan=
for arg do
    shift
    case "$arg" in
    --help | -h) usage; exit 0 ;;
    --plan) plan=yes ;;
    -*) usage >&2; exit 2 ;;
    *) set -- "$@" "$arg" ;;
    esac
done
answer() {
    if [ -n "$plan" ]; then
        jq -j -f scripts/plan.jq "$1"
    else
        cat "$1"
    fi
}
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
        answer "$kept"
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
        steps: ["Read runtime/Tests/TideHostTests/SimulatorTests.swift first. Reproduce with scripts/simulator-tests.sh 1 \($test).", "Determine whether the host or the test is wrong, then fix it."],
        accept: "the test passes 5 runs of 5."}'
done | jq -cs '{by: "tide-xcode simulator tests", tasks: .}' >"$out/answer.json"
if [ -n "$kept" ]; then
    mkdir -p "$(dirname "$kept")"
    find "$(dirname "$kept")" -type f -mtime +30 -delete
    cp "$out/answer.json" "$kept.$$" && mv "$kept.$$" "$kept"
fi
answer "$out/answer.json"
