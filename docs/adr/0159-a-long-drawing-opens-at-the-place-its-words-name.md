# 0159 · A long drawing opens at the place its words name

Accepted 2026-12-24, Claude for Felix, from the QA trial of 0.1.227 (Bhattha, a brick kiln drawn as a ring). With twenty-eight chambers the ring scrolls sideways, and it opened at its cold end, under words naming the burning chamber and the next, neither in the picture. Three reviews said so 7 times, each a Review item, which blocks nothing.

It amends [ADR 0143](0143-a-screen-that-opens-scrolled-past-a-control-is-opens-scrolled.md), whose rule warned of the mend.

## Decision

The catalog gains AD-231: where a drawing is longer than the window and the screen's words speak of one place in it, it opens with that place in view, the words and the act with it, and comes back when the place moves on; or it is drawn whole, smaller. It names what it is not for: a long list that opens at its top with no word on a row further down.

The entry is the sentence's one home: `help screens` prints it (Where a long drawing opens) with the SwiftUI for both axes. The reviewer's instructions name AD-231 where they say a first view must not leave out what a person came for.

`opens_scrolled` leaves alone a view opened at the place its words name: a control in it whole, whose label up to the first comma a text elsewhere on the screen holds. The view must rest short of its content's end, or the place have been out of view from the top.

## Measured

`review run`, fresh runs, the ring on the Mac and the unfolded Duo in 12 captures:

| Screen | AD-231 |
|---|---|
| The ring as built, `list-many` | a warning on both displays, 6 of 6 |
| The ring opened at the fire, its words beside it | none in 6 |
| The ring of fourteen, drawn whole | none in 3 |
| Two long lists that open at their top (Snath, Cliabh), on their own displays | none in 6 |

Without the sentence in the instructions, one run of three on the ring as built named the fault whole under AD-145, a Review item.

The rule, on the ring opened at the fire: found on the folded Duo before, in none of 8 captures of the iPhone and the folded Duo after. Kariz is found in the same five states as before; its words name a shaft in view, but it rests at its content's end and that shaft was in view from the top.

## Rejected

- The place told by `.isSelected` alone: a burning chamber is not a chosen one, and VoiceOver would say it is.
- Any named place in view: it would let Kariz go.
- Only a scroll the place needed: it warns of a ring that centres a fire already in view.
- A mark scrolled to by its `id`: placed by `.position`, it is found at the drawing's middle.

## Limits

One ring and one judge model; stills. The coming back was measured in a Mac window alone. A name is matched as written, so one the words inflect is not, and a short name may be found inside another word. A sideways scroll is in no `opens_scrolled`.
