import CoreGraphics
import CoreText
import Foundation
import ImageIO
import TideScene

/// One element of a capture, as `tide-xcode help design` names the
/// evidence's: read from the session's window, its accessibility elements
/// and the views the system draws (its bars, its sidebar), and from the
/// frame's pixels. Every element the window shows, a semantic ID or not.
public struct Element: Codable, Equatable {
    /// Its accessibility identifier, or else its role, numbered from the
    /// second of that role on (`button-2`): the same in every variant.
    public var id: String
    /// `text`, `image`, `button`, `link`, `toggle`, `text_field`, `slider`,
    /// `radio` (a Mac's radio button), `tab` (a segment too), `menu`,
    /// `picker`, `back`, `container`, `toolbar`, `sidebar`,
    /// `progress` (a `ProgressView`, a `Gauge`: an amount or a wait shown).
    public var role: String
    public var label: String?
    /// What text shows, a field holds, or a `progress` says beside its
    /// indicator.
    public var text: String?
    /// What an empty field shows in its text's place. Read on iOS alone.
    public var prompt: String?
    /// Its accessibility value, as VoiceOver reads it after the label (a
    /// row's "Done", the amount a figure's label names); a field's is its
    /// `text`, and a text the app gives none has none.
    public var value: String?
    /// `[x, y, width, height]` in the window's points from its top left.
    public var frame: [Double]
    public var enabled: Bool
    /// A button drawn filled with a saturated color, as
    /// `.borderedProminent` and the default action are, and not with a
    /// picture, whose colors are none of a fill's, nor a picture or a color it stands
    /// on and draws no fill of its own over (`Evidence.bare`), nor a shape
    /// its label fills (`Drawings.shapes`: a `.plain` button's, a tray's
    /// cell); or, on iOS, a
    /// bar's button in its confirmation placement; never a `selected` one,
    /// whose fill (an opened List row's) is its state, not an action.
    public var prominent: Bool
    /// Read as a heading: the accessibility header trait, which on iOS the
    /// `container` of a List's or Form's section header has too, or the
    /// title the system's bar draws.
    public var heading: Bool
    /// A choice drawn as chosen, the accessibility selected trait (a
    /// picker's chip, a segment): its state, not an action.
    public var selected: Bool
    /// A part the system draws of a stock control (a stepper's arrow or half, a
    /// scroller's, the switch of an iOS `Toggle`), named as its control is: sized by the system, never by
    /// the app. Of a `container`, a cell or the header of a Mac's `Table`,
    /// laid out and filled by the system; what it holds is the app's.
    public var part: Bool
    /// A Mac's field that holds several lines (a `TextField` of a vertical
    /// axis, a `TextEditor`): as tall as its lines, not as its control. No
    /// other platform's says so.
    public var multiline: Bool
    /// Its words are cut short of its width: a menu `Picker`'s value, a
    /// one-line text, a bar's title, a button's, a link's or a toggle's label
    /// or an empty field's prompt cut with an ellipsis, or a field of a
    /// vertical axis held to one line too narrow. On macOS a one-line text or
    /// a control's label cut with an ellipsis, and a List row's one element
    /// where a line it draws ends in one its label does not hold
    /// (`Found.rowOfLines`). A text drawn on several lines under another of
    /// its element's (a row's grey line of the last turn, under the name)
    /// ending in one on its last line is held there by its line limit, not
    /// cut (`Pixels.ellipsisOnALine`).
    public var truncated: Bool
    /// The edge of the window, `left`, `right`, `top` or `bottom`, past which
    /// a view that clips its words cuts them where no scroll brings them into
    /// view (`Drawings.Words.cut`): a `.clipped()` room beside an
    /// inspector, or a Mac's title bar whose line is lower than the title's
    /// letters, or ends before a stroke of theirs (`Canvas.cutTitle`). Such an element is `truncated` too. Written only when so.
    public var cut: String? = nil
    /// A text, or one of the texts a control's label joins, broken inside a
    /// word ("La/st/do/ne"): a fault of its own beside a cut, as a row's
    /// name broken under its preview cut is. Written only when so.
    public var broken: Bool? = nil
    /// More than half of its words, or of one of the texts its label joins,
    /// drawn under something opaque SwiftUI draws after them
    /// (`Drawings.covered`): its color is then read off nothing. Written
    /// only when so.
    public var covered: Bool? = nil
    /// Each of its texts drawn over another text, its own or another
    /// element's (`Drawings.overlaps`): labels an app positions round a
    /// wheel crowding each other at a large text size. A pair is the
    /// element's whose text is drawn first, or, where that is no element's,
    /// the other's. Written only when there is one.
    public var overlaps: [Overlap]? = nil
    /// Each of its texts a control drawn after it hides part of, half or
    /// less (`Drawings.under`): the text's words, and the control's label and
    /// id. Where the text is no element's, the control's own, with no
    /// `element`. Written only when there is one.
    public var under: [Overlap]? = nil
    /// Drawn over by a Mac sheet, half of it or more: kept, as VoiceOver
    /// still reads it, but none of what the capture shows, so no rule judges
    /// it. Written only when so.
    public var hidden: Bool?
    /// `[x, y, width, height]` where a click or touch acts on it, when that
    /// is more than its frame: the row of a Mac's List that a click selects,
    /// for the button alone in it, or what UIKit gives a bar's own button.
    public var hit: [Double]?
    /// `[x, y, width, height]` where a Mac's button whose label is one symbol
    /// draws it (`Drawings.symbol`): the rest of its height is its frame's.
    /// No other platform's says so. Written only when so.
    public var symbol: [Double]? = nil
    /// A container's or sidebar's color, `#RRGGBB`: the one most of the
    /// area it alone shows is drawn in; none where that is the Liquid Glass
    /// of a regular-width sidebar or inspector (an iPad's, iPhone Duo's
    /// unfolded), or a stock Form's section on it,
    /// with nothing of the app's drawn on most of it, or where too little
    /// is left of that area (`Evidence.open`); on that glass, only what the
    /// app draws is read, never the glass around it. With a `foreground`,
    /// what that text is drawn on.
    public var background: String?
    /// The size of its text in points and its weight (`semibold`), as its
    /// view says, and `regular` where the system has no bold of its script
    /// (`TextFont.drawing`); the smallest text's, where a control's label
    /// sets several.
    public var points: Double?
    /// The size of its largest text, where that is more than `points`: a
    /// readout's figure joined with its words for VoiceOver, or a button's
    /// name drawn over a smaller line. Written only when so.
    public var largest: Double?
    public var weight: String?
    /// The color of its text, `#RRGGBB`, read off the frame's pixels
    /// (`Pixels.ink`), an empty field's its prompt's; left out where they do
    /// not tell it, as of a button that is a picture.
    public var foreground: String?
}

/// Two texts drawn over each other: the words of an element's own, and of
/// the other, and the element the other is of, none where it is no
/// element's (a text hidden from VoiceOver), or the same element's id.
public struct Overlap: Codable, Equatable {
    public var words: String
    public var over: String
    public var element: String?
}

/// The columns a canvas draws over glass the system draws: their frames in
/// the window's points, and the window at scale 1 as a PNG with what they
/// draw themselves and nothing else.
struct Glass {
    var columns: [CGRect]
    var drawn: Data
}

/// What a canvas found of an element before the frame's pixels are read.
struct Found {
    /// Its accessibility identifier, when it has one.
    var id: String?
    var role: String
    var label: String?
    var text: String?
    /// An empty field's, as `Element.prompt`.
    var prompt: String?
    /// Its accessibility value, as `Element.value`.
    var value: String?
    /// In the window's points from its top left.
    var frame: CGRect
    var enabled = true
    var heading = false
    /// Drawn as chosen, as `Element.selected`.
    var selected = false
    /// A stock control's part, as `Element.part`.
    var part = false
    /// A field of several lines, as `Element.multiline`.
    var multiline = false
    /// Cut short of its width, as `Element.truncated`.
    var truncated = false
    /// The edge its words are cut at, as `Element.cut`, where the canvas
    /// tells it: a Mac window's title, which AppKit draws.
    var cut: String?
    /// Broken inside a word, as `Element.broken`.
    var broken = false
    /// Under a sheet, as `Element.hidden`.
    var hidden = false
    /// One line narrower than its words or its prompt (`Evidence.overflows`):
    /// cut, if the pixels where it draws them show an ellipsis.
    var overflows = false
    /// Drawn with an ellipsis its words do not hold, where the canvas tells
    /// it (`AppLanguage.asDrawn`, `Canvas.cutTitle`).
    var drawnCut = false
    /// The width a button's, a link's or a toggle's widest text needs on one
    /// line (`Evidence.misfit`): cut, if a line of words it draws is
    /// narrower and ends in an ellipsis its label does not hold, as "Take
    /// Off the S…" is.
    var needs: CGFloat?
    /// The height a text's or a progress's words broken inside a word
    /// (`broken`) take, wrapped in its width (`Evidence.misfit`): drawn
    /// taller, it draws other words than it says. Nil of several texts joined.
    var wraps: CGFloat?
    /// The texts a text, a progress or a control's label draws as it says
    /// them (`Evidence.misfit`): one drawn in lines narrower than its
    /// widest word is broken inside a word, whatever the frame
    /// (`Evidence.drawnBroken`, `broken`).
    var drawnTexts: [NSAttributedString] = []
    /// The texts its label joins, set in their fonts, whether or not it is
    /// judged by them: what an overlap of its words quotes.
    var joined: [NSAttributedString] = []
    /// A Mac List row's one element, whose texts the row sets each to one
    /// line: cut, if a line it draws ends in an ellipsis its `label` does
    /// not hold (`Pixels.ellipsisOnALine`).
    var rowOfLines = false
    /// A container that is a row of the section holding it, whose fill it
    /// shows.
    var row = false
    /// Where a click acts on it, as `Element.hit`.
    var hit: CGRect?
    /// Where it draws its one symbol, as `Element.symbol`.
    var symbol: CGRect?
    /// A bar's button in its confirmation placement (`Evidence.confirms`).
    var confirmation = false
    /// Its text's font, as its view says, at the weight it is drawn in.
    var font: TextFont?
    /// The points of the largest font its texts are set in, those a control
    /// draws under a label of its own among them.
    var largest: Double?
    /// Where the system draws a `progress`'s spinner or bar, none of its
    /// text's ink; nil where no view says.
    var indicator: CGRect?
    /// Where a control draws its words, when that is not all of its frame:
    /// an empty field's prompt, its border aside; null for one that draws
    /// none, as a Mac's switch, or whose words nothing places, as a segment
    /// on iOS. A text's, where a `TextRenderer` draws it (`Drawings.rendered`).
    var words: CGRect?
    /// The scroll views it is in, the outermost first.
    var scrolls: [ObjectIdentifier] = []
    /// What those show, together, in the window's points: nothing of it is
    /// drawn outside.
    var port = CGRect.infinite
    /// The radius of the corners it is clipped to, the largest of the four,
    /// as a half-height sheet is: outside them the screen behind it shows.
    var radius: CGFloat = 0

    /// The part of `rect`, its frame or a part of it, its scroll views show.
    func shown(_ rect: CGRect) -> CGRect { port.contains(rect) ? rect : rect.intersection(port) }
}

/// A text's size in points and its weight as SwiftUI names it.
struct TextFont: Equatable {
    var points: Double
    var weight: String

    /// Of the font accessibility names `name` (`.SFNS-Semibold`,
    /// `Georgia-Bold`): a name that says no weight is regular.
    init(name: String, points: Double) {
        self.points = points
        let said = name.split(separator: "-").dropFirst().joined().lowercased()
        // `ultralight` before `light`, `semibold` before `bold`.
        weight = ["ultralight", "thin", "light", "medium", "semibold", "bold", "heavy", "black"].first(where: said.contains) ?? "regular"
    }

    /// This font as `words`, set in it, are drawn: regular where each letter
    /// is in the face the system draws it in at regular, as it draws a
    /// script it has one face of, whatever weight the view asks (Tifinagh,
    /// Khmer: `tide-xcode help scripts`).
    func drawing(_ words: NSAttributedString?) -> TextFont {
        guard weight != "regular", let words, let system = CTFontCreateUIFontForLanguage(.system, points, nil),
              let runs = CTLineGetGlyphRuns(CTLineCreateWithAttributedString(words)) as? [CTRun] else { return self }
        let plain = runs.compactMap { run -> Bool? in
            let range = CTRunGetStringRange(run)
            let letters = (words.string as NSString).substring(with: NSRange(location: range.location, length: range.length))
            guard letters.contains(where: \.isLetter), let font = (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName] else { return nil }
            let regular = CTFontCreateForString(system, letters as CFString, CFRange(location: 0, length: range.length))
            return CTFontCopyPostScriptName(font as! CTFont) == CTFontCopyPostScriptName(regular)
        }
        var drawn = self
        if !plain.isEmpty, plain.allSatisfy({ $0 }) { drawn.weight = "regular" }
        return drawn
    }

    /// Whether text in this font is bold, and whether large, asked 3:1
    /// and not 4.5:1: 18 pt and above, or bold (`bold` and `large_text`,
    /// tokens/).
    var bold: Bool { ["bold", "heavy", "black"].contains(weight) }
    var large: Bool { points >= 18 || bold }

    /// The font of a label set in `fonts`: its smallest, the lightest of
    /// two weights of that size, as the contrast it needs is the most.
    static func least(_ fonts: [TextFont]) -> TextFont? {
        fonts.min { $0.points < $1.points || ($0.points == $1.points && !$0.bold && $1.bold) }
    }

    /// The font of a label whose `runs` are set in fonts, each as long as
    /// it is: the one most of its characters are set in, as a reader reads
    /// it (a turn's answer in body, not its year in footnote), the least of
    /// those set in as many. Where that one is large text and another is
    /// not, the least of those, as the contrast they need is the more.
    static func most(_ runs: [(font: TextFont, length: Int)]) -> TextFont? {
        var lengths: [(font: TextFont, length: Int)] = []
        for run in runs {
            if let known = lengths.firstIndex(where: { $0.font == run.font }) { lengths[known].length += run.length } else { lengths.append(run) }
        }
        let longest = lengths.map(\.length).max()
        let most = least(lengths.filter { $0.length == longest }.map(\.font))
        return most?.large == true ? least(lengths.map(\.font).filter { !$0.large }) ?? most : most
    }

    /// The fonts of `text`, each run's as `named` reads its attributes.
    static func fonts(of text: NSAttributedString?, named: ([NSAttributedString.Key: Any]) -> (String, Double)?) -> [TextFont] {
        guard let text else { return [] }
        var fonts: [TextFont] = []
        text.enumerateAttributes(in: NSRange(location: 0, length: text.length)) { attributes, _, _ in
            if let (name, points) = named(attributes) { fonts.append(TextFont(name: name, points: points)) }
        }
        return fonts
    }
}

enum Evidence {
    /// The roles whose `background` is read.
    static let planes: Set<String> = ["container", "sidebar"]

    /// The roles whose own words alone are in their frame, and those whose
    /// label shares it with an icon or a control.
    static let texts: Set<String> = ["text", "text_field", "progress"]
    static let labelled: Set<String> = ["button", "link", "toggle", "radio", "tab", "menu", "picker", "back"]

    /// The color of `item`'s text and of what it is drawn on, off the
    /// frame's pixels: nil for one that shows no words, or not all of them,
    /// past the edge of the window or of a scroll view, or under one of `bars`, one that draws them
    /// nowhere (`Found.words`), or a `progress` whose drawing nothing tells
    /// from its words, one whose `lettering` the canvas tells read and
    /// placed there alone, as its frame may be the window's, under the bar
    /// and round other drawings; nor for one scrolled under words of `shown` that do
    /// not scroll with it, a bar's the app insets, as the pixels are theirs;
    /// a control all round it is its ground (a card a strip scrolls in).
    /// What is drawn in `parts`, a control's own parts and pictures, is none
    /// of its words. Where the canvas tells its `lettering`, a control's is
    /// read there alone, on what is drawn around it there, the faintest
    /// answered, one that shows no ink at the contrast it does show
    /// (`Pixels.faint`): a shape beside it is none of either. Words half or
    /// more on one of `grounds`, a shape or a picture of the control's own
    /// (a bubble, a fill or a `Canvas`, behind an answer) or its style's
    /// bezel, are read inside it, on it, what its round corners show left out: their layer runs past it, 2 points on a Mac, and the row
    /// it shows there was read as their ink, an iPhone row at 1.05:1 in a
    /// 2026-12-18 QA trial. Each line of a text of `written` is read on
    /// the ground beside it, and the part of a line that lies on another, as
    /// a shape of a `Canvas` of `drawings` under its last word, on that. A
    /// text that joins several, some on a ground of `grounds` that does not
    /// hold them all (a step's number on its disc, its sentence beside it),
    /// is read there on that ground, the rest clear of it, and the faintest
    /// answered.
    private static func ink(_ item: Found, among shown: [Found], pixels: Pixels?, scene: CGRect, bars: [CGRect], faded: [CGRect], parts: [CGRect], grounds: [CGRect], lettering: [CGRect], drawings: Drawings, clip: CGRect? = nil) -> (text: String, on: String)? {
        let words = texts.contains(item.role) ? item.prompt ?? item.text : (labelled.contains(item.role) ? item.label : nil)
        // Not one partly under a bar, nor one that scrolls under a bar or its
        // fade, wholly or partly, which the bar blurs and veils (a bubble
        // under an iPhone's status bar read 1.09:1, a 2026-12-19 QA trial):
        // the bar's own words, which scroll in nothing, are read. So with
        // what the status bar's scroll edge blurs (`Drawings.edges`).
        let message = item.role == "progress" && !lettering.isEmpty
        let place = message ? lettering.reduce(CGRect.null) { $0.union($1) } : item.frame
        guard let pixels, let words, !words.isEmpty, !item.part, scene.intersection(item.port).insetBy(dx: -1, dy: -1).contains(place),
              !bars.contains(where: { $0.intersects(place) && !$0.insetBy(dx: -1, dy: -1).contains(place) }),
              item.scrolls.isEmpty || !faded.contains(where: { $0.intersects(place) }) else { return nil }
        guard item.role != "progress" || item.indicator != nil else { return nil }
        let drawn = clip.map { (item.words ?? place).intersection($0) } ?? item.words ?? place
        guard !drawn.isNull, !shown.contains(where: { over in
            texts.union(labelled).contains(over.role) && !over.scrolls.starts(with: item.scrolls) && over.shown(over.frame).intersects(drawn) && !over.shown(over.frame).contains(drawn)
        }) else { return nil }
        let label = labelled.contains(item.role), others = parts.filter(item.frame.intersects) + [item.indicator].compactMap { $0 }
        // The text whose words these are: the least that holds them.
        func lines(_ words: CGRect) -> [CGRect] {
            drawings.texts.filter { $0.shown.contains(words) }.min { $0.shown.width * $0.shown.height < $1.shown.width * $1.shown.height }?.rows ?? []
        }
        // The parts of the lines of `words` a drawing reaches: all of one a
        // picture holds, whose shapes no layer tells, and of one a shape or a
        // fill reaches, where it holds less than the line.
        func onDrawings(_ words: CGRect) -> [CGRect] {
            let rows = lines(words)
            return (rows.isEmpty ? [words] : rows.map(words.intersection)).flatMap { row in
                (drawings.pictures + (drawings.shapes + drawings.fills.map(\.frame)).filter { !$0.contains(row) }).map(row.intersection)
                    .filter { $0.height * 2 >= row.height && $0.width * 2 >= row.height }
            }
        }
        // One of the element's texts where it is drawn, on the least of
        // `grounds` that holds it.
        func read(_ text: CGRect, on grounds: [CGRect]) -> (text: String, on: String, contrast: Double)? {
            let words = text.intersection(drawn)
            let ground = grounds.filter { !own([words], in: $0).isEmpty }.min { $0.width * $0.height < $1.width * $1.height }
            let (rect, beside) = ground.map { g in (words.intersection(g), others.filter { $0 != g }) } ?? (words, others)
            // Cut at the ground's edge, the rect's top or foot is its
            // outline, where the row shows.
            let outlined = ground.map { !$0.contains(words) } ?? false
            return pixels.ink(in: rect, lines: lines(words), excluding: beside, label: label, outlined: outlined, on: ground, over: onDrawings(words))
                ?? pixels.faint(in: rect, lines: lines(words), excluding: beside, on: ground)
        }
        // The grounds that hold some of the texts a text joins and not all.
        let partial = item.role == "text" ? grounds.filter { (1..<max(lettering.count, 1)).contains(own(lettering, in: $0).count) } : []
        let inks: [(text: String, on: String, contrast: Double)]
        if label && item.words == nil && !lettering.isEmpty {
            inks = lettering.compactMap { read($0, on: grounds) }
        } else {
            let apart = lettering.filter { words in partial.contains { !own([words], in: $0).isEmpty } }
            let rest = lettering.filter { !apart.contains($0) }
            let places = message ? lettering : !apart.isEmpty && rest.isEmpty ? [] : [drawn]
            inks = apart.compactMap { read($0, on: partial) }
                + places.compactMap { pixels.ink(in: $0, excluding: others + partial, label: label, over: rest.flatMap(onDrawings)) }
        }
        return inks.min { $0.contrast < $1.contrast }.map { ($0.text, $0.on) }
    }

    /// Whether `element` is a Swift Charts `Chart`: it carries the chart
    /// descriptor Swift Charts gives VoiceOver (`AXChartDescriptor`),
    /// itself or, where the app makes it one element over its marks
    /// (`.accessibilityElement(children: .ignore)`), on a node of SwiftUI's
    /// it hides, which no accessibility child reaches (macOS 27.2).
    /// Of an element that is one (`leaf`: no element of its own under it)
    /// the chart may lie deeper, under a stack holding it and its key, and
    /// carry no descriptor, which Swift Charts gives no chart of
    /// `RectangleMark(xStart:xEnd:yStart:yEnd:)`s: there it is told by its
    /// marks, nodes with nothing under them each of which Swift Charts
    /// orders for VoiceOver (a sort priority), as no other view's are
    /// (macOS and iOS 27.2). A container is no chart for one it holds further
    /// down.
    static func isChart(_ element: NSObject, leaf: Bool) -> Bool {
        func describes(_ node: NSObject) -> Bool {
            node.responds(to: NSSelectorFromString("accessibilityChartDescriptor")) && node.value(forKey: "accessibilityChartDescriptor") != nil
        }
        func marks(_ node: NSObject) -> Bool {
            let marks = hiddenChildren(node)
            return marks.count > 1 && marks.allSatisfy { hiddenChildren($0).isEmpty && ordered($0) }
        }
        func holds(_ node: NSObject, depth: Int) -> Bool {
            describes(node) || leaf && marks(node) || depth > 0 && hiddenChildren(node).contains { holds($0, depth: depth - 1) }
        }
        return holds(element, depth: leaf ? 8 : 1)
    }

    /// The nodes of SwiftUI's under `node` that no accessibility child
    /// reaches: those an element the app makes one hides.
    private static func hiddenChildren(_ node: NSObject) -> [NSObject] {
        Mirror(reflecting: node).children.first { $0.label == "children" }?.value as? [NSObject] ?? []
    }

    /// Whether SwiftUI's `node` is given a sort priority for VoiceOver,
    /// as each of a chart's marks is (macOS and iOS 27.2).
    private static func ordered(_ node: NSObject) -> Bool {
        Mirror(reflecting: node).children.first { $0.label == "attachmentsStorage" }
            .map { String(describing: $0.value).contains("SortPriorityKey") } ?? false
    }

    /// Reads each unnamed stock control of `found` at the indexes `stock`
    /// (an iOS `Toggle`'s `UISwitch`) lying within a named
    /// element of its role as that element's `part`, named as it is: as
    /// VoiceOver reads the row, once, by its label: a 2026-12-14 QA trial saw the switch read as a second, unnamed toggle.
    static func nameParts(_ found: inout [Found], stock: [Int]) {
        for index in stock where found[index].label == nil {
            let part = found[index]
            let control = found.filter {
                !$0.part && $0.label != nil && $0.role == part.role && $0.frame.contains(part.frame)
            }.min { $0.frame.width * $0.frame.height < $1.frame.width * $1.frame.height }
            guard let control else { continue }
            found[index].part = true
            found[index].label = control.label
        }
    }

    /// `found` without the element a selectable `Text`
    /// (`.textSelection(.enabled)`) adds on iOS beside the text's own: its
    /// words as its value, no label and no indicator, inside the text's
    /// frame. It has no trait, so it reads as a `progress` (iOS 27.2); it is
    /// the text's, which VoiceOver reads as words, not a bar.
    static func withoutSelectionEchoes(_ found: [Found]) -> [Found] {
        found.filter { item in
            guard item.role == "progress", item.label == nil, item.indicator == nil, let value = item.value else { return true }
            return !found.contains { $0.role == "text" && $0.text == value && $0.frame.insetBy(dx: -1, dy: -1).contains(item.frame) }
        }
    }

    /// Whether a found element is a bar's button in its confirmation
    /// placement, the form's prominent action though iOS draws it
    /// unfilled: its label's `weights` (`UIFont.Weight`) semibold or
    /// heavier, as the bar draws `.confirmationAction` and no other.
    static func confirms(bar: Bool, role: String, weights: [Double]) -> Bool {
        bar && role == "button" && weights.contains { $0 >= semibold }
    }

    /// `UIFont.Weight.semibold`, 0.3, as a font's traits read it back
    /// (0.30000001).
    static let semibold = 0.299

    /// `found`, each a sheet drawn over half of or more, one of `sheets` in
    /// the scene's points, `hidden`: a Mac draws the sheet on the window it
    /// is presented over, so the capture shows none of it. A text a sheet
    /// covers but its end is hidden; the window itself is not.
    static func hiding(_ found: [Found], under sheets: [CGRect]) -> [Found] {
        found.map { item in
            var item = item
            item.hidden = item.hidden || sheets.contains { sheet in
                let covered = sheet.intersection(item.frame)
                return !covered.isNull && covered.width * covered.height * 2 >= item.frame.width * item.frame.height
            }
            return item
        }
    }

    /// The pictures or words of `drawings` a control drawn in `frame` shows
    /// as its own: those at least half in it. One it stands on is larger.
    static func own(_ drawings: [CGRect], in frame: CGRect) -> [CGRect] {
        drawings.filter { drawing in
            let shown = drawing.intersection(frame)
            return !shown.isNull && shown.width * shown.height * 2 >= drawing.width * drawing.height
        }
    }

    /// The words of `drawings` `item` shows as its own (`own`): for one that
    /// scrolls in nothing, a bar's control, none of what scrolls under it,
    /// in a scroll view it does not hold; and for a text a renderer draws,
    /// none its frame holds beside its own.
    static func words(of item: Found, in drawings: Drawings) -> [CGRect] {
        let drawn = item.frame.insetBy(dx: -1, dy: -1)
        return own(drawings.texts.filter { !item.scrolls.isEmpty || $0.scroll.map(drawn.contains) ?? true }.map(\.shown), in: item.shown(item.role == "text" ? item.words ?? item.frame : item.frame))
    }

    /// Whether `item` shows none of its words: each lies more than half
    /// behind what does not scroll with it (`Drawings.behind`), as a
    /// section header under a bar the app insets at a list's foot, on its
    /// ground. It is no element of the frame, as one scrolled off is none.
    static func behind(_ item: Found, in drawings: Drawings) -> Bool {
        guard !item.part, texts.union(labelled).contains(item.role) else { return false }
        let words = Evidence.words(of: item, in: drawings)
        return !words.isEmpty && words.allSatisfy { words in drawings.behind.contains { $0.box == words && $0.shown == nil } }
    }

    /// Whether nobody reads `words` where they are drawn: a view that clips
    /// them cuts more than half of them, or they scroll under the glass of
    /// one of `columns`, which blurs them.
    /// Those a column scrolls itself, in a scroll view it holds, are its own.
    private static func unread(_ words: Drawings.Words, under columns: [CGRect]) -> Bool {
        let (shown, whole) = (words.shown, words.whole)
        return shown.width * shown.height * 2 < whole.width * whole.height || words.scroll.map { scroll in
            columns.contains { $0.intersects(shown) && !$0.insetBy(dx: -1, dy: -1).contains(scroll) }
        } == true
    }

    /// What of `drawings` a control drawn in `frame` stands on, a picture or
    /// a color, and draws no fill of its own over: none that hides it and
    /// covers most of the control. What shows there is the ground, none of
    /// the control's fill: a transparent button over a part of one drawing,
    /// as a 2026-12-17 QA trial saw read prominent on the drawing's colors,
    /// or a bar's clear glass over the wood an app runs up under it (a
    /// 2026-12-23 one).
    static func bare(_ drawings: Drawings, in frame: CGRect) -> [CGRect] {
        let colors = filling(drawings, in: frame).isEmpty ? drawings.fills.map(\.frame) : []
        return (unfilled(drawings, in: frame) + colors).filter { $0.intersects(frame) && own([$0], in: frame).isEmpty }
    }

    /// The pictures of `drawings` a control drawn in `frame` draws no fill
    /// of its own over: one under its fill is what it stands on, however
    /// much of it the control covers, and none of the control's own (a
    /// basket most of which its button covers, a 2026-12-23 QA trial, iPhone
    /// at accessibility3).
    private static func unfilled(_ drawings: Drawings, in frame: CGRect) -> [CGRect] {
        let filled = filling(drawings, in: frame)
        return drawings.pictures.enumerated().filter { index, _ in !filled.contains { $0.over > index } }.map(\.element)
    }

    /// The pictures of `drawings` a container shown in `frame` shows, whose
    /// colors are none of its fill: but one most of which, there, an opaque
    /// fill drawn after it hides from side to side of the container. A
    /// narrower fill is a card on it.
    private static func bared(_ drawings: Drawings, in frame: CGRect) -> [CGRect] {
        drawings.pictures.enumerated().filter { index, picture in
            let seen = picture.intersection(frame)
            return !seen.isEmpty && !drawings.fills.contains { fill in
                let hidden = fill.frame.intersection(seen)
                return fill.opaque && fill.over > index && spans(fill.frame, frame)
                    && hidden.width * hidden.height * 2 >= seen.width * seen.height
            }
        }.map(\.element)
    }

    /// Whether `ground`, a picture a container shown in `frame` shows, is
    /// what it stands on: from side to side, over most of it, with words on
    /// it. What shows past its end is no fill to judge: the color a drawing
    /// runs out into, under the shadows of what stands there. A picture over
    /// a caption, with no words on it, leaves the card its fill.
    private static func carries(_ ground: CGRect, _ frame: CGRect, words: [CGRect]) -> Bool {
        let seen = ground.intersection(frame)
        return spans(ground, frame) && seen.height * 2 >= frame.height && words.contains(where: seen.contains)
    }

    /// Whether `rect` reaches both sides of `frame`.
    private static func spans(_ rect: CGRect, _ frame: CGRect) -> Bool {
        rect.minX <= frame.minX + 0.5 && rect.maxX >= frame.maxX - 0.5
    }

    /// The fills of `drawings` a control drawn in `frame` draws as its own:
    /// each hides what is under it and covers most of the control.
    private static func filling(_ drawings: Drawings, in frame: CGRect) -> [Drawings.Fill] {
        drawings.fills.filter { fill in
            let shown = fill.frame.intersection(frame)
            return fill.opaque && !own([fill.frame], in: frame).isEmpty && shown.width * shown.height * 2 >= frame.width * frame.height
        }
    }

    /// `found` as each draws: a text that stands on a picture of its own and
    /// draws none of the words of `drawings`, but those of another text over
    /// it, is that picture, named for VoiceOver, an `image` with no text and
    /// no font. A `Canvas` given an `.accessibilityLabel` and no trait reads
    /// as static text on iOS (27.2): its drawing's darkest pixels read as
    /// words it never draws (Bryggja's boat, #000000 on #1F4F78, a QA trial
    /// of 0.1.152).
    static func pictured(_ found: [Found], drawings: Drawings) -> [Found] {
        found.map { item in
            let drawn = item.shown(item.frame)
            guard item.role == "text", !own(drawings.pictures, in: drawn).isEmpty else { return item }
            let others = found.filter { $0.role == "text" && $0.frame != item.frame }.map { $0.shown($0.frame) }
            guard words(of: item, in: drawings).allSatisfy({ words in others.contains { !own([words], in: $0).isEmpty } }) else { return item }
            return Found(id: item.id, role: "image", label: item.label, frame: item.frame, hidden: item.hidden, scrolls: item.scrolls, port: item.port)
        }
    }

    /// The elements of a frame: each found one shown in the window and in
    /// its scroll views, named,
    /// its prominence and background read from `png`, drawn at `scale`. One
    /// an edge cuts keeps its whole frame, as a control cut short is no
    /// small one; its pixels are read in the part shown.
    /// `glass` is the columns the system draws over glass: where what they
    /// draw is clear, the glass shows.
    /// `drawings` is where the window draws its pictures and words.
    /// The IDs of what `found` lays out wholly past the window, none of it
    /// shown, in the order found: what a frame that scrolls holds that
    /// `elements` leaves out (`Capture.past`).
    static func past(_ found: [Found], window: CGSize) -> [String] {
        let scene = CGRect(origin: .zero, size: window)
        var ids: [String] = []
        for item in found where item.shown(item.frame).intersection(scene).isEmpty {
            if let id = item.id, !ids.contains(id) { ids.append(id) }
        }
        return ids
    }

    static func elements(_ found: [Found], png: Data, scale: Int, window: CGSize, glass: Glass? = nil, drawings: Drawings = Drawings()) -> [Element] {
        let scene = CGRect(origin: .zero, size: window)
        func seen(_ item: Found) -> CGRect { item.shown(item.frame).intersection(scene) }
        let shown = pictured(found.filter { !seen($0).isEmpty && $0.frame.width > 0 && $0.frame.height > 0 && !behind($0, in: drawings) }, drawings: drawings)
        let pixels = Pixels(png, scale: scale)
        let onGlass = glass.flatMap { Pixels($0.drawn, scale: 1) }
        let columns = shown.filter { $0.role == "sidebar" }.map(\.frame) + (glass?.columns ?? [])
        var counts: [String: Int] = [:]
        let bars = shown.filter { $0.role == "toolbar" }.map(\.frame)
        // What a bar covers or fades of what scrolls by it: the scroll edge
        // effect runs from the bar to the nearer edge of the window (ADR
        // 0039), or of the sheet it is in: the smallest container around it,
        // half a point aside, as a half-height sheet, drawn scaled, starts
        // 1e-14 inside its bar right to left (iOS 27.2). With no bar of the
        // app's, iOS blurs what scrolls under the status bar.
        let fades = (bars + drawings.edges).map { bar in
            let plane = shown.filter { $0.role == "container" }.map(seen).filter { $0.insetBy(dx: -0.5, dy: -0.5).contains(bar) }.min { $0.width * $0.height < $1.width * $1.height } ?? scene
            let up = bar.midY < plane.midY
            return (rect: bar.union(CGRect(x: bar.minX, y: up ? plane.minY : plane.maxY, width: bar.width, height: 0)), up: up)
        }
        let faded = fades.map(\.rect)
        // A Table's cell holds words, and is none of a control's drawing.
        let parts = shown.filter { $0.part && !planes.contains($0.role) }.map { $0.shown($0.frame) }
        let ids = shown.map { item in
            if let given = item.id { return given }
            counts[item.role, default: 0] += 1
            let n = counts[item.role]!
            return n == 1 ? item.role : "\(item.role)-\(n)"
        }
        let overlaps = Evidence.overlaps(shown, ids: ids, in: drawings)
        let strangers = Evidence.strangers(shown, in: drawings)
        let controls = shown.filter { labelled.contains($0.role) }.map(seen)
        let buttonBezels = drawings.bezels.map { $0.frame.intersection(scene) }.filter { bezel in controls.contains { !Evidence.own([bezel], in: $0).isEmpty } }
        return shown.enumerated().map { index, item in
            let id = ids[index]
            var background: String?
            if planes.contains(item.role) {
                // A container's own area: what no other container or picture
                // inside it covers and no bar covers or fades, each as much
                // of it as is shown (a scroll view runs past the window),
                // nor a sidebar or an inspector it runs under. A sidebar's is its column's,
                // the bars aside; a section's is its rows'. Nor a shape
                // drawn clear of both its sides: a ground reaches its sides,
                // and what stands inset on it (a card, an undo bar's box) is
                // on it, as a 2026-12-19 QA trial read a full screen white
                // from the box of the bar under a grey list. Nor a
                // button's bezel, inset alike: a Form's section of one filled button
                // is its own grey, or on an iPad inspector's glass has none,
                // however little of it shows. One that reaches the sides is
                // left out too where a control draws it: a fill the app
                // composites is drawn in the same layers (`isBezel`).
                let own = seen(item)
                let onIt = (drawings.shapes + drawings.bezels.map(\.frame)).map { $0.intersection(scene) }.filter { $0.minX > own.minX + 0.5 && $0.maxX < own.maxX - 0.5 }
                    + buttonBezels
                // A picture that fills it whole covers it too: a `Canvas` a
                // row holds alone, labelled for VoiceOver, is the subject's
                // drawing, no fill of the app's (a saree's dye, a 2026-12-19
                // QA trial); a container of its frame is its twin.
                let planesIn = shown.filter { !$0.row && planes.contains($0.role) }.map(seen).filter { $0 != own }
                let picturesIn = shown.filter { !$0.row && $0.role == "image" }.map(seen)
                let inside = item.role == "sidebar" ? [] : (planesIn + picturesIn + onIt).filter { !$0.isEmpty && own.contains($0) }
                let pictures = bared(drawings, in: own).filter { item.role != "sidebar" || !own.contains($0) }
                let covered = inside + pictures + faded + columns.filter { !$0.contains(own) }
                // On a column's glass only what the app draws is read: the
                // glass around it is the system's, however little is left.
                let glassy = columns.contains { $0.contains(own) } ? onGlass : nil
                let system = glassy?.clear(in: own, excluding: covered) == true
                if !system, open(own, outside: covered), !pictures.contains(where: { carries($0, own, words: drawings.words) }) {
                    background = pixels?.dominant(in: own, excluding: covered) { Evidence.rounded(item.frame, item.radius, holds: $0) && glassy?.drawn(at: $0) ?? true }
                }
            }
            let drawn = item.shown(item.frame), line = item.words ?? item.frame
            let own = labelled.contains(item.role) ? own(unfilled(drawings, in: drawn), in: drawn) : []
            var prominent = item.confirmation && !item.selected
            // A shape its label draws is no style's fill, whatever its color.
            // One larger than the opaque bezel the button draws is what it
            // stands on, though most of it is under the button: a Mac Form's
            // section, 10 points out from its one button.
            let bezels = Evidence.own(drawings.bezels.filter(\.opaque).map(\.frame), in: drawn)
            let shapes = Evidence.own(drawings.shapes, in: drawn).filter { shape in !bezels.contains { $0 != shape && shape.contains($0) } }
            if !prominent, !item.selected, item.role == "button", let share = pixels?.saturatedShare(in: drawn, outside: own + bare(drawings, in: drawn) + shapes) {
                prominent = share >= Pixels.filledShare
            }
            // A progress may have the window's frame, round other elements'
            // words: theirs are none of its.
            let lettering = Evidence.words(of: item, in: drawings).filter { words in
                strangers[index]?.contains(words) != true && (item.role != "progress" || !shown.contains { other in
                    texts.union(labelled).contains(other.role) && other.frame != item.frame && item.frame.contains(other.frame) && !Evidence.own([words], in: other.shown(other.frame)).isEmpty
                })
            }
            let covered = !item.hidden && !item.part && texts.union(labelled).contains(item.role) && lettering.contains(where: drawings.covered.contains)
            // Its words are judged broken or cut only where nothing that
            // does not scroll with it stands over it: a text or a control of
            // a bar the screen insets over a list, on its ground, the largest
            // shape holding it but not the element (the starter's Undo bar,
            // on the ground its `safeAreaInset` draws from above its box to
            // the window's foot), or where there is none, the bar's own frame.
            // The words drawn there are the bar's, or hidden by it (dutar's
            // rows read broken in "Instrument Deleted" and cut under the
            // ground, a 2026-12-20 QA trial).
            let overlays = shown.filter { over in
                texts.union(labelled).contains(over.role) && !over.scrolls.starts(with: item.scrolls) && over.shown(over.frame).intersects(drawn)
            }.map { over in
                drawings.shapes.filter { $0.contains(over.frame) && !$0.contains(drawn) }.max { $0.width * $0.height < $1.width * $1.height } ?? over.shown(over.frame)
            }
            let judged = lettering.filter { words in !drawings.covered.contains(words) && !overlays.contains { $0.intersects(words) } }
            // Where the canvas tells where words are drawn, a control that
            // draws none of its own (a colour swatch named "Amber", a mark of
            // shapes on a plan) only says its label: it is broken inside no
            // word, and has no text color, as an icon has none; read off its
            // frame it would be two colors of its ground, a path on white in
            // a 2026-12-19 QA trial, 1.33:1.
            let unlettered = Evidence.brokenControls.contains(item.role) && !drawings.words.isEmpty && lettering.isEmpty
            // Nor is one whose words are each a line of its font: a label
            // broken inside a word takes two, so what it draws is not what
            // it says (a seat drawing "ЦМ" and saying "C8, Цэрэнгийн
            // Мөнхжаргал", a 2026-12-19 QA trial, iPad at large, mn).
            let oneLined = Evidence.brokenControls.contains(item.role) && !lettering.isEmpty && item.font.map { font in lettering.allSatisfy { $0.height < 1.5 * Evidence.lineHeight(font.points) } } == true
            // Nor is a text whose words are drawn half a line of its font or
            // more taller than its label takes wrapped in its width: it
            // draws other words than it says (a numeral drawing "0" in
            // 160 pt and saying "0 lengths", `.accessibilityLabel`, a
            // 2026-12-19 QA trial, iPad at accessibility3). Drawn shorter,
            // its words may be cut by a line limit, and still are. Nor is one
            // whose every line read is none of its label's.
            let seenWords = drawings.texts.filter { judged.contains($0.shown) }
            let renamed = !lettering.isEmpty && item.wraps.map { said in
                item.font.map { lettering.reduce(CGRect.null) { $0.union($1) }.height >= said + Evidence.lineHeight($0.points) / 2 } == true
            } == true || ["text", "progress"].contains(item.role) && !seenWords.isEmpty
                && seenWords.allSatisfy { Evidence.drawsUnbroken($0.lines, saying: item.text ?? "") }
            // A label is broken where it is drawn, whatever its frame: words
            // drawn on several lines narrower than their widest word (the
            // starter's bar Edit, its 44 pt frame holding "Editar", drawn
            // "Edita" over "r" in the width "Edit" took, a 2026-12-19 QA
            // trial, iPhone at large, gl).
            let drawnBroken = !renamed && Evidence.drawnBroken(item.drawnTexts, in: seenWords)
            // Nor is one whose every text is read in the lines it is drawn
            // in, whole there: its frame may be narrower than its lines. A
            // `Label`'s title iOS wraps back under its icon, its second line
            // starting left of the frame the title names ("Hīkinga" over
            // "Whakamutunga" from 68 pt before its 203.5 pt frame, a QA trial
            // of 0.1.175, iPad at accessibility3, mi), is wrapped, not broken.
            let readWhole = Evidence.readWhole(item.drawnTexts, in: seenWords)
            // A text's icon is none of its words: a `Label`'s, a shape or a
            // picture in its frame clear of every box its words are drawn
            // in, which the Mac's text frame takes in (an orange dot read as
            // its grey footnote's color, a 2026-12-20 QA trial). One its
            // words lie on is its ground.
            let icons = item.role == "text" && !lettering.isEmpty
                ? Evidence.own(drawings.shapes + drawings.pictures, in: drawn).filter { icon in !lettering.contains { $0.intersects(icon) } } : []
            // Its color is read in the part of its words shown, above the
            // ground of a bar the app insets that hides the rest; the words
            // there that scroll in nothing are the bar's, none of its own.
            // Of words nobody reads (`unread`), a sideways row's cut by its
            // room's edge or under an inspector's glass, it is read off none.
            let legible = lettering.filter { words in drawings.texts.first { $0.shown == words }.map { !unread($0, under: glass?.columns ?? []) } ?? true }
            let behind = legible.map { words in drawings.behind.first { $0.box == words } }
            let clear = behind.allSatisfy { $0 == nil } ? legible : zip(legible, behind).compactMap { words, behind -> CGRect? in
                if let behind { return behind.shown }
                return !item.scrolls.isEmpty && drawings.texts.first { $0.shown == words }?.scroll == nil ? nil : words
            }
            // A picture hung over a control's edge, most of it outside, is
            // no more its words than one inside: a clothes peg over a note's
            // top, its foot in the title's box, was read as the title, a
            // 2026-12-23 QA trial (iPad at accessibility3, ar). One any of
            // its words stand on is their ground.
            let hung = labelled.contains(item.role) ? drawings.pictures.filter { drawing in
                clear.contains { $0.intersects(drawing) } && Evidence.own([drawing], in: drawn).isEmpty && Evidence.own(clear, in: drawing).isEmpty
            } : []
            let ink = covered || unlettered && item.words == nil ? nil
                : ink(item, among: shown, pixels: pixels, scene: scene, bars: bars, faded: faded, parts: parts + own + icons + hung,
                      grounds: shapes + (item.role == "text" ? Evidence.own(drawings.pictures, in: drawn) : own) + Evidence.own(drawings.bezels.map(\.frame), in: drawn),
                      lettering: clear, drawings: drawings, clip: clear == lettering ? nil : clear.reduce(CGRect.null) { $0.union($1) })
            // An ellipsis is read only in lines shown whole: past the edge of
            // the window or of a scroll view, the dots over letters cut off
            // are three alike. So are those of what scrolls under a bar or
            // its fade, which the bar's glass blurs, into dots in one
            // appearance and not in the other (a 2026-12-19 QA trial, iPad at
            // accessibility3): of a text that scrolls there, only the part
            // below the bar is read, the line the bar's edge cuts aside, so
            // a turn cut by a line limit in view still is. A row's are read in each text it draws, where
            // the canvas tells: read across the row, an icon taller than a
            // line joins its lines into one.
            // A control's are read in each line of words it draws narrower
            // than its label needs: what its frame holds besides (its
            // fill's rounded edge, an icon) is none of them. A row's or a
            // control's label that holds an ellipsis of its own
            // ("Counting…") is not read for one. Each is read where its
            // letters are drawn (`Drawings.Words.ink`), as its box runs under
            // them over what the control draws there: a note's torn paper,
            // its ragged hairline three dots alike (Sabat, a QA trial of
            // 0.1.208, iPhone at accessibility3, ar).
            // Words the canvas tells clipped where the window's edge or its
            // scroll view's cuts the element, as iOS clips a List's, end at
            // that edge: the line it runs through shows in part, its top
            // alone (Tij's last row in view at an 852 pt screen's foot, the
            // dots over its ckb name's letters read three alike, a QA trial
            // of 0.1.156).
            let seenOf = seen(item)
            func inView(_ box: CGRect) -> (rect: CGRect, above: Bool, below: Bool)? {
                let rect = drawings.texts.first { $0.shown == box }?.ink ?? box
                guard !rect.isEmpty, item.shown(box).intersection(scene) == box else { return nil }
                let edgeAbove = item.frame.minY < seenOf.minY - 0.5 && rect.minY <= seenOf.minY + 0.5
                let edgeBelow = item.frame.maxY > seenOf.maxY + 0.5 && rect.maxY >= seenOf.maxY - 0.5
                guard !item.scrolls.isEmpty else { return (rect, edgeAbove, edgeBelow) }
                var (top, bottom) = (rect.minY, rect.maxY)
                for (fade, up) in fades where fade.intersects(rect) {
                    guard fade.minX <= rect.minX, fade.maxX >= rect.maxX else { return nil }
                    if up { top = max(top, fade.maxY) } else { bottom = min(bottom, fade.minY) }
                }
                guard top < bottom else { return nil }
                return (CGRect(x: rect.minX, y: top, width: rect.width, height: bottom - top), top > rect.minY || edgeAbove, bottom < rect.maxY || edgeBelow)
            }
            func whole(_ rect: CGRect) -> Bool { inView(rect).map { !$0.above && !$0.below } ?? false }
            let unsaid = !["…", "..."].contains { (item.label ?? "").contains($0) }
            // A text under another of the element's (a thread's last turn
            // under its name, a row's secondary line) drawn on several lines
            // is held to them by its line limit: the ellipsis on its last
            // line is not read, as a text's alone is not (Xalca's sidebar
            // rows, `Text(last.text).lineLimit(2)`, a QA trial of 0.1.147,
            // iPad). One on a line above its last, or on its one line, is.
            func endsCut(_ lines: [CGRect]) -> Bool {
                unsaid && lines.contains { line in
                    let under = lettering.contains { $0 != line && $0.midY < line.minY }
                    return inView(line).map { pixels?.ellipsisOnALine(in: $0.rect, cutAbove: $0.above, cutBelow: $0.below, lastHeld: under) == true } ?? false
                }
            }
            let cut = (item.overflows && whole(line) && (item.drawnCut || pixels?.ellipsis(in: line) == true))
                || item.needs.map { needs in endsCut(judged.filter { $0.width + 1 < needs }) } == true
                || (item.rowOfLines && endsCut(lettering.isEmpty ? [line] : judged))
            // Words a view that clips them cuts where no scroll shows the
            // rest: the room's edge beside an inspector, as an ellipsis is
            // read in none of them.
            let edge = item.cut ?? (texts.union(labelled).contains(item.role)
                ? lettering.lazy.compactMap { words in drawings.texts.first { $0.shown == words }?.cut }.first : nil)
            func points(_ f: CGRect) -> [Double] { [f.minX, f.minY, f.width, f.height].map { (Double($0) * 2).rounded() / 2 } }
            func tenths(_ points: Double) -> Double { (points * 10).rounded() / 10 }
            let size = item.font.map { tenths($0.points) }, largest = item.largest.map(tenths)
            return Element(
                id: id, role: item.role, label: item.label, text: item.text, prompt: item.prompt, value: item.value,
                frame: points(item.frame),
                enabled: item.enabled, prominent: prominent, heading: item.heading, selected: item.selected, part: item.part, multiline: item.multiline, truncated: item.truncated || cut || edge != nil, cut: edge, broken: (item.broken && !unlettered && !oneLined && !renamed && !readWhole) || drawnBroken ? true : nil, covered: covered ? true : nil, overlaps: overlaps.texts[index], under: overlaps.under[index], hidden: item.hidden ? true : nil, hit: item.hit.map(points), symbol: item.symbol.map(points), background: background ?? ink?.on,
                points: size, largest: size.flatMap { size in largest.flatMap { $0 > size ? $0 : nil } }, weight: item.font?.weight, foreground: ink?.text
            )
        }
    }

    /// Each text and control of `shown` no Mac sheet hides, by its index,
    /// and the words drawn in it (`words(of:)`), its own or another's.
    private static func holders(_ shown: [Found], in drawings: Drawings) -> [(index: Int, lettering: [CGRect])] {
        shown.indices.filter { !shown[$0].hidden && !shown[$0].part && texts.union(labelled).contains(shown[$0].role) }
            .map { (index: $0, lettering: words(of: shown[$0], in: drawings)) }
    }

    /// The words of `drawings` drawn in each control of `shown` that are
    /// another element's, by the control's index: those of a text element
    /// smaller than it, and their copy the app hides from VoiceOver, the same
    /// words, which the control's label does not say: a sum struck on a pan
    /// for both sides of a table, one upside down, had the pan's brass read
    /// as its button's words, 1.24:1, a 2026-12-24 QA trial.
    private static func strangers(_ shown: [Found], in drawings: Drawings) -> [Int: [CGRect]] {
        func area(_ index: Int) -> CGFloat { shown[index].frame.width * shown[index].frame.height }
        // Whole words: a "g" is none of "Hangs".
        func spoken(_ text: String) -> Set<Substring> { Set(text.split { $0.isWhitespace || $0 == "," }) }
        let holders = holders(shown, in: drawings)
        let written = holders.filter { shown[$0.index].role == "text" }
        var found: [Int: [CGRect]] = [:]
        for control in holders where labelled.contains(shown[control.index].role) {
            let over = control.lettering.filter { words in written.contains { area($0.index) < area(control.index) && $0.lettering.contains(words) } }
            guard !over.isEmpty else { continue }
            let said = drawings.texts.filter { over.contains($0.shown) }.compactMap(\.said)
            let label = spoken(shown[control.index].label ?? "")
            let copies = drawings.texts.filter { text in
                control.lettering.contains(text.shown) && text.said.map { said.contains($0) && !spoken($0).isSubset(of: label) } == true
            }
            found[control.index] = over + copies.map(\.shown)
        }
        return found
    }

    /// The texts of `drawings` drawn over each other (`Drawings.overlaps`),
    /// and those a control hides part of (`Drawings.under`), for each of
    /// `shown`, whose ids are `ids`: a text is of the smallest text or
    /// control that shows it as its own words (`words(of:)`), none a Mac
    /// sheet hides, and a drawing of the smallest control it is drawn in. A
    /// pair is of its first text's, or else of the other's. What a control
    /// draws over its own words is its design, and what no control draws
    /// hides them only as `covered`.
    static func overlaps(_ shown: [Found], ids: [String], in drawings: Drawings) -> (texts: [Int: [Overlap]], under: [Int: [Overlap]]) {
        var (found, under) = ([Int: [Overlap]](), [Int: [Overlap]]())
        guard !drawings.overlaps.isEmpty || !drawings.under.isEmpty else { return (found, under) }
        let holders = holders(shown, in: drawings)
        func smallest(_ indices: [Int]) -> Int? {
            indices.min { shown[$0].frame.width * shown[$0].frame.height < shown[$1].frame.width * shown[$1].frame.height }
        }
        func holding(_ words: Drawings.Words) -> [Int] { holders.filter { $0.lettering.contains(words.shown) }.map(\.index) }
        // What a text is quoted by: its words as drawn, or, where its
        // letters do not read back, the app's own, the element's text as
        // wide as it is drawn, or its whole label.
        func quoted(_ words: Drawings.Words, of element: Int?) -> String {
            let said = words.said ?? ""
            guard let item = element.map({ shown[$0] }), let label = item.label ?? item.text, said.isEmpty || !label.contains(said), !readsBack(label) else { return said }
            let width = words.whole.width * CGFloat(max(1, words.lines.count))
            return item.joined.min { abs(line($0).width - width) < abs(line($1).width - width) }?.string ?? label
        }
        for pair in drawings.overlaps {
            let (first, second) = (smallest(holding(pair.first)), smallest(holding(pair.second)))
            if let first {
                found[first, default: []].append(Overlap(words: quoted(pair.first, of: first), over: quoted(pair.second, of: second), element: second.map { ids[$0] }))
            } else if let second {
                found[second, default: []].append(Overlap(words: quoted(pair.second, of: second), over: pair.first.said ?? "", element: nil))
            }
        }
        for (words, cover) in drawings.under {
            let own = holding(words)
            guard let control = smallest(holders.map(\.index).filter { labelled.contains(shown[$0].role) && !Evidence.own([cover], in: shown[$0].shown(shown[$0].frame)).isEmpty }),
                  !own.contains(control) else { continue }
            let text = smallest(own)
            let pair = Overlap(words: quoted(words, of: text), over: shown[control].label ?? "", element: text.map { _ in ids[control] })
            // A control may draw its fill in several layers.
            if under[text ?? control]?.contains(pair) != true { under[text ?? control, default: []].append(pair) }
        }
        return (found, under)
    }

    /// The least a fill is read from, in points each way: a separator and
    /// its smoothed edge are 2 at most, a pixel each at scale 1.
    static let leastFill: CGFloat = 3

    /// Whether `area` has a square of `leastFill` outside every one of
    /// `covered`. One that has can be slid left and up until it meets the
    /// area's edge or a covered one's, so only those places are tried.
    static func open(_ area: CGRect, outside covered: [CGRect]) -> Bool {
        let (lefts, tops) = ([area.minX] + covered.map(\.maxX), [area.minY] + covered.map(\.maxY))
        return lefts.contains { x in
            tops.contains { y in
                let square = CGRect(x: x, y: y, width: leastFill, height: leastFill)
                return area.contains(square) && !covered.contains(where: square.intersects)
            }
        }
    }

    /// Whether `point` of `rect` is inside its corners, rounded by `radius`.
    static func rounded(_ rect: CGRect, _ radius: CGFloat, holds point: CGPoint) -> Bool {
        let (x, y) = (radius - min(point.x - rect.minX, rect.maxX - point.x), radius - min(point.y - rect.minY, rect.maxY - point.y))
        return x <= 0 || y <= 0 || x * x + y * y <= radius * radius
    }

    /// How `words`, those said for an element of `role` or an empty field's
    /// `prompt`, do not fit `size`: any of the texts the label of a text, a
    /// progress, a button, a link or a toggle joins (`pieces`), each drawn in
    /// the frame's width, may be broken inside a word, and a
    /// text or a prompt overflow its line; and the width a control's
    /// widest text needs on one line, which a line it draws narrower and
    /// ending in an ellipsis is cut of ("Take Off the S…"; `Found.needs`). No
    /// other role's label is drawn as said, nor is overflow told of a
    /// control's, whose label may hold more than it draws; nor is a
    /// control's label it does not draw (`drawn`) broken. Of a text or a
    /// progress broken, the height its words take wrapped (`Found.wraps`),
    /// but where it joins several, how far apart they stand being unsaid;
    /// and the texts it draws as said (`Found.drawnTexts`). A label `oneLine`
    /// by design, a large title UIKit draws, wraps in no word: it is one line
    /// however tall, as Nastaliq's with its room is, 81.5 pt for 34 pt words.
    static func misfit(role: String, _ words: NSAttributedString?, prompt: Bool, oneLine: Bool = false, in size: CGSize) -> (broken: Bool, overflows: Bool, needs: CGFloat?, wraps: CGFloat?, drawnTexts: [NSAttributedString]) {
        guard let words else { return (false, false, nil, nil, []) }
        let texts = pieces(of: words), said = ["text", "progress"].contains(role)
        let drawsThem = said || (brokenControls.contains(role) && drawn(texts, in: size))
        let size = oneLine ? CGSize(width: size.width, height: min(size.height, line(words).height)) : size
        let broken = drawsThem && texts.contains { breaksAWord($0, in: size) }
        // An ellipsis of its own reads as a cut: its frame may be rounded to
        // the pixel under its width.
        let slack: CGFloat = ["…", "..."].contains(where: words.string.contains) ? 1 : 0
        return (broken, (role == "text" || prompt) && overflows(words, in: size, slack: slack), brokenControls.contains(role) ? texts.map(needed).max() : nil,
                said && broken && texts.count == 1 ? wrapped(words, in: size.width) : nil,
                drawsThem && !oneLine ? texts : [])
    }

    /// Whether one of `texts` is seen broken inside a word in one of
    /// `lettering`, the boxes words are drawn in: in a box narrower than its
    /// widest word, on a line in view. A box whose lines read as one of the
    /// texts (`starts(of:in:)`) is that text's, judged in them, whatever the
    /// system hyphenates ("Us-/tad").
    ///
    /// Any other is judged by its height: as tall as the text wrapped in
    /// its width, two lines or more. A box of other drawing (a symbol over
    /// a title) is no such box,
    /// nor is one of words drawn in another font than said: a label said by
    /// an `.accessibilityLabel` `Text`, in the body's font, and drawn in a
    /// smaller one, its lines shorter than said, more than an eighth of a
    /// line from the said words' height (Pisanki's turn button, "Перавярнуць"
    /// over "пісанку" drawn in 36 pt, said in 40 pt, a 2026-12-19 QA trial).
    /// Where there are as many boxes as texts, each at its own height, each
    /// text is drawn in its own, top to bottom as said, and judged in that
    /// one alone: a row's name fits the box of the grey line under it as
    /// well as broken words do (dutar's "نۇرمۇھەممەدنىڭ دۇتارى", 113 pt
    /// wide at 17 pt, in its 27 days' box, 107 by 46 pt, a 2026-12-20 QA
    /// trial, iPad at large, ug).
    static func drawnBroken(_ texts: [NSAttributedString], in lettering: [Drawings.Words]) -> Bool {
        func broken(_ text: NSAttributedString, in box: Drawings.Words) -> Bool {
            let one = line(text).height, (width, height) = (box.whole.width, box.whole.height), set = wrapped(text, in: width + 1)
            // SwiftUI sets a text style's lines further apart than its
            // font's height, footnote's 13 pt every 18: each past the first
            // may take a fifth of a line more.
            let spaced = ((set / one).rounded() - 1) * one / 5
            return height >= 1.5 * one && width + 1 < widestWord(text) && height > set - one / 8 && height < set + spaced + one / 8
                && breaksInView(text.string, at: starts(of: text, in: width + 1), in: box)
        }
        var (texts, unread) = (texts, [Drawings.Words]())
        for box in lettering {
            let read = texts.indices.lazy.compactMap { index in starts(of: box.lines, in: texts[index].string).map { (index, $0) } }.first
            guard let (index, starts) = read else { unread.append(box); continue }
            let text = texts.remove(at: index)
            if box.whole.width + 1 < widestWord(text), breaksInView(text.string, at: starts, in: box) { return true }
        }
        let stacked = unread.sorted { $0.whole.midY < $1.whole.midY }
        if texts.count > 1, stacked.count == texts.count, zip(stacked, stacked.dropFirst()).allSatisfy({ $0.whole.midY + 1 < $1.whole.midY }) {
            return zip(texts, stacked).contains { broken($0, in: $1) }
        }
        return texts.contains { text in unread.contains { broken(text, in: $0) } }
    }

    /// Whether `lines`, those a text is drawn in, break no word of `said`,
    /// its label: there is one (a figure "66" labelled "67-manta 66", a QA
    /// trial of 0.1.186, macOS), or one of several holds words the label
    /// does not. Letters that do not read back (`readsBack`) tell nothing.
    static func drawsUnbroken(_ lines: [String], saying said: String) -> Bool {
        func letters(_ text: some StringProtocol) -> String {
            String(String.UnicodeScalarView(String(text).precomposedStringWithCompatibilityMapping.lowercased().unicodeScalars.filter {
                $0.properties.isAlphabetic || $0.properties.numericType != nil
            }))
        }
        guard lines.count > 1 else { return lines.count == 1 }
        let label = letters(said)
        guard readsBack(label) else { return false }
        return lines.flatMap { $0.split(separator: "…") }.map(letters).contains { !$0.isEmpty && !label.contains($0) }
    }

    /// Whether `text` reads back from what is drawn as it is said: letters
    /// from Hebrew's to Georgian's, joined or stacked, do not all
    /// (`DrawnFonts.lines`).
    private static func readsBack(_ text: String) -> Bool { !text.unicodeScalars.contains { (0x590..<0x1100).contains($0.value) } }

    /// Whether each of `texts` is read in a box of `lettering`, its lines
    /// that text's words (`starts(of:in:)`): what it draws tells where its
    /// lines break, which `drawnBroken` judges, whatever its frame.
    static func readWhole(_ texts: [NSAttributedString], in lettering: [Drawings.Words]) -> Bool {
        !texts.isEmpty && texts.allSatisfy { text in lettering.contains { starts(of: $0.lines, in: text.string) != nil } }
    }

    /// Whether `text`, whose lines after the first begin at `starts`, ends a
    /// line inside a word in the part of `box` in view. A line is in view
    /// but for a fifth of it, what hangs under its letters.
    private static func breaksInView(_ text: String, at starts: [Int], in box: Drawings.Words) -> Bool {
        let words = Set(unbroken(text).map(\.location)), pitch = box.whole.height / CGFloat(starts.count + 1)
        return starts.enumerated().contains { index, start in
            let top = box.whole.minY + CGFloat(index) * pitch
            return !words.contains(start) && top >= box.shown.minY - pitch / 5 && top + pitch <= box.shown.maxY + pitch / 5
        }
    }

    /// Where in `text` each of `lines` but the first begins, in UTF-16
    /// units: nil where they are not its words, all of them, in order. A
    /// hyphen it does not hold is the system's; a blank, or a mark that
    /// draws nothing, is passed over.
    static func starts(of lines: [String], in text: String) -> [Int]? {
        func blank(_ scalar: Unicode.Scalar) -> Bool { scalar.properties.isWhitespace || scalar.properties.isDefaultIgnorableCodePoint }
        let scalars = text.unicodeScalars, said = scalars.indices.filter { !blank(scalars[$0]) }
        var (next, starts) = (0, [Int]())
        for line in lines {
            if next > 0, next < said.count { starts.append(said[next].utf16Offset(in: text)) }
            for scalar in line.unicodeScalars where !blank(scalar) {
                if next < said.count, scalars[said[next]] == scalar { next += 1 } else if scalar != "-", scalar != "\u{2010}" { return nil }
            }
        }
        return next > 0 && next == said.count ? starts : nil
    }

    /// Where each line of `text` but the first begins, set in its `.font`s
    /// and wrapped in `width`, in UTF-16 units.
    private static func starts(of text: NSAttributedString, in width: CGFloat) -> [Int] {
        let path = CGPath(rect: CGRect(x: 0, y: 0, width: width, height: 100_000), transform: nil)
        let frame = CTFramesetterCreateFrame(CTFramesetterCreateWithAttributedString(text), CFRange(), path, nil)
        return (CTFrameGetLines(frame) as? [CTLine] ?? []).dropFirst().map { CTLineGetStringRange($0).location }
    }

    /// The pieces of `text` no line may break inside: a word, a Chinese
    /// character, a hyphenated word's halves.
    private static func unbroken(_ text: String) -> [NSRange] {
        var found: [NSRange] = []
        let pieces = CFStringTokenizerCreate(nil, text as CFString, CFRange(location: 0, length: text.utf16.count), kCFStringTokenizerUnitLineBreak, nil)
        while !CFStringTokenizerAdvanceToNextToken(pieces).isEmpty {
            let range = CFStringTokenizerGetCurrentTokenRange(pieces)
            found.append(NSRange(location: range.location, length: range.length))
        }
        return found
    }

    /// The width the widest piece of `text` no line may break inside needs,
    /// set in its `.font`s (`breaksAWord`'s pieces).
    static func widestWord(_ text: NSAttributedString) -> CGFloat {
        unbroken(text.string).map { line(text.attributedSubstring(from: $0)).width }.max() ?? 0
    }

    /// Whether a control of `size` may draw the `texts` its label joins: set
    /// in their fonts, each wrapped in its width, they fit its height. iOS
    /// names the font of a label a control only says (an icon-only button's
    /// sentence, `.accessibilityLabel` or a `Label`'s `.iconOnly` title) as
    /// it names a drawn one's (iOS 27.2); wrapped in a 44 pt symbol's width,
    /// it takes lines the symbol's height has not.
    static func drawn(_ texts: [NSAttributedString], in size: CGSize) -> Bool {
        texts.reduce(0) { $0 + wrapped($1, in: size.width) } <= size.height + 1
    }

    /// The height `text`, set in its `.font`s, takes wrapped in `width`.
    static func wrapped(_ text: NSAttributedString, in width: CGFloat) -> CGFloat {
        let setter = CTFramesetterCreateWithAttributedString(text)
        return CTFramesetterSuggestFrameSizeWithConstraints(setter, CFRange(), nil, CGSize(width: width, height: .greatestFiniteMagnitude), nil).height
    }

    /// The controls whose label's texts are judged broken inside a word.
    static let brokenControls: Set<String> = ["button", "link", "toggle"]

    /// Whether `text`, set in its `.font`s and wrapped in `size`, is broken
    /// inside a word ("La/st/do/ne"): it takes more than a line, and a piece
    /// of it no line may break inside is wider than the line. The pieces are
    /// Unicode's: a word, a Chinese character, a hyphenated word's halves. One
    /// line too narrow is cut or scaled (`overflows`), not broken.
    static func breaksAWord(_ text: NSAttributedString, in size: CGSize) -> Bool {
        line(text).height * 1.5 < size.height && widestWord(text) > size.width + 1
    }

    /// Whether `text`, set in its `.font`s, has one line in `size` and needs
    /// one wider by more than `slack`. Of an accessibility label that is not
    /// yet a cut: the words said may be drawn narrower (tracked, scaled) or
    /// not at all.
    static func overflows(_ text: NSAttributedString, in size: CGSize, slack: CGFloat = 1) -> Bool {
        let needed = line(text)
        return size.height <= 1.5 * needed.height && needed.width > size.width + slack
    }

    /// The size of `text` set in its `.font`s on one line, the spaces at its
    /// end aside.
    static func line(_ text: NSAttributedString) -> CGSize {
        var (ascent, descent): (CGFloat, CGFloat) = (0, 0)
        let line = CTLineCreateWithAttributedString(text)
        let width = CTLineGetTypographicBounds(line, &ascent, &descent, nil) - CTLineGetTrailingWhitespaceWidth(line)
        return CGSize(width: width, height: ascent + descent)
    }

    /// The width `text` needs on one line, a line's height for each symbol
    /// in it (U+FFFC), which no font tells the width of.
    private static func needed(_ text: NSAttributedString) -> CGFloat {
        let line = line(text)
        return line.width + line.height * CGFloat(text.string.unicodeScalars.count { $0 == "\u{FFFC}" })
    }

    /// The height of a line of the system font at `points`, as `line` sets it.
    static func lineHeight(_ points: Double) -> CGFloat {
        let font = CTFontCreateUIFontForLanguage(.system, points, nil) ?? CTFontCreateWithName("Helvetica" as CFString, points, nil)
        return CTFontGetAscent(font) + CTFontGetDescent(font)
    }

    /// The text a found element carries: a text field's is its input's, a
    /// `text`'s or a `progress`'s its `label`, and no other role carries any.
    static func text(role: String, input: String?, label: String?) -> String? {
        role == "text_field" ? input : (texts.contains(role) ? label : nil)
    }

    /// Whether a `progress` drawn in `frame` holds the `indicator`: the two
    /// are laid out apart, a fraction of a point off at some text sizes.
    static func holds(_ frame: CGRect, _ indicator: CGRect) -> Bool { frame.insetBy(dx: -1, dy: -1).contains(indicator) }

    /// The texts an accessibility `label` joins: iOS reads the texts of one
    /// element (a spinner's "In progress" and its message, a cell's name and
    /// its cadence) as one label, each piece parted from the next by a run
    /// of no attributes (iOS 27.2). A label of no such run is one piece.
    static func pieces(of label: NSAttributedString) -> [NSAttributedString] {
        var pieces: [NSMutableAttributedString] = []
        var parted = true
        label.enumerateAttributes(in: NSRange(location: 0, length: label.length)) { attributes, range, _ in
            if attributes.isEmpty { parted = true; return }
            if parted { pieces.append(NSMutableAttributedString()) }
            parted = false
            pieces[pieces.count - 1].append(label.attributedSubstring(from: range))
        }
        return pieces.isEmpty ? [label] : pieces
    }

    /// The attributed label `said` with each image inline in a text as it
    /// is drawn, one U+FFFC, as the plain `label` has it: iOS says there the
    /// image's name, "Parwan" joined to a chevron as "Parwan Forward", a word
    /// no line draws (iOS 27.2). `said` itself where the two differ in more.
    static func symbolsAsDrawn(_ said: NSAttributedString, label: String) -> NSAttributedString {
        let symbol = "\u{FFFC}", texts = label.components(separatedBy: symbol)
        guard texts.count > 1, said.string != label,
              let named = try? NSRegularExpression(pattern: "\\A" + texts.map(NSRegularExpression.escapedPattern).joined(separator: "(.+?)") + "\\z", options: .dotMatchesLineSeparators),
              let match = named.firstMatch(in: said.string, range: NSRange(location: 0, length: said.length)) else { return said }
        let drawn = NSMutableAttributedString(attributedString: said)
        for index in (1..<match.numberOfRanges).reversed() { drawn.replaceCharacters(in: match.range(at: index), with: symbol) }
        return drawn
    }

    /// What a `progress`'s `label` says but its `indicator`'s own words.
    static func message(_ label: NSAttributedString, indicator: String?) -> NSAttributedString {
        var pieces = pieces(of: label)
        if let own = pieces.firstIndex(where: { $0.string == indicator }) { pieces.remove(at: own) }
        return joined(pieces)
    }

    /// `pieces` as one label, parted as iOS parts them (`pieces(of:)`).
    static func joined(_ pieces: [NSAttributedString]) -> NSAttributedString {
        let label = NSMutableAttributedString()
        for piece in pieces {
            if label.length > 0 { label.append(NSAttributedString(string: ", ")) }
            label.append(piece)
        }
        return label
    }

    /// Whether an element of `id` is the navigation's back button: in a
    /// navigation bar, its own element, a button; outside one, the view
    /// UIKit draws it as, which carries no button trait. Folded, an iPhone
    /// Duo stands it on the bar down its side, no navigation bar: a
    /// `_UIButtonBarButton` in a `_UIFloatingBarContainerView`, measured on
    /// the starter's opened item (iOS 27.2).
    static func isBack(_ id: String?, bar: Bool, button: Bool) -> Bool {
        bar ? button && (id == "BackButton" || id == "chevron.backward") : id == "BackButton"
    }

    /// Whether the area a touch acts on an element is measured: a bar's
    /// controls, and the back button wherever it stands, on a folded iPhone
    /// Duo's side bar too, outside any bar.
    static func measuresHit(bar: Bool, role: String) -> Bool { bar || role == "back" }

    /// Whether a found element is the title a navigation bar draws, a
    /// heading wherever it is: a `text` read as a heading in the `bar`, or
    /// as its large title, held by a view of `NavigationBarLargeTitleView`
    /// among its `holders` (the classes of the views holding it, nearest
    /// first), which UIKit puts in the list it scrolls with, outside the
    /// bar, in an app linked with the iOS 27 SDK; and any `text` the bar's
    /// title control holds: folded, an iPhone Duo draws a large title
    /// there, in the bar, with no header trait, where the inline title in
    /// that control carries it (iOS 27.2).
    static func isTitle(role: String, heading: Bool, bar: Bool, holders: [String]) -> Bool {
        guard role == "text" else { return false }
        if holders.contains(where: { $0.contains("NavigationBarLargeTitleView") }) { return heading }
        return bar && (heading || holders.contains { $0.contains("NavigationBarTitleControl") })
    }

    /// The id a found element carries: its identifier, or
    /// `navigation-title` for a bar's `title` (`isTitle`) without one.
    /// None for the system's `back`.
    static func id(_ given: String?, role: String, title: Bool) -> String? {
        role == "back" ? nil : given ?? (title ? "navigation-title" : nil)
    }

    /// A Mac window's `found` elements, its title named: the text in its
    /// toolbar, wherever its element hangs, that scrolls in nothing. What
    /// a scroll view runs under the toolbar is none of it (an answer read
    /// as a second title, a 2026-12-19 QA trial): one window has one title.
    static func titled(_ found: [Found]) -> [Found] {
        let bars = found.filter { $0.role == "toolbar" }.map(\.frame)
        return found.map { item in
            guard item.role == "text", item.scrolls.isEmpty, bars.contains(where: { $0.contains(item.frame) }) else { return item }
            var title = item
            title.heading = true
            title.id = item.id ?? "navigation-title"
            return title
        }
    }

    /// What an iOS simulator's capture of `variant` does not show as the
    /// device would, whichever Mac runs it, its scene on `screen`. An iPhone
    /// Duo's inner display is drawn unfolded, on its own screen
    /// (docs/adr/0071-iphone-duo-unfolds-in-its-simulator.md); on another,
    /// its simulator did not unfold and the capture says so.
    static func simulatorLacks(_ variant: Variant, screen: CGSize) -> [String] {
        var lacks = ["no touch, haptics or device sensors"]
        if variant.platform == "iPad" {
            lacks.append("the Liquid Glass of a split view's sidebar is drawn without the faint, blurred color the content beside it lends it on the screen")
        }
        if variant.platform == "iPhone Duo", variant.regularWidth, screen != CGSize(width: variant.width, height: variant.height) {
            lacks.append("the iPhone Duo was not unfolded, as SpringBoard did not unfold its simulator: its inner display is this \(Int(variant.width))×\(Int(variant.height)) window at regular width on the outer display: its bars stand across, as the inner display's in portrait do, and its split view chooses its columns for a window wider than its screen, which may lay the sidebar over the pane where the device would set it beside")
        }
        return lacks
    }

    /// A split view's column beside its others (the `sidebar`, an
    /// inspector), in the window's points: the part of `column` the window
    /// shows, when it is drawn narrower than the window; nil for a full-width or unshown column.
    static func column(_ column: CGRect, in window: CGRect) -> CGRect? {
        let frame = column.intersection(window)
        return !frame.isEmpty && frame.width < window.width ? frame : nil
    }

    /// The area a touch acts on a control in, `drawn` in `window` (a stock
    /// `+`, 41.5 pt wide, touched 62): `drawn` and every whole point out from
    /// its middle that `acts` up to its end, which an area's far edges leave
    /// out (a 44 pt circle of glass is 44 wide); nil when that is not a
    /// point more than `drawn`.
    static func touched(_ drawn: CGRect, in window: CGRect, acts: (CGPoint) -> Bool) -> CGRect? {
        let middle = CGPoint(x: drawn.midX, y: drawn.midY)
        func reach(_ dx: CGFloat, _ dy: CGFloat) -> CGFloat {
            var far: CGFloat = 0
            while true {
                let end = far + 1 - 0.01
                let next = CGPoint(x: middle.x + dx * end, y: middle.y + dy * end)
                guard window.contains(next), acts(next) else { return far }
                far += 1
            }
        }
        let (left, right, up, down) = (reach(-1, 0), reach(1, 0), reach(0, -1), reach(0, 1))
        let hit = drawn.union(CGRect(x: middle.x - left, y: middle.y - up, width: left + right, height: up + down))
        return hit.width >= drawn.width + 1 || hit.height >= drawn.height + 1 ? hit : nil
    }

    /// Whether a view is a `container`, from what kind of view it is: the
    /// controller's drawn view, a scroll view that is not a text view (a
    /// text view scrolls, and is its field's), or a cell.
    static func isContainer(controllersView: Bool, scrollView: Bool, textView: Bool, cell: Bool) -> Bool {
        controllersView || (scrollView && !textView) || cell
    }
}

/// A frame's pixels, 8-bit RGBA in sRGB, read in the window's points.
struct Pixels {
    /// The share of a button's pixels that must be saturated, their largest
    /// channel less their smallest at least `saturated`, for the button to be
    /// drawn filled with a color: a bordered button's grey bezel is not
    /// saturated, a plain button's colored text too little of it.
    static let filledShare = 0.4
    static let saturated = 0.25

    let width: Int
    let height: Int
    let scale: Int
    private let bytes: [UInt8]

    init?(_ png: Data, scale: Int) {
        guard let source = CGImageSourceCreateWithData(png as CFData, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let space = CGColorSpace(name: CGColorSpace.sRGB) else { return nil }
        let (width, height) = (image.width, image.height)
        self.width = width
        self.height = height
        self.scale = max(scale, 1)
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        let drawn: Bool = bytes.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(
                data: buffer.baseAddress, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: width, height: height))
            return true
        }
        guard drawn else { return nil }
        self.bytes = bytes
    }

    /// The color most of `rect` shows outside `excluding`, `#RRGGBB`; nil
    /// when none of it is left. Colors a dither apart are one: counted by
    /// `bucket`, the winning bucket answers its commonest exact color. Only
    /// the points `kept` are counted.
    func dominant(in rect: CGRect, excluding: [CGRect], kept: (CGPoint) -> Bool = { _ in true }) -> String? {
        var counts: [UInt32: Int] = [:]
        _ = sample(rect, excluding: excluding) { if kept($1) { counts[$0 & 0xFFFFFF, default: 0] += 1 } }
        var buckets: [UInt32: Int] = [:]
        for (rgb, n) in counts { buckets[Pixels.bucket(rgb), default: 0] += n }
        func most<K: Comparable>(_ tally: [K: Int]) -> K? {
            tally.max { $0.value < $1.value || ($0.value == $1.value && $0.key > $1.key) }?.key
        }
        guard let won = most(buckets), let rgb = most(counts.filter { Pixels.bucket($0.key) == won }) else { return nil }
        return String(format: "#%06X", rgb)
    }

    /// `rgb` with each channel to within 4 levels: a dither's neighbours
    /// share one.
    static func bucket(_ rgb: UInt32) -> UInt32 { rgb & 0xFCFCFC }

    /// The share of the picture its commonest color fills, by `bucket`.
    var largestShare: Double {
        var counts: [UInt32: Int] = [:]
        let all = CGRect(x: 0, y: 0, width: width / scale, height: height / scale)
        let total = sample(all, excluding: []) { counts[Pixels.bucket($0), default: 0] += 1 }
        return Double(counts.values.max() ?? 0) / Double(max(total, 1))
    }

    /// Whether anything is drawn at `point`, in points.
    func drawn(at point: CGPoint) -> Bool {
        let (px, py) = (Int(point.x * Double(scale)), Int(point.y * Double(scale)))
        return px >= 0 && py >= 0 && px < width && py < height && bytes[(py * width + px) * 4 + 3] > 0
    }

    /// Whether nothing is drawn in most of `rect` outside `excluding`.
    func clear(in rect: CGRect, excluding: [CGRect]) -> Bool {
        var clear = 0
        let total = sample(rect, excluding: excluding) { if $0 >> 24 == 0 { clear += 1 } }
        return clear * 2 > total
    }

    /// The share of `rect`'s pixels that are saturated and outside every one
    /// of `pictures`; nil when none is in the frame.
    func saturatedShare(in rect: CGRect, outside pictures: [CGRect]) -> Double? {
        var saturated = 0
        let total = sample(rect, excluding: []) { _ in }
        _ = sample(rect, excluding: pictures) { if Pixels.chroma($0) >= Pixels.saturated { saturated += 1 } }
        return total > 0 ? Double(saturated) / Double(total) : nil
    }

    /// Its largest channel less its smallest, 0 to 1: 0 for a grey.
    static func chroma(_ rgb: UInt32) -> Double {
        let channels = [Double(rgb >> 16 & 0xFF), Double(rgb >> 8 & 0xFF), Double(rgb & 0xFF)]
        return (channels.max()! - channels.min()!) / 255
    }

    /// The contrast, as WCAG 2 has it, over which a pixel is ink and not
    /// its background's dither or glass.
    static let inked = 1.25
    /// The most of a line of text its ink covers; text measured 0.2 to 0.61
    /// of its box, the most light on dark, which smoothing draws wide; an
    /// ellipse is 0.785, a filled box or a picture more. A few dense
    /// characters of a line cover more (`offGround`).
    static let inkedMost = 0.7

    /// The color of the text drawn in `rect`, outside `excluding`, and of
    /// what it is drawn on, the color most of `rect` shows; nil where the
    /// pixels do not tell. The text's is the one furthest in contrast from
    /// that, as a glyph's edges are smoothed toward it.
    ///
    /// A `label`'s rect holds an icon or a chevron too, and lines of other
    /// colors: it is read line by line, each line by its runs of ink, and
    /// the faintest run wide enough to be words is the one answered. One at
    /// the rect's top or bottom is the control's own outline, where the rect
    /// is `outlined`: a text's own is not, and a comma ends at its foot.
    /// What the corners of `shape`, the one it is drawn on, show is no ink.
    /// `lines` are where its lines lie, each read on its own ground. A
    /// stretch of one of `over`, the parts of its lines a drawing reaches,
    /// that stands on another ground is no ink, and where the text runs onto
    /// it, the one it shows least on is answered: a white line whose last
    /// word lay on a kite's pale paper was read on the sky alone (a QA trial
    /// of 0.1.220, iPhone Duo unfolded, fa-AF). Nil where such a ground is
    /// the text's own color: whether words are lost there, no pixel tells.
    func ink(in rect: CGRect, lines: [CGRect] = [], excluding: [CGRect], label: Bool, outlined: Bool = true, on shape: CGRect? = nil, over: [CGRect] = []) -> (text: String, on: String, contrast: Double)? {
        guard let drawn = contrasts(in: rect, lines: lines, excluding: excluding, on: shape) else { return nil }
        let s = Double(scale)
        let (x0, y0, columns, rows, contrast, grounds) = (drawn.x, drawn.y, drawn.columns, drawn.rows, drawn.contrast, drawn.grounds)
        func inked(_ x: Int, _ y: Int) -> Bool { contrast[y * columns + x] > Pixels.inked }
        let elsewhere = over.flatMap { offGround(drawn, in: $0) }
        /// The strongest pixel of a part of the rect on its own ground, when
        /// ink covers no more of it than text does.
        func strongest(_ xs: Range<Int>, _ ys: Range<Int>) -> (contrast: Double, color: UInt32, on: UInt32)? {
            var best = (contrast: 1.0, color: grounds[0], on: grounds[0])
            var count = 0
            for y in ys {
                for x in xs where inked(x, y) {
                    count += 1
                    if contrast[y * columns + x] > best.contrast, !elsewhere.contains(where: { $0.xs.contains(x) && $0.ys.contains(y) }) { best = (contrast[y * columns + x], color(x0 + x, y0 + y), grounds[y * columns + x]) }
                }
            }
            return best.contrast > 1 && Double(count) <= Pixels.inkedMost * Double(xs.count * ys.count) ? best : nil
        }
        /// The runs of ink of the part of the rect, each one line: cut into
        /// lines, each line where a gap is over 0.6 of its height, as
        /// between words none is, or over 6 points, less than an icon stands
        /// from its text (large words part there, to no harm), and each run
        /// again, as an icon as tall as two lines beside it makes them one.
        func runs(_ xs: Range<Int>, _ ys: Range<Int>) -> [(xs: Range<Int>, ys: Range<Int>)] {
            Pixels.spans(ys, gap: 0) { y in xs.contains { inked($0, y) } }.flatMap { line in
                Pixels.spans(xs, gap: Int(min(0.6 * Double(line.count), 6 * s))) { x in line.contains { inked(x, $0) } }.flatMap { run in
                    run == xs && line == ys ? [(run, line)] : runs(run, line)
                }
            }
        }
        let found: (contrast: Double, color: UInt32, on: UInt32)?
        if label {
            // A run twice as wide as tall is words: an icon is not.
            found = runs(0..<columns, 0..<rows).filter {
                (!outlined || $0.ys.lowerBound > 0 && $0.ys.upperBound < rows) && Double($0.ys.count) >= 4 * s && $0.xs.count >= 2 * $0.ys.count
            }.compactMap { strongest($0.xs, $0.ys) }.min { $0.contrast < $1.contrast }
        } else {
            found = strongest(0..<columns, 0..<rows)
        }
        guard var least = found else { return nil }
        for part in elsewhere {
            let box = CGRect(x: Double(x0 + part.xs.lowerBound) / s, y: Double(y0 + part.ys.lowerBound) / s, width: Double(part.xs.count) / s, height: Double(part.ys.count) / s)
            guard let on = dominant(in: box, excluding: excluding).flatMap({ UInt32($0.dropFirst(), radix: 16) }) else { continue }
            if Pixels.near(on, least.color) { return nil }
            let against = Pixels.contrast(least.color, on)
            if against < least.contrast, part.ys.contains(where: { y in part.xs.contains { Pixels.near(color(x0 + $0, y0 + y), least.color) } }) {
                least = (against, least.color, on)
            }
        }
        return (String(format: "#%06X", least.color), String(format: "#%06X", least.on), least.contrast)
    }

    /// The stretches of `line`, a line of text or a part of one, that stand
    /// on another ground than the one `drawn` has for them: those where, half
    /// as wide as the line is tall, more is ink than letters cover, and some
    /// at the line's top or foot is smooth. Dense characters cover as much
    /// ("閣" at 13 pt, 0.78, light on dark on a Mac), and heavy ones hold
    /// smooth ink, but none there: of 1204 such stretches of Chinese,
    /// Japanese and Korean at 11 to 34 pt none did, and each of 144 on a
    /// shape. A ground that runs from color to color is followed, and none.
    private func offGround(_ drawn: Contrasts, in line: CGRect) -> [(xs: Range<Int>, ys: Range<Int>)] {
        let (across, down) = box(line)
        let xs = across.clamped(to: drawn.x..<drawn.x + drawn.columns), ys = down.clamped(to: drawn.y..<drawn.y + drawn.rows)
        guard !xs.isEmpty, !ys.isEmpty else { return [] }
        func inked(_ x: Int, _ y: Int) -> Bool { drawn.contrast[(y - drawn.y) * drawn.columns + x - drawn.x] > Pixels.inked }
        let inks = xs.map { x in ys.count { inked(x, $0) } }
        let reach = max(1, ys.count / 4)
        return Pixels.spans(inks.indices, gap: 0) { i in
            let near = inks[max(0, i - reach)..<min(inks.count, i + reach + 1)]
            return Double(near.reduce(0, +)) > Pixels.inkedMost * Double(near.count * ys.count)
        }.filter { stretch in
            stretch.contains { i in [ys.lowerBound, ys.upperBound - 1].contains { inked(xs.lowerBound + i, $0) && isSmooth(xs.lowerBound + i, $0, in: (xs, ys)) } }
        }.map { ($0.lowerBound + xs.lowerBound - drawn.x..<$0.upperBound + xs.lowerBound - drawn.x, ys.lowerBound - drawn.y..<ys.upperBound - drawn.y) }
    }

    /// Of `rect`, where a text is told drawn, outside `excluding`: when no
    /// pixel of it is ink, the one of most contrast to the ground, the
    /// ground, and that contrast, as text drawn too faint to see (a grey
    /// of 1.02:1 on a selected row's fill) is read at what it shows and not
    /// as its ground, where the row was passed on its white words (a QA
    /// trial of 0.1.87, an iPad List). Nil where any pixel is ink, or none
    /// differs from the ground: nothing of the text shows; and where
    /// `excluding` hides most of the rect: what is left may be the ground
    /// under its letters alone, a blurred patch's fade read as the words.
    /// `lines` and `shape` as `ink`'s.
    func faint(in rect: CGRect, lines: [CGRect] = [], excluding: [CGRect], on shape: CGRect?) -> (text: String, on: String, contrast: Double)? {
        guard sample(rect, excluding: excluding, { _ in }) * 2 >= sample(rect, excluding: [], { _ in }),
              let drawn = contrasts(in: rect, lines: lines, excluding: excluding, on: shape),
              let most = drawn.contrast.indices.max(by: { drawn.contrast[$0] < drawn.contrast[$1] }),
              drawn.contrast[most] > 1, drawn.contrast[most] <= Pixels.inked else { return nil }
        let rgb = color(drawn.x + most % drawn.columns, drawn.y + most / drawn.columns)
        return (String(format: "#%06X", rgb), String(format: "#%06X", drawn.grounds[most]), drawn.contrast[most])
    }

    /// Whether the line drawn in `rect` holds an ellipsis: three dots alike,
    /// on one level, evenly apart and nothing over or under them, as iOS
    /// and macOS draw where they cut a text's end or its middle.
    func ellipsis(in rect: CGRect) -> Bool {
        guard let drawn = contrasts(in: rect, excluding: []) else { return false }
        return Pixels.ellipsis(drawn, rows: 0..<drawn.rows)
    }

    /// Whether a line drawn in `rect`, each a run of rows that hold a letter's ink,
    /// holds an ellipsis: the lines of several texts, or of a text and what
    /// is drawn beside it, one under another. Where `rect`'s top or bottom
    /// cuts the text (`cutAbove`, `cutBelow`), the line its edge runs
    /// through is not read: what shows of it is no line's. Of a text a line
    /// limit holds (`lastHeld`) drawn on several lines, its last line, which
    /// that limit ends in an ellipsis, is not read either; a run half as tall
    /// as the tallest or less (the dot of an "İ" over its line) is no line.
    func ellipsisOnALine(in rect: CGRect, cutAbove: Bool = false, cutBelow: Bool = false, lastHeld: Bool = false) -> Bool {
        guard let drawn = contrasts(in: rect, excluding: []) else { return false }
        var lines = Pixels.spans(0..<drawn.rows, gap: 0) { y in (0..<drawn.columns).contains { isLettered(drawn, $0, y) } }
        let tallest = lines.map(\.count).max() ?? 0
        if lastHeld, !cutBelow, lines.filter({ $0.count * 2 > tallest }).count > 1 { lines.removeLast() }
        return lines.filter { !(cutAbove && $0.lowerBound == 0) && !(cutBelow && $0.upperBound == drawn.rows) }
            .contains { line in stretched(drawn, rows: line).map { Pixels.ellipsis($0, rows: 0..<$0.rows) } ?? false }
    }

    /// The `rows` of `drawn`, a line of text, each stretch about twice as
    /// wide as the line is tall by its contrast with its own ground: of a
    /// whole line on a ground that runs from color to color, no color is as
    /// common as the ink, which was read as the ground (`TurnedRows`' cut
    /// line, on iPad). Its `grounds` are the first stretch's.
    private func stretched(_ drawn: Contrasts, rows: Range<Int>) -> Contrasts? {
        let count = max(1, drawn.columns / (2 * rows.count)), s = CGFloat(scale)
        let parts = (0..<count).compactMap { part in
            let (from, to) = (drawn.columns * part / count, drawn.columns * (part + 1) / count)
            // Inside its outer pixels, so that no rounding takes in the next.
            return contrasts(in: CGRect(x: (CGFloat(drawn.x + from) + 0.25) / s, y: (CGFloat(drawn.y + rows.lowerBound) + 0.25) / s,
                                        width: (CGFloat(to - from) - 0.5) / s, height: (CGFloat(rows.count) - 0.5) / s), excluding: [])
        }
        guard parts.count == count, let first = parts.first else { return nil }
        let contrast = (0..<first.rows).flatMap { y in parts.flatMap { $0.contrast[y * $0.columns..<(y + 1) * $0.columns] } }
        return (first.x, first.y, drawn.columns, first.rows, contrast, first.grounds)
    }

    /// Whether the pixel `x`, `y` of `drawn` is ink of a letter's edge: its
    /// color is `inked` against the pixel two before it too, as far as an
    /// edge is smoothed. A ground that runs from color to color is ink at its
    /// far end and joined two lines into one, in which letters are as small
    /// as dots (Kelir's lamplight, a QA trial of 0.1.219, iPad and Mac); it
    /// has no edge.
    private func isLettered(_ drawn: Contrasts, _ x: Int, _ y: Int) -> Bool {
        let at = y * drawn.columns + x
        guard x >= 2, max(drawn.contrast[at], drawn.contrast[at - 2]) > Pixels.inked else { return false }
        return Pixels.contrast(color(drawn.x + x, drawn.y + y), color(drawn.x + x - 2, drawn.y + y)) > Pixels.inked
    }

    /// Whether `rows` of `drawn` hold an ellipsis. The dots are read at
    /// `inked`, and at half the contrast of the rows' ink: on a saturated
    /// ground (a Mac's selected row) the smoothing between two dots passes
    /// `inked` and joins them. How far apart they are is read from their
    /// middles, each weighted by its ink up to halfway to the next glyph: a
    /// small text's dots are smoothed unevenly, their darkest columns 4 and
    /// 6 pixels apart where their middles are within one (macOS 27.2, a
    /// caption at 2x). The last dot may be cut by a clip (`clippedDot`).
    private static func ellipsis(_ drawn: Contrasts, rows: Range<Int>) -> Bool {
        func contrast(_ x: Int, _ y: Int) -> Double { drawn.contrast[y * drawn.columns + x] }
        let half = (rows.flatMap { y in (0..<drawn.columns).map { contrast($0, y) } }.max() ?? 1).squareRoot()
        return Set([Pixels.inked, max(Pixels.inked, half)]).contains { least in
            // Smoothing moves an edge by a pixel.
            func alike(_ a: Int, _ b: Int) -> Bool { abs(a - b) <= 1 }
            let glyphs = Pixels.spans(0..<drawn.columns, gap: 0) { x in rows.contains { contrast(x, $0) > least } }.map { xs in
                (xs: xs, ys: Pixels.spans(rows, gap: 0) { y in xs.contains { contrast($0, y) > least } })
            }
            func middle(_ i: Int) -> Double {
                let from = i == 0 ? 0 : (glyphs[i - 1].xs.upperBound + glyphs[i].xs.lowerBound) / 2
                let to = i == glyphs.count - 1 ? drawn.columns : (glyphs[i].xs.upperBound + glyphs[i + 1].xs.lowerBound + 1) / 2
                let weights = (from..<to).map { x in (x, rows.reduce(0) { $0 + contrast(x, $1) - 1 }) }
                let ink = weights.reduce(0) { $0 + $1.1 }
                return ink > 0 ? weights.reduce(0) { $0 + Double($1.0) * $1.1 } / ink : Double(glyphs[i].xs.lowerBound)
            }
            func isDot(_ glyph: (xs: Range<Int>, ys: [Range<Int>]), _ dot: Range<Int>) -> Bool {
                glyph.ys.count == 1 && alike(glyph.ys[0].lowerBound, dot.lowerBound) && alike(glyph.ys[0].upperBound, dot.upperBound)
                    && abs(glyph.xs.count - dot.count) <= 2
            }
            // The last dot cut where the text's drawing is clipped, short of
            // its frame (a row's content wider than its List, the clip by
            // the scroller): the line's last glyph, starting where the
            // dots' spacing puts it, within the dots' height, narrower, and
            // ending in a straight edge, its last column inked half the
            // dot's height or more, where a whole dot's edge is a sliver
            // (a timer's "3:00" at 96 pt drawn "3:.." and half a dot, a QA
            // trial of 0.1.155, macOS at large, beside the `wide` inspector).
            func clippedDot(_ i: Int, _ dot: Range<Int>) -> Bool {
                let cut = glyphs[i]
                guard i == glyphs.count - 1, cut.ys.count == 1, cut.ys[0].lowerBound + 1 >= dot.lowerBound, cut.ys[0].upperBound <= dot.upperBound + 1,
                      cut.xs.count < dot.count - 2, abs(cut.xs.lowerBound - 2 * glyphs[i - 1].xs.lowerBound + glyphs[i - 2].xs.lowerBound) <= 2 else { return false }
                return rows.filter { contrast(cut.xs.upperBound - 1, $0) > least }.count * 2 >= dot.count
            }
            return glyphs.indices.dropLast(2).contains { i in
                guard let dot = glyphs[i].ys.first, dot.count * 4 <= rows.count, isDot(glyphs[i], dot), isDot(glyphs[i + 1], dot) else { return false }
                return (isDot(glyphs[i + 2], dot) && abs(middle(i + 2) - 2 * middle(i + 1) + middle(i)) <= 1) || clippedDot(i + 2, dot)
            }
        }
    }

    /// Each pixel of a rect by its contrast with its own of `grounds`, row by
    /// row from the pixel `x`, `y`.
    private typealias Contrasts = (x: Int, y: Int, columns: Int, rows: Int, contrast: [Double], grounds: [UInt32])

    /// Each pixel of `rect` by its contrast with its ground, the color most
    /// of the rect shows, or, where it holds several of `lines`, most of the
    /// one it is on: over a sky that runs from color to color a band of it
    /// was read as the ink of three cream lines, 1.30:1 (Ibala, a QA trial of
    /// 0.1.213, iPhone Duo unfolded). A ground that runs on from there is
    /// followed (`followed`). Row by row from the pixel `x`, `y`; 1 in
    /// `excluding`, and `outside` the `shape` it is drawn on.
    /// Nil when none of the rect is in the frame.
    private func contrasts(in rect: CGRect, lines: [CGRect] = [], excluding: [CGRect], on shape: CGRect? = nil) -> Contrasts? {
        let s = Double(scale)
        let (xs, ys) = box(rect)
        let (x0, x1, y0, y1) = (xs.lowerBound, xs.upperBound, ys.lowerBound, ys.upperBound)
        guard x1 > x0, y1 > y0, case let bands = (lines.isEmpty ? [rect] : lines.map(rect.intersection)).compactMap({ band in
            dominant(in: band, excluding: excluding).flatMap { UInt32($0.dropFirst(), radix: 16) }.map { (foot: band.maxY * s, ground: $0) }
        }), let last = bands.last else { return nil }
        func ground(_ y: Int) -> UInt32 { (bands.first { Double(y) < $0.foot } ?? last).ground }
        let (columns, rows) = (x1 - x0, y1 - y0)
        var grounds = (y0..<y1).flatMap { [UInt32](repeating: ground($0), count: columns) }
        // Each color's contrast with a ground, worked out once.
        var known: [UInt64: Double] = [:]
        func contrasts() -> [Double] {
            grounds.indices.map { i in
                let (x, y) = (x0 + i % columns, y0 + i / columns)
                let at = CGPoint(x: (Double(x) + 0.5) / s, y: (Double(y) + 0.5) / s)
                if excluding.contains(where: { $0.contains(at) }) { return 1 }
                let rgb = color(x, y), pair = UInt64(grounds[i]) << 32 | UInt64(rgb)
                let found = known[pair] ?? Pixels.contrast(rgb, grounds[i])
                known[pair] = found
                return found
            }
        }
        var contrast = contrasts()
        if let run = followed(grounds, x: x0, y: y0, columns: columns, inked: contrast.indices.filter { contrast[$0] > Pixels.inked }) {
            grounds = run
            contrast = contrasts()
        }
        // Over a ground that runs, the words are ink and the ground between them and a corner is not.
        func fill(_ x: Int, _ y: Int) -> UInt32 { xs.contains(x) && ys.contains(y) ? grounds[(y - y0) * columns + x - x0] : ground(y) }
        for at in shape.map({ outside($0, of: fill) }) ?? [] where xs.contains(at % width) && ys.contains(at / width) {
            contrast[(at / width - y0) * columns + at % width - x0] = 1
        }
        return (x0, y0, columns, rows, contrast, grounds)
    }

    /// The most a channel of a ground that runs from color to color changes
    /// over 5 pixels: an edge of the faintest ink changes one by 14 or more.
    static let slope: Int32 = 6

    private static func channels(_ rgb: UInt32) -> SIMD3<Int32> { SIMD3(Int32(rgb >> 16 & 0xFF), Int32(rgb >> 8 & 0xFF), Int32(rgb & 0xFF)) }

    /// Whether no channel of `a` and `b` is more than `slope` apart.
    private static func near(_ a: UInt32, _ b: UInt32) -> Bool {
        let apart = channels(a) &- channels(b)
        return apart.max() <= slope && apart.min() >= -slope
    }

    /// Whether no channel changes more than `slope` over the 5 pixels each way
    /// round the pixel `x`, `y`, of those in `box`, as a ground's does not.
    private func isSmooth(_ x: Int, _ y: Int, in box: (xs: Range<Int>, ys: Range<Int>)) -> Bool {
        var (least, most) = (Pixels.channels(color(x, y)), Pixels.channels(color(x, y)))
        for row in (y - 2..<y + 3).clamped(to: box.ys) {
            for column in (x - 2..<x + 3).clamped(to: box.xs) {
                let level = Pixels.channels(color(column, row))
                least = pointwiseMin(least, level)
                most = pointwiseMax(most, level)
            }
            if (most &- least).max() > Pixels.slope { return false }
        }
        return true
    }

    /// The `grounds` of a rect `columns` wide from the pixel `x`, `y`, each
    /// followed where it runs smoothly to other colors, as a gradient does:
    /// from the pixels of a ground's own color over every one the color
    /// changes at no faster than `slope`, and, past the words between, to the
    /// next such one near the last's. The rest, the words, stand on the
    /// nearest. Nil where none of the `inked` is so smooth: the ground does
    /// not run. A row of cream words over a lamp's light, brown to a lighter
    /// brown, was read as the light, 1.28:1 (Kelir, a QA trial of 0.1.219,
    /// iPad, dark).
    private func followed(_ grounds: [UInt32], x: Int, y: Int, columns: Int, inked: [Int]) -> [UInt32]? {
        let rows = grounds.count / columns
        func own(_ i: Int) -> UInt32 { color(x + i % columns, y + i / columns) }
        func smooth(_ i: Int) -> Bool { isSmooth(x + i % columns, y + i / columns, in: (x..<x + columns, y..<y + rows)) }
        guard inked.contains(where: smooth) else { return nil }
        var found = grounds
        // The smooth pixels to go on from, before those passed over.
        var ground = grounds.indices.filter { Pixels.near(own($0), grounds[$0]) && smooth($0) }, passed: [Int] = [], next = 0
        var reached = [Bool](repeating: false, count: grounds.count), isGround = reached
        for i in ground { (found[i], reached[i], isGround[i]) = (own(i), true, true) }
        while true {
            let i: Int
            if let last = ground.popLast() { i = last } else if next < passed.count { (i, next) = (passed[next], next + 1) } else { return found }
            for beside in [i % columns > 0 ? i - 1 : i, i % columns < columns - 1 ? i + 1 : i, i - columns, i + columns]
                where found.indices.contains(beside) && !isGround[beside] {
                if Pixels.near(own(beside), found[i]) && smooth(beside) {
                    (found[beside], reached[beside], isGround[beside]) = (own(beside), true, true)
                    ground.append(beside)
                } else if !reached[beside] {
                    (found[beside], reached[beside]) = (found[i], true)
                    passed.append(beside)
                }
            }
        }
    }

    /// The columns and the rows of the pixels `rect` covers, any part of
    /// each, in the frame; empty where it lies outside.
    private func box(_ rect: CGRect) -> (xs: Range<Int>, ys: Range<Int>) {
        let s = Double(scale)
        let (x0, y0) = (max(0, Int(rect.minX * s)), max(0, Int(rect.minY * s)))
        return (x0..<max(x0, min(width, Int((rect.maxX * s).rounded(.up)))), y0..<max(y0, min(height, Int((rect.maxY * s).rounded(.up)))))
    }

    /// The pixels in the box of `shape`, filled with `fill` at each, that
    /// show what it stands on, each as its place in the frame: those that are ink on
    /// the fill and that ink joins to a corner of the box, none of more
    /// contrast than the box's border shows. Words inside the shape touch
    /// none, whatever their color; those on a blurred one, whose fade joins
    /// them to the corners, are told by their contrast.
    private func outside(_ shape: CGRect, of fill: (Int, Int) -> UInt32) -> Set<Int> {
        let (xs, ys) = box(shape)
        guard let right = xs.last, let foot = ys.last else { return [] }
        func contrast(_ x: Int, _ y: Int) -> Double { Pixels.contrast(color(x, y), fill(x, y)) }
        let border = xs.flatMap { [($0, ys.lowerBound), ($0, foot)] } + ys.flatMap { [(xs.lowerBound, $0), (right, $0)] }
        let most = border.map(contrast).max() ?? 1
        var found: Set<Int> = []
        var next = [(xs.lowerBound, ys.lowerBound), (right, ys.lowerBound), (xs.lowerBound, foot), (right, foot)]
        while let (x, y) = next.popLast() {
            guard xs.contains(x), ys.contains(y), !found.contains(y * width + x), case let ink = contrast(x, y), ink > Pixels.inked, ink <= most else { continue }
            found.insert(y * width + x)
            next += [(x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)]
        }
        return found
    }

    /// The runs of `all` that are `on`, two no more than `gap` apart one.
    private static func spans(_ all: Range<Int>, gap: Int, on: (Int) -> Bool) -> [Range<Int>] {
        var spans: [Range<Int>] = []
        for i in all where on(i) {
            if let last = spans.last, i - last.upperBound <= gap { spans[spans.count - 1] = last.lowerBound..<(i + 1) } else { spans.append(i..<(i + 1)) }
        }
        return spans
    }

    /// The contrast ratio of two colors, 1 to 21, either order.
    static func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        let (la, lb) = (luminance(a), luminance(b))
        return (max(la, lb) + 0.05) / (min(la, lb) + 0.05)
    }

    /// The relative luminance of `rgb`, as WCAG 2 defines it.
    private static func luminance(_ rgb: UInt32) -> Double {
        func linear(_ shift: UInt32) -> Double {
            let c = Double(rgb >> shift & 0xFF) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(16) + 0.7152 * linear(8) + 0.0722 * linear(0)
    }

    /// The color of the pixel at `x`, `y`.
    private func color(_ x: Int, _ y: Int) -> UInt32 {
        let i = (y * width + x) * 4
        return UInt32(bytes[i]) << 16 | UInt32(bytes[i + 1]) << 8 | UInt32(bytes[i + 2])
    }

    /// Calls `each` with the color of `rect` at every point outside
    /// `excluding`, its alpha in the top byte, and answers how many it took. A translucent pixel counts
    /// as drawn over black: the frame's opaque parts are what a reader sees.
    private func sample(_ rect: CGRect, excluding: [CGRect], _ each: (UInt32) -> Void) -> Int {
        sample(rect, excluding: excluding) { rgba, _ in each(rgba) }
    }

    /// `sample`, telling `each` the point, in points, each color is at.
    private func sample(_ rect: CGRect, excluding: [CGRect], _ each: (UInt32, CGPoint) -> Void) -> Int {
        let area = rect.intersection(CGRect(x: 0, y: 0, width: Double(width / scale), height: Double(height / scale)))
        guard !area.isNull else { return 0 }
        var total = 0
        var y = area.minY.rounded(.down) + 0.5
        while y < area.maxY {
            var x = area.minX.rounded(.down) + 0.5
            while x < area.maxX {
                let (px, py) = (Int(x * Double(scale)), Int(y * Double(scale)))
                if px < width, py < height, !excluding.contains(where: { $0.contains(CGPoint(x: x, y: y)) }) {
                    each(UInt32(bytes[(py * width + px) * 4 + 3]) << 24 | color(px, py), CGPoint(x: x, y: y))
                    total += 1
                }
                x += 1
            }
            y += 1
        }
        return total
    }
}
