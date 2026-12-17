"""Build tools/recipe_tools.json: the tool each profession recipe needs (rods, hammer, spanner, ...).

The game keeps a recipe's tools in its SpellTotems table (one row per craft spell, up to two tool items). This script
reads a Lua copy of the Classic 1.13.3 game tables (SpellTotems, SkillLineAbility, SpellEffect, SpellName), finds the
craft spell behind each recipe in data/professions.json (by the item it makes, then by name), and writes the tools.
Only facts are taken: which item ids a recipe needs. See THIRD_PARTY.md.

    python tools/build_recipe_tools.py <folder with the game table .lua files> data/professions.json \
        <wow-classic-items data.json> tools/recipe_tools.json

The output is committed; tools/build_addon_data.py reads it, so the game tables are only needed to refresh it.
"""
import collections
import json
import re
import sys

# soulbound when made: the addon can't plan to buy these, only to craft them
SOULBOUND = {6218, 6339, 11130, 11145, 16207, 9149}


def main(raw, prof_path, items_path, out_path):
    def rd(name):
        return open(f"{raw}/{name}.lua", encoding="utf-8").read()

    totems = {}
    for _id, sp, _c1, _c2, t1, t2 in re.findall(
            r"\{ (\d+), (\d+), \{ (\d+), (\d+) \}, \{ (\d+), (\d+) \} \}", rd("SpellTotems")):
        t = [int(x) for x in (t1, t2) if int(x)]
        if t:
            totems[int(sp)] = t
    names = {int(m.group(1)): m.group(2) for m in re.finditer(r'\{ (\d+), "((?:[^"\\]|\\.)*)" \}', rd("SpellName"))}
    by_line = collections.defaultdict(set)
    for line in rd("SkillLineAbility").splitlines():
        m = re.match(r"\s*\{ (-?\d+), (\d+), (\d+), (\d+),", line)
        if m:
            by_line[int(m.group(3))].add(int(m.group(4)))
    creates = collections.defaultdict(set)
    for line in rd("SpellEffect").splitlines():
        if not line.strip().startswith("{"):
            continue
        nums = re.findall(r"-?\d+(?:\.\d+)?(?:e[-+]?\d+)?", line)
        effect, item, spell = int(nums[3]), int(nums[13]), int(nums[-1])
        if effect == 24 and item:  # 24 = create item
            creates[spell].add(item)

    pj = json.load(open(prof_path, encoding="utf-8"))
    items = {x["itemId"]: x for x in json.load(open(items_path, encoding="utf-8"))}
    lines = {p["n"]: p["line"] for p in pj["professions"]}
    out = {}
    used = set()
    for prof, recipes in pj["recipes"].items():
        spells = by_line.get(lines.get(prof), set())
        by_item, by_name = collections.defaultdict(set), collections.defaultdict(set)
        for s in spells:
            for it in creates.get(s, ()):
                by_item[it].add(s)
            if s in names:
                by_name[names[s]].add(s)
        for r in recipes:
            cand = by_item.get(r.get("i"), set()) if r.get("i") else set()
            if not cand:
                cand = by_name.get(r["n"], set())
            if not cand and r.get("sp") in spells:
                cand = {r["sp"]}
            tools = sorted({t for s in cand for t in totems.get(s, [])})
            if tools:
                out.setdefault(prof, {})[r["n"]] = tools
                used.update(tools)
    q = {"Poor": 0, "Common": 1, "Uncommon": 2, "Rare": 3, "Epic": 4}
    tools = {}
    for t in sorted(used):
        it = items.get(t, {})
        e = {"n": it.get("name", f"item {t}"), "q": q.get(it.get("quality"), 1)}
        if it.get("sellPrice"):
            e["sv"] = it["sellPrice"]
        if t in SOULBOUND:
            e["b"] = 1
        tools[str(t)] = e
    json.dump({"source": "the game's SpellTotems table (Classic 1.13.3 export)", "tools": tools, "recipes": out},
              open(out_path, "w", encoding="utf-8"), indent=1, sort_keys=True)
    print(f"{sum(len(v) for v in out.values())} recipes need a tool; tools: "
          + ", ".join(f"{t} {tools[t]['n']}" for t in tools))


if __name__ == "__main__":
    main(*sys.argv[1:5])
