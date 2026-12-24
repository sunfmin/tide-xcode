# Design plan

## Brief

Shelf sends photos from an iPhone to a digital picture frame in someone's home. The frame is bought in a shop, stands on a shelf and shows one photo at a time; the app picks photos, sends them and says what the frame shows now. One feeling: close.

## Core tasks

- Send a photo to the frame: `testSend`
- See what the frame shows now: `testShowing`
- Take a photo off the frame: `testRemove`

## Starting points

- Start: no account [account]: the person has never signed in.
- Does not matter [device, system, installed, allowed, return]: it is one iPhone app, and the system's own photo picker asks for no permission.
- Does not matter [connected]: the frame stands on the shelf beside the phone, paired.
- Start: offline [network]: the phone has no network.
- Pairs left out: no account while offline, as signing in comes first and says the same.
- From no account, `testSend`, `testShowing`, `testRemove`: refused, "Sign in to reach your frame. Tap Sign In below.", `testSignedOut`.
- From offline, `testSend`, `testRemove`: a way through, it waits and is done once the phone is back, `testQueued`.
- From offline, `testShowing`: another way, the last photo known is shown with its hour, `testQueued`.

## Assumptions

- Assumed [concept]: the frame takes a photo sent by a phone that never met its maker's app.
- Approach: the phone sends the photo straight to the frame over Wi-Fi.
- Rests on it: `testSend`, `testRemove`.
- If false: the app cannot reach the frames people already own.
- Trial: a script that sends one JPEG to a frame bought in a shop.
- Instead: a card the app writes and the person puts in the frame.
