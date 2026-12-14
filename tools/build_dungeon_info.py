"""Fills the bosses and quests sections of tools/dungeon_info.json.

Bosses: each dungeon boss's level and rank (elite, rare) from QuestieDB's classic NPC data, matched by name to the NPCs
that spawn in the dungeon's area id ("area" in dungeon_info.json). WoW: Forever's own dungeons aren't in it.
Quests (2.9.100): every quest QuestieDB files under a dungeon's area (level, required level, side, who starts and
ends it, its objective and its chain), and WoW: Forever's dungeon quests from the WoWSims Forever database (the
quests that reward gear, by quest id); each quest's gear rewards from WoWSims' item sources.

QuestieDB (GPL-3.0) and WoWSims (MIT) are credited in THIRD_PARTY.md. Their files are downloaded by hand and passed in;
nothing is fetched here. QuestieDB's data is a Lua table literal, read in a Lua with no libraries.

    python tools/build_dungeon_info.py classicNpcDB.lua classicQuestDB.lua wowsims-db.json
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


# classic area ids (AreaTable) of the places quests start and end, for "starts at"
AREAS = {1: "Dun Morogh", 3: "Badlands", 4: "Blasted Lands", 8: "Swamp of Sorrows", 10: "Duskwood", 11: "Wetlands",
         12: "Elwynn Forest", 14: "Durotar", 15: "Dustwallow Marsh", 16: "Azshara", 17: "The Barrens", 28: "Western Plaguelands",
         33: "Stranglethorn Vale", 36: "Alterac Mountains", 38: "Loch Modan", 40: "Westfall", 41: "Deadwind Pass",
         44: "Redridge Mountains", 45: "Arathi Highlands", 46: "Burning Steppes", 47: "The Hinterlands", 51: "Searing Gorge",
         85: "Tirisfal Glades", 130: "Silverpine Forest", 139: "Eastern Plaguelands", 141: "Teldrassil", 148: "Darkshore",
         215: "Mulgore", 267: "Hillsbrad Foothills", 331: "Ashenvale", 357: "Feralas", 361: "Felwood", 400: "Thousand Needles",
         405: "Desolace", 406: "Stonetalon Mountains", 440: "Tanaris", 490: "Un'Goro Crater", 493: "Moonglade",
         618: "Winterspring", 1377: "Silithus", 1497: "Undercity", 1519: "Stormwind City", 1537: "Ironforge",
         1637: "Orgrimmar", 1638: "Thunder Bluff", 1657: "Darnassus"}
ALLIANCE, HORDE = 1 | 4 | 8 | 64, 2 | 16 | 32 | 128
SKIP = re.compile(r"UNUSED|\[|<|\bOLD\b|DEPRECATED|TEST", re.I)


def quests(info, qdb, npcs, sims):
    """{dungeon: [quest, ...]}: id, n, lvl, req, side (A, H or both), s (starts: who, where), e (ends: who, where),
    o (objective), c (chain: [[id, name], ...] when there's more than one step), r (gear rewards: item ids)."""
    names = {}
    for k, v in npcs.items():
        names[int(k)] = (v[1], int(v[9] or 0))
    byarea = {}
    for name, d in info["dungeons"].items():
        for a in [d.get("area")] + d.get("areas", []):
            if a:
                byarea.setdefault(a, []).append(name)
    items = {int(r["i"]) for r in json.load(open(os.path.join(ROOT, "data", "items.json"))) if str(r["i"]).isdigit()}
    rewards, fq = {}, {}
    zname = {z["id"]: z["name"] for z in sims.get("zones", [])}
    for it in sims["items"]:
        for src in it.get("sources", []):
            q = src.get("quest")
            if not q:
                continue
            if it["id"] in items:
                rewards.setdefault(q["id"], set()).add(it["id"])
            z = zname.get(q.get("zoneId"), "")
            if z in info["dungeons"] and info["dungeons"][z].get("new"):
                fq.setdefault(z, {})[q["id"]] = q
    allq = {int(k): v for k, v in qdb.items()}

    def who(t):
        if not t or not t[1]:
            return None
        for nid in t[1].values():
            n = names.get(int(nid))
            if n:
                return [n[0], AREAS.get(n[1], "inside" if n[1] in byarea else "")]
        return None

    def prev(v):
        for f in (13, 12):
            if v[f]:
                for x in v[f].values():
                    return int(x)
        return None

    def chain(qid):
        steps, seen, cur = [], set(), qid
        while cur and cur in allq and cur not in seen and len(steps) < 12:
            seen.add(cur)
            steps.insert(0, cur)
            cur = prev(allq[cur])
        cur = allq[qid][22] if qid in allq else None
        while cur and int(cur) in allq and int(cur) not in seen and len(steps) < 12:
            cur = int(cur)
            seen.add(cur)
            steps.append(cur)
            cur = allq[cur][22]
        return [[q, allq[q][1]] for q in steps] if len(steps) > 1 else None

    out = {}
    for qid, v in sorted(allq.items()):
        z = int(v[17] or 0)
        if z not in byarea or not v[1] or SKIP.search(v[1]):
            continue
        races = int(v[6] or 0)
        side = "both" if races == 0 or (races & ALLIANCE and races & HORDE) else ("A" if races & ALLIANCE else "H")
        q = {"id": qid, "n": v[1], "lvl": int(v[5] or 0), "req": int(v[4] or 0), "side": side}
        st, en = who(v[2]), who(v[3])
        if st:
            q["s"] = st
        if en:
            q["e"] = en
        if v[8]:
            o = " ".join(x for x in v[8].values() if x)
            if o:
                q["o"] = o[:240]
        c = chain(qid)
        if c:
            q["c"] = c
        if rewards.get(qid):
            q["r"] = sorted(rewards[qid])
        # an instance with wings (Dire Maul, Stratholme, Blackrock Spire): its quests go on the whole instance's entry
        whole = [n for n in byarea[z] if info["dungeons"][n].get("whole")]
        for name in whole or byarea[z]:
            out.setdefault(name, []).append(q)
    for name, qs in fq.items():
        for qid, x in sorted(qs.items()):
            side = {1: "A", 2: "H"}.get(x.get("faction"), "both")
            q = {"id": qid, "n": x["name"], "side": side}
            if rewards.get(qid):
                q["r"] = sorted(rewards[qid])
            out.setdefault(name, []).append(q)
    return out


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
    if len(sys.argv) > 3:
        qdb = lua_table(sys.argv[2], "QuestieDB.questData")
        sims = json.load(open(sys.argv[3]))
        q = quests(info, qdb, npcs, sims)
        # a repeatable turn-in filed more than once (The Sparklematic 5200!) is one quest: the first id for each side
        for k, v in q.items():
            seen, keep = set(), []
            for x in sorted(v, key=lambda x: x["id"]):
                if (x["n"], x["side"]) not in seen:
                    seen.add((x["n"], x["side"]))
                    keep.append(x)
            q[k] = keep
        info["quests"] = {k: sorted(v, key=lambda x: (x.get("lvl", 0), x["n"], x["id"])) for k, v in sorted(q.items())}
        print(sum(len(v) for v in q.values()), "quests in", len(q), "dungeons")
    with open(path, "w") as f:
        json.dump(info, f, indent=1, ensure_ascii=False)
        f.write("\n")
    print(sum(len(v) for v in bosses.values()), "bosses in", len(bosses), "dungeons")


if __name__ == "__main__":
    main()
