# 0028 · A session lists the project's own variants

Accepted 2026-12-15. On Moonlight's 现场 each scene of a trial app in English and Spanish listed five variants, all `en_US`, two of them equal: the endpoint offered its prototype's standard variants, and the profile's Variant has no text size. The owner could reach neither Spanish nor the largest text. Claude, for Felix. It amends [ADR 0018](0018-target-and-runtime.md).

## Decision

When `--package` is a project, its sessions list, open and select the variants `evidence` draws on that host: each display its platforms require, in each appearance, locale and text size its design system requires. The host is given each whole, as `captures --variants` gives it, so a capture in a session is the frame the captures manifest names for that variant when both are drawn on one runtime. A package that is no project, a project that declares no platform of that host, and the conformance scene keep the variants their prototype declares.

Each of a project's variants carries, in the list, a state, a capture or an event, an `id` beside the profile's fields: the id the captures name it by, such as `iphone-6.3-light-es-accessibility3`. The profile has readers pass over a field they do not know; a variant a prototype declares has the profile's fields alone, as the shared conformance suite compares its scene's exactly. A Select that hands a listed variant back names it exactly. One with the profile's fields alone gets the first variant they fit, the base text size.

Writing the text size into `locale` was not chosen: a client compares locales. A field of the profile's own takes the id's place once it has one.

`tide-xcode host <dir> captures` without `--variants` draws the same list on that host. Amended 2026-12-15, Claude for Felix: it drew the prototype's, so the manifests `inspect` takes named no variant a session lists, and no approval could cover them.

## Limits

The iOS host's app on the Mac draws every text size as Large ([ADR 0017](0017-ios-host.md)). A session in a larger one there is listed and selected, and its observation's limitations say the text did not grow; `captures` draws it in a simulator ([ADR 0025](0025-simulator-captures.md)), which serves no Moonlight target.

The design system is read once, as the endpoint starts.
