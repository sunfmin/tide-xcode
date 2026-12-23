# 0105 · A Mac's radio button is no tab

Accepted 2026-12-21, Claude for Felix, from the QA trial of 0.1.164, whose stock `Picker`, `.inline` in a Mac's grouped Form, blocked its first review: four `target_size` warnings on a `tab` the app did not have. It extends [ADR 0045](0045-a-macs-slider-is-its-control-size.md).

## Decision

A `Picker`'s radio button has a role of its own, `radio`. AppKit gives a `TabView`'s tab and a segmented control's segment the radio button's role too, and tells them by a subrole: those two stay `tab`.

A segment is a `tab` on iOS and iPadOS too, though UIKit gives it a button's trait: a choice, never an action, whatever its clear track shows. Amended 2026-12-24, after a trial whose picker over a gradient had its unchosen segments read as prominent buttons.

On macOS a `radio` no shorter than the control size `.regular` draws it has its height not judged, as a slider's. A shorter one warns, and its correction names the control size. Its width is judged as any control's.

The gap macOS sets between a `Picker`'s radio buttons is not the app's: `spacing` leaves it unjudged, and counts it for no other gap's constant ([ADR 0063](0063-spacing-judges-what-it-can-know.md)). Any other gap between two radio buttons, as between two groups, is judged.

## Rejected

Reading it as a `toggle`: that says a switch or a checkbox, set alone, where a radio button is one choice of several. A role for the segment: no rule needs it told from a tab.

## Limits

Measured on macOS 27.2: 16 to 16.8 pt at `.regular` whatever the font, 14 to 14.6 at `.small`, 12 at `.mini`, where a large font makes it 16 and unjudged. A frame around the group or a label changes none of them. Where a click lands was not measured. The gap was 5.5 to 6.5 pt down a group at every control size and font, 8 along a horizontal one. Nothing read says which group a radio button is of, so two groups stacked 6 pt apart go unjudged.
