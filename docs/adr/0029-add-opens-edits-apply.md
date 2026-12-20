# 0029 · The starter adds with a plain + and applies edits as they are made

Accepted 2026-12-15. Felix, reviewing the captures of the QA trial of 0.1.27 (TrailLog, `.build/tide/evidence/macOS/detail/mac-light-de-large.png`), 2026-12-15: the starter's Mac toolbar added through a text field, and a filled Save, the window's loudest control, sat on every opened item, though nothing modal was open; the iPad's detail carried Save too. That is a web form's add and save, not Apple's. Claude, for him, decided this. It changes the starter of [ADR 0015](0015-recordable-starter.md) and how review reads a form's confirmation.

Its starter was changed again by [ADR 0087](0087-the-starters-opened-item-is-read.md): the opened item is read, and `+` and Edit open an editor's sheet with Cancel and Add or Save; its review stands.

## The pattern followed

From what Felix named and Claude knows of these apps; none was opened or measured for this decision. Notes, Reminders, Freeform, Journal, Music's playlists and Mail's rules add with a plain `+`, in the Mac toolbar or an iOS bar: it makes the item, selects it and puts the cursor in its name. None takes a name in a toolbar field first. None has a Save on the item selected: an edit applies as it is made, and a new row left empty goes. Cancel and a prominent Add or Done appear only on a sheet or an editor that can be cancelled.

## Decision

A `+` in the list's bar (on the Mac the toolbar's) adds an untitled item and opens it, the cursor in its title, on the Mac, iPad and iPhone alike. The opened item's title and done state apply to the list as they change. The starter has no draft, no Save and no Save command; an item left with a blank title is removed when it is closed. An empty list's state offers Add Item beside the bar's `+`.

While there is no list to add to (loading, failed, denied) the `+` stays, disabled, with its menu command: iPadOS centres a sidebar's title in a bar without it, so the title jumped as loading ended. That title is the small one; asked for a large one, iPadOS 27.2 draws the same.

The Mac detail is a grouped `Form`, its rows' values in one column, at the readable width of 560 pt; an iPad pane centres the same form at that width. Mark as done is a row of its own on iOS; on the Mac it is a button under the title's box, as a box around a lone button adds nothing.

## Review

`primary_action` asks a form for a prominent confirmation only when it is modal: a capture holding a `text_field`, neither a `sidebar` nor a `back`, and on a Mac or an iPad a field outside the window's inspector, its window-high trailing column. At compact width iPadOS presents an inspector as a sheet, and its form is asked as a sheet's. A form beside a sidebar, under a back button or in that inspector is the item opened, and a prominent button in its bar is itself the finding.

A thread's reply docked at the window's foot is no form: it edits nothing.

## Limits

A sheet drawn over a Mac split view is read with the sidebar beneath it, so its form is not asked for a confirmation.
