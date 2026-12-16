# 0036 · The iOS host's app is linked with the SDK it is built with

Accepted 2026-12-16, Claude for Felix: every iPhone and iPad capture had drawn the design before Liquid Glass, a back button with a label in a 44 pt bar, where the app Xcode builds draws a circle of glass in a 54 pt one. It amends [ADR 0017](0017-ios-host.md), as [ADR 0024](0024-mac-host-linked-with-its-sdk.md) did for the Mac.

## Decision

iOS picks the design it draws an app in by the SDK its executable records, and SwiftPM records the deployment target, iOS 17. The iOS host's app is linked recording the SDK it is built with, for the simulator and for iOS, on the Mac or a device. `IOSHost` passes it to the linker as it builds the app: Package.swift cannot tell iOS from its simulator. A simulator installs the app again when that SDK changes.

The prototype's library is linked as before: iOS reads the executable's SDK alone.

## What it changes

Compared with the simulator's own screenshot on iOS 27.2, `drawHierarchy` draws the glass of bars and sheets as the screen does, light and dark, in either direction. On an iPad a split view's sidebar is glass over the detail column.

On the screen that glass takes in the color of the pane beside it, blurred until nothing is read in it. `drawHierarchy` leaves the blur out: the opened item's form stood in the sidebar's edge as a squeezed, readable copy, and a reviewer took it for the app's. A capture draws the sidebar's glass without that bleed, its filter's `inputBleedAmount` set to 0. Each iPad capture names what is left out among its approximations. Measured light and dark, the tint left was within two levels of 255 of the screen's.

A sidebar's column, list and rows that only show the glass carry no `background`: the host draws the column's own view alone, the glass left out, and where most of an element is clear the color is the system's. The glass over a pane has no one value a rule could know. A row or a sidebar the app fills keeps its color, and is judged. A pane's container that runs under the glass has the color it shows beside it.

A bar's stock button is drawn 36 pt in a 44 pt circle. The area it is touched in is read up to its far edges: read by whole points it came to 43, under the 44 a control needs. A large title over a list is drawn in the list, outside the bar, and is still read as the `navigation-title`.

Every iPhone and iPad capture differs from one drawn before, so evidence approved or under review then is drawn and reviewed again.

## Limits

The render server settles glass by one level of 255, two where a sidebar's glass lies over a list on the Mac, up to a second after its window shows, and nothing in the app tells when. Of 64 captures of 16 screens, one differed from its repeats, by that level in a few pixels, so its digest did too. [ADR 0037](0037-one-level-is-one-version.md) judges such frames one version.

The app on the Mac is linked so too; what it draws was not compared with a screen.
