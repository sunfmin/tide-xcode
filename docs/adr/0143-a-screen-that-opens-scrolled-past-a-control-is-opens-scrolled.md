# 0143 · A screen that opens scrolled past a control is `opens_scrolled`

Accepted 2026-12-24, Claude for Felix, from the QA trial of 0.1.216 (Kariz, the unfolded iPhone Duo). A `.defaultScrollAnchor(.bottom)` on content 49 pt taller than its view opened the first screen with its first button out of sight. The evidence held the measure, `beyond.above`, and nothing read it: `review check` passed, and only one of two reviews named the fault.

## Decision

A screen whose scroll view rests scrolled with a control more than half its height above the view's top is a warning, `opens_scrolled`, one for the state. Its message names the controls, how far the view is scrolled and the first such capture.

Left alone is what rests scrolled on purpose. A capture whose scenario scrolls to an item says so, `scroll`, as the host's manifest does. A view showing its `selected` row is at its selection. A conversation opens at its latest turn: the plan's `## Reference` names it, or a thread's docked reply tells it.

It is a warning and no Review item, since with those told apart nothing true to its design was found.

## Measured

The 87 kept evidence files of the QA trials with a scrolled capture, each scenario's `scroll` put in from its app's sources: only Kariz is found, in five states over two revisions, every one the fault. Without the plan's kind, three more apps' conversations would be, where no reply is docked.

## Rejected

- A conversation told by its content resting at its end: Kariz rests at its end too.
- A finding for each control: they share one cause and one fix.

## Limits

A control wholly above the view is in no evidence, so a screen scrolled just past one names nothing. One under a bar that its view runs on behind is not judged. Evidence written before `scroll` names a scenario scrolled on purpose, until it is captured again.
