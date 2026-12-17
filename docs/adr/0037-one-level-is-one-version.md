# 0037 · Frames one colour level apart are one version

Accepted 2026-12-16, Claude for Felix: Liquid Glass settles by one level of 255 after its window shows, so an unchanged screen could be drawn with another digest, lose its approval and be reviewed again. It amends [ADR 0005](0005-approval.md), [ADR 0008](0008-review-workflow.md) and [ADR 0021](0021-captures.md).

## Decision

Two frames of one size and format, no channel of a pixel more than one level of 255 apart, are one version of a screen; further apart, two. `same_version` in `service/frame.mbt` alone decides it, for the review's scope and for `inspect`. Equal digests are equal without it.

The pixels are read as the 8-bit bitmap `/usr/bin/sips` writes, and only they: sips leaves the padding that ends each row unwritten, so two bitmaps of one PNG differ there (measured 2026-12-18 on a Grybai trial: one unchanged capture was in a review's scope in 10 of 14 requests, and 11 of 24 `sips` runs on one PNG wrote other padding). A picture counts only while its SHA-256 is the one its record names; one missing, replaced or unreadable leaves the judgement to the digests.

`inspect` takes an approved version's picture as `--approved`, from `moonlight image`: the owner's signature covers its digest, so a picture passed in its place counts for nothing. tide-xcode still starts no Moonlight.

A capture is always compared with the picture approved, so approvals never drift. The review's base moves with each review and could, a level at a time.

## Rejected: settling the glass before it is drawn

Measured on iOS 27.2 in the kept simulators, 16 screens each. Glass settles with the frames drawn of it, not with time alone: after 1.5 s undrawn, 4 of 16 first captures were as settled, no more than when captured at once. Drawing for 0.4 s before each capture settled all 16 and took 0.4 s more of about 0.65 s a capture. Opening each session while the one before is captured settled 9 to 13, for up to 13 % more. A faster layer clock, ten draws in a row and an animation kept running beside it settled no more than 6.

## Limits

A sidebar's glass on an iPad in the dark settled by two levels: drawn unsettled and approved settled, it is changed. Evidence is drawn alike each time, so its repeats do not show it.

A change of one level everywhere, such as a token moved from 200 to 201, is no change to a capture. The design system's check and the diff show it.
