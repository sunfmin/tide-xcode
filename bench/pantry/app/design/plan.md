# Design plan

## Brief

Pantry: what is in the fridge, freezer and cupboard, and what to eat first. Open it, see at a glance what has expired or will in the next two days, add a thing after shopping, mark it used up. One feeling: reassured. The list tells you what needs attention and stays quiet about the rest.

## Tokens

- Tint: a kitchen-herb green (`accent`, #1E6F38 light, #237A3E dark), on interactive elements only (AD-159). Everything else is the system's semantic colors (AD-182).
- Status colors: `status.expired` (a red) and `status.soon` (an amber), each chosen to pass 4.5:1 on the window background in both appearances. Fresh items say how long they keep in `secondaryLabel`.
- Type roles: Mac 13 pt `body` for rows; `subheadline` for the status line and quantity; `title` bold for the opened item's name. Three sizes a screen (AD-151, AD-175).
- Spacing: 4/8/16/24; window margins 20 pt (AD-183).
- Controls: `.regular` control size.

## Layout (macOS only)

- `NavigationSplitView`. The sidebar holds the pantry grouped in three sections, Fridge, Freezer, Cupboard, each sorted soonest-to-expire first. A row: name, then the status line ("Expired", "Expires today", "Expires tomorrow", "Expires in 5 days"), the quantity trailing in secondary text.
- Detail pane: plain, no cards (AD-170). The name once as the heading, the status under it, then a columns form (`.formStyle(.columns)`, right-aligned labels) of Location, Quantity, Expires (full date), Note, at a readable width of 560 pt (AD-168, AD-169).
- Add: the pane becomes the new item's columns form (name, location radio group, quantity, expiry date field, note) at 420 pt wide, not an iOS grouped Form. The window title says "New Item" once.
- Toolbar: Add Item (+) always; Used Up, the one prominent action, on an opened item; Cancel and Add to Pantry (prominent, default action) while adding (AD-173). Menu bar: Add Item ⌘N, Add to Pantry ⌘S, Item > Used Up ⌘⌫ (AD-174). Rows have a context menu with Used Up (AD-181).
- States: loading says what it loads; failure says what happened with Try Again; denied asks for access; empty invites the first item. Each fills the pane (AD-187, AD-193, AD-194). A long name wraps; many items scroll (AD-190).
- Add to Pantry stays enabled at rest; a blank name is answered beside the field (AD-196).

## The one bold place

The status line: red for expired, amber for the next two days. Nothing else on screen is colored (AD-148).

## Sample content

`Sources/PantryApp/Sample.swift`: a real week's food, expiry counted from a fixed reference day so captures never drift (AD-188, AD-189).

## Reviewed against the brief and the catalog

- The starter's to-do checkmark as the bold place became the expiry status, which is what this app is for.
- A sheet for adding was dropped for a pane form: the host draws the window, and the pane keeps the list visible beside it.
- The detail is read-only facts in a columns form rather than editable fields, so Used Up is the one action.
