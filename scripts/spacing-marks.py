# /// script
# requires-python = ">=3.11"
# ///
"""Scores a tide-xcode build's rule, `spacing` unless --rule names another,
against its marked test set.

usage: uv run scripts/spacing-marks.py <tide-xcode binary> [--rule RULE] [--trials DIR]

Runs `review check` of the binary over every evidence file the QA trials
kept (DIR/<app>/.build/**/evidence*.json, against DIR/<app>/design/
design-system.json; DIR defaults to ~/Developments/tide-trials), and counts
the rule's distinct findings (app, key, message) by their mark in
fixtures/<rule>/marks.json: `true`, `false` or `unsure`, with why. Prints one
JSON object: the set it ran on, the counts, the findings (each review's, summed: warnings
an agent must explain, or the bar's, which the owner weighs), the screens with a true finding, and every finding
the marks lack. Exits 1 when one is unmarked: mark it there, by its cause, and
answer a false one in the rule (ADR 0003).
"""

import argparse
import concurrent.futures
import glob
import json
import os
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("binary")
    ap.add_argument("--trials", default=os.path.expanduser("~/Developments/tide-trials"))
    ap.add_argument("--rule", default="spacing")
    ap.add_argument("--marks")
    args = ap.parse_args()
    args.marks = args.marks or os.path.join(HERE, "..", "fixtures", args.rule, "marks.json")
    doc = json.load(open(args.marks))
    causes = doc["causes"]
    marks = {(m[0], m[1], m[2]): causes[m[3]]["mark"] for m in doc["marks"]}

    runs = []
    for path in sorted(glob.glob(f"{args.trials}/*/.build/**/evidence*.json", recursive=True)):
        app = os.path.relpath(path, args.trials).split(os.sep)[0]
        system = os.path.join(args.trials, app, "design", "design-system.json")
        try:
            evidence = json.load(open(path))
        except (OSError, ValueError):
            continue
        if evidence.get("kind") == "tide-xcode.evidence" and os.path.exists(system):
            runs.append((app, path, system, evidence))

    def check(run):
        app, path, system, evidence = run
        out = subprocess.run(
            [args.binary, "review", "check", "--evidence", path, "--system", system,
             "--revision", evidence["revision"]],
            capture_output=True, text=True,
        )
        answer = json.loads(out.stdout)
        if "warnings" not in answer:
            raise SystemExit(f"{path}: {out.stdout[:300]}")
        # A warning, or a finding on the bar, which `review check` answers
        # apart as it blocks nothing.
        found = answer["warnings"] + answer.get("bar", [])
        return app, path, [w for w in found if w["rule"] == args.rule]

    with concurrent.futures.ThreadPoolExecutor(8) as pool:
        checked = list(pool.map(check, runs))

    counts = {"true": 0, "false": 0, "unsure": 0}
    distinct, unmarked, screens, warnings = set(), [], set(), 0
    for app, path, found in checked:
        warnings += len(found)
        for w in found:
            key = (app, w["key"], w["message"])
            mark = marks.get(key)
            if mark == "true":
                screens.add((path, w["key"].split("#")[0]))
            if key in distinct:
                continue
            distinct.add(key)
            if mark is None:
                unmarked.append({"app": app, "key": w["key"], "message": w["message"]})
            else:
                counts[mark] += 1
    platforms = sorted({c["variant"]["platform"] for _, _, _, e in runs for c in e["captures"]})
    print(json.dumps({
        "evidence": len(runs),
        "apps": len({r[0] for r in runs}),
        "platforms": platforms,
        "true": counts["true"],
        "false": counts["false"],
        "unsure": counts["unsure"],
        "warnings": warnings,
        "distinct": len(distinct),
        "true_screens": len(screens),
        "unmarked": unmarked,
    }, indent=2, ensure_ascii=False))
    return 1 if unmarked else 0


if __name__ == "__main__":
    sys.exit(main())
