# 0089 · The Mac window's title is the read item's one title

Accepted 2026-12-18, Claude for Felix, from the QA trial of 0.1.108 (app Peenar, iPad and Mac): under `wide` the Mac window took the opened bed's name, as `help design` asks, and the inspector headed the bed with it too, as `help screens` asked of an opened item ("its title once, in title 3 or title 2, as text"). Every Mac capture of an opened bed warned `repeated_text`, and two pages of help asked for the two.

## Decision

On the Mac the window's title is the opened item's one title: the pane or inspector reading it has no title of its own, as the starter's detail has none there since [ADR 0087](0087-the-starters-opened-item-is-read.md). `help screens` and `help design` say so; `repeated_text` keeps counting a text that reads as the window's title, and its fix on the Mac says the window's title is the item's.

## Rejected

`repeated_text` leaving out the read item's heading beside the window's title, as it does the field that edits it ([AD-177](../../design/apple.jsonl)): the item's name then shows twice in one window, a pane under a title saying the same, and the starter, which shows it once, would no longer be what the help describes.
