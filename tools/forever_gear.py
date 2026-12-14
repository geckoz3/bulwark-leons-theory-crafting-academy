"""Forever gear goals: one weight set per class and talent tree, copied from a Forever gear weights file.

    python tools/forever_gear.py PATH/TO/GearWeights.lua

Reads the level 60 ("raid") weights of every tree from that file and writes them into tools/goals.json as goals
named "Forever gear", one per spec (Feral druids get a Cat and a Bear set), added after the spec's other goals.
Run tools/build_addon_data.py afterwards. Running it again replaces the Forever gear goals in place.

Units: the file's ratings are per 1% like ours, except expertise, which it counts per 0.25% point (x4 here).
Its keys map to ours as below. Weapon DPS: "dpsmelee" is the main hand, "dpsoh" the off hand and plain "dps" the
ranged slot (bows, guns, thrown, wands: classes with no ranged weapon have none). Weapon speed ("spdmh") and the
below-60 leveling curves have no place in our goals and are left out.
"""
import json
import os
import re
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
GOALS = os.path.join(HERE, "goals.json")

KEYS = {"agi": "ag", "ap": "ap", "rap": "rap", "fap": "fap", "armor": "ar", "block": "bl", "bv": "bv", "crit": "cr",
        "dodge": "dg", "parry": "pa", "exp": "ex", "haste": "hs", "heal": "hl", "int": "in", "mp5": "mp", "sp": "sp",
        "spi": "sv", "sta": "st", "str": "sr", "holy": "hd", "shadow": "shd", "fire": "fd", "frost": "frd",
        "nature": "nd", "arcane": "ad", "spen": "spn", "hp": "hp", "hp5": "h5", "dpsmelee": "dps", "dpsoh": "odps", "dps": "rdps"}
FACTOR = {"exp": 4}
# handled outside "w": hit (the goal's "hit", to the cap) and defense ("defAfter", per point all the way)
SKIP = {"hit", "def", "spdmh"}

CLASSES = ["WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"]
CLASSLABEL = {c: c.title() for c in CLASSES}
# talent trees as the addon names them (Talents.lua NS.CLASS_TREES) and their roles
ROLE = {"Protection": "tank", "Holy": "heal", "Discipline": "heal", "Restoration": "heal"}
# relics (librams, idols, totems) carry no stats, so the file gives them no worth. Each set borrows the simmed relic
# worth of the spec's own goal, scaled by one stat both weigh: Forever gear's weight for it over that goal's.
RELICS = {"paladin_holy": ("holy", "hl"), "paladin_protection": ("threat", "sp"), "paladin_retribution": ("ret", "ap"),
          "shaman_elemental": ("ele", "sp"), "shaman_enhancement": ("enh", "ap"), "shaman_restoration": ("rsham", "hl"),
          "druid_balance": ("boomkin", "sp"), "druid_feralcombatcat": ("cat", "ap"), "druid_feralcombatbear": ("bear", "st"),
          "druid_restoration": ("rdruid", "hl")}
REFNAME = {"hl": "Healing", "sp": "spell damage", "ap": "attack power", "st": "Stamina"}
CASTER = {"Shadow", "Elemental", "Balance", "Arcane", "Fire", "Frost", "Affliction", "Demonology", "Destruction"}


def parse(path):
    """{CLASS: [(tree name, {key: value})]} from the file's GEAR_WEIGHTS raid lines."""
    out, cls = {}, None
    for line in open(path, encoding="utf-8", errors="replace"):
        m = re.match(r"^  ([A-Z]+) = \{", line)
        if m and m.group(1) in CLASSES:
            cls = m.group(1)
        m = re.search(r'name = "([^"]+)", raid = \{([^}]*)\}', line)
        if m and cls:
            w = {k: float(v) for k, v in re.findall(r"(\w+)=(-?[\d.]+)", m.group(2))}
            out.setdefault(cls, []).append((m.group(1), w))
    return out


def tree_of(name):
    """("Feral (Cat)") -> ("Feral Combat", "Cat"); ("Holy") -> ("Holy", None)."""
    m = re.match(r"^Feral \((\w+)\)$", name)
    return ("Feral Combat", m.group(1)) if m else (name, None)


def goal_for(cls, name, raw):
    tree, form = tree_of(name)
    spec = cls.lower() + "_" + re.sub(r"[^a-z]", "", tree.lower())
    w = {}
    for k, v in raw.items():
        if k in SKIP or k not in KEYS or v == 0:
            continue
        w[KEYS[k]] = round(v * FACTOR.get(k, 1), 4)
    # the file weighs all armor alike; items here carry bonus armor apart from base armor
    if "ar" in w:
        w["ba"] = w["ar"]
    role = "tank" if form == "Bear" else ROLE.get(tree, "dps")
    who = f"{tree} {CLASSLABEL[cls]}" if not form else f"Feral {CLASSLABEL[cls]} ({form})"
    G = {
        "name": "Forever gear" + (f" ({form})" if form else ""),
        "short": "Forever gear" + (f" ({form})" if form else ""),
        # the Weights row on Character is one line for every goal: a form's set gets a shorter label there
        **({"tab": f"Forever ({form})"} if form else {}),
        "role": role,
        "keepDef": False,
        "hit": round(raw.get("hit", 0), 4),
        "defAfter": round(raw.get("def", 0), 4),
        "spec": spec,
        "foreverGear": name,
        "w": w,
        "desc": f"Forever gear's community weights for {who} at level 60, hand-built rather than simmed. "
                "Hit counts to the cap and expertise to 6.5%, like every goal here.",
        "source": "Forever gear: the community's hand-built level 60 weights, checked against class guides (not simmed). "
                  "Expertise turned from per point into per 1% (x4).",
    }
    if tree in CASTER:
        G["hitKind"] = "spell"
    key = "fg" + spec.replace("_", "") + (form.lower() if form else "")
    return key, G


def main():
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    data = parse(sys.argv[1])
    if not data:
        sys.exit("no weights found in " + sys.argv[1])
    text = open(GOALS, encoding="utf-8").read()
    J = json.loads(text)
    old = [k for k, v in J["goals"].items() if v.get("foreverGear")]
    order = [k for k in J["order"] if k not in old]
    goals = {k: v for k, v in J["goals"].items() if k not in old}
    new = {}
    for cls in CLASSES:
        for name, raw in data.get(cls, []):
            key, G = goal_for(cls, name, raw)
            form = key[len("fg" + G["spec"].replace("_", "")):]  # "cat" / "bear" for Feral, else ""
            rel = RELICS.get(G["spec"] + form)
            if rel:
                src, ref = rel
                f = G["w"][ref] / goals[src]["w"][ref]
                G["relics"] = {i: round(v * f, 2) for i, v in goals[src]["relics"].items()}
                G["relicsFrom"] = src
                G["source"] += (f" Relics have no stats, so they borrow {goals[src]['name']}'s simmed worth, scaled by "
                                f"the two sets' {REFNAME[ref]} weights.")
            # after the last goal of the same spec (or of the whole class), then after this class's Forever gear
            # sets already placed there, so each spec's list ends with its Forever gear set
            at = len(order)
            for i, k in enumerate(order):
                s = goals.get(k, new.get(k, {})).get("spec")
                if k not in new and (s == G["spec"] or s == cls.lower()):
                    at = i + 1
            # past this class's Forever gear sets placed there already, and past a goal for every spec (440 Defense)
            while at < len(order) and ((order[at] in new and new[order[at]]["spec"].startswith(cls.lower() + "_"))
                                       or goals.get(order[at], {}).get("spec") == "any"):
                at += 1
            order.insert(at, key)
            new[key] = G
    # edit the file as text so the hand-kept formatting of the other goals stays as it is: the Forever gear goals
    # sit at the end of "goals", and "order" is written one key a line as before
    if old:
        text = text[:text.index(',\n    ' + json.dumps(old[0]) + ': {')] + "\n  }\n}\n"
    body = ",\n".join("    " + json.dumps(k) + ": " + json.dumps(G, indent=2, ensure_ascii=False).replace("\n", "\n    ")
                      for k, G in new.items())
    end = text.rindex("\n  }\n}")
    text = text[:end] + ",\n" + body + text[end:]
    o0 = text.index('"order": [')
    o1 = text.index("]", o0) + 1
    text = text[:o0] + '"order": ' + json.dumps(order, indent=2).replace("\n", "\n  ") + text[o1:]
    json.loads(text)
    with open(GOALS, "w", encoding="utf-8") as f:
        f.write(text)
    added = len(new)
    print(f"{added} Forever gear goals written to {os.path.relpath(GOALS)}")


if __name__ == "__main__":
    main()
