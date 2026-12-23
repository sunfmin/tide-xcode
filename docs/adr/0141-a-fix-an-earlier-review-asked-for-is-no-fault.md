# 0141 · A fix an earlier review asked for is no fault

Accepted 2026-12-23, Claude for Felix, from the QA trial of 0.1.213 (app Ibala, iPhone and Mac). A review asked that a Mac toolbar's button show its words, as its magnifying glass promised a search (AD-096). The author did it. Two reviews later the words blocked, as AD-173 asked for a symbol.

It amends [ADR 0108](0108-a-warning-the-evidence-contradicts-is-let-go.md).

## Decision

AD-173 gives way to AD-096: a Mac toolbar's command that no SF Symbol says at a glance shows its words, with a symbol or without, and a button of words alone is no departure from AD-173.

The recheck also asks of each warning on an element that the last record holds findings on, or keeps among its `notes`, the review before's: on the same screen and platform, in any state. The question holds what each found and the fix it asked for. A warning that calls a fault what one of these fixes asked for is let go: the record's `refuted` names it, `by` `asked`, with the fixes. One that asks again for a fix not done, or names a fault in how it was done, stands.

## Evidence

Asked five times with the built-in claude, 6 s each, of five findings: the trial's AD-173 warning and a label warning its element contradicts were let go each time; a fix still not done, the new words cut, and a value truly null stood each time. Five fresh reviews of the trial's blocked screen under the new AD-173 raised nothing on the button; nor did five under the old, so that warning is rare and the recheck is what holds it back.

## Rejected

- Telling the reviewer the earlier findings: it judges afresh, and would lean on them.
- Listing the warning as a Review item: the owner would be asked to weigh the tool against itself.
- Letting go every warning on an element once asked to change: a fix may bring a fault of its own.

## Limits

Two reviews back is as far as a record remembers. A finding on no element is not asked of, nor one whose element took another identifier.
