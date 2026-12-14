# Habit Streaks — design plan

Brief: track a handful of daily habits; check today off in one tap, see the streak grow.
Feeling: calm encouragement — a quiet list, colour only where a habit has been kept.

Tokens: tint a warm burnt orange (#C2410C, the flame); each habit wears its own palette colour on its badge, its check and its grid. System type roles: large title on the list, title2 on the Mac detail heading, title figures in monospaced digits for stats. Spacing 4/8/16/24.

Layout:
- iPhone: one navigation stack, inset grouped list with a large "Habits" title; each row a coloured symbol badge, the name, the streak, and a 44 pt check circle trailing. Detail: inline title, stats card, an 8-week grid, one prominent "Mark done today" in the habit's colour. New Habit in the nav bar opens a sheet with Cancel / Add.
- Mac: split view, habits in the sidebar, the opened one in the pane at a readable width (640 pt), New Habit (prominent) trailing in the toolbar, menu bar commands (⌘N, ⌘D). The form is a sheet over the window, grouped form, Stepper for days a week.

States: empty (ContentUnavailableView with New Habit), long name (wraps), many habits (scrolls), sheet blank / filled / missing name.
Boldness: the habit colour on done cells and today's check; nothing else is saturated.
Sample content: Sources/HabitStreaksApp/Sample.swift alone.
