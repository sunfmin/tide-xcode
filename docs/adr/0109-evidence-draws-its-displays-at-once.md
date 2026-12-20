# 0109 · Evidence draws its displays at once

Accepted 2026-12-21, Claude for Felix, who asked that iPhone with iPhone Duo be supported in trials. In the QA trial of 0.1.166 (app Aod, iPhone and iPad) nearly all of each full evidence went to drawing the iOS displays one after another.

It amends [ADR 0074](0074-simulators-from-simhangar.md) and [ADR 0070](0070-iphone-duo.md).

## Decision

`evidence` runs a host for each display it draws, all at once: the iPhone, iPhone Duo's outer and inner displays, the iPad and the Mac. Each run draws its display's variants alone, into `<host>/<display>/` of the evidence, and says where it is under the display's name. A scenario several runs of a host lost is named once.

A run of the host still holds one lease at a time. It waits for it holding nothing another run needs, so runs at once cannot wait for each other: in a pool with fewer simulators free than displays, those that have one draw and give it back, and the rest follow.

The runs build the project's screens in one scratch path, one at a time, each holding its lock until its app is bundled.

tide-xcode sets no limit of its own on the runs: simhangar's pool is the bound.

A host that fails on one display fails as before, with all its platforms: a platform drawn on some of its displays is no evidence of it. Its manifest, `<host>/manifest.json`, is written once every display of it is drawn.

## Evidence

Aod's full evidence, 416 captures, on a Mac of 18 cores and 64 GB, 2026-12-21, through the heavy queue: 265 s before; 106 s with the host built anew, then 71 s. The longest display, the iPad, drew for 62 s of the 71. The simulators' processes, their resident sizes summed every 2 s, peaked at 12.8 GB before, as simhangar keeps the three booted between leases, and at 18.8 GB with four. The machine's free memory never fell under 74%.

## Rejected

- One run of the host holding several leases: two such runs could each hold what the other waits for.
- iPhone Duo's two displays in one run: it folds and unfolds between them, and was the longest by far.
