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
    /// each locale whose language draws its script its own way, one the
    /// system has no face of its own for (`nan-Hant`) too.
    @MainActor
    func testWordsAsTheyAreAreInTheFaceOfTheCatalogsBesideThem() throws {
        let strings = FileManager.default.temporaryDirectory.appendingPathComponent("tide-typesetting-\(UUID().uuidString).bundle")
        defer { try? FileManager.default.removeItem(at: strings) }
        var drawn = ["ur": "پتنگ کی ڈور", "ks": "پتنگ کی ڈور", "bg": "здравей"]
        for locale in ["zh-Hans", "zh-Hant", "zh-HK", "ja", "ko", "nan-Hant"] { drawn[locale] = "骨直，。" }
        for (locale, words) in drawn {
            let table = strings.appendingPathComponent("\(locale).lproj")
            try FileManager.default.createDirectory(at: table, withIntermediateDirectories: true)
            try "\"words\" = \"\(words)\";\n".write(to: table.appendingPathComponent("Localizable.strings"), atomically: true, encoding: .utf8)
        }
        let catalog = try XCTUnwrap(Bundle(url: strings))
        for (locale, words) in drawn {
            XCTAssertEqual(
                try pixels(Text(verbatim: words).typesetInItsLocale(), locale),
                try pixels(Text("words", bundle: catalog).typesetInItsLocale(), locale), locale
            )
        }
    }

    /// UIKit tells a list's row and a bar's title the language's code alone
    /// (iOS 27.3): the code said is the whole language, its script and its
    /// region in it, for every locale the system has.
    func testTheCodeSaidAloneIsTheWholeLanguage() throws {
        for id in Locale.availableIdentifiers + ["pa-Aran", "ks-Aran", "nan-Hant"] {
            let language = Locale(identifier: id).language
            let code = try XCTUnwrap(language.inItsCode.languageCode, id)
            XCTAssertEqual(Locale.Language(identifier: code.identifier).maximalIdentifier, language.maximalIdentifier, id)
        }
    }

    /// Of every language the system has a locale of, each that draws its
    /// letters its own way is said, and no other: there Chinese characters
    /// stay in the face the person's own languages choose.
    @MainActor
    func testTheLanguagesSaidAreThoseTheSystemDrawsTheirOwnWay() throws {
        var read = Set<String>(), own = Set<String>()
        for id in Locale.availableIdentifiers.sorted() {
            let locale = Locale(identifier: id)
            // Chinese, Japanese and Korean: the test above.
            guard let code = locale.language.languageCode?.identifier, let script = locale.language.script?.identifier,
                  !["Hans", "Hant", "Jpan", "Kore"].contains(script), read.insert("\(code)-\(script)").inserted,
                  let used = locale.exemplarCharacterSet else { continue }
            let letters = (0x41..<0x3000).compactMap(Unicode.Scalar.init).filter { used.contains($0) && $0.properties.isAlphabetic && $0.properties.generalCategory != .nonspacingMark }.prefix(100)
            guard !letters.isEmpty else { continue }
            let alone = letters.map(String.init).joined(separator: " ")
            let words = Text(verbatim: alone + " 骨直，。").fixedSize()
            let differs = try pixels(Text(verbatim: alone).fixedSize(), id) != pixels(Text(verbatim: alone).fixedSize().typesettingLanguage(locale.language), id)
            if differs { own.insert("\(code)-\(script)") }
            XCTAssertEqual(try pixels(words.typesetInItsLocale(), id), try pixels(words.typesettingLanguage(locale.language, isEnabled: differs), id), id)
        }
        XCTAssertTrue(own.isSuperset(of: ["ur-Aran", "ks-Aran"]), "\(own)")
        XCTAssertTrue(own.isDisjoint(with: ["en-Latn", "fa-Arab", "ar-Arab"]), "\(own)")
    }
}
