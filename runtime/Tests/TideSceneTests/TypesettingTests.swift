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

    /// A string catalog whose `words` are `drawn`'s in each locale, and where
    /// it is, for the caller to remove.
    private func catalog(_ drawn: [String: String]) throws -> (URL, Bundle) {
        let strings = FileManager.default.temporaryDirectory.appendingPathComponent("tide-typesetting-\(UUID().uuidString).bundle")
        for (locale, words) in drawn {
            let table = strings.appendingPathComponent("\(locale).lproj")
            try FileManager.default.createDirectory(at: table, withIntermediateDirectories: true)
            try "\"words\" = \"\(words)\";\n".write(to: table.appendingPathComponent("Localizable.strings"), atomically: true, encoding: .utf8)
        }
        return (strings, try XCTUnwrap(Bundle(url: strings)))
    }

    /// Words drawn as they are and a string catalog's are in one face in
    /// each locale whose language draws its script its own way, one the
    /// system has no face of its own for (`nan-Hant`) too.
    @MainActor
    func testWordsAsTheyAreAreInTheFaceOfTheCatalogsBesideThem() throws {
        var drawn = ["ur": "پتنگ کی ڈور", "ks": "پتنگ کی ڈور", "bg": "здравей"]
        for locale in ["zh-Hans", "zh-Hant", "zh-HK", "ja", "ko", "nan-Hant"] { drawn[locale] = "骨直，。" }
        let (strings, catalog) = try catalog(drawn)
        defer { try? FileManager.default.removeItem(at: strings) }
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

    /// A name with its chevron after it is drawn as the string catalog's same
    /// words so joined, which keep their language: what a view says around the
    /// join is lost, and leaves the name in the other face.
    @MainActor
    func testANameWithItsChevronIsInTheFaceItHasAlone() throws {
        let names = ["ur": "پتنگ کی ڈور", "ks": "پتنگ کی ڈور", "zh-Hans": "骨直，。", "ko": "骨直，。", "bg": "здравей"]
        let (strings, catalog) = try catalog(names.mapValues { $0 + "\u{2060}\u{00A0}" })
        defer { try? FileManager.default.removeItem(at: strings) }
        let chevron = Text(Image(systemName: "chevron.forward")).font(.caption2.weight(.semibold))
        for (locale, name) in names {
            let drawn = try pixels(OpeningName(name: name), locale)
            XCTAssertEqual(drawn, try pixels(Text("words", bundle: catalog) + chevron, locale), locale)
            XCTAssertNotEqual(drawn, try pixels((Text(verbatim: name + "\u{2060}\u{00A0}") + chevron).typesetInItsLocale(), locale), locale)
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
            // Its line is its own too: the test below.
            if script == "Aran" { continue }
            XCTAssertEqual(try pixels(words.typesetInItsLocale(), id), try pixels(words.typesettingLanguage(locale.language, isEnabled: differs), id), id)
        }
        XCTAssertTrue(own.isSuperset(of: ["ur-Aran", "ks-Aran"]), "\(own)")
        XCTAssertTrue(own.isDisjoint(with: ["en-Latn", "fa-Arab", "ar-Arab"]), "\(own)")
    }

    /// Nastaliq's strokes rise and hang past the system's line: a tall one,
    /// a deep tail and a tail under a letter that stands high are in the
    /// text's own box at body size, and the first two at every style but the
    /// boldest largest, whose tail ends a point under it.
    @MainActor
    func testNastaliqsStrokesAreInTheTextsBox() throws {
        let every: [Font] = [.caption2, .body, .body.bold(), .title2.bold(), .title.bold(), .largeTitle]
        for (word, fonts) in [("گیا", every), ("کام", every), ("کسٹم", [.body])] {
            for font in fonts {
                let text = Text(verbatim: word).font(font).foregroundStyle(.black).fixedSize()
                    .background(Color.white).padding(40).typesetInItsLocale().environment(\.locale, Locale(identifier: "ur"))
                let image = try XCTUnwrap(ImageRenderer(content: text).cgImage)
                var alpha = [UInt8](repeating: 0, count: image.width * image.height * 4)
                try XCTUnwrap(CGContext(data: &alpha, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                        space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
                    .draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
                // Above and under the box nothing is drawn but its own ink.
                let outside = (Array(0..<40) + Array(image.height - 40..<image.height)).filter { row in
                    (0..<image.width).contains { alpha[(row * image.width + $0) * 4 + 3] > 127 }
                }
                XCTAssertEqual(outside, [], "\(word) \(font)")
            }
        }
    }
}
