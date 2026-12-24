# Design plan

## Brief

Courtside keeps the score of a table tennis match for a club. The iPad stands by the table and shows the score large; the umpire keeps an iPhone in hand and adds the points. Both run the one app, and the club's matches are kept on the devices. One feeling: at a glance.

## Core tasks

- Add a point as it is won: `add-point`
- Read the score from across the hall: `score-shown`
- Look up a match already played: `past-match`

## Starting points

- Start: nothing played yet [return]: a club's first evening with the app.
- Does not matter [device]: every device runs the same app and does the same things.
- Does not matter [system, installed, allowed, account, network, connected]: the matches are kept on the devices themselves, with no service behind them.
- From nothing played yet, `add-point`: a way through, the first match starts at nil all, `first-match`.
- From nothing played yet, `score-shown`, `past-match`: another way, the screen offers to start the first match, `first-match`.
