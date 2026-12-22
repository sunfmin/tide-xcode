#!/bin/sh
# The gate's measurement of the tests, handed to idle work, so that idle
# does not run again the tests the landing of the same tree has run.
#
#   measured.sh keep    after a green gate: keeps slimfit's timed.json, the
#                       tests' last run at a gate's priority
#   measured.sh take    before `slimfit next`: puts back the one kept of this
#                       tree, if any
#
# Which contents a timed.json is of, slimfit reads in it: one of any other
# tree it passes over, and measures (`slimfit next --help`). What slimfit
# does not see is in the name it is kept under: the versions of slimfit, of
# MoonBit and of Xcode. Neither ever fails its caller: with none kept, the
# tests run.
# Sourced first: scripts/moon-path, whose TIDE_CLI_MOONC the name holds.
set -u
cd "$(dirname "$0")/.." || exit 0
kept=${XDG_CACHE_HOME:-${HOME:?}/.cache}/tide-xcode-measured
timed=.slimfit/out/timed.json
name=$({
    git rev-parse 'HEAD^{tree}' && slimfit --version && xcodebuild -version && echo "${TIDE_CLI_MOONC:?}"
} | shasum -a 256 | cut -d' ' -f1)
case ${1:-} in
keep)
    # Renamed into place whole: a take beside it never reads half of one.
    # Two days outlast idle's `every` and the day a busy host adds to it.
    if mkdir -p "$kept" && cp "$timed" "$kept/$name.$$" && mv "$kept/$name.$$" "$kept/$name.json"; then
        find "$kept" -type f -mtime +2 -delete
        echo "measured: kept $name" >&2
    else
        echo "measured: nothing kept" >&2
    fi
    ;;
take)
    if [ -f "$kept/$name.json" ] && mkdir -p .slimfit/out && cp "$kept/$name.json" "$timed"; then
        echo "measured: took $name" >&2
    else
        echo "measured: none kept of this tree, the tests run" >&2
    fi
    ;;
*)
    echo "measured: keep or take" >&2
    exit 2
    ;;
esac
exit 0
