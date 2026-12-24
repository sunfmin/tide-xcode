# 0150 · The system's bar over an app's own ground is `mac_title_bar`

Accepted 2026-12-24, Claude for Felix, from the QA trial of 0.1.223 (Kuein, a floured table drawn to the window's edges). The Mac's title bar lay on it as a pale band with a hard edge, the one artificial line on the screen. `help layout` had the fix, the author did not find it, and one review of two said so, as an item nothing had to be done about. It adds to [ADR 0127](0127-a-mac-windows-title-bar-is-its-contents.md).

## Decision

A warning, `mac_title_bar`, one for the state, where the picture 2 pt above the bar's foot and 2 pt below differ along 60 % of the window's width or more, and what is below is no background of the system's. Its fix names `ClearTitlebar` and `DarkTitlebar`.

The macOS host says on each capture whether the content cleared the bar or gave it a color, `bar_cleared`. Where it did, an edge there is the app's drawing's, and nothing is judged. Where the host cannot tell, and in older evidence, the bar is the system's only when it is as grey as that: a chroma of 28 of 255 at most. It says too where the bar ends, `bar_foot`, whether the window has a toolbar item or none: a bare view on its own ground, as a concept's sketch is, has the bar and no toolbar element. Only in evidence without it is the foot the toolbar element's.

A capture that rests scrolled, or has a sheet over it, is not judged: what scrolled under the bar is no ground.

## Measured

- Of the 115 trials whose Mac captures are kept, eight are found, each a band in its pictures: Kuein, Ummira, Nanduti, Hinaki, Kupela, Zardolu, Taar, and Dudhiya beside its inspector.
- The color is read 2 pt from the foot, as macOS draws a hairline there: Khipu, on the system's background, has one and no band.
- Kuein's bar shows a chroma of up to 28 of the wood under it. A cleared bar in the app's color has 98 (Kelir, light), 71 (Kelir, dark) and 30 (Dudhiya, light).
- Beside an inspector the band runs along 62 % of the window (Taar). A mat that fills half of a system window (Kapoaka) makes 50 %.

## Rejected

- Pixels alone: a pale ground of the app's under a cleared bar, over a frame it draws, looks as the system's bar does.
- The toolbar element's foot alone: three concept sketches of a trial, bare views 1120 × 720, each showed the band at 32 pt and brought nothing.
- The host's word alone: the bar is the system's in every stock window, where it is no fault.

## Limits

Without the host's word, a cleared bar over a near-grey ground is taken for the system's: Dudhiya's in dark. A screen that always opens scrolled is never judged.
