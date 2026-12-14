#!/bin/sh
# The QA trial's reviewer (TIDE_XCODE_REVIEWER for `review run`,
# docs/qa/trial.md): a fresh `claude -p` per request, as a person setting
# up tide-xcode would wire one. It reads one review request on stdin and
# prints only the JSON object the request's instructions ask for. Each
# request and answer is kept in $QA_REVIEWER_LOG (default a new temporary
# directory), so the trial can time and quote them.
set -eu
log=${QA_REVIEWER_LOG:-$(mktemp -d -t tide-qa-reviewer)}
mkdir -p "$log"
stamp=$(date +%H%M%S)-$$
request=$log/$stamp.json
cat > "$request"
prompt="You are an independent UI reviewer. The file $request holds one review request (JSON) from tide-xcode. Read it, follow its \"instructions\" field exactly, Read every capture image (PNG path) it names that you must judge, and answer with ONLY the single JSON object the instructions ask for: no prose, no code fences."
claude -p "$prompt" --allowedTools Read --permission-mode bypassPermissions 2>>"$log/stderr.txt" |
    sed -e '/^```/d' | awk '/^[[:space:]]*\{/ { p = 1 } p' > "$log/$stamp.out"
cat "$log/$stamp.out"
