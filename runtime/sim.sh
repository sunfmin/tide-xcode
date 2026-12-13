#!/bin/sh
# truefit's simulation of the iOS host's app lifecycle (truefit.toml
# `[sim]`, `truefit sim --help`): builds tide-host-sim in the debug
# configuration, where it may import TideHost's internals, then runs the seed
# truefit appends.
set -eu
cd "$(dirname "$0")"
swift build -q --product tide-host-sim >&2
exec "$(swift build --show-bin-path)/tide-host-sim" "$@"
