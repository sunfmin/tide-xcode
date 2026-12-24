# 0166 · A capture's picture and elements are of one settled moment

Accepted 2026-12-24, Claude for Felix. In one of 384 captures of a QA trial, an iPhone's, the words lay over each other, though their elements' frames were right and apart: the picture was of an earlier moment than the elements, and `overlap` warned three times on a screen that is right.

## Decision

A capture takes its elements and its picture again until two pictures in a row 50 ms apart, and the frames read before each, are the same, for at most 1 s. What it writes is the last of them.

A screen that never rests, as with a spinner, is captured as it is when the second ends.

Both hosts do so, in `Session`: what an app animates as it appears is captured where it ends. A live session's `shot` is one frame, as before.

## Measured

A whole evidence of the trial's app, 384 captures on four leased simulators at once, three runs each by turns, a busy Mac:

| | whole run | slowest display's drawing | a capture |
|---|---|---|---|
| before | 77 to 97 s | 34 to 36 s | 0.30 to 0.32 s |
| now | 105 to 106 s | 47 to 50 s | 0.43 to 0.47 s |

Comparing PNGs took 133 s: the pixels are compared, and the last picture alone is encoded. On a leased iPhone, words an app slides for 0.8 s were read 226 pt tall for 40 and drawn elsewhere before, and in their place at the end now.

## Rejected

- Waiting for the frames alone: they were right while the picture was not.
- Waiting for a longer time before one picture: it costs every capture the longest wait, and shows no screen to be at rest.

## Limits

What begins to move only after the picture has held still for 50 ms is not waited for. That the trial's capture was taken during a push or a layout fits its numbers and was not proved: it was not seen again.
