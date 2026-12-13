# 0007 · A native host loads the prototype as a library

Accepted 2026-12-13. Codex for Felix, recorded on the first native scene runtime: “Prove the native scene runtime independently of protocol delivery”, choosing the local host first “because edit latency and view reuse can be measured independently”.

## Boundary

The [runtime package](../../runtime/Package.swift) holds TideScene, the macOS host and the iOS host ([ADR 0017](0017-ios-host.md)). A prototype declares its state, actions, fixtures, scenarios and views once through `TideScene.Prototype`. Its package builds a dynamic library that exports four C functions. JSON and the rendered `NSView` are all that cross them. The host never shares a Swift type with the library, so it loads each rebuild beside the last without restarting.

The iOS host draws into a `UIViewController` instead, and relaunches its app on each rebuild. A loaded image stays in memory until the host exits.

The library's catalog names the module ABI it speaks, `Catalog.abi`. A host reads the range `Catalog.readable` and answers a library outside it with a typed fault, `{"fault": "module_abi", "library", "host": [lo, hi]}`, which tide-xcode refuses as `outdated_runtime` or `outdated_tool` (ADR 0019). Golden fixtures of the boundary, one directory per ABI under `fixtures/module/`, turn the gate red on a change to a boundary type without a new ABI, and the host's tests read every ABI in its range from them.

Amended 2026-12-13. Between the host and the CLI, [Wire.swift](../../runtime/Sources/TideHost/Wire.swift) declares the commands and replies, and the host's files the records it writes. MoonBit reads them only through the `hostwire` package.

Fixtures bind the two sides, not a generator: a Swift test encodes a sample of each command and output into `fixtures/wire/`, and hostwire decodes each and writes it back unchanged. A field one side lacks turns the gate red.

## State

A session holds its run as JSON: the state and its world, a clock, identifiers, fixtures and pending work. A reload keeps the run when the new state type still decodes it. Otherwise the session restarts its scenario and the reload names the reason. A version number written by hand plays no part. Focus and scroll belong to the session's presentation, not the model.

## Sessions and capture

Each session owns its run, presentation, variant and offscreen window. Closing one leaves the others unchanged. The host captures only its own windows and synthesizes no input events. It listens on no socket: clients use the stdio interface of `tide-host serve`. Every program it starts goes through one function, which refuses simulator commands. Each capture records its platform, its host and what the macOS host draws differently.

## Mac variants only

Amended 2026-12-13 by [ADR 0016](0016-target-host.md). This host draws macOS alone: every session, render, capture and screenshot refuses an iPhone or iPad variant with the remedy. Its catalog answers its Mac variants and names the rest `uncovered`.
