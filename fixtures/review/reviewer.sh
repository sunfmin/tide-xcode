#!/bin/sh
# A stand-in for the reviewer `review run` starts (TIDE_XCODE_REVIEWER): it
# reads one review request on stdin and answers one verdict, as the
# request's instructions ask. REVIEWER_MODE picks the answer: `review` (the
# default) examines every capture and raises one review item; `warning`
# raises a warning instead; `partial` examines the first capture alone;
# `other` answers another request; `garbage` answers no JSON; `fail` exits 3.
# A comparison it answers with the capture shown first, whatever the order:
# a tie, as a judge led by position makes. REVIEWER_DELAY, when set, is the
# seconds it takes over each answer, as a model would.
set -eu
request=$(cat)
sleep "${REVIEWER_DELAY:-0}"
digest=$(printf '%s' "$request" | grep -o '"digest":"fnv1a64:[0-9a-f]*"' | tail -n 1 | sed 's/.*"\(fnv1a64:[0-9a-f]*\)"/\1/')
case $request in
    *'"kind":"tide-xcode.comparison"'*)
        printf '{"kind":"tide-xcode.preference","version":1,"comparison":"%s","preferred":"first","reason":"The first reads more calmly."}\n' "$digest"
        exit 0 ;;
esac
captures=$(printf '%s' "$request" | grep -o '"capture":"[^"]*"' | sed 's/"capture"://')
first=$(printf '%s\n' "$captures" | sed -n 1p)
examined=$(printf '%s\n' "$captures" | paste -s -d, -)
mode=${REVIEWER_MODE:-review}
severity=review
case $mode in
    fail) echo "reviewer: no model available" >&2; exit 3 ;;
    garbage) echo "I looked at it and it is fine."; exit 0 ;;
    other) digest=fnv1a64:0000000000000000 ;;
    partial) examined=$first ;;
    warning) severity=warning ;;
esac
printf '{"kind":"tide-xcode.verdict","version":1,"request":"%s","examined":[%s],"findings":[{"severity":"%s","guidance":["AD-006"],"capture":%s,"element":"submit","finding":"Sign in and Forgot password? compete for attention.","fix":"Set Forgot password? in the secondary text style.","evidence":"Both are 17 pt or larger on the same background."}]}\n' \
    "$digest" "$examined" "$severity" "$first"
