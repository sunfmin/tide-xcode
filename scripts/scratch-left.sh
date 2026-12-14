#!/bin/sh
# The scratch directories a run of the tests leaves in /tmp (each made and
# removed by service/scratch.mbt's with_scratch, whose name ends with the
# run's tag when its variable is set):
#
#   eval "$(scratch-left.sh start)"   sets the variable to a new run's tag
#   scratch-left.sh check             fails naming each of this user's
#                                     entries in /tmp left by that run
#
# Only the run's own count: another run beside it (a gate in another
# worktree) has its own tag, or none.
set -eu
cd "$(dirname "$0")/.."
read_let() {
    sed -n "s/^pub let $1 : String = \"\(.*\)\"\$/\1/p" service/scratch.mbt
}
prefix=$(read_let scratch_prefix)
variable=$(read_let scratch_run_variable)
[ -n "$prefix" ] && [ -n "$variable" ] || {
    echo "scratch-left: no scratch_prefix or scratch_run_variable in service/scratch.mbt" >&2
    exit 1
}
case "${1:-}" in
start) echo "export $variable=g$$-$(date +%s)" ;;
check)
    run=$(printenv "$variable" || true)
    [ -n "$run" ] || {
        echo "scratch-left: $variable is not set: eval \"\$(scripts/scratch-left.sh start)\" first" >&2
        exit 1
    }
    left=$(find /tmp/ -maxdepth 1 -user "$(id -u)" -name "$prefix*-$run.*" | sort)
    [ -z "$left" ] || {
        echo "scratch-left: the tests left these in /tmp; make each with @service.with_scratch, which removes it:" >&2
        printf '%s\n' "$left" >&2
        exit 1
    }
    ;;
*)
    echo "usage: scratch-left.sh start | check" >&2
    exit 2
    ;;
esac
