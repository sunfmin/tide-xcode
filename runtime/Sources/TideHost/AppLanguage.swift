import CoreText
import SwiftUI
import TideScene
#if os(macOS)
import AppKit
#else
import UIKit
#endif

/// The language the platform draws an app in: its process's, read as it
/// starts. The system's own words are in it ("Back", "Search", a date
/// picker's accessibility name), and characters several languages share are
/// in its face: an app set to Urdu has its Arabic letters in Nastaliq, one
/// set to Chinese its characters in a Chinese face (macOS and iOS 27.2).
/// SwiftUI's `\.locale` reaches only the strings SwiftUI looks up. A host
/// draws variants of any language in one process, so what looks up a
/// system's word is answered in the variant's being drawn; and as a system
/// font keeps the face it first fell back to, whatever the process's
/// language turns to, the face is given to what is drawn.
@MainActor
enum AppLanguage {
    /// Answers the system's words in `locale`'s language from now on: each
    /// canvas says its own before it lays out, draws or reads.
    static func use(_ locale: Locale) {
        _ = wordsAvailable
        language = locale.language
    }

    /// What a capture of `locale` leaves in the host's language.
    static func approximations(of locale: Locale) -> [String] {
        var found: [String] = []
        if hasFaceOfItsOwn(locale) { found.append(faceLeft) }
        let host = Locale.preferredLanguages.first.map { Locale.Language(identifier: $0).languageCode }
        if locale.language.languageCode != host {
            found.append(wordsAvailable
                ? "an accessibility name the system gives a symbol, such as that of a button of an icon alone, is in the host's language, not the variant's"
                : "the system's own words, such as a back button's \"Back\", are in the host's language, not the variant's: this system looks none up in another")
            found.append(processFormat)
        }
        if line(in: locale.language) != line(in: nil) { found.append(lineLeft) }
        return found
    }

    /// Swift Charts formats `AxisValueLabel(format:)` in `Locale.current`,
    /// not in `\.locale`: the host's, in every variant (QA trial of 0.1.139).
    private static let processFormat = "a format given to a framework in place of a `Text`, such as Swift Charts' `AxisValueLabel(format:)`, draws in the host's language, not the variant's, as it reads the process's locale; a device set to the variant's language draws it in that, and so does a label drawn as a `Text` given the format (`tide-xcode help screens`, a log)"

    private static let lineLeft = "a text has the line of the host's language, lower or taller than the variant's: words that fit here may be cut or run into others in an app opened in it. `tide-xcode evidence` and `release screenshots` run the app in the variant's language, and draw its line"

    #if os(macOS)
    private static let faceLeft = "text SwiftUI draws from no string catalog, such as a formatted date, is in the typeface of the host's language, not the variant's"
    #else
    private static let faceLeft = "a formatted date SwiftUI draws, and a toolbar button's text, may be in the typeface of the host's language, not the variant's; a picker's value is in the style of the variant's language, and may be of another cut than an app set to it shows"
    #endif

    /// Set on the main thread; a word looked up off it reads it too.
    nonisolated(unsafe) private static var language: Locale.Language?

    /// Whether this system looks a string up in a language asked for.
    /// Teaches, once, the lookup every system framework's words go through
    /// to answer `language`'s. The app's own strings are left as they are.
    private static let wordsAvailable: Bool = {
        guard #available(macOS 15.4, iOS 18.4, *) else { return false }
        let selector = #selector(Bundle.localizedString(forKey:value:table:))
        guard let method = class_getInstanceMethod(Bundle.self, selector) else { return false }
        typealias LookUp = @convention(c) (Bundle, Selector, NSString, NSString?, NSString?) -> NSString
        let own = unsafeBitCast(method_getImplementation(method), to: LookUp.self)
        let answer: @convention(block) (Bundle, NSString, NSString?, NSString?) -> NSString = { bundle, key, value, table in
            guard let language, bundle.bundlePath.contains("/System/Library/") else { return own(bundle, selector, key, value, table) }
            return bundle.localizedString(forKey: key as String, value: value as String?, table: table as String?, localizations: [language]) as NSString
        }
        method_setImplementation(method, imp_implementationWithBlock(answer))
        return true
    }()

    /// Whether text of `locale`'s language is drawn in another face than
    /// this process draws it in: only then is anything given, so every other
    /// language's frames are as the platform draws them. Asked of the name
    /// the language has in itself, which is in its own letters.
    static func hasFaceOfItsOwn(_ locale: Locale) -> Bool {
        if let known = faces[locale.identifier] { return known }
        let language = locale.language
        let name = (language.languageCode.flatMap { locale.localizedString(forLanguageCode: $0.identifier) } ?? "") as CFString
        let font = CTFontCreateUIFontForLanguage(.system, 17, nil)!
        let range = CFRange(location: 0, length: CFStringGetLength(name))
        let own = CTFontCreateForStringWithLanguage(font, name, range, language.minimalIdentifier as CFString)
        let differs = CTFontCopyPostScriptName(own) != CTFontCopyPostScriptName(CTFontCreateForString(font, name, range))
        faces[locale.identifier] = differs
        return differs
    }

    private static var faces: [String: Bool] = [:]

    /// `words` in the language `layers`, what is drawn where they are, draw
    /// them in, and whether they are drawn cut: `locale`'s, where it gives
    /// them another face than this process and a layer draws that face, or
    /// none is told. Nastaliq is narrower than the Arabic face, 125 pt for
    /// 165 (macOS 27.3). A cut is read there from the ellipsis drawn, which
    /// has a character of its own where joined letters have none: in the
    /// picture ۰۰۰ is three dots alike too, and a small one's dots are one.
    static func asDrawn(_ words: NSAttributedString?, in locale: Locale, by layers: @autoclosure () -> [CALayer]) -> (words: NSAttributedString?, cut: Bool) {
        guard let words, hasFaceOfItsOwn(locale) else { return (words, false) }
        let set = NSMutableAttributedString(attributedString: words)
        words.enumerateAttributes(in: NSRange(location: 0, length: words.length)) { attributes, range, _ in
            // A run of no attributes parts two texts (`Evidence.pieces`).
            if attributes.isEmpty { return }
            set.addAttribute(NSAttributedString.Key(kCTLanguageAttributeName as String), value: locale.language.minimalIdentifier, range: range)
        }
        let layers = layers(), own = faces(of: set).subtracting(faces(of: words))
        guard !own.isEmpty, layers.isEmpty || layers.contains(where: { layer in DrawnFonts.of(layer).contains { own.contains($0.name) } }) else { return (words, false) }
        return (set, !words.string.contains("…") && layers.contains { layer in DrawnFonts.lines(of: layer).contains { $0.contains("…") } })
    }

    /// The names of the fonts `words` are set in, those they fall back to.
    private static func faces(of words: NSAttributedString) -> Set<String> {
        let runs = CTLineGetGlyphRuns(CTLineCreateWithAttributedString(words)) as? [CTRun] ?? []
        return Set(runs.compactMap { run in
            (CTRunGetAttributes(run) as NSDictionary)[kCTFontAttributeName].map { CTFontCopyPostScriptName($0 as! CTFont) as String }
        })
    }

    /// The height of the body style's line in an app that runs in
    /// `language`, or, with none, in this process.
    private static func line(in language: Locale.Language?) -> CGFloat {
        #if os(macOS)
        let font = NSFont.preferredFont(forTextStyle: .body)
        let own = language.flatMap { NSFont(descriptor: font.fontDescriptor.addingAttributes([spoken: $0.minimalIdentifier]), size: font.pointSize) } ?? font
        return own.ascender - own.descender
        #else
        return UIFont.preferredFont(forTextStyle: .body, compatibleWith: UITraitCollection { $0.typesettingLanguage = language?.inItsCode }).lineHeight
        #endif
    }

    #if os(macOS)
    /// The language an app must be started in to draw `locale` with the
    /// line it has there, where one that runs in `running` gives it another;
    /// nil where that one draws it. No view can be given it instead: a text
    /// of a string catalog, a date or a number keeps its process's line
    /// whatever language is said around it (docs/adr/0161).
    static func toStart(in locale: Locale, besides running: Locale.Language) -> String? {
        line(in: locale.language) == line(in: running) ? nil : locale.language.minimalIdentifier
    }

    /// The arguments that start an app in `language`, before those of the
    /// person's, `after`, which choose the face of what it shares with
    /// another; none for nil.
    static func arguments(_ language: String?, after: [String]) -> [String] {
        language.map { ["-AppleLanguages", "(" + ([$0] + after).map { "\"\($0)\"" }.joined(separator: ", ") + ")"] } ?? []
    }

    /// Answers `locale`'s words while `body` runs, as `AppDirection.using`.
    static func using(_ locale: Locale, _ body: () -> Void) {
        let before = language
        use(locale)
        body()
        language = before
    }

    /// Gives each text field under `view`, the window's title and a field's
    /// prompt among them, the face of `locale`'s language and the line its
    /// text styles have there, answering whether that changed any: its font
    /// then falls back as an app's in that language does, and is as tall.
    /// A title at Latin's line is cut in Urdu's Nastaliq, Burmese, Khmer
    /// and Tibetan (docs/adr/0151-a-mac-title-has-its-languages-line.md).
    /// SwiftUI and AppKit set a font anew as they update, so each turn
    /// gives it again.
    static func give(_ view: NSView, _ locale: Locale) -> Bool {
        let language = locale.language.minimalIdentifier, faced = hasFaceOfItsOwn(locale)
        var changed = false
        for field in Canvas.views(in: view).compactMap({ $0 as? NSTextField }) {
            guard let font = field.font, font.fontDescriptor.object(forKey: spoken) == nil else { continue }
            var descriptor = font.fontDescriptor.addingAttributes([spoken: language])
            if faced, let list = CTFontCopyDefaultCascadeListForLanguages(font, [language] + Locale.preferredLanguages as CFArray) {
                descriptor = descriptor.addingAttributes([.cascadeList: list])
            }
            guard let own = NSFont(descriptor: descriptor, size: font.pointSize),
                  faced || own.ascender != font.ascender || own.descender != font.descender else { continue }
            field.font = own
            changed = true
        }
        return changed
    }

    /// The language a font's line is as tall as, Core Text's own attribute,
    /// in no header: a text style's is its process's without it (macOS 27.3).
    private static let spoken = NSFontDescriptor.AttributeName("CTFontDescriptorLanguageAttribute")
    #else
    /// Gives what `window` draws the face of `locale`'s language. By the
    /// trait alone UIKit sets a bar's title in another cut of Nastaliq than
    /// an app run in Urdu does, its first گ cut flat at the label's side;
    /// by the language said on the words, in the app's own (iOS 27.3).
    static func give(_ window: UIWindow, _ locale: Locale) {
        let own = hasFaceOfItsOwn(locale) ? locale.language.inItsCode : nil
        window.traitOverrides.typesettingLanguage = own
        guard let own else { return }
        let every = UINavigationBar.appearance(), bars = UINavigationBar.appearance(for: UITraitCollection { $0.typesettingLanguage = own })
        /// What the app gives every bar's, and has given this language's.
        func said(_ every: [NSAttributedString.Key: Any]?, _ given: [NSAttributedString.Key: Any]?) -> [NSAttributedString.Key: Any] {
            (every ?? [:]).merging(given ?? [:]) { $1 }.merging([.languageIdentifier: own.minimalIdentifier]) { $1 }
        }
        bars.largeTitleTextAttributes = said(every.largeTitleTextAttributes, bars.largeTitleTextAttributes)
        bars.titleTextAttributes = said(every.titleTextAttributes, bars.titleTextAttributes)
    }
    #endif
}
