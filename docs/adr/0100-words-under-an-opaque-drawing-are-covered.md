# 0100 · Words under an opaque drawing are `covered`

Accepted 2026-12-20, Claude for Felix, from the QA trial of 0.1.161 (Bagan, iPad and Mac). Its loading picture, an opaque rounded rectangle in an `.overlay`, hid the spinner and nearly all of "Loading your garden…". No rule found anything: the iPad read the few pixels left at the letters' sides as #5C5C61 on #E9EDDC, which passed, and the Mac read no color. It extends [ADR 0039](0039-text-as-drawn.md) and [ADR 0041](0041-progress-and-gauge.md).

## Decision

A text, or a text a control's label joins, more than half of which lies under what SwiftUI draws opaque after it marks its element `covered`. A rule of that name warns, and the element's color is not read.

The host tells it from the layers, in the order they are drawn: SwiftUI draws each text and each drawing over it in layers side by side. Each later one is drawn alone into a bitmap, and hides the points it draws opaque. So a `Canvas` hides where it is filled and not where it is clear, a rounded corner hides nothing outside it, and several drawings hide together.

Words are not `covered` by what they scroll under and it does not scroll with them, as a scroll shows them, nor by a sheet, which stands over its screen by design.

A `progress`'s message is placed and read where its words are drawn, never in its frame: one that fills a Mac's window on a ground of its own has the window's frame, under the toolbar and round every other drawing.

## Rejected

The frame's pixels alone: in them a hidden word looks like one nobody drew. The boxes of later drawings, opaque or not: a ring or a clear `Canvas` round a text would hide it. An error in the warning's place: an app may cover words on purpose, as a game's card does, and no explanation clears an error.

## Limits

Glass, a material, and a drawing faded, masked, blended or filtered hide nothing here, nor does a view of AppKit's or UIKit's. Words those draw themselves (a bar's title, a field's) are not judged. These stay the reviewer's to find. A text is told by where it is drawn, so one that runs out of its tile under the next marks the next. A row scrolled under an opaque header pinned in its own list is marked. Measured on macOS 27.2 and iOS 27.2.
