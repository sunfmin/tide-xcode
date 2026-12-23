# 0057 · An iPad's inspector is read as its sidebar is

Accepted 2026-12-17, Claude for Felix, after a trial kept an opened item's form in SwiftUI's `.inspector` on an iPad at regular width: the rules held the form modal, and its glass, its sections and a gap iOS draws were 36 warnings the app could not correct. It extends [ADR 0029](0029-add-opens-edits-apply.md) and [ADR 0036](0036-ios-host-linked-with-its-sdk.md).

## Decision

An iPad's inspector is the window-high `container` on the window's trailing edge, as a Mac's is: its form is the item opened, asked for no confirmation. At compact width iPadOS presents the same content as a sheet, judged as one.

UIKit draws the inspector as a split view's column, over glass. The column and a stock grouped `Form`'s sections on it carry no `background`, as a sidebar's glass carries none, and are not counted unjudged. A stock section is a cell whose background has no view of the app's and is the system's section color. One UIKit keeps hidden is none: a row past the window's foot lies where it last did, over a header as tall as the inspector, which read as filled by it (2026-12-22).

A row or a column the app fills over most of itself keeps the color most of what it draws shows, the glass around it left out, and is judged: the glass is never the app's, though a bubble narrower than its row leaves more glass than fill (2026-12-18).

A stock button's bezel is none of its row's `background`, on iOS as on the Mac: a `.bordered` button alone in a row fills most of it with a grey no token can correct, and one that fills it to its edges leaves it none (2026-12-23). What the app fills behind the button, out to the row's sides, is the row's (2026-12-22).

Rejected: naming the fills by value in the rules. A dark section is drawn one level apart at two widths, and an app's own fill of that value would pass.

iOS draws a section's footer 17.5 pt over the next section, on an iPhone too, a gap of the system's: `spacing` judges no `container` ([ADR 0063](0063-spacing-judges-what-it-can-know.md)).

## Limits

Measured on iPadOS 27.2. An inspector whose content starts lower than the window, with no scroll view as high as it, is read as no inspector.
