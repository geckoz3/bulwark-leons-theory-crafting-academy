"""Recheck the stat research against its sources.

    python tools/research_check.py            # report what changed since the last check
    python tools/research_check.py --write    # ...and save the new snapshot (docs/research/snapshots/wowsims.json)

What it checks:
  1. WoWSims Forever (MIT): fetches github.com/wowsims/forever into a cache folder, then reads
     - the rating constants (sim/core/base_stats_auto_gen.go),
     - every spec's shipped stat weights (ui/specs/*/*/presets.ts and *ep.ts), and which specs ship none,
     - new evidence notes and Paladin sim changes since the last checked commit (mechanics and hotfixes).
  2. tools/goals.json: goals whose weights come from a WoWSims preset ("wowsims" in the goal) against that preset now.
  3. docs/research/sources.json: the guide pages and addons to reread by hand, oldest check first.

It only reads public sources and this repo. It prints; with --write it updates the snapshot and the checked dates
of the WoWSims entries. Guide pages stay a manual reread: update their "checked" date in sources.json when done.
"""
import datetime
import json
import os
import re
import subprocess
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
SNAP = os.path.join(ROOT, "docs", "research", "snapshots", "wowsims.json")
SOURCES = os.path.join(ROOT, "docs", "research", "sources.json")
GOALS = os.path.join(HERE, "goals.json")
REPO = "https://github.com/wowsims/forever"
CACHE = os.environ.get("WOWSIMS_CACHE") or os.path.join(os.path.expanduser("~"), ".cache", "wowsims-forever")

# rating per 1% at level 60, to turn WoWSims' per-rating weights into the percent units Forever items carry
PER = {"StatHitRating": 10, "StatCritRating": 14, "StatHasteRating": 10, "StatExpertiseRating": 10,
       "StatDodgeRating": 12, "StatParryRating": 15, "StatBlockRating": 5, "StatDefenseRating": 1}
# WoWSims stat -> our item key
KEY = {"StatStrength": "sr", "StatAgility": "ag", "StatStamina": "st", "StatIntellect": "in", "StatSpirit": "sv",
       "StatSpellDamage": "sp", "StatHolyDamage": "hd", "StatHealingPower": "hl", "StatAttackPower": "ap",
       "StatHitRating": "hi", "StatCritRating": "cr", "StatExpertiseRating": "ex", "StatDefenseRating": "df",
       "StatDodgeRating": "dg", "StatParryRating": "pa", "StatBlockRating": "bl", "StatBlockValue": "bv",
       "StatArmor": "ar", "StatBonusArmor": "ba", "StatMP5": "mp", "StatHP5": "h5"}


def git(*args, cwd=CACHE):
    return subprocess.run(["git", *args], cwd=cwd, capture_output=True, text=True, check=True).stdout


def fetch():
    if not os.path.isdir(os.path.join(CACHE, ".git")):
        os.makedirs(os.path.dirname(CACHE), exist_ok=True)
        subprocess.run(["git", "clone", "--filter=blob:none", "--no-checkout", REPO, CACHE], check=True)
    git("fetch", "-q", "origin")
    sha = git("rev-parse", "FETCH_HEAD").strip()
    date = git("log", "-1", "--format=%cs", sha).strip()
    return sha, date


def show(sha, path):
    try:
        return git("show", f"{sha}:{path}")
    except subprocess.CalledProcessError:
        return None


def ratings(sha):
    src = show(sha, "sim/core/base_stats_auto_gen.go") or ""
    return {m[0]: float(m[1]) for m in re.findall(r"const (\w+RatingPer\w+) = ([\d.]+)", src)}


def presets(text):
    """Every makePresetEpWeights('Name', Stats.fromMap({...}, {...})) in a file: {name: {stat: value}}."""
    out = {}
    parts = re.split(r"makePresetEpWeights\(\s*", text)
    for part in parts[1:]:
        m = re.match(r"['\"]([^'\"]+)['\"]", part)
        if not m:
            continue
        body = part.split("makePresetEpWeights")[0]
        w = {}
        for stat, expr in re.findall(r"\[(?:Pseudo)?Stat\.((?:Pseudo)?Stat\w+)\]:\s*([^,\n]+)", body):
            num = re.match(r"\s*(-?[\d.]+)", expr)
            if not num:
                continue
            v = float(num.group(1))
            if "HIT_RATING_PER_HIT_PERCENT" in expr:
                v *= 10
            w[stat] = v
        out[m.group(1)] = w
    return out


def specs(sha):
    files = git("ls-tree", "-r", "--name-only", sha, "ui/specs").split()
    res = {}
    for f in files:
        parts = f.split("/")
        if len(parts) < 5 or not f.endswith(".ts"):
            continue
        spec = parts[2] + "/" + parts[3]
        if parts[3] == "shared":
            continue
        txt = show(sha, f) or ""
        entry = res.setdefault(spec, {"presets": {}, "page": False})
        if parts[4] == "spec.ts":
            entry["page"] = True
        entry["presets"].update(presets(txt))
    return res


def per_percent(w):
    """A WoWSims preset in our goals.json units (per 1% for ratings), keyed by our item keys."""
    out = {}
    for stat, v in w.items():
        k = KEY.get(stat)
        if k:
            out[k] = round(v * PER.get(stat, 1), 3)
    return out


def main():
    write = "--write" in sys.argv
    today = datetime.date.today().isoformat()
    old = json.load(open(SNAP)) if os.path.exists(SNAP) else {}
    sha, date = fetch()
    print(f"WoWSims Forever: {sha[:9]} ({date}); last checked {old.get('commit', 'never')[:9]} ({old.get('checked', '-')})")

    new = {"checked": today, "commit": sha, "commitDate": date, "ratings": ratings(sha), "specs": specs(sha)}

    # 1. rating constants
    for k, v in new["ratings"].items():
        ov = old.get("ratings", {}).get(k)
        if ov is not None and ov != v:
            print(f"  CHANGED rating {k}: {ov} -> {v}")
    print("  ratings:", ", ".join(f"{k.replace('RatingPer', ' per ')}={v:g}" for k, v in new["ratings"].items()))

    # 2. weights per spec
    none = [s for s, e in sorted(new["specs"].items()) if e["page"] and not e["presets"]]
    print(f"  specs with a sim page but no shipped weights: {', '.join(none) or 'none'}")
    for spec, e in sorted(new["specs"].items()):
        oe = old.get("specs", {}).get(spec, {}).get("presets", {})
        for name, w in e["presets"].items():
            if name not in oe:
                print(f"  NEW weights: {spec} '{name}'")
            elif oe[name] != w:
                diff = {k: (oe[name].get(k), w.get(k)) for k in set(oe[name]) | set(w) if oe[name].get(k) != w.get(k)}
                print(f"  CHANGED weights: {spec} '{name}': {diff}")
        for name in oe:
            if name not in e["presets"]:
                print(f"  REMOVED weights: {spec} '{name}'")

    # 3. what moved in the sim since the last check
    if old.get("commit") and old["commit"] != sha:
        try:
            changed = git("diff", "--name-only", old["commit"], sha, "--", "docs/evidence", "sim/paladin", "sim/core/base_stats_auto_gen.go").split()
        except subprocess.CalledProcessError:
            changed = []
        if changed:
            print(f"  {len(changed)} evidence/Paladin/rating files changed since the last check, e.g.:")
            for f in changed[:15]:
                print("    ", f)

    # 4. goals that come from WoWSims
    goals = json.load(open(GOALS))["goals"]
    for g, G in goals.items():
        src = G.get("wowsims")
        if not src:
            continue
        w = new["specs"].get(src["spec"], {}).get("presets", {}).get(src["preset"])
        if not w:
            print(f"  goal {g}: WoWSims preset {src['spec']} '{src['preset']}' is gone")
            continue
        want = per_percent(w)
        have = dict(G["w"])
        if G.get("hit"):
            have["hi"] = G["hit"]
        drift = {k: (have.get(k), v) for k, v in want.items() if abs((have.get(k) or 0) - v) > 0.01 * max(1, abs(v))}
        print(f"  goal {g} vs WoWSims '{src['preset']}': " + ("matches" if not drift else f"differs {drift}"))

    # 5. manual rereads
    if os.path.exists(SOURCES):
        src = json.load(open(SOURCES))
        print("  reread by hand (oldest first):")
        for s in sorted(src, key=lambda s: s.get("checked", "")):
            print(f"    {s.get('checked', 'never')}  {s['name']}: {s['url']}  ({s['what']})")
        if write:
            for s in src:
                if "wowsims" in s["url"]:
                    s["checked"] = today
            json.dump(src, open(SOURCES, "w"), indent=2)
            open(SOURCES, "a").write("\n")

    if write:
        os.makedirs(os.path.dirname(SNAP), exist_ok=True)
        json.dump(new, open(SNAP, "w"), indent=1, sort_keys=True)
        open(SNAP, "a").write("\n")
        print(f"snapshot saved: {os.path.relpath(SNAP, ROOT)}")


if __name__ == "__main__":
    main()
