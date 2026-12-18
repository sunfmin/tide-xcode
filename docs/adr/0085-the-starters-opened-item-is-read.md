# 0085 · The starter's opened item is read, its editor a sheet

Accepted 2026-12-18, Claude for Felix, once [ADR 0082](0082-the-subjects-own-tasks-are-its-scenarios.md) had kept the starter's to-do screens.

[ADR 0081](0081-an-opened-item-is-read.md) left the starter's own detail as it was, a title in a field and Mark as Done, the rest blank; 11 of 11 starter projects and 6 of 22 kept trials opened onto that bare form.

Felix, on 2026-12-18, of the iPad captures of the QA trial Vedi: the opened item was a 350 pt column at the top left of a 1000 pt pane, its name in a field with no title; the pane should read as a page, the name its title, at a readable width centred in the pane, as Mail's reading pane and Weather do. It changes the starter of [ADR 0029](0029-add-opens-edits-apply.md), whose review stays.

## Decision

An item has a note, which its row does not show. The opened item is read: its title as the page's heading on the iPhone and iPad (the Mac window's title says it there), Mark as Done, and the note, in a grouped form of text at most 560 pt wide, centred in a wider pane. It has no field.

A `+` in the list's bar (on the Mac the toolbar's) opens the editor, a sheet, on a new item, the cursor in its title; Edit in the opened item's bar (on the Mac under its box, and Edit Item ⌘E) opens it on that item. The sheet holds the title and the note, Cancel, and Add or Save, which apply them and close it; nothing reaches the list before. Add and Save are enabled at rest: pressed with no title, the sheet stays and says "Give the item a title.". So an item always has a title, and no blank one is removed on closing.

The scenarios keep their names and the core flows theirs: `new-item` ends on the editor, `add-item` adds through it, `edit-item` opens an item, edits it, saves and goes back, and `detail` shows the item read, with no field.

## Rejected

Editing in place behind Edit, the page's text turning into fields: two layouts of one screen, and every platform's sheet already is the cancellable editor ADR 0029 kept for a confirmation. A note shown on the row: the row is the list's, a to-do's words; the note is what opening it is for.
