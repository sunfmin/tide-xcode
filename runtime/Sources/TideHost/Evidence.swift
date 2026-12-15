import CoreGraphics
import CoreText
import Foundation
import ImageIO

/// One element of a capture, as `tide-xcode help design` names the
/// evidence's: read from the session's window, its accessibility elements
/// and the views the system draws (its bars, its sidebar), and from the
/// frame's pixels. Every element the window shows, a semantic ID or not.
public struct Element: Codable, Equatable {
    /// Its accessibility identifier, or else its role, numbered from the
    /// second of that role on (`button-2`): the same in every variant.
    public var id: String
    /// `text`, `image`, `button`, `link`, `toggle`, `text_field`, `slider`,
    /// `tab`, `menu`, `picker`, `back`, `container`, `toolbar`, `sidebar`.
    public var role: String
    public var label: String?
    /// What text shows, or a field holds.
    public var text: String?
    /// Its accessibility value, as VoiceOver reads it after the label (a
    /// row's "Done"); a field's is its `text`, a text's none.
    public var value: String?
    /// `[x, y, width, height]` in the window's points from its top left.
    public var frame: [Double]
    public var enabled: Bool
    /// A button drawn filled with a saturated color, as
    /// `.borderedProminent` and the default action are, or, on iOS, a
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
    /// the app.
    public var part: Bool
    /// A Mac's field that holds several lines (a `TextField` of a vertical
    /// axis, a `TextEditor`): as tall as its lines, not as its control. No
    /// other platform's says so.
    public var multiline: Bool
    /// Its words do not fit its width: a menu `Picker`'s value cut with an
    /// ellipsis, or a text broken inside a word. Read on iOS alone.
    public var truncated: Bool
    /// `[x, y, width, height]` where a click or touch acts on it, when that
    /// is more than its frame: the row of a Mac's List that a click selects,
    /// for the button alone in it, or what UIKit gives a bar's own button.
    public var hit: [Double]?
    /// A container's or sidebar's color, `#RRGGBB`: the one most of the
    /// area it alone shows is drawn in; none where that is the Liquid Glass
    /// of an iPad's sidebar, with nothing drawn on it.
    public var background: String?
}

/// What a canvas found of an element before the frame's pixels are read.
struct Found {
    /// Its accessibility identifier, when it has one.
    var id: String?
    var role: String
    var label: String?
    var text: String?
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
    /// Cut off or broken inside a word, as `Element.truncated`.
    var truncated = false
    /// A container that is a row of the section holding it, whose fill it
    /// shows.
    var row = false
    /// Where a click acts on it, as `Element.hit`.
    var hit: CGRect?
    /// A bar's button in its confirmation placement (`Evidence.confirms`).
    var confirmation = false
}

enum Evidence {
    /// The roles whose `background` is read.
    static let planes: Set<String> = ["container", "sidebar"]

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

    /// The elements of a frame: each found one shown in the window, named,
    /// its prominence and background read from `png`, drawn at `scale`.
    /// `sidebar` is the window at scale 1 with what a sidebar over glass
    /// draws itself and nothing else: where it is clear, the glass shows.
    static func elements(_ found: [Found], png: Data, scale: Int, window: CGSize, sidebar: Data? = nil) -> [Element] {
        let scene = CGRect(origin: .zero, size: window)
        let shown = found.filter { !$0.frame.intersection(scene).isEmpty && $0.frame.width > 0 && $0.frame.height > 0 }
        let pixels = Pixels(png, scale: scale)
        let onGlass = sidebar.flatMap { Pixels($0, scale: 1) }
        let columns = shown.filter { $0.role == "sidebar" }.map(\.frame)
        var counts: [String: Int] = [:]
        let bars = shown.filter { $0.role == "toolbar" }.map(\.frame)
        return shown.map { item in
            let id: String
            if let given = item.id {
                id = given
            } else {
                counts[item.role, default: 0] += 1
                let n = counts[item.role]!
                id = n == 1 ? item.role : "\(item.role)-\(n)"
            }
            var background: String?
            if planes.contains(item.role) {
                // A container's own area: what no container inside it and no
                // bar covers, each as much of it as the window shows (a
                // scroll view runs past it). A sidebar's is its column's,
                // the bars aside; a section's is its rows'.
                let own = item.frame.intersection(scene)
                let inside = item.role == "sidebar" ? [] : shown.filter { !$0.row }.map { ($0.role, $0.frame.intersection(scene)) }.filter { role, frame in
                    planes.contains(role) && frame != own && own.contains(frame)
                }.map(\.1)
                let glass = columns.contains { $0.contains(own) } && onGlass?.clear(in: own, excluding: inside + bars) == true
                if !glass { background = pixels?.dominant(in: own, excluding: inside + bars) }
            }
            var prominent = item.confirmation && !item.selected
            if !prominent, !item.selected, item.role == "button", let share = pixels?.saturatedShare(in: item.frame) {
                prominent = share >= Pixels.filledShare
            }
            func points(_ f: CGRect) -> [Double] { [f.minX, f.minY, f.width, f.height].map { (Double($0) * 2).rounded() / 2 } }
            return Element(
                id: id, role: item.role, label: item.label, text: item.text, value: item.value,
                frame: points(item.frame),
                enabled: item.enabled, prominent: prominent, heading: item.heading, selected: item.selected, part: item.part, multiline: item.multiline, truncated: item.truncated, hit: item.hit.map(points), background: background
            )
        }
    }

    /// Whether `text`, set in its `.font`s and wrapped in `size`, is broken
    /// inside a word ("La/st/do/ne"): it takes more than a line, and a piece
    /// of it no line may break inside is wider than the line. The pieces are
    /// Unicode's: a word, a Chinese character, a hyphenated word's halves. One
    /// line too narrow is cut or scaled, not broken, and is not judged.
    static func breaksAWord(_ text: NSAttributedString, in size: CGSize) -> Bool {
        var (ascent, descent): (CGFloat, CGFloat) = (0, 0)
        _ = CTLineGetTypographicBounds(CTLineCreateWithAttributedString(text), &ascent, &descent, nil)
        guard size.height > 1.5 * (ascent + descent) else { return false }
        let pieces = CFStringTokenizerCreate(nil, text.string as CFString, CFRange(location: 0, length: text.length), kCFStringTokenizerUnitLineBreak, nil)
        while !CFStringTokenizerAdvanceToNextToken(pieces).isEmpty {
            let range = CFStringTokenizerGetCurrentTokenRange(pieces)
            let piece = CTLineCreateWithAttributedString(text.attributedSubstring(from: NSRange(location: range.location, length: range.length)))
            let width = CTLineGetTypographicBounds(piece, nil, nil, nil) - CTLineGetTrailingWhitespaceWidth(piece)
            if width > size.width + 1 { return true }
        }
        return false
    }

    /// The text a found element carries: a text field's is its input's, a
    /// `text`'s its label, and no other role carries any.
    static func text(role: String, input: String?, label: String?) -> String? {
        role == "text_field" ? input : (role == "text" ? label : nil)
    }

    /// The id a found element carries: its identifier, or
    /// `navigation-title` for a heading's text a navigation bar draws
    /// without one: in the `bar`, or as its large title, whose label's
    /// `parent` is the class of the view holding it. UIKit puts that one in
    /// the list it scrolls with, outside the bar, in an app linked with the
    /// iOS 27 SDK. None for the system's `back`.
    static func id(_ given: String?, role: String, heading: Bool, bar: Bool, parent: String?) -> String? {
        if role == "back" { return nil }
        let title = bar || parent?.contains("NavigationBarLargeTitleView") == true
        return given ?? (title && heading && role == "text" ? "navigation-title" : nil)
    }

    /// What an iOS simulator's capture of a `platform` variant does not show
    /// as the device would, whichever Mac runs it.
    static func simulatorLacks(_ platform: String) -> [String] {
        ["no touch, haptics or device sensors"] + (platform == "iPad" ? [
            "the Liquid Glass of a split view's sidebar is drawn without the faint, blurred color the content beside it lends it on the screen"
        ] : [])
    }

    /// A split view's primary column as the `sidebar`, in the window's
    /// points: the part of `column` the window shows, when it is drawn
    /// narrower than the window; nil for a full-width or unshown column.
    static func sidebar(_ column: CGRect, in window: CGRect) -> CGRect? {
        let frame = column.intersection(window)
        return !frame.isNull && frame.width < window.width ? frame : nil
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
    /// `bucket`, the winning bucket answers its commonest exact color.
    func dominant(in rect: CGRect, excluding: [CGRect]) -> String? {
        var counts: [UInt32: Int] = [:]
        _ = sample(rect, excluding: excluding) { counts[$0 & 0xFFFFFF, default: 0] += 1 }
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

    /// Whether nothing is drawn in most of `rect` outside `excluding`.
    func clear(in rect: CGRect, excluding: [CGRect]) -> Bool {
        var clear = 0
        let total = sample(rect, excluding: excluding) { if $0 >> 24 == 0 { clear += 1 } }
        return clear * 2 > total
    }

    /// The share of `rect`'s pixels that are saturated; nil when none is in
    /// the frame.
    func saturatedShare(in rect: CGRect) -> Double? {
        var saturated = 0
        let total = sample(rect, excluding: []) { if Pixels.chroma($0) >= Pixels.saturated { saturated += 1 } }
        return total > 0 ? Double(saturated) / Double(total) : nil
    }

    /// Its largest channel less its smallest, 0 to 1: 0 for a grey.
    static func chroma(_ rgb: UInt32) -> Double {
        let channels = [Double(rgb >> 16 & 0xFF), Double(rgb >> 8 & 0xFF), Double(rgb & 0xFF)]
        return (channels.max()! - channels.min()!) / 255
    }

    /// Calls `each` with the color of `rect` at every point outside
    /// `excluding`, its alpha in the top byte, and answers how many it took. A translucent pixel counts
    /// as drawn over black: the frame's opaque parts are what a reader sees.
    private func sample(_ rect: CGRect, excluding: [CGRect], _ each: (UInt32) -> Void) -> Int {
        let area = rect.intersection(CGRect(x: 0, y: 0, width: Double(width / scale), height: Double(height / scale)))
        guard !area.isNull else { return 0 }
        var total = 0
        var y = area.minY.rounded(.down) + 0.5
        while y < area.maxY {
            var x = area.minX.rounded(.down) + 0.5
            while x < area.maxX {
                let (px, py) = (Int(x * Double(scale)), Int(y * Double(scale)))
                if px < width, py < height, !excluding.contains(where: { $0.contains(CGPoint(x: x, y: y)) }) {
                    let i = (py * width + px) * 4
                    each(UInt32(bytes[i + 3]) << 24 | UInt32(bytes[i]) << 16 | UInt32(bytes[i + 1]) << 8 | UInt32(bytes[i + 2]))
                    total += 1
                }
                x += 1
            }
            y += 1
        }
        return total
    }
}
