r"""Recheck the stat research against its sources.

    python tools/research_check.py            # report what changed since the last check
    python tools/research_check.py --write    # ...and save the new snapshot (docs/research/snapshots/wowsims.json)
    python tools/research_check.py --compare [--addons "<WoW>\_forever_\Interface\AddOns"]
                                              # our default weights side by side with other tools'

What it checks:
  1. WoWSims Forever (MIT): fetches github.com/wowsims/forever into a cache folder, then reads
     - the rating constants (sim/core/base_stats_auto_gen.go),
     - every spec's shipped stat weights (ui/specs/*/*/presets.ts and *ep.ts), and which specs ship none,
     - new evidence notes and Paladin sim changes since the last checked commit (mechanics and hotfixes).
  2. tools/goals.json: goals whose weights come from a WoWSims preset ("wowsims" in the goal) against that preset now.
  3. docs/research/sources.json: the guide pages and addons to reread by hand, oldest check first.

--compare lines up each goal against the same spec in other tools, all scaled to the goal's reference stat: WoWSims
Forever (from the snapshot), OneForAll / Geared Forever (read from your installed OneForAll with --addons), and anything
in docs/research/local/crossref.json (values you copy from a tool's page; that folder is git-ignored, because those
numbers aren't ours to publish). Nothing from --compare is written to the repo.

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
       "StatArmor": "ar", "StatBonusArmor": "ba", "StatMP5": "mp", "StatHP5": "h5",
       "StatHasteRating": "hs", "StatSpellPiercing": "spn", "StatArcaneDamage": "ad", "StatFireDamage": "fd",
       "StatFrostDamage": "frd", "StatNatureDamage": "nd", "StatShadowDamage": "shd", "StatRangedAttackPower": "rap",
       "StatFeralAttackPower": "fap", "PseudoStatMainHandDps": "dps", "PseudoStatOffHandDps": "odps",
       "PseudoStatRangedDps": "rdps", "PseudoStatRangedHitPercent": "rhi", "PseudoStatFeralCombatSkill": "fsk"}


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


def stat_map(body):
    """The {stat: value} of a Stats.fromMap({...}, {...}) body (a HIT_RATING_PER_HIT_PERCENT factor applied)."""
    w = {}
    for stat, expr in re.findall(r"\[(?:Pseudo)?Stat\.((?:Pseudo)?Stat\w+)\]:\s*([^,\n]+)", body):
        num = re.match(r"\s*(-?[\d.]+)", expr)
        if not num:
            continue
        v = float(num.group(1))
        if "HIT_RATING_PER_HIT_PERCENT" in expr:
            v *= 10
        w[stat] = v
    return w


def ep_defs(text, defs):
    """Weights a file names as constants, for presets that pass a name instead of a map: const X = Stats.fromMap(...),
    const X = Y, and const X = A.scale(a).add(B.scale(b)). Adds them to defs and returns it."""
    for name, body in re.findall(r"const (\w+)\s*=\s*Stats\.fromMap\((.*?)\n\);", text, re.S):
        defs[name] = stat_map(body)
    for name, expr in re.findall(r"const (\w+)\s*=\s*([\w.()\s]+?);", text):
        terms = re.findall(r"(\w+)\.scale\(([\d.]+)\)", expr)
        if terms and all(t in defs for t, _ in terms):
            w = {}
            for t, f in terms:
                for k, v in defs[t].items():
                    w[k] = w.get(k, 0) + v * float(f)
            defs[name] = w
        elif re.fullmatch(r"\w+", expr.strip()) and expr.strip() in defs:
            defs[name] = defs[expr.strip()]
    return defs


def presets(text, defs=None):
    """Every makePresetEpWeights('Name', Stats.fromMap({...}, {...})) in a file, or ('Name', SomeConstant) where defs
    (from ep_defs) knows the constant: {name: {stat: value}}."""
    defs = ep_defs(text, dict(defs or {}))
    out = {}
    parts = re.split(r"makePresetEpWeights\(\s*", text)
    for part in parts[1:]:
        m = re.match(r"['\"]([^'\"]+)['\"]\s*,\s*(\w+)\s*\)", part)
        if m and m.group(2) in defs:
            out[m.group(1)] = {k: round(v, 6) for k, v in defs[m.group(2)].items()}
            continue
        m = re.match(r"['\"]([^'\"]+)['\"]", part)
        if not m:
            continue
        out[m.group(1)] = stat_map(part.split("makePresetEpWeights")[0])
    return out


def specs(sha):
    files = [f for f in git("ls-tree", "-r", "--name-only", sha, "ui/specs").split() if f.endswith(".ts")]
    texts = {f: show(sha, f) or "" for f in files}
    defs = {}
    # constants in shared files (ui/specs/druid/feral_ep.ts) and in ep.ts files first, so presets can name them
    for f in sorted(files, key=lambda f: (not f.endswith("ep.ts"), f)):
        ep_defs(texts[f], defs)
    res = {}
    for f in files:
        parts = f.split("/")
        if len(parts) < 5:
            continue
        spec = parts[2] + "/" + parts[3]
        if parts[3] == "shared":
            continue
        entry = res.setdefault(spec, {"presets": {}, "page": False})
        if parts[4] == "spec.ts":
            entry["page"] = True
        entry["presets"].update(presets(texts[f], defs))
    return res


def per_percent(w):
    """A WoWSims preset in our goals.json units (per 1% for ratings), keyed by our item keys."""
    out = {}
    for stat, v in w.items():
        k = KEY.get(stat)
        if k:
            out[k] = round(out.get(k, 0) + v * PER.get(stat, 1), 3)
    # our "ap" is attack power that counts for melee and ranged alike (items carry both), so it is worth both weights;
    # "rap" is only the ranged attack power an item adds on top
    if "ap" in out and "rap" in out:
        out["ap"] = round(out["ap"] + out["rap"], 3)
    return out


# ---------------------------------------------------------------- --compare
LOCAL = os.path.join(ROOT, "docs", "research", "local", "crossref.json")
# OneForAll's keys -> ours, and the factor to per 1% (its expertise is per 0.25% point)
OFA = {"agi": ("ag", 1), "ap": ("ap", 1), "armor": ("ar", 1), "block": ("bl", 1), "bv": ("bv", 1), "crit": ("cr", 1),
       "def": ("df", 1), "dodge": ("dg", 1), "exp": ("ex", 4), "hit": ("hi", 1), "holy": ("hd", 1), "int": ("in", 1),
       "parry": ("pa", 1), "sp": ("sp", 1), "sta": ("st", 1), "str": ("sr", 1), "heal": ("hl", 1), "mp5": ("mp", 1),
       "spi": ("sv", 1)}
# which spec each goal is compared with, and the stat everything is scaled to
COMPARE = {"ehp": ("PALADIN", "Protection", "paladin/protection", "st"),
           "threat": ("PALADIN", "Protection", "paladin/protection", "sp"),
           "holy": ("PALADIN", "Holy", "paladin/holy", "hl"),
           "ret": ("PALADIN", "Retribution", "paladin/retribution", "ap")}


def oneforall(addons):
    path = os.path.join(addons, "OneForAll", "Data", "GearWeights.lua")
    if not os.path.exists(path):
        return {}
    out, cls = {}, None
    for line in open(path, encoding="utf-8", errors="replace"):
        m = re.match(r"^  ([A-Z]+) = \{", line)
        if m:
            cls = m.group(1)
        m = re.search(r'name = "([^"]+)", raid = \{([^}]*)\}', line)
        if m and cls:
            w = {}
            for k, v in re.findall(r"(\w+)=(-?[\d.]+)", m.group(2)):
                if k in OFA:
                    key, f = OFA[k]
                    w[key] = float(v) * f
            out[(cls, m.group(1))] = w
    return out


def goal_weights(G):
    w = dict(G["w"])
    if G.get("hit"):
        w["hi"] = w.get("hi", 0) + G["hit"]
    if G.get("keepDef"):
        w["df"] = 1
    return w


def scaled(w, ref):
    r = w.get(ref) or 0
    return {k: v / r for k, v in w.items()} if r else None


def compare(snapshot, addons):
    goals = json.load(open(GOALS))["goals"]
    ofa = oneforall(addons) if addons else {}
    local = json.load(open(LOCAL)) if os.path.exists(LOCAL) else {}
    stats = ["st", "ar", "df", "dg", "pa", "bl", "bv", "sr", "ag", "ap", "rap", "hi", "cr", "hs", "ex", "dps", "odps", "rdps",
             "sp", "hd", "ad", "fd", "frd", "nd", "shd", "spn", "hl", "in", "sv", "mp"]
    for g, (cls, spec, wspec, ref) in COMPARE.items():
        if g not in goals:
            continue
        cols = [("Leon's Academy", scaled(goal_weights(goals[g]), ref))]
        for name, w in (snapshot.get("specs", {}).get(wspec, {}).get("presets") or {}).items():
            cols.append(("WoWSims " + name, scaled(per_percent(w), ref)))
        if (cls, spec) in ofa:
            cols.append(("OneForAll/GF", scaled(ofa[(cls, spec)], ref)))
        for tool, specs in local.items():
            w = specs.get(f"{cls}/{spec}")
            if w:
                cols.append((tool, scaled(w, ref)))
        cols = [(n, w) for n, w in cols if w]
        print(f"\n{goals[g]['name']} vs {cls.title()} {spec} (per 1% for ratings; {ref} = 1)")
        print("  " + "stat".ljust(6) + "".join(n[:16].rjust(17) for n, _ in cols))
        for k in stats:
            if any(w.get(k) for _, w in cols):
                print("  " + k.ljust(6) + "".join((f"{w[k]:.3g}" if w.get(k) else "-").rjust(17) for _, w in cols))
    if not ofa and addons:
        print("\n(OneForAll not found under --addons)")
    if not local:
        print(f"\n(no {os.path.relpath(LOCAL, ROOT)}: add other tools' values there to compare them too)")


def main():
    write = "--write" in sys.argv
    if "--compare" in sys.argv:
        addons = sys.argv[sys.argv.index("--addons") + 1] if "--addons" in sys.argv else None
        compare(json.load(open(SNAP)) if os.path.exists(SNAP) else {}, addons)
        return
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
        if G.get("defAfter"):
            have["df"] = G["defAfter"]  # Defense comes as defAfter (past the cap when the goal holds it)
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
