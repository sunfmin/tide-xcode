# 0045 · A Mac's slider is as tall as its control size

Accepted 2026-12-16, Claude for Felix, after a trial whose stock slider in a Mac's grouped Form raised `target_size` warnings.

## Decision

On macOS a `slider` no shorter than the stock control size draws it has its height not judged, in a Form's row or anywhere else. SwiftUI takes a click or a drag in the height the slider draws and no more, and only `.controlSize` changes that height: no row and no frame does.

A shorter one is the app's choice, a smaller control size or a scale, and warns. Its correction names the control size, not a frame. Its width is judged as any control's.

Rejected: asking for a large control size, which does reach the target, as every stock slider of every Mac app would warn.

## Limits

Measured on macOS 27.2 by mouse events sent to a window off every display; no hand on a mouse was. A content shape on a taller frame makes accessibility report the frame, so such a slider reads as taller than it is hit.
