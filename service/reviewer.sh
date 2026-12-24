#!/bin/sh
# tide-xcode's own reviewer (docs/adr/0102-the-tool-ships-its-reviewer.md):
# one fresh agent per request. It reads one request on stdin, a review's or
# any JSON holding `instructions`, and prints on stdout what the engine
# answers: the JSON object those ask for, and any words around it. The
# binary carries this file and starts it by `sh -c` (service/reviewer.mbt),
# which picks the engine:
#
#   reviewer.sh <claude | codex | agy> [<its name in stablehand>]
#
# With that name, the engine starts through `stablehand run`, on an
# account that has room: a default login at its weekly limit refuses every
# request while another account could answer.
#
# The agent works in a scratch directory, its working directory and TMPDIR,
# gone as this ends: no project's instructions reach it, and the files it
# makes on its way (montages of the captures, scripts) stay in it. It reads
# the captures and writes nowhere else: claude's commands and codex by their
# sandboxes, and claude runs none without one; claude's Write by its rule,
# which takes the directory's real path; agy by rules that refuse it every command and write, as its `--sandbox`
# let a command write in $HOME (2026-12-20). `--bare` keeps stablehand from
# adding the host's own flags, which may lift these.
#
# $TIDE_XCODE_REVIEWER_LOG, when set, is a directory that keeps each request
# (`<stamp>.json`), all the engine printed (`.out`) and what it said on
# stderr (`.err`).
set -eu
engine=$1
run=${2:+stablehand run --bare --engine $2}
scratch=$(cd "$(mktemp -d)" && pwd -P)
trap 'rm -rf "$scratch"' EXIT
trap 'exit 129' HUP
trap 'exit 130' INT
trap 'exit 143' TERM
log=${TIDE_XCODE_REVIEWER_LOG:-$scratch}
mkdir -p "$log"
log=$(cd "$log" && pwd)
stamp=$(date +%H%M%S)-$$
request=$log/$stamp.json
cat > "$request"
cd "$scratch"
export TMPDIR="$scratch"
prompt="You are an independent UI reviewer. The file $request holds one review request (JSON) from tide-xcode. Read it, follow its \"instructions\" field exactly, look at every capture image (PNG path) it names that you must judge, and answer with ONLY the single JSON object the instructions ask for: no prose before or after it, no code fences. Use only the programs this host has: install and download nothing, and start nothing in the background, so that your last message is that object. Write every file you make on the way (a montage, a script, notes) only under $scratch, never elsewhere in /tmp: it is removed as you end."
ask() {
    case $engine in
    claude)
        $run claude -p "$prompt" --allowedTools Read Bash "Edit(/$scratch/**)" --permission-mode dontAsk \
            --settings '{"sandbox":{"enabled":true,"failIfUnavailable":true,"autoAllowBashIfSandboxed":true,"allowUnsandboxedCommands":false}}'
        ;;
    codex) $run codex exec --ephemeral --skip-git-repo-check --sandbox workspace-write "$prompt" ;;
    agy)
        $run agy -p "$prompt" --sandbox \
            --settings '{"toolPermission":"request-review","permissions":{"allow":["read_file(*)"],"deny":["command(*)","write_file(*)"]}}'
        ;;
    esac
}
# Each byte is passed on as it comes, unfiltered: the tool finds the object
# in it, and ends an engine that printed one and does not exit
# (service/review.mbt), which a filter holding the last line would hide.
ask </dev/null 2>"$log/$stamp.err" | tee "$log/$stamp.out"
# codex tells its whole session on stderr, its error last; before it,
# stablehand's line names the account it started on.
awk 'NR == 1 && /^stablehand: / { print; next }
    { last[NR] = $0 }
    END { for (n = NR - 4; n <= NR; n++) if (n in last) print last[n] }' "$log/$stamp.err" >&2
