# 0024 · The macOS host is linked with the SDK it is built with

Accepted 2026-12-14. Claude, for Felix, from the recipe-box trial of 2026-12-14: in every Mac capture the toolbar's New Recipe button stood mid-bar, beside the centred Favourite, where the same app run normally has it at the trailing edge. It amends [ADR 0007](0007-native-host.md).

## Decision

SwiftPM's link records the deployment target, macOS 14, as the SDK of every executable, and SwiftUI drew the host's windows as a macOS 14 app's: a toolbar without its flexible spaces. The runtime's package links `tide-host` recording the SDK the build compiles against, as an app Xcode builds is, so the host's windows are laid out and styled as that SDK's apps get them, Liquid Glass from macOS 26.

The window server composites the glass, and `cacheDisplay` leaves it out. The capture draws it in its place: a tinted glass's tint; a sidebar's glass as the window's background, its rows over it, and the toolbar items over it. A row's vibrant layers (its text, its symbols, an unemphasised selection) are each a mask the window server paints through, with the color its filter's matrix makes of what lies under it; the capture reads that matrix from the layer and paints the same. Each of these is named among the capture's approximations.

A scroll view's content that runs under the toolbar is, on screen, blurred and veiled by the window's ground: the scroll edge effect's pocket, two backdrop layers the window server composites and `cacheDisplay` leaves out, so a capture drew that content sharp through the toolbar whatever the app set: in the QA trial of Ata on 2026-12-18, a question bubble drawn in the toolbar band beside the title, under `.scrollEdgeEffectStyle(.hard, for: .top)` and `.toolbarBackground(.visible, for: .windowToolbar)` alike, where a key window on macOS 27.3 (`screencapture -l`) veils it.

The capture blurs each pocket's part of the picture by the radius its backdrop's filter names, lays the window's ground over it as much as the pocket replays it, then draws the title bar and toolbar over that. A split view column, the sidebar or an inspector, is drawn before the pockets, as it lies under them: drawn after, an inspector's scrolled Form stood sharp in the toolbar band, where a live window (macOS 27.3, light and dark) shows no word of it.

Those layers and the views are drawn in the order the layer tree has them: a slider's groove under its fill.

`cacheDisplay` also draws a text field's cell under the label that shows the same text, so a translucent color is laid on twice. The capture hides an empty field's label while it draws: its placeholder is laid on once, as the window server shows it. Typed text is still laid on twice, darker than on the screen.

## Consequences

The host's tests and its captures draw the same windows; before, only the tests drew glass. A new macOS that changes how glass or vibrancy is drawn can turn a capture wrong where its tests still pass: the sidebar test in light and dark is the check.
