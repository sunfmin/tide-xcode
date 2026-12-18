# 0015 · The starter's core flows can be recorded as they are

Accepted 2026-12-13. Decided by the implementing agent for Felix, under ADR 0006 and his brief of that day: “Exercise create/edit/complete/error recovery using the same production UI and fixtures”, “capture semantic actions with trot-cli and replay before integration”.

## Core flows

A new project declares three core flows: `create-item` (the scenario `add-item`), `edit-item` (`edit-item`) and `complete-item` (`complete-item`). Each stays closed until the owner approves it (ADR 0014). Editing runs through the opened item's Edit, which opens the editor's sheet, as adding does through `+` ([ADR 0085](0085-the-starters-opened-item-is-read.md)). Recovery from a failed load stays a scenario, `recovered`, and is not a core flow.

## Controls

A recording finds each control by its semantic ID and expects what changed in its value or traits. So every control a starter screen draws carries its own ID, and no container's ID covers the controls inside it. Whether an item is done is the value of its row and of its toggle, so a completion has an outcome to expect. A WebdriverIO case drives the template through `tide-xcode webdriver` and holds both rules in every scenario.

## Measured

On the generated todo-tide, on this Mac on 2026-12-13, a container's ID covered the list's field and its Add button, so a recording could not tell them apart. Completing changed only the toggle's label, which a recording does not compare.
