# 0045 · The plan names a signature, and the review holds the app to it

Accepted 2026-12-16. Felix asked that the plan name "the one element that shows the app's subject rather than names it", after six trial apps in a row came out as the starter's list with checks in another accent color, the last of them passing a review that said so.

## Decision

The design plan names the app's signature, or says there is none and why. The review request carries the plan's text, read beside the design system, `null` when there is none. Its digest covers the plan, so an edited plan makes the review stale.

The reviewer compares the captures with the plan and raises one Warning for the app: a signature named and not drawn, or neither a signature nor a reason for none. A Review item would let it pass, as it did. This compares the captures with the project's own claim; it does not score taste alone ([ADR 0020](0020-pairwise-taste.md)). The plan is read for that alone: shown all of it, a reviewer of the starter raised departures from its other lines.

## Rejected

A rule that counts charts, images or drawings in the views: it would be satisfied by decoration.

Finding the signature by its heading: the plan is prose in the project's own words and language, so the reviewer reads the whole of it.
