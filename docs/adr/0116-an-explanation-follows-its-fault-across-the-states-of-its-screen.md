# 0116 · An explanation follows its fault across the states of its screen

Accepted 2026-12-21, Claude for Felix, amending [ADR 0064](0064-an-explanation-follows-its-fault.md), after Iglu's trial of 0.1.182: one fault, AD-074 on the plan view's capped labels, explained under `reviewer:AD-074:list/list-loaded#`, came back with `--last` keyed on `list/list-long` and `detail/detail`, the plan drawn the same in each. The explanation reached neither, and `review check` blocked until it was copied under both keys.

## Decision

A warning of the verdict is asked whether it restates a warning of the last record on the same screen, in any state or platform, sharing a guidance id and keyed otherwise: one on a redrawn capture, as ADR 0064 asks, and one that stands, whether or not the new warning's own picture changed. One that restates a redrawn capture's warning takes its key; one that restates a standing warning is listed as that one alone, as ADR 0051 lists it. Either way the recorded explanation clears it.

The question tells the reviewer that a fault only its own state shows is no restatement, so a new fault of the entry on another state stays a new warning.

## Rejected

- An explanation naming a pattern (`reviewer:AD-074:list/*`): one explanation would clear every fault of the entry on the screen, a new one too, with no judgment.
- Carrying the key by entry and screen alone, unasked: two faults of one entry on one screen (two unlabelled buttons) would be one.

## Limits

Another screen's warning is still no candidate: `detail/detail` in the trial needed its own explanation. The join stays a model's judgment, as ADR 0051's is.
