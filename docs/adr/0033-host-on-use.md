# 0033 · An endpoint's host runs only while a session needs it

Accepted 2026-12-15. Seven iOS endpoints, one per trial app, each held one of the iOS host's eight identifiers and its app's memory for hours, while the owner looked at one app at a time. A worker whose tests needed two identifiers had to have a person stop an endpoint. It amends [ADR 0011](0011-webdriver-endpoint.md) and [ADR 0032](0032-live.md).

Claude, for Felix: tide-xcode starts an endpoint's host on use. Moonlight starting hosts when an app is opened was not chosen, because it would then own builds and signing.

## Decision

An endpoint builds what its host runs, listens and registers, and runs no host. The first New Session starts `tide-host`; another that comes meanwhile waits for the same one. Once no session is left, deleted or ended by `--idle`, the host runs on for a short grace, so that a page loaded again finds it, then ends and gives its identifier back. The endpoint stays registered, and the next New Session starts a host again. `--idle 0` keeps a session until it is deleted; it keeps no host without one. The macOS host is treated alike.

A New Session whose host does not start is refused `session not created` with what the host said, which names who holds each identifier when none is free ([ADR 0022](0022-ios-host-lifecycle.md)). A host that ended by itself is replaced at the next New Session; its sessions' commands answer an error. A client this endpoint could never serve, by its profile or its target, is refused before a host starts.

## Known before it runs

`tide-host build` builds what `serve` runs, launches no app and claims no identifier, so an endpoint starts while every identifier is held, or the Mac is locked. Missing signing credentials and a prototype that does not build still stop it at once.

It also names the runtime Status and the registration list: on the iOS host, the iOS version this macOS runs iOS apps as. A test holds it to what the app measures at launch, and a session is bound to what its host measured.

Only the iOS app can say which prototype its library holds. The line an iOS endpoint prints therefore has no `prototypes`, and for a package that is no project its registration names no `app`.

## Limits

The first New Session waits for signing and launch, longer when sources changed since the last build. A client that gives up meanwhile leaves a session, which holds the host until `--idle` ends it.
