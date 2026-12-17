import Foundation
import TideScene

extension TideStarter {
    /// The run the app starts on: loading, on the fixtures, until the core
    /// flow's integration is approved and a live service replaces them:
    /// their sample in the language the person reads.
    public static let launch = Run<TideStarter>(
        state: AppState(list: .loading),
        world: World(fixtures: SampleLocale.building(in: Locale.preferredLanguages.first) { loadsSample })
    )
}
