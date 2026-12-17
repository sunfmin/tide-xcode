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
  /// Sample content that reads as developer text.
  Sample
  /// A list of many items its screen holds whole.
  ManyFits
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
    Scaling,
    Target,
    ImageLabel,
    Token,
    Repeated,
    Primary,
    MacNavigation,
    MacToolbar,
    MacSizing,
    Readable,
    Card,
    Backgrounds,
    Spacing,
    TypeScale,
    Sample,
    ManyFits,
  ]
}

///|
/// The severity of the rule's findings.
pub fn Rule::severity(self : Rule) -> @design.Severity {
  match self {
    Contrast | Label | Localized | Coverage => Error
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
    Truncated => ["AD-074", "AD-124"]
    Scaling => ["AD-074", "AD-121"]
    Target => ["AD-068", "AD-069", "AD-070", "AD-175"]
    ImageLabel => ["AD-083", "AD-084"]
    Token => ["AD-021", "AD-022", "AD-159", "AD-182"]
    Repeated => ["AD-143", "AD-144"]
    Primary => ["AD-196", "AD-145", "AD-173"]
    MacNavigation => ["AD-166", "AD-176"]
    MacToolbar => ["AD-166", "AD-173"]
    MacSizing => ["AD-175"]
    Readable => ["AD-168", "AD-169"]
    Card => ["AD-170", "AD-161", "AD-150"]
    Backgrounds => ["AD-162", "AD-171"]
    Spacing => ["AD-151", "AD-183"]
    TypeScale => ["AD-151", "AD-144"]
    Sample => ["AD-188", "AD-191"]
    ManyFits => ["AD-190"]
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
    Scaling => "text_scaling"
    Target => "target_size"
    ImageLabel => "image_label"
    Token => "off_token"
    Repeated => "repeated_text"
    Primary => "primary_action"
    MacNavigation => "mac_navigation"
    MacToolbar => "mac_toolbar"
    MacSizing => "mac_sizing"
    Readable => "readable_width"
    Card => "card"
    Backgrounds => "backgrounds"
    Spacing => "spacing"
    TypeScale => "type_scale"
    Sample => "sample_content"
    ManyFits => "many_fits"
  }
}

///|
pub impl @help.Table for Rule with fn help(self) {
  match self {
    Contrast =>
      "Error. Visible, enabled text, a control's label and an empty field's `prompt` among it, whose `foreground` on `background` is below 4.5:1, or 3:1 at 18 pt and above or bold (AD-075). Hidden and disabled elements are not judged. Not judged either, and counted under `unjudged`: text whose color its host could not tell from the pixels (a control that is an icon or a picture, a `Canvas` or an image whatever its label says, where a caption beside the picture is judged; a Mac's switch or graphical `DatePicker`, text over a picture, text partly under a bar, a row scrolled under words that do not scroll with it, as those of a bar the app insets), text of no known size between 3:1 and 4.5:1, small text `measured` up to \{smoothed * 100.0}% under what it needs, as smoothed edges measure small text that much fainter, the section headers of a Mac's sidebar, which macOS itself draws at about 2.1:1, and the text a Swift Charts `Chart` draws, its axis labels and annotations, which no host reads as an element: each `chart` is counted, and its text judged only in the image (Swift Charts' own axis grey is under 4.5:1 in light; draw it in a color token). A control's words are judged by their own color, whatever shapes it draws beside them; where one draws no text of SwiftUI's, as a wrapped AppKit or UIKit view, shapes may be read as words, and go in a `Canvas`. A stock section header or footer of a List or Form on iOS and iPadOS is judged, and in light fails: iOS's own grey is under 4.5:1 on the grouped background (a header's 3.6 to 3.9:1), and the app sets another. Draw each in a color token that reads there, as the starter's `text.secondary` does: `Section { … } header: { Text(…).foregroundStyle(DesignTokens.Colors.textSecondary) }`. So is an empty field's prompt there, and fails: iOS's own is about 1.7:1 in light and 2.5:1 in dark. Draw it in a token too, on iOS and iPadOS alone, `prompt: Text(…).foregroundStyle(DesignTokens.Colors.textSecondary)`: on macOS a prompt given a color leaves the caret's side of the field, and its host reads no prompt, so none is judged or counted there."
    Label =>
      "Error. A visible `button`, `link`, `toggle`, `text_field`, `slider`, `tab`, `menu`, `picker` or `back` with no `label` (AD-082). A stock control's `part` (a stepper's arrow or half, a scroller's, the switch of an iOS `Toggle`) carries its control's name: unnamed, its control is."
    Localized =>
      "Error. Visible text the evidence marks `localized: false`: the locale's strings lack it (`check` names each such key and where the sources use it), or it is a title (`navigation-title`) drawn in the source language though the locale's strings have it. Text marked `verbatim` (a name, a number the user typed) is not judged, nor is text that reads the same in two locales (AD-097, AD-122)."
    Coverage =>
      "Error. A screen and state in scope lacking a capture in `light` or `dark`, in one of the design system's locales, or at one of its text sizes on iOS and iPadOS, macOS having no Dynamic Type (AD-024, AD-074, AD-122)."
    Truncated =>
      "Warning. An element the host marks `truncated`: its words do not fit the width it is drawn in. On iOS and iPadOS six things are looked at: the value a menu `Picker` draws, cut with an ellipsis (`Ev…hs`); a `text` of one line whose words are wider than its frame and which draws an ellipsis (`Κατασκευασ…`, a `LabeledContent`'s label beside its value); a text broken inside a word (`La/st/do/ne`), as one wrapped between its words is not; and a `text_field` of a vertical axis held to one line its value is wider than, which draws no mark; a bar's title, large or inline, drawn with an ellipsis (`December 20…`); and an empty field's one-line `prompt` drawn with one, whichever its axis. A title or a prompt iOS tightens or shrinks until it is whole is not marked. No other cut is marked (the last of several lines, a text alone in its Form row, a typed value in a `TextField` of one line, which scrolls, a button's label), nor one in a `Stepper`'s label, whose texts iOS gives no element: they are only in its halves' `label`, so a word broken there is in no evidence. Nothing is marked on macOS. Look at the image for those (AD-074, AD-124)."
    Scaling =>
      "Warning. Text whose `points` are the same at `large` and at an accessibility size, the variant otherwise the same (AD-074, AD-121)."
    Target =>
      "Warning. A visible control narrower or shorter than the design system's target on its platform: `controls.minimum_target`, 44 pt or more, on iOS and iPadOS; on macOS, where a control's size is its `.controlSize`, 20 pt, a `small` control's height. On iOS and iPadOS a control is measured by its hit area as UIKit hits it: in a `toolbar`, by the bar's height and its `hit` area's width, which UIKit gives its own button (a plain `+`) and not a label the app frames; a `text_field`, or a `picker` (a menu `Picker`, a `DatePicker`), in a list row (its innermost `container`, under twice the target tall, or of any height where a `picker` is all it holds and stands at its foot, as iOS puts a long value under its label, or a `DatePicker` stands there \{label_gap} pt under texts alone, as iOS puts one under a long label), by the row's height, a `picker` by its width too, the app's own button there by its frame. A `slider` in a list row, a `container` of any height shorter than the one around it, is measured by the row's height and its own width. UIKit gives a stock `Slider` no more than the 31 pt it draws: its hit testing takes no touch above or below them, in a row or under a taller `.frame`, and within them only one on the thumb drags it (iOS 27.2). That height is the system's, so in a row it is not judged; in no row it warns, and no frame clears it: put it in a List's or Form's row, or explain it. On macOS a List row's button is measured by its `hit` area, the row a click selects; a `text_field` in a grouped Form's section is as tall as the system draws it (\{form_field_height} pt) and its height not judged, a shorter one is. A `slider` on macOS is hit in the height its `.controlSize` draws and no more, whatever its row or `.frame`: one as tall as `.regular` draws it (\{slider_height} pt) or taller has its height not judged, anywhere; a shorter one (`.small`, `.mini`, or scaled down) warns, and `.controlSize(.regular)` clears it (macOS 27.2). A stock control's `part` is sized by the system and not judged (AD-068, AD-069, AD-070, AD-175)."
    ImageLabel =>
      "Warning. An `image` neither `hidden` from VoiceOver, as a decorative one is, nor given a `label` (AD-083, AD-084)."
    Token =>
      "Warning. A `foreground` or `background` that is no color token of the design system as the capture's platform draws it in that appearance: a system color at its value there, a translucent one over the element's `background`, a background over the window. No text a host captured is judged, as its colors are `measured`, near its token's and not exact (counted under `unjudged`): draw every text in a token of `DesignTokens.Colors`. A `container`, `sidebar` or `toolbar` filled with a system background a stock container draws (a grouped List's or Form's background and sections, elevated in a sheet or a split view's column) is the system's, not judged; nor is a `container` under a bar or between it and the window's edge, where iOS fades what scrolls there, all of it or all but a strip under 3 points thick, which may be only a separator: the host reads no `background` of it (counted under `unjudged`): `scroll:` the scenario to show it in the open; nor is what only shows the Liquid Glass of an iPad's sidebar or inspector, nor a stock grouped Form's sections on that glass, of which the host reads no `background`, where a row or a column the app fills is; nor is a Mac `Table`'s row, alternating or selected, its cells `container`s that are a `part`, nor the Table around them where it shows a row's fill. The fix names the system color it is, if any (AD-021, AD-022, AD-159, AD-182)."
    Repeated =>
      "Warning, taste. The same visible `text` on two or more `text` or `text_field` elements of one capture: a navigation title, a heading and a field saying one thing. Left out: a macOS window's title (`navigation-title`) beside the `text_field` that reads the same, as the window is named by the item opened, whose name that field edits, and beside the one row of its `sidebar` that reads the same, whose selection names the window (AD-177); any other `text` reading the same as the title still counts, as does an iPhone's or iPad's bar title over its field; and a Mac `Table`'s values, which may be equal in two rows or name what a title does: what a cell (a `container` that is a `part`) holds is compared within that cell alone (AD-143, AD-144)."
    Primary =>
      "Warning, taste. A form is a capture holding a `text_field` outside its bars and sidebar; a field in one (the toolbar's draft, the sidebar's add row) is none. A modal form (a sheet, an editor that can be cancelled: no `sidebar` and no `back` in the capture, and on macOS and iPadOS a field outside the window's inspector, the window-high `container` on its trailing edge, which an iPad at compact width presents as a sheet) with buttons but none `prominent`, its confirmation; a non-modal one (the item opened beside a sidebar, under a back button or in a Mac's or an iPad's inspector, whose edits apply as they are made) with a `prominent` button in a `toolbar`, a Save it does not need; any capture with more than \{most_prominent} prominent; a button disabled at rest that is prominent, or on a form with no prominent action, unless it navigates: the sidebar's, a `toolbar`'s before its `navigation-title` (a calendar's arrows), or content before the window-high column that holds every field (a calendar's days beside an inspector), disabled where there is nowhere to go (AD-174). A list's or a browse screen's create button, a plain bar or toolbar `+`, is asked for no prominence; a choice drawn `selected` (a picker's chip) counts as no action, nor does a button for the colors of a picture it shows (a `Canvas`, an image), read `prominent` only where the rest of it is drawn filled, nor does a `toggle`, a mark drawn filled once it is on (a row's check, a `Button` with `.accessibilityAddTraits(.isToggle)`) (AD-196, AD-145, AD-173)."
    MacNavigation =>
      "Warning, taste. macOS: a `back` button with no `sidebar`, a full-width stack of more than one level where NavigationSplitView's sidebar belongs (AD-166, AD-176)."
    MacToolbar =>
      "Warning, taste. macOS: buttons in the content while no `toolbar` holds one; global actions belong in the toolbar (AD-166, AD-173)."
    MacSizing =>
      "Warning, taste. macOS: a control \{ios_target} pt tall or more (iOS's touch target; a toolbar item measured by its control, not its slot; a stock control's `part`, a `picker`, as tall as macOS draws it, a calendar among them, a List row, as tall as what it stacks (lines of text, a picture), and a `button` whose label the host reads no words off (a drawing, a symbol), as tall as its drawing, unless framed \{ios_target} pt, a `button` outside a List whose label, at its own `points`, is too long for one line of its width, as tall as its wrapped lines, and a `text_field` its host reads as `multiline`, as tall as its lines, not judged, nor is a `button` outside a List at least \{tile_least} pt both wide and tall, a picture or a tile as a grid, a calendar or a board holds (macOS draws a push button around a \{ios_target} pt label at most 64 pt tall), or one more than \{field_most} pt wide, a row of content as a chart's lane is, wider than a form's column; a push button no wider or a one-line field framed \{ios_target} pt tall is), or text at an iOS-only size (\{ios_only_points.iter().map(p => p.to_string()).collect().join(", ")} pt) (AD-175)."
    Readable =>
      "Warning, taste. In a wide window (macOS, or iPadOS at least \{regular_least} pt wide, an iPad at regular width): a `text_field` wider than \{field_most} pt or \{field_share * 100.0}% of the window, or a control row whose stock `part` (an iOS Toggle's switch) sits further than that from the row's leading edge, its label; on any platform, text long enough to fill a line holding more than \{line_most} characters, counted as its width over half its points (AD-168, AD-169)."
    Card =>
      "Warning, taste. A `container` with its own `background`, inset from the window's sides, inside another such card; on macOS any such card, a shell the window does not need. A fill a stock container draws (a grouped List's or Form's sections, a split view's columns, a Mac `Table`'s rows) makes no card; what the app fills in a Table's cell does (AD-170, AD-161, AD-150)."
    Backgrounds =>
      "Warning, taste. Full-width `container`s of one capture with more than one `background`, a band of one fill over another (toolbars, sidebars and a Mac `Table`'s rows, the system's, are not counted) (AD-162, AD-171)."
    Spacing =>
      "Warning, taste. Siblings (elements in the same innermost container) whose gap, up to the scale's largest step, is off the design system's `spacing`; or whose leading edges are \{edge_least} to \{edge_most} pt apart, unless the two are centred on one axis, either is in a column aligned on its trailing edge (as labels left of a figure: it ends within half a point of a sibling not on its row that starts elsewhere; right to left, its left edge), which has no leading edge to align with any sibling, either is placed after a sibling on its row (a LabeledContent's value after its label), or both are headers or footers of a macOS grouped Form's sections (macOS starts a Label where its symbol's width says, not where a text starts). Text stacked under text closer than the scale's least step is the system's leading (ContentUnavailableView's title and description, a label's secondary line), and what sits under text centred by its centre, not its edge, is a stack the system centres (ContentUnavailableView on macOS: 6 pt under its title, 18 pt to its actions): neither is judged, nor is the \{form_gap} pt macOS draws between a grouped Form's section and the section before, nor the \{form_row_gaps.0} to \{form_row_gaps.1} pt to its header or its footer, \{form_inspector_gap} to its header in an inspector (a row of text or controls, measured as one, a `heading` \{form_inset} pt in from the section's edge, any other \{label_insets.0} to \{label_insets.1}, as a Label's symbol sets it), nor the \{header_gap} pt iOS draws between a grouped List's or Form's last row of a section and the next section's header (a `container` read as a `heading`, as wide as the row and not filled as it is), or between a section's footer (a `container` as wide as the row it starts under, and not filled as it is) and the next section, nor the \{stepper_gap} pt iOS draws between a stock Stepper's halves, each its `part`, nor the gap between a stock control's `part` and a text beside it on its row (5 pt between a Mac Stepper's arrows and its label), nor any gap or edge of a Mac `Table`'s cell or header (a `container` that is a `part`), though what the app puts in one cell is spaced as anywhere. Nor is a gap a flexible space sets, the width's and not the app's (`Spacer()` between words at a row's two ends, or spread across it, as axis words under a plot): the widest gap on a row (within a point, as spaces share the width to a pixel) that runs to its container's trailing edge, inset as the container's leading-most element is, by no more than the scale's largest step, and starts within that step of that element's edge; an `HStack(spacing:)` the app sets, at the leading edge or centred, is judged. Only elements laid out together are measured: not one a sibling partly covers (a bar over rows scrolled under it), nor what scrolls against a bar the app insets over the scroll view's edge (the starter's undo bar, any `safeAreaInset`), whose gap is the scroll position's, whether or not their frames overlap: such a bar lies in that edge's half of the window, over content the edge cuts (an element running past it, or one in a `container` that does, as a list's card whose last rows scroll on) or, where it cuts nothing, set apart from all else, which lies in the window's other half more than the scale's largest step away (content that ends above the bar) or in the scroll view the bar is inset over (a `container` from beyond it to the window's other edge, as the Mac's under a bar over its top), and holds all that lies whole between it and the edge, its words as its button: only the bar's own elements are laid out together, never with the scroll view or what lies in it, nor, on iOS and iPadOS, a section's header against what lies in its section's rows, nor anything against a scroll bar the system draws (a Mac's scroller, a `part` named `scroll bar`), which sits on its pane's edge wherever the content ends, nor against a column that parts the window (an inspector's, a split view's: a `container` from the window's head to its foot, narrower than it), whose inset from the content beside it (an inset grouped List's 20 pt) the system sets (AD-151, AD-183)."
    TypeScale =>
      "Warning, taste. More than \{sizes_most} distinct sizes among a capture's text, whatever their weights, or a `heading` smaller than other text; on iOS and iPadOS the header of a `List`'s or `Form`'s section (text in a `container` read as a `heading`) is its section's heading, not the screen's, and is compared with that section's rows alone; on macOS so is the `heading` over a grouped `Form`'s section, which macOS draws at \{form_header} pt over rows at \{mac_body} in an inspector: at that size or larger it is not judged against rows no larger than \{mac_body} pt (AD-151, AD-144)."
    Sample =>
      "Warning, taste. Visible text that reads as developer text, judged on the words a capture shows: an element's text, or a button's label where its words are drawn (its host read their color off the capture), never a label no pixel shows, as a drawing's VoiceOver label (`Cell 1`), an interface string: words nobody writes in an app, anywhere (\{developer_phrases.join(", ")}); a word of the tool's or a test's vocabulary that people write too (\{developer_words.join(", ")}), only where the text, or one line of a row read as one element (`Test item, Due today`), holds nothing but such words, generic nouns (\{generic_nouns.join(", ")}) and numbers: `Test`, `Test item`, `test 1`, never `Test the smoke alarms`; a generic noun and a number in one such line (`Item 1`, never `Widest Row, 7 dots`), but for a `row` whose text gives its place by a second noun and number, set off by commas (`Row 3, Block 2, Churn Dash`, as a board's square or a seat is named; `Row 1`, `Row 1, Item 2` and `Cell 3, Block 2` still warn); or an identifier (`items.add`, `itemFirst`) (AD-188, AD-191)."
    ManyFits =>
      "Warning, taste. A capture of the scenario `\{many_state}`, more items than the screen holds, at the `large` text size with no `beyond`: its screen shows all it holds, so no capture shows the list scroll, its second row or its content under a bar, and the wide place stands bare beside it. Each platform is judged by its own captures, an iPad's and a Mac window's among them, the largest it is drawn on; one at an accessibility size is not, as larger text fills any screen sooner. Give `\{many_state}` more items, in the one file of sample content, than its largest screen holds at `large`: the starter's Sample.swift writes them as one list, `many` (AD-190)."
  }
}

///|
/// A finding of `rule` at `at`, in `captures`.
fn Rule::finding(
  self : Rule,
  at : String,
  message : String,
  fix : String,
) -> @design.Finding {
  @design.Finding::new(
    @help.Table::code(self),
    self.severity(),
    at~,
    message~,
    fix~,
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
/// view's column), or with a Table's rows': a fill the app did not choose.
fn Capture::stock(self : Capture, e : Element) -> Bool {
  self.table_fill(e) ||
  (
    grouping(e.role) &&
    e.background.bind(@tokens.Rgb::parse) is Some(rgb) &&
    @tokens.stock_fill(rgb, self.variant.platform, self.variant.appearance)
  )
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
/// The height macOS draws a `Slider` at under `.controlSize(.regular)`, in
/// points, and the one it is hit in, whatever frame the app gives it.
let slider_height : Double = 16.0

///|
/// The gap macOS draws between a grouped Form's section and the one before it,
/// in points, and about which it draws its header's row and its footer's.
let form_gap : Double = 10.0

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
/// The gap iOS draws between a grouped List's or Form's section and the next
/// one's header, and between a section's footer and the next section, in
/// points, to half a point as the rows' heights round.
let header_gap : Double = 17.5

///|
/// The gap iOS draws between a stock Stepper's halves, in points.
let stepper_gap : Double = 1.0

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
/// Whether `header` is the header of a grouped List's or Form's section on
/// iOS or iPadOS, under `above`, the last row of the section before or what
/// fills it: a cell read as a heading, as wide as the row and without the
/// row's fill, where the host could read one.
fn Capture::section_header(
  self : Capture,
  above : Element,
  header : Element,
) -> Bool {
  guard !(self.variant.platform is MacOS) &&
    header.role == "container" &&
    header.heading &&
    above.box() is Some(a) &&
    header.box() is Some(h) else {
    return false
  }
  (a.x - h.x).abs() <= 0.5 &&
  (a.w - h.w).abs() <= 0.5 &&
  self.elements
  .iter()
  .any(row => {
    row.role == "container" &&
    (row.background is None || row.background != header.background) &&
    row.box() is Some(r) &&
    r.same(a)
  })
}

///|
/// Whether `footer` is the footer of a grouped List's or Form's section on
/// iOS or iPadOS, or what fills it, as its text does, over `next`, a cell of
/// the next section or what fills it. A footer is a cell as wide as the
/// section's last row, starting where that row ends and without its fill,
/// where the host could read one.
fn Capture::section_footer(
  self : Capture,
  footer : Element,
  next : Element,
) -> Bool {
  guard !(self.variant.platform is MacOS) &&
    footer.box() is Some(f) &&
    next.box() is Some(n) else {
    return false
  }
  let column = (b : Box) => { ..b, y: 0.0, h: 0.0, }
  let cells = self.elements.iter().filter(c => c.role == "container").collect()
  let fills = (b : Box, cell : Element) => cell.box() is Some(c) && c.same(b)
  column(f).same(column(n)) &&
  cells.iter().any(c => fills(n, c)) &&
  cells
  .iter()
  .any(cell => {
    !cell.heading &&
    fills(f, cell) &&
    cells
    .iter()
    .any(row => {
      (row.background is None || row.background != cell.background) &&
      row.box() is Some(r) &&
      column(r).same(column(f)) &&
      (r.y + r.h - f.y).abs() <= 0.5
    })
  })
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
/// Whether `e` is a Mac's slider no shorter than macOS draws the stock one:
/// its height is the system's, not the app's.
fn Capture::stock_slider(self : Capture, e : Element) -> Bool {
  self.variant.platform is MacOS &&
  e.role == "slider" &&
  e.height.unwrap_or(0.0) >= slider_height - 0.5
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
/// How wide `e` is hit: a picker its `list_row`'s width, a one-letter choice
/// drawn narrow; else its `hit` area's, as the host reads it, or its own.
fn Capture::hit_width(self : Capture, e : Element, target : Double) -> Double {
  match self.list_row(e, target) {
    Some(row) if e.role == "picker" => row.w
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
  Faint(have~ : Double, need~ : Double)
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
    Faint(have~, need~)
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
    "a container's fill is not read where less than 3 points of it are left in the open, as where a bar covers or fades the rest",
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
pub fn run(
  captures : Array[Capture],
  scoped : Array[String],
  system : @tokens.DesignSystem,
) -> Array[Found] {
  let gather = Gather([])
  for c in captures {
    let id = c.id()
    let appearance = c.variant.appearance
    for e in c.elements {
      if e.hidden {
        continue
      }
      let at = c.at(e.id)
      // Contrast and tokens.
      if c.legible(e) is Faint(have~, need~) {
        gather.add(
          Contrast.finding(
            at,
            "`\{e.id}` is \{@tokens.ratio(have)}, below \{@tokens.ratio(need)}",
            if c.headed_by(e) is Some(_) {
              "iOS draws a section's header in a grey of its own: give it a color token that reads on its background, as the starter's `text.secondary` does, `header: { Text(…).foregroundStyle(DesignTokens.Colors.textSecondary) }`"
            } else if e.shows_prompt() {
              "iOS draws an empty field's prompt in a grey of its own: give it a color token that reads, as the starter's title does, `prompt: Text(…).foregroundStyle(DesignTokens.Colors.textSecondary)`"
            } else if interactive_role(e.role) {
              "use a foreground and background token pair the design system checks for contrast; a drawing beside the control's words goes in a `Canvas`, whose colors are no words'"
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
      let fill = if c.stock(e) { None } else { bg }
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
      // Text.
      if e.text is Some(_) && !e.localized && !e.verbatim {
        gather.add(
          Localized.finding(
            at,
            "`\{e.id}` is not drawn in `\{c.variant.locale}`'s words",
            "add its string to the `\{c.variant.locale}` table; if it is there, draw it as `Text(\"…\", bundle: .module)`, which takes the view's locale, not as a `String`, which takes the process's; or mark it verbatim if it is not to be translated",
          ),
          id,
        )
      }
      if e.truncated {
        gather.add(
          Truncated.finding(
            at,
            "`\{e.id}` does not fit its width: it is cut off, or broken inside a word",
            "give it the width it needs at large text sizes (in a Form row, its name over its control), or explain why it may stay",
          ),
          id,
        )
      }
      let target = system.minimum_target(c.variant.platform)
      let narrow = c.hit_width(e, target) < target
      let short = c.hit_height(e, target) < target &&
        !c.form_field(e) &&
        !c.stock_slider(e)
      if interactive_role(e.role) && !e.part && (narrow || short) {
        gather.add(
          Target.finding(
            at,
            "`\{e.id}` is smaller than \{target} pt on \{c.variant.platform.name()}",
            if e.role != "slider" || narrow {
              "enlarge its hit area to the platform's minimum, or explain why it may stay"
            } else if c.variant.platform is MacOS {
              "draw it at `.controlSize(.regular)` or larger, as a frame leaves a Slider's hit area as tall as its control size, or explain why it may stay"
            } else {
              "put it in a List's or Form's row, as a frame leaves a stock Slider's hit area 31 pt tall, or explain why it may stay"
            },
          ),
          id,
        )
      }
    }
  }
  for c in captures {
    taste(c, system, gather)
  }
  // A list of many its screen holds whole, at the base text size.
  for c in captures {
    if c.state == many_state &&
      c.variant.text_size == "large" &&
      c.beyond is None {
      gather.add(
        ManyFits.finding(
          "\{c.screen}/\{c.state}",
          "`\{c.state}` shows all it holds at `large`: nothing of it scrolls or reaches past the screen",
          "give it more items than its largest screen holds at `large`, in the one file of sample content",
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
