# 0093 · The starter's flows no core task names are deleted, not patched

Accepted 2026-12-19, Claude for Felix, from the owner's count that day: of 76 recent issues, QA trials and mutants aside, 27 fixed the starter's own machinery: its editor sheet, its undo bar, StarterListTests, ScenarioTests and the readable column. Every trial after [ADR 0082](0082-the-subjects-own-tasks-are-its-scenarios.md) still captured `new-item`, `edit-item`, `delete-item` and `recovered`: Vikendica 0.1.135's core tasks were leave-note, mark-done, detail and list-loaded, and a new note still went through the starter's `+` and sheet.

## Decision

Once the plan's Brief is the app's own, `tide-xcode check` refuses with `bad_project`, before it builds anything, each of the starter's flows that no core task names while any of it is left in the app's sources or its tests: the editor sheet (`new-item`, `add-item`, `edit-item`), the undo bar a deletion leaves (`delete-item`), and the recovery from a failed load (`recovered`).

A flow is left while a Swift file under `Sources/<Name>App/` or `Tests/` holds one of its scenario ids in quotes or of its marks: `ItemEditorScreen`, `StarterID.titleField` and the `editTitle` case's `state.editor?.title`; `UndoBar`, `DeletionUndo`, `StarterID.undo` and `undoDelete`. An ID is a mark only while the sources hold the starter's value of it (`"items.undo"`): an app's own Undo is not the starter's. The fault names every such file, and says an app's own thing that only shares a name may be renamed. A core task that names one of a flow's scenarios keeps it whole.

The starter's tests of each flow are a file of their own, deleted whole with it: `EditorTests.swift`, `UndoTests.swift` (with the tests of `StarterListTests.swift` named for `UndoBar`, which a sidebar keeps) and `RecoveryTests.swift`; `ScenarioTests.swift` holds none of a flow, so it passes unedited whichever flows an app keeps.

The to-do's tick (`Item.done`, the `toggle` action, `complete-item`) is not refused: a list of things to do keeps it under its own tasks. Its tests are a file of their own too, `TickTests.swift`, and no other test but the sidebar's `TickableRow` sends a tick, so an app whose items are read, not done (a log, a reference), deletes `done` and `toggle` with that file and edits no other test: the QA trial of 0.1.145 (Yomgir, a rain gauge's log) kept a `done` and a `toggle` no screen used, only so that `ScenarioTests.swift` compiled unedited.

The list's states, `list-empty`, `list-loading` and `list-failure`, are none of them: every app needs them. Nor are `list-loaded`, `detail` and `complete-item`, which an app's tasks often name.

## Rejected

A command that deletes them: the starter's screens and model are the project's from `new` on, edited by the agent, so a program cutting their cases out of `Screens.swift` and `Model.swift` either refuses most edited projects or breaks their build. The refusal names the files, and the agent that wrote the app deletes in them what it no longer needs, building its own tasks in their place.
