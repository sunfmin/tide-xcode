# 0076 · A List's selection is the system's

Accepted 2026-12-18, Claude for Felix, after a trial (Phsar, on tide-xcode 0.1.96) kept an iPad List's system selection beside an opened line in an `.inspector`: the selected row's grey ran on under the inspector's glass to the window's edge, and `off_token` and `backgrounds` read it as an app container's fill, four warnings no token could fix. It extends [ADR 0057](0057-an-ipads-inspector.md).

## Decision

A `container` holding a `selected` element, filled with the grey iOS selects a List's row in (systemGray4: #D1D1D6 in light, #3A3A3C in dark), is the system's selection: neither `off_token` nor `card` judges its fill, and `backgrounds` counts it as no background of the app's.

## Rejected

The host marking the selected cell, as the Mac host marks a `Table`'s ([ADR 0056](0056-a-tables-cells-are-the-systems.md)): a change to the iOS host for one fill whose row the evidence already names `selected`. The value alone, as ADR 0057 rejects for sections: the row must hold what is selected, so the same grey on a row of the app's is still judged.

## Limits

Measured on the iPadOS 27.2 simulator, and on iOS 27.2's iPhone Duo unfolded, whose rooms' column keeps the same grey (the trial Kistu, on 0.1.96). An app that fills its selected row with systemGray4 itself is read as keeping the system's.
