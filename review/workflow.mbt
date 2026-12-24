///|
/// The `wide` Mac's Hide Inspector with no item open: the reviewer is told
/// it, and `help layout` gives it.
pub let inspector_rule : String =
  #|A Mac window whose item opens in an inspector (the `wide` layout) keeps the inspector's button, Hide Inspector in the app's language, in its toolbar whether or not an item is open, disabled while no item is open: its name is the one command it gives, as the Mac's own apps draw an inspector's toggle that cannot act, and the window's toolbar stays the same in every state. Raise nothing about its name or its disabled state when no item is open.

///|
/// The `wide` inspector's Edit in the label's colour, the iPhone's pushed
/// Edit in the accent: the reviewer is told it, and `help layout` gives it.
pub let edit_tint_rule : String =
  #|An item opened in a `wide` layout's inspector (an iPad's, the unfolded iPhone Duo's) draws its bar's Edit, the trash and Close in the label's colour, while the iPhone's pushed detail of the same item keeps Edit in the accent: on the inspector's grey glass pill, which iPadOS draws behind the bar's trailing buttons, no accent reads 4.5:1 in dark, so Edit there takes the label's colour as the trash and Close do. Raise nothing about Edit's colour differing between the iPhone's pushed detail and the inspector (AD-004); tinting Edit the accent in the inspector is what `contrast` fails.

///|
/// A conversation's tinted bubble, the voice of the person holding the
/// device: the reviewer is told it; `help screens` tells the author, in
/// the author's words, that the reviewer is told it.
pub let conversation_tint_rule : String =
  #|In an app whose plan's `## Reference` follows a conversation, the voice of the person holding the device (or the one asking) may fill its trailing bubbles with the tint, `accent.fill` under white words, as `tide-xcode help screens` prescribes after X's and Superlist's messages, blue trailing and grey leading: the fill says whose turn it is, the side the voice keeps, not that the bubble can be pressed, and the other voice's leading bubbles are grey. A tinted bubble is the voice's side, not a second meaning of the accent: raise nothing about the accent filling those bubbles while it also tints the controls (AD-159). Judge the bubble's words against its fill as any other text (`contrast`).

///|
/// A conversation's reply docked at a Mac window's foot: the reviewer is
/// told it is the thread's next turn, not a control at the window's edge;
/// `help screens` tells the author, in the author's words.
pub let conversation_dock_rule : String =
  #|In an app whose plan's `## Reference` follows a conversation, a Mac window's thread keeps the next turn's field and its Send docked at the window's foot, under the latest turn, as `tide-xcode help screens` prescribes and Messages draws its own: the field is where the next turn is written, the thread's end, not a control set in a bar at the window's edge. Raise nothing about that reply field and its Send standing at the window's bottom edge (AD-019, AD-184). Any other control or key fact at a Mac window's bottom edge is still AD-019's and AD-184's: a button beside the reply that is not its Send, a bar of commands, a status line that holds more than a small fact about the window.

///|
/// The starter's Mac detail, a grouped form with its commands under the last
/// box: the reviewer is told it is a Mac layout, as the starter's plan gives
/// it, not an iPhone habit.
pub let mac_detail_rule : String =
  #|A Mac window's opened item drawn as the starter draws it is a Mac layout, as System Settings draws its own panes: its parts (a status, a note, any field the app adds) each in a box of a grouped form, at most a readable width and centred in the pane, and its commands (Delete at one end, Edit and Mark as Done or Not Done at the other) as push buttons under the last box, not in a box of their own, each also in the menu bar's Item menu with its shortcut, while the window's toolbar holds what the window as a whole offers (Add, Hide Sidebar). Raise nothing about those commands being buttons under the box rather than in the toolbar, about their bordered push-button look side by side, nor about the accent on Edit and Mark as Done or Not Done both, with Delete in the label's colour, as the starter tints every command but a delete (AD-159), nor about the parts being boxes or cards, as iPhone habits on the Mac (AD-166, AD-224, AD-004). Judge the rest of the pane as any other: the boxes' spacing and margins, the text, the buttons' words and contrast.

///|
/// A Mac window's own ground under its cleared title bar: the reviewer is
/// told it, and `help layout` gives it, with the code that draws it.
pub let title_bar_rule : String =
  #|A Mac window whose own ground runs under its cleared title bar, so that the band is the ground's own colour, is the layout `tide-xcode help layout` gives a ground of the app's own, and no custom background behind a toolbar (AD-171): the content shows through the bar, where the system's would draw a paler block over it. Raise nothing about that band being in the app's colour rather than the system's, nor about its reading as part of the content below; and no `fix` gives the bar back to the system or starts the ground below it. A bar of another colour than the ground beneath it still is a custom background (AD-171); judge the title and the bar's items (their words and contrast) as anywhere.

///|
/// iPhone Duo's column for the system's bars, empty on a top-level screen:
/// the reviewer is told it, as `help layout` tells the author.
pub let duo_column_rule : String =
  #|iPhone Duo keeps a column for the system's bars where they stand on the side: on its outer display, 466 × 678 points, and on its inner one in landscape, the system keeps about 84 points at the display's trailing edge, the right one in either writing direction, clear of the app's content even when the app's bars stand across. On a screen with no Back and no bar item there (a top-level screen) that column is empty, and the content stops 84 points short of the edge. The column is the system's, which the app can neither take nor move: raise nothing about the empty strip, nor about the content's being off-centre for it (AD-211, AD-212).

///|
/// A folded iPhone Duo's pushed screen, Back alone in the side column and
/// the bar's items across the top: the reviewer is told it is the system's
/// layout, as `help layout` tells the author to keep it.
pub let duo_pushed_rule : String =
  #|On iPhone Duo's outer display, folded, a pushed screen draws its Back alone in the system's column down the side, below the top, while the navigation bar's items (an opened item's trash or Edit in `.primaryAction`) stay in a bar across the top of the content: that is the system's layout, the one Apple asks an app to keep, and an app could move those items beside the Back only with a bar drawn by hand or a forced placement (AD-211). Raise nothing about Back and the bar's items standing in two places, nor about Back not being first or topmost on the screen; judge the items themselves (their words, size and contrast) as anywhere.

///|
/// The sign that a named part of a drawing opens: one sentence, `help
/// screens`' for the author and `opening_name_rule`'s for the reviewer.
pub let opening_name_sign : String =
  #|The sign is a small chevron right after the part's name, in the name's colour, on every display, the Mac too, whether or not the inspector is open: the words stay a caption beside what they name, where a chevron at the window's edge makes rows of them.

///|
/// The chevron after the name of a drawing's part: the reviewer is told it
/// is the sign `help screens` has the author draw, and that a list row's
/// chevron on the Mac is still an iPhone habit.
pub let opening_name_rule : String =
  $|Where the parts of a drawing open (marks on sand, names beside a mill, motifs on a house), `tide-xcode help screens` has the author say so at rest. \{opening_name_sign} It says that the part opens, in an inspector, a sheet or a push alike, and a hover state adds to it, never stands in for it. Raise nothing about those chevrons being there, on the Mac or anywhere: not as an iPhone habit (AD-166), not as an arrow after a button's words (AD-150), not as one mark repeated after every name; and no `fix` drops them. Judge the names themselves (their size, contrast and place) as any other text. A chevron at the trailing edge of a plain list's or a form's row on the Mac is not this sign: it is the iPhone's, and still AD-166's.

///|
/// The states of a first screen that is a drawing: the reviewer is told that
/// AD-194 leads over AD-164 there, so no fix enlarges one state alone.
pub let drawing_states_rule : String =
  #|Where the first screen is a drawing (a place, a thing, a tool's figure), its empty, loading and failed states keep the size and place the drawing has loaded, in the same window at the same text size: AD-194 leads there, over AD-164, its question of `rubric` and what is said above of room left blank. Before you write of the picture's size or of bare room in such a state, look at the loaded capture of the same variant. Where the picture is as large there and in the same place, the room the loaded screen gives its words or rows is kept for them until they come: bare, it is no fault of either entry, however much of the window it is, as under the band a drawing becomes at an accessibility text size. No `fix` makes the picture larger, or moves it, in one of these states alone, or in all of them but the loaded one: it would jump as loading ends, which AD-194 makes a fault. Where the bare room is still worth a remark, its `fix` holds in every state, and says so: a larger picture in the loaded screen too, or the ground of the scene carried down to the window's foot. A picture smaller than the loaded one or in another place, as a small picture in the middle of a blank window where the loaded one is large, is still AD-194's: raise it, its `fix` the size and place it has loaded. With no loaded capture of that variant in scope, raise only a small picture in the middle of a blank window.

///|
/// The kind of the review request `review request` answers.
pub let request_kind : String = "tide-xcode.review-request"

///|
/// The kind of the verdict a reviewer answers.
pub let verdict_kind : String = "tide-xcode.verdict"

///|
/// The kind of the record `review run` answers.
pub let record_kind : String = "tide-xcode.review"

///|
/// The kind of a file of explanations.
pub let explanations_kind : String = "tide-xcode.explanations"

///|
/// The FNV-1a hash of nothing, 64 bits.
let fnv_start : UInt64 = 0xcbf29ce484222325UL

///|
/// The FNV-1a hash `h` with `value` hashed after what it holds.
fn fnv(h : UInt64, value : Int32) -> UInt64 {
  (h ^ value.to_uint64()) * 0x100000001b3UL
}

///|
/// A digest of `text`: FNV-1a over its code points, 64 bits, in hex. It
/// tells content that changed, not who changed it: it is no signature.
pub fn digest(text : String) -> String {
  let mut h = fnv_start
  for c in text {
    h = fnv(h, c.to_int())
  }
  let digits = "0123456789abcdef"
  let buf = StringBuilder()
  buf.write_string("fnv1a64:")
  for i = 15; i >= 0; i = i - 1 {
    let nibble = ((h >> (i * 4)) & 0xfUL).to_int()
    buf.write_char(digits[nibble].to_int().unsafe_to_char())
  }
  buf.to_string()
}

///|
/// Which captures the review covers: those added or changed since the base
/// evidence, every capture when there is none; and those the base had and
/// this revision has not.
#derive(Eq, Debug)
pub struct Scope {
  added : FixedArray[String]
  changed : FixedArray[String]
  removed : FixedArray[String]
}

///|
/// The ids of the captures in scope, added then changed.
pub fn Scope::ids(self : Scope) -> Array[String] {
  [..self.added, ..self.changed]
}

///|
/// The scope of `current` against `base`: a capture is in it when the base
/// lacks its id or holds another digest for it.
pub fn scope(current : Evidence, base : Evidence?) -> Scope {
  let added = []
  let changed = []
  let removed = []
  let base = match base {
    Some(base) => base.captures
    None => []
  }
  for c in current.captures {
    match base.iter().find_first(b => b.id() == c.id()) {
      None => added.push(c.id())
      Some(b) => if b.digest != c.digest { changed.push(c.id()) }
    }
  }
  for b in base {
    if !current.captures.iter().any(c => c.id() == b.id()) {
      removed.push(b.id())
    }
  }
  {
    added: FixedArray::from_array(added),
    changed: FixedArray::from_array(changed),
    removed: FixedArray::from_array(removed),
  }
}

///|
/// What makes a reviewer's finding a `warning` or a `review`: the reviewer
/// is told it, and `help design` gives it.
pub let severity_rule : String =
  $|It is a `warning` when both hold: the `guidance` of an entry it cites itself names what must be, or must not be, there (a limit, a place, a part, a state); and the capture breaks that by what is read off it, a frame, a measured color or size, a cut word, a missing label, with nothing left to weigh; that its harm is small makes it no `review`. It is a `review` when someone has to weigh it: how clear, faint, crowded, alike, prominent or memorable a thing is, or what a person may think, miss or mistake. The app's signature is a `warning` as the paragraph on `plan` says. So is a text, or any part of one (its last word on a drawing), whose color you measure on the ground right there under what AD-075 asks, 4.5:1, or 3:1 at 18 pt and above or bold, whatever question of `rubric` it answers no to besides, as `contrast` would make it an error: cite AD-075 first, and give both colors and the ratio in `evidence`. Left out: disabled text, and small text short of it by \{smoothed * 100.0}% or less, as smoothed edges measure fainter. Any other no to a question of `rubric`, and the look of what the platform draws and the author does not set (a Mac sidebar's grey section header) are `review` always. In doubt, it is a `review`.

///|
/// What a capture's `elements` leave out of what VoiceOver reads, and what
/// a host's `progress` covers: the reviewer is told it, and `help captures`
/// gives it.
pub let elements_limits : String =
  #|On either host an element the app gives a value and no role reads as a `progress` too, but one it gives `.accessibilityAdjustableAction`, which is a `slider`, a chart, which is a `chart`, and on iOS and iPadOS the element a selectable `Text` (`.textSelection(.enabled)`) adds, its words as its value, which is read as that `text` alone. On the Mac a `slider` the app gives no `.accessibilityValue` has no `value`, though VoiceOver reads its number. Drawn and in no element: on the Mac a `DisclosureGroup`'s triangle with its label, a `ColorPicker`'s well and an AppKit level indicator; on either host an element the app makes with a label and neither a role nor a value, and on iOS and iPadOS a spinner or bar of UIKit's own: not in `elements`, it is no sign that VoiceOver misses it.

///|
/// What the reviewer is told, before the request's data.
pub let instructions : String = {
  let before =
    $|You are an independent reviewer of a SwiftUI change, started fresh for this request alone: judge only what it holds. Examine every capture in `scope` (its `image`, when given, its `elements` and the findings the tool already made on it) against the `guidance` entries and the platform's conventions. A capture that names a `detail` file holds the rest of it there, its variant and `elements` among it, with the findings on it: Read it, and `findings` then counts them by rule; otherwise they are in the capture and in `findings`. A request with `part`, `{"number", "of"}`, is one of that many, each a reviewer's: its `scope` is its share of the change's captures and all else is whole, so examine and answer for its `scope` alone, and answer what the paragraphs on `plan` ask of the app only in part 1. A capture is one screen of its content: one with `beyond`, `{"above", "below"}` and, where a sideways scroll runs past the screen's edge, `"left"` and `"right"`, leaves out that many points of it, scrolled away, in no image and no element. Judge what it shows, never the rest as seen or as missing. That a screen goes on past its capture, or that you could not judge the rest, is no finding by itself, and neither is a wish for another capture: `evidence` already names each such screen to the author, so say nothing of it. What a capture does show is judged in full, and so is what its first view leaves a person to scroll for: a fact they came for, wholly below it with nothing to hint at it, is a fault of the screen. So is a place on a drawing its words speak of (the one burning, the next, the chosen one) that this first view does not show: cite AD-231 first, whatever general entry it also breaks. `states` names every screen and state the whole evidence holds: one no capture of `scope` is of is another reviewer's, or unchanged since the review before, and what a state shows on the displays, text sizes and languages `scope` lacks may be another reviewer's too. So never write that no capture shows a state, a platform or any other thing, nor that only the captures you see show it. One with `mapless` shows a blank or a bare grid where the app draws a live map, as the map's tiles did not reach the capture: the app has no fault there, so judge all but the map. `unjudged` counts what each rule could not judge: no finding there is no pass, so look at those in the image. The `elements` are what the host reads of the accessibility tree, not all that VoiceOver reads: \{elements_limits} So judge what VoiceOver reads from the `label` and `value` an element holds, never from an element's absence; a `progress` with a `value` and no `label` is an element the app gave a value, which VoiceOver reads as its words, not as a progress bar.
    $|
    $|Answer one JSON object and nothing else: {"kind": "tide-xcode.verdict", "version": 1, "request": "<this request's digest>", "examined": ["<every capture id of scope>"], "findings": [{"severity": "warning" | "review", "guidance": ["AD-…"], "capture": "<a capture id of scope>", "element": "<element id>" | null, "finding": "<what is wrong>", "fix": "<what to change>", "evidence": "<what in the capture shows it>", "on_plan": true | false, "plan_lines": ["<words of a line of plan>"]}]}. `on_plan` is true when the finding weighs the capture against `plan` (its signature, Layout, Concepts, core tasks or Reference) or is about what the plan says or lacks, so that correcting the plan could settle it with the picture as it is; it is false when the picture shows the fault whatever the plan says. `plan_lines` quotes, for a finding `on_plan`, each line of `plan` it rests on: some words of that line alone, copied exactly as `plan` has them, enough to tell it from every other line. It is `[]` when the finding rests on what the plan lacks, or on the plan as a whole, and when `on_plan` is false.
    $|
    $|A `warning` is a departure the author must correct or explain; a `review` is a judgment for the owner to weigh. Which one a finding is follows from this test, never from how much the fault matters.
  let after =
    #|Raise no `error`: errors are decided by the tool's rules. Cite at least one `guidance` id per finding, and only captures of `scope`. Before you cite a general entry (AD-145, AD-147), look through `guidance` for one that names this very fault: cite that one first, as its words, not the general one's, decide the severity. Report nothing you cannot point to in the evidence. A `fix` names no remedy another entry you are given makes a fault: AD-074 holds that words a person reads grow with the text size, so capping a text's Dynamic Type (`.dynamicTypeSize(...)`, a fixed font size) is never a fix for text a person reads, and the next reviewer would raise it as a `warning`. A fix for labels that crowd, collide or cover a mark at a large text size moves them apart or grows the layout with the text (a radius or a frame that grows with it, a stack in place of positions).
    #|
    #|The review has two tiers. The gate is craft: the rules' errors and warnings and yours. The bar is excellence, what the top apps of the platform do: the rules' findings of severity `review` (`record_list`, `form_detail`, `leading_marks`, `type_styles`) measure it, and the rubric's questions ask it. A rule's finding on the bar stands as measured: raise it again as none of yours. The plan's `## Preferences` records what designers split on: how dense the screens are, light or dark first, decorative or utilitarian, one primary action or many features. Raise nothing on any of these, whichever the plan chose or whether it says, as neither choice is a fault.
    #|
    #|Answer each question of `rubric` for each capture of scope on a platform it names: a yes needs nothing, a no is a `review` finding citing that entry. `critiques` holds what the owner said of the screens most like each capture: weigh them as the owner's taste. `recurring` holds reasons the owner gave more than once. Taste is not scored here: `review run` compares changed captures with their approved ones apart.
    #|
    #|`plan` is the text of the app's design plan, null when it has none. A plan names the app's signature: the one element that shows the app's subject rather than names it, and the screens that hold it; or it says there is none and why, a valid answer for an app that is better plain. Compare the captures with it, once for the app, and let that stand for the AD-148 question of `rubric`. Raise one `warning`, AD-148 first in its `guidance` and its `element` null, on the first capture of scope of the main screen that holds content, when the plan has neither a signature nor a reason for none, or when the signature it names is not drawn on a screen it says holds it. What an app of any subject could show as it is (a check, a stock symbol, the accent color, a feeling, the words alone) is no signature, whatever the plan calls it. Raise nothing about it when the signature is drawn, when the plan gives its reason for none, or when no capture of scope is of a screen and state that should hold it. The plan is here for this comparison and those below alone: a departure from any other part of it is no finding.
    #|
    #|The plan's Layout also says what the first screen shows once it has content, and which of the starter's habits the app keeps, each with its reason in the app's own words: the check on every row, the line through a done item's name, and the split view's empty pane beside the list. When the first capture of scope of the main screen that holds content is the starter's list, rows of a name with a check, a small strip or line under each name or not, and the plan gives no reason for the check, or for a line through a done name or an empty pane the captures draw, raise one `warning` on that capture, as for the signature: AD-148 first in its `guidance` and its `element` null, naming each habit kept without a reason. When the signature's `warning` is raised too, name both in that one. A reason is the app's own when it speaks of the subject the plan's brief names: "a set is swum or not" is one for an app of swim sets, and a to-do's reason is one only for a to-do list. "As the starter's" is none, nor is a to-do's or an item's reason left in the plan of an app of another subject. Read the first screen from its capture: the shape of the item it opens is not the first screen's, and a signature drawn small in its rows does not make it another shape. Raise nothing about it when the first screen is of another shape, or when the plan gives a reason for each habit it keeps. A reason in the plan is not on the screen, though: when every row of that first screen leads with a control (a check, a ring, a toggle: the `toggle` elements by the rows' leading edge, whose `label` says what a press does) and no visible text on the screen says what it marks (a section's header, a word by the control, a column's title), raise that `warning` all the same, naming "a leading control in every row whose meaning no label says" and what its `label` says it means. A to-do's check needs no label: done is what a check says, so raise nothing about it for a to-do list's check, nor when the rows lead with no control.
    #|
    #|Which side of an iPad's or a Mac's window gets the room is the plan's too: a split view's sidebar is for rows of words, as a to-do's; a drawing, a grid or a chart takes the wide place, and the item it opens goes in an inspector, a sheet or a push, or opens in the drawing itself, which then takes the window, as the winning concept's `Opens:` says. When the first capture of scope of the main screen that holds content, on a regular-width iPad or the Mac, draws the plan's signature, or a grid, a chart or a drawing, in the split view's sidebar beside a pane that shows nothing opened (its "No … Selected", or nothing), raise one `warning` on that capture, as for a kept habit: AD-148 first in its `guidance`, AD-164 after it, and its `element` null, naming what the sidebar draws and the pane left empty, and saying the content takes the wide place. A signature drawn small in the sidebar's rows is drawn there too. A reason the plan gives for the pane (why nothing is opened first) is about the pane, not about which side gets the room: a reason that speaks only of the empty pane does not answer it. When the habit's or the signature's `warning` is raised on that capture too, name all in that one. Raise nothing about it when the sidebar holds rows of words with at most a symbol each, when the content fills the window, or when an item is opened beside it.
    #|
    #|How large the content is drawn there is weighed too. When a capture of scope of the main screen that holds content, on a regular-width iPad or the Mac, draws the plan's signature, a grid or a drawing across the wide place with its cells no larger than the iPhone's captures of that screen draw them (with none in scope, about a phone's: a hundred points or so), and leaves more than half the window under it blank, raise one `review` on that capture, AD-164 in its `guidance` and its `element` null, naming the cells' size and the share left blank, and saying a wide grid grows its cells first and its count second. Raise nothing about it when the plan says what the room holds or that it stays blank on purpose, or when the content goes on past the capture (`beyond`).
    #|
    #|A tool of one value's wide window is weighed too. Its wide layout in `tide-xcode help screens` is not the phone's column scaled up: the figure (the subject's drawing) and the value with its control stand side by side, and the other things the tool keeps (other batches, presets, past readings) are a column or shelf at a readable size, rows or cards at body type, never a strip of small glyphs. When the plan's `## Reference` follows a tool of one value and the first capture of scope of the main screen that holds content, on a regular-width iPad or the Mac, draws its content spanning under about two thirds of the window's width (its leftmost ink to its rightmost), or leaves the window's lower half bare, raise one `review` on that capture, AD-164 first in its `guidance`, AD-145 after it, and its `element` null, naming the share of the width the content spans and how much of the lower half is bare, and saying the figure and the value stand side by side and the rest becomes a column or shelf at readable size. Raise nothing about it when the plan's `## Reference` says, a `Departs:` line naming the iPad's or the Mac's window, why one column is its subject's form and the reason holds for the subject, or when the content goes on past the capture (`beyond`).
    #|
    #|What the pane holds before a row is chosen is weighed too. When, in a capture of scope of the main screen that holds content on a regular-width iPad, an unfolded iPhone Duo or the Mac, the pane beside a split view's sidebar, with no item opened, draws the sidebar's items again (their names as rows, tiles or bars, grouped or not), or one figure blown up to fill it (a count, a time, a share) with a line or two under it, raise one `warning` on that capture, AD-164 in its `guidance` and its `element` null, naming what the pane repeats or the figure and the share of the window left blank, and saying the pane opens the first item, or shows what the sidebar cannot (a summary that adds to it, a map, what is due) sized to the pane. A figure that is a row's own belongs in its row. Raise nothing about it when the pane opens an item, says nothing is selected in the system's few words (its "No … Selected"), or draws what no row shows, at the pane's size.
    #|
    #|The plan's `## Concepts` holds 3 to 5 concepts of the app, which differ in kind, each naming its real-world analogy, what the first screen is built around, the subject's own visual, the colour that carries a meaning, the type, the signature interaction of its core act, its core tasks and a shipped app it follows; then the record of a judge that wrote none of them, each pair in both orders, which won and why each other lost. `check` already refuses a concept missing a field and a pair the record leaves out: raise nothing on those. Raise one `review` on the first capture of scope of the main screen that holds content, AD-152 first in its `guidance` and its `element` null, when the plan has no Concepts, holds fewer than three, holds concepts that share one first screen and differ in colour or words alone, or does not say why each concept but the winner lost; name which. When the first screen, read off that capture, is not the one the winner says it is built around, raise that `review` all the same, naming the winner's first screen and the one drawn. Raise nothing else from the Concepts: which concept won is the plan's to argue, not yours.
    #|
    #|The plan's `## Core tasks` names the app's signature interaction, a line `- Signature interaction: <what it does>, from `<before>`: `<scenario>``: the scenario that performs it, in its last backticks, and the scenario its state starts from, in `from `…``. A scenario ends on one state, so read the two together: the `from` scenario's captures in scope show the state before the interaction and the performing scenario's the state after it, as the plan describes them (a ring of 71 beads, then 72; a knot opened, then its first tuck). Raise one `review` on the performing scenario's first capture of scope, AD-152 first in its `guidance` and its `element` null, when they do not, naming the interaction the plan describes and what the captures show instead: one state in both, every step at once, or the starter's flow. When the line names no `from` scenario and the performing scenario's captures show one state alone, raise that `review` all the same, saying the plan names no scenario for the before, in `from `<scenario>``. Never raise it for the performing scenario showing only the after when the `from` scenario's captures show the before. When the performing scenario's captures differ from the `from` scenario's only by a stock control's selection (a segmented picker's segment, a text button's word) and what it shows, with nothing of the subject's own drawn for the act, raise one `review` there too, AD-148 first in its `guidance` and its `element` null, naming the control: any app could show it, and it is no signature interaction. Raise nothing about it when no capture of that scenario is in scope, nor about a haptic or a motion no picture can show; when no capture of the `from` scenario is in scope, weigh the after alone against the plan.
    #|
    #|The plan's `## Reference` names the kind of screen its first screen follows in `tide-xcode help screens` (a log, a collection, a collection of words, a plan of a place, a reference, a tool of one value, a conversation, an opened item, a form), the numbers it takes from it, and each departure with its reason. Weigh the first capture of scope of the main screen that holds content against those numbers: how many things its first view offers, its type sizes, its rows' height and what they carry, its margins and spacing, and what a regular-width iPad's or the Mac's width holds. Where it departs from a number the Reference takes, by what is read off the capture, raise one `review` on that capture, AD-145 in its `guidance` and its `element` null, naming the number taken and the one drawn; a departure the plan names with its reason is no finding. The rule `reference` measures some of these numbers itself, off that screen's captures (its `findings`): a row's things and lines of text, the share of a wide window a log, a collection or a plan of a place leaves bare, and a tool of one value's readout; raise no `review` for a number it measures, and weigh the rest. When the plan has no Reference, raise one `review` on that capture, AD-145 and AD-152 in its `guidance`, saying the plan names no kind of screen it follows. Raise nothing else from the Reference: a kind chosen is the plan's to argue, not yours.
    #|
    #|A kind's layout in `tide-xcode help screens` is its fallback, not its answer: the first screen leads with what only its subject has (a log: its own picture of its latest state and trend, a well's water against its depth, a gauge's tube, a creel's tally board, a practice calendar; a collection of words: the thing of parts drawn whole with its parts marked, or the place where the things are kept). `shape`, when the request has it, is the plan's kind (`kind`) and the shape its first screen takes filled in with any subject's words (`shape`). When the first capture of scope of the main screen that holds content is only that shape filled with other words, its skeleton the shape's whatever its drawings, figures and rows hold of the subject, raise one `review` on that capture, AD-148 first in its `guidance` and its `element` null, naming the shape it fills: any app could show it, as a missing signature. Raise it whatever the plan calls its signature, when that signature is the shape's own part (a log's figure, bars or range; a collection of words' drawn card or the rows' glyphs). Raise nothing about it when the first screen leads with a picture of the subject's own, when the plan's `## Reference` says why that shape is its subject's own form and the reason holds for the subject, or when the request has no `shape`.
  "\{before} \{severity_rule} \{after}\n\n\{inspector_rule}\n\n\{edit_tint_rule}\n\n\{conversation_tint_rule}\n\n\{conversation_dock_rule}\n\n\{mac_detail_rule}\n\n\{title_bar_rule}\n\n\{duo_column_rule}\n\n\{duo_pushed_rule}\n\n\{opening_name_rule}\n\n\{drawing_states_rule}"
}

///|
/// A review request: what the reviewer judges, bound to a revision and to
/// the captures' digests.
#derive(Eq, Debug)
pub struct Request {
  revision : String
  digest : String
  /// The tide-xcode that made it, `tide-xcode 0.1.192`: no part of `digest`.
  made_by : String?
  scope : Scope
  captures : FixedArray[Capture]
  /// Every screen and state the current evidence holds, in scope or not,
  /// `<screen>/<state>`: what a reviewer of a share of scope is told is
  /// captured elsewhere.
  states : FixedArray[String]
  /// The current evidence's historical captures: none may pass review.
  historical : FixedArray[(String, String)]
  /// The scenarios the current evidence left undrawn: none may pass review.
  uncovered : FixedArray[Uncovered]
  /// The scenarios whose captures do not show what they expect: none may
  /// pass review.
  failing : FixedArray[Failing]
  /// The platforms the current evidence's hosts failed to draw: none may
  /// pass review.
  failed : FixedArray[Failed]
  /// The platforms the current evidence, partial, left out: none may pass
  /// review.
  left_out : FixedArray[@design.Platform]
  findings : FixedArray[Found]
  /// The errors and warnings the rules find on the base evidence that they
  /// do not find on the current one: what the change corrected.
  corrected : FixedArray[Found]
  /// What the rules could not judge of the current evidence.
  unjudged : FixedArray[Unjudged]
  guidance : FixedArray[@design.Entry]
  /// The text of the app's design plan, whose signature the captures are
  /// compared with; none when the project has no plan.
  plan : String?
  /// The base's capture of each changed id: what taste is compared with.
  approved : FixedArray[Capture]
  /// The owner's critiques recalled for each capture of scope.
  critiques : FixedArray[Recalled]
  /// The owner's reasons said more than once.
  recurring : FixedArray[Recurring]
}

///|
/// The historical captures as a request and an outcome answer them.
fn historical_json(list : FixedArray[(String, String)]) -> Json {
  Json::array(
    list
    .iter()
    .map(h => {
      ({ "capture": Json::string(h.0), "why": Json::string(h.1) } : Json)
    })
    .collect(),
  )
}

///|
/// The request's digest.
pub fn Request::digest(self : Request) -> String {
  self.digest
}

///|
/// The request's revision.
pub fn Request::revision(self : Request) -> String {
  self.revision
}

///|
/// The request's scope.
pub fn Request::scope(self : Request) -> Scope {
  self.scope
}

///|
/// The deterministic findings.
pub fn Request::findings(self : Request) -> Array[Found] {
  Array::from_fixed_array(self.findings)
}

///|
/// The request's JSON, its digest and `made_by` aside: `uncovered` and
/// `failing` only when a scenario is, `failed` and `left_out` only when a
/// platform is.
fn Request::body(self : Request) -> Map[String, Json] {
  let body : Map[String, Json] = {
    "kind": Json::string(request_kind),
    "version": Json::number(1.0),
    "revision": Json::string(self.revision),
    "instructions": Json::string(instructions),
    "scope": ToJson::to_json(self.captures),
    "states": ToJson::to_json(self.states),
    "added": ToJson::to_json(self.scope.added),
    "changed": ToJson::to_json(self.scope.changed),
    "removed": ToJson::to_json(self.scope.removed),
    "historical": historical_json(self.historical),
    "findings": ToJson::to_json(self.findings),
    "corrected": ToJson::to_json(self.corrected),
    "unjudged": ToJson::to_json(self.unjudged),
    "guidance": ToJson::to_json(self.guidance),
    "rubric": rubric(self.guidance),
    "plan": match self.plan {
      Some(plan) => Json::string(plan)
      None => Json::null()
    },
    "approved": ToJson::to_json(self.approved),
    "critiques": ToJson::to_json(self.critiques),
    "recurring": ToJson::to_json(self.recurring),
  }
  if self.plan.bind(Reference::read) is Some(reference) &&
    reference.kind.shape() is Some(shape) {
    body["shape"] = {
      "kind": Json::string(reference.kind.phrase()),
      "shape": Json::string(shape),
    }
  }
  if self.uncovered.length() > 0 {
    body["uncovered"] = ToJson::to_json(self.uncovered)
  }
  if self.failing.length() > 0 {
    body["failing"] = ToJson::to_json(self.failing)
  }
  if self.failed.length() > 0 {
    body["failed"] = ToJson::to_json(self.failed)
  }
  if self.left_out.length() > 0 {
    body["left_out"] = platform_names(self.left_out)
  }
  body
}

///|
/// `all`, each once, in the order it first appears.
fn once(all : Array[String]) -> FixedArray[String] {
  let kept = []
  for s in all {
    if !kept.contains(s) {
      kept.push(s)
    }
  }
  FixedArray::from_array(kept)
}

///|
/// The yes/no questions of the guidance entries that ask one.
fn rubric(guidance : FixedArray[@design.Entry]) -> Json {
  Json::array(
    guidance
    .iter()
    .filter_map(e => {
      e
      .question()
      .map(q => {
        (
          {
            "entry": Json::string(e.id()),
            "question": Json::string(q),
            "platforms": ToJson::to_json(e.platforms()),
          } : Json)
      })
    })
    .collect(),
  )
}

///|
/// The comparisons `review run` asks of the reviewer for this request,
/// each given `notes`, the last review's findings the change answers.
pub fn Request::comparisons(
  self : Request,
  notes~ : Array[Judged] = [],
) -> Array[Comparison] {
  comparisons(ToJson::to_json(self), notes~)
}

///|
/// The owner's reasons said more than once.
pub fn Request::recurring(self : Request) -> Array[Recurring] {
  Array::from_fixed_array(self.recurring)
}

///|
pub impl ToJson for Request with fn to_json(self) {
  let body = self.body()
  body["digest"] = Json::string(self.digest)
  if self.made_by is Some(made_by) {
    body[made_by_field] = Json::string(made_by)
  }
  Json::object(body)
}

///|
/// The field of a request, and of the record that answers it, that names
/// the tide-xcode the request was made by.
let made_by_field : String = "made_by"

///|
/// The tide-xcode a review request's JSON says it was made by: none in one
/// from before requests named it.
pub fn made_by(request : Json) -> String? {
  guard request is Object({ "made_by": String(made_by), .. }) else { None }
  Some(made_by)
}

///|
/// The request for `current`'s review against `base`, the evidence last
/// reviewed: the captures in scope, every finding the rules make on all of
/// `current`, the catalog entries a reviewer judges on their platforms,
/// each changed capture's approved one, the app's design `plan`, and the
/// owner's `critiques` recalled for the captures most like them; `starter`
/// is the starter's sentences the rules judge (`run`). `made_by` names the
/// tide-xcode that makes it.
pub fn request(
  current : Evidence,
  base : Evidence?,
  system : @tokens.DesignSystem,
  catalog : Array[@design.Entry],
  critiques~ : Array[Critique] = [],
  plan? : String,
  starter~ : Array[String] = [],
  made_by? : String,
) -> Request {
  let scope = scope(current, base)
  let ids = scope.ids()
  let all = Array::from_fixed_array(current.captures)
  let captures = all.iter().filter(c => ids.contains(c.id())).collect()
  let platforms = @design.Platform::all().filter(p => {
    captures.iter().any(c => c.variant.platform == p)
  })
  let guidance = catalog.filter(e => {
    e.how() != Automated && platforms.iter().any(p => e.applies(p))
  })
  let reference = plan.bind(Reference::read)
  let findings = run(all, ids, system, starter~, reference?)
  let now = findings.map(f => f.finding.key())
  let corrected = match base {
    Some(base) =>
      run(Array::from_fixed_array(base.captures), [], system, reference?).filter(f => {
          f.finding.severity() != Review && !now.contains(f.finding.key())
        },
      )
    None => []
  }
  let r = {
    revision: current.revision,
    digest: "",
    made_by,
    scope,
    captures: FixedArray::from_array(captures),
    states: once(all.map(c => "\{c.screen}/\{c.state}")),
    historical: current.historical,
    uncovered: current.uncovered,
    failing: current.failing,
    failed: current.failed,
    left_out: current.left_out,
    findings: FixedArray::from_array(findings),
    corrected: FixedArray::from_array(corrected),
    unjudged: FixedArray::from_array(unjudged(all)),
    guidance: FixedArray::from_array(guidance),
    plan,
    approved: FixedArray::from_array(
      match base {
        Some(base) =>
          base.captures
          .iter()
          .filter(b => scope.changed.contains(b.id()))
          .collect()
        None => []
      },
    ),
    critiques: FixedArray::from_array(recalled(captures, critiques)),
    recurring: FixedArray::from_array(recurring(critiques)),
  }
  { ..r, digest: digest(Json::object(r.body()).stringify()), }
}

///|
/// One finding of the reviewer's, as its verdict states it.
#derive(Eq, Debug)
pub struct Judged {
  severity : @design.Severity
  guidance : FixedArray[String]
  capture : String
  element : String?
  finding : String
  fix : String
  evidence : String
  /// Whether it rests on the design plan, as the reviewer says: correcting
  /// the plan could settle it on the same picture.
  on_plan : Bool
  /// Words of each line of the plan it rests on, as the reviewer quotes
  /// them: none when it names no line.
  plan_lines : FixedArray[String]
  /// The key of the fault this one restates, when it is not its own: what
  /// the fault was called on an earlier picture of its capture, or by
  /// another finding of the same verdict.
  named : String?
}

///|
/// The finding's key: `reviewer:<first guidance id>:<screen>/<state>#<element>`,
/// the same in every variant; or the key of the fault it restates, so that
/// on a redrawn capture its explanation still clears it, and in one verdict
/// both are one entry.
pub fn Judged::key(self : Judged) -> String {
  if self.named is Some(key) {
    return key
  }
  let first = if self.guidance.length() > 0 { self.guidance[0] } else { "" }
  "reviewer:\{first}:\{self.state()}#\{self.element.unwrap_or("")}"
}

///|
/// The finding's `<screen>/<state>`, on whichever platform and variant.
fn Judged::state(self : Judged) -> String {
  match self.capture.find("@") {
    Some(i) => self.capture[:i].to_owned()
    None => self.capture
  }
}

///|
/// The finding's `<screen>/<state>@<platform>`, in whichever variant.
fn Judged::place(self : Judged) -> String {
  match self.capture.find(",") {
    Some(i) => self.capture[:i].to_owned()
    None => self.capture
  }
}

///|
/// The finding's platform.
fn Judged::platform(self : Judged) -> String {
  self.place()[self.state().length():].to_owned()
}

///|
/// The finding's screen, in whichever state.
fn Judged::screen(self : Judged) -> String {
  let state = self.state()
  match state.find("/") {
    Some(i) => state[:i].to_owned()
    None => state
  }
}

///|
/// Whether the finding is on the app's signature, as the instructions have
/// it cited: it rests on the plan and every screen that holds the
/// signature, not on its capture alone.
fn Judged::on_signature(self : Judged) -> Bool {
  self.element is None && self.guidance.iter().next() == Some("AD-148")
}

///|
/// Whether two findings name one fault by their parts alone, no reviewer
/// asked (`Restatement` asks of the rest): on the same element of the same
/// screen and state on the same platform, whichever variant shows it, with
/// a guidance id in common. Reviewers word a fault, and order its entries,
/// each in their own way.
fn Judged::same(self : Judged, other : Judged) -> Bool {
  self.place() == other.place() &&
  self.element == other.element &&
  self.guidance.iter().any(g => other.guidance.contains(g))
}

///|
pub impl ToJson for Judged with fn to_json(self) {
  let json : Map[String, Json] = {
    "key": Json::string(self.key()),
    "severity": ToJson::to_json(self.severity),
    "guidance": ToJson::to_json(self.guidance),
    "capture": Json::string(self.capture),
    "element": match self.element {
      Some(e) => Json::string(e)
      None => Json::null()
    },
    "finding": Json::string(self.finding),
    "fix": Json::string(self.fix),
    "evidence": Json::string(self.evidence),
    "judged_by": Json::string("reviewer"),
  }
  // Only when it does: a comparison's digest covers the findings it is
  // given, so one from before the field keeps the digest its answer names.
  if self.on_plan {
    json["on_plan"] = true
  }
  if self.plan_lines.length() > 0 {
    json["plan_lines"] = ToJson::to_json(self.plan_lines)
  }
  Json::object(json)
}

///|
/// A reviewer's verdict on one request.
#derive(Eq, Debug)
pub struct Verdict {
  request : String
  examined : FixedArray[String]
  findings : FixedArray[Judged]
  /// What the reviewer said in fields of its own, each `<field>: <what>`.
  notes : FixedArray[String]
}

///|
pub impl ToJson for Verdict with fn to_json(self) {
  let body : Map[String, Json] = {
    "kind": Json::string(verdict_kind),
    "version": Json::number(1.0),
    "request": Json::string(self.request),
    "examined": ToJson::to_json(self.examined),
    "findings": ToJson::to_json(self.findings),
  }
  if self.notes.length() > 0 {
    body["notes"] = ToJson::to_json(self.notes)
  }
  Json::object(body)
}

///|
/// The fields a finding holds.
let judged_fields : Array[String] = [
  "severity", "guidance", "capture", "element", "finding", "fix", "evidence", "on_plan",
  "plan_lines", "key", "judged_by",
]

///|
/// `json` without the fields that are none of `known`, each put in `notes`
/// as `<at><field>: <what it holds>`: a reviewer that says more than it was
/// asked has still answered. What is no object is left to its reader.
fn noted(
  json : Json,
  known : Array[String],
  at : String,
  notes : Array[String],
) -> Json {
  guard json is Object(fields) else { json }
  let kept : Map[String, Json] = Map([])
  for key, value in fields {
    if known.contains(key) {
      kept[key] = value
    } else {
      let said = if value is String(s) { s } else { value.stringify() }
      notes.push("\{at}\{key}: \{said}")
    }
  }
  Json::object(kept)
}

///|
/// The `severity` of `f`, at `path`, one a reviewer may give.
fn reviewer_severity(
  f : @input.Obj,
  path : String,
) -> @design.Severity raise @input.InputError {
  match f.string("severity") {
    "warning" => Warning
    "review" => Review
    s =>
      raise @input.BadInput(
        "\{path}.severity is `\{s}`: a reviewer raises `warning` or `review`, never an error, which only the tool's rules decide",
      )
  }
}

///|
/// The finding `f`, at `path` of what holds it: of a record's, `keyed`,
/// the `key` it was named when it is not its own.
fn judged(
  f : Json,
  path : String,
  keyed~ : Bool = false,
) -> Judged raise @input.InputError {
  let f = @input.Obj::new(f, path, judged_fields)
  let j = {
    severity: reviewer_severity(f, path),
    guidance: FixedArray::from_array(f.strings("guidance")),
    capture: f.string("capture"),
    element: f.string_or_none("element"),
    finding: f.string("finding"),
    fix: f.string("fix"),
    evidence: f.string("evidence"),
    on_plan: f.flag("on_plan", false),
    plan_lines: FixedArray::from_array(f.strings("plan_lines")),
    named: None,
  }
  guard keyed && f.get("key") is Some(_) else { return j }
  let key = f.string("key")
  if key == j.key() {
    j
  } else {
    { ..j, named: Some(key), }
  }
}

///|
/// A verdict's JSON read, refused when its shape is wrong; a field it or a
/// finding of it has beside those asked for is a note. Whether it answers
/// the request is `check`'s to judge.
pub fn Verdict::read(json : Json) -> Verdict raise @input.InputError {
  let fields = ["request", "examined", "findings"]
  let notes = []
  // The notes of a verdict a record holds are read back as they are.
  if json is Object({ "notes": Array(said), .. }) &&
    said.iter().all(n => n is String(_)) {
    fields.push("notes")
    for n in said {
      if n is String(n) {
        notes.push(n)
      }
    }
  }
  let json = noted(json, ["kind", "version", ..fields], "", notes)
  let o = @input.Obj::stamped(json, "the verdict", verdict_kind, 1, fields)
  let findings = o
    .items("findings")
    .mapi((i, f) => {
      judged(
        noted(f, judged_fields, "findings[\{i}].", notes),
        "the verdict's findings[\{i}]",
      )
    })
  {
    request: o.string("request"),
    examined: FixedArray::from_array(o.strings("examined")),
    findings: FixedArray::from_array(findings),
    notes: FixedArray::from_array(notes),
  }
}

///|
/// The captures of `ids` the verdict does not say it examined, in order.
pub fn Verdict::unexamined(
  self : Verdict,
  ids : Array[String],
) -> Array[String] {
  ids.filter(id => !self.examined.contains(id))
}

///|
/// The verdict with only the findings that cite one of `entries`, the
/// guidance it was asked of: any other was judged before.
pub fn Verdict::citing(self : Verdict, entries : Array[String]) -> Verdict {
  {
    ..self,
    findings: FixedArray::from_array(
      self.findings
      .iter()
      .filter(f => f.guidance.iter().any(g => entries.contains(g)))
      .collect(),
    ),
  }
}

///|
/// The verdicts of a verdict request's parts as one: what each examined and
/// found, in the parts' order, on the request the first answers. Whether
/// each answers the request is `review run`'s to refuse.
pub fn Verdict::joined(parts : Array[Verdict]) -> Verdict {
  {
    request: parts.iter().map(v => v.request).head().unwrap_or(""),
    examined: FixedArray::from_array(
      parts.iter().flat_map(v => v.examined.iter()).collect(),
    ),
    findings: FixedArray::from_array(
      parts.iter().flat_map(v => v.findings.iter()).collect(),
    ),
    notes: FixedArray::from_array(
      parts.iter().flat_map(v => v.notes.iter()).collect(),
    ),
  }
}

///|
/// What `review run` records: the request it gave the reviewer, the
/// reviewer, the verdict it answered and what the review finds with it,
/// sealed by a digest of them all.
#derive(Eq, Debug)
pub struct Record {
  request : String
  revision : String
  reviewer : String
  /// Each capture of the request's scope, its id and the digest of what it
  /// was judged by (`judged_by`).
  captures : FixedArray[(String, String)]
  /// What the reviewer answered, untouched: of a split request, its
  /// parts' verdicts joined (`Verdict::joined`).
  verdict : Verdict
  /// What the review finds: the last record's findings on captures
  /// unchanged since, as first judged, but those on a plan changed since,
  /// then the verdict's of other faults.
  findings : FixedArray[Judged]
  /// The verdict's findings the reviewer, asked, said state a standing one
  /// again, left out of `findings`; or a warning on a redrawn capture,
  /// listed under its key.
  restated : FixedArray[Restated]
  /// The verdict's warnings their elements' own words contradict, left out
  /// of `findings`, each with those words.
  refuted : FixedArray[Refuted]
  /// The verdict's findings that object to what an earlier review asked for,
  /// each with that fix and the one that meets both, which `findings` gives.
  reconciled : FixedArray[Reconciled]
  /// The faults the verdict's parts weighed differently, each with what they
  /// gave it and the severity the reviewer, asked, settled on.
  settled : FixedArray[Settled]
  /// The reviewer's answer to each comparison of the request.
  preferences : FixedArray[Preference]
  /// The last record's findings on captures drawn anew since, which each
  /// comparison was given as asked of the change (`notes`).
  notes : FixedArray[Judged]
  /// The comparisons the reviewer left unanswered, asked again and still
  /// unanswered: none in a complete record.
  uncompared : FixedArray[Uncompared]
  /// The digest of each field of the request it answers but its revision
  /// and digest (`inputs`), by which `check` names what changed: none in a
  /// record from before it kept them.
  inputs : FixedArray[(String, String)]
  /// The digest of each guidance entry its verdict was given on (`entries`),
  /// by which `--last` asks again only of those an upgrade changed: none in
  /// a record from before it kept them.
  guidance : FixedArray[(String, String)]
  /// The digest of each element its findings name (`Spot::digest`), by its
  /// `Judged::spot`, by which the next review tells whether it is as it was:
  /// none where its picture was not read, nor in a record from before it
  /// kept them.
  named_elements : FixedArray[(String, String)]
  /// Each quote of the plan its findings rest on (`Judged::plan_lines`), to
  /// the digest of the plan's lines that hold it (`plan_line`): none for one
  /// no line held, nor in a record from before it kept them.
  plan_lines : FixedArray[(String, String)]
  /// The tide-xcode that made the request it answers: none in a record from
  /// before requests named it.
  made_by : String?
  digest : String
}

///|
/// The record's JSON, its digest aside: `captures`, `findings`,
/// `restated`, `refuted`, `reconciled` and `settled` only when there are some.
fn Record::body(self : Record) -> Map[String, Json] {
  let body : Map[String, Json] = {
    "kind": Json::string(record_kind),
    "version": Json::number(1.0),
    "request": Json::string(self.request),
    "revision": Json::string(self.revision),
    "reviewer": Json::string(self.reviewer),
    "verdict": ToJson::to_json(self.verdict),
    "preferences": ToJson::to_json(self.preferences),
  }
  for
    kept in [
      ("captures", self.captures),
      ("inputs", self.inputs),
      ("guidance", self.guidance),
      ("named_elements", self.named_elements),
      ("plan_lines", self.plan_lines),
    ] {
    if kept.1.length() > 0 {
      body[kept.0] = Json::object(
        Map::from_iter(kept.1.iter().map(c => (c.0, Json::string(c.1)))),
      )
    }
  }
  if self.findings.length() > 0 {
    body["findings"] = ToJson::to_json(self.findings)
  }
  if self.restated.length() > 0 {
    body["restated"] = ToJson::to_json(self.restated)
  }
  if self.refuted.length() > 0 {
    body["refuted"] = ToJson::to_json(self.refuted)
  }
  if self.reconciled.length() > 0 {
    body["reconciled"] = ToJson::to_json(self.reconciled)
  }
  if self.settled.length() > 0 {
    body["settled"] = ToJson::to_json(self.settled)
  }
  if self.notes.length() > 0 {
    body["notes"] = ToJson::to_json(self.notes)
  }
  if self.uncompared.length() > 0 {
    body["uncompared"] = ToJson::to_json(self.uncompared)
  }
  if self.made_by is Some(made_by) {
    body[made_by_field] = Json::string(made_by)
  }
  body
}

///|
pub impl ToJson for Record with fn to_json(self) {
  let body = self.body()
  body["digest"] = Json::string(self.digest)
  Json::object(body)
}

///|
/// The digest of what the record holds.
fn Record::seal(self : Record) -> String {
  digest(Json::object(self.body()).stringify())
}

///|
/// Which input of `request` the record's request did not have, in words:
/// the revision, else the captures of scope or their digests, else the
/// fields of the request whose digests the record keeps (`inputs`) and
/// `request` does not: of a record from before it kept them, those it may be.
fn Record::differs(self : Record, request : Request) -> String {
  if self.revision != request.revision {
    return "the revision differs"
  }
  let now = judged_by(ToJson::to_json(request.captures))
  let was = Array::from_fixed_array(self.captures)
  let changed = []
  for c in now {
    if !was.contains(c) {
      changed.push(c.0)
    }
  }
  for c in was {
    if !now.iter().any(n => n.0 == c.0) {
      changed.push(c.0)
    }
  }
  if !changed.is_empty() {
    return "the captures of scope differ: \{changed.join(", ")}"
  }
  if self.inputs.length() == 0 {
    return "the revision and the captures of scope are the same, so the findings, guidance, design plan, critiques or approved captures differ"
  }
  let fields = self.changed(ToJson::to_json(request))
  let named = fields.map(input_name).join(", ")
  let plan = if fields.contains("plan") {
    ": it, `plan.md` beside `--system`, is read from the working tree at `request` and again at `check`, so it must not change between them"
  } else {
    ""
  }
  "the revision and the captures of scope are the same, but \{named} differ\{if fields.length() == 1 { "s" } else { "" }}\{plan}"
}

///|
/// The fields of `request`, a review request's JSON, that the record's
/// request held otherwise, by the digests it keeps (`inputs`).
fn Record::changed(self : Record, request : Json) -> Array[String] {
  let now = inputs(request)
  let was = Array::from_fixed_array(self.inputs)
  let fields = []
  for i in [..now, ..was] {
    if !(now.contains(i) && was.contains(i)) && !fields.contains(i.0) {
      fields.push(i.0)
    }
  }
  fields
}

///|
/// The guidance entries the record's verdict is still to be asked of to
/// answer `request`, the JSON of the request of digest `digest`: none left
/// when it was made on that request, or on one of the same revision by
/// another tide-xcode that differs in `instructions` alone, the tool's text
/// (ADR 0122; of one tide-xcode, they were edited); those added or changed
/// since when it differs in the catalog too, the tool's as well (ADR 0123).
/// None at all when the record is stale: it differs in anything else, an
/// entry it was judged by is gone, or it kept no digests of them.
fn Record::unasked(
  self : Record,
  request : Json,
  digest : String,
) -> Array[String]? {
  if self.request == digest {
    return Some([])
  }
  guard request is Object({ "revision": String(revision), .. }) &&
    self.revision == revision &&
    self.made_by != made_by(request) else {
    return None
  }
  let changed = self.changed(request)
  if changed.iter().all(f => f == "instructions") {
    return Some([])
  }
  guard changed
    .iter()
    .all(f => ["instructions", "guidance", "rubric"].contains(f)) else {
    return None
  }
  let now = entries(request)
  let was = self.guidance
  let asked = now.filter(e => !was.contains(e)).map(e => e.0)
  if was.is_empty() ||
    asked.is_empty() ||
    !was.iter().all(w => now.iter().any(n => n.0 == w.0)) {
    None
  } else {
    Some(asked)
  }
}

///|
/// The record as it stands on `request`, a review request's JSON, once
/// `asked`, the guidance entries changed since its own, are to be asked
/// again: without the findings that cite those alone, its verdict examining
/// no capture an entry of them applies to, and of `request`'s guidance.
/// What it lacks is then what is to be asked.
fn Record::reopened(
  self : Record,
  request : Json,
  asked : Array[String],
) -> Record {
  let on = applying(request, asked)
  let now = inputs(request)
  {
    ..self,
    verdict: {
      ..self.verdict,
      examined: FixedArray::from_array(
        self.verdict.examined.iter().filter(id => !on.contains(id)).collect(),
      ),
    },
    findings: FixedArray::from_array(
      self.findings
      .iter()
      .filter(f => !f.guidance.iter().all(g => asked.contains(g)))
      .collect(),
    ),
    // `instructions` stays as the verdict was given.
    inputs: self.inputs.map(i => {
      if ["guidance", "rubric"].contains(i.0) {
        now.iter().find_first(n => n.0 == i.0).unwrap_or(i)
      } else {
        i
      }
    }),
    guidance: FixedArray::from_array(entries(request)),
  }
}

///|
/// The captures of `request`'s scope on a platform one of the guidance
/// entries `asked` applies to.
fn applying(request : Json, asked : Array[String]) -> Array[String] {
  guard request
    is Object({ "guidance": Array(guidance), "scope": Array(scope), .. }) else {
    return []
  }
  let platforms : Array[Json] = []
  for e in guidance {
    if e is Object({ "id": String(id), "platforms": Array(on), .. }) &&
      asked.contains(id) {
      platforms.append(on)
    }
  }
  scope.filter_map(c => {
    if c
      is Object(
        {
          "capture": String(id),
          "variant": Object({ "platform": platform, .. }),
          ..
        },
      ) &&
      platforms.contains(platform) {
      Some(id)
    } else {
      None
    }
  })
}

///|
/// That another tide-xcode made the request the record answers than made
/// `request`, naming both, and, when the record stands all the same, why:
/// none when one made both, or `request` names none.
fn Record::other_version(self : Record, request : Request) -> String? {
  guard request.made_by is Some(now) && self.made_by != Some(now) else { None }
  let was = self.made_by.unwrap_or("a tide-xcode from before requests named it")
  let json = ToJson::to_json(request)
  let stands = self.unasked(json, request.digest) is Some([])
  let why = if stands && self.changed(json).is_empty() {
    "; the guidance the upgrade changed was asked again, so the record stands"
  } else if stands && self.request != request.digest {
    "; only the reviewer's instructions differ, which are the tool's, so the record stands"
  } else {
    ""
  }
  Some("the record answers a request made by \{was}, this is \{now}\{why}")
}

///|
/// The other way to finish, in words, when the record and `request` differ
/// in nothing but what a tide-xcode writes: the version that made the
/// record's request reads it as it is. Empty when anything else differs, as
/// that version would call it stale too, or when it is not known.
fn Record::older_way(self : Record, request : Request) -> String {
  let ours = [
    "instructions", "guidance", "rubric", "findings", "corrected", "unjudged",
  ]
  guard self.made_by is Some(was) &&
    request.made_by != Some(was) &&
    self.revision == request.revision &&
    self.inputs.length() > 0 &&
    self.changed(ToJson::to_json(request)).iter().all(f => ours.contains(f)) else {
    return ""
  }
  ". Or finish with \{was}, which can still check this record as it is while the evidence and the design system are unchanged: run `review check` with that version's own binary, which Homebrew may still keep, in its Cellar or its download cache (`brew --cache`)"
}

///|
/// Each capture of a review request's `scope`, its id and one digest of its
/// picture's and of its elements as the reviewer is given them: a label, a
/// value or a trait changes no pixel, and a finding may rest on it.
fn judged_by(scope : Json) -> Array[(String, String)] {
  guard scope is Array(scope) else { [] }
  scope.filter_map(c => {
    guard c is Object(c) &&
      c.get("capture") is Some(String(id)) &&
      c.get("digest") is Some(String(picture)) else {
      return None
    }
    let elements = c.get(elements_field).unwrap_or(Json::null())
    Some((id, digest("\{picture} \{elements.stringify()}")))
  })
}

///|
/// The digest of each field of a review request's JSON but its revision,
/// its digest and the tide-xcode that made it: what a record keeps of the
/// request it answers.
pub fn inputs(request : Json) -> Array[(String, String)] {
  guard request is Object(fields) else { [] }
  fields
  .to_array()
  .filter(f => !["revision", "digest", made_by_field].contains(f.0))
  .map(f => (f.0, input_digest(f.1)))
}

///|
/// The digest `inputs` gives a field of a review request that holds `value`.
fn input_digest(value : Json) -> String {
  digest(value.stringify())
}

///|
/// Each guidance entry of a review request's JSON, its id and the digest of
/// all it says: what a record keeps of the entries it was judged by.
pub fn entries(request : Json) -> Array[(String, String)] {
  guard request is Object({ "guidance": Array(guidance), .. }) else { [] }
  guidance.filter_map(e => {
    guard e is Object({ "id": String(id), .. }) else { None }
    Some((id, digest(e.stringify())))
  })
}

///|
/// The record's map of `key`, each id to a digest, read.
fn digests(
  o : @input.Obj,
  key : String,
) -> FixedArray[(String, String)] raise @input.InputError {
  FixedArray::from_array(
    o
    .entries(key)
    .map(c => {
      guard c.1 is String(digest) else {
        raise @input.BadInput(
          "the review record's \{key}.\{c.0} is not a string",
        )
      }
      (c.0, digest)
    }),
  )
}

///|
/// A field of a review request, in words.
fn input_name(field : String) -> String {
  match field {
    "plan" => "the design plan"
    "findings" => "the findings"
    "guidance" => "the guidance"
    "critiques" => "the critiques"
    "approved" => "the approved captures"
    other => "the request's `\{other}`"
  }
}

///|
/// Whether the record is as `review run` wrote it: it matches its digest,
/// and its verdict answers its request.
pub fn Record::intact(self : Record) -> Bool {
  self.seal() == self.digest && self.verdict.request == self.request
}

///|
/// The captures of the request's scope the verdict left unexamined: none in
/// a complete record.
pub fn Record::unexamined(self : Record) -> Array[String] {
  self.verdict.unexamined(self.captures.iter().map(c => c.0).collect())
}

///|
/// What a record lacks of the review of its request.
pub struct Lacked {
  /// The record to complete, whose findings stand: without those of the
  /// `entries`.
  record : Record
  /// The guidance entries an upgrade changed since: when there are some,
  /// `captures` are asked of these alone.
  entries : Array[String]
  /// The captures its verdict left unexamined, or those the `entries` apply
  /// to.
  captures : Array[String]
  /// The comparisons left unanswered, each as its run asked it.
  comparisons : Array[Comparison]
}

///|
/// What `review run --last` with this record, on `request`, the JSON of
/// the request of digest `digest`, asks to complete it rather than
/// reviewing anew: when the record answers that request, the captures and
/// the comparisons it lacks, these with the record's `notes`. Its verdict
/// and every answer then stand. When an upgrade changed some guidance
/// entries since, those are asked again on the captures they apply to; not
/// of a record whose verdict left captures out, which would need all the
/// others asked there too. A complete record is none: run on it, the review
/// is done anew.
pub fn Record::lacks(self : Record, request : Json, digest : String) -> Lacked? {
  guard self.unasked(request, digest) is Some(entries) else { return None }
  if !entries.is_empty() && !self.unexamined().is_empty() {
    return None
  }
  let record = if entries.is_empty() {
    self
  } else {
    self.reopened(request, entries)
  }
  let captures = record.unexamined()
  let asked = comparisons(request, notes=Array::from_fixed_array(self.notes))
  let comparisons = unanswered(asked, answered(asked, Some(self)))
  if captures.is_empty() && comparisons.is_empty() {
    None
  } else {
    Some({ record, entries, captures, comparisons, })
  }
}

///|
/// The digests `now` of the elements named, and those the record holds of
/// others that `keep` keeps, by its name.
fn Record::elements_with(
  self : Record,
  now : Array[(String, String)],
  keep : (String) -> Bool,
) -> Array[(String, String)] {
  [
    ..now,
    ..self.named_elements
    .iter()
    .filter(e => digest_of(e.0, now.iter()) is None && keep(e.0)),
  ]
}

///|
/// The record with a rerun's answers to what it lacked added to its own,
/// sealed again: `verdict` on the captures left out, each finding of it
/// that states none the record lists already and that `refuted`, by its
/// place in `verdict`, does not name, worded by `reconciled`, and
/// `preferences`; with `uncompared`
/// those still unanswered. `plan` is the request's design plan.
pub fn Record::completed(
  self : Record,
  verdict : Verdict?,
  preferences : Array[Preference],
  uncompared : Array[Uncompared],
  refuted~ : Array[Refuted] = [],
  reconciled~ : Array[Reconciled] = [],
  elements~ : Array[(String, String)] = [],
  plan? : String,
) -> Record {
  let asked_before = self.verdict.findings.length()
  let (verdict, findings) = match verdict {
    None => (self.verdict, self.findings)
    Some(v) => {
      let captures = Array::from_fixed_array(self.captures)
      let more = Carried::new(v, captures, plan, Some(self), refuted~).others.map(o => {
          o.1.reconciled(o.0, reconciled)
        },
      )
      (
        Verdict::joined([self.verdict, v]),
        FixedArray::from_array([..self.findings, ..more]),
      )
    }
  }
  let r = {
    ..self,
    verdict,
    findings,
    refuted: FixedArray::from_array(
      [
        ..self.refuted,
        ..refuted.map(r => { ..r, finding: asked_before + r.finding, }),
      ],
    ),
    reconciled: FixedArray::from_array(
      [
        ..self.reconciled,
        ..reconciled.map(r => { ..r, finding: asked_before + r.finding, }),
      ],
    ),
    preferences: FixedArray::from_array([..self.preferences, ..preferences]),
    uncompared: FixedArray::from_array(uncompared),
    named_elements: FixedArray::from_array(
      self.elements_with(elements, _ => true),
    ),
    plan_lines: plan_lines(Array::from_fixed_array(findings), plan),
    digest: "",
  }
  { ..r, digest: r.seal(), }
}

///|
/// Whether the record judged the capture `finding` is on, its picture and
/// elements the same among `captures` (or, `redrawn`, either changed there),
/// and the finding may stand on it: one on the app's signature never does.
fn Record::holds(
  self : Record,
  finding : Judged,
  captures : Array[(String, String)],
  redrawn~ : Bool = false,
) -> Bool {
  !finding.on_signature() &&
  self.captures
  .iter()
  .any(c => {
    c.0 == finding.capture &&
    captures.iter().any(n => n.0 == c.0 && (n.1 != c.1) == redrawn)
  })
}

///|
/// Whether `finding` stands from this record on a request of `captures` and
/// the design plan `plan`: its capture's picture and elements are unchanged,
/// and so is what it rests on in the plan (`Record::plan_stands`).
fn Record::stands(
  self : Record,
  finding : Judged,
  captures : Array[(String, String)],
  plan : String?,
) -> Bool {
  self.holds(finding, captures) && self.plan_stands(finding, plan)
}

///|
/// Whether a verdict's `finding`, given on a request of `captures` and the
/// design plan `plan`, may state the fault `standing`, which stands from this
/// record: its capture is unchanged, and it was weighed on what the record's
/// findings were, whatever words of the plan it quotes when `standing` rests
/// on the plan too.
fn Record::may_state(
  self : Record,
  finding : Judged,
  standing : Judged,
  captures : Array[(String, String)],
  plan : String?,
) -> Bool {
  self.holds(finding, captures) &&
  (standing.on_plan || self.plan_stands(finding, plan))
}

///|
/// Whether what `finding` rests on in the design plan is in `plan` as this
/// record's plan had it, on a capture redrawn or not: nothing when it is not
/// `on_plan`, the lines it quotes, or else the whole plan.
fn Record::plan_stands(self : Record, finding : Judged, plan : String?) -> Bool {
  let whole = match plan {
    Some(plan) => Json::string(plan)
    None => Json::null()
  }
  !finding.on_plan ||
  digest_of("plan", self.inputs.iter()) == Some(input_digest(whole)) ||
  self.lines_stand(finding, plan)
}

///|
/// Whether each line of the design plan `finding` quotes is in `plan` as
/// this record's plan had it, whatever changed in the others: not when it
/// quotes none, or words that plan did not hold.
fn Record::lines_stand(self : Record, finding : Judged, plan : String?) -> Bool {
  finding.plan_lines.length() > 0 &&
  finding.plan_lines
  .iter()
  .all(quote => {
    digest_of(quote, self.plan_lines.iter()) is Some(was) &&
    plan_line(plan, quote) == Some(was)
  })
}

///|
/// The digest of the lines of `plan` that hold the words `quote`, each
/// whole: none when no line does, or it quotes no words.
fn plan_line(plan : String?, quote : String) -> String? {
  let words = quote.trim(chars=" \n")
  guard plan is Some(plan) && !words.is_empty() else { None }
  let lines = plan.split("\n").filter(l => l.contains(words)).collect()
  if lines.is_empty() {
    None
  } else {
    Some(digest(lines.join("\n")))
  }
}

///|
/// Each quote of `plan` the `findings` rest on, once, to its `plan_line`.
fn plan_lines(
  findings : Array[Judged],
  plan : String?,
) -> FixedArray[(String, String)] {
  let quotes = once(
    findings.iter().flat_map(f => f.plan_lines.iter()).collect(),
  )
  FixedArray::from_array(
    quotes.iter().filter_map(q => plan_line(plan, q).map(d => (q, d))).collect(),
  )
}

///|
/// The design plan a review request's JSON holds.
pub fn plan_of(request : Json) -> String? {
  if request is Object({ "plan": String(plan), .. }) {
    Some(plan)
  } else {
    None
  }
}

///|
/// The digest `digests` give `id`: none when they hold none.
fn digest_of(id : String, digests : Iter[(String, String)]) -> String? {
  digests.find_first(d => d.0 == id).map(d => d.1)
}

///|
/// Whether `finding`, on a capture redrawn since this record, is a fault the
/// record holds as a review item there, on an element that is as it was by
/// `elements`, the digests of those named now: what was drawn anew is the
/// rest of the screen, which makes the fault no worse. One that rests on the
/// design plan is let by while that stands in `plan` (`Record::plan_stands`).
fn Record::let_by(
  self : Record,
  finding : Judged,
  elements : Array[(String, String)],
  plan : String?,
) -> Bool {
  guard finding.spot() is Some(spot) &&
    digest_of(spot, elements.iter()) is Some(now) else {
    return false
  }
  digest_of(spot, self.named_elements.iter()) == Some(now) &&
  self.findings
  .iter()
  .any(j => {
    j.severity == Review &&
    j.capture == finding.capture &&
    j.same(finding) &&
    self.plan_stands(j, plan)
  })
}

///|
/// The findings of `last`, the record of the review before, on captures
/// changed among `captures`, each an id and a digest: what that review
/// asked of the change, which each comparison is given so that doing it
/// is not judged worse taste. One on the app's signature is the plan's, no
/// picture's, and is left out.
pub fn notes(
  last : Record?,
  captures : Array[(String, String)],
) -> Array[Judged] {
  guard last is Some(last) else { [] }
  last.findings
  .iter()
  .filter(j => last.holds(j, captures, redrawn=true))
  .collect()
}

///|
/// A verdict's findings beside those of the record before it.
priv struct Carried {
  /// The last record's findings that stand, in its order.
  standing : Array[Judged]
  /// The last record's warnings on captures drawn anew since, in its
  /// order, none on the app's signature: what a warning of the verdict on
  /// a redrawn picture may restate, and so keep the key its explanation
  /// names.
  past : Array[Judged]
  /// The verdict's that name none of them by their parts and that are not
  /// refuted, each with its place in the verdict.
  others : Array[(Int32, Judged)]
}

///|
fn Carried::new(
  verdict : Verdict,
  captures : Array[(String, String)],
  plan : String?,
  last : Record?,
  refuted~ : Array[Refuted] = [],
) -> Carried {
  let standing = []
  let past = []
  if last is Some(last) {
    for j in last.findings {
      if last.stands(j, captures, plan) {
        standing.push(j)
      } else if j.severity == Warning && last.holds(j, captures, redrawn=true) {
        past.push(j)
      }
    }
  }
  let others = []
  for n, j in verdict.findings {
    let stated = last is Some(last) &&
      standing
      .iter()
      .any(s => s.same(j) && last.may_state(j, s, captures, plan))
    if !stated && !refutes(refuted, n) {
      others.push((n, j))
    }
  }
  { standing, past, others, }
}

///|
/// The record of `verdict` and `preferences`, answered by `reviewer` to the
/// request of digest `request`, of `revision`, its scope's `captures` each
/// an id and a digest. Of `last`, the record of the review before, the
/// findings on captures this request holds with the same digest stand: a
/// fault on a capture that did not change keeps the severity and the key it
/// was first given, whatever this reviewer calls it, or leaves unsaid. One
/// on the app's signature never stands, nor one whose lines of the design
/// plan changed in `plan` (`Record::plan_stands`). A finding `restated` names, the
/// answer to the verdict's `Restatement`, is listed as the standing one
/// alone; one that restates a warning of `last` on a picture drawn anew since
/// is listed with that warning's key, so that its explanation still clears
/// it. One that `joined` names, the answer to `Restatement::between`, is
/// listed with the key of the verdict's finding it states again. One that
/// `refuted` names, the answer to the verdict's `Recheck`, is not listed; one
/// that `reconciled` names, the answer to its `Reconciliation`, is listed
/// as a review item, with the fix that meets an earlier one too.
/// A warning of a fault that `settled`, the answer to the verdict's
/// `Settlement`, finds a review item is listed as one.
/// One `last` let by as a review item on the same element of the same
/// capture stays one where only the rest of the screen was drawn anew, by
/// `elements`, the `Spot::digest` of each element the verdict names.
/// `plan` is the request's design plan, `guidance` its `entries`, `made_by` the tide-xcode that made
/// it.
pub fn Record::new(
  request : String,
  revision : String,
  reviewer : String,
  verdict : Verdict,
  preferences~ : Array[Preference] = [],
  captures~ : Array[(String, String)] = [],
  last? : Record,
  restated~ : Array[Restated] = [],
  joined~ : Array[Restated] = [],
  refuted~ : Array[Refuted] = [],
  reconciled~ : Array[Reconciled] = [],
  settled~ : Array[Settled] = [],
  uncompared~ : Array[Uncompared] = [],
  inputs~ : Array[(String, String)] = [],
  guidance~ : Array[(String, String)] = [],
  elements~ : Array[(String, String)] = [],
  plan? : String,
  made_by? : String,
) -> Record {
  let carried = Carried::new(verdict, captures, plan, last, refuted~)
  let s = carried.standing.length()
  let findings = [
    ..carried.standing,
    ..carried.others.filter_map(o => {
      match restated.iter().find_first(r => r.finding == o.0) {
        None => {
          let listed = o.1.reconciled(o.0, reconciled)
          let severity = if settled_as_review(settled, o.0) ||
            (last is Some(last) && last.let_by(o.1, elements, plan)) {
            @design.Review
          } else {
            listed.severity
          }
          Some(
            match verdict.findings[first_said(o.0, joined)].key() {
              key if key == o.1.key() => { ..listed, severity, }
              key => { ..listed, severity, named: Some(key), }
            },
          )
        }
        Some(r) =>
          if r.standing < s {
            None
          } else {
            Some({ ..o.1, named: Some(carried.past[r.standing - s].key()), })
          }
      }
    }),
  ]
  let r = {
    request,
    revision,
    reviewer,
    captures: FixedArray::from_array(captures),
    verdict,
    findings: FixedArray::from_array(findings),
    restated: FixedArray::from_array(restated),
    refuted: FixedArray::from_array(refuted),
    reconciled: FixedArray::from_array(reconciled),
    settled: FixedArray::from_array(settled),
    preferences: FixedArray::from_array(preferences),
    notes: FixedArray::from_array(notes(last, captures)),
    uncompared: FixedArray::from_array(uncompared),
    inputs: FixedArray::from_array(inputs),
    guidance: FixedArray::from_array(guidance),
    // The last record's of the findings that stand: their captures are as
    // they were.
    named_elements: FixedArray::from_array(
      match last {
        Some(last) =>
          last.elements_with(elements, e => {
            carried.standing.iter().any(j => j.spot() == Some(e))
          })
        None => elements
      },
    ),
    plan_lines: plan_lines(findings, plan),
    made_by,
    digest: "",
  }
  { ..r, digest: r.seal(), }
}

///|
/// What `review check` is given as the review record.
#derive(Debug)
pub(all) enum Given {
  /// No record.
  NoRecord
  /// The record `review run` wrote.
  Recorded(Record)
  /// The refusal `review run` wrote in its record's place, as when the
  /// reviewer was unavailable: its first fault, `<code>: <message>`, and
  /// its fix.
  Refusal(String, fix~ : String)
}

///|
/// A record's JSON read, refused when its shape is wrong. Whether it is as
/// `review run` wrote it is judged on that JSON, not on what is read of it,
/// so a field read in by default (a preference's margin, in a record from
/// before margins) does not alter it: one that matches its digest is sealed
/// again as read; another keeps the digest it claims, which it then does
/// not match (`intact`).
pub fn Record::read(json : Json) -> Record raise @input.InputError {
  let o = @input.Obj::stamped(json, "the review record", record_kind, 1, [
    "request", "revision", "reviewer", "captures", "verdict", "findings", "restated",
    "refuted", "reconciled", "settled", "preferences", "notes", "uncompared", "inputs",
    "guidance", "named_elements", "plan_lines", made_by_field, "digest",
  ])
  let claimed = o.string("digest")
  let written = json is Object(fields) &&
    ({
      let body = fields.copy()
      body.remove("digest")
      digest(Json::object(body).stringify()) == claimed
    })
  let verdict = match o.get("verdict") {
    Some(v) => Verdict::read(v)
    None => raise @input.BadInput("the review record lacks `verdict`")
  }
  let r = {
    request: o.string("request"),
    revision: o.string("revision"),
    reviewer: o.string("reviewer"),
    captures: digests(o, "captures"),
    verdict,
    findings: FixedArray::from_array(
      o
      .items("findings")
      .mapi((i, f) => {
        judged(f, "the review record's findings[\{i}]", keyed=true)
      }),
    ),
    restated: FixedArray::from_array(
      o
      .items("restated")
      .mapi((i, r) => restated(r, "the review record's restated[\{i}]")),
    ),
    refuted: FixedArray::from_array(
      o
      .items("refuted")
      .mapi((i, r) => refuted(r, "the review record's refuted[\{i}]")),
    ),
    reconciled: FixedArray::from_array(
      o
      .items("reconciled")
      .mapi((i, r) => reconciled(r, "the review record's reconciled[\{i}]")),
    ),
    settled: FixedArray::from_array(
      o
      .items("settled")
      .mapi((i, s) => settled(s, "the review record's settled[\{i}]")),
    ),
    preferences: FixedArray::from_array(
      o
      .items("preferences")
      .mapi((i, p) => preference(p, "the review record's preferences[\{i}]")),
    ),
    notes: FixedArray::from_array(
      o
      .items("notes")
      .mapi((i, f) => judged(f, "the review record's notes[\{i}]", keyed=true)),
    ),
    uncompared: FixedArray::from_array(
      o
      .items("uncompared")
      .mapi((i, u) => uncompared(u, "the review record's uncompared[\{i}]")),
    ),
    inputs: digests(o, "inputs"),
    guidance: digests(o, "guidance"),
    named_elements: digests(o, "named_elements"),
    plan_lines: digests(o, "plan_lines"),
    made_by: o.string_or_none(made_by_field),
    digest: claimed,
  }
  if written {
    { ..r, digest: r.seal(), }
  } else {
    r
  }
}

///|
/// A request read back from its JSON, its digest, its revision and each
/// capture of its scope as a record keeps it (`judged_by`): refused unless
/// it is one, of a digest that matches what it holds but `made_by`.
pub fn Request::read(
  json : Json,
) -> (String, String, Array[(String, String)]) raise @input.InputError {
  guard json is Object(fields) else {
    raise @input.BadInput("the review request is not an object")
  }
  let o = @input.Obj::stamped(json, "the review request", request_kind, 1, [
    "revision", "instructions", "scope", "states", "added", "changed", "removed",
    "historical", "uncovered", "failing", "failed", "left_out", "findings", "corrected",
    "unjudged", "guidance", "rubric", "plan", "shape", "approved", "critiques", "recurring",
    "digest", made_by_field,
  ])
  let claimed = o.string("digest")
  let body = fields.copy()
  body.remove("digest")
  body.remove(made_by_field)
  guard digest(Json::object(body).stringify()) == claimed else {
    raise @input.BadInput(
      "the review request does not match its digest: it was edited after `review request` answered it",
    )
  }
  (claimed, o.string("revision"), judged_by(Json::array(o.items("scope"))))
}

///|
/// One recorded reason a warning may stay.
#derive(Eq, Debug)
pub struct Explanation {
  finding : String
  reason : String
  by : String
}

///|
/// A file of explanations read.
pub fn explanations(json : Json) -> Array[Explanation] raise @input.InputError {
  let o = @input.Obj::stamped(json, "the explanations", explanations_kind, 1, [
    "explanations",
  ])
  o
  .items("explanations")
  .mapi((i, e) => {
    let e = @input.Obj::new(e, "the explanations[\{i}]", [
      "finding", "reason", "by",
    ])
    {
      finding: e.string("finding"),
      reason: e.string("reason"),
      by: e.string("by"),
    }
  })
}

///|
/// Where the independent review stands.
#derive(Eq, Debug)
pub(all) enum Reviewer {
  /// Nothing is in scope: no review is needed.
  NotNeeded
  /// No record was given.
  Missing
  /// The record answers another request: the evidence changed since.
  Stale
  /// The record does not match its digest, or its verdict another request.
  Altered
  /// The verdict leaves a capture of scope unexamined, or a changed capture
  /// uncompared with its approved one in an order; or an upgrade changed
  /// guidance entries since, to be asked again.
  Incomplete
  /// A finding of the verdict cites no entry, an unknown one, or a capture
  /// outside scope.
  Invalid
  /// The record answers this request, whole.
  Done
}

///|
pub impl @help.Table for Reviewer with fn code(self) {
  match self {
    NotNeeded => "not_needed"
    Missing => "missing"
    Stale => "stale"
    Altered => "altered"
    Incomplete => "incomplete"
    Invalid => "invalid"
    Done => "done"
  }
}

///|
pub impl @help.Table for Reviewer with fn help(self) {
  match self {
    NotNeeded =>
      "No capture changed since the base evidence: the earlier review stands."
    Missing =>
      "No review record was given: run `review run` on this request. When the reviewer is unavailable, the change waits; nothing stands in for the review."
    Stale =>
      "The record answers another request: the evidence, the design system, the design plan, the base or the tool's rules changed since. Run `review request` and `review run` again."
    Altered =>
      "The record does not match its digest, or its verdict names another request: it was not written as `review run` wrote it. Run `review run` again."
    Incomplete =>
      "A capture of scope is unexamined, a changed capture is not compared with its approved one in both orders, or an upgrade changed guidance entries (then `review request` again). Run `review run` with `--last` the record: it asks only what is lacking."
    Invalid =>
      "A finding of the verdict cites no catalog entry, an unknown one, or a capture outside scope. Run `review run` again."
    Done => "The record answers this request, every capture of scope examined."
  }
}

///|
/// Every state of the review, in the order the manual lists them.
pub fn Reviewer::all() -> Array[Reviewer] {
  [NotNeeded, Missing, Stale, Altered, Incomplete, Invalid, Done]
}

///|
/// The reviewer's findings of one key as one entry: the fault, with every
/// place it was seen.
#derive(Eq, Debug)
pub struct Seen {
  /// The one the entry is listed as: the first warning, else the first.
  lead : Judged
  /// The others, in their order, each in its own words.
  also : FixedArray[Judged]
}

///|
/// `findings` gathered by key, in the order each key first appears: one
/// reviewer a part names a fault once on each platform its share holds.
fn Seen::gather(findings : FixedArray[Judged]) -> Array[Seen] {
  let by_key : Map[String, Array[Judged]] = Map([])
  for j in findings {
    by_key.get_or_init(j.key(), () => []).push(j)
  }
  by_key
  .values()
  .map(all => {
    let at = all.search_by(j => j.severity == Warning).unwrap_or(0)
    let lead = all.remove(at)
    { lead, also: FixedArray::from_array(all), }
  })
  .collect()
}

///|
/// The lead's JSON with `captures`, each the entry's findings cite, once,
/// and, when there are others, `also`, each with what it says.
impl ToJson for Seen with fn to_json(self) {
  guard ToJson::to_json(self.lead) is Object(o) else { Json::null() }
  let also = []
  for j in self.also {
    guard ToJson::to_json(j) is Object(said) else { continue }
    said.remove("key")
    said.remove("judged_by")
    also.push(Json::object(said))
  }
  o["captures"] = ToJson::to_json(
    once([self.lead.capture, ..self.also.map(j => j.capture)]),
  )
  if !also.is_empty() {
    o["also"] = Json::array(also)
  }
  Json::object(o)
}

///|
/// A warning, the rules' or the reviewer's.
#derive(Eq, Debug)
enum Warned {
  Ruled(Found)
  Judged(Seen)
  /// The approved capture preferred in both orders.
  Compared(Compared)
}

///|
impl ToJson for Warned with fn to_json(self) {
  match self {
    Ruled(found) => ToJson::to_json(found)
    Judged(judged) => ToJson::to_json(judged)
    Compared(compared) => ToJson::to_json(compared)
  }
}

///|
/// What `review check` decided.
#derive(Eq, Debug)
pub struct Outcome {
  request : Request
  reviewer : Reviewer
  why : String
  /// Both versions, when another tide-xcode made the request the record
  /// answers (`Record::other_version`).
  other_version : String?
  errors : FixedArray[Found]
  warnings : FixedArray[(Warned, Explanation?)]
  corrected : FixedArray[String]
  review : FixedArray[Seen]
  /// The rules' findings on the bar, `Review` items the owner weighs: none
  /// blocks.
  bar : FixedArray[Found]
  /// Each changed capture against its approved one; a tie is the owner's.
  compared : FixedArray[Compared]
  /// How often the reviewer's two orders of a pair preferred the same
  /// capture, this run: a judge that follows the order agrees on none.
  orders : Agreement
  unused : FixedArray[String]
}

///|
/// Whether the change passes: no error, every warning explained, the
/// review done or not needed.
pub fn Outcome::pass(self : Outcome) -> Bool {
  self.request.historical.length() == 0 &&
  self.request.uncovered.length() == 0 &&
  self.request.failing.length() == 0 &&
  self.request.failed.length() == 0 &&
  self.request.left_out.length() == 0 &&
  self.errors.length() == 0 &&
  self.warnings.iter().all(w => w.1 is Some(_)) &&
  (self.reviewer == Done || self.reviewer == NotNeeded)
}

///|
/// Each reason the change is blocked, with what to do.
pub fn Outcome::blocking(self : Outcome) -> Array[String] {
  let why = []
  for h in self.request.historical {
    why.push("`\{h.0}` is \{h.1}, or leave it out of this revision's evidence")
  }
  for u in self.request.uncovered {
    why.push(
      "the scenario `\{u.state}` was not drawn on the \{u.host} host: \{u.why}. Correct what ended the app (ADR 0021), then run `evidence` again",
    )
  }
  for f in self.request.failing {
    why.push(
      "the scenario `\{f.state}` fails on the \{f.host} host: \{f.why}. Its capture is not the screen it names: correct the scenario until its capture shows what it expects, then run `evidence` again",
    )
  }
  for f in self.request.failed {
    why.push(
      "\{f.platform.name()} is not covered: its \{f.host} host drew nothing: \{f.why}. Correct what the host's log names, then run `evidence` again",
    )
  }
  for p in self.request.left_out {
    why.push(
      "\{p.name()} was not drawn: this evidence is partial, of the platforms `evidence --platform` named alone. Run `evidence` without `--platform` and review the whole evidence it writes",
    )
  }
  let errors = self.errors.length()
  if errors > 0 {
    why.push(
      "\{errors} error(s): correct each; an explanation does not clear an error",
    )
  }
  let open = self.warnings.iter().filter(w => w.1 is None).count()
  if open > 0 {
    why.push(
      "\{open} open warning(s): correct each, or record an explanation naming its key",
    )
  }
  if self.reviewer != Done && self.reviewer != NotNeeded {
    let versions = self.other_version.map(v => "\{v}: ").unwrap_or("")
    why.push(
      "independent review \{@help.Table::code(self.reviewer)}: \{versions}\{self.why}",
    )
  }
  why
}

///|
pub impl ToJson for Outcome with fn to_json(self) {
  let warnings = self.warnings
    .iter()
    .map(w => {
      let json = ToJson::to_json(w.0)
      guard json is Object(o) else { json }
      match w.1 {
        Some(e) => {
          o["resolution"] = Json::string("explained")
          o["explanation"] = {
            "reason": Json::string(e.reason),
            "by": Json::string(e.by),
          }
        }
        None => o["resolution"] = Json::string("open")
      }
      Json::object(o)
    })
    .collect()
  let json : Map[String, Json] = {
    "status": Json::string(if self.pass() { "pass" } else { "blocked" }),
    "revision": Json::string(self.request.revision),
    "request": Json::string(self.request.digest),
    "scope": ToJson::to_json(self.request.scope.ids()),
    "removed": ToJson::to_json(self.request.scope.removed),
    "historical": historical_json(self.request.historical),
    "reviewer": Json::string(@help.Table::code(self.reviewer)),
    "errors": ToJson::to_json(self.errors),
    "unjudged": ToJson::to_json(self.request.unjudged),
    "warnings": Json::array(warnings),
    "corrected": ToJson::to_json(self.corrected),
    "review": ToJson::to_json(self.review),
    "bar": ToJson::to_json(self.bar),
    "compared": ToJson::to_json(self.compared),
    "order_consistency": ToJson::to_json(self.orders),
    "recurring_critiques": ToJson::to_json(self.request.recurring),
    "unused_explanations": ToJson::to_json(self.unused),
    "blocking": ToJson::to_json(self.blocking()),
  }
  if self.other_version is Some(versions) {
    json["other_version"] = Json::string(versions)
  }
  Json::object(json)
}

///|
/// Where the record `given` stands against `request`, and why, in words.
fn judge(
  request : Request,
  given : Given,
  asked : Array[Comparison],
  answers : Array[Preference?],
  catalog : Array[@design.Entry],
) -> (Reviewer, String) {
  let ids = request.scope.ids()
  if ids.is_empty() {
    return (NotNeeded, "no capture changed")
  }
  let record = match given {
    Recorded(record) => record
    NoRecord =>
      return (
        Missing,
        "no review record: run `review run` on this request; if no reviewer is available, the change waits for one",
      )
    Refusal(fault, fix~) =>
      return (
        Missing,
        "no review record: the file given holds `review run`'s refusal, \{fault}; \{fix}",
      )
  }
  if !record.intact() {
    return (
      Altered,
      "the record is not as `review run` wrote it: run `review run` again",
    )
  }
  let json = ToJson::to_json(request)
  let entries = record.unasked(json, request.digest)
  let unexamined = record.verdict.unexamined(ids)
  guard entries is Some(entries) &&
    (entries.is_empty() || unexamined.is_empty()) else {
    return (
      Stale,
      "the record answers request \{record.request} of revision \{record.revision}, not \{request.digest}: \{record.differs(request)}; run `review request` and `review run` again\{record.older_way(request)}",
    )
  }
  if !entries.is_empty() {
    return (
      Incomplete,
      "nothing of the change differs, but the upgrade changed the guidance of \{entries.join(", ")}: run `review request` again, then `review run --last` with this record on it, which asks only of \{if entries.length() == 1 { "that entry" } else { "those entries" }}, and every other finding stands\{record.older_way(request)}",
    )
  }
  if !unexamined.is_empty() {
    return (
      Incomplete,
      "the reviewer did not examine \{unexamined.join(", ")}: run `review run --last` with this record on the same request, which asks only those",
    )
  }
  let uncompared = unanswered(asked, answers).map(c => c.uncompared().name())
  if !uncompared.is_empty() {
    return (
      Incomplete,
      "the reviewer did not compare \{uncompared.join(", ")} with the approved capture: run `review run --last` with this record on the same request, which asks only those",
    )
  }
  for f in record.verdict.findings {
    if f.guidance.length() == 0 {
      return (
        Invalid,
        "a finding on `\{f.capture}` cites no guidance: run `review run` again",
      )
    }
    for g in f.guidance {
      if @design.find(catalog, g) is None {
        return (
          Invalid,
          "a finding cites `\{g}`, no entry of the catalog: run `review run` again",
        )
      }
    }
    if !ids.contains(f.capture) {
      return (
        Invalid,
        "a finding names `\{f.capture}`, no capture of scope: run `review run` again",
      )
    }
  }
  (Done, "")
}

///|
/// The outcome of the change whose review is `request`: the review record
/// judged against it, each warning matched to an explanation, and what the
/// request's base showed that its evidence no longer does counted corrected.
pub fn check(
  request : Request,
  given : Given,
  explanations : Array[Explanation],
  catalog : Array[@design.Entry],
) -> Outcome {
  let record = if given is Recorded(r) { Some(r) } else { None }
  let asked = request.comparisons(
    notes=record.map(r => Array::from_fixed_array(r.notes)).unwrap_or([]),
  )
  let answers = answered(asked, record)
  let (reviewer, why) = judge(request, given, asked, answers, catalog)
  let used = []
  let explain = (key : String) => {
    match explanations.iter().find_first(e => e.finding == key) {
      Some(e) => {
        used.push(key)
        Some(e)
      }
      None => None
    }
  }
  let errors = request.findings
    .iter()
    .filter(f => f.finding.severity() == Error)
    .collect()
  let bar = []
  let warnings : Array[(Warned, Explanation?)] = []
  for f in request.findings {
    match f.finding.severity() {
      Warning => warnings.push((Ruled(f), explain(f.finding.key())))
      Review => bar.push(f)
      Error => ()
    }
  }
  let review = []
  let settled = []
  if reviewer == Done {
    let record = record.unwrap()
    for seen in Seen::gather(record.findings) {
      match seen.lead.severity {
        Warning => warnings.push((Judged(seen), explain(seen.lead.key())))
        _ => review.push(seen)
      }
    }
    // Each pair's two orders are adjacent, the changed capture first.
    for i = 0; i + 1 < asked.length(); i = i + 2 {
      guard answers[i] is Some(a) && answers[i + 1] is Some(b) else { continue }
      let c = {
        capture: asked[i].capture,
        taste: settle(a.choice(), b.choice()),
        agreed: orders_agree(a, b),
        reasons: [a.reason, b.reason],
      }
      if c.taste == Worse {
        warnings.push((Compared(c), explain(c.key())))
      }
      settled.push(c)
    }
  }
  let corrected = request.corrected.map(f => f.finding.key())
  let unused = explanations
    .filter(e => !used.contains(e.finding))
    .map(e => e.finding)
  {
    request,
    reviewer,
    why,
    other_version: match record {
      Some(record) if !(reviewer is (NotNeeded | Altered)) =>
        record.other_version(request)
      _ => None
    },
    errors: FixedArray::from_array(errors),
    warnings: FixedArray::from_array(warnings),
    corrected: FixedArray::from_array(corrected),
    review: FixedArray::from_array(review),
    bar: FixedArray::from_array(bar),
    compared: FixedArray::from_array(settled),
    orders: {
      pairs: settled.length(),
      agreed: settled.iter().filter(c => c.agreed).count(),
    },
    unused: FixedArray::from_array(unused),
  }
}

///|
/// The digest of the request the verdict answers.
pub fn Verdict::request(self : Verdict) -> String {
  self.request
}
