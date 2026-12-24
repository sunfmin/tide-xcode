import Foundation

/// The wait before a frame is drawn.
enum Still {
    /// How long what is shown holds still before it is taken as at rest, in
    /// seconds: three of the display's frames, as four turns of the run loop
    /// can pass in one.
    static let held: TimeInterval = 0.05

    /// Takes `turn`s of the run loop while `busy` (a transition), and until
    /// `shown` has been the same for `still` seconds, for at most `bound`.
    /// Answers what is shown then, and whether it held still in time.
    @discardableResult
    static func wait<Shown: Equatable>(within bound: TimeInterval, still: TimeInterval, busy: () -> Bool, shown: () throws -> Shown, turn: () -> Void) rethrows -> (held: Bool, shown: Shown) {
        let deadline = Date().addingTimeInterval(bound)
        var last = try shown(), since = Date()
        while busy() || Date().timeIntervalSince(since) < still {
            guard Date() < deadline else { return (false, last) }
            turn()
            let now = try shown()
            if now != last { (last, since) = (now, Date()) }
        }
        return (true, last)
    }
}
