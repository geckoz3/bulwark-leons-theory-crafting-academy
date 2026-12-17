"""Build tools/recipe_needs.json: what a profession recipe needs beyond the skill, so the Skill-Up Helper can leave
out recipes you can't learn or craft yet.

Four kinds of need, all read from the game's own client tables as the OneForAll - Forever addon carries them
(GPL-3.0; see THIRD_PARTY.md). Only numbers and station names are taken, no code:

- rep:  the recipe item needs a standing with a faction (ItemSparse MinFactionID / MinReputation):
        [faction id, standing], the standing as the game's reputation functions number it (5 Friendly, 6 Honored,
        7 Revered, 8 Exalted); the client table counts from 0 (4 Friendly), so it's one up
- spec: the recipe item, or the trainer recipe, needs a specialization spell (ItemSparse RequiredAbility):
        Weaponsmith, Armorsmith, the three master smiths, the three leatherworking schools, Gnomish and Goblin
- st:   the craft needs a campsite station, put down only at skill 300 (SpellCastingRequirements):
        "Iron Oven", "Sewing Machine", ...
- fav:  the recipe is sold for Merchant's Favor at the camps

    python tools/build_recipe_needs.py <OneForAll Data folder> data/professions.json tools/recipe_needs.json

The output is committed; tools/build_addon_data.py reads it, so the source tables are only needed to refresh it.
"""
import glob
import json
import os
import re
import sys

# the pinned copy the numbers come from (a public mirror of OneForAll - Forever 6.10.0)
SOURCE = {
    "repo": "https://github.com/szkane/oneforall_forever_zhcn",
    "commit": "d665c40b3f601d1837d4dd3e4912fac922342c51",
    "files": ["OneForAll/Data/ProfessionFees.lua", "OneForAll/Data/ProfessionTools.lua", "OneForAll/Data/Professions/*.lua"],
}

# the names the addon shows when the game can't (a faction you haven't met yet); the game's own name wins in game
FACTIONS = {
    59: "Thorium Brotherhood", 270: "Zandalar Tribe", 529: "Argent Dawn", 576: "Timbermaw Hold",
    609: "Cenarion Circle", 749: "Hydraxian Waterlords",
}
SPECS = {
    9787: ["Blacksmithing", "Weaponsmith"], 9788: ["Blacksmithing", "Armorsmith"],
    17039: ["Blacksmithing", "Master Swordsmith"], 17040: ["Blacksmithing", "Master Hammersmith"],
    17041: ["Blacksmithing", "Master Axesmith"],
    10656: ["Leatherworking", "Dragonscale Leatherworking"], 10658: ["Leatherworking", "Elemental Leatherworking"],
    10660: ["Leatherworking", "Tribal Leatherworking"],
    20219: ["Engineering", "Gnomish Engineering"], 20222: ["Engineering", "Goblin Engineering"],
}
# trainer recipes only a specialization's trainer teaches (the trainer data marks them, without saying which):
# Truesilver armor is the Armorsmith's, the four Truesilver-era swords and maces the Weaponsmith's, and the
# Engineering ones go by their name. Cooking's and Tailoring's marked recipes come from one special trainer, not a
# specialization, so they're not here.
TRAINER_SPEC = {9954: 9788, 9974: 9788, 10003: 9787, 10007: 9787, 10011: 9787, 10015: 9787}
GNOMISH_TOO = {"Inlaid Mithril Cylinder"}


def table(text, name, end):
    i = text.index(name)
    return text[i:text.index(end, i)]


def main(src, prof_path, out_path):
    fees = open(os.path.join(src, "ProfessionFees.lua"), encoding="utf-8").read()
    rep = {int(i): [int(f), int(s) + 1] for i, f, s in
           re.findall(r"\[(\d+)\]=\{(\d+),(\d+)\}", table(fees, "FLT.RECIPE_REP", "\n"))}
    spec = {int(i): int(s) for i, s in re.findall(r"\[(\d+)\]=(\d+)", table(fees, "FLT.RECIPE_SPEC", "\n"))}
    marked = {int(s) for s in re.findall(r"\[(\d+)\]=\{\d+,\d+,1\}", table(fees, "FLT.PROFESSION_FEES", "FLT.VENDOR_PRICES"))}
    tools = open(os.path.join(src, "ProfessionTools.lua"), encoding="utf-8").read()
    station = {int(s): n for s, n in re.findall(r'\[(\d+)\] = "([^"]+)"', table(tools, "FLT.RECIPE_STATION", "\n}"))}

    # the craft spells: what each makes, its recipe item and whether the camps sell it, per profession
    spells = {}
    for f in sorted(glob.glob(os.path.join(src, "Professions", "*.lua"))):
        prof = re.sub(r"(?<=[a-z])(?=[A-Z])", " ", os.path.basename(f)[:-4])  # FirstAid.lua -> First Aid
        for line in open(f, encoding="utf-8"):
            m = re.match(r"\s*\{s=(\d+), (?:i=(\d+), )?", line)
            if not m:
                continue
            n = re.search(r'n="((?:[^"\\]|\\.)*)"', line)
            ri = re.search(r"\bri=(\d+)", line)
            spells[int(m.group(1))] = {"i": int(m.group(2)) if m.group(2) else None, "n": n and n.group(1),
                                       "ri": int(ri.group(1)) if ri else None, "fav": "fav=true" in line, "p": prof}
    for s, v in spells.items():
        n = re.sub(r"^(Plans|Recipe|Schematic): ", "", v["n"] or "")
        if s in marked and s not in TRAINER_SPEC and ("Gnomish" in n or "Goblin" in n or "The Big One" in n or n in GNOMISH_TOO):
            TRAINER_SPEC[s] = 20222 if ("Goblin" in n or "The Big One" in n) else 20219

    pj = json.load(open(prof_path, encoding="utf-8"))
    out = {}
    counts = {"rep": 0, "spec": 0, "st": 0, "fav": 0}
    for prof, recipes in pj["recipes"].items():
        for r in recipes:
            # the craft spell behind the recipe, in the same profession's list: its own, else the one that makes the
            # same item, else by recipe item
            mine = {s: v for s, v in spells.items() if v["p"] == prof}
            cand = [r["sp"]] if r.get("sp") in mine else []
            if not cand and r.get("i"):
                cand = [s for s, v in mine.items() if v["i"] == r["i"]]
            if not cand and r.get("ri"):
                cand = [s for s, v in mine.items() if v["ri"] == r["ri"]]
            ris = {r.get("ri")} | {spells[s]["ri"] for s in cand}
            ris.discard(None)
            need = {}
            for ri in sorted(ris):
                if ri in rep:
                    need["rep"] = rep[ri]
                if ri in spec:
                    need["spec"] = spec[ri]
            for s in cand:
                if s in TRAINER_SPEC and "spec" not in need:
                    need["spec"] = TRAINER_SPEC[s]
                if s in station:
                    need["st"] = station[s]
                if spells[s]["fav"]:
                    need["fav"] = 1
            if need:
                out.setdefault(prof, {})[r["n"]] = need
                for k in need:
                    counts[k] += 1
    used_f = sorted({v["rep"][0] for p in out.values() for v in p.values() if "rep" in v})
    used_s = sorted({v["spec"] for p in out.values() for v in p.values() if "spec" in v})
    json.dump({"source": SOURCE,
               "factions": {str(f): FACTIONS[f] for f in used_f if f in FACTIONS},
               "specs": {str(s): SPECS[s] for s in used_s if s in SPECS},
               "recipes": out},
              open(out_path, "w", encoding="utf-8"), indent=1, sort_keys=True)
    print(", ".join(f"{n} {k}" for k, n in counts.items()), "recipes;",
          "factions", used_f, "specs", used_s,
          "stations", sorted({v["st"] for p in out.values() for v in p.values() if "st" in v}))


if __name__ == "__main__":
    main(*sys.argv[1:4])
