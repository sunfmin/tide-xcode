#!/bin/sh
# Trial time in whole seconds (docs/qa/trial.md). With no measured waits,
# all elapsed time counts as work. Overlapping waits count only once and
# only while none of the recorded runs is going.
set -eu
usage() {
    cat <<'USAGE'
usage: scripts/qa-clock.sh [--runs <file>] <start epoch> [end epoch]
Print total_s, queue_s and work_s from the start until the end (default now).
Epochs are seconds. Ringmaster has no resource queue. To deduct measured
waits, pass one JSON object per run in a file, with asked_at, started_at
and ended_at in epoch milliseconds. Use null for events still to come.
USAGE
}
runs=/dev/null
case ${1:-} in
--help | -h) usage; exit 0 ;;
--runs) [ $# -ge 3 ] || { usage >&2; exit 2; }; runs=$2; shift 2 ;;
esac
[ $# -ge 1 ] && [ $# -le 2 ] || { usage >&2; exit 2; }
jq -s --argjson start "$1" --argjson end "${2:-$(date +%s)}" '
    # The seconds the spans [from, to], in ms, cover together in the trial.
    def covered:
        map([([.[0] / 1000, $start] | max), ([.[1] / 1000, $end] | min)]
            | select(.[0] < .[1]))
        | sort
        | reduce .[] as [$from, $to] ({s: 0, at: 0};
            .s += ([$to - ([$from, .at] | max), 0] | max) | .at = ([.at, $to] | max))
        | .s;
    ($end * 1000) as $now
    | . as $runs
    | [$runs[] | [.asked_at, .started_at // .ended_at // $now]] as $waits
    | [$runs[] | select(.started_at) | [.started_at, .ended_at // $now]] as $going
    | ((($waits + $going | covered) - ($going | covered)) | floor) as $queue
    | {total_s: ($end - $start), queue_s: $queue, work_s: ($end - $start - $queue)}' "$runs"
