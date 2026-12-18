# 0084 · The review holds craft as its gate and the industry's top bar as measured checks and questions

Accepted 2026-12-18, Claude for Felix. The owner decided that day that the review's taste bar is the industry's top, Apple Design Award winners and the apps their designers praise, not his own picks. The sources are a survey of what those apps do and generic ones do not (19 moves with checks, 14 anti-patterns, from Apple's "Behind the Design" interviews and WWDC sessions) and one of how taste is made measurable. That survey says designers agree with each other only about 62% of the time (DesignPref, Krippendorff's α = 0.25), and that model judges are reliable on large gaps and near chance on close ones.

## Decision

The review has two tiers. The gate is craft: the rules' errors and warnings, and the reviewer's, as before. The bar is excellence. Where a capture's elements tell it, a rule measures it: `record_list`, `form_detail`, `leading_marks` and `type_styles`, each a `Review` finding that `review check` answers under `bar` and that blocks nothing. Where they do not, the reviewer is asked a yes/no question of the rubric: AD-220 to AD-226, and the questions AD-191 and AD-194 gained. A rule of the bar ships only once it has been run over every evidence file the trials kept and its distinct findings marked true or false in `fixtures/<rule>/marks.json` (`uv run scripts/spacing-marks.py <binary> --rule <rule>`). A check that measures poorly is asked instead.

What designers split on is neither tier: how dense the screens are, light or dark first, decorative or utilitarian, one primary action or many features. The plan's `## Preferences` records each, and the reviewer raises nothing on them.

## Measured

193 evidence files, 84 app directories (trials, their probes and starters), iOS, iPadOS and macOS, on 2026-12-18:

| check | distinct findings | true | false | unsure | as |
|---|---|---|---|---|---|
| first screen a plain list of records | 30 | 30 | 0 | 0 | `record_list` |
| opened item a form | 56 | 52 | 3 | 1 | `form_detail` |
| three rows or more led by one mark | 38 | 38 | 0 | 0 | `leading_marks` |
| more than 4 text styles, at `large` | 0 | 0 | 0 | 0 | `type_styles` |
| more than one tinted control | 46 | 2 of 12 judged | 10 of 12 | | AD-224 |
| equal tiles, no hero | 29 | | most | | AD-225 |
| states told apart by colour alone | 3 | 0 | 3 | | AD-223 |
| an iPad or Mac layout the iPhone's stretched | 8 | 0 | 8 | | AD-164 |

`form_detail`'s false ones are a sheet that creates, a chart and a hive's frames the host reads as no element or as buttons. `type_styles` finds none at `large`, where the trials keep to four, and 7 at `accessibility3`, so it judges the base size alone. Most tinted controls are the system's tint on a picker's value, a switch or Undo; most equal tiles are a quilt, a calendar or a collection, equal by design. Colour alone was each time a state also said in words. Every stretched layout was a loading state with nothing in it. An empty state's grey symbol is no element the hosts read, and a number's digits carry no font feature in the evidence, so both are asked (AD-194, AD-226).

## Rejected

A bar finding as a `warning`: the measured checks are true where they fire, but whether a subject is a list is the plan's to argue, so blocking on it would make one shape a fault. Scoring taste alone: comparisons in pairs stay as [ADR 0020](0020-pairwise-taste.md) has them.
