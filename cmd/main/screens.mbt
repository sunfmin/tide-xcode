///|
/// The help's topic of how shipped apps lay out each kind of screen, in
/// measured numbers: the reference a design plan follows or departs from.
let screens_topic : @help.Topic = @help.Topic::new(
  "screens",
  (
    #|How good shipped apps lay out each kind of screen tide-xcode makes, in measured numbers, with a sentence each on why. Read it before the design plan (`tide-xcode help design`): the plan's `## Reference` names the kind its first screen follows, the numbers it takes, and each departure with its reason.
    #|
    #|## Where the numbers come from
    #|
    #|- The iPhone's: ui-craft by Achref Arabi (<https://github.com/Achref23illi/ui-craft>, commit ecee767, MIT; NOTICE), which measured 4,536 screens of 78 shipped iOS apps on screens 375 to 393 pt wide. Its numbers are restated here in the platform's text styles at the default size (large title 34 pt, title 28, title 2 22, title 3 20, headline and body 17, subheadline 15, footnote 13, caption 12 and 11), and each kind names the apps they were read from. No screenshot of theirs is in this repository.
    #|- The iPad's and the Mac's: the system's own components, measured by tide-xcode's hosts in the captures of the starter and the trials on iOS and macOS 27.2 (an iPhone 6.3-inch window of 393 × 852 pt, a 13-inch iPad's of 1032 × 1376, the Mac window the starter opens at 880 × 560 with its 280 pt sidebar), and what the trials redrew, each named. ui-craft measured iPhones alone.
    #|
    #|## Every kind
    #|
    #|- The first viewport offers five choices at most, the tab bar and Back aside, and one primary action.
    #|- A row carries three things at most: a leading picture or symbol, a title with an optional grey line under it, and one trailing value, control or chevron. A row a `NavigationLink` pushes draws the system's disclosure chevron trailing, and `review check`'s `reference` counts it as a thing: a pushed row with a trailing value carries no leading picture, or the plan's `## Reference` names the departure, `- Departs: its rows carry four things, the picture, the day over its place, the value and the chevron, as Settings' rows do.` Its height follows its class: 44 to 54 pt for one line, 52 to 64 with a second, 60 to 64 led by a 48 pt picture. The starter's inset grouped rows are 52 pt at body, at a 16 pt margin.
    #|- A section's title sits 12 pt over its content (8 for a group's label), and sections 24 to 28 pt apart. One margin an app: 16 pt, or 20 as Apple's own apps (Podcasts' library).
    #|- On a regular-width iPad and the Mac the content decides which side gets the room (`tide-xcode help design`): rows of words in a sidebar, a drawing, a grid or a chart across the window, the item it opens in an inspector of 320 to 480 pt, or a drawing's part in the drawing itself (The opened part of a drawing). The Mac's sidebar rows are 13 pt body on a 30 to 32 pt pitch.
    #|- Where the wide layout has no sidebar (a log, a collection, a plan of a place, a tool of one value, a conversation of one thread), the starter's `Tests/<Name>AppTests/StarterListTests.swift` goes with the sidebar: every one of its tests builds the split view's sidebar or its pane (`ItemListScreen(sidebar:)`, `AppRoot.pane`, `AppRoot.sidebarWidth`, `TickableRow`), its tests of the undo bar, the states and the readable column among them, so none compiles without it. Delete the file whole, with the sidebar (`tide-xcode help design`, `wide`); `ScenarioTests.swift` keeps what any shape keeps (the states on the stack, the window's toolbar and title) and passes unedited, but for a drawing's states and a tool of one value's empty list (both below), and so do the tests of the starter's flows an app keeps, each a file of its own deleted whole with its flow: `EditorTests.swift` (which finds the item an add puts in the list by its id, the one the sample lacks, wherever `save` places it: at the foot as the starter's, or first in a log or a conversation, newest first, so either passes it unedited), `UndoTests.swift` (the undo bar over the content), `RecoveryTests.swift`, and the tick's `TickTests.swift`, which a kind whose items are not ticked (a log, a reference, a tool of one value) deletes with `Item.done` and `toggle` (`tide-xcode help design`). A kind that keeps the sidebar keeps the file: a collection of words, a reference (which deletes or edits tests of it, below), a conversation of several threads.
    #|- Two of that file's tests hold the to-do's sidebar, not every sidebar's. `testARowsWordsStartEveryLineAtOneEdge` builds the to-do's row with its check, `TickableRow(item:inset:toggle:open:)`: an app that drops the check from its rows (`tide-xcode help design`, Layout), and with it `TickableRow`, deletes the test, or puts its own row in the place of `row(_:)`'s, as the test holds a row with no symbol to one edge alone. `testTheSidebarHoldsARowWithNoItems` counts the sidebar's table rows, one an item: a list grouped in `Section`s draws one more for each section's header, so its last line counts `sample.count + sections.count`, the sections the sample falls in. A flat list keeps it unedited.
    #|
    #|- Each kind below holds what its screens must do, with the numbers and the reasons trials measured, and a layout that is its fallback, not its answer. The first screen leads with what only its subject has (`tide-xcode help design`, the signature): a plan of a place already does, as its place is the picture. A kind's layout filled with another subject's words is the same screen any app of the kind could show, and the reviewer is given the shape of such a kind (`review request`'s `shape`) to tell it.
    #|
    #|Why: what a person comes for is seen first and alone; every extra choice in the first view is one more thing to read past.
    #|
    #|## The numbers of a drawing
    #|
    #|Where a drawing's marks stand for numbers the screen writes (a kite as high as the metres of its line, a shaft as deep as it is), it holds AD-228, in the words the reviewer is given: {const:drawing_of_numbers}
    #|
    #|A break read off the capture is a `warning`. So one function places every mark from its number, on one scale, the thing under way and the opened one among them, and what crowds is moved across that scale, never along it. Look at it where numbers crowd: `list-long`, `list-many`, the narrowest display, and the state after the signature interaction.
    #|
    #|## The parts of a drawing
    #|
    #|Where the parts of a drawing open (marks on sand, names beside a mill, motifs on a house), the screen says so at rest, or it is read as a finished illustration with captions. {const:opening_name_sign} The reviewer is told so. The part's picture and its words are one button.
    #|
    #|- iPhone, and iPhone Duo folded: the chevron after every name, at every text size.
    #|- iPad, Mac and iPhone Duo unfolded: the open part keeps its chevron and is ringed too. The window may start with its first part open beside the drawing, as an addition.
    #|- The Mac's pointer and a hover state add to it, never the only sign: a person who has not moved the pointer sees neither.
    #|- Parts with no name in words: one line in the subject's own words where the drawing is bare ("Press the mark you see"), gone after the first press.
    #|
    #|`OpeningName(name: mark.name)`, `TideScene`'s, is that name: its chevron joined to its last word, so that it never starts a line of its own, in the font and the colour around it, VoiceOver reading the name alone, and the name in the face of the app's language. An app that already exists has it after its `upgrade`, and deletes an `OpeningName` of its own, which hides it. A join written by hand, `Text(…) + Text(Image(…))`, loses that face: `tide-xcode help scripts`.
    #|
    #|A part keeps its place, as on the real thing: a person finds it again by where it is, so a press that deals the parts into new rows loses the one they were about to press next.
    #|
    #|- One opened beside it: the same rows, each part at the same place in its row. The drawing as a whole is drawn smaller, or scrolls or pans to the open part.
    #|- One added: it takes a free place, the next one in the last row or a row under it, and moves none. One taken away leaves its place empty where the thing would (the hole a wheel was cut from).
    #|- The arrangement is chosen once, for the width with the inspector closed, and changes only with the window's own size class or the text size, where the parts cannot be read otherwise. `Fit` counts its columns from the room left and from how many items there are, so a drawing in rows takes the one beside it, `Fit(places:…)` (`tide-xcode help layout`). A plain grid of like things is dealt anew, as `Fit` does.
    #|
    #|Why: Tisreo's ten marks on sand (QA trial of 0.1.201), redrawn with each sign and shown to fresh reviewers asked what can be pressed. As built, every answer was a guess. The names in the accent, and the first mark open and ringed beside the others, were each "maybe" in every answer. The chevron after the name was "sure" in every one, on the iPhone, the unfolded Duo and the Mac, and at the default text size the screen still read as a picture. The line was "sure" too, but not for a mark flagged to be left alone.
    #|
    #|## The acts of a drawing
    #|
    #|Where a press on a part of a drawing does something (pours a cup from a bottle, ticks a knot, takes one off a count) rather than opens it, it holds AD-229, in the words the reviewer is given: {const:drawing_of_acts}
    #|
    #|An act with no such words is a `warning`. The sign is one line in the subject's own words that names the part and what a press does, "Press a bottle to pour a cup", in body type, and it reaches every like part at once. It stands by those parts and clear of them, in a place of its own: set as the last of the day's facts it is read as one more of them, and pressed against the first part, as that part's label.
    #|
    #|- It stays after the first press, on every display and at every text size. Without it the screen is the bare drawing again, for the next person and for the same one a week later, and this act changes the data. A line that says a part opens may go: a press there costs nothing.
    #|- Where parts do different things, or there is no room for a line, the act's own word stands on each part ("Pour"), clear of what the drawing measures there (a bottle's level). Not a symbol alone.
    #|- A worded button that acts on the chosen part ("Pour a Cup of Grenadine") says the act as surely, but costs a press to choose, and that a press on a part chooses it has to be said too.
    #|- A thing with both acts: the name keeps the chevron and opens, the picture does the act the line names, each a button of its own. No line, and the chevron alone tells people the picture opens too, so the act is met by accident.
    #|- A control in reach takes the last one back ("Put It Back"), shown once there is one to take back. It is no sign of the act.
    #|- The Mac's pointer, a hover state and VoiceOver's label add to the words, never stand in for them.
    #|
    #|Why: Fresko's nine bottles, which pour when pressed, over names that open (QA trial of 0.1.222), redrawn with each sign on the iPhone and the Mac and shown to fresh reviewers asked what a press on a bottle does, ten a sign. The line and the word were "sure", and right, in all ten. The bare bottles were "maybe" in all ten, each guessing that they might open as the names do; so were they once a cup was poured and only Put It Back was left. A paper cup with a drop, on each bottle, was guessed right and still "maybe" in all ten. With the button, what a press on another bottle does was "maybe" in all ten.
    #|
    #|## What is gone from a drawing
    #|
    #|Where a mark stands for what is not there (a place kept, a piece lost, a day missed, a seat free), it holds AD-230, in the words the reviewer is given: {const:drawing_of_gaps}
    #|
    #|A whole thing drawn there with no such word is a `warning`. Two needs meet in one mark, to be seen and not to be taken for a thing, and brightness serves the first at the cost of the second. So the mark is a lack, and the words carry it:
    #|
    #|- Draw what the thing left: the hole it was hooked in, the pale shape the soot spared, its outline broken. Not its hook, its stand or its box whole, which could lie there themselves, whatever the plan calls it.
    #|- It lacks what the things beside it have: their inner detail, their shine, the shadow they cast. A flat shape may be paler than they are, as a key's place on a sooted wall is.
    #|- Where the screen is about what is left and what is gone, each group says it in words at rest, by its name ("1 of 4 here", "None left"), the count VoiceOver's label already has. A total for the whole screen does not say which.
    #|- Called too faint, it is not made brighter or thicker, nor its outline clearer: make the hole itself plain, and say the count.
    #|
    #|Why: a fly box's empty places (QA trial of 0.1.225) were faint, so a review asked for 3:1. Drawn as whole bright hooks, they were then read as bare hooks still in the box, in 14 remarks of the next three reviews.
    #|
    #|## Where a long drawing opens
    #|
    #|Where a drawing (a ring, a line, a day, a map) is longer than the window and the screen speaks of one place in it (now, the next one, the chosen one), it holds AD-231, in the words the reviewer is given: {const:drawing_opens_at}
    #|
    #|A place the words name and the first view lacks is a `warning`. `list-many` makes the drawing longer than its window, so look there first, on every display: a drawing whole on the iPhone may scroll sideways on the Mac.
    #|
    #|- First ask whether it can be drawn whole, smaller, its names still read and its parts still pressed. Then nothing scrolls.
    #|- Else open it at the place, by the drawing's own geometry: the point `place`, in the drawing's coordinates, goes to the middle of the window, or as near as the ends let it. One anchor does both, the opening and the coming back when the place moves on, along either axis (iOS 17, macOS 14):
    #|
    #|```swift
    #|/// A drawing longer than its window, opened with `place` in the middle.
    #|struct Panned<Content: View>: View {
    #|    let axis: Axis.Set
    #|    let size: CGSize    // The drawing's.
    #|    let window: CGSize  // From a `GeometryReader` round it.
    #|    let place: CGPoint
    #|    @ViewBuilder let content: Content
    #|
    #|    private func share(_ at: CGFloat, _ whole: CGFloat, _ room: CGFloat) -> CGFloat {
    #|        whole > room ? min(max(0, (at - room / 2) / (whole - room)), 1) : 0
    #|    }
    #|
    #|    private var anchor: UnitPoint {
    #|        UnitPoint(x: share(place.x, size.width, window.width), y: share(place.y, size.height, window.height))
    #|    }
    #|
    #|    var body: some View {
    #|        ScrollViewReader { scroll in
    #|            ScrollView(axis) { content.frame(width: size.width, height: size.height).id("drawing") }
    #|                .defaultScrollAnchor(anchor)
    #|                .onChange(of: place) { withAnimation { scroll.scrollTo("drawing", anchor: anchor) } }
    #|        }
    #|    }
    #|}
    #|```
    #|
    #|- The drawing is scrolled to, by its own `id`, never a mark on it: one placed by `.position` is found at the middle of the drawing.
    #|- Where the screen speaks of two places, the one burning and the next, `place` is the point between them.
    #|- The words and the act that speak of it are seen with it. Drawn on the scrolled drawing, they go where the place is, not to the drawing's start; else they stand outside the scroll, docked over or under it.
    #|- `opens_scrolled` leaves such a screen alone when the place is a control whose label starts with the name the words say ("Neem Tree, 540°" for "Neem Tree is at 540°"), and it is in view whole (`tide-xcode help rules-reading`).
    #|
    #|A long list of like rows with nothing on the screen speaking of one further down opens at its top.
    #|
    #|Why: a kiln's ring of twenty-eight chambers (QA trial of 0.1.227) opened at its cold end, under words that named the burning chamber and the next, neither in the picture. Three reviews said so 7 times.
    #|
    #|## The colours of a drawing in dark
    #|
    #|Choose a drawing's dark colours part by part, by what each part is for. Taken down alike, what leads in light sinks into its ground, and no rule says so, as the words stay readable.
    #|
    #|- Name first, from the brief, what the screen is about and what marks its state (the clay that stops the water; the keys at home, and the places of those that are out); then what carries it (the tunnel, the wall); then texture (pebbles, grain, cracks).
    #|- A pale thing keeps its lead: the ground goes down, near black, and it does not go down with it, 3:1 at least against each ground it lies on, and near what it has in light.
    #|- A dark thing on a pale ground (iron on a wall) stays the dark one, its greys and its shine as they are in light. Its ground alone stops at a middle tone, as pale as the words on it allow at 4.5:1, and a lit edge in the light's warm hue tells its shape. Not turned pale, which was read as clay and plaster, nor taken down with its ground, where it goes flat black.
    #|- Two states told in light by opposite tones, dark iron and the pale place of a key that is out, are opposite in dark too: two tones on one side of the ground are read as two of one kind. The pale one is the palest of the drawing and a tone under the words, or it glares.
    #|- An outline, a highlight or a dark part that stood against a pale sky is told anew by a lit edge. One drawn in a surface's or a text's colour turns over with it, a pale outline gone dark: give it a colour of its own.
    #|- Texture stays under all of these, nearer its ground than in light, and so does an edge of what only carries the thing.
    #|- It is still night: a brown hill or a wall lifted to be seen is read as dusk. The light comes from one side, and nothing of the drawing is as bright as the words but what marks the state where it shines of itself, as water does.
    #|- A colour two parts share cannot do both: split it in two of one light value, so light stays as it is. Its new dark goes wherever that part is drawn, the opened part too: a clay lit on the first screen stayed dull once opened.
    #|
    #|Why: a käriz's fallen clay, the one message of its screen, fell from 6.0:1 on the empty tunnel in light to 2.5:1 in dark, no brighter than the pebbles, as clay, pebbles and rubble shared a colour. Recoloured by these words it stands at 8.6:1, and fresh judges chose it for what is told at a glance, as the better picture and as the truer night. On a wall of iron keys they chose the words for the glance alone (ADR 0144).
    #|
    #|## The states of a drawing
    #|
    #|Where the first screen is a drawing of a place or a thing, or a tool's figure is one (a plan of a place, a log, a collection or a reference drawn as one object, words on the object they are kept on, a tool of one value whose figure is the thing itself), its empty, loading and failed states stay in that drawing, at the size and place it has loaded, never a small picture of it in the middle of a blank window. The first thing a new user sees is then the app's strongest screen, and nothing changes ground as loading ends.
    #|
    #|- Empty: the same drawing with nothing in it (the river bend with no traps, the bare stand, the unwoven loom), one sentence and one button, where the content will come. A tool's is the tool at zero instead, no plate on it (A tool of one value, below).
    #|- Loading: the same bare drawing, a short progress line where the empty state's words stand.
    #|- Failed: the bare drawing too, with a sign the empty state lacks, a heading that says it failed, the reason and Try Again: told from empty by the sign and the words, never by a colour alone.
    #|- Where the drawing itself is what is missing (a cave with no survey yet), its ground stays (the turf and the rock, edge to edge) and the words stand on it.
    #|- A list of rows or words, and a grid of separate cells, keep the starter's centred notice (`tide-xcode help layout`), and so do the loading and failure of a tool that is a figure and controls alone, with no drawing of the thing.
    #|
    #|The drawing's size and place come from the window and the text size alone: never from the words, how many lines they run to, or the state. It is for the person's eye, which finds a part of a drawing by where it is: a drawing given the room its words leave is another size with each sentence, and jumps as one comes. The rule holds for every state a person moves between on that screen, by an act of theirs too: an answer kept, a part marked, the next question, the undo bar that comes with a deletion. A part opened in the drawing is a step closer, and drawn so (The opened part of a drawing). Check it in the code:
    #|
    #|- Its frame is a share of the window's height and width, or the whole window behind the words. No `maxHeight: .infinity` or `Spacer` beside words in one stack, no `minHeight` that words can push, and no number of points set aside for words, which a longer sentence or a larger text outgrows.
    #|- One call draws it in every state, with the items or with none, or two that are handed one frame (`figure`, below).
    #|- The window is measured whole, its safe area in it (`window.whole`, below): a bar that comes at the foot, or a large title that shrinks, takes from the room and not from the window.
    #|- Words longer than their room take more where the page scrolls: under the drawing, in the column it heads, or in a room of one height, the rest scrolling in it.
    #|- Words over the drawing push it down by every line they gain. At the accessibility sizes the drawing goes first and the words under it (`under`): how tall they will be is not known while loading. At the other sizes they may head it in a room of one height, a share of the window that holds the longest sample: `ScrollView { words }.scrollBounceBehavior(.basedOnSize).frame(height: window.whole * 0.2)`.
    #|
    #|So the drawing takes no items (`RiverBend(items: [])`) and draws its ground, its banks, its posts without them. It stays whole and recognisable in every state: the words read as lying on it or beside it, never as a piece missing from it. Where they stand follows from what the bare drawing leaves free, in each window it is drawn in:
    #|
    #|- The drawing leaves room (the sky beside a tower, the half where the names will stand, a meadow): the words stand there, where the content will come, with no plate. `beside`.
    #|- The words must cross the drawing (a river from edge to edge, a mat, a door): they lie on a plate, `on`. The plate is a surface of its own, told in light and in dark from every colour of the drawing it touches. Wholly inside the thing, the thing seen all round it, it differs from the thing: white on a woven mat, cream on a blue door in a cream wall. Across the thing's outline it differs from the ground too, never the colour of what lies behind the thing, which cuts a hole in it: a plate of the sky's blue over a windmill left its tower hanging in two pieces. It leaves in view the part that names the thing: a mill's cap and sails, a mat's border.
    #|- Neither holds, as on the iPhone at the accessibility sizes, where the words need the width the thing stands in, or a plate would hide the part that names it: the words go under the drawing in one scrolling column, the whole thing over them at one height, the same loaded. `under`.
    #|
    #|The views gain those of the three the app's windows need, in place of `alone`. In the starter's `Screens.swift` they are the list screen's `content`, loaded or not. A windmill at the leading side, its parts' names at the trailing one, takes two (`beside` is the list screen's parameter at regular width, `tide-xcode help layout`, `typeSize` the environment's `dynamicTypeSize`, and `PartNames` the app's own rows):
    #|
    #|```swift
    #|@ViewBuilder private var content: some View {
    #|    let items = if case .loaded(let items) = list { items } else { [Item]() }
    #|    let mill = Mill(items: items).accessibilityHidden(items.isEmpty)
    #|    if typeSize.isAccessibilitySize && !beside {
    #|        words(items).under(mill, ground: DesignTokens.Colors.millSky)
    #|    } else {
    #|        words(items).beside(mill, room: beside ? 0.36 : 0.48)
    #|    }
    #|}
    #|
    #|/// What stands in the room the drawing leaves, in every state.
    #|@ViewBuilder private func words(_ items: [Item]) -> some View {
    #|    if items.isEmpty { ListStatus(list: list, send: send) } else { PartNames(items: items, send: send) }
    #|}
    #|```
    #|
    #|A river that runs from edge to edge has no room beside it, so a state's words cross the water, on a plate that is neither the water's colour nor the bank's: `ListStatus(list: list, send: send).on(RiverBend(items: []), plate: DesignTokens.Colors.surfaceRow)`, where the loaded screen is `RiverBend(items: items)` alone, to the window's foot as `on` draws it.
    #|
    #|The three, in an `extension View`, each scrolling where the words are taller than the room:
    #|
    #|```swift
    #|/// The words in the room the drawing leaves at its trailing side, `room` of
    #|/// the window's width: no line of the drawing runs there, so no plate.
    #|func beside(_ drawing: some View, room: CGFloat) -> some View {
    #|    GeometryReader { window in
    #|        ViewThatFits(in: .vertical) {
    #|            self
    #|            ScrollView { self.frame(maxWidth: .infinity) }
    #|        }
    #|        .frame(width: window.size.width * room)
    #|        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .trailing)
    #|    }
    #|    .background { drawing.ignoresSafeArea(edges: .bottom) }
    #|}
    #|
    #|/// A state's words across the bare drawing, on a plate told from all it
    #|/// touches. `height` is the drawing's where it takes part of the window:
    #|/// words taller than that run on under it, and it stays as it is.
    #|func on(_ drawing: some View, plate: Color, height: CGFloat? = nil) -> some View {
    #|    let words = padding(.vertical, DesignTokens.Spacing.m)
    #|        .background(plate, in: RoundedRectangle(cornerRadius: DesignTokens.Spacing.m))
    #|        .frame(maxWidth: ItemDetailScreen.readable)
    #|        .padding(DesignTokens.Spacing.m)
    #|    return ViewThatFits(in: .vertical) {
    #|        words
    #|        ScrollView { words.frame(maxWidth: .infinity) }
    #|    }
    #|    .frame(maxWidth: .infinity, minHeight: height, maxHeight: .infinity)
    #|    .background(alignment: .top) {
    #|        drawing.accessibilityHidden(true).frame(height: height).ignoresSafeArea(edges: height == nil ? .bottom : [])
    #|    }
    #|}
    #|
    #|/// The words under the whole drawing, in one column that scrolls: its
    #|/// height is a share of the window's, whatever they say. `ground` is the
    #|/// drawing's own, so the words stand on no second one.
    #|func under(_ drawing: some View, ground: Color) -> some View {
    #|    GeometryReader { window in
    #|        ScrollView {
    #|            VStack(spacing: 0) {
    #|                drawing.frame(height: window.whole * 0.3)
    #|                padding(.vertical, DesignTokens.Spacing.m).frame(maxWidth: .infinity)
    #|            }
    #|        }
    #|    }
    #|    .background { ground.ignoresSafeArea() }
    #|}
    #|```
    #|
    #|`whole` is what they measure the window by:
    #|
    #|```swift
    #|extension GeometryProxy {
    #|    /// The window's height, the same whatever bar comes at its foot and
    #|    /// however far its title has shrunk.
    #|    var whole: CGFloat { size.height + safeAreaInsets.top + safeAreaInsets.bottom }
    #|}
    #|```
    #|
    #|`ground` goes on under the bar as this windmill's sky does once loaded; where the loaded drawing stops at the bar, `under` takes `.ignoresSafeArea(edges: [.horizontal, .bottom])`. `room` is measured on the loaded drawing: from the thing's trailing edge to the window's. A sail or a branch that reaches into it is a line through the words, so take less, or cross on a plate. Look at each state's capture in light and in dark, at both text sizes, before the review: the thing is told at a glance, and nothing of it seems cut off.
    #|
    #|Where the drawing takes part of the window (a tool's figure: the upper half of the iPhone, one half of the Mac's window), the plate lies on it in the frame it has loaded, never over the whole window, or the drawing jumps in size as loading ends. The list screen draws it in one place in every state, the rest of the window bare until the content comes:
    #|
    #|```swift
    #|@ViewBuilder private func figure(height: CGFloat?) -> some View {
    #|    if case .loaded(let items) = list {
    #|        Mat(items: items).frame(height: height)
    #|    } else {
    #|        ListStatus(list: list, send: send).on(Mat(items: []), plate: DesignTokens.Colors.surfaceRow, height: height)
    #|    }
    #|}
    #|```
    #|
    #|In the phone's column, a `ScrollView` of the figure over the value and its control, it is `figure(height: room.whole * 0.38)`, `room` a `GeometryReader`'s around the scroll view: one height, loaded or not. Words that need more (a long reason) run on under the drawing, the column scrolling; at the accessibility sizes, where their plate would hide the thing, they go `under` it. Beside the value it is `figure(height: nil).frame(width: room.size.width / 2)`: it fills its half, and words taller than that scroll on it.
    #|
    #|A drawing that reaches one side of the window reaches the other as well. iPhone Duo keeps a column at the display's right edge for the system's bars, out of the safe area (`tide-xcode help layout`), and a ground that stops there is a hard cut beside a blank strip. So the drawing draws its ground (the mat, a hill, water, a cord, a table) on under that column, behind its things; its things, the words and the controls stay in the safe area. The line is the drawing's own, so the loaded one and the bare one take it alike, over the whole window or its upper part:
    #|
    #|```swift
    #|struct Mat: View {
    #|    let items: [Item]
    #|    /// An item is open in an inspector beside it.
    #|    var inspected = false
    #|
    #|    var body: some View {
    #|        Tins(items: items)
    #|            .frame(maxWidth: .infinity, maxHeight: .infinity)
    #|            .background { Weave().ignoresSafeArea(edges: inspected ? .leading : .horizontal) }
    #|    }
    #|}
    #|```
    #|
    #|`.horizontal`, as the column is at the right in either writing direction. A drawing that holds the leading half stops at the content beside it, line or no line, and one in a card or with margins has no use for it. An open inspector ends the ground at its edge: it takes its width as the trailing safe area, and a ground that ignores that runs under its glass. At the top it stops at the bar, whose title then reads on the bar's own ground. Never a color given bare, `.background(DesignTokens.Colors.surfaceRow)`: that ignores every safe area edge, the bar's and the inspector's among them. A door's blue given so stood behind the bar's title (3.66:1) and coloured the iPad's whole inspector (2.65:1). A plain fill takes the line as a pattern does, `.background { DesignTokens.Colors.surfaceRow.ignoresSafeArea(edges: inspected ? .leading : .horizontal) }`, with no `.clipped()` after it, which cuts it at the safe area again.
    #|
    #|`notice` takes its `symbol` as a `String?` and has this body, as a `ContentUnavailableView` takes the whole window and a state's plate is as tall as its words:
    #|
    #|```swift
    #|VStack(spacing: DesignTokens.Spacing.s) {
    #|    if let symbol {
    #|        Image(systemName: symbol).font(.largeTitle).foregroundStyle(DesignTokens.Colors.textPrimary).accessibilityHidden(true)
    #|    }
    #|    title.font(.title2.bold()).foregroundStyle(DesignTokens.Colors.textPrimary)
    #|    description.foregroundStyle(DesignTokens.Colors.textSecondary).semantic(id)
    #|    action(button.0, button.1, button.2).padding(.top, DesignTokens.Spacing.s)
    #|}
    #|.multilineTextAlignment(.center)
    #|.padding(.horizontal, DesignTokens.Spacing.m)
    #|```
    #|
    #|In its `body` the empty case is a notice with no sign, in the app's own words (a tool draws itself at zero, so there the case goes), and the loading case drops its `.frame(maxWidth: .infinity, maxHeight: .infinity)`, which would stretch the plate over the drawing; the failed case stays:
    #|
    #|```swift
    #|case .loaded(let items) where items.isEmpty:
    #|    notice(nil, Text("No Traps Set", bundle: .module), Text("Set the first where the bend slows.", bundle: .module),
    #|           id: StarterID.empty, button: (Text(StarterWord.addItem), StarterID.addFirst, .add))
    #|```
    #|
    #|The loaded drawing and the bare one are laid out in one room: the bare one takes the size it is offered, as a `Canvas` or a `GeometryReader` does, where a stack of a fixed height runs under the title, and the parts of a tall one shrink with it, no row of the loaded one's least height holding it open. `on` and `beside` fill it to the window's foot, as a loaded drawing that takes `.ignoresSafeArea(edges: .bottom)` does; drop that line where the loaded one stops at the safe area. The colour the words stand on, the plate's or, with none, the drawing's own there, is a token of the design system, and `contrast` in it declares `text.primary` and `text.secondary` on it. Where the content will come somewhere else than the middle, the alignment of the last `.frame` puts the words there.
    #|
    #|Two of the starter's tests hold a to-do's states alone in the middle of a blank stack, and an app whose states stay in its drawing, a tool of one value with one too, deletes both: `testTheStackCentresAFailure` and `testTheStackCentresAnEmptyListAsAFailure`. The rest of `ScenarioTests.swift` passes unedited, its two tests of a wrapped loading message among them: they draw `ListStatus` without the drawing.
    #|
    #|## A log
    #|
    #|Entries in time, newest first: nights slept, sets swum, a well's water, a diary. The first screen leads with the subject's own picture of its latest state and its trend: a well's water drawn against its depth and the pump's foot, a rain gauge's tube, a creel's tally board, a practice calendar of the days played. What only this subject has is the lead; a figure and the rows serve it. Drawn as one object (a well, a cord with a knot an entry), its states are that object, bare (The states of a drawing, above).
    #|
    $|The fallback, for a subject with no picture of its own, is \{@review.Kind::Log.shape().unwrap()}. It is the shape any log takes filled in with other words, and the reviewer is given it: a first screen that is only it is a `review` under AD-148, any app could show it, whatever the plan calls its signature. Three log trials of four drew it, a rain gauge's millimetres, a practice's hours and a creel's lobsters alike (QA trials of 0.1.145, 0.1.153 and 0.1.169); the one remembered drew a stone well, its water at 2.81 m (0.1.162).
    #|
    #|What holds whatever leads: the latest or the period's figure, where one is shown, in title 2 to title (22 to 28 pt) bold with tabular digits; a chart, where one is drawn, the screen's width and 150 to 250 pt tall, with no grid lines; the entries as rows of their day and their value, trailing and tabular, the day leading with no picture before it where the row is pushed, its chevron the third thing (Every kind), on a 44 to 52 pt pitch (CARROT Weather's days on 49; Acorns, Coinbase). Colour is for meaning alone: up or down, the selected range.
    #|
    #|A range, where the log has one, is SwiftUI's `Picker`, segmented at `.controlSize(.extraLarge)` on iOS and iPadOS and tinted `.secondary` on the Mac, and a menu at the accessibility sizes, tinted `accent`:
    #|
    #|```swift
    #|@Environment(\.dynamicTypeSize) private var typeSize
    #|
    #|let picker = Picker(selection: $range) {
    #|    ForEach(Span.allCases) { Text($0.name, bundle: .module).tag($0) }
    #|} label: { Text("Range", bundle: .module) }
    #|if typeSize.isAccessibilitySize {
    #|    picker.pickerStyle(.menu).tint(DesignTokens.Colors.accent)
    #|} else {
    #|    picker.pickerStyle(.segmented)
    #|        #if os(iOS)
    #|        .controlSize(.extraLarge)
    #|        #else
    #|        .tint(.secondary)
    #|        #endif
    #|}
    #|```
    #|
    #|Why each: the system's segmented control is 32 pt tall, and `review check` warns its segments `target_size`, "smaller than 44 pt on iPadOS", on every capture holding the log, at both text sizes (18 warnings, QA trial of 0.1.128); `.extraLarge` makes them 44 pt. At accessibility3 the segments keep their small text while every other text doubles, so the range becomes the hardest text to read on the screen (AD-074); the menu's label grows with the rest. Left to the List, the menu takes the selection's tint, `accent.fill`, 2.85:1 on a dark row, a `contrast` error: it is tinted `accent`, never the selection's `accent.fill`. The Mac draws the selected segment filled with the tint under white words, and under `AppRoot`'s `.tint(DesignTokens.Colors.accent)` that fill is the accent's dark value, made to read as text on a dark ground and so too pale under white: the starter's `#64B0FF` about 2.3:1, a plum's `#E69DC2` 2.10:1, a `contrast` error on every dark Mac capture holding the log (QA trial of 0.1.153), which no pair of the design system covers, so `tokens check` passes it. Tinted `accent.fill` it passes, but the reviewer finds the solid segment the most saturated thing on the page, outweighing Log Session, the one primary action (AD-224). Tinted `.secondary` the Mac draws it grey, whatever the accent: white on `#5F5F5F` in light, 6.39:1, near-black on `#BFBFBF` in dark, 11.15:1, and no `contrast` error under the starter's accent or the plum (macOS 27.2 host); the page keeps one tinted control.
    #|
    #|A chart's axis labels are each a `Text` given the format, never the format given to `AxisValueLabel`:
    #|
    #|```swift
    #|.chartXAxis {
    #|    AxisMarks(values: .automatic(desiredCount: 4)) { value in
    #|        AxisGridLine(); AxisTick()
    #|        AxisValueLabel {
    #|            if let day = value.as(Date.self) { Text(day, format: .dateTime.day().month(.abbreviated)) }
    #|        }.foregroundStyle(DesignTokens.Colors.textSecondary)
    #|    }
    #|}
    #|```
    #|
    #|Why: `AxisValueLabel(format:)` formats in the process's locale, `Locale.current`, while a `Text` formats in the view's, `\.locale`. A host draws every variant in one process whose locale is the host's, so the Serbian captures of a log read "May 4" under "субота, 30. мај" (QA trial of 0.1.139), which a Serbian device, its process Serbian, would not show; each capture in another language than the host's names it among its approximations, and the reviewer reads it there. Drawn as a `Text`, the axis reads "4. мај" in the capture and on the device alike. The Y axis's numbers are drawn the same way, `Text(amount, format: .number)`.
    #|
    #|Wide: the lead, the subject's picture or the chart, takes the window's width and grows taller with it, the rows under it; the opened entry in an inspector. No sidebar, so `StarterListTests.swift` goes with the sidebar (Every kind). Why: a log is read as its latest entry and its trend; the rows are there to correct one.
    #|
    #|## A collection
    #|
    #|Things a person owns or keeps: books, pots, jars, plants. On the iPhone a grid of two columns, 160 to 167 pt cells with 8 pt between them where they read as one grid (12 to 16 as separate cards), each picture at its own ratio (a cover's, 4:5, 3:4, square) and its name in subheadline or footnote with one grey caption line under it (Apple Podcasts' library: 161 pt squares, 12 apart, at a 20 pt margin; Apple Books, Pinterest, Kitchen Stories). Drawn as one object instead (a stand of bangles, a chest of quilts), its states are that object, bare (The states of a drawing, above).
    #|
    #|Wide: the cells grow before their count, up to two or three times the phone's (help design's `Fit`): Thota's eighteen pots five to a row of 190 pt on the 13-inch iPad. No sidebar, so `StarterListTests.swift` goes with the sidebar (Every kind). Why: what is kept is recognised by its picture faster than by its name, and one geometry a screen lets the eye run down it.
    #|
    #|## A collection of words
    #|
    #|Things known by their names more than their pictures, and a thing of parts: songs, a pantry's staples, a bike's parts, a kit, an instrument's strings. On the iPhone rows led by a picture or symbol, 60 to 64 pt with a grey line under the name (Apple Music's 48 pt art on a 56 pt pitch); the symbol may carry the thing's own state (a part's wear as a ring, a string's age). The one thing to act on first may stand over the rows as a figure, in an element of its own or alone in the list's first section, at least 1.3 times the rows' height or in a larger type (a part due to be replaced).
    #|
    #|The first screen may instead lead with what only the subject has: a thing of parts drawn whole, its parts marked on it (as Swurd drew its barge on the iPad, QA trial of 0.1.164), or the place where the things are kept (a yard of vats sunk in the earth, a rack, a shelf), each thing a mark on it, its rows under it or in the pane; its states are then that drawing with no mark on it (The states of a drawing, above).
    #|
    $|The fallback, for a subject whose rows are its own form, is \{@review.Kind::Words.shape().unwrap()}. It is the shape any collection of words takes filled in with other words, whatever is drawn in the card, and the reviewer is given it: a first screen that is only it is a `review` under AD-148, unless the plan's `## Reference` says why a list is that subject's own form (a songbook read down by title) and the reason holds. Three trials of the kind in a row drew it, a knife's blade, a bell with a cracked stay and an indigo vat's liquor in the card (QA trials of 0.1.156, 0.1.173 and 0.1.179).
    #|
    #|Wide: the rows keep the starter's sidebar, the opened thing in the pane. Why: what is known by its name is found by reading down one column, and a thing of parts is read as which part needs a hand next.
    #|
    #|## A plan of a place
    #|
    #|Where things stand: a terrace's pots, a garden's beds, a hall's seats, a route. The place fills the screen edge to edge; its things are marks on it labelled in footnote bold, its controls 40 to 56 pt discs at one edge, and the opened thing rises as a sheet that stops at about a third, a half and the whole (Google Maps, Uber, Flighty, komoot). A one-line key, if any, over the place, as Thota's. Empty, loading or failed, the place stays, edge to edge with nothing on it (The states of a drawing, above).
    #|
    #|Wide: the place takes the whole window, the opened thing in the place itself, drawn closer (The opened part of a drawing), or in an inspector beside it, never in a sidebar. `StarterListTests.swift` goes with the sidebar (Every kind). Why: where a thing is, is the content; a list of the same things says less and takes the same room.
    #|
    #|## A reference
    #|
    #|Entries looked up and read: recipes, birds, a glossary, articles. On the iPhone rows of a title in subheadline to body, three lines at most, and a thumbnail always trailing at one size (84 to 109 pt wide: the stack's, measured on the iPhone; the sidebar's is below), so the titles make one column; a byline or time in caption (Apple News, The Athletic). The opened entry is text at body, its column no wider than about 80 characters (AD-169), at a 20 pt margin, 24 to 38 for long reading (Apple Books' reader at 38, Bear). Drawn as one object instead (a house front whose parts are the entries), its states are that object, bare (The states of a drawing, above).
    #|
    #|Wide: the entries in a sidebar of words, the opened entry in the wide pane, the row's thumbnail 44 pt square in the sidebar: in the starter's 280 pt sidebar on the 13-inch iPad an 84 pt one beside a 16 pt margin and gap leaves the title about 150 pt, where a 17 pt name as "Black peppercorns" wraps, and 44 pt keeps it on one line (Rekado, 88 px of 560 at 2×, `list-loaded/ipad-13-light-en-large.png`); on the Mac the same 44 pt in its 280 pt sidebar beside a 13 pt title and its grey line, the rows on a 60 pt pitch, two of the Mac's 30 to 32 pt one-line rows (Rekado, `list-loaded/mac-light-en-large.png`). The opened entry's text is held to its readable column; the first entry opened beside the list, so the pane is never empty for a reader: `AppRoot.opened(in:)`'s return ends with `?? state.items.first`, and the starter's `testTheEmptyPaneBesideTheListSaysNoItemSelected` is deleted (`tide-xcode help design`, the pane). Its rows of a title, a grey line and a trailing thumbnail drop the check, so `testARowsWordsStartEveryLineAtOneEdge` is deleted with `TickableRow`, or builds the reference's row (Every kind); entries grouped in sections, as a handbook's index, edit `testTheSidebarHoldsARowWithNoItems`'s count to `sample.count + sections.count` (Every kind). A legend under the sidebar's drawing and a row of the opened entry naming its key in the same words (`Dry` in the legend, Monsoon `Dry` in the pane) are two facts: name the value in the legend's words, as `repeated_text` reads a pane's row value against the sidebar (`tide-xcode help {const:repeated_text_topic}`). Why: a reference is read, so the line's length decides more than the window's width.
    #|
    #|## A tool of one value
    #|
    #|A timer, a counter, a tuner, a level. One readout is the screen: 28 to 48 pt bold tabular for a time running beside other things, up to about 100 pt for a countdown read across a room (Dropset), a few things besides it: its control as a 40 to 72 pt disc, its state, the next step. The ground may carry the state, light for work and dark for rest, so it reads from a distance (Dropset, Nike Training Club).
    #|
    #|Its empty state is the tool itself, the readout at zero with its control, never a notice in the middle of the screen: a counter with no orders yet still counts, as Dropset's timer reads its full time before a set. The items it keeps besides (presets, past readings, orders waiting) are none, and say so in a line under the control. So `ItemListScreen(list: .loaded([]))` draws the readout from the top of the screen, and the starter's `testTheStackCentresAnEmptyListAsAFailure`, which holds the to-do's empty state centred where the failure's notice is, is deleted. Its loading and failure go by what the first screen is: where the figure is a drawing of the thing (tins on a mat, the tub, the metronome), they stay in that drawing, in the frame it has loaded (The states of a drawing, above), and `testTheStackCentresAFailure` is deleted too; where it is a figure and controls alone, they keep the starter's centred notice, and that test. The rest of `ScenarioTests.swift` passes unedited.
    #|
    #|Wide: on a regular-width iPad and in the Mac's window, never the phone's column scaled up: the figure (the subject's drawing: the metronome, the tub, the dial) and the value with its control stand side by side, each about half the width, the figure growing with the window's height (Takt, its metronome left and its value and controls right, 35% of the 13-inch iPad's tiles inked). The day's other things the tool keeps (the other batches, the presets, the past readings) are a real column or shelf under the two or beside them, at a readable size, each a row or card at body type with its own small drawing, never a strip of 40 pt glyphs, and they run to the window's edge or scroll. So the content spans about two thirds of the window's width or more and leaves no lower half bare: Kumys, its one tub centred over three tiny tubs, inked 22% of the window and Sele, its tie-line over a timer, 16%. A subject whose form is one column (a level's bubble, a single tuning needle) says why in the plan's `## Reference`, a `Departs:` line naming the iPad's window, and keeps the readout centred, growing with the window's height. On the Mac the window opens about the size of the two side by side, as a list's may, yet no narrower than that content's least plus the inspector's `min` where its item opens in the inspector, `AppRoot.least` the same sum (`tide-xcode help design`, `wide`): a 420 pt figure and value beside the 320 pt inspector open at 740 pt or more. A window kept the readout's size opens its item in a sheet instead. No sidebar, so `StarterListTests.swift` goes with the sidebar (Every kind). The concepts' sketches are drawn on the iPad's and the Mac's first display too (`tide-xcode help design`, Concepts), so this shape is judged at the width it ships at. Why: a value glanced at from arm's length is one number, large, and the room the wide window adds is for its figure beside it and the rest of the day, not for ground.
    #|
    #|## A conversation
    #|
    #|Two voices in turn: messages, an interview, questions to someone and their answers, a phrase exchange. On the iPhone the thread is the screen, read top to bottom and opened at its latest turn, the next turn's field docked at the foot as a pill 40 to 44 pt tall with a 24 to 44 pt send disc. Each voice keeps one side: the person holding the phone, or the one asking, trailing, in the tint or a light grey; the other leading, in grey, led by a 28 pt avatar and its name in caption 10 to 12 over the first of a run where more than two speak (X's and Superlist's messages, blue trailing and grey leading; Sora). A bubble is as wide as its words and at most about three quarters of the column (Superlist's 290 of 393 pt, at a 16 pt margin), its corners 16 to 18 pt, 12 pt inside, its text subheadline; a voice's turns in a row 4 to 5 pt apart; the time in caption 11, inside the bubble or under the run. Where one voice is what is read (the answer, the interviewee), it may drop its bubble: plain subheadline on a 23 to 24 pt line across the column at a 16 pt margin, the question alone in a bubble (Google Gemini, Claude, ChatGPT). A trailing bubble in the tint takes `accent.fill` under white words, the other voice's bubbles grey, and the reviewer is told it is the voice's side, not a second meaning of the accent (AD-159): it judges only its words' contrast on that fill.
    #|
    #|The docked field is the platform's own: on iOS UIKit's `UITextView`, which wraps the draft and grows with it, at least as tall as its pill, as Messages' does, Send at the foot of its last line; on the Mac AppKit's one-line `NSTextField`; beside a send button framed 44 pt or more round its disc:
    #|
    #|```swift
    #|struct Composer: View {
    #|    /// Send's disc and the body's line, each grown with the text size.
    #|    @ScaledMetric(relativeTo: .body) private var disc: CGFloat = 32
    #|    @ScaledMetric(relativeTo: .body) private var line: CGFloat = 22
    #|    @Binding var draft: String
    #|    let send: () -> Void
    #|    @Environment(\.locale) private var locale
    #|
    #|    /// In the view's locale, which a plain `String(localized:)` does not take.
    #|    private var prompt: String {
    #|        String(localized: LocalizedStringResource("Reply", locale: locale, bundle: .atURL(Bundle.module.bundleURL)))
    #|    }
    #|
    #|    var body: some View {
    #|        HStack(alignment: Self.foot, spacing: 4) {
    #|            ComposerField(prompt: prompt, text: $draft, send: send)
    #|                .accessibilityLabel(prompt)
    #|            Button(action: send) {
    #|                Image(systemName: "arrow.up.circle.fill").font(.system(size: min(disc, 48)))
    #|                    .frame(width: min(disc, 48) + 12, height: max(44, line + 22)).contentShape(Rectangle())
    #|            }
    #|            .buttonStyle(.plain)
    #|            .foregroundStyle(DesignTokens.Colors.accent)
    #|            .accessibilityLabel(Text("Send", bundle: .module))
    #|        }
    #|        .padding(.leading, DesignTokens.Spacing.m)
    #|        .background {
    #|            // Half of one line's 44 pt, whatever the lines: a capsule's ends grow with them and cut Send's corner.
    #|            let shape = RoundedRectangle(cornerRadius: 22)
    #|            shape.fill(DesignTokens.Colors.surfaceRow).overlay { shape.strokeBorder(.separator) }
    #|        }
    #|        .padding(.horizontal, DesignTokens.Spacing.m)
    #|        .padding(.vertical, DesignTokens.Spacing.s)
    #|    }
    #|
    #|    /// Send at the foot of the draft's last line on iOS; level with the Mac's one line.
    #|    #if os(iOS)
    #|    private static let foot = VerticalAlignment.bottom
    #|    #else
    #|    private static let foot = VerticalAlignment.center
    #|    #endif
    #|}
    #|
    #|struct ComposerField {
    #|    let prompt: String
    #|    @Binding var text: String
    #|    let send: () -> Void
    #|
    #|    @MainActor func makeCoordinator() -> Coordinator { Coordinator(self) }
    #|
    #|    @MainActor final class Coordinator: NSObject {
    #|        var parent: ComposerField
    #|        init(_ parent: ComposerField) { self.parent = parent }
    #|    }
    #|}
    #|
    #|#if os(iOS)
    #|/// A text view that wraps its draft, its prompt a label of its own shown while it is empty.
    #|final class ReplyView: UITextView {
    #|    let prompt = UILabel()
    #|
    #|    override func layoutSubviews() {
    #|        super.layoutSubviews()
    #|        prompt.frame = bounds.inset(by: textContainerInset)
    #|    }
    #|}
    #|
    #|extension ComposerField: UIViewRepresentable {
    #|    func makeUIView(context: Context) -> ReplyView {
    #|        let field = ReplyView()
    #|        field.font = .preferredFont(forTextStyle: .body)
    #|        field.adjustsFontForContentSizeCategory = true
    #|        field.backgroundColor = .clear
    #|        field.isScrollEnabled = false
    #|        field.textContainerInset = UIEdgeInsets(top: 11, left: 0, bottom: 11, right: 0)
    #|        field.textContainer.lineFragmentPadding = 0
    #|        field.returnKeyType = .send
    #|        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    #|        field.delegate = context.coordinator
    #|        field.prompt.font = field.font
    #|        field.prompt.adjustsFontForContentSizeCategory = true
    #|        field.prompt.numberOfLines = 0
    #|        field.prompt.textColor = UIColor(DesignTokens.Colors.textSecondary)
    #|        field.addSubview(field.prompt)
    #|        return field
    #|    }
    #|
    #|    func updateUIView(_ field: ReplyView, context: Context) {
    #|        context.coordinator.parent = self
    #|        if field.text != text { field.text = text }
    #|        field.prompt.text = prompt
    #|        field.prompt.isHidden = !text.isEmpty
    #|    }
    #|
    #|    /// The draft's height at the width offered, wrapped, and never under the pill's 44 pt.
    #|    func sizeThatFits(_ proposal: ProposedViewSize, uiView field: ReplyView, context: Context) -> CGSize? {
    #|        let width = proposal.width ?? 200
    #|        let fit = field.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude))
    #|        let prompt = field.prompt.isHidden ? 0 : field.prompt.sizeThatFits(CGSize(width: width, height: .greatestFiniteMagnitude)).height + 22
    #|        return CGSize(width: width, height: max(44, fit.height, prompt))
    #|    }
    #|}
    #|
    #|extension ComposerField.Coordinator: UITextViewDelegate {
    #|    func textViewDidChange(_ field: UITextView) { parent.text = field.text }
    #|    func textView(_ field: UITextView, shouldChangeTextIn range: NSRange, replacementText text: String) -> Bool {
    #|        guard text == "\n" else { return true }
    #|        parent.send()
    #|        return false
    #|    }
    #|}
    #|#else
    #|extension ComposerField: NSViewRepresentable {
    #|    func makeNSView(context: Context) -> NSTextField {
    #|        let field = NSTextField()
    #|        field.isBordered = false
    #|        field.drawsBackground = false
    #|        field.focusRingType = .none
    #|        field.font = .preferredFont(forTextStyle: .body)
    #|        field.cell?.isScrollable = true
    #|        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
    #|        field.delegate = context.coordinator
    #|        return field
    #|    }
    #|
    #|    func updateNSView(_ field: NSTextField, context: Context) {
    #|        context.coordinator.parent = self
    #|        if field.stringValue != text { field.stringValue = text }
    #|        field.placeholderString = prompt
    #|    }
    #|
    #|    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSTextField, context: Context) -> CGSize? {
    #|        CGSize(width: proposal.width ?? 200, height: 20)
    #|    }
    #|}
    #|
    #|extension ComposerField.Coordinator: NSTextFieldDelegate {
    #|    func controlTextDidChange(_ note: Notification) {
    #|        if let field = note.object as? NSTextField { parent.text = field.stringValue }
    #|    }
    #|    func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
    #|        guard command == #selector(NSResponder.insertNewline(_:)) else { return false }
    #|        parent.send()
    #|        return true
    #|    }
    #|}
    #|#endif
    #|```
    #|
    #|Why UIKit's: SwiftUI's `TextField` is laid out at its own line, 22 pt at the large size, whatever frame, padding or pill is given it, and a tap on the pill around it lands on SwiftUI's hosting view, which no host can tell from a pill that ignores it. `review check` measures the field UIKit lays out, so the SwiftUI composer warns `target_size`, "smaller than 44 pt on iPadOS", on every capture of the thread (8 warnings, QA trial of 0.1.147, two revisions of frames that changed nothing); `ComposerField` is the pill's height, 44 pt, or its draft's lines where they are taller, and passes (iOS 27.2). Why a `UITextView` that wraps, not a one-line `UITextField`: a reply is a sentence, read back before it is sent, and a one-line field cuts a draft longer than its pill to what fits ("Queen to h5. M…" at accessibility3, "…to you…" at the large size), which the reviewer warns AD-074 (QA trial of 0.1.176) and `truncated` marks on the thread's docked reply. `isScrollEnabled = false` makes the text view as tall as its lines, which `sizeThatFits` answers at the width it is offered; the `HStack`'s `.bottom` keeps Send at the foot of the last line, and its frame, as tall as a field of one line, keeps its disc level with that line at every text size; the disc grows with the text, to 48 pt, as one left at 32 beside a 40 pt prompt is warned (AD-031); the `.separator` edge shows the field on a dark ground of the app's own, where `surface.row` is close to 1:1 (AD-026); the prompt is a label of the text view's own, as a text view has none, shown while the draft is empty, which the host reads as the field's `prompt`; Return sends. Send's `.contentShape(Rectangle())` makes its whole frame the target: without it a plain button is its 32 pt disc, and warns the same. macOS measures a field by the height it is laid out at, not its control size: SwiftUI's plain `TextField` is its line, 16 pt, under the Mac's 20 whatever `.frame` is given it, and VoiceOver reads no name for it outside a `Form`; `ComposerField` answers 20 pt in `sizeThatFits`, and is named by SwiftUI's `.accessibilityLabel`, as one set on the `NSTextField` is lost under `.semantic` (macOS 27.3). The prompt is looked up in the view's `\.locale`: `String(localized:)` alone takes the process's language, and every other locale's capture would read "Reply", a `localized` error on iOS and iPadOS. On iOS it is drawn in `text.secondary`, as UIKit's own grey for it is 1.7:1, a `contrast` error. Give the field the ID the thread declares for it in `semantics`, and Send its own (`.semantic`).
    #|
    #|A list of threads, where there are several, gives each one row of words, never its bubbles: a 34 to 40 pt avatar, the other voice's name in subheadline semibold with the time in caption trailing, and the last turn in one or two grey footnote lines (`.lineLimit(2)`, its ellipsis on its last line no cut to `truncated`), on a 64 to 85 pt pitch (Claude's chats on 64, Linear's inbox on 68, Gmail's on 85). An app of one thread (questions to one person) has no list: its thread is the first screen.
    #|
    #|Wide: several threads keep the starter's sidebar, a row of the name and the last turn under it in grey each, held to two lines as in the list (`.lineLimit(2)`: one held to a single line is cut there, and `truncated` marks it), and the open thread fills the pane, the latest opened so the pane is never empty; its bubbles keep their three quarters of the readable column (AD-169), not of the window. One thread takes the window's width, held to its readable column and centred: the starter's `ItemDetailScreen.readable`, 552 pt, whose body text at its 16 pt margin (`Spacing.m`) holds 80 characters a line at the Mac's 13 pt, the most `readable_width` allows; a column of your own is at most that. With one thread there is no sidebar, so `StarterListTests.swift` goes with the sidebar (Every kind). The window is the thread, so on the Mac its title is the thread's, the other voice's name, in every state, a turn open in the inspector or not: a turn has no title of its own, and its day in the title drops the thread's name and says again the caption under its bubble (AD-097, `repeated_text`). `AppRoot.windowTitle(in:)` answers `state.items.first.map(name)`, and the starter's title test, which reads that function, passes unedited. Bubbles are never drawn in a sidebar. On the Mac too the thread's reply field and its Send are docked at the window's foot, under the latest turn, as Messages docks its own: they are the thread's next turn, the one control a Mac window keeps at its bottom edge, and the reviewer is told so (AD-019, AD-184); anything else there, a button that is not Send, a bar of commands, a status of more than a small fact, still breaks those entries. The opened thread declares its reply field in `semantics`, so a scenario expects it (`.shows`) and a flow finds it: one `field` after every turn, only its Send after it, its label the prompt or the draft. `ScenarioTests.swift` reads that as the next turn docked at the foot and passes unedited; a field among the turns, a second one, or one holding the item's own words is an editor inline, which an opened item never is (An opened item, below). Why: a conversation is read as who said what, in turn; the side names the voice before a word is read, and a bubble's width is its line's length.
    #|
    #|## An opened item
    #|
    #|One thing, opened from any kind above, to be read. Its title once, in title 3 or title 2, as text, on the Mac the window's: the window is titled by it, so the pane or inspector reading it carries no title of its own (ADR 0090), and on iOS the page's heading, its bar taking the name once that has scrolled out (`PageHeading` in the starter's `Screens.swift`); its properties as rows of 40 to 57 pt, a 16 to 20 pt symbol leading, label and value: its facts, its state, its history, more than its row shows; its actions in the bar, not in the content (Todoist, Linear, Cron, Superlist). Editing waits behind Edit in the bar or in a sheet, which holds the fields (Contacts, Reminders' details, Notes). Its picture, where it has one, first and at its own ratio.
    #|
    #|A property row is the starter's `PropertyRow`, in `Screens.swift`, a row of its detail's grouped `Form`:
    #|
    #|```swift
    #|PropertyRow(id: RideID.ridden, label: Text("Ridden", bundle: .module), symbol: "road.lanes") {
    #|    Text("\(item.ridden) km", bundle: .module)
    #|        .monospacedDigit()
    #|}
    #|```
    #|
    #|The value stands trailing on its label's line where both fit whole. One too long for that ("madder, undyed, walnut" on an iPhone or in an inspector) starts under the label's words, at their edge: SwiftUI's `LabeledContent` starts it under the symbol, left of every label above it, a reviewer's warning, AD-010 (QA trial of 0.1.187), and no label style reaches it, as the value is outside the label. At the accessibility sizes the symbol stands over the label and the value under it. VoiceOver reads the label, then its value. `id` is its semantic ID, which the row gives its value and a scenario may scroll to; `.semantic` on the row would name both texts by it.
    #|
    #|Its label is in the starter's `WrappingLabelStyle`, as any row's `Label` is: below the accessibility sizes the symbols share one column, so rows of `house`, `moon.stars` and `mountain.2` start their words at one edge (AD-010). Left to the system, iOS wraps a `Label`'s title back under its icon, its second line starting left of the title's frame, so a label of two words ("Hīkinga Whakamutunga", Last Lift in te reo Māori) reads in its frame as a word broken inside, the `truncated` warning at accessibility3 (QA trial of 0.1.175, iPad).
    #|
    #|`PropertyRow` draws its value in `text.secondary`: the system's grey, `secondaryLabel`, which a `LabeledContent` gives its value, `review check` measured at 3.98:1 on the iPhone's rows and 3.43:1 on the iPad's pane (`#7C7C81` on white), below the 4.50:1 it asks, a `contrast` error on every value (QA trial of 0.1.127). `text.secondary` is 4.5:1 and more on every surface, light and dark, the sidebar's glass among them, as the starter's plan says of quiet text. A value that warns (worn, overdue) sets the app's colour for it on its own `Text`, held to the same 4.5:1.
    #|
    #|Its icon is `text.secondary` too: left alone it takes the starter's root tint, the accent, and the root's tint marks what can be pressed; a fact is read, not pressed, so an accent icon on it is decoration, the `review check` warning AD-159 on every row (QA trial of 0.1.130).
    #|
    #|A quiet second button in the content (Start Again, once the work its prominent one did is done) is words on the row's own ground, `.buttonStyle(.borderless)`, its whole row the target:
    #|
    #|```swift
    #|Button { send(.startAgain(id: item.id)) } label: {
    #|    Text("Start Again", bundle: .module)
    #|        .frame(maxWidth: .infinity, minHeight: DesignTokens.Controls.minimumTarget)
    #|        .contentShape(Rectangle())
    #|}
    #|.buttonStyle(.borderless)
    #|```
    #|
    #|Not `.bordered` in the accent: it fills with a wash of its own tint, a ground no pair of the design system covers, so `tokens check` passes what `review check`'s `contrast` fails. In light, in an iPad's inspector (iPadOS 27.3), an accent of `#96371A` reads 3.92:1 on its bordered button (`#C8BABD`), an error, and 5.10:1 borderless on the row (`#D3D7E1`); the starter's `#0A5FCC` reads 3.26:1 and 4.14:1. So an accent under 6.5:1 on white is under 4.5:1 on that row too, and has the second form, below. In dark, and in the Mac's inspector (macOS 27.3), both accents pass in both styles, 4.93:1 the least; borderless reads the higher in each.
    #|
    #|Under 6.5:1, the button is `.bordered` in the text's own color, the system's grey capsule saying it is pressed:
    #|
    #|```swift
    #|Button { send(.setAside(id: item.id)) } label: {
    #|    Text("Set Aside", bundle: .module)
    #|        .frame(maxWidth: .infinity)
    #|}
    #|.buttonStyle(.bordered)
    #|.controlSize(.large)
    #|.tint(DesignTokens.Colors.textPrimary)
    #|```
    #|
    #|Not borderless in `textPrimary`: with no fill and no tint, it reads as one more line of the note above it, a reviewer's warning, AD-145 (QA trial of 0.1.192, iPad). Bordered, in an inspector, its words read 11.5:1 in light and 9.9:1 in dark on the iPad, 15.3:1 and 12.8:1 on the Mac (27.3), and its fill is the system's, which `off_token` does not judge.
    #|
    #|Wide: beside its list in the split view's pane, or in an inspector beside a drawing; on the Mac grouped rows at most 552 pt wide (`ItemDetailScreen.readable`), labels beside values in one column (AD-168, AD-170). At an accessibility size iOS stacks a row's value under its label; `review check` still reads the two as one row (`repeated_text`). Why: an item is opened to be read; it should show what its row could not, and say each thing once.
    #|
    #|## The opened part of a drawing
    #|
    #|Where the first screen is a drawing (a plan of a place, a collection or a log drawn as one object, a tool's figure), a part of it opens in the drawing, not in a panel of rows beside it: on the iPad and the Mac the drawing comes closer round the part until it takes the window, on the same ground, drawn in the detail the size now holds, each fact written where it is true. The panel of rows stays for collections of words, references and logs that are lists, and for a concept whose `Opens:` gives a reason for it.
    #|
    #|- A height stands at its height on the scale, a size along a tape under the thing, a thread's name at its spool, whose it is on a tag tied to it. A step of how it is done carries a number, the same number on the picture where it is done. What the act would change is drawn dashed where it would be, the button beside it.
    #|- Every fact, note and act the panel would hold is there, once. A colour that means one thing on the first screen (what is late, what may be cut) means it here, and tints no other button.
    #|- The other parts are out of view, so the way back to the whole drawing is always in it: Close on the iPad, 44 pt; on the Mac one button at the toolbar's leading end, named for the drawing (Back to the Shop), in the toolbar only while a part is open, and its command in the View menu in every state, disabled with none open (below). There is no inspector, so no Hide Inspector. The window's title is the part's name, so the Mac's drawing carries neither the name nor Close.
    #|- The Mac's window is wider than tall: the drawing takes the leading part, the words that do not fit on it a column beside it, on the drawing's own ground.
    #|- At the accessibility sizes no word stays on the drawing: it is a picture with none of its words, whole, a third of the window, at the head of one scrolling column: the name, the state, the act, how it is done, the other facts. A step's number may stay on the picture.
    #|- The drawing is hidden from VoiceOver. The words read in the order seen, the name first, as a header; a number and its unit are one element, a leader line none.
    #|- On the iPhone it is a pushed page, in that one column; it was not measured there.
    #|
    #|The Mac's way back, in the root's one toolbar, `opened` being the part open, and in `TideStarter.commands`:
    #|
    #|```swift
    #|.toolbar {
    #|    if opened != nil {
    #|        ToolbarItem(placement: .navigation) {
    #|            Button { send(.back) } label: {
    #|                Label { Text("Back to the Shop", bundle: .module) } icon: { Image(systemName: "chevron.backward") }
    #|            }
    #|            .keyboardShortcut(.cancelAction)
    #|            .help(Text("Back to the Shop", bundle: .module))
    #|        }
    #|    }
    #|    // Only where the toolbar holds nothing else: it keeps the bar.
    #|    if #available(macOS 26.0, *) {
    #|        ToolbarSpacer(.flexible)
    #|    } else {
    #|        ToolbarItem { Color.clear.frame(width: 1, height: 1).accessibilityHidden(true) }
    #|    }
    #|}
    #|
    #|CommandGroup(after: .sidebar) {
    #|    Button { send(.back) } label: { Text("Back to the Shop", bundle: .module) }
    #|        .keyboardShortcut("[")
    #|        .disabled(state.path.isEmpty)
    #|}
    #|```
    #|
    #|`.cancelAction` is Escape, so Escape closes the part while the button is there. Why not in every state, as Hide Inspector is: that one is a toggle of a panel of this window, while a back button returns to the level above (AD-042), and on the first screen there is none. The title moves 36 pt aside as the button comes, from 106 to 142 pt, as it does when the system's own `NavigationStack` pushes a page (macOS 27.3), and its words change at the same moment: leave it so, with nothing to hold its place. The spacer is for a window whose toolbar holds nothing else (no +): with no item it has no toolbar, and as the button comes its title bar grows from 32 to 52 pt and the window by 52. The spacer draws nothing, where a clear item in its place draws a sliver of glass at the window's edge (macOS 27.3); below macOS 26, which has no spacer, the clear item stands in for it, not run there. Any other toolbar item stays in every state, disabled where it cannot act: the starter's `testEveryScenariosWindowIsTitledByWhatItShowsUnderOneToolbar` allows this one to come with the part, in every part or in none, never as the toolbar's only item, and no other.
    #|
    #|What the parts share is said once, for all of them:
    #|
    #|- A step is an entry of a list in the model, its sentence and where it is done, in the order it is done; what warns or explains is the `note`, which carries no number. Never split a note at its full stops: "Damp flour cakes in the corner" became step 2, and a step to be done first stood second.
    #|- A step's number stands on the picture where the step is done and nowhere else, in every part, with a line to the place where the hand goes, unless it stands on it. Where that is off the part (the door a key opens, its latch, the bar behind it), draw that place too: as much as holds it, in the part's own materials, light and finish, the part still the larger and clear of it. A place left out has its step's number in the words alone, never on another place.
    #|- A part with one step has no number, in the words or on the picture, where the part itself says the place (turning a key). Where it could be one of several (which of a hoist's two chains, the hatch of a chute), its 1 stays, with its line.
    #|- Where a step is done is a fact of the sample, beside its sentence, and `nil` for a place not drawn: never a default, which sends the step to a place it is not about.
    #|- What is to be brought is drawn beside its word for every part, or for none: one drawing a kind, not a part.
    #|
    #|Have them drawn by a fresh `tide-xcode reviewer` call, given the Brief, the winning concept, the first screen's capture by its path, every part of the sample with its facts, its acts and what is true of it (late, begun, done), where the hand goes in each step, the rules above, the words of The numbers of a drawing, the types, colours and drawing code, the deployment targets (`Color.mix` is iOS 18's), what a sketch's call is told of a `GeometryReader` and a `Canvas` (`tide-xcode help concepts`, Sketch them), and none of your own detail screen; it answers `{"swift": "<the file>"}`. A call given one part details that one and scales the first screen's marks up for the others, so ask for each in the detail the size holds: parts of one kind (lace wheels, rows of hops) by one routine from data, parts that differ (a mill's gears, a shop's things) by a drawing each. One call held seven that differ, in 342 and 361 s, where one part took about 200 s; build the rest meanwhile. With more, or where a part comes out poorer than the others, a call a part, at once: each is given that file, its capture and its one part, and answers a file with that part's drawing and its numbers' places, which the first file calls; what is brought is one more call. Six parts and what is brought took 234 s so. More than seven were not measured.
    #|
    #|Look at every part opened, in one draft on one variant, before the evidence: beside `scenarios` a list `opened`, a scenario a part (`"opened-\(item.id)"`, its state that part opened on the sample), and `scenarios` ending `] + opened }`; then `tide-xcode evidence . --scenario opened-<id> --scenario opened-<id> … --variant iPadOS,1032x1376,light,en,large`, each part named (seven took 21 to 30 s). On each: is it as full as the fullest, does each number end where its step is done, is what is brought drawn, is nothing cut or colliding. Then a second call is given the file with captures at the largest text size, in dark and on the Mac, of the part with the most on it and of the one least like it, for what breaks there (182 to 255 s), its dark by The colours of a drawing in dark.
    #|
    #|Then delete `opened`, and keep a second part in the evidence beside `detail`: `detail-other`, the part least like the first that the sample has (not due where the first is late, a note where it has none, another kind of thing), as a part with one button more or a longer word breaks where the others hold, and the review sees only what is captured. It adds one scenario's captures: 12 on an iPad and a Mac in two locales, 32 on an iPhone, an iPhone Duo and an iPad. The rest stay with your draft.
    #|
    #|Why: three apps' opened parts (a shop at high water, a windmill, a lace cloth), each drawn three ways with the same facts, were compared by fresh calls that knew no author, in both orders, three rounds, twice over, the second time with the panels' pictures redrawn as fully. The part opened in its drawing was chosen every time, both as serving the task better and as belonging to its app. The panel on the app's own ground, less the facts the drawing shows, was chosen over the plain panel as belonging, but in two apps of three served the task worse: a fact left out was missed. So give the panel, where you keep it, the app's own ground (`.scrollContentBackground(.hidden)` and the ground behind it), and leave all its facts in.
    #|
    #|## A form
    #|
    #|Settings, a new entry, a choice of several. Grouped rows of 44 to 54 pt at body, a value or switch trailing, group labels in grey 8 pt over their rows, the destructive row last (Gmail's settings at 44.6, Substack's at 54). A composer shows one field at a time, its input large, Cancel leading and the one primary action trailing (X), here enabled at rest where the apps measured grey it until valid (AD-196). On the Mac labels beside their values in one column, 20 pt from the window's edge and 8 between related controls (AD-183).
    #|
    #|A field whose name is not drawn, on every platform:
    #|
    #|```swift
    #|TextField(text: $line, prompt: Text("How was it?", bundle: .module), axis: .vertical) { EmptyView() }
    #|    .labelsHidden()
    #|    .accessibilityLabel(Text("Your Line", bundle: .module))
    #|```
    #|
    #|Its name is its `.accessibilityLabel` and nowhere else. Why: in a Mac's `Form` SwiftUI joins a title `.labelsHidden()` hides to the label, and VoiceOver reads "Your Line, Your Line" (macOS 27.3); with the title alone, iOS gives a vertical field no name, a `label` error. Keep `.labelsHidden()`: without it the Mac's form sets the words at the trailing edge.
    #|
    #|Wide: a form keeps its width, at most 552 pt on the Mac (`ItemDetailScreen.readable`), and the window or the sheet holding it opens to it. Why: a form is filled one value at a time, so its rows are alike and the eye goes down one column.
  ),
)
