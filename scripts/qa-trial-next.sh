#!/bin/sh
# The QA trial's filer (docs/qa/trial.md), run last in factorium's [idle]
# tasks line: once the installed tide-xcode is a release newer than every
# version the record of trials holds, it files "QA trial of v<X>" as an
# issue of its own (goal 11), ready at once, outside the night window and
# the bundle of idle tasks. It files nothing while an issue of that title,
# open or closed, is on the tracker, so each version is trialed at most
# once. It names only the version installed now, so of versions cut in
# quick succession only the newest is trialed. It always answers
# `{"by": "tide-xcode qa-trial", "tasks": []}`, saying on stderr what it filed.
#
# usage: scripts/qa-trial-next.sh [record]
#   record    the record of trials, a JSON object per line with its
#             "version" (default docs/qa/trials.jsonl)
#   TIDE_XCODE  the tide-xcode it asks (default the one on PATH)
#   FACTORIUM   the factorium it files with (default the one on PATH)
# A tide-xcode that does not answer its version, or a tracker that refuses
# to list or to file, exits 1, printing nothing on stdout.
set -eu
cd "$(dirname "$0")/.."
record=${1:-docs/qa/trials.jsonl}
factorium=${FACTORIUM:-factorium}
said=$("${TIDE_XCODE:-tide-xcode}" --version) || {
    echo "qa-trial-next: no installed tide-xcode answers --version" >&2
    exit 1
}
installed=$(printf '%s\n' "$said" | sed -n 's/^tide-xcode \([0-9]*\.[0-9]*\.[0-9]*\)$/\1/p')
none='{"by": "tide-xcode qa-trial", "tasks": []}'
# A build stamped with commits past its tag is no release.
[ -n "$installed" ] || { echo "$none"; exit 0; }
newest=$( (sed -n 's/.*"version": *"\([0-9]*\.[0-9]*\.[0-9]*\)".*/\1/p' "$record" 2>/dev/null; echo "$installed") |
    sort -t. -k1,1n -k2,2n -k3,3n | tail -n 1)
# Newer than every trial: the sort puts it last, and no trial is of it.
if [ "$newest" != "$installed" ] || grep -q "\"version\": *\"$installed\"" "$record" 2>/dev/null; then
    echo "$none"
    exit 0
fi
title="QA trial of v$installed"
issues=$("$factorium" issue list tide-xcode --closed) || {
    echo "qa-trial-next: factorium issue list refused: $issues" >&2
    exit 1
}
if printf '%s' "$issues" | jq -e --arg t "$title" 'any(.[]; .title == $t)' >/dev/null; then
    echo "$none"
    exit 0
fi
body=$(mktemp)
trap 'rm -f "$body"' EXIT
cat >"$body" <<BODY
QA trial of v$installed: build a new app with the installed tide-xcode as a first-time user, judge its captures, file what they show.

Files: docs/qa/trial.md, docs/qa/trials.jsonl

## Steps

1. Follow docs/qa/trial.md for tide-xcode $installed, the version installed now.
2. Write the trial log at docs/qa/v$installed.md and append its row to docs/qa/trials.jsonl, one commit.
3. File each problem the trial and its captures show with factorium worker file, and add the captures to Moonlight as the brief says.

## Acceptance

- docs/qa/v$installed.md holds the step table, the verification of earlier fixes, the taste judgement and the timing summary docs/qa/trial.md asks for.
- docs/qa/trials.jsonl holds one row of version $installed with its times.
- Every problem the log ranks is filed or named as a duplicate of an open issue, and a comment on this issue lists them with the Moonlight project.

Filed by scripts/qa-trial-next.sh from factorium's [idle] tasks line.
BODY
add() { "$factorium" issue add tide-xcode "$title" --body-file "$body" --goal 11 "$@"; }
if ! answer=$(add); then
    # Issues other workers filed lately are listed, one `- tide-xcode#N "…"`
    # line each; this title is none of theirs, checked above.
    [ "$(printf '%s' "$answer" | jq -r '.error.code' 2>/dev/null)" = maybe_duplicate ] || {
        echo "qa-trial-next: factorium issue add refused: $answer" >&2
        exit 1
    }
    set --
    for n in $(printf '%s' "$answer" | jq -r '.error.message' | sed -n 's/^- tide-xcode#\([0-9]*\) .*/\1/p'); do
        set -- "$@" --distinct-from "$n: not a QA trial of v$installed"
    done
    answer=$(add "$@") || {
        echo "qa-trial-next: factorium issue add refused: $answer" >&2
        exit 1
    }
fi
echo "qa-trial-next: filed tide-xcode#$(printf '%s' "$answer" | jq -r '.number') \"$title\"" >&2
echo "$none"
