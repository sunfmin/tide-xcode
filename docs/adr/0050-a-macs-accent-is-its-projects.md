# 0050 · A Mac capture draws in the project's accent, which is its fill

Accepted 2026-12-16. Claude, for Felix, from the Vasal trial of tide-xcode 0.1.66: the sidebar's selected row of a green app was captured in the system's blue, and `contrast` gave an error no change to the app could clear. It adds to [ADR 0021](0021-captures.md).

## Decision

- The macOS host gives AppKit the accent the project's asset catalog holds, `App/Assets.xcassets/AccentColor.colorset`, before it draws. A project that holds none keeps the system's. A color the host does not read is named among the capture's approximations. An accent the Mac's user chose still wins, as in the app.
- The catalog `new` and `upgrade` write gives a Mac the design system's `accent.fill`; every other device has `accent`.

## Why

AppKit takes an app's accent from its Info.plist, and fills a focused sidebar's selected row with it, under white text, whatever the list's `.tint`. The host is another process, with no such Info.plist. Measured on macOS 27.2: the host run from a bundle naming Vasal's accent and the host given it by `NSApplication`'s `_setAccentColor:` derive the same accent, selection and focus ring.

That bundle also showed the app's own fault: in dark the row was white on `accent`, a green light enough to be read as text (#86CF9C), and harder to read than the blue. `accent.fill` is the token made to carry white.

## Cost

A Mac's sidebar symbols take the same accent, so in dark they are drawn in the fill, darker than `accent`. An app that wants another color gives them its own `foregroundStyle`.

A project made before keeps its catalog until it is upgraded, and its dark captures then say what its app shows.
