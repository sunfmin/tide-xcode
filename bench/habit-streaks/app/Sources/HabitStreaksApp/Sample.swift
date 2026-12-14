// The sample content every preview, scenario, capture and store screenshot
// shows, in one place: what a person using the app would really keep.

extension HabitStreaks {
    /// Days done, as days before today, from a pattern of misses: every day
    /// in `0..<days` but those in `missed`.
    static func days(_ days: Int, missing missed: Set<Int>) -> Set<Int> {
        Set((0..<days).filter { !missed.contains($0) })
    }

    /// Five habits, some done today, streaks of different lengths.
    static let sample = [
        Habit("habit-walk", "Morning walk", symbol: "figure.walk", color: .green, target: 6,
              done: days(56, missing: [13, 14, 22, 30, 31, 41, 48, 49, 50])),
        Habit("habit-read", "Read 20 pages", symbol: "book.fill", color: .indigo, target: 7,
              done: days(56, missing: [0, 9, 17, 18, 19, 26, 33, 40, 44, 45, 52])),
        Habit("habit-water", "Drink 2 litres of water", symbol: "drop.fill", color: .teal, target: 7,
              done: days(40, missing: [3, 11, 12, 25])),
        Habit("habit-stretch", "Stretch before bed", symbol: "moon.zzz.fill", color: .pink, target: 5,
              done: Set([1, 2, 4, 5, 8, 9, 11, 15, 16, 18, 22, 23, 25, 29, 30, 36, 37, 43, 44, 50])),
        Habit("habit-journal", "Journal", symbol: "pencil", color: .amber, target: 3,
              done: Set([0, 3, 6, 10, 14, 17, 24, 27, 31, 38, 45, 52])),
    ]

    /// A name too long for one line: every screen decides to wrap it.
    static let longName = Habit(
        "habit-long", "Practise Spanish vocabulary with flashcards for fifteen minutes after lunch",
        symbol: "book.fill", color: .coral, target: 5, done: days(9, missing: [0, 4])
    )

    /// More habits than a screen holds.
    static let many: [Habit] = sample + [
        ("Floss", "heart.fill", HabitColor.coral), ("No phone after 10 pm", "moon.zzz.fill", .indigo),
        ("Ten push-ups", "dumbbell.fill", .blue), ("Water the plants", "leaf.fill", .green),
        ("Practise guitar", "heart.fill", .pink), ("Meditate", "leaf.fill", .teal),
        ("Cook dinner at home", "heart.fill", .amber), ("Write three gratitudes", "pencil", .amber),
        ("Cycle to work", "figure.walk", .blue),
    ].enumerated().map { index, entry in
        Habit("habit-\(index + 6)", entry.0, symbol: entry.1, color: entry.2, target: 5,
              done: days(index * 3 + 2, missing: index % 2 == 0 ? [0] : []))
    }

    /// What the new-habit scenarios type.
    static let added = "Ten minutes of Spanish"
}
