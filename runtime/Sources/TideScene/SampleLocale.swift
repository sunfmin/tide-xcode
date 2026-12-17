import Foundation

/// The locale a prototype's scenarios are built in. A scenario's state holds
/// its sample, what a person wrote, and a person in another locale writes
/// other words. The host builds a scenario in the locale of the variant it
/// draws it in (`ModuleRequest.locale`), so its sample reads as that
/// locale's; its IDs and expectations are the same in every one.
public enum SampleLocale {
    /// The locale being built in; none: the source language's.
    @TaskLocal public static var current: String?

    /// `key`'s words in `table` of `bundle`, a string catalog an app holds
    /// its sample in, in the language of `current` the bundle has, else in
    /// its development language: a key is its own source words, so a
    /// locale the catalog lacks reads as the source's.
    public static func words(_ key: String, table: String = "Sample", bundle: Bundle) -> String {
        let development = bundle.developmentLocalization ?? "en"
        let language = current.flatMap {
            Bundle.preferredLocalizations(from: bundle.localizations, forPreferences: [$0]).first
        } ?? development
        guard let path = bundle.path(forResource: language, ofType: "lproj"), let words = Bundle(path: path) else { return key }
        return words.localizedString(forKey: key, value: key, table: table)
    }

    /// `body`'s answer, built in `locale`.
    public static func building<T>(in locale: String?, _ body: () throws -> T) rethrows -> T {
        try $current.withValue(locale, operation: body)
    }
}
