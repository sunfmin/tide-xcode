import TideScene

extension TideStarter {
    /// The run the app starts on: loading, on the fixtures, until the core
    /// flow's integration is approved and a live service replaces them.
    public static let launch = Run<TideStarter>(
        state: AppState(list: .loading),
        world: World(fixtures: loadsSample)
    )
}
