# 0043 · Kept simulators run trimmed, two of each device class

Accepted 2026-12-16. Felix asked for a cheaper simulator that only draws pictures, as runs waited up to 2250 s for the one pair; Claude chose how. It amends [ADR 0025](0025-simulator-captures.md).

## Decision

A kept simulator runs without the 88 services no capture needs, `Simulator.unused`. The run that holds one turns off those still on, with `launchctl disable`, and restarts it; one taken off the list comes back on the same way. So the list reaches each simulator at its next run and never under another run.

There are two of each class, `tide-xcode iPhone-2` the second, of the first's device type and runtime, so a capture is the same drawn in either. A run takes the first no other holds. On a factorium host they are a resource of their own, `tide-simulator`, of two slots; `ios-simulator` keeps its one for other repos' stock simulators, whose first boots together overload the host.

## What may be off

A service whose clients retry without end costs more than it saves. `sleepd` stays on, as SpringBoard retries it; `MapKit.SnapshotService` stays on, as it draws an app's map pictures. Five that sync a paired watch, `companionappd` among them, stay on, as an iPhone turns them on at each boot: listed, they would restart it at every run. The widgets' retries ended with `chronod`, which runs them. With 17 more off, `identityservicesd` and `callservicesd` among them, the boot never finished. `simctl boot --disabledJob` turned nothing off on iOS 27.2.

## Measured

On the Studio, iOS 27.2, 120 s after a restart. Boot is a restart, the runtime's files cached. The run is 208 captures, en, ar, ur and th, iPhone and iPad in one, its build warm. `MapKit.SnapshotService`, about 40 MB, was off too.

| | processes | footprint | idle CPU | boot | run |
|---|---|---|---|---|---|
| iPhone, stock | 212 | 10.5 GB | 1.0 % | 1.6 s | 219 s |
| iPhone, trimmed | 96 | 3.4 GB | 1.0 % | 1.6 s | 219 s |
| iPad, stock | 211 | 10.5 GB | 2.3 % | 3.2 s | |
| iPad, trimmed | 98 | 3.4 GB | 1.1 % | 1.9 s | |

Two runs, trimmed: 452 and 453 s in turn, 220 and 226 s at once, the host at load 28 to 38; 238 and 230 s at once in the kept ones. Each is bound by its app's main thread, so by one core ([ADR 0052](0052-the-host-is-optimised.md)). Two stock pairs were as fast, at 42 GB against 14.

## The same pictures

Of 208 captures, 187 were one digest in 5 stock and 3 trimmed runs. The rest differ between stock runs too, by the iPad's and the bars' glass ([ADR 0037](0037-one-level-is-one-version.md)). Side by side, ten iPad runs each of 104 captures, 55 stock and 61 trimmed were off the commonest rendering, 2 and 3 of them across a whole sidebar, none by more than 14 levels of 255.

The en, ar, ur and th keyboards were the same files, but once the iPad's Arabic one had two suggestions on stock and none trimmed. No capture draws a keyboard.

## Limits

A screen that shows a system service's own content, such as a map, was not compared: should one draw empty, its service comes off the list.
