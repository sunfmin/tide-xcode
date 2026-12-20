# 0074 · Captures lease their simulators from simhangar

Accepted 2026-12-18, Claude for Felix, who asked that tide-xcode lease its simulators from the host's one pool and keep none. It supersedes [ADR 0043](0043-trimmed-simulators.md) and amends [ADR 0025](0025-simulator-captures.md): tide-xcode keeps no simulators of its own.

## Decision

The iOS host's captures draw in simulators leased from simhangar, the host's one pool of trimmed simulators (`simhangar --help`). A lease names the device type and runtime `Simulator.newest` picks, the newest iOS runtime's first device type of the class, so every lease of a class draws the same. simhangar makes, boots, trims, resets and shuts down each; tide-xcode runs no `simctl create`, `boot`, `shutdown` or `launchctl`.

The host releases its simulator as it closes, with `--keep-app dev.tidexcode.host`, so the next lease finds the iOS host's app installed; a host that does not start releases it at once. One that ends without a release is freed by simhangar.

A run holds one lease at a time. Two holding one each and waiting for a second could wait for each other in a pool of two, so `captures` draws one device class after another, every scenario in each, and a command of another class ends the host running, its sessions with it. `evidence` starts a run for each display ([ADR 0109](0109-evidence-draws-its-displays-at-once.md)).

On a factorium host the pool is the resource `simhangar`, of as many slots as its limit (`simhangar doctor`).

## Measured

2026-12-18, `tide-xcode evidence` of a new iOS and iPadOS project, 208 captures, through the heavy queue. Before, in the kept simulators: 124 s and 114 s. After, leased: 190 s with the pool's simulators made and booted, then 128 s warm (lease 9.3 s, draw 107 s, against boot 3.4 s and draw 101 s before).

Pictures, the largest channel difference of 255. Two runs before: iPhone and outer Duo 0, iPad 2, inner Duo up to 255 in 30 of 52, as its unfolding is. Leased on iOS 27.2, the kept simulators' runtime, against them: iPhone and outer Duo 0, iPad 3, inner Duo alike. Leased on 27.3, the newest, the empty and failed states differ: 27.3 lays out `ContentUnavailableView` otherwise.
