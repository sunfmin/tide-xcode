#!/bin/sh
# The benchmark's reviewer (TIDE_XCODE_REVIEWER for `review run`), held
# still as the projects are: it reads one review request on stdin and
# answers a verdict that examines every capture in it and finds nothing; a
# comparison it answers with the capture shown first. No model runs, so
# `review run` times tide-xcode's own work and costs nothing.
set -eu
request=$(cat)
digest=$(printf '%s' "$request" | grep -o '"digest":"fnv1a64:[0-9a-f]*"' | tail -n 1 | sed 's/.*"\(fnv1a64:[0-9a-f]*\)"/\1/')
case $request in
    *'"kind":"tide-xcode.comparison"'*)
        printf '{"kind":"tide-xcode.preference","version":2,"comparison":"%s","preferred":"first","margin":"slight","reason":"The benchmark prefers no capture."}\n' "$digest"
        exit 0 ;;
esac
examined=$(printf '%s' "$request" | grep -o '"capture":"[^"]*"' | sed 's/"capture"://' | sort -u | paste -s -d, -)
printf '{"kind":"tide-xcode.verdict","version":1,"request":"%s","examined":[%s],"findings":[]}\n' "$digest" "$examined"
