import SwiftUI

extension View {
    /// Draws what a person wrote in the face of the view's locale, for the
    /// app's root to end with, where the locale's language draws a script it
    /// shares its own way: Chinese, Japanese and Korean their characters,
    /// Urdu and Kashmiri the Arabic script, in Nastaliq, Bulgarian some
    /// Cyrillic letters. A `Text` of the string catalog carries its language;
    /// `Text(verbatim:)` carries none, and is drawn as another language's
    /// beside the catalog's. In any other locale nothing is said: the
    /// person's own languages choose the face. Nastaliq has the room its
    /// strokes need above and under each line too.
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
        let _ = nastaliq ? giveTitlesRoom(in: locale.language) : ()
        #endif
        content.typesettingLanguage(locale.language, isEnabled: Self.drawsItsOwnWay(locale.language))
            .transformEnvironment(\._lineHeightMultiple) { if nastaliq { $0 = Self.nastaliqLine } }
            .baselineOffset(nastaliq ? nastaliqFoot : 0)
    }

    #if os(iOS)
    /// The same room for the titles UIKit draws, which no modifier reaches:
    /// in the bars made from now on in `language`, and no other's.
    private func giveTitlesRoom(in language: Locale.Language) {
        let line = NSMutableParagraphStyle()
        line.lineHeightMultiple = Self.nastaliqLine
        func room(_ own: [NSAttributedString.Key: Any]?, foot: CGFloat) -> [NSAttributedString.Key: Any] {
            (own ?? [:]).merging([.paragraphStyle: line, .baselineOffset: foot]) { $1 }
        }
        let every = UINavigationBar.appearance()
        let own = UINavigationBar.appearance(for: UITraitCollection { $0.typesettingLanguage = language })
        own.largeTitleTextAttributes = room(every.largeTitleTextAttributes, foot: nastaliqTitleFoot)
        own.titleTextAttributes = room(every.titleTextAttributes, foot: nastaliqFoot)
    }
    #endif
}
