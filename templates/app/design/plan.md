# Design plan

The app's design, decided before its screens are built (`tide-xcode help design`, "The design plan"). It is the project's: rewrite it for the app before its first screen, review it against the brief and the catalog, and keep it true as the screens change. This one is the starter's, a short to-do list; its list and form are a starting point. Choose the main screen's shape from your app's content: a grid of pictures, a chart, a timeline, a calendar, one large value or a list, native components first.

First write, in Concepts, 3 to 5 concepts of your app that differ in kind, and build the one that wins. Then name, in Reference, the kind of screen it follows (`tide-xcode help screens`) and where it departs, and answer, in Layout, what your first screen shows and which of the starter's habits you keep, each with your app's own reason: the reasons below are a to-do's.

## Brief

A personal to-do list: see what is left, add a thing in a few keystrokes with a note if it needs one, rename it, tick it off, delete it. One feeling: calm. Nothing on screen competes with the list.

## Concepts

Before the layout, 3 to 5 concepts that differ in kind, each built around another thing, each naming the same eight fields, compared in pairs, each pair in both orders by a call that wrote none of them (`tide-xcode help design`). An app of another subject writes its own: these are a to-do's. Once the Brief is your app's, each concept also names `- Sketch: `design/sketches/<letter>.png``, its first screen drawn before the pairs are judged on words and sketches, `- Picked: …`, `- Dropped: …` and `- Opens: …`; and a line `Finish: …` stands before `Judged by:` (`tide-xcode help concepts`).

A. A paper list on the fridge.
- Copies: a paper list's lines, written down as they come, struck through when done.
- First screen: what is left, the to-dos' own words, as a to-do's subject is its words.
- Visual: none of its own; the words, a line through a done one.
- Colour: the accent marks what can be done, a done check filled with it.
- Type: a large title and body, two sizes, no numerals to tick.
- Signature interaction: a tap on the check ticks it off at once, undone by tapping again.
- Core tasks: see what is left, add a thing, tick it off, rename it, delete it.
- Follows: Reminders, its inset grouped rows and the one `+` in the bar.

B. A heat map of what is urgent.
- Copies: a triage board, the most pressing thing at its top.
- First screen: the list as bands of colour, the most pressing on top and hottest.
- Visual: each row's colour, from red at the top to yellow at the foot.
- Colour: heat says a to-do's place in the order; it changes as rows are moved.
- Type: one size, bold, the words alone on each band.
- Signature interaction: a row dragged right is done, with a tick of haptic; pulled down, the list opens a new row.
- Core tasks: put a thing in its place, add one, finish one.
- Follows: Clear, its gestures and its rows of colour.

C. The next step alone.
- Copies: a deck of index cards, the top one in hand.
- First screen: the one to-do to do now, at a title's size, the rest a count under it.
- Visual: the stack of what is left as the edges of cards behind the one.
- Colour: the accent on the one card's Done, nothing else tinted.
- Type: a title, body and a footnote, three sizes.
- Signature interaction: Done slides the card off and the next rises, with a soft haptic.
- Core tasks: see the next thing, do it, skip it, add one.
- Follows: Crouton's cooking mode, its current step alone at reading size.

Judged by: a fresh model call for each pair and order, which wrote none of them and was told nothing but the brief and the two, under shuffled letters, not which the author prefers.
- A against B: A, then A. B's loud bands of heat compete with the list, against "calm", and it has no rename, delete or note.
- A against C: A, then A. C shows one thing at a time, hiding what is left, and has no rename or delete.
- B against C: C, then C. C's one card is calm with one accent; B's red-to-yellow bands and drag gestures are loud.

A wins both its pairs, the starter, built.
- B lost: its colour is the only sign of order, which no grayscale or colour-blind reader gets, and its gestures have no control to find them by; a to-do list's order is seldom its point.
- C lost: it hides what is left, which a person opens a to-do list to see, and a skipped thing slips out of sight.

## Core tasks

The core tasks of the concept that won: what a person comes to the app to do, three to five, in their words, each ending in the scenario that shows it. Name your subject's before any screen is built: a field guide's are browse by season, identify, compare look-alikes; a yogurt timer's start a batch, watch it, be told it is set. The manifest's core flows are their scenarios.

The starter's flows below are a to-do's, to delete, not to keep: `tide-xcode check` refuses a plan of another subject whose tasks are still these, or whose app's scenarios are still exactly the starter's, and while its sources or tests keep the starter's editor sheet, undo bar or `recovered` with no core task naming them: delete those, and build your tasks in their place.

One of them is the winning concept's signature interaction, `Signature interaction: ` first, in a scenario of the app's own that performs it. `check` refuses it in a starter's flow, which performs no app's signature, and a plan of another subject without one.

A scenario ends on one state, so its captures show the after alone: name in `from `…`` the scenario whose state it starts from, and the reviewer reads the two scenarios' captures together, the before and the after, as a mala counter's `- Signature interaction: a tap on the disc counts one bead, the numeral rolls from 71 to 72, from `list-loaded`: `count-bead``.

- Add a thing in a few keystrokes: `add-item`
- Rename it: `edit-item`
- Signature interaction: tick it off at once, a tap on the check, undone by tapping again, from `list-loaded`: `complete-item`

## Starting points

What differs between the people who open the app and changes what they must do, and how each core task ends from there (`tide-xcode help starting-points`). Write your app's before its screens: `tide-xcode check` refuses a kind of difference left unsaid, and a core task with no end from a start.

- Start: nothing kept yet [return]: a first open, or a list worked down to nothing.
- Start: the list does not load [network]: the service that keeps it does not answer.
- Does not matter [device, system, installed, allowed, account, connected]: every display adds, renames and ticks with controls of its own, and a to-do needs no permission, account, accessory or second app.
- Pairs left out: nothing kept yet while the list does not load, as the failed load is met first and asks the same.
- From nothing kept yet, `add-item`: a way through, Add Item stands under "No Items Yet", `list-empty`.
- From nothing kept yet, `edit-item`, `complete-item`: another way, there is nothing to rename or tick, so the screen offers the first item, `list-empty`.
- From the list does not load, `add-item`, `edit-item`, `complete-item`: refused, "The server didn’t answer. Check your connection and try again.", Try Again under it, `list-failure`.

## Assumptions

What a core task needs that nobody has seen work, each with what breaks if it is false, the cheapest trial that settles it and what the app does instead (`tide-xcode help assumptions`). Write your app's before its screens and try the first that `tide-xcode inspect` lists before building on it.

- Nothing assumed: every part is the system's own, seen working in this starter on each platform it targets.

## Tokens

- Tint: the design system's `accent`, on every interactive element but a delete, and nothing else (AD-159), lighter in dark mode so it reads as text there; `accent.fill` under white, on a prominent button, a selected row and a switch that is on (`.tint(DesignTokens.Colors.accentFill)` on its `Toggle`, whose knob is white), as no one dark-mode value does both (AD-075). All other colors but the quiet text's are the system's semantic ones, so dark mode and increased contrast follow on their own (AD-182).
- Quiet text (`text.secondary`: a done item's title, a state's description, on iOS an empty title's prompt, the header and footer of a List or Form section once a screen has one) is a grey of the app's own, 4.5:1 and more on every surface, the sidebar's glass among them, where the system's `secondaryLabel` is 3:1 and less.
- Type roles: the platform's text styles, no custom sizes. iOS: large title on the iPhone's list, the sidebar's own small one on the iPad (AD-158), `title2` bold for the item's title heading its own page, `body` for rows and its note. Mac: 13 pt `body`, the opened item's title the window's (AD-175). Three sizes a screen at most (AD-151).
- Spacing: the design system's 4/8/16/24 scale; the Mac window's margins 20 pt, related controls 8 pt (AD-183).
- Controls: 44 pt targets on iOS, where a List sizes its own rows, past that already; on the Mac `.controlSize` decides, never 44 pt.

## Layout

- First screen, once it has content: the list of to-dos, each row its title and its check; a to-do's subject is its words, and what is left is what a person comes for. On a regular-width iPad and the Mac it is the split view's sidebar, 280 pt wide, as rows of words read in a column that narrow; a drawing, a grid or a chart would take the wide place instead, its opened item in an inspector (`tide-xcode help design`).
- Kept: the check, as a to-do is done or not, and ticking it off is the app's one daily act. A check says done and nothing else: an app of another subject drops it from the row, or, where marking is its daily act, says on the screen what the mark means (a section's header, a word by the control).
- Kept: the line through a done title, as a done to-do is gone from what is left to do. Where done means something else (a hive inspected, a set swum, a book read), the item is not gone: say what done means there before keeping the line.
- Kept: the empty pane beside the list, "No Item Selected", on a regular-width iPad and the Mac, as no one to-do is the one a person comes for, so no item is opened first. It holds no more than that: never the rows again, nor a count of them blown up to fill it (AD-164).
- Kept: the opened item read as a page, its title, Mark as Done and its note, as a to-do's note is what its row leaves out (AD-147). An item with facts, a state or a history (a batch's temperature and time left, a mushroom's look-alikes) shows those where the note is.
- Adding and editing, everywhere: a plain `+` in the list's bar (the Mac's toolbar) opens the editor, a sheet, on a new item, the cursor in its title; Edit in the opened item's bar (on the Mac under its box, and Edit Item ⌘E) opens it on that item, as Contacts and Reminders' details do. The sheet holds the title and the note, Cancel, and Add or Save, which apply them; nothing reaches the list before. Add and Save are enabled at rest: pressed with no title, the sheet stays and says "Give the item a title." (AD-196). It is not swiped away, which would drop what was typed unasked.
- The sheet's name (New Item, Edit Item) heads its form on the iPhone and iPad, whole, as between Cancel and Add a bar cuts a longer locale's words at the accessibility sizes; the bar takes it once that has scrolled out, as the opened item's does.
- Ticking, from the list: on the iPhone and iPad a row's check is a control of its own, 44 pt to tap, a toggle VoiceOver reads as done or not done whatever row is open, and the rest of the row opens the item. On the Mac the sidebar is navigation: the selected row is ticked from the Item menu, any row from its context menu (AD-176, AD-181).
- Deleting, at once and undone rather than confirmed (AD-054, AD-198, AD-199): a swipe on the iPhone's and iPad's row, and a trash in the opened item's bar for whoever does not swipe (AD-079); on the Mac the Delete key on the selected row, Delete Item in the Item and context menus, and a button under the item's box. In the opened item it is in the label's color on every platform, as the trash in Photos' bar is, not the accent, which marks what to do next, nor red, which is too loud for a calm app where Undo takes the deletion back; red is for the swipe and the context menu.
- Undoing a deletion: a bar says "Item Deleted" and offers Undo until the next thing done, with a hairline edge, as a row's and a sidebar's own color is the bar's. No row shows behind or past it: on the iPhone it is at the list's foot, on the list's ground; in a sidebar it stands beside the list, under it on the iPad, a hairline where the rows end, and over its first row on the Mac, whose window's foot holds no control (AD-019); the system's Undo takes back each deletion in turn, and redoes it, after that too (AD-062, AD-063).
- iPhone, and an iPad at compact width (Slide Over, a narrow Split View): one navigation stack. The list is one inset grouped list on one grouped background, with no band of another color above it (AD-161, AD-162). A large title on the list alone, `+` in its bar; the opened item's screen has an inline bar, Edit and the trash in it, and says the title once: as the page's heading, whole, and in the bar once that has scrolled out, as Contacts does (AD-143, AD-158). Scrolled, all ends at the bar, so nothing is read through its buttons (AD-012); at rest it has no band.
- iPad at regular width: a `NavigationSplitView`, both columns shown in either orientation, as on the Mac (AD-164: an iPad is not a big iPhone). The sidebar holds the items, `+` in its bar, in view however long the list, beside the small title iPadOS gives a sidebar, which draws no large one. It widens from 280 pt to 420 at the accessibility text sizes so a title's words stay whole; the opened item reads as a page in the pane beside it, its column 552 pt wide and centred, the pane's ground around it, as Mail's reading pane is. The list's states fill that pane, as on the Mac.
- macOS: a `NavigationSplitView`. The sidebar holds the items, which are the navigation; `+` is the toolbar's, over it, and no field is (AD-166, AD-173). The opened item is a grouped form of text, its status and its note, at most 552 pt wide and centred (AD-168, AD-170); the window's title is its title.
- The Mac's window opens at 880 × 560 pt (`window` in `design-system.json`): the sidebar, the form at its full width, and some fifteen items. With more room the list shows more items and the form keeps its width: a note reads no better in longer lines, so the window opens small rather than fill a screen. It goes no smaller than keeps both columns whole, 360 pt for the form beside the sidebar.
- macOS, its commands: the opened item's, Delete Item at one end, Edit and Mark as Done at the other, are buttons under the last box, not in one of their own (AD-147, AD-071). Each is in the menu bar with its shortcut, disabled while the sheet is open: Add Item ⌘N, Edit Item ⌘E, Mark as Done or Not Done ⇧⌘D, and Delete Item ⇧⌘⌫ (AD-174, AD-089).
- The Mac window's title names the opened item, and the list, "Items", with none open (AD-177). The system shows it over the pane and in the Window menu, Mission Control and the Dock, so no text in the pane says the name again (AD-143).
- States: loading says what it loads, and a failure says what happened and offers Try Again. An empty list invites the first item with Add Item (AD-187, AD-193, AD-194). In the stack each sits centred on the list's grouped background, in place of the list, so the screen keeps its base from state to state; in a split view (the Mac, a regular-width iPad) each fills the plain pane, as "No Item Selected" does, its lines in a 552 pt column, and the sidebar keeps its list's background. A long title wraps; many items scroll (AD-190).
- No denied state: the items are the app's own, which no permission guards, so Settings has no switch to send anyone to. A screen that reads what the system guards (photos, location, calendars) has one, naming it as Settings does.
- Primary actions stay enabled at rest (AD-196): `+` asks for nothing first, and the sheet's Add and Save say what they lack. Where there is no list to add to (loading, failed) the `+` stays in its bar, disabled, so neither it nor the title moves as loading ends (AD-004).
- A row's text starts every line at one edge, at each text size: after the check, and at the accessibility sizes under it, the check alone above the text. There the system's own row wraps a title back under the check, and a title kept beside it would lose about a quarter of the iPhone's width, where a long word can break.

## Reference

Follows: a collection, as rows of words (`tide-xcode help screens`, A collection), as Reminders and Notes keep theirs.

- Takes: rows of body text, one line at 52 pt on the iPhone's inset grouped list at a 16 pt margin, each carrying a check and a title, nothing trailing; the Mac's at 13 pt in a 280 pt sidebar; a large title over the iPhone's list and one `+` as the first view's only other choice.
- Departs: no picture leads a row, as a to-do's subject is its words; the opened item is text in a column at most 552 pt wide, its title, its state and its note, as a to-do has no other facts.

## The signature

The one element that shows the app's subject rather than names it: which screens hold it, what it looks like with no content yet, at the largest text size and in dark. Or "None, because …".

None, because a to-do's subject is its words: a picture or a chart beside them would say nothing they do not, and the app is better as a plain list. The one thing that stands out is a done item's check, a filled circle in the accent, as in any list with checks; everything around it stays quiet (AD-148).

## Preferences

Where good designers split, the app's choice, recorded and never judged right or wrong by the review (`tide-xcode help design`, The two tiers): how dense its screens are, light or dark first, decorative or utilitarian, one primary action or many features.

- Density: airy, a few to-dos at a time with room around each, as what is left matters more than how much.
- Appearance: light and dark alike, the system's.
- Utilitarian, not decorative: no picture or texture behind the list.
- One primary action, adding a to-do; ticking off is each row's own.

## Sample content

`Sources/<Name>App/Sample.swift` holds every sample the previews, scenarios, captures and store screenshots show: plausible items a person would write, a long title and more items than a screen holds (AD-188, AD-189, AD-190).

How much a person has after some months of use, which `list-loaded`, the first picture, and the store's screenshots show: a few open to-dos, three, one of them done, as a to-do list is worked down as it grows. A bookshelf or a garden would have dozens; three would show an app somebody has just installed.

`list-many` holds more than the largest screen it is drawn on holds at the base text size, so its captures show the list scroll: thirty, past the 13-inch iPad's sidebar of about 22 rows and the Mac window's 15 (`many_fits`).

## Reviewed against the brief and the catalog

What the review changed from the first draft, kept so the next review starts from it (AD-152):

- The inline "New item" field and Add button above the list, on a white band, became a row of the grouped list on iOS and the toolbar's on the Mac.
- The detail's title, shown three times, is now said once.
- Add and Save, greyed out until typed into, are enabled at rest and say what they lack.
- The iPad's stretched iPhone stack became a split view at regular width.
- The Mac's stretched iOS column became a split view with a toolbar and menu commands; its detail became a plain pane, not a grouped form.
- Adding by typing a title in the toolbar's field (the Mac) or the list's last row (iOS), and a Save, the loudest control in the Mac window, on every opened item, were a web form's: Add became a plain `+` that opens the new item with its title to type, edits apply as made, and the Mac detail became a grouped form with one value column (ADR 0029).
- Developer-speak samples ("Review it on the host") became a person's to-dos.
- The opened item, a title in a field and Mark as Done with the pane blank, a 350 pt column at the top left of an iPad's pane, became a page read, its title, Mark as Done and its note at a readable width centred in the pane; its editing, and adding, a sheet (ADR 0087).
