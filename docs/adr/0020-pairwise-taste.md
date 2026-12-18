# 0020 · Taste judged in pairs, trusted on large gaps

Accepted 2026-12-14, under ADR 0003. Revised 2026-12-18 on the owner's decision that the judge is calibrated to an external bar, not to his choices.

## Evidence

Pairwise beats single scores by 8–11 points (arXiv 2510.18560, 2510.08783). Judges are about 90% right on large gaps, 50% on near-ties (2510.08783), and fall near chance once both orders must agree (WiserUI-Bench, 2505.05026). Designers agree weakly (DesignPref, α = 0.25), and a correction carries more than a ranking (2509.16779).

## Method

Taste is never scored alone. `review run` asks a fresh reviewer to compare each changed capture of the sample with the base's, in both orders, saying a margin, `clear` or `slight`. Preferred in both orders by a clear margin is better; the base so preferred is a Warning. A disagreement or a slight margin is a tie, for the owner, and never blocks. `review check` answers the run's order agreement.

A yes/no rubric comes from the catalog's `question`s, asked only of taste entries a reviewer judges: native app or ported website (AD-165), and on the Mac a stretched iOS layout (AD-166). A no is a Review item.

## The owner's critiques

A critiques file keeps what the owner rejected, commented on or revised, each with a one-line reason; the three most alike (≥ 0.3 shared) go into each comparison. A reason given twice is answered as recurring, a rule to propose. The owner is asked for a revision, what to change to what and why, never which of two they prefer.

## Calibration

Any change to the judge is measured with `bench calibrate` (bench/README.md) before and after, on 42 known pairs: 20 trial revisions (a fault found, then corrected), 6 starter lists against distinctive apps, 16 WiserUI-Bench web A/B winners (CC BY-NC-SA 4.0, kept in a cache, never committed). Its mobile pairs are one picture of both; UICrit needs RICO's screenshots and DesignPref was not fetched.

On 2026-12-18, two runs each, Opus asked as `scripts/qa-reviewer.sh` asks:

| | orders agreed | right / wrong / tie | wrong warnings, app pairs |
|---|---|---|---|
| before | 37, 35 of 42 | 25/12/5, 26/9/7 | 3, 2 |
| margin | 37, 36 of 42 | 10/6/26 both | 0, 0 |

With a margin, every decided app pair was right (9 and 10 of 20; starters all ties). On web A/B pairs a clear margin was wrong 6 of 6: conversion is not what it judges.

## Not yet

Best-of-n variants for a new screen have no published evidence for UI, and are not made.
