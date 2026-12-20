# 0020 · Taste judged in pairs, trusted on large gaps

Accepted 2026-12-14, under ADR 0003. Revised 2026-12-18: the judge is calibrated to an external bar, not the owner's choices.

## Evidence

Pairwise beats single scores by 8–11 points; judges are about 90% right on large gaps, 50% on near-ties (arXiv 2510.18560, 2510.08783), near chance once both orders must agree (WiserUI-Bench, 2505.05026). Designers agree weakly (DesignPref, α = 0.25), and a correction carries more than a ranking (2509.16779).

## Method

Taste is never scored alone. `review run` has a fresh reviewer compare each sampled changed capture with the base's, in both orders, saying a margin, `clear` or `slight`. Preferred in both orders by a clear margin is better; the base so preferred is a Warning. A disagreement or a slight margin is a tie, for the owner, and never blocks. `review check` answers the run's order agreement.

A yes/no rubric comes from the catalog's `question`s, asked only of taste entries a reviewer judges: native app or ported website (AD-165), and on the Mac a stretched iOS layout (AD-166). A no is a Review item.

## The owner's critiques

A critiques file keeps what the owner rejected, commented on or revised, each with a one-line reason; the three most alike (≥ 0.3 shared) go into each comparison. A reason given twice is recurring, a rule to propose. The owner is asked for a revision, what to change to what and why, never which of two they prefer.

## Calibration

Any change to the judge is measured with `bench calibrate` (bench/README.md) before and after, on 42 known pairs: 20 trial revisions (a fault, then its fix), 6 starter lists against distinctive apps, 16 WiserUI-Bench web A/B winners (CC BY-NC-SA 4.0, kept in a cache, never committed). UICrit needs RICO's screenshots and DesignPref was not fetched.

2026-12-18, two runs each, Opus as the QA trials' reviewer asked:

| | orders agreed | right / wrong / tie | wrong warnings, app pairs |
|---|---|---|---|
| before | 37, 35 of 42 | 25/12/5, 26/9/7 | 3, 2 |
| margin | 37, 36 of 42 | 10/6/26 both | 0, 0 |

With a margin every decided app pair was right (9, 10 of 20; starters all ties); on web A/B pairs a clear one was wrong 6 of 6: conversion is not what it judges.

## What the change was asked

Amended 2026-12-18. In the 0.1.102 trial a change drew its form's values in the primary text, as 12 `contrast` errors asked, and grew its iPad rows, as the last review asked; 15 comparisons called it worse, blocking it with 24 warnings. A judge not told what was asked weighs a fix against its fault.

So each comparison holds `asked`: the base's errors and warnings the change no longer shows (the request's `corrected`), and the last review's findings on captures drawn anew since (the record's `notes`). A difference that does what one asks counts for the capture that does it, judged only on how well. Order stays blind: what is asked names the fault, so the judge sees which side has it.

## Not yet

Best-of-n variants of a new screen: no published evidence for UI, so not made.
