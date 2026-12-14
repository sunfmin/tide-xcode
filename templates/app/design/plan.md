# Design plan

The app's design, decided before its screens are built (`tide-xcode help design`, "The design plan"). It is the project's: rewrite it for the app before its first screen, review it against the brief and the catalog, and keep it true as the screens change. This one is the starter's, a short to-do list.

## Brief

A personal to-do list: see what is left, add a thing in a few keystrokes, rename it, tick it off. One feeling: calm. Nothing on screen competes with the list.

## Tokens

- Tint: the design system's `accent`, on every interactive element and nothing else (AD-159). All other colors are the system's semantic ones, so dark mode and increased contrast follow on their own (AD-182).
- Type roles: the platform's text styles, no custom sizes. iOS: large title on the list, `title3` semibold for the item's title on its own screen, `body` for rows. Mac: 13 pt `body`, `title2` semibold for the opened item's heading (AD-175). Three sizes a screen at most (AD-151).
- Spacing: the design system's 4/8/16/24 scale; the Mac window's margins 20 pt, related controls 8 pt (AD-183).
- Controls: 44 pt targets on iOS; on the Mac `.controlSize` decides, never 44 pt.

## Layout

- iPhone, and an iPad at compact width (Slide Over, a narrow Split View): one navigation stack. The list is one inset grouped list on one grouped background, with no band of another color above it (AD-161, AD-162). Its last row adds an item: a leading accent plus, then the field. A large title on the list alone; the opened item's screen has an inline bar and says the title once, in its own editable field, with Save in the bar (AD-143, AD-158).
- iPad at regular width: a `NavigationSplitView`, both columns shown in either orientation, as on the Mac (AD-164: an iPad is not a big iPhone). The sidebar holds the items and, after them, the new item's field, and widens at the accessibility text sizes so a title's words stay whole; its bar holds Add, a `+` at full strength and in view however long the list (AD-196). The opened item's form fills the pane beside it, with Save in its bar. The list's states fill that pane, as on the Mac; an empty list's pane offers Add Item.
- macOS: a `NavigationSplitView`. The sidebar holds the items, which are the navigation. The detail pane is plain, with no cards and no grouped form: the opened item's title is its heading, edited in place on a field's faint fill, at a readable width of at most 560 pt. The toolbar holds the global actions: the new item's field, 240 pt wide and never the window's width, with Add, and Save, the one prominent action (AD-166, AD-168, AD-170, AD-173). Each toolbar command is in the menu bar with its shortcut: Add Item ⌘N, Save ⌘S, and Mark as Done or Not Done ⇧⌘D (AD-174).
- States: loading says what it loads, and a failure says what happened and offers Try Again. Denied says what it accesses and why, then asks for it, and an empty list invites the first item (AD-187, AD-193, AD-194). In the stack each sits on the list's grouped background, so the screen keeps its base from state to state; in a split view (the Mac, a regular-width iPad) each fills the plain pane, as "No Item Selected" does, and the sidebar keeps its list's background. A long title wraps; many items scroll (AD-190).
- Primary actions stay enabled at rest. A blank Add or Save says beside its field what it lacks (AD-196).

## The one bold place

A done item's check: a filled circle in the accent. Everything around it stays quiet (AD-148).

## Sample content

`Sources/<Name>App/Sample.swift` holds every sample the previews, scenarios, captures and store screenshots show: plausible items a person would write, a long title and more items than a screen holds (AD-188, AD-189, AD-190).

## Reviewed against the brief and the catalog

What the review changed from the first draft, kept so the next review starts from it (AD-152):

- The inline "New item" field and Add button above the list, on a white band, became a row of the grouped list on iOS and the toolbar's on the Mac.
- The detail's title, shown three times, is now said once.
- Add and Save, greyed out until typed into, are enabled at rest and say what they lack.
- The iPad's stretched iPhone stack became a split view at regular width.
- The Mac's stretched iOS column became a split view with a toolbar and menu commands; its detail became a plain pane, not a grouped form.
- The Mac detail's title, a plain heading that did not read as editable, sits on a field's faint fill, so Save has something visible to save.
- The iPad's only Add, a row whose field prompt read as disabled and scrolled out of a long sidebar, became the sidebar bar's `+`, and the empty pane gained Add Item.
- Developer-speak samples ("Review it on the host") became a person's to-dos.
