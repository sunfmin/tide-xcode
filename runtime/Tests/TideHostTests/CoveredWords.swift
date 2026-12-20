import Foundation
import SwiftUI
import XCTest

@testable import TideHost

/// A loading message under a picture's overlay, as an app's loading state
/// drew it in a 2026-12-20 QA trial, and texts under each other drawing
/// SwiftUI lays over one, beside the same drawings that hide no words:
/// drawn by the Mac canvas as they are, and by the iOS host from `source`.
struct CoveredWords: View {
    private let green = Color(.sRGB, red: 0.91, green: 0.93, blue: 0.86)

    private func words(_ id: String) -> some View {
        Text(verbatim: "Loading your garden").foregroundStyle(.black).accessibilityIdentifier(id)
    }

    /// Opaque on its left `share`, clear on the rest.
    private func drawing(_ share: CGFloat) -> some View {
        Canvas { context, size in
            context.fill(Path(CGRect(x: 0, y: 0, width: size.width * share, height: size.height)), with: .color(green))
        }
    }

    var body: some View {
        VStack(spacing: 8) {
            ProgressView { Text(verbatim: "Loading your garden").foregroundStyle(.black) }.accessibilityIdentifier("covered-progress")
                .overlay {
                    HStack { ForEach(0..<5, id: \.self) { _ in Circle().fill(.brown).frame(width: 8, height: 8) } }
                        .frame(width: 130, height: 80).background(green, in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                }
            words("covered-color").overlay { green }
            words("covered-canvas").overlay { drawing(0.8) }
            words("covered-gradient").overlay { LinearGradient(colors: [green, .brown], startPoint: .top, endPoint: .bottom) }
            Button {} label: { words("label").overlay(alignment: .leading) { green.frame(width: 100) } }
                .buttonStyle(.plain).accessibilityIdentifier("covered-button")
            words("less-than-half").overlay { drawing(0.3) }
            words("translucent").overlay { green.opacity(0.3) }
            words("blended").overlay { green.blendMode(.multiply) }
            words("framed").overlay { RoundedRectangle(cornerRadius: 4).strokeBorder(.brown, lineWidth: 2) }
            HStack { green.frame(width: 40, height: 20); words("beside") }
            words("on-a-picture").padding(4).background { drawing(1) }
            ZStack { words("raised").zIndex(1); green.frame(width: 200, height: 20) }
        }
        .background(.white)
    }

    /// This view, as a file of an app declares it.
    static var source: String {
        get throws {
            let file = try String(contentsOfFile: #filePath, encoding: .utf8)
            let start = try XCTUnwrap(file.range(of: "struct CoveredWords")), end = try XCTUnwrap(file.range(of: "    /// This view, as"))
            return "\n" + file[start.lowerBound..<end.lowerBound] + "}\n"
        }
    }

    /// Those `elements` covered are the ones an opaque drawing hides more
    /// than half of, with no color, and every other is read in its own.
    static func check(_ elements: [Element], _ host: String, file: StaticString = #filePath, line: UInt = #line) throws {
        let covered = ["covered-progress", "covered-color", "covered-canvas", "covered-gradient", "covered-button"]
        let shown = ["less-than-half", "translucent", "blended", "framed", "beside", "on-a-picture", "raised"]
        XCTAssertEqual(elements.filter { $0.covered == true }.map(\.id).sorted(), covered.sorted(), "\(host): \(elements)", file: file, line: line)
        for id in covered {
            let element = try XCTUnwrap(elements.first { $0.id == id }, "\(host): \(id)", file: file, line: line)
            XCTAssertNil(element.foreground, "\(host): \(id)", file: file, line: line)
        }
        for id in shown {
            let element = try XCTUnwrap(elements.first { $0.id == id }, "\(host): \(id)", file: file, line: line)
            XCTAssertNotNil(element.foreground, "\(host): \(id)", file: file, line: line)
        }
    }
}
