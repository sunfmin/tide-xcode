#!/bin/sh
# A stand-in for the reviewer `review run` starts (TIDE_XCODE_REVIEWER): it
# reads one review request on stdin and answers one verdict, as the
# request's instructions ask. REVIEWER_MODE picks the answer: `review` (the
# default) examines every capture and raises one review item; `warning`
# raises a warning instead; `elsewhere` raises that warning on no element;
# `uneven` raises it in part 2 of a request in parts, a review item in the
# others; `misread` one on `help`'s label, `unlabelled` one on `submit`'s;
# `undoes` one by AD-173 on `submit`; `objects` a warning on no element;
# `partial` examines the first capture alone, and `noted` says so in a
# field of its own, `note`;
# `other` answers another request; `garbage` answers no JSON; `fail` exits 3;
# `twice` prints its verdict twice, an empty line between, as a reviewer once
# did; `differ` prints it and then one whose finding differs; `before` and
# `after` print a sentence on that side of it, an empty line between; `raw`
# puts a line break, a tab and a carriage return as they are in the finding's
# text and in a comparison's reason, a sentence after the one and before the
# other.
# A verdict request whose capture's detail file is missing exits 4.
# A comparison it answers with the capture shown first, whatever the order:
# a tie, as a judge led by position makes, echoing REVIEWER_ECHO as its
# `comparison` when set (a slip of the reviewer's: an id it saw first). A
# comparison whose text holds REVIEWER_BAD it answers with no JSON: every
# time, or when REVIEWER_ONCE names a directory, the first REVIEWER_TIMES
# times alone (1 when unset).
# A restatement it answers that its first finding restates its first standing
# one, or, with none standing, its second the first; REVIEWER_BAD holds for it
# as for a comparison.
# A recheck it answers that the label of its first finding refutes it when that
# is `Help`, that an earlier fix does when it cites AD-173, and that none is
# refuted otherwise; REVIEWER_BAD holds for it too.
# A reconciliation it answers, in the mode `objects`, that its first finding
# objects to the first fix asked, when the request holds that fix and asks for
# one that meets both, and that none does otherwise; REVIEWER_BAD holds for it
# too.
# A settlement it answers that its first fault is REVIEWER_SETTLED (`review`
# when unset); REVIEWER_BAD holds for it too.
# REVIEWER_DELAY, when set, is the seconds it takes over each answer, as a
# model would. REVIEWER_RUNNING, when set, is a directory where it appends to
# `seen` how many of it run as it starts, itself among them.
set -eu
request=$(cat)
if [ -n "${REVIEWER_RUNNING:-}" ]; then
    trap 'rm -f "$REVIEWER_RUNNING/up-$$"' EXIT
    : > "$REVIEWER_RUNNING/up-$$"
    set -- "$REVIEWER_RUNNING"/up-*
    echo "$#" >> "$REVIEWER_RUNNING/seen"
fi
sleep "${REVIEWER_DELAY:-0}"
digest=$(printf '%s' "$request" | grep -o '"digest":"fnv1a64:[0-9a-f]*"' | tail -n 1 | sed 's/.*"\(fnv1a64:[0-9a-f]*\)"/\1/')
case $request in
    *'"kind":"tide-xcode.comparison"'* | *'"kind":"tide-xcode.restatement"'* | *'"kind":"tide-xcode.recheck"'* | *'"kind":"tide-xcode.reconciliation"'* | *'"kind":"tide-xcode.settlement"'*)
        case ${REVIEWER_BAD:-} in
            ?*) case $request in
                *"$REVIEWER_BAD"*)
                    marker=${REVIEWER_ONCE:-}/$(printf '%s' "$digest" | tr -d :)
                    bad=$([ -z "${REVIEWER_ONCE:-}" ] && echo yes || :)
                    k=1
                    while [ -z "$bad" ] && [ "$k" -le "${REVIEWER_TIMES:-1}" ]; do
                        mkdir "$marker-$k" 2>/dev/null && bad=yes
                        k=$((k + 1))
                    done
                    if [ -n "$bad" ]; then
                        echo "First, I think. The ring reads better."
                        exit 0
                    fi ;;
                esac ;;
        esac
        case $request in
            *'"kind":"tide-xcode.recheck"'*)
                refuted=
                case $request in
                    *'"label":"Help"'*) refuted='{"finding":0,"by":"label","why":"The label names the button."}' ;;
                    *'"AD-173"'*'"asked":['*) refuted='{"finding":0,"by":"asked","why":"The fix asked for it."}' ;;
                esac
                echo '{"kind":"tide-xcode.rechecked","version":1,"refuted":['"$refuted"']}'
                exit 0 ;;
            *'"kind":"tide-xcode.reconciliation"'*)
                reconciled=
                case ${REVIEWER_MODE:-}$request in
                    objects*'that meets both'*'"asked":[{"asked":0,'*'"fix":"Set Forgot password? in the secondary text style."'*'"findings":['*) reconciled='{"finding":0,"asked":0,"fix":"Keep the secondary style, a size larger.","why":"It asked for the quieter style."}' ;;
                esac
                echo '{"kind":"tide-xcode.reconciled","version":1,"reconciled":['"$reconciled"']}'
                exit 0 ;;
            *'"kind":"tide-xcode.settlement"'*)
                echo '{"kind":"tide-xcode.settled","version":1,"settled":[{"fault":0,"severity":"'"${REVIEWER_SETTLED:-review}"'","why":"How far they compete is weighed."}]}'
                exit 0 ;;
            *'"kind":"tide-xcode.restatement"'*)
                again=1
                case $request in *'"standing":['*) again=0 ;; esac
                echo '{"kind":"tide-xcode.restated","version":1,"restated":[{"finding":'$again',"standing":0}]}'
                exit 0 ;;
        esac
        reason='The first reads more calmly.'
        if [ "${REVIEWER_MODE:-}" = raw ]; then
            reason=$(printf 'The first\nreads\tmore\rcalmly.')
            printf 'I looked at both.\n\n'
        fi
        printf '{"kind":"tide-xcode.preference","version":2,"comparison":"%s","preferred":"first","margin":"clear","reason":"%s"}\n' "${REVIEWER_ECHO:-$digest}" "$reason"
        exit 0 ;;
esac
# Each capture's detail file is there to Read while the reviewer runs.
for detail in $(printf '%s' "$request" | grep -o '"detail":"[^"]*"' | sed 's/"detail":"\(.*\)"/\1/'); do
    [ -s "$detail" ] || { echo "reviewer: no detail file $detail" >&2; exit 4; }
done
captures=$(printf '%s' "$request" | grep -o '"capture":"[^"]*"' | sed 's/"capture"://')
first=$(printf '%s\n' "$captures" | sed -n 1p)
examined=$(printf '%s\n' "$captures" | paste -s -d, -)
mode=${REVIEWER_MODE:-review}
note=
severity=review
guidance=AD-006
element='"submit"'
rivals='compete for attention'
case $mode in
    raw) rivals=$(printf 'compete\nfor\tattention\rnow') ;;
    fail) echo "reviewer: no model available" >&2; exit 3 ;;
    garbage) echo "I looked at it and it is fine."; exit 0 ;;
    other) digest=fnv1a64:0000000000000000 ;;
    partial) examined=$first ;;
    noted) examined=$first note=',"note":"I opened one capture."' ;;
    warning) severity=warning ;;
    elsewhere) severity=warning element=null ;;
    objects) severity=warning guidance=AD-145 element=null ;;
    uneven) case $request in *'"part":{"number":2,'*) severity=warning ;; esac ;;
    misread) severity=warning guidance=AD-082 element='"help"' ;;
    unlabelled) severity=warning guidance=AD-082 ;;
    undoes) severity=warning guidance=AD-173 ;;
esac
verdict=$(printf '{"kind":"tide-xcode.verdict","version":1,"request":"%s","examined":[%s],"findings":[{"severity":"%s","guidance":["%s"],"capture":%s,"element":%s,"finding":"Sign in and Forgot password? %s.","fix":"Set Forgot password? in the secondary text style.","evidence":"Both are 17 pt or larger on the same background."}]%s}' \
    "$digest" "$examined" "$severity" "$guidance" "$first" "$element" "$rivals" "$note")
case $mode in
    twice) printf '%s\n\n%s\n' "$verdict" "$verdict" ;;
    before) printf 'I opened every capture. My verdict:\n\n%s\n' "$verdict" ;;
    after | raw) printf '%s\n\nThe JSON verdict above is final.\n' "$verdict" ;;
    differ) printf '%s\n%s\n' "$verdict" "$(printf '%s' "$verdict" | sed 's/compete for attention/differ/')" ;;
    *) printf '%s\n' "$verdict" ;;
esac
