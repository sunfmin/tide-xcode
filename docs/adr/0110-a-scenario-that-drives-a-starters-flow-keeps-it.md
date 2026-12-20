# 0110 · A scenario that drives a starter's flow keeps it, whatever its name

Accepted 2026-12-21, Claude for Felix, from the QA trial of 0.1.169 (app Cliabh, a log). Its core tasks named `correct-haul` and `delete-haul`, the starter's `edit-item` and `delete-item` renamed, which drove the starter's editor sheet and undo bar; `check` refused both flows until the tasks named the starter's own scenarios, while the signature had to be in a scenario not the starter's.

It amends [ADR 0093](0093-the-starters-flows-no-task-names-are-deleted.md).

## Decision

A core task keeps the starter's editor sheet, or its undo bar, when its scenario, of any name, sends in its steps an action that opens or uses it: `.add` or `.edit` the sheet, `.delete` or `.undoDelete` the bar. The refusal says so beside the scenarios' names.

The recovery from a failed load is kept by its scenario's name alone: the `.refresh` it sends is any list's.

## Rejected

- Only saying in the refusal that the scenario must keep the starter's name: a plan of renamed scenarios is the app's own words, and its signature already may not be a starter's.
