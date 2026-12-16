# 0058 · A live map is waited for, and named when it does not come

Accepted 2026-12-17, Claude for Felix: an app whose main screen is a map was captured as an empty box, and nothing said it was the capture. It amends [ADR 0021](0021-captures.md) and the last line of [ADR 0043](0043-trimmed-simulators.md).

## Decision

A capture whose screen draws a live `Map` waits until the map's own picture holds a map and has stayed the same for 0.6 s, for at most 5 s. A map still without tiles then is captured as it is: the capture carries `mapless`, `evidence` names its state and variants, the reviewer is told to judge all but the map, and the owner reads it among the approximations. It blocks nothing, so no capture needs the network.

A screen with no map waits for nothing.

Two faults of the hosts kept the tiles away, and are mended:

- A command was answered in a block of the main queue, which no turn of the run loop drains from inside one. MapKit draws through that queue, so on iOS a map stood still however long a command waited. Commands now run on the run loop.
- A Mac's map, its window never on screen, drops its tiles after 5 s unless told to go on. It is told as it is drawn, captured or not, so a live session's map stays drawn: in `serve`, `shot` held 138729 colours at 2 s and 1497, an empty box, at 10 s; now 141069 at both.

A Mac's marker is drawn by the host: `cacheDisplay` leaves its balloon out.

A map is read as a picture ([ADR 0053](0053-a-picture-in-a-control.md)), its annotations alone as elements. MapKit names each shop and street as one too, up to 295 on a Mac, and their contrast made 15 errors no app can correct.

## Measured

macOS and iOS 27.2, a busy Mac. At the capture the map was a blank or a grid on all three. Then, from the screen's opening, a place's first time and again:

| | streets | labels in |
|---|---|---|
| iPhone | 1.0 s, 0.3 s | 2 s, 1.0 s |
| iPad | 2.0 s, 0.8 s | 3 s, 2.0 s |
| Mac | 0.8 s, 0.3 s | 1.5 s, 1.5 s |

One color fills 76 % or more of a blank or a grid, and at most 34 % of a city's map: 60 % tells them apart.

## Rejected

- A still of the place (`MKMapSnapshotter`) in the scenario: the app would draw another view for its captures than for its user, and it needs the same tiles.
- Saying so without waiting: the main screen of such an app would never be reviewed.
- MapKit's own `isFullyDrawn`: on the iPhone true before the labels, on the iPad often never, and on a Mac without its map service true over a bare grid.

## Limits

Two runs place some labels otherwise: at most 0.8 % of an iPad's pixels differ visibly, 2.2 % of a Mac's, none of an iPhone's. Labels and roads are Apple's and change with the day. A map of open water reads as `mapless`. Without the network each capture of a map takes the 5 s. A live session is not waited for. A live Mac session with a map costs, idle, 4 % of a core and 5 % of the GPU while it is open, where one whose map had dropped its tiles cost 0.2 % and 0.2 %. On a Mac the shell of a custom `Annotation` is read as a container, and may draw a warning.
