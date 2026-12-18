# /// script
# requires-python = ">=3.11"
# ///
"""Writes the taste judge's known set, bench/calibration/known.json, from what
this host keeps (bench/README.md, ADR 0020).

usage: uv run scripts/calibration-set.py [--trials DIR] [--cache DIR] [--out FILE]

Three sources, each pair's better capture known:
- trial-revision: of each QA trial with two reviewed evidence versions
  (DIR/<app>/.build/evidence-<v>, review-<v>.json; DIR defaults to
  ~/Developments/tide-trials), one capture the first review found a fault on
  that the last review found nothing on, redrawn since: the last better.
- starter-vs-trial: the starter's own list (kept as palanta's and marani's
  evidence-starter) against the same capture of distinctive apps' last
  version: the app better.
- wiserui-web: 16 web pairs of WiserUI-Bench (CC BY-NC-SA 4.0, fetched from
  the authors' repository at a pinned commit into CACHE, ~/.cache/tide-xcode/
  calibration by default, its markers inpainted by the authors' script): the
  A/B test's winner better. Its mobile pairs are left out: each is one
  picture of both variants.

Every image shown is copied to CACHE/shown under a name that says nothing of
the answer: the judge reads the path, and `win.png` or `evidence-v1` would
tell it. Nothing it downloads is committed: the set names copies in CACHE.
"""

import argparse
import hashlib
import json
import os
import random
import re
import shutil
import subprocess
import sys

HOME = os.path.expanduser("~")
WISERUI = "https://github.com/jeochris/wiserui-bench"
WISERUI_COMMIT = "010a1036efd3faa5140da945b68cc23c6d9d7585"
STARTERS = [("palanta", "starter"), ("marani", "starter")]
DISTINCT = ["grybai", "vulyk", "tassa", "marani", "palanta", "kvasek"]


def tilde(path):
    return "~" + path[len(HOME):] if path.startswith(HOME) else path


def neutral(src, shown):
    data = open(src, "rb").read()
    name = hashlib.sha256(data + src.encode()).hexdigest()[:16]
    dst = f"{shown}/{name}{os.path.splitext(src)[1]}"
    if not os.path.exists(dst):
        shutil.copyfile(src, dst)
    return tilde(dst)


def version(v):
    m = re.match(r"v(\d+)(.*)", v)
    return (int(m.group(1)), m.group(2)) if m else (99, v)


def capture_id(c):
    v = c["variant"]
    return f'{c["screen"]}/{c["state"]}@' + ",".join(str(v[k]) for k in v)


def evidence(trials, app, v):
    path = f"{trials}/{app}/.build/evidence-{v}/evidence.json"
    if not os.path.exists(path):
        return None
    return path, {capture_id(c): c for c in json.load(open(path))["captures"]}


def side(kept, cid, shown):
    path, captures = kept
    image = os.path.join(os.path.dirname(path), captures[cid]["image"])
    return {"evidence": tilde(path), "capture": cid, "image": neutral(image, shown)}


def plain_first(cid):
    plain = "light" in cid and ",en," in cid and cid.endswith("large")
    return (0 if plain else 1, cid)


def revisions(trials, shown):
    pairs = []
    for app in sorted(os.listdir(trials)):
        build = f"{trials}/{app}/.build"
        if not os.path.isdir(build):
            continue
        vs = [f[7:-5] for f in os.listdir(build) if re.fullmatch(r"review-v\d+[a-z]*\.json", f)]
        vs = sorted([v for v in vs if evidence(trials, app, v)], key=version)
        if len(vs) < 2:
            continue
        first, last = vs[0], vs[-1]
        found = json.load(open(f"{build}/review-{first}.json")).get("findings", [])
        standing = {f["capture"] for f in json.load(open(f"{build}/review-{last}.json")).get("findings", [])}
        old, new = evidence(trials, app, first), evidence(trials, app, last)
        candidates = []
        for f in found:
            c = f["capture"]
            if f["severity"] not in ("warning", "review") or c in standing:
                continue
            if c not in old[1] or c not in new[1] or old[1][c]["digest"] == new[1][c]["digest"]:
                continue
            candidates.append((0 if f["severity"] == "warning" else 1, plain_first(c), c, f))
        if not candidates:
            continue
        _, _, c, f = min(candidates, key=lambda x: x[:2])
        pairs.append({
            "id": f"{app}-{first}-{last}",
            "source": "trial-revision",
            "why": f"{app}'s {last} corrected what the review of {first} found on this capture ({', '.join(f['guidance'])}: {f['finding'][:160]}), and its review of {last} found nothing on it",
            "better": side(new, c, shown),
            "worse": side(old, c, shown),
        })
    return pairs


def starters(trials, shown):
    pairs = []
    for k, app in enumerate(DISTINCT):
        starter, sv = STARTERS[k % 2] if STARTERS[k % 2][0] != app else STARTERS[(k + 1) % 2]
        build = f"{trials}/{app}/.build"
        last = sorted([d[9:] for d in os.listdir(build) if re.fullmatch(r"evidence-v\d+[a-z]*", d)], key=version)[-1]
        new, old = evidence(trials, app, last), evidence(trials, starter, sv)
        common = sorted([c for c in new[1] if c in old[1] and c.startswith("list/list-loaded@")], key=plain_first)
        if not common:
            sys.exit(f"{app} {last} and {starter}'s starter share no list capture")
        pairs.append({
            "id": f"starter-{starter}-vs-{app}-{last}",
            "source": "starter-vs-trial",
            "why": f"the starter's own list as `tide-xcode new` draws it (kept in {starter}'s evidence-starter) against {app}'s {last}, the last kept version of a distinctive app",
            "better": side(new, common[0], shown),
            "worse": side(old, common[0], shown),
        })
    return pairs


def wiserui(cache, shown):
    root = f"{cache}/wiserui-bench"
    repo = f"{root}/repo"
    if not os.path.isdir(repo):
        subprocess.run(["git", "clone", "-q", "--filter=blob:none", "--no-checkout", WISERUI, repo], check=True)
    subprocess.run(["git", "-C", repo, "checkout", "-q", WISERUI_COMMIT, "--",
                    "WiserUI_Bench.json", "dataset", "LICENSE"], check=True)
    every = json.load(open(f"{repo}/WiserUI_Bench.json"))
    web = [e for e in every if e["web_mobile"] == "web" and "goodui" in e["win_url"] and e["win_url"] != e["lose_url"]]
    random.seed(412)
    picked = random.sample(web, 16)
    json.dump(picked, open(f"{root}/web16.json", "w"))
    if not all(os.path.exists(f"{root}/web/{e['index']}/win.png") for e in picked):
        uv = ["uv", "run", "--no-project", "--with", "requests", "--with", "pillow", "--with", "tqdm",
              "--with", "opencv-python-headless", "--with", "numpy", "python", "-I"]
        subprocess.run(uv + [f"{repo}/dataset/download_images.py", "--data", f"{root}/web16.json", "--out", f"{root}/web"], check=True)
        subprocess.run(uv + [f"{repo}/dataset/image_preprocess.py", "--images", f"{root}/web"], check=True)
    return [{
        "id": f"wiserui-{e['index']}",
        "source": "wiserui-web",
        "why": f"WiserUI-Bench pair {e['index']} ({e['company']}, {e['page_type']}): the A/B test's winner, from {e['source']}",
        "better": {"image": neutral(f"{root}/web/{e['index']}/win.png", shown)},
        "worse": {"image": neutral(f"{root}/web/{e['index']}/lose.png", shown)},
    } for e in picked]


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n")[0])
    ap.add_argument("--trials", default=f"{HOME}/Developments/tide-trials")
    ap.add_argument("--cache", default=f"{HOME}/.cache/tide-xcode/calibration")
    ap.add_argument("--out", default="bench/calibration/known.json")
    a = ap.parse_args()
    shown = f"{a.cache}/shown"
    os.makedirs(shown, exist_ok=True)
    pairs = revisions(a.trials, shown) + starters(a.trials, shown) + wiserui(a.cache, shown)
    out = {
        "kind": "tide-xcode.calibration-set",
        "version": 1,
        "about": "Pairs of one screen whose better capture is known, for `bench calibrate` (bench/README.md), written by scripts/calibration-set.py. Images are neutral copies under ~/.cache/tide-xcode/calibration/shown; WiserUI-Bench (CC BY-NC-SA 4.0) is not redistributed: only its pair ids are here.",
        "pairs": pairs,
    }
    with open(a.out, "w") as f:
        json.dump(out, f, indent=1, ensure_ascii=False)
        f.write("\n")
    counts = {}
    for p in pairs:
        counts[p["source"]] = counts.get(p["source"], 0) + 1
    print(json.dumps({"out": a.out, "pairs": len(pairs), "by_source": counts}))


if __name__ == "__main__":
    main()
