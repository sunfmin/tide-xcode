# 0044 · A slider in a list row is measured by the row

Accepted 2026-12-16, Claude for Felix, after a trial whose stock iPad slider raised `target_size` warnings no change of its app cleared.

## Decision

On iOS and iPadOS a `slider` in a list row is measured by the row's height, whatever that is, and by its own width. A stock one is hit in the 31 pt it draws and no more: UIKit's hit testing gives it none of its row, nor of a taller frame around it. So its height is the system's, and no app can correct it there.

The row is a container shorter than the one around it, as a label over its slider makes a row of 102 pt, and 182 at accessibility sizes. One the window's edge cuts, as a scrolled form leaves it, is a row by the part that shows, and measured whole.

In no row it still warns, and the correction names the row, not a frame. Rejected: the 48 pt the thumb would track over, as hit testing lets only 31 of them through.

## Limits

Measured on iOS 27.2, in an iPhone's and an iPad's simulator, by hit testing and by asking the slider whether it tracks a touch there; no finger on a device was. A scroll view under a fixed header is shorter than its screen too, and reads as a row.
