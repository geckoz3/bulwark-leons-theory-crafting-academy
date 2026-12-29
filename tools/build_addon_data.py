"""Turns Bulwark's items.json into the addon's Data.lua (Lua 5.1 table)."""
import json, sys, os, re
HERE = os.path.dirname(os.path.abspath(__file__))

R = json.load(open(sys.argv[1]))
out = sys.argv[2]
ARMOR = {"head", "shoulder", "chest", "wrist", "hands", "waist", "legs", "feet"}
W0 = {"st": 1, "hi": 10, "ex": 6, "sp": .35, "df": .3, "dg": 5, "pa": 5, "bl": 3, "bv": .15, "sr": .3, "ag": .3, "ar": .01, "cr": 1, "in": .1, "ap": .1}


def key(r):
    return f"{r['i']}~{r['xs']}" if r.get("xs") else str(r["i"])


def is_pvp(r):
    s = r.get("src") or []
    return any(x[0] == "pvp" for x in s) and not any(x[0] in ("drop", "quest", "craft", "rep") for x in s)


CLASSES = json.load(open(os.path.join(HERE, "classes.json")))["classes"]
CLASSNAME = {c["id"]: k for k, c in CLASSES.items()}


def can_use(r, cls):
    """Core.lua's NS.canUse: the item's class allowlist, then the armor, weapons and ranged types the class can use."""
    c = CLASSES[cls]
    if r.get("c") and c["id"] not in r["c"]:
        return False
    if r.get("a") and r["s"] != "back" and r["a"] not in c["armor"]:
        return False
    if r.get("wt"):
        hands = c["weapons"].get(str(r["wt"]))
        if not hands or (r.get("h") == 4 and hands < 2):
            return False
        if r.get("h") == 3 and r["wt"] not in (5, 7) and not c["dualWield"]:
            return False
    if r.get("rt") and r["rt"] not in c["ranged"]:
        return False
    return True


def best_armor(cls):
    return max(CLASSES[cls]["armor"])


def rankable(r):
    """Whether rankings consider an item by default: level 50+ gear (item level 55+ with no level), rare or better, or a
    green trinket or relic. Every other item is in the data ("nr" = not ranked) for tooltips, bags and sets, and ranks
    only with Settings' "Rank green and low-level items" (cfg.rankAll), since random world-drop greens would crowd out
    everything you can actually farm."""
    lvl_ok = r.get("r", 0) >= 50 or (not r.get("r") and r.get("l", 0) >= 55)
    q_ok = r.get("q", 0) >= 3 or (r.get("q") == 2 and r["s"] in ("trinket", "relic"))
    return lvl_ok and q_ok


def ok(r, cls="PALADIN", tank=True, role=None, armor=None, raids=False):
    """Core.lua's eligible(): what a goal ranks for a class. armor: the goal's own armor type (goals.json "armor")."""
    if r.get("p") == 2 or (r.get("raid") and not raids) or is_pvp(r) or not can_use(r, cls) or not rankable(r):
        return False
    # tank goals rank one armor type: the goal's own, else the best the class can wear (plate for paladins and warriors)
    if tank and r["s"] in ARMOR and r.get("a") and r["a"] != (armor or best_armor(cls)):
        return False
    # a class that carries a shield keeps its off hand for it when tanking or healing
    if role in ("tank", "heal") and r.get("h") == 4 and "7" in CLASSES[cls]["weapons"]:
        return False
    # ...and a shield tank's off hand is a shield
    if role == "tank" and r["s"] == "oh" and r.get("wt") != 7 and "7" in CLASSES[cls]["weapons"]:
        return False
    return True


GOALS = json.load(open(os.path.join(HERE, "goals.json")))["goals"]


def goal_class(g):
    """The class a goal is for: its "class", or the class its spec names; "any" (Custom) ranks for paladins."""
    G = GOALS.get(g, {})
    spec = str(G.get("spec", ""))
    # "paladin_protection" / "hunter" (class and tree, or a class alone); "CLASS/tree" in older goals
    head = re.split(r"[/_]", spec)[0].upper() if spec and spec != "any" else ""
    cls = G.get("class") or (head if head in CLASSES else "PALADIN")
    return cls if cls in CLASSES else "PALADIN"


def goal(g, s, slot=None, iid=None):
    if g in GOALS:
        G = GOALS[g]
        # Core.lua's W.score: a relic's simmed worth (goals.json "relics")
        rel = G.get("relics", {}).get(str(iid), 0) if slot == "relic" else 0
        # Core.lua's W.score: weapon DPS counts at the off-hand weight ("odps") for an off-hand item
        v = sum(w * s.get(k, 0) for k, w in G["w"].items() if k not in ("dps", "odps"))
        v += G["w"].get("odps" if slot == "oh" else "dps", 0) * s.get("dps", 0)
        v += G["hit"] * s.get("hi", 0)
        # tank goals hold the Defense cap, so Defense counts towards them
        v += s.get("df", 0) * (G.get("defToCap", 1.0) if G["keepDef"] else G["defAfter"])
        return v + rel
    if g == "avoid":
        # avoidance against a boss: each Defense point is 0.04% each to miss, dodge, parry and block; 20 Agility is 1% dodge
        return 0.16 * s.get("df", 0) + s.get("dg", 0) + s.get("pa", 0) + s.get("bl", 0) + s.get("ag", 0) / 20
    if g == "hp":
        return s.get("st", 0) + s.get("hp", 0) / 10
    if g == "holy":
        return s.get("sp", 0) + s.get("hd", 0)
    if g == "spell":
        return s.get("sp", 0)
    v = sum(W0[k] * s.get(k, 0) for k in W0 if k not in ("hi", "df"))
    return v + W0["hi"] * s.get("hi", 0) + 1.2 * s.get("df", 0) + W0["ar"] * s.get("ba", 0)


# (3.21.0) the Vendors page's data: Pix Xizzix's prices, the PvP quartermasters' and the battleground supply officers'
VJ = json.load(open(os.path.join(HERE, "vendors.json"), encoding="utf-8"))


def pix_price(r):
    """Pix Xizzix's price in Tarnished Undermine Reals (vendors.json): by item id, else by slot; 0 when no source says."""
    px = VJ["pix"]
    if r["i"] in px["unknown"]:
        return 0
    return px["byId"].get(str(r["i"])) or px["bySlot"].get(r["s"], 0)


ORDER = {"drop": 0, "quest": 1, "craft": 2, "vendor": 3, "rep": 4, "pvp": 5}


def primary(r):
    s = sorted(r.get("src") or [], key=lambda x: (ORDER[x[0]], -(x[3] if x[0] == "drop" else 0)))
    return s[0] if s else None


def src_text(r):
    p = primary(r)
    if not p:
        return "World drop or unconfirmed source", None
    t = p[0]
    if t == "drop":
        if p[3]:
            ch = ""
            if len(p) > 4:
                ch = f" · {p[4]:g}%" if p[4] > 0 else " · under 0.1%"
            return f"{p[1]} · {p[2]}{ch}", p
        return f"World drop: {p[2]} ({p[1]})", None
    if t == "quest":
        return f"Quest: {p[2]}" + (f" ({p[1]})" if p[1] else ""), None
    if t == "craft":
        return f"Crafted: {p[1]}", None
    if t == "vendor":
        c = p[3] or (pix_price(r) if p[1] == "Pix Xizzix" else 0)
        return f"Vendor: {p[1]}" + (f" ({p[2]})" if p[2] else "") + (f" · {c} Tarnished Undermine Reals" if c else ""), None
    if t == "rep":
        return f"Reputation: {p[1]} {p[2]}", None
    return "PvP reward", None


def group(r):
    if is_pvp(r):
        return "PvP"
    p = primary(r)
    if not p:
        return "World drops"
    if p[0] == "drop":
        return p[1] if p[3] else "World drops"
    return {"quest": "Quests", "craft": "Crafting", "vendor": "Vendors", "rep": "Reputation", "pvp": "PvP"}[p[0]]


# ranks per slot and goal, among items that pass the default filters
def slot_ranks(raids):
    ranks = {}
    for g in tuple(GOALS) + ("avoid",):
        by = {}
        role = "tank" if g == "avoid" else GOALS[g]["role"]
        armor = GOALS[g].get("armor") if g in GOALS else None
        for r in R:
            if ok(r, goal_class(g), role == "tank", role, armor, raids):
                by.setdefault(r["s"], []).append(r)
        for slot, lst in by.items():
            lst.sort(key=lambda r: (-goal(g, r["st"], r["s"], r["i"]), -r["st"].get("df", 0)))
            for n, r in enumerate(lst[:15], 1):
                ranks.setdefault(key(r), {})[g] = n


    return ranks

ranks = slot_ranks(False)
raid_ranks = slot_ranks(True)

def lua_str(s):
    return '"' + str(s).replace("\\", "\\\\").replace('"', '\\"').replace("\n", " ") + '"'


def lua_val(v):
    if v is None:
        return "nil"
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, (int, float)):
        return repr(round(v, 2)) if isinstance(v, float) else str(v)
    if isinstance(v, str):
        return lua_str(v)
    if isinstance(v, (list, tuple)):
        return "{" + ",".join(lua_val(x) for x in v) + "}"
    if isinstance(v, dict):
        import re as _re
        return "{" + ",".join((f"{k}=" if (_re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]*", str(k)) and str(k) not in ("and","break","do","else","elseif","end","false","for","function","if","in","local","nil","not","or","repeat","return","then","true","until","while")) else f"[{lua_str(k)}]=") + lua_val(x) for k, x in v.items()) + "}"
    raise TypeError(v)


RAID_ZONES = {"Molten Core", "Blackwing Lair", "Naxxramas", "Zul'Gurub", "Onyxia's Lair", "Ruins of Ahn'Qiraj", "Temple of Ahn'Qiraj",
              "Hyjal Summit", "The Barrow Deeps"}
lines = ["-- Generated by Bulwark. Item data: WoWSims Forever database (MIT), drop chances: Wowhead loot data, Dec 2026.",
         "Bulwark_Data = {}", "local I = {}", "Bulwark_Data.items = I"]
for r in R:
    st = {k: v for k, v in r["st"].items() if v}
    text, p = src_text(r)
    rec = {"id": r["i"], "n": r["n"], "q": r["q"], "s": r["s"], "l": r.get("l", 0), "st": st, "src": text, "g": group(r)}
    if p and len(p) > 4:
        rec["p"] = p[4]
        rec["k"] = p[5]
    if r.get("raid"):
        rec["raid"] = 1
    # Availability applies equally to boss drops, turn-ins and PvP rewards.
    if r.get("p") == 2:
        rec["later"] = 1
    if not rankable(r):
        rec["nr"] = 1
    if is_pvp(r):
        rec["pvp"] = 1
    if r.get("f"):
        rec["f"] = r["f"]
    if r.get("a"):
        rec["a"] = r["a"]
    if r.get("set"):
        rec["set"] = r["set"]
    if r.get("xs"):
        rec["xs"] = r["xs"]
    if r.get("c"):
        rec["c"] = [CLASSNAME[c] for c in r["c"] if c in CLASSNAME]
    for k in ("wt", "h", "rt"):
        if r.get(k):
            rec[k] = r[k]
    raid_rank = raid_ranks.get(key(r))
    if raid_rank:
        rec["raidRanks"] = raid_rank
    rk = ranks.get(key(r))
    if rk:
        rec["r"] = rk
    lines.append(f"I[{lua_str(key(r))}]={lua_val(rec)}")

PRESET = ["Soulforge Faceguard", "Horn of Ve'han", "Stockade Pauldrons", "Redoubt Cloak", "Soulforge Chestguards", "Soulforge Wristguards", "Warder's Gloves", "Warder's Waistguard", "Legplates of Vigilance", "Soulforge Sabatons", "Ring of Awareness", "Band of the Steadfast Hero", "Defender's Grip Stabilizer", "The Lion Horn of Stormwind", "Sageblade", "Draconian Deflector", "Libram of Law"]
SLOTS = ["head", "neck", "shoulder", "back", "chest", "wrist", "hands", "waist", "legs", "feet", "finger1", "finger2", "trinket1", "trinket2", "mh", "oh", "relic"]
byname = {r["n"]: key(r) for r in R}
# what each class can wear and wield (tools/classes.json, from WoWSims Forever): armor and ranged types as lists,
# weapons as {weapon type, 1 one-hand only or 2 two-hand too}
lines.append("Bulwark_Data.classes = " + lua_val({k: {"armor": c["armor"], "ranged": c["ranged"], "dw": c["dualWield"],
                                                     "weapons": [[int(w), h] for w, h in sorted(c["weapons"].items(), key=lambda x: int(x[0]))]}
                                                 for k, c in CLASSES.items()}))
# every enchant (data/enchants.json from build_items.py): E[effectId] = {n, s = slots, st, q, h2/sh/ho, c = classes, i, sp, src}
EN = json.load(open(os.path.join(os.path.dirname(os.path.abspath(sys.argv[1])), "enchants.json")))
lines.append("local E = {}")
lines.append("Bulwark_Data.enchants = E")
# (3.2.0) the Librams and Arcanums page (tools/librams.json): its fixes give arcanums the stats WoWSims leaves out
# (Protection's dodge, Rapidity's attack speed as "mhs") and the lesser arcanums their own names
LIBRAMS = json.load(open(os.path.join(HERE, "librams.json"), encoding="utf-8"))
FIX = LIBRAMS.get("enchantFixes", {})
for e in EN:
    rec = {k: v for k, v in e.items() if k not in ("e", "c", "st", "src")}
    rec["st"] = {k: v for k, v in e["st"].items() if v}
    fx = FIX.get(str(e["e"]))
    if fx:
        if fx.get("n"): rec["n"] = fx["n"]
        rec["st"].update(fx.get("st", {}))
    if e.get("c"):
        rec["c"] = [CLASSNAME[c] for c in e["c"] if c in CLASSNAME]
    if e.get("src"):
        rec["src"] = ", ".join(e["src"])
    lines.append(f"E[{e['e']}]={lua_val(rec)}")
lines.append("Bulwark_Data.librams = " + lua_val({k: v for k, v in LIBRAMS.items() if k not in ("_note", "enchantFixes")}))
# What's new: the newest section of CHANGELOG.md (its heading and bullets, markdown taken out) for the popup that shows
# once after an update (Extras.lua). An "Unreleased" heading takes the TOC's version.
def news():
    import re as _re
    root = os.path.dirname(HERE)
    toc = open(os.path.join(root, "addon", "Bulwark", "Bulwark.toc"), encoding="utf-8").read()
    ver = _re.search(r"## Version: *(\S+)", toc).group(1)
    text = open(os.path.join(root, "CHANGELOG.md"), encoding="utf-8").read()
    secs = _re.split(r"(?m)^## ", text)[1:]
    if not secs:
        return {"version": ver, "items": []}
    head, *body = secs[0].split("\n")
    items, cur = [], None
    for line in body:
        if line.startswith("- "):
            cur = line[2:].strip(); items.append(cur)
        elif line.startswith("  ") and items:
            items[-1] += " " + line.strip()
    clean = lambda t: _re.sub(r"\*\*|`", "", t)
    return {"version": ver, "title": head.strip(), "items": [clean(i) for i in items]}
lines.append("Bulwark_Data.news = " + lua_val(news()))
lines.append("Bulwark_Data.preset = {" + ",".join(f"{s}={lua_str(byname[n])}" for s, n in zip(SLOTS, PRESET)) + "}")
# last bosses of a dungeon (or wing), by name as the game reports them: they sort last on the Dungeons page
FINAL = {"Baron Rivendare": "Stratholme Dead", "Balnazzar": "Stratholme Living", "Darkmaster Gandling": "Scholomance",
         "General Drakkisath": "Upper Blackrock Spire", "Overlord Wyrmthalak": "Lower Blackrock Spire",
         "Emperor Dagran Thaurissan": "Blackrock Depths", "King Gordok": "Dire Maul North", "Alzzin the Wildshaper": "Dire Maul East",
         "Prince Tortheldrin": "Dire Maul West", "Immol'thar": "Dire Maul West", "Princess Theradras": "Maraudon",
         "Withermaw": "Blackmaw Hold", "Edwin VanCleef": "The Deadmines", "Tidemistress Ca'zass": "Alcaz Island Prison", "Venomridge": "The Shaper's Terrace"}
# Dungeons page: every dungeon and raid with the loot its bosses drop, from each item's drop sources (all of them,
# not only the first). {n = name, raid = 1, b = {{n = boss, k = kills in the loot data, i = {{id, drop %}, ...}}}};
# drop % is -1 when the loot data has none; a random-suffix item is listed once, by id, with its base name third.
zones = {}
for r in R:
    for s in r.get("src") or []:
        if s[0] != "drop" or not s[3]:
            continue
        zone, boss = s[1].strip(), s[2].strip()
        b = zones.setdefault(zone, {}).setdefault(boss, {"k": 0, "i": {}})
        if len(s) > 5:
            b["k"] = max(b["k"], s[5])
        pct = s[4] if len(s) > 4 else -1
        e = b["i"].get(r["i"])
        if e is None:
            b["i"][r["i"]] = e = {"p": pct, "r": r}
        e["p"] = max(e["p"], pct)


def boss_order(zone, boss):
    if boss == "Trash":
        return (2, boss)
    return (1 if FINAL.get(boss) == zone else 0, boss)


dungeons = []
for zone in sorted(zones, key=lambda z: (z in RAID_ZONES, z)):
    bosses = []
    for boss in sorted(zones[zone], key=lambda b: boss_order(zone, b)):
        b = zones[zone][boss]
        # the boss's own loot first: by drop chance (unknown chances last), then quality and item level
        items = sorted(b["i"].items(), key=lambda kv: (kv[1]["p"] < 0, -kv[1]["p"], -kv[1]["r"]["q"], -kv[1]["r"].get("l", 0), kv[1]["r"]["n"]))
        ent = []
        for iid, e in items:
            r = e["r"]
            x = [iid, round(e["p"], 1) if e["p"] >= 0 else -1]
            if r.get("x") and r["n"].endswith(" " + r["x"]):
                x.append(r["n"][: -len(r["x"]) - 1])
            ent.append(x)
        rec = {"n": boss, "i": ent}
        if b["k"]:
            rec["k"] = b["k"]
        bosses.append(rec)
    d = {"n": zone, "b": bosses}
    if zone in RAID_ZONES:
        d["raid"] = 1
    dungeons.append(d)
lines.append("local DG = {}")
lines.append("Bulwark_Data.dungeons = DG")
for n, d in enumerate(dungeons, 1):
    lines.append(f"DG[{n}]={lua_val(d)}")
# Dungeons page (2.9.99): each dungeon's levels, zone and entrance from tools/dungeon_info.json, and each boss's level
# and rank (QuestieDB, written there by tools/build_dungeon_info.py). A boss whose level is a range is a kind of mob
# (Defias Pirate), listed after the bosses; a final boss is never called rare.
DI = json.load(open(os.path.join(HERE, "dungeon_info.json")))
dinfo = {}
for d in dungeons:
    src = DI["dungeons"][d["n"]]
    o = {"lo": src["lo"], "hi": src["hi"], "z": src["zone"]}
    for a, b in (("where", "w"), ("note", "note")):
        if src.get(a):
            o[b] = src[a]
    for a, b in (("new", "new"), ("outdoor", "out"), ("whole", "whole")):
        if src.get(a):
            o[b] = 1
    bi = DI["bosses"].get(d["n"], {})
    bo = {}
    for b in d["b"]:
        for part in b["n"].split(" / "):
            e = bi.get(part)
            if not e:
                continue
            x = {}
            lv = e["l"]
            if isinstance(lv, list):
                x["l"], x["m"] = lv, 1
            else:
                x["l"] = lv
            r = e.get("r")
            if r in ("rare", "rare elite") and FINAL.get(part) != d["n"]:
                x["r"] = "rare"
            elif r == "boss":
                x["r"] = "boss"
            elif r:
                x["r"] = "elite"
            bo[part] = x
    # (2.9.100) the dungeon's quests and its key
    if DI.get("quests", {}).get(d["n"]):
        o["q"] = [{k: v for k, v in q.items()} for q in DI["quests"][d["n"]]]
    if DI.get("keys", {}).get(d["n"]):
        o["k"] = DI["keys"][d["n"]]
    for m in DI.get("mobs", {}).get(d["n"], []):
        bo.setdefault(m, {})["m"] = 1
    if bo:
        o["b"] = bo
    # (2.11.0) the run tracker's boss order: ko (kill order), kx (optional: rares, summons, one of several), kw (wings
    # that share one map, each with its order; the first kill picks one)
    od = DI.get("order", {}).get(d["n"])
    if od:
        if od.get("bosses"):
            o["ko"] = od["bosses"]
        if od.get("optional"):
            o["kx"] = od["optional"]
        if od.get("wings"):
            o["kw"] = []
            for w, b in od["wings"].items():
                e = {"n": w, "b": b["bosses"] if isinstance(b, dict) else b}
                if isinstance(b, dict) and b.get("optional"):
                    e["x"] = b["optional"]
                o["kw"].append(e)
    dinfo[d["n"]] = o
lines.append("local DI = {}")
lines.append("Bulwark_Data.dinfo = DI")
for n, o in dinfo.items():
    lines.append(f"DI[{lua_str(n)}]={lua_val(o)}")
# Raids page: the new WoW: Forever raids from tools/raids.json, each boss's loot as item ids from the drop sources
# above ({id, drop %}), the loot names with no item record kept as names (class tokens), the Watchers' reputation rings
# for The Barrow Deeps, and every unlock step, note, open question and source.
RJ = json.load(open(os.path.join(HERE, "raids.json")))["raids"]
BYNAME = {}
for r in R:
    BYNAME.setdefault(r["n"], r["i"])
raids = []
for rd in RJ:
    z = zones.get(rd["n"], {})
    ro = {k: rd[k] for k in ("n", "size", "level", "lockout", "opened", "where", "notes", "unconfirmed", "credit") if k in rd}
    ro["sources"] = [{"n": n, "u": u} for n, u in rd.get("sources", [])]
    un = dict(rd["unlock"])
    for k in ("steps", "Alliance", "Horde"):
        if k in un:
            un[k] = [[st["n"], st.get("who", ""), st.get("where", "")] for st in un[k]]
    ro["unlock"] = un
    wings = []
    for wg in rd["wings"]:
        bs = []
        for b in wg["b"]:
            got = z.get(b["n"], {"i": {}, "k": 0})
            ids = sorted(got["i"].items(), key=lambda kv: (kv[1]["p"] < 0, -kv[1]["p"], -kv[1]["r"]["q"], -kv[1]["r"].get("l", 0), kv[1]["r"]["n"]))
            rec = {"n": b["n"], "i": [[iid, round(e["p"], 1) if e["p"] >= 0 else -1] for iid, e in ids]}
            if b.get("wh"):
                rec["wh"] = b["wh"]  # the drops Wowhead names for this boss (credited first on the page)
            other = [nm for nm in b.get("loot") or [] if nm not in BYNAME]
            if other:
                rec["o"] = other
            bs.append(rec)
        w = {"n": wg["n"], "b": bs}
        if wg.get("note"):
            w["note"] = wg["note"]
        wings.append(w)
    ro["wings"] = wings
    loose = z.get("Boss not confirmed", {"i": {}})["i"]
    if loose:
        ro["loose"] = sorted(loose)
    if rd.get("rep"):
        fac = rd["rep"]["faction"]
        LV = {"Friendly": 1, "Honored": 2, "Revered": 3, "Exalted": 4}
        ring = sorted(((LV.get(s[2], 9), r["i"], s[2]) for r in R for s in (r.get("src") or []) if s[0] == "rep" and s[1] == fac))
        ro["rep"] = {"faction": fac, "notes": rd["rep"]["notes"], "i": [[i, lv] for _, i, lv in ring]}
    raids.append(ro)
lines.append("Bulwark_Data.raids = " + lua_val(raids))

# (3.21.0) Vendors: each vendor in tools/vendors.json with the items it sells and what each costs. Pix Xizzix and the
# battleground supply officers by the item data's "sold by" names; the PvP quartermasters by Forever's Premier gear
# (armor, weapons, accessories), each faction's own. Classic rank gear under the old quartermasters is left off.
PVP_SIDE = [("Knight-Captain's ", "Alliance"), ("Knight-Champion's ", "Alliance"), ("Knight-Lieutenant's ", "Alliance"),
            ("Lieutenant Commander's ", "Alliance"), ("Field Marshal's ", "Alliance"), ("Grand Marshal's ", "Alliance"),
            ("Marshal's ", "Alliance"), ("Master Sergeant's ", "Alliance"), ("Sergeant's Cape", "Alliance"),
            ("High Warlord's ", "Horde"), ("Warlord's ", "Horde"), ("General's ", "Horde"), ("Legionnaire's ", "Horde"),
            ("Centurion's ", "Horde"), ("Champion's ", "Horde"), ("Senior Sergeant's ", "Horde"), ("Sergeant's Cloak", "Horde")]


def pvp_side(name):
    n = name[len("Premier "):] if name.startswith("Premier ") else name
    for pre, side in PVP_SIDE:
        if n.startswith(pre):
            return side
    return None


def fmt(n):
    return f"{n:,}"


PM = VJ["premier"]


def premier(r):
    """A Premier item's quartermaster kind, faction (None: both) and price: (kind, side, text, rank)."""
    if not r["n"].startswith("Premier ") or not r["s"]:
        return None
    s, side = r["s"], pvp_side(r["n"])
    if s in ARMOR:
        if r["q"] <= 3:
            h, m, bg = PM["blue"][s]
            return "armor", side, f"{fmt(h)} honor · {m} {bg} marks", None
        rk, h, nm = PM["seal"][s]
        return "armor", side, f"Blue piece + {nm} Seal ({fmt(h)} honor)", rk
    if s in ("back", "neck"):
        rk, h, m, bg = PM[s]
        return "accessories", side, f"{fmt(h)} honor · {m} {bg} marks", rk
    if s in ("mh", "oh", "relic"):
        k = "twoHand" if r.get("h") == 4 else ("offHand" if s == "oh" and r.get("wt") in (5, 7) else "oneHand")
        rk, h, m, bg = PM[k]
        return "weapons", side, f"{fmt(h)} honor · {m} {bg} marks", rk
    return None


SLOTORDER = ["head", "neck", "shoulder", "back", "chest", "wrist", "hands", "waist", "legs", "feet", "finger", "trinket",
             "mh", "oh", "relic"]
LABEL = {"Booty Bay": "Booty Bay", "PvP quartermasters": "PvP"}
vendors = []
for v in VJ["vendors"]:
    mt = v["match"]
    rows, seen = [], set()
    for r in R:
        if r["i"] in seen or r.get("xs"):
            continue
        if "npc" in mt:
            if not any(s[0] == "vendor" and s[1] in mt["npc"] for s in (r.get("src") or [])):
                continue
            if v["pay"] == "reals":
                c = pix_price(r)
                rows.append([r["i"], f"{c} reals" if c else "price not confirmed", None])
            else:
                rep = next((s for s in (r.get("src") or []) if s[0] == "rep"), None)
                rows.append([r["i"], f"{rep[2]} with {rep[1]}" if rep else f"{v['role'].split(': ')[-1]} reputation", None])
        else:
            pm = premier(r)
            if not pm or pm[0] != mt["premier"] or (pm[1] and pm[1] != mt["side"]):
                continue
            rows.append([r["i"], pm[2], pm[3]])
        seen.add(r["i"])
    BYID = {r["i"]: r for r in R}
    rows.sort(key=lambda e: (BYID[e[0]]["q"], SLOTORDER.index(BYID[e[0]]["s"]) if BYID[e[0]]["s"] in SLOTORDER else 99,
                             -BYID[e[0]].get("l", 0), BYID[e[0]]["n"]))
    vo = {k: v[k] for k in ("key", "n", "group", "role", "where", "xy", "map", "mapId", "pay", "notes", "side") if k in v}
    grp = LABEL.get(v["group"]) or v["role"].split(":")[0]
    vo["label"] = f"{grp}: {v['n']}"
    vo["i"] = [[e[0], e[1], e[2]] if e[2] else [e[0], e[1]] for e in rows]
    vendors.append(vo)
lines.append("Bulwark_Data.vendors = " + lua_val(vendors))
lines.append("Bulwark_Data.vendorInfo = " + lua_val({"unconfirmed": VJ["unconfirmed"],
                                                       "sources": [{"n": n, "u": u} for n, u in VJ["sources"]],
                                                       "currencies": VJ["currencies"]}))
lines.append(f'Bulwark_Data.version = "{__import__("datetime").date.today().isoformat()}"')
GJ = json.load(open(os.path.join(HERE, "goals.json")))
lines.append("Bulwark_Data.goals = " + lua_val({k: {kk: vv for kk, vv in v.items() if kk != "desc"} | {"desc": v["desc"]} for k, v in GJ["goals"].items()}))
lines.append("Bulwark_Data.goalOrder = {" + ",".join(lua_str(k) for k in GJ["order"]) + "}")
# WoWSims Forever data for the addon's Sims tab (MIT): the Protection run and the shipped presets we use
SNAPS = os.path.join(HERE, "..", "docs", "research", "snapshots")
sims = {}
run_p = os.path.join(SNAPS, "wowsims-protection-paladin-run.json")
if os.path.exists(run_p):
    run = json.load(open(run_p))
    sims["prot"] = {"date": run["date"], "run": run["run"], "units": run["units"], "notMeasured": run["notMeasured"],
                    "stats": [[k] + [round(x, 2) for x in v] for k, v in run["ep"].items()]}
snap_p = os.path.join(SNAPS, "wowsims.json")
if os.path.exists(snap_p):
    snap = json.load(open(snap_p))
    sims["commit"] = snap.get("commit", "")[:9]
    sims["checked"] = snap.get("checked", "")
    sims["ratings"] = [[k, v] for k, v in sorted(snap.get("ratings", {}).items())]
    presets = []
    # every shipped preset a goal copies (goals.json "wowsims"), once each
    used = []
    for G in GOALS.values():
        src = G.get("wowsims")
        if src and (src["spec"], src["preset"]) not in used:
            used.append((src["spec"], src["preset"]))
    for spec, name in used:
        w = snap.get("specs", {}).get(spec, {}).get("presets", {}).get(name)
        if w:
            presets.append({"spec": spec, "name": name, "stats": [[k.replace("PseudoStat", "").replace("Stat", ""), round(v, 2)] for k, v in w.items()]})
    sims["presets"] = presets
    sims["noWeights"] = [k for k, e in sorted(snap.get("specs", {}).items()) if e.get("page") and not e.get("presets")]
    # the WoWSims data page (Tools): every number, and the math from it to each goal (tools/sims_math.py)
    import sims_math
    maths = sims_math.all_math(GJ["goals"], GJ["order"], snap)
    sims["math"] = [{"goal": m["goal"], "kind": m["kind"], "recipe": m["recipe"], "source": m["source"],
                     # grouped by category (the page's headers), in sims_math.CATEGORIES order; the 7th field names it
                     "rows": [[r["stat"], r["raw"], sims_math.num(r["derived"]), sims_math.num(r["ships"]), r["verdict"], r["why"],
                               sims_math.category(r["k"], r["stat"])]
                              for r in sorted(m["rows"], key=lambda r: sims_math.CATEGORIES.index(sims_math.category(r["k"], r["stat"])))]}
                    for m in maths]
    runs = []
    for name in sorted({G["sim"]["run"] for G in GJ["goals"].values() if G.get("sim")}):
        runs.append((name, sims_math.load_run(name)))
    sims["runs"] = [{"file": n, "date": r["date"], "run": r["run"], "wowsims": r["wowsims"], "columns": r["columns"],
                     "references": [[k, v] for k, v in r["references"].items()], "units": r["units"],
                     "notMeasured": r.get("notMeasured", []), "stdev": r.get("stdev_note", ""),
                     "stats": [[k] + [round(x, 2) for x in v] for k, v in r["ep"].items()],
                     # the goals this run feeds, so the page files it under their class and spec
                     "goals": [k for k in GJ["order"] if (GJ["goals"][k].get("sim") or {}).get("run") == n]} for n, r in runs]
    allp = []
    for spec, e in sorted(snap.get("specs", {}).items()):
        ps = {n: w for n, w in e.get("presets", {}).items() if w}
        if not ps:
            continue
        stats = []
        for w in ps.values():
            stats += [k for k in w if k not in stats]
        allp.append({"spec": spec, "names": list(ps),
                     # the goals that copy one of these presets, so the page files them under their class and spec
                     "goals": [k for k in GJ["order"] if (GJ["goals"][k].get("wowsims") or {}).get("spec") == spec],
                     "stats": [[k.replace("PseudoStat", "").replace("Stat", "")] + [round(ps[n][k], 2) if k in ps[n] else False for n in ps] for k in stats]})
    sims["allPresets"] = allp
    sims["unread"] = [k for k, e in sorted(snap.get("specs", {}).items()) if e.get("presets") and not any(e["presets"].values())]
    sims["licence"] = "WoWSims Forever (github.com/wowsims/forever), MIT License, Copyright (c) 2022 wowsims team"
    md = sims_math.markdown(maths, runs, snap)
    open(os.path.join(HERE, "..", "docs", "research", "wowsims-math.md"), "w").write(md)
lines.append("Bulwark_Data.sims = " + lua_val(sims))
# the stat sheet's spells (tools/build_spells.py): base amounts, coefficients, ticks and mana from the game's spell files
spells_p = os.path.join(os.path.dirname(os.path.abspath(sys.argv[1])), "spells.json")
if os.path.exists(spells_p):
    SP = json.load(open(spells_p))

    def lua_exact(v):
        # coefficients need their four places (0.4286, not 0.43)
        if isinstance(v, float):
            return repr(round(v, 4))
        if isinstance(v, list):
            return "{" + ",".join(lua_exact(x) for x in v) + "}"
        if isinstance(v, dict):
            return "{" + ",".join(f"{k}=" + lua_exact(x) for k, x in v.items()) + "}"
        return lua_val(v)
    lines.append("Bulwark_Data.spells = {")
    for sid, s in SP["spells"].items():
        lines.append(f"[{sid}]=" + lua_exact(s) + ",")
    lines.append("}")
    lines.append("Bulwark_Data.spellList = " + lua_val(json.load(open(os.path.join(HERE, "spells.json")))["classes"]))
# the Professions page (tools/build_professions.py): every profession, its recipes, their materials and what the
# gathering professions bring in
prof_p = os.path.join(os.path.dirname(os.path.abspath(sys.argv[1])), "professions.json")
if os.path.exists(prof_p):
    PJ = json.load(open(prof_p))
    # the Skill-Up Helper's colours (tools/build_skillups.py): su = {yellow, green, grey}, so = the orange start when
    # the recipe data has no skill for it, cd = a craft on a cooldown
    su_p = os.path.join(os.path.dirname(prof_p), "skillups.json")
    SU = json.load(open(su_p))["levels"] if os.path.exists(su_p) else {}
    for pname, lst in PJ["recipes"].items():
        for r in lst:
            key = f"i{r['i']}" if r.get("i") else (f"s{r['sp']}" if r.get("sp") else f"n{r['n']}")
            lv = SU.get(pname, {}).get(key)
            if lv:
                r["su"] = lv[1:4]
                if not r.get("sk"):
                    r["so"] = lv[0]
                if "cooldown" in lv[5:]:
                    r["cd"] = 1
    # (2.20.0) the tools a recipe needs (rods, hammer, spanner, ...): tools/build_recipe_tools.py, from the game's
    # SpellTotems table. tl = the tool item ids; the tool items join the materials list so names and prices work
    rt_p = os.path.join(HERE, "recipe_tools.json")
    RT = json.load(open(rt_p)) if os.path.exists(rt_p) else {"tools": {}, "recipes": {}}
    for pname, lst in PJ["recipes"].items():
        for r in lst:
            tl = RT["recipes"].get(pname, {}).get(r["n"])
            if tl:
                r["tl"] = tl
    # (2.24.0) what a recipe needs beyond the skill: tools/build_recipe_needs.py, from the game's client tables.
    # rep = {faction, standing 4-8}, spec = the specialization spell, st = the campsite station, fav = sold for
    # Merchant's Favor; the faction and specialization names go in professions.needs
    rn_p = os.path.join(HERE, "recipe_needs.json")
    RN = json.load(open(rn_p)) if os.path.exists(rn_p) else {"recipes": {}, "factions": {}, "specs": {}}
    for pname, lst in PJ["recipes"].items():
        for r in lst:
            nd = RN["recipes"].get(pname, {}).get(r["n"])
            if nd:
                r.update(nd)
    for tid, t in RT["tools"].items():
        if tid not in PJ["mats"]:
            PJ["mats"][tid] = {k: v for k, v in t.items() if k in ("n", "q", "sv")}
    # (3.24.0) the Guide tab's data (tools/guides.json): names become item ids, so icons and "how many you have" work.
    # A name the materials list doesn't know needs an id under "ids"; a misspelt one stops the build.
    GJ = json.load(open(os.path.join(HERE, "guides.json"), encoding="utf-8"))
    for gname, gid in GJ.get("ids", {}).items():
        PJ["mats"].setdefault(str(gid), {"n": gname, "q": 1})
    by_name = {}
    for mid, m in PJ["mats"].items():
        by_name.setdefault(m["n"], int(mid))

    def guide_id(name):
        if name not in by_name:
            sys.exit(f"tools/guides.json: no material named {name!r} (add it under ids)")
        return by_name[name]

    def guide_block(b):
        if b.get("i"):
            b["i"] = guide_id(b["i"])
        if b.get("g"):
            b["g"] = [[guide_id(x[0])] + x[1:] for x in b["g"]]
        for key in ("buy", "or"):
            if b.get(key):
                b[key] = [v for x in b[key] for v in (guide_id(x[0]), x[1])]
        for s in b.get("steps", []):
            guide_block(s)

    for gd in GJ["guides"].values():
        for b in (gd, gd.get("alt"), gd.get("quest")):
            if b:
                guide_block(b)
    lines.append("Bulwark_Data.guides = {source = " + lua_str(GJ["source"]) + ", list = " + lua_val(GJ["guides"]) + "}")
    lines.append("Bulwark_Data.professions = {list = " + lua_val(PJ["professions"]) + ", recipes = {}, mats = {}, gather = "
                 + lua_val(PJ["gather"]) + ", source = " + lua_str(PJ["source"])
                 + ", tools = {" + ",".join(f"[{int(k)}]=" + lua_val(v) for k, v in RT["tools"].items()) + "}"
                 + ", needs = {factions = {" + ",".join(f"[{int(k)}]=" + lua_str(v) for k, v in sorted(RN["factions"].items())) + "}"
                 + ", specs = {" + ",".join(f"[{int(k)}]=" + lua_val(v) for k, v in sorted(RN["specs"].items())) + "}}}")
    lines.append("local PR = Bulwark_Data.professions.recipes")
    for pname, lst in PJ["recipes"].items():
        lines.append(f"PR[{lua_str(pname)}] = {{")
        for r in lst:
            lines.append(lua_val({k: v for k, v in r.items() if v is not None}) + ",")
        lines.append("}")
    lines.append("local PM = Bulwark_Data.professions.mats")
    for mid, m in PJ["mats"].items():
        lines.append(f"PM[{int(mid)}]={lua_val(m)}")
# (2.9.93) the Professions page's Trainers and Merchant's Favor tabs: ranks, Artisan trainers and the Merchant's Favor
# camps (tools/trainers.json; sources in docs/research/professions-trainers.md)
TJ = json.load(open(os.path.join(HERE, "trainers.json")))
TJ.pop("_about", None)
# (2.9.95) Merchant's Favor: each recipe the camps sell as {n, l, s, sk, c, rep}, plus what it makes (i) and its armor
# type (a) where the item data knows the product; each crate as {n, t, k, o = {{id, count, name}, ...}}
FV = TJ.get("favor")
if FV:
    FV.pop("_about", None)
    made = {}
    for r in R:
        if any(x[0] == "craft" for x in (r.get("src") or [])):
            made.setdefault(r["n"], r)
    for pname, lst in PJ["recipes"].items():
        for rc in lst:
            if rc.get("i") and rc.get("n"):
                made.setdefault(rc["n"], {"i": rc["i"]})
    recs = {}
    for pname, lst in FV["recipes"].items():
        out_l = []
        for n, lv, slot, sk, cost, rep in lst:
            e = {"n": n, "s": slot, "sk": sk, "c": cost}
            if lv:
                e["l"] = lv
            if rep:
                e["rep"] = rep
            it = made.get(n)
            if it:
                e["i"] = it["i"]
                if it.get("a"):
                    e["a"] = it["a"]
            out_l.append(e)
        recs[pname] = out_l
    FV["recipes"] = recs
    FV["crates"] = [{"n": n, "t": t, "k": k, "o": o} for n, t, k, o in FV["crates"]]
lines.append("Bulwark_Data.trainers = " + lua_val(TJ))
# (3.2.1) what items sell to a vendor for (data/sellprices.json, tools/build_sell_prices.py): the trackers' fallback when
# the game hasn't given an item's vendor price. Built inside a function so its numbers don't count toward the main
# chunk's limit on constants.
sell_p = os.path.join(os.path.dirname(os.path.abspath(sys.argv[1])), "sellprices.json")
if os.path.exists(sell_p):
    SP = json.load(open(sell_p))
    lines.append("Bulwark_Data.sell = (function() return {" + ",".join(f"[{k}]={v}" for k, v in SP.items()) + "} end)()")
else:
    print(f"warning: {sell_p} is missing, so Data.lua has no vendor price table (tools/build_sell_prices.py builds it)",
          file=sys.stderr)
open(out, "w").write("\n".join(lines) + "\n")
print(len(R), "items,", sum(1 for k in ranks), "ranked")
