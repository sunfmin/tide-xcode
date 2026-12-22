#!/bin/sh
# The QA trial's filer (docs/qa/trial.md). Run last in factorium's [cut],
# with the version just cut, and last in its [idle] tasks line, the
# fallback, with the version installed: once that version is a release newer
# than every version the record of trials holds, it files "QA trial of v<X>"
# as an issue of its own (goal 11), ready at once and ahead of the ordinary
# ready issues (`--ahead`): it takes the next free slot. It files nothing
# where nothing that ships (scripts/shipped.sh) changed since the newest
# version of the record, not since the tag before, so what an untrialed
# release changed still counts; where git cannot compare the two, it files. Nor
# while an issue of that title, open or closed, is on the tracker, so each
# version is trialed at most once; nor while any "QA trial of v<Y>" is open,
# so trials of versions cut in quick succession do not pile up, and the next
# one trials the newest. It always answers
# `{"by": "tide-xcode qa-trial", "tasks": []}`, saying on stderr what it filed, or
# that nothing new ships.
#
# usage: scripts/qa-trial-next.sh [--cut <vX.Y.Z>] [record]
#   --cut     the version a cut just published, whose formula factorium
#             installs only after the cut's steps: filed in place of the one
#             installed. A tracker that refuses is said on stderr and exits
#             0, so the cut is not turned red after it has published
#   record    the record of trials, a JSON object per line with its
#             "version" (default docs/qa/trials.jsonl)
#   TIDE_XCODE  the tide-xcode it asks, without --cut (default the one on PATH)
#   FACTORIUM   the factorium it files with (default the one on PATH)
# Without --cut, a tide-xcode that does not answer its version, or a tracker
# that refuses to list or to file, exits 1, printing nothing on stdout.
set -eu
cd "$(dirname "$0")/.."
none='{"by": "tide-xcode qa-trial", "tasks": []}'
cut=
if [ "${1:-}" = --cut ]; then
    cut=${2:?usage: qa-trial-next.sh [--cut <vX.Y.Z>] [record]}
    shift 2
fi
record=${1:-docs/qa/trials.jsonl}
factorium=${FACTORIUM:-factorium}
# refused <what>: said on stderr; red in the tasks line, not in a cut.
refused() {
    echo "qa-trial-next: $1" >&2
    [ -n "$cut" ] || exit 1
    echo "$none"
    exit 0
}
if [ -n "$cut" ]; then
    said="tide-xcode ${cut#v}"
else
    said=$("${TIDE_XCODE:-tide-xcode}" --version) || {
        echo "qa-trial-next: no installed tide-xcode answers --version" >&2
        exit 1
    }
fi
installed=$(printf '%s\n' "$said" | sed -n 's/^tide-xcode \([0-9]*\.[0-9]*\.[0-9]*\)$/\1/p')
# A build stamped with commits past its tag is no release.
[ -n "$installed" ] || { echo "$none"; exit 0; }
# newest: the last of the versions on stdin, by number.
newest() { sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1; }
trialed=$(sed -n 's/.*"version": *"\([0-9]*\.[0-9]*\.[0-9]*\)".*/\1/p' "$record" 2>/dev/null | newest)
# Newer than every trial: the sort puts it last, and no trial is of it.
if [ "$trialed" = "$installed" ] || [ "$(printf '%s\n' "$trialed" "$installed" | newest)" != "$installed" ]; then
    echo "$none"
    exit 0
fi
# A cut runs at the commit it published, whose tag only origin has yet.
commit=v$installed
[ -z "$cut" ] || commit=HEAD
if [ -n "$trialed" ] && ships=$(scripts/shipped.sh "v$trialed" "$commit") && [ -z "$ships" ]; then
    echo "qa-trial-next: v$installed ships nothing new since v$trialed, the last one trialed: no trial" >&2
    echo "$none"
    exit 0
fi
title="QA trial of v$installed"
issues=$("$factorium" issue list tide-xcode --closed) || refused "factorium issue list refused: $issues"
if printf '%s' "$issues" | jq -e --arg t "$title" \
    'any(.[]; .title == $t or (.status != "closed" and (.title | test("^QA trial of v[0-9]"))))' >/dev/null; then
    echo "$none"
    exit 0
fi
from="[idle] tasks line"
[ -z "$cut" ] || from="[cut] of $cut"
body=$(mktemp)
trap 'rm -f "$body"' EXIT
cat >"$body" <<BODY
QA trial of v$installed: build a new app with the installed tide-xcode as a first-time user, judge its captures, file what they show. The app is built from \`tide-xcode new\` and the installed tool's help alone: read and copy no other app's sources, earlier trials' in ~/Developments/tide-trials included.

Files: docs/qa/trial.md, docs/qa/log.md, docs/qa/trials.jsonl

## Steps

1. Follow docs/qa/trial.md for tide-xcode $installed, the version installed now, on a subject whose kind of first screen (\`tide-xcode help screens\`) is not the last three rows' \`kind\` in docs/qa/trials.jsonl.
2. Write the trial log at docs/qa/v$installed.md and append its row to docs/qa/trials.jsonl, one commit.
3. File each problem the trial and its captures show with factorium worker file, and add the captures to Moonlight as the brief says.

## Acceptance

- docs/qa/v$installed.md says it was built from \`tide-xcode new\` alone, and its step table's last row is scripts/qa-copied.sh on the app, exit 0: no Swift file shared with another app.
- docs/qa/v$installed.md holds the step table, the verification of earlier fixes, the taste judgement and the timing summary docs/qa/trial.md asks for.
- docs/qa/trials.jsonl holds one row of version $installed with its times and its \`kind\`.
- Every problem the log ranks is filed or named as a duplicate of an open issue, and a comment on this issue lists them with the Moonlight project.

Filed by scripts/qa-trial-next.sh from factorium's $from.
BODY
add() { "$factorium" issue add tide-xcode "$title" --body-file "$body" --goal 11 --ahead "$@"; }
if ! answer=$(add); then
    # Issues other workers filed lately are listed, one `- tide-xcode#N "…"`
    # line each; this title is none of theirs, checked above.
    [ "$(printf '%s' "$answer" | jq -r '.error.code' 2>/dev/null)" = maybe_duplicate ] ||
        refused "factorium issue add refused: $answer"
    set --
    for n in $(printf '%s' "$answer" | jq -r '.error.message' | sed -n 's/^- tide-xcode#\([0-9]*\) .*/\1/p'); do
        set -- "$@" --distinct-from "$n: not a QA trial of v$installed"
    done
    answer=$(add "$@") || refused "factorium issue add refused: $answer"
fi
echo "qa-trial-next: filed tide-xcode#$(printf '%s' "$answer" | jq -r '.number') \"$title\"" >&2
echo "$none"
