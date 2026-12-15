# 0028 · A session lists the project's own variants

Accepted 2026-12-15, amended the same day: a variant says its text size in the profile's `textCategory`. On Moonlight's 现场 each scene of a trial app in English and Spanish listed five variants, all `en_US`, two of them equal: the endpoint offered its prototype's standard variants, and the profile's Variant had no text size. The owner could reach neither Spanish nor the largest text. Claude, for Felix. It amends [ADR 0018](0018-target-and-runtime.md).

## Decision

When `--package` is a project, its sessions list, open and select the variants `evidence` draws on that host: each display its platforms require, in each appearance, locale and text size its design system requires. The host is given each whole, as `captures --variants` gives it, so a capture in a session is the frame the captures manifest names for that variant when both are drawn on one runtime. A package that is no project, a project that declares no platform of that host, and the conformance scene keep the variants their prototype declares.

Each of a project's variants says its text size, in the list, a state, a capture or an event, in the profile's `textCategory` (profile 1.5, [moonlight-protocol ADR 0009](https://github.com/sunfmin/moonlight-protocol/blob/main/docs/adr/0009-variant-text-category.md)), so a client that keeps the profile's fields alone tells two sizes apart and selects each. A Select without it gets the first variant the other fields fit, the base text size.

Beside the profile's fields it carries an `id`: the one `inspect` and the captures manifest name it by, such as `iphone-6.3-light-es-accessibility3`, which joins a session's variant to its capture. A Select that gives an `id` is held to it. The profile has readers pass over a field they do not know.

A variant a prototype declares has neither, as the shared conformance suite compares its scene's exactly.

Writing the text size into `locale` was not chosen: a client compares locales.

`tide-xcode host <dir> captures` without `--variants` draws the same list on that host. Amended 2026-12-15, Claude for Felix: it drew the prototype's, so the manifests `inspect` takes named no variant a session lists, and no approval could cover them.

## Limits

The iOS host's app on the Mac draws every text size as Large ([ADR 0017](0017-ios-host.md)). A session in a larger one there is listed and selected, and its observation's limitations say the text did not grow; `captures` draws it in a simulator ([ADR 0025](0025-simulator-captures.md)), which serves no Moonlight target.

The design system is read once, as the endpoint starts.
