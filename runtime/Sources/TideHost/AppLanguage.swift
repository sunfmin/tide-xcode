import CoreText
import SwiftUI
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
                ? "an accessibility name the system gives a symbol, such as that of a back button with no text, is in the host's language, not the variant's"
                : "the system's own words, such as a back button's \"Back\", are in the host's language, not the variant's: this system looks none up in another")
        }
        return found
    }

    #if os(macOS)
    private static let faceLeft = "text SwiftUI draws from no string catalog, such as a formatted date, is in the typeface of the host's language, not the variant's"
    #else
    private static let faceLeft = "a formatted date SwiftUI draws is in the typeface of the host's language, not the variant's; a bar button's text, the back button's among it, is too; a bar's title and a picker's value are in the style of the variant's language, and may be of another cut than an app set to it shows"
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

    #if os(macOS)
    /// Answers `locale`'s words while `body` runs, as `AppDirection.using`.
    static func using(_ locale: Locale, _ body: () -> Void) {
        let before = language
        use(locale)
        body()
        language = before
    }

    /// Gives each text field under `view`, the window's title and a field's
    /// prompt among them, the face of `locale`'s language, answering whether
    /// that changed any: its font then falls back as an app's in that
    /// language does. SwiftUI and AppKit set a font anew as they update, so
    /// each turn gives it again.
    static func give(_ view: NSView, _ locale: Locale) -> Bool {
        guard hasFaceOfItsOwn(locale) else { return false }
        let languages = [locale.language.minimalIdentifier] + Locale.preferredLanguages
        var changed = false
        for field in Canvas.views(in: view).compactMap({ $0 as? NSTextField }) {
            guard let font = field.font, font.fontDescriptor.object(forKey: .cascadeList) == nil,
                  let list = CTFontCopyDefaultCascadeListForLanguages(font, languages as CFArray) else { continue }
            field.font = NSFont(descriptor: font.fontDescriptor.addingAttributes([.cascadeList: list]), size: font.pointSize)
            changed = true
        }
        return changed
    }
    #else
    /// Gives `window` the face of `locale`'s language, which all in it takes
    /// but a bar button's text.
    static func give(_ window: UIWindow, _ locale: Locale) {
        _ = barButtonsKept
        window.traitOverrides.typesettingLanguage = hasFaceOfItsOwn(locale) ? locale.language : nil
    }

    /// Teaches a bar's button, once, to keep the face of the process's
    /// language in a window given another: with the window's, UIKit
    /// (iOS 27.2) finds its text not to fit and hides it, leaving a back
    /// button its chevron alone, where an app in Urdu shows the words.
    private static let barButtonsKept: Void = {
        let selector = #selector(UIView.didMoveToSuperview)
        guard let button = NSClassFromString("_UIModernBarButton"), let method = class_getInstanceMethod(button, selector) else { return }
        let own = unsafeBitCast(method_getImplementation(method), to: (@convention(c) (UIView, Selector) -> Void).self)
        let answer: @convention(block) (UIView) -> Void = { view in
            MainActor.assumeIsolated {
                if view.traitCollection.typesettingLanguage != nil, let mine = Locale.preferredLanguages.first {
                    view.traitOverrides.typesettingLanguage = Locale.Language(identifier: mine)
                }
            }
            own(view, selector)
        }
        class_replaceMethod(button, selector, imp_implementationWithBlock(answer), method_getTypeEncoding(method))
    }()
    #endif
}
