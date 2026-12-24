import SwiftUI

extension View {
    /// Draws what a person wrote in the face of the view's locale, for the
    /// app's root to end with, where the locale's language draws a script it
    /// shares its own way: Chinese, Japanese and Korean their characters,
    /// Urdu and Kashmiri the Arabic script, in Nastaliq, Bulgarian some
    /// Cyrillic letters. A `Text` of the string catalog carries its language;
    /// `Text(verbatim:)` carries none, and is drawn as another language's
    /// beside the catalog's. In any other locale nothing is said: the
    /// person's own languages choose the face.
    public func typesetInItsLocale() -> some View {
        modifier(LocaleTypesetting())
    }
}

private struct LocaleTypesetting: ViewModifier {
    @Environment(\.locale) private var locale

    /// The scripts whose every language has a face of its own.
    private static let faces: Set<Locale.Script> = [.hanSimplified, .hanTraditional, .japanese, .korean, .arabicNastaliq]
    /// The languages that draw some letters of another script their own way:
    /// those the system's fonts do, which a test reads from every locale.
    private static let letters: [Locale.Script: Set<Locale.LanguageCode>] = [
        .cyrillic: ["ba", "bg", "sah", "sr"], // Bashkir, Bulgarian, Yakut, Serbian
        .devanagari: ["mr"], // Marathi
    ]

    private static func drawsItsOwnWay(_ language: Locale.Language) -> Bool {
        guard let script = language.script, let code = language.languageCode else { return false }
        return faces.contains(script) || letters[script]?.contains(code) == true
    }

    func body(content: Content) -> some View {
        content.typesettingLanguage(locale.language.inItsCode, isEnabled: Self.drawsItsOwnWay(locale.language))
    }
}

extension Locale.Language {
    /// This language with its script and region in its code: `pa-PK` as the
    /// code, not `pa` in Pakistan. UIKit's trait of the language to typeset
    /// in, which a list's row and a bar's title are drawn from, keeps the
    /// code alone (iOS 27.3): `pa-Aran` is Gurmukhi's Punjabi there, and
    /// `zh-Hant` Simplified Chinese.
    package var inItsCode: Locale.Language {
        Locale.Language(languageCode: Locale.LanguageCode(minimalIdentifier))
    }
}
