"""Builds the Skill-Up Helper's colour thresholds (data/skillups.json) for the recipes in data/professions.json.

    python tools/build_skillups.py <SkillLevelData1.lua> data/professions.json data/skillups.json

The first file is a public table of the game's own skill-up data (see THIRD_PARTY.md for where it lives, pinned to
a commit). It holds two tables, and only their numbers are used here:
  - the game's SkillLineAbility table for Classic Era 1.15.8 (build 65300), keyed by the craft spell:
    "orange/yellow/green/grey" for every recipe. Yellow, green and grey come straight from the game: a recipe is
    orange from the skill that learns it, yellow from the second number, green from the third and grey (no more
    skill-ups) from the fourth. The game's first number is often 1 (trainers gate the recipe, not the table), so the
    skill that learns the recipe comes from professions.json when it has one.
  - an older table of the same numbers keyed by the item made, read from Wowhead; used only for recipes the first
    table can't match (transmutes and smelting have their spell's name, not the item's).

Recipes are matched by craft spell, then by name, then by the item they make. Recipes neither table knows (mostly
ones WoW: Forever added) get none, and the helper leaves them out of the route.

Output, read by tools/build_addon_data.py into Data.lua as each recipe's su = {yellow, green, grey} (and so, the
orange start, when professions.json has no skill for the recipe):
  {source, levels: {profession: {key: [orange, yellow, green, grey, "game" or "item", ("cooldown")]}}}
  "cooldown" marks a craft you can only make every few days (Mooncloth, transmutes): cd = 1 in Data.lua.
  key is the addon's recipe key: "i<item made>", else "s<craft spell>", else "n<name>".
"""
import json
import re
import sys

SRC, PROF, OUT = sys.argv[1], sys.argv[2], sys.argv[3]
text = open(SRC, encoding="utf-8").read()

# the game's table, keyed by craft spell, with the recipe's name after it
i = text.index("SkillLineAbility = {")
j = text.index("\n}", i)
by_spell, by_name = {}, {}
for m in re.finditer(r"\[(\d+)\]\s*=\s*'(\d+)/(\d+)/(\d+)/(\d+)',\s*--\s*(.*)", text[i:j]):
    sp, lv, name = int(m[1]), tuple(int(x) for x in m.group(2, 3, 4, 5)), m[6].strip()
    by_spell[sp] = lv
    by_name.setdefault(name.lower(), []).append(lv)

# the older table, keyed by the item made (a table of recipes when more than one makes it)
i = text.index("SkillLevels = {")
j = text.index("\n}", i)
by_item = {}
for m in re.finditer(r'\[(\d+)\]\s*=\s*"(\d+)/(\d+)/(\d+)/(\d+)"', text[i:j]):
    by_item.setdefault(int(m[1]), tuple(int(x) for x in m.group(2, 3, 4, 5)))
for m in re.finditer(r'\[(\d+)\]\s*=\s*\{([^}]*)\}', text[i:j]):
    first = re.search(r'"(\d+)/(\d+)/(\d+)/(\d+)"', m[2])
    if first:
        by_item[int(m[1])] = tuple(int(x) for x in first.groups())

# names the game gives the craft spell, when they differ from the item made
SPELL_NAME = [
    (None, re.compile(r"^(.*) Troll's Blood Elixir$"), r"\1 Troll's Blood Potion"),
    ("Mining", re.compile(r"^(.*) Bar$"), r"Smelt \1"),
]


# crafts on a cooldown (days between crafts): the route leaves them out, as you can't level on them
COOLDOWN = {("Tailoring", "Mooncloth")} | {("Alchemy", n) for n in (
    "Gold Bar", "Truesilver Bar", "Arcanite Bar", "Essence of Air", "Essence of Earth", "Essence of Fire",
    "Essence of Undeath", "Essence of Water", "Living Essence")}


def key_of(r):
    if r.get("i"):
        return f"i{r['i']}"
    if r.get("sp"):
        return f"s{r['sp']}"
    return f"n{r['n']}"


def pick(cands, sk):
    """Of several recipes with one name, the one learned at this skill, else the first."""
    for lv in cands:
        if sk and lv[0] == sk:
            return lv
    return cands[0]


P = json.load(open(PROF))
# items more than one profession makes (Gold Bar: smelted or transmuted): the item-keyed table can't tell them apart
made_by = {}
for prof, recipes in P["recipes"].items():
    for r in recipes:
        if r.get("i"):
            made_by.setdefault(r["i"], set()).add(prof)
levels, n, got, kinds = {}, 0, 0, {"game": 0, "item": 0}
for prof, recipes in P["recipes"].items():
    out = {}
    for r in recipes:
        n += 1
        sk, lv, kind = r.get("sk"), None, "game"
        if r.get("sp") in by_spell:
            lv = by_spell[r["sp"]]
        elif r["n"].lower() in by_name:
            lv = pick(by_name[r["n"].lower()], sk)
        else:
            for only, pat, rep in SPELL_NAME:
                if only and only != prof:
                    continue
                alt = pat.sub(rep, r["n"]).lower()
                if alt != r["n"].lower() and alt in by_name:
                    lv = pick(by_name[alt], sk)
                    break
        if lv is None and r.get("i") in by_item and len(made_by.get(r["i"], ())) == 1:
            lv, kind = by_item[r["i"]], "item"
        if lv is None:
            continue
        o, y, g, gr = lv
        if gr < y or g < y or gr < g:
            continue
        out[key_of(r)] = [o, y, g, gr, kind] + (["cooldown"] if (prof, r["n"]) in COOLDOWN else [])
        got += 1
        kinds[kind] += 1
    levels[prof] = out

json.dump({"source": "The game's SkillLineAbility table (Classic Era 1.15.8, build 65300), with Wowhead's numbers for "
           "the few recipes it can't match", "levels": levels}, open(OUT, "w"), indent=0, sort_keys=True)
print(f"{got} of {n} recipes have skill-up colours ({kinds['game']} from the game's table, {kinds['item']} by the item made)")
