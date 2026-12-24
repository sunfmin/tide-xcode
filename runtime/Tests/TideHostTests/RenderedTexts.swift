import Foundation
import SwiftUI
import TideScene
import XCTest

@testable import TideHost

/// Texts a `TextRenderer` draws, as an app gives Nastaliq its room: a
/// heading, a pale line, one line cut short, two lines whole, and two over
/// each other; beside them pictures VoiceOver has a name for, one drawn of
/// words and a shape and read as text by its trait: drawn by the Mac canvas
/// as they are, and by the iOS host from `source`.
struct RenderedTexts: View {
    @available(iOS 18, macOS 15, *)
    struct Whole: TextRenderer {
        var displayPadding: EdgeInsets { EdgeInsets(top: 24, leading: 0, bottom: 24, trailing: 0) }
        func draw(layout: Text.Layout, in context: inout GraphicsContext) {
            for line in layout { context.draw(line) }
        }
    }

    var body: some View {
        if #available(iOS 18, macOS 15, *) {
            VStack(alignment: .leading, spacing: 24) {
                Text(verbatim: "The kiln").font(.title).accessibilityAddTraits(.isHeader).textRenderer(Whole()).accessibilityIdentifier("heading")
                Text(verbatim: "Raw bricks").foregroundStyle(Color(white: 0.8)).textRenderer(Whole()).accessibilityIdentifier("pale")
                Text(verbatim: "Waiting for the smoke to clear").lineLimit(1).textRenderer(Whole()).accessibilityIdentifier("cut").frame(width: 120, alignment: .leading)
                Text(verbatim: "Waiting for the smoke to clear").textRenderer(Whole()).accessibilityIdentifier("wrapped").frame(width: 140, alignment: .leading)
                ZStack {
                    Text(verbatim: "Cooling").textRenderer(Whole()).accessibilityIdentifier("under").position(x: 60, y: 20)
                    Text(verbatim: "Burning").textRenderer(Whole()).accessibilityIdentifier("over").position(x: 95, y: 24)
                }
                .frame(width: 160, height: 44)
                Canvas { context, size in
                    context.fill(Path(ellipseIn: CGRect(origin: .zero, size: size)), with: .color(.orange))
                    context.draw(Text(verbatim: "Kiln"), at: CGPoint(x: 40, y: 20))
                }
                .frame(width: 80, height: 40).accessibilityLabel("Kiln").accessibilityAddTraits(.isStaticText).accessibilityIdentifier("canvas")
                Image(systemName: "flame").accessibilityLabel("Fire").accessibilityIdentifier("image")
            }
            .padding(20)
            .foregroundStyle(.black)
            .background(.white)
        }
    }

    /// This view, as a file of an app declares it.
    static var source: String { get throws { try declared("RenderedTexts") } }

    /// Each rendered text is a `text`, judged as one the system draws; each
    /// picture an `image`.
    static func check(_ elements: [Element], _ host: String, file: StaticString = #filePath, line: UInt = #line) throws {
        func element(_ id: String) throws -> Element { try XCTUnwrap(elements.first { $0.id == id }, "\(host): \(id)", file: file, line: line) }
        let texts = ["heading", "pale", "cut", "wrapped", "under", "over"]
        XCTAssertEqual(try (texts + ["canvas", "image"]).map { try element($0).role }, texts.map { _ in "text" } + ["image", "image"], host, file: file, line: line)
        XCTAssertEqual(try texts.map { try element($0).heading }, [true, false, false, false, false, false], host, file: file, line: line)
        XCTAssertEqual(try texts.map { try element($0).truncated }, [false, false, true, false, false, false], host, file: file, line: line)
        XCTAssertEqual(try element("heading").foreground, "#000000", host, file: file, line: line)
        let pale = try XCTUnwrap(element("pale").foreground, host, file: file, line: line)
        XCTAssertGreaterThan(pale, "#C0C0C0", host, file: file, line: line)
        XCTAssertEqual(try element("pale").background, "#FFFFFF", host, file: file, line: line)
        XCTAssertEqual(try element("under").overlaps, [Overlap(words: "Cooling", over: "Burning", element: "over")], host, file: file, line: line)
    }
}
