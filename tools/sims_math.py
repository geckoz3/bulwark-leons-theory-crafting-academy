"""The math from WoWSims Forever's raw numbers to each goal's weights.

build_addon_data.py uses it for the addon's WoWSims data page (Tools) and for docs/research/wowsims-math.md, so the page
and the file always show the same numbers. Raw data: docs/research/snapshots/ (WoWSims Forever, MIT).

A goal says where its weights come from in tools/goals.json:
  "sim": {"run": "<file in snapshots/>", "terms": [["TPS", "Spell Damage"], ["TMI", "Stamina"]]}
      a Stat Weights run we did: each term is a column divided by one stat's value in that column, negatives as 0,
      and the terms are added.
  "sim": {"run": "<file in snapshots/>", "build": "Arcane"}
      a run over several builds (Mage, Warlock): that build's column against the run's one reference stat (Spell
      Damage = 1); rating stats are per rating point and become per 1% (hit 10, crit 14, haste 10).
  "wowsims": {"spec": "paladin/retribution", "preset": "Unsealed Wrath"}
      a preset WoWSims ships: per rating point, times the rating per 1% (hit 10, crit 14, expertise 10, ...).
Anything else is Leon's Academy's own weights.
"""
import json
import os

from research_check import KEY, PER

HERE = os.path.dirname(os.path.abspath(__file__))
SNAPS = os.path.join(HERE, "..", "docs", "research", "snapshots")
COLUMNS = ["DPS", "TPS", "DTPS", "TMI", "Death"]  # a run's ep columns, in order, when the run doesn't name them
# a Stat Weights run's stat names -> our item keys (None: a stat the addon doesn't weigh)
RUNKEY = {"Strength": "sr", "Agility": "ag", "Stamina": "st", "Intellect": "in", "Spirit": "sv", "Spell Damage": "sp",
          "Holy Spell Damage": "hd", "Attack Power": "ap", "Hit": "hi", "Hit (below the cap)": "hi", "Hit (past the cap)": "hi2", "Crit": "cr", "Expertise": "ex",
          "Defense": "df", "Block": "bl", "Block Value": "bv", "Dodge": "dg", "Parry": "pa", "Armor": "ar",
          "Bonus Armor": "ba", "HP5": "h5", "MP5": "mp", "Healing Power": "hl", "Arcane Damage": "ad",
          "Fire Damage": "fd", "Frost Damage": "frd", "Nature Damage": "nd", "Shadow Damage": "shd",
          "Spell Penetration": "spn", "Haste": "hs", "Mana": None}
# stats a run gives per rating point (the Mage and Warlock runs): our key and the rating per 1%
RATING = {"Hit Rating": ("hi", 10), "Crit Rating": ("cr", 14), "Haste Rating": ("hs", 10)}
NAMES = {"st": "Stamina", "hp": "Health", "ar": "Armor", "ba": "Bonus armor", "df": "Defense", "dg": "Dodge",
         "pa": "Parry", "bl": "Block", "bv": "Block value", "sr": "Strength", "ag": "Agility", "ap": "Attack power",
         "hi": "Hit", "hi2": "Hit past the cap", "cr": "Crit", "ex": "Expertise", "sp": "Spell damage", "hd": "Holy damage", "hl": "Healing",
         "in": "Intellect", "sv": "Spirit", "mp": "Mana per 5", "h5": "Health per 5", "hs": "Haste",
         "ad": "Arcane damage", "fd": "Fire damage", "frd": "Frost damage", "nd": "Nature damage",
         "shd": "Shadow damage", "spn": "Spell penetration"}
PCT = {"hi", "cr", "ex", "dg", "pa", "bl"}
# the WoWSims data page groups each goal's stats under these headers, in this order (category())
CATEGORIES = ["Attributes", "Attack", "Spell power", "Hit, crit and haste", "Defense", "Health and mana", "Other"]
CATKEY = {}
for _cat, _keys in (("Attributes", "sr ag st in sv"), ("Attack", "ap rap dps odps rdps ex fsk"),
                    ("Spell power", "sp hd hl ad fd frd nd shd spn"), ("Hit, crit and haste", "hi hi2 cr hs rhi"),
                    ("Defense", "ar ba df dg pa bl bv"), ("Health and mana", "hp mp h5")):
    for _k in _keys.split():
        CATKEY[_k] = _cat
# stats a run gives that the addon doesn't weigh (no key), by their name in the run
CATNAME = {"Armor (No Mods)": "Defense", "ArmorNoMods": "Defense", "Armor Penetration": "Attack",
           "ArmorPenetration": "Attack", "Main Hand DPS": "Attack", "Main Hand Weapon Skill": "Attack",
           "PhysicalDamage": "Attack", "Health": "Health and mana", "Mana": "Health and mana",
           "SchoolHitPercentHoly": "Hit, crit and haste"}


def category(k, stat):
    """The header a stat row goes under on the WoWSims data page."""
    return CATKEY.get(k) or CATNAME.get(stat) or "Other"
# why a weight the goal ships isn't the sim's number
WHY = {"df": "Defense follows the goal's cap rule (held at the crit-immune cap, then its past-cap value), not the sim",
       "hp": "Health from items: Stamina's weight / 15 (15 health per Stamina)",
       "in": "Intellect isn't in the sim: a small weight for mana",
       "mp": "Mana per 5 isn't in the sim"}


def r3(v):
    return round(v, 3)


def num(v):
    if v is None:
        return "-"
    return f"{v:.1f}" if abs(v) >= 10 else f"{v:.2f}" if abs(v) >= 0.1 or v == 0 else f"{v:.3f}"


def load_run(name):
    run = json.load(open(os.path.join(SNAPS, name)))
    # a run over several builds has one column per build
    run.setdefault("columns", run.get("builds") or COLUMNS)
    return run


def shipped(G):
    """The weights a goal ships, per 1% / per point, as the addon reads them (W.defaults in Core.lua)."""
    w = dict(G.get("w", {}))
    if G.get("hit"):
        w["hi"] = w.get("hi", 0) + G["hit"]
    if G.get("hitPast") or G.get("hitDW"):
        w["hi2"] = G.get("hitPast") or G.get("hitDW")
    df = (G.get("defToCap") or 1) if G.get("keepDef") else G.get("defAfter", 0)
    if df:
        w["df"] = df
    return w


def verdict(k, derived, ships):
    if derived is None:
        return "own", WHY.get(k, "Not in the sim: Leon's Academy's own number")
    if ships is None:
        return "unused", "The goal doesn't weigh it" if k in NAMES else "Not a stat the addon weighs"
    if abs(derived - ships) <= max(0.006, 0.01 * abs(derived)):
        return "same", ""
    return "differs", WHY.get(k, "Differs from the sim")


def sim_terms(sim, run):
    """[(column, reference stat)]: the goal's own terms, or its build's column against the run's reference stat."""
    if sim.get("terms"):
        return sim["terms"]
    refs = run.get("references") or {}
    ref = next(iter(refs.values()), "Spell Damage = 1").split("=")[0].strip()
    return [[sim["build"], ref]]


def from_run(G, sim):
    run = load_run(sim["run"])
    cols = run["columns"]
    terms = []
    for col, ref in sim_terms(sim, run):
        i = cols.index(col)
        terms.append((col, ref, i, run["ep"][ref][i]))
    recipe = " + ".join(f"{col} / {ref}'s {col} ({num(base)})" for col, ref, i, base in terms)
    recipe += ", negatives as 0" if len(terms) == 1 else ", each term's negatives as 0"
    if any(s in RATING for s in run["ep"]):
        recipe += "; hit, crit and haste ratings x10, x14 and x10 to per 1%"
    ships = shipped(G)
    rows, seen = [], set()
    for stat, vals in run["ep"].items():
        k, per = RATING.get(stat, (RUNKEY.get(stat), 1))
        parts, total = [], 0.0
        for col, ref, i, base in terms:
            x = vals[i] / base * per
            total += max(0.0, x)
            parts.append(f"{col} {num(vals[i])} / {num(base)}" + (f" x {per}" if per != 1 else ""))
        k_ships = ships.get(k) if k else None
        v, why = verdict(k or stat, r3(total), k_ships)
        rows.append({"k": k or "", "stat": stat, "raw": " + ".join(parts), "derived": r3(total), "ships": k_ships,
                     "verdict": v, "why": why})
        if k:
            seen.add(k)
    for k, s in sorted(ships.items()):
        if k not in seen:
            v, why = verdict(k, None, s)
            rows.append({"k": k, "stat": NAMES.get(k, k), "raw": "", "derived": None, "ships": s, "verdict": v, "why": why})
    src = f"WoWSims Forever Stat Weights run, {run['date']} ({run['wowsims']}): {run['run']}"
    return "run", recipe, src, rows


def from_preset(G, ws, snap):
    w = snap["specs"].get(ws["spec"], {}).get("presets", {}).get(ws["preset"])
    if not w:
        return "own", "", f"WoWSims preset {ws['spec']} '{ws['preset']}' isn't in the snapshot", own_rows(G)
    ships = shipped(G)
    rows, seen = [], set()
    for stat, v in w.items():
        k = KEY.get(stat)
        per = PER.get(stat, 1)
        d = r3(v * per)
        # our "ap" counts for melee and ranged alike, so it is worth WoWSims' attack power plus its ranged attack power
        rap = w.get("StatRangedAttackPower")
        if k == "ap" and rap is not None:
            d = r3(v + rap)
        s = ships.get(k) if k else None
        vd, why = verdict(k or stat, d, s)
        name = stat.replace("PseudoStat", "").replace("Stat", "")
        raw = f"{num(v)} per rating x {per}" if per != 1 else f"{num(v)} per point"
        if k == "ap" and rap is not None:
            raw += f" + ranged attack power {num(rap)}"
        rows.append({"k": k or "", "stat": name, "raw": raw,
                     "derived": d, "ships": s, "verdict": vd, "why": why})
        if k:
            seen.add(k)
    for k, s in sorted(ships.items()):
        if k not in seen:
            vd, why = verdict(k, None, s)
            rows.append({"k": k, "stat": NAMES.get(k, k), "raw": "", "derived": None, "ships": s, "verdict": vd, "why": why})
    recipe = "WoWSims' weight per rating point x rating per 1% (hit 10, crit 14, haste 10, expertise 10, dodge 12, parry 15, block 5)"
    src = f"WoWSims Forever ui/specs/{ws['spec']}/presets.ts, '{ws['preset']}' (commit {snap.get('commit', '')[:9]})"
    return "preset", recipe, src, rows


def own_rows(G):
    return [{"k": k, "stat": NAMES.get(k, k), "raw": "", "derived": None, "ships": s, "verdict": "own",
             "why": WHY["df"] if k == "df" else ""} for k, s in sorted(shipped(G).items(), key=lambda e: -e[1])]


def goal_math(key, G, snap):
    if G.get("sim"):
        kind, recipe, src, rows = from_run(G, G["sim"])
    elif G.get("wowsims"):
        kind, recipe, src, rows = from_preset(G, G["wowsims"], snap)
    else:
        kind, recipe, src, rows = "own", "", "Leon's Academy's own weights: WoWSims has nothing for this goal yet", own_rows(G)
    return {"goal": key, "name": G["name"], "kind": kind, "recipe": recipe, "source": src, "rows": rows}


def all_math(goals, order, snap):
    return [goal_math(k, goals[k], snap) for k in order if k in goals]


def markdown(maths, runs, snap):
    """docs/research/wowsims-math.md: the same tables as the addon's page."""
    out = ["# WoWSims raw data and the math behind each goal",
           "",
           "Generated by `tools/build_addon_data.py` (via `tools/sims_math.py`); don't edit by hand. The addon shows the",
           "same numbers on its **WoWSims data** page (Tools). Raw data: `snapshots/` in this folder.",
           "",
           "Data from [WoWSims Forever](https://github.com/wowsims/forever), MIT License, Copyright (c) 2022 wowsims team",
           f"(full notice: `snapshots/WOWSIMS-LICENSE.txt`). Snapshot checked {snap.get('checked', '?')} at commit "
           f"`{snap.get('commit', '?')[:9]}`.",
           "",
           "To challenge a number: sim it yourself at wowsims.com/forever (Stat Weights), compare it with the raw tables",
           "below, and open an issue with your settings. `python tools/research_check.py` shows what changed upstream.",
           "",
           "Units: hit, crit, expertise, dodge, parry and block per 1%; everything else per point. **Same** = the goal ships",
           "the sim's number; **differs** and **own** say why.",
           ""]
    for m in maths:
        out += [f"## Goal: {m['name']} (`{m['goal']}`)", "", f"Source: {m['source']}.", ""]
        if m["recipe"]:
            out += [f"Math: {m['recipe']}.", ""]
        out += ["| Stat | Raw | Worked out | Goal ships | |", "|---|---|---:|---:|---|"]
        for r in m["rows"]:
            tag = {"same": "same", "differs": "**differs**", "own": "own", "unused": "not used"}[r["verdict"]]
            out.append(f"| {r['stat']} | {r['raw']} | {num(r['derived'])} | {num(r['ships'])} | {tag}"
                       + (f": {r['why']}" if r["why"] else "") + " |")
        out.append("")
    for name, run in runs:
        out += [f"## Raw run: `{name}`", "", f"{run['run']}. {run['date']}, WoWSims {run['wowsims']}.", "",
                "References: " + "; ".join(f"{k}: {v}" for k, v in run["references"].items()) + ". " + run["units"],
                "", "Not measured: " + ", ".join(run.get("notMeasured", [])) + ". " + run.get("stdev_note", ""), "",
                "| Stat | " + " | ".join(run["columns"]) + " |", "|---|" + "---:|" * len(run["columns"])]
        for stat, vals in run["ep"].items():
            out.append(f"| {stat} | " + " | ".join(num(v) for v in vals) + " |")
        out.append("")
    out += ["## WoWSims' shipped weights, every spec", "",
            "Per rating point (or per point), as `ui/specs/<spec>/presets.ts` ships them.", ""]
    for spec, e in sorted(snap.get("specs", {}).items()):
        ps = {n: w for n, w in e.get("presets", {}).items() if w}
        if not ps:
            empty = [n for n, w in e.get("presets", {}).items() if not w]
            note = f"presets {', '.join(empty)} are built in a way the snapshot doesn't read yet" if empty else "no shipped weights: you run Stat Weights yourself"
            out += [f"### {spec}", "", f"_{note}._", ""]
            continue
        names = list(ps)
        stats = []
        for w in ps.values():
            for s in w:
                if s not in stats:
                    stats.append(s)
        out += [f"### {spec}", "", "| Stat | " + " | ".join(names) + " |", "|---|" + "---:|" * len(names)]
        for s in stats:
            out.append(f"| {s.replace('PseudoStat', '').replace('Stat', '')} | "
                       + " | ".join(num(ps[n].get(s)) if s in ps[n] else "-" for n in names) + " |")
        out.append("")
    out += ["## Rating per 1%", "", "| Constant | Value |", "|---|---:|"]
    out += [f"| {k} | {v:g} |" for k, v in sorted(snap.get("ratings", {}).items())]
    return "\n".join(out) + "\n"
