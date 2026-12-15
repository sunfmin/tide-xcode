# 0027 · A session names the app it shows

Accepted 2026-12-15. The owner opened 现场 in Moonlight on the seven trial apps' endpoints, and could annotate none: the endpoint served profile 1.3, which names no app, and Moonlight files a live note only under the project and source the provider answers ([Moonlight ADR 0009](https://github.com/sunfmin/moonlight/blob/master/docs/adr/0009-live-annotation.md)). It amends [ADR 0018](0018-target-and-runtime.md).

## Decision

The endpoint serves profile 1.4 (1.5 since [ADR 0032](0032-live.md)) and answers `moonlight:app` in every New Session, as [moonlight-protocol ADR 0008](https://github.com/sunfmin/moonlight-protocol/blob/main/docs/adr/0008-app-project-and-source.md) asks. The project is the `name` of the package's tide-xcode.json; a package without one is named by the prototype the host loaded, so the reference prototype is Tasks. The root is the package's Git toplevel, empty outside a repository, and the origin that repository's `origin` remote.

The origin is never empty, since Moonlight refuses a note on an app that names none. A trial app is local Git with no remote, so a repository without one names itself, `file://<root>`, and a package in no repository names its directory. Moonlight then keeps the note under the project and leaves it unbound, as it does for any source it cannot find a checkout of. Without `--package`, the host's reference prototype is this repository's, so its origin is tide-xcode's.
