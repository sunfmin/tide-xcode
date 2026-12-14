#!/bin/sh
# The QA trial's tasks line (docs/qa/trial.md), run by factorium's [idle]
# tasks line: prints `{"by": "tide-xcode qa-trial", "tasks": [...]}`, one
# task "QA trial of v<X>" when the installed tide-xcode is a release newer
# than every version the record of trials holds, none otherwise. It names
# only the version installed now, so of versions cut in quick succession
# only the newest is trialed.
#
# usage: scripts/qa-trial-next.sh [record]
#   record    the record of trials, a JSON object per line with its
#             "version" (default docs/qa/trials.jsonl)
#   TIDE_XCODE  the tide-xcode it asks (default the one on PATH)
# A tide-xcode that does not answer its version exits 1, printing nothing.
set -eu
cd "$(dirname "$0")/.."
record=${1:-docs/qa/trials.jsonl}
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
cat <<JSON
{"by": "tide-xcode qa-trial", "tasks": [{
  "kind": "qa-trial",
  "files": ["docs/qa/trial.md", "docs/qa/trials.jsonl"],
  "summary": "QA trial of v$installed: build a new app with the installed tide-xcode as a first-time user, judge its captures, file what they show",
  "steps": [
    "Follow docs/qa/trial.md for tide-xcode $installed, the version installed now.",
    "Write the trial log at docs/qa/v$installed.md and append its row to docs/qa/trials.jsonl, one commit.",
    "File each problem the trial and its captures show with factorium worker file, and add the captures to Moonlight as the brief says."
  ],
  "accept": [
    "docs/qa/v$installed.md holds the step table, the verification of earlier fixes, the taste judgement and the timing summary docs/qa/trial.md asks for.",
    "docs/qa/trials.jsonl holds one row of version $installed with its times.",
    "Every problem the log ranks is filed or named as a duplicate of an open issue, and a comment on the trial's issue lists them with the Moonlight project."
  ]
}]}
JSON
