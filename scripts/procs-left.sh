#!/bin/sh
# The processes a gate run started that outlive it: gate.sh ends them all
# before it returns, green, red or ended by a signal, so none writes into its
# checkout after, a landing's worktree factorium removes as the gate ends
# among them (on 2026-12-18 a landing's gate factorium ended left builds
# that wrote 2006 files into its removed worktree 19 s later).
#
#   procs-left.sh end <run> [<gate> [<spare>]]
#                                     ends, at once, every process run <run>
#                                     started that still runs, <gate>'s
#                                     descendants among them, but <spare> and
#                                     its own, naming them on stderr; answers
#                                     once none is left
#   procs-left.sh watch <run> <gate>  starts, in a session of its own, the
#                                     watcher, and prints its pid: once the
#                                     process <gate> has ended, it runs `end
#                                     <run>` again and again for 5 s, then
#                                     ends. A gate that returns ends it (its
#                                     EXIT trap, by that pid); one ended by a
#                                     signal leaves it to run, as a gate
#                                     ended by SIGKILL runs no trap, and
#                                     factorium's KILL, 2 s after its TERM,
#                                     may leave compilers it did not list
#
# <run> is the gate's own scratch directory, exported as TIDE_CLI_SCRATCH
# (scripts/scratch-left.sh run): every process the gate starts inherits it.
# What factorium ends with the gate's session is not all of them:
# - the Moonlight conformance suite starts its second endpoint in a session
#   of its own (`detached: true`), and with it that endpoint's tide-host,
#   its `swift build` and their compilers;
# - Swift Build starts each compiler in a process group of its own and with
#   an environment of its own, so a `swift-build` ended by SIGKILL, or by a
#   signal to its group, leaves its compilers running, their parent launchd,
#   writing into the package's .build for seconds after; one that got TERM
#   goes on compiling, and starts compilers after factorium listed the
#   session to KILL it, which no KILL reaches.
# So a process is the run's when its environment holds TIDE_CLI_SCRATCH=<run>
# (ps reads it of every program but Apple's own, /bin/sh among them), when it
# descends from <gate>, when its parent is the run's, or when it is an orphan
# (its parent launchd) whose command names this checkout. This script, what
# it runs and what runs it are not.
# Each found is stopped first, so it starts no other and none is reparented
# while they are listed, then killed; listed again until none is found.
set -u
cd "$(dirname "$0")/.."
root=$(pwd -P)

# The pids of run $1's processes, one a line; $2 the gate, if it runs; $3 a
# process spared, with its descendants.
left() {
    {
        # The environment, after each command, only where the marker is.
        ps -E -ww -ax -o pid=,command= 2>/dev/null |
            awk -v mark="TIDE_CLI_SCRATCH=$1" '{
                at = index($0, " " mark)
                if (at) {
                    next_char = substr($0, at + 1 + length(mark), 1)
                    if (next_char == "" || next_char == " ") print "marked", $1
                }
            }'
        ps -ax -o pid=,ppid=,command= 2>/dev/null | awk '{ print "row", $0 }'
    } | awk -v me="$$" -v gate="${2:-0}" -v spare="${3:-0}" -v root="$root/" '
        $1 == "marked" { marked[$2] = 1; next }
        {
            pid = $2; parent[pid] = $3
            command = $0; sub(/^row +[0-9]+ +[0-9]+ /, "", command)
            if ($3 == 1 && index(command, root)) marked[pid] = 1
            if (pid == gate) marked[pid] = 1
        }
        END {
            # Ours: this script, what it runs, and what runs it; and the
            # spared, with what it runs.
            for (pid in parent) {
                for (p = pid; p != "" && p > 1; p = parent[p]) if (p == me || p == spare) { ours[pid] = 1; break }
            }
            for (p = parent[me]; p != "" && p > 1; p = parent[p]) ours[p] = 1
            # The descendants of the run'\''s, by parent, their own environment
            # or not.
            do {
                grew = 0
                for (pid in parent) if (!(pid in marked) && (parent[pid] in marked)) { marked[pid] = 1; grew = 1 }
            } while (grew)
            for (pid in marked) if ((pid in parent) && !(pid in ours)) print pid
        }'
}

case "${1:-}" in
end)
    run=${2:?usage: procs-left.sh end <run> [<gate> [<spare>]]}
    gate=${3:-}
    spare=${4:-}
    # A bound, not a wait: each round signals what it finds at once.
    rounds=0
    while pids=$(left "$run" "$gate" "$spare") && [ -n "$pids" ]; do
        rounds=$((rounds + 1))
        if [ "$rounds" -gt 50 ]; then
            echo "procs-left: still running after 50 rounds: $(echo $pids)" >&2
            exit 1
        fi
        named=$(ps -o comm= -p "$(echo $pids | tr ' ' ',')" 2>/dev/null | sed 's|.*/||' | sort | uniq -c | awk '{ printf "%s%s %s", sep, $1, $2; sep = ", " }')
        echo "procs-left: ending what the gate left: $named" >&2
        # shellcheck disable=SC2086
        kill -STOP $pids 2>/dev/null
        # shellcheck disable=SC2086
        kill -KILL $pids 2>/dev/null
        sleep 0.1
    done
    ;;
watch)
    run=${2:?usage: procs-left.sh watch <run> <gate>}
    gate=${3:?usage: procs-left.sh watch <run> <gate>}
    # perl, which macOS has, for setsid(2): out of the gate's session, which
    # factorium ends with the gate.
    perl -MPOSIX -e 'POSIX::setsid(); exec @ARGV or exit 1' \
        sh -c 'while kill -0 "$1" 2>/dev/null; do sleep 0.25; done
            until=$(($(date +%s) + 5))
            while [ "$(date +%s)" -lt "$until" ]; do "$0" end "$2"; sleep 0.25; done' \
        "$root/scripts/procs-left.sh" "$gate" "$run" </dev/null >/dev/null 2>&1 &
    echo $!
    ;;
*)
    echo "usage: procs-left.sh end <run> [<gate> [<spare>]] | watch <run> <gate>" >&2
    exit 2
    ;;
esac
