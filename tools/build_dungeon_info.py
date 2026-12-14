"""Fills the bosses section of tools/dungeon_info.json: each dungeon boss's level and rank (elite, rare) from QuestieDB.

QuestieDB's classic NPC file (GPL-3.0, credited in THIRD_PARTY.md) is downloaded by hand and passed in; nothing is
fetched here. Its data is a Lua table literal, read in a Lua with no libraries. Bosses are matched by name to the
NPCs that spawn in the dungeon's area id ("area" in dungeon_info.json); WoW: Forever's own dungeons aren't in it.

    python tools/build_dungeon_info.py path/to/classicNpcDB.lua
    python tools/build_addon_data.py data/items.json addon/Bulwark/Data.lua
"""
import json
import os
import re
import sys

from lupa import lua51

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)
RANK = {1: "elite", 2: "rare elite", 3: "boss", 4: "rare"}


def lua_table(path, key):
    s = open(path, encoding="utf-8").read()
    m = re.search(re.escape(key) + r"\s*=\s*\[(=*)\[(.*?)\]\1\]", s, re.S)
    if not m:
        sys.exit(f"{key} not found in {path}")
    L = lua51.LuaRuntime(register_eval=False, register_builtins=False)
    run = L.eval("function(s) local f = assert(loadstring(s)); setfenv(f, {}); return f() end")
    return run(m.group(2))


def main():
    npcs = lua_table(sys.argv[1], "QuestieDB.npcData")
    path = os.path.join(HERE, "dungeon_info.json")
    info = json.load(open(path))
    byname = {}
    for _, v in npcs.items():
        name = v[1]
        if not name:
            continue
        zones = set()
        if v[9]:
            zones.add(int(v[9]))
        if v[7]:
            zones.update(int(z) for z in v[7].keys())
        byname.setdefault(name, []).append((zones, int(v[4] or 0), int(v[5] or 0), int(v[6] or 0)))
    bosses = {}
    for r in json.load(open(os.path.join(ROOT, "data", "items.json"))):
        for s in r.get("src") or []:
            if s[0] != "drop" or not s[3]:
                continue
            d = info["dungeons"].get(s[1].strip())
            if not d or not d.get("area"):
                continue
            for part in s[2].split(" / "):
                part = part.strip()
                cands = [c for c in byname.get(part, []) if d["area"] in c[0]] or byname.get(part, [])
                if len(cands) != 1 and not [c for c in byname.get(part, []) if d["area"] in c[0]]:
                    continue
                z, lo, hi, rank = cands[0]
                lvl = lo if lo == hi else [lo, hi]
                e = {"l": lvl}
                if rank in RANK:
                    e["r"] = RANK[rank]
                bosses.setdefault(s[1].strip(), {})[part] = e
    info["bosses"] = {k: dict(sorted(v.items())) for k, v in sorted(bosses.items())}
    with open(path, "w") as f:
        json.dump(info, f, indent=1, ensure_ascii=False)
        f.write("\n")
    print(sum(len(v) for v in bosses.values()), "bosses in", len(bosses), "dungeons")


if __name__ == "__main__":
    main()
