import TideScene

extension HabitStreaks {
    /// The run the app starts on: the sample habits.
    public static let launch = Run<HabitStreaks>(
        state: AppState(habits: sample),
        world: World(fixtures: sampleFixtures)
    )
}
