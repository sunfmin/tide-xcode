# tide-xcode

Agents use tide-xcode to generate, upgrade and release SwiftUI apps, check their design system, record independent UI reviews and serve prototype sessions to WebDriver clients. [Design decisions](docs/adr/0001-lifecycle.md).

## Use

Run `tide-xcode doctor` on a new host, then `tide-xcode new`. See `tide-xcode --help` and `tide-xcode <command> --help` or the [agent skill](skills/tide-xcode/SKILL.md).

## Develop

One director uses `ringmaster` in one directory on one branch, runs `./gate.sh` once on macOS and pushes the default branch on green. See `tide-cli help all` for the toolchain.

Only when the owner asks for a release, run `sendoff plan tide-xcode`. Review the commits, versions, order and any refusals, then run `sendoff run <plan id>`.

Run `tide-xcode clean` on every app under `~/Developments/tide-trials` ([QA trial](docs/qa/trial.md)). See also [benchmarks](bench/README.md) and `scripts/simulator-tests.sh --help`.

- [Vocabulary](GLOSSARY.md)
- [Scenes, native rendering and performance](docs/adr/0002-scenes.md)
- [Apple design guidance and review](docs/adr/0003-design.md)
- [Remote interaction and replay](docs/adr/0004-remote.md)
- [Approval and integration](docs/adr/0005-approval.md)
- [End-to-end acceptance](docs/adr/0006-reference-app.md)
- [The native host](docs/adr/0007-native-host.md)
- [The recorded independent review](docs/adr/0008-review-workflow.md)
- [The generated project](docs/adr/0009-generated-project.md)
- [Delivery](docs/adr/0010-delivery.md)
- [The WebDriver endpoint](docs/adr/0011-webdriver-endpoint.md)
- [Replay and the budget on the generated app](docs/adr/0012-replay-and-budget.md)
- [Capability modules](docs/adr/0013-capability-modules.md)
- [The integration boundary](docs/adr/0014-integration-boundary.md)
- [Recordable starter flows](docs/adr/0015-recordable-starter.md)
- [The target platform picks the host](docs/adr/0016-target-host.md)
- [Taste judged in pairs](docs/adr/0020-pairwise-taste.md)

## Native host

The [Swift runtime](runtime/Package.swift) runs a prototype's production screens on macOS without a simulator, in its Mac variants alone. Its reference prototype is [Tasks](runtime/Examples/Tasks/Package.swift). Run `swift run --package-path runtime tide-host` for its commands. `measure` times the budget of ADR 0002 on this host. `replay` prints each scenario's semantics.

A generated project carries TideScene alone: `tide-xcode` embeds the runtime ([`hostbuild/runtime.mbt`](hostbuild/runtime.mbt)) and builds the host from it in the user's cache, and `tide-xcode host <dir> <verb>`, `measure` and `upgrade --replay` run it. Every build writes it from `runtime/Package.swift` and `runtime/Sources`; it is not committed. `captures` writes every scenario, with a manifest, in every Mac variant the design system requires. `serve` takes session commands on stdin.

## App template

[`templates/app`](templates/app/Package.swift) is the package `new` writes. Every build writes it into `project/template.mbt`, which is not committed.

## WebDriver endpoint

`tide-xcode webdriver --package <dir> --product <name>` serves the prototype's sessions over the [Moonlight profile](https://github.com/sunfmin/moonlight-protocol) on 127.0.0.1, with no desktop driver and no Appium. WebdriverIO connects to the URL it prints. Its [acceptance suite](acceptance/acceptance.mjs) runs the shared conformance suite and the Tasks views through the pinned client: `npm ci --prefix acceptance --ignore-scripts`, then `node acceptance/acceptance.mjs --help`. `moon test` runs it.

An endpoint serves one platform's host: `--platform ios` serves iPhone and iPad variants on the iOS host, signed for development; the default, `macos`, serves Mac variants. `tide-xcode live <dir>` serves a whole project, an endpoint for each host its platforms need, and a running Moonlight finds them ([decision](docs/adr/0032-live.md)). `tide-xcode service install` keeps every project served so up, across boots and upgrades ([decision](docs/adr/0054-kept-live.md)). An endpoint runs its host only while a session needs it ([decision](docs/adr/0033-host-on-use.md)).
