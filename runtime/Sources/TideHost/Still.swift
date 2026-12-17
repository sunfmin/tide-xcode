import Foundation

/// The wait before a frame is drawn.
enum Still {
    /// Takes `turn`s of the run loop while `busy` (a transition), and until
    /// `shown` has been the same for `still` seconds, for at most `bound`.
    /// Answers whether it held still in time.
    @discardableResult
    static func wait<Shown: Equatable>(within bound: TimeInterval, still: TimeInterval, busy: () -> Bool, shown: () -> Shown, turn: () -> Void) -> Bool {
        let deadline = Date().addingTimeInterval(bound)
        var last = shown(), since = Date()
        while busy() || Date().timeIntervalSince(since) < still {
            guard Date() < deadline else { return false }
            turn()
            let now = shown()
            if now != last { (last, since) = (now, Date()) }
        }
        return true
    }
}
