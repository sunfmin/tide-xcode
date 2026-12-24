import SwiftUI

extension View {
    /// Draws the characters Chinese, Japanese and Korean share in the face
    /// of the view's locale, for the app's root to end with. A `Text` of the
    /// string catalog carries its language; what a person wrote,
    /// `Text(verbatim:)`, carries none, and its "，。" are drawn as another
    /// language's beside the catalog's. In a locale of another script
    /// nothing is said: the person's own languages choose the face.
    public func typesetInItsLocale() -> some View {
        modifier(LocaleTypesetting())
    }
}

private struct LocaleTypesetting: ViewModifier {
    @Environment(\.locale) private var locale
    private static let shared: Set<Locale.Script> = [.hanSimplified, .hanTraditional, .japanese, .korean]

    func body(content: Content) -> some View {
        content.typesettingLanguage(locale.language, isEnabled: locale.language.script.map(Self.shared.contains) == true)
    }
}
