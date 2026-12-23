# 0139 · A Mac capture draws a view's filter

Accepted 2026-12-23. Claude, for Felix, from a QA trial of 0.1.212: a drawing laid under dusk by `.colorMultiply` was dark on the iPad's capture and by day on the Mac's, and `contrast` stopped the review for it at 2.32:1. It adds to [ADR 0024](0024-mac-host-linked-with-its-sdk.md).

## Decision

SwiftUI gives `.colorMultiply`, `.saturation`, `.blur` and their kind to a view's layer as a filter, which the window server applies and `cacheDisplay` leaves out. While a Mac capture is drawn, a picture of each such layer stands in its place, filtered by Core Animation's own renderer (`CARenderer`): no filter's arithmetic is written in the host. It is within 2 levels of 255 of a photographed window, light and dark (macOS 27.3).

What the capture does not draw is named as left out, as an alert is, and fails its scenario: the blend modes `.hue`, `.saturation`, `.color` and `.luminosity`, which `cacheDisplay` draws as none, and a filter over a sidebar's or an inspector's vibrant rows or scroll indicators, each a mask with no color yet to filter. A filtered scroll view there that holds neither is drawn filtered: its picture leaves out its scroll pocket, whose gradient would erase it, and which `ScrollPocket` draws over the capture.

## Consequences

A capture of a filtered view needs a Metal device, and is refused without one. A modifier SwiftUI turns into a filter the host does not know is still left out, unnamed.
