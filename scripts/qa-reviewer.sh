#!/bin/sh
# The QA trial's reviewer (TIDE_XCODE_REVIEWER for `review run`,
# docs/qa/trial.md): a fresh `claude -p` per request, as a person setting
# up tide-xcode would wire one. It reads one review request on stdin and
# prints on stdout only the JSON object the request's instructions ask for. Each
# request and answer is kept in $QA_REVIEWER_LOG (default a new temporary
# directory), so the trial can time and quote them.
#
# A reviewer makes files of its own (montages of the captures, scripts), and
# chose fixed paths in /tmp for them, which nothing removed: it is given a
# scratch directory instead, as its TMPDIR and by name, gone as this ends.
#
# Where stablehand is installed, claude starts through `stablehand run`, on an
# account `stablehand pick` says has room: in the 0.1.122 trial the host's
# default login, at its weekly limit, refused all six concept judgements in
# 2 s while another account had room. Where it is missing, `claude` starts
# on its own login.
set -eu
log=${QA_REVIEWER_LOG:-$(mktemp -d -t tide-qa-reviewer)}
mkdir -p "$log"
stamp=$(date +%H%M%S)-$$
request=$log/$stamp.json
cat > "$request"
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
prompt="You are an independent UI reviewer. The file $request holds one review request (JSON) from tide-xcode. Read it, follow its \"instructions\" field exactly, Read every capture image (PNG path) it names that you must judge, and answer with ONLY the single JSON object the instructions ask for: no prose, no code fences. Write every file you make on the way (a montage, a script, notes) only under $scratch, never elsewhere in /tmp: it is removed as you end."
# What it prints that is no JSON (a usage limit, an auth error, prose before
# the object) goes to stderr, where `review run` quotes it, never dropped;
# so does all it says on stderr, kept in the log too.
run=
command -v stablehand >/dev/null 2>&1 && run='stablehand run --engine claude-code'
TMPDIR=$scratch $run claude -p "$prompt" --allowedTools Read --permission-mode bypassPermissions 2>"$log/$stamp.err" |
    sed -e '/^```/d' |
    awk '/^[[:space:]]*\{/ { p = 1 } p { print; next } NF { print > "/dev/stderr" }' > "$log/$stamp.out"
cat "$log/$stamp.err" >> "$log/stderr.txt"
cat "$log/$stamp.err" >&2
cat "$log/$stamp.out"
