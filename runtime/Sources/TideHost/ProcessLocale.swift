import Foundation

/// The locale the host's process reads as its current one. SwiftUI gives a
/// window it makes itself, a Mac `.sheet`'s, the process's locale, not the
/// presenting view's (measured on macOS 27.2, `HostTests`): on a device set to a locale the two
/// are the same, so a canvas makes the process's its variant's before it
/// draws or reads a frame. Held in the in-memory argument domain, never
/// written to the host's preferences.
@MainActor
enum ProcessLocale {
    /// The identifier last made current here; nil before the first.
    private static var current: String?

    /// Makes `identifier` the current locale, answering whether it was not
    /// already: a drawn sheet takes it at the next turn of the run loop.
    /// Refused where Foundation cannot be told to read it again.
    @discardableResult
    static func use(_ identifier: String) throws -> Bool {
        guard identifier != current else { return false }
        guard let reset else {
            throw HostError.refused("this macOS has no _CFLocaleResetCurrent: a sheet would be drawn in the host's locale, not \(identifier)")
        }
        let defaults = UserDefaults.standard
        var arguments = defaults.volatileDomain(forName: UserDefaults.argumentDomain)
        arguments["AppleLocale"] = identifier
        defaults.setVolatileDomain(arguments, forName: UserDefaults.argumentDomain)
        // Foundation keeps the current locale it first read until told to
        // read it again (macOS 27.2).
        reset()
        current = identifier
        return true
    }

    private static let reset: (@convention(c) () -> Void)? = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "_CFLocaleResetCurrent")
        .map { unsafeBitCast($0, to: (@convention(c) () -> Void).self) }
}
