# Design plan

## Brief

PlantCare: a log of houseplants and when each was last watered. Open it, see at a glance which plants need water today, tap one, mark it watered. One feeling: calm and green, like a windowsill. Nothing on screen competes with the list of plants.

## Tokens

- Tint: the design system's `accent`, a leaf green (#2E7D32 light, #3A9A40 dark), on interactive elements and the "needs water" drop only (AD-159). Text and backgrounds are the system's semantic colors (`label`, grouped backgrounds), except secondary text in light, which uses #636366 because the system's translucent `secondaryLabel` measures 3.43:1 on a white row in `tokens check`.
- Type roles: system text styles only. Large title on the list; `headline` semibold for a plant's name in a row; `subheadline` for room, last watered and due; `title2` semibold for the due status on a plant's screen. At most four size/weight pairs a screen (AD-151).
- Spacing: 4/8/16/24.
- Controls: 44 pt targets.

## Layout

- iPhone: one navigation stack. The list is an inset grouped list on one grouped background, split into "Needs Water" (due or overdue, most overdue first) and "Coming Up" (AD-149, AD-161, AD-162). Add Plant is the + in the navigation bar. A large title on the list alone (AD-158).
- iPad (regular width): a split view. The sidebar holds the plant list; the detail holds the opened plant, or "No Plant Selected" (AD-164).
- Plant screen: an inline title, the plant's name said once. First section: the due status large, then room and last watered, then the one prominent action, Watered Today (AD-196). Then Watering (a stepper, "Every 7 days") and Note.
- Add plant: a sheet with Cancel and Add in its bar (AD-163). A blank Add says under the name field what it lacks.
- States: loading says what it loads; a failed read says what happened and offers Try Again; an empty list invites the first plant with its own Add Plant button (AD-193, AD-194). A long name wraps; many plants scroll (AD-190).

## The one bold place

The drop: filled, in the leaf green, beside each plant that needs water. Everything else stays grey and black (AD-148).

## Sample content

`Sources/PlantCareApp/Sample.swift`: real houseplants in real rooms (Monstera in the living room, basil on the kitchen window), a long name and note, and more plants than a screen holds (AD-188, AD-189, AD-190).

## Reviewed against the brief and the catalog

- The starter's to-do list became plants; its inline add row became a + in the bar and a sheet, because adding a plant takes more than a title.
- The starter's single stack on iPad became a split view (AD-164).
- Secondary text moved from `secondaryLabel` to #636366 in light after `tokens check` measured contrast.
