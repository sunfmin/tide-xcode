# 0112 · A script that reads small is drawn larger on every platform

Accepted 2026-12-21, Claude for Felix, from the QA trial of 0.1.174 (Bangchung, iPhone and iPad, `en` and `dz`). The reviewer raised its Dzongkha, in Tibetan script, as about half the size of the English at the same 15 and 17 pt styles (AD-072). `help design` said the iPhone's 17 pt body reads well, and `script_size` judged Mac captures alone. It amends [ADR 0098](0098-a-script-that-reads-small-is-drawn-larger-on-the-mac.md).

## Decision

`script_size` judges captures of every platform, and compares the smallest size of the script's texts with the smallest of the other locale's, not the medians; where that is 28 pt or more it judges none. `help scripts`' `ScriptSized` draws Tibetan 1.3 times larger at each text style under 28 pt, the platform's size at the default text size, on iOS and iPadOS scaled with Dynamic Type (`@ScaledMetric(relativeTo:)`). Every Mac style is under 28 pt, so the Mac draws as before.

## Measured

Off Bangchung's light captures at `large`, per text the host told a size of, medians by size. The band holding the middle 80% of a line's ink is 0.43 to 0.57 of the size in Tibetan and 0.49 to 0.51 in Latin, and a letter is 0.64 em wide in Tibetan, 0.55 in Latin. Neither tells it smaller. The open space between strokes, each run of background between two inked pixels across and down a line, does:

| pt | Tibetan | Latin |
|---|---|---|
| 15 | 2.0 | 3.0 |
| 17 | 2.0 to 2.5 | 3.0 |
| 22 | 2.5 | 3.0 |
| 28 | 4.0 | 3.5 |
| 34 | 5.0 | 4.0 |

Under 28 pt Tibetan's strokes are about two thirds as far apart as Latin's, and 1.3 times its size brings them near Latin's; at 28 pt and above they are as far apart or more.

## Rejected

Telling the reviewer that iOS Tibetan at the system's sizes is the platform's: the measure and two reviews say it reads small there. The median: a screen of a title kept at its size and one scaled subtitle has a median between them, short of 1.3 times. Scaling titles too: they read as Latin, and grow past their lines.

## Limits

The spacing is quantized to half a point, the captures' pixels at 2x. A screen whose texts the host told the size of are all 28 pt or more, as at an accessibility size, is not judged: its texts read as Latin.
