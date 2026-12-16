# 0052 · The hosts' own code is optimised

Accepted 2026-12-16. Claude, for Felix, who asked for cheaper captures. It amends [ADR 0019](0019-host-in-tide-xcode.md), which built the hosts in debug throughout.

## Decision

The host was built unoptimised, so that `measure` kept its meaning, and 72 % of the iOS host's main thread went to reading a capture's colors. The `TideHost` target is built with `-O` on both hosts, by `unsafeFlags`: SwiftPM allows them in a root package, as the runtime is wherever a host is built. The project's library, its screens and TideScene in it, stays in debug, as an edit's build must be quick.

## Measured

On one project, 16 scenarios, its own build warm, each before and after twice in turn; the cold build on a quiet host:

| | before | after |
|---|---|---|
| 128 captures, iPhone and iPad | 148, 145 s | 51, 49 s |
| 96 captures, Mac | 85, 84 s | 27, 30 s |
| cold build, macOS host | 6.9, 6.8 s | 11.2, 11.0 s |
| cold build, iOS host's app | 5.4, 5.2 s | 8.2, 7.9 s |

The elements of all 224 captures are the same. So are the Mac's pictures; the few of the iPhone and iPad that differ, by 2 levels of 255 or less, do so between two runs of one build too.

Sampled again, reading the elements took 18 % of the iOS host's main thread and 13 % of the Mac's, less than drawing the PNG, 26 and 35 %. So the loops stay as they are: an element's pixels are read once for each question asked of them.

## What `measure` times

`measure` keeps its budget, [ADR 0002](0002-scenes.md)'s targets, and stores no baseline, so none is reset. What it times changes: less of the host, so more of the project. That project's PNG export had a p95 of 676 ms, over its 500 ms, for the host's loops alone, and has 99 ms now. Times from before and after do not compare: a report's `host_build` tells them apart.

## Rejected

A release build of the runtime, which also drops the testability the host's own tests import it by.
