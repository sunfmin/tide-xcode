# 0019 · The hosts live in tide-xcode, the project carries TideScene

Accepted 2026-12-13. Claude, for Felix, by an arena of two designs that converged. It amends [ADR 0009](0009-generated-project.md) and, once built, [ADR 0012](0012-replay-and-budget.md)'s "The project carries its host".

## Where

The host's source stays in the tide-xcode binary, which `scripts/templates.sh` already embeds. The first command that needs it writes it to `~/Library/Caches/tide-xcode/runtime/<digest>/` and builds it there, in the debug configuration `swift run` uses now, so `measure` keeps its meaning. The iOS host's app is built from that directory; it cannot be prebuilt, as it is signed per team and Mac ([ADR 0017](0017-ios-host.md)).

## Why

Host and library share no Swift type ([ADR 0007](0007-native-host.md)). 25 commits touch TideHost, 7 TideScene (`git log --oneline -- runtime/Sources/<dir> | wc -l`). Carried, a host fix reached a project only by `upgrade` and staled its captures, as the revision hashes every `Sources/**.swift`. The CLI met an older host it guessed at from a missing field, and `upgrade --replay` swapped hosts between its replays.

Rejected: a prebuilt host in the formula, a second mechanism beside iOS's source build, reopened if the first build is slow; a pinned Swift package, which resolves over the network and lags the CLI.

## Versions

The host is the CLI's own build: no version. The library is checked by `Catalog.abi` at load, widened to a range; outside it, a typed fault the CLI names `outdated_runtime` (fix: `upgrade`) or `outdated_tool` (fix: upgrade tide-xcode). Boundary fixtures turn the gate red on a change without a new `abi`. The ledger refuses no host run. Each record a host writes names its `host_build`, tide-xcode's version and the runtime's digest; the revision covers the app and TideScene alone.

## Moving

An existing project runs on the installed host before any `upgrade`; its next `upgrade` retires the unedited host files and names an edited one, and `--rollback` restores them. The move changes no drawing code, so captures taken again keep their digests and verdicts ([ADR 0005](0005-approval.md)).
