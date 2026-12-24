///|
/// Each rule `tide-xcode` decides from the evidence alone.
#derive(Eq, Debug)
pub(all) enum Rule {
  /// Text below the contrast it needs against its background.
  Contrast
  /// An element a person acts on, with no name VoiceOver reads.
  Label
  /// Text the locale's strings lack.
  Localized
  /// A screen and state lacking a variant the design system requires.
  Coverage
  /// Text cut off.
  Truncated
  /// An element wider than its window, past a side edge nothing scrolls to.
  PastEdge
  /// A screen that opens scrolled, a control out of sight above its view.
  OpensScrolled
  /// Words an opaque drawing of the app's covers.
  Covered
  /// Texts drawn over each other.
  Overlapping
  /// Text the same size at the default and an accessibility text size.
  Scaling
  /// A control smaller than the platform's minimum target.
  Target
  /// An image neither hidden from VoiceOver nor described.
  ImageLabel
  /// A rendered color that is no token of the design system.
  Token
  /// The same visible text more than once on a screen.
  Repeated
  /// A form with no prominent action, too many, or one disabled at rest.
  Primary
  /// A Mac window stacking levels in one full-width column, no sidebar.
  MacNavigation
  /// A Mac screen's actions in its content, none in its toolbar.
  MacToolbar
  /// The system's title bar as a band over a Mac app's own ground.
  MacTitleBar
  /// iOS type sizes or 44 pt targets on the Mac.
  MacSizing
  /// A text field or a text column wider than a readable width.
  Readable
  /// A card nested in a card, or any card shell inside a Mac window.
  Card
  /// More than one background system on a screen.
  Backgrounds
  /// Spacing off the design system's scale, or edges nearly aligned.
  Spacing
  /// More than five text sizes on a screen, or a title not the largest.
  TypeScale
  /// A script that reads small drawn on the Mac at the size Latin is.
  ScriptSize
  /// Sample content that reads as developer text.
  Sample
  /// A sentence of the starter's, about its to-do list, left in the app.
  StarterWords
  /// A list of many items its screen holds whole.
  ManyFits
  /// A chart whose plot draws nothing but its axes and grid.
  ChartEmpty
  /// The bar: the first thing under the first screen's bar a plain list.
  RecordList
  /// The bar: an opened item more fields and controls than what it shows.
  FormDetail
  /// The bar: three or more rows led by the same mark.
  LeadingMarks
  /// The bar: more text styles on a screen than a hierarchy needs.
  TypeStyles
  /// The first screen off a number of the kind the plan's Reference
  /// follows, with no departure named.
  Referenced
}

///|
/// Every rule, in the order the manual lists them.
pub fn Rule::all() -> Array[Rule] {
  [
    Contrast,
    Label,
    Localized,
    Coverage,
    Truncated,
    PastEdge,
    OpensScrolled,
    Covered,
    Overlapping,
    Scaling,
    Target,
    ImageLabel,
    Token,
    Repeated,
    Primary,
    MacNavigation,
    MacToolbar,
    MacTitleBar,
    MacSizing,
    Readable,
    Card,
    Backgrounds,
    Spacing,
    TypeScale,
    ScriptSize,
    Sample,
    StarterWords,
    ManyFits,
    ChartEmpty,
    RecordList,
    FormDetail,
    LeadingMarks,
    TypeStyles,
    Referenced,
  ]
}

///|
/// A topic of the help on the rules' fine points, one page read whole: the
/// rules a reader comes for together (ADR 0113). Its code is its name.
#derive(Eq)
pub(all) enum RuleTopic {
  Reading
  Controls
  Style
  Content
}

///|
/// Every topic, in the order the manual lists them.
pub fn RuleTopic::all() -> Array[RuleTopic] {
  [Reading, Controls, Style, Content]
}

///|
pub impl @help.Table for RuleTopic with fn code(self) {
  match self {
    Reading => "rules-reading"
    Controls => "rules-controls"
    Style => "rules-style"
    Content => "rules-content"
  }
}

///|
pub impl @help.Table for RuleTopic with fn help(self) {
  let holds = match self {
    Reading =>
      "whether what a screen draws can be read: contrast, cut, covered and scaled text, names for VoiceOver, locales and the captures they need"
    Controls =>
      "what a person acts on: a control's size, a form and its action, a Mac window's navigation and toolbar"
    Style =>
      "how a screen is drawn: colors, cards, backgrounds, spacing and type"
    Content =>
      "what a screen shows: repeated and sample text, charts, how much a list holds and what the first screen opens on"
  }
  let codes = self.rules().map(rule => "`\{@help.Table::code(rule)}`")
  "The rules on \{holds}. They are \{codes.join(", ")}."
}

///|
/// The rules whose fine points the topic holds, in the manual's order.
pub fn RuleTopic::rules(self : RuleTopic) -> Array[Rule] {
  Rule::all().filter(rule => rule.topic() == self)
}

///|
/// The one topic that holds the rule's fine points.
pub fn Rule::topic(self : Rule) -> RuleTopic {
  match self {
    Contrast
    | Label
    | Localized
    | Coverage
    | Truncated
    | PastEdge
    | OpensScrolled
    | Covered
    | Overlapping
    | Scaling
    | ImageLabel
    | ScriptSize => Reading
    Target
    | Primary
    | MacNavigation
    | MacToolbar
    | MacSizing
    | Readable
    | FormDetail => Controls
    Token
    | Card
    | Backgrounds
    | MacTitleBar
    | Spacing
    | TypeScale
    | LeadingMarks
    | TypeStyles => Style
    Repeated
    | Sample
    | StarterWords
    | ManyFits
    | ChartEmpty
    | RecordList
    | Referenced => Content
  }
}

///|
/// The severity of the rule's findings.
pub fn Rule::severity(self : Rule) -> @design.Severity {
  match self {
    Contrast | Label | Localized | Coverage => Error
    RecordList | FormDetail | LeadingMarks | TypeStyles | Referenced => Review
    _ => Warning
  }
}

///|
/// The catalog entries the rule rests on.
fn Rule::guidance(self : Rule) -> FixedArray[String] {
  match self {
    Contrast => ["AD-075"]
    Label => ["AD-082"]
    Localized => ["AD-097", "AD-122"]
    Coverage => ["AD-024", "AD-074", "AD-122"]
    Truncated | PastEdge => ["AD-074", "AD-124"]
    OpensScrolled => ["AD-009"]
    Covered => ["AD-013", "AD-187"]
    Overlapping => ["AD-013", "AD-074"]
    Scaling => ["AD-074", "AD-121"]
    Target => ["AD-068", "AD-069", "AD-070", "AD-175"]
    ImageLabel => ["AD-083", "AD-084"]
    Token => ["AD-021", "AD-022", "AD-159", "AD-182"]
    Repeated => ["AD-143", "AD-144"]
    Primary => ["AD-196", "AD-145", "AD-173"]
    MacNavigation => ["AD-166", "AD-176"]
    MacToolbar => ["AD-166", "AD-173"]
    MacTitleBar => ["AD-171"]
    MacSizing => ["AD-175"]
    Readable => ["AD-168", "AD-169"]
    Card => ["AD-170", "AD-161", "AD-150"]
    Backgrounds => ["AD-162", "AD-171"]
    Spacing => ["AD-151", "AD-183"]
    TypeScale => ["AD-151", "AD-144"]
    ScriptSize => ["AD-072", "AD-073", "AD-027"]
    Sample => ["AD-188", "AD-191"]
    StarterWords => ["AD-193", "AD-194", "AD-191"]
    ManyFits => ["AD-190"]
    ChartEmpty => ["AD-148"]
    RecordList => ["AD-220"]
    FormDetail => ["AD-227", "AD-147"]
    LeadingMarks => ["AD-222", "AD-150"]
    TypeStyles => ["AD-151", "AD-144"]
    Referenced => ["AD-145"]
  }
}

///|
pub impl @help.Table for Rule with fn code(self) {
  match self {
    Contrast => "contrast"
    Label => "label"
    Localized => "localized"
    Coverage => "coverage"
    Truncated => "truncated"
    PastEdge => "past_edge"
    OpensScrolled => "opens_scrolled"
    Covered => "covered"
    Overlapping => "overlap"
    Scaling => "text_scaling"
    Target => "target_size"
    ImageLabel => "image_label"
    Token => "off_token"
    Repeated => "repeated_text"
    Primary => "primary_action"
    MacNavigation => "mac_navigation"
    MacToolbar => "mac_toolbar"
    MacTitleBar => "mac_title_bar"
    MacSizing => "mac_sizing"
    Readable => "readable_width"
    Card => "card"
    Backgrounds => "backgrounds"
    Spacing => "spacing"
    TypeScale => "type_scale"
    ScriptSize => "script_size"
    Sample => "sample_content"
    StarterWords => "starter_words"
    ManyFits => "many_fits"
    ChartEmpty => "chart_empty"
    RecordList => "record_list"
    FormDetail => "form_detail"
    LeadingMarks => "leading_marks"
    TypeStyles => "type_styles"
    Referenced => "reference"
  }
}

///|
pub impl @help.Table for Rule with fn help(self) {
  match self {
    Contrast =>
      "Error. Visible, enabled text, a control's label and an empty field's `prompt` among it, whose `foreground` on `background` is below 4.5:1, or 3:1 at 18 pt and above or bold (AD-075). A text that runs onto a drawing, its last word on a pale shape of a `Canvas`, is judged on the ground it shows least on. Texts joined into one element, a step's number on its disc and its sentence beside it, are each judged on their own ground, the faintest named. A Mac window's title, semibold 15 pt, needs 4.5:1 (`help layout`, a dark ground). Hidden and disabled elements are not judged. Not judged either, and counted under `unjudged`: text whose color its host could not tell from the pixels (a control that is an icon or a picture, a `Canvas` or an image whatever its label says, where a caption beside the picture is judged; a Mac's switch or graphical `DatePicker`, text over a picture whose ground its host cannot tell, or a part of which is in the text's own color, text partly under a bar, text that scrolls under a bar or its scroll edge to the window's edge, or with no bar of the app's under the scroll edge iOS blurs at the status bar, wholly or partly (a turn of a conversation opened at its latest, under an iPhone's status bar or a Mac's toolbar; one the app draws sharp there, in no scroll view or with `.scrollEdgeEffectHidden()`, is judged), a row scrolled under words that do not scroll with it, as those of a bar the app insets, words more than half cut by the edge of a view that clips them, as a sideways row's at its room's `.clipped()`, or scrolled under an iPhone's or iPad's sidebar's or inspector's glass), and no text more than half behind what does not scroll with it, as a section header under the ground of a bar the app insets at a list's foot (the starter's undo bar): the host leaves it out of the elements, as one scrolled off, so no rule reads it; one less hidden is judged on its part shown, text of no known size between 3:1 and 4.5:1, small text `measured` up to \{smoothed * 100.0}% under what it needs, as smoothed edges measure small text that much fainter, the section headers of a Mac's sidebar, which macOS itself draws at about 2.1:1, and the text a Swift Charts `Chart` draws, its axis labels and annotations, which no host reads as an element: each `chart` is counted, and its text judged only in the image (Swift Charts' own axis grey is under 4.5:1 in light; draw it in a color token). A control's words are judged by their own color, on the fill or `Canvas` they are drawn on (an answer's bubble), a gradient's at the place they stand, whatever shapes it draws beside them, or picture (a `Canvas`, an image) hangs over its edge, never by words another element draws over it; where one draws no text of SwiftUI's, as a wrapped AppKit or UIKit view, shapes may be read as words, and go in a `Canvas`. A stock section header or footer of a List or Form on iOS and iPadOS is judged, and in light fails: iOS's own grey is under 4.5:1 on the grouped background (a header's 3.6 to 3.9:1), and the app sets another. Draw each in a color token that reads there, as the starter's `text.secondary` does: `Section { … } header: { Text(…).foregroundStyle(DesignTokens.Colors.textSecondary) }`. So is an empty field's prompt there, and fails: iOS's own is about 1.7:1 in light and 2.5:1 in dark. Draw it in a token too, on iOS and iPadOS alone, `prompt: Text(…).foregroundStyle(DesignTokens.Colors.textSecondary)`: on macOS a prompt given a color leaves the caret's side of the field, and its host reads no prompt, so none is judged or counted there. A `contrast` message names the element, and one of no semantic id, its host's (its role numbered, `text-5`, which stands for other texts in other captures), by its words too, its first capture's (`text-5` \"160 km\" is …); then what it measured: the text's color on what it is drawn on, each as `#RRGGBB` and, where they draw it, the design system's tokens of its role: the text by those declared a foreground, its ground by those declared a background (a `contrast` pair's `background`, or a `surface.*`), every one that shares the value (#8E8E93 (`text.faint`) on #FFFFFF (`surface.base`, `surface.row`)), never the white of words on an accent as a row's, then the ratio, the one it needs and the capture it was read in. One finding stands for the element in every capture it fails in, listed under its captures; its message gives the first's reading, so change the color it names and capture again."
    Label =>
      "Error. A visible `button`, `link`, `toggle`, `text_field`, `slider`, `radio`, `tab`, `menu`, `picker` or `back` with no `label` (AD-082). A stock control's `part` (a stepper's arrow or half, a scroller's, the switch of an iOS `Toggle`) carries its control's name: unnamed, its control is. A field whose name is not drawn: the form `tide-xcode help screens` gives, under A form."
    Localized =>
      "Error. Visible text the evidence marks `localized: false`: the locale's strings lack it (`check` names each such key and where the sources use it), or it is a title (`navigation-title`) or an empty field's `prompt`, drawn in the source language though the locale's strings have it (a Mac's prompt is not read: look at the image), or it holds inside it, as a whole word run, the source words of a string the locale has in other words (`passed_over`, which the message names: a word a view looked up as a `String`, `String(localized:)`, which resolves in the process's language, and drew in a translated sentence; draw it as a `Text` interpolated into the `Text`), or it is, or holds between punctuation, the source words of a sample text the sample catalog has in other words there, in its label where it has no text (`passed_over` too: a word the reducer looked up, which the fixtures keep, `help project`). Text marked `verbatim` (a name, a number the user typed) is not judged, nor is text that reads the same in two locales. So is CLDR's month `M04` (`help project`; AD-097, AD-122)."
    Coverage =>
      "Error. A screen and state in scope lacking a capture in `light` or `dark`, in one of the design system's locales, or at one of its text sizes on iOS and iPadOS, macOS having no Dynamic Type (AD-024, AD-074, AD-122)."
    Truncated =>
      "Warning. An element the host marks `truncated` (cut) or `broken` (a word broken inside): its words do not fit the width it is drawn in. On iOS and iPadOS eight things are looked at: the value a menu `Picker` draws, cut with an ellipsis (`Ev…hs`); a `text` of one line whose words are wider than its frame and which draws an ellipsis (`Κατασκευασ…`, a `LabeledContent`'s label beside its value); a line a `button`'s, a `link`'s or a `toggle`'s label draws, ending in an ellipsis its `label` does not hold (`Take Off the S…`); a `text`, or any of the texts a `button`'s, a `link`'s or a `toggle`'s label joins (a grid cell's name and its cadence, each in the cell's width), broken inside a word (`La/st/do/ne`, `ಮೆಣಸಿನಕಾ/ಯಿ`), in the font it draws where `.accessibilityLabel` names the control, in its frame's width or in the narrower one it is drawn in on several lines (a bar's `Editar`, its 44 pt frame wide enough, drawn `Edita/r` in its capsule), hyphenated by the system or not (`Us-/tad`), and where the edge of the window or of a scroll view cuts a control, in the lines in view, as one wrapped between its words is not (a `Label`'s title iOS wraps back under its icon, left of its frame, among them), nor a stock control's or a symbol's, nor a label a control says and does not draw (an icon-only button's); a `text_field` of a vertical axis held to one line its value is wider than, which draws no mark; and a thread's docked reply (`primary_action`'s: the capture's one field, at the window's foot, its send level with it) of one line, a `UITextField`, whose draft is wider than it, as a reply is read back before it is sent (`Queen to h5. M…`); a bar's title at rest, large or inline, drawn with an ellipsis (`December 20…`); and an empty field's one-line `prompt` drawn with one, whichever its axis. A title or a prompt iOS tightens or shrinks until it is whole is not marked. No other cut is marked (the last of several lines, a text alone in its Form row, a typed value in any other field of one line, which scrolls), nor one in a `Stepper`'s label, whose texts iOS gives no element: they are only in its halves' `label`, so a word broken there is in no evidence. On macOS, where a `List` row sets each of its texts to one line but one given `.lineLimit(nil)`, two are: a `text` of one line whose words are wider than its frame and which draws an ellipsis; and the one element a row is, a `button` whose label combines its texts (`.accessibilityElement(children: .combine)`), where a line it draws ends in an ellipsis its `label` does not hold, read in each text it draws. A Mac window's title too long for its bar, which macOS ends in an ellipsis, is marked too, and is a finding only where nothing under the bar shows those words whole (a row's label, a text, a field of several lines): say the name in its row, or title the window in fewer words of the app's own and give the name a heading. No ellipsis is read in a text or a row the edge of the window or of a scroll view cuts. On either platform words a view that clips them cuts where no scroll shows the rest are cut, and the host names the edge (`cut`, the message's leading or trailing edge): a `text`, or a control's label text, whose glyphs run past a `.clipped()` room's edge (words placed beside a mark on a plan beside an inspector), or past a scroll view's side it does not scroll along; and a Mac window's title whose letters are taller than its bar's line, as Burmese is in an English app (`cut` is `top` or `bottom`), or whose first letter has a stroke past the line's end, as گ has in Urdu (`left` or `right`; `help scripts` for both). A row scrolled under a bar is not cut, nor a page of a sideways row past the window's edge, which scrolls on. On either platform a text a row draws on several lines under another of its texts (a thread's last turn in two grey lines under its name, `.lineLimit(2)`) is held there by its line limit, as `help screens` draws it: the ellipsis on its last line is not marked; one on its one line, or on a line above its last, is, and so is one in a text alone in its element (a bubble's turn). A word broken inside is a finding apart from a cut, keyed by the element and `:broken` (`truncated:list/list-loaded#item-6:broken`): an explanation of a row's cut never clears its name broken, nor one of its broken name a cut. Look at the image for the rest (AD-074, AD-124)."
    PastEdge =>
      "Warning. A shown element whose frame runs more than a point past the window's leading or trailing edge at rest, where no sideways scroll view holds it: a screen laid out wider than its window, as a button whose words may not wrap (`.fixedSize()`) widens the stack of a vertical `ScrollView`, and the picture and the buttons beside it with it. The message names the element, how far its edge is from the window's leading one, and the window's width. One wide element widens its whole stack, so several are found together: look for the one that cannot narrow, which may stand below the frame. Left out: what a sideways scroll view holds (the evidence's `sideways`, each `[x, y, width, height]`; in evidence whose `beyond` names a width and that does not say where, the whole capture), what runs on under an inspector's or a sidebar's column at that edge, a hidden element (a decorative picture bleeding off the edge), a stock control's `part`, a `container`, `toolbar` or `sidebar`, whose own content is judged, and an element whose words the host already names cut at a side edge (`truncated`'s `cut`). A described picture that fills the window past its edges by design is found, and explained. Words cut inside the window are `truncated`'s (AD-074, AD-124)."
    OpensScrolled =>
      "Warning. A screen whose scroll view rests scrolled (`beyond.above` over 0) with a control a person acts on out of sight above it: more than half its height above the view's top. One finding for the state, naming those controls, how far the view is scrolled and the first such capture. A `.defaultScrollAnchor(.bottom)` on content a little taller than its view opens so in the sizes it does not fit. Left alone, as it rests there on purpose: a scenario that scrolls to an item (its `scroll:`, the capture's `scroll`), a view showing its `selected` row, one opened at the place the screen speaks of, and a conversation opened at its latest turn, told by the plan's `## Reference` following a conversation (`tide-xcode help screens`) or by a thread's docked reply (`primary_action`'s). The place spoken of is a control in the view whole, whose label up to its first comma (`Neem Tree, 540°`) a text elsewhere on the screen holds, the bar's title aside, where the view rests short of its content's end, or at that end with the place out of view from the top; a place marked in another way is told by its `.accessibilityAddTraits(.isSelected)`, where it is the chosen one (`tide-xcode help screens`, Where a long drawing opens). Not seen: a control wholly above the view, which is in no evidence, one under a bar the view runs on behind, and text alone (AD-009)."
    Covered =>
      "Warning. An element the host marks `covered`: more than half of its words, or of one of the texts its label joins, lies under what SwiftUI draws opaque after them (a filled shape, a color, a gradient, an image, the part of a `Canvas` it fills), as a loading message under a picture in an `.overlay`. A text that runs out of its own tile and under the next is marked on the one it lies under. Or one it marks `under`: half of a text or less is hidden, but a twentieth or more of the ink of one of its lines lies under what another control draws opaque after it, as a squeezed name's last line runs past its frame and under the filled button below; the finding, keyed `:under`, names the words, their element and the control. The host reads each drawing's own opacity, so words beside or on a picture, under a translucent one, that only touch a control's edge, or half covered or less by what is no control's are not marked, nor are those of a row scrolled under a bar that stays, or of a screen under a sheet. A covered element's color is not read, so `contrast` counts it under `unjudged`. Not seen, and left to the image: words under glass, a material, or a drawing that is faded, masked, blended or filtered, words under a view of AppKit's or UIKit's, and words those draw themselves (a bar's title, a field's) (AD-013, AD-187)."
    Overlapping =>
      "Warning. An element the host marks `overlaps`: a text of it drawn over another text, its own or another element's, the parts of the two shown meeting by more than a point each way, as labels an app positions (`.position`, `.offset`) round a wheel crowd each other at an accessibility text size. The host reads each text SwiftUI draws, so two texts one element joins (a button's label, `.accessibilityElement(children: .combine)`) are judged too; the pair is named on the element of the text drawn first, by both texts' words and the other's element. Not marked: one text drawn twice in one box (a shadow), a text and one that scrolls under it, words an opaque drawing hides (`covered`), and a text over a picture or a shape, left to the image. Its fix moves or grows the layout (a radius or a frame that grows with the text, a stack); capping the text's Dynamic Type size (`.dynamicTypeSize(...)`) is no fix, as `text_scaling` and AD-074 hold that words a person reads follow the text size (AD-013, AD-074)."
    Scaling =>
      "Warning. Text whose `points` are the same at `large` and at an accessibility size, the variant otherwise the same (AD-074, AD-121)."
    Target =>
      "Warning. A visible control narrower or shorter than the design system's target on its platform: `controls.minimum_target`, 44 pt or more, on iOS and iPadOS; on macOS, where a control's size is its `.controlSize`, 20 pt, a `small` control's height. On iOS and iPadOS a control is measured by its hit area as UIKit hits it: in a `toolbar`, by the bar's height and its `hit` area's width, which UIKit gives its own button (a plain `+`) and not a label the app frames; in a detented sheet's bar a lone symbol's \{sheet_bar_symbol} pt width is the bar's and passes; a `text_field`, or a `picker` (a menu `Picker`, a `DatePicker`), in a list row (its innermost `container`, under twice the target tall, or of any height where a `picker` is all it holds and stands at its foot, as iOS puts a long value under its label, or a `DatePicker` stands there \{label_gap} pt under texts alone), by the row's height, a `picker` by its width too, the app's own button there by its frame. A `slider` in a list row, a `container` of any height shorter than the one around it, is measured by the row's height and its own width. UIKit gives a stock `Slider` no more than the 31 pt it draws: its hit testing takes no touch above or below them, and within them only one on the thumb drags it (iOS 27.2). That height is the system's: in a row it is not judged; in no row it warns, and no frame clears it. On macOS a List row's button is measured by its `hit` area, the row a click selects; a `text_field` in a grouped Form's section is as tall as the system draws it (\{form_field_height} pt) and its height not judged, a shorter one is. A `slider` on macOS is hit in the height its `.controlSize` draws and no more, whatever its row or `.frame`: one as tall as `.regular` draws it (\{regular_height} pt) or taller has its height not judged; a shorter one (`.small`, `.mini`, or scaled down) warns, and `.controlSize(.regular)` clears it (macOS 27.2). A `radio`, a radio button of a `Picker` (`.radioGroup`, or `.inline` in a `Form`), is judged alike: `.regular` draws one of one line \{regular_height} to 17 pt tall, which is not judged, and a shorter one warns. A stock control's `part` is sized by the system and not judged, nor is a sheet's `\{sheet_grabber}` (AD-068, AD-069, AD-070, AD-175)."
    ImageLabel =>
      "Warning. An `image` neither `hidden` from VoiceOver, as a decorative one is, nor given a `label` (AD-083, AD-084)."
    Token =>
      "Warning. A `foreground` or `background` that is no color token of the design system as the capture's platform draws it in that appearance: a system color at its value there, a translucent one over the element's `background`, a background over the window. No text a host captured is judged, as its colors are `measured`, near its token's and not exact (counted under `unjudged`): draw every text in a token of `DesignTokens.Colors`. Nor are a drawing's colors, a `Canvas`'s or an image's, labelled for VoiceOver or hidden from it: a container's `background` is what it shows outside the pictures in it and behind it, and one a drawing fills whole (a row holding a labelled `Canvas` alone, the subject's own picture), or that stands on one with no fill of the app's (a `ScrollView` over a `Canvas` in a `.background`), be it a drawing that ends short of its foot, from side to side over most of it with words on it, has none (counted under `unjudged`). An opaque color the app fills it with from side to side over a drawing is its `background`, and is judged. A shape filled in a color, a `Rectangle().fill(…)` behind a row, is no drawing and is judged. The background of a Mac sheet is the system's. Its contents are judged. A `container`, `sidebar` or `toolbar` filled with a system background a stock container draws (a grouped List's or Form's background and sections, elevated in a sheet or a split view's column) is the system's, not judged; nor is a `container` under a bar or between it and the window's edge, where iOS fades what scrolls there, all of it or all but a strip under 3 points thick, which may be only a separator: the host reads no `background` of it (counted under `unjudged`): `scroll:` the scenario to show it in the open; nor is what only shows the Liquid Glass of a sidebar or an inspector at regular width (an iPad's, iPhone Duo's unfolded), nor a stock grouped Form's sections on that glass, of which the host reads no `background`, where a row or a column the app fills is; nor is a `.bordered` or `.borderedProminent` button's own fill, left out of the `background` of the row it stands in, where what the app fills behind it to the row's sides is judged; nor is a Mac `Table`'s row, alternating or selected, its cells `container`s that are a `part`, nor the Table around them where it shows a row's fill; nor is a List's row that keeps the system's selection, a `container` holding a `selected` element in the grey iOS selects a row in (systemGray4), which on a regular-width iPad runs on under the inspector's glass to the window's edge. The fix names the system color it is, if any (AD-021, AD-022, AD-159, AD-182)."
    Repeated =>
      "Warning, taste. The same visible `text` on two or more `text` or `text_field` elements of one capture: a navigation title, a heading and a field saying one thing. A Mac sheet and its presenting window are judged separately. Left out: a text that scrolls under a bar or its scroll edge to the window's edge, wholly or partly, as `contrast` leaves it unjudged (an opened item's heading under an iPhone's status bar once `scroll:` has taken it to its foot and the bar says its name), where one read below the bar still counts; a macOS window's title (`navigation-title`) beside the `text_field` that reads the same, as the window is named by the item opened, whose name that field edits, and beside the one row of its `sidebar` that reads the same, whose selection names the window (AD-177); any other `text` reading the same as the title still counts, the heading of an item read in the window's pane or inspector among them, as the window's title is that item's one title on the Mac (ADR 0090), as does an iPhone's or iPad's bar title over its field; and a Mac `Table`'s values, which may be equal in two rows or name what a title does: what a cell (a `container` that is a `part`) holds is compared within that cell alone; and the values of a Mac's grouped Form's rows (`LabeledContent`), each in a row of its own beside the label before it, as two settings both `On` are two facts: a text in a row with no label, one row's value said twice, and a value that reads as any other text does, the window's title among them, still count; and an opened item's row label (`LabeledContent`'s, its value after it on its line, or under it at accessibility sizes or where a `PropertyRow`'s two do not fit side by side) in a `wide` layout's inspector (an iPad's, the unfolded iPhone Duo's, a Mac's), read against the content beside it, where a word of a chart's legend or a section's header may say it as something else (`Snow` in a log's legend, `Snow` beside its 14 cm in the drilling opened); on iOS and iPadOS a row's value too, in an inspector or a split view's pane (beside the sidebar's column), as Monsoon `Dry` beside a legend's `Dry`: left out only where it is the one text in its inspector or pane reading so, as a heading there or a second row saying it again still count (AD-143, AD-144)."
    Primary =>
      "Warning, taste. A form is a capture holding a `text_field` outside its bars and sidebar; a field in one (the toolbar's draft, the sidebar's add row) is none, nor is a thread's docked reply, the capture's one such field, whole, its foot within \{pt(docked_most)} pt of the window's foot, every text of its column starting above it, and one button, its send, level with it. A modal form (a sheet, an editor that can be cancelled: no `sidebar` and no `back` in the capture, or a Mac's sheet drawn over the window beside its sidebar, over what it hid (`hidden`), and on macOS, iPadOS and an iPhone at regular width (the iPhone Duo's inner display) a field outside the window's inspector, the window-high `container` on its trailing edge, which iOS at compact width presents as a sheet) with buttons but none `prominent`, its confirmation; a non-modal one (the item opened beside a sidebar, under a back button or in a Mac's, an iPad's or an unfolded iPhone Duo's inspector, whose edits apply as they are made) with a `prominent` button in a `toolbar`, a Save it does not need; any capture with more than \{most_prominent} prominent; a button disabled at rest that is prominent, or on a form with no prominent action, unless it navigates: the sidebar's, a `toolbar`'s before its `navigation-title` (a calendar's arrows), or content before the window-high column that holds every field (a calendar's days beside an inspector), disabled where there is nowhere to go (AD-174). A list's or a browse screen's create button, a plain bar or toolbar `+`, is asked for no prominence; a choice drawn `selected` (a picker's chip) counts as no action, nor does a button for the colors of a picture it shows (a `Canvas`, an image), read `prominent` only where the rest of it is drawn filled, nor does one whose label is a shape it fills, whatever its color and however full (a tray's cell, a jar filled to its litres, a chart's mark), as only a button style's fill marks an action, nor does a `toggle`, a mark drawn filled once it is on (a row's check, a `Button` with `.accessibilityAddTraits(.isToggle)`) (AD-196, AD-145, AD-173)."
    MacNavigation =>
      "Warning, taste. macOS: a `back` button with no `sidebar`, a full-width stack of more than one level where NavigationSplitView's sidebar belongs (AD-166, AD-176)."
    MacToolbar =>
      "Warning, taste. macOS: buttons in the content while no `toolbar` holds one; global actions belong in the toolbar (AD-166, AD-173)."
    MacTitleBar =>
      "Warning. macOS: the system's title bar over a ground of the app's own, a band of another color with a hard edge at its foot (AD-171). Read off the capture's picture \{pt(foot_apart)} pt above the bar's foot and as far below: the two differ along \{band_least * 100.0}% of the window's width or more, and what is below is no background of the system's. The foot is the capture's `bar_foot`, told of a window with no toolbar item too, and where it is left out the `toolbar` element's. A capture whose `bar_cleared` is `true`, its bar hidden or given a color by `toolbarBackground` for `.windowToolbar`, is not judged: an edge there is the app's drawing's. Where the host cannot tell, `bar_cleared` left out, only a bar as grey as the system's is. Nor is one that rests scrolled or has a sheet over it: the state without it is. `tide-xcode help layout` has the fix, `ClearTitlebar`, or `DarkTitlebar` on a dark ground."
    MacSizing =>
      "Warning, taste. macOS: a control \{ios_target} pt tall or more (iOS's touch target; a toolbar item measured by its control, not its slot; a stock control's `part`, a `picker`, as tall as macOS draws it, a calendar among them, a List row, as tall as what it stacks (lines of text, a picture), a `button` whose label the host reads no words off (a drawing, an image), as tall as its drawing, as are the others of its row, of one frame in one innermost container, whose words it reads, unless it is one SF Symbol under \{ios_target} pt tall, whose box the evidence has as the button's `symbol`: its height is its frame's, and it is judged, beside a drawing's marks too, and a `button` whose label combines several texts (SwiftUI joins them with \", \"), as tall as the lines it may stack them in, unless framed \{ios_target} pt, a `button` outside a List whose label, at its own `points`, is too long for one line of its width, as tall as its wrapped lines, a `text_field` its host reads as `multiline`, as tall as its lines, and a `slider` \{tile_least} pt tall or more, a drawing whose `.accessibilityRepresentation` is a `Slider` (macOS draws a stock one at its `.controlSize`, whatever its frame), as tall as it is drawn, not judged, nor is a `button` outside a List at least \{tile_least} pt both wide and tall, a picture or a tile as a grid, a calendar or a board holds (macOS draws a push button around a \{ios_target} pt label at most 64 pt tall), or one more than \{field_most} pt wide, a row of content as a chart's lane is, wider than a form's column; a push button no wider or a one-line field framed \{ios_target} pt tall is), nor a mark of a drawing (\{drawing_least} or more buttons of one innermost container, each beside another on a row and two over one another in a column, as a plan's beds at its scale or a `Fit` grid's cells, sized by what they measure; those framed \{ios_target} pt tall, all of one width, a keypad's keys, are judged, where marks of varied widths, as a plan's boats at their lengths, are a drawing on the display whose scale makes them \{ios_target} pt tall too; where the design plan's `## Reference` follows `a plan of a place`, \{drawing_least} or more such buttons of one innermost container are its marks wherever each lies, as `.position` sets a trap down a river's bend, unless all share an edge or a centre, as a stack aligns them), or text at an iOS-only size (\{ios_only_points.iter().map(p => p.to_string()).collect().join(", ")} pt) (AD-175)."
    Readable =>
      "Warning, taste. In a wide window (macOS, or iPadOS at least \{regular_least} pt wide, an iPad at regular width): a `text_field` wider than \{field_most} pt or \{field_share * 100.0}% of the window, or a control row whose stock `part` (an iOS Toggle's switch) sits further than that from the row's leading edge, its label; on any platform, text long enough to fill a line holding more than \{line_most} characters, counted as its width over half its points (AD-168, AD-169)."
    Card =>
      "Warning, taste. A `container` with its own `background`, inset from the window's sides and an inspector's beside it, in another such card; on macOS any. No card: a stock container's fill (a grouped List's or Form's sections, a split view's columns, a Mac sheet or `Table`'s rows); the subject's drawing (a chest) round 2+ marks, `button`s that are pictures, named or not, and at most one plain `button`. The app's own in a sheet or a Table's cell counts (AD-170, AD-161, AD-150)."
    Backgrounds =>
      "Warning, taste. Full-width `container`s of one capture with more than one `background`, a band of one fill over another (toolbars, sidebars, a Mac `Table`'s rows and a List's row in the system's selection, the system's, are not counted; nor, at an accessibility text size, a fill that at `large` stands beside the rest and is full-width nowhere, as a drawing the size stacks under its figure) (AD-162, AD-171)."
    Spacing =>
      "Warning, taste. The gaps and edges the app sets between its own elements, judged as a stack's spacing sets them. Under a Mac sheet only what the sheet holds is judged: the window's text it hides or leaves beside it is judged in the captures without it. Its elements are those the system does not place: no `container` (a List's or Form's section or header, a scroll view, a column), no stock control's `part` (a Stepper's half, a Table's cell, a scroll bar), nothing in a bar or the sidebar, no row or section header as wide as a stock section (in an inspector at regular width, an iPad's or the unfolded iPhone Duo's, a grouped Form's section on its glass, a `container` the host reads no `background` of), no label or control in a row of a Mac `.formStyle(.columns)` Form (two rows or more, each a control its label names, \{form_column_gap} pt after it), none a sibling (in the same innermost container) partly covers, no mark of a drawing (as `mac_sizing` reads one: a plan's paths between its beds are at its scale, as are its marks of varied widths \{ios_target} pt tall at one display's scale and a plan of a place's marks set where each lies, where a keypad's keys, all of one size, and a stack's buttons, of one edge or centre, are judged). Each, with its nearest sibling below and its nearest after it on its row: a gap wider than a \{seam} pt seam and up to the scale's largest step, off the design system's `spacing`, and not the one macOS sets between the radio buttons of a `Picker` (\{radio_gap_down} pt down the group, \{radio_gap_along} along a horizontal one), nor one between two texts whose `background`s differ (one stands on a shape the other is not on, as a step's digit in a disc does: the gap is measured from the digit, and the disc's edge is in no evidence), nor one down between two rows that each hold two such texts, digit to digit or words to words (the disc may make the row's height), warns when it is a constant: the same gap, within half a point, as between another such pair in the capture, and within \{steady_within} pt in every variant of the screen that shows both, as what a `Spacer()` or a scroll position leaves is not. So does a leading edge \{edge_least} to \{edge_most} pt off the one stacked within that step above it, where neither is centred on the other nor shares its trailing edge, and the offset holds in every variant (AD-151, AD-183)."
    TypeScale =>
      "Warning, taste. More than \{sizes_most} distinct sizes among a capture's text, whatever their weights, the sizes the system gives a bar's title (`navigation-title`, large or inline) and buttons left out and content scrolled under a bar counted, an element that joins several texts by its `points` (its smallest) and its `largest` alone, or a `heading` smaller than other text, each told by its `largest`; on iOS and iPadOS the header of a `List`'s or `Form`'s section (text in a `container` read as a `heading`) is its section's heading, compared with that section's rows alone, but no `text_field`, which it labels; on macOS so is the `heading` over a grouped `Form`'s section, drawn at \{form_header} pt over rows at \{mac_body} in an inspector, and a `List`'s section header (text in its stock cell, a `container` that is a `part`), drawn at \{form_header} pt too, compared with its section's rows alone: either at that size or larger is not judged against rows no larger than \{mac_body} pt. On every platform, a section's header is not judged against a figure in its own rows, text no heading at title 3 or larger (\{section_figure_least(false).unwrap_or(0.0)} pt on iOS, \{section_figure_least(true).unwrap_or(0.0)} pt on macOS), its hero. A `heading` of the app's own, outside the bars, with content under it (in the capture or `beyond` its foot) is a section's too under such a figure in its column or sheet, a button's label drawn so large counting as one, or in a side column: text stands wholly before it, on the leading side, nothing runs across both, and no text of the column is above its first heading. It is compared with what is under it alone (in a side column, there alone), up to the next heading or the screen's next line (text set in the size and weight of one above the first heading, further from the row over it than the section's rows are apart), and on macOS as a section's header is. Any other is the screen's, compared with all its text, a Mac sheet's and its window's apart; one in an inspector, with the inspector's text alone. Where the design plan's `## Reference` follows `a tool of one value`, its readout (a capture's largest text that is no heading, at \{readout_range.0} pt or larger) is not compared with a heading: it is the screen's hero (`tide-xcode help screens`) (AD-151, AD-144)."
    ScriptSize =>
      "Warning. Text in a script that reads small at the system's sizes (\{small_scripts.map(s => s.0).join(", ")}) drawn at less than \{script_scale} times, short of it by more than \{script_within * 100.0}%, the size of the same screen's text in a locale that writes none of it, each the smallest size of the visible texts whose size the host told, a Mac window's title, always 15 pt, left out, in captures of the same state and variant but the locale, on every platform; not where that other locale's is \{script_largest} pt or more (AD-072, AD-073, AD-027). Its letters' core is as tall as a Latin x-height at the same size and as wide, but it stacks its vowel signs and subjoined letters into it, its strokes closer than Latin's: the Mac's 13 pt body and the iPhone's 15 and 17 pt read small in it, its 28 pt and larger titles as Latin. A locale with no capture of the other locale's to compare is not judged. Draw the locale's text larger as `ScriptSized` does (`tide-xcode help scripts`)."
    Sample =>
      "Warning, taste. Visible text that reads as developer text, judged on the words a capture shows: an element's text, or a button's label where its words are drawn (its host read their color off the capture), never a label no pixel shows, as a drawing's VoiceOver label (`Cell 1`), an interface string: words nobody writes in an app, anywhere (\{developer_phrases.join(", ")}); a word of the tool's or a test's vocabulary that people write too (\{developer_words.join(", ")}), only where the text, or one line of a row read as one element (`Test item, Due today`), holds nothing but such words, generic nouns (\{generic_nouns.join(", ")}) and numbers: `Test`, `Test item`, `test 1`, never `Test the smoke alarms`; a generic noun and a number in one such line (`Item 1`, never `Widest Row, 7 dots` or `Next, at row 48`), but for a count against a total (`Row 47 of 120`, `Row 47 / 120`, `Item 3 of 12`), as no placeholder reads so, and for a `row` whose text gives its place by a second noun and number, set off by commas (`Row 3, Block 2, Churn Dash`, as a board's square or a seat is named; `Row 1`, `Row 1, Item 2` and `Cell 3, Block 2` still warn); or an identifier (`items.add`, `itemFirst`) (AD-188, AD-191)."
    StarterWords =>
      "Warning, taste. Visible `text` that reads, whole, as a sentence of the starter's string catalog, in its source's words or a locale's it has: the words of the starter's to-do list, its failed, empty, loading and unselected states, left in an app of another subject, as a failure that blames a server the app has none of. A sentence is a string that ends in a full stop, a question or exclamation mark, or an ellipsis; the starter's labels (`Undo`, `Try Again`) are not judged. Say it of the app: where its records are, what failed and what to do, what to add first (AD-193, AD-194, AD-191)."
    ManyFits =>
      "Warning, taste. A capture of the scenario `\{many_state}`, more items than the screen holds, at the `large` text size with no `beyond`, down or sideways (a row of pages past the edge is beyond it): its screen shows all it holds, so no capture shows the list scroll, its second row or its content under a bar, and the wide place stands bare beside it. Each platform is judged by its own captures, an iPad's and a Mac window's among them, the largest it is drawn on; one at an accessibility size is not, as larger text fills any screen sooner. Not judged where the design plan's `## Reference` follows `a plan of a place`, which shows the whole place by design. Give `\{many_state}` more items, in the one file of sample content, than its largest screen holds at `large`: the starter's Sample.swift writes them as one list, `many`; a wide grid that grows its cells to show every item, as help layout's `Fit` does, holds more than it fits at its least cell, as that help says (AD-190)."
    ChartEmpty =>
      "Warning. A visible `chart` whose plot draws nothing but its axes, its grid and text, read off its frame in the capture's picture: no ink with more color than its background (more chroma by \{colored} of 255), and no more than \{solid_most * 100.0}% of the frame in squares \{solid_side} pt wide of solid ink, as a grid line, a dashed `RuleMark` and an axis's labels are thin and a bar, an area or a point is not. A chart that draws only thin grey or black lines (a grey `LineMark`) reads as empty too. Swift Charts draws no mark it cannot place on its scales, and says nothing: a `BarMark` given `height:` on a numeric `y` (`y: .value(\"Night\", index)`, `index` an `Int`) draws no bar, and a `BarMark` or `RectangleMark` whose `width:` (or `height:`) is `.ratio(…)` on a numeric scale (`x: .value(\"Day\", day)`, `day` an `Int`, `width: .ratio(0.7)`) draws it 0 wide, as a ratio is of a categorical band. Check the marks' scale types: make that axis categorical (`.value(\"Night\", String(index))`), or give the width in points, `.fixed(6)`; then capture again. A state with nothing to chart shows its empty state in the chart's place, not a bare grid (AD-148)."
    RecordList =>
      "Review, the bar. The first capture of the evidence, its first screen in its first scenario, at compact width (no `sidebar`) and not scrolled (`beyond.above` 0), whose first content under the bar is a plain list of records: three or more `button` or `text` rows of one leading edge and width, at least half the window wide and at most \{row_most} pt tall each, the topmost of them the first element that is no heading, within \{open_most} pt of the bar's foot. A figure, a chart, a drawing or a grid above the rows (in an element or not: a gap past \{open_most} pt is read as a drawing) is no plain list, nor is a first row alone in its section, at least \{figure_least} times the middle height of the rows under it or of a larger type than each: a figure over them as the list's first section. Not judged where the design plan's `## Reference` follows a kind `tide-xcode help screens` gives as rows on the iPhone (\{kinds.filter(k => k.opens_on_rows()).map(k => "`\{k.phrase()}`").join(", ")}), whose first screen is a list by design (AD-220)."
    FormDetail =>
      "Review, the bar. An opened item (a screen other than the first, under a `back` or beside a selected `sidebar` row, no add form; at the `large` text size, not scrolled) holding a `text_field` outside the bars and no modal form (a sheet, as `primary_action` reads one, a Mac's over the window), whose fields and controls (`text_field`, `toggle`, `picker`, `slider`, a `button` that is no tile) cover as much of it as what it shows to read (`text` that is no heading, `image`, `chart`, `progress`, a tile), unless a drawing stands first: an `image` or a `chart`, or more than \{drawn_least} pt under the bar before its first element (AD-227, AD-147)."
    LeadingMarks =>
      "Review, the bar. Three or more `toggle`s, or `image`s VoiceOver names alike in one color, of one height, leading edge and width, stacked as rows, each with nothing before it on its row: every row led by one check or icon, whatever the subject (AD-222, AD-150)."
    TypeStyles =>
      "Review, the bar. More than \{styles_most} text styles, a size and a weight each, among the text outside a capture's bars at the `large` text size. `type_scale` holds sizes to \{sizes_most} as craft; this holds the hierarchy to a hero, the body, a secondary line and a label (AD-151, AD-144)."
    Referenced =>
      "Review, the bar. The first screen against the kind of screen the design plan's `## Reference` follows (`tide-xcode help screens`): the first of the kinds it names (\{kinds.map(k => "`\{k.phrase()}`").join(", ")}); a plan with none, or no Reference, is not judged. Measured on the captures of `\{loaded_state}` at `large`, read off each picture: a list's row (a `container` stacked on another of its width, no header, whole in the window: a row its edge cuts shows a slice, where a drawing's marks stand apart) carrying more than \{row_carries_most} things side by side (runs of ink more than \{thing_gap} pt apart: a check, its words, a picture, a chevron; two letters of one line are one thing up to \{text_gap} of the taller's height apart, as a tabular 1 stands from its unit in `2.81 m`), or holding more than \{row_carries_most} lines of text (lines of ink more than \{line_gap} pt apart, in one of its things whose every line is at most \{line_tallest} pt tall), on every platform; for a log, a collection or a plan of a place, whose content takes the window, more than \{bare_most * 100.0}% of the Mac's or a regular-width iPad's window bare below or beside the content in the pane beside its sidebar, not counting under a grid of cells (\{drawing_least} or more buttons of one container in rows and columns, `Fit`'s) its last row's height and spacing, which `Fit`, stopping at a whole number of columns, may leave, nor, for a plan of a place, what the picture shows drawn on a ground other than the window's own (the system's backgrounds, `surface.base` and `surface.grouped`): a place's rock, water or floor is the place; unless it goes on past the capture (`beyond`); for a tool of one value, its readout (the text outside a bar, no heading, whose line of ink is tallest, its size the points its host read, its `largest` text's where it joins several, whatever the script of its digits, where a line so tall can be of them, \{figures_em} less \{readout_within * 100.0}% to 1 of them, else that line's height over \{figures_em}, SF's Latin figures' height): on the iPhone outside \{readout_range.0} to \{readout_range.1} pt, or off the size the Reference takes after the word `readout` (`84 pt`), by more than \{readout_within * 100.0}%, and in a wide window no larger than on the iPhone. A departure the plan names is no finding: the text of any line of its Reference from the word `depart` on (`- Departs: …`), naming the number: `things`, `lines`, the `readout` with its `pt` or `size`, and the wide window as `Mac`, `iPad`, `wide` or `window`. What the plan takes beyond these, the reviewer weighs (AD-145)."
  }
}

///|
/// A finding of `rule` at `at`, in `captures`, its fix ending in where the
/// rule's fine points are: its topic, under the rule's code.
fn Rule::finding(
  self : Rule,
  at : String,
  message : String,
  fix : String,
) -> @design.Finding {
  let code = @help.Table::code(self)
  let topic = @help.Table::code(self.topic())
  @design.Finding::new(
    code,
    self.severity(),
    at~,
    message~,
    fix="\{fix} (the rule: `tide-xcode help \{topic}`, `\{code}`)",
    guidance=self.guidance(),
  )
}

///|
/// What the rules found, one finding per rule and place, with the captures
/// it fired in.
#derive(Eq, Debug)
pub struct Found {
  finding : @design.Finding
  captures : FixedArray[String]
}

///|
/// The finding.
pub fn Found::finding(self : Found) -> @design.Finding {
  self.finding
}

///|
/// The ids of the captures it fired in.
pub fn Found::captures(self : Found) -> Array[String] {
  Array::from_fixed_array(self.captures)
}

///|
pub impl ToJson for Found with fn to_json(self) {
  guard ToJson::to_json(self.finding) is Object(o) else { Json::null() }
  o["captures"] = ToJson::to_json(self.captures)
  Json::object(o)
}

///|
/// Findings gathered by key, each keeping the captures it fired in, in the
/// order first found.
priv struct Gather(Array[(@design.Finding, Array[String])])

///|
fn Gather::add(
  self : Gather,
  finding : @design.Finding,
  capture : String,
) -> Unit {
  for entry in self.0 {
    if entry.0.key() == finding.key() {
      if !entry.1.contains(capture) {
        entry.1.push(capture)
      }
      return
    }
  }
  self.0.push((finding, [capture]))
}

///|
fn Gather::found(self : Gather) -> Array[Found] {
  self.0.map(e => { finding: e.0, captures: FixedArray::from_array(e.1), })
}

///|

///|
/// Whether `e` is a stock container filled with the system's own color (a
/// List's or a Form's grouped background or section, a sidebar, a split
/// view's column), with a Table's rows' or a List's selection: a fill the
/// app did not choose. For fills and cards the Mac sheet itself counts
/// too. It sets no row spacing for the controls inside it.
fn Capture::stock(
  self : Capture,
  e : Element,
  sheet~ : Element? = None,
) -> Bool {
  (sheet is Some(s) && s == e) ||
  self.table_fill(e) ||
  self.list_selection(e) ||
  (
    grouping(e.role) &&
    e.background.bind(@tokens.Rgb::parse) is Some(rgb) &&
    @tokens.stock_fill(rgb, self.variant.platform, self.variant.appearance)
  )
}

///|
/// Whether `e` is a row of a List that keeps the system's selection: a
/// `container` holding a `selected` element, filled with the grey the
/// platform selects a row in. On a regular-width iPad it runs on under the
/// inspector's glass to the window's edge.
fn Capture::list_selection(self : Capture, e : Element) -> Bool {
  e.role == "container" &&
  e.background.bind(@tokens.Rgb::parse) is Some(rgb) &&
  @tokens.list_selection_fill(
    rgb,
    self.variant.platform,
    self.variant.appearance,
  ) &&
  self.elements.iter().any(s => s.selected && !s.hidden && held(s, [e]))
}

///|
/// Whether `e` shows the fill of a Mac `Table`'s rows, alternating or
/// selected: one of its cells, or the Table around one that is filled alike,
/// as its host reads it between them.
fn Capture::table_fill(self : Capture, e : Element) -> Bool {
  e.table_part() ||
  (
    e.role == "container" &&
    self.elements
    .iter()
    .any(cell => {
      cell.table_part() &&
      cell.background == e.background &&
      self.around(cell) is Some(table) &&
      table.id == e.id
    })
  )
}

///|
/// The height macOS draws the field of a grouped Form's row at, in points: a
/// line of its body text.
let form_field_height : Double = 16.0

///|
/// The least height macOS draws a `Slider` or a `Picker`'s radio button at
/// under `.controlSize(.regular)`, in points, whatever frame the app gives it.
let regular_height : Double = 16.0

///|
/// The least and the most macOS draws between a grouped Form's section and
/// its header's row or its footer's, in points: a Label's tall symbol moves
/// it (1073 of SF Symbols' 9649, every ninth, measured on macOS 27.2).
let form_row_gaps : (Double, Double) = (9.5, 11.0)

///|
/// How far in from its section's edges macOS lays the text of a grouped
/// Form's header and footer, in points.
let form_inset : Double = 10.0

///|
/// The gap macOS draws in an inspector between a grouped Form's header and
/// its section, in points, closer than in a pane or a sheet; a footer's is
/// `form_row_gaps` in each. The Mac host's test of a Form's headers holds it
/// and `form_header` as macOS 27.2 draws them.
let form_inspector_gap : Double = 6.0

///|
/// The size macOS draws a grouped Form's header at in an inspector, in
/// points, over rows at `mac_body`; in a pane or a sheet it is `mac_body`.
let form_header : Double = 11.0

///|
/// The least and the most in from its section's edge that a Label heading or
/// footing it starts, in points: macOS centres the symbols in one column, so
/// a wide one hangs out of it and a narrow one starts inside it (measured as
/// `form_row_gaps`).
let label_insets : (Double, Double) = (5.0, 14.0)

///|
/// Whether `e` is a section of a grouped Form as macOS fills it.
fn Capture::form_section(self : Capture, e : Element) -> Bool {
  self.variant.platform is MacOS &&
  e.role == "container" &&
  e.background.bind(@tokens.Rgb::parse) is Some(rgb) &&
  @tokens.mac_form_section_fill(rgb, self.variant.appearance)
}

///|
/// Whether `e` is in the row macOS draws as the header or the footer of
/// `section`, a grouped Form's: within `form_row_gaps` of it, or over it by
/// `form_inspector_gap`, from one of its inset edges. The row is `e` and those `among` its capture beside it, as a
/// text centred on a taller button stands further from the section than the
/// row does. A text header is read as a heading and starts at `form_inset`;
/// the host tells a Label from no other text, so what is no heading may
/// start where a Label does.
fn Capture::form_row(
  self : Capture,
  e : Element,
  section : Element,
  among : Array[Element],
) -> Bool {
  guard !grouping(e.role) &&
    self.form_section(section) &&
    e.box() is Some(b) &&
    section.box() is Some(s) else {
    return false
  }
  let starts = (t : Element, o : Box) => {
    let (least, most) = if t.heading {
      (form_inset - 1.0, form_inset + 1.0)
    } else {
      label_insets
    }
    [o.x - s.x, s.x + s.w - (o.x + o.w)]
    .iter()
    .any(inset => inset >= least && inset <= most)
  }
  let mut row = b
  let mut inset = starts(e, b)
  for t in among {
    guard !grouping(t.role) && t.box() is Some(o) else { continue }
    if o.x >= s.x &&
      o.x + o.w <= s.x + s.w &&
      o.y < b.y + b.h &&
      b.y < o.y + o.h {
      row = row.union(o)
      inset = inset || starts(t, o)
    }
  }
  let gap = @cmp.maximum(s.y - (row.y + row.h), row.y - (s.y + s.h))
  let (nearest, furthest) = form_row_gaps
  inset &&
  (
    (gap >= nearest && gap <= furthest) ||
    (s.y - (row.y + row.h) - form_inspector_gap).abs() <= 0.5
  )
}

///|
/// The section of a Mac's grouped Form that `e`, a heading in the row over
/// it, heads: the whole section, not the row of it that starts where it does.
fn Capture::form_headed(
  self : Capture,
  e : Element,
  among : Array[Element],
) -> Box? {
  guard e.heading && e.box() is Some(b) else { return None }
  among
  .iter()
  .filter(s => self.form_row(e, s, among))
  .filter_map(Element::box)
  .filter(s => s.y > b.y)
  .fold(init=None, (whole, s) => Some(whole.map_or(s, (w : Box) => w.union(s))))
}

///|
/// The header `e` is in of a List's or Form's section on iOS or iPadOS,
/// whose cell the host reads as a heading whatever it holds.
fn Capture::headed_by(self : Capture, e : Element) -> Box? {
  guard !(self.variant.platform is MacOS) && e.box() is Some(b) else {
    return None
  }
  self.elements
  .iter()
  .filter(c => c.role == "container" && c.heading)
  .filter_map(Element::box)
  .find_first(h => b.within(h))
}

///|
/// The section of a Mac `List` that `e`, a heading in the cell macOS lays out
/// for a section's header (a `container` that is a `part`), heads: the List
/// from that cell down to the next section's header, as wide as the List.
fn Capture::list_headed(self : Capture, e : Element) -> Box? {
  guard self.variant.platform is MacOS &&
    e.heading &&
    self.around(e) is Some(cell) &&
    cell.table_part() &&
    cell.box() is Some(c) &&
    self.around(cell).bind(Element::box) is Some(list) else {
    return None
  }
  let foot = self.elements
    .iter()
    .filter(o => o.table_part() && o.id != cell.id)
    .filter(o => {
      self.elements
      .iter()
      .any(t => t.heading && self.around(t).map(a => a.id) == Some(o.id))
    })
    .filter_map(Element::box)
    .filter(o => o.y > c.y && o.within(list))
    .fold(init=list.y + list.h, (foot, o) => @cmp.minimum(foot, o.y))
  Some({ x: list.x, y: c.y, w: list.w, h: foot - c.y, })
}

///|
/// The section under `header`, as one box with it: the cells as wide, each
/// starting where the one above it ends, to half a point as frames round.
fn Capture::headed_rows(self : Capture, header : Box) -> Box {
  let mut rows = header
  while self.elements
        .iter()
        .filter(c => c.role == "container" && !c.heading)
        .filter_map(Element::box)
        .find_first(r => {
          r.h > 0.5 &&
          { ..r, y: 0.0, h: 0.0, }.same({ ..header, y: 0.0, h: 0.0, }) &&
          (r.y - (rows.y + rows.h)).abs() <= 0.5
        })
        is Some(next) {
    rows = rows.union(next)
  }
  rows
}

///|
/// The column of `among` that `self` stands in: `self` widened by each
/// element that shares some of its width, until the rest stand beside it.
fn Box::stacked(self : Box, among : Array[Element]) -> Box {
  let mut column = self
  while among
        .iter()
        .filter_map(Element::box)
        .find_first(o => {
          let level = { ..o, y: column.y, h: column.h, }
          !level.within(column) &&
          o.x < column.x + column.w - 0.5 &&
          o.x + o.w > column.x + 0.5
        })
        is Some(o) {
    column = column.union(o)
  }
  column
}

///|
/// What of `among` stands in the side column of `b`, a heading's: text stands
/// wholly before it, on the window's leading side, and none of its own above
/// its first heading. None where it leads: the screen's own heading may.
fn Capture::side_column(
  self : Capture,
  b : Box,
  among : Array[Element],
) -> Array[Element]? {
  let among = among.filter(o => !grouping(o.role) && !o.part)
  let column = b.stacked(among)
  let start = column.led(self.right_to_left).x
  let said = (o : Element) => o.text is Some(_) && !o.heading
  let before = among
    .iter()
    .filter(said)
    .filter_map(Element::box)
    .any(o => o.led(self.right_to_left) is { x, w, .. } && x + w <= start + 0.5)
  let own = among.filter(o => {
    o.box() is Some(o) && { ..o, y: column.y, h: column.h, }.within(column)
  })
  let first = own
    .iter()
    .filter(o => o.heading)
    .filter_map(o => o.y)
    .fold(init=b.y, (first, y) => @cmp.minimum(first, y))
  let topped = own
    .iter()
    .filter(said)
    .filter_map(Element::box)
    .any(o => o.y + o.h <= first + 0.5)
  if before && !topped {
    Some(own)
  } else {
    None
  }
}

///|
/// The rows of the section headed at `b`, of the elements `under` it: those
/// before the first text there that is the screen's again, set as a text of
/// its column above every heading of `beside` is (its points and weight) and
/// further from what is over it than the section's rows are from each other
/// and their heading.
fn section_rows(
  b : Box,
  under : Array[Element],
  beside : Array[Element],
) -> Array[Element] {
  let framed = (all : Array[Element]) => {
    all.filter_map(e => {
      match e.box() {
        Some(f) if e.text is Some(_) => Some((e, f))
        _ => None
      }
    })
  }
  let heads = framed(beside.filter(o => o.heading))
  let own = framed(beside).filter(o => {
    !o.0.heading && heads.iter().all(h => o.1.y + o.1.h <= h.1.y + 0.5)
  })
  let rows = framed(under)
  rows.sort_by((o, p) => o.1.y.compare(p.1.y))
  let mut foot = b.y + b.h
  // The widest gap over a row so far: none before the section's first.
  let mut apart : Double? = None
  for row in rows {
    let (e, f) = row
    let gap = f.y - foot
    // Frames are rounded to half a point.
    if apart is Some(most) &&
      gap > most + 0.5 &&
      own
      .iter()
      .any(o => {
        o.0.points == e.points &&
        o.0.weight == e.weight &&
        o.1.x < f.x + f.w &&
        f.x < o.1.x + o.1.w
      }) {
      return under.filter(o => o.y is Some(y) && y < f.y)
    }
    apart = Some(@cmp.maximum(apart.unwrap_or(gap), gap))
    foot = @cmp.maximum(foot, f.y + f.h)
  }
  under
}

///|
/// The elements under `e`, a heading of the app's own that heads them and
/// not the screen: those of `among`, the capture's content, from its foot to
/// the next heading or the screen's next line (`section_rows`), in its own
/// place (a split view's column, the Mac's sheet), and there in its side
/// column, where it stands in one, else under a figure of the screen's (text
/// no heading, or a button's label, at title 3 or larger). None
/// with neither, or nothing under it, in the capture or scrolled below it:
/// the screen's heading.
fn Capture::section_headed(
  self : Capture,
  e : Element,
  among : Array[Element],
) -> Array[Element]? {
  guard e.box() is Some(b) &&
    section_figure_least(self.variant.platform is MacOS) is Some(least) else {
    return None
  }
  let places = self.columns()
  if self.sheet() is Some(sheet) {
    places.push(sheet)
  }
  // What scrolls past the window's foot is in the place that shows its head.
  let win = window(self.variant)
  let shows = (p : Element, o : Element) => {
    o.box() is Some(ob) && p.box() is Some(pb) && ob.shown(win).within(pb)
  }
  let beside = among.filter(o => {
    places.iter().all(p => shows(p, o) == shows(p, e))
  })
  let side = self.side_column(b, beside)
  let figured = beside
    .iter()
    .any(o => {
      !o.heading &&
      o.role is ("text" | "button") &&
      o.words() is Some(_) &&
      o.largest_points() is Some(p) &&
      p >= least &&
      o.box() is Some(f) &&
      f.y + f.h <= b.y + 0.5
    })
  let below = side
    .unwrap_or(beside)
    .filter(o => {
      !grouping(o.role) &&
      !o.part &&
      o.box() is Some(r) &&
      r.y >= b.y + b.h - 0.5
    })
  // The first heading below ends what this one heads.
  let heads = below.iter().filter(o => o.heading).filter_map(o => o.y).collect()
  let under = below.filter(o => {
    !o.heading && o.y is Some(y) && heads.iter().all(h => y < h)
  })
  let cut = below.is_empty() && self.beyond is Some(more) && more.below > 0.0
  guard (side is Some(_) || figured) && (cut || !under.is_empty()) else {
    return None
  }
  Some(section_rows(b, under, beside))
}

///|
/// The innermost element of the capture around what its window shows of `e`.
fn Capture::around(self : Capture, e : Element) -> Element? {
  parent(Array::from_fixed_array(self.elements), e, window=window(self.variant))
}

///|
/// Whether `e` is the field of a Mac's grouped Form, no shorter than macOS
/// draws it: its height is the Form's, not the app's.
fn Capture::form_field(self : Capture, e : Element) -> Bool {
  e.role == "text_field" &&
  e.height.unwrap_or(0.0) >= form_field_height - 0.5 &&
  self.around(e) is Some(s) &&
  self.form_section(s)
}

///|
/// The window's edge its host names `edge` (`left`, `right`, `top`,
/// `bottom`) as the capture's direction reads it: the right one trailing
/// left to right, leading right to left.
fn Capture::edge_named(self : Capture, edge : String) -> String {
  match (edge, self.right_to_left) {
    ("right", false) | ("left", true) => "trailing"
    ("left", false) | ("right", true) => "leading"
    _ => edge
  }
}

///|
/// How `e` runs past a side edge of the window, by more than a point, where
/// nothing scrolls it into view: the edge as the capture's direction reads
/// it and how far; none where it does not, or runs on under a column's glass.
fn Capture::past_edge(self : Capture, e : Element) -> String? {
  guard !(e.part ||
    e.role is ("container" | "toolbar" | "sidebar") ||
    e.cut is Some("left" | "right")) &&
    e.box() is Some(b) &&
    window(self.variant) is Some(wb) else {
    return None
  }
  let right = b.x + b.w > wb.w + 1.0
  guard right || b.x < -1.0 else { return None }
  // Its host said a width is scrolled sideways, and not where.
  if self.sideways.is_empty() &&
    self.beyond is Some(beyond) &&
    beyond.left + beyond.right > 0.0 {
    return None
  }
  // The middle of the part of it in the window.
  let middle = (from : Double, length : Double, room : Double) => {
    (@cmp.maximum(from, 0.0) + @cmp.minimum(from + length, room)) / 2.0
  }
  let x = middle(b.x, b.w, wb.w)
  let y = middle(b.y, b.h, wb.h)
  if self.sideways
    .iter()
    .any(s => s.x <= x && x <= s.x + s.w && s.y <= y && y <= s.y + s.h) {
    return None
  }
  // A column on that side, whose own content the host reads after it: what is
  // read before it, or reaches out of it into the pane, runs on under it.
  let columns = self.columns().map(c => c.id)
  let mut read = false
  for c in self.elements {
    if c.id == e.id && c.box() == Some(b) {
      read = true
    }
    guard (columns.contains(c.id) || (c.role == "sidebar" && !c.hidden)) &&
      c.box() is Some(cb) &&
      (cb.x + cb.w / 2.0 > wb.w / 2.0) == right else {
      continue
    }
    let out = if right {
      b.x < cb.x - 0.5
    } else {
      b.x + b.w > cb.x + cb.w + 0.5
    }
    if read || out {
      return None
    }
  }
  let edge = self.edge_named(if right { "right" } else { "left" })
  // From the leading edge, whichever side it is on.
  let start = if self.right_to_left { wb.w - b.x - b.w } else { b.x }
  let how = if edge == "trailing" {
    "ends \{(start + b.w).round()} pt from the leading one"
  } else {
    "starts \{(-start).round()} pt before it"
  }
  Some("\{edge} edge: it \{how}, and the window is \{wb.w} pt wide")
}

///|
/// Whether something under the bar of `title`, a Mac window's, shows its
/// words whole: a text, a button's label or a field of several lines, in the
/// window whole and not cut or hidden there. A field of one line scrolls, so
/// what it holds may not all show; the en space that gives a Nastaliq title
/// its room (`help scripts`) is no word of it.
fn Capture::says_whole(self : Capture, title : Element) -> Bool {
  guard title.text is Some(said) && window(self.variant) is Some(win) else {
    return false
  }
  let name = said.trim(chars=" \u{2002}")
  let foot = title.box().map_or(0.0, b => b.y + b.h)
  let content = { ..win, y: foot, h: win.h - foot, }
  name != "" &&
  self
  .shown()
  .iter()
  .any(e => {
    e.id != title.id &&
    !(e.role == "text_field" && !e.multiline) &&
    !e.truncated &&
    !e.covered &&
    e.under.is_empty() &&
    e.words() is Some(words) &&
    words.contains(name) &&
    e.box() is Some(b) &&
    b.within(content)
  })
}

///|
/// The controls out of sight above the scroll view that holds them, by more
/// than half their height, on a screen that opens scrolled; none where it
/// rests so on purpose: scrolled by its scenario, a `conversation` or a
/// thread with its `reply` docked, or its selected row or the place its words
/// name (`named_by`) in that view.
fn Capture::scrolled_off(
  self : Capture,
  conversation~ : Bool,
  reply~ : String?,
) -> Array[Element] {
  guard self.beyond is Some(beyond) &&
    beyond.above > 0.0 &&
    self.scroll is None &&
    !conversation &&
    reply is None else {
    return []
  }
  let shown = Array::from_fixed_array(self.elements).filter(e => !e.hidden)
  let bars = shown.filter(e => e.role == "toolbar")
  let views = shown
    .iter()
    .filter(e => e.role == "container" && !e.heading && !e.part)
    .filter_map(Element::box)
    .collect()
  let chosen = shown.iter().filter(e => e.selected).filter_map(Element::box)
  let chosen = chosen.collect()
  let words = shown.filter(e => e.role == "text" && !held(e, bars))
  let places = shown
    .iter()
    .filter(e => {
      interactive_role(e.role) && !e.part && !held(e, bars) && e.named_by(words)
    })
    .filter_map(Element::box)
    .collect()
  shown.filter(e => {
    guard interactive_role(e.role) &&
      !e.part &&
      !e.grabber() &&
      !held(e, bars) &&
      e.box() is Some(b) else {
      return false
    }
    // A foot within a point of the view's top is a row's over the next box.
    let over = views.filter(v => {
      v.y - b.y > b.h / 2.0 &&
      b.y + b.h > v.y + 1.0 &&
      { ..b, y: v.y, h: b.y + b.h - v.y, }.within(v)
    })
    !over.is_empty() &&
    !over
    .iter()
    .any(v => {
      chosen
      .iter()
      .any(c => c.shown(Some(v)).within(v) && v.y - c.y <= c.h / 2.0) ||
      places
      .iter()
      .any(p => {
        // Short of its content's end, where no anchor at an end leaves it, or
        // with the place out of view from the top.
        p.within(v) &&
        (beyond.below > 0.0 || p.y + beyond.above + p.h / 2.0 > v.y + v.h)
      })
    })
  })
}

///|
/// Whether one of `words`, standing clear of `self`, names it: holds its
/// label up to the first comma ("Neem Tree, 540°"), of two characters or
/// more and no number. What lies on it is its own caption.
fn Element::named_by(self : Element, words : Array[Element]) -> Bool {
  guard self.label is Some(label) && self.box() is Some(b) else { return false }
  let name = label.replace_all(old="،", new=",").split(",").to_array()[0].trim()
  guard name.length() > 1 &&
    !name.iter().all(c => c.is_numeric() || ".:°%/ -".contains_char(c)) else {
    return false
  }
  words
  .iter()
  .any(w => {
    w.text is Some(said) &&
    said.contains(name) &&
    w.box() is Some(o) &&
    !o.within(b) &&
    !b.within(o) &&
    !o.overlaps(b)
  })
}

///|
/// Whether `label`, a text, is drawn before `value` on its line, in the same
/// innermost container, as `LabeledContent` lays out a row; or over it, the
/// value's top at or just under the label's foot, their leading edges
/// aligned: at an accessibility text size on iOS and iPadOS, where iOS
/// stacks that row, and at any size on every platform where the two are too
/// long to stand side by side in the row (one wraps, or their widths overrun
/// it) past a symbol's column, as the starter's `PropertyRow` lays them out.
/// A title over its note starts at the row's margin: no label of it.
fn Capture::labels(self : Capture, label : Element, value : Element) -> Bool {
  guard label.id != value.id &&
    label.role == "text" &&
    !label.hidden &&
    label.box() is Some(l) &&
    value.box() is Some(v) &&
    self.around(value) is Some(row) &&
    row.box() is Some(r) else {
    return false
  }
  let l = l.led(self.right_to_left)
  let v = v.led(self.right_to_left)
  let beside = l.x + l.w <= v.x + 0.5 && l.y < v.y + v.h && v.y < l.y + l.h
  let stacks = !(self.variant.platform is MacOS) &&
    self.variant.text_size.has_prefix("accessibility")
  let r = r.led(self.right_to_left)
  let wraps = @cmp.maximum(l.h, v.h) > 1.5 * @cmp.minimum(l.h, v.h)
  let long = l.x - r.x >= symbol_column_least &&
    (wraps || l.x + l.w + v.w + beside_least > r.x + r.w)
  let stacked = (stacks || long) &&
    (l.x - v.x).abs() <= 0.5 &&
    v.y >= l.y + l.h - 0.5 &&
    v.y <= l.y + l.h + stacked_gap_most
  (beside || stacked) && self.around(label).map(a => a.id) == Some(row.id)
}

///|
/// The most points between a stacked row's label and its value: iOS leaves
/// 4 at `accessibility3` on iPadOS, and the starter's `PropertyRow` 4.
let stacked_gap_most : Double = 8.0

///|
/// The least points a row takes past its label's and its value's widths to
/// stand them side by side: 8 between them and, after the value, the Mac
/// Form's 10, the narrowest a platform insets a row.
let beside_least : Double = 18.0

///|
/// The least points a row's label starts from the row's edge after a symbol
/// in the starter's column: 44 on the Mac and 60 on iOS, where a text alone
/// starts 10 and 20 in.
let symbol_column_least : Double = 36.0

///|
/// The id of the row of a Mac's grouped Form that `e` is the value of, as
/// `LabeledContent` lays it out: beside its label, a text before it on its
/// line.
fn Capture::labelled_row(self : Capture, e : Element) -> String? {
  guard self.around(e) is Some(row) && self.form_section(row) else {
    return None
  }
  if self.elements.iter().any(t => self.labels(t, e)) {
    Some(row.id)
  } else {
    None
  }
}

///|
/// Whether `e` labels a row, as `LabeledContent` lays it out: a text with
/// another text after it on its line.
fn Capture::row_label(self : Capture, e : Element) -> Bool {
  self.elements
  .iter()
  .any(t => t.role == "text" && !t.hidden && self.labels(e, t))
}

///|
/// Whether `e` is a row's value, as `LabeledContent` lays it out: a text
/// with another text before it on its line.
fn Capture::row_value(self : Capture, e : Element) -> Bool {
  e.role == "text" && self.elements.iter().any(t => self.labels(t, e))
}

///|
/// Whether `e` is a control whose height on a Mac only its `.controlSize`
/// sets, never a frame: a slider or a radio button.
fn Capture::control_sized(self : Capture, e : Element) -> Bool {
  self.variant.platform is MacOS && (e.role == "slider" || e.role == "radio")
}

///|
/// How tall `e` is hit: its `hit` area's height, as the host reads it, or
/// its drawn one. As UIKit hits it on iOS and iPadOS, too: across a bar's
/// height in a `toolbar`; a field or a picker across its `list_row`;
/// elsewhere its drawn height. A slider in a `list_row` is given the row's
/// too, though UIKit hits it in its own 31 pt alone, which no app changes.
fn Capture::hit_height(self : Capture, e : Element, target : Double) -> Double {
  let drawn = e.hit.map_or(e.height.unwrap_or(1000.0), h => h.h)
  guard !(self.variant.platform is MacOS) else { drawn }
  let among = Array::from_fixed_array(self.elements)
  let mut tall = among
    .iter()
    .filter(t => t.role == "toolbar" && t.id != e.id && held(e, [t]))
    .fold(init=drawn, (h, t) => @cmp.maximum(h, t.height.unwrap_or(0.0)))
  if self.list_row(e, target) is Some(row) {
    tall = @cmp.maximum(tall, row.h)
  }
  tall
}

///|
/// The list row of `e`, a `text_field`, a `picker` or a `slider` on iOS or
/// iPadOS, whose size in a row is the system's: the innermost container
/// holding it, when that is under twice `target` tall, one row of controls,
/// or is a picker's `stacked` under its label, or a slider's `listed`.
fn Capture::list_row(self : Capture, e : Element, target : Double) -> Box? {
  guard !(self.variant.platform is MacOS) &&
    (e.role == "text_field" || e.role == "picker" || e.role == "slider") &&
    self.around(e) is Some(row) &&
    row.box() is Some(b) &&
    (
      b.h < 2.0 * target ||
      self.stacked(e, b) ||
      (e.role == "slider" && self.listed(row, b))
    ) else {
    return None
  }
  Some(b)
}

///|
/// Whether `row`, a container at `b`, is one of a taller container's rows,
/// as a cell is of its list, and no screen or scroll view as tall as it.
fn Capture::listed(self : Capture, row : Element, b : Box) -> Bool {
  row.role == "container" &&
  self.around(row) is Some(list) &&
  list.box() is Some(l) &&
  b.h < l.h - 0.5
}

///|
/// The most a stock Form row leaves under what it holds on iOS and iPadOS,
/// in points, to half a point as frames round (iOS 27.2: 15).
let row_foot : Double = 15.5

///|
/// The space iOS leaves between a stock `DatePicker` and the label it puts
/// it under, in points (iOS 27.2, at every text size measured).
let label_gap : Double = 4.0

///|
/// Whether `e` is a picker iOS put under its label in `row`, as it does where
/// the two are too long to stand side by side: at the row's foot, under
/// nothing but that label. A menu's is in the picker's own, so the menu is
/// the one element there; a `DatePicker`, told by the date that is its
/// `value`, is `label_gap` under the last of its label's texts. One the app
/// frames tall floats in its row, and one it stacks under a text is as far
/// from it as the app says.
fn Capture::stacked(self : Capture, e : Element, row : Box) -> Bool {
  guard e.role == "picker" &&
    e.box() is Some(b) &&
    row.y + row.h - (b.y + b.h) <= row_foot else {
    return false
  }
  let mut label_foot : Double? = None
  for t in self.elements {
    guard t.id != e.id &&
      !grouping(t.role) &&
      t.box() is Some(o) &&
      o.within(row) else {
      continue
    }
    guard t.role == "text" else { return false }
    label_foot = Some(@cmp.maximum(label_foot.unwrap_or(o.y), o.y + o.h))
  }
  match label_foot {
    None => true
    // Each frame rounds to half a point.
    Some(foot) => e.value is Some(_) && (b.y - foot - label_gap).abs() <= 0.5
  }
}

///|
/// The id UIKit gives the grabber it draws atop a sheet with detents
/// (`.presentationDetents`, iOS 27.2): a control of the system's, which the
/// app neither draws nor sizes.
let sheet_grabber : String = "SheetGrabber"

///|
/// Whether `e` is UIKit's grabber of a sheet with detents.
fn Element::grabber(self : Element) -> Bool {
  self.id == sheet_grabber && self.role == "button"
}

///|
/// The width a sheet's bar gives a lone symbol on iOS and iPadOS, whatever
/// its label's frame, to half a point as frames round: help layout's Close,
/// framed 44 pt, reads 42 × 42 there in every capture of the QA trial of 0.1.182 (iOS 27.2). A pushed
/// screen's bar gives the frame its 44.
let sheet_bar_symbol : Double = 42.0

///|
/// Whether `e` is a button the bar of a sheet with detents (one with UIKit's
/// grabber) holds at its lone symbol's width or wider: a width the bar sets.
fn Capture::sheet_bar_clamped(self : Capture, e : Element) -> Bool {
  !(self.variant.platform is MacOS) &&
  e.role == "button" &&
  e.width.unwrap_or(0.0) >= sheet_bar_symbol - 0.5 &&
  self.elements.iter().any(g => g.grabber()) &&
  held(e, self.elements.iter().filter(t => t.role == "toolbar").collect())
}

///|
/// How wide `e` is hit: a picker its `list_row`'s width, a one-letter choice
/// drawn narrow; a button a sheet's bar clamps (`sheet_bar_clamped`) the
/// target, as the bar, not the app, sets it; else its `hit` area's, as the
/// host reads it, or its own.
fn Capture::hit_width(self : Capture, e : Element, target : Double) -> Double {
  match self.list_row(e, target) {
    Some(row) if e.role == "picker" => row.w
    _ if self.sheet_bar_clamped(e) => target
    _ => e.hit.map_or(e.width.unwrap_or(1000.0), h => h.w)
  }
}

///|
/// How much fainter than its color a small text's smoothed edges may have it
/// measured (a large one's strokes are wide enough to show it whole), as a share of its contrast: 0.07 for 10 pt text on macOS 27.2.
let smoothed : Double = 0.1

///|
/// How an element's text reads against what it is drawn on.
priv enum Legible {
  /// It shows no text to judge: none, hidden or disabled.
  NoText
  /// It reaches the contrast it needs.
  Reads
  /// It falls short: the colors measured, and the contrast it has and needs.
  Faint(fg~ : @tokens.Rgb, bg~ : @tokens.Rgb, have~ : Double, need~ : Double)
  /// Nothing says whether it does, and why.
  Unsure(String)
}

///|
/// Whether what `self` shows is its prompt: a field with no text.
fn Element::shows_prompt(self : Element) -> Bool {
  self.prompt is Some(_) && self.text.unwrap_or("") == ""
}

///|
/// How `e`'s text reads: a text's or a field's own, an empty field's its
/// prompt, a control's its label.
/// Text of no known size is judged only where every size answers alike.
fn Capture::legible(self : Capture, e : Element) -> Legible {
  let words = if interactive_role(e.role) && e.role != "text_field" {
    e.label
  } else if e.shows_prompt() {
    e.prompt
  } else {
    e.text
  }
  // Its axis labels and annotations are drawn in it and read by no host.
  if e.role == "chart" && !e.hidden {
    return Unsure(
      "the text a chart draws (its axis labels, its annotations) is in no element",
    )
  }
  guard !e.hidden && e.enabled && !e.part && words is Some(w) && w != "" else {
    return NoText
  }
  if self.variant.platform is MacOS &&
    e.heading &&
    held(e, self.elements.iter().filter(s => s.role == "sidebar").collect()) {
    return Unsure(
      "macOS draws a sidebar's section headers, in a grey of its own below 4.5:1",
    )
  }
  guard e.foreground.bind(@tokens.Rgb::parse) is Some(fg) &&
    e.background.bind(@tokens.Rgb::parse) is Some(bg) else {
    return Unsure(
      "its host could not tell its text's color from the pixels (a control that is an icon or a picture has none)",
    )
  }
  let have = @tokens.contrast(fg, bg)
  let bold = @tokens.bold(e.weight)
  let most = @tokens.minimum_contrast(@tokens.large_text(0.0, bold))
  let need = match e.points {
    Some(points) => @tokens.minimum_contrast(@tokens.large_text(points, bold))
    None => @tokens.minimum_contrast(true)
  }
  let small = need > @tokens.minimum_contrast(true)
  if have < need && small && e.measured && have >= need * (1.0 - smoothed) {
    Unsure(
      "measured so little under the contrast it needs that its smoothed edges may be all it lacks",
    )
  } else if have < need {
    Faint(fg~, bg~, have~, need~)
  } else if e.points is None && have < most {
    Unsure(
      "its host could not tell its text's size, and it reads only if it is large",
    )
  } else {
    Reads
  }
}

///|
/// Elements a rule could not judge, so that no finding is read as a pass.
#derive(Eq, Debug, ToJson)
pub struct Unjudged {
  rule : String
  /// How many it could not judge, of how many it is for.
  elements : Int32
  of : Int32
  why : String
}

///|
/// What the rules could not judge in `captures`, each rule and reason once.
pub fn unjudged(captures : Array[Capture]) -> Array[Unjudged] {
  let mut texts = 0
  let unsure : Map[String, Int32] = Map([])
  let mut drawn = 0
  let mut measured = 0
  let mut planes = 0
  let mut faded = 0
  // Text and how much of it has no known size: all, that of a platform with
  // Dynamic Type, the Mac's.
  let every = Ref((0, 0))
  let scaled = Ref((0, 0))
  let mac = Ref((0, 0))
  for c in captures {
    // An iPad's inspector is glass, as its sidebar is.
    let glass = if c.variant.platform is IPadOS { c.inspectors() } else { [] }
    let system = c.elements
      .iter()
      .filter(e => e.role == "toolbar" || e.role == "sidebar")
      .collect() +
      glass
    for e in c.elements {
      if e.role == "container" &&
        !e.hidden &&
        !e.table_part() &&
        e.box() is Some(_) &&
        !held(e, system) &&
        !glass.any(g => g.id == e.id) {
        planes += 1
        if e.background is None {
          faded += 1
        }
      }
      match c.legible(e) {
        NoText => ()
        Unsure(why) => {
          texts += 1
          unsure[why] = unsure.get(why).unwrap_or(0) + 1
        }
        _ => texts += 1
      }
      if e.hidden {
        continue
      }
      if e.foreground is Some(_) {
        drawn += 1
        if e.measured {
          measured += 1
        }
      }
      guard e.text is Some(t) && t != "" else { continue }
      let platform = c.variant.platform
      for
        group in [
          (every, true),
          (scaled, platform.dynamic_type()),
          (mac, platform is MacOS),
        ] {
        if group.1 {
          let (unsized, of) = group.0.val
          group.0.val = (
            unsized + (if e.points is None { 1 } else { 0 }),
            of + 1,
          )
        }
      }
    }
  }
  let found = []
  let add = (rule : Rule, elements : Int32, of : Int32, why : String) => {
    if elements > 0 {
      found.push({ rule: @help.Table::code(rule), elements, of, why, })
    }
  }
  for why, n in unsure {
    add(Contrast, n, texts, why)
  }
  add(
    Token,
    measured,
    drawn,
    "a text's color is measured on its pixels, near its token's and not exact",
  )
  add(
    Token,
    faded,
    planes,
    "a container's fill is not read where less than 3 points of it are left in the open, as where a bar covers or fades the rest, or a drawing in it or behind it shows there",
  )
  for
    s in [
      (TypeScale, every),
      (Readable, every),
      (Scaling, scaled),
      (MacSizing, mac),
    ] {
    let (unsized, of) = s.1.val
    add(s.0, unsized, of, "its host could not tell its text's size")
  }
  found
}

///|
/// The scenario of more items than the screen holds, as the starter names
/// it: the state `many_fits` judges.
let many_state : String = "list-many"

///|
/// What the rules find in `captures`, of which `scoped` are those in scope,
/// against the design system `system`.
/// `starter` holds the starter's sentences (`starter_words`), its source's
/// and each locale's; `reference` is the design plan's (`reference`).
pub fn run(
  captures : Array[Capture],
  scoped : Array[String],
  system : @tokens.DesignSystem,
  starter~ : Array[String] = [],
  reference? : Reference,
) -> Array[Found] {
  let gather = Gather([])
  // The first screen against the kind the plan's Reference follows.
  if reference is Some(reference) {
    followed(captures, reference, system, gather)
  }
  for c in captures {
    let id = c.id()
    let appearance = c.variant.appearance
    let sheet = c.sheet()
    let fields = c.fields()
    let reply = if c.docked_reply(fields) { Some(fields[0].id) } else { None }
    let off = c.scrolled_off(
      conversation=reference is Some(r) && r.kind is Conversation,
      reply~,
    )
    if !off.is_empty() && c.beyond is Some(beyond) {
      gather.add(
        OpensScrolled.finding(
          "\{c.screen}/\{c.state}",
          "the screen opens scrolled, \{beyond.above} pt of its content above its scroll view's top: \{names(off, called=Element::called)} \{if off.length() == 1 { "is" } else { "are" }} out of sight there, in \{id}",
          "start it at its top (no `.defaultScrollAnchor(.bottom)`, nor a scroll as it appears), or fit its content in the view at this size; a drawing opened at a place shows it whole and names it in its words (`tide-xcode help screens`, Where a long drawing opens); or explain why it may stay",
        ),
        id,
      )
    }
    for e in c.elements {
      if e.hidden {
        continue
      }
      let at = c.at(e.id)
      // Contrast and tokens.
      if c.legible(e) is Faint(fg~, bg~, have~, need~) {
        // Each color named by its hex, and the tokens of its role that draw
        // it: a ground by its backgrounds', the text by its foregrounds'.
        let named = (rgb : @tokens.Rgb, on : @tokens.Rgb?) => {
          match system.names_of(rgb, appearance, c.variant.platform, on?) {
            [] => rgb.hex()
            names => "\{rgb.hex()} (\{names.map(n => "`\{n}`").join(", ")})"
          }
        }
        gather.add(
          Contrast.finding(
            at,
            "\{e.called()} is \{named(fg, Some(bg))} on \{named(bg, None)}, \{@tokens.ratio(have)}, below \{@tokens.ratio(need)}, in \{id}",
            if c.headed_by(e) is Some(_) {
              "iOS draws a section's header in a grey of its own: give it a color token that reads on its background, as the starter's `text.secondary` does, `header: { Text(…).foregroundStyle(DesignTokens.Colors.textSecondary) }`"
            } else if e.shows_prompt() {
              "iOS draws an empty field's prompt in a grey of its own: give it a color token that reads, as the starter's title does, `prompt: Text(…).foregroundStyle(DesignTokens.Colors.textSecondary)`"
            } else if interactive_role(e.role) {
              "use a foreground and background token pair the design system checks for contrast; a drawing beside the control's words goes in a `Canvas`, whose colors are no words'; one behind them, a `Canvas` too, is the ground they are read on"
            } else {
              "use a foreground and background token pair the design system checks for contrast"
            },
          ),
          id,
        )
      }
      // A text's measured colors are near its tokens', not exact.
      let exact = (color : String?) => {
        if e.measured {
          None
        } else {
          color.bind(@tokens.Rgb::parse)
        }
      }
      let fg = exact(e.foreground)
      let bg = exact(e.background)
      // A foreground is drawn over its background; a background over the
      // window, unless a stock container draws it.
      let fill = if c.stock(e, sheet~) { None } else { bg }
      for drawn in [(fg, bg), (fill, None)] {
        if drawn.0 is Some(rgb) &&
          system.token_of(
            rgb,
            appearance,
            c.variant.platform,
            background?=drawn.1,
          )
          is None {
          let fix = match
            @tokens.system_color_of(
              rgb,
              c.variant.platform,
              appearance,
              background?=drawn.1,
            ) {
            Some(name) =>
              "it is the system color `\{name}` here: name it in a token of the design system, and use that token"
            None =>
              "use a color of `DesignTokens.Colors`, or add the color to the design system"
          }
          gather.add(
            Token.finding(
              at,
              "`\{e.id}` renders \{rgb.hex()}, no color token in \{appearance}",
              fix,
            ),
            id,
          )
        }
      }
      // VoiceOver.
      let named = e.label is Some(l) && l != ""
      if interactive_role(e.role) && !named {
        gather.add(
          Label.finding(
            at,
            "`\{e.id}` is a \{e.role} VoiceOver reads no name for",
            "give it an accessibility label saying what it does",
          ),
          id,
        )
      }
      if e.role == "image" && !named {
        gather.add(
          ImageLabel.finding(
            at,
            "the image `\{e.id}` is neither hidden from VoiceOver nor described",
            "describe what it conveys, or hide it from VoiceOver if it is decorative",
          ),
          id,
        )
      }
      // A chart that draws no mark.
      if e.role == "chart" && e.blank {
        gather.add(
          ChartEmpty.finding(
            at,
            "`\{e.id}` draws nothing but its axes and grid: no mark of its data shows",
            "check the marks' scale types (a `BarMark` given `height:` draws nothing on a numeric `y`, nor a `BarMark` or `RectangleMark` given `width:` or `height:` `.ratio(…)` on a numeric scale: make that axis categorical, `.value(\"…\", String(index))`, or give the width in points, `.fixed(6)`), then capture again",
          ),
          id,
        )
      }
      // Text.
      if (e.text is Some(_) || e.shows_prompt() || e.passed_over is Some(_)) &&
        !e.localized &&
        !e.verbatim {
        gather.add(
          Localized.finding(
            at,
            match e.passed_over {
              Some(words) =>
                "`\{e.id}` draws \"\{words}\" in the source's words, though `\{c.variant.locale}` has the string `\{words}` in its own"
              None if e.shows_prompt() =>
                "`\{e.id}`'s prompt is not drawn in `\{c.variant.locale}`'s words"
              None => "`\{e.id}` is not drawn in `\{c.variant.locale}`'s words"
            },
            if e.passed_over is Some(_) {
              "draw a string of the app's as `Text(\"…\", bundle: .module)`, interpolated into its sentence's `Text`, which takes the view's locale, not as a `String`, which takes the process's; a word of the sample's (`Sample.xcstrings`) is looked up where the scenario is built and kept in the fixtures, `world.fixtures`, never looked up by the reducer, whose steps run after (`tide-xcode help project`)"
            } else if e.shows_prompt() {
              "add its string to the `\{c.variant.locale}` table; if it is there, give SwiftUI's field `prompt: Text(\"…\", bundle: .module)`, and a field of UIKit's or AppKit's the `String(localized:)` of a `LocalizedStringResource` whose `locale` is the view's (`\\.locale`), as `tide-xcode help screens`' `Composer` does: a plain `String(localized:)` takes the process's"
            } else {
              "add its string to the `\{c.variant.locale}` table; if it is there, draw it as `Text(\"…\", bundle: .module)`, which takes the view's locale, not as a `String`, which takes the process's; or mark it verbatim if it is not to be translated"
            },
          ),
          id,
        )
      }
      // A month the system names by CLDR's fallback, its locale's calendar
      // data missing: whatever `localized` says, as no catalog wrote it.
      let months = fallen_back(c, e, captures)
      if !months.is_empty() {
        gather.add(
          Localized.finding(
            at,
            "`\{e.id}` draws `\{months.join("`, `")}`, the placeholder CLDR gives for a month the system has no name for in `\{c.variant.locale}`, where another locale's capture of the state names it",
            "name the month from the string catalog in this locale (a key per month, `Text(\"Apr\", bundle: .module)` beside the day the formatter draws), not with a `Date.FormatStyle` or `DateFormatter` month the system lacks data for",
          ),
          id,
        )
      }
      if e.role == "text" &&
        e.text is Some(t) &&
        starter.contains(t.trim().to_owned()) {
        gather.add(
          StarterWords.finding(
            at,
            "`\{e.id}` says the starter's \"\{t.trim()}\", a sentence of its to-do list",
            "write what this app's screen says: where its records are, what failed and what to do, or what to add first, in its own subject",
          ),
          id,
        )
      }
      // A field of one line scrolls its typed value as it is edited; a
      // thread's docked reply is a sentence read back before it is sent.
      let scrolls = e.role == "text_field" &&
        !e.multiline &&
        e.cut is None &&
        reply != Some(e.id)
      // The name is whole elsewhere, so the system may end it in the bar: on
      // a Mac in the same window; on iOS and iPadOS, scrolled, the page has
      // said it, in its heading or its large title, before its bar took it.
      let taken = e.id == "navigation-title" &&
        (match c.variant.platform {
          MacOS => e.cut is None && c.says_whole(e)
          _ => c.beyond is Some(beyond) && beyond.above > 0
        })
      if e.truncated && !scrolls && !taken {
        // A view that clips it cuts it where no scroll shows the rest: the
        // room's edge beside an inspector.
        let (message, fix) = match e.cut {
          None if reply == Some(e.id) && !e.multiline =>
            (
              "`\{e.id}`, the thread's docked reply, is held to one line its draft runs past: the draft is cut off",
              "wrap the draft and grow the field with it, at least 44 pt, Send at the foot of its last line, as `tide-xcode help screens`' `Composer` does (a `UITextView` that does not scroll, sized by `sizeThatFits`); or explain why it may stay",
            )
          Some("top" | "bottom" as edge) if e.id == "navigation-title" &&
            c.variant.platform is MacOS =>
            (
              "`\{e.id}`, the window's title, is taller than the line macOS gives it: its letters are cut off at the \{edge}",
              "title the window in the app's own words and draw these as a heading in the content, which no line cuts (`tide-xcode help scripts`); or explain why it may stay",
            )
          Some("left" | "right" as edge) if e.id == "navigation-title" &&
            c.variant.platform is MacOS =>
            (
              "`\{e.id}`, the window's title, has a stroke past the \{c.edge_named(edge)} end of the line macOS clips it to: the stroke is cut off, and the letter may read as another",
              "on the Mac begin the title with an en space, U+2002, which gives the stroke its room (`tide-xcode help scripts`), or with a word whose first letter keeps within the line; or explain why it may stay",
            )
          None if e.id == "navigation-title" && c.variant.platform is MacOS =>
            (
              "`\{e.id}`, the window's title, is longer than its bar has room for: macOS ends it in an ellipsis, and nothing else here says it whole",
              "say the name whole in its row, or title the window in fewer words of the app's own and say the name whole in the content, as a heading; or explain why it may stay",
            )
          Some(edge) =>
            (
              "`\{e.id}` runs past the \{c.edge_named(edge)} edge of the view that clips it: its words there are cut off",
              "place its words where the room holds them (on a mark's other side, or wrapped in the width left), or size the room by its words; or explain why it may stay",
            )
          None =>
            (
              "`\{e.id}` does not fit its width: it is cut off",
              "give it the width it needs at large text sizes (in a Form row, its name over its control), or explain why it may stay",
            )
        }
        gather.add(Truncated.finding(at, message, fix), id)
      }
      if c.past_edge(e) is Some(past) {
        gather.add(
          PastEdge.finding(
            at,
            "`\{e.id}` runs past the window's \{past}, in \{id}",
            "let what widens its stack narrow: words wrap (no `.fixedSize()` or `.lineLimit(1)` on a button's label), a row turns into a column at large text sizes (`ViewThatFits`), a drawing takes the width it is given; or explain why it may stay",
          ),
          id,
        )
      }
      // Keyed apart from a cut of the same element: an explanation of a
      // row's cut never clears its name broken inside a word.
      if e.broken {
        gather.add(
          Truncated.finding(
            "\{at}:broken",
            "`\{e.id}` does not fit its width: a word of it is broken inside",
            "give it the width it needs at large text sizes (in a Form row, its name over its control), or explain why it may stay",
          ),
          id,
        )
      }
      if e.covered {
        gather.add(
          Covered.finding(
            at,
            "words are hidden in `\{e.id}`: something opaque is drawn over more than half of a text there",
            "lay the two out one beside the other (a `VStack`, not an `.overlay` or an offset), give a text that runs out of the view above the height it needs, or explain why the words may be covered",
          ),
          id,
        )
      }
      // Keyed apart from a text hidden whole: an explanation of the one
      // never clears the other.
      if !e.under.is_empty() {
        let hidden = e.under.map(o => {
          match o.element {
            Some(control) =>
              "\"\{o.words}\" of `\{e.id}` under `\{control}` (\"\{o.over}\")"
            None => "\"\{o.words}\" under `\{e.id}` (\"\{o.over}\")"
          }
        })
        gather.add(
          Covered.finding(
            "\{at}:under",
            "a control hides part of a line of text: \{hidden.join("; ")}",
            "give the text the height it needs (`.fixedSize(horizontal: false, vertical: true)` where a frame or a stack squeezes it) and set the control clear of it, or explain why the words may be hidden",
          ),
          id,
        )
      }
      if !e.overlaps.is_empty() {
        let pairs = e.overlaps.map(o => {
          match o.element {
            Some(other) if other != e.id =>
              "\"\{o.words}\" over `\{other}`'s \"\{o.over}\""
            _ => "\"\{o.words}\" over \"\{o.over}\""
          }
        })
        gather.add(
          Overlapping.finding(
            at,
            "texts are drawn over each other in `\{e.id}`: \{pairs.join("; ")}",
            "move them apart, or grow the layout with the text (labels on a radius or a frame that grows with Dynamic Type, or a stack in place of positions); never cap their text size, which AD-074 forbids for words a person reads; or explain why they may overlap",
          ),
          id,
        )
      }
      let target = system.minimum_target(c.variant.platform)
      let narrow = c.hit_width(e, target) < target
      let short = c.hit_height(e, target) < target &&
        !c.form_field(e) &&
        !(c.control_sized(e) && e.height.unwrap_or(0.0) >= regular_height - 0.5)
      // UIKit's grabber is the sheet's, a part the system draws.
      if interactive_role(e.role) &&
        !e.part &&
        !e.grabber() &&
        (narrow || short) {
        gather.add(
          Target.finding(
            at,
            "`\{e.id}` is smaller than \{target} pt on \{c.variant.platform.name()}",
            if !narrow && c.control_sized(e) {
              let drawn = if e.role == "slider" {
                "Slider's hit area"
              } else {
                "radio button"
              }
              "draw it at `.controlSize(.regular)` or larger, as a frame leaves a \{drawn} as tall as its control size, or explain why it may stay"
            } else if e.role != "slider" || narrow {
              "enlarge its hit area to the platform's minimum, or explain why it may stay"
            } else {
              "put it in a List's or Form's row, as a frame leaves a stock Slider's hit area 31 pt tall, or explain why it may stay"
            },
          ),
          id,
        )
      }
    }
  }
  let tool = reference is Some(r) && r.kind is Tool
  let place = reference is Some(r) && r.kind is Place
  for c in captures {
    taste(c, captures, gather, tool~, place~)
    title_bar(c, gather)
    // Spacing: the gaps and edges the app sets between its own elements.
    spacing(c, captures, system, gather, place~)
  }
  // The bar: what top apps do and generic ones do not, where measured.
  bar(captures, gather, reference)
  // A list of many its screen holds whole, at the base text size; a plan
  // of a place shows the whole place by design.
  for c in captures {
    guard !place else { break }
    if c.state == many_state &&
      c.variant.text_size == "large" &&
      c.beyond is None {
      gather.add(
        ManyFits.finding(
          "\{c.screen}/\{c.state}",
          "`\{c.state}` shows all it holds at `large`: nothing of it scrolls or reaches past the screen",
          "give it more items than its largest screen holds at `large`, in the one file of sample content; a `Fit` grid more than it fits at `least` (`tide-xcode help layout`)",
        ),
        c.id(),
      )
    }
  }
  // Text that does not scale: the same element, the same variant but the
  // text size, the same points at `large` and an accessibility size.
  for c in captures {
    guard c.variant.text_size == "large" else { continue }
    for d in captures {
      guard d.screen == c.screen &&
        d.state == c.state &&
        d.variant.platform == c.variant.platform &&
        d.variant.size == c.variant.size &&
        d.variant.appearance == c.variant.appearance &&
        d.variant.locale == c.variant.locale &&
        d.variant.text_size.has_prefix("accessibility") else {
        continue
      }
      for e in c.elements {
        guard e.text is Some(_) && !e.hidden && e.points is Some(p) else {
          continue
        }
        for f in d.elements {
          if f.id == e.id && f.points == Some(p) {
            gather.add(
              Scaling.finding(
                c.at(e.id),
                "`\{e.id}` stays \{p} pt at \{d.variant.text_size}",
                "set it in a text style, or a custom font relative to one, so it follows Dynamic Type",
              ),
              d.id(),
            )
          }
        }
      }
    }
  }
  // A script that reads small, drawn on the Mac at Latin's size.
  small_script(captures, gather)
  // Coverage: each screen and state in scope, in every required variant.
  let states : Array[(String, String)] = []
  for c in captures {
    if scoped.contains(c.id()) && !states.contains((c.screen, c.state)) {
      states.push((c.screen, c.state))
    }
  }
  for state in states {
    let (screen, name) = state
    let mine = captures.filter(c => c.screen == screen && c.state == name)
    let lacking = []
    for a in system.appearances() {
      if !mine.iter().any(c => c.variant.appearance == a) {
        lacking.push("appearance `\{a}`")
      }
    }
    for l in system.locales() {
      if !mine.iter().any(c => c.variant.locale == l) {
        lacking.push("locale `\{l}`")
      }
    }
    // Text sizes only where text scales: macOS has no Dynamic Type.
    let scaled = mine.iter().any(c => c.variant.platform.dynamic_type())
    for t in system.text_sizes() {
      if scaled && !mine.iter().any(c => c.variant.text_size == t) {
        lacking.push("text size `\{t}`")
      }
    }
    if !lacking.is_empty() {
      gather.add(
        Coverage.finding(
          "\{screen}/\{name}",
          "`\{screen}/\{name}` has no capture in \{lacking.join(", ")}",
          "capture `\{screen}/\{name}` in each, then run the review again",
        ),
        "\{screen}/\{name}",
      )
    }
  }
  gather.found()
}

///|
/// The months of CLDR's fallback pattern `e`'s text and label hold, `M01` to
/// `M12`, each a word of its own: what a date formatter draws for a month in
/// a locale whose calendar data the system lacks (iOS 27.2's Dhivehi draws
/// April 10 `M04 10`, seen in a QA trial of 0.1.180).
fn fallback_months(e : Element) -> Array[String] {
  let cs = " \{e.text.unwrap_or("")} \{e.label.unwrap_or("")} ".to_array()
  let word = (c : Char) => c.is_ascii_alphabetic() || c.is_ascii_digit()
  let months = []
  for i in 1..<(cs.length() - 3) {
    let month = "M\{cs[i + 1]}\{cs[i + 2]}"
    if cs[i] == 'M' &&
      !word(cs[i - 1]) &&
      !word(cs[i + 3]) &&
      cs[i + 1].is_ascii_digit() &&
      cs[i + 2].is_ascii_digit() &&
      month >= "M01" &&
      month <= "M12" &&
      !months.contains(month) {
      months.push(month)
    }
  }
  months
}

///|
/// The fallback months `e` draws that a capture of `c`'s screen and state in
/// another locale, on its platform, holds nowhere: the app's own words (a
/// part's `M10`) read the same in every locale, a formatter's month does not.
fn fallen_back(
  c : Capture,
  e : Element,
  captures : Array[Capture],
) -> Array[String] {
  fallback_months(e).filter(m => {
    captures
    .iter()
    .any(o => {
      o.screen == c.screen &&
      o.state == c.state &&
      o.variant.platform == c.variant.platform &&
      o.variant.locale != c.variant.locale &&
      !o.elements.iter().any(x => fallback_months(x).contains(m))
    })
  })
}
