# Marani: design plan

## Brief

Marani: an iPhone app for a small wine shop in Tbilisi. The keeper photographs a bottle's label, printed in Georgian, the phone's own text recognition reads the name and the year off it, offline, and the bottle is on the shelf list, to be counted down as it is sold. One feeling: quick, one hand busy.

**Where the app departs from it.** The system's text recognition does not read Georgian (Assumptions, below), so no name is read off a label. The year is, its digits being the same in every script. The photo itself says which wine it is, and the name is written when both hands are free, or never. This is the owner's to confirm: the other way is to carry a Georgian text model inside the app, which is still offline but is no longer the phone's own recognition.

## Core tasks

- Signature interaction: Sell a bottle, one press and its count rolls down by one, from `testPutABottleOnTheShelf`: `testSellABottle`
- Put a bottle on the shelf from a photo of its label, its year read: `testPutABottleOnTheShelf`
- Set the year myself when the label does not give one: `testSetTheYearWhenNoneIsRead`
- Write a bottle's name when my hands are free: `testWriteTheName`

## Starting points

- Start: camera off [allowed]: the keeper refused the camera, or a profile forbids it.
- Start: first open [return]: nothing is on the shelf yet.
- Does not matter [device]: it is an iPhone app alone, and every iPhone has the camera it uses.
- Does not matter [system]: the least system it installs on, iOS 17, already reads the digits of a year.
- Does not matter [installed]: it hands over to no other app and has no second part.
- Does not matter [account]: the shelf is a file on this phone and belongs to nobody's account.
- Does not matter [network]: the photo, the reading and the shelf never leave the phone.
- Does not matter [connected]: it drives no printer, till or scanner.
- Pairs left out: camera off at the first open, as each says its own words and the empty shelf's button leads to the camera's.
- From camera off, `testPutABottleOnTheShelf`, `testSetTheYearWhenNoneIsRead`: refused, "კამერა გამორთულია. ჩართე: პარამეტრები, Marani, კამერა.", `testCameraOffSaysWhereToTurnItOn`.
- From camera off, `testSellABottle`, `testWriteTheName`: a way through, `testTheShelfWorksWithTheCameraOff`.
- From first open, `testPutABottleOnTheShelf`, `testSetTheYearWhenNoneIsRead`: a way through, `testTheFirstBottleGoesOnAnEmptyShelf`.
- From first open, `testSellABottle`, `testWriteTheName`: refused, "თარო ცარიელია. გადაიღე ეტიკეტი და ბოთლი აქ გამოჩნდება.", `testAnEmptyShelfSaysHowToStart`.

In English: "The camera is off. Turn it on: Settings, Marani, Camera." and "The shelf is empty. Photograph a label and the bottle appears here."

## Assumptions

- Assumed [concept]: the phone's own text recognition reads a wine's name printed in Georgian.
- Approach: Vision reads the name off the label.
- Rests on it: `testPutABottleOnTheShelf`, `testWriteTheName`.
- If false: nothing fills in the name, and typing it takes the second hand the keeper does not have.
- Trial: ask Vision for its languages, then give it drawn labels in Georgian.
- Instead: the photo of the label is what the shelf shows, and the name is written later, or never.
- Result: 2026-12-24, failed, fixture, Vision on macOS 27.3: no revision lists Georgian among its languages, 33 at most.
- Result: 2026-12-24, failed, fixture, 8 drawn labels, straight, tilted and blurred, on macOS 27.3: 0 of 24 names came back, each as Latin or Cyrillic nonsense ("usozamazn" for საფერავი), and asking for ka-GE changed nothing.

No iPhone has run this trial, so it stays open here, but nothing is built on it: both tasks are done the way `Instead` says. If a phone ever reads the name, the first gains it and the second is needed less.

- Assumed [screen]: the year is read off a real label, curved, shiny and in a shop's light.
- Approach: Vision reads the digits, and one plausible year among them is the vintage.
- Rests on it: `testPutABottleOnTheShelf`.
- If false: the keeper turns the year wheel for most bottles, which is slower but done with one thumb.
- Trial: an iPhone and thirty bottles from the shop, the years read counted against those printed.
- Instead: the year wheel, which the same screen already holds.
- Result: 2026-12-24, held, fixture, the same 24 drawn labels on macOS 27.3: 24 of 24 years read by the accurate level in under 0.2 s each once its model was loaded, 23 of 24 by the fast one.

- Assumed [screen]: a label's name can be read by eye from its photo at the size of a row.
- Approach: the photo stands for the name.
- Rests on it: `testSellABottle`, `testPutABottleOnTheShelf`.
- If false: two unnamed bottles of one year are confused, and the wrong one is counted down.
- Trial: the same thirty photos on an iPhone, the keeper naming each row at arm's length.
- Instead: ask for the name before the bottle goes on the shelf.

Tried and left out: cropping the photo to the text Vision finds. It lost the name in 4 of the 24 drawn labels, with nothing to say so, so a row shows the whole photo.

## Tokens

- Tint: wine red, `#8C1D40` in light and `#F08CA8` in dark, for symbols and words. White sits on `#8C1D40` in both.
- Type: the system's text styles. Title 3 bold for a count, title 2 in the sheets, headline for a name or a year, subheadline for what is under it. Georgian has no serif on iOS, so there is none.
- Spacing: 8, 16, 24. Targets 56 pt or more, over the system's 44, as the thumb is alone.

## Layout

- iPhone alone, held upright. The first screen is the shelf: one list, the newest bottle first, its large title "თარო".
- A row is the label's photo, the name over the year, and at the trailing edge a red button with what is left, "6 ცალი" (6 pieces), over the word "გაყიდვა" (sell). The photo and words open the bottle, with a chevron; the button sells one.
- A row keeps its place when its last bottle is sold and says "გათავდა" (sold out): were it to move, the next press would sell another wine.
- The camera's button is docked at the foot, the width of the screen. After a sale, a button over it takes that sale back.
- Adding: camera, one shutter press, then a sheet with the photo, the year read and a count, confirmed at its foot. The keyboard never opens here.
- The starter's check and struck-through name are not kept: a bottle is counted, not ticked.

## States

- Empty: the words of the first open, over the same docked button.
- Failed to open: says so and offers to try again, and saves nothing until it opens, so a shelf that cannot be read is never overwritten by an empty one.
- Failed to save: said over the docked button, the count kept on screen and written with the next change; a photo that could not be written is lost, and the plain bottle stands for it.
- Long names wrap; at accessibility text sizes the sell button goes under the words.
- Camera off: the refusal above and one button, to Settings.

## The signature

The bottle's own label, as the keeper photographed it. It is large (120 pt wide) while the bottle has no name, as it is then the name, and small (64 pt) once one is written. With no photo to show, a plain bottle stands in its place. In dark it is unaltered.

## Reference

A collection, which is recognised by its picture faster than by its name.

- Departs: one column in place of the grid's two, as the brief asks for a list and each row needs a sell button the thumb hits without looking.
- Departs: rows of 96 pt and more in place of 52 to 64, as the photo has to be read, so the first view shows about five bottles.
- Departs: the create button is docked at the foot, not a bar `+`, as the top corner is out of the thumb's reach.

## Preferences

- Roomy, not dense: it is used at arm's length, standing.
- Light and dark alike, by the system's setting.
- Utilitarian: the photos are the only ornament.
- One primary action a row, to sell, and one a screen, to photograph.

## Sample content

`Sources/Marani/Sample.swift`: eight Georgian wines, as a small shop has them, one unnamed, one without a year, one sold out. After some months a shelf holds 40 to 60.

## What the review changed

- Reading the name was dropped before any screen was drawn, when its trial failed.
- The name field left the adding sheet, as typing takes two hands.
- Sold-out bottles were to move to a section of their own; they stay put.
- A sale can be taken back, as a thumb used without looking presses the wrong row.
- Drawn once, the sell button's "6" over "sold" read as six sold, not six left: it became "6 pieces" over "sell".
- "Sold out" was a disabled button, too faint to read: it is plain words now.
- The first reading took 28 s on a busy Mac, as its model loaded: the adding sheet opens at once, and a bottle placed before its year is read gains it later.
