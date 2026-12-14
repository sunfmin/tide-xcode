import Foundation
import TideScene

extension PlantCare {
    /// The run the app starts on: loading, on the fixtures, until the core
    /// flow's integration is approved and a live store replaces them.
    public static let launch = Run<PlantCare>(
        state: AppState(list: .loading, today: today),
        world: World(fixtures: loadsSample)
    )
}
