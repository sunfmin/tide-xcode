# 0043 · Kept simulators run trimmed, two of each device class

Accepted 2026-12-16. Felix asked for a cheaper simulator that only draws pictures, as runs waited up to 2250 s for the one pair; Claude chose how. It amends [ADR 0025](0025-simulator-captures.md). Superseded 2026-12-18 by [ADR 0074](0074-simulators-from-simhangar.md): simhangar keeps and trims the simulators now, of the same 204 services, and tide-xcode none.

## Decision

A kept simulator runs without the 204 services no capture needs, `Simulator.unused`. The run that holds one turns off those still on, with `launchctl disable`, and restarts it; one taken off the list comes back on the same way. So the list reaches each simulator at its next run and never under another run.

There are two of each class, `tide-xcode iPhone-2` the second, of the first's device type and runtime, so a capture is the same drawn in either. A run takes the first no other holds. On a factorium host they are a resource of their own, `tide-simulator`, of two slots.

## What stays on

| | without it |
|---|---|
| `nanoregistryd` | the boot stops in Data Migration |
| `InputUI` | SpringBoard restarts the keyboard 40 times a second |
| `diagnosticd` | each log line retries a lookup, 11000 in 30 s |
| `sleepd` | SpringBoard retries it without end |
| `geod`, `MapKit.SnapshotService` | an app's map picture fails |

Any other in doubt stays on too, as each is small. A wrong one can leave the pictures right while its clients retry, so compare the log's lines as well, and a map.

This record was wrong twice: `identityservicesd` and `callservicesd` do not stop the boot, and the five services of a paired watch stay off after a restart.

## Measured

iOS 27.2, 120 s after a restart; log is the lines of `log show --last 30s`. Stock was measured on another day.

| | processes | footprint | idle CPU | log |
|---|---|---|---|---|
| iPhone, stock | 212 | 10.5 GB | 1.0 % | |
| iPhone, 88 off | 95 | 3.2 GB | 0.9 % | 412 |
| iPhone, 204 off | 29 | 1.0 GB | 0.6 % | 82 |
| iPad, stock | 211 | 10.5 GB | 2.3 % | |
| iPad, 88 off | 88 | 3.0 GB | 0.8 % | 331 |
| iPad, 204 off | 32 | 1.1 GB | 1.2 % | 30 |

Footprints count shared memory more than once: the host gains about 1 GB a simulator over 88 off, roughly. A run is no faster; two at once take half the time of two in turn, as each is bound by its app's main thread, so by one core ([ADR 0052](0052-the-host-is-optimised.md)).

## The same pictures

Two projects, en with ur and en with th, 208 captures a run: runs with 88 and 204 off differ as two with 88 off do, by the glass ([ADR 0037](0037-one-level-is-one-version.md)), at most 14 levels of 255. A map picture (`MKMapSnapshotter`) is within 2. A live `Map` is waited for ([ADR 0058](0058-a-live-map-is-waited-for.md)).
