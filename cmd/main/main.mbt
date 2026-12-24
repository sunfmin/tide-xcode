///|
/// Who runs a command: the agent.
let by_the_agent : String = "Run by the agent"

///|
/// Who runs a command: the agent, for every UI change, before it lands.
let for_each_change : String = "Run for every UI change"

///|
/// The binary's commands, each answering its help.
#derive(Eq)
enum Command {
  Doctor
  Reviewer
  Starts
  Reconsider
  New
  Inspect
  Upgrade
  Version
  Check
  Clean
  Measure
  Host
  Release
  Add
  Guidance
  Tokens
  Evidence
  Review
  Webdriver
  Live
  Service
  Help
}

///|
/// The help's own topic on design guidance and review.
let design_topic : @help.Topic = @help.Topic::new(
  "design",
  (
    #|Apple's design guidance, offline, and the independent review every UI change passes before it lands.
    #|
    #|## The catalog
    #|
    #|`tide-xcode` carries a catalog of {const:entries} entries paraphrasing Apple's Human Interface Guidelines, App Review Guidelines and developer documentation, and taste guidance (`tide-xcode help taste`), from {const:pages} pages. Each entry has a stable id (`AD-` and three or more digits, never reused for another meaning), its group and topic, the platforms it applies to, the first release when its source names one (`since`, else `null`: recheck the source for each release), its kind, its method, the guidance, how to gather its `evidence`, and its `source`: the page, under `https://developer.apple.com/` or for a taste entry one of the taste sources, its section and its licence. Run `tide-xcode guidance` to read entries, filtered.
    #|
    #|Its kinds keep three things apart:
    #|
    #|{table:kind}
    #|
    #|Its method says how evidence is gathered. It sets no severity: a rule does.
    #|
    #|{table:method}
    #|
    #|The platforms, as `--platform` takes them:
    #|
    #|{table:platform}
    #|
    #|## Taste
    #|
    #|Conformance is not enough: a screen can pass every rule and still repeat its title three times, grey out its main action, or stretch an iPhone layout across a Mac window. The catalog's taste entries (`--kind taste`) name what makes a screen good, so what tide-xcode builds has taste by default. Each says what it can be checked from, its `basis`:
    #|
    #|Each taste entry's basis, the sources it is taken from, and the entries by platform: `tide-xcode help taste`. `tide-xcode guidance --kind taste` answers them filtered.
    #|
    #|## The design plan
    #|
    #|Before the first screen is built or rebuilt, write the app's design plan in `design/plan.md`, which `new` starts from the starter's own and never rewrites. In a page, it names the brief and the one feeling the app gives; its tokens: the tint, the type roles and the spacing scale; the layout on each platform: on the Mac a split view with sidebar, content and toolbar, commands in the menu bar, fields of a readable width, no cards in the window, what size its window opens at (`window` in the design system, below), the least size that keeps its columns whole, and what the main content does with more room: it grows (a drawing, a chart, a grid, lanes), it shows more, or it keeps its size and the window opens smaller, as a list or a form that stays narrow may; on iOS and iPadOS one grouped background, a large title on top-level screens alone, the title said once, a form's confirmation the one prominent action enabled at rest, a list's create button a plain bar `+`; every state a screen shows: empty, failed, long text, many items; the app's signature, below; and where the sample content lives, one file of what the app's users would really write, in each locale what a person there writes, never the source's translated word for word: their names, shops and dishes (`Sample.xcstrings`); how much a person has after some months of use, which the loaded list, its first picture and the store's screenshots show (a few for a to-do list, dozens for a bookshelf), and more items than the largest screen it is drawn on holds, which `many_fits` asks of `list-many`. Then review the plan against the brief and the taste entries (`tide-xcode help taste`): change each choice that is only a default, and keep, under its own heading, what the review changed. Build the screens to the plan, and critique each capture against it before `review request`.
    #|
    #|The plan's `## Preferences` records the choices good designers split on, which no review judges: how dense its screens are, light or dark first, decorative or utilitarian, one primary action or many features. Say each, for this app, with its reason.
    #|
    #|Before the plan settles a layout, it writes 3 to 5 concepts under `## Concepts`, which differ in kind, not in look: another thing the first screen is built around, another analogy, another way to do the core act. Two concepts with one first screen and other colours are one. A model's first concept is the one every model draws, no later critique lifts a bland one, and the concepts are where the app is made other than the starter. How they are taken, sketched and judged, step by step: `tide-xcode help concepts`, read before you write one. In short: fresh calls name first screens and pick three, told nothing of which are yours; each is written in the same fields and sketched to one finish, each checked by a fresh call; then fresh calls judge the pairs in both orders, and only then is the winner built. `check` refuses with `bad_project` a plan that lacks a field, a sketch, the finish check or a pair. The reviewer reads them: a plan with fewer than three, with concepts that share one first screen, or with no reason why each lost, is a `review`, AD-152.
    #|
    #|The plan names, under `## Core tasks` and before any screen, what a person comes to the app to do: three to five tasks in their words, each line ending in the scenario that shows it, `- Tell what I am holding: `identify``. They are the subject's, never the starter's add, rename and tick off: a field guide's are browse by season, identify, compare look-alikes; a yogurt timer's start a batch, watch it, be told it is set. They are the core tasks of the concept that won (`## Concepts`, above). One of them is its signature interaction, `- Signature interaction: <what it does>, from `<before>`: `<scenario>``, in a scenario of the app's own that performs it, never a starter's flow. A scenario ends on one state, so its captures show the after alone: the line names in `from `…`` the scenario whose state the interaction starts from, and the reviewer reads the two scenarios' captures together, the before and the after (`- Signature interaction: a tap on the disc counts one bead, the numeral rolls from 71 to 72, from `list-loaded`: `count-bead``; a knot's guide, from `knot-opened`: `first-tuck``). The scenarios come from them, the starter's to-do flows deleted where the app has no use for them, and so do the manifest's `core_flows`: these scenarios and no others. `check` holds the plan to it before it builds anything, refusing with `bad_project` a plan without the section, a count outside three to five, a task naming no scenario or one no source declares, a core flow off the tasks or a task in none, and, once the Brief is the app's own, the starter's tasks or exactly the starter's scenarios still kept (ADR 0082), a signature interaction missing from the tasks or performed by a starter's flow (ADR 0091), and any of the starter's editor sheet (`new-item`, `add-item`, `edit-item`), undo bar (`delete-item`) or recovery (`recovered`) left in the sources or tests while no core task names its scenarios, nor a scenario of any name whose steps send what opens or uses it (`.add` or `.edit` the sheet, `.delete` or `.undoDelete` the bar): delete its scenarios, screens, reducer cases and tests, and build the app's own tasks in its place; the list's states stay (ADR 0093). Each flow's tests are a file of its own in `Tests/<Name>AppTests/`, deleted whole with it: the editor sheet's `EditorTests.swift`, the undo bar's `UndoTests.swift` (and of `StarterListTests.swift`, where a sidebar keeps it, the tests named for `UndoBar`), the recovery's `RecoveryTests.swift`. The to-do's tick is none of those flows, and `check` refuses none of it, but an app whose items are not ticked (a log, a reference, a plan, a tool of one value) deletes it: `Item.done`, the `toggle` action and its reducer case, the `complete-item` scenario, the row's circle and the opened item's Mark as Done, and its tests, `TickTests.swift`, whole. `ScenarioTests.swift` holds none of them and passes unedited without them, and no other test sends a tick, but `StarterListTests.swift`'s `TickableRow`, which goes with the sidebar. The view the signature's action changes carries its own feedback on the state it changes: a `.sensoryFeedback(_:trigger:)` on that state and an animation of it (`.animation(_, value:)`, `withAnimation`, `contentTransition`, `matchedGeometryEffect`), so the chart does not swap in one frame. A trigger or value counts when it names a state field the action's reducer case reads or sets (`state.span = span`, `span`) or a field it changes on an item, assigned or by one of Swift's mutating methods (`items[index].days = 0`, so `trigger: item.days` on the item's own view counts; `items[index].done.toggle()`, `item.done`, as with `insert`, `append`, `remove`, `removeAll`, `sort`; through an optional, `items[index].quote?.agreed = true`, `quote` and `agreed` do); `withAnimation` counts around the action too; `check` warns, naming the scenario and what it lacks, when the sources hold neither on it, and a plan line `No haptic, because …` answers the haptic (ADR 0096).
    #|
    #|The plan names, under `## Starting points`, from where people start who are not set up as you were told: the device and its role, the system, what is installed or allowed, the account, the network, what else is connected, a first open or a return. Each that matters ends every core task in a way through, another way, or a refusal in the app's words. An app that syncs photos says what a person with no account meets, not a spinner; one that drives a lamp, what it says when the lamp is off or paired to another phone; one on a wall tablet and a phone, which first screen each opens. Write them before any screen, then run `tide-xcode starts .`: a fresh call names those you did not answer. The form, and a project `new` did not write: `tide-xcode help starting-points`.
    #|
    #|The plan lists, under `## Assumptions`, what a core task needs that nobody has seen work: that a keyboard's app can open its page of Settings, that a plant is named right from a photo, that a lamp answers two phones. `tide-xcode inspect .` lists them; try the first before building a screen on it. Only the real thing settles one, or the owner's word. When one fails, or its approach meets a second fault, stop mending: `tide-xcode reconsider .`. The form: `tide-xcode help assumptions`.
    #|
    #|Before writing it, read `tide-xcode help screens`: how good shipped apps lay out each kind of screen (a log, a collection, a collection of words, a plan of a place, a reference, a tool of one value, a conversation, an opened item, a form), in measured numbers. The plan's `## Reference` names the kind its first screen follows, the numbers it takes (how many things the first view shows, the type, the rows, the spacing, what the iPad's and the Mac's width hold), and each departure with its reason in the app's words, a line `- Departs: …` apiece naming the number it departs from; the reviewer reads the same. `review check` measures some of them on the first screen's captures (the rule `reference`, among the rules below): a departure it reads names the number in its words (`things`, `lines`, the `readout`'s `size`, the `Mac`'s or the `iPad`'s window).
    #|
    #|The plan names the app's signature under a heading of its own, `## The signature`: the one element that shows the app's subject rather than names it, such as a pot's photo or glaze swatch, a fermentation's days as a ring, a week's lunches as a week. It is the one memorable place (AD-148); everything around it stays quiet. Say which screens hold it, and what it looks like with no content yet, at the largest text size and in dark. Where its parts open, each says so on every display (`tide-xcode help screens`, The parts of a drawing), and where a press on one does something, words on the screen say what (`tide-xcode help screens`, The acts of a drawing). Where it marks what is gone or free, the mark is a lack and words say how many are left (`tide-xcode help screens`, What is gone from a drawing). Where it may grow longer than its window, say which place it opens at (`tide-xcode help screens`, Where a long drawing opens). What any app could show, a check, a stock symbol or the accent color, is none. "None, because …" is a valid answer for an app that is better as a plain list, as the starter is. The reviewer reads the plan: a signature named and not drawn, or a plan with neither a signature nor a reason for none, is a warning to correct or explain.
    #|
    #|The starter's list and form are a starting point, not the shape of every app. The plan chooses the main screen's shape from the content: a grid of pictures, a chart, a timeline, a calendar, one large value, or a list. Native components come first (`LazyVGrid`, Swift Charts, `Gauge`, `Grid`), a drawing of the app's own only where none shows the subject, true to the numbers written on it (`tide-xcode help screens`, The numbers of a drawing). Decoration that says nothing about the content stays out (AD-148, AD-150).
    #|
    #|A screen has a denied state only where it reads what the system guards, and the plan names the permission. The app's own records ask none: no switch in Settings turns them on, so a screen of them has no denied state, and neither has the starter. A screen that reads photos, the camera, the microphone, location, contacts, calendars, reminders, Bluetooth, motion or health data gets that state with the reading: `denied` in its state, a scenario `<screen>-denied` and the words it shows. They name the switch as Settings does, in the app's page there: Photos, Camera, Microphone, Location, Contacts, Calendars, Reminders, Bluetooth, Motion & Fitness, Health. The heading says that one is off ("Photos Access Is Off"), the sentence what the app does with it and where to turn it on, Settings, on the Mac System Settings, Privacy & Security; its one button, Open Settings (Open System Settings on the Mac), is an action the app's shell answers with `UIApplication.openSettingsURLString`, on the Mac `x-apple.systempreferences:com.apple.preference.security?Privacy_Photos` (`Privacy_Camera`, `Privacy_LocationServices`, …). The system asks once: the first read brings up its prompt, whose words are the Info.plist's usage description (`NSPhotoLibraryUsageDescription`, …), with no screen before it; an app that must explain first gives that screen one button, Continue (AD-104). Notifications are the push module's, which does all this (`tide-xcode help modules`).
    #|
    #|The plan's Layout says, in a line, what the first screen shows once it has content, and in a line each, which of the starter's habits the app keeps, with its reason in the app's own words: the check on every row, the line through a done item's name, and in a split view the empty pane beside the list. The check is asked again where a chart or drawing on the screen already marks the same thing, and where what it means is minor and needs a sentence to say. The check leads each row only in a to-do list, where done is what a check says. Another app drops it from the row, by default, and marks from the opened item, a swipe or the context menu; it keeps a leading control only where marking is its daily act, and then the screen says what the mark means (a section's header, "Found this year"; a word by the control), as the plan's reason is not on the screen. A leading control in every row whose meaning no label says is a `warning`, whatever the plan's reason. "Kept: a set is swum or not" is a reason; "as the starter's" is none, and so is a to-do's reason left in the plan of an app of another subject. The line through a name is a to-do's, where done means gone from what is left: an app that renames done (inspected, swum, read) says what its done means before it keeps the line. The reviewer reads the plan: a first screen that is the starter's list, with no reason given for keeping it, is a `warning`, as a missing signature is.
    #|
    #|On a regular-width iPad and the Mac the content decides which side of the window gets the room: rows of words go in a split view's sidebar, the opened item in the pane beside it, the starter's layout; a drawing, a grid or a chart takes the wide place, the window's width; what it opens goes in an `.inspector` beside it, or, a drawing's part, in the drawing itself (`tide-xcode help screens`, The opened part of a drawing). Before the first wide screen, read `tide-xcode help layout`: a chart beside its list, an opened item read before it is edited, the starter's `wide` and how a screen gains it, the Mac's Close, a grid that fits its room (`Fit`), content too short to fill it, the pane before a row is chosen, the Mac's detail, and iPhone Duo's two displays.
    #|
    #|## The design system
    #|
    #|Before any screen is built, the project declares its design system in one JSON file, `{"kind": "tide-xcode.design-system", "version": 1, …}`, and `tokens check` holds it to the rules below; `upgrade` writes from it the SwiftUI the views read every color, font, spacing, control size and animation from. `review` refuses to judge screens on a design system with an error. Its fields:
    #|
    #|- `platforms`: those it is built for, of `iOS`, `iPadOS`, `macOS`.
    #|- `variants`: what every screen's evidence covers: `locales` (the development locale first), `appearances` (`light` and `dark`) and `text_sizes` (SwiftUI's `DynamicTypeSize` names: `large`, the default, and an accessibility size such as `accessibility3`; on iOS and iPadOS alone, as macOS has no Dynamic Type and a Mac screen keeps `large`).
    #|- `colors`: `{"<name>": {"light": "<color>", "dark": "<color>"}}`, each value a fixed `#RRGGBB` or a system color by its UIKit name, which adapts to dark mode and increased contrast as Apple's own views do (AD-021, AD-022): {const:system_colors}. The Swift names the system color, AppKit's twin on the Mac (`label` is `labelColor`; `systemGroupedBackground` the window's background; `tint` the accent). `check` and `review` judge a system color at its value on each declared platform, as read from iOS 27.2 and macOS 27.2.1, a translucent one over its background. `systemGray4` is the grey iOS fills a List's selected row with (ADR 0076), #D1D1D6 in light and #3A3A3C in dark on an iPad's List; on a sidebar at regular width (an iPad's, the unfolded iPhone Duo's) it is drawn over the sidebar's glass, measured #EBEBEB in light and #4C5154 in dark, and a pair on it is judged on every one of them, the least; on the Mac it is AppKit's unemphasized selection, #DCDCDC and #464646. A color drawn on a selected row, such as a fault's red on its job line, is drawn on that grey: declare it, `"surface.selection": {"light": "systemGray4", "dark": "systemGray4"}`, and the pair `{"foreground": "fault", "background": "surface.selection"}`, or `tokens check` passes what `review check`'s `contrast` fails on every selected row (the trial Peal's `#FF7E71` reads 4.58:1 on the iPad's grey but 3.24:1 on the glass's). A name is lowercase-led parts of letters and digits joined by `.`; `text.primary` is `DesignTokens.Colors.textPrimary`. `accent` is the app's tint, drawn as text and symbols; `accent.fill` is what white sits on, a prominent button, a selected row or a switch that is on (`.tint(DesignTokens.Colors.accentFill)` on its `Toggle`: the root's `accent` is too light in dark mode under the white knob), and is `accent` when left out. In dark mode no one value does both at 4.5:1 on a grouped row, so declare both. A drawing's dark colours are chosen part by part (`tide-xcode help screens`, The colours of a drawing in dark).
    #|- `contrast`: the text and background pairs the views use, `[{"foreground": "<color>", "background": "<color>", "text": "<type>"}]`, each judged in both appearances. `text` names a token of the system's `typography`, the size and weight the pair is judged at, and none else: a new project declares {const:starter_typography}, so a seat's mark in footnote bold (`help screens`) names `footnote`; a size of another text style, `callout`, is a token added to `typography` first. Left out, the pair is judged at `body`. Only a declared pair is judged: declare `accent` as a foreground on each surface it is drawn on.
    #|- `typography`: `{"<name>": {"style": "body", "weight": "regular"}}`, a Dynamic Type text style, or `{"family": "<font>", "size": 13, "relative_to": "caption"}`, a custom font that scales with one. `weight` left out, a text style keeps its own (`headline` is `semibold`, the rest `regular`), and a custom font is `regular`.
    #|- `spacing`: `{"<name>": <points>}`. `motion`: `{"<name>": {"duration_ms": <ms>}}`.
    #|- `controls`: `{"minimum_target": <points>, "mac_control_size": "<size>"}`, each platform's: `minimum_target`, 44 or more, is the touch target on iOS and iPadOS; on the Mac a control's size is its `.controlSize`, one of {const:control_sizes} (`regular`, 24 pt tall, when left out), never iOS's 44 pt. `DesignTokens.Controls.size` and `minimumTarget` are the platform's.
    #|- `window`: `{"width": <points>, "height": <points>}`, whole points: the size the Mac app's window opens at, its title bar and toolbar in it; 1440 × 900 when left out. The app opens at it (`.defaultSize(DesignTokens.Window.size)` on its `WindowGroup`) and `evidence` draws every Mac capture at it, so a capture is the window a person gets. A Mac store screenshot stays 1440 × 900, as the App Store takes. Changing it changes every Mac capture's id. The least size is the views' own: `.frame(minWidth:minHeight:)` on the content. A Mac reopens a window at the size it was left at, so see the opening size with the app's saved state cleared (`defaults delete <bundle id>`).
    #|
    #|`DesignTokens.swift` and its test, `DesignTokensTests.swift`, are both written from this file: change it, run `upgrade`, and both follow.
    #|
    #|{table:token_rule}
    #|
    #|A locale whose script reads small (Tibetan) or has no bold (Khmer, Thaana, Tifinagh …) takes larger sizes, and one whose script has no serif (Armenian, Arabic, Thai …, and Chinese and Korean on iOS and iPadOS) loses a voice told apart by the serif alone; in one whose language draws a shared script its own way (Chinese, Japanese, Korean, Urdu, Bulgarian …) the root says the language what a person wrote is drawn in: `tide-xcode help scripts`.
    #|
    #|## Evidence
    #|
    #|`tide-xcode evidence <dir>` has each platform's own host (an iOS host for iOS and iPadOS, the macOS host for macOS) capture every scenario of the project in every variant the design system requires, at one source revision, and writes the evidence, `.build/tide/evidence/evidence.json`. Each capture is one screen in one state and variant: its picture, and the elements its host read from the rendered view and its accessibility tree, each with its role, words, colors and frame and what the host marks of it (cut, covered, overlapping). The rules read those elements, the reviewer the pictures. A scenario whose drawing failed (`uncovered`), whose capture does not show what it expects (`failing`), or a platform whose host captured nothing (`failed`) blocks `review check` until it is drawn. The evidence's format element by element, what a capture of a long screen holds (`beyond`), a live map's capture, and what a Mac sheet, alert, popover or menu captures with its screen: `tide-xcode help captures`.
    #|
    #|Name a control by `.semantic`, never a container. SwiftUI gives a container's identifier to each element inside it, over the element's own: a `VStack` named `.semantic("shed.chart")` holding buttons named `.semantic("\(item.id).bar")` makes every one of them `shed.chart`, so a finding about one cannot say which it means. A container that must be named keeps its children's IDs only as an accessibility container: `.accessibilityElement(children: .contain)` before its `.semantic`. `evidence` names each ID several elements of one capture share in `shared`, `[{"state", "id", "elements", "variants"}]`, `elements` the most of one capture that carry it: give each its own ID, or contain them. It blocks nothing. The IDs the system repeats by right are not named: a navigation bar's and its title's (`navigation-bar`, `navigation-title`), a stock control's `part`s, and an `image` named by the symbol it draws.
    #|
    #|## Severities
    #|
    #|{table:severity}
    #|
    #|The rules `tide-xcode` decides from the evidence alone, each with its severity: {const:rule_names}. What each holds and leaves is under its code in a topic `tide-xcode help rules` leads to; each finding's `fix` names it.
    #|
    #|### The two tiers
    #|
    #|The review holds a change to two tiers. The gate is craft: contrast, labels, cut words, targets, sizes and the rest of the rules above that are errors and warnings, where a rule or a reviewer judges reliably; a change passes it or is blocked. The bar is excellence, the moves of the apps the industry's top designers make and praise (Apple Design Award winners and those their designers name). It is measured where a capture's elements tell it, by the rules marked `Review, the bar`: each was run over every evidence file the QA trials kept, its findings marked true or false, before it shipped (`uv run scripts/spacing-marks.py <binary> --rule <rule>`, ADR 0085). Where no element tells it, it is asked: the rubric's questions of AD-220 to AD-226, AD-191 and AD-194 (the subject named from the first screen's top half with its title hidden, the physical thing the main screen imitates, a visual only this subject could have, every state told apart in grayscale, one tinted control, one hero, live numbers in fixed-width digits, copy of the user's situation, an empty state drawn for the app). A finding of the bar is a `Review` item, under `bar` in `review check`'s answer when a rule makes it: the owner weighs it, and it blocks nothing. What designers split on (density, light or dark, decorative or utilitarian, one primary action or many features) is neither tier: the plan's `## Preferences` records it, and no rule or reviewer judges it.
    #|
    #|## The review of a change
    #|
    #|In the directory of a project `tide-xcode new` wrote, with a reviewer (`tide-xcode doctor` names it, or says why there is none), and, when the project targets iOS or iPadOS, with an iOS simulator runtime installed in Xcode:
    #|
    #|1. `tide-xcode tokens check design/design-system.json` and `tide-xcode check .`: the design system and the build pass.
    #|2. `tide-xcode evidence .`: every scenario captured in every variant the design system requires; it answers `evidence`, the file it wrote, `revision`, the digest of the sources the hosts drew, and `findings`, what the rules find on the captures: correct every error before step 3.
    #|3. `tide-xcode review request --evidence .build/tide/evidence/evidence.json --base last --system design/design-system.json --revision <the revision evidence answered> > request.json`: the captures added or changed since the base, the last whole evidence a `review check` passed on (every one on the first review, with none passed), every rule's findings, the entries a reviewer judges, all sealed by a digest.
    #|4. `tide-xcode review run --request request.json > review.json`: `tide-xcode` starts the reviewer (below), fresh, with the request's verdict request alone on stdin, and records its verdict. From the second review of a change on, pass the record before it as `--last`: `tide-xcode review run --request request.json --last <the last review.json> > review.json`. Only this command writes a record; the author never does. While the request holds an error the rules found, it starts no reviewer and refuses with `rule_errors`, naming each.
    #|5. `tide-xcode review check … --record review.json --explanations explanations.json`, `…` the arguments step 3 took: whether the change passes, exit {const:blocked} when not. The design plan, `design/plan.md`, is read from the working tree at step 3 and again at step 5: leave it as it is from `review request` to `review check`, the next revision's notes too, or the record is stale, and `check` names the plan as what differs.
    #|
    #|When a rule's finding (an error, a `truncated` or `target_size` warning) has to be fixed, do not run steps 2 to 5 to see whether the fix holds. Correct every finding the review named, then confirm each on a draft of its scenario in the variants it fired in, `tide-xcode evidence . --scenario <scenario> --variant <variant>`, each option given again for more, a capture's id being `<screen>/<scenario>@<variant>`: it draws those alone and answers the rules' `findings` on them. Fix and draw the draft again until none you meant to fix is left, then run steps 2 to 5 once.
    #|
    #|While a screen is still being worked on, look at one platform first: `tide-xcode evidence . --platform macOS` draws the Mac alone, with no simulator and no wait for one, into `.build/tide/evidence.partial/evidence.json`. Steps 3 and 4 take that file as `--evidence`, with `--base last`, the last reviewed whole evidence, so a reviewer's first findings are corrected before the other platforms are drawn. It is never what a change passes on: step 5 is blocked, naming each platform left out, until step 2 draws them all and the whole evidence is reviewed.
    #|
    #|Once step 5 passes, that evidence is the next change's base, with no copy made: the next `evidence` moves it whole, its images with it, to `.build/tide/evidence.reviewed/`, which `--base last` reads. Only what changed since is reviewed again.
    #|
    #|Taste is judged in pairs, never scored alone (ADR 0020): `review run` asks the reviewer, fresh each time, to compare a changed capture with its approved one, the base's capture of its id, once in each order. Taste is the scenario's, alike in its variants, so not every changed variant is compared: of each screen, state and platform, the fewest changed captures that show each size, appearance, locale and text size at least once. Every changed capture is still the verdict's to examine and the rules' to judge, which catch a fault in one variant alone. It asks the verdict and every comparison at once, at most {const:reviewer_pool} reviewers running, and says on stderr how many comparisons are answered and about how long the rest take. The reviewer says by how much it prefers one, a `clear` margin or a `slight` one, as a judge is right on large gaps and near chance on close ones. Preferred in both orders by a clear margin, it is `better`; the approved one so preferred in both, `worse`, a warning keyed `taste:<capture id>`; orders that disagree, or a margin either calls slight, are a `tie`, `decided_by` the owner, which does not block. Each pair says whether its `orders` `agreed`, and `review check` answers `order_consistency`, `{"pairs", "agreed", "rate"}`: of the pairs answered in both orders, how many preferred the same capture in both; `review run` says it on stderr. A judge that follows the order agrees on none. The request's `rubric` holds the yes/no questions of the catalog's entries that ask one (`question`) on the platforms in scope; a no is a Review item.
    #|
    #|What makes a reviewer's finding a `warning` or a `review`, as the reviewer is told: {const:severity_rule} (`plan` is the design plan, in the request.) Undo at the foot of a Mac's window is a `warning`, as AD-019 keeps controls off that edge; a label that looks like its field's prompt is a `review`. With `--last`, a finding that objects to a fix an earlier review asked for is a `review` whatever the reviewer called it, so having done what was asked never blocks; a rule's `error` stays one (`tide-xcode help verdicts`).
    #|
    #|With `--last`, a finding keeps what it was first called while its capture's picture and elements are unchanged, a `review` item stays one on a redrawn capture while its own element is as it was, and an explanation follows its fault onto a changed capture or another state of its screen: how, in `tide-xcode help verdicts`, with the owner's critiques, their taste memory, which the reviewer reads.
    #|
    #|A change passes when no rule finds an error, every warning is corrected (gone from the evidence) or explained, and the review is done. A Review item is carried with the reviewer's evidence for the owner to weigh; no tool judges it. Where the independent review stands:
    #|
    #|{table:reviewer}
    #|
    #|An explanations file is `{"kind": "tide-xcode.explanations", "version": 1, "explanations": [{"finding": "<key>", "reason": "<why it may stay>", "by": "<who>"}]}`, each naming a warning's `key` as `review check` answers it. An explanation of an error clears nothing and is answered under `unused_explanations`.
    #|
    #|## The reviewer
    #|
    #|With nothing set, the reviewer is built in: it starts one of these engines, fresh for each request, in print mode:
    #|
    #|{table:engine}
    #|
    #|It takes the one `stablehand pick` picks of those on `PATH`, where stablehand is installed, and starts it through `stablehand run`; else the first on `PATH`, on its own login. `{const:engine_variable}` set to one of them takes that one. `tide-xcode doctor` names the engine. When the account stablehand started it on meets its usage limit, that is booked there (`stablehand limit`) and the request asked once more on the account it picks next, said on stderr; with none left, `reviewer_unavailable` says it is a usage limit, and when it lifts where the engine or stablehand says. It works in a scratch directory removed as it ends, reads the captures and writes nowhere else; claude and codex may draw contact sheets there, agy opens each picture. `{const:reviewer_log}` names a directory, made if missing, that keeps each question put to the built-in reviewer, three files a request, named by the time it started and the process: `<HHMMSS>-<pid>.json`, the request it was given; `.out`, all it printed; `.err`, what the engine said on stderr. Read them to see what the reviewer was asked, and why it answered no verdict or refused with `reviewer_unavailable`; unset, none is kept. A program `{const:reviewer}` names keeps none.
    #|
    #|`{const:reviewer}` names a program to use in its place, one that reads one verdict request on stdin and answers one verdict on stdout: what it reads and answers, `tide-xcode help verdicts`.
  ),
)

///|
/// The help's topic on the catalog's taste entries.
let taste_topic : @help.Topic = @help.Topic::new(
  "taste",
  (
    #|The catalog's taste entries: what each is checked from, where each is taken from, and the entries by platform. `tide-xcode help design` says what taste is and where the review weighs it.
    #|
    #|Each taste entry says what it can be checked from, its `basis`:
    #|
    #|{table:basis}
    #|
    #|Their sources, each other than Apple's named in the repository's NOTICE with its licence and what was taken (`source.licence` of an entry):
    #|
    #|{table:source}
    #|
    #|A rule for iOS and iPadOS (44 pt targets, Dynamic Type styles) is not a Mac rule (13 pt body, `.controlSize`, toolbar, sidebar and menus): each entry names the platforms it holds for. The taste entries by platform:
    #|
    #|{const:taste}
  ),
)

///|
/// The help's topic on the wide layout.
let layout_topic : @help.Topic = @help.Topic::new(
  "layout",
  (
    #|How a screen lays out what the design plan's Layout chooses (`tide-xcode help design`): a chart and its list, an opened item, the wide layout of a regular-width iPad's and the Mac's window, and iPhone Duo's two displays.
    #|
    #|A chart and a list of the same items are not both whole on one screen. Either the chart is the way in, a mark pressed opening its item, and the list is short or a step away; or the list is the screen and the chart a small header over it. A chart is read without a paragraph: a label at the mark or line it explains, no caption saying how to read it, and no mark or line drawn across a label. One color means one thing on a screen: a chart's green and a row's green say the same, or one of them changes; the accent marks what can be pressed, so a delete is not in it (the starter's trash is in the label's color, a form's delete `role: .destructive`). A value not yet given shows as not given ("Not measured", a dash), never as 0 or a value that looks measured: a new item starts with what the person gives it. A chart over a list stays a fair answer where the app needs both; the plan says why. A chart's axis labels are each a `Text` given its format, `AxisValueLabel { Text(day, format: …) }`, never `AxisValueLabel(format:)`, which formats in the process's locale, so every capture draws it in the host's language (`tide-xcode help screens`, a log).
    #|
    #|An opened item is read, as a shipped app's is: it shows the thing, more than its row could, and its editing waits behind Edit in the bar or in a sheet, as Contacts, Reminders' details and Notes' do. It holds the item's facts, its state and its history, each said once: a batch's temperature, the time left and how far it has come; a mushroom's look, its season and its look-alikes; a box's room and what is in it. A field whose text is the item's name is no detail, nor one action under it with the screen blank: a person who opened the item came to read it. Its one field may be a conversation's next turn, docked at the thread's foot after every turn with only its Send after it, which its `semantics` declare and `ScenarioTests.swift` allows (`tide-xcode help screens`, A conversation); any other is an editor inline, and fails it. The starter's detail reads a to-do: its title, Mark as Done and its note, its editing a sheet behind Edit, which `+` opens too; an app whose items hold more puts its own facts, state and history where the note is (`tide-xcode help screens`, an opened item). The reviewer asks of each opened item whether it shows more than its row did, read-only, its editing behind Edit or a sheet (AD-147): a no is a `review`.
    #|
    #|In a split view the pane beside the sidebar, before a row is chosen, holds a decision, never filler. Either it opens the first item (as Notes does), where a person comes for one; or it says nothing is selected in the system's few words, the starter's "No Item Selected", where nothing is opened first; or it shows what the sidebar cannot, a summary that adds to the rows (what is due, what is left by room), a map, a chart of them all, sized to the pane. It never draws the sidebar's items again, as rows, tiles or bars, grouped or not: the same names twice on one screen read as made by a machine; a value a row should show (a share, a state) goes in its row. Nor does it fill the pane with one figure blown up, a count or a time with a line under it and most of the window blank: a figure a person needs is drawn at a heading's size in the pane's summary, or on its row. The plan's line keeping the empty pane says which, with its reason. An app that opens the first item does it in `AppRoot.opened(in:)`, its return ended with `?? state.items.first`, which the pane, the sidebar's selection, the window's title and the starter's title test all read; it deletes `testTheEmptyPaneBesideTheListSaysNoItemSelected`, the "No Item Selected" habit's test. The reviewer reads the pane: one that repeats the sidebar's rows or fills itself with one figure is a `warning`, AD-164.
    #|
    #|On the Mac the starter's detail is a grouped form, as System Settings draws a pane: its commands are push buttons under the last box, Delete Item at one end, Edit and Mark as Done or Not Done at the other, each also in the Item menu with its shortcut. Edit and the toggle both take the root's accent, as every command but a delete does; Delete takes the label's colour, `text.primary` (AD-159). The reviewer is told so: {const:mac_detail_rule}
    #|
    #|On a regular-width iPad and the Mac the content decides which side of the window gets the room. Rows of words, as a to-do's, go in a split view's sidebar, the opened item in the pane beside it: the starter's layout. A drawing, a grid or a chart takes the wide place, the window's width, and the item it opens goes in an `.inspector` beside it (a sheet at compact width), a sheet, or a push, and a drawing's part opens in the drawing, with no inspector (`tide-xcode help screens`, The opened part of a drawing); kept in a 280 pt sidebar it is drawn small beside an empty pane. Its fill stops at the bar and at the open inspector, by one line (`tide-xcode help screens`, The states of a drawing). The plan's line on the first screen says which, and how wide the main content is. The reviewer reads it: a first screen whose signature, grid, chart or drawing is in the sidebar beside an empty pane is a `warning`, as a kept habit is, and a reason that speaks only of the empty pane does not answer it. From the starter, in `AppRoot`, `wide` takes the place of `split` on a regular-width iPad (and on the Mac):
    #|
    #|```swift
    #|private var wide: some View {
    #|    NavigationStack {
    #|        ItemListScreen(list: state.list, beside: true, selected: opened?.id, windowTitle: Self.windowTitle(in: state), undoable: state.undoable != nil, send: send)
    #|    }
    #|    #if os(macOS)
    #|    // Delete deletes the opened item, as in the sidebar's list.
    #|    .focusable()
    #|    .focusEffectDisabled()
    #|    .onDeleteCommand { if let id = opened?.id { send(.delete(id: id)) } }
    #|    #endif
    #|    .inspector(isPresented: Binding(get: { opened != nil }, set: { if !$0, opened != nil { send(.back) } })) {
    #|        Group {
    #|            // A bar of its own for the item's Close and trash on the iPhone and iPad.
    #|            if let item = opened { NavigationStack { ItemDetailScreen(item: item, closes: true, send: send) } }
    #|        }
    #|        .inspectorColumnWidth(min: Self.inspectorLeast, ideal: typeSize.isAccessibilitySize ? 440 : 360, max: 480)
    #|    }
    #|    #if os(macOS)
    #|    // The Mac's Close: the inspector's button in the window's toolbar, and Escape.
    #|    .toolbar {
    #|        ToolbarItem(placement: .primaryAction) {
    #|            Button { send(.back) } label: {
    #|                Label { Text("Hide Inspector", bundle: .module) } icon: { Image(systemName: "sidebar.trailing") }
    #|            }
    #|            .keyboardShortcut(.cancelAction)
    #|            .help(Text("Hide Inspector", bundle: .module))
    #|            .disabled(opened == nil)
    #|        }
    #|    }
    #|    // The window's least size: on the stack, or in the inspector, the window takes none.
    #|    .frame(minWidth: Self.least.width, minHeight: Self.least.height)
    #|    #endif
    #|}
    #|```
    #|
    #|The Mac's Close is the toolbar's Hide Inspector, as a Mac app's inspector has its button in the window's toolbar: in the window whether or not an item is open, disabled with none (the starter's test holds every scenario's window to one toolbar), as the reviewer is told: {const:inspector_rule} It sends `.back`, which closes the inspector and gives the content the window's width back; Escape presses it, in the item's title too, whose edits are already applied. The View menu says it too, in `TideStarter.commands`, beside the starter's Item menu, its word "Hide Inspector" added to the string catalog in every locale the app has:
    #|
    #|```swift
    #|CommandGroup(after: .sidebar) {
    #|    Button { send(.back) } label: { Text("Hide Inspector", bundle: .module) }
    #|        .keyboardShortcut("i", modifiers: [.command, .option])
    #|        .disabled(opened == nil)
    #|}
    #|```
    #|
    #|`AppRoot.least`, the starter's sidebar beside its pane, becomes the least the content needs whole (a grid's fewest columns, a chart's least width, a readout's) plus the inspector's `min` beside it, as the window's least holds the open inspector too: `static let inspectorLeast: CGFloat = 320`, the `min` above, and `static let least = CGSize(width: <the content's least width> + inspectorLeast, height: <its least height>)`. The content's least alone leaves an opened item's inspector to take its width from the content: 360 of a 560 pt window leave a 420 pt readout 240, cut. So `window` in the design system is no narrower than `least` either, a window that opens small (a tool of one value's, `tide-xcode help screens`) included, or its item opens in a sheet, and `least` is the content's alone. The starter's least-size test holds the window to `least`, and `window` to no less: it cannot tell a `least` that leaves the inspector out, as the window has one least size, the whole's, and the content's own least is the app's alone to know, so `least` is written as that sum of the two, never as one number. The list screen's title is the Mac window's: under `wide` it is the one set inside the stack, so with `beside` the list screen takes the opened item's, as the split view's pane does, `.navigationTitle(title)` in place of its `Text("Items")`, and the starter's title test holds it to that. That title is the opened item's one title on the Mac: the inspector reading it heads it with none of its own, as the starter's detail does, and `repeated_text` warns on one that says it again (ADR 0090):
    #|
    #|```swift
    #|// The bar's title; on the Mac the window's: under `wide`, the root's `windowTitle(in:)`.
    #|private var title: Text {
    #|    #if os(macOS)
    #|    if let windowTitle { return Text(verbatim: windowTitle) }
    #|    #endif
    #|    return Text("Items", bundle: .module)
    #|}
    #|```
    #|
    #|`beside` is a parameter the list screen gains: with it an item opens by `send(.open(id:))`, as a sidebar's row does, not by a `NavigationLink`, and the selected one is marked. `windowTitle`, nil by default, is another, which `wide` gives `AppRoot.windowTitle(in:)`: the starter's title test holds the window to what that function answers, the opened item's name, so an app whose window is titled otherwise (a conversation of one thread, titled by its thread with a turn open, `tide-xcode help screens`) changes the function, never the test. Its empty, failed and loading states are the stack's, as no pane stands beside them. Where the first screen is a drawing of a place or a thing, or the figure of a tool of one value is one, they stay in that drawing, bare, in the frame it has loaded (`tide-xcode help screens`, The states of a drawing). Those of any other, a grid, a chart, a figure and its controls alone, are shown `alone()`, which holds their lines to a readable length in a window that wide (AD-169). `alone()` sets them on the grouped grey the starter's list sits on; content on another ground, as a drawing or a grid on `surface.base`, gives them its own, `alone(on: DesignTokens.Colors.surfaceBase)`, or the window turns from one to the other as loading ends. A state's picture of the app's own goes inside `ListStatus`, in the layout with its words: in `.loading` over the `ProgressView`, both in one `VStack` that takes the `ProgressView`'s padding and frame; in the empty and failed states as the icon of `stateHeading`'s `Label`, in its symbol's place. That picture, in an app whose states stay in no drawing, is 210 pt tall at most, whatever its width, over a one-line heading, a three-line sentence and the button, and 20 pt less or more as the sentence takes a line more or less: a taller one does not fit the 300 × 400 `ScenarioTests.swift` draws the state in on the Mac, where the system scrolls it, and `check` fails. Where there is room a larger one is shown by `ViewThatFits(in: .vertical)` around the whole `ContentUnavailableView`, written first with the larger picture, then with the one that fits; inside the icon it picks by the picture alone, and the state scrolls. An overlay placed by an offset covers the message at another size. `ScenarioTests.swift` measures the loading message's own lines, whatever is drawn over them, and passes unedited. The content then grows with the window, its cells first and their count second, as the grid below; a chart widens and grows taller. The pane's "No Item Selected" and the sidebar's width go, and so does the plan's line keeping the empty pane. So does `Tests/<Name>AppTests/StarterListTests.swift`, the starter's tests of the list's own layout (the sidebar's rows, `ItemRow` and `TickableRow`, the pane beside them, the sidebar's width, the detail's margin in that pane): delete it with the list. `ScenarioTests.swift` holds what any shape keeps (the scenarios, opening an item, the window's toolbar and title, the catalog), and compiles and passes under `wide` with no edit, but for a tool of one value, whose empty state is its readout at zero and which deletes `testTheStackCentresAnEmptyListAsAFailure`, and for an app whose states stay in its drawing, such a tool's among them, which deletes that test and `testTheStackCentresAFailure` (`tide-xcode help screens`), as do the tests of the starter's flows the app keeps (`EditorTests.swift`, `UndoTests.swift`, `RecoveryTests.swift`, above) and the tick's `TickTests.swift`, deleted with `Item.done` and `toggle` where nothing is ticked (above); it compares an added item, and the editor's draft, by their id, title and note, so `Item` and `Draft` may gain fields, takes the opened item from the `detail` scenario's own state, so `detail` may open any item of the sample, and `EditorTests.swift` holds each field of the Mac editor to a prompt other than the label the form draws beside it, so the editor may gain fields and rename them. On the Mac no list's table takes the keys: the content is made `.focusable()` for Delete, and the starter's Delete-key test presses it there, the first view that takes the focus in the window's first column (the split view's, the inspector's pane after it), passing over every text, as it presses the sidebar's table in `split`. An app that deleted the undo bar passes no `undoable:`. The undo bar, `beside` or not, stands at the top on the Mac, its foot holding no control (AD-019), over the content in a stack of its own (`ItemListScreen.placing`), never in a scroll view's top inset, where the toolbar's scroll edge blurs its words unreadable; the starter's tests hold it out of that inset and find its edge there, from wherever the content's margin starts it. In light, iPadOS draws the opened item's form sections on the inspector's glass, `#D3D7E1` on 27.2 where the pane's are white: an accent that reads 4.5:1 on white may not there.
    #|
    #|A grid of `GridItem(.adaptive(minimum:))` with the phone's minimum puts a wider window into more cells of the phone's size, never larger ones: the wider the window the shorter the grid, and on a 13-inch iPad two rows of nine leave two thirds of it blank, their names breaking inside words. A larger minimum per size class is better, yet blind to how many items there are. Keep the phone's adaptive grid on the stack. Across the wide place, try each column count. Subtract the gaps from the width and height, then divide the width among the columns and the height among the rows. For each count, the largest side is the minimum of the column width, the row height divided by `tall`, and `most`. Keep the largest side that reaches `least`, with the drawing, its name and its spacing scaled with the cell. If no count fits every item at `least`, use as many columns as the width takes at that size and let the grid scroll. The room is read in the same pass as the grid, by a `GeometryReader` around the scroll view: that is the width left beside an open inspector on either platform, and the parts of a drawing alone count their columns from another (`Fit(places:…)`, below). iPadOS (27.2 and 27.3) floats the inspector over the content on its glass and gives the content its width as a trailing safe area, so in the 13-inch iPad's 1032 pt window `room.size.width` reads 672 beside the 360 pt inspector, `room.safeAreaInsets.trailing` 360; the Mac (macOS 27.3), in a 900 pt window, reads 540, its trailing inset 360 too. Never subtract the inspector's width from that room: it is out of it already, and the content would be laid out 360 pt narrower than its room. What runs under the glass is what is laid out wider than the room it read. A drawing sized from the height alone, a figure 0.62 times as wide as it is tall beside a 360 pt column, asks more than the 672 and is pushed under the inspector: size it by the width too, `min(<its height from the room's height>, (room.width - <the rest of its row>) / <its width over its height>)`. A scroll view inside the content reaches under the inspector, as under a bar: a sideways row of cards scrolls on under the glass to the window's edge, and `.clipped()` on its `ScrollView(.horizontal)` ends it at the room's edge: words placed beside a mark that run past that edge are cut there, and the rule `truncated` names the edge. A size kept in `@State` from `onGeometryChange` arrives a pass late, and the grid runs under the inspector. A fit, small enough to copy:
    #|
    #|```swift
    #|/// A wide grid's columns: the largest cell, from the phone's `least` side up
    #|/// to `most`, at which `count` cells, each `tall` times its width, fit in
    #|/// `room`; where none fits at `least`, as many of it as the width takes.
    #|struct Fit {
    #|    var columns: Int, side: CGFloat
    #|    /// The drawing's, the name's and the spacing's scale: 1 where it scrolls.
    #|    var scale: CGFloat
    #|
    #|    init(count: Int, room: CGSize, least: CGFloat, most: CGFloat, tall: CGFloat, spacing: CGFloat) {
    #|        let widest = max(1, Int((room.width + spacing) / (least + spacing)))
    #|        func side(_ c: Int) -> CGFloat { (room.width - CGFloat(c - 1) * spacing) / CGFloat(c) }
    #|        columns = widest
    #|        var best: CGFloat = 0
    #|        for c in 1...widest {
    #|            let rows = CGFloat(max(1, (count + c - 1) / c))
    #|            let height = (room.height - (rows - 1) * spacing) / rows
    #|            let candidate = min(most, side(c), height / tall)
    #|            if candidate >= least && candidate > best {
    #|                columns = c
    #|                best = candidate
    #|            }
    #|        }
    #|        self.side = best > 0 ? best : min(most, side(widest))
    #|        scale = best > 0 ? best / least : 1
    #|    }
    #|}
    #|
    #|// The list screen, `beside`: the room beside the inspector, read as the grid is laid out.
    #|GeometryReader { room in
    #|    ScrollView { Plan(items: items, room: room.size).padding(DesignTokens.Spacing.m) }
    #|}
    #|
    #|// The plan: its room less its margins and what stands above the grid.
    #|let fit = Fit(count: items.count, room: CGSize(width: room.width - 2 * m, height: room.height - 2 * m - heading),
    #|              least: 100, most: 240, tall: 1.35, spacing: s)
    #|LazyVGrid(columns: Array(repeating: GridItem(.fixed(fit.side), spacing: s, alignment: .top), count: fit.columns), spacing: s) {
    #|    ForEach(items) { Pot(item: $0, scale: fit.scale) } // its ring 52 × scale, padding s × scale, its name .body past 1.25, .title3 past 1.6
    #|}
    #|.frame(maxWidth: .infinity) // centred when height or `most` limits the side
    #|```
    #|
    #|`tall` is a cell's height over its width as drawn (a square gauge's 1, a ring over two lines of name about 1.35), and `most` the largest the drawing is still itself at, two to three times the phone's: set from the pictures, as the pictures then show. Thota's eighteen pots so go five to a row of 190 pt on the 13-inch iPad, their names whole, and Mazha's thirty days six to a row there and eight in the Mac's window; the iPhone's pictures do not change, as the stack keeps its grid. At an accessibility size the least is that size's, and the grid scrolls sooner. So `list-many` holds more items than the 13-inch iPad's room fits at `least`, as many columns of `least` as its width takes times as many rows of them as its height takes, and a row more, or the grid shows them all, grown, and nothing of it scrolls (`many_fits`): with the numbers above, in a room of about 1000 by 1180 pt, nine columns of 104 pt by eight rows, 72: 81 or more.
    #|
    #|Give Phulkari's twelve square motifs a room of 1000 × 1153.5 pt on the 13-inch iPad, with 8 pt gaps, `least` 116 and `most` 300. At three columns the width allows the 300 pt cap. Four rows limit each side to (1153.5 − 24) / 4 = 282.375 pt, larger than the 244 pt that four columns allow. The grid fills the height and is 863.125 pt wide, centred.
    #|
    #|When width limits the side, `Fit` can leave room under the last row. `reference` does not count that remainder as bare, a cell's height and its spacing under a grid. Do not stretch the cells taller than their content to fill it.
    #|
    #|The parts of a drawing are the exception: they keep their places as the inspector opens and as one is added (`tide-xcode help screens`, The parts of a drawing), so their columns come from the window's width, and only their size from the room left. That width is read outside the inspector, by a `GeometryReader` around all of `wide`, whose `size.width` is the same open or closed (867 on the unfolded iPhone Duo, clear of its bars' column), and handed to the list screen as a parameter, `window`. The room's own `safeAreaInsets.trailing` does not give it back: it is 0 in a view set in by a `.padding`, and on the Duo holds the bars' 84 pt too:
    #|
    #|```swift
    #|/// A drawing's columns, chosen once: for `places` parts, a number of the
    #|/// app's own and never how many there are, in the `closed` room, and no
    #|/// more than still read at `least` in `beside`, the width an open inspector leaves.
    #|extension Fit {
    #|    init(places: Int, count: Int, closed: CGSize, beside: CGFloat, room: CGSize,
    #|         least: CGFloat, most: CGFloat, tall: CGFloat, spacing: CGFloat) {
    #|        let whole = Fit(count: places, room: closed, least: least, most: most, tall: tall, spacing: spacing).columns
    #|        columns = min(whole, max(1, Int((beside + spacing) / (least + spacing))))
    #|        let rows = CGFloat((max(count, places) + columns - 1) / columns)
    #|        let across = (room.width - CGFloat(columns - 1) * spacing) / CGFloat(columns)
    #|        let down = (room.height - (rows - 1) * spacing) / rows / tall
    #|        side = min(most, across, max(least, down)) // at `least` it scrolls
    #|        scale = side / least
    #|    }
    #|}
    #|
    #|// `wide`, its stack and inspector moved into a function of the width:
    #|private var wide: some View { GeometryReader { window in wide(window.size.width) } }
    #|
    #|// The plan, given `window` beside its room; 360 is the inspector's `ideal`, 440 at an accessibility size.
    #|let height = room.height - 2 * m - heading
    #|let fit = Fit(places: 12, count: items.count, closed: CGSize(width: window - 2 * m, height: height), beside: window - 360 - 2 * m,
    #|              room: CGSize(width: room.width - 2 * m, height: height), least: 112, most: 240, tall: 1.5, spacing: s)
    #|```
    #|
    #|On the Mac a drawing that starts a few points under the window's toolbar, as a scroll view's content, leaves a grey smudge at rest in the toolbar's band: macOS 26 and later blur a scroll view's content into the bar over it, the soft edge the system picks. A roof's ridge 12 pt below the bar drew it up to 10 levels of 255 off the white window in the capture (macOS 27.3), and up to 4 in dark; with the inspector open the bar draws a hard edge of its own, and no smudge. Put `.modifier(HardTopEdge())` on that `ScrollView`: the band is then the window's ground to within a level, a hairline (`#E5E5E5` in light) at its foot. `.scrollEdgeEffectStyle` is macOS 26's, so the starter's macOS 14 needs the check; on iPhone and iPad it changes nothing:
    #|
    #|```swift
    #|struct HardTopEdge: ViewModifier {
    #|    func body(content: Content) -> some View {
    #|        #if os(macOS)
    #|        if #available(macOS 26.0, *) { content.scrollEdgeEffectStyle(.hard, for: .top) } else { content }
    #|        #else
    #|        content
    #|        #endif
    #|    }
    #|}
    #|```
    #|
    #|On a ground of the app's own (a mud wall, `#F4E9D6`), not `HardTopEdge`: the band it draws there is a paler block over the scrolling column, and with the inspector open the bar draws near white (`#FFFDF9`) across the whole window, whatever `.scrollEdgeEffectStyle` or `.scrollEdgeEffectHidden` says. Take the bar's ground away, so the content's shows through it, and stop what scrolls at the bar's foot, as with no ground its words run sharp through the title: `.modifier(ClearTitlebar())` on the content that has the ground, inside the stack, and, on the Mac alone, `.clipped()` on each vertical `ScrollView` under the bar. The band is then the ground's own color, `#F4E9D6` in light and `#2B241C` in dark, inspector open or closed, scrolled or not (macOS 27.3, a live SwiftUI app's window), and its captures draw the same. The ground itself runs under the bar, `.background { Wall().ignoresSafeArea() }`, its top edge among them: one that stops at the bar leaves the band white, `.hidden` or not. The reviewer is told: {const:title_bar_rule} The code:
    #|
    #|```swift
    #|struct ClearTitlebar: ViewModifier {
    #|    func body(content: Content) -> some View {
    #|        #if os(macOS)
    #|        content.toolbarBackground(.hidden, for: .windowToolbar)
    #|        #else
    #|        content
    #|        #endif
    #|    }
    #|}
    #|```
    #|
    #|A color in place of `.hidden`, `.toolbarBackground(_:for: .windowToolbar)`, is drawn across the whole band, the inspector's part too, in the app and in its captures; `.visible` alone leaves the system's bar.
    #|
    #|A ground dark in the light appearance (a terracotta floor, `#A0472B`) takes the bar's words light too, by `.modifier(DarkTitlebar(ground: DesignTokens.Colors.clay))` in place of `ClearTitlebar`. Not by `.toolbarColorScheme(.dark, for: .windowToolbar)`: a live window and its captures ignore it (macOS 27.3), the title staying near black, 3.15:1, a `contrast` error. Nor by `.preferredColorScheme(.dark)`, which turns the content's colors dark with it. This gives the title bar alone the dark appearance: in a live window, light and dark, the title is near white, `#F0E3DF`, 4.88:1 on that clay, and Back and the toolbar's items light on dark glass, from one screen to the next, after a resize and a change of appearance; its captures draw the same. The iPhone's bar does take `.toolbarColorScheme(.dark, for: .navigationBar)`:
    #|
    #|```swift
    #|struct DarkTitlebar: ViewModifier {
    #|    let ground: Color
    #|    @Environment(\.self) private var environment
    #|    func body(content: Content) -> some View {
    #|        #if os(macOS)
    #|        // The window's own value of the token: the bar, dark, would take its dark one.
    #|        content.toolbarBackground(Color(ground.resolve(in: environment)), for: .windowToolbar)
    #|            .background { DarkBar().accessibilityHidden(true) }
    #|        #else
    #|        content
    #|        #endif
    #|    }
    #|}
    #|
    #|#if os(macOS)
    #|private struct DarkBar: NSViewRepresentable {
    #|    final class Setter: NSView {
    #|        override func viewDidMoveToWindow() {
    #|            super.viewDidMoveToWindow()
    #|            // AppKit's view of the title bar, its toolbar and the window's buttons; a macOS that
    #|            // names it otherwise leaves the bar as it was, and `contrast` tells.
    #|            window?.contentView?.superview?.subviews.first { String(describing: type(of: $0)) == "NSTitlebarContainerView" }?
    #|                .appearance = NSAppearance(named: .darkAqua)
    #|        }
    #|    }
    #|    func makeNSView(context: Context) -> Setter { Setter() }
    #|    func updateNSView(_ view: Setter, context: Context) {}
    #|}
    #|#endif
    #|```
    #|
    #|A drawn ground (tiles, a grain) that is to go on under the bar takes `.hidden` in place of the color, on a screen with no inspector: over an inspector's pale column the bar's light symbols are lost. The bar stays dark for the window's life, so every screen of the window has the dark ground. A toolbar button with `.keyboardShortcut` or `.disabled` on it takes the window's appearance and not the bar's, its symbol black on the dark glass in light, in the live window as in the capture, and no rule reads a symbol: put `.environment(\.colorScheme, .dark)` last on it, after them.
    #|
    #|Some content is short: a few items reach `most` and stop, centred in the width, with room under them. The plan says what the room left holds, in its Layout: the opened item (the first opened beside it), a summary the items add up to (a week's totals, the month's rain), or nothing, blank on purpose, as a short list keeps its size and the window may open smaller (the design system's `window`). It is not left blank by default, nor filled by a drawing set larger than the pictures bear.
    #|
    #|`closes` is a parameter the detail screen gains, `false` unless `wide` sets it: the inspector has no Back, and without a Close its bar's only button is the trash, which a person wanting the full width back may press looking for the way out. With it, the iPhone's and iPad's bar draws a Close at the bar's cancellation side (the Mac's is the toolbar's Hide Inspector, above), sending `.back`, a 44 pt target in the label's color as the trash is (the bar of a sheet with detents draws it 42 pt wide whatever its frame, a width `target_size` takes as the bar's), its word "Close" added to the string catalog in every locale the app has:
    #|
    #|```swift
    #|.toolbar {
    #|    if closes {
    #|        ToolbarItem(placement: .cancellationAction) {
    #|            Button { send(.back) } label: {
    #|                Label { Text("Close", bundle: .module) } icon: { Image(systemName: "xmark") }
    #|                    .labelStyle(.iconOnly)
    #|                    .frame(width: DesignTokens.Controls.minimumTarget, height: DesignTokens.Controls.minimumTarget)
    #|                    .contentShape(Rectangle())
    #|            }
    #|            .buttonStyle(.borderless)
    #|            .tint(DesignTokens.Colors.textPrimary)
    #|        }
    #|    }
    #|    // In the inspector, Edit in the label's color, as the trash: iPadOS draws the bar's
    #|    // trailing buttons there on a grey glass pill, on which no accent reads 4.5:1 in dark.
    #|    // Elsewhere the accent by name: `.tint(nil)` clears the root's, and Edit is drawn black.
    #|    ToolbarItem(placement: .primaryAction) { edit.tint(closes ? DesignTokens.Colors.textPrimary : DesignTokens.Colors.accent) }
    #|    // The trash in a capsule of its own, apart from Edit, as Apple's inspectors set it.
    #|    if #available(iOS 26.0, *) { ToolbarSpacer(.fixed, placement: .primaryAction) }
    #|    ToolbarItem(placement: .primaryAction) { delete }
    #|}
    #|```
    #|
    #|Edit and the trash in one placement share one glass capsule on iPadOS, side by side at one weight, the destructive command beside the everyday one: the fixed `ToolbarSpacer` between them draws them as two capsules, Edit's and the trash's, as the starter's detail does (AD-071). Below iOS 26, with no glass, the bar spaces them itself.
    #|
    #|In the inspector, scrolled, iPadOS (and the unfolded iPhone Duo) draws the bar's trailing buttons on a grey glass pill, about 0.10 in relative luminance in dark: the accent does not reach 4.5:1 there in dark, whatever its value (the starter's `#64B0FF` reads about 3.0:1, a pale `#FFB3AD` 3.99:1), and no pair of the design system covers that pill, so `tokens check` passes what `review check`'s `contrast` fails. Edit there takes the label's color, `text.primary`, as the trash and the Close do; on the iPhone's pushed screen, `closes` false, it keeps the accent, named: `.tint(nil)` is no tint at all, not the root's, and draws Edit black in light and white in dark. The reviewer is told so: {const:edit_tint_rule}
    #|
    #|The inspector's ground is the system's glass, which no color matches: the ground the starter gives a scrolled bar is there a white band in light, and in dark the note is read through it. The detail's Form says where it is, in place of its `.named` line, and the bar then has no ground of its own, the Form drawn only below it (ADR 0118):
    #|
    #|```swift
    #|.named(Text(verbatim: item.title), once: $heading, onGlass: closes)
    #|```
    #|
    #|The screen cannot decide this for itself: the inspector's size class is compact, as the iPhone's is, so a Close shown `if horizontalSizeClass == .regular` never shows, and one shown at compact shows on the iPhone's pushed screen beside its Back. The parameter says where the screen is; the stack's push leaves it `false`.
    #|
    #|iPhone Duo, Apple's foldable iPhone, is an iPhone with two displays: folded, the outer one, 466 × 678 points, compact width and short; unfolded, the inner one, 951 × 669 upright, as it opens, and 669 × 951 on its side, regular width either way, as a regular-width iPad's. Unfolded, an iOS app is what this topic says of the regular-width iPad: the wide place, its cells that grow with the room, the opened item beside the content; on its side, 669 points wide, a split view lays its sidebar over the pane or hides it behind its button, whatever the app asks of UIKit, so the list is a tap away there (ADR 0072); folded, it is the iPhone's stack, on the same item. Reach it as the starter's `AppRoot` does, by the size class and the room a `GeometryReader` reads, never by the idiom (`userInterfaceIdiom == .pad`), the orientation, a screen size or `UIScreen.main`: an iPhone app may have any size class, and a regular width is no longer an iPad (AD-208, AD-218). A fold or an unfold keeps the opened item, the scroll place and what was typed (AD-209), and every control in both (AD-210). Built with the iOS 27.1 SDK or later, as every app built here is, the app fills the whole display and the system stands its toolbars and tab bars on the side: on the outer display, and on the inner one in landscape; the inner one in portrait keeps them across. Where they stand on the side it keeps their column, about 84 points at the display's right edge in either writing direction, clear of the app's content even when the app's bars stand across: drawn upright, the starter's column at that edge, its pane left to right and its sidebar right to left, holds its content 84 points short of it, and folded the Back button stands in that column. A drawing that reaches the window's other side does not end there: a drawing's ground alone goes on under it (`tide-xcode help screens`, The states of a drawing). The starter's system bars take that with no code; a bar drawn by hand, a fixed width or a forced placement does not (AD-211, AD-212). Folded, a pushed screen's Back stands alone on the bar down the side while the navigation bar's items, the starter's trash in `.primaryAction`, stay in a bar across the top: that is the system's layout, the one Apple asks an app to keep, so place a detail's actions as on the iPhone, in the toolbar placements the system moves (`.primaryAction`, `.bottomBar`), and never move them beside the Back with a bar drawn by hand or a forced placement (AD-211). The evidence reads that Back as the `back` it is, so the opened item there is a pushed screen to every rule, as on the iPhone. Media set to fill can lose its subject on the wider inner display: choose fill or fit by the room (AD-219). `tide-xcode guidance --id AD-208 …` lists the rest. `evidence` draws both displays of every iOS app, `iphone-duo-outer-…` and `iphone-duo-inner-…`, each on its own display, the simulator folded or unfolded (ADR 0071), and the inner one upright, 951 × 669, its split view beside, as App Store Connect takes either orientation (ADR 0072). Where the simulator did not unfold, the inner one is a window at regular width on the outer display, and its capture says so. No capture shows a half fold or the device on its side: the review reads those from the guidance.
  ),
)

///|
/// The help's topic on what the evidence's captures hold.
let captures_topic : @help.Topic = @help.Topic::new(
  "captures",
  (
    #|The evidence `tide-xcode evidence` writes, element by element: what a capture holds, of a long screen, a live map and what a Mac screen presents. `tide-xcode help design` walks the review it feeds.
    #|
    #|`tide-xcode evidence <dir>` has each platform's own host capture every scenario of the project in every variant the design system requires, at one source revision, and writes the evidence, `.build/tide/evidence/evidence.json`: `{"kind": "tide-xcode.evidence", "version": 1, "revision": "<source revision>", "captures": [{"screen": "SignIn", "state": "empty", "variant": {"platform": "iOS", "size": "390x844", "appearance": "dark", "locale": "zh-Hans", "text_size": "accessibility3"}, "host": "iOS", "digest": "sha256:…", "image": "<path relative to evidence.json>", "elements": […]}], "uncovered": [{"state": "<scenario>", "host": "iOS", "why": "<the crash, its exception and frames>"}], "failing": [{"state": "<scenario>", "host": "macOS", "why": "<the host's reasons, joined by `; `>"}], "failed": [{"platform": "iPadOS", "host": "iOS", "why": "<the host's failure, its log's path>"}]}`, `uncovered` only when a scenario is: one whose drawing ended its host's app, none of it drawn from there on, or one with a session its host did not answer, the others drawn (`tide-xcode evidence --help`); `failing` only when a scenario is: one its host drew whose capture does not show what it expects (the control it scrolls to, an alert it presents, an item its `.shows` expects), its captures kept but not the screen it names; `failed` only when a platform is: one whose host captured nothing, none of it drawn, every other platform's captures kept; `left_out`, `["iPadOS"]`, only when the evidence is partial, drawn with `--platform`: the platforms the project targets that it did not draw. While any of the four is, `check` is blocked: `review check` names each in `blocking`, a `failing` scenario with its host's reasons, until it is drawn as it expects. `host` is the host that drew it: only its platform's own host makes evidence, an iOS host for iOS and iPadOS, the macOS host for macOS (ADR 0016). A capture another host drew, or naming none, is historical: no rule, scope or review reads it, and `check` is blocked until it is captured again on its own host or left out. `right_to_left` is `true` on a capture its host laid out right to left, as its locale's language reads (Arabic, Hebrew), and left out otherwise: in such a capture the rules take the right edge for the leading one. A capture's id is `<screen>/<state>@<platform>,<size>,<appearance>,<locale>,<text size>`; a capture whose `digest` changed is a changed variant. Each element is what the host read from the rendered view and its accessibility tree: `{"id", "role", "text", "label", "prompt", "value", "localized", "passed_over", "verbatim", "points", "largest", "weight", "foreground", "background", "frame": [x, y, width, height], "truncated", "cut", "broken", "covered", "hidden", "enabled", "prominent", "heading", "selected", "part", "hit", "symbol", "measured"}`, all but `id` and `role` optional, the frame in the window's points; `role` is one of `text`, `image`, `button`, `link`, `toggle`, `text_field`, `slider`, `radio` (on the Mac each radio button of a `Picker`: `.radioGroup`, or `.inline` in a `Form`), `tab` (a segment of a `.segmented` `Picker`, or, on the Mac, a `TabView`'s tab), `menu`, `picker` (a menu `Picker`, or a `DatePicker`, one element whatever it draws), `back` (the navigation's back button), `container`, `toolbar` (a bar the system draws: a window's toolbar, a navigation bar), `sidebar`, `progress` (a `ProgressView` or a `Gauge`, one element whatever it draws, acted on by no one: its `text` the app's message, its `value` how far it is, `40%`, none for a spinner), `chart` (a Swift Charts `Chart`, one element whatever it draws, its marks none of their own, acted on by no one: its `label` and `value` those the app gives it, `.accessibilityLabel("Laps")`, `.accessibilityValue("8 laps, best 36.8")`, whether it makes the chart one element, `.accessibilityElement(children: .ignore)`, or not; its own text, its axis labels and annotations, is in no element, so `contrast` counts each chart under `unjudged` and the text a chart draws is judged only in the image: give its axis labels a color token that reads, `.chartXAxis { AxisMarks { AxisGridLine(); AxisTick(); AxisValueLabel().foregroundStyle(DesignTokens.Colors.textSecondary) } }`, and `.chartYAxis` alike, as Swift Charts' own grey is under 4.5:1 in light); `prominent` marks a control drawn as the screen's prominent action (`.borderedProminent`, the default action, on iOS and iPadOS the bar's confirmation placement), `heading` text read as a heading, or on iOS and iPadOS the `container` of a `List`'s or `Form`'s section header, `selected` a choice drawn as chosen (a picker's chip, a segment), its state, which `primary_action` counts as no action, `part` a part the system draws of a stock control (a stepper's arrow or half, a scroller's, the switch of an iOS `Toggle`), named as its control is and sized by the system, which `label` reads by its control's name, and which `target_size` and `mac_sizing` leave unjudged and `primary_action` and `mac_toolbar` count among no app's buttons; on the Mac also the `container` of each cell of a `Table` and of its header, which the system lays out and fills, its row alternating or selected: `off_token`, `card`, `backgrounds` and `spacing` leave it unjudged and `repeated_text` compares what it holds within it alone, while what the app draws in it, a text's contrast and size or a control's target, is judged as anywhere, `multiline` a `text_field` that holds several lines (a `TextField` of a vertical axis, a `TextEditor`; on iOS and iPadOS a `UITextView`), on the Mac as tall as its lines, which `mac_sizing` leaves unjudged, `hidden` (`true` alone) an element of a Mac window a sheet is drawn over, half of it or more, kept as VoiceOver reads it and judged by no rule, `truncated` an element whose words are cut short of its width (on iOS and iPadOS a menu `Picker` whose drawn value is cut, a one-line text, a bar's title or an empty field's prompt cut with an ellipsis, a `text_field` of a vertical axis held to one line its value is wider than, and one of one line, a `UITextField`, whose value is wider than it, which `truncated` judges only in a thread's docked reply; on macOS a one-line text cut with an ellipsis, and a `List` row's one element where a line it draws ends in an ellipsis its label does not hold; never a text a row draws on several lines under another, its line limit's ellipsis on its last line; on either host an element whose words a view that clips them, a `.clipped()` room or a scroll view, cuts in a direction no scroll view between them scrolls, its `cut` the window's edge they run past, `left`, `right`, `top` or `bottom`, written only then: never a row scrolled under a bar, nor a page of a sideways row past the window's edge), `broken` (`true` alone) an element with a `text`, or a text a `button`, a `link` or a `toggle` draws in its label, broken inside a word, `covered` (`true` alone) an element more than half of whose words, or of one of its label's texts, lies under something opaque SwiftUI draws after them (the rule `covered`), its color not read, `overlaps` (only when there is one) `[{"words", "over", "element"}]`, each text of the element drawn over another text, the parts shown meeting by more than a point each way: its words, the other's, and the element the other is of (its own id where the element joins both, none where it is no element's), named on the element of the text drawn first (the rule `overlap`), `hit` the `[x, y, width, height]` a click or touch acts on it in, when that is more than its frame (on the Mac the row of a `List` that a click selects, for the button alone in it; on iOS and iPadOS what UIKit's hit testing gives a bar's own button, a plain `+`), which `target_size` measures, `symbol` (on the Mac, only when so) the `[x, y, width, height]` a `button` whose label is one SF Symbol, on a ground or in a ring or alone, draws it in: none for a `Canvas`, an image, a shape or words, so `mac_sizing` tells a symbol framed for a finger from a drawing as tall; `localized` is `false` only when the locale's strings lack the text, or a title is not in them: `evidence` writes it, from the project's string catalog and the keys its sources use (as `check` names them), on text drawn in a locale but the catalog's source language that is the source language's words of a string the locale lacks, and none of that locale's own translated words; and on a `navigation-title` (the window's title on the Mac, the bar's on iOS and iPadOS) or an empty field's `prompt` that is the source language's words of a string the locale has in others; and on any text drawn in such a locale that holds inside it, as a whole word run outside the locale's own translated words, the source language's words of a string the locale has in others, its `passed_over` those words, which the `localized` error names: a word a view looked up as a `String` (`String(localized:)`, which resolves in the process's language, not the locale the view's environment carries) and drew inside a translated sentence; and on any text, or the label of an element with none (a row that is one button), that is, or holds between punctuation, the source's words of a sample text the sample catalog has in others there, `passed_over` too: a word the reducer looked up (`tide-xcode help project`). A view draws a catalog word with `Text(_:bundle:)`, or a `Text` interpolated into a `Text` (`Text("We wrote, \(Text("just now", bundle: .module))", bundle: .module)`), never a `String(localized:)` it then shows; `String(localized:)` is for places with no view environment (an undo action's name, `semantics`). `evidence` writes each capture's scenario as its state, and every element the window shows, a semantic ID or not (none scrolled out of its `Form`, `List` or `ScrollView`, and one its edge cuts with its whole `frame`; on iOS and iPadOS none of a screen a sheet covers, which no touch reaches), as its platform's host reads it: an accessibility element by its role or traits (its `id` its identifier, else its role numbered from the second on, `button-2`), with its `label` (the name VoiceOver reads: on the Mac a `Picker`'s or a `TextField`'s from the label titling it), its `text` (a field's, what text shows), its `prompt` (what an empty field shows in its text's place, read on iOS and iPadOS alone), its `value` (the accessibility value VoiceOver reads after the label, a row's `Done`, or the amount of a figure a text's label names, given with `.accessibilityValue`; none on a field, nor on a text given none), its `frame` (a Mac toolbar item's, its control's, not the slot the toolbar lays out) and whether it is `enabled`; `heading` from the header trait, and for the title the system's bar draws (on the Mac the toolbar's text that scrolls in nothing, one title a window: never what scrolls under it); `selected` from the element's own selected trait, as VoiceOver reads it; the bar itself (`toolbar`, a navigation bar `navigation-bar`), the bar's back button (`back`), and the leading column of a split view shown beside its content (`sidebar`); the drawn view, its scroll views, their cells and groups, and the rows of a Mac's grouped Form as `container`s. From the frame's pixels: `prominent`, a button at least 40% drawn in a saturated color outside its pictures (a `Canvas`, an image), as `.borderedProminent` and the default action are; a picture it stands on, larger than it, counts only where the button draws a fill of its own over it: a transparent button over a part of one drawing (`Color.clear` with a `contentShape`) shows the drawing's colors and is not prominent, a `.borderedProminent` one over it is; nor a shape its label fills (a `.plain` button whose label is a filled `RoundedRectangle`, a tray's cell, a chart's bar, a calendar's day, a path of the app's own `Shape` filled to a level of its data, a jar), whatever its color, as only a style's fill marks an action; never a `selected` one (an opened List row's fill is its state), and on iOS and iPadOS also a bar's button in its confirmation placement (`.confirmationAction`), which the bar draws unfilled, its label semibold; and a container's `background`, the color most of the area shows that no inner container, picture (an `image`, a `Canvas`, labelled or not) or, on the Mac, button's fill covers, none where a picture fills it whole and no bar covers or fades, as iOS does from a bar to the window's nearer edge (a sidebar's, its column's); none where less than 3 points of that area are left, a section scrolled under the navigation bar but for its foot; none in an iPad's sidebar or inspector where that is the system's Liquid Glass with nothing of the app's drawn on most of it (the column, its list, a stock row, a stock grouped Form's section), which no token names; where the app draws on most of it, the color most of what it draws shows, the glass around it left out. Of each enabled or disabled text, field and labelled control whose words the window shows whole: `points` and `weight` as its view says, `regular` where the system draws its script in one weight (`tide-xcode help scripts`), the smallest text's where a label sets several, its `largest` text's points then beside them (a readout's figure joined with its words by `.accessibilityElement(children: .combine)`), and of a control named by its own `.accessibilityLabel` those of the texts its label draws; and, `measured` off the frame's pixels, `background`, the color most of its frame shows, and `foreground`, its text's pixel furthest in contrast from that, in a control's label the faintest line's outside its pictures, in an empty field its `prompt`'s, the caret's aside. Smoothed edges leave it near the color drawn, a little fainter at small sizes. On iOS and iPadOS the `label` of a `progress` also says the words UIKit gives its spinner or bar (`In progress`), which its `text` leaves out. {const:elements_limits} What the host does not read (`verbatim`, on macOS `prompt`) or cannot tell (the color of `covered` words, of a control that is an icon or a picture, of a Mac's switch or graphical `DatePicker`, of a `Gauge`'s text, of text over a picture whose ground does not show or a part of which is the text's own color, past the edge of the window or of what it scrolls in, partly under a bar, or scrolled under one or its scroll edge, wholly or partly; the size of text whose view names no font) it leaves out, and the rules that need it find nothing there: `review request` and `review check` count those under `unjudged`, `[{"rule", "elements", "of", "why"}]`, as no finding on them is no pass.
    #|
    #|A capture is one screen, never the whole of a long one. Where a `Form`, `List` or `ScrollView` holds more than is shown, the capture has `beyond`, `{"above": <points>, "below": <points>}`, the height of the content scrolled out of it, and where a sideways `ScrollView(.horizontal)` runs past the screen's edge (a row of pages, of which a few show) `"left"` and `"right"` too, the width past each edge; it is left out when all is shown. Where each sideways scroll view stands in the frame is the capture's `sideways`, `[[<x>, <y>, <width>, <height>]]`, left out when there is none: what else runs past a side edge is `past_edge`'s (`tide-xcode help {const:past_edge_topic}`). A capture whose scenario scrolls to an item (`scroll:`, below) names it, `"scroll": "detail.notes"`; in any other, a control out of sight above its scroll view is `opens_scrolled`'s. What lies there is in neither the image nor the elements, so no rule and no reviewer judges it: on an iPhone at `accessibility3` that is most of a form. `evidence` names each such state and its variants in `beyond`, and the review request carries it on each capture. To have the rest judged, add a scenario scrolled to it: `Scenario("detail-end", "An item's last rows", state: …, fixtures: …, scroll: "detail.notes")`, `scroll` the semantic ID of a control there, which the prototype's `semantics(of:)` lists and the view names by `.semantic("detail.notes")`, in a `Form` or `List` that follows it: `ScrollViewReader { proxy in Form { … }.scrolls(proxy) }`. It puts the control's top at the top; `.scrolls(proxy, anchor: .bottom)`, as the starter's forms have it, its end at the foot, for a last thing taller than the screen. Give the ID to one view, never to an `if`/`else` or a `switch` (nor a `Group` holding one): a Mac `Form` or `List` scrolls to no such ID, where iOS does, so a note that reads "No Notes" when empty is one `Text`, `(item.note.isEmpty ? Text("No Notes", bundle: .module) : Text(verbatim: item.note))`, as the starter's is. Place it by layout (a stack, a grid or a `Layout` of your own), as on a plan, a map or a chart: `.position` and `.offset` move what is drawn and not what a scroll finds, so the scroll stops elsewhere. Its frame has that control at the top, or the content's end at the bottom, and its `beyond` is that of the `Form` or `List` showing the control, whatever another beside it leaves out. It is captured in every variant, as any scenario is, so add one only where controls would go unseen, not for the rows of a list that repeat: `list-many` holds more than its screen by design (`many_fits`), so its `beyond` owes no scenario. The reviewer raises nothing of what lies beyond a capture: `beyond` alone names it. One whose capture does not show the control is `failing`, and blocks `review check` until it does. It scrolls in a Moonlight session and a store screenshot too. An ID a scenario's `.shows` expects holds where its screen lays it out past the frame too, as a Mac's `Form` does with every row. On iOS and iPadOS a `Form` or `List` makes no row far out of its frame, so a row more than a screen below the fold is not found and the scenario is `failing`: have a scenario scrolled to the row expect it, and this one only what it shows unscrolled, in every variant.
    #|
    #|A capture waits up to 1 s for its screen to rest, so what the app animates as it appears is drawn where it ends; one that never rests, as with a spinner, is captured as it is then.
    #|
    #|A capture waits up to 5 s for a live `Map` to finish drawing. One whose tiles did not come has `mapless`, `true`, and shows a blank or a bare grid there; `evidence` names each such state and its variants in `mapless`, and the review request carries it, so the reviewer judges all but the map (`tide-xcode help project`, A map).
    #|
    #|A Mac capture says whether its content cleared the window's title bar, `bar_cleared`: `true` where `toolbarBackground` for `.windowToolbar` hides it or gives it a color, `false` where the bar is the system's, left out where this macOS does not tell; and where that bar ends, `bar_foot`, in points from the window's top, with a toolbar item or none. `mac_title_bar` reads both (`tide-xcode help {const:mac_title_bar_topic}`).
    #|
    #|What a scenario's screen presents is captured with it on the Mac as follows. A `.sheet` is drawn over its window, centered below the toolbar, with a shadow the host draws, and its elements are read with the window's, framed where it is drawn. An alert (`.alert`, and what AppKit attaches as a sheet) is not drawn: its scenario fails, `evidence` names it in `failing`, and the host's captures manifest says what the frame leaves out; `review check` is blocked while it is. A `.popover` is not drawn, and nothing tells: present that content as a sheet or in the screen itself for its capture. On the iOS host a `.sheet` is drawn where UIKit presents it, on iPad inset from the window's sides and on iPhone across its width, and its elements are read with the window's, and so is an `.inspector` the state opens at compact width, which iOS presents as a sheet; an alert and a `.popover` are not measured there, and nothing tells if one is left out: look at the frame. On either host a sheet is drawn in its variant's locale and appearance, and on the iOS host its text size, as a device set to them draws it, with nothing passed into its content: its catalog strings are the variant's language's, as the window's are. A variant in a right-to-left locale (`ar`, `he`) is laid out right to left, as a device or a Mac set to that language lays the app out: its sidebar, title, bars, rows and sheets are the left-to-right ones mirrored.
    #|
    #|A view's effects are drawn on the Mac as its window shows them: `.colorMultiply`, `.saturation`, `.brightness`, `.contrast`, `.hueRotation`, `.grayscale`, `.colorInvert`, `.luminanceToAlpha`, `.blur` and `.blendMode`, and the rules read the colors they leave. Two are not: `.blendMode` of `.hue`, `.saturation`, `.color` or `.luminosity`, captured as if not blended, and a filter over the rows of a sidebar or an inspector, or over the scroll indicators there, captured unfiltered (a drawing there in a `ScrollView(showsIndicators: false)` is captured filtered). Its scenario fails as an alert's does, `failing` naming it. In a drawing, set it inside the `Canvas` in its place, which every capture draws: `context.blendMode = .hue`, `context.addFilter(.saturation(0.3))`; give a sidebar's rows their colors themselves.
  ),
)

///|
/// The help's topic that leads to the rules' fine points, on the topics of
/// [@review.RuleTopic].
let rules_topic : @help.Topic = @help.Topic::new(
  "rules",
  (
    #|The rules `tide-xcode` decides from the evidence alone, by the topic that holds every condition each makes or leaves: read a rule there, `tide-xcode help <topic>`, when a finding names it. `tide-xcode help design` walks the review they hold a change to.
    #|
    #|## The rules
    #|
    #|{table:rule_topic}
  ),
)

///|
/// The help's page of one topic of the rules: its rules, each with its fine
/// points.
fn rule_topic(topic : @review.RuleTopic) -> @help.Topic {
  @help.Topic::new(
    @help.Table::code(topic),
    "\{@help.Table::help(topic)} `tide-xcode help rules` leads to the others.\n\n" +
    @help.table_markdown(topic.rules()),
  )
}

///|
/// The help's topic on the locales whose script the system's text styles
/// do not suit: one they draw too small, one they draw in one weight, one
/// they have no serif for, and those that share characters.
let scripts_topic : @help.Topic = @help.Topic::new(
  "scripts",
  (
    #|Scripts the system's text styles do not suit, and how an app draws a locale written in one: read when the manifest names a locale of a script below, before its first screen. `tide-xcode help design` walks the review.
    #|
    #|## Scripts that read small
    #|
    #|Some scripts read small at the system's text sizes, which suit Latin. Tibetan's letters' core is as tall as a Latin x-height at the same size and each letter as wide as a Latin one, but it stacks vowel signs and subjoined letters into that core: measured off Bangchung's iPhone and iPad captures (`dz`, 0.1.174), the open space between its strokes is 2 pt where Latin's is 3 at 15 and 17 pt, 2.5 to 3 at 22 pt, and 4 to 3.5 at 28 pt and 5 to 4 at 34 pt. So at every text style under {const:script_largest} pt it reads small, on every platform: the Mac's 13 pt body (Metok's trial, 0.1.151), the iPhone's and iPad's 15 pt subheadline and 17 pt body (Bangchung's), and the footnotes and captions below them; iOS's `title` and `largeTitle` read as Latin. Draw a locale written in such a script {const:script_scale} times the size at each text style under {const:script_largest} pt, each by its own size, rounded to a whole point, and on iOS and iPadOS scaled with Dynamic Type as the style is (`@ScaledMetric(relativeTo:)`); macOS has no Dynamic Type, so `.dynamicTypeSize` changes no size there. Do it with a view modifier the app's views set their text styles through, its root setting the body for every text that sets none. `review check`'s `script_size` warns on a capture, of any platform, whose smallest text in such a script is drawn smaller than that against the smallest of the same screen in a locale that writes none of it, where that is under {const:script_largest} pt.
    #|
    #|```swift
    #|/// A text style, drawn larger in a locale whose script reads small at it.
    #|struct ScriptSized: ViewModifier {
    #|    @Environment(\.locale) private var locale
    #|    @ScaledMetric private var size: CGFloat
    #|    private let style: Font.TextStyle
    #|    private let weight: Font.Weight
    #|
    #|    init(style: Font.TextStyle = .body, weight: Font.Weight = .regular) {
    #|        self.style = style
    #|        self.weight = weight
    #|        _size = ScaledMetric(wrappedValue: Self.sizes[style] ?? 17, relativeTo: style)
    #|    }
    #|
    #|    /// The text styles' sizes at the default text size, the platform's.
    #|    #if os(macOS)
    #|    static let sizes: [Font.TextStyle: CGFloat] = [.largeTitle: 26, .title: 22, .title2: 17, .title3: 15, .headline: 13, .body: 13, .callout: 12, .subheadline: 11, .footnote: 10, .caption: 10, .caption2: 10]
    #|    #else
    #|    static let sizes: [Font.TextStyle: CGFloat] = [.largeTitle: 34, .title: 28, .title2: 22, .title3: 20, .headline: 17, .body: 17, .callout: 16, .subheadline: 15, .footnote: 13, .caption: 12, .caption2: 11]
    #|    #endif
    #|
    #|    func body(content: Content) -> some View {
    #|        if locale.language.script == .tibetan, (Self.sizes[style] ?? 17) < {const:script_largest} {
    #|            return content.font(.system(size: (size * {const:script_scale}).rounded(), weight: weight))
    #|        }
    #|        return content.font(.system(style, weight: weight))
    #|    }
    #|}
    #|
    #|extension View {
    #|    func scriptSized(_ style: Font.TextStyle = .body, weight: Font.Weight = .regular) -> some View {
    #|        modifier(ScriptSized(style: style, weight: weight))
    #|    }
    #|}
    #|```
    #|
    #|The root view ends `.scriptSized()`, which reads the locale set above it, the host's variant's or the system's, so a `Text` or a `Label` that sets no font takes the body; a text in another style says it, `.scriptSized(.footnote)` in the place of `.font(DesignTokens.Fonts.footnote)`. The script is the locale's (`Tibt`, Tibetan's, in `bo` and in Dzongkha's `dz`), not the language's, so every locale written in it is drawn so.
    #|
    #|## Scripts drawn in one weight
    #|
    #|The system has one face of some scripts, and draws their bold, semibold and regular alike. A hierarchy told by weight is gone in such a locale: a bold name beside its state, a `headline` over `body` rows of the same size. `HeadingSized.oneWeight` below holds those scripts, read on macOS, iOS and iPadOS 27.3; Tibetan has a bold on iOS and iPadOS and none on the Mac. A capture's elements say it: their `weight` is the one drawn, `regular` for a bold in such a script, so a heading whose `points` and `weight` are its rows' is not told apart (AD-029).
    #|
    #|Tell the levels apart by size in those locales: a heading, and a name beside its state, one text style larger than in the others. Set each through a view modifier in the place of its `.font`:
    #|
    #|```swift
    #|/// A heading's text style, a step larger in a locale whose script the
    #|/// system draws in one weight, so that its size tells it from its rows.
    #|struct HeadingSized: ViewModifier {
    #|    @Environment(\.locale) private var locale
    #|    let style: Font.TextStyle
    #|    let weight: Font.Weight
    #|
    #|    static let oneWeight: Set<Locale.Script> = {
    #|        var scripts: Set<Locale.Script> = [
    #|            "Adlm", "Cakm", "Hmng", "Khmr", "Laoo", // Adlam, Chakma, Pahawh Hmong, Khmer, Lao
    #|            "Mand", "Mtei", "Nkoo", "Olck", "Osge", // Mandaic, Meetei Mayek, N'Ko, Ol Chiki, Osage
    #|            "Rjng", "Rohg", "Syrc", "Tfng", "Thaa", // Rejang, Hanifi Rohingya, Syriac, Tifinagh, Thaana
    #|            "Vaii", "Wcho", "Yiii", // Vai, Wancho, Yi
    #|        ]
    #|        #if os(macOS)
    #|        scripts.insert("Tibt") // Tibetan
    #|        #endif
    #|        return scripts
    #|    }()
    #|
    #|    static let larger: [Font.TextStyle: Font.TextStyle] = [
    #|        .subheadline: .headline, .body: .title3, .headline: .title3, .title3: .title2, .title2: .title, .title: .largeTitle,
    #|    ]
    #|
    #|    func body(content: Content) -> some View {
    #|        let stepped = locale.language.script.map(Self.oneWeight.contains) == true ? Self.larger[style] ?? style : style
    #|        return content.font(.system(stepped, weight: weight))
    #|    }
    #|}
    #|
    #|extension View {
    #|    func headingSized(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> some View {
    #|        modifier(HeadingSized(style: style, weight: weight))
    #|    }
    #|}
    #|```
    #|
    #|A form section's header takes `.headingSized(.headline)`, and the starter's `pageHeading` `.headingSized(.title2, weight: .bold)` in the place of its `.font`. Rows keep their styles. An app whose Mac draws Tibetan ends `body` with `content.scriptSized(stepped, weight: weight)`, so that its headings are larger by both. Where a larger heading does not fit, set the lesser level in `textSecondary` instead. A bundled font that has the script's bold keeps the weights: a `typography` token's `family` names it, and the capture's `weight` is then its own.
    #|
    #|A system's update may give a script a bold. This prints, for each script a locale is written in, the faces its regular and bold are drawn in:
    #|
    #|```swift
    #|// weights.swift
    #|import CoreText
    #|import Foundation
    #|
    #|func face(_ letter: String, _ use: CTFontUIFontType) -> String {
    #|    let font = CTFontCreateUIFontForLanguage(use, 17, nil)!
    #|    return CTFontCopyPostScriptName(CTFontCreateForString(font, letter as CFString, CFRange(location: 0, length: letter.utf16.count))) as String
    #|}
    #|var read = Set<String>()
    #|for id in Locale.availableIdentifiers.sorted() {
    #|    guard let script = Locale(identifier: id).language.script?.identifier, !read.contains(script),
    #|          let used = NSLocale(localeIdentifier: id).object(forKey: .exemplarCharacterSet) as? CharacterSet,
    #|          let letter = (0xAA...0x1FFFF).lazy.compactMap(Unicode.Scalar.init).first(where: { used.contains($0) && $0.properties.isAlphabetic && $0.properties.generalCategory != .nonspacingMark })
    #|    else { continue }
    #|    read.insert(script)
    #|    let (regular, bold) = (face(String(letter), .system), face(String(letter), .emphasizedSystem))
    #|    print(regular == bold ? "one weight" : "has a bold", script, id, regular, bold)
    #|}
    #|```
    #|
    #|On the Mac: `swift weights.swift | sort`. On iOS and iPadOS, in a booted simulator (`simhangar lease --device iPhone` or `iPad` answers its `udid`): `xcrun --sdk iphonesimulator swiftc -target arm64-apple-ios26.0-simulator weights.swift -o weights && xcrun simctl spawn <udid> "$PWD/weights" | sort`.
    #|
    #|## Scripts without a serif
    #|
    #|The system's serif, `.system(…, design: .serif)` or `.fontDesign(.serif)`, is New York, which has Latin, Greek and Cyrillic. Text in another script is drawn in that script's own serif where the system has one, and in the same sans as the rest of the app where it has none, with nothing said. Read on macOS and in the iOS and iPadOS 27.3 simulators:
    #|
    #|- A serif on every platform: Latin, Greek, Cyrillic, Hebrew (Times New Roman), Japanese (Hiragino Mincho).
    #|- A serif on the Mac alone: {const:mac_serif}. On iOS and iPadOS they are drawn in the sans.
    #|- No serif on any platform: {const:no_serif}.
    #|
    #|So a second voice set in the serif, a person's words among the app's facts, is lost in such a locale, and a concept or a capture in English does not show it. Where the manifest names one, tell the voice apart by size, weight or place as well, in every locale: a text style larger, a lighter or heavier weight where the script has it (above), an indent, or a line of its own under the speaker's name. Then look at that locale's capture. A bundled font that has the script's serif, a `typography` token's `family`, keeps the voice by its face. `new` and `upgrade` name such locales in `warnings`.
    #|
    #|## Scripts that share characters
    #|
    #|Chinese, Japanese and Korean share characters and marks that each language draws its own way: "，。" stand in the middle of their squares in Taiwan and at the lower left on the mainland. Urdu, Kashmiri and Punjabi in Pakistan write the Arabic script in Nastaliq, which slopes and is narrower and taller, where Arabic and Persian use Naskh. For Punjabi in Pakistan declare `pa-Aran`, not `pa-Arab`: it is the one the system offers a person, for whom an app in `en,pa-Arab` opens in English, and `pa-Arab` is drawn in Naskh. Declare `ur` and `ks`, not `ur-Arab` and `ks-Arab`, which open and are drawn in Naskh too; `new` and `upgrade` name such a locale in `warnings`. Bulgarian, Serbian, Bashkir and Yakut draw some Cyrillic letters their own way, and Marathi some Devanagari ones. A `Text` of the string catalog carries its language; `Text(verbatim:)`, what a person wrote, carries none, and is drawn in the face the process's languages choose, so two neighbouring lines look set in different fonts (AD-028). End the root view with `.typesetInItsLocale()`, `TideScene`'s, as the starter's does; an app that already exists adds that line after its `upgrade`. It is SwiftUI's `.typesettingLanguage(locale.language)`, said only where the locale's language is one of these, so that in any other the person's own languages choose, and said so that an iPhone's rows and bars hear it: UIKit tells them the language's code alone, and `.typesettingLanguage` by itself leaves a `List`'s row and the navigation title in Simplified Chinese's face in `zh-Hant`, and in Naskh in `pa-Aran`. It gives Nastaliq its room too: its strokes rise and hang past the system's line, which cuts them there (a گ reads as a ک), so each line is 1.2 times as tall, the rest above the words, with 5 pt at an iPhone's body size (3 on the Mac) under them, and an iPhone's titles have the same. So add no `.lineHeight`, which takes the place of that room, and hold no Nastaliq text to a fixed height; draw it in the text styles, as a `.system(size:)` font's line is shorter. A symbol beside the words stands that foot lower than they do. Name the view's locale, not a neighbour of it (`zh-Hant-TW` in `nan-Hant`): on the Mac the catalog's words keep their own language's face, and the two would differ again.
    #|
    #|A `Text` joined with another `Text` or an image, by `+` or by interpolation, loses the language a view around it says, and what a person wrote falls back to the other face: a name with its chevron stays in Naskh beside a state in Nastaliq. There the language is said on the words themselves, `Text(verbatim: name).typeset(in: locale) + Text(Image(systemName: "star"))`, `locale` the view's `@Environment(\.locale)`, `TideScene`'s too and said for the same languages. The name of a drawing's part with its chevron is `OpeningName`, which does so (`tide-xcode help screens`, The parts of a drawing).
    #|
    #|## Scripts taller than a Mac window's title
    #|
    #|macOS sets a window's title on the line of the person's first language, and cuts what is taller. On a Mac in Urdu, Burmese, Khmer or Tibetan the line is taller than on one in English, and those titles are whole; a capture draws each locale's own. What a person wrote in another script than the variant's, a Burmese name in an English window, loses its feet in the app and in the capture, and `truncated` says so on `navigation-title` (`cut` is `top` or `bottom`). No modifier gives a title a font or a line. Where such names are likely, give `.navigationTitle` the app's own words ("Item") and draw the name as a heading in the content: a SwiftUI `Text` draws past its line.
    #|
    #|macOS also clips a title where its line ends. In Nastaliq the stroke of a گ or ک that begins it, or stands second, reaches past that end, so in a window laid out right to left گیا reads لیا, in the app and in the capture, and `truncated` names the side (`cut` is `left` or `right`). Begin such a title with an en space, U+2002, on the Mac: in the catalog's words for that locale, or `.navigationTitle(Text(verbatim: "\u{2002}" + name))` for a name a person wrote. A no-break space is too narrow. An iPhone's title has room for the stroke, and drops the space.
  ),
)

///|
/// The topic of the design plan's concepts: how they are taken, sketched and
/// judged (ADR 0126).
let concepts_topic : @help.Topic = @help.Topic::new(
  "concepts",
  (
    #|The design plan's `## Concepts` (`tide-xcode help design`, The design plan): 3 to 5 first screens that differ in kind, taken before any is preferred, sketched to one finish and judged by calls that wrote none. Each call below is a fresh `tide-xcode reviewer`, given `{"instructions": "…"}` on stdin; those that do not wait on each other run at once.
    #|
    #|## Take them
    #|
    #|Take them before you prefer any (ADR 0126), as an author who has settled on one writes and draws the others to lose: once the Brief is the app's own, a fresh call given it alone names 8 to 10 first screens in a line each, differing in kind (what each is built around, its key object, how the core act is done); add your own as lines alike, shuffled among them; a second fresh call picks the three most worth drawing, told nothing of who wrote which: each answers the brief at a glance, reads in one drawing, belongs to no other app. Letter them by a shuffle, not yours first.
    #|
    #|## Write them
    #|
    #|Each concept is a line `A. <its analogy>`, then names, in a line `- <field>: …` apiece, each as fully as the one you prefer: `Copies:`, the real-world thing it copies and the conventions it takes from it (Flighty copies the airport board, Halide "we made a camera"); `First screen:`, what the first screen is built around, the subject's one key object or question, not a list of its records; `Visual:`, the subject's own visual (a tide curve, a drawn mushroom, a batch's set-time arc), never a symbol in a circle, and, where the screen tells what is gone or free, how that lack is drawn and which words say it (AD-230, below); `Colour:`, the one colour that carries a meaning; `Type:`, at most four sizes, the hero numeral, monospaced digits where a number ticks; `Signature interaction:`, that of the core act, with its own motion, haptic or sound (Habits' long press), never a stock control alone (a segmented picker, a text button), which any app could show; `Core tasks:`, 3 to 5 in a person's words; and `Follows:`, a shipped app it follows, named, with what it takes from it (`tide-xcode help screens` gives the kinds). And `Picked:`, its line and the picking call's reason, as the calls gave them, and `Dropped:`, what of that line it leaves out and why, or `nothing`, kept true of the winner as it is built. And `Opens:`, what opening a part is in this concept: the drawing closer round it with its facts where they are true, another side or scale of it, or, where the first screen is words, the panel of rows (`tide-xcode help screens`, The opened part of a drawing). A field missing or under five words is written to lose: `check` refuses it with `bad_project`.
    #|
    #|## Sketch them
    #|
    #|Each sketch is drawn by a call that has its concept and no other (ADR 0133), and you write no screen of any concept, in the project or out of it, before the judges answer, as the fuller drawing takes a pair from the better idea. `evidence` refuses any other scenario while a `sketch-<letter>` one is declared (ADR 0129). What is yours meanwhile: While they draw, below.
    #|
    #|A concept reads better than it builds, so sketch each one's first screen before judging (ADR 0115): `list-loaded` on the sample, as throwaway SwiftUI in the project, a view per concept behind a switch of the app's state (`var sketch: String?`, the root showing that concept's view when set), each in a file of its own and shown by a scenario of its own, `sketch-a`, `sketch-b`, …, whose state is `list-loaded`'s with its letter. Give `AppState`'s `init` a last `sketch: String? = nil` and, once the first build has answered (While they draw, below), put this beside `scenarios` in Scenarios.swift, with the letters that are back, and end that list `] + sketches }`:
    #|
    #|```swift
    #|static var sketches: [Scenario<Self>] {
    #|    // `letter` is typed: `$0` would be a `String?`, its id `sketch-Optional("a")`.
    #|    ["a", "b", "c"].map { (letter: String) in
    #|        Scenario(
    #|            "sketch-\(letter)", "Concept \(letter)", state: AppState(list: .loaded(sample), sketch: letter),
    #|            fixtures: loadsSample
    #|        )
    #|    }
    #|}
    #|```
    #|
    #|No tests, no other state.
    #|
    #|Write the model, the sample, the tokens and the switch first, the root showing the sample in a plain `List` where no letter is set, then start the calls in the background, all at once, one a concept: each is given the Brief, its concept whole, its letter, the sizes it is drawn at, the project's minimum system versions (`platforms:` in its `Package.swift`) and the text of those files, told nothing of the others or of which you prefer, and answers `{"swift": "<the file>"}`, one view, all else in it `private`, any API newer than those versions inside an `if #available` with a fallback. Tell each two things of SwiftUI: a `GeometryReader`'s first pass may be 0 × 0, so draw nothing then, as a length divided by that size is no number, and turning it into an `Int` crashes the iOS host; and a `Canvas` clips at its frame, so make it larger than what hangs past the button it is in, or a leaf is sliced flat at the edge. Ask each for the same: the whole sample in its real words, its key object drawn from the concept's own viewpoint as fully as the size holds, no drawing borrowed from another, no ellipsis, no placeholder, nothing cut off or colliding. Give each the words on numbers too (AD-228), as the reviewer has them: {const:drawing_of_numbers} And, where its first screen marks what is gone or free, the words on that (AD-230): {const:drawing_of_gaps}
    #|
    #|## While they draw
    #|
    #|The calls take minutes, so do meanwhile, in this order, what needs no sketch:
    #|
    #|1. In the background, the first build: `tide-xcode evidence . --scenario list-loaded` with one `--variant` for each platform, as the sketches' draft has them, before a `sketch-<letter>` scenario is declared, so before `sketches` is in Scenarios.swift, as `evidence` refuses it after. It draws the plain `List`; what it builds, the sketches' draft builds on.
    #|2. While it runs, what is outside `Sources`, as a source saved then may break the build or have the draft refused (`stale_evidence`): the model's tests, and the texts of the finish check's and the judges' calls.
    #|3. Once it answers, the strings in the other locales.
    #|
    #|A sketch that is back is compiled at once, not when the last is: add its file, its case in the switch and its letter to `sketches`, and draw it alone, `--scenario sketch-<letter>`, in one variant. One that does not compile (`build_failed` names the error) goes back to a call that has its concept alone, with the error, while the others draw.
    #|
    #|## Draw and check them
    #|
    #|With all in, draw them in one draft on the first display of each platform the project targets, light, the first locale, large, a `--variant` apiece (`iOS,393x852,…`, `iPadOS,1032x1376,…`, `macOS,<window>,…`, else 1440x900): `tide-xcode evidence . --scenario sketch-a --scenario sketch-b --variant iPadOS,1032x1376,light,en,large --variant macOS,1440x900,light,en,large`, and time it (ADR 0117). Copy each capture, `.build/tide/evidence.draft/<host>/<display>/sketch-<letter>/<display>-light-<locale>-large.png` (`<host>/<display>` `iOS/iphone-6.3`, `iOS/ipad-13` or `macOS/mac`), to `design/sketches/<letter>-<display>.png`, and name them in its concept, `- Sketch: `design/sketches/a-ipad-13.png`, `design/sketches/a-mac.png``. `check` refuses a concept with no `Sketch:`, one naming no PNG there, or fewer sketches than the project has platforms.
    #|
    #|Then the finish check asks a fresh call a sketch, given that one's captures alone, for its faults, and no judge starts before they answer. It asks for fixed faults, not for the less finished: a call that ranks them turned on a sketch left as it was, once another was mended (ADR 0147):
    #|
    #|> Each picture is a throwaway sketch of an app's first screen, to be judged for its idea. Open each and name only what makes it unfit for that, four faults and no other: its main thing is undrawn or cut off, so that what it is cannot be told; words that carry the screen are unreadable, broken or covered; a placeholder, a blank or a stand-in stands where the main thing or its words belong; or it breaks the words on numbers below. A prop, a ground or a texture that is plain, flat or crude is no fault, nor is anything you would only draw better. Judge each picture by itself, against these four, never against another. Answer {"faults": [{"picture": "<its file>", "fault": "<which of the four, and where>"}]}, at most three faults, the worst first, and [] where there is none.
    #|
    #|Below it stand the words on numbers above and the captures' absolute paths. A sketch with a fault goes back to a call that has its concept alone, with its file, its captures and the faults named, never the others', and is asked:
    #|
    #|> Mend these faults and nothing else. Answer your edits alone, {"edits": [{"old": "...", "new": "..."}]}, each `old` a text the file holds exactly once: at most 12 edits, the whole answer at most 4000 characters. If mending them needs more, answer {"edits": []}.
    #|
    #|So held, a mend took 111 to 242 s; with no bound, up to 469, longer than drawing the file. An empty answer, or one past either bound, is left unapplied and the letter goes on `Finish:`. Draw a mended sketch again and ask once more, of it alone: the answer on a sketch not drawn again stands. What a second check still names goes there too. The judges are told to leave the finish out, whatever the check named, as a plainer drawing is no fault of its idea.
    #|
    #|## Judge them
    #|
    #|Compare them in pairs, each other and each against the starter, each pair judged twice, in both orders, by the brief alone, never by the agent that wrote them, which prefers its own: a fresh call per pair and order, given the brief and the two concepts whole, `Picked:` and `Dropped:` too, under letters shuffled anew, each with its sketch by its absolute path, not which the author prefers, and asked for `{"winner", "reason"}`, the reason free to name parts to combine; a pair whose two orders disagree is a tie. When the owner is at hand, put the sketches on Moonlight as one project first (`moonlight ingest <App>-concepts --shot A=design/sketches/a.png --shot B=…`), and the owner's pick, or note on parts, wins over the judge's.
    #|
    #|## Record them
    #|
    #|The plan records it under the concepts: a line `Drawn from: <the screens named, the three picked, and the letter of your own first idea, or none>`, a line `Finish: <none, or the letters still at fault, as A, C>. <the faults, or what was looked at>`, a line `Judged by: <the call>`, which says it was given the sketches and told to leave the finish out, then for each pair of concepts `- A against B: <the winner shown A first>, then <the winner shown B first>. <the judge's reason, in a line>`. `check` refuses any of the last three missing, or `Finish:` after `Judged by:`. The concept with most wins is built, or the owner's pick; of two tied at the top, the one that is not your own first idea, as the judges saw no loss in it; and the plan says which won, the parts it takes from others, its sketch, and, in a line each, why every other lost. Then delete the sketches' views, scenarios and switch, and only then draw the winner's screens, a drawing's dark by `tide-xcode help screens`, The colours of a drawing in dark, as no sketch was seen in it; the PNGs stay as the record. The winner's opened parts, every one of the sample's, are drawn then, as its `Opens:` says, by calls that have not seen yours (`tide-xcode help screens`, The opened part of a drawing). The losers' opened items are never drawn. Its core tasks are the app's, and the rest of the plan (Layout, Reference, the signature) is the winner's.
  ),
)

///|
/// The topic of the design plan's starting points (ADR 0163).
let starts_topic : @help.Topic = @help.Topic::new(
  "starting-points",
  (
    #|The design plan's `## Starting points` (`tide-xcode help design`, The design plan): what differs between the people who open the app, and how each core task ends for each. A plan is written for the one setup its author was told of; every other is found by the first person who has it, unless it is named here.
    #|
    #|## What may differ
    #|
    #|{table:start_kind}
    #|
    #|Take each kind in turn and ask, of each core task: does a person who differs so have to do something else, or be told something? Where one does, it is a start. Where none does, the kind does not matter, and a line says why for this app. A reason is about the app ("the list is on the device alone"), never "not needed".
    #|
    #|## How it is written
    #|
    #|A line each, of these five forms:
    #|
    #|- `- Start: <name> [<kinds>]: <who it is>`: one that matters, under a short name.
    #|- `- Does not matter [<kinds>]: <why>`: the kinds that change nothing. Every kind stands in one form or the other.
    #|- `- Pairs left out: <which, and why>`: needed once there are two starts.
    #|- `- From <name>, `<task>`, `<task>`: <end>, `<scenario>`.`: how those core tasks end from that start, each task by the scenario its own line ends in.
    #|- Any line that begins with none of these is prose, and is not read.
    #|
    #|An end is one of three:
    #|
    #|- `a way through`: the task is done from there, in the scenario named.
    #|- `another way, <what it is>`: the same end by other means.
    #|- `refused, "<the app's words>"`: what is missing and what to do about it, as the screen says it.
    #|
    #|Keep the combinations few: two kinds in one start at most (`[account, network]`), and only where together they ask what neither asks alone. Never write out the full product.
    #|
    #|## Examples
    #|
    #|An app that syncs photos to a frame on a shelf:
    #|
    #|```
    #|- Start: no account [account]: the person has never signed in.
    #|- Start: frame off [connected]: the frame is paired and unplugged.
    #|- Does not matter [device, system, installed, allowed, network, return]: …
    #|- Pairs left out: no account while the frame is off, as signing in comes first.
    #|- From no account, `send`, `remove`: refused, "Sign in to reach your frame. Tap Sign In below.", `signed-out`.
    #|- From no account, `showing`: another way, the last picture sent is kept on the phone, `last-shown`.
    #|- From frame off, `send`: a way through, the photo waits and goes once the frame is back, `send-queued`.
    #|```
    #|
    #|A score board, an iPad that shows and an iPhone that controls: `- Start: the iPad on the wall [device]: it shows the score and is touched by nobody.`, and `- From the iPad on the wall, `add-point`: another way, it says to open the app on an iPhone nearby, `wall-waiting`.`
    #|
    #|A shortcut keyboard with an app beside it: `- Start: keyboard not switched on [installed, allowed]: only the app is there.`, and `- From keyboard not switched on, `type-phrase`: refused, "Turn on the keyboard in Settings, General, Keyboard, Keyboards.", `keyboard-off`.`
    #|
    #|## The fresh call
    #|
    #|Once the section is written, before the screens are built, `tide-xcode starts <dir>` names those a fresh reviewer sees and yours do not answer (`tide-xcode starts --help`). It refuses while the section is not whole, so you have not read its list when you write yours. Take each finding as a start with its ends, or as a kind that does not matter with a truer reason. Once is enough: another run names others, fewer of them worth having.
    #|
    #|## What `check` refuses
    #|
    #|With `bad_project`, a fault each, before it builds anything: no such section; a core task with no end from a start, both named; an end whose scenario no source declares, the task and the start named; a kind in neither form; a `Does not matter` with no reason; three kinds in one start; two starts and no `Pairs left out`; a refusal without the app's words.
    #|
    #|## A project `new` did not write
    #|
    #|A directory with no `tide-xcode.json` needs only `design/plan.md`, with `## Core tasks`, `## Starting points` and `## Assumptions` (and `## Brief`, for `starts` and `reconsider`). `tide-xcode check <dir>` then checks those three sections and nothing else, building nothing, and says so in `warnings`. A core task and an end may name there, in the scenario's place, a test in one of its Swift sources, by its function's name (`testSignedOut`, or a function marked `@Test`), or a picture, by its path in the directory (`shots/signed-out.png`).
  ),
)

///|
/// The topic of the design plan's assumptions (ADR 0168).
let assumptions_topic : @help.Topic = @help.Topic::new(
  "assumptions",
  (
    #|The design plan's `## Assumptions` (`tide-xcode help design`, The design plan): what must be true for a core task to work and nobody has seen work. Built on for days and tried last, a false one costs all of them; tried first, an hour.
    #|
    #|Ask of each core task what it needs of a system page, a permission, a model, an accessory, a service, the oldest device. What you have seen work is none; what you read, remember or expect is one.
    #|
    #|## How it is written
    #|
    #|Each assumption is these lines, in this order:
    #|
    #|```
    #|- Assumed [task]: Settings opens on the keyboards' own page when the app asks.
    #|- Approach: the app opens the system's page and waits.
    #|- Rests on it: `turn-on`, `type-phrase`.
    #|- If false: a person must find the page alone, and most stop there.
    #|- Trial: a one-button app on an iPhone that asks for the page.
    #|- Instead: the path through Settings, drawn in the app.
    #|```
    #|
    #|In the brackets stands what changes if it is false: `concept`, the app is another app; `task`, a core task is done another way or not at all; `screen`, a screen changes and its task stays. `inspect` lists the open ones by it, then by how many tasks rest on them. Assumptions of one way of doing a thing share its `Approach:`, word for word, and their faults count together. `Rests on it:` names each core task by the scenario its line ends in. With none, write `- Nothing assumed: <why>`.
    #|
    #|Other apps' are, for a plant guide, `- Assumed [concept]: a leaf is named right nine times in ten from a photo taken indoors.`, its trial thirty photos of plants whose names you know; for a lamp's remote, `- Assumed [screen]: the lamp says within a second that another phone changed it.`, its trial two phones and the lamp.
    #|
    #|## What came of it
    #|
    #|Add each under its assumption, in the order it happened:
    #|
    #|- `- Result: 2026-12-24, failed, real, iPhone 12 on iOS 26.1: Settings opened on its first page.`: `held` or `failed`; `real`, `fixture`, `fake` or `document`; on what; what was seen. The latest `real` one settles it or opens it again, the others settle nothing. Never write `real` of a simulator, a stand-in or a page you read. With only a Mac at hand, what the Mac's own system lacks or fails at is a `real` failure, on that Mac; what works there is no proof of an iPhone: try it on one, or leave it open.
    #|- `- Fault: 2026-12-25: back from Settings, the app did not see the switch.`: something wrong in the approach, found while building on it.
    #|- `- Owner: 2026-12-25, accepted: "<their words>"`: the owner takes it as it is. It is theirs to say, never yours. `keep`, `change` or `drop` in its place answers a choice put to them.
    #|- `- Fresh call:` and `- Asks the owner:` are `reconsider`'s to write.
    #|
    #|The trial is thrown away: none of it goes into the app. Its line stays.
    #|
    #|## When it fails
    #|
    #|A failed `real` result, or a second fault in one approach since it was last answered, stops the mending: `check` refuses until `tide-xcode reconsider <dir>` has asked. On `keep`, repair it and try again. On `change`, write the new way as an approach with assumptions of its own. On `drop`, do so too, and write `- Rests on it: nothing, dropped.` under the old one: refused before a fresh call or the owner has said `drop`.
    #|
    #|Where the answer leaves the owner a choice, `inspect` holds it under `owner`: the question, what was seen, the ways open and the one recommended. Put it to them as that, never as a list of faults, and write their answer as an `Owner:` line.
    #|
    #|## Integrated
    #|
    #|A core task that runs on the real thing is called so by a line in the same section, `- Integrated: `type-phrase`.` `check` refuses it while an assumption the task rests on is open, and `inspect` keeps its core flow `closed`, whatever the owner approved. `check` warns when a screen is built on the assumption to try first.
    #|
    #|All of it works in a directory `new` did not write, which needs only `design/plan.md` ([starting-points](help:starting-points)).
  ),
)

///|
/// The help's topic on a reviewer program and a finding across reviews.
let verdicts_topic : @help.Topic = @help.Topic::new(
  "verdicts",
  (
    #|What a reviewer program reads and answers, and how a finding stands from one review to the next: read when `{const:reviewer}` names a program, or a finding came back otherwise than expected. `tide-xcode help design` walks the review.
    #|
    #|## A finding across reviews
    #|
    #|A reviewer is a model, and two may still call one fault differently, so with `--last` a fault keeps what it was first called while its capture is unchanged, its picture and its `elements`. The last record's findings on captures of this scope whose digest in the two records' `captures`, one of both, is the same stand in the new record's `findings`, with their severity, words and `key`, whatever the new reviewer calls them or leaves unsaid; the new reviewer is told nothing of them, and its own answer stays whole in `verdict`. So a `review` never comes back as a `warning` on the same capture, and a `warning` there is cleared by an explanation, not by asking again. Two findings are one fault when they name the same element (or both none) of the same screen and state on the same platform and share a guidance id. A reviewer also names a standing fault again on another element, entry, state or platform, so once the verdict is in, the reviewer program is asked which of its other findings on unchanged captures restate a standing one of the same screen, in any state, and which of its warnings on redrawn ones restate a standing warning there that shares a guidance id; a fault in what only its own state shows stays apart by that answer. One that does is left out of `findings`, and the record's `restated`, `[{"finding": <its place in verdict.findings, from 0>, "standing": <the standing one's in findings>}]`, says so: read there what was joined. A capture whose digest changed is judged anew, one whose label or value alone was corrected too, its picture the same: the finding is gone unless the new reviewer says it again. A `review` item it says again stays a `review` there, called a `warning` or not, while the element it names is as it was: all the request says of it, its frame and value among them, and the pixels in its frame, by the digest the records keep in `named_elements`. So following one item on a screen turns none of the others into a `warning`. It is judged anew once that element changed, when it names none, on another variant, or when it is `on_plan` and what it rests on in the plan changed (ADR 0137). So is, in every review, a finding on the app's signature (AD-148 first, on no element): it rests on the plan and on every screen the plan names, not on the one picture it cites. Any other finding that weighs the capture against the plan (its Reference, Layout, Concepts or core tasks) says so in its `on_plan`, `true`, as the reviewer is asked. On an unchanged capture and a redrawn one alike, it rests on the lines of `design/plan.md` it quotes in its `plan_lines`, each taken whole, by the digests the records keep in `plan_lines`: an edit to any of them has it judged anew, so correcting the plan clears it on the same picture, and an edit to any other line does not. One that quotes none, or no words of the plan, rests on the whole plan, and any edit has it judged anew. One without `on_plan` is on the picture alone and stands across a plan change. An explanation follows its fault across changed captures, though: the same question asks which of the verdict's warnings restate a warning of the last record on an earlier picture of the same screen, in any state or platform, that shares a guidance id and is keyed otherwise (marked `redrawn`, numbered past the standing ones). One that does stays in `findings`, as judged on the new picture, but under that warning's `key`, so the explanation recorded for it still clears it whatever element or state the new reviewer names; `restated` names the pair (ADR 0064, 0116). A warning the answer joins to none, or on another screen, is a new warning.
    #|
    #|The new reviewer may also object to what the author did because an earlier review asked for it. So the reviewer program is asked which of the verdict's other findings, `warning` or `review`, object to a fix the last two reviews asked for on that screen and platform, on any element, where its capture was drawn anew since. One that does says so in its `finding`, quoting that fix, and its `fix` is one that meets both: do that one, and neither fault comes back. It is listed as a `review`, a `warning` too and one settled as a `warning` too, so having listened blocks nothing (ADR 0159); a `warning` that objects to none blocks, and so does an error or warning of the rules. The record's `reconciled`, `[{"finding": <its place in verdict.findings, from 0>, "asked": <the earlier fix>, "fix": <the one that meets both>, "why"}]`, names each, and `verdict` keeps the finding as answered, its severity too (ADR 0152).
    #|
    #|## The owner's critiques
    #|
    #|The owner's critiques are their taste memory. When the owner rejects or comments on a capture (lightbox, Moonlight verdicts), ask them for the reason in one line and keep it in a critiques file, `{"kind": "tide-xcode.critiques", "version": 1, "critiques": [{"capture": <capture as evidence holds it>, "verdict": "rejected" | "commented" | "revised", "change"?, "to"?, "reason": "<one line>", "by": "<who>"}]}`. Ask for a revision, what to `change` and what `to`, with its reason, never which of two captures they prefer: a ranking carries least (ADR 0020), passed as `--critiques` to `request` and `check`. The three critiques most like each capture of scope go into the request's `critiques` and each comparison. A reason given more than once is answered under `recurring_critiques`: propose it as a review rule in an issue.
    #|
    #|## A reviewer program
    #|
    #|`{const:reviewer}` names a program to use in its place, one that reads one verdict request on stdin and answers one verdict on stdout, as its `instructions` give it. A verdict request is the review request sized for an agent's context: each capture of `scope` keeps its `capture`, `image`, `beyond` and `mapless` and names a `detail` file the reviewer Reads, a JSON of the rest of the capture (`screen`, `state`, `variant`, `host`, `digest`, `elements`) with `findings`, the rules' findings on it; `findings` counts them by rule, `[{"rule", "severity", "guidance", "count"}]`; and `approved` and `corrected` are left out, as only the comparisons show them. A verdict request past {const:reviewer_budget} bytes or {const:reviewer_captures} captures is split into parts, each within both and each a reviewer's: a part holds its share of `scope` and all else whole, with `part`, `{"number", "of"}`, and its verdict examines that share; `review run` joins the parts' verdicts into the record's one. `states` names every `<screen>/<state>` the whole evidence holds, so a part asks for no capture another holds. Of a verdict in parts, the program is then asked which findings are one fault of one screen, whatever the severity, state, platform or element each names: a restatement (below) with no `standing`, its `candidates` the earlier of its own `findings`. One that is takes the first's `key` in the record's `findings`, its words its own, and its own key in `verdict`; `check` lists them as one entry, a warning when any of them is (ADR 0107). Where some parts gave that fault as a `warning` and others as a `review`, its severity is the one the test in `tide-xcode help design` gives, not the sternest part's: the program is asked once more, a settlement, `{"kind": "tide-xcode.settlement", "version": 1, "instructions", "told": <the request's instructions>, "guidance": [<each entry cited>], "faults": [{"fault": <number>, "findings": [{"finding": <number>, "capture", "element", "guidance", "says", "fix", "evidence"}]}]}`, answered `{"kind": "tide-xcode.settled", "version": 1, "settled": [{"fault", "severity": "warning" | "review", "why"}]}`. Settled as a `review`, every finding of it is one in `findings`; settled as a `warning`, or unanswered twice, the entry is a warning. The record's `settled`, `[{"gave": [{"finding": <its place in verdict.findings, from 0>, "severity"}], "severity", "why"}]`, says what each part gave, and `verdict` keeps it (ADR 0140). A warning that cites AD-082 or AD-083 on an `element` is first put to the evidence, and one on an element the last two reviews found something on, on that screen and platform, to the fixes they asked for, so that doing what a review asked is no fault in the next (ADR 0141): a recheck, `{"kind": "tide-xcode.recheck", "version": 1, "instructions", "findings": [{"finding": <number>, "capture", "element", "guidance", "says", "fix", "evidence", "is"?: {"role", "label", "value", "text"}, "asked"?: [{"says", "fix"}]}]}`, `is` what the request holds of that element, is answered `{"kind": "tide-xcode.rechecked", "version": 1, "refuted": [{"finding", "by": "label" | "value" | "text" | "asked", "why"}]}`. One it refutes is left out of `findings`, so it needs no explanation, and the record's `refuted` names it with what the field, or the fix, `holds`; unanswered twice, every warning stands (ADR 0108). A capture no verdict lists in `examined` is asked once more, fresh; one still left out is named on stderr and by `review check`, and `review run` exits {const:blocked}, its record and every finding on stdout. A field a verdict or its finding has beside those asked for is kept in the verdict's `notes`, `["<field>: <what it says>"]`, and said on stderr; it decides nothing. `review request` and `review run` say on stderr how large it is and in how many parts, and warn when a part is past the budget whatever its scope. The program is an AI agent started fresh for each request, with no context of the author's. A wrapper around an agent's non-interactive mode serves. A comparison, `{"kind": "tide-xcode.comparison", "version": 1, "request", "capture", "order": "new_first" | "approved_first", "instructions", "first": <capture>, "second": <capture>, "critiques", "asked"?: {"corrected": [<finding>…], "notes": [<finding>…]}, "digest"}`, is answered `{"kind": "tide-xcode.preference", "version": 2, "preferred": "first" | "second", "margin": "clear" | "slight", "reason": "<one line>"}`: each comparison is a reviewer started on it alone, so its answer is that comparison's. `asked` is what the change was asked to do, so that doing it is not judged worse taste (ADR 0020): the request's `corrected`, and with `--last` the last record's findings on captures drawn anew since, which the record keeps as `notes`; a comparison with neither has no `asked`. With `--last`, a restatement, `{"kind": "tide-xcode.restatement", "version": 1, "instructions", "standing": [{"standing": <number>, "capture", "element", "guidance", "says", "fix", "evidence", "redrawn"?: true}], "findings": [{"finding": <number>, …, "candidates": [<standing numbers>]}]}`, is answered `{"kind": "tide-xcode.restated", "version": 1, "restated": [{"finding", "standing"}]}`; it is asked only when a finding has a candidate, and, answered twice by what is no such list, leaves every finding listed. After it, a reconciliation, `{"kind": "tide-xcode.reconciliation", "version": 1, "instructions", "asked": [{"asked": <number>, "capture", "element", "guidance", "says", "fix", "evidence"}], "findings": [{"finding": <number>, …, "candidates": [<asked numbers>]}]}`, is answered `{"kind": "tide-xcode.reconciled", "version": 1, "reconciled": [{"finding", "asked", "fix", "why"}]}`; unanswered twice, every finding keeps its own fix. A comparison answered no preference is asked once more, and twice more after the rest are answered; one still unanswered is left out of the record, the verdict and every other comparison kept, and named in its `uncompared`, `[{"comparison", "capture", "order"}]`, on stderr, and by `review check`: `review run` then exits {const:blocked}, its record on stdout. Run on the same request with `--last` a record that lacks comparisons or captures, it asks only those, every finding and answer kept (ADR 0088, 0103); `--last` a complete record of the same request reviews anew. `tide-xcode` refuses a request edited after `review request` answered it, waits {const:reviewer_limit} s, takes the answer of a program that has printed a whole JSON object and then nothing for {const:reviewer_quiet} s without waiting for it to exit, ends every process it started then and at the limit, and refuses with `reviewer_unavailable` when there is no reviewer, or it fails, runs past the limit, or answers no verdict on this request; the change then stays blocked.
    #|
    #|A record carries a digest of what it holds, so an edit is found; the digest is no signature, and a record forged whole with it recomputed is not told apart from one `review run` wrote.
  ),
)

///|
/// The help's own topic on a generated project.
let project_topic : @help.Topic = @help.Topic::new(
  "project",
  (
    #|A SwiftUI project for iOS, iPadOS and macOS that `tide-xcode new` writes and `tide-xcode upgrade` keeps current, built and tested on this Mac without a simulator.
    #|
    #|## What a project holds
    #|
    #|- `tide-xcode.json`, the manifest: `{"kind": "tide-xcode.project", "version": 1, "name", "bundle_id", "summary", "platforms", "locales", "editions", "app_version", "build", "core_flows": [{"id", "summary", "scenarios", "flows": {"<target>": "<flow>"}}], "modules": ["<module>"]}`. It is the project's: edit it, then run `upgrade`. A core flow's `flows`, which it may leave out, names the trot-cli flow recorded for each target its platforms need (`ios/iphone`, `ipados/ipad`, `macos/mac`), one per target sharing one script; a target it does not name is the flow named by its `id`. `modules` are those `add` wrote (`tide-xcode help modules`). `platforms` are of `iOS`, `iPadOS`, `macOS`; `locales` start with `en`, the screens' development language, each a locale Xcode names (`ja`, `pt-BR`, `zh-Hans`); the template has words for {const:locales}, and in any other locale its strings are written in English, marked `needs_review` for a translator; the first of `editions` is the main one, each other an app of its own, bundle `<bundle_id>.<edition>`, compiled with `EDITION_<EDITION>`.
    #|- `Package.swift`: the app's library `<Name>App` (its model, fixtures, screens and scenarios), the scene runtime `TideScene` it declares them with, the dynamic library `<Name>Scenes`, which the native host loads, one `<Name><Module>Scenes` for each module's flow, the app `<Name>`, and the host tests `<Name>AppTests`, which run every scenario. The project carries no host: the macOS host and the iOS host are tide-xcode's own, built from the runtime it carries into the user's cache the first time a command needs one (ADR 0019); `tide-xcode host <dir> <verb>` runs one on the project, and `measure`, `upgrade --replay` and `release screenshots` run each platform's own. A project an older tide-xcode wrote carries `Sources/TideHost`, `TideConformance`, `tide-host` and `tide-ios-host`: nothing runs them, and its next `upgrade` removes each one unedited and names each edited one in `no_longer_run`.
    #|- `design/design-system.json`, the design system (`tide-xcode help design`), and `Sources/<Name>App/DesignTokens.swift` and `Tests/<Name>AppTests/DesignTokensTests.swift`, written from it: change the first, then run `upgrade`.
    #|- `design/plan.md`, the design plan, the project's from the moment it is written: the starter's, to rewrite for the app before its first screen (`tide-xcode help design`), its core tasks first, which `check` holds the scenarios and the manifest's core flows to.
    #|- `Sources/<Name>App/Sample.swift`, every sample the previews, scenarios, captures and store screenshots show, in one place, each text its source words, looked up by `SampleLocale.words` in the locale the host builds each scenario in, the variant's it draws (`SampleLocale`): its IDs, steps and expectations are the same in every locale. That locale holds only while the scenarios are built: a scenario's steps run after, so a `words(…)` the reducer calls answers the source's words in every locale. A sample word the reducer needs (the day it stamps on a sent turn) is a field of the fixtures, filled where they are built with the scenario (`today: words("Sunday")`) and read as `world.fixtures.today`. The rule `localized` names a sample text a capture draws in the source's words where its entry in that locale has others.
    #|- `Sources/<Name>App/Sample.xcstrings`, the sample catalog, the project's, merged as the string catalog is: each sample text in each of the manifest's locales, keyed by its source words. Write each as a person of that locale would, their names, shops and dishes, never translated word for word; a person's data in two languages is no fault. A locale it lacks shows the source's words: the template's are in English, `"state": "needs_review"`, until written and marked `translated`. Mark an entry `shouldTranslate: false` where its words are the same everywhere (a chemical symbol, a ratio, a name). Its keys, like the string catalog's, must differ by more than case and punctuation: the build generates a string symbol for every key of each catalog, its letters and digits with case folded, and refuses two keys that name one (`S r G` and `S R G`, `CO` and `Co`), which `check` refuses first, `--no-build` too, each set with the catalog. It refuses as early a key of either catalog that has no symbol, format specifiers and punctuation alone (`%@, %@`, `%lld%%`, `—`): put a word in it (`%@ and %@`), or join the texts with no key of their own (`Text(verbatim:)`). Where case is what a text means (sargam, a formula, a code), key it by words that differ otherwise (`Bhairav ascent` for `S r G m P d N Ṡ`), and write the text itself as its words in the entry, in the source language (`en`) and each other locale. An app upgraded from a starter before it keeps its own `Sample.swift`; to give it a sample per locale, look each text up as the starter's does and list the catalog among the target's resources in `Package.swift`.
    #|- `Sources/<Name>App/Localizable.xcstrings`, the string catalog, the project's: each string in each of the manifest's locales but `en`, its source language, where a key is its own words and an entry is needed only for plural forms; in a locale the platform has no plural rules for (Low German, `nds`) every number draws `other`, so write one sentence there in which no word agrees with the number (`Parts left: %lld`); a test holds every string present in each other locale the catalog names. A string the template has no words for in a locale is its English, `"state": "needs_review"`: translate it in Xcode or the file and mark it `translated`. `new`, `upgrade` and `inspect` answer `undrawn`, `[{"locale", "key", "forms"}]`, each string with a plural form the platform picks for no number in that locale (`one` in `nds`), which `check` warns of: remove it. They answer `untranslated`, `[{"locale", "strings", "samples", "missing", "untyped"}]`, how many strings, and sample texts of the sample catalog, each locale has still to write; `missing` names each key the app's sources (`Sources/<Name>App/`) use, as the upgrade leaves them, that the catalog has no entry for, counted in `strings`, as the catalog writes it (an interpolation its format specifier: `"\(n) days"` is `%lld days`, and a literal `%` beside one doubled, `"\(n)% done"` is `%lld%% done`, as `check` reads keys): add it to the catalog in each locale, as written. An interpolation whose type the sources do not tell (no declaration names its value, as an integer literal's `let n = 108`, `rounds: Int` of `\(item.rounds + 1)`, `tempo: Int?` of `x` bound by `if let x = item.tempo`, `guard let x = item?.tempo` or `while let`, or `func weight(_ kg: Double) -> Text` of `\(weight(x))`, a `%@`, does, as a number's or a `String`'s initializer, `\(Int(x * 100))`, a `%lld`, and `\(Double(…))`, a `%lf`, do whatever their arguments, as a `Text` interpolated into a `Text`, `\(Text(verbatim: x))`, a `%@`, does, as a fold takes its seed's, `let total = xs.reduce(0) { $0 + $1.kg }` a `%lld`, and `max(…)`, `min(…)` or `abs(…)` its arguments' one) is in no `missing`, which names only keys a build looks up, but in `untyped`, `[{"form", "values", "at": ["<path>:<line>"]}]`, its form naming it, `%{specifier of \(total(of: xs))} left`, `values` each such expression: write its type where it is declared (`let total: Int = …`), and the key it then has (`%lld left`) is named in `missing`, counted in `strings` either way. A name two types declare with types of two specifiers (`tens: Int` of `Tally`, `tens: CGFloat` of `Band`) is of the one the expression names, `\(tally.tens)` with `let tally: Tally` a `%lld`; where it tells neither, it is in `untyped` too, until the catalog has its key with a specifier: bind it with its type (`let tens: Int = made().tens`) and interpolate that. A file the upgrade writes is read as this build writes it; one it keeps, or leaves in conflict, as the project's own, so a key only the template's text uses (a starter string the app renamed, or one in a `.tide-new`) is missing nowhere, as `check` finds.
    #|
    #|To add a locale to a project, add it to the manifest's `locales` and run `tide-xcode upgrade <dir>`: it adds the locale to every string of the catalog that lacks it and to the design system's `variants.locales`, an `update` of each that keeps every edit; it removes none. Then translate its strings and add the locale to the store listing.
    #|
    #|A date or number the system formats (`Date.FormatStyle`, `DateFormatter`, `.formatted()`) is drawn in the view's locale from the platform's own data, which no catalog writes: in a locale whose calendar data the platform lacks (iOS 27.2's Dhivehi, `dv`) a month falls back to CLDR's placeholder, `M04 10` for April 10. In such a locale name the months from the string catalog (a key per month beside the formatted day); the rule `localized` finds `M01` to `M12` drawn in one locale's capture that another's of the same state does not hold.
    #|- `App/Assets.xcassets`, the asset catalog, its `AccentColor` the design system's `accent` in each appearance, on a Mac its `accent.fill`, as AppKit fills a sidebar's selected row with it under white text whatever the list's `.tint` (the macOS host draws in the color this file holds, the system's accent without it), and `App/AppIcon.icon`, the app icon for every platform and size (Icon Composer's format): the app's initial on the accent. Both are written from the design system while it declares `accent`; replace the icon's glyph, `App/AppIcon.icon/Assets/glyph.svg`, with the app's own and an upgrade keeps it.
    #|- `project.yml`, the Xcode project's spec for XcodeGen: an app target per edition on iOS (iPhone and iPad as the platforms say) and on macOS, each with a scheme, its version and build from the manifest.
    #|- `App/Info.plist`, the manifest's `locales` as the app's own localizations (`CFBundleLocalizations`), which every app target adds to the Info.plist Xcode generates: the system offers the app in those languages alone, and without them shows its English strings, whatever the catalog holds. To see the built app in one, launch it with `-AppleLanguages "(ur)"`; on a Mac a right-to-left language needs `-AppleTextDirection YES` too, which System Settings sets when a person chooses the language.
    #|- `.tide/ledger.json`, what tide-xcode last wrote: each file's digest and the skeleton, {const:skeleton} for this build.
    #|
    #|The app starts on its fixtures: a core flow (ADR 0005) is integrated with live services only once the owner's approval of its screens and behavior is verified. `inspect` answers each core flow's integration `closed` until it reads, from `--verdicts` and `--captures`, the owner's signed approval of the flow as it is now.
    #|
    #|## Delivery
    #|
    #|`release` rehearses the delivery to TestFlight and the App Store; it uploads nothing, and submitting and publishing stay the owner's, in App Store Connect. What it reads:
    #|
    #|- `team` in the manifest, the owner's 10-character Team ID: absent until the owner writes it. `upgrade` writes it into each target as `DEVELOPMENT_TEAM`; every target signs automatically.
    #|- `App/PrivacyInfo.xcprivacy`, the privacy manifest, the project's from the moment it is written: no tracking, no data collected and no required-reason API, as the template uses none. Declare there what the app collects, and each required-reason API its code uses: `release readiness` names each it finds undeclared.
    #|- `INFOPLIST_KEY_ITSAppUsesNonExemptEncryption: NO` on each target: the template uses no encryption. Set it `YES` once the app does.
    #|- `store/listing.json`, the store listing, the project's: `{"kind": "tide-xcode.listing", "version": 1, "privacy_url", "support_url", "marketing_url", "editions": {"<edition>": {"<locale>": {"name", "subtitle", "description", "keywords", "promotional_text", "whats_new", "screenshots": ["<scenario>"]}}}}`, each edition in each of the manifest's locales (`en` is App Store Connect's `en-US`). `readiness` holds it to App Store Connect's limits: a name of 2 to 30 characters, a subtitle of 30, a description of 1 to 4000, keywords of 100 bytes, promotional text of 170, what's new of 4000, 1 to 10 screenshots, and the privacy policy and support URLs. `new` names the starter's `add-item`, `edit-item` and `complete-item`: an app that deletes those scenarios names its own there, its core tasks' first. `check` warns of each screenshot that names a scenario no source of the app declares, and `release readiness` blocks on it.
    #|- `store/screenshots/`, what `release screenshots` drew: `<edition>/<locale>/<display>/<nn>-<scenario>.png` for each scenario the listing names, on each display the platforms require (iPhone 6.3-inch 1179x2556 and iPhone Duo's outer and inner displays, 1398x2034 and 2853x2007, for iOS; iPad 13-inch 2064x2752 for iPadOS; Mac 2880x1800 for macOS), opaque PNG, and `manifest.json`, its record: `{"kind": "tide-xcode.screenshots", "version": 1, "revision", "screenshots": [{"edition", "locale", "store_locale", "display", "scenario", "path", "width", "height", "sha256", "host", "approximations"}]}`. Each display is drawn by its platform's own host, and a screenshot the record does not name its own host's (an iPhone or iPad one AppKit drew, or one naming none) is a `blocking` gap, whatever file sits at its path (ADR 0016). An iPhone or iPad screenshot the iOS host drew on this Mac, in compatibility mode, counts (ADR 0017). A display App Store Connect does not require yet, iPhone Duo's until 2027-04-01, is an `advised` gap, and `blocking` from that day. Draw them again after a change to the screens or the listing.
    #|
    #|What only a device or the owner's account can settle stays a `pending` gap: launch on an iPhone and iPad, the performance budget on a device, touch and sensors, a signed install, the App Privacy answers. Until `release screenshots` has drawn them, the store screenshots are `pending` too; then a missing one, or one of a size App Store Connect does not take, is `blocking`.
    #|
    #|## An upgrade keeps your edits
    #|
    #|`upgrade` compares each file with what tide-xcode last wrote and what this build writes, and acts on it:
    #|
    #|{table:action}
    #|
    #|Before it writes, it records how to undo it in `.tide/rollback/`: `upgrade --rollback` puts back each file it replaced or removed, removes each it created that was not edited since, and restores the ledger. A write that fails undoes the whole upgrade at once.
    #|
    #|## A map
    #|
    #|Draw a place with MapKit's live `Map`, in the app and its captures alike: each capture waits for its tiles and labels, 1 to 3 s, at most 5. Give it a fixed `initialPosition` from the scenario's state, never `.automatic` or the user's location, so each run shows the same place, and its places as `Marker`s or `Annotation`s from `Sample.swift`. Name the map for VoiceOver by `.accessibilityLabel(_:)`. The shops and streets MapKit names on it are no elements of the capture, so no rule judges them.
    #|
    #|The tiles come from Apple, so drawing them needs the network; a capture does not. Without it the map is a blank or a bare grid under its markers, and `evidence` names the capture in `mapless`: that is the capture's lack, not the app's, so change nothing in the app for it, and run `evidence` again with the network before the review. A map of open water alone, nearly one color, is named too. The map's own labels may change from one day to the next, and its captures with them.
    #|
    #|## Building without a simulator
    #|
    #|`inspect`, `new` and `upgrade` answer `checks`, the commands that build and test the project on this Mac, and `check` runs them, timing each: `swift test` runs the scenarios' and modules' model tests, which draw nothing: portable, and no evidence of how any platform renders a screen (only its own host's captures are, ADR 0016). A project with no macOS target runs them instead with `xcodebuild test -scheme <Name>-Package -destination 'platform=macOS,variant=Mac Catalyst'`, on the package's own workspace (`.swiftpm/xcode/package.xcworkspace`, which `new` writes and git keeps): built with iOS's SDK, so a view may use what only iOS has, `navigationBarTitleDisplayMode` among it, with no `#if os(iOS)`; `xcodegen generate` writes the Xcode project; `xcodebuild build` builds each app target for a generic device, `-destination generic/platform=iOS` or `macOS`, unsigned, into `.build/tide/`; with the purchase module, `xcodebuild test` runs its StoreKit tests on this Mac (`tide-xcode help modules`). None boots, leases or drives a simulator. A device's own behavior stays unchecked until it is run on the device.
    #|
    #|`check` meets each scenario's expectations as one platform compiles `semantics(of:)`: macOS's under `swift test`, iOS's under Mac Catalyst, which runs only for a project with no macOS target. What an `#if os(macOS)` or `#if !os(macOS)` changes in `semantics` is met, in a project with both, only by `evidence` on that platform's own host, a `failing` state there after a passing `check`. Keep an `.items(role:)` the same on every platform, or give an element only one platform shows another role.
    #|
    #|## From `new` to a reviewed screen
    #|
    #|1. `tide-xcode doctor`: this Mac can run it, and `reviewer` names the reviewer.
    #|2. `tide-xcode new <dir> --name <Name> --bundle-id <id>`, a Git repository with its first commit outside any other, then edit the design system, the screens and their scenarios; `tide-xcode upgrade <dir>` after editing the design system or the manifest.
    #|3. `tide-xcode tokens check <dir>/design/design-system.json`, then `tide-xcode check <dir>`.
    #|4. `tide-xcode evidence <dir>`, then the review, as the topic [design](help:design) walks them: the change passes when `review check` answers `pass`.
  ),
)

///|
/// The help's own topic on capability modules.
let modules_topic : @help.Topic = @help.Topic::new(
  "modules",
  (
    #|Capability modules `tide-xcode add` writes into a project: data, its service's API, privacy consent, accounts, purchases, analytics, support and push, each production Swift in the app library on deterministic fixtures. Read the topic [project](help:project) first.
    #|
    #|## What a module is
    #|
    #|Each module's Swift is in `Sources/<Name>App/<Module>/`: its model, a replaceable dependency (a protocol), the live implementation of it on Apple's frameworks, a fixture implementation, and its flow, a prototype whose screen draws what the flow shows. The flow has a scenario on each fixture, `<module>-<fixture>`:
    #|
    #|{const:fixtures}
    #|
    #|`swift test` runs every scenario (`Tests/<Name>AppTests/<Module>Tests.swift`), and the native host loads each module's flow from its own library, `<Name><Module>Scenes`: `tide-xcode host <dir> serve --product <Name><Module>Scenes`. The app runs a module on its fixtures until the owner passes the live implementation where the app takes the dependency; `inspect` answers each module's integration `fixtures`, what it needs and the environment its live implementation reads.
    #|
    #|A module's screen, its flow's `view`, gives its title to the bar of the navigation stack the app shows it in, or to the Mac's window, and holds no stack of its own. A button that leads to another module's screen or to Settings sends an action the flow leaves to the app's shell.
    #|
    #|Real credentials and endpoints never enter the project or its fixtures: a live implementation reads them from the process environment or the app's Info.plist (`LiveConfiguration.value`), which a build setting fills (`optokens env <project>` locally, CI secrets in a pipeline). No fixture holds one.
    #|
    #|## The modules
    #|
    #|{table:module}
    #|
    #|What each needs first, which `add` refuses without (`missing_module`):
    #|
    #|{const:requires}
    #|
    #|## Generated from the project's documents
    #|
    #|`api/openapi.json` is the project's OpenAPI 3 document, in JSON. `upgrade` writes `Sources/<Name>App/API/APIClient.swift` from it: each schema of `components.schemas` (an object of properties of `string`, `integer`, `number`, `boolean`, arrays of them, and `$ref`s to other schemas) a `Codable` struct under `API`, each operation (`get`, `put`, `post`, `delete`, `patch`, with an `operationId`) a method of `APIClient`, its `path` and `query` parameters its arguments, a JSON request body `body:`, and the first 2xx response's JSON schema what it answers. 401 and 403 throw `APIError.denied`, 5xx, 408 and 429 `.unavailable`. What it does not read (an inline object schema, `oneOf`, a header parameter, a non-JSON body) is refused with `module_document`, every fault at once, each naming the file and a JSON pointer to where.
    #|
    #|`analytics/tracking-plan.json` is the tracking plan, `{"kind": "tide-xcode.tracking-plan", "version": 1, "events": [{"name": "item_completed", "summary": "…", "properties": {"item_id": "string", "position": "integer"}}]}`: names in snake case, property types `string`, `integer`, `number`, `boolean`. `upgrade` writes `Sources/<Name>App/Analytics/Events.swift` from it, one case of `AnalyticsEvent` for each event; an event is queued only while consent permits analytics.
    #|
    #|Both documents, and `StoreKit/Products.storekit`, belong to the project from the moment they are written: edit them, then run `upgrade`. The Swift written from them is tide-xcode's.
    #|
    #|## Purchases on this Mac
    #|
    #|StoreKit answers a test session only inside an app, not under `swift test`. The purchase module adds to `project.yml` a macOS app, `<Name>StoreKitHost`, and the tests it hosts, `<Name>StoreKitTests`, which run the live client against `StoreKit/Products.storekit` with `SKTestSession`: products, a purchase, a subscription, Ask to Buy, a purchase StoreKit refuses (`setSimulatedError`) and a refund. An app that sells starts `LivePurchaseClient.listenForUpdates()` at launch, as the host does. `checks` gains `xcodebuild test -scheme <Name>StoreKitTests -destination platform=macOS`, each test held to 60 s so a hang fails rather than waits: it runs on this Mac, signed to run locally, makes no real purchase and needs no App Store account. A unit test holds the fixtures' products and prices to the same file.
    #|
    #|## Apple's documentation
    #|
    #|The constraints each module keeps, from these pages:
    #|
    #|{const:sources}
  ),
)

///|
impl @help.Command for Command with fn help(self) {
  match self {
    Add =>
      @help.CommandHelp::new(
        "add",
        group=by_the_agent,
        text=(
          #|Adds a capability module to a project: declares it in the manifest's `modules` and writes its files as `upgrade` writes them. Read the topic [modules](help:modules) first.
          #|
          #|It answers what `upgrade` answers. A module the project declares already is an upgrade: a rerun writes nothing. It refuses with `missing_module`, writing nothing, when the module needs one the project does not declare, and with `module_document` when a document it writes Swift from does not read. `upgrade --rollback` undoes it, the manifest with it. To remove a module, take it out of `modules` and run `upgrade`: its files not edited since are removed.
        ),
        args=[
          @help.Arg::positional("dir", help="The project's directory."),
          @help.Arg::positional(
            "module",
            help="The module to add.",
            values=@project.Module::all().map(m => {
              (@help.Table::code(m), @help.Table::help(m))
            }),
          ),
        ],
      )
    New =>
      @help.CommandHelp::new(
        "new",
        group=by_the_agent,
        text=(
          #|Writes a new SwiftUI project into a missing or empty directory: its manifest, then every file `upgrade` writes. Read the topic [project](help:project) first.
          #|
          #|It answers what `upgrade` answers, every file `create`, and `"git": "initialized" | "inside" | "failed"`. Outside any Git work tree it runs `git init` in the directory and commits every file it wrote as `tide-xcode new`, in the user's Git identity: `initialized`. Inside one it commits nothing, as that repository and what goes into it are the user's: `inside`. `failed` means `git` is missing or refused (no identity, a hook); the project is written all the same, and `git init && git add -A && git commit -m "tide-xcode new"` in it does what it could not.
          #|
          #|It refuses with `not_empty` when the directory holds anything, and with `bad_project`, one fault each, when the options declare what a project cannot have.
        ),
        args=[
          @help.Arg::positional("dir", help="The project's directory."),
          @help.Arg::option(
            "name",
            help="Required. The app's name: an ASCII letter, then letters and digits, at most 40. It names the targets, the package and the Swift types.",
          ),
          @help.Arg::option(
            "bundle-id",
            help="Required. The main edition's bundle identifier, reverse-DNS, such as `com.example.todo`.",
          ),
          @help.Arg::option(
            "summary",
            help="What the app is for, in one sentence.",
            default="",
          ),
          @help.Arg::option(
            "platforms",
            help="The platforms, joined by `,`.",
            default="ios,ipados,macos",
          ),
          @help.Arg::option(
            "locales",
            help="The locales, joined by `,`, `en` first. One the platform has no data for (`arz`) is taken, and `warnings` says what falls back in it, its dates, numbers and direction, and names the nearest the platform has, if any (`ar-EG`). It names the locales whose script the system's serif has no face for (`hyw`), and one the system offers under another name (`pa-Arab`, offered as `pa-Aran`), too ([scripts](help:scripts)).",
            default="en",
          ),
          @help.Arg::option(
            "editions",
            help="The editions, joined by `,`, the main one first.",
            default="main",
          ),
        ],
      )
    Inspect =>
      @help.CommandHelp::new(
        "inspect",
        group=by_the_agent,
        text=(
          #|Answers where a project stands: run it before an upgrade, and before connecting a core flow to a live service. It reads everything and changes nothing.
          #|
          #|It answers `{"project": <manifest>, "skeleton": {"project": 1, "tool": 1}, "status": "current" | "behind" | "conflict", "files": [{"path", "action"}], "conflicts": ["<path>"], "core_flows": [{"id", "summary", "scenarios", "integration": "open" | "closed", "why": ["<reason>"], "environments": ["<capture drawn off a device, its runtime and limitations>"], "text_sizes": ["<capture or gap in a text size the owner cannot approve>"], "review": [<subject>]}], "modules": [{"module", "requires", "dependency", "live", "environment", "fixtures", "scenarios", "integration": "fixtures", "why"}], "assumptions": {"problems": ["<sentence>"], "open": [{"assumption", "why", "changes", "core_tasks", "results", "approach", "if_false", "trial", "instead"}], "reconsider": ["<approach>"], "owner": [{"approach", "question", "results", "instead", "recommended"}]}, "checks": ["<command>"]}`: each file's action is what `upgrade` would do to it, as the topic [project](help:project) lists them. `behind` means an upgrade would write something. It refuses with `not_a_project` on a directory `new` did not make, `newer_skeleton` when a newer tide-xcode wrote it, `bad_project`, `design_system` or `module_document` when its manifest, design system or a module's document has a problem.
          #|
          #|`assumptions` is where the design plan's stand ([assumptions](help:assumptions)): `open`, in the order to try them; `reconsider`, the approaches to put to a fresh call; `owner`, each choice the owner has not answered. A core flow that rests on an open one is `closed`. In a directory with a `design/plan.md` and no `tide-xcode.json` it answers `assumptions` alone.
          #|
          #|A core flow's integration is `open` only when the owner approved, in Moonlight, every capture of its scenarios and its recorded flow as they are now (ADR 0005). Connect a live service to a core flow only while it answers `open`; every other path goes on as its own review allows. To judge it, pass `--verdicts` with what `moonlight verdicts` answers and `--captures` with the manifest.json `tide-xcode host <dir> captures` wrote for the project's sources as they are, once per host the project's platforms need. For a project on iPhone or iPad and on the Mac:
          #|
          #|    tide-xcode host <dir> captures --platform macOS --out captures/mac
          #|    tide-xcode host <dir> captures --platform iOS --runtime mac --out captures/ios
          #|    moonlight verdicts > verdicts.json
          #|    tide-xcode inspect <dir> --verdicts verdicts.json --captures captures/mac/manifest.json --captures captures/ios/manifest.json
          #|
          #|Each draws the variants a Moonlight session of the project lists on that host, those the design system requires. `--runtime mac` draws iPhone and iPad where a session does, in the iOS host's app on this Mac, which needs its signing credentials and a session of this user on the console, locked or not; without it they are drawn in simulators, whose images differ from a session's, and Moonlight takes no approval of a simulator's capture. Each manifest is checked by itself; of several, each must name its host and no two the same one. It trusts a verdict only when its statement chains to the one before it on its subject, its passkey assertion, over the statement or over a group of verdicts one press signed that names the statement (`moonlight verdicts --help`), was made on Moonlight at `http://localhost` with the owner present and verified, and the key the manifest's `owner_key` pins (the base64 DER public key of the owner's passkey) signed it, checked by `/usr/bin/openssl`. The latest trusted verdict must approve the subject as it is: each capture's PNG, and the steps and script of `qa/flows/<flow>/flow.json` in the trot-cli ledger, for the flow the core flow's `flows` names for each target its platforms need. A capture is its scenario after its steps, as `captures` draws it: the frame the owner approves. A Moonlight session draws the same once it selects the scenario (or opens on it), so the version Moonlight takes from that session's capture has the manifest's digest, unless Liquid Glass had settled by one colour level in between: where a reason says an image changed and the screen did not, write the approved version with the `moonlight image` command it names and pass it as `--approved`. A capture no channel of a pixel of which is more than one level of 255 from that PNG is the approved version; the PNG counts only when its SHA-256 is the digest the owner signed. That flow counts only bound to its target (the flow's `target`), with its last replay, `qa/flows/<flow>/replay.json`, `green` on that target and on a runtime of that platform and family: on iPhone and iPad, the iOS host's app on this Mac counts (ADR 0017). A flow bound to no target or another, never replayed, or last replayed otherwise keeps the core flow closed with the remedy. A capture counts only when its platform's own host drew it (ADR 0016): an iPhone or iPad capture the macOS host drew, or naming no host, is historical and approves nothing, even with an approved digest, and its reason names the host to capture it on. Each capture's `runtime`, as the host measured it, is judged too: an iPhone or iPad capture drawn by the iOS host's app on this Mac, in compatibility mode, or in a simulator of its own device's family (an iPhone's in an iPhone's, an iPad's in an iPad's), counts (ADR 0017), and each such capture is listed in the flow's `environments` with the runtime and what it does not show; a virtual machine, a simulator of another family or another platform's runtime is historical. Each variant the design system requires (its displays, appearances and locales) that no manifest captured a scenario in keeps the flow closed, with the reason its own platform's host gives: why it was left `uncovered`, the crash, that its manifest was drawn without it, or that its manifest is not passed. iPhone Duo's displays are no variant required here: no approval waits for their captures, as an owner's review in progress would reopen for them, and `review` judges them from the evidence (ADR 0070). A text size other than `large` that no runtime the owner can approve draws, one missing or drawn in a simulator, never closes a flow: it is listed in `text_sizes`, and `review` judges it from the evidence (ADR 0005). A capture of a platform the project does not target keeps the flow closed with the remedy; Mac verdicts on unchanged images hold. A changed image reopens only its variant; a changed route, state, action or expected outcome reopens the flow even when every image is the same; a change elsewhere keeps both. Each reason in `why` names its subject; `review` lists the subjects to ask the owner about: run `moonlight request` for each, and leave the decision to the owner. Nothing here, and no agent, can approve.
        ),
        args=[
          @help.Arg::positional("dir", help="The project's directory."),
          @help.Arg::option(
            "verdicts",
            help="A file holding what `moonlight verdicts` answers.",
          ),
          @help.Arg::option(
            "captures",
            help="The manifest.json a host's `tide-xcode host <dir> captures` wrote for the project; once per host the project's platforms need.",
            repeatable=true,
          ),
          @help.Arg::option(
            "approved",
            help="An approved version's PNG, as `moonlight image <version> --out <png>` writes it; once per version whose capture has another digest.",
            repeatable=true,
          ),
        ],
      )
    Upgrade =>
      @help.CommandHelp::new(
        "upgrade",
        group=by_the_agent,
        text=(
          #|Brings a project to this build's files, keeping every file edited since tide-xcode wrote it; or undoes the last upgrade. Run it whenever the manifest or the design system changes, and after updating tide-xcode. Read the topic [project](help:project) first.
          #|
          #|It answers `{"status": "current" | "conflict", "dry_run", "skeleton", "files": [{"path", "action"}], "conflicts": ["<path>"], "no_longer_run": ["<path>"], "checks": ["<command>"], "warnings": ["<sentence>"]}` and exits {const:blocked} when a file is in conflict: the file is left as it is and this build's text written beside it, `<path>.tide-new`. Merge it, delete it, and run `upgrade --resolved <path>`. `no_longer_run` names each file of a host an older tide-xcode wrote into the project that was edited since, so kept and forgotten: tide-xcode's own host runs in its place (ADR 0019); the unedited ones are retired. `warnings` names each of the manifest's locales the platform has no data for or offers under another name (`pa-Aran` for `pa-Arab`), and what is lost in it. A rerun with nothing to do writes nothing.
          #|
          #|`--replay` rehearses the upgrade against the scenarios: before it writes and after, each host the project's platforms need replays every scenario on its own platform's variants (`tide-xcode host <dir> replay --platform <host>`), and `replay` answers `{"scenarios", "changed": [{"scenario", "title", "what": ["<each difference>"]}], "seconds"}`; with several hosts, each difference starts with `on the <host> host: `. A replay record must name the host it was asked of: one of another host, or naming none, is `build_failed`. A scenario's semantics are its expectations and what they found, the screens it starts and ends on, the run it reaches and the elements shown; pixels and titles are not. Each changed scenario blocks, `"status": "changed"`, exit {const:blocked}, the upgrade written: `--rollback` undoes it. `replay` is `null` when nothing was written. A replay that fails is `build_failed`, before the upgrade (nothing written) or after it. It takes no `--dry-run`.
          #|
          #|`--rollback` answers `{"restored": [<path>], "removed": [<path>], "kept": [<path>]}`, `kept` the files the upgrade created and that were edited since. It refuses with `no_rollback` when there is nothing to undo, and an upgrade that could not write with `write_failed`, once it has put everything back.
        ),
        args=[
          @help.Arg::positional("dir", help="The project's directory."),
          @help.Arg::flag("dry-run", help="Answer the plan; write nothing."),
          @help.Arg::option(
            "resolved",
            help="A conflict you merged: its file is yours from now on. Given again, each one.",
            value_name="PATH",
            repeatable=true,
          ),
          @help.Arg::flag(
            "rollback",
            help="Undo the last upgrade that wrote anything.",
          ),
          @help.Arg::flag(
            "replay",
            help="Replay every scenario before it writes and after, and block on each whose semantics changed.",
          ),
        ],
      )
    Version =>
      @help.CommandHelp::new(
        "version",
        group=by_the_agent,
        text=(
          #|Moves the project to its next build: raises `build` in the manifest by one, and the app version as `--bump` says or to `--to`, then upgrades. Run it before each build you deliver: App Store Connect takes each build number once per version.
          #|
          #|It answers what `upgrade` answers, `app_version` and `build` the new ones, and exits {const:blocked} on a conflict as `upgrade` does: the manifest is written, the edited file left as it is, this build's text beside it. `upgrade --rollback` undoes it whole, the manifest with it. `--replay` replays the scenarios before and after, and blocks on a change in their semantics, as `upgrade --replay` does. It refuses with `bad_project` a version lower than the project's or one App Store Connect does not take, and what `inspect` refuses.
        ),
        args=[
          @help.Arg::positional("dir", help="The project's directory."),
          @help.Arg::option(
            "bump",
            help="Which part of the app version to raise; none keeps it.",
            values=@project.Bump::all().map(b => {
              (@help.Table::code(b), @help.Table::help(b))
            }),
          ),
          @help.Arg::option(
            "to",
            help="The app version to set, such as `1.2.0`, in place of `--bump`.",
          ),
          @help.Arg::flag("dry-run", help="Answer the plan; write nothing."),
          @help.Arg::flag(
            "replay",
            help="Replay every scenario before it writes and after, as `upgrade --replay` does.",
          ),
        ],
      )
    Release =>
      @help.CommandHelp::new(
        "release",
        group=by_the_agent,
        text=(
          #|Rehearses a project's delivery to TestFlight and the App Store on this Mac, uploading nothing. Read the topic [project](help:project), its section on delivery, first.
          #|
          #|- `readiness` answers `{"status": "ready" | "blocked", "signing": [{"target", "platform", "bundle_id", "team", "style": "automatic", "entitlements", "capabilities"}], "gaps": [{"key", "weight", "message", "fix"}]}`, exit {const:blocked} while a gap is `blocking`. It reads the project and changes nothing.
          #|- `screenshots` builds the native host and, for each edition, the scenes library with `EDITION_<EDITION>`, in `.build/tide/`, then draws each scenario the listing names, in each locale, on each display the platforms require, each by its platform's own host (ADR 0016): an iPhone or iPad display by the iOS host, signed for development and run as an iOS app on this Mac, a Mac display by the macOS host; at a size App Store Connect takes (the display's points times its scale), opaque, with no simulator. Without the iOS host's signing credentials it stops with the fix, and nothing is drawn in its place. It writes `store/screenshots/` and its record, replacing the last only once every edition drew, and answers `{"status": "drawn" | "blocked", "record", "screenshots": [{"edition", "locale", "store_locale", "display", "scenario", "path", "width", "height", "sha256", "host", "approximations"}], "failing": ["<scenario whose expectations fail>"], "gaps", "steps": [{"command", "seconds", "log"}]}`. A scenario the listing names that the project does not declare is `bad_project`, naming it, and nothing is replaced; a failed build is `build_failed`.
          #|- `rehearse` archives each target unsigned into `.build/tide/archives/`, checks each archive's bundle identifier, version, build, privacy manifest and icon against the manifest, and answers `{"status", "uploaded": false, "would_upload": [{"target", "platform", "sends", "bundle_id", "app_version", "build", "kilobytes", "archive", "seconds"}], "screenshots": [<as `screenshots` recorded them>], "listing_locales", "gaps"}`, exit {const:blocked} while a gap is `blocking`. A failed archive is `build_failed`.
          #|- `submit` and `publish` are refused, always, with `owner_only`: they cannot be undone, and the owner takes them in App Store Connect.
          #|
          #|Each gap weighs:
          #|
          #|{table:weight}
        ),
        args=[
          @help.Arg::positional(
            "verb",
            help="What to do.",
            values=@core.ReleaseVerb::all().map(v => {
              (@help.Table::code(v), @help.Table::help(v))
            }),
          ),
          @help.Arg::positional("dir", help="The project's directory."),
        ],
      )
    Measure =>
      @help.CommandHelp::new(
        "measure",
        group=by_the_agent,
        text=(
          #|Times the performance budget of ADR 0002 on the project's scenes, on this Mac: run it after a change to the screens, and before a release.
          #|
          #|The host this tide-xcode built (`tide-xcode host <dir> measure`, ADR 0019) times, on a copy of the project in the user's cache (`~/Library/Caches/tide-xcode/measure/`, one per project, kept so a second run builds incrementally; each run removes every other copy whose project is gone, unused for a week, or past the newest few, `MeasureCache` in the runtime), a new host's cold start, warm switches of screen and of state, PNG export, and a saved edit to the visible frame (found through the scenes, whatever the app's words: it renames the first label the first list scenario's frame draws, else declares, that a view under `Sources/<Name>App` writes as `Text("<label>"`, `Button("<label>"`, `Label("<label>"` or `navigationTitle("<label>"`, and adds a field to the state type the prototype's `screen(of:)` takes; the project itself is never written). It answers `{"status": "within_budget" | "over_budget", "over": ["<measure>: p95 … ms … over … ms"], "report": {"coldStart", "switchScreen", "switchState", "png", "editToVisible": {"count", "failures", "median", "p95", "min", "max", "samples"}, "edits", "budget", "met", "over", "machine", "os", "notes"}}`, milliseconds, exit {const:blocked} when a budget is not met. It times each host the project's platforms need, apart, on its own platform's variants: the iOS host for iOS and iPadOS, signed for development and run as an iOS app on this Mac, and the macOS host for macOS (ADR 0016). With several hosts, `report` holds each host's by its name (`{"iOS": {…}, "macOS": {…}}`) and each line of `over` starts with its host. Each host's log is `.build/tide/logs/measure-<host>.log`, its report `.build/tide/measure-<host>.json`. A device's budget is not timed here: `release readiness` keeps it pending. A host that fails is `build_failed`, and what `inspect` refuses.
        ),
        args=[
          @help.Arg::positional("dir", help="The project's directory."),
          @help.Arg::option(
            "samples",
            help="How many of each warm measure to time.",
            default="20",
          ),
        ],
      )
    Host =>
      @help.CommandHelp::new(
        "host",
        group=by_the_agent,
        text=(
          #|Runs one verb of the native host on the project, as `measure`, `upgrade --replay` and `release screenshots` run it: for a verb they do not run themselves (`serve`, `export`, `captures`), or to see a run whole.
          #|
          #|The host is this tide-xcode's own, never the project's: the first command that needs it builds it from the runtime this binary carries, into `~/Library/Caches/tide-xcode/runtime/<digest>/`, in the debug configuration, the host's own code optimised; each command that uses the host (`evidence`, `measure`, `host …` and the rest), whether it builds the host or finds it built, then removes every build no process runs that is unused for a day or past the newest three such builds, so builds of other runtimes, as other worktrees make, do not pile up there (ADR 0019). Every record the host writes names it in `host_build`, `{"tool": "tide-xcode/<version>", "digest": "<runtime digest>"}`. It loads the project's scenes library, `<Name>Scenes`, on the host of the project's first platform; pass `--platform iOS` or `--platform macOS` after the verb for another. It passes the project's `platforms` as `--targets`: `captures` draws, and names in `uncovered`, only their variants, so a project without iPadOS gets no iPad capture. Without `--variants`, `captures` draws the variants the design system requires on that host, as a `webdriver` session of the project lists them, not the prototype's own (ADR 0028).
          #|
          #|Every argument after the verb is the host's own, passed to it as given; `tide-xcode host <dir> help` prints the host's verbs and flags. The host reads this process's stdin and writes its stdout and stderr; once it ends, `host` answers `{"host": ["<its command line>"], "exit": <its exit code>}` and exits with that code. A host that does not build is `build_failed`, naming its log.
        ),
        args=[
          @help.Arg::positional("dir", help="The project's directory."),
          @help.Arg::positional(
            "verb",
            help="The host's verb (`serve`, `export`, `captures`, `screenshots`, `replay`, `measure`), then its own arguments.",
          ),
        ],
      )
    Check =>
      @help.CommandHelp::new(
        "check",
        group=by_the_agent,
        text=(
          #|Runs the checks `inspect` answers, in order, on this Mac: run it after every change to the project, before it is reviewed or delivered.
          #|
          #|It answers `{"status": "pass", "steps": [{"command", "seconds", "log"}], "strings": [{"locale", "key", "state", "at": ["<path>:<line>"]}], "samples": [{"locale", "state", "keys"}], "warnings": ["<sentence>"]}`, each check's output kept in its log under `.build/tide/logs/`. `warnings` names, first, a project behind its design system, manifest or this tide-xcode, as `inspect` answers `behind`: each file `upgrade` would create, update or retire, and the fix, `tide-xcode upgrade <dir>`; until then the app builds, draws and tests what the last upgrade wrote, so an edited accent shows nowhere. It names each plural form of the string catalog that its locale never draws, by string, locale and form ([project](help:project)). It names a signature interaction whose state changes with no feedback of its own, read from the sources alone, as `--no-build` reads them, and blocks nothing: once the Brief is the app's own, the plan's signature scenario's actions (`.send(.<action>…)` in its steps), the state fields their reducer case reads or changes (`state.<field>`) and the fields it changes on a copy, assigned or by one of Swift's mutating methods (`items[index].days = 0`, `days`; `items[index].done.toggle()`, `done`; `items[index].quote?.agreed = true`, `quote` and `agreed`), and no `.sensoryFeedback(_:trigger:)` whose trigger names one of them, or no motion on it (`.animation(_, value:)` naming one, a `withAnimation` around the action, a `contentTransition` or `matchedGeometryEffect` in a source that reads it), each named; a plan line `No haptic, because …` answers the haptic (ADR 0096). `strings` names, for each of the manifest's locales but the catalog's source language, each key the app's sources (`Sources/<Name>App/`) use that `Localizable.xcstrings` lacks there, and every place they use it: `state` is `untranslated` (none in that locale) or the catalog's state for it (`needs_review`, `new`), a key with no entry at all (SwiftPM never adds one) being refused, as below; empty when every locale has every string. A key is the literal first argument of `Text("…")` (its `bundle:` and `tableName:` forms too, never `Text(verbatim:)`), `String(localized: "…")`, `LocalizedStringKey("…")`, `LocalizedStringResource("…")`, `Label("…", …)` or `Button("…", …)`, or of a function the app's sources declare whose first parameter is a `LocalizedStringKey` (`field("Name", …)` of `func field(_ key: LocalizedStringKey, …)`, `section(title: "…")` of `func section(title: LocalizedStringKey)`), or either literal of a conditional there (`Text(done ? "Undo" : "Done")`), an interpolation matching a catalog format specifier of its value's kind (`"\(n) items"` is `%lld items`, never `%@ items`) and a literal `%` beside one doubled, as SwiftUI does (`"\(n)% done"` is `%lld%% done`, `"100% cotton"` itself); a key with no entry is named as the catalog writes it, each specifier chosen by the type its declaration in scope gives its value (a `let` or `var` of the enclosing function or computed property first, its value's type where it writes none, then the enclosing type's own member; with none in the file, the sources' declaration of the name) (`%lld` an `Int` or a `.count`, `%lf` a `Double`, `%f` a `Float`, the one `specifier:` names, `%@` any other type), a `let` of a literal of its type (`let n = 108`, an `Int`), a call of a function the sources declare the type it returns (`\(weight(x))` of `func weight(_ kg: Double) -> Text`, `%@`), a call of a number's or a `String`'s initializer that type whatever its arguments (`\(Int(x * 100))` `%lld`, `\(Double(…))` `%lf`, `\(String(describing: x))` `%@`), a `Text` interpolated into a `Text` `%@` whatever it holds (`"You: \(Text(verbatim: x))"` is `You: %@`), arithmetic of its operands' (`\(item.rounds + 1)`, `%lld` where `rounds` is an `Int`), a name an `if let`, `guard let` or `while let` binds of the unwrapped type of its value (`x` of `if let x = item.tempo`, or of `item?.tempo`, `%lld` where `tempo` is an `Int?`), a closure's parameter (`$0`, `x in`) of the type of the elements of what it maps over (`n: Int?` in `n.map { … }`, `xs: [Int]` in `ForEach(xs) { … }`); a fold of its seed's (`let total = xs.reduce(0) { $0 + $1.kg }`, `%lld`; `reduce(into: 0.0)`, `%lf`), `max(…)`, `min(…)` or `abs(…)` of its arguments' one; an interpolation whose type the sources do not tell matches a specifier of any kind, and a string holding one with no entry is refused apart, never as a key a build makes: named with its form (`%{specifier of \($0)} degrees`), each such value, where it is used and the fix, to write its type where it is declared (`let total: Int = …`), after which `check` names the key; a key the catalog marks `shouldTranslate: false` is lacked nowhere. Add each to the catalog in its locale and mark it `translated`. `samples` names what each of those locales' sample lacks: `untranslated`, the keys of `Sources/<Name>App/Sample.xcstrings` still to write there, which show the source's words; or `one_language`, no source looks its sample up by `SampleLocale.words`, so every locale shows the source's (an app upgraded from a starter before it: `tide-xcode help project`); empty when each locale has its own. Before the checks it refuses with `build_failed`, a fault for each, every key the sources use that the catalog has no entry for: SwiftUI looks it up, finds none, and draws the source's words in every locale, which the catalog's own test cannot see; and, a fault for each set, every set of the catalog's keys that name one string symbol, equal once case is folded and all but letters and digits dropped (`Poured tonight` and `Poured Tonight`), each key with where the sources use it, and every such set of the sample catalog's keys (`Sources/<Name>App/Sample.xcstrings`; `S r G` and `S R G`); and each key of either catalog marked `"extractionState": "manual"` that has no symbol, holding no letter or digit but its format specifiers' (`%@, %@`): the build's string-symbol generation (`GenerateStringSymbols`) refuses them; where the design plan is refused too (`bad_project`, as `tide-xcode help design` says), one refusal names both, the plan's faults first, its `error` each one's joined by `; `. It stops at the first check that fails, refusing with `build_failed`: the command, its exit code, its last error line (for a test run, each failing test's first failure, every one of them) and where its log is. It refuses a command that names a simulator, and what `inspect` refuses.
          #|
          #|`--no-build` stops before the first check: it refuses what it refuses before them (the design plan's, the catalog's keys), in the same words, reading only the sources, and otherwise answers `pass` with `steps` empty. It builds nothing and runs in seconds, so a pre-flight runs it outside any queue.
          #|
          #|In a directory with a `design/plan.md` and no `tide-xcode.json` it checks that plan's core tasks, starting points and assumptions alone, and says so in `warnings` ([starting-points](help:starting-points)).
        ),
        args=[
          @help.Arg::positional("dir", help="The project's directory."),
          @help.Arg::flag(
            "no-build",
            help="Refuse only what reads the sources, before any check; build and test nothing.",
          ),
        ],
      )
    Clean =>
      @help.CommandHelp::new(
        "clean",
        group=by_the_agent,
        text=(
          #|Removes the project's build products and keeps everything else: run it when work on an app ends, or its disk space is needed. One app's take from half a gigabyte to a few.
          #|
          #|It removes, whole, {const:build_products}: what `check`, `evidence` and the other builds write there, so the next one builds them again, which costs it time and nothing else. It keeps the rest of `.build/`: evidence of every name, logs, archives, and any file put there by hand; keep nothing of your own inside those directories.
          #|
          #|It answers `{"removed": [{"path": ".build/out", "bytes": 131072000}], "bytes": 131072000, "tracked": []}`: each directory it removed with the disk space it took (blocks shared with a copy elsewhere are counted too, so the disk may gain less), their sum, and in `tracked` each it left whole because git tracks a file in it. With nothing to remove, `removed` is empty.
          #|
          #|It refuses with `busy`, removing nothing, while a process works in the project: one whose working directory is in it, or whose command line names it (a build, `webdriver --package <dir>`, a shell or an editor standing there), each named with its pid. The processes that started this command do not count, nor does `simhangar reap`, the timer `evidence` leaves to shut down its simulator: leave it running. A project `live` keeps up is one: `tide-xcode live <dir> --off` first. It needs no queue: it builds nothing.
        ),
        args=[@help.Arg::positional("dir", help="The project's directory.")],
      )
    Doctor =>
      @help.CommandHelp::new(
        "doctor",
        group=by_the_agent,
        text=(
          #|Says whether this machine can run `tide-xcode`: reads everything, changes nothing.
          #|
          #|Answers `{"reviewer": "…", "findings": [{"finding": "…", "fix": "…"}]}`, `findings` empty when there is nothing to fix. `reviewer` is the one `review run` starts: `built-in: <engine>`, with `, through stablehand` where that is installed, or the program `{const:reviewer}` names; `null`, with a finding, when there is none. `findings` names each line of the built-in design catalog that does not read, and a Mac with no session of this user on its console. The iOS host refuses at once there, as its app would get no window; a locked session shows it.
        ),
      )
    Reviewer =>
      @help.CommandHelp::new(
        "reviewer",
        group=for_each_change,
        text=(
          #|Puts one question to the reviewer `review run` starts, an agent fresh for each, and answers the JSON object it gave: how a design plan's concepts are judged ([concepts](help:concepts)).
          #|
          #|The question is a JSON object on stdin, whose `instructions` say what to judge and which JSON object to answer, any image named by its absolute path: `tide-xcode reviewer < question.json`. It records nothing: a review's verdict is `review run`'s alone. Which reviewer it is, `tide-xcode doctor` says ([design](help:design), The reviewer). It refuses with `reviewer_unavailable` when there is none, its accounts are at their usage limits or it answers no JSON, quoting the head of what it printed. `{const:reviewer_log}` set to a directory keeps each question and answer of the built-in reviewer there, as `<HHMMSS>-<pid>.json`, `.out` and `.err` ([design](help:design), The reviewer).
        ),
      )
    Starts =>
      @help.CommandHelp::new(
        "starts",
        group=by_the_agent,
        text=(
          #|Asks a fresh reviewer from where people start who open the app, and names the starting points its design plan does not answer: run it once the plan's are written, before the screens are built ([starting-points](help:starting-points)).
          #|
          #|It reads `design/plan.md` alone, so any directory that holds one will do. One call is given the plan's `## Brief` and `## Core tasks` and nothing else; a second, given its list and the plan's `## Starting points`, says which the plan leaves unanswered. It answers `{"reviewer", "named": [{"start", "task", "meets"}], "findings": [{"start", "task", "meets", "why"}], "seconds": [<each call's>]}` and exits 0 with findings too: they are the author's to weigh, and block nothing. It records nothing: keep the answer with `> starts.json`.
          #|
          #|It refuses with `bad_project`, calling nobody, while the plan's own starting points are missing or not whole, as `check` does, but for a scenario not built yet; and with `reviewer_unavailable` as `tide-xcode reviewer` does.
        ),
        args=[
          @help.Arg::positional(
            "dir",
            help="The directory that holds `design/plan.md`.",
          ),
        ],
      )
    Reconsider =>
      @help.CommandHelp::new(
        "reconsider",
        group=by_the_agent,
        text=(
          #|Asks a fresh reviewer whether to keep, change or drop each approach of the design plan whose assumption failed or that met a second fault: run it in place of another repair, when `check` says so ([assumptions](help:assumptions)).
          #|
          #|It reads `design/plan.md` alone, so any directory that holds one will do. Each call is given the brief, the core tasks that rest on the approach, what was seen and the alternatives, and nothing of what the author prefers. It answers `{"reviewer", "approaches": [{"approach", "answer": "keep" | "change" | "drop", "why", "owner": "<a question for the owner>" | null}]}`, and writes each answer into the plan as a `- Fresh call:` line under the approach's assumptions, with a `- Asks the owner:` line where the choice is the owner's: `inspect` then holds it under `owner`, with what was seen and the way recommended. With no approach due it calls nobody and answers none.
          #|
          #|It refuses with `bad_project`, calling nobody, while the plan's assumptions are not whole; and with `reviewer_unavailable` as `tide-xcode reviewer` does, the answers it had already kept.
        ),
        args=[
          @help.Arg::positional(
            "dir",
            help="The directory that holds `design/plan.md`.",
          ),
        ],
      )
    Guidance =>
      @help.CommandHelp::new(
        "guidance",
        group=by_the_agent,
        text=(
          #|Answers the design catalog's entries matching every filter given, offline: run it before designing a screen, and to read what a finding cites.
          #|
          #|It reads only the catalog built into the binary. It answers `{"count": 2, "total": 219, "entries": [{"id": "AD-075", "group": "无障碍", "topic": "文字对比度", "platforms": ["iOS", "iPadOS", "macOS"], "since": null, "kind": "recommendation", "method": "assisted", "basis": null, "guidance": "…", "evidence": "…", "question": null, "source": {"url": "https://developer.apple.com/…", "section": "…", "licence": null}}]}`; with no filter, every entry. A taste entry names its `basis` and, when its source is not Apple's, the source's `licence`; one a reviewer judges may ask a yes/no `question`, the review's rubric. `kind`, `method`, `basis` and the platforms are explained in the topic [design](help:design). A filter that matches nothing answers `"count": 0`.
        ),
        args=[
          @help.Arg::option(
            "platform",
            help="Only entries that apply on this platform; those for every platform included.",
            values=@design.Platform::all().map(p => {
              (@help.Table::code(p), @help.Table::help(p))
            }),
          ),
          @help.Arg::option(
            "kind",
            help="Only entries of this kind.",
            values=@design.Kind::all().map(k => {
              (@help.Table::code(k), @help.Table::help(k))
            }),
          ),
          @help.Arg::option(
            "method",
            help="Only entries gathered this way.",
            values=@design.Method::all().map(m => {
              (@help.Table::code(m), @help.Table::help(m))
            }),
          ),
          @help.Arg::option(
            "group",
            help="Only entries of this group, as an entry writes it (`无障碍`).",
          ),
          @help.Arg::option(
            "topic",
            help="Only entries of this topic, as an entry writes it (`文字对比度`).",
          ),
          @help.Arg::option(
            "id",
            help="Only this entry; given again, each entry named.",
            repeatable=true,
          ),
        ],
      )
    Tokens =>
      @help.CommandHelp::new(
        "tokens",
        group=by_the_agent,
        text=(
          #|Checks a project's design system, or prints it as SwiftUI: run `check` before any screen is built, and whenever the design system changes, run `upgrade`, which writes `DesignTokens.swift`, its test `DesignTokensTests.swift` and the accent's asset from it and records them in the ledger, so the next `upgrade` finds nothing in conflict.
          #|
          #|It reads the design system file, `{"kind": "tide-xcode.design-system", "version": 1, …}`, whose fields the topic [design](help:design) gives; it writes nothing. `check` answers `{"design_system": "pass", "findings": [{"key": "token_contrast:contrast.text.primary/surface.base@dark", "rule": "token_contrast", "severity": "error", "at": "…", "message": "…", "fix": "…", "guidance": ["AD-075"]}]}` and exits {const:blocked}, `"design_system": "blocked"`, when a finding is an error. `swift` answers `{"swift": "<source>"}`, the `DesignTokens` namespace `upgrade` writes, to read; saved in the project by hand it leaves the test and the asset behind and `upgrade` in conflict. It refuses with `design_system` while an error stands. A warning does not block here: `review check` carries it until it is corrected or explained.
        ),
        args=[
          @help.Arg::positional("verb", help="What to do.", values=[
            ("check", "Answers every finding of the design system."),
            ("swift", "Answers the design system as SwiftUI source."),
          ]),
          @help.Arg::positional(
            "system",
            help="The design system file, `-` for stdin.",
          ),
        ],
      )
    Evidence =>
      @help.CommandHelp::new(
        "evidence",
        group=for_each_change,
        text=(
          #|Captures the project's screens for review: every scenario, in every variant its design system requires, each on its own platform's host, and writes the evidence `review` reads. Run it after `check` passes, for every UI change; the topic [design](help:design) walks the review from it.
          #|
          #|With `--platform` it draws those platforms alone, and runs no host the others need: on an iPad and Mac project, `--platform macOS` boots no simulator. It is for looking while a screen is being worked on. Where that leaves out a platform the project targets, the evidence is partial: it goes to `.build/tide/evidence.partial/`, the last whole evidence in `.build/tide/evidence/` staying as it was, and it and the answer name each platform not drawn in `left_out`, `["iPadOS"]`. `review request` and `review run` take it; `review check` is blocked on it, naming each. A platform the project does not target is refused with `usage`.
          #|
          #|With `--scenario` or `--variant` it draws a draft: those scenarios in those variants alone, to confirm the fix of a finding in a few captures. A finding on `list/list-loaded@iOS,393x852,light,fr,accessibility3` is confirmed by `tide-xcode evidence . --scenario list-loaded --variant iOS,393x852,light,fr,accessibility3`. It answers `{"evidence", "revision", "captures", "findings": [{"key", "rule", "severity", "at", "message", "fix", "guidance", "captures"}], "failing", "uncovered", "failed", "steps"}`, `findings` what every rule of the topic design finds on those captures, under the `key` a review gives it: the one you fixed is gone from it. `coverage` is not judged, and `text_scaling` only between the variants drawn; `spacing`, which holds a gap against every variant, may name one the whole evidence does not. A draft goes to `.build/tide/evidence.draft/`, replacing the last, and leaves the whole and the partial evidence as they were; its kind is `tide-xcode.evidence-draft`, so `review` refuses it with `unknown_kind`. A scenario the project does not declare is refused with `build_failed`, naming those it does, and a variant it is not captured in with `usage`. While the app declares its concepts' sketches (`sketch-a`, …), any draw but of them alone is refused with `bad_project` ([concepts](help:concepts)).
          #|
          #|Each display the project's platforms require (the iPhone, iPhone Duo's outer and inner, iPad and Mac displays `release screenshots` draws) is crossed with every appearance, locale and text size in the design system's `variants`; a Mac keeps `large`, as macOS has no Dynamic Type. Each is one screen, the display's size, as a store screenshot is, but a Mac's, the size the app's window opens at (the design system's `window`): what a `Form` or `List` holds past its edge is in neither the picture nor the elements, and `beyond` names it (the topic [design](help:design) says how to capture the rest). It is drawn by the host this tide-xcode builds (ADR 0019): the macOS host for Mac displays, the iOS host for iPhone and iPad ones. Every display is drawn at once, by a run of its host of its own (ADR 0109). An iPhone or iPad one draws in an iOS simulator it leases from simhangar, of the newest iOS runtime installed that runs its device (iPhone Duo's has runtimes of its own), and waits for while the pool has none free, the others drawing meanwhile; iPhone Duo's simulator is unfolded for its inner display and folded for its outer one, through SpringBoard (ADR 0071); an inner display's capture where it did not unfold is a window at regular width on the outer one, and says so; and a project made before iPhone Duo leaves its variants `uncovered` until `upgrade` (ADR 0070): unsigned, while the Mac's session is locked too, its text growing with the text size (ADR 0017). With no iOS simulator runtime installed it stops with the fix, and nothing is drawn in its place.
          #|
          #|While it runs, it says on stderr where each display's run is, one line each, the runs' lines mixed: `evidence: ipad-13: leasing an iPad simulator` as a phase begins, `evidence: ipad-13: leased an iPad simulator in 17 s` as it ends, and `evidence: ipad-13: 12 of 120 captures drawn`, at most one such count every 10 s a display (`iphone-6.3`, `iphone-duo-outer`, `iphone-duo-inner`, `ipad-13`, `mac`). A crash of the host is said as it comes on the Mac, and in a simulator as macOS reports it, up to some 20 s after it: `evidence: mac: scenario list-loaded, variant mac-light-en-large, Mac: crashed the macOS host, drawing it once more: EXC_BREAKPOINT …`, with the crashed thread's top frames, and on the Mac Swift's fatal error, its file and line, in a simulator the report's path; the same again is said to be the app's, with the first frame that is not the system's, so correct that view without waiting for the end. The first command of a new tide-xcode version also builds its own host before any step, and says so. Stdout holds the answer alone.
          #|
          #|It writes `.build/tide/evidence/evidence.json`, `{"kind": "tide-xcode.evidence", …}` as the topic design gives it, each host's PNGs and captures manifest beside it, replacing the last: the last, when a `review check` passed on it, is moved whole to `.build/tide/evidence.reviewed/`, the base `review --base last` reads, in place of the one kept before; each capture's state is its scenario, its elements what the host read of the window and its pixels. It answers `{"evidence": "<path>", "revision": "<source revision>", "captures": <count>, "findings": [{"key", "rule", "severity", "at", "message", "fix", "guidance", "captures"}], "failing": ["<scenario whose expectations fail>"], "beyond": [{"state": "<scenario>", "variants": ["<platform>,<size>,<appearance>,<locale>,<text size>"]}], "mapless": [{"state", "variants"}], "shared": [{"state", "id", "elements", "variants"}], "uncovered": [{"state": "<scenario>", "host", "why"}], "failed": [{"platform", "host", "why"}], "steps": [{"command", "seconds", "log", "phases": {"build", "lease", "wait", "draw"}}]}`. `findings` is what every rule of the topic design finds on its captures, one entry a rule and place, `captures` the ids it fired in, and `[]` when they find none: `review request` holds the same, and `review run` starts no reviewer while one is an `error`, so correct those first. It blocks nothing here; the explanations and the last review are `review check`'s. `steps` is each display's run, all started at once, so the longest is about what the whole took, and `phases` its seconds by what it was doing, which add up to `seconds`: `build` the host's app and the project's screens, `lease` a simulator from simhangar, its wait for the pool among it (0 on the Mac), `wait` while other runs, another display's among them, build the screens or the iOS host's app, and `draw`, the app's launch among it; a host that ended before it said any is all `build`. `beyond` is each scenario whose screen holds more than its capture shows, and the variants it does in; it blocks nothing. `mapless` is each whose live map was captured without its tiles, as with no network, and the variants: run it again with the network to see the map; it blocks nothing either. `shared` is each ID several elements of one capture carry, and where (`tide-xcode help captures`). `failing` is each scenario a host drew whose capture does not show what it expects, a control it scrolls to that the frame does not show, an alert the Mac does not draw, or an item its `.shows` expects that the frame neither shows nor lays out past its edge, named with the variants it is left out in: the evidence names it with its host's reasons, and `review check` is blocked until its capture shows what it expects, as the screen review would judge is not the one the scenario names. A session that crashes its host is drawn once more in the host launched again, unless the crash is one an earlier scenario had. Crashing again, its scenario costs only itself: the rest are drawn, and the scenario is `uncovered`, `why` the crash with its exception and frames; the evidence names it too, and `review check` is blocked until it is drawn. Each host, the macOS host as the iOS one, has 60 s to answer each command of a session (open it, capture it), and the run as a whole has no limit. A session that passes the 60 s, or whose host another process ends (a memory guard, a `kill`), is drawn once more in the host launched again; failing again, it costs itself alone: its scenario is `uncovered`, `why` the session and the limit it passed or the signal, and every other capture is kept (ADR 0030). `revision` is the digest of the project's `Package.swift` and every file under `Sources` the hosts drew, string catalogs and images as much as Swift, but none whose name, or a directory's it is in, starts with `.`, as every capture the host writes names it: pass it to `review` as `--revision`. A host that captures nothing costs only its own platforms: the other hosts' captures are written, and each of its platforms is `failed`, `why` the host's last error and its log; the evidence names it too, and `review check` reports it not covered until it is drawn. A failed host's directory, `.build/tide/evidence/<host>/`, holds only the PNGs this run finished before the host failed, with no captures manifest: no evidence, as `evidence.json` names none of them. The last captures that host completed are kept apart, in `.build/tide/evidence.earlier/<host>/`, whose `manifest.json` names their `revision`, until the host draws again. While the project is behind (`inspect`'s `behind`), it says so on stderr before it draws, as `check` warns of it, and draws what the last upgrade wrote. It refuses with `build_failed`, naming the host's log, when no host captures anything, with `stale_evidence` when the sources changed while it drew, and with what `inspect` refuses.
        ),
        args=[
          @help.Arg::positional("dir", help="The project's directory."),
          @help.Arg::option(
            "platform",
            help="Only this platform, `iOS`, `iPadOS` or `macOS`; given again, each platform named. None draws every platform the project targets.",
            repeatable=true,
          ),
          @help.Arg::option(
            "scenario",
            help="A draft: only this scenario; given again, each named. None, with `--variant`, draws every scenario.",
            repeatable=true,
          ),
          @help.Arg::option(
            "variant",
            help="A draft: only this variant, `<platform>,<size>,<appearance>,<locale>,<text size>`, what a capture's id has after `@`; given again, each named. None, with `--scenario`, draws every variant.",
            repeatable=true,
          ),
        ],
      )
    Review =>
      @help.CommandHelp::new(
        "review",
        group=for_each_change,
        text=(
          #|Reviews a UI change: asks for the independent review of the variants it changed, has a fresh reviewer give it, and decides whether the change passes. Read the topic [design](help:design) first.
          #|
          #|- `request` reads `--evidence`, `--base` when given, `--system` and `--revision`, and answers the review request, `{"kind": "tide-xcode.review-request", "version": 1, "revision", "instructions", "scope": [<capture>…], "states": ["<screen>/<state>"], "added", "changed", "removed", "historical": [{"capture", "why"}], "findings", "corrected": [<finding>…], "unjudged": [{"rule", "elements", "of", "why"}], "guidance", "rubric": [{"entry", "question", "platforms"}], "plan": "<text>" | null, "approved": [<capture>…], "critiques": [{"capture", "critiques": […]}], "recurring": [{"reason", "count", "captures"}], "digest", "made_by": "tide-xcode <version>"}`, with `--critiques` when given. `plan` is the design plan, the `plan.md` beside the `--system` file, `null` when there is none. When `--system` is a project's `design/design-system.json` and that project is behind it (`inspect`'s `behind`), it says so on stderr before it seals, as `check` warns of it. It refuses with `stale_evidence` when the evidence was captured at another revision than `--revision`, and with `design_system` while the design system has an error. A capture is `changed` when its digest is not the base's, unless both PNGs are there as the evidence names them and no channel of a pixel is more than one level of 255 apart, as Liquid Glass settles: keep the base evidence's PNGs beside it.
          #|- `run` reads `--request` and starts the reviewer ([design](help:design), The reviewer), with the request's verdict request alone on stdin (each part of it, when it is split), its detail files beside it until the reviewer answers, then on each comparison of a changed capture of the sample with its approved one, in each order, with `--last` on which findings restate standing ones, after a verdict in parts on which of them are one fault, and on whether the evidence contradicts a warning on a label or a value, or a fix an earlier review asked for any warning on that element, and with `--last` on which findings object to such a fix, each then a `review` with a fix that meets both; it answers the record, `{"kind": "tide-xcode.review", "version": 1, "request": "<digest>", "revision", "reviewer", "captures": {"<capture id>": "<digest of its picture and elements>"}, "verdict": {…}, "findings": [<the last record's that stand, then the verdict's others>], "restated": [{"finding", "standing"}], "refuted": [{"finding", "by", "holds", "why"}], "reconciled": [{"finding", "asked", "fix", "why"}], "preferences": [{"comparison", "capture", "order", "preferred", "margin", "reason"}], "notes": [<the last record's findings on captures changed since>], "inputs": {"<a field of the request>": "<its digest>"}, "guidance": {"<entry>": "<its digest>"}, "named_elements": {"<capture id>#<element>": "<digest of all the request says of it and the pixels in its frame>"}, "made_by", "digest"}`, `made_by` the request's and `inputs` the digest of each field of it but `revision`, `digest` and `made_by`, by which a `check` that finds the record stale names what differs. Save it for `check`, and for the next `run`'s `--last`: a fault on an unchanged capture keeps the severity and the `key` it was first given; on a redrawn one a `review` item stays a `review` while the element it names is as it was, judged anew once that is redrawn or when it names none, and a restated warning keeps its `key` ([design](help:design)). It starts no reviewer while the request holds an error the rules found, which no verdict could pass: it refuses at once with `rule_errors`, exit {const:blocked}, a fault for each error with its fix and the draft that confirms it (`evidence --scenario --variant`). It refuses with `reviewer_unavailable` when there is no verdict to record, quoting the head of what the reviewer printed on stdout and stderr when its answer is no verdict, and with `bad_input` when the request or the last record was edited. To read in full what the built-in reviewer was asked and answered, set `{const:reviewer_log}` to a directory: it keeps each request as `<HHMMSS>-<pid>.json`, its answer as `.out` and the engine's stderr as `.err` ([design](help:design), The reviewer).
          #|- `check` reads what `request` reads, `--record` and `--explanations` when given, and answers `{"status": "pass" | "blocked", "revision", "request", "scope", "removed", "historical", "reviewer": "done", "errors": […], "unjudged": [{"rule": "contrast", "elements": 12, "of": 340, "why"}], "warnings": [{…, "resolution": "open" | "explained"}], "corrected": ["<key>"], "review": [{…, "judged_by": "reviewer", "captures", "also"?: [<finding>…]}], "bar": [{"key", "rule", "severity": "review", …, "captures"}], "compared": [{"key", "capture", "result": "better" | "worse" | "tie", "orders": "agreed" | "disagreed", "reasons", "decided_by": "reviewer" | "owner"}], "order_consistency": {"pairs", "agreed", "rate"}, "recurring_critiques": [{"reason", "count", "captures"}], "unused_explanations": […], "blocking": ["<reason and what to do>"], "other_version"?: "<both versions>"}`, exit {const:blocked} when blocked. A key is one entry of `warnings` or `review`, and one open warning: `captures` names each capture cited under it, and `also` holds what each further finding says, on its own `capture`; a key a warning and a Review item share is a warning. `bar` is the rules' findings on the bar of excellence ([design](help:design), The two tiers): the owner weighs them, and none blocks. A `--record` holding what `review run` refused with in its place, as `review run … > review.json` leaves it when the reviewer is unavailable, is no record: `reviewer` is `missing`, its reason in `blocking` naming the refusal's first fault and its fix. A warning the base evidence showed and this revision does not is `corrected`. `unjudged` counts, by rule and reason, the elements a rule could not judge: `0` errors says nothing of them, so look at them in the images.
          #|
          #|Each reads only files: the evidence the host wrote, never a simulator. Pass the same `--evidence`, `--base`, `--system` and `--revision` to `request` and `check`: a record answers only the request they make, and any change to them, or to the design plan, makes it `stale`. One whose request another version made and that differs in `instructions` alone is not stale: they are the tool's text, so an upgrade of `tide-xcode` since `request` costs no new review when it changed only them. One that differs in the catalog's entries too is `incomplete`: make the `request` again and `run` it with `--last` the record, which asks only of the entries that changed, on the captures they apply to; every other finding stands (ADR 0123). Where an upgrade changed more, as the rules' findings, the record is `stale`, and the version that made it can still `check` it. `other_version` names both versions whenever they differ, and a reason that blocks starts with them (ADR 0122).
        ),
        args=[
          @help.Arg::positional("verb", help="What to do.", values=[
            ("request", "Answers the review request of the change."),
            (
              "run", "Starts the reviewer on a request and answers the record of its verdict.",
            ),
            ("check", "Answers whether the change passes."),
          ]),
          @help.Arg::option(
            "evidence",
            help="The evidence captured at `--revision`.",
            value_name="FILE",
          ),
          @help.Arg::option(
            "base",
            help="The evidence last reviewed, or `last`: the last whole evidence a `check` passed on, found beside `--evidence` (in `.build/tide/evidence.reviewed/` once the next `evidence` moved it there). None, or `last` before any `check` passed, puts every capture in scope.",
            value_name="FILE",
          ),
          @help.Arg::option(
            "system",
            help="The design system file.",
            value_name="FILE",
          ),
          @help.Arg::option(
            "revision",
            help="The source revision the evidence was captured at: the `revision` `evidence` answered.",
          ),
          @help.Arg::option(
            "critiques",
            help="`request`, `check`: the owner's critiques, recalled for the captures most like theirs.",
            value_name="FILE",
          ),
          @help.Arg::option(
            "request",
            help="`run`: the review request, `-` for stdin.",
            value_name="FILE",
          ),
          @help.Arg::option(
            "last",
            help="`run`: the record of the review before this one; its findings on captures unchanged since stand as first judged.",
            value_name="FILE",
          ),
          @help.Arg::option(
            "record",
            help="`check`: the record `run` answered.",
            value_name="FILE",
          ),
          @help.Arg::option(
            "explanations",
            help="`check`: the explanations of warnings that may stay.",
            value_name="FILE",
          ),
        ],
      )
    Webdriver =>
      @help.CommandHelp::new(
        "webdriver",
        group=by_the_agent,
        stream=true,
        text=(
          #|Serves isolated SwiftUI sessions over the Moonlight WebDriver profile (W3C WebDriver Classic and a BiDi socket per session) on 127.0.0.1, with no desktop driver and no Appium. It starts `tide-host serve` as its child, on the host of `--platform` (ADR 0016: a variant's platform alone picks its host), and drives each session's views through it: an endpoint serves one host's variants, so an app for iPhone and Mac runs one endpoint for each. Without the iOS host's signing credentials, `--platform ios` stops with the fix; the macOS host never stands in.
          #|
          #|Once it listens it prints `{"serving": "<url>", "provider", "profile", "host", "prototypes"}` on a line of its own (`prototypes` from the macOS host alone); a client (WebdriverIO, the Moonlight conformance suite) connects to that URL. It serves until its stdin closes, then ends every session and the host and answers `{"stopped": "<url>", "requests": <n>}`; SIGTERM and SIGINT end it too, with no answer.
          #|
          #|While it listens it is registered (ADR 0032): a file of its own, `<pid>-<port>.json`, in `$XDG_STATE_HOME/moonlight-protocol/providers/` (default `~/.local/state/…`), says its url, pid, provider, runtimes, app and package, so a running `moonlight serve` shows it with no `--provider`, and registers its app's source in Factorium when someone leaves a live note. It removes the file as it stops. Give a run nobody should find, such as a test's, an `XDG_STATE_HOME` of its own. To serve a whole project, run `tide-xcode live <dir>` instead.
          #|
          #|The host runs only while a session needs it (ADR 0033). At the start the command builds what the host runs, which takes minutes the first time, and starts none: a registered endpoint with no session holds no app and no identifier of the iOS host's. The first New Session starts the host and is answered once it draws, so give it time (seconds; longer when sources changed); sessions after it find it running. Ten seconds after the last session is deleted or ends by `--idle`, the host ends and gives its identifier back, whatever `--idle` is, and the next New Session starts it again. A host that cannot start fails New Session with `session not created` and why: with every identifier of its pool held, the pool and the pids that hold them.
          #|
          #|A Mac runs one app an identifier, so each iOS host running at once takes one of `--pool` (ADR 0034): `host` for workers, `live` for what a person looks at. Neither pool takes the other's, so neither can refuse the other. The team's wildcard profile signs any identifier; memory alone bounds a pool, at 16 hosts at once. The macOS host takes none.
          #|
          #|New Session answers the app its sessions show, `moonlight:app` (ADR 0027), from which Moonlight files a live note: `project` is the `name` of the package's `tide-xcode.json` (else the prototype the host loaded), `root` the package's Git toplevel ("" outside a repository) and `origin` its `origin` remote, else `file://<root>`, else `file://<package>`.
          #|
          #|A session's id, which New Session answers, is 128 random bits: the one capability to drive that session, read its frames or subscribe to its events. A session bound to a target (`moonlight:target`) lists, opens and selects only the variants of that target's device, iPhone for `ios/iphone`, iPad for `ipados/ipad`; a Select of another device's variant is `invalid argument` (`target-mismatch`), and a session bound to none takes every variant the host draws. When `--package` is a project, Status, the registry and New Session serve only the platforms its manifest declares, an iPad and Mac project's iOS host `ipados` alone, and a target of another platform is refused `target-unavailable` (ADR 0061). When `--package` is a project (it holds `tide-xcode.json`), its variants are those `evidence` draws on that host, every locale and text size its design system requires, read once at the start; else those its prototype declares (ADR 0028). Each of a project's variants says its text size in the profile's `textCategory` (`large`, `accessibility3`), and carries beside the profile's fields its `id` as the captures name it (`iphone-6.3-light-es-accessibility3`). Hand a listed variant back in Select, its `textCategory` included; without one, Select takes the first variant the other fields fit. The iOS host's app on this Mac draws every text size as Large, and the state's limitations say so. A session opens, selects and resets a scenario after its steps, in a window drawn anew, as `tide-xcode host <dir> captures` draws it: its capture is the frame the captures manifest of the same runtime names, the one `inspect` asks the owner to approve. A flow that acts out steps starts from a scenario that has none. A flow folds or unfolds an iPhone Duo with tide-xcode's own `POST /session/<id>/tide-xcode/fold`, `{"variant": <a variant as listed>}`: another display of the session's device, in its locale, appearance and text size, the scene's run, view, scroll place and element handles kept, and the state answered; any other variant is `invalid argument`, and Select shows it. In the kept simulator the device is folded or unfolded through SpringBoard (ADR 0073). A session unused for `--idle` seconds ends, as Delete Session ends it. Frames are answered in memory and written nowhere. Each request is one JSON line on stderr, `{"method", "path", "status", "ms", "host_ms"}`, never a body.
        ),
        args=[
          @help.Arg::option(
            "port",
            help="The port on 127.0.0.1; 0 takes a free one.",
            value_name="PORT",
            default="0",
          ),
          @help.Arg::option(
            "tide-host",
            help="The `tide-host` program to start; by default the one this tide-xcode builds from the runtime it carries, in the user's cache (ADR 0019). Give one for runtime development (`swift build --package-path runtime` builds it).",
            value_name="PATH",
            env="TIDE_XCODE_TIDE_HOST",
          ),
          @help.Arg::option(
            "package",
            help="The Swift package of the prototype the host loads; the host's own default when not given.",
            value_name="DIR",
          ),
          @help.Arg::option(
            "product",
            help="The prototype's library product in that package.",
            value_name="NAME",
          ),
          @help.Arg::option(
            "idle",
            help="Seconds a session lives without a command; 0 keeps it, and the host with it, until it is deleted.",
            value_name="SECONDS",
            default="600",
          ),
          @help.Arg::option(
            "platform",
            help="The platform whose host serves the sessions, in its variants alone: the iOS host for `ios` and `ipados` (signed for development, run as an iOS app on this Mac), the macOS host for `macos`.",
            values=@design.Platform::all().map(p => {
              (@help.Table::code(p), @help.Table::help(p))
            }),
            default="macos",
          ),
          @help.Arg::option(
            "pool",
            help="Whose identifiers the iOS host's app takes.",
            values=@design.Pool::all().map(p => {
              (@help.Table::code(p), @help.Table::help(p))
            }),
            default="host",
          ),
          @help.Arg::option(
            "parent",
            help="Serve until the process that started this one, whose pid this is, ends, and not until stdin closes; 0 for stdin. The service starts its endpoints so (`tide-xcode service --help`).",
            value_name="PID",
            default="0",
          ),
        ],
      )
    Live =>
      @help.CommandHelp::new(
        "live",
        group=by_the_agent,
        stream=true,
        text=(
          #|Keeps a project's scenes live on every platform it declares, for Moonlight to show: one `tide-xcode webdriver` for each host its platforms need, iPhone and iPad sharing the iOS host. Each is registered, so a running `moonlight serve` shows it with no restart (`tide-xcode webdriver --help`).
          #|
          #|`live <dir>` puts the project on the live list, where it stays until `live <dir> --off`. The service (`tide-xcode service --help`) keeps every listed project's endpoints up. Where it is installed, this command hands the project to it, waits until each endpoint is up, which takes minutes when a host builds first, and answers `{"live": "<project>", "kept": true, "platforms": [{"platform", "status": "started" | "reused", "url", "pid"}]}`, `reused` for an endpoint that ran already. Asked again, a host that failed is tried at once, and the platforms are read from the manifest anew: run it after adding one. It refuses with `no_service` when the installed service has not run for half a minute.
          #|
          #|With no service it says so on stderr, `kept` is `false`, and this command serves the project itself: it reuses an endpoint registered for this project and host that answers and is of this tide-xcode's version; one of any other version is stopped (SIGTERM) and started again; every other is left alone, as is an iOS one started by hand without `--pool live`, beside which it starts its own. Once all are up it prints the same object on a line. When it reused every one, that is its answer and it exits 0. Otherwise it serves until its stdin closes, or SIGTERM or SIGINT, then ends the ones it started, never one it reused, and answers `{"stopped": ["<url>"]}`: run it in the background with its stdin held open (`tail -f /dev/null | tide-xcode live <dir>`). It also ends once none it started runs any more, as when the service, installed later, replaced them. Each endpoint's request log goes to stderr.
          #|
          #|Either way the iOS hosts take the `live` pool's identifiers, so no worker's host can refuse them (`tide-xcode webdriver --help`, `--pool`), and no host runs before its endpoint's first session. The iOS host is signed with `APPLE_DEV_*` from the environment, else with the host's own credentials, which it reads itself (`optokens env apple-dev-signing`): wrap the command in nothing.
          #|
          #|A host that does not start costs its own platforms: they are `{"platform", "status": "failed", "why"}` and the others are served. It refuses with `no_host` when one failed and none was started.
          #|
          #|`live` with no directory answers the list and changes nothing: `{"service": {"service", "file", "installed", "running", "pid", "version"}, "projects": [{"project", "unbind", "platforms": [{"platform", "status": "up" | "down", "url", "pid", "version", "why"}]}]}`. `why` is why an endpoint is down, or why one of the service's version has not replaced one that is up. A project whose directory is gone has `"status": "gone"` and no platforms: nothing is tried until the directory is back. One whose manifest does not read has `"status": "down"` and `why`.
          #|
          #|`live <dir> --off` takes the project off the list and stops its endpoints of the `live` pool, whoever started them; the directory may be gone. It answers `{"off": "<project>", "changed", "stopped": ["<url>"], "undo": ["<command>"]}`.
          #|
          #|A live note registers its app's source in Factorium. For a trial or a fixture project, which must stay out, pass `--unbind`. A run nobody should find, such as a test's, takes an `XDG_STATE_HOME` of its own: its registry, its list and its service are then its own too.
        ),
        args=[
          @help.Arg::positional(
            "dir",
            help="The project's directory; none answers the list.",
            required=false,
          ),
          @help.Arg::flag(
            "unbind",
            help="First run `moonlight unbind <the project's name>`, so no note on it registers it in Factorium; refuses with `unbind_failed`, serving nothing, when that fails. The list records the choice.",
          ),
          @help.Arg::flag(
            "off",
            help="Take the project off the list and stop its endpoints.",
          ),
        ],
      )
    Service =>
      @help.CommandHelp::new(
        "service",
        group=by_the_agent,
        text=(
          #|The service that keeps the projects on the live list up (`tide-xcode live --help`), a launchd agent of this user's.
          #|
          #|It is loaded at login and started again whenever it ends. It keeps one endpoint of its own version up for each host of each listed project, and takes the place of any other of the `live` pool, such as one `live` served by hand: the other is stopped once the new one serves. An endpoint that ends is started again after a second, then after twice as long each time it keeps failing, at most ten minutes; one that served a minute starts over. It costs only its own platforms.
          #|
          #|An upgrade needs no command. Within seconds of the installed `tide-xcode` being another version, the service becomes that version's in the same process, and each endpoint is replaced once its successor has built, listens and is registered, whether or not a session is open on it: the session ends with it.
          #|
          #|`install` needs no shell's environment later: the agent's PATH is `tide-xcode`'s own directory, Homebrew's and the system's, where it finds `optokens`, `swift` and `git`. Run it as the installed program (`tide-xcode`, not a path into a version's own directory), logged in to the desktop: the iOS host's app opens there. Installed twice, it changes nothing.
          #|
          #|Every verb but `run` answers `{"service": "<label>", "file": "<the agent's>", "installed", "running", "pid", "version"}`, `pid` and `version` while it runs; `show` adds `definition`, and `install` and `remove` add `changed` and `undo`. They refuse with `no_service` when launchd does not do what they ask.
          #|
          #|Its files are in `$XDG_STATE_HOME/tide-xcode/live/` (default `~/.local/state/…`): the list, `service.log`, and each endpoint's log, written anew at each start. Each state directory has a list, a service and an agent label of its own.
        ),
        args=[
          @help.Arg::positional(
            "verb",
            help="What to do.",
            values=@core.ServiceVerb::all().map(v => {
              (@help.Table::code(v), @help.Table::help(v))
            }),
          ),
        ],
      )
    Help =>
      @help.CommandHelp::new(
        "help",
        group=by_the_agent,
        text="Shows one topic of this manual, or all of it.",
        args=[
          @help.Arg::positional(
            "topic",
            help="The topic, or `all` for the whole manual; none answers the index.",
            required=false,
          ),
        ],
      )
  }
}

///|
/// The binary's manual, assembled from the help written on each type.
fn manual() -> @help.Help[Command] {
  let catalog = @design.catalog()
  let guided = id => @design.find(catalog, id).map(e => e.guidance()).unwrap()
  @help.Help::new(
    @core.binary,
    text=(
      #|Helps agents build SwiftUI apps from screen review through release: a project for iOS, iPadOS and macOS generated and upgraded without losing an edit, Apple's design guidance offline, a checked design system, the independent review of every UI change, and a prototype's sessions served to WebDriver clients.
      #|
      #|Every command answers one JSON object on stdout. A refusal is `{"error": "…", "faults": [{"code": "…", "message": "…", "fix": "…"}]}`, its exit code the first fault's; each code is one of:
      #|
      #|{table:refusal}
      #|
      #|A check that finds its change blocked (`tokens check`, `review check`) answers as usual and exits {const:blocked}.
      #|
      #|Run `tide-xcode doctor` first on a new host, and `tide-xcode <command> --help` before a command's first run.
      #|
      #|Outside a project's directory it keeps only these: the hosts it builds, in `~/Library/Caches/tide-xcode/runtime/` (`tide-xcode host --help` says which it removes), with their claims on the iOS host's app in `ios-host-owners/` beside it; `measure`'s copies of projects, in `~/Library/Caches/tide-xcode/measure/`; and the projects `live` keeps and their launchd agent (`tide-xcode live --help`). The simulators its captures draw in are simhangar's, leased and given back (`simhangar --help`). A command's scratch directories, as `review`'s, are `${XDG_CACHE_HOME:-~/.cache}/tide-xcode-scratch/tide-xcode-<name>.<pid>.<random>`, where this repository's tests make theirs too; a running host's is `$TMPDIR/tide-hosts-<uid>/<pid>`, and `measure`'s frames are `tide-measure-<uuid>` in the host's temporary directory. Each is removed as its maker ends, and one a killed run left, its `<pid>` running nothing, may be removed by hand; the next host removes the hosts' own. It makes nothing in `/tmp`: a `tide-xcode-<name>.…` there, as `tide-xcode-project.…` or `tide-xcode-hostbuild.…`, is what the tests of a tide-xcode before 0.1.60 left, and nothing reads it.
    ),
    commands=[
      Doctor,
      New,
      Inspect,
      Upgrade,
      Add,
      Version,
      Check,
      Clean,
      Measure,
      Host,
      Release,
      Guidance,
      Tokens,
      Evidence,
      Review,
      Reviewer,
      Starts,
      Reconsider,
      Webdriver,
      Live,
      Service,
      Help,
    ],
  )
  .topic(project_topic)
  .topic(modules_topic)
  .table("module", @project.Module::all())
  .constant("fixtures", @project.fixtures.map(f => "- `\{f}`").join("\n"))
  .constant(
    "requires",
    @project.Module::all()
    .filter(m => !m.requires().is_empty())
    .map(m => {
      "- `\{@help.Table::code(m)}` needs " +
      m.requires().map(r => "`\{@help.Table::code(r)}`").join(" and ")
    })
    .join("\n"),
  )
  .constant(
    "sources",
    @project.Module::all()
    .map(m => {
      "- `\{@help.Table::code(m)}`: " +
      m.sources().map(u => "<\{u}>").join(", ")
    })
    .join("\n"),
  )
  .topic(design_topic)
  .topic(taste_topic)
  .topic(layout_topic)
  .topic(captures_topic)
  .topic(rules_topic)
  .topic(rule_topic(Reading))
  .topic(rule_topic(Controls))
  .topic(rule_topic(Style))
  .topic(rule_topic(Content))
  .topic(scripts_topic)
  .constant("no_serif", @project.scripts_without_serif(on_mac=false))
  .constant("mac_serif", @project.scripts_without_serif(on_mac=true))
  .topic(concepts_topic)
  .topic(starts_topic)
  .topic(assumptions_topic)
  .table("start_kind", @project.StartKind::all())
  .topic(verdicts_topic)
  .table("action", @project.Action::all())
  .table("weight", [@project.Weight::Blocking, Pending, Advised])
  .constant(
    "locales",
    @project.supported_locales().map(l => "`\{l}`").join(", "),
  )
  .constant("skeleton", @project.skeleton)
  .constant(
    "build_products",
    @project.build_products.iter().map(p => "`\{p}/`").join(", "),
  )
  .table("refusal", @core.Refusal::all())
  .table("kind", @design.Kind::all())
  .table("method", @design.Method::all())
  .table("platform", @design.Platform::all())
  .table("basis", @design.Basis::all())
  .table("source", @design.sources)
  .constant("taste", @design.taste(catalog))
  .table("severity", @design.Severity::all())
  .table("token_rule", @tokens.Rule::all())
  .constant(
    "system_colors",
    @tokens.system_color_names().map(n => "`\{n}`").join(", "),
  )
  .constant("starter_typography", starter_typography())
  .constant(
    "control_sizes",
    @tokens.control_size_names().map(n => "`\{n}`").join(", "),
  )
  .table("rule_topic", @review.RuleTopic::all())
  .constant(
    "mac_title_bar_topic",
    @help.Table::code(@review.MacTitleBar.topic()),
  )
  .constant("past_edge_topic", @help.Table::code(@review.PastEdge.topic()))
  .constant("repeated_text_topic", @help.Table::code(@review.Repeated.topic()))
  .constant(
    "rule_names",
    @review.Rule::all()
    .map(r => "`\{@help.Table::code(r)}` (\{@help.Table::code(r.severity())})")
    .join(", "),
  )
  .table("reviewer", @review.Reviewer::all())
  .constant("entries", catalog.length())
  .constant("pages", @design.pages(catalog))
  .constant("reviewer", @core.reviewer_variable)
  .constant("engine_variable", @core.engine_variable)
  .constant("reviewer_log", @core.reviewer_log_variable)
  .table("engine", @core.Engine::all())
  .constant("reviewer_limit", @core.reviewer_limit)
  .constant("reviewer_quiet", @core.reviewer_quiet)
  .constant("reviewer_pool", @core.reviewer_pool)
  .constant("reviewer_budget", @review.reviewer_budget)
  .constant("reviewer_captures", @review.reviewer_captures)
  .constant("severity_rule", @review.severity_rule)
  .constant("drawing_of_numbers", guided("AD-228"))
  .constant("drawing_of_acts", guided("AD-229"))
  .constant("drawing_of_gaps", guided("AD-230"))
  .constant("drawing_opens_at", guided("AD-231"))
  .constant("elements_limits", @review.elements_limits)
  .constant("inspector_rule", @review.inspector_rule)
  .constant("edit_tint_rule", @review.edit_tint_rule)
  .constant("mac_detail_rule", @review.mac_detail_rule)
  .constant("title_bar_rule", @review.title_bar_rule)
  .constant("opening_name_sign", @review.opening_name_sign)
  .constant("script_scale", @review.script_scale)
  .constant("script_largest", @review.script_largest)
  .constant("blocked", @core.blocked_exit().get())
  .topic(screens_topic)
}

///|
/// Prints `answer` and exits with its code.
fn finish(answer : @core.Answer) -> Unit {
  @output.answer(ToJson::to_json(answer))
  exit(answer)
}

///|
/// Exits with `answer`'s code, once it is printed.
fn exit(answer : @core.Answer) -> Unit {
  let code = answer.exit_code().get()
  if code != 0 {
    @env.exit(code)
  }
}

///|
/// Answers `help`: the index with no topic, else the topic, `all` the whole
/// manual.
fn help(manual : @help.Help[Command], args : @argparse.Matches) -> Unit {
  let topic = value(args, "topic")
  let answer = try {
    if topic == "" {
      manual.index()
    } else {
      manual.topic_help(topic)
    }
  } catch {
    Faults(faults) => return finish(@core.Answer::usage(faults.join("; ")))
  }
  @output.markdown(answer)
}

///|
/// Entry point: parse argv into a `Request`, carry it to `handle`, print its
/// `Answer` with the exit code it derives.
async fn main {
  let argv = @env.args()[1:].to_owned()
  if argv == ["--version"] {
    @output.markdown("\{@core.binary} \{version}")
    return
  }
  // `host`'s arguments after its verb are the host's own: passed on as
  // given, never read here.
  if argv is ["host", dir, verb, _, ..] &&
    !argv.contains("--help") &&
    !argv.contains("-h") &&
    !dir.has_prefix("-") &&
    !verb.has_prefix("-") {
    return finish(
      @service.handle(
        Host(dir~, verb~, args=FixedArray::from_array(argv[3:].to_owned())),
        provider="\{@core.binary}/\{version}",
      ),
    )
  }
  let manual = manual()
  match manual.parse(argv, env=@env.get_env_vars()) {
    Answer(text) => @output.markdown(text)
    Refused(why) =>
      finish(@core.Answer::usage(why, command?=manual.command_named(argv)))
    Run(Help, args) => help(manual, args)
    Run(command, args) =>
      match request(command, args) {
        Ok(request) =>
          finish(
            @service.handle(
              request,
              emit=line => @stdio.stdout.text.write(line.stringify() + "\n"),
              provider="\{@core.binary}/\{version}",
            ),
          )
        Err(why) =>
          finish(@core.Answer::usage(why, command=name(manual, command)))
      }
  }
}

///|
/// `command`'s name, as the manual writes it: `new`.
fn name(manual : @help.Help[Command], command : Command) -> String {
  let path = manual.paths(served=c => c == command)[0].1
  path.split("/").filter(part => part != "").to_array()[0].to_owned()
}

///|
/// `Run(command, args)` as its `Request`, or a `usage` refusal's message.
fn request(
  command : Command,
  args : @argparse.Matches,
) -> Result[@core.Request, String] {
  let some = (name : String) => {
    let v = value(args, name)
    if v == "" {
      None
    } else {
      Some(v)
    }
  }
  let list = (name : String) => {
    FixedArray::from_array(
      value(args, name)
      .split(",")
      .map(s => s.trim().to_owned())
      .filter(s => s != "")
      .to_array(),
    )
  }
  let flag = (name : String) => args.flags.get(name).unwrap_or(false)
  match command {
    Doctor | Help => Ok(Doctor)
    Reviewer => Ok(Reviewer)
    Webdriver => webdriver(args)
    Live =>
      match some("dir") {
        Some(_) if flag("off") && flag("unbind") =>
          Err("`live` takes `--off` or `--unbind`, not both")
        Some(dir) if flag("off") => Ok(LiveOff(dir~))
        Some(dir) => Ok(Live(dir~, unbind=flag("unbind")))
        None if flag("off") || flag("unbind") =>
          Err("`live --off` and `live --unbind` take the project's directory")
        None => Ok(LiveList)
      }
    Service =>
      match @design.by_code(@core.ServiceVerb::all(), value(args, "verb")) {
        Some(verb) => Ok(Service(verb))
        None => Err("`service` takes install, remove, show or run")
      }
    New =>
      match (some("dir"), some("name"), some("bundle-id")) {
        (Some(dir), Some(name), Some(bundle_id)) =>
          Ok(
            New(dir~, options={
              name,
              bundle_id,
              summary: value(args, "summary"),
              platforms: list("platforms"),
              locales: list("locales"),
              editions: list("editions"),
            }),
          )
        _ =>
          Err(
            "`new` takes the directory, `--name <Name>` and `--bundle-id <id>`",
          )
      }
    Inspect =>
      match some("dir") {
        Some(dir) =>
          Ok(
            Inspect(
              dir~,
              verdicts=some("verdicts"),
              captures=args.values.get("captures").unwrap_or([]),
              approved=args.values.get("approved").unwrap_or([]),
            ),
          )
        None => Err("`inspect` takes the project's directory")
      }
    Check =>
      match some("dir") {
        Some(dir) =>
          Ok(Check(dir~, no_build=args.flags.get("no-build").unwrap_or(false)))
        None => Err("`check` takes the project's directory")
      }
    Starts =>
      match some("dir") {
        Some(dir) => Ok(Starts(dir~))
        None => Err("`starts` takes the directory whose design plan it reads")
      }
    Reconsider =>
      match some("dir") {
        Some(dir) => Ok(Reconsider(dir~))
        None =>
          Err("`reconsider` takes the directory whose design plan it reads")
      }
    Clean =>
      match some("dir") {
        Some(dir) => Ok(Clean(dir~))
        None => Err("`clean` takes the project's directory")
      }
    Evidence =>
      match some("dir") {
        None => Err("`evidence` takes the project's directory")
        Some(dir) => {
          let platforms = []
          for name in args.values.get("platform").unwrap_or([]) {
            match @design.Platform::parse(name) {
              Some(p) => platforms.push(p)
              None =>
                return Err(
                  "`evidence --platform` takes iOS, iPadOS or macOS, not `\{name}`",
                )
            }
          }
          let platforms = FixedArray::from_array(platforms)
          let named = (option : String) => {
            FixedArray::from_array(args.values.get(option).unwrap_or([]))
          }
          let scenarios = named("scenario")
          let variants = named("variant")
          if scenarios.length() == 0 && variants.length() == 0 {
            Ok(Evidence(dir~, platforms~))
          } else {
            Ok(Draft(dir~, platforms~, scenarios~, variants~))
          }
        }
      }
    Measure => {
      let samples = @string.parse_int(value(args, "samples")) catch { _ => 0 }
      match some("dir") {
        None => Err("`measure` takes the project's directory")
        Some(_) if samples <= 0 =>
          Err("`measure --samples` takes a positive number")
        Some(dir) => Ok(Measure(dir~, samples~))
      }
    }
    Host =>
      match (some("dir"), some("verb")) {
        (Some(dir), Some(verb)) => Ok(Host(dir~, verb~, args=[]))
        _ => Err("`host` takes the project's directory and the host's verb")
      }
    Release =>
      match (some("verb"), some("dir")) {
        (Some(verb), Some(dir)) =>
          match
            @core.ReleaseVerb::all()
            .iter()
            .find_first(v => @help.Table::code(v) == verb) {
            Some(verb) => Ok(Release(verb~, dir~))
            None =>
              Err("`release` takes readiness, rehearse, submit or publish")
          }
        _ => Err("`release` takes its verb and the project's directory")
      }
    Version =>
      match (some("dir"), some("bump"), some("to")) {
        (None, _, _) => Err("`version` takes the project's directory")
        (Some(_), Some(_), Some(_)) =>
          Err("`version` takes `--bump` or `--to`, not both")
        (Some(_), _, _) if args.flags.get("replay").unwrap_or(false) &&
          args.flags.get("dry-run").unwrap_or(false) =>
          Err(
            "`--replay` replays what a version writes, and `--dry-run` writes nothing: give one",
          )
        (Some(dir), bump, to) =>
          Ok(
            Version(
              dir~,
              bump=bump.bind(b => {
                @project.Bump::all()
                .iter()
                .find_first(x => @help.Table::code(x) == b)
              }),
              to~,
              dry_run=args.flags.get("dry-run").unwrap_or(false),
              replay=args.flags.get("replay").unwrap_or(false),
            ),
          )
      }
    Add =>
      match (some("dir"), some("module").bind(@project.Module::parse)) {
        (Some(dir), Some(capability)) => Ok(Add(dir~, capability~))
        _ => Err("`add` takes the project's directory, then a module")
      }
    Upgrade =>
      match some("dir") {
        None => Err("`upgrade` takes the project's directory")
        Some(dir) if flag("rollback") =>
          if flag("dry-run") ||
            flag("replay") ||
            args.values.get("resolved") is Some(_) {
            Err(
              "`upgrade --rollback` takes no `--dry-run`, `--replay` or `--resolved`",
            )
          } else {
            Ok(Upgrade(dir~, verb=Rollback))
          }
        Some(_) if flag("replay") && flag("dry-run") =>
          Err(
            "`--replay` replays what an upgrade writes, and `--dry-run` writes nothing: give one",
          )
        Some(dir) =>
          Ok(
            Upgrade(
              dir~,
              verb=Apply(
                dry_run=flag("dry-run"),
                resolved=FixedArray::from_array(
                  args.values.get("resolved").unwrap_or([]),
                ),
                replay=flag("replay"),
              ),
            ),
          )
      }
    Guidance =>
      Ok(
        Guidance(
          platform=some("platform").bind(c => {
            @design.by_code(@design.Platform::all(), c)
          }),
          kind=some("kind").bind(c => @design.by_code(@design.Kind::all(), c)),
          how=some("method").bind(c => @design.by_code(@design.Method::all(), c)),
          group=some("group"),
          topic=some("topic"),
          ids=FixedArray::from_array(args.values.get("id").unwrap_or([])),
        ),
      )
    Tokens =>
      match (value(args, "verb"), some("system")) {
        ("check", Some(system)) => Ok(Tokens(verb=Check, system~))
        ("swift", Some(system)) => Ok(Tokens(verb=Swift, system~))
        _ =>
          Err("`tokens` takes `check` or `swift`, then the design system file")
      }
    Review => {
      let change = () => {
        match (some("evidence"), some("system"), some("revision")) {
          (Some(evidence), Some(system), Some(revision)) => {
            let c : @core.Change = {
              evidence,
              base: some("base"),
              system,
              revision,
              critiques: some("critiques"),
            }
            Ok(c)
          }
          _ =>
            Err(
              "`review \{value(args, "verb")}` takes `--evidence <FILE>`, `--system <FILE>` and `--revision <REVISION>`",
            )
        }
      }
      match value(args, "verb") {
        "request" => change().map(c => @core.Request::Review(Ask(c)))
        "run" =>
          match some("request") {
            Some(request) => Ok(Review(Run(request~, last=some("last"))))
            None => Err("`review run` takes `--request <FILE>`, `-` for stdin")
          }
        _ =>
          change().map(c => {
            @core.Request::Review(
              Check(c, record=some("record"), explanations=some("explanations")),
            )
          })
      }
    }
  }
}

///|
/// `webdriver`'s request from its arguments, or why they do not make one.
fn webdriver(args : @argparse.Matches) -> Result[@core.Request, String] {
  let number = (name : String) => {
    let text = value(args, name)
    let n = @string.parse_int(text) catch { _ => -1 }
    if n < 0 || (n > 65535 && name == "port") {
      Err("--\{name} takes a number, not `\{text}`")
    } else {
      Ok(n)
    }
  }
  let given = (name : String) => {
    match value(args, name) {
      "" => None
      v => Some(v)
    }
  }
  let port = number("port")
  let idle = number("idle")
  let parent = number("parent")
  match (port, idle, parent) {
    (Ok(port), Ok(idle), Ok(parent)) =>
      Ok(
        Webdriver(
          port~,
          tide_host=value(args, "tide-host"),
          package_dir=given("package"),
          product=given("product"),
          idle~,
          platform=@design.by_code(
            @design.Platform::all(),
            value(args, "platform"),
          ).unwrap_or(MacOS),
          pool=@design.by_code(@design.Pool::all(), value(args, "pool")).unwrap_or(
            Host,
          ),
          parent~,
        ),
      )
    (Err(why), _, _) | (_, Err(why), _) | (_, _, Err(why)) => Err(why)
  }
}

///|
/// The one value an argument was given; empty when it was given none.
fn value(args : @argparse.Matches, name : String) -> String {
  match args.values.get(name) {
    Some([value, ..]) => value
    _ => ""
  }
}

///|
/// The typography tokens a new project's design system declares, by name, as
/// the manual lists them: read from the starter's own file.
fn starter_typography() -> String {
  let system = @json.parse(@project.template_text(@project.design_system_path)) catch {
    _ => panic()
  }
  guard system is { "typography": Object(types), .. } else { panic() }
  types.keys().map(n => "`\{n}`").collect().join(", ")
}
