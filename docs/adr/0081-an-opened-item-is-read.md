# 0081 · An opened item is read, its editing behind Edit

Accepted 2026-12-18, Claude for Felix, after three trials in a row opened an item onto the starter's detail almost as it is, a text field holding the item's name and one action, the screen mostly blank: Kiselo (0.1.100), whose batches' temperature, time left and progress are on the list alone; Grybai (0.1.97), whose guide text sits above the mushroom's name in an edit field; Kistu (0.1.96).

Of the 22 kept trials with an iOS detail capture, 21 open onto the item's name in a field, and 6 onto nothing else: a field, an action or two and at most one line of text. So do all 11 projects kept as `new` wrote them. Each passed review. It extends [ADR 0060](0060-the-starters-habits-kept-with-a-reason.md).

## Decision

An opened item shows the thing, more than its row could (its facts, its state, its history), as text, and its editing waits behind Edit in the bar or in a sheet, as Contacts, Reminders' details and Notes' do. `help design` and `help screens` say so; the starter's plan keeps its detail, a title in a field and Mark as Done, as a habit with a to-do's reason; and AD-147 asks the reviewer of each opened item whether it shows more than its row did, a no being a `review`.

## Rejected

Redesigning the starter's detail here: the owner, on 2026-12-18, called this one face of every app keeping the starter's to-do flows, which are to become the app's to replace; that decides what the starter's detail still is, so it waits on that change. A rule that counts a detail's fields and texts: a reference's page and a batch's readout are text, a contact's card is rows, and the reviewer reads either from the capture.
