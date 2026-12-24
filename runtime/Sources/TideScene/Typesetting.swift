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
    /// Nastaliq has the room its strokes need above and under each line too.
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

    /// Nastaliq's strokes rise and hang past the system's line for it, and
    /// are cut there. The line is this many times as tall, all of it above
    /// the letters: 1.56 em, where the system's Urdu words reach 1.49.
    private static let nastaliqLine: CGFloat = 1.2
    /// And this much more under them, in points at the body size: 0.23 em
    /// and more, for the tail of a م under a letter that stands high. A
    /// symbol beside the words stands as much lower than they do, so no more.
    #if os(macOS)
    @ScaledMetric(relativeTo: .body) private var nastaliqFoot: CGFloat = 3
    #else
    @ScaledMetric(relativeTo: .body) private var nastaliqFoot: CGFloat = 5
    @ScaledMetric(relativeTo: .largeTitle) private var nastaliqTitleFoot: CGFloat = 10
    #endif

    func body(content: Content) -> some View {
        let nastaliq = locale.language.script == .arabicNastaliq
        #if os(iOS)
        let _ = nastaliq ? giveTitlesRoom(in: locale.language.inItsCode) : ()
        #endif
        content.typesettingLanguage(locale.language.inItsCode, isEnabled: locale.language.drawsItsOwnWay)
            .transformEnvironment(\._lineHeightMultiple) { if nastaliq { $0 = Self.nastaliqLine } }
            .baselineOffset(nastaliq ? nastaliqFoot : 0)
    }

    #if os(iOS)
    /// The same room for the titles UIKit draws, which no modifier reaches:
    /// in the bars made from now on in `language`, and no other's. And the
    /// language on their words, which gives them the Nastaliq an app run in
    /// it has: by the trait alone a first گ is cut flat at the title's side.
    private func giveTitlesRoom(in language: Locale.Language) {
        let line = NSMutableParagraphStyle()
        line.lineHeightMultiple = Self.nastaliqLine
        // As UIKit's own: a style of ours wraps, and a long title's last
        // words are gone from its one line with no ellipsis.
        line.lineBreakMode = .byTruncatingTail
        func room(_ own: [NSAttributedString.Key: Any]?, foot: CGFloat) -> [NSAttributedString.Key: Any] {
            (own ?? [:]).merging([.paragraphStyle: line, .baselineOffset: foot, .languageIdentifier: language.minimalIdentifier]) { $1 }
        }
        let every = UINavigationBar.appearance()
        let own = UINavigationBar.appearance(for: UITraitCollection { $0.typesettingLanguage = language })
        own.largeTitleTextAttributes = room(every.largeTitleTextAttributes, foot: nastaliqTitleFoot)
        own.titleTextAttributes = room(every.titleTextAttributes, foot: nastaliqFoot)
    }
    #endif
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
