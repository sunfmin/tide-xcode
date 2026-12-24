import SwiftUI
import XCTest

@testable import TideHost

/// Lines of dense characters at 13 pt over a `Canvas`, each in the face of
/// its own language, regular and semibold, pale on dark or dark on pale,
/// from a whole point and from a half, where smoothing fills other pixels;
/// and one of them whose last characters lie on a shape near their own color.
/// A 2026-12-24 QA trial (macOS, dark, nan-Hant) read the strokes of "閣"
/// and "滑" as a pale shape under the words, 1.24:1 where they show 14:1.
struct DenseWords: View {
    static let said = [
        ("zh-Hant-TW", "紅閣金滑，逐葉都明，尾溜無必開"), ("zh-Hans", "赢得警察嘉奖，懒猫翻墙，餐馆躁囊"),
        ("ja", "議論警護、機織襲撃、鬱蒼響轟驚"), ("ko", "뺄셈꿰뚫 밟힘 쀍뤯쫿 헒휆 뽋뾻"),
    ]
    private static let weights = [("regular", Font.Weight.regular), ("semibold", .semibold)], starts = [0, 0.5]
    let dark: Bool

    private func color(_ rgb: Int) -> Color {
        Color(.sRGB, red: Double(rgb >> 16 & 0xFF) / 255, green: Double(rgb >> 8 & 0xFF) / 255, blue: Double(rgb & 0xFF) / 255)
    }

    private func line(_ id: String, _ said: (String, String), _ weight: Font.Weight, from x: Double = 0, shape: CGRect = .zero) -> some View {
        Text(verbatim: said.1).font(.system(size: 13, weight: weight)).foregroundStyle(color(dark ? 0xF6EBDC : 0x2A1E18))
            .typesettingLanguage(Locale.Language(identifier: said.0)).fixedSize()
            .accessibilityIdentifier(id).padding(.leading, x).frame(width: 340, height: 22, alignment: .leading)
            .background {
                SwiftUI.Canvas { context, size in
                    context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(color(dark ? 0x2A1E18 : 0xF6EBDC)))
                    context.fill(Path(shape), with: .color(color(dark ? 0xA89C8E : 0x6E625A)))
                }
                .accessibilityHidden(true)
            }
    }

    var body: some View {
        VStack(spacing: 2) {
            ForEach(Self.said, id: \.0) { said in
                ForEach(Self.weights, id: \.0) { weight in
                    ForEach(Self.starts, id: \.self) { x in line("\(said.0)-\(weight.0)-\(x)", said, weight.1, from: x) }
                }
            }
            line("on-shape", Self.said[0], .regular, shape: CGRect(x: 141, y: 0, width: 60, height: 22))
        }
        .dynamicTypeSize(.large)
    }

    /// Asserts that `elements`, a capture of it, read each line at about the
    /// 14:1 it shows, and the one that runs onto a shape at what it shows there.
    static func check(_ elements: [Element], _ at: String) throws {
        let lines = said.flatMap { said in weights.flatMap { weight in starts.map { "\(said.0)-\(weight.0)-\($0)" } } }
        for id in lines + ["on-shape"] {
            let line = try XCTUnwrap(elements.first { $0.id == id }, "\(at): \(elements)")
            func rgb(_ hex: String?) -> UInt32? { hex.flatMap { UInt32($0.dropFirst(), radix: 16) } }
            guard let text = rgb(line.foreground), let ground = rgb(line.background) else {
                XCTFail("\(at): no color: \(line)")
                continue
            }
            let contrast = TideHost.Pixels.contrast(text, ground)
            if id == "on-shape" { XCTAssertLessThan(contrast, 3, "\(at): \(line)") } else { XCTAssertGreaterThan(contrast, 12, "\(at): \(line)") }
        }
    }
}
