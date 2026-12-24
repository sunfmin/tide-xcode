import SwiftUI

extension View {
    /// Draws what a person wrote in the face of the view's locale, for the
    /// app's root to end with, where the locale's language draws a script it
    /// shares its own way: Chinese, Japanese and Korean their characters,
    /// Urdu and Kashmiri the Arabic script, in Nastaliq, Bulgarian some
    /// Cyrillic letters. A `Text` of the string catalog carries its language;
    /// `Text(verbatim:)` carries none, and is drawn as another language's
    /// beside the catalog's. In any other locale nothing is said: the
    /// person's own languages choose the face. A `Text` joined with another
    /// or with an image loses what a view says: `Text.typeset(in:)`.
    public func typesetInItsLocale() -> some View {
        modifier(LocaleTypesetting())
    }
}

extension Text {
    /// Words drawn in `locale`'s face where `typesetInItsLocale` would, said
    /// on the words themselves, so that it holds where they are joined with
    /// another `Text` or an image.
    public func typeset(in locale: Locale) -> Text {
        typesettingLanguage(locale.language, isEnabled: locale.language.drawsItsOwnWay)
    }
}

private struct LocaleTypesetting: ViewModifier {
    @Environment(\.locale) private var locale

    func body(content: Content) -> some View {
        content.typesettingLanguage(locale.language.inItsCode, isEnabled: locale.language.drawsItsOwnWay)
    }
}

extension Locale.Language {
    /// The scripts whose every language has a face of its own.
    private static let faces: Set<Locale.Script> = [.hanSimplified, .hanTraditional, .japanese, .korean, .arabicNastaliq]
    /// The languages that draw some letters of another script their own way:
    /// those the system's fonts do, which a test reads from every locale.
    private static let letters: [Locale.Script: Set<Locale.LanguageCode>] = [
        .cyrillic: ["ba", "bg", "sah", "sr"], // Bashkir, Bulgarian, Yakut, Serbian
        .devanagari: ["mr"], // Marathi
    ]

    /// This language with its script and region in its code: `pa-PK` as the
    /// code, not `pa` in Pakistan. UIKit's trait of the language to typeset
    /// in, which a list's row and a bar's title are drawn from, keeps the
    /// code alone (iOS 27.3): `pa-Aran` is Gurmukhi's Punjabi there, and
    /// `zh-Hant` Simplified Chinese.
    package var inItsCode: Locale.Language {
        Locale.Language(languageCode: Locale.LanguageCode(minimalIdentifier))
    }

    fileprivate var drawsItsOwnWay: Bool {
        guard let script, let languageCode else { return false }
        return Self.faces.contains(script) || Self.letters[script]?.contains(languageCode) == true
    }
}

/// The name of a part of a drawing that opens, its chevron right after its
/// last word: the sign at rest that a press opens it. The name is in the
/// face of the view's locale (`Text.typeset(in:)`).
public struct OpeningName: View {
    @Environment(\.locale) private var locale
    private let name: String

    public init(name: String) { self.name = name }

    public var body: some View {
        // Joined to the last word, so it never starts a line of its own.
        (Text(verbatim: name + "\u{2060}\u{00A0}").typeset(in: locale) + Text(Image(systemName: "chevron.forward")).font(.caption2.weight(.semibold)))
            .accessibilityLabel(Text(verbatim: name))
    }
}
