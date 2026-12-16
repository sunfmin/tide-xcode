# 0055 · A Mac's capture is the window the app opens at

Accepted 2026-12-17. Claude, for Felix, from four trial logs that named the Mac window's emptiness as the app's own. No plan said what size a Mac window opens at, the starter set none, and every capture was 1440 × 900, whatever a person would see. It amends [ADR 0021](0021-captures.md) and [ADR 0028](0028-variants-a-session-lists.md).

## Decision

The design system declares the size the Mac app's window opens at, `window`. `DesignTokens.Window.size` is written from it, the app's scene opens at it, and `evidence`, a session and `captures` draw every Mac variant at it. One number, so the capture the owner approves is the window a person gets.

The whole window is that size, its title bar and toolbar in it: SwiftUI's `defaultSize` counts them so, as the host's captures already did (the starter's window, read from the window server on macOS 27.2: 880 × 560).

The design plan says the size, and what the main content does with more room: it grows, it shows more, or it keeps its size and the window opens smaller.

A system that declares none keeps 1440 × 900, in its captures and as the size its app opens at after an `upgrade`, so the two never differ.

A Mac store screenshot stays 1440 × 900 at 2x, a size App Store Connect takes ([ADR 0010](0010-delivery.md)).

## Rejected

A rule that measures empty space: white space is often right, and the reviewer weighs it.

Reading the size from the app's source or its running scene: the host draws the library's views, never the app target.

## Limits

A capture's id holds its size, so a changed `window` makes every Mac capture new to the review.

The content's behaviour in a larger window is in no capture: the plan says it, and nobody checks it but by opening the app.
