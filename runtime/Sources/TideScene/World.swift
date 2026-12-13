import Foundation

/// The deterministic dependencies of one run: its clock, its identifiers,
/// its fixtures and the work scheduled on the clock. It is part of the run's
/// JSON, so a run switched to, replayed or carried across a reload goes on
/// from exactly where it was.
public struct World<Action: Codable & Equatable, Fixtures: Codable & Equatable>: Codable, Equatable {
    /// Milliseconds since the scenario's start; moves only by `advance`.
    public private(set) var now: Int
    /// The next identifier `makeID` hands out.
    public private(set) var nextID: Int
    public var fixtures: Fixtures
    /// Actions due later, in the order they fall due.
    public private(set) var pending: [Scheduled<Action>]

    public init(fixtures: Fixtures, now: Int = 0, nextID: Int = 1) {
        self.now = now
        self.nextID = nextID
        self.fixtures = fixtures
        self.pending = []
    }

    /// The clock as a date: the scenario epoch, 2026-01-01T09:00:00Z, plus
    /// `now`. Every run of a scenario reads the same dates.
    public var date: Date {
        Date(timeIntervalSince1970: 1_767_258_000 + Double(now) / 1000)
    }

    /// A fresh identifier, `<prefix>-<n>`: the same sequence on every run.
    public mutating func makeID(_ prefix: String) -> String {
        defer { nextID += 1 }
        return "\(prefix)-\(nextID)"
    }

    /// Schedules `action` `after` milliseconds from now. Equal times keep
    /// the order they were scheduled in.
    public mutating func schedule(_ action: Action, after: Int) {
        let due = now + max(0, after)
        let index = pending.firstIndex { $0.due > due } ?? pending.count
        pending.insert(Scheduled(due: due, action: action), at: index)
    }

    /// Moves the clock to `time` at most, handing back the first action due
    /// by then with the clock at its due time; nil once none is.
    mutating func nextDue(by time: Int) -> Action? {
        guard let first = pending.first, first.due <= time else {
            now = max(now, time)
            return nil
        }
        pending.removeFirst()
        now = max(now, first.due)
        return first.action
    }
}

/// An action due at a time on the run's clock.
public struct Scheduled<Action: Codable & Equatable>: Codable, Equatable {
    public var due: Int
    public var action: Action
}
