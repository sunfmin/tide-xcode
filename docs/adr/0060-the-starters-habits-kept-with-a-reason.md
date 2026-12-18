# 0060 · The starter's habits are kept with a reason, and the review holds the app to it

Accepted 2026-12-17, Claude for Felix, after two QA trials (0.1.76, 0.1.77) whose first screen was the starter's list again, a check on each row and a line through a done name, and passed: the plan's signature was drawn small in the rows, and the trial's `shape` was read from the opened item.

## Decision

The plan's Layout says what the first screen shows once it has content, and which of the starter's habits the app keeps (the check, the line through a done name, the split view's empty pane), each with its reason in the app's own words. The starter's plan answers for a to-do, so its reasons read as a to-do's.

The reviewer raises one Warning, as for the signature ([ADR 0047](0047-the-plan-names-a-signature.md)): AD-148 first, no element, so it rests on the plan as that one does. It fires when the first screen with content is the starter's list and the plan gives no reason for a habit kept. A list is right for many apps; what is wrong is the starter's answer kept without being chosen.

Amended 2026-12-18, Claude for Felix, after three trials (Kistu, Grybai, Kiselo) kept the check with a reason in the plan and none on the screen, and no warning fired. A reason in the plan is not on the screen: the reviewer raises the same Warning when every row of the first screen leads with a control and no visible text says what it marks, whatever the plan says. A to-do's check needs no label, as done is what a check says.

`help design` and the starter's plan say an app of another subject drops the check from the row, or labels what it marks. Over the 40 kept trial apps, 21 first screens led every row with a circle; 13 of them since the toggle became its own element.

## Rejected

A rule that tells a list with checks from the elements: it would fail a list kept for a reason.

Dropping the line through a done name from the starter: it is right for a to-do. Its line in the plan, and a comment by the `.strikethrough`, say what done means there, so an app that renames done meets it.
