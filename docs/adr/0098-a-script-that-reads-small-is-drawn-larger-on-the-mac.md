# 0098 · A script that reads small is drawn larger on the Mac

Accepted 2026-12-20, Claude for Felix, from the QA trial of 0.1.151 (Metok, iPhone and Mac, `en` and `bo`). The reviewer raised Metok's Tibetan text on the Mac as small and thin at the system's 13 pt body (AD-072). On the iPhone, at 17 pt, it reads well. No rule raised it, and no help said how to draw it larger. Amended 2026-12-21 by [ADR 0112](0112-a-script-that-reads-small-is-drawn-larger-on-every-platform.md): every platform's text styles under 28 pt, by the smallest size.

## Decision

`script_size` warns on a Mac capture whose texts in a script of its table (Tibetan alone) have a median size less than 1.3 times, short of it by more than 10%, the median size of the texts in the same screen, state and variant in a locale that writes none of that script. 1.3 is the iPhone's body over the Mac's, 17 over 13. Sizes are the host's `points`, the size of the font it drew.

`help design` (Scripts that read small) gives the fix: `ScriptSized`, a view modifier that draws each text style 1.3 times its Mac size when the locale's script is the table's. macOS has no Dynamic Type, so `.dynamicTypeSize` draws no size larger there (measured: a Tibetan body line is 16 pt at every size).

## Rejected

A text's ink height, read off its pixels, under 70% of what Latin draws at the same size. This was the issue's measure, and it fails on Metok's own captures. Measured as the band of rows around a line's densest row with at least half its ink, Tibetan's core is 0.54 of the size, the same as English's (SF's x-height, 0.53).

So Tibetan is not drawn smaller. It packs vowel signs and subjoined letters into that height, each one small. The same measure put Myanmar, Sinhala and Lao (0.54 to 0.60) beside Latin. It found Arabic-script locales smaller, though no trial reported them hard to read, and Devanagari as small as its headline alone.

Pixels would also tell a scaled app from an unscaled one less exactly than `points` do. Element by element, an unscaled app draws Tibetan's core at 0.86 to 1.0 of English's, near the 1.12 a scale of 1.3 can reach from 0.86.

## Limits

A script joins the table only when a trial finds it hard to read on the Mac. A locale with no capture in another locale to compare is not judged, nor are texts whose size the host could not tell.
