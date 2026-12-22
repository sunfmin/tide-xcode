# 0031 · An iOS capture reads its elements as a touch reaches them

Accepted 2026-12-15, Claude for Felix, after a trial whose stock iPad controls raised 18 warnings its app could not correct.

## Decision

A screen a sheet covers is drawn, and none of its elements are read: its own scenario captures it. A layer of the window covers those behind it when it takes the touch at every corner of the window, so a sheet that lets touches through covers none.

An element is a field only by a text input of its own layer: a sheet's section header had been read as the covered screen's field behind it. Nor is it one by a field of a scroll view it is not in: buttons drawn above a Form had taken the words of a field scrolled out of it.

A bar's own button carries the area UIKit's hit testing gives it, its `hit`. A plain `+` is 41.5 pt wide and touched over 62. Disabled, it takes no touch, and carries the area it has enabled. A label SwiftUI draws in a bar is touched in its own width alone, so one narrower than 44 pt, framed by the app or a short word, stays a finding.

A `Stepper`'s halves are its parts, sized and spaced by the system.

The first session's window waits until UIKit gives a control its accessibility elements, about 0.5 s after a launch: a control made before has none, and a sheet's `Stepper` was drawn and missing from the elements in most first captures.

## Limits

The probe ran on iOS 27.2 in the kept iPad simulator. A popover and an alert were not measured.
