import AppKit
import CoreGraphics
import Foundation
import ImageIO
import SwiftUI
import UniformTypeIdentifiers
import TideScene
import XCTest

@testable import TideHost

extension Drawings {
    /// Of `words` each in view whole, its lines not read.
    init(pictures: [CGRect] = [], words: [CGRect], covered: [CGRect] = [], fills: [Fill] = [], shapes: [CGRect] = [], bezels: [Bezel] = []) {
        self.init(pictures: pictures, texts: words.map { Words(shown: $0, whole: $0) }, covered: covered, fills: fills, shapes: shapes, bezels: bezels)
    }
}

/// The evidence read from what a canvas found and a frame's pixels, on
/// frames drawn here: no host, no window.
final class EvidenceTests: XCTestCase {
    /// A PNG of `colors`, a square of `side` points each in a row, at scale
    /// 1; nil is clear.
    static func png(_ colors: [UInt32?], side: Int = 1) throws -> Data {
        let space = try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB))
        let context = try XCTUnwrap(CGContext(
            data: nil, width: colors.count * side, height: side, bitsPerComponent: 8, bytesPerRow: colors.count * side * 4,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        for (x, rgb) in colors.enumerated() {
            guard let rgb else { continue }
            context.setFillColor(red: CGFloat(rgb >> 16 & 0xFF) / 255, green: CGFloat(rgb >> 8 & 0xFF) / 255,
                                 blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
            context.fill(CGRect(x: x * side, y: 0, width: side, height: side))
        }
        let image = try XCTUnwrap(context.makeImage())
        let data = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }

    /// A spinner a fraction of a point out of its `progress` is its own, one
    /// beside it is not.
    func testAProgressHoldsTheIndicatorItsLayoutRoundsOutOfIt() {
        let frame = CGRect(x: 23, y: 470.5, width: 346.5, height: 106)
        XCTAssertTrue(Evidence.holds(frame, CGRect(x: 186, y: 470.33, width: 20, height: 20)))
        XCTAssertFalse(Evidence.holds(frame, CGRect(x: 186, y: 450, width: 20, height: 20)))
    }

    /// A `progress`'s message is its label without its indicator's own
    /// words, once and whatever their place; a label of one piece is whole.
    func testAProgressesMessageLeavesOutItsIndicatorsWords() {
        func label(_ pieces: String...) -> NSAttributedString {
            let label = NSMutableAttributedString()
            for (n, piece) in pieces.enumerated() {
                if n > 0 { label.append(NSAttributedString(string: ", ")) }
                label.append(NSAttributedString(string: piece, attributes: [.kern: 1]))
            }
            return label
        }
        func message(_ label: NSAttributedString, _ own: String?) -> String { Evidence.message(label, indicator: own).string }
        XCTAssertEqual(message(label("In progress", "Loading, slowly"), "In progress"), "Loading, slowly")
        XCTAssertEqual(message(label("Copying", "Progress", "4 of 10"), "Progress"), "Copying, 4 of 10")
        XCTAssertEqual(message(label("Progress", "Progress"), "Progress"), "Progress", "the app's own word stays")
        XCTAssertEqual(message(label("In progress"), "In progress"), "")
        XCTAssertEqual(message(label("Water", "30 %"), nil), "Water, 30 %", "a gauge")
        XCTAssertEqual(message(NSAttributedString(string: "Plain"), "In progress"), "Plain")
    }

    /// An element the window does not show, however large its frame, is
    /// left out of the evidence; one it shows is kept.
    func testAnElementOutsideTheWindowIsNoneOfTheEvidence() throws {
        let found = [
            Found(id: "shown", role: "button", frame: CGRect(x: 0, y: 0, width: 1, height: 1)),
            Found(id: "offscreen", role: "button", frame: CGRect(x: 10, y: 10, width: 5, height: 5)),
        ]
        let elements = Evidence.elements(found, png: try EvidenceTests.png([0xFFFFFF, 0xFFFFFF]), scale: 1,
                                         window: CGSize(width: 2, height: 1))
        XCTAssertEqual(elements.map(\.id), ["shown"])
    }

    /// What is scrolled out of its scroll views lies on another view's
    /// pixels: it is left out though the window holds its frame, and one they
    /// cut keeps its frame and tells the colors of the part they show alone:
    /// no text's, as its words are not whole, a container's its own.
    func testWhatItsScrollViewsDoNotShowIsNoneOfTheEvidence() throws {
        // White with a red run on the drawing above, the list from y 10 down
        // (the context draws from the foot up).
        let png = try EvidenceTests.png(width: 40, height: 20, red: CGRect(x: 10, y: 16, width: 8, height: 2))
        let port = CGRect(x: 0, y: 10, width: 40, height: 10)
        func read(_ role: String, y: Double, height: Double, port: CGRect = .infinite) -> Element? {
            let found = Found(id: "e", role: role, label: "Hi", text: "Hi", frame: CGRect(x: 5, y: y, width: 20, height: height), port: port)
            return Evidence.elements([found], png: png, scale: 1, window: CGSize(width: 40, height: 20)).first
        }
        for role in ["text", "button", "container"] {
            XCTAssertNotNil(read(role, y: 0, height: 8), role)
            XCTAssertNil(read(role, y: 0, height: 8, port: port), role)
            XCTAssertEqual(read(role, y: 0, height: 18, port: port)?.frame, [5, 0, 20, 18], role)
        }
        XCTAssertEqual(read("text", y: 0, height: 18)?.foreground, "#FF0000")
        XCTAssertNil(read("text", y: 0, height: 18, port: port)?.foreground)
        XCTAssertEqual(read("container", y: 0, height: 12, port: port)?.background, nil, "less than 3 points shown")
        XCTAssertEqual(read("container", y: 0, height: 18, port: port)?.background, "#FFFFFF")
    }

    /// What only shows a sidebar's or an inspector's glass has no background;
    /// what is filled on it has the color it is drawn in, and so has what
    /// lies off the column, or in one drawn with no glass.
    func testOnlyWhatIsFilledOnASidebarsGlassHasABackground() throws {
        func plane(_ id: String, _ role: String, _ x: CGFloat, _ width: CGFloat) -> Found {
            Found(id: id, role: role, frame: CGRect(x: x * 3, y: 0, width: width * 3, height: 3))
        }
        let found = [plane("stock", "container", 0, 3), plane("filled", "container", 3, 2), plane("pane", "container", 6, 2), plane("column", "sidebar", 0, 6)]
        let png = try EvidenceTests.png([0xE6EAEE, 0xE6EAEE, 0xE6EAEE, 0xCC3366, 0xCC3366, 0xE6EAEE, 0xFFFFFF, 0xFFFFFF], side: 3)
        // A label on the stock row's glass, the filled row's color, no pane.
        let drawn = try EvidenceTests.png([nil, 0x000000, nil, 0xCC3366, 0xCC3366, nil, nil, nil], side: 3)
        func backgrounds(_ drawn: Data?, of found: [Found]) -> [String?] {
            let glass = drawn.map { Glass(columns: [CGRect(x: 0, y: 0, width: 18, height: 3)], drawn: $0) }
            return Evidence.elements(found, png: png, scale: 1, window: CGSize(width: 24, height: 3), glass: glass).map(\.background)
        }
        // The column is clear in 3 of its 6 squares: not most of it, so it
        // is read where something is drawn on its glass, not on the glass.
        XCTAssertEqual(backgrounds(drawn, of: found), [nil, "#CC3366", "#FFFFFF", "#CC3366"])
        XCTAssertEqual(backgrounds(nil, of: found), ["#E6EAEE", "#CC3366", "#FFFFFF", "#E6EAEE"])
        XCTAssertEqual(backgrounds(try EvidenceTests.png([nil, nil, nil, 0xCC3366, 0xCC3366, nil, nil, nil], side: 3), of: found), [nil, "#CC3366", "#FFFFFF", nil])
        // An inspector's column is a `container`.
        var inspector = found
        inspector[3] = plane("column", "container", 0, 6)
        XCTAssertEqual(backgrounds(drawn, of: inspector), [nil, "#CC3366", "#FFFFFF", nil])
    }

    /// A shape drawn clear of both a container's sides, as an undo bar's box
    /// on a list's grey ground, is on its ground, none of it, however much
    /// of what the container shows it fills; one that reaches a side may be
    /// its ground.
    func testAShapeInsetInAContainerIsNoneOfItsGround() throws {
        let (ground, box): (UInt32, UInt32) = (0xF2F2F7, 0xFFFFFF)
        let png = try EvidenceTests.png([ground, box, box, box, box, box, box, box, box, ground], side: 3)
        let screen = Found(id: "screen", role: "container", frame: CGRect(x: 0, y: 0, width: 30, height: 3))
        func background(_ shapes: [CGRect]) -> String? {
            Evidence.elements([screen], png: png, scale: 1, window: CGSize(width: 30, height: 3), drawings: Drawings(shapes: shapes))[0].background
        }
        XCTAssertEqual(background([]), "#FFFFFF")
        XCTAssertEqual(background([CGRect(x: 3, y: 0, width: 24, height: 3)]), "#F2F2F7")
        XCTAssertEqual(background([CGRect(x: 0, y: 0, width: 27, height: 3)]), "#FFFFFF", "it reaches the leading side")
        XCTAssertEqual(background([CGRect(x: 3, y: 0, width: 27, height: 3)]), "#FFFFFF", "it reaches the trailing side")
    }

    /// A button style's bezel is none of its row's ground, though it reaches
    /// the row's sides: one that fills the row whole leaves it none, and
    /// what the row shows beside a narrower one is the row's. One no button
    /// draws, a fill the app composites, is the row's.
    func testABezelIsNoneOfItsRowsGroundThoughItReachesItsSides() throws {
        let png = try EvidenceTests.png(Array(repeating: 0xBDC0C3, count: 7) + Array(repeating: 0xCC3366, count: 3), side: 3)
        let row = Found(id: "row", role: "container", frame: CGRect(x: 0, y: 0, width: 30, height: 3))
        func background(_ bezel: CGRect, button: Bool = true) -> String? {
            Evidence.elements([row] + (button ? [Found(id: "lift", role: "button", frame: bezel)] : []), png: png, scale: 1, window: row.frame.size,
                              drawings: Drawings(bezels: [.init(frame: bezel, opaque: false)]))[0].background
        }
        XCTAssertNil(background(row.frame), "it fills the row")
        XCTAssertEqual(background(CGRect(x: 0, y: 0, width: 21, height: 3)), "#CC3366", "the row shows beside it")
        XCTAssertEqual(background(row.frame, button: false), "#BDC0C3", "the app's own fill")
    }

    /// A shape in the label of a button whose style draws an opaque bezel is
    /// no style's fill, whatever its color; the one the button stands on,
    /// larger than the bezel, is none of its label's.
    func testAShapeOnAButtonsOpaqueBezelIsNoFillOfItsStyle() throws {
        let png = try EvidenceTests.png([0x3C3C3C] + Array(repeating: 0xB3124A, count: 8) + [0x3C3C3C], side: 3)
        let bezel = CGRect(x: 0, y: 0, width: 30, height: 3)
        let button = Found(id: "dye", role: "button", frame: bezel)
        func prominent(_ shape: CGRect) -> Bool {
            Evidence.elements([button], png: png, scale: 1, window: bezel.size,
                              drawings: Drawings(shapes: [shape], bezels: [.init(frame: bezel, opaque: true)]))[0].prominent
        }
        XCTAssertFalse(prominent(CGRect(x: 3, y: 0, width: 24, height: 3)), "a swatch in its label")
        XCTAssertTrue(prominent(bezel.insetBy(dx: -3, dy: 0)), "the ground it stands on")
    }

    /// A row on a sidebar's glass that fills most of itself, a bubble with
    /// words in it, has its fill's color, though the glass beside the bubble
    /// is more of it than the fill the words leave, as in a trial's chat: the
    /// glass is the system's, never the app's.
    func testARowHalfFilledOnASidebarsGlassHasItsFillsColor() throws {
        let (fill, ink, glass): (UInt32, UInt32, UInt32) = (0xD8DBE0, 0x5C5C61, 0xE6EAEE)
        let row = Found(id: "row", role: "container", frame: CGRect(x: 0, y: 0, width: 27, height: 3))
        let column = Found(id: "column", role: "sidebar", frame: CGRect(x: 0, y: 0, width: 27, height: 3))
        let png = try EvidenceTests.png([fill, ink, fill, fill, ink, glass, glass, glass, glass], side: 3)
        let drawn = try EvidenceTests.png([fill, ink, fill, fill, ink, nil, nil, nil, nil], side: 3)
        let elements = Evidence.elements([row, column], png: png, scale: 1, window: CGSize(width: 27, height: 3),
                                         glass: Glass(columns: [column.frame], drawn: drawn))
        XCTAssertEqual(elements.map(\.background), ["#D8DBE0", "#D8DBE0"])
    }

    /// A large title UIKit draws is one line, whatever its height: گیا in
    /// Nastaliq, 81.5 pt tall at 34 pt with its line's room, is broken in no
    /// box narrower than it, but cut (25 pt, a QA trial of 0.1.233, iPhone,
    /// ur and pa-Aran). Wrapped inside the word it is broken still, and a
    /// Latin title is judged on its one line as on any.
    func testATitleOfOneLineIsBrokenInsideNoWordHoweverTall() {
        let room = NSMutableParagraphStyle()
        room.lineHeightMultiple = 1.2
        let bold: [NSAttributedString.Key: Any] = [.font: NSFont.boldSystemFont(ofSize: 34)]
        func misfit(_ word: String, _ language: String? = nil, oneLine: Bool, _ width: CGFloat, _ height: CGFloat) -> [Bool] {
            let own: [NSAttributedString.Key: Any] = language.map { [.languageIdentifier: $0, .paragraphStyle: room, .baselineOffset: 10] } ?? [:]
            let words = NSAttributedString(string: word, attributes: bold.merging(own) { $1 })
            let misfit = Evidence.misfit(role: "text", words, prompt: false, oneLine: oneLine, in: CGSize(width: width, height: height))
            return [misfit.broken, misfit.overflows]
        }
        for language in ["ur", "pa-PK"] {
            XCTAssertEqual(misfit("گیا", language, oneLine: true, 25, 81.5), [false, true], "\(language): cut")
            XCTAssertEqual(misfit("گیا", language, oneLine: true, 36.67, 81.5), [false, false], "\(language): whole")
            XCTAssertEqual(misfit("گیا", language, oneLine: false, 25, 122), [true, false], "\(language): wrapped")
        }
        for oneLine in [true, false] {
            XCTAssertEqual(misfit("Soup", oneLine: oneLine, 82.5, 46.5), [false, false], "whole")
            XCTAssertEqual(misfit("Soup", oneLine: oneLine, 40, 46.5), [false, true], "cut")
        }
        XCTAssertEqual(misfit("Soup", oneLine: false, 40, 87), [true, false], "wrapped")
    }

    /// A text is broken inside a word when it wraps and a word of it is wider
    /// than its line: the trial's "La/st/do/ne", 44.5 pt wide, four lines
    /// tall. One wrapped between its words, Chinese wrapped between its
    /// characters, and one line too narrow for its word are not; a word set
    /// larger than the rest counts at its own size.
    func testATextIsBrokenInsideAWordWhenItWrapsNarrowerThanItsWidestWord() {
        func broken(_ text: String, _ width: CGFloat, _ lines: CGFloat, large: String? = nil) -> Bool {
            let set = NSMutableAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: 40)])
            if let large { set.addAttribute(.font, value: NSFont.systemFont(ofSize: 80), range: (text as NSString).range(of: large)) }
            return Evidence.breaksAWord(set, in: CGSize(width: width, height: lines * 48))
        }
        XCTAssertTrue(broken("Last done", 44.5, 4))
        XCTAssertFalse(broken("Last done", 100, 2), "Last / done")
        XCTAssertFalse(broken("Last done", 44.5, 1), "one line, cut or scaled")
        XCTAssertFalse(broken("Replace the water filter under the kitchen sink", 330, 3))
        XCTAssertFalse(broken("每三个月更换一次", 45, 8), "a line may break between any two")
        XCTAssertTrue(broken("Last done", 100, 4, large: "done"))
        // A text's words and a progress's message are drawn as they are
        // said, and a field's prompt on one line; a control's label's
        // texts are drawn in its width, though it may hold more than it
        // draws on one line; a tab's or a picker's are not drawn as said.
        let words = NSAttributedString(string: "Last done", attributes: [.font: NSFont.systemFont(ofSize: 40)])
        func misfits(lines: CGFloat) -> [String] {
            ["text", "progress", "button", "link", "toggle", "tab", "picker", "text_field", "prompt"].flatMap { role in
                let prompt = role == "prompt"
                let misfit = Evidence.misfit(role: prompt ? "text_field" : role, words, prompt: prompt, in: CGSize(width: 44.5, height: lines * 48))
                return (misfit.broken ? ["\(role) broken"] : []) + (misfit.overflows ? ["\(role) overflows"] : [])
            }
        }
        XCTAssertEqual(misfits(lines: 4), ["text broken", "progress broken", "button broken", "link broken", "toggle broken"])
        XCTAssertEqual(misfits(lines: 1), ["text overflows", "prompt overflows"])
        // A cell's label joins its name and its cadence: each is judged in
        // the width, never the joined line.
        func cell(_ name: String) -> NSAttributedString {
            Evidence.joined([name, "Daily"].map { NSAttributedString(string: $0, attributes: [.font: NSFont.systemFont(ofSize: 15)]) })
        }
        let width = NSAttributedString(string: "Green chilli", attributes: [.font: NSFont.systemFont(ofSize: 15)]).size().width + 4
        XCTAssertFalse(Evidence.misfit(role: "button", cell("Green chilli"), prompt: false, in: CGSize(width: width, height: 90)).broken, "Green chilli / Daily")
        XCTAssertTrue(Evidence.misfit(role: "button", cell("Green chilli"), prompt: false, in: CGSize(width: 30, height: 200)).broken, "Gre / en")
        XCTAssertEqual(Evidence.pieces(of: cell("Green chilli")).map(\.string), ["Green chilli", "Daily"])
        // An icon-only control says a label it does not draw: the starter's
        // check and trash, a 44 pt symbol each, are whole.
        for said in ["Mark “Book the dentist for next week” as done", "Delete Item"] {
            let label = NSAttributedString(string: said, attributes: [.font: NSFont.systemFont(ofSize: 17)])
            XCTAssertFalse(Evidence.misfit(role: "toggle", label, prompt: false, in: CGSize(width: 44, height: 44)).broken, said)
        }
        // One whose label, wrapped, fills its height, or passes it by less
        // than a point, draws it: broken inside a word, it is cut.
        let word = NSAttributedString(string: "kilekasvuhoones", attributes: [.font: NSFont.systemFont(ofSize: 17)])
        let filled = Evidence.wrapped(word, in: 30)
        for height in [filled, filled - 0.5] {
            XCTAssertTrue(Evidence.misfit(role: "button", word, prompt: false, in: CGSize(width: 30, height: height)).broken, "\(height) of \(filled)")
        }
        let found = [Found(id: "last", role: "text", frame: CGRect(x: 0, y: 0, width: 1, height: 1), truncated: true)]
        let elements = Evidence.elements(found, png: Data(), scale: 1, window: CGSize(width: 1, height: 1))
        XCTAssertEqual(elements.map(\.truncated), [true], "the evidence says it")
    }

    /// A `Canvas` named for VoiceOver, `.accessibilityLabel` and no trait,
    /// which iOS reads as static text, is a picture: it draws none of the
    /// words it says, and is read as an image, with no text and no color
    /// of words (Bryggja's boat, "Sjúrður, drawn from above", read #000000
    /// on #1F4F78 at 2.44:1 off the drawing, a QA trial of 0.1.152, iPhone).
    /// A text drawn over a picture stays a text.
    func testALabelledCanvasIsAnImageNotText() throws {
        let frame = CGRect(x: 36, y: 126, width: 321, height: 110.5)
        let boat = Found(role: "text", label: "A boat", text: "A boat", frame: frame, font: TextFont(name: ".SFUI-Regular", points: 17))
        let title = CGRect(x: 36, y: 250, width: 120, height: 22)
        let caption = Found(role: "text", label: "Hull", text: "Hull", frame: CGRect(x: 40, y: 130, width: 40, height: 20))
        let elements = Evidence.elements([boat, caption], png: Data(), scale: 1, window: CGSize(width: 393, height: 852),
                                         drawings: Drawings(pictures: [frame], words: [title, caption.frame]))
        let drawing = try XCTUnwrap(elements.first)
        XCTAssertEqual(drawing.role, "image", "\(drawing)")
        XCTAssertEqual(drawing.label, "A boat")
        XCTAssertNil(drawing.text)
        XCTAssertNil(drawing.foreground)
        XCTAssertNil(drawing.points)
        XCTAssertEqual(elements.last?.role, "text", "words drawn over it")
        XCTAssertEqual(elements.last?.text, "Hull")
        // A text that draws its words beside a picture of its own, a
        // `Label`'s symbol, stays a text.
        let label = Found(role: "text", label: "Moored", text: "Moored", frame: CGRect(x: 16, y: 300, width: 100, height: 22))
        let symbol = CGRect(x: 16, y: 300, width: 22, height: 22), words = CGRect(x: 44, y: 300, width: 72, height: 22)
        XCTAssertEqual(Evidence.elements([label], png: Data(), scale: 1, window: CGSize(width: 393, height: 852),
                                         drawings: Drawings(pictures: [symbol], words: [words])).map(\.role), ["text"])
    }

    /// A label is broken inside a word where it is drawn, whatever its
    /// frame: the starter's bar Edit, 44 pt wide, says "Editar", 44.2 pt on
    /// one line, which its frame holds within a point; the bar's capsule
    /// drew it in the width "Edit" took, "Edita" over "r" (Faros, a
    /// 2026-12-19 QA trial, iPhone at large, gl). Words drawn on several
    /// lines narrower than their widest word are broken; drawn whole, on
    /// one line, or wrapped between their words, they are not.
    func testALabelDrawnNarrowerThanItsWidestWordIsBrokenInsideAWord() {
        let frame = CGRect(x: 265, y: 62, width: 44, height: 44)
        func truncated(said: String, drawn: CGSize) -> Bool {
            let words = NSAttributedString(string: said, attributes: [.font: NSFont.systemFont(ofSize: 17)])
            let misfit = Evidence.misfit(role: "button", words, prompt: false, in: frame.size)
            let found = [Found(id: "detail.edit", role: "button", label: said, frame: frame, broken: misfit.broken, drawnTexts: misfit.drawnTexts, font: TextFont(name: ".SFUI-Regular", points: 17))]
            let at = CGRect(x: frame.midX - drawn.width / 2, y: frame.midY - drawn.height / 2, width: drawn.width, height: drawn.height)
            return Evidence.elements(found, png: Data(), scale: 1, window: CGSize(width: 393, height: 852), drawings: Drawings(words: [at]))[0].broken == true
        }
        XCTAssertFalse(Evidence.misfit(role: "button", NSAttributedString(string: "Editar", attributes: [.font: NSFont.systemFont(ofSize: 17)]), prompt: false, in: frame.size).broken, "its frame holds it")
        XCTAssertTrue(truncated(said: "Editar", drawn: CGSize(width: 38, height: 41)), "Edita / r")
        XCTAssertFalse(truncated(said: "Editar", drawn: CGSize(width: 44.5, height: 20.5)), "whole, its label fixed in size")
        XCTAssertFalse(truncated(said: "Edit", drawn: CGSize(width: 29.5, height: 20.5)))
        XCTAssertFalse(truncated(said: "Add it", drawn: CGSize(width: 30, height: 41)), "Add / it")
        // A symbol drawn in words' layer over a title (a
        // `ContentUnavailableView`'s, "No Items Yet" at 22 pt under a 48 pt
        // tray) is no box of the title's words.
        let title = NSAttributedString(string: "No Items Yet", attributes: [.font: NSFont.systemFont(ofSize: 22)])
        let titleBox = CGRect(x: 0, y: 60, width: title.size().width.rounded(.up), height: 27)
        XCTAssertFalse(Evidence.drawnBroken([title], in: Drawings(words: [CGRect(x: 40, y: 0, width: 50, height: 48), titleBox]).texts))
        XCTAssertTrue(Evidence.drawnBroken([title], in: Drawings(words: [CGRect(x: 0, y: 0, width: 40, height: Evidence.wrapped(title, in: 41))]).texts), "No / Ite / ms / Yet")
    }

    /// A `Label`'s title iOS wraps back under its icon is wrapped, not
    /// broken: its frame narrower than its widest word, its second line
    /// drawn from left of that frame, its words each whole ("Hīkinga" over
    /// "Whakamutunga", 68 pt left of its 203.5 pt frame, a QA trial of
    /// 0.1.175, iPad at accessibility3, mi). Drawn so with a line starting
    /// inside a word, it still is broken.
    func testALabelsTitleWrappedUnderItsIconIsNotBroken() {
        let said = "Hīkinga Whakamutunga"
        let words = NSAttributedString(string: said, attributes: [.font: NSFont.systemFont(ofSize: 40)])
        let widest = Evidence.widestWord(words), one = Evidence.lineHeight(40)
        let frame = CGRect(x: 696.5, y: 724, width: widest - 60, height: 2 * one)
        func broken(_ lines: [String], width: CGFloat) -> Bool {
            let misfit = Evidence.misfit(role: "text", words, prompt: false, in: frame.size)
            XCTAssertTrue(misfit.broken, "its frame is narrower than Whakamutunga")
            let found = [Found(role: "text", label: said, text: said, frame: frame, broken: misfit.broken, wraps: misfit.wraps, drawnTexts: misfit.drawnTexts, font: TextFont(name: ".SFUI-Regular", points: 40))]
            let box = CGRect(x: frame.maxX - width, y: frame.minY, width: width, height: frame.height)
            let drawings = Drawings(texts: [Drawings.Words(shown: box, whole: box, lines: lines)])
            return Evidence.elements(found, png: Data(), scale: 1, window: CGSize(width: 1032, height: 1376), drawings: drawings)[0].broken == true
        }
        XCTAssertFalse(broken(["Hīkinga", "Whakamutunga"], width: widest + 8), "wrapped under its icon")
        XCTAssertTrue(broken(["Hīkinga Whaka", "mutunga"], width: widest - 20), "Whaka / mutunga")
    }

    /// A label drawn broken inside a word on lines of a text style, which
    /// SwiftUI sets further apart than its font's height, is broken: a
    /// boat's "Fuglur" in footnote semibold, its box 27.3 pt wide and two
    /// lines of footnote's 18 pt leading tall, 33.7 pt, where CoreText sets
    /// them in 31 (a 2026-12-20 QA trial, iPhone at large). Three such
    /// lines are too.
    func testALabelBrokenOnATextStylesSpacedLinesIsBroken() {
        let name = NSAttributedString(string: "Fuglur", attributes: [.font: NSFont.systemFont(ofSize: 13, weight: .semibold)])
        let one = Evidence.lineHeight(13), gap = 18 - one
        func drawn(_ width: CGFloat) -> (lines: CGFloat, box: CGRect) {
            let set = Evidence.wrapped(name, in: width + 1), lines = (set / one).rounded()
            return (lines, CGRect(x: 75, y: 197, width: width, height: set + (lines - 1) * gap))
        }
        let (two, three) = (drawn(27.33), drawn(14))
        XCTAssertEqual([two.lines, three.lines].map { $0 >= 3 }, [false, true], "\(two), \(three)")
        XCTAssertTrue(Evidence.drawnBroken([name], in: Drawings(words: [two.box]).texts), "Fugl / ur")
        XCTAssertTrue(Evidence.drawnBroken([name], in: Drawings(words: [three.box]).texts), "Fu / gl / ur")
    }

    /// A name is broken where a line in view ends inside a word, whatever
    /// the system hyphenates and wherever the window's foot cuts it: the
    /// boxes and the lines iOS 27.2 draws a grid cell's texts in at large,
    /// "Us-/tad" in 29.5 pt, "Du-/pat-/tas" in 36, a letter a line in 5 (a
    /// 2026-12-20 QA trial). One wrapped between its words is not, nor one
    /// whose broken word is past the foot, nor by the grey line under it.
    func testANameIsBrokenOnlyInTheLinesInView() {
        func text(_ said: String, _ points: CGFloat = 17) -> NSAttributedString { NSAttributedString(string: said, attributes: [.font: NSFont.systemFont(ofSize: points)]) }
        let grey = text("Dip 1 of 3", 15), time = text("14:45")
        func broken(_ name: String, _ lines: [String], _ size: CGSize, shown: CGFloat, from top: CGFloat = 0) -> Bool {
            let whole = CGRect(x: 152, y: 1276, width: size.width, height: size.height)
            let box = Drawings.Words(shown: CGRect(x: 152, y: 1276 + top, width: size.width, height: shown), whole: whole, lines: lines)
            return Evidence.drawnBroken([text(name), grey, time], in: [box] + Drawings(words: [CGRect(x: 270, y: 1371, width: 46, height: 5)]).texts)
        }
        let turban = "Ustad Bachal’s turban", hyphenated = ["Us--", "tad", "Bac", "hal’", "s", "tur--", "ban"]
        for shown in [152.5, 100, 40, 22] { XCTAssertTrue(broken(turban, hyphenated, CGSize(width: 29.5, height: 152.5), shown: shown), "\(shown) pt of it") }
        XCTAssertFalse(broken(turban, hyphenated, CGSize(width: 29.5, height: 152.5), shown: 10), "half a line")
        XCTAssertFalse(broken(turban, hyphenated, CGSize(width: 29.5, height: 152.5), shown: 22, from: 130.5), "its last line alone")
        let dupattas = "Dupattas for the Hala shop", lines = ["Du--", "pat--", "tas", "for", "the", "Hala", "sho", "p"]
        for shown in [174.5, 100] { XCTAssertTrue(broken(dupattas, lines, CGSize(width: 36, height: 174.5), shown: shown)) }
        let border = "Almond border, bedspread"
        for shown in [482.5, 100] { XCTAssertTrue(broken(border, border.filter { $0 != " " }.map(String.init), CGSize(width: 5, height: 482.5), shown: shown)) }
        for shown in [64.5, 30] { XCTAssertFalse(broken(turban, ["Ustad", "Bachal’s", "turban"], CGSize(width: 68, height: 64.5), shown: shown)) }
        let past = ["for", "the", "Us--", "tad"]
        XCTAssertTrue(broken("for the Ustad", past, CGSize(width: 29.5, height: 86.5), shown: 86.5))
        XCTAssertFalse(broken("for the Ustad", past, CGSize(width: 29.5, height: 86.5), shown: 50), "broken past the foot alone")
        // Lines that do not read back as the words, as Arabic's do not, are
        // judged by the box's whole height, in the lines CoreText sets.
        let name = "نۇرمۇھەممەدنىڭ دۇتارى", narrow = Evidence.widestWord(text(name)).rounded(.down) - 10, height = Evidence.wrapped(text(name), in: narrow + 1)
        for shown in [height, 30] { XCTAssertTrue(broken(name, ["ٮ&ﯘرﻣﯘﮬە", "ﯔ"], CGSize(width: narrow, height: height), shown: shown)) }
        XCTAssertFalse(broken(name, [], CGSize(width: narrow, height: height), shown: 8))
    }

    /// A name whose last word is joined to a chevron (U+2060, U+00A0, an
    /// image) is measured as it is drawn, not with the image's name iOS says
    /// there, "Parwan Forward": a kite fight's name drawn whole on seven
    /// lines, and one in Dari on two, whose letters do not read back, are
    /// not broken (a 2026-12-24 QA trial of 0.1.220, iPhone Duo's outer
    /// display and iPhone, at large); a word itself too wide is. The boxes
    /// and lines are those iOS 27.2 draws, the Dari one a point taller, as
    /// macOS sets its lines.
    func testANameJoinedToASymbolIsBrokenOnlyWhereAWordOfItIs() {
        func broken(_ name: String, frame: CGSize, drawn box: CGSize, _ lines: [String]) -> Bool {
            let rest = ["Jan 8", "cut at 240 m"], font: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 11, weight: .semibold)]
            let said = Evidence.joined(([name + "\u{2060}\u{A0}Forward"] + rest).map { NSAttributedString(string: $0, attributes: font) })
            let label = ([name + "\u{2060}\u{A0}\u{FFFC}"] + rest).joined(separator: ", ")
            let misfit = Evidence.misfit(role: "button", Evidence.symbolsAsDrawn(said, label: label), prompt: false, in: frame)
            let found = [Found(id: "long-name", role: "button", label: label, frame: CGRect(origin: CGPoint(x: 10, y: 196), size: frame), broken: misfit.broken, needs: misfit.needs, drawnTexts: misfit.drawnTexts, font: TextFont(name: ".SFUI-Semibold", points: 11))]
            let at = CGRect(origin: CGPoint(x: 12, y: 240), size: box), under = CGRect(x: 60, y: at.maxY, width: 33.5, height: 15.5)
            let texts = [Drawings.Words(shown: at, whole: at, lines: lines)] + Drawings(words: [under, under.offsetBy(dx: -30, dy: 15.5)]).texts
            return Evidence.elements(found, png: Data(), scale: 1, window: CGSize(width: 466, height: 678), drawings: Drawings(texts: texts))[0].broken == true
        }
        let outer = CGSize(width: 114.5, height: 207.5)
        XCTAssertFalse(broken("Haji Abdul Rahman’s youngest son and his two cousins from Kart-e Parwan", frame: outer, drawn: CGSize(width: 85, height: 123.5),
                              ["Haji Abdul", "Rahman’s", "youngest son", "and his two", "cousins from", "Kart-e", "Parwan \u{FFFC}"]))
        XCTAssertFalse(broken("حبیب · ۲۷ قوس", frame: CGSize(width: 114.5, height: 96.5), drawn: CGSize(width: 64.5, height: 40.5), ["ﺣٮ$ٮ\"ﺐ ·", "۲۷ ڡ(ﻮس"]))
        XCTAssertTrue(broken("Haji Parwanzada", frame: outer, drawn: CGSize(width: 45.5, height: 69.5), ["Haji", "Par--", "wan--", "zada \u{FFFC}"]))
    }

    /// Each image a label's texts hold is one U+FFFC, whatever it is named,
    /// in the font it was said in; a label the attributed one does not
    /// follow, or that holds none, leaves it as said.
    func testAnImageInALabelIsItsSymbolNotItsName() {
        func drawn(_ said: String, _ label: String) -> String { Evidence.symbolsAsDrawn(NSAttributedString(string: said), label: label).string }
        XCTAssertEqual(drawn("Go Back, then (Forward)", "Go \u{FFFC}, then (\u{FFFC})"), "Go \u{FFFC}, then (\u{FFFC})")
        XCTAssertEqual(drawn("Forward", "Backward \u{FFFC}"), "Forward")
        XCTAssertEqual(drawn("Move Forward", "Move Forward"), "Move Forward")
        // A line cut of the symbol's width alone is still short of its need.
        let font: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 17)], frame = CGSize(width: 100, height: 40)
        let needs = ["Nasir", "Nasir\u{FFFC}"].compactMap { Evidence.misfit(role: "button", NSAttributedString(string: $0, attributes: font), prompt: false, in: frame).needs }
        XCTAssertEqual(needs[1] - needs[0], Evidence.lineHeight(17), accuracy: 0.5)
    }

    /// The lines of a drawing, matched to the words said: a blank or a mark
    /// that draws nothing is passed over, and a hyphen the words lack is
    /// the system's; other words, or not all of them, match none.
    func testTheLinesDrawnAreFoundInTheWordsSaid() {
        XCTAssertEqual(Evidence.starts(of: ["Ring-", "necked", "Über--", "raschung"], in: "Ring-necked Über\u{AD}raschung"), [5, 12, 17])
        XCTAssertEqual(Evidence.starts(of: ["ผ้า", "คลุ ม"], in: "ผ้าคลุม"), [3])
        XCTAssertEqual(Evidence.starts(of: ["Edit"], in: "Edit"), [])
        XCTAssertNil(Evidence.starts(of: ["Take Off", "the S…"], in: "Take Off the Stove"))
        XCTAssertNil(Evidence.starts(of: ["Take Off"], in: "Take Off the Stove"))
        XCTAssertNil(Evidence.starts(of: ["Dip 1", "of 3"], in: "14:45"))
        XCTAssertNil(Evidence.starts(of: [], in: ""))
    }

    /// A label drawn whole on two lines, wrapped between its words, is not
    /// broken though it says its words in a larger font than it draws: the
    /// egg's turn button in Pisanki, a `VStack` of a symbol over its title
    /// drawn in `.subheadline` semibold, 36 pt at accessibility3, said by
    /// an `.accessibilityLabel` `Text` of the body's font, 40 pt regular,
    /// "Перавярнуць" over "пісанку" (a 2026-12-19 QA trial, iPhone, be).
    /// Its box, two lines of 36 pt, is narrower than "Перавярнуць" set in
    /// 40 pt, and shorter than the words set in 40 pt in its width.
    func testALabelDrawnWholeInASmallerFontThanItSaysIsNotBroken() {
        let said = "Перавярнуць пісанку", frame = CGRect(x: 16, y: 300.5, width: 361, height: 427.5)
        let drawnTitle = NSAttributedString(string: said, attributes: [.font: NSFont.systemFont(ofSize: 36, weight: .semibold)])
        let widestLine = Evidence.widestWord(drawnTitle).rounded(.up)
        let titleBox = CGRect(x: 79, y: 632, width: widestLine, height: Evidence.wrapped(drawnTitle, in: widestLine))
        let symbol = CGRect(x: 79, y: 583, width: 44, height: 40)
        let words = NSAttributedString(string: said, attributes: [.font: NSFont.systemFont(ofSize: 40)])
        XCTAssertGreaterThan(Evidence.widestWord(words), titleBox.width + 1, "set as said, its widest word is wider than its box")
        let misfit = Evidence.misfit(role: "button", words, prompt: false, in: frame.size)
        let found = [Found(id: "detail.turn", role: "button", label: said, frame: frame, broken: misfit.broken, drawnTexts: misfit.drawnTexts, font: TextFont(name: ".SFUI-Regular", points: 40))]
        let element = Evidence.elements(found, png: Data(), scale: 1, window: CGSize(width: 393, height: 852), drawings: Drawings(words: [symbol, titleBox]))[0]
        XCTAssertNil(element.broken, "Перавярнуць / пісанку")
        // Drawn in the font it says, in that narrower box, it is broken.
        XCTAssertTrue(Evidence.drawnBroken([words], in: Drawings(words: [CGRect(x: 79, y: 632, width: widestLine, height: Evidence.wrapped(words, in: widestLine + 1))]).texts))
    }

    /// A row's words are judged only where no element that does not scroll
    /// with it stands over it, on its ground: the starter's Undo bar, a
    /// text and a button on a box, on a ground the screen's
    /// `safeAreaInset` draws from above the box to the window's foot, over
    /// the list (dutar's `delete-item`, a 2026-12-20 QA trial, iPhone at
    /// accessibility3: `item-16`, "Mukaddes's dutar" said at 40 pt, read
    /// broken in the bar's "Instrument Deleted" box, 192 pt wide). With no
    /// such element over it, words in its frame are its own, and are.
    func testARowsWordsUnderABarThatDoesNotScrollWithItAreNotJudged() throws {
        let scroll = NSObject()
        let name = NSAttributedString(string: "Mukaddes's dutar", attributes: [.font: NSFont.systemFont(ofSize: 40)])
        let restrung = NSAttributedString(string: "Restrung 146 days ago", attributes: [.font: NSFont.systemFont(ofSize: 36)])
        let deleted = CGRect(x: 36, y: 672, width: 192.5, height: Evidence.wrapped(name, in: 193.5))
        let row = Found(id: "item-16", role: "button", label: "Mukaddes's dutar, Restrung 146 days ago", frame: CGRect(x: 16, y: 562.5, width: 361, height: 266),
                        drawnTexts: [name, restrung], font: TextFont(name: ".SFUI-Regular", points: 36), scrolls: [ObjectIdentifier(scroll)])
        let bar = [
            Found(id: "items.deleted", role: "text", text: "Instrument Deleted", frame: deleted),
            Found(id: "items.undo", role: "button", label: "Undo", frame: CGRect(x: 36, y: 776, width: 94, height: 48)),
        ]
        let drawings = Drawings(words: [CGRect(x: 36, y: 629.5, width: 218.5, height: 96), CGRect(x: 36, y: 727.5, width: 216, height: 86), deleted, bar[1].frame],
                                shapes: [CGRect(x: 0, y: 656, width: 393, height: 196), CGRect(x: 16, y: 664, width: 361, height: 168)])
        func broken(_ found: [Found]) -> Bool? {
            Evidence.elements(found, png: Data(), scale: 1, window: CGSize(width: 393, height: 852), drawings: drawings).first { $0.id == "item-16" }?.broken
        }
        XCTAssertNil(broken([row] + bar), "under the Undo bar")
        XCTAssertEqual(broken([row]), true, "no element over it")
        // Its line the bar's ground covers is not read for an ellipsis
        // (dutar's `item-23`, iPhone Duo outer at large, ug); one clear of it is.
        let font = NSFont.systemFont(ofSize: 40), frame = CGRect(x: 10, y: 10, width: 314.5, height: 78), label = "Take Off the Stove"
        let misfit = Evidence.misfit(role: "button", NSAttributedString(string: label, attributes: [.font: font]), prompt: false, in: frame.size)
        let text = NSAttributedString(string: "Take Off the S…", attributes: [.font: font])
        let at = CGRect(x: 30, y: 25, width: text.size().width, height: text.size().height)
        let png = try EvidenceTests.png(drawing: [(text, at)], on: nil)
        func truncated(groundAt y: CGFloat) throws -> Bool {
            let item = Found(id: "item-23", role: "button", label: label, frame: frame, needs: misfit.needs, scrolls: [ObjectIdentifier(scroll)])
            let undo = Found(id: "items.undo", role: "button", label: "Undo", frame: CGRect(x: 250, y: y + 10, width: 60, height: 30))
            let ground = Drawings(words: [at], shapes: [CGRect(x: 0, y: y, width: 500, height: 200 - y)])
            return try XCTUnwrap(Evidence.elements([item, undo], png: png, scale: 2, window: CGSize(width: 500, height: 200), drawings: ground).first).truncated
        }
        XCTAssertFalse(try truncated(groundAt: 40), "its line under the bar's ground")
        XCTAssertTrue(try truncated(groundAt: 120), "its line clear of it")
    }

    /// A Mac sheet hides what it is drawn over: the window's text half of
    /// it or more under the sheet is `hidden`, kept for VoiceOver and judged
    /// by no rule, as habit-streaks' New Habit sheet hid the detail's "No
    /// Habit Selected", which type_scale then took for the screen's largest
    /// text; what shows beside the sheet, or the window itself, is not.
    func testWhatASheetIsDrawnOverIsHidden() {
        let sheet = CGRect(x: 500, y: 52, width: 440, height: 540)
        let found = [
            Found(id: "window", role: "container", frame: CGRect(x: 0, y: 0, width: 1440, height: 900)),
            Found(id: "habit-walk", role: "text", text: "Morning walk", frame: CGRect(x: 64, y: 75, width: 81, height: 16)),
            Found(id: "empty", role: "text", text: "No Habit Selected", frame: CGRect(x: 804, y: 423, width: 132, height: 84.5)),
            Found(id: "hint", role: "text", text: "Select a habit to see its streak.", frame: CGRect(x: 764.5, y: 513.5, width: 211, height: 19)),
            Found(id: "edge", role: "text", text: "Mostly beside", frame: CGRect(x: 900, y: 100, width: 100, height: 16)),
        ]
        XCTAssertEqual(Evidence.hiding(found, under: [sheet]).filter(\.hidden).compactMap(\.id), ["empty", "hint"], "the hint shows only its end")
        XCTAssertEqual(Evidence.hiding(found, under: []).filter(\.hidden).count, 0, "no sheet")
        let elements = Evidence.elements(Evidence.hiding(found, under: [sheet]), png: Data(), scale: 1, window: CGSize(width: 1440, height: 900), drawings: Drawings())
        XCTAssertEqual(elements.map(\.hidden), [nil, nil, true, true, nil], "the evidence says it, of those alone")
    }

    /// A control's label broken inside a word is one it draws: where the
    /// canvas tells where words are drawn, a control that draws none of its
    /// own (a colour swatch saying "Amber", wrapped "Amb / er" in its 45 pt)
    /// is whole, as a habit-streaks capture of 0.1.92 had it truncated; one
    /// that draws its words is still cut.
    func testAControlThatDrawsNoWordsIsNeverBrokenInsideAWord() {
        let swatch = CGRect(x: 82, y: 483, width: 45.5, height: 44)
        let found = [Found(id: "form.color.amber", role: "button", label: "Amber", frame: swatch, broken: true)]
        func truncated(_ words: [CGRect]) -> Bool {
            Evidence.elements(found, png: Data(), scale: 1, window: CGSize(width: 402, height: 874), drawings: Drawings(words: words))[0].broken == true
        }
        XCTAssertFalse(truncated([CGRect(x: 20, y: 440, width: 60, height: 20)]), "the section's header is drawn, the swatch's name is not")
        XCTAssertTrue(truncated([CGRect(x: 86, y: 488, width: 38, height: 34)]), "its own words, broken")
        XCTAssertTrue(truncated([]), "no canvas told where words are drawn: as the host found it")
    }

    /// A button's label broken inside a word is one it draws: a seat that
    /// draws two initials and says "C8, Цэрэнгийн Мөнхжаргал" (Suudal, a
    /// 2026-12-19 QA trial, 156 warnings, every one `mn`) draws one line of
    /// words, which no word broken takes, and is whole. One that draws
    /// "Цэрэнгийн" in 60 pt, wrapped in lines, is still broken.
    func testAButtonDrawingOtherWordsThanItSaysIsNotBrokenInsideAWord() {
        func truncated(said: String, points: Double, in frame: CGRect, drawing drawn: String, drawnPoints: Double) -> Bool {
            let font = NSFont.systemFont(ofSize: points)
            let misfit = Evidence.misfit(role: "button", NSAttributedString(string: said, attributes: [.font: font]), prompt: false, in: frame.size)
            let text = NSAttributedString(string: drawn, attributes: [.font: NSFont.boldSystemFont(ofSize: drawnPoints)])
            let size = text.boundingRect(with: CGSize(width: frame.width, height: .greatestFiniteMagnitude), options: .usesLineFragmentOrigin).size
            let at = CGRect(x: frame.midX - size.width / 2, y: frame.midY - size.height / 2, width: size.width, height: size.height)
            let found = [Found(id: "many-5", role: "button", label: said, frame: frame, broken: misfit.broken, font: TextFont(name: ".SFUI-Regular", points: points))]
            return Evidence.elements(found, png: Data(), scale: 1, window: CGSize(width: 1032, height: 1376), drawings: Drawings(words: [at]))[0].broken == true
        }
        let seat = CGRect(x: 822, y: 404, width: 88, height: 88)
        XCTAssertFalse(truncated(said: "C8, Цэрэнгийн Мөнхжаргал", points: 17, in: seat, drawing: "ЦМ", drawnPoints: 13))
        XCTAssertTrue(truncated(said: "Цэрэнгийн", points: 60, in: CGRect(x: 100, y: 100, width: 120, height: 300), drawing: "Цэрэнгийн", drawnPoints: 60))
    }

    /// A text's words broken inside a word are ones it draws: a numeral
    /// drawing "0" in 160 pt and saying "0 lengths" (Krog, a 2026-12-19 QA
    /// trial, iPad at accessibility3, en) is drawn taller than its label
    /// takes wrapped in its width, and is whole. One drawing its label
    /// broken as said is still cut, as is one cut with an ellipsis.
    func testATextDrawingOtherWordsThanItSaysIsNotBrokenInsideAWord() throws {
        func truncated(said: String, points: Double, drawing drawn: NSAttributedString, width: CGFloat? = nil) -> Bool {
            let size = drawn.boundingRect(with: CGSize(width: width ?? .greatestFiniteMagnitude, height: .greatestFiniteMagnitude), options: .usesLineFragmentOrigin).size
            let frame = CGRect(x: 464, y: 259.5, width: width ?? size.width.rounded(.up), height: size.height.rounded(.up))
            let misfit = Evidence.misfit(role: "text", NSAttributedString(string: said, attributes: [.font: NSFont.systemFont(ofSize: points)]), prompt: false, in: frame.size)
            XCTAssertTrue(misfit.broken, "\(said) is broken as said in \(frame.size)")
            let found = [Found(id: "swim.count", role: "text", label: said, text: said, frame: frame, broken: misfit.broken, wraps: misfit.wraps, font: TextFont(name: ".SFUI-Regular", points: points))]
            let at = CGRect(origin: frame.origin, size: size)
            return Evidence.elements(found, png: Data(), scale: 1, window: CGSize(width: 1032, height: 1376), drawings: Drawings(words: [at]))[0].broken == true
        }
        let rounded = NSFont.systemFont(ofSize: 160, weight: .bold).fontDescriptor.withDesign(.rounded).flatMap { NSFont(descriptor: $0, size: 160) }
        let numeral = NSAttributedString(string: "0", attributes: [.font: try XCTUnwrap(rounded)])
        XCTAssertFalse(truncated(said: "0 lengths", points: 40, drawing: numeral))
        let word = "kilekasvuhoones"
        let broken = NSAttributedString(string: word, attributes: [.font: NSFont.systemFont(ofSize: 40)])
        XCTAssertTrue(truncated(said: word, points: 40, drawing: broken, width: 120), "drawn broken, as said")
        // Cut with an ellipsis, its lettering told.
        let font = NSFont.systemFont(ofSize: 40)
        let frame = CGRect(x: 10, y: 10, width: 245.5, height: 48)
        let said = NSAttributedString(string: "Κατασκευαστής", attributes: [.font: font])
        let found = [Found(id: "cut", role: "text", label: said.string, text: said.string, frame: frame, overflows: Evidence.overflows(said, in: frame.size), font: TextFont(name: ".SFUI-Regular", points: 40))]
        let png = try EvidenceTests.png(drawing: NSAttributedString(string: "Κατασκευασ…", attributes: [.font: font, .foregroundColor: NSColor.black]), in: frame)
        XCTAssertEqual(Evidence.elements(found, png: png, scale: 2, window: CGSize(width: 500, height: 200), drawings: Drawings(words: [frame])).map(\.truncated), [true])
    }

    /// A text is broken by the lines it draws, never by the words of a
    /// label it does not draw: "66" on one line, labelled "67-manta 66" or
    /// "Count Tonight" (Khipu, a QA trial of 0.1.186, macOS), and other
    /// words on two. One whose lines are its label's is broken, hyphenated
    /// or cut, and so is one whose letters do not read back as said.
    func testATextLabelledWithWordsItDoesNotDrawIsNotBrokenByThem() {
        func broken(_ said: String, drawing lines: [String], height: CGFloat = 31) -> Bool {
            let words = NSAttributedString(string: said, attributes: [.font: NSFont.systemFont(ofSize: 13)])
            let frame = CGRect(x: 100, y: 100, width: 35, height: height)
            let misfit = Evidence.misfit(role: "text", words, prompt: false, in: frame.size)
            XCTAssertTrue(misfit.broken, "\(said) is broken as said in \(frame.size)")
            let found = [Found(id: "count.total", role: "text", label: said, text: said, frame: frame, broken: misfit.broken, wraps: misfit.wraps,
                               drawnTexts: misfit.drawnTexts, font: TextFont(name: ".SFNS-Regular", points: 13))]
            let drawings = Drawings(texts: [Drawings.Words(shown: frame, whole: frame, lines: lines)])
            return Evidence.elements(found, png: Data(), scale: 1, window: CGSize(width: 600, height: 400), drawings: drawings)[0].broken == true
        }
        XCTAssertFalse(broken("67-manta 66", drawing: ["66"]))
        XCTAssertFalse(broken("Count Tonight", drawing: ["66"]))
        XCTAssertFalse(broken("Count Tonight", drawing: ["66", "knots"]))
        XCTAssertTrue(broken("Count Tonight", drawing: ["Count", "Tonig", "ht"], height: 47))
        XCTAssertTrue(broken("Count Tonight", drawing: ["Count", "To-", "nig…"], height: 47), "hyphenated, and cut")
        XCTAssertTrue(broken("نۇرمۇھەممەدنىڭ", drawing: ["ﻧﯘﺭ", "ﺪﻤﻣ"]), "joined letters, not read back as said")
    }

    /// Three dots alike, 6 pixels square, on one level and evenly apart, are
    /// an ellipsis; so are two and the third cut by a clip, the line's last
    /// glyph, half as wide, its last column inked its height (a timer's
    /// "3:.." and half a dot). Not one of the dots on another level, nor
    /// the third further than the dots' spacing, nor a third cut short of
    /// it that is a pixel narrower than a dot.
    func testDotsAlikeOnOneLevelEvenlyApartOrTheLastCutByAClipAreAnEllipsis() throws {
        /// Black rects, each `(x, y, width)` 6 pixels tall, on a white 60 by
        /// 30 frame at scale 1, read for an ellipsis.
        func ellipsis(_ marks: [(x: Int, y: Int, width: Int)]) throws -> Bool {
            let context = try XCTUnwrap(CGContext(
                data: nil, width: 60, height: 30, bitsPerComponent: 8, bytesPerRow: 0,
                space: try XCTUnwrap(CGColorSpace(name: CGColorSpace.sRGB)), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ))
            context.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
            context.fill(CGRect(x: 0, y: 0, width: 60, height: 30))
            context.setFillColor(red: 0, green: 0, blue: 0, alpha: 1)
            for mark in marks { context.fill(CGRect(x: mark.x, y: mark.y, width: mark.width, height: 6)) }
            let data = NSMutableData()
            let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
            CGImageDestinationAddImage(destination, try XCTUnwrap(context.makeImage()), nil)
            XCTAssertTrue(CGImageDestinationFinalize(destination))
            let pixels = try XCTUnwrap(TideHost.Pixels(data as Data, scale: 1))
            return pixels.ellipsis(in: CGRect(x: 0, y: 0, width: 60, height: 30))
        }
        XCTAssertTrue(try ellipsis([(10, 12, 6), (20, 12, 6), (30, 12, 6)]))
        XCTAssertFalse(try ellipsis([(10, 12, 6), (20, 12, 6), (30, 20, 6)]), "the last on another level")
        XCTAssertFalse(try ellipsis([(10, 12, 6), (20, 12, 6), (34, 12, 6)]), "the last further apart")
        XCTAssertTrue(try ellipsis([(10, 12, 6), (20, 12, 6), (30, 12, 3)]), "the last cut by a clip")
        XCTAssertFalse(try ellipsis([(10, 12, 6), (20, 12, 6), (32, 12, 5)]), "the last a pixel narrower than a dot, as far as a cut one may be")
    }

    /// A text is cut when its words are wider than the one line it has and
    /// what it draws holds an ellipsis: "Κατασκευασ…". The same words
    /// whole, wrapped between words, or wider only as they are said and not
    /// as they are drawn ("3/4", read as "3 of 4 done"), are not, nor are
    /// three dots of an app's own text that fits, its frame rounded to the
    /// pixel under its width or not, or three marks alike taller than dots.
    /// Half a point too little is enough for iOS to cut a bar's title:
    /// "Count Tonight", 111.95 pt wide, drawn "Count Tonig…" in 111.5 (a QA
    /// trial of 0.1.186, iPhone Duo's outer display at large).
    func testATextIsCutWhenItsWordsAreWiderThanItsLineAndItDrawsAnEllipsis() throws {
        func cut(_ said: String, drawn: String, _ width: CGFloat, lines: CGFloat = 1) throws -> Bool {
            let font = NSFont.systemFont(ofSize: 40)
            let frame = CGRect(x: 10, y: 10, width: width, height: lines * 48)
            let misfit = Evidence.misfit(role: "text", NSAttributedString(string: said, attributes: [.font: font]), prompt: false, in: frame.size)
            let found = [Found(id: "said", role: "text", text: said, frame: frame, overflows: misfit.overflows)]
            let png = try EvidenceTests.png(drawing: NSAttributedString(string: drawn, attributes: [.font: font, .foregroundColor: NSColor.black]), in: frame)
            return try XCTUnwrap(Evidence.elements(found, png: png, scale: 2, window: CGSize(width: 500, height: 200)).first).truncated
        }
        XCTAssertTrue(try cut("Κατασκευαστής", drawn: "Κατασκευασ…", 245.5))
        XCTAssertTrue(try cut("limited to a single line", drawn: "limit…e line", 260), "cut in its middle")
        XCTAssertFalse(try cut("Κατασκευαστής", drawn: "Κατασκευαστής", 285))
        XCTAssertFalse(try cut("Left in the Bottle", drawn: "Left in the", 250, lines: 2))
        XCTAssertFalse(try cut("3 of 4 done", drawn: "3/4", 60.5))
        XCTAssertFalse(try cut("Iiii.. illi", drawn: "Iii:..", 90), "dots, but not three alike")
        XCTAssertFalse(try cut("Loading…", drawn: "Loading…", 200))
        func hugged(_ text: String) -> CGFloat { NSAttributedString(string: text, attributes: [.font: NSFont.systemFont(ofSize: 40)]).size().width }
        XCTAssertFalse(try cut("Loading…", drawn: "Loading…", hugged("Loading…") - 0.5))
        XCTAssertTrue(try cut("Count Tonight", drawn: "Count Tonig…", hugged("Count Tonight") - 0.45), "under half a point short")
        XCTAssertFalse(try cut("Count Tonight", drawn: "Count Tonight", hugged("Count Tonight") - 0.45), "drawn whole")
        XCTAssertFalse(try cut("3 of 3 done", drawn: "● ● ●", 150))
    }

    /// A button is cut when a text of its label is wider than it and the
    /// words it draws, on its prominent fill, hold an ellipsis: "Take Off
    /// the S…" (a 2026-12-18 QA trial, iPhone at accessibility3). The same
    /// label wrapped whole is not, nor one it draws no words of (an icon's
    /// three dots), nor one whose label holds an ellipsis of its own, as a
    /// Mac row's is not.
    func testAButtonIsCutWhenItsLabelIsWiderThanItAndItsWordsDrawAnEllipsis() throws {
        let font = NSFont.systemFont(ofSize: 40)
        let frame = CGRect(x: 10, y: 10, width: 314.5, height: 78)
        func truncated(_ label: String, drawn: String, words: Bool = true) throws -> Bool {
            let said = NSAttributedString(string: label, attributes: [.font: font])
            let misfit = Evidence.misfit(role: "button", said, prompt: false, in: frame.size)
            let text = NSAttributedString(string: drawn, attributes: [.font: font, .foregroundColor: NSColor.white])
            let at = CGRect(x: frame.minX + 20, y: frame.minY + 15, width: text.size().width, height: text.size().height)
            let found = [Found(id: "take-off", role: "button", label: label, frame: frame, needs: misfit.needs)]
            let png = try EvidenceTests.png(drawing: [(text, at)], on: (.systemOrange, frame), rounded: 39)
            return try XCTUnwrap(Evidence.elements(found, png: png, scale: 2, window: CGSize(width: 500, height: 200), drawings: Drawings(words: words ? [at] : [])).first).truncated
        }
        XCTAssertTrue(try truncated("Take Off the Stove", drawn: "Take Off the S…"))
        XCTAssertFalse(try truncated("Take Off the Stove", drawn: "Take Off the\nStove"))
        XCTAssertFalse(try truncated("Counting the Whistles…", drawn: "Counting the W…"), "its own label holds one: not read for one")
        XCTAssertFalse(try truncated("Take Off the Stove", drawn: "• • •", words: false), "no words drawn")
    }

    /// A turn of a thread scrolled under the navigation bar is not judged
    /// cut by what the bar's glass makes of its words there: Ata's
    /// `item-fourth` (a 2026-12-19 QA trial, iPad at accessibility3) read
    /// cut in light and not in dark, nor by what the bar's edge leaves of
    /// a line. The same line below the bar, cut by a line limit, still is,
    /// in a text whose first line runs under the bar too, as Ata v1's
    /// `item-fourth` ("…and it ra…"); so is one in no scroll view, as a
    /// bar's own.
    func testALineScrolledUnderABarIsNotReadForAnEllipsis() throws {
        let font = NSFont.systemFont(ofSize: 40)
        let frame = CGRect(x: 10, y: -12, width: 314.5, height: 180)
        let label = "Take Off the Stove"
        let misfit = Evidence.misfit(role: "button", NSAttributedString(string: label, attributes: [.font: font]), prompt: false, in: frame.size)
        let scroll = NSObject()
        func truncated(at y: CGFloat, _ drawn: String = "Take Off the S…", scrolls: Bool = true) throws -> Bool {
            let text = NSAttributedString(string: drawn, attributes: [.font: font])
            let at = CGRect(x: 30, y: y, width: text.size().width, height: text.size().height)
            let found = [
                Found(role: "toolbar", frame: CGRect(x: 0, y: 0, width: 500, height: 60)),
                Found(id: "item-fourth", role: "button", label: label, frame: frame, needs: misfit.needs, scrolls: scrolls ? [ObjectIdentifier(scroll)] : []),
            ]
            let png = try EvidenceTests.png(drawing: [(text, at)], on: nil)
            return try XCTUnwrap(Evidence.elements(found, png: png, scale: 2, window: CGSize(width: 500, height: 200), drawings: Drawings(words: [at])).last).truncated
        }
        XCTAssertFalse(try truncated(at: 5), "under the bar")
        XCTAssertFalse(try truncated(at: 40), "its bottom below the bar's edge")
        XCTAssertTrue(try truncated(at: 100), "below the bar")
        XCTAssertTrue(try truncated(at: 30, "Small Saint Jude\nTake Off the S…"), "its last line below the bar")
        XCTAssertTrue(try truncated(at: 5, scrolls: false), "in no scroll view")
    }

    /// A bar's control is read only by the words it draws, never by those
    /// of what scrolls under the bar: Gwong's icon-only `yard.dark-only`
    /// over a cell's blurred caption read cut, and 2.15:1 in dark (a QA
    /// trial of 0.1.165, iPhone at large). Its own word broken there still
    /// is, as the starter's Edit ("Edita/r"), and a control round the scroll
    /// view keeps the words that scroll in it.
    func testABarsControlIsNotReadByTheWordsScrolledUnderIt() throws {
        let frame = CGRect(x: 269, y: 62, width: 44, height: 44), list = CGRect(x: 0, y: 0, width: 393, height: 852)
        let font = NSFont.systemFont(ofSize: 17)
        func read(_ label: String, draws own: CGRect? = nil, over scrolled: (drawn: String, font: NSFont, scroll: CGRect)) throws -> Element {
            let misfit = Evidence.misfit(role: "button", NSAttributedString(string: label, attributes: [.font: font]), prompt: false, in: frame.size)
            let text = NSAttributedString(string: scrolled.drawn, attributes: [.font: scrolled.font, .foregroundColor: NSColor.gray])
            let under = CGRect(origin: CGPoint(x: 272, y: 74), size: text.size())
            let found = [
                Found(role: "toolbar", frame: CGRect(x: 0, y: 62, width: 393, height: 54)),
                Found(id: "yard.dark-only", role: "button", label: label, frame: frame, needs: misfit.needs,
                      drawnTexts: [NSAttributedString(string: label, attributes: [.font: font])]),
            ]
            let texts = [Drawings.Words(shown: under, whole: under, scroll: scrolled.scroll)] + (own.map { [Drawings.Words(shown: $0, whole: $0)] } ?? [])
            return try XCTUnwrap(Evidence.elements(found, png: EvidenceTests.png(drawing: [(text, under)], on: nil), scale: 2,
                                                   window: CGSize(width: 500, height: 200), drawings: Drawings(texts: texts)).last)
        }
        let caption = ("dar…", NSFont.systemFont(ofSize: 12), list)
        let icon = try read("Show Signs with Dark Tubes", over: caption)
        XCTAssertFalse(icon.truncated, "\(icon)")
        XCTAssertNil(icon.foreground, "\(icon)")
        let edit = NSAttributedString(string: "Editar", attributes: [.font: font])
        let word = CGRect(x: 274, y: 64, width: 40, height: Evidence.wrapped(edit, in: 41))
        XCTAssertEqual(try read("Editar", draws: word, over: caption).broken, true, "its own word, broken")
        XCTAssertTrue(try read("Show Signs with Dark Tubes", over: ("dar…", caption.1, frame)).truncated, "words that scroll inside it")
    }

    /// A mark of shapes on a plan draws no words, where the canvas tells
    /// where words are: it has no text color, never two of the ground it
    /// stands on. Parikrama's Main Gate (tide-xcode 0.1.117, iOS at
    /// accessibility3, a part 100 pt square at scale 2 under
    /// `Tests/Fixtures`) was read #FFFFFF on its path's #E4DED3, 1.33:1.
    func testAMarkOfShapesOnAPathHasNoTextColor() throws {
        let png = try Data(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/parikrama-ios-mark.png"))
        let mark = CGRect(x: 28, y: 28, width: 44, height: 44)
        // Its place's name, below it, its top 3 points in the mark's frame.
        let name = CGRect(x: 0, y: 69, width: 100, height: 31)
        let read = Evidence.elements([Found(role: "button", label: "Main Gate", frame: mark)], png: png, scale: 2, window: CGSize(width: 100, height: 100),
                                     drawings: Drawings(words: [name]))[0]
        XCTAssertNil(read.foreground, "\(read)")
    }

    /// Where a rect's bottom cuts a text, the line its edge runs through is
    /// not read, and the whole lines above it still are: a turn's first
    /// line cut by its limit holds an ellipsis over a second line the
    /// bottom fade cuts.
    func testALineCutByARectsBottomIsLeftOutAndThoseAboveItAreRead() throws {
        let font = NSFont.systemFont(ofSize: 40)
        let text = NSAttributedString(string: "Take Off the S…\nSmall Saint Jude", attributes: [.font: font])
        let at = CGRect(x: 30, y: 20, width: text.size().width, height: text.size().height)
        let pixels = try XCTUnwrap(TideHost.Pixels(try EvidenceTests.png(drawing: text, in: at), scale: 2))
        let cut = CGRect(x: at.minX, y: at.minY, width: at.width, height: (font.ascender - font.descender + font.leading) * 1.5)
        XCTAssertTrue(pixels.ellipsisOnALine(in: cut, cutBelow: true), "the first line, whole")
        XCTAssertTrue(pixels.ellipsisOnALine(in: cut), "read whole")
    }

    /// On a ground that runs from color to color, two lines drawn whole hold
    /// no ellipsis, and the one that ends a cut line is read, its last dot
    /// beside bare ground: `TurnedRows`, as an iPad draws it at scale 2
    /// (`Fixtures/turned-rows-ipad.png`).
    func testAnEllipsisIsReadOnARunningGroundAndNoneInWholeLines() throws {
        let png = try Data(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/turned-rows-ipad.png"))
        let pixels = try XCTUnwrap(TideHost.Pixels(png, scale: 2))
        XCTAssertFalse(pixels.ellipsisOnALine(in: CGRect(x: 0, y: 2, width: 331, height: 35)), "two lines, whole")
        XCTAssertTrue(pixels.ellipsisOnALine(in: CGRect(x: 0, y: 67, width: 331, height: 17)), "one, cut")
    }

    /// A button's words over a sky that runs from color to color are read
    /// each line on the ground beside it, wherever their box ends: Ibala's
    /// cream name, `#F7EFE1` in three lines (`Fixtures/ibala-ios-name.png`,
    /// a QA trial of 0.1.213, iPhone Duo unfolded, dark, at scale 2), read
    /// `#483A43` on `#30293A`, a band of the sky beside its short last line.
    func testWordsOnASkyAreReadOnTheGroundBesideEachLine() throws {
        let png = try Data(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/ibala-ios-name.png"))
        for height in [81, 82.5, 83.5, 85] {
            let box = CGRect(x: 4, y: 3, width: 290, height: height)
            let words = Drawings.Words(shown: box, whole: box, lines: ["Inkomo Enamabala", "Njengezintaba ZaseNgome", "Ekuseni"])
            let read = Evidence.elements([Found(role: "button", label: words.lines.joined(separator: " "), frame: box)], png: png, scale: 2,
                                         window: CGSize(width: 300, height: 90), drawings: Drawings(texts: [words]))[0]
            let text = try XCTUnwrap(read.foreground.flatMap { UInt32($0.dropFirst(), radix: 16) }, "\(height): \(read)")
            XCTAssertLessThan(TideHost.Pixels.contrast(text, 0xF7EFE1), 1.2, "\(height): \(read)")
        }
    }

    /// A line of white strokes 20 pixels tall, at scale 2, runs onto pale
    /// paper: 8 pixels of it are a ground, and the strokes are read on it;
    /// 7, less than a line's ground takes, are ink like a letter's. The
    /// stroke on it leaves it bare at the line's top and foot, as a letter
    /// does and a ground is told by.
    func testALineIsReadOnPaperAsWideAsAGroundIsAndNoNarrower() throws {
        func color(_ rgb: UInt32) -> CGColor { CGColor(srgbRed: CGFloat(rgb >> 16) / 255, green: CGFloat(rgb >> 8 & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255, alpha: 1) }
        let (sky, paper, white) = (color(0x30496D), color(0x8FB4E4), color(0xFFFFFF))
        for (wide, on) in [(8, "#8FB4E4"), (7, "#30496D")] {
            let strokes = [100, 116, 132, 164, 180].map { (white, CGRect(x: $0, y: 0, width: 3, height: 20)) }
            let runs = strokes + [(paper, CGRect(x: 140, y: 0, width: wide, height: 20)), (white, CGRect(x: 143, y: 4, width: 1, height: 12))]
            let pixels = try XCTUnwrap(TideHost.Pixels(try EvidenceTests.png(width: 300, height: 20, runs: runs, on: sky), scale: 2))
            let line = CGRect(x: 50, y: 0, width: 50, height: 10)
            let read = try XCTUnwrap(pixels.ink(in: line, excluding: [], label: false, over: [line]), "\(wide)")
            XCTAssertEqual([read.text, read.on], ["#FFFFFF", on], "\(wide)")
        }
    }

    /// A text's last letters on a kite are read on it: one narrower than its
    /// line is tall, a shape's, and one under the second of its two lines in
    /// a picture, though a larger text, of one line, is drawn around it.
    func testATextIsReadOnANarrowShapeAndByItsOwnLines() throws {
        let font: [NSAttributedString.Key: Any] = [.font: NSFont.systemFont(ofSize: 17), .foregroundColor: NSColor.white]
        let sky = NSColor(srgbRed: 0x30 / 255, green: 0x49 / 255, blue: 0x6D / 255, alpha: 1), paper = NSColor(srgbRed: 0x8F / 255, green: 0xB4 / 255, blue: 0xE4 / 255, alpha: 1)
        func contrast(_ lines: [String], kite: (CGRect) -> CGRect, _ drawings: (CGRect, CGRect) -> Drawings) throws -> Double {
            let said = NSAttributedString(string: lines.joined(separator: "\n"), attributes: font)
            let box = CGRect(origin: CGPoint(x: 40, y: 40), size: said.size()), at = kite(box)
            var drawn = drawings(box, at)
            drawn.texts.append(Drawings.Words(shown: box, whole: box, lines: lines))
            let png = try EvidenceTests.png(drawing: [(said, box)], on: (paper, at), ground: sky)
            let read = Evidence.elements([Found(role: "text", text: said.string, frame: box)], png: png, scale: 2, window: CGSize(width: 500, height: 200), drawings: drawn)[0]
            func rgb(_ hex: String?) throws -> UInt32 { try XCTUnwrap(hex.flatMap { UInt32($0.dropFirst(), radix: 16) }, "\(read)") }
            return TideHost.Pixels.contrast(try rgb(read.foreground), try rgb(read.background))
        }
        let narrow = try contrast(["The black glass held"], kite: { CGRect(x: $0.maxX - 16, y: $0.minY, width: 16, height: $0.height) }) { Drawings(shapes: [$1]) }
        XCTAssertEqual(narrow, 2.1, accuracy: 0.3)
        let around = CGRect(x: 0, y: 0, width: 500, height: 200)
        let second = try contrast(["The black glass held", "until the very end"], kite: { CGRect(x: $0.minX + 90, y: $0.midY, width: 60, height: $0.height / 2) }) { _, _ in
            Drawings(pictures: [around], texts: [Drawings.Words(shown: around, whole: around, lines: ["Kite"])])
        }
        XCTAssertEqual(second, 2.1, accuracy: 0.3)
    }

    /// Three numbered steps over drawn cork, each its number on a disc and
    /// its sentence beside it, joined (`Fixtures/moscje-ios-steps.png`, a QA
    /// trial of 0.1.225, iPhone, light, at scale 2): every one reads on the
    /// cork, where the first read `#130600` on its disc's `#211208`.
    func testAStepOverDrawnCorkIsReadOnTheCorkAndNotOnItsDisc() throws {
        let png = try Data(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/moscje-ios-steps.png"))
        let window = CGSize(width: 393, height: 160)
        for (y, width, lines) in [(7.5, 293.0, ["Slide the brass bead to the eye before", "anything else."]), (68, 183.5, ["Two brown fibres, short."]),
                                  (110, 299.5, ["Dark wool, with copper wire wound the", "other way over it."])] {
            let disc = CGRect(x: 16, y: y, width: 26, height: 26)
            let number = CGRect(x: 24, y: y + 4, width: 10, height: 18), words = CGRect(x: 50, y: y + 2, width: width, height: lines.count == 1 ? 20.5 : 42.5)
            let said = "1, " + lines.joined(separator: " ")
            let step = Found(role: "text", label: said, text: said, frame: disc.union(words))
            let drawings = Drawings(pictures: [CGRect(origin: .zero, size: window)], texts: [
                Drawings.Words(shown: number, whole: number), Drawings.Words(shown: words, whole: words, lines: lines.count == 1 ? [] : lines),
            ], shapes: [disc])
            let read = Evidence.elements([step], png: png, scale: 2, window: window, drawings: drawings)[0]
            XCTAssertGreaterThan(try NumberedSteps.contrast(of: read), 7, "\(read)")
        }
    }

    /// A part of a capture of the trial Kistu (tide-xcode 0.1.96, macOS
    /// 27.2, at scale 2), kept under `Tests/Fixtures`.
    static func kistu(_ name: String) throws -> Data {
        try Data(contentsOf: URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Fixtures/kistu-mac-\(name).png"))
    }

    /// A Mac List row is read for an ellipsis in each text it draws, where
    /// the canvas tells where: Kistu's selected row, drawn whole on the
    /// unfocused sidebar's grey, holds a ring 18 pt tall beside its two
    /// lines, which read across the row are one line, and pieces of its grey
    /// second line, at half the contrast of its white first, three dots
    /// (the dark sidebar's `item-first`, 280 by 140 pt of it).
    func testAMacRowIsReadForAnEllipsisInEachTextItDraws() throws {
        let row = Found(id: "item-first", role: "button", label: "Kitchen, 5 of 12 boxes packed", frame: CGRect(x: 15.5, y: 54.5, width: 147.5, height: 37.5), selected: true, rowOfLines: true)
        // Where its two texts are drawn, as the canvas tells a Label's.
        let words = [CGRect(x: 46, y: 59, width: 50, height: 16), CGRect(x: 46, y: 77.5, width: 117, height: 15)]
        let png = try EvidenceTests.kistu("selected-row")
        XCTAssertEqual(Evidence.elements([row], png: png, scale: 2, window: CGSize(width: 280, height: 140), drawings: Drawings(words: words)).map(\.truncated), [false])
    }

    /// A row's text drawn under another on several lines is held to them by
    /// its line limit: the ellipsis on its last line is no cut, on iPadOS,
    /// where the row is a button its texts' widest line is read against, or
    /// on macOS, where it is a List row's one element. Xalca's sidebar row
    /// (a QA trial of 0.1.147, iPad), its name over `Text(last.text)
    /// .lineLimit(2)`. The same turn cut on its one line, or on a line above
    /// its last, is cut, and so is one alone in its element, a bubble's turn
    /// (Ata v1's `item-fourth`, "…and it ra…"). A name broken inside a word
    /// over it is `broken`, a fault apart from any cut.
    func testARowsSecondaryLineHeldByItsLineLimitIsNotCut() throws {
        let font = NSFont.systemFont(ofSize: 30)
        let name = "Ilyas", turn = "Wonderful. Is the red still as deep as the sample you showed me?"
        let label = "\(name), \(turn)"
        let needs = NSAttributedString(string: turn, attributes: [.font: font]).size().width
        func read(_ drawn: String, named: Bool = true, nameBelow: Bool = false, broken: Bool = false, mac: Bool = false) throws -> Element {
            let nameText = NSAttributedString(string: name, attributes: [.font: NSFont.boldSystemFont(ofSize: 30)])
            let turnText = NSAttributedString(string: drawn, attributes: [.font: font, .foregroundColor: NSColor.gray])
            let turnAt = CGRect(x: 20, y: nameBelow ? 10 : 50, width: turnText.size().width, height: turnText.size().height)
            let nameAt = CGRect(x: 20, y: nameBelow ? turnAt.maxY + 4 : 10, width: nameText.size().width, height: nameText.size().height)
            let texts = named ? [(nameText, nameAt), (turnText, turnAt)] : [(turnText, turnAt)]
            let frame = CGRect(x: 10, y: 5, width: 480, height: 140)
            let row = Found(id: "item-6", role: "button", label: label, frame: frame, broken: broken, needs: mac ? nil : needs, rowOfLines: mac)
            let png = try EvidenceTests.png(drawing: texts, on: nil)
            return try XCTUnwrap(Evidence.elements([row], png: png, scale: 2, window: CGSize(width: 500, height: 200), drawings: Drawings(words: texts.map(\.1))).first)
        }
        let held = "Wonderful. Is the red still\nas deep as the sample you…"
        for mac in [false, true] {
            XCTAssertFalse(try read(held, mac: mac).truncated, "its last line, mac \(mac)")
            XCTAssertTrue(try read("Wonderful. Is the red still…", mac: mac).truncated, "its one line, mac \(mac)")
            XCTAssertTrue(try read("Wonderful. Is the red s…\nas deep as the sample", mac: mac).truncated, "a line above its last, mac \(mac)")
            XCTAssertTrue(try read(held, named: false, mac: mac).truncated, "alone, a bubble's turn, mac \(mac)")
            XCTAssertTrue(try read(held, nameBelow: true, mac: mac).truncated, "over its sibling, no line limit holds it, mac \(mac)")
            let brokenName = try read(held, broken: true, mac: mac)
            XCTAssertEqual([brokenName.truncated, brokenName.broken], [false, true], "its name broken, mac \(mac)")
        }
        XCTAssertNil(try read(held).broken)
    }

    /// A row the window's edge or its scroll view's cuts is not read for an
    /// ellipsis: what shows of its lines is not all of them. Kistu's last
    /// row shown on the Mac, in Arabic, shows the dots over its name's
    /// letters alone, three alike (the sidebar's foot, 280 by 80 pt). So
    /// are the words the canvas tells clipped at that edge, as iOS's are by
    /// a List's scroll view, of a row read on iOS against the width its
    /// label needs: Tij's `item-fifth`, the top of its ckb name at an
    /// 852 pt screen's foot (a QA trial of 0.1.156).
    func testARowTheEdgeCutsIsNotReadForAnEllipsis() throws {
        let png = try EvidenceTests.kistu("cut-row")
        let frame = CGRect(x: 152, y: 67, width: 92, height: 34)
        // Where its texts are drawn, as in the row over it, 41 pt higher.
        let words = [CGRect(x: 150, y: 70, width: 68, height: 16), CGRect(x: 150, y: 87, width: 68, height: 14)]
        let clipped = words.map { $0.intersection(CGRect(x: 0, y: 0, width: 280, height: 80)) }.filter { !$0.isEmpty }
        for (told, ios) in [([], false), (words, false), (clipped, false), (clipped, true)] {
            let row = Found(id: "item-9", role: "button", label: "غرفة الغسيل، المعبّأ: 2 من 2", frame: frame, needs: ios ? 200 : nil, rowOfLines: !ios)
            XCTAssertEqual(Evidence.elements([row], png: png, scale: 2, window: CGSize(width: 280, height: 80), drawings: Drawings(words: told)).map(\.truncated), [false], "\(told)")
            // The window as tall as the row, its List's scroll view cut at
            // the capture's foot.
            var scrolled = row
            scrolled.port = CGRect(x: 0, y: 0, width: 280, height: 80)
            XCTAssertEqual(Evidence.elements([scrolled], png: png, scale: 2, window: CGSize(width: 280, height: 110), drawings: Drawings(words: told)).map(\.truncated), [false], "a scroll view's edge, \(told)")
        }
    }

    /// A field's prompt is cut where its own words show an ellipsis: what
    /// else its frame holds over them does not hide it.
    func testAPromptIsCutByTheEllipsisInItsOwnWords() throws {
        let frame = CGRect(x: 10, y: 10, width: 300, height: 96)
        let words = CGRect(x: 10, y: 58, width: 300, height: 48)
        let found = [Found(id: "note", role: "text_field", prompt: "Who drew it with you", frame: frame, overflows: true, words: words)]
        let drawn = NSAttributedString(string: "MMMMMMMMM\nWho drew it wi…", attributes: [.font: NSFont.systemFont(ofSize: 40), .foregroundColor: NSColor.black])
        let png = try EvidenceTests.png(drawing: drawn, in: frame)
        XCTAssertEqual(Evidence.elements(found, png: png, scale: 2, window: CGSize(width: 500, height: 200)).map(\.truncated), [true])
    }

    /// A bar's button in its confirmation placement is the prominent
    /// action, though iOS draws it unfilled: its label bold, semibold or
    /// heavier, as the bar draws `.confirmationAction` (measured on iOS
    /// 27.2: Done semibold, 0.3, Cancel beside it medium, 0.23). A button
    /// off the bar, or one with no label (an icon), is not.
    func testABarsButtonDrawnSemiboldIsTheProminentConfirmation() throws {
        XCTAssertTrue(Evidence.confirms(bar: true, role: "button", weights: [0.3]))
        XCTAssertFalse(Evidence.confirms(bar: true, role: "button", weights: [0.23]), "Cancel")
        XCTAssertFalse(Evidence.confirms(bar: true, role: "button", weights: []), "an icon")
        XCTAssertFalse(Evidence.confirms(bar: false, role: "button", weights: [0.4]), "a bold button in the content")
        XCTAssertFalse(Evidence.confirms(bar: true, role: "text", weights: [0.4]), "the bar's title")
        let found = [
            Found(id: "save", role: "button", frame: CGRect(x: 0, y: 0, width: 1, height: 1), confirmation: true),
            Found(id: "cancel", role: "button", frame: CGRect(x: 1, y: 0, width: 1, height: 1)),
        ]
        let elements = Evidence.elements(found, png: try EvidenceTests.png([0xFFFFFF, 0xFFFFFF]), scale: 1,
                                         window: CGSize(width: 2, height: 1))
        XCTAssertEqual(elements.map(\.prominent), [true, false])
    }

    /// A selected button drawn filled, as an iPad sidebar draws its opened
    /// List row in the accent, is chosen, not the prominent action; one
    /// not selected, drawn as filled, is. Its value is carried as found.
    func testASelectedRowDrawnFilledIsNoProminentAction() throws {
        let found = [
            Found(id: "opened", role: "button", value: "Done", frame: CGRect(x: 0, y: 0, width: 1, height: 1), selected: true),
            Found(id: "action", role: "button", frame: CGRect(x: 1, y: 0, width: 1, height: 1)),
        ]
        let elements = Evidence.elements(found, png: try EvidenceTests.png([0x007AFF, 0x007AFF]), scale: 1,
                                         window: CGSize(width: 2, height: 1))
        XCTAssertEqual(elements.map(\.prominent), [false, true])
        XCTAssertEqual(elements.map(\.selected), [true, false])
        XCTAssertEqual(elements.map(\.value), ["Done", nil])
    }

    /// A text is told only where the window shows it whole: not one past
    /// its edge, nor one under a bar; one in the bar is. A stock control's
    /// part has none, nor an empty field, but the prompt its host reads
    /// where it is drawn, the field's border aside.
    func testOnlyTextShownWholeCarriesItsColor() throws {
        // A red run on white, in the middle of the frame.
        let png = try EvidenceTests.png(width: 40, height: 20, red: CGRect(x: 10, y: 8, width: 8, height: 2))
        let window = CGSize(width: 40, height: 20)
        func ink(_ found: [Found]) -> String? {
            Evidence.elements(found, png: png, scale: 1, window: window)[0].foreground
        }
        let whole = CGRect(x: 5, y: 4, width: 20, height: 10)
        let text = Found(id: "t", role: "text", text: "Hi", frame: whole)
        XCTAssertEqual(ink([text]), "#FF0000")
        XCTAssertNil(ink([Found(id: "t", role: "text", text: "Hi", frame: whole.offsetBy(dx: 0, dy: -6))]), "past the top")
        XCTAssertNil(ink([text, Found(role: "toolbar", frame: CGRect(x: 0, y: 0, width: 40, height: 6))]), "under a bar")
        XCTAssertEqual(ink([text, Found(role: "toolbar", frame: CGRect(x: 0, y: 0, width: 40, height: 20))]), "#FF0000", "in the bar")
        XCTAssertNil(ink([Found(id: "t", role: "text_field", text: "", frame: whole)]), "a prompt no host reads")
        let prompt = Found(id: "t", role: "text_field", text: "", prompt: "Name", frame: whole)
        XCTAssertEqual(ink([prompt]), "#FF0000")
        var bordered = prompt
        bordered.words = CGRect(x: 20, y: 4, width: 5, height: 10)
        XCTAssertNil(ink([bordered]), "ink beside the prompt is none of it")
        XCTAssertEqual(Evidence.elements([prompt], png: png, scale: 1, window: window)[0].prompt, "Name")
        XCTAssertNil(ink([Found(id: "t", role: "button", label: "Hi", frame: whole, part: true)]), "a part")
        let picture = try EvidenceTests.png([0x000000, 0x3060A0, 0x90C040, 0xF0E0D0, 0xFFFFFF])
        let over = Found(id: "t", role: "text", text: "Hi", frame: CGRect(x: 0, y: 0, width: 5, height: 1))
        XCTAssertNil(Evidence.elements([over], png: picture, scale: 1, window: CGSize(width: 5, height: 1))[0].foreground, "over a picture")
    }

    /// A button's words are read where no drawing of them is told, as where
    /// one is; ink at its top or at its bottom alone is its outline, unless
    /// it is told to be words.
    func testAButtonsInkAtEitherEdgeIsItsOutlineUnlessToldToBeWords() throws {
        let words = NSAttributedString(string: "Smoked fish, cold", attributes: [.font: NSFont.systemFont(ofSize: 13), .foregroundColor: NSColor.black])
        let line = CGRect(origin: CGPoint(x: 20, y: 40), size: words.size())
        let png = try EvidenceTests.png(drawing: words, in: line)
        func read(_ frame: CGRect, told: Bool) -> Bool {
            let button = Found(id: "b", role: "button", label: words.string, frame: frame)
            return Evidence.elements([button], png: png, scale: 2, window: CGSize(width: 500, height: 200), drawings: Drawings(words: told ? [line] : []))[0].foreground != nil
        }
        let around = line.insetBy(dx: -8, dy: -8)
        // Each edge through the middle of the letters.
        let top = CGRect(x: around.minX, y: line.minY + 6, width: around.width, height: 30)
        let bottom = CGRect(x: around.minX, y: line.minY + 9 - 30, width: around.width, height: 30)
        XCTAssertEqual([around, top, bottom].map { read($0, told: false) }, [true, false, false])
        XCTAssertEqual([around, top, bottom].map { read($0, told: true) }, [true, true, true])
    }

    /// A selected List row, filled with the accent, holds white words and
    /// its pace: a pace drawn in a grey of 1.02:1 to the fill shows no ink,
    /// and the row is read at the contrast its pixels show there, not passed
    /// on its words; one in white is read white, as a QA trial of 0.1.87
    /// saw an iPad List passed in light and failed only in dark.
    func testATextToldInARowThatShowsNoInkIsReadAtWhatItsPixelsShow() throws {
        let fill = NSColor(srgbRed: 0x1E / 255.0, green: 0x6B / 255.0, blue: 0x3C / 255.0, alpha: 1)
        func grey(_ rgb: Int) -> NSColor {
            NSColor(srgbRed: CGFloat(rgb >> 16 & 0xFF) / 255, green: CGFloat(rgb >> 8 & 0xFF) / 255, blue: CGFloat(rgb & 0xFF) / 255, alpha: 1)
        }
        let row = CGRect(x: 20, y: 40, width: 400, height: 44)
        func read(pace: NSColor) throws -> Element {
            let font = NSFont.systemFont(ofSize: 17)
            let words = NSAttributedString(string: "Easy run round Meskel Square", attributes: [.font: font, .foregroundColor: NSColor.white])
            let said = NSAttributedString(string: "5:40 /km", attributes: [.font: font, .foregroundColor: pace])
            let lines = [CGRect(origin: CGPoint(x: row.minX + 16, y: row.minY + 11), size: words.size()),
                         CGRect(origin: CGPoint(x: row.maxX - 16 - said.size().width, y: row.minY + 11), size: said.size())]
            let png = try EvidenceTests.png(drawing: [(words, lines[0]), (said, lines[1])], on: (fill, row))
            let button = Found(id: "item-first", role: "button", label: "Easy run round Meskel Square, 5:40 /km", frame: row, selected: true)
            return Evidence.elements([button], png: png, scale: 2, window: CGSize(width: 500, height: 200), drawings: Drawings(words: lines))[0]
        }
        func contrast(_ element: Element) throws -> Double {
            let (text, on) = (try XCTUnwrap(element.foreground), try XCTUnwrap(element.background))
            return TideHost.Pixels.contrast(try XCTUnwrap(UInt32(text.dropFirst(), radix: 16)), try XCTUnwrap(UInt32(on.dropFirst(), radix: 16)))
        }
        // Light's text.secondary, then dark's.
        for pace in [0x5C5C61, 0xAEAEB2] {
            let element = try read(pace: grey(pace))
            XCTAssertEqual(element.background, "#1E6B3C")
            XCTAssertLessThan(try contrast(element), 4.5, String(format: "#%06X: %@", pace, String(describing: element)))
        }
        let white = try read(pace: .white)
        XCTAssertEqual(white.foreground, "#FFFFFF")
        XCTAssertGreaterThanOrEqual(try contrast(white), 4.5)
    }

    /// A row's button whose answer is drawn on a bubble, a `Canvas` or a
    /// fill, is read on it: the words' layer runs 2 points past the bubble,
    /// over its smoothed edge, as an iPhone's did in a 2026-12-18 QA trial,
    /// which read that edge at 1.05:1 as the words.
    func testWordsOnABubbleAreReadOnItNotOnTheEdgeTheirLayerRunsPast() throws {
        let bubble = CGRect(x: 30, y: 60, width: 300, height: 49.75)
        let ink = NSColor(srgbRed: 0xEF / 255.0, green: 0xEA / 255.0, blue: 0xE1 / 255.0, alpha: 1)
        let answer = NSAttributedString(string: "Pašticada, at Christmas", attributes: [.font: NSFont.systemFont(ofSize: 24), .foregroundColor: NSColor.black])
        let question = NSAttributedString(string: "What did you cook on Sundays?", attributes: [.font: NSFont.systemFont(ofSize: 24), .foregroundColor: NSColor.black])
        let asked = CGRect(origin: CGPoint(x: 30, y: 20), size: question.size())
        let said = CGRect(origin: CGPoint(x: 42, y: 68), size: answer.size())
        // The words' layer, from their top to 2 points past the bubble.
        let layer = CGRect(x: said.minX, y: said.minY, width: said.width, height: bubble.maxY + 2 - said.minY)
        let png = try EvidenceTests.png(drawing: [(question, asked), (answer, said)], on: (ink, bubble), rounded: 16)
        let row = CGRect(x: 20, y: 10, width: 400, height: 120)
        for drawings in [Drawings(pictures: [bubble], words: [asked, layer]), Drawings(words: [asked, layer], shapes: [bubble])] {
            let button = Found(id: "q-1", role: "button", label: "What did you cook on Sundays?, Pašticada, at Christmas", frame: row)
            let read = Evidence.elements([button], png: png, scale: 2, window: CGSize(width: 500, height: 200), drawings: drawings)[0]
            let (text, on) = (try XCTUnwrap(read.foreground, "\(read)"), try XCTUnwrap(read.background, "\(read)"))
            let contrast = TideHost.Pixels.contrast(try XCTUnwrap(UInt32(text.dropFirst(), radix: 16)), try XCTUnwrap(UInt32(on.dropFirst(), radix: 16)))
            XCTAssertGreaterThan(contrast, 4.5, "\(drawings.pictures.isEmpty ? "a fill" : "a Canvas"): \(read)")
        }
    }

    /// What a pill's round corners show of the ground outside it is none of
    /// its words, though their layer is as tall as the pill, light and dark:
    /// a `.bordered` button of Devanagari words at accessibility3 read
    /// 1.32:1, the ground's color, in a 2026-12-22 QA trial (iPad). Words
    /// too faint on the pill are still read as faint as they are.
    func testTheGroundOutsideAPillsCornersIsNoneOfItsWords() throws {
        func color(_ rgb: UInt32) -> NSColor {
            NSColor(srgbRed: Double(rgb >> 16 & 0xFF) / 255, green: Double(rgb >> 8 & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255, alpha: 1)
        }
        let label = "हिसाब चुकाईं", pill = CGRect(x: 16, y: 37, width: 216.5, height: 62)
        // Each ground, its pill, and words on it, legible then faint.
        for (wall, fill, legible, faint) in [(UInt32(0xF4E9D6), UInt32(0xE3C8B2), UInt32(0x97330F), UInt32(0xB09078)), (0x2B241C, 0x604537, 0xFFA98A, 0x907060)] {
            for tint in [legible, faint] {
                let words = NSAttributedString(string: label, attributes: [.font: NSFont.systemFont(ofSize: 38), .foregroundColor: color(tint)])
                let size = words.size()
                let at = CGRect(x: pill.midX - size.width / 2, y: pill.midY - size.height / 2, width: size.width, height: size.height)
                let png = try EvidenceTests.png(drawing: [(words, at)], on: (color(fill), pill), rounded: 31, ground: color(wall))
                let drawings = Drawings(words: [pill.insetBy(dx: 12, dy: 0)], bezels: [.init(frame: pill, opaque: false)])
                let read = Evidence.elements([Found(id: "pay", role: "button", label: label, frame: pill)], png: png, scale: 2, window: CGSize(width: 500, height: 200), drawings: drawings)[0]
                let (text, on) = (try XCTUnwrap(read.foreground, "\(read)"), try XCTUnwrap(read.background, "\(read)"))
                let drawn = TideHost.Pixels.contrast(try XCTUnwrap(UInt32(text.dropFirst(), radix: 16)), try XCTUnwrap(UInt32(on.dropFirst(), radix: 16)))
                XCTAssertEqual(drawn, TideHost.Pixels.contrast(tint, fill), accuracy: 0.3, "\(read)")
            }
        }
    }

    /// A drawing is a control's own when at least half of it is in the
    /// control: not one beside it that reaches into it.
    func testADrawingIsAControlsOwnWhenHalfOfItIsInIt() {
        let frame = CGRect(x: 0, y: 0, width: 100, height: 20)
        let (half, less, beside) = (CGRect(x: 80, y: 0, width: 40, height: 20), CGRect(x: 81, y: 0, width: 40, height: 20), CGRect(x: 200, y: 0, width: 40, height: 20))
        XCTAssertEqual(Evidence.own([half, less, beside], in: frame), [half])
    }

    /// What scrolls under words that do not scroll with it is not told, as
    /// the pixels there are theirs; the words over it are, and so is a row
    /// with a button of its own on it, or one the words are beside.
    func testTextScrolledUnderAnothersWordsCarriesNoColor() throws {
        let png = try EvidenceTests.png(width: 40, height: 20, red: CGRect(x: 10, y: 8, width: 8, height: 2))
        let (list, inner) = (NSObject(), NSObject())
        let (scroll, nested) = ([ObjectIdentifier(list)], [ObjectIdentifier(list), ObjectIdentifier(inner)])
        let row = Found(id: "row", role: "text", text: "Milk", frame: CGRect(x: 0, y: 4, width: 40, height: 12), scrolls: scroll)
        func inks(_ scrolls: [ObjectIdentifier], role: String = "text", at y: Double = 4) -> [String?] {
            let over = Found(id: "over", role: role, label: "Gone", text: "Gone", frame: CGRect(x: 5, y: y, width: 20, height: 10), scrolls: scrolls)
            return Evidence.elements([row, over], png: png, scale: 1, window: CGSize(width: 40, height: 20)).map(\.foreground)
        }
        XCTAssertEqual(inks([]), [nil, "#FF0000"], "a bar over the list")
        XCTAssertEqual(inks([ObjectIdentifier(inner)]), [nil, "#FF0000"], "words of another list")
        XCTAssertEqual(inks(scroll), ["#FF0000", "#FF0000"], "on the row")
        XCTAssertEqual(inks(nested), ["#FF0000", "#FF0000"], "on the row, scrolled in it")
        XCTAssertEqual(inks([], role: "container")[0], "#FF0000", "a container around it")
        XCTAssertEqual(inks([], at: 16)[0], "#FF0000", "under it")
    }

    /// What scrolls under a bar or its scroll edge, wholly or partly, is
    /// not told: the bar blurs and veils it (a conversation opened at its
    /// latest turn, a bubble under an iPhone's status bar, 1.09:1, an
    /// answer under a Mac's toolbar, 1.73:1, a 2026-12-19 QA trial). The
    /// bar's own words, which scroll with nothing, are; so is what scrolls
    /// below the bar.
    func testTextScrolledUnderABarOrItsFadeCarriesNoColor() throws {
        // A bar at y 12 to 30, faded up to the window's top; a red run on
        // white in each frame tried (the context draws from the foot up).
        let png = try EvidenceTests.png(width: 40, height: 80, red: CGRect(x: 10, y: 58, width: 8, height: 2))
        let window = CGSize(width: 40, height: 80)
        let scroll = [ObjectIdentifier(NSObject())]
        let bar = Found(role: "toolbar", frame: CGRect(x: 0, y: 12, width: 40, height: 18))
        func ink(_ frame: CGRect, scrolls: [ObjectIdentifier]) -> String? {
            Evidence.elements([Found(id: "t", role: "text", text: "Hi", frame: frame, scrolls: scrolls), bar], png: png, scale: 1, window: window)[0].foreground
        }
        let inBar = CGRect(x: 5, y: 14, width: 20, height: 14)
        XCTAssertEqual(ink(inBar, scrolls: []), "#FF0000", "the bar's own words")
        XCTAssertNil(ink(inBar, scrolls: scroll), "scrolled wholly under the bar")
        let redAbove = try EvidenceTests.png(width: 40, height: 80, red: CGRect(x: 10, y: 73, width: 8, height: 2))
        let above = Found(id: "t", role: "text", text: "Hi", frame: CGRect(x: 5, y: 1, width: 20, height: 10), scrolls: scroll)
        XCTAssertNil(Evidence.elements([above, bar], png: redAbove, scale: 1, window: window)[0].foreground, "scrolled wholly into the fade above it")
        let below = Found(id: "t", role: "text", text: "Hi", frame: CGRect(x: 5, y: 30, width: 20, height: 10), scrolls: scroll)
        let redBelow = try EvidenceTests.png(width: 40, height: 80, red: CGRect(x: 10, y: 44, width: 8, height: 2))
        XCTAssertEqual(Evidence.elements([below, bar], png: redBelow, scale: 1, window: window)[0].foreground, "#FF0000", "scrolled below the bar")
    }

    /// What iOS's scroll edge blurs under the status bar, with no bar in the
    /// evidence, is not told either: black on white there read #F8F8F7 on
    /// #CFCFCF, 1.46:1 (a QA trial of 0.1.220, iPad). The same words where
    /// the app hides the effect, whose view stays, clear, or that scroll in
    /// nothing, drawn over it, are; so are those below the edge.
    @MainActor
    func testTextScrolledUnderTheStatusBarsScrollEdgeCarriesNoColor() throws {
        final class ScrollEdgeEffectView: NSObject, CALayerDelegate {}
        let view = ScrollEdgeEffectView(), window = CGSize(width: 1032, height: 1376)
        let (root, effect, group, pocket) = (CALayer(), CALayer(), CALayer(), CALayer())
        root.frame = CGRect(origin: .zero, size: window)
        effect.delegate = view
        for layer in [effect, group] { layer.frame = CGRect(x: 0, y: 0, width: 1032, height: 72) }
        pocket.frame = CGRect(x: 0, y: 0, width: 1032, height: 32)
        pocket.name = "Pocket"
        root.sublayers = [effect]
        effect.sublayers = [group]
        group.sublayers = [pocket]
        func ink(y: Double, hidden: Bool = false, scrolls: [ObjectIdentifier] = [ObjectIdentifier(NSObject())]) throws -> String? {
            effect.opacity = hidden ? 0 : 1
            let line = Found(role: "text", text: "Line 5 of a long letter", frame: CGRect(x: 435.5, y: y, width: 161, height: 20.5), scrolls: scrolls)
            // The context draws from the foot up.
            let png = try EvidenceTests.png(width: 1032, height: 1376, ink: CGColor(srgbRed: 248 / 255, green: 248 / 255, blue: 247 / 255, alpha: 1),
                                            in: CGRect(x: 450, y: 1376 - y - 14, width: 100, height: 4), on: CGColor(srgbRed: 207 / 255, green: 207 / 255, blue: 207 / 255, alpha: 1))
            return Evidence.elements([line], png: png, scale: 1, window: window, drawings: Drawings(under: root))[0].foreground
        }
        XCTAssertNil(try ink(y: 0.5), "blurred")
        XCTAssertNil(try ink(y: 25), "in part")
        XCTAssertEqual(try ink(y: 0.5, hidden: true), "#F8F8F7", "the effect hidden")
        XCTAssertEqual(try ink(y: 0.5, scrolls: []), "#F8F8F7", "drawn over it")
        XCTAssertEqual(try ink(y: 45), "#F8F8F7", "below it")
    }

    /// One window has one title: the text in its toolbar that scrolls with
    /// nothing, not an answer scrolled under it (a 2026-12-19 QA trial read
    /// one as a second `navigation-title`).
    func testOnlyTheToolbarsOwnTextIsTheWindowsTitle() {
        let bar = Found(role: "toolbar", frame: CGRect(x: 0, y: 0, width: 880, height: 52))
        let title = Found(role: "text", text: "Grandma", frame: CGRect(x: 80, y: 16, width: 60, height: 20))
        let answer = Found(role: "text", text: "Mohinga at a stall", frame: CGRect(x: 187.5, y: 16, width: 479, height: 36), scrolls: [ObjectIdentifier(NSObject())])
        let below = Found(role: "text", text: "Later", frame: CGRect(x: 187.5, y: 60, width: 479, height: 36))
        let titled = Evidence.titled([bar, title, answer, below])
        XCTAssertEqual(titled.map(\.id), [nil, "navigation-title", nil, nil])
        XCTAssertEqual(titled.map(\.heading), [false, true, false, false])
    }

    /// A container's fill is read where no bar's scroll edge effect fades
    /// it, from the bar to the window's nearer edge: none of one wholly
    /// there, its own of one that comes out of it or lies in the open.
    func testAContainerABarFadesCarriesNoFill() throws {
        // White down to y 12, a bar at 12 to 16 and red from there on
        // (the context draws from the foot up).
        let png = try EvidenceTests.png(width: 10, height: 40, red: CGRect(x: 0, y: 0, width: 10, height: 24))
        func fill(_ y: Double, _ height: Double, bar: Double? = 12) -> String? {
            let section = Found(role: "container", frame: CGRect(x: 1, y: y, width: 8, height: height))
            let bars = bar.map { [Found(role: "toolbar", frame: CGRect(x: 0, y: $0, width: 10, height: 4))] } ?? []
            return Evidence.elements([section] + bars, png: png, scale: 1, window: CGSize(width: 10, height: 40))[0].background
        }
        XCTAssertNil(fill(-4, 12), "above the bar, past the window's top")
        XCTAssertNil(fill(2, 13), "down to under the bar")
        XCTAssertEqual(fill(2, 18), "#FF0000", "most of it faded, the rest in the open")
        XCTAssertEqual(fill(20, 8), "#FF0000", "in the open")
        XCTAssertEqual(fill(-4, 12, bar: nil), "#FFFFFF", "no bar")
        XCTAssertNil(fill(34, 10, bar: 30), "below a bar at the foot")
        XCTAssertEqual(fill(2, 8, bar: 30), "#FFFFFF", "above a bar at the foot")
    }

    /// A half-height sheet's bar, in the window's lower half, fades what
    /// scrolls up to the sheet's top and not down to the window's foot: the
    /// sheet has the color it shows below the bar, a token's or not, though
    /// a picture scrolled under the bar leaves only its corners above it. It
    /// is its bar's though it starts a rounding error inside it, as iOS lays
    /// one out right to left.
    func testASheetsBarFadesToTheSheetsOwnTop() throws {
        let sheet = CGRect(x: CGFloat(100).nextUp, y: 110, width: 300, height: 90)
        let found = [
            Found(role: "container", frame: sheet), Found(role: "toolbar", frame: CGRect(x: 100, y: 120, width: 300, height: 20)),
            Found(role: "image", label: "Cones", frame: CGRect(x: 115, y: 60, width: 270, height: 70), port: sheet),
        ]
        for (ground, color) in [("#F2F2F7", NSColor(deviceRed: 242 / 255, green: 242 / 255, blue: 247 / 255, alpha: 1)), ("#663399", NSColor(deviceRed: 0.4, green: 0.2, blue: 0.6, alpha: 1))] {
            let png = try EvidenceTests.png(drawing: [], on: (color, sheet), rounded: 35, ground: .brown)
            XCTAssertEqual(Evidence.elements(found, png: png, scale: 2, window: CGSize(width: 500, height: 200))[0].background, ground)
        }
    }

    /// Where a picture and a row leave a sheet little but its round corners
    /// to read, what shows outside them is none of its color.
    func testWhatASheetsRoundCornersShowIsNoneOfItsColor() throws {
        let sheet = CGRect(x: 100, y: 110, width: 300, height: 90)
        let png = try EvidenceTests.png(drawing: [], on: (NSColor(deviceRed: 0.4, green: 0.2, blue: 0.6, alpha: 1), sheet), rounded: 35, ground: .brown)
        func background(radius: CGFloat) -> String? {
            let found = [
                Found(role: "container", frame: sheet, radius: radius), Found(role: "image", label: "Cones", frame: CGRect(x: 115, y: 60, width: 270, height: 70), port: sheet),
                Found(role: "container", frame: CGRect(x: 100, y: 130, width: 300, height: 70)),
            ]
            return Evidence.elements(found, png: png, scale: 2, window: CGSize(width: 500, height: 200))[0].background
        }
        XCTAssertEqual(background(radius: 0), "#996633", "the screen behind it")
        XCTAssertEqual(background(radius: 35), "#663399")
    }

    /// A pane's container that runs under a sidebar has the color the pane
    /// shows beside it, though the sidebar's covers more of it; one of the
    /// sidebar's own, past the window's foot, has the sidebar's.
    func testAPanesContainerUnderASidebarHasTheColorShownBesideIt() throws {
        // The sidebar's red over the left 6 of 10 points, the pane's white.
        let png = try EvidenceTests.png(width: 10, height: 20, red: CGRect(x: 0, y: 0, width: 6, height: 20))
        func fill(_ frame: CGRect) -> String? {
            let found = [Found(role: "container", frame: frame), Found(role: "sidebar", frame: CGRect(x: 0, y: 0, width: 6, height: 20))]
            return Evidence.elements(found, png: png, scale: 1, window: CGSize(width: 10, height: 20))[0].background
        }
        XCTAssertEqual(fill(CGRect(x: 0, y: 10, width: 10, height: 10)), "#FFFFFF", "the pane's")
        XCTAssertEqual(fill(CGRect(x: 0, y: 10, width: 6, height: 15)), "#FF0000", "the sidebar's")
    }

    /// A container's fill is none of the pictures drawn in it, a button's
    /// `Canvas` as an image's, however much of it they cover; one that
    /// covers all of it leaves it none: a labelled `Canvas` a row holds
    /// alone is the subject's drawing, not the row's fill.
    func testAContainersFillIsNoneOfThePicturesInIt() throws {
        // A red picture over the left 6 of 10 points of a white pane.
        let picture = CGRect(x: 0, y: 0, width: 6, height: 20)
        let png = try EvidenceTests.png(width: 10, height: 20, red: picture)
        func fill(_ frame: CGRect) -> String? {
            let found = [Found(role: "container", frame: frame), Found(role: "button", label: "Block 1", frame: picture)]
            return Evidence.elements(found, png: png, scale: 1, window: CGSize(width: 10, height: 20), drawings: Drawings(pictures: [picture]))[0].background
        }
        XCTAssertEqual(fill(CGRect(x: 0, y: 0, width: 10, height: 20)), "#FFFFFF")
        XCTAssertNil(fill(picture), "all picture")
    }

    /// Nor of one behind it that runs past it: only what it shows beside
    /// that is read, and the app's own fill, from side to side, drawn after
    /// the picture over most of what is in it. A fill drawn before it, one
    /// that lets it through, a strip and a card on it leave it a picture.
    func testAContainersFillIsNoneOfAPictureBehindIt() throws {
        // A picture's red over the left 6 of 10 points of a white pane.
        let png = try EvidenceTests.png(width: 10, height: 20, red: CGRect(x: 0, y: 0, width: 6, height: 20))
        let picture = CGRect(x: -4, y: -5, width: 10, height: 30), over = CGRect(x: 0, y: 5, width: 6, height: 10)
        func read(_ frame: CGRect, _ fill: CGRect? = nil, over: Int = 1, opaque: Bool = true) -> String? {
            Evidence.elements([Found(role: "container", frame: frame)], png: png, scale: 1, window: CGSize(width: 10, height: 20), drawings: Drawings(
                pictures: [picture], fills: fill.map { [.init(frame: $0, over: over, opaque: opaque)] } ?? []))[0].background
        }
        XCTAssertNil(read(over), "all picture")
        XCTAssertEqual(read(CGRect(x: 0, y: 5, width: 10, height: 10)), "#FFFFFF", "beside it")
        XCTAssertEqual(read(over, over), "#FF0000", "the app's fill")
        XCTAssertEqual(read(over, CGRect(x: -4, y: 5, width: 14, height: 6)), "#FF0000", "over most of it")
        XCTAssertNil(read(over, over, over: 0), "a fill under the picture")
        XCTAssertNil(read(over, over, opaque: false), "a fill it shows through")
        XCTAssertNil(read(over, CGRect(x: 0, y: 5, width: 6, height: 4)), "a strip")
        XCTAssertNil(read(over, CGRect(x: 1, y: 5, width: 4, height: 10)), "a card")
    }

    /// What shows past the end of a drawing the container stands on, from
    /// side to side over most of it with words on it, is no fill; past a
    /// picture over its caption, or a lower one, it is the card's.
    func testWhatShowsPastTheDrawingAContainerStandsOnIsNoFill() throws {
        let png = try EvidenceTests.png(width: 10, height: 20, red: .zero)
        func read(_ picture: CGRect, words: CGRect) -> String? {
            Evidence.elements([Found(role: "container", frame: CGRect(x: 0, y: 0, width: 10, height: 20))], png: png, scale: 1,
                              window: CGSize(width: 10, height: 20), drawings: Drawings(pictures: [picture], words: [words]))[0].background
        }
        let most = CGRect(x: 0, y: 0, width: 10, height: 14), on = CGRect(x: 2, y: 2, width: 6, height: 3)
        XCTAssertNil(read(most, words: on), "words on it")
        XCTAssertNil(read(most.insetBy(dx: -4, dy: 0), words: on), "it runs past the sides")
        XCTAssertEqual(read(most, words: CGRect(x: 2, y: 15, width: 6, height: 3)), "#FFFFFF", "a caption under it")
        XCTAssertEqual(read(CGRect(x: 0, y: 0, width: 10, height: 9), words: on), "#FFFFFF", "over less than half")
        XCTAssertEqual(read(CGRect(x: 0, y: 0, width: 9, height: 14), words: on), "#FFFFFF", "short of a side")
    }

    /// A container with less than 3 points left in the open carries no fill:
    /// what is left may be all separator, drawn here in red, as under a row
    /// whose foot is 0.5 pt past the bar's at 2x. One with a row's height
    /// there has its own.
    func testAStripNoThickerThanASeparatorIsNoFill() throws {
        // 20 by 40 points at 2x, a bar from y 12 to 16, and a separator
        // from y 16 to 17 (the context draws from the foot up).
        let png = try EvidenceTests.png(width: 40, height: 80, red: CGRect(x: 0, y: 46, width: 40, height: 2))
        func fill(_ frame: CGRect, beside others: [Found] = []) -> String? {
            let bar = Found(role: "toolbar", frame: CGRect(x: 0, y: 12, width: 20, height: 4))
            return Evidence.elements([Found(role: "container", frame: frame), bar] + others, png: png, scale: 2, window: CGSize(width: 20, height: 40))[0].background
        }
        func section(to foot: Double) -> CGRect { CGRect(x: 2, y: 2, width: 16, height: foot - 2) }
        XCTAssertNil(fill(section(to: 16.5)), "half a point past the bar")
        XCTAssertNil(fill(section(to: 16.6)), "a little more, its frame rounded to half a point")
        XCTAssertNil(fill(section(to: 18.5)), "a separator, its edge and a half")
        XCTAssertEqual(fill(section(to: 19)), "#FFFFFF", "3 points past the bar")
        XCTAssertEqual(fill(section(to: 36)), "#FFFFFF", "a row's height past the bar")
        XCTAssertNil(fill(CGRect(x: 2, y: 38, width: 16, height: 20)), "cut by the window's edge")
        let row = Found(role: "container", frame: CGRect(x: 4, y: 20, width: 14, height: 10))
        XCTAssertNil(fill(CGRect(x: 2, y: 20, width: 16, height: 10), beside: [row]), "a strip beside a container in it")
        XCTAssertEqual(fill(CGRect(x: 2, y: 20, width: 16, height: 14), beside: [row]), "#FFFFFF", "below a container in it")
    }

    /// The font of a label of several: the smallest, and of one size the
    /// lighter, as contrast asks the most of it.
    func testALabelsFontIsItsSmallestAndLightest() {
        XCTAssertEqual(TextFont(name: ".SFNS-Semibold", points: 13).weight, "semibold")
        XCTAssertEqual(TextFont(name: "Avenir-UltraLight", points: 13).weight, "ultralight")
        XCTAssertEqual(TextFont(name: "Georgia", points: 13).weight, "regular")
        let (title, bold, small) = (TextFont(name: "A", points: 17), TextFont(name: "A-Bold", points: 13), TextFont(name: "A", points: 13))
        XCTAssertEqual(TextFont.least([title, bold, small]), small)
        XCTAssertEqual(TextFont.least([title, small, bold]), small)
        XCTAssertEqual(TextFont.least([bold, title]), bold, "a bold run smaller than a regular one")
        XCTAssertNil(TextFont.least([]))
    }

    /// A label is set in one font when each text it joins is, whatever its
    /// runs: one text, or several of the same font, is; a year in footnote
    /// semibold beside an answer in body is not.
    @MainActor
    func testALabelIsSetInOneFontWhenEachOfItsTextsIs() {
        func text(_ string: String, _ font: NSFont) -> NSAttributedString { NSAttributedString(string: string, attributes: [.font: font]) }
        func joined(_ texts: NSAttributedString...) -> NSAttributedString {
            let label = NSMutableAttributedString()
            for (index, piece) in texts.enumerated() {
                if index > 0 { label.append(NSAttributedString(string: ", ")) }
                label.append(piece)
            }
            return label
        }
        let (body, year) = (NSFont.systemFont(ofSize: 13), NSFont.systemFont(ofSize: 10, weight: .semibold))
        XCTAssertTrue(Canvas.oneFont(text("At the Victoria Hall dance", body)), "one text")
        XCTAssertTrue(Canvas.oneFont(joined(text("How did you meet?", body), text("At the dance", body))), "two texts of one font")
        XCTAssertFalse(Canvas.oneFont(joined(text("1969", year), text("At the dance", body))), "a year beside an answer")
    }

    /// A Mac label's font is the one most of its words are set in: a turn's
    /// 13 pt answer, not its 10 pt year. Where that one is large text and a
    /// smaller one is not, the smaller's, as its contrast asks more
    /// (AD-075); of as many words, the least.
    func testAMacLabelsFontIsTheOneMostOfItsWordsAreSetIn() {
        let (body, year, question) = (TextFont(name: ".SFNS-Regular", points: 13), TextFont(name: ".SFNS-Semibold", points: 10), TextFont(name: ".SFNS-Regular", points: 11))
        XCTAssertEqual(TextFont.most([(question, 25), (year, 4), (body, 160)]), body)
        XCTAssertEqual(TextFont.most([(body, 10), (year, 4), (body, 10), (question, 18)]), body, "runs of one font together")
        XCTAssertEqual(TextFont.most([(body, 10), (year, 10)]), year)
        let (title, heading) = (TextFont(name: ".SFNS-Regular", points: 20), TextFont(name: ".SFNS-Bold", points: 13))
        XCTAssertEqual(TextFont.most([(title, 40), (question, 12)]), question, "large text over a small caption")
        XCTAssertEqual(TextFont.most([(heading, 40), (year, 12)]), year, "bold text over a semibold caption")
        XCTAssertEqual(TextFont.most([(title, 40), (heading, 12)]), title, "large text all of it")
        XCTAssertNil(TextFont.most([]))
    }

    /// When two colors cover as much of an area, the background is the
    /// lower `#RRGGBB` of the two, the same whichever is drawn first.
    func testATieOfColorsAnswersTheLowerOne() throws {
        for colors: [UInt32] in [[0x2040A0, 0xC08020], [0xC08020, 0x2040A0]] {
            let pixels = try XCTUnwrap(TideHost.Pixels(try EvidenceTests.png(colors), scale: 1))
            XCTAssertEqual(pixels.dominant(in: CGRect(x: 0, y: 0, width: 2, height: 1), excluding: []), "#2040A0", "\(colors)")
        }
    }

    /// A white PNG `width` by `height`, opaque, with `red` filled red.
    static func png(width: Int, height: Int, red: CGRect) throws -> Data {
        try png(width: width, height: height, ink: CGColor(srgbRed: 1, green: 0, blue: 0, alpha: 1), in: red, on: CGColor(srgbRed: 1, green: 1, blue: 1, alpha: 1))
    }

    /// `ink` filling `run` on `ground`, a frame of `width` by `height` pixels.
    static func png(width: Int, height: Int, ink: CGColor, in run: CGRect, on ground: CGColor) throws -> Data {
        try png(width: width, height: height, runs: [(ink, run)], on: ground)
    }

    /// Each of `runs` filled with its color, in their order, on `ground`.
    static func png(width: Int, height: Int, runs: [(CGColor, CGRect)], on ground: CGColor) throws -> Data {
        let context = try XCTUnwrap(CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        context.setFillColor(ground)
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
        for (ink, run) in runs {
            context.setFillColor(ink)
            context.fill(run)
        }
        let data = NSMutableData()
        let destination = try XCTUnwrap(CGImageDestinationCreateWithData(data, UTType.png.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(destination, try XCTUnwrap(context.makeImage()), nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
        return data as Data
    }

    /// `text` drawn at `frame`'s top left on white, a 500 by 200 pt window
    /// at 2x.
    static func png(drawing text: NSAttributedString, in frame: CGRect) throws -> Data {
        try png(drawing: [(text, frame)], on: nil)
    }

    /// Each text drawn at its frame's top left on `ground`, over `fill`'s
    /// color in its rect, its corners `rounded` and its edges smoothed, a
    /// 500 by 200 pt window at 2x.
    static func png(drawing texts: [(NSAttributedString, CGRect)], on fill: (NSColor, CGRect)?, rounded: CGFloat = 0, ground: NSColor = .white) throws -> Data {
        let bitmap = try XCTUnwrap(NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: 1000, pixelsHigh: 400, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
        ))
        bitmap.size = NSSize(width: 500, height: 200)
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
        ground.setFill()
        NSRect(x: 0, y: 0, width: 500, height: 200).fill()
        if let (color, rect) = fill {
            color.setFill()
            let flipped = NSRect(x: rect.minX, y: 200 - rect.maxY, width: rect.width, height: rect.height)
            if rounded > 0 { NSBezierPath(roundedRect: flipped, xRadius: rounded, yRadius: rounded).fill() } else { flipped.fill() }
        }
        for (text, frame) in texts { text.draw(at: NSPoint(x: frame.minX, y: 200 - frame.minY - text.size().height)) }
        return try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
    }

    /// A red run in the middle row of a white frame: the rect over it shows
    /// red, each of its points read where it lies, not elsewhere in the frame.
    func testARectShowsTheColorOfItsOwnPoints() throws {
        let run = CGRect(x: 1, y: 1, width: 2, height: 1)
        let pixels = try XCTUnwrap(TideHost.Pixels(try EvidenceTests.png(width: 4, height: 3, red: run), scale: 1))
        XCTAssertEqual(pixels.dominant(in: run, excluding: []), "#FF0000")
        XCTAssertEqual(pixels.saturatedShare(in: run, outside: []), 1)
        XCTAssertEqual(pixels.dominant(in: CGRect(x: 0, y: 0, width: 4, height: 3), excluding: []), "#FFFFFF")
    }

    /// At 2x a point is read at twice its place in pixels: the last of four
    /// pixels, drawn alone, is drawn at 1.5 pt and nowhere left of 0.5 pt.
    func testAPointIsReadAtItsPlaceInPixelsOfTheScale() throws {
        let pixels = try XCTUnwrap(TideHost.Pixels(try EvidenceTests.png([nil, nil, nil, 0xFF0000]), scale: 2))
        XCTAssertTrue(pixels.drawn(at: CGPoint(x: 1.5, y: 0.25)))
        XCTAssertFalse(pixels.drawn(at: CGPoint(x: 0.25, y: 0.25)))
    }

    func testATextFieldCarriesItsInputsTextAndATextItsLabel() {
        XCTAssertEqual(Evidence.text(role: "text_field", input: "typed", label: "Name"), "typed")
        XCTAssertNil(Evidence.text(role: "text_field", input: nil, label: "Name"))
        XCTAssertEqual(Evidence.text(role: "text", input: "typed", label: "Hello"), "Hello")
        XCTAssertNil(Evidence.text(role: "button", input: "typed", label: "OK"))
    }

    /// An unnamed stock control within a named control of its role is that
    /// control's part, named as it is, by the smallest such control that is
    /// no part itself; a named one, one of another role and one no control
    /// holds keep what they are.
    func testAnUnnamedStockControlIsAPartOfTheSmallestNamedControlHoldingIt() {
        func rect(_ x: Double, _ width: Double) -> CGRect { CGRect(x: x, y: 0, width: width, height: 10) }
        var found = [
            Found(id: nil, role: "toggle", label: "Settings", frame: rect(0, 400)),
            Found(id: nil, role: "toggle", label: "Sara", frame: rect(0, 200)),
            Found(id: nil, role: "toggle", label: nil, frame: rect(150, 40)),
            Found(id: nil, role: "toggle", label: "Own", frame: rect(100, 40)),
            Found(id: nil, role: "toggle", label: "Elsewhere", frame: rect(500, 100)),
            Found(id: nil, role: "toggle", label: nil, frame: rect(550, 40)),
            Found(id: nil, role: "slider", label: nil, frame: rect(10, 40)),
            Found(id: nil, role: "toggle", label: nil, frame: rect(900, 40)),
        ]
        Evidence.nameParts(&found, stock: [2, 3, 5, 6, 7])
        XCTAssertEqual(found.map(\.label), ["Settings", "Sara", "Sara", "Own", "Elsewhere", "Elsewhere", nil, nil])
        XCTAssertEqual(found.map(\.part), [false, false, true, false, false, true, false, false])
        // A part lends no name: a switch within one is left unnamed.
        var nested = [
            Found(id: nil, role: "toggle", label: "Row", frame: rect(0, 200), part: true),
            Found(id: nil, role: "toggle", label: nil, frame: rect(150, 40)),
        ]
        Evidence.nameParts(&nested, stock: [1])
        XCTAssertEqual(nested.map(\.label), ["Row", nil])
        XCTAssertEqual(nested.map(\.part), [true, false])
    }

    /// The element a selectable `Text` adds on iOS, its words as its value,
    /// no label and nothing drawn of its own, is the text's: one `text`, no
    /// `progress` (a 2026-12-21 QA trial read the starter's note as both).
    /// A `progress` that draws an indicator, has a label or says other
    /// words, or lies outside the text, stays.
    func testASelectableTextsValueIsThatTextAndNoProgress() {
        let note = "Cool mornings and steady breeze."
        let text = Found(id: "detail.note", role: "text", label: note, text: note, frame: CGRect(x: 16, y: 384, width: 361, height: 72))
        let inside = CGRect(x: 36, y: 399, width: 315, height: 42)
        let echo = Found(id: nil, role: "progress", value: note, frame: inside)
        let kept = [
            Found(id: "bar", role: "progress", value: note, frame: inside, indicator: inside),
            Found(id: "named", role: "progress", label: "Copying", value: note, frame: inside),
            Found(id: "other", role: "progress", value: "40%", frame: inside),
            Found(id: "apart", role: "progress", value: note, frame: CGRect(x: 0, y: 600, width: 100, height: 20)),
        ]
        XCTAssertEqual(Evidence.withoutSelectionEchoes([echo, text] + kept).map { $0.id ?? "-" }, ["detail.note", "bar", "named", "other", "apart"])
        XCTAssertEqual(Evidence.withoutSelectionEchoes([text, echo]).map(\.role), ["text"])
    }

    func testAPrimaryColumnIsASidebarOnlyWhenShownNarrowerThanTheWindow() {
        let window = CGRect(x: 0, y: 0, width: 1000, height: 700)
        XCTAssertEqual(
            Evidence.column(CGRect(x: 0, y: -20, width: 320, height: 800), in: window),
            CGRect(x: 0, y: 0, width: 320, height: 700)
        )
        XCTAssertNil(Evidence.column(CGRect(x: 0, y: 0, width: 1000, height: 700), in: window))
        XCTAssertNil(Evidence.column(CGRect(x: -330, y: 0, width: 320, height: 700), in: window))
    }

    func testAControlIsTouchedAsFarAsItActsWithinTheWindowWhenThatIsAPointMoreThanDrawn() {
        let window = CGRect(x: 0, y: 0, width: 200, height: 100)
        let drawn = CGRect(x: 80, y: 40, width: 40, height: 20)
        func touched(_ area: CGRect) -> CGRect? { Evidence.touched(drawn, in: window, acts: area.contains) }
        // Each side its own reach, to the whole point.
        XCTAssertEqual(
            touched(CGRect(x: 70, y: 35, width: 55.5, height: 32.5)),
            CGRect(x: 70, y: 35, width: 55, height: 32)
        )
        XCTAssertEqual(touched(drawn.insetBy(dx: -1, dy: 0)), CGRect(x: 79, y: 40, width: 42, height: 20), "wider alone")
        XCTAssertEqual(touched(drawn.insetBy(dx: 0, dy: -1)), CGRect(x: 80, y: 39, width: 40, height: 22), "taller alone")
        XCTAssertNil(touched(drawn), "no more than drawn")
        XCTAssertNil(touched(.null), "acting nowhere")
        XCTAssertEqual(touched(.infinite), CGRect(x: 0, y: 0, width: 200, height: 100), "ended by the window")
    }

    func testOnlyANavigationBarsOwnHeadingWithoutAnIdentifierIsTheNavigationTitle() {
        func id(_ given: String? = nil, role: String = "text", heading: Bool = true, bar: Bool = false, in holders: [String] = []) -> String? {
            Evidence.id(given, role: role, title: Evidence.isTitle(role: role, heading: heading, bar: bar, holders: holders))
        }
        let large = "_UINavigationBarLargeTitleView"
        XCTAssertEqual(id(bar: true), "navigation-title")
        XCTAssertEqual(id(in: [large, "UpdateCoalescingCollectionView"]), "navigation-title", "the large title, outside the bar")
        XCTAssertEqual(id("items.title", bar: true), "items.title")
        XCTAssertNil(id(), "a section's header, in no view")
        XCTAssertNil(id(in: ["UIView"]), "a section's header")
        XCTAssertNil(id(heading: false, bar: true), "text in the bar that is no heading")
        XCTAssertNil(id(heading: false, in: [large]))
        XCTAssertNil(id(role: "button", bar: true), "a bar's button read as a heading")
        XCTAssertEqual(id("items.add", role: "button", heading: false), "items.add")
        XCTAssertNil(id("BackButton", role: "back", heading: false, bar: true), "the system's")
    }

    /// Folded, an iPhone Duo draws a large title in its navigation bar, in
    /// the bar's title control, as text with no header trait, where the
    /// inline title in that control carries it (iOS 27.2): it is the bar's
    /// title, a heading, as the 6.3-inch iPhone's large title is.
    func testTheTitleAFoldedIPhoneDuoDrawsInItsBarIsTheNavigationTitle() {
        let control = ["_UIIntrinsicContentSizeInvalidationForwardingWrapperView", "_UINavigationBarTitleControl", "HostedViewWrapper"]
        XCTAssertTrue(Evidence.isTitle(role: "text", heading: false, bar: true, holders: control))
        XCTAssertTrue(Evidence.isTitle(role: "text", heading: true, bar: true, holders: control), "inline")
        XCTAssertFalse(Evidence.isTitle(role: "button", heading: false, bar: true, holders: control))
        XCTAssertFalse(Evidence.isTitle(role: "text", heading: false, bar: true, holders: ["HostedViewWrapper"]), "other text in the bar")
        XCTAssertEqual(Evidence.id(nil, role: "text", title: true), "navigation-title")
    }

    /// The back button in a navigation bar is the bar's own element, a
    /// button; on a folded iPhone Duo's side bar, outside any navigation
    /// bar, the view UIKit draws it as, which has no button trait
    /// (iOS 27.2). That view in a navigation bar is not read twice.
    func testTheBackButtonIsReadInTheNavigationBarAndOnTheSideBar() {
        XCTAssertTrue(Evidence.isBack("BackButton", bar: true, button: true))
        XCTAssertTrue(Evidence.isBack("chevron.backward", bar: true, button: true))
        XCTAssertFalse(Evidence.isBack("BackButton", bar: true, button: false), "the view under the bar's own element")
        XCTAssertTrue(Evidence.isBack("BackButton", bar: false, button: false), "on the side bar")
        XCTAssertFalse(Evidence.isBack("chevron.backward", bar: false, button: false), "the chevron's picture in it")
        XCTAssertFalse(Evidence.isBack("detail.delete", bar: false, button: true))
        XCTAssertFalse(Evidence.isBack(nil, bar: true, button: true))
    }

    /// A bar's controls and the back button, in a bar or on the side bar,
    /// have their touch area measured; a control elsewhere has not.
    func testTheTouchAreaIsMeasuredInABarAndOfTheBackButton() {
        XCTAssertTrue(Evidence.measuresHit(bar: true, role: "button"))
        XCTAssertTrue(Evidence.measuresHit(bar: false, role: "back"), "on a folded iPhone Duo's side bar")
        XCTAssertFalse(Evidence.measuresHit(bar: false, role: "button"))
    }

    func testOnlyAnIPadsSimulatedCaptureSaysWhatItsSidebarsGlassLacks() {
        func glass(_ platform: String) -> [Bool] {
            Evidence.simulatorLacks(Variant("v", platform: platform, width: 393, height: 852), screen: CGSize(width: 393, height: 852)).map { $0.contains("Liquid Glass") }
        }
        XCTAssertEqual(glass("iPad"), [false, true])
        XCTAssertEqual(glass("iPhone"), [false])
    }

    /// iPhone Duo's inner display is drawn on the inner display, unfolded,
    /// and says nothing of it; only when its simulator could not unfold, on
    /// a screen not its own, does it say it is a window on the outer one.
    func testAnIPhoneDuoSaysItWasNotUnfoldedOnlyOnAScreenNotItsOwn() {
        func unfolded(_ width: Double, _ height: Double, on screen: CGSize) -> [String] {
            Evidence.simulatorLacks(Variant("v", platform: "iPhone Duo", width: width, height: height), screen: screen).filter { $0.contains("not unfolded") }
        }
        XCTAssertEqual(unfolded(466, 678, on: CGSize(width: 466, height: 678)), [], "the outer display draws folded as the device does")
        XCTAssertEqual(unfolded(669, 951, on: CGSize(width: 669, height: 951)), [], "unfolded, the inner display is its own")
        let window = unfolded(669, 951, on: CGSize(width: 466, height: 678))
        XCTAssertEqual(window.count, 1)
        XCTAssertTrue(window[0].contains("669×951 window at regular width"), window[0])
        XCTAssertTrue(Variant("v", platform: "iPhone Duo", width: 669, height: 951).regularWidth)
        XCTAssertFalse(Variant("v", platform: "iPhone Duo", width: 466, height: 678).regularWidth)
        XCTAssertFalse(Variant("v", platform: "iPhone", width: 669, height: 951).regularWidth, "an iPhone is compact at any size")
        XCTAssertTrue(Variant("v", platform: "iPhone Duo", width: 669, height: 951).phone)
    }

    func testContainersAreTheControllersViewScrollViewsThatAreNoTextViewAndCells() {
        func container(_ controllersView: Bool = false, scroll: Bool = false, text: Bool = false, cell: Bool = false) -> Bool {
            Evidence.isContainer(controllersView: controllersView, scrollView: scroll, textView: text, cell: cell)
        }
        XCTAssertTrue(container(true))
        XCTAssertTrue(container(scroll: true))
        XCTAssertTrue(container(cell: true))
        XCTAssertFalse(container(scroll: true, text: true))
        XCTAssertFalse(container())
    }
}

/// A split group whose accessibility elements are made here, as the Mac
/// canvas reads a window's: panes as given, the first `width` wide.
private final class SplitGroup: NSView {
    var panes: [NSAccessibilityElement] = []
    override func isAccessibilityElement() -> Bool { true }
    override func accessibilityRole() -> NSAccessibility.Role? { .splitGroup }
    override func accessibilityChildren() -> [Any]? { panes }
}

/// What the Mac canvas reads as a sidebar, on a window of its own.
@MainActor
final class MacCanvasSidebarTests: XCTestCase {
    /// The sidebars `found` reads of a split group of `roles`, its first
    /// pane a quarter of the window wide.
    func sidebars(_ roles: [NSAccessibility.Role]) -> [CGRect] {
        _ = NSApplication.shared
        let canvas = Canvas(Variant("mac-light", platform: "Mac", width: 800, height: 600), whole: false)
        let group = SplitGroup(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
        canvas.window.contentView = group
        let scene = canvas.window.frame
        group.panes = roles.enumerated().map { n, role in
            NSAccessibilityElement.element(withRole: role, frame: NSRect(x: scene.minX + CGFloat(n) * 200, y: scene.minY, width: 200, height: scene.height),
                                           label: nil, parent: group) as! NSAccessibilityElement
        }
        return canvas.found().filter { $0.role == "sidebar" }.map(\.frame)
    }

    /// The first pane is a sidebar only beside a splitter: panes side by
    /// side with none between them are one view's columns.
    func testASplitGroupsFirstPaneIsASidebarOnlyBesideASplitter() {
        XCTAssertEqual(sidebars([.group, .splitter, .group]).map(\.width), [200])
        XCTAssertEqual(sidebars([.group, .group]), [])
    }
}

/// The color and size of the text a Mac canvas draws, on a window of its own.
@MainActor
final class MacCanvasInkTests: XCTestCase {
    /// The elements of a capture of `view`, its buttons' labels each needing
    /// `needs` on one line, as iOS alone reads them.
    /// Of `turned`, once a step has turned `view` into it, where one is given.
    func elements<Drawn: View>(_ view: Drawn, turned: Drawn? = nil, dark: Bool = false, height: Double = 300, needs: CGFloat? = nil, locale: String = "en_US") throws -> [Element] {
        _ = NSApplication.shared
        Accessibility.enable()
        let variant = Variant("mac", platform: "Mac", width: 400, height: height, dark: dark, locale: locale)
        let canvas = Canvas(variant, whole: false)
        defer { canvas.close() }
        func root(_ view: Drawn) -> some View {
            view.frame(maxWidth: .infinity, maxHeight: .infinity).background(dark ? Color.black : .white).variant(variant)
        }
        let hosting = NSHostingView(rootView: root(view))
        canvas.place(hosting)
        if let turned {
            hosting.rootView = root(turned)
            canvas.turn()
        }
        var found = canvas.found()
        for index in found.indices where found[index].role == "button" { found[index].needs = needs }
        return Evidence.elements(found, png: try canvas.png().png, scale: 2, window: canvas.size, drawings: canvas.drawings)
    }

    /// The contrast of an element's text on what it is drawn on.
    func contrast(_ element: Element?) -> Double {
        func rgb(_ hex: String?) -> UInt32 { UInt32((hex ?? "").dropFirst(), radix: 16) ?? 0 }
        return TideHost.Pixels.contrast(rgb(element?.foreground), rgb(element?.background))
    }

    /// A row's texts are each judged in the box SwiftUI draws it in, not in
    /// another's: dutar's sidebar row `item-9` (a 2026-12-20 QA trial, iPad
    /// at large, ug), a name over a grey line wrapped at a space, read
    /// broken as its name, "نۇرمۇھەممەدنىڭ" 113 pt wide, fitted the grey
    /// line's box, narrower and as tall as the name wrapped in it. The name
    /// drawn in a box of its own narrower than that word still is.
    func testARowsNameIsNotJudgedInTheBoxOfTheLineUnderIt() throws {
        let drawn = try elements(Button {} label: {
            HStack(spacing: 12) {
                VStack(alignment: .trailing, spacing: 2) {
                    Text(verbatim: "نۇرمۇھەممەدنىڭ دۇتارى").font(.system(size: 17))
                    Text(verbatim: "27 كۈن بۇرۇن تار ئالماشتۇرۇلغان").font(.system(size: 15)).foregroundStyle(.secondary)
                }.frame(width: 150, alignment: .trailing)
                Circle().stroke(lineWidth: 4).frame(width: 36, height: 36)
            }.frame(width: 248)
        }.buttonStyle(.plain).accessibilityElement(children: .combine).accessibilityIdentifier("item-9")
            .environment(\.layoutDirection, .rightToLeft))
        let row = try XCTUnwrap(drawn.first { $0.id == "item-9" }, "\(drawn)")
        XCTAssertNil(row.broken, "\(row)")
        let name = NSAttributedString(string: "نۇرمۇھەممەدنىڭ دۇتارى", attributes: [.font: NSFont.systemFont(ofSize: 17)])
        let grey = NSAttributedString(string: "27 كۈن بۇرۇن تار ئالماشتۇرۇلغان", attributes: [.font: NSFont.systemFont(ofSize: 15)])
        let narrow = Evidence.widestWord(name).rounded(.down) - 10
        let greyBox = CGRect(x: 38, y: 99, width: 107, height: 46)
        XCTAssertTrue(Evidence.drawnBroken([name, grey], in: Drawings(words: [CGRect(x: 21, y: 40, width: narrow, height: Evidence.wrapped(name, in: narrow + 1)), greyBox]).texts))
    }

    /// A button's name drawn a few letters a line is broken in view whole
    /// and cut by a scroll view's foot, its lines read off what SwiftUI
    /// draws; one wrapped between its words is not.
    func testANameCutByAScrollViewsFootIsBrokenInTheLinesInView() throws {
        func cell(_ id: String, _ width: CGFloat) -> some View {
            Button {} label: {
                Text(verbatim: "Almond border, bedspread").font(.system(size: 17)).frame(width: width, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }.buttonStyle(.plain).accessibilityIdentifier(id)
        }
        let drawn = try elements(VStack(spacing: 0) {
            HStack(alignment: .top) { cell("broken", 40); cell("spaced", 90) }
            ScrollView { HStack(alignment: .top) { cell("broken.cut", 40); cell("spaced.cut", 90) } }.frame(height: 50)
        }, height: 400)
        let marks = ["broken", "spaced", "broken.cut", "spaced.cut"].map { id in drawn.first { $0.id == id }.map { $0.broken == true } }
        XCTAssertEqual(marks, [true, false, true, false], "\(drawn)")
    }

    /// A grey #9B9B9B text on white is drawn at 2.78:1 and read so, within
    /// what its smoothed edges take; the same words in the label color read
    /// far over 4.5:1. Each carries its view's size and weight.
    func testAGreyTextIsReadAsFaintAsItIsDrawnAndALabelColoredOneIsNot() throws {
        let grey = Color(red: 155 / 255, green: 155 / 255, blue: 155 / 255)
        let drawn = try elements(VStack(spacing: 20) {
            Text(verbatim: "Return the library books").foregroundStyle(grey).accessibilityIdentifier("grey")
            Text(verbatim: "Return the library books").font(.title2.bold()).accessibilityIdentifier("label")
        })
        let (faint, label) = (drawn.first { $0.id == "grey" }, drawn.first { $0.id == "label" })
        XCTAssertEqual(contrast(faint), 2.78, accuracy: 0.15, "\(drawn)")
        XCTAssertGreaterThan(contrast(label), 10, "\(drawn)")
        XCTAssertEqual(faint?.background, "#FFFFFF")
        XCTAssertEqual([faint?.points, label?.points], [13, 17])
        XCTAssertEqual([faint?.weight, label?.weight], ["regular", "bold"])
    }

    /// A script the system has one face of (Tifinagh, a QA trial's `zgh`)
    /// is drawn as thin in bold as in regular, and its element says so; one
    /// with a bold, or words with some of it, says its view's, as does one
    /// in a bold face the app names.
    func testABoldTheScriptsOneFaceDoesNotDrawIsRegular() throws {
        func weight(_ words: String, _ font: NSFont) -> String {
            TextFont(name: "A-Bold", points: 17).drawing(NSAttributedString(string: words, attributes: [.font: font])).weight
        }
        let bold = NSFont.boldSystemFont(ofSize: 17)
        XCTAssertEqual(["ⴰⵣⵟⵟⴰ 12", "ខ្មែរ", "Loom", "ᏣᎳᎩ", "Loom ⴰⵣⵟⵟⴰ", "12"].map { weight($0, bold) }, ["regular", "regular", "bold", "bold", "bold", "bold"])
        XCTAssertEqual(weight("ខ្មែរ", try XCTUnwrap(NSFont(name: "KhmerMN-Bold", size: 17))), "bold")
        let drawn = try elements(VStack(spacing: 20) {
            Text(verbatim: "ⴰⵣⵟⵟⴰ").font(.title2.bold()).accessibilityIdentifier("text")
            Button {} label: { Text(verbatim: "ⴰⵣⵟⵟⴰ").font(.title2.bold()) }.buttonStyle(.plain).accessibilityIdentifier("button")
        })
        XCTAssertEqual(["text", "button"].map { id in drawn.first { $0.id == id }?.weight }, ["regular", "regular"], "\(drawn)")
    }

    /// A Mac push button's words in the label's color are read in dark as in
    /// light, where smoothing draws them wide: "Delete Item" inks 0.607 of
    /// its box. An ellipse, 0.785 of its own, is still no words.
    func testALabelColoredButtonIsReadInDarkAndAnEllipseIsNot() throws {
        for dark in [false, true] {
            func button(_ label: some View) throws -> Element? {
                try elements(Button {} label: { label }.tint(Color(nsColor: .labelColor))
                    .frame(maxWidth: .infinity, maxHeight: .infinity).background(Color(nsColor: .textBackgroundColor)), dark: dark).first { $0.role == "button" }
            }
            let words = try button(Text(verbatim: "Delete Item"))
            XCTAssertGreaterThan(contrast(words), 7, "dark \(dark): \(String(describing: words))")
            let shape = try button(Ellipse().frame(width: 60, height: 12).accessibilityLabel(Text(verbatim: "Delete")))
            XCTAssertNotNil(shape)
            XCTAssertNil(shape?.foreground, "dark \(dark): \(String(describing: shape))")
        }
    }

    /// A `Label`'s text is read in its own color, never its icon's: a key's
    /// grey footnote beside a 12 pt orange dot, which the Mac's text frame
    /// takes in, was read as the dot's #F5993D in dark and the green dot's
    /// in light (a 2026-12-20 QA trial, en and tg), in each appearance.
    func testALabelsTextIsReadInItsOwnColorNotItsIcons() throws {
        let dots = [Color(red: 0xF5 / 255, green: 0x99 / 255, blue: 0x3D / 255), Color(red: 0x3D / 255, green: 0x73 / 255, blue: 0x38 / 255)]
        for dark in [false, true] {
            let drawn = try elements(HStack(spacing: 16) {
                ForEach(Array(["Still bearing", "Бо мева", "Picked: 3", "Чида шуд: 3"].enumerated()), id: \.offset) { index, words in
                    Label { Text(verbatim: words) } icon: { Circle().fill(dots[index % 2]).frame(width: 12, height: 12) }
                        .font(.footnote).foregroundStyle(.secondary).accessibilityIdentifier("key-\(index)")
                }
            }, dark: dark)
            for index in 0..<4 {
                let key = try XCTUnwrap(drawn.first { $0.id == "key-\(index)" && $0.role == "text" }, "dark \(dark): \(drawn)")
                let text = try XCTUnwrap(key.foreground.flatMap { UInt32($0.dropFirst(), radix: 16) }, "dark \(dark): \(key)")
                XCTAssertLessThan(TideHost.Pixels.chroma(text), 0.08, "dark \(dark): a grey text read as its dot: \(key)")
                XCTAssertGreaterThan(contrast(key), 3, "dark \(dark): its ink, not its ground: \(key)")
            }
        }
    }

    /// A row's button is as faint as its faintest line, whatever its icon:
    /// an accent check and a quiet second line under a title that reads.
    func testARowIsAsFaintAsItsFaintestLineAndAnIconIsNone() throws {
        func row(_ second: Double, icon: Double) -> some View {
            Button {} label: {
                HStack {
                    Image(systemName: "circle").foregroundStyle(Color(white: icon))
                    VStack(alignment: .leading) {
                        Text(verbatim: "Linen apron with deep pockets")
                        Text(verbatim: "For Priya, in spring").font(.caption).foregroundStyle(Color(white: second))
                    }
                }
            }
            .buttonStyle(.plain)
        }
        let quiet = try elements(row(0.6, icon: 0)).first { $0.role == "button" }
        // 2.85:1 as drawn; smoothing takes up to a tenth (`smoothed`, review/rules.mbt).
        XCTAssertTrue((2.85 * 0.9...2.86).contains(contrast(quiet)), "\(contrast(quiet)): \(String(describing: quiet))")
        XCTAssertEqual(quiet?.points, 13, "the title's, most of its words (`TextFont.most`)")
        let icon = try elements(row(0, icon: 0.8)).first { $0.role == "button" }
        XCTAssertGreaterThan(contrast(icon), 10, "\(String(describing: icon))")
        let alone = try elements(Button {} label: { Image(systemName: "plus") }.buttonStyle(.plain).accessibilityLabel(Text(verbatim: "Add")))
        XCTAssertNil(alone.first { $0.role == "button" }?.foreground, "an icon has no words: \(alone)")
    }

    /// A list's rows run on behind a bar the app insets at its foot: one
    /// behind its words carries no color, which would be the bar's (its
    /// hairline read as faint words, 1.25:1), so none is a `contrast` error,
    /// wherever the list stops; the bar's words and the rows above carry theirs.
    func testARowBehindAnInsetBarCarriesNoColor() throws {
        for foot in stride(from: 0.0, to: 64, by: 8) {
            let drawn = try elements(List(0..<30, id: \.self) { row in
                Button {} label: { Text(verbatim: Array(repeating: "Row \(row), a line of its own long enough to pass the bar", count: 5).joined(separator: "\n")) }
                    .buttonStyle(.plain).accessibilityIdentifier("row-\(row)")
            }.safeAreaInset(edge: .bottom) {
                let shape = RoundedRectangle(cornerRadius: 8)
                Text(verbatim: "Item Deleted").accessibilityIdentifier("bar")
                    .frame(maxWidth: .infinity, alignment: .leading).padding(8)
                    .background(.white, in: shape).overlay { shape.strokeBorder(Color(white: 0.88), lineWidth: 1) }
                    .frame(width: 200).frame(maxWidth: .infinity).padding(.bottom, foot)
            }, height: 400)
            let bar = try XCTUnwrap(drawn.first { $0.id == "bar" })
            XCTAssertGreaterThan(contrast(bar), 10, "\(foot): \(bar)")
            let rows = drawn.filter { $0.id.hasPrefix("row-") }
            let behind = rows.filter { $0.frame[1] + $0.frame[3] > bar.frame[1] && $0.frame[1] < bar.frame[1] + bar.frame[3] }
            let above = rows.filter { $0.frame[1] >= 0 && $0.frame[1] + $0.frame[3] < bar.frame[1] - 16 }
            XCTAssertFalse(behind.isEmpty, "\(foot): \(drawn)")
            for row in behind { XCTAssertNil(row.foreground, "\(foot): \(row)") }
            XCTAssertFalse(rows.contains { $0.covered == true }, "\(foot): a row scrolls out from under the bar: \(rows)")
            XCTAssertGreaterThan(above.count, 1, "\(foot)")
            for row in above { XCTAssertGreaterThan(contrast(row), 10, "\(foot): \(row)") }
        }
    }

    /// A list's text behind the ground an inset bar draws, clear of the
    /// bar's own words (a section header under the starter's undo bar, its
    /// box at the leading edge), is not shown: it is none of the elements,
    /// as one scrolled off is, so no rule reads its words (read off the bar,
    /// a QA trial of 0.1.169 measured "Lobsters" 1.74:1). One half behind
    /// it or less is read on its part shown, its own color, though the
    /// bar's words stand over the rest.
    func testTextBehindAnInsetBarsGroundIsNotShown() throws {
        let grey = Color(white: 0.45)
        func barred(_ content: some View, foot: Double) -> some View {
            content.safeAreaInset(edge: .bottom) {
                let shape = RoundedRectangle(cornerRadius: 8)
                Text(verbatim: "Deleted").accessibilityIdentifier("bar")
                    .padding(8).background(.white, in: shape).overlay { shape.strokeBorder(Color(white: 0.88), lineWidth: 1) }
                    .frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 16).padding(.top, 8).padding(.bottom, foot + 8)
                    .background(Color.white.ignoresSafeArea())
            }
        }
        for foot in stride(from: 0.0, to: 48, by: 8) {
            let drawn = try elements(barred(List(0..<30, id: \.self) { row in
                Text(verbatim: "Header \(row)").foregroundStyle(grey).frame(maxWidth: .infinity, alignment: .trailing)
                    .frame(height: 40).accessibilityIdentifier("header-\(row)")
            }, foot: foot), height: 400)
            let bar = try XCTUnwrap(drawn.first { $0.id == "bar" }, "\(foot): \(drawn)")
            let top = bar.frame[1] - 8
            let headers = drawn.filter { $0.id.hasPrefix("header-") }
            XCTAssertGreaterThan(headers.count, 3, "\(foot): \(drawn)")
            XCTAssertFalse(headers.contains { $0.frame[1] + $0.frame[3] / 2 > top }, "\(foot): none mostly behind the ground (\(top)): \(headers)")
            for header in headers {
                let ink = try XCTUnwrap(header.foreground.flatMap { UInt32($0.dropFirst(), radix: 16) }, "\(foot): \(header)")
                XCTAssertEqual(Double(ink & 0xFF), 0.45 * 255, accuracy: 20, "\(foot): its own grey: \(header)")
            }
        }
        let lines = (0..<6).map { "Line \($0) of a note under the bar" }.joined(separator: "\n")
        let drawn = try elements(barred(ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Color.clear.frame(height: 300)
                Text(verbatim: lines).foregroundStyle(grey).accessibilityIdentifier("note")
                Color.clear.frame(height: 300)
            }.frame(maxWidth: .infinity, alignment: .leading)
        }, foot: 0), height: 400)
        let note = try XCTUnwrap(drawn.first { $0.id == "note" }, "\(drawn)")
        let top = try XCTUnwrap(drawn.first { $0.id == "bar" }, "\(drawn)").frame[1] - 8
        XCTAssertTrue(note.frame[1] < top && note.frame[1] + note.frame[3] / 2 < top && note.frame[1] + note.frame[3] > top, "runs under the ground (\(top)): \(note)")
        let ink = try XCTUnwrap(note.foreground.flatMap { UInt32($0.dropFirst(), radix: 16) }, "\(note)")
        XCTAssertEqual(Double(ink & 0xFF), 0.45 * 255, accuracy: 20, "read on its part shown: \(note)")
    }

    /// The window tells which words scroll: an icon's button standing over a
    /// scroll view's text carries no color, which would be that text's, and
    /// the text scrolled clear of it keeps its own.
    func testAnIconsButtonOverAScrollViewIsNotReadByItsText() throws {
        let drawn = try elements(ScrollView {
            VStack(spacing: 60) {
                ForEach(0..<9) { Text(verbatim: "Dim").foregroundStyle(Color(white: 0.6)).accessibilityIdentifier("cell-\($0)") }
            }.frame(maxWidth: .infinity)
        }.overlay(alignment: .top) {
            Button {} label: { Image(systemName: "plus").frame(width: 44, height: 44).contentShape(.rect) }
                .buttonStyle(.plain).accessibilityLabel(Text(verbatim: "Add")).accessibilityIdentifier("add")
        }, height: 400)
        let add = try XCTUnwrap(drawn.first { $0.id == "add" }), under = try XCTUnwrap(drawn.first { $0.id == "cell-0" })
        XCTAssertTrue(CGRect(x: add.frame[0], y: add.frame[1], width: add.frame[2], height: add.frame[3]).contains(CGPoint(x: under.frame[0] + 1, y: under.frame[1] + under.frame[3] / 2)), "\(drawn)")
        XCTAssertNil(add.foreground, "\(add)")
        XCTAssertNotNil(drawn.first { $0.id == "cell-2" }?.foreground, "\(drawn)")
    }

    /// A Form under a drawing, scrolled to its end: none of the rows
    /// scrolled out of it is read, and each button of the drawing is.
    func testRowsScrolledOutOfAFormUnderADrawingAreNoneOfItsCapture() throws {
        let drawn = try elements(VStack(spacing: 0) {
            VStack(spacing: 0) {
                ForEach(0..<5) { row in
                    Button {} label: { Rectangle().fill(.gray).frame(width: 300, height: 40) }
                        .buttonStyle(.plain).accessibilityLabel(Text(verbatim: "Row \(row)")).accessibilityIdentifier("block-\(row)")
                }
            }
            Form {
                TextField("Title", text: .constant("Winter Quilt")).accessibilityIdentifier("title-field")
                ForEach(0..<7) { Text(verbatim: "Setting \($0)").accessibilityIdentifier("setting-\($0)") }
            }
            .formStyle(.grouped).defaultScrollAnchor(.bottom)
        }, height: 400)
        XCTAssertFalse(drawn.contains { $0.id == "title-field" }, "\(drawn)")
        XCTAssertTrue(drawn.contains { $0.id == "setting-6" }, "\(drawn)")
        XCTAssertEqual(drawn.filter { $0.id.hasPrefix("block-") }.map { [$0.role, $0.label] }, (0..<5).map { ["button", "Row \($0)"] })
    }

    /// A button that is a picture has no text color and is not prominent; a
    /// caption under one, and a button drawn filled, are read as they are.
    func testAPictureButtonHasNoTextColorAndIsNotProminent() throws {
        try PictureButtons.check(elements(PictureButtons()), "Mac")
    }

    /// A button whose label is one symbol says where the symbol is drawn, so
    /// its height reads as its frame's: a round minus and plus framed 48 pt
    /// (Acqua, a QA trial of 0.1.206), whatever style and rendering draws
    /// it. A `Canvas`, an image, a shape of the app's, words, or a symbol
    /// beside any of them is no one symbol.
    func testAButtonOfOneSymbolSaysWhereItIsDrawn() throws {
        let bitmap = NSImage(size: NSSize(width: 20, height: 20), flipped: false) { NSColor.red.setFill(); $0.fill(); return true }
        let flag = Path { $0.addLines([CGPoint(x: 0, y: 14), CGPoint(x: 10, y: 0), CGPoint(x: 20, y: 14)]) }
        func button(_ id: String, @ViewBuilder _ label: () -> some View) -> some View {
            Button {} label: { label().frame(width: 48, height: 48).contentShape(Circle()) }
                .accessibilityLabel(Text(verbatim: "Name")).accessibilityIdentifier(id)
        }
        let drawn = try elements(VStack {
            HStack {
                button("minus") { Image(systemName: "minus").font(.title3.weight(.bold)).frame(width: 48, height: 48).overlay { Circle().strokeBorder(.gray, lineWidth: 1.5) } }
                button("plus") { Image(systemName: "plus") }
                button("on-disc") { Image(systemName: "plus").foregroundStyle(.white).frame(width: 30, height: 30).background(Circle().fill(.blue)) }
                button("multicolor") { Image(systemName: "cloud.sun.fill").symbolRenderingMode(.multicolor) }
                button("template") { Image(nsImage: bitmap).renderingMode(.template) }
                button("label") { Label("Trash", systemImage: "trash").labelStyle(.iconOnly) }
            }
            .buttonStyle(.plain)
            HStack {
                ForEach([Font.body, .title3, .title], id: \.self) { font in
                    ForEach([Font.Weight.regular, .bold], id: \.self) { weight in
                        button("minus-\(font)-\(weight)") { Image(systemName: "minus").font(font.weight(weight)).foregroundStyle(Color(.sRGB, red: 0.1, green: 0.3, blue: 0.3)) }
                    }
                }
            }
            .buttonStyle(.plain)
            HStack {
                button("bordered") { Image(systemName: "plus") }.buttonStyle(.bordered)
                button("prominent") { Image(systemName: "plus") }.buttonStyle(.borderedProminent)
                button("borderless") { Image(systemName: "plus") }.buttonStyle(.borderless)
            }
            HStack {
                button("no-canvas") { SwiftUI.Canvas { context, size in context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.red)) }.frame(width: 20, height: 20) }
                button("no-image") { Image(nsImage: bitmap) }
                button("no-path") { flag.fill(.black).frame(width: 20, height: 14) }
                button("no-stroke") { flag.stroke(.black, lineWidth: 2).frame(width: 20, height: 14) }
                button("no-dot") { Circle().fill(.black).frame(width: 13, height: 13) }
                button("no-gradient") { Capsule().fill(LinearGradient(colors: [.red, .blue], startPoint: .leading, endPoint: .trailing)).frame(width: 20, height: 14) }
            }
            .buttonStyle(.plain)
            HStack {
                button("no-words") { Text(verbatim: "x") }
                button("no-words-beside") { HStack(spacing: 2) { Image(systemName: "plus"); Text(verbatim: "x") } }
                button("no-pair") { HStack(spacing: 2) { Image(systemName: "plus"); Image(systemName: "minus") } }
                button("no-symbol-on-canvas") { Image(systemName: "plus").background { SwiftUI.Canvas { context, size in context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.red)) }.frame(width: 30, height: 30) } }
            }
            .buttonStyle(.plain)
        }, height: 400).filter { $0.role == "button" }
        XCTAssertEqual(drawn.count, 25, "\(drawn)")
        for button in drawn {
            guard !button.id.hasPrefix("no-") else {
                XCTAssertNil(button.symbol, "\(button)")
                continue
            }
            let symbol = try XCTUnwrap(button.symbol, "\(button)")
            XCTAssertGreaterThanOrEqual(button.frame[3], 48, "\(button)")
            XCTAssertLessThan(symbol[3], 24, "\(button)")
            XCTAssertEqual(symbol[0] + symbol[2] / 2, button.frame[0] + button.frame[2] / 2, accuracy: 2, "\(button)")
        }
    }

    /// A tray's cells, plain buttons each labelled by a filled drawing, are
    /// no prominent action; the `.borderedProminent` ones beside them, one
    /// tinted, are.
    func testAPlainButtonLabelledByAFilledDrawingIsNotProminent() throws {
        try TrayButtons.check(elements(TrayButtons()), "Mac")
    }

    /// Nor is a button prominent by a color it stands on; a
    /// `.borderedProminent` one there is.
    func testAButtonOnAColoredGroundIsNotProminentByIt() throws {
        for dark in [false, true] {
            try GroundButtons.check(elements(GroundButtons(), dark: dark, height: 400), GroundButtons.content, "Mac, dark \(dark)")
        }
    }

    /// A filled button that covers most of a drawing it stands on, in a
    /// scrolled column, is read by its own fill and words.
    func testAFilledButtonOverMostOfADrawingIsReadByItsFill() throws {
        try BasketButtons.check(elements(BasketButtons(), height: 400), "Mac")
    }

    /// A scroll view the app fills with nothing has no background over a
    /// drawing larger than it; one it fills has its fill.
    func testAScrollViewOverADrawingHasABackgroundOnlyWhereTheAppFillsIt() throws {
        try TiledScrolls.check(elements(TiledScrolls(), height: 400), "Mac")
    }

    /// Nor has one a background whose drawing ends short of its foot, where
    /// its cards' shadows darken the app's ground; one the app fills over a
    /// drawing of its size has that fill.
    func testAScrollViewOnADrawingShortOfItsFootHasNoBackground() throws {
        for filled in [false, true] {
            try TableSlips.check(elements(TableSlips(filled: filled), height: 400), filled: filled, "Mac, filled \(filled)")
        }
    }

    /// Nor is one whose drawing is composited, its fill the first of two shapes
    /// in a layer of their own: a bezel is alone in its.
    func testAPlainButtonLabelledByACompositedDrawingIsNotProminent() throws {
        let drawn = try elements(Button {} label: {
            ZStack {
                Rectangle().fill(Color(.sRGB, red: 0x8A / 255, green: 0x5A / 255, blue: 0x34 / 255))
                Rectangle().fill(Color(white: 0.9)).frame(width: 8, height: 8)
            }.frame(width: 44, height: 44).compositingGroup()
        }.buttonStyle(.plain).accessibilityLabel(Text(verbatim: "Cell")).accessibilityIdentifier("cell"))
        XCTAssertEqual(drawn.filter { $0.role == "button" }.map(\.prominent), [false], "\(drawn)")
    }

    /// A grouped Form's section holding one filled button shows its own
    /// fill, the system's grey or one the app gives it, never the button's;
    /// the button on either is prominent, a `.bordered` one not.
    func testAFormsFilledButtonIsProminentAndNoneOfItsSectionsFill() throws {
        let accent = Color(.sRGB, red: 0xB3 / 255, green: 0x12 / 255, blue: 0x4A / 255)
        let teal = Color(.sRGB, red: 0x1F / 255, green: 0x7A / 255, blue: 0x8C / 255)
        func read(_ button: some View, on row: Color?, dark: Bool) throws -> (section: String?, prominent: Bool) {
            let drawn = try elements(Form {
                // macOS draws no `.listRowBackground` in a grouped Form: an
                // app fills a section by what the row holds, run out over its
                // 10 pt insets.
                Section { button.accessibilityIdentifier("relight").padding(10).background(row ?? .clear).padding(-10) }
            }.formStyle(.grouped), dark: dark)
            let one = try XCTUnwrap(drawn.first { $0.id == "relight" }, "\(drawn)")
            let frame = CGRect(x: one.frame[0], y: one.frame[1], width: one.frame[2], height: one.frame[3])
            let section = drawn.filter { $0.role == "container" && CGRect(x: $0.frame[0], y: $0.frame[1], width: $0.frame[2], height: $0.frame[3]).contains(frame) }.min { $0.frame[3] < $1.frame[3] }
            return (try XCTUnwrap(section, "\(drawn)").background, one.prominent)
        }
        let label = Text(verbatim: "Relight").frame(maxWidth: .infinity)
        for dark in [false, true] {
            for (row, own) in [(nil, dark ? "#252525" : "#F7F7F7"), (teal, "#1F7A8C")] {
                for size in [ControlSize.regular, .large] {
                    let at = "\(size), dark \(dark), on \(own)"
                    let button = Button {} label: { label }.controlSize(size).tint(accent)
                    let filled = try read(button.buttonStyle(.borderedProminent), on: row, dark: dark)
                    XCTAssertEqual(filled.section, own, at)
                    XCTAssertTrue(filled.prominent, at)
                    let bordered = try read(Button {} label: { label }.controlSize(size).buttonStyle(.bordered), on: row, dark: dark)
                    XCTAssertEqual(bordered.section, own, "bordered, \(at)")
                    XCTAssertFalse(bordered.prominent, "bordered, \(at)")
                }
            }
        }
    }

    /// A button's words over a bar of shapes are as faint as they are drawn,
    /// whichever covers more, as words alone and words in a fill are.
    func testWordsOverABarOfShapesAreReadAsTheyAreDrawn() throws {
        try ShapeButtons.check(elements(ShapeButtons(), height: 600), "Mac")
    }

    /// A row's button holding an answer in a bubble, a fill or a `Canvas`,
    /// is read by its words, light and dark, never by the bubble's edge.
    func testABubbleInARowsButtonIsNoneOfItsWords() throws {
        for dark in [false, true] {
            try BubbleButtons.check(elements(BubbleButtons(), dark: dark, height: 600), dark ? "Mac dark" : "Mac light")
        }
    }

    /// A button of words in several colors over an outlined, shadowed shape
    /// is read by its words, never by the outline or a picture hung over
    /// its top.
    func testAPegOverANotesTopIsNoneOfItsWords() throws {
        try NoteButtons.check(elements(NoteButtons(), dark: true, height: 600), "Mac")
    }

    /// A button is read by the words its own label draws, never by another
    /// element's struck over its drawing, nor by that element's second copy,
    /// upside down, which VoiceOver is not told of.
    func testASumStruckOverAButtonsDrawingIsNoneOfItsWords() throws {
        try StruckButtons.check(elements(StruckButtons(), height: 700), "Mac")
    }

    /// A button's words of several lines over a gradient are read each line
    /// on the ground beside it, never as a band of the ground.
    func testWordsOverAGradientAreReadOnTheGroundBesideEachLine() throws {
        try GradientButtons.check(elements(GradientButtons(), dark: true, height: 600), "Mac")
    }

    /// A button's words are read as they are drawn wherever a light behind
    /// them falls, never as the light.
    func testWordsOverALightAreNeverReadAsTheLight() throws {
        try LitButtons.check(elements(LitButtons(), height: 700), "Mac")
    }

    /// A button's words over a blurred patch are read as they are drawn
    /// wherever the box of the drawing above them ends in their first line,
    /// never as the patch under its letters.
    func testWordsOverABlurredPatchAreNeverReadAsThePatch() throws {
        _ = NSApplication.shared
        Accessibility.enable()
        let variant = Variant("mac", platform: "Mac", width: 400, height: 700, dark: false)
        let canvas = Canvas(variant, whole: false)
        defer { canvas.close() }
        canvas.place(NSHostingView(rootView: HaloButtons().variant(variant)))
        let found = canvas.found(), png = try canvas.png().png, drawn = canvas.drawings
        for into in stride(from: 0.0, through: 18, by: 1) {
            var drawings = drawn
            drawings.pictures = try drawn.pictures.map { picture in
                let first = try XCTUnwrap(drawn.words.filter { $0.midY > picture.midY }.min { $0.minY < $1.minY })
                return CGRect(x: picture.minX, y: picture.minY, width: picture.width, height: first.minY + into - picture.minY)
            }
            try HaloButtons.check(Evidence.elements(found, png: png, scale: 2, window: canvas.size, drawings: drawings), "\(into) pt into the first line")
        }
    }

    /// A text that runs onto another ground is read on the one it shows
    /// least on, and has no color where its words may be lost in it; a
    /// shape clear of its words, or a sky that runs, changes nothing.
    func testWordsThatRunOntoADrawingAreReadOnIt() throws {
        try KiteNotes.check(elements(KiteNotes(), height: 400), "Mac")
    }

    /// Texts joined into one element are each read on their own ground: a
    /// step's sentence never on its number's disc, light and dark.
    func testAJoinedSentenceIsNeverReadOnItsNumbersDisc() throws {
        for dark in [false, true] {
            try NumberedSteps.check(elements(NumberedSteps(), dark: dark, height: 700), dark ? "Mac dark" : "Mac light")
        }
    }

    /// Characters whose strokes fill more of a line than letters do are read
    /// on the ground they stand on, never on their own strokes; a line of
    /// them that runs onto a shape still is read on it.
    func testDenseCharactersAreNoGroundOfTheirOwn() throws {
        for dark in [true, false] {
            try DenseWords.check(elements(DenseWords(dark: dark), dark: dark, height: 500), dark ? "Mac dark" : "Mac light")
        }
    }

    /// A button's words are read for an ellipsis where their letters are
    /// drawn, never in what it draws under them, whole or scrolled under the
    /// head of its list; one a line limit cuts still is `truncated`.
    func testANotesPaperUnderItsWordsIsNoEllipsisOfTheirs() throws {
        try TornNotes.check(elements(TornNotes(), height: 400, needs: 1000), "Mac")
    }

    /// A row a step turned from the newest turn, its words whole in two
    /// lines on a ground that runs from color to color, is not `truncated`;
    /// one a line limit cuts is.
    func testARowOfTwoLinesOnARunningGroundIsNoCutLine() throws {
        try TurnedRows.check(elements(TurnedRows(turned: false), turned: TurnedRows(turned: true), needs: 1000), "Mac")
    }

    /// Words an opaque drawing hides more than half of are `covered`; none
    /// beside, on, over, or under a translucent or a smaller one is.
    func testWordsAnOpaqueDrawingHidesAreCovered() throws {
        try CoveredWords.check(elements(CoveredWords(), height: 600), "Mac")
    }

    /// A line whose foot a button's own fill hides is `under` that button;
    /// one that only touches it, or scrolls under it, is not.
    func testALineAButtonHidesPartOfIsUnderIt() throws {
        try HiddenLines.check(elements(HiddenLines(), height: 600), "Mac")
    }

    /// A line's hidden share is of its own ink, not of both lines', wherever
    /// its layer's bounds begin: a fill over 1.5 of a line's 20 points of
    /// ink hides part of it, being 0.075 of that line and 0.0375 of the two.
    func testAHiddenLineIsToldWhereverItsLayersBoundsBegin() {
        // Named as SwiftUI's own are, by which `Drawings` knows them.
        final class CGDrawingLayer: CALayer {
            override func draw(in context: CGContext) {
                for (line, foot) in [("Kammrad", 35.0), ("Daag", 5.0)] {
                    context.fill(CGRect(x: 0, y: bounds.minY + foot, width: 100, height: 20))
                    context.textPosition = CGPoint(x: 5, y: bounds.minY + foot + 6)
                    CTLineDraw(CTLineCreateWithAttributedString(NSAttributedString(string: line, attributes: [.font: NSFont.systemFont(ofSize: 12)])), context)
                }
            }
        }
        final class _SwiftUILayerDelegate: NSObject, CALayerDelegate {}
        let swiftUI = _SwiftUILayerDelegate()
        for bottom in [0.0, 30] {
            let (root, words, fill) = (CALayer(), CGDrawingLayer(), CALayer())
            root.frame = CGRect(x: 0, y: 0, width: 100, height: 60)
            words.frame = root.bounds
            words.bounds.origin.y = bottom
            fill.frame = CGRect(x: 0, y: 0, width: 100, height: 6.5)
            fill.backgroundColor = CGColor(gray: 0, alpha: 1)
            fill.delegate = swiftUI
            root.sublayers = [words, fill]
            XCTAssertEqual(Drawings(under: root).under.map(\.1), [fill.frame], "from \(bottom)")
        }
    }

    /// A bar's tinted glass fills only the shapes it shows: none hidden or
    /// transparent, nor one in a layer that is.
    func testTintedGlassFillsTheShapesItShows() throws {
        func layer(_ name: String, _ frame: CGRect, _ sublayers: [CALayer] = []) throws -> CALayer {
            let layer = try XCTUnwrap(NSClassFromString(name) as? CALayer.Type).init()
            layer.frame = frame
            layer.sublayers = sublayers
            return layer
        }
        let bar = CGRect(x: 0, y: 0, width: 200, height: 40)
        let shapes = try (0..<4).map { try layer("CASDFElementLayer", CGRect(x: 50 * $0, y: 0, width: 40, height: 40)) }
        shapes[1].isHidden = true
        shapes[2].opacity = 0
        let group = try layer("CALayer", bar, [shapes[3]])
        group.isHidden = true
        let glass = try layer("CASDFLayer", bar, Array(shapes[..<3]) + [group])
        glass.setValue(try XCTUnwrap(NSClassFromString("CASDFGradientEffect") as? NSObject.Type).init(), forKey: "effect")
        XCTAssertEqual(Drawings(under: glass).fills.map(\.frame), [shapes[0].frame])
    }

    /// A fill drawn after another drawing's pictures is over them and its
    /// own drawing's before it.
    func testALaterDrawingsFillIsOverTheEarliersPictures() {
        let box = CGRect(x: 0, y: 0, width: 10, height: 10)
        let first = Drawings(pictures: [box, box], fills: [.init(frame: box, over: 1, opaque: true)])
        let later = Drawings(pictures: [box], fills: [.init(frame: box, over: 1, opaque: true)])
        XCTAssertEqual(first.then(later).fills.map(\.over), [1, 3])
    }

    /// Words past the trailing edge of a `.clipped()` room, where no scroll
    /// brings them into view, are cut there; none whole inside it, nor a
    /// page or a row past a scroll view's edge, is.
    func testWordsAClippedRoomCutsAreTruncated() throws {
        try ClippedWords.check(elements(ClippedWords(), height: 600), "Mac")
    }

    /// A line in Nastaliq, or in the Arabic face, is `truncated` only where
    /// it is cut, and `overlaps` quote such texts as the app wrote them,
    /// though their words do not read back from what is drawn.
    func testWordsInNastaliqAreMeasuredAndQuotedAsTheAppWroteThem() throws {
        for locale in ["ur", "pa-Aran", "ar"] {
            try NastaliqWords.check(elements(NastaliqWords(), height: 500, locale: locale), "Mac \(locale)")
        }
    }

    /// A text a `TextRenderer` draws, in the layer a `Canvas` is drawn in,
    /// keeps its role and its heading, and is judged; a picture with a name
    /// is an `image` still.
    func testATextARendererDrawsIsATextAndAPictureWithANameIsNone() throws {
        try RenderedTexts.check(elements(RenderedTexts(), height: 500), "Mac")
    }

    /// The title bar's height is an inset of the page that scrolls under it:
    /// a page, or an inspector's Form, shorter than the window but taller
    /// than what the bar leaves of it scrolls, and its last row, past the
    /// foot, is not cut. One that fits below the bar does not scroll, and
    /// words placed past the foot are cut; nor does the bar's inset make a
    /// page scroll sideways.
    func testAPageTheTitleBarMakesScrollCutsNoRow() throws {
        func barred(_ view: some View) -> some View {
            view.navigationTitle("Thread").toolbar { ToolbarItem { Button("Add", systemImage: "plus") {} } }
        }
        func page(_ height: CGFloat, past: CGFloat) -> some View {
            NavigationStack {
                barred(ScrollView {
                    Color.clear.frame(height: height)
                        .overlay(alignment: .bottom) { Text(verbatim: "Open the clam").accessibilityIdentifier("last").offset(y: past) }
                        .overlay(alignment: .topTrailing) { Text(verbatim: "The black pipe trap").fixedSize().accessibilityIdentifier("side").offset(x: 40) }
                })
            }
        }
        let form = Form { Section { Color.clear.frame(height: 550); Button("Open the clam") {}.accessibilityIdentifier("last") } }.formStyle(.grouped)
        let inspector = NavigationStack { barred(Color.white).inspector(isPresented: .constant(true)) { form.inspectorColumnWidth(300) } }
        // The bar's 52 pt stand over the 600: the window's foot is at 652.
        let cases: [(String, AnyView, String?)] = [
            ("scrolls", AnyView(page(610, past: 0)), nil), ("fits", AnyView(page(500, past: 110)), "bottom"), ("inspector", AnyView(inspector), nil),
        ]
        for (name, view, cut) in cases {
            let shown = try elements(view, height: 600)
            let last = try XCTUnwrap(shown.first { $0.id == "last" }, "\(name): \(shown)")
            XCTAssertGreaterThan(last.frame[1] + last.frame[3], 653, "\(name), past the foot: \(last)")
            XCTAssertEqual(last.cut, cut, "\(name): \(last)")
            if name != "inspector" { XCTAssertEqual(shown.first { $0.id == "side" }?.cut, "right", "\(name): \(shown)") }
        }
    }

    /// A button's words a sideways row's `.clipped()` room cuts to less than
    /// half have no color to judge; a whole one's, however faint, are read.
    func testWordsARoomCutsToLessThanHalfHaveNoColor() throws {
        try CutCords.check(elements(CutCords(past: 200).padding(.trailing, 100)), "Mac")
    }

    /// Labels an app positions round a wheel, drawn over each other, are
    /// `overlaps` of the element that shows the first, named by their words
    /// and the other's element; texts beside each other are none (a QA trial
    /// of 0.1.171 saw a wheel's note names crowd at accessibility3).
    func testTextsDrawnOverEachOtherAreOverlaps() throws {
        let drawn = try elements(VStack(spacing: 20) {
            ZStack {
                Text(verbatim: "Sa").position(x: 40, y: 20)
                Text(verbatim: "Re").position(x: 50, y: 24)
            }
            .frame(width: 200, height: 60).accessibilityElement(children: .combine).accessibilityIdentifier("wheel")
            ZStack {
                Text(verbatim: "Pa").accessibilityIdentifier("pa").position(x: 40, y: 20)
                Text(verbatim: "Ma").accessibilityIdentifier("ma").position(x: 50, y: 24)
            }
            .frame(width: 200, height: 60)
            HStack { Text(verbatim: "Ga").accessibilityIdentifier("ga"); Text(verbatim: "Dha").accessibilityIdentifier("dha") }
        }, height: 400)
        let overlaps = drawn.filter { $0.overlaps != nil }.map { "\($0.id): \($0.overlaps!)" }
        XCTAssertEqual(drawn.first { $0.id == "wheel" }?.overlaps, [Overlap(words: "Sa", over: "Re", element: "wheel")], "\(overlaps)")
        XCTAssertEqual(drawn.first { $0.id == "pa" }?.overlaps, [Overlap(words: "Pa", over: "Ma", element: "ma")], "\(overlaps)")
        XCTAssertEqual(drawn.filter { $0.overlaps != nil }.map(\.id).sorted(), ["pa", "wheel"], "\(overlaps)")
    }

    /// A 96 pt number stacked over a 20 pt word with no spacing draws no
    /// `overlaps`: their glyphs are far apart, though the large text's
    /// layer reaches under the word (a QA trial of 0.1.172, takt's
    /// readout); two labels moved over each other with `.offset` still do.
    func testAStackedLargeNumberIsNoOverlapOfTheWordUnderIt() throws {
        let drawn = try elements(VStack(spacing: 30) {
            VStack(spacing: 0) {
                Text(verbatim: "54").font(.system(size: 96, weight: .semibold, design: .rounded)).accessibilityIdentifier("tempo")
                Text(verbatim: "Largo").font(.title3).accessibilityIdentifier("word")
            }
            // Their line boxes 12 pt into each other, the digits' ink still
            // clear of the word's: the box iOS draws the number in reaches
            // under the word.
            VStack(spacing: -12) {
                Text(verbatim: "60").font(.system(size: 96, weight: .semibold, design: .rounded)).accessibilityIdentifier("tempo-2")
                Text(verbatim: "Adagio").font(.title3).accessibilityIdentifier("word-2")
            }
            ZStack {
                Text(verbatim: "Pa").accessibilityIdentifier("pa")
                Text(verbatim: "Ma").accessibilityIdentifier("ma").offset(x: 6, y: 4)
            }
        }, height: 500)
        let overlaps = drawn.filter { $0.overlaps != nil }.map { "\($0.id): \($0.overlaps!)" }
        XCTAssertTrue(drawn.contains { $0.id == "tempo" } && drawn.contains { $0.id == "word" }, "\(drawn)")
        XCTAssertEqual(drawn.filter { $0.overlaps != nil }.map(\.id), ["pa"], "\(overlaps)")
    }

    /// A blank text, a line holding a height behind another, draws nothing
    /// and is of no `overlaps`, though its box meets the other's; two texts
    /// of words over it are still each other's.
    func testABlankTextOverlapsNothing() throws {
        let drawn = try elements(VStack(spacing: 30) {
            ZStack {
                Text(verbatim: " ")
                Text(verbatim: "Pa").accessibilityIdentifier("pa")
            }
            ZStack {
                Text(verbatim: " ")
                Text(verbatim: "Ma").accessibilityIdentifier("ma")
                Text(verbatim: "Ga").accessibilityIdentifier("ga").offset(x: 6, y: 4)
            }
        }, height: 300)
        let overlaps = drawn.filter { $0.overlaps != nil }.map { "\($0.id): \($0.overlaps!)" }
        XCTAssertTrue(drawn.contains { $0.id == "pa" }, "\(drawn)")
        XCTAssertEqual(drawn.first { $0.id == "ma" }?.overlaps, [Overlap(words: "Ma", over: "Ga", element: "ga")], "\(overlaps)")
        XCTAssertEqual(drawn.filter { $0.overlaps != nil }.map(\.id), ["ma"], "\(overlaps)")
    }

    /// Texts drawn over each other are of the smallest element that shows
    /// them as its own words: none a Mac sheet hides, no stock control's
    /// part and nothing that holds no words, however small.
    func testOverlapsAreOfNoHiddenElementNorAPartNorAPicture() {
        let box = CGRect(x: 10, y: 10, width: 40, height: 20)
        let first = Drawings.Words(shown: box, whole: box, said: "Pa")
        let second = Drawings.Words(shown: box.offsetBy(dx: 100, dy: 0), whole: box.offsetBy(dx: 100, dy: 0), said: "Ma")
        var drawings = Drawings()
        drawings.texts = [first, second]
        drawings.overlaps = [Drawings.Overlap(first: first, second: second)]
        let shown = [
            Found(id: "pa", role: "text", text: "Pa", frame: box.insetBy(dx: -5, dy: -5)),
            Found(id: "under-a-sheet", role: "text", text: "Pa", frame: box, hidden: true),
            Found(id: "a-part", role: "button", label: "Pa", frame: box, part: true),
            Found(id: "a-picture", role: "image", label: "Pa", frame: box),
        ]
        let overlaps = Evidence.overlaps(shown, ids: shown.compactMap(\.id), in: drawings).texts
        XCTAssertEqual(overlaps, [0: [Overlap(words: "Pa", over: "Ma", element: nil)]])
    }

    /// The ink of a layer is the box of what it draws, to the half point the
    /// bitmap holds, every row and column of it: two texts a point apart are
    /// told from two that meet.
    func testInkIsTheBoxOfWhatALayerDraws() {
        final class Block: CALayer {
            override func draw(in context: CGContext) {
                context.setFillColor(CGColor(gray: 0, alpha: 1))
                context.fill(CGRect(x: 2, y: 3, width: 10, height: 5.5))
            }
        }
        let layer = Block()
        layer.frame = CGRect(x: 0, y: 0, width: 20, height: 20)
        XCTAssertEqual(Drawings.ink(of: layer), CGRect(x: 2, y: 3, width: 10, height: 5.5))
        XCTAssertNil(Drawings.ink(of: CALayer()))
    }

    /// A bar on a ground of its own over a Mac sidebar's list: the glass the
    /// system lays its column on, in layers drawn after it, hides none of it.
    func testWordsInAMacSidebarsBarAreNotCovered() throws {
        let drawn = try elements(NavigationSplitView {
            VStack(spacing: 0) {
                Text(verbatim: "Order Closed").accessibilityIdentifier("bar").padding(8).background(.white, in: RoundedRectangle(cornerRadius: 8))
                List(0..<4, id: \.self) { Text(verbatim: "Row \($0)") }
            }.toolbar { Button("Add") {} }
        } detail: { Text(verbatim: "Pane") })
        XCTAssertTrue(drawn.contains { $0.id == "bar" }, "\(drawn)")
        XCTAssertEqual(drawn.filter { $0.covered == true }.map(\.id), [])
    }

    /// A loading state that fills a Mac window on a ground of its own, its
    /// frame the window's, under the toolbar, has its message read where it
    /// is drawn: alone, and with a picture over it, whose colors are none of
    /// the message's (a 2026-12-20 QA trial read neither).
    func testAMacLoadingMessageFillingTheWindowIsReadUnderItsToolbar() throws {
        let (grey, ground) = (Color(.sRGB, red: 0.3, green: 0.3, blue: 0.3), Color(.sRGB, red: 1, green: 1, blue: 1))
        for picture in [false, true] {
            let drawn = try elements(NavigationStack {
                ProgressView { Text(verbatim: "Loading your garden…").foregroundStyle(grey) }
                    .frame(maxWidth: .infinity, maxHeight: .infinity).background(ground).accessibilityIdentifier("loading")
                    .overlay { if picture { Rectangle().fill(.black).frame(width: 144, height: 72).offset(y: -100) } }
                    .navigationTitle("Garden").toolbar { Button("Add") {} }
            }, height: 600)
            let bar = try XCTUnwrap(drawn.first { $0.role == "toolbar" }, "\(drawn)").frame
            let loading = try XCTUnwrap(drawn.first { $0.role == "progress" }, "\(drawn)")
            XCTAssertLessThan(loading.frame[1], bar[1] + bar[3], "its frame runs under the toolbar")
            XCTAssertEqual(loading.background, "#FFFFFF", "\(loading)")
            let ink = try XCTUnwrap(loading.foreground.flatMap { UInt32($0.dropFirst(), radix: 16) }, "\(loading)")
            XCTAssertEqual(Double(ink & 0xFF), 0.3 * 255, accuracy: 10, "\(loading)")
            XCTAssertNil(loading.covered)
        }
    }

    /// The words a sheet covers are none of its window's drawings: a button
    /// of the sheet over them would be read where they are.
    func testWordsASheetCoversAreNotDrawn() throws {
        _ = NSApplication.shared
        Accessibility.enable()
        func words(sheet: Bool) -> Int {
            let canvas = Canvas(Variant("mac", platform: "Mac", width: 400, height: 300), whole: false)
            defer { canvas.close() }
            canvas.place(NSHostingView(rootView: Text(verbatim: "Under").frame(width: 400, height: 300).sheet(isPresented: .constant(sheet)) {
                Text(verbatim: "Over").frame(width: 380, height: 260)
            }))
            return canvas.drawings.words.count
        }
        XCTAssertEqual([words(sheet: false), words(sheet: true)], [1, 1])
    }

    /// A grouped Form's switch, on or off, draws no words, and a calendar
    /// the system's: neither has a text color. A compact `DatePicker`'s is
    /// its digits', never its border's; a text the app draws at 1.5:1
    /// beside them is read as faint as it is.
    func testAFormsSwitchHasNoTextColorAndADatePickersIsItsDigits() throws {
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        for dark in [false, true] {
            let drawn = try elements(Form {
                Toggle(isOn: .constant(false)) { Text(verbatim: "Packed") }.accessibilityIdentifier("off")
                Toggle(isOn: .constant(true)) { Text(verbatim: "Ice Pack") }.accessibilityIdentifier("on")
                // The first field has the focus, its month on a blue fill.
                DatePicker(selection: .constant(day), displayedComponents: .date) { Text(verbatim: "Focused") }.accessibilityIdentifier("focused")
                DatePicker(selection: .constant(day), displayedComponents: .date) { Text(verbatim: "Day") }.accessibilityIdentifier("day")
                DatePicker(selection: .constant(day)) { Text(verbatim: "Time") }.accessibilityIdentifier("time")
                DatePicker(selection: .constant(day), displayedComponents: .date) { Text(verbatim: "Month") }
                    .datePickerStyle(.graphical).accessibilityIdentifier("month")
                Text(verbatim: "Made this morning").foregroundStyle(Color(white: dark ? 0.3 : 0.8)).accessibilityIdentifier("faint")
            }.formStyle(.grouped), dark: dark, height: 600)
            func one(_ id: String) throws -> Element { try XCTUnwrap(drawn.first { $0.id == id }, "\(id) of \(drawn)") }
            for id in ["off", "on", "month"] { XCTAssertNil(try one(id).foreground, "\(id), dark \(dark)") }
            for id in ["day", "time"] { XCTAssertGreaterThan(try contrast(one(id)), 4.5, "\(id), dark \(dark): \(drawn)") }
            let (focused, faint) = (try one("focused"), try one("faint"))
            XCTAssertTrue(focused.foreground == nil || contrast(focused) > 4.5, "dark \(dark): \(focused)")
            XCTAssertTrue((1.3...1.9).contains(contrast(faint)), "dark \(dark): \(faint)")
        }
    }
}

/// What a Mac capture says it leaves out of a sheet's locale.
@MainActor
final class MacCanvasApproximationTests: XCTestCase {
    /// This macOS's SwiftUI has the hosting view's environment override (a
    /// sheet is drawn in the variant's locale, HostTests), so a Mac
    /// capture does not say its sheets are drawn in the host's.
    func testAMacCaptureDoesNotSayItsSheetsAreInTheHostsLocaleWhereTheyAreNot() {
        let variant = Variant("mac-es", platform: "Mac", width: 800, height: 600, locale: "es_ES")
        XCTAssertFalse(Canvas.approximations(of: variant).contains { $0.hasPrefix("a sheet is drawn in the host's locale") }, "\(Canvas.approximations(of: variant))")
    }
}

