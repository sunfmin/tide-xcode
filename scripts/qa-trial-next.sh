#!/bin/sh
# Suggest the next trial (docs/qa/trial.md) without filing or starting it.
# Compare with the last trial, so earlier releases still awaiting a trial
# count. When Git cannot compare the commits, err on the side of a trial.
set -eu
cd "$(dirname "$0")/.."
usage() {
    cat <<'USAGE'
usage: scripts/qa-trial-next.sh [--plan] [--cut <vX.Y.Z>] [record]
Print a JSON task list for the installed tide-xcode (TIDE_XCODE overrides it).
--cut uses a release just published at HEAD, even before it is installed.
The record defaults to docs/qa/trials.jsonl. Only a newer release that
ships changes qualifies. Skip a trial already on GitHub or while another
trial is open. Reading issues requires gh. No issues or workers are created.

--plan prints the same work as a Ringmaster plan, empty when none is due.
scripts/qa-trial-next.sh --plan | ringmaster plan --crew 'tide-xcode QA' --plan-file -
USAGE
}
plan= cut= record=
while [ "$#" -gt 0 ]; do
    case "$1" in
    --help | -h) usage; exit 0 ;;
    --plan) plan=yes ;;
    --cut)
        [ "$#" -ge 2 ] && printf '%s\n' "$2" | grep -Eq '^v[0-9]+\.[0-9]+\.[0-9]+$' || { usage >&2; exit 2; }
        cut=$2
        shift
        ;;
    -*) usage >&2; exit 2 ;;
    *) [ -z "$record" ] || { usage >&2; exit 2; }; record=$1 ;;
    esac
    shift
done
record=${record:-docs/qa/trials.jsonl}
none() {
    [ -n "$plan" ] || echo '{"by": "tide-xcode qa-trial", "tasks": []}'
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
installed=$(printf '%s\n' "$said" | sed -En 's/^tide-xcode ([0-9]+\.[0-9]+\.[0-9]+)$/\1/p')
# A build stamped with commits past its tag is no release.
[ -n "$installed" ] || none
trialed=$(jq -rs --arg v "$installed" '
    def number: split(".") | map(tonumber);
    map(.version) | max_by(number) // "" |
    if . != "" and number >= ($v | number) then "skip" else . end' "$record")
[ "$trialed" != skip ] || none
# A tag just published at HEAD may exist only on origin.
commit=v$installed
[ -z "$cut" ] || commit=HEAD
if [ -n "$trialed" ] && ships=$(scripts/shipped.sh "v$trialed" "$commit") && [ -z "$ships" ]; then
    echo "qa-trial-next: v$installed ships nothing new since v$trialed, the last one trialed: no trial" >&2
    none
fi
title="QA trial of v$installed"
issues=$(gh issue list --state all --search '"QA trial of" in:title' --limit 1000 --json title,state)
duplicate=$(printf '%s' "$issues" | jq -r --arg title "$title" '
    any(.[]; .title == $title or (.state == "OPEN" and (.title | test("^QA trial of v[0-9]"))))')
[ "$duplicate" = false ] || none

tasks=$(jq -cn --arg title "$title" --arg v "$installed" '{
    by: "tide-xcode qa-trial",
    tasks: [{
        kind: "qa-trial", files: ["docs/qa/v\($v).md", "docs/qa/trials.jsonl"],
        summary: $title,
        steps: "Read docs/qa/trial.md and docs/qa/log.md first. Try tide-xcode \($v) as a first-time user. Pick a first screen unlike the last three trials in docs/qa/trials.jsonl. Build from `tide-xcode new` and the installed help alone. Never read or copy sources from another app. Judge the captures, verify earlier fixes and record timings.",
        accept: "docs/qa/v\($v).md and one new trials.jsonl row with times and kind are committed together. The log records the fresh start, fixes, design judgement and timing, with scripts/qa-copied.sh exiting 0 as the last step. Match each ranked tool problem to a GitHub issue or file it with evidence. Include those issues, the log path and the Moonlight projects in your ringmaster done report."
    }]
}')
if [ -n "$plan" ]; then
    printf '%s\n' "$tasks" | jq -j -f scripts/plan.jq
else
    printf '%s\n' "$tasks"
fi
