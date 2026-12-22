# 0131 · A drawing's parts keep their places

Accepted 2026-12-23, Claude for Felix, from the QA trials of 0.1.201 (Tisreo, marks on sand) and 0.1.204 (Nanduti, a cloth of lace wheels). Both took `Fit`'s recipe for a grid, whose columns come from the room left beside the inspector. Opening one part, or adding one, dealt the others into new rows, and a person finds a part of a drawing by where it is.

## Decision

The arrangement of a drawing's parts is chosen once, for the width with the inspector closed and for a number of places the app sets, and at most as many across as still read beside an open inspector. The size alone follows the room. A new part takes a free place.

The closed width is read outside the inspector, by a `GeometryReader` around the window. The rule is `help screens`' (The parts of a drawing); `help layout` holds the code, `Fit(places:…)`, beside `Fit`, which stays as it was for a plain grid.

## Rejected

A rule on the evidence. The order of the parts by row and column in `list-loaded` against `detail`, over the trials' kept evidence, names Nanduti on the iPad and Tisreo on the Mac and the unfolded Duo, and none of Mohl, Sgraffit and Azetta.

It also names plain grids that follow `Fit` rightly, as many pairs of parts changing sides: Aptieka, Bandha and Pisanki 18 on the iPad, Gwong 33 on the Mac, Lahthi 9 on the Duo, against Nanduti's 20 and Tisreo's 17. The plan does not tell them apart either: Nanduti's and Lahthi's both follow a collection. It is left to the reviewer, whose question on the real thing the screen follows (AD-221) raised Nanduti's added wheel.

The closed width as the room's width and its trailing safe area. The two add up to 951 on the unfolded Duo, whose closed room is 867, and inside a padded view the inset reads 0: Nanduti's cloth fell into one column.

## Limits

The reviewer did not raise the move on opening, but the one on adding. That a person loses the part was not measured.
