# Lector, design plan

## Brief

Lector: an iPhone app for people learning Latin by ear. It shows a line of Caesar or Ovid, reads it aloud in Latin with the iPhone's own Latin voice, offline, and marks each word as it is spoken. A person taps a word to hear it again slowly, and keeps the lines they want to come back to. One feeling: a patient teacher.

## Core tasks

- Hear a line of Caesar or Ovid and follow it word by word: `hearingALineMarksEachWord`
- Signature interaction: a tap on a word says it alone and slowly, the mark moving to it, from `hearingALineMarksEachWord`: `tappingAWordSaysItSlowly`
- Move on to another line: `movingOnShowsTheNextLine`
- Keep a line I want to come back to: `keepingALineMarksIt`
- Come back to a line I kept: `openingAKeptLineShowsIt`

## Starting points

- Start: no Italian voice [installed, system]: the voice that reads is not on this iPhone, or its system no longer has it.
- Start: volume at zero [allowed]: the iPhone's volume is all the way down, in a library or on a train.
- Start: first open [return]: nothing has been heard or kept.
- Does not matter [device]: Lector is for the iPhone alone, and every iPhone shows a line and speaks.
- Does not matter [account]: kept lines stay on this iPhone, and there is nobody to sign in as.
- Does not matter [network]: the lines are in the app and the voice on the iPhone; only a person who must add the voice needs a connection, once, and the refusal says so.
- Does not matter [connected]: headphones or a speaker play what the iPhone would; over Bluetooth the mark may run a little ahead of the ear.
- Pairs left out: a first open with either of the others, as what each asks stands on the screen without the other; no voice at volume zero, as the voice comes first.
- From no Italian voice, `hearingALineMarksEachWord`, `tappingAWordSaysItSlowly`: refused, "Lector reads with the Italian voice, and this iPhone does not have it. Add it in Settings, Accessibility, Read & Speak, Voices, Italian. That takes a connection once. Until then, read the lines and keep them.", `withNoVoiceItSaysWhereToAddOne`.
- From no Italian voice, `movingOnShowsTheNextLine`, `keepingALineMarksIt`, `openingAKeptLineShowsIt`: a way through, `withNoVoiceLinesAreStillReadAndKept`.
- From volume at zero, `hearingALineMarksEachWord`, `tappingAWordSaysItSlowly`: another way, the words are marked as they are said and the screen says the volume is down, `atVolumeZeroItSaysSo`.
- From volume at zero, `movingOnShowsTheNextLine`, `keepingALineMarksIt`, `openingAKeptLineShowsIt`: a way through, `atVolumeZeroItSaysSo`.
- From first open, `hearingALineMarksEachWord`, `tappingAWordSaysItSlowly`, `movingOnShowsTheNextLine`, `keepingALineMarksIt`: a way through, `aFirstOpenStartsOnTheFirstLine`.
- From first open, `openingAKeptLineShowsIt`: refused, "Nothing kept yet. Tap Keep under a line, and it waits for you here, on this iPhone.", `withNothingKeptItSaysHowToKeep`.

What the fresh call added (`tide-xcode starts`), beside the volume and the connection above:

- VoiceOver: each word is a button of its own, read as Latin's nearest, Italian, and a double tap says it slowly, as a tap does.
- An update that rewords or drops a line: what is kept is the line itself, its words and its source, so it opens as it was kept.
- A new iPhone: kept lines come over with the iPhone's backup, and the empty list says they live on this iPhone.

The silent switch does not mute a line, as the app plays as audio. Speaking asks no permission, so no screen has a denied state.

## Assumptions

- Assumed [concept]: the iPhone has a Latin voice of its own that reads offline.
- Approach: the app asks the system for its Latin voice and speaks with it.
- Rests on it: nothing, dropped.
- If false: there is no Latin voice to read with, and the app must borrow another language's or carry recordings.
- Trial: ask AVSpeechSynthesisVoice for "la" and look for Latin among the voices the system offers.
- Instead: the iPhone's Italian voice, named as such in the app; or a person's recordings, one per line, with word times.
- Result: 2026-12-24, failed, fake, this Mac on macOS 27.3 in the iPhone's place: 180 voices in 49 languages, none Latin; "la", "la-VA" and "la-IT" each answer no voice.
- Result: 2026-12-24, failed, document, Apple's catalogue of downloadable voices on this Mac: no Latin in it, so nothing to download either.
- Fault: 2026-12-24: the system answers no voice when asked for Latin, so nothing is said.
- Fault: 2026-12-24: a person cannot add one either, as Apple offers none to download.
- Fresh call: 2026-12-24, drop: The approach rests entirely on the iPhone having a Latin voice of its own, and what was seen points to there being none. The system's 180 voices in 49 languages include no Latin, "la", "la-VA" and "la-IT" each answer no voice, and Apple's catalogue of downloadable voices has none for a person to add. This was seen on a Mac and in the catalogue, not on a real iPhone, so one check of the voice list on an iPhone should confirm it. But it is not a fault of this build: no repair in the app can supply a voice the system does not offer, and without one both core tasks are silent. Do one of the alternatives instead. A person's recordings, one per line with word times, serve learning by ear best: they give real Latin sounds, stress and vowel lengths, work offline, and let the mark follow each word. The slow single word then needs its own slow recording or a slowed cut from the line. They limit the app to the lines recorded and cost a reader's time or fee. The iPhone's Italian voice, named as such in the app, is the quicker and cheaper way: it can read any line, and say a tapped word alone and slowly. But it reads by Italian rules, close to church Latin at best, and will get some stresses and vowel lengths wrong, which a learner by ear would copy. If it is chosen, have someone who knows Latin listen to the lines, and check on a real iPhone that it reads offline and reports each word as it is spoken. Either way the brief's promise of the iPhone's own Latin voice has to be reworded, so the choice is the owner's.
- Asks the owner: Whose voice should people learn Latin from in Lector: a person reading each line in real Latin, which sounds right and can be followed word by word, but covers only the lines you have recorded and costs a reader's time or fee; or the iPhone's Italian voice, openly named as Italian in the app, which can read any line at no recording cost, but gives learners an Italian accent with some words stressed wrongly?

Until the owner answers whose voice, the prototype reads with the iPhone's Italian one: it costs nothing and is undone in one place, as recordings would take its place behind the same seam (`Voice`). The app names the voice on its first screen, so nobody takes it for Latin as Caesar spoke it.

- Assumed [concept]: Latin read by the Italian voice is near enough to Church Latin that a learner hears the words right.
- Approach: the iPhone's Italian voice reads the Latin, and the app names it.
- Rests on it: `hearingALineMarksEachWord`, `tappingAWordSaysItSlowly`.
- If false: the app teaches wrong stress and sounds, and must carry recordings.
- Trial: a Latin teacher listens to the six sample lines on an iPhone and marks each word right or wrong.
- Instead: a person's recordings, one per line, with word times.

- Assumed [task]: the iPhone's Italian voice is there from the start, works offline, and tells the app each word of a Latin line as it says it.
- Approach: the iPhone's Italian voice reads the Latin, and the app names it.
- Rests on it: `hearingALineMarksEachWord`, `tappingAWordSaysItSlowly`.
- If false: a person must download the voice first, or no word is marked.
- Trial: an iPhone never set to Italian, in Airplane Mode, reads one line while the app prints each word it is told of.
- Instead: the marks timed by each word's length; the way to download the voice in the app's words.
- Result: 2026-12-24, held, fake, this Mac on macOS 27.3 in the iPhone's place: "Gallia est omnis divisa in partes tres" gave one call a word, in order, from 0.90 s to 2.72 s.
- Result: 2026-12-24, held, fake, the app's own `ItalianVoice` on this Mac, silent: each of the six lines gave each word once, in order, and a line stopped by a tap on a word gave nothing after.

- Assumed [screen]: a word at the voice's slow rate is plainly slower.
- Approach: the iPhone's Italian voice reads the Latin, and the app names it.
- Rests on it: `tappingAWordSaysItSlowly`.
- If false: the second hearing teaches nothing the first did not.
- Trial: the same word at rates 0.5 and 0.1 on an iPhone, by ear.
- Instead: the word said in syllables, with a pause between them.
- Result: 2026-12-24, held, fake, this Mac on macOS 27.3 in the iPhone's place: "divisa" lasts 0.72 s at rate 0.5 and 1.07 s at 0.1, "corpora" 0.76 s and 1.13 s, half as long again.

- Assumed [screen]: an iPhone without the voice offers it under Settings, Accessibility, Read & Speak, Voices, Italian.
- Approach: the refusal gives the path through Settings in words.
- Rests on it: `hearingALineMarksEachWord`, `tappingAWordSaysItSlowly`.
- If false: the person is sent to a page that is not there.
- Trial: follow the words on an iPhone of the oldest and the newest system the app runs on.
- Instead: the words each system uses, chosen by its version.

## Tokens in short

One tint, a deep Roman red (the rubric of a manuscript), on the system's own grounds and greys: it marks the word being said and Hear, which says it, and nothing else; Keep, Next and Kept Lines are in the text's own color. The Latin in the system serif, large title; the English under it in body, secondary; the source in subheadline. Spacing 8, 16, 24, 40. No design system file: the prototype was asked to skip it.

## Layout

The iPhone alone, upright or on its side. The first screen shows one line of Latin, large, in the middle of the page as on a printed one, its source over it and its English under it. At the foot, in the thumb's reach: Hear, the one prominent action, with Keep and Next at its sides. The bar holds only Kept Lines. A second screen, pushed, lists the kept lines, each its Latin and its source; a tap goes back to the first screen on that line, a swipe removes it.

None of the starter's habits is kept: no check on a row, nothing struck through, no `+`.

States: resting; being said, one word marked; one word said slowly; no Italian voice, the notice in the place of Hear, everything else working; volume at zero, a notice over the controls; nothing kept; a long line, or the largest text, which scrolls over the fixed controls.

## The signature

The line itself, set as a page of Latin, with a red mark that moves under the voice from word to word and stops on the word a person taps. The mark is a filled ground behind the word, its letters turned white, so it is told apart without colour. At rest there is no mark and the line is plain text; a dotted rule under each word says it can be tapped, and one line under the English says what a tap does. In dark the ground stays red. The mark glides, and does not with Reduce Motion.

## Reference

A reference's opened entry (`tide-xcode help screens`), read one at a time: the text first, at a 24 pt margin, its actions apart from it.

- Departs: its text is large title and not body, as a line is a dozen words said aloud, not a page read.
- Departs: its first view offers more than five choices, as each word can be tapped; the controls are four.
- Departs: its actions stand at the foot and not in the bar, as the line is heard again and again with one thumb.

## Preferences

- Density: sparse, one line a screen, as a patient teacher gives one thing at a time.
- Light or dark: light first, a page; dark is kept whole for the evening.
- Decorative or utilitarian: plain, with the serif as its one ornament.
- One primary action or many: one, Hear.

## Sample content

`Sources/Lector/Library.swift` alone: six lines of Caesar and Ovid, with their places and an English of our own. No macrons, as the voice does not read them. English is the app's one language.

## What the review changed

- A speed slider was the default of an audio app: dropped, as the tap on a word is the slow way.
- A tab bar for Lines and Kept: dropped for one button in the bar, as kept lines are a place gone back to, not half of the app.
- The list of all lines as the first screen: dropped, as any app opens on a list, and the first thing here is a line to hear.
- Red on every control, as a tint is by default: kept for the mark and Hear once the screen was drawn, as the mark was one red thing of five.
- Streaks and counts of lines heard: never added, as a patient teacher does not count.
