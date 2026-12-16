#!/bin/sh
# The QA trial's clock (docs/qa/trial.md): its wall time, split into the
# host's queue and the trial's own work, from the heavy runs factorium keeps
# on the trial's issue. It prints `{"total_s", "queue_s", "work_s"}`, whole
# seconds: `queue_s` is the time a run of the trial waited in the queue and
# none of its runs was going, so waits side by side count once and it never
# passes `total_s`; `work_s` is the rest. A run withdrawn before it started
# leaves the tracker, and its wait counts as work.
#
# usage: scripts/qa-clock.sh <issue number> <start epoch> [end epoch, default now]
#   FACTORIUM   the factorium it asks (default the one on PATH)
set -eu
[ $# -ge 2 ] || {
    echo "usage: qa-clock.sh <issue number> <start epoch> [end epoch]" >&2
    exit 2
}
issue=$("${FACTORIUM:-factorium}" issue show tide-xcode "$1" --steps)
printf '%s' "$issue" | jq --argjson start "$2" --argjson end "${3:-$(date +%s)}" '
    # The seconds the spans [from, to], in ms, cover together in the trial.
    def covered:
        map([([.[0] / 1000, $start] | max), ([.[1] / 1000, $end] | min)]
            | select(.[0] < .[1]))
        | sort
        | reduce .[] as [$from, $to] ({s: 0, at: 0};
            .s += ([$to - ([$from, .at] | max), 0] | max) | .at = ([.at, $to] | max))
        | .s;
    ($end * 1000) as $now
    | [.spent.attempts[].steps.heavy[]] as $runs
    | [$runs[] | [.asked_at, .started_at // .ended_at // $now]] as $waits
    | [$runs[] | select(.started_at) | [.started_at, .ended_at // $now]] as $going
    | ((($waits + $going | covered) - ($going | covered)) | floor) as $queue
    | {total_s: ($end - $start), queue_s: $queue, work_s: ($end - $start - $queue)}'
