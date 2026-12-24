# 0164 · A strip past a drawing's end is no fill

Accepted 2026-12-24, Claude for Felix, after a trial (kaset, iPhone, mzn at large) had `off_token` name 30 points of wood under a full-screen `Canvas`, darkened by its cards' shadows, in 5 captures of 384. It extends [ADR 0053](0053-a-picture-in-a-control.md).

## Decision

A container that stands on a drawing which ends short of it has no `background`: a picture from side to side, over most of it, with words on it. What shows past the drawing's end is the color it runs out into, and the shadows of what stands there.

An opaque color the app fills it with from side to side over the drawing is still its `background`, whether the drawing runs past the container or is of its size.

## Rejected

Leaving the shadows out: they are drawn into the pixels, with no layer that says how far each reaches.

## Limits

A card whose photo has its title on it, side to side over half the card or more, has no `background` either: its fill under the photo is unjudged. A photo over its caption leaves the card its fill.
