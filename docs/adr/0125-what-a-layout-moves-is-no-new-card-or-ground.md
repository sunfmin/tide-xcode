# 0125 · What a layout moves is no new card or ground

Accepted 2026-12-22, Claude for Felix, from the QA trial of 0.1.198 (Dudhiya, a milk account chalked on a door, iPad and Mac). The door warned `card` only with an inspector open beside it, and `backgrounds` only at accessibility3, where it stands under the wall and not beside it. Neither is a fault of the screen: the same door passed in every other capture.

## Decision

- `card`: the content's sides are the window's, or the inspector's beside it. A container that reaches the inspector is a pane, as one that reaches the window's side is. What the inspector or a Mac sheet holds is judged by the window's sides.
- `backgrounds`: at an accessibility text size, a fill is no ground where the same screen, state and variant at `large` shows it in a container and nowhere full width. A band full width at both sizes still warns, and so does one with no capture at `large` to tell it by.

An inspector's heading is [ADR 0101](0101-a-heading-under-the-screens-figure-is-its-sections.md)'s.

## Measured

Over the trials' 280 evidence files, 22 distinct findings went: the trial's 14, and 8 of `backgrounds` in one app and its copy (Calico), false too: its pictures show one ground, the sidebar's system tint read as the form's fill. No other finding of the three rules went.

## Rejected

Telling the drawing by its marks (a grid of worded buttons): its empty, loading and failed states show no mark and warned the same, and a card round a grid of push buttons would pass as a drawing.

## Limits

A drawing with worded marks, inset on every side in a Mac's window, is still a card, unless each mark holds a picture beside its words ([ADR 0130](0130-a-named-picture-is-a-mark.md)). One full width at `large` too, as on an iPhone, is still a second ground.
