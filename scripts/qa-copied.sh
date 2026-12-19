#!/bin/sh
# The QA trial's check that its app was built from `tide-xcode new` and the
# tool's help alone (docs/qa/trial.md): no Swift file of its `Sources` or
# `App` is another app's in the directory beside it, an earlier trial's or
# any other. Lines are compared trimmed, of 16 characters or more and no
# comment, each app's name (its directory's, in any case) read as one
# placeholder. A file's own lines are those none of these wrote: the app's
# `tide-xcode new` commit, `tide-xcode help all`, or eight other apps or
# more (the platform's idioms, the starters of other versions). A file is
# copied from the app holding 20 of its own lines or more and a fifth of
# them. That splits the last 41 trials' apps (2026-12-20): the files their
# logs say were copied shared 20 to 71 lines with their source, 22 % to 54 %
# of theirs (0.1.88's Screens.swift from 0.1.87's; 0.1.137's and 0.1.143's
# Model.swift and Screens.swift from 0.1.130's), and no other file of
# theirs more than 16 lines with any one app.
#
# It prints `{"app", "own", "nearest", "copied"}`: `own` the app's own
# lines, `nearest` the other app sharing most of them, `{"app", "shared"}`
# (null with none), and `copied` each copied file, `{"file", "from",
# "shared", "own"}`, its path from the app's directory. It exits 1 when a
# file is copied, 2 when the app is no repository of its own with a
# `tide-xcode new` commit or the tool's help is not read.
#
# usage: scripts/qa-copied.sh <app>
#   TIDE_XCODE  the tide-xcode whose help it reads (default the one on PATH)
set -eu
[ $# -eq 1 ] || {
    echo "usage: qa-copied.sh <app>" >&2
    exit 2
}
app=$(cd "$1" && pwd)
name=$(basename "$app")
# Its own repository: one inside another's holds that one's commits.
start=
[ "$(git -C "$app" rev-parse --show-toplevel 2>/dev/null)" != "$app" ] ||
    start=$(git -C "$app" log --format=%H --grep='^tide-xcode new$' | tail -n 1)
[ -n "$start" ] || {
    echo "qa-copied: $app has no commit \"tide-xcode new\" of its own: it was not made by tide-xcode new" >&2
    exit 2
}
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
# lines <name>: the Swift on stdin as the lines compared, sorted, once each.
lines() {
    awk -v name="$1" '
        BEGIN { name = tolower(name) }
        {
            line = $0
            gsub(/^[ \t]+|[ \t]+$/, "", line)
            if (length(line) < 16 || line ~ /^\/\//) next
            for (at = index(tolower(line), name); at > 0; at = index(tolower(line), name))
                line = substr(line, 1, at - 1) "@" substr(line, at + length(name))
            print line
        }' | sort -u
}
# swift <dir>: the Swift files under its Sources and App, as one text.
swift() {
    for d in "$1/Sources" "$1/App"; do
        [ ! -d "$d" ] || find "$d" -type f -name '*.swift'
    done | while read -r f; do cat "$f"; done
}
mkdir "$tmp/starter" "$tmp/others"
git -C "$app" archive "$start" | tar -x -C "$tmp/starter"
"${TIDE_XCODE:-tide-xcode}" help all >"$tmp/help" || {
    echo "qa-copied: tide-xcode help all answered nothing" >&2
    exit 2
}
for other in "$(dirname "$app")"/*/; do
    other=${other%/}
    [ "$other" != "$app" ] || continue
    swift "$other" | lines "$(basename "$other")" >"$tmp/others/$(basename "$other")"
done
{
    swift "$tmp/starter" | lines "$name"
    lines "$name" <"$tmp/help"
    cat "$tmp/others"/* | sort | uniq -c | awk '$1 >= 8 { sub(/^ *[0-9]+ /, ""); print }'
} | sort -u >"$tmp/written"
# most <lines>: `<shared> <app>` of the other app sharing most of them.
most() {
    for other in "$tmp/others"/*; do
        [ -f "$other" ] || continue
        echo "$(comm -12 "$1" "$other" | wc -l | tr -d ' ') $(basename "$other")"
    done | sort -rn | head -n 1
}
: >"$tmp/copied"
for d in "$app/Sources" "$app/App"; do
    [ ! -d "$d" ] || find "$d" -type f -name '*.swift'
done | sort | while read -r f; do
    lines "$name" <"$f" | comm -23 - "$tmp/written" >"$tmp/file"
    own=$(wc -l <"$tmp/file" | tr -d ' ')
    set -- $(most "$tmp/file") 0
    [ "$1" -ge 20 ] && [ $(($1 * 5)) -ge "$own" ] || continue
    jq -cn --arg file "${f#"$app"/}" --arg from "$2" --argjson shared "$1" --argjson own "$own" \
        '{file: $file, from: $from, shared: $shared, own: $own}' >>"$tmp/copied"
done
swift "$app" | lines "$name" | comm -23 - "$tmp/written" >"$tmp/own"
set -- $(most "$tmp/own")
jq -n --arg app "$name" --argjson own "$(wc -l <"$tmp/own" | tr -d ' ')" \
    --arg nearest "${2:-}" --argjson shared "${1:-0}" --slurpfile copied "$tmp/copied" \
    '{app: $app, own: $own,
      nearest: (if $nearest == "" then null else {app: $nearest, shared: $shared} end),
      copied: $copied}'
[ ! -s "$tmp/copied" ]
