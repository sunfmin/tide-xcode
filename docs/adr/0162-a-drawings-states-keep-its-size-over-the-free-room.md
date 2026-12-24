# 0162 · A drawing's states keep its size, over the free room

Accepted 2026-12-24, Claude for Felix, from four QA trials (0.1.229's Salina the last). Where the first screen is a drawing, it is a band at the top of the iPad at the accessibility sizes, its words under it. The reviewer saw an empty or loading state's bare room there, cited AD-164 (the wide window is used) and asked that the picture grow into it. The author who did so had a picture that jumps as loading ends, which AD-194 makes a warning.

## Decision

For the empty, loading and failed states of such a screen AD-194 leads over AD-164. Room kept for content still to come is no fault of either.

No fix makes the picture larger or moves it in one of these states alone. Where the bare room is worth a remark, its fix holds in every state: a larger picture in the loaded screen too, or the scene's ground carried down to the window's foot.

A picture smaller than the loaded one, or in another place, is still raised.

The rule's one home is the reviewer's instructions (`drawing_states_rule` in `review/workflow.mbt`), read with a finding of either entry.

## Measured

`review run`, fresh runs, on list-loaded, list-empty and list-loading on the iPad, both text sizes, light and dark:

| Screens | Told | Asks a larger picture in one state alone | Raises the picture's size or place |
|---|---|---|---|
| Salina as at its first review | before | 3 of 3 | as that request |
| the same | the rule | none in 3 | none in 3 |
| Salina drawn with a 260 pt picture mid-window while empty or loading | the rule | none in 3 | a warning in 3 of 3, its fix the loaded size and place |

With the rule, all three runs on Salina asked that the glass's numerals grow at the accessibility size, on the loaded screen and in every state alike.

## Rejected

- Rewording AD-164's question: it is right of every other screen, and a changed entry has each app's last review asked again of it (ADR 0123).

## Limits

One app and one judge model. A review split in parts may hold no loaded capture of a variant: the reviewer then raises only a small picture in the middle of a blank window. That was not run.
