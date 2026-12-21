# 0094 · A failing scenario blocks review check

Accepted 2026-12-20, Claude for Felix: QA trial Hgieg on 0.1.143 had `evidence` answer `"failing": ["detail-end"]` (its Mac capture scrolled to `detail.note`, which the frame did not show), and `review check` on that evidence answered a bare `pass`. The capture was the inspector's top, the same screen as `detail`, judged as if it were the scenario's end.

## Decision

A scenario its host drew whose capture does not show what it expects (the control `scroll` names, an alert the Mac does not draw, an item `.shows` expects that its capture neither shows nor lays out past the frame) is **failing**. On the Mac a screen's title is its window's, drawn by no element: `.shows` of it fails, so named. On iOS a `Form` or `List` makes no row far out of its frame: an ID left out of a capture that scrolls fails as one that may lie there, its mend a scenario scrolled to it, never as undrawn.

`evidence` writes it into the evidence file, `"failing": [{"state", "host", "why"}]`, `why` the host's reasons from its captures manifest joined by `; `; the review request carries it, and `review check` is blocked while any is, naming each in `blocking` with its host and reasons, as it does an uncovered scenario (ADR 0021). Its captures stay evidence of what they show.

## Rejected

An explanation clearing it, as a warning's does: the capture is not the screen the scenario names, so what was reviewed is not what was asked; the fix is the scenario's, or the host's, never a reason. A finding listed without blocking: a first-time user reads only the verdict, and a `pass` beside it was what this issue found. Scrolling an iOS list through at each capture, to collect the rows it makes: it moves the frame captured and runs the app's `onAppear`s, and the row passes in a frame no reviewer sees it in.
