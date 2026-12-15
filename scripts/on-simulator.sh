#!/bin/sh
# Runs a command that draws in the kept simulators (GLOSSARY.md): `tide-xcode
# evidence` of an iPhone or iPad app, the runtime's IOSHostTests signed for
# development, its SimulatorTests with TIDE_SIMULATOR_TESTS=1. The tool leaves
# the simulators it boots booted (docs/adr/0025-simulator-captures.md); on a
# host others share, this shuts down, as the command ends, green, red or by a
# signal, each kept simulator that was not booted before it. It exits with the
# command's exit code.
#
# On a factorium host, the run holds the host's one simulator slot too:
#   factorium worker exclusive --resource host --resource ios-simulator -- \
#       <this repo>/scripts/on-simulator.sh <command>...
# gate.sh needs neither: no test it runs boots a simulator.
#
#   XCRUN  the xcrun it asks (default the one on PATH)
set -eu
[ $# -gt 0 ] || {
    echo "usage: on-simulator.sh <command>..." >&2
    exit 2
}
xcrun=${XCRUN:-xcrun}
source=$(dirname "$0")/../runtime/Sources/TideHost/Simulator.swift
name=$(sed -n 's/.*func name(_ family: String) -> String { "\(.*\)\\(family)" }.*/\1/p' "$source")
[ -n "$name" ] || {
    echo "on-simulator: no kept simulator's name in $source" >&2
    exit 1
}
# The udid of each kept simulator booted now.
booted() {
    "$xcrun" simctl list devices | sed -n "s/^ *$name[^ ]* (\([0-9A-F-]*\)) (Booted).*/\1/p"
}
before=$(booted)
finish() {
    code=$?
    trap - EXIT
    trap '' TERM INT HUP
    for udid in $(booted); do
        case "$before" in
        *"$udid"*) ;;
        *)
            echo "on-simulator: shutting down $udid" >&2
            "$xcrun" simctl shutdown "$udid" || code=1
            ;;
        esac
    done
    exit "$code"
}
trap finish EXIT
trap 'exit 143' TERM
trap 'exit 130' INT
trap 'exit 129' HUP
"$@"
