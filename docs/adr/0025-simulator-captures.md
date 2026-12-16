# 0025 · iPhone and iPad captures draw in kept simulators

Accepted 2026-12-14. Felix, 05:30 JST: what captures need of a simulator is only that the app runs and is screenshotted, and they must work while the Mac's session is locked, where the iOS host's app on the Mac was thought to get no scene (it does: [ADR 0022](0022-ios-host-lifecycle.md)). Claude built it for him. It amends [ADR 0017](0017-ios-host.md)'s "a simulator never counts" and [ADR 0002](0002-scenes.md)'s "no simulator", for captures alone. Amended 2026-12-16 by [ADR 0043](0043-trimmed-simulators.md): there are two of each, with the services no capture needs off.

## Decision

`captures`, which `evidence` runs, draws iPhone and iPad variants in the kept simulators, `tide-xcode iPhone` and `tide-xcode iPad`: made once on the newest iOS runtime installed, booted on first use, never shut down. Each iPhone variant draws in the iPhone's and each iPad variant in the iPad's, so screen, safe area and idiom are the device's, and text grows with the text size.

A capture drawn in a simulator of its own family counts for its screens; one of another family does not. `inspect` names the simulator that drew each. How a Moonlight client takes a simulator's runtime stays [moonlight-protocol](https://github.com/sunfmin/moonlight-protocol/blob/main/docs/adr/0006-target-and-runtime.md)'s to decide.

## How it runs

The library and the app are built for the simulator, unsigned, and installed again only when what they were built from changed. The app opens two named pipes the Mac makes, as `simctl launch` passes no input, and ends when its input ends. The same Canvas and Session code draws, with trait overrides per variant. A run holds a simulator while its app runs there; another takes the second, or waits.

`--runtime mac` runs the app on the Mac instead. `serve`, `screenshots`, `replay` and `measure` stay on the Mac unless given `--runtime simulator`. `Command.run` still refuses simulator commands; `Command.simulate` alone drives one.

## Measured

On the Studio, 2026-12-14, `tide-xcode evidence` on todo-tide (iOS, iPadOS, macOS: 240 captures, none uncovered), unlocked, through the heavy queue: cold 255 s (simulators shut down, everything built anew; iOS step 173.6 s), warm 161 s twice (iOS step 125 s for 192 captures, 0.65 s each). Booting a kept simulator: 17 s.

Locked throughout, 2026-12-16, three runs each wrote all 280 captures (14 scenarios by then), 224 of them iPhone and iPad, the largest text visibly larger. First run 401 s; warm 283 and 279 s (iOS step 197 and 191 s), on a busy host: load 26 to 45 on 18 cores, then 22 to 50 with the CPU 86 % busy. Load, captures and tool all differ from the unlocked runs, so this does not show what the lock costs.

The Mac path drew nothing then, unlocked too: proving 375521c failed after 140 s with no scene, as QA found at 07:40 JST on two projects. So no Mac time compares.

## Limits

No status bar, home indicator or Dynamic Island is drawn; the GPU is the Mac's; there is no touch or sensor. Each capture lists these.
