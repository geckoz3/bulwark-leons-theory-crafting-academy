"""Builds addon/Bulwark/DungeonSetsData.lua: Tier 0 and Tier 0.5 for every class and the upgrade chain.

    python tools/build_dungeon_sets.py <forever>/assets/database/db.json addon/Bulwark/DungeonSetsData.lua

Facts (pieces by name, bonuses, quest steps) come from tools/dungeon_sets.json; item ids, stats, item levels and drop
sources from the WoWSims Forever database; drop chances from tools/drops.json. Every piece named in the JSON must be
found in the database, or the build stops. Never edit DungeonSetsData.lua by hand.
"""
import ast
import datetime
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
db = json.load(open(sys.argv[1]))
out = sys.argv[2]
F = json.load(open(os.path.join(HERE, "dungeon_sets.json")))
DROPS = json.load(open(os.path.join(HERE, "drops.json")))

# build_items.py's dungeon wings, read without running that script
WING = {}
for node in ast.parse(open(os.path.join(HERE, "build_items.py")).read()).body:
    if isinstance(node, ast.Assign) and getattr(node.targets[0], "id", None) == "WING":
        WING = ast.literal_eval(node.value)
WINGNAME = {"Stratholme": "Stratholme {}", "Dire Maul": "Dire Maul {}", "Blackrock Spire": "{} Blackrock Spire"}

Z = {z["id"]: z["name"] for z in db["zones"]}
NPC = {n["id"]: n["name"] for n in db["npcs"]}
SLOT = {1: "head", 3: "shoulder", 5: "chest", 6: "wrist", 7: "hands", 8: "waist", 9: "legs", 10: "feet"}
# same keys as build_items.py, plus spell penetration (pn) and weapon damage (wd)
MAP = {0: "sr", 1: "ag", 2: "st", 3: "in", 4: "hl", 5: "sp", 9: "hd", 12: "pn", 13: "sv", 14: "ap", 27: "ar", 28: "ba",
       29: "hp", 31: "mp", 24: "bv", 22: "df", 32: "rA", 33: "rF", 34: "rR", 35: "rN", 36: "rS", 37: "wd", 39: "h5"}
RATE = {17: ("hi", 10), 18: ("cr", 14), 21: ("ex", 10), 23: ("bl", 5), 25: ("dg", 12), 26: ("pa", 15), 19: ("hs", 10)}
ORDER = ["head", "shoulder", "chest", "wrist", "hands", "waist", "legs", "feet"]


def stats_of(raw):
    s = {}
    for k, v in raw.items():
        k = int(k)
        if not v:
            continue
        if k in MAP:
            s[MAP[k]] = round(v)
        elif k in RATE:
            s[RATE[k][0]] = round(v / RATE[k][1], 2)
        else:
            raise SystemExit(f"unknown stat {k}: add it to MAP")
    return s


def wing(zone, who):
    for k, names in WING.get(zone, {}).items():
        if any(who.startswith(n) or n.startswith(who) for n in names if who):
            return WINGNAME[zone].format(k)
    return zone


def sources(x):
    out = []
    for sc in x.get("sources", []):
        k, v = next(iter(sc.items()))
        if k != "drop":
            continue
        zone = Z.get(v.get("zoneId"), "Unknown zone")
        who = NPC.get(v.get("npcId")) or v.get("otherName") or "Trash"
        s = f"Trash, {zone}" if who == "Trash" else f"{who}, {wing(zone, who)}"
        dr = DROPS.get(str(v.get("npcId")))
        if dr:
            m = dict(zip(dr[1::2], dr[2::2]))
            if str(x["id"]) in m:
                s += f" ({m[str(x['id'])]:g}%)"
        if s not in out:
            out.append(s)
    return out


def rec(x):
    so = x.get("scalingOptions", {}).get("0", {})
    r = {"id": x["id"], "n": x["name"], "q": x.get("quality", 0), "s": SLOT[x["type"]], "l": so.get("ilvl", 0),
         "st": stats_of(so.get("stats", {}))}
    if x.get("reqLvl"):
        r["r"] = x["reqLvl"]
    fx = [e.get("buffName", "").split(" (")[0] for e in x.get("itemEffects", []) if e.get("buffName")]
    if fx:
        r["fx"] = "; ".join(dict.fromkeys(fx))
    src = sources(x)
    if src:
        r["src"] = src
    return r


by_set = {}
for x in db["items"]:
    if x.get("setName"):
        by_set.setdefault(x["setName"], []).append(x)

classes, order = {}, []
for c in F["classes"]:
    t0 = by_set.get(c["t0"]) or sys.exit(f"Tier 0 set not in the database: {c['t0']}")
    t05 = by_set.get(c["t05"]) or sys.exit(f"Tier 0.5 set not in the database: {c['t05']}")
    t0p = {}
    for x in t0:
        r = rec(x)
        if r["s"] in t0p:
            sys.exit(f"two {r['s']} pieces in {c['t0']}")
        t0p[r["s"]] = r
    if sorted(t0p) != sorted(ORDER):
        sys.exit(f"{c['t0']} is missing slots: {set(ORDER) - set(t0p)}")
    byname = {x["name"].lower(): x for x in t05}
    used = set()
    versions = []
    for v in c["versions"]:
        pieces = {}
        for n in v["pieces"]:
            x = byname.get(n.lower()) or sys.exit(f"{n} is not in {c['t05']} in the database")
            r = rec(x)
            r["part"] = F["slotPart"][r["s"]]
            if r["s"] in pieces:
                sys.exit(f"{v['name']} has two {r['s']} pieces")
            pieces[r["s"]] = r
            used.add(x["id"])
        if sorted(pieces) != sorted(ORDER):
            sys.exit(f"{c['name']} {v['name']} is missing slots")
        versions.append({"name": v["name"], "specs": v["specs"], "role": v.get("role"), "pieces": [pieces[s] for s in ORDER]})
    left = [x["name"] for x in t05 if x["id"] not in used]
    if left:
        sys.exit(f"{c['t05']} pieces in no version: {left}")
    classes[c["class"]] = {"name": c["name"], "t0": c["t0"], "t05": c["t05"], "setID": t05[0].get("setId"),
                           "t0pieces": [t0p[s] for s in ORDER], "versions": versions,
                           "bonuses": [{"n": n, "t": t} for n, t in c["bonuses"]]}
    order.append(c["class"])

# the chain, with Part 4's class steps spelled out per class
COMP, SUMM = F["components"], F["summons"]
parts = []
for p in F["parts"]:
    steps = []
    for s in p["steps"]:
        st = {"q": s["q"]}
        if "pick" in s:
            which, kind = s["pick"].split(".")
            st["by"] = {}
            for cls in order:
                comp, boss = F["part4"][which][cls]
                if kind == "component":
                    item, place = COMP[comp]
                    st["by"][cls] = {"where": place, "do": f"Bring back the {item}, and pick up the Brazier of Beckoning."}
                else:
                    who, place = SUMM[boss]
                    st["by"][cls] = {"where": place, "do": f"Summon {who} with the Brazier of Beckoning and kill them for the amulet piece."}
        else:
            st["where"], st["do"] = s.get("where", ""), s.get("do", "")
        if s.get("ids"):
            st["ids"] = s["ids"]  # the quest ids (Alliance, Horde, or each class's): the checklist ticks itself from them
        steps.append(st)
    parts.append({"n": p["n"], "name": p["name"], "cost": p.get("cost"), "needs": p.get("needs"), "level": p.get("level"),
                  "shop": [{"n": n, "c": c} for n, c in p.get("shop", [])],
                  "unlocks": p.get("unlocks"), "slots": [s for s in ORDER if F["slotPart"][s] == p["n"]], "steps": steps})

KEYWORDS = {"and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in", "local", "nil", "not",
            "or", "repeat", "return", "then", "true", "until", "while"}


def lua(v):
    import re
    if v is None:
        return "nil"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(round(v, 2)) if isinstance(v, float) else str(v)
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ") + '"'
    if isinstance(v, (list, tuple)):
        return "{" + ",".join(lua(x) for x in v) + "}"
    if isinstance(v, dict):
        items = []
        for k, x in v.items():
            if x is None:
                continue
            key = f"{k}=" if re.fullmatch(r"[A-Za-z_]\w*", str(k)) and k not in KEYWORDS else f"[{lua(k)}]="
            items.append(key + lua(x))
        return "{" + ",".join(items) + "}"
    raise TypeError(v)


# the other level 50-60 dungeon sets: their item ids (by set name in the database; one per id, no random suffixes);
# the addon reads names, stats and sources from Data.lua and set bonuses from the game's own tooltip
extra = []
for e in F.get("extraSets", []):
    xs = by_set.get(e["name"]) or sys.exit(f"dungeon set not in the database: {e['name']}")
    ids = sorted({x["id"] for x in xs})
    extra.append({"name": e["name"], "group": e["group"], "note": e["note"], "ids": ids})

lines = ["-- Generated by tools/build_dungeon_sets.py. Don't edit by hand.",
         "-- Pieces, bonuses and the upgrade chain: Method.gg's dungeon set guide (in our words); item data: WoWSims Forever database (MIT).",
         "Bulwark_DungeonSets = {}", "local S = Bulwark_DungeonSets",
         f'S.version = "{datetime.date.today().isoformat()}"',
         "S.order = " + lua(order),
         "S.notes = " + lua(F["notes"]),
         "S.parts = " + lua(parts),
         "S.extra = " + lua(extra),
         "S.classes = {}"]
for cls in order:
    lines.append(f"S.classes.{cls} = " + lua(classes[cls]))
open(out, "w").write("\n".join(lines) + "\n")
n05 = sum(len(v["pieces"]) for c in classes.values() for v in c["versions"])
print(len(order), "classes,", n05, "Tier 0.5 pieces,", 8 * len(order), "Tier 0 pieces,", len(parts), "parts,", len(extra), "other sets")
