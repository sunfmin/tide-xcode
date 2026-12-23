# 0137 · A review item stays one while its element is as it was

Accepted 2026-12-23, Claude for Felix, from the QA trial of 0.1.210 (app Ummira, iPhone and Mac). Its author followed one Review item on a sheet, naming it by its day. The title was redrawn, so the capture was judged anew, and another Review item on it, about a field drawn as before, came back as a warning. It alone blocked, and cost a revision, its evidence and a third review.

It amends [ADR 0049](0049-a-fault-stands-on-its-picture.md), by which a finding stands only on an unchanged capture.

## Decision

A record keeps, in `named_elements`, a digest of each element its findings name: all the request says of it, and the pixels in its frame. When the next verdict names a Review item of the last record again as a warning, on the same capture and element with a shared guidance id, and that digest is the same, the record lists it as a Review item, in the new verdict's words. `verdict` keeps the warning.

It is judged anew when the element changed, when it names no element, on another variant, and when it rests on a part of the plan that changed. So it is when a picture was not read, or is no longer the one the request names.

The part of the plan that counts is each line the finding quotes, in `plan_lines`: whole, wherever it now stands. The record keeps a digest of each. An `on_plan` item that quotes none, or words no line of the plan held, rests on the whole plan, and any edit releases it. (Added 2026-12-23, from the QA trial of 0.1.215: a line edited as a review asked, on a back button, turned an item on the empty state into a warning that blocked.)

Only a rise is held back. A warning called a Review item on a redrawn capture is one from then.

## Evidence

In the 322 review records the trials keep, a later verdict named a Review item again on the same redrawn capture 370 times. Of the 188 whose element read as before in both requests, 3 rose to a warning. Each said the same fault in other words, and named nothing that had become worse. Those records keep no pixels of the earlier pictures, so the count is by the elements alone.

## Rejected

- Asking the reviewer whether the evidence makes the fault worse than when it was first called: another call in the review, for a rise that in the kept records never had such a cause.
- `review check` telling the author which Review items may yet block: it asks for work on what blocks nothing.

- Naming the plan's section: the trial's two lines, the toolbar's and the empty state's, both belong under `## Layout`, which holds most of a plan.

## Limits

A fault that is really a warning, first called a Review item, stays one until its element changes. So does one that a change beside the element made worse, as a neighbour that now competes with it.

A line added to the plan releases no item that quotes another, even one it bears on. A plan wrapped by hand is compared by its wrapped lines.

An element drawn one color level apart is judged anew. Reading the 41 elements a verdict on 280 captures named took 0.6 s.
