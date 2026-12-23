# 0049 · A reviewer's fault stands on its picture as first judged

Accepted 2026-12-16, Claude for Felix, under [ADR 0008](0008-review-workflow.md), after a trial whose last revision was blocked by a warning on a picture the review before had let by as a review item.

## Decision

The reviewer's instructions tell the two severities apart by a test, which `help design` gives: a `warning` breaks what a cited entry itself names, as read off the capture; what someone has to weigh is a `review`.

`review run --last <record>` keeps the last record's findings on captures of the same digest, with their severity and key. That digest covers the picture and the elements: a corrected label changes no pixel. A review item on an unchanged capture never comes back as a warning, and a warning there is cleared by an explanation, not by asking again.

The reviewer stays fresh: it is told nothing of the last record, and its own answer stays whole in the new one. Findings are one fault by platform, screen, state, element and a shared guidance id, as reviewers kept those and not the order of the ids or the words.

A finding on the app's signature never stands, and none hides it: it rests on the plan and every screen that holds the signature, so a corrected plan clears it on the same picture. It may come back as a warning.

Any other finding that weighs the capture against the plan, `on_plan` in the verdict, stands while what it rests on in the plan (ADR 0137) is as it was, and is judged anew once that changed. The reviewer says which, as no rule on its words can.

## Evidence

Five fresh reviewers each on one unchanged evidence of 192 captures. A fault counts when two or more named it, and flips when they differ on its severity.

| Instructions | Faults | Flipped |
|---|---|---|
| a line for each severity, as before | 8 | 2 |
| the test | 11 | 2, others than before |
| the test, with small harm and the platform's own drawing settled | 12 | 0 |
| the same, with the plan's signature ([ADR 0047](0047-the-plan-names-a-signature.md)) | 13 | 1, a warning in four of five |

So the test steadies the two faults of the trial and makes flips rarer, not impossible, and it was worded on this same evidence: another app may show more. The last record is what holds. Run through `--last` in turn, the verdicts of the first row and of the last no longer flip a fault.

Measure again: `review request` once, `review run --request r.json > <n>.json` five times without `--last`, then compare the records' `verdict.findings` by the parts above.

## Rejected

The catalog's method as a bound: one fault cites a manual entry and an assisted one, in either order.

## Limits

Which faults a reviewer names still varies, so a later review may add a warning on an old picture, one no review had named. A fault laid on another element is another by these parts; the reviewer is asked whether it is ([ADR 0051](0051-a-restated-fault-is-listed-once.md)). Without `--last` nothing stands. A capture redrawn one color level apart has another digest and is judged anew.
