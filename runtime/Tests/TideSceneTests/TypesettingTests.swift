import CoreGraphics
import SwiftUI
import XCTest

@testable import TideScene

final class TypesettingTests: XCTestCase {
    /// `view`'s pixels in `locale`.
    @MainActor
    private func pixels(_ view: some View, _ locale: String) throws -> Data {
        let shown = view.font(.system(size: 40)).foregroundStyle(.black).environment(\.locale, Locale(identifier: locale))
        return try XCTUnwrap(ImageRenderer(content: shown).cgImage?.dataProvider?.data) as Data
    }

    /// Words drawn as they are and a string catalog's are in one face in
    /// each locale written in Chinese characters or Korean, one the system
    /// has no face of its own for (`nan-Hant`) too.
    @MainActor
    func testWordsAsTheyAreAreInTheFaceOfTheCatalogsBesideThem() throws {
        let words = "骨直，。"
        let strings = FileManager.default.temporaryDirectory.appendingPathComponent("tide-typesetting-\(UUID().uuidString).bundle")
        defer { try? FileManager.default.removeItem(at: strings) }
        let locales = ["zh-Hans", "zh-Hant", "zh-HK", "ja", "ko", "nan-Hant"]
        for locale in locales {
            let table = strings.appendingPathComponent("\(locale).lproj")
            try FileManager.default.createDirectory(at: table, withIntermediateDirectories: true)
            try "\"words\" = \"\(words)\";\n".write(to: table.appendingPathComponent("Localizable.strings"), atomically: true, encoding: .utf8)
        }
        let catalog = try XCTUnwrap(Bundle(url: strings))
        for locale in locales {
            XCTAssertEqual(
                try pixels(Text(verbatim: words).typesetInItsLocale(), locale),
                try pixels(Text("words", bundle: catalog).typesetInItsLocale(), locale), locale
            )
        }
    }

    /// In a locale of another script Chinese characters stay in the face the
    /// person's own languages choose.
    @MainActor
    func testAnotherScriptsLocaleSaysNoLanguage() throws {
        for locale in ["en", "ar"] {
            XCTAssertEqual(try pixels(Text(verbatim: "骨直，。").typesetInItsLocale(), locale), try pixels(Text(verbatim: "骨直，。"), locale), locale)
        }
    }
}
