"""Reads the stat sheet's spells (tools/spells.json) from WoWSims Forever's game data into data/spells.json.

    python tools/build_spells.py <forever>/sim/core/spelldata/spells_auto_gen.go data/spells.json

spells_auto_gen.go is WoWSims Forever's copy of the game's own spell files (MIT). For every rank of every listed
spell it keeps what the sheet needs to work a spell out: base amount and its per-level gain, roll width (variance),
spell power coefficient, ticks, cast time, duration, cooldown and mana. A spell whose amount sits on a spell it
fires (Arcane Missiles' missiles, Holy Shock's heal and damage, Consecration's ground) takes that spell's numbers;
a bolt a channel fires at once and on each tick (Penance) carries n, the number of bolts.
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
FAMILY = {"PALADIN": 10, "PRIEST": 6, "DRUID": 7, "SHAMAN": 11, "MAGE": 3, "WARLOCK": 5}
# effect type (or aura) -> what it does
DIRECT = {"E_SCHOOL_DAMAGE": "dmg", "E_HEALTH_LEECH": "dmg", "E_HEAL": "heal", "E_HEAL_MAX_HEALTH": "whole"}
PERIODIC = {"A_PERIODIC_DAMAGE": "dot", "A_PERIODIC_LEECH": "dot", "A_PERIODIC_HEAL": "hot"}
ABSORB = {"A_SCHOOL_ABSORB": "absorb"}
NUM = r"(-?[\d.e+-]+)"


def field(s, name, default=0.0):
    m = re.search(r"\b" + name + r": " + NUM, s)
    return float(m.group(1)) if m else default


def parse(path):
    src = open(path).read()
    rows = {}
    for chunk in re.split(r"\n\t\{ID: ", src)[1:]:
        head, _, rest = chunk.partition("\n")
        m = re.match(r"(\d+), Name: \"([^\"]*)\"(?:, Rank: \"([^\"]*)\")?", head)
        if not m:
            continue
        sid = int(m.group(1))
        fam = re.search(r"Family: (\d+)", head)
        attr1 = re.search(r"Attr: \[17\]uint32\{[^}]*?\b1: (0x[0-9a-f]+)", head)
        refs = re.search(r"RefIDs: \[\]int32\{([^}]*)\}", head)
        effects = []
        for line in re.findall(r"\t\t\t\{ID: \d+, SpellID: \d+,[^\n]*", rest.split("\n\t{ID:")[0]):
            t = re.search(r"Type: dbcenums\.(\w+)", line)
            a = re.search(r"Aura: dbcenums\.(\w+)", line)
            effects.append({"type": t.group(1) if t else "", "aura": a.group(1) if a else "",
                            "b": field(line, "BasePoints"), "ppl": field(line, "PPL"), "v": field(line, "Variance"),
                            "bl": int(field(line, "BaseLevel")), "ml": int(field(line, "MaxLevel")),
                            "c": field(line, "SPCoef"), "ap": field(line, "APCoef"), "p": int(field(line, "PeriodMs")),
                            "trig": int(field(line, "TriggerID")), "chain": int(field(line, "ChainTargets"))})
        power = re.search(r"Powers: \[\]Power\{\{([^}]*)\}", chunk)
        cost = costPct = 0
        if power and "Type:" not in power.group(1):
            cost = int(field(power.group(1), "Cost"))
            costPct = int(field(power.group(1), "CostPct"))
        rows[sid] = {"id": sid, "n": m.group(2), "rank": m.group(3) or "", "family": int(fam.group(1)) if fam else 0,
                     "school": int(field(head, "School")), "lvl": int(field(head, "SpellLevel")),
                     "cast": int(field(head, "CastTimeMs")), "dur": int(field(head, "DurationMs")),
                     "cd": int(max(field(head, "CooldownMs"), field(head, "CategoryCooldownMs"))),
                     "gcd": int(field(head, "GCDMs")), "channel": bool(attr1 and int(attr1.group(1), 16) & 0x44),
                     "refs": [int(x) for x in re.findall(r"\d+", refs.group(1))] if refs else [],
                     "cost": cost, "costPct": costPct, "effects": effects}
    return rows


def amounts(row, rows, period=0, dur=0, depth=0):
    """The amount effects of a row, following the spells it fires. period/dur: the parent's ticks, when it fires them."""
    out = []
    for e in row["effects"]:
        base = {"b": round(e["b"], 3), "ppl": round(e["ppl"], 4), "v": round(e["v"], 4), "bl": e["bl"], "ml": e["ml"],
                "c": round(e["c"], 4)}
        if e["chain"] > 1:
            base["chain"] = e["chain"]
        if e["type"] in DIRECT:
            k = DIRECT[e["type"]]
            if period and dur and k in ("dmg", "heal"):
                out.append(dict(base, k="dot" if k == "dmg" else "hot", p=period, t=max(1, dur // period)))
            else:
                out.append(dict(base, k=k))
        elif e["aura"] in PERIODIC and e["p"] > 0:
            d = row["dur"] or dur
            out.append(dict(base, k=PERIODIC[e["aura"]], p=e["p"], t=max(1, d // e["p"]) if d else 1))
        elif e["aura"] in ABSORB:
            out.append(dict(base, k="absorb"))
        elif depth < 2 and e["trig"] and e["trig"] in rows:
            tick = e["p"] if e["aura"] == "A_PERIODIC_TRIGGER_SPELL" else 0
            out += amounts(rows[e["trig"]], rows, tick, row["dur"] if tick else 0, depth + 1)
    if not out and depth < 2:
        # the amount sits on the spells it names (Holy Shock's two, Consecration's ground)
        tick = next((e["p"] for e in row["effects"] if e["aura"] == "A_PERIODIC_DUMMY" and e["p"]), 0)
        # Penance's bolts: the channel that fires them again is counted on the bolt, not as ticks of its own
        bolts = {r for r in row["refs"] for cr in rows.get(r, {}).get("refs", [])
                 if any(e["aura"] == "A_PERIODIC_TRIGGER_SPELL" and e["trig"] == r for e in rows.get(cr, {}).get("effects", []))}
        for r in row["refs"]:
            child = rows.get(r)
            if child and any(e["aura"] == "A_PERIODIC_TRIGGER_SPELL" and e["trig"] in bolts for e in child["effects"]):
                continue
            # the same spell at the same rank (Penance also names its rank 1 channel)
            if child and child["n"] == row["n"] and (not row["rank"] or not child["rank"] or child["rank"] == row["rank"]):
                got = amounts(child, rows, tick, row["dur"] if tick else 0, depth + 1)
                # a bolt fired at once and again on each tick of a channel that names it (Penance's three bolts)
                for cr in child["refs"]:
                    ch = rows.get(cr)
                    trig = ch and next((e for e in ch["effects"] if e["aura"] == "A_PERIODIC_TRIGGER_SPELL" and e["trig"] == child["id"] and e["p"]), None)
                    if trig and ch["dur"]:
                        for a in got:
                            if a["k"] in ("dmg", "heal"):
                                a["n"] = 1 + ch["dur"] // trig["p"]
                                a["chdur"] = ch["dur"]
                out += got
    # leave out amounts that are zero all the way (markers)
    return [a for a in out if a["b"] or a["ppl"] or a["c"] or a["k"] == "whole"]


def main(src, out):
    want = json.load(open(os.path.join(HERE, "spells.json")))["classes"]
    rows = parse(src)
    spells = {}
    # a name that has ranks: its unranked rows are other versions (an NPC's, a rune's), not the ones you learn
    ranked = {(r["n"], r["family"]) for r in rows.values() if r["rank"]}
    for cls, kinds in want.items():
        names = {n for ns in kinds.values() for n in ns}
        for r in rows.values():
            if not r["rank"] and (r["n"], r["family"]) in ranked:
                continue
            # a rank you can learn and cast: your class's, with mana or a cast of its own
            if r["n"] not in names or r["family"] != FAMILY[cls] or not (r["gcd"] or r["cost"] or r["costPct"]):
                continue
            fx = amounts(r, rows)
            if not fx and r["n"] != "Swiftmend":
                continue
            chdur = max([a.pop("chdur", 0) for a in fx] + [0])
            spells[str(r["id"])] = {"n": r["n"], "r": r["rank"].replace("Rank ", ""), "cls": cls, "s": r["school"], "lvl": r["lvl"],
                                    "cast": max(0, r["cast"]), "dur": r["dur"] or chdur, "cd": r["cd"], "ch": r["channel"],
                                    "mana": r["cost"], "pct": r["costPct"], "fx": fx}
    commit = ""
    head = os.path.join(os.path.dirname(src), *[".."] * 4, ".git", "HEAD")
    data = {"source": "WoWSims Forever sim/core/spelldata/spells_auto_gen.go (MIT), the game's spell files",
            "classes": sorted(want), "spells": dict(sorted(spells.items(), key=lambda kv: int(kv[0])))}
    json.dump(data, open(out, "w"), indent=0, sort_keys=False)
    print(f"{len(spells)} spell ranks for {len(want)} classes")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
