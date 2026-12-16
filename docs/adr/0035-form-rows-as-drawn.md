# 0035 · A Form's stock rows are read as rows, its pickers as one control

Accepted 2026-12-15, Claude for Felix, after a trial whose five stock rows raised nine warnings its app could not correct.

## Decision

Each row of a Mac's grouped Form is a `container` in its section's, as an iOS cell is. Elements of two rows are then no siblings, and no gap between rows is judged, while a stack the app spaces inside a row still is. Rejected: exempting every gap in a section, which hides the app's own.

SwiftUI gives these rows no accessibility element. They are read from the views it lays over each for its focus ring, as wide as the section and touching each other.

A `DatePicker`, whatever its style, is one `picker` with the semantic ID it was given. Its arrows, days and wheels are not read. A menu `Picker`'s button on iOS is a `picker`, told from an app's button and from a `Menu` by UIKit's `changesSelectionAsPrimaryAction`.

On iOS and iPadOS a `picker` in a list row is measured by the row, its height as a field's is and its width too, as a one-letter choice is drawn narrow. On macOS its height is the system's.

Such a row is under twice the target tall, or of any height where iOS puts the picker under its label, known by what stands at its foot: a menu `Picker` alone, or a `DatePicker` 4 pt under texts alone, its label (a `VStack`'s own spacing leaves 10.5). Rejected: a larger bound, which takes in an app's in a tall row. An app's picker drawn the same (label hidden, or a `DatePicker` 4 pt under a text) is not judged. (Amended 2026-12-16, Claude for Felix.)

A Mac's `LabeledContent` value is one text named by itself, not by the label beside it.

On iOS and iPadOS an element whose words do not fit its width is `truncated`: a menu `Picker` whose value's label needs more width than it has ("Ev…hs"), and a text broken inside a word ("La/st/do/ne"), two lines or more with a piece no line may break inside wider than its frame. One mark and one rule serve both, as both are corrected by width. (Amended 2026-12-16, Claude for Felix.)

On iOS and iPadOS the `container` of a section's header is a `heading`, as UIKit marks its cell whatever it holds: SwiftUI marks a text in it and not a `Label`. macOS marks neither's cell, and a `Label` there starts where its symbol's width says, 5 to 14 pt in and 9.5 to 11 pt from its section (1073 of SF Symbols' 9649), where a text starts 10 pt in, 10 pt from it. So `spacing` takes a Mac Form's row that is no heading for a header or footer anywhere in that range. Rejected: a tolerance from a few symbols, which the next symbol breaks. (Amended 2026-12-16, Claude for Felix.)

## Limits

Fonts are read from the accessibility label's own names; a text whose font is unnamed is not judged, nor is any other cut (a `lineLimit`, a bar's title, a button's label), nor macOS.

Measured on macOS 27.2 and iOS 27.2. The focus ring's view is private to SwiftUI: where it is gone, a section is read without rows, and its gaps are judged again. A leading edge is compared within a Mac row, no longer between rows.
