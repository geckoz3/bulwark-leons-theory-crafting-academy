"""Builds the Professions page's recipe data (data/professions.json) from an item database with recipes.

    python tools/build_professions.py <wow-classic-items>/data/json/data.json <forever>/assets/database/db.json data/professions.json

The first file is the wow-classic-items package's item list (MIT, github.com/Nakroma/wow-classic-items, on npm as
wow-classic-items): every item with what makes it (profession, skill needed, reagents, the recipe items that teach it)
and where each recipe item comes from. It covers later expansions too, so this keeps only WoW: Forever's professions
up to skill 300 and drops anything made from, or making, later-expansion materials. The second is WoWSims Forever's
database (MIT): it gives the enchants Enchanting puts on gear (they make no item) and the craft spell of each item.

Recipes WoW: Forever added that neither file has come from the game itself: the addon learns every recipe you know
when you open a profession window, and the page lists those beside these.

Output, read by tools/build_addon_data.py into Data.lua as Bulwark_Data.professions:
  professions: [{n, icon, kind ("craft", "gather", "secondary"), skill line id}]
  recipes: {profession: [{n, i (item made), q, sk (skill needed, null when the data has none), mk (made, or [min, max]),
            r ([item, count, item, count...]), l (how you learn it), ri (recipe item), sp (craft spell), lv (item level),
            ty (what it is), sv (vendor sell price, copper)}]}
  mats: {item: {n, q, bp (vendor buy price, copper, when vendors sell it), sv (vendor sell price), ty}}
  gather: {profession: [item, ...]}: the materials each gathering profession brings in, used by the recipes here
"""
import json
import re
import sys

SRC, WDB, OUT = sys.argv[1], sys.argv[2], sys.argv[3]

# (name, icon texture, kind, skill line id): the order the page lists them in
PROFS = [
    ("Alchemy", "Trade_Alchemy", "craft", 171),
    ("Blacksmithing", "Trade_BlackSmithing", "craft", 164),
    ("Enchanting", "Trade_Engraving", "craft", 333),
    ("Engineering", "Trade_Engineering", "craft", 202),
    ("Leatherworking", "INV_Misc_ArmorKit_17", "craft", 165),
    ("Tailoring", "Trade_Tailoring", "craft", 197),
    ("Cooking", "INV_Misc_Food_15", "secondary", 185),
    ("First Aid", "Spell_Holy_SealOfSacrifice", "secondary", 129),
    ("Herbalism", "Spell_Nature_NatureTouchGrow", "gather", 182),
    ("Mining", "Trade_Mining", "gather", 186),
    ("Skinning", "INV_Misc_Pelt_Wolf_01", "gather", 393),
    ("Fishing", "Trade_Fishing", "secondary", 356),
]
NAMES = {p[0] for p in PROFS}
QUAL = {"Poor": 0, "Common": 1, "Uncommon": 2, "Rare": 3, "Epic": 4, "Legendary": 5, "Artifact": 6}
MAXSKILL = 300
# Later-expansion materials and makes that sit below the id where they start (23000): Netherweave, Knothide, the
# Primal and Mote elementals, Felweed and friends, the Fel Iron rod and the Outland cooking.
LATER = {21840, 21877, 21884, 21885, 21886, 21887, 21990, 22445, 22446, 22447, 22448, 22449, 22450, 22451, 22452,
         22456, 22457, 22461, 22573, 22574, 22575, 22576, 22577, 22578, 22644, 22645, 22785, 22786, 22787, 22788,
         22789, 22790, 22791, 22792, 22793, 22794, 22795, 22796, 22797, 13503}
FIRST_LATER_ID = 23000
FISH = re.compile(r"^Raw |Eel$|Snapper|Blackmouth|Deviate Fish|Mightfish|Sagefish|Squid|Catfish|Salmon|Yellowtail|"
                  r"Mackerel|Redgill|Bass|Frenzy|Trout|Nightfin|Sunscale|Whitescale|Darkclaw|Lobster|Clam$")

d = json.load(open(SRC))
by = {x["itemId"]: x for x in d}
w = json.load(open(WDB))
spell_of = {}
for x in w["items"]:
    for s in x.get("sources", []):
        if "crafted" in s and s["crafted"].get("spellId"):
            spell_of[x["id"]] = s["crafted"]["spellId"]


def later(i):
    return i >= FIRST_LATER_ID or i in LATER


def kind_of(x):
    """What an item is, in a few words: its slot and armor type, or its kind."""
    if not x:
        return ""
    slot, sub, cls = x.get("slot") or "", x.get("subclass") or "", x.get("class") or ""
    if cls in ("Armor", "Weapon") and slot and slot != "Non-equippable":
        if cls == "Armor" and sub in ("Cloth", "Leather", "Mail", "Plate"):
            return f"{slot}, {sub.lower()}"
        return slot if sub in ("Miscellaneous", "Other", "") else f"{slot}, {sub.lower()}"
    return sub if sub and sub not in ("Other", "Miscellaneous") else cls


def learn(recipe_ids):
    """How you learn a recipe: from a trainer, or from a recipe item and where that comes from."""
    best = None
    for rid in recipe_ids:
        x = by.get(rid)
        if not x:
            continue
        s = x.get("source") or {}
        c = s.get("category")
        if c == "Vendor":
            ent = ["vendor", s.get("name", ""), s.get("cost", x.get("vendorPrice", 0)) or 0, s.get("faction", "Both")]
        elif c == "Quest":
            q = (s.get("quests") or [{}])[0]
            ent = ["quest", q.get("name", ""), q.get("faction", "Both")]
        elif c in ("Boss Drop", "Rare Drop", "Zone Drop"):
            ent = ["drop", c.replace(" Drop", "").lower(), round(s.get("dropChance", 0) * 100, 2)]
        else:
            ent = ["item"]
        # vendors first: the easiest to get
        rank = {"vendor": 0, "quest": 1, "drop": 2, "item": 3}[ent[0]]
        if best is None or rank < best[0]:
            best = (rank, rid, ent, QUAL.get(x.get("quality"), 1))
    if not best:
        return ["trainer"], None, None
    return best[2], best[1], best[3]


mats, recipes = {}, {p[0]: [] for p in PROFS}


def mat(i):
    x = by.get(i)
    if not x:
        return
    rec = {"n": x["name"], "q": QUAL.get(x.get("quality"), 1), "sv": x.get("sellPrice") or 0, "ty": kind_of(x)}
    if x.get("vendorPrice"):
        rec["bp"] = x["vendorPrice"]
    mats[i] = rec


seen = set()
for x in d:
    for c in x.get("createdBy", []):
        prof, sk = c.get("category"), c.get("requiredSkill", 0)
        if prof not in NAMES or sk > MAXSKILL or later(x["itemId"]):
            continue
        reag = [(r["itemId"], r["amount"]) for r in c.get("reagents", [])]
        if any(later(i) for i, _ in reag):
            continue
        sig = (prof, x["itemId"], tuple(reag))
        if sig in seen:
            continue
        seen.add(sig)
        how, rid, rq = learn(c.get("recipes") or [])
        amt = c.get("amount") or [1, 1]
        rec = {"n": x["name"], "i": x["itemId"], "q": QUAL.get(x.get("quality"), 1), "sk": sk,
               "mk": amt[0] if amt[0] == amt[1] else amt, "r": [v for pair in reag for v in pair], "l": how,
               "lv": x.get("itemLevel", 0), "ty": kind_of(x), "sv": x.get("sellPrice") or 0}
        if rid:
            rec["ri"], rec["rq"] = rid, rq
        if spell_of.get(x["itemId"]):
            rec["sp"] = spell_of[x["itemId"]]
        recipes[prof].append(rec)
        for i, _ in reag:
            mat(i)

# Enchanting's enchants: they make no item. WoWSims Forever's enchant list has every one Forever has, with its formula
# (the recipe item) when it isn't taught by trainers; the formula's own tooltip gives the skill it needs. Neither file
# lists an enchant's reagents: the addon reads them from the game once you know the enchant.
have_ench = set()
for e in w["enchants"]:
    name = e.get("name", "")
    if not name.startswith("Enchant ") or name in have_ench:
        continue
    fid = e.get("itemId")
    fx = by.get(fid) if fid else None
    if fx and fx.get("class") != "Recipe":
        continue  # an item you put on (a kit, a spike): made by another profession, listed there
    sk = None
    if fx:
        labels = [t.get("label", "") for t in fx.get("tooltip", [])]
        m = next((re.search(r"Requires Enchanting \((\d+)\)", l) for l in labels if "Requires Enchanting" in l), None)
        if m:
            sk = int(m.group(1))
    if sk is not None and sk > MAXSKILL:
        continue
    have_ench.add(name)
    # where WoWSims Forever says the formula comes from (Forever's own data), else the item list's
    srcs = [next(iter(x.items())) for x in (e.get("sources") or [])]
    vend = [v for k, v in srcs if k == "soldBy"]
    ques = [v for k, v in srcs if k == "quest"]
    if not fid:
        how, rid, rq = ["trainer"], None, None
    else:
        rid, rq = fid, (QUAL.get(fx.get("quality"), 2) if fx else e.get("quality", 2))
        if vend:
            how = ["vendor", vend[0].get("npcName", ""), (fx or {}).get("vendorPrice", 0) or 0, "Both"]
        elif ques:
            how = ["quest", ques[0].get("name", ""), "Both"]
        elif fx:
            how = learn([fid])[0]
        elif srcs:
            how = ["drop", "zone", 0]
        else:
            how = ["item"]
    rec = {"n": name, "q": 1, "sk": sk, "mk": 1, "r": [], "l": how, "ty": "Enchant", "sp": e.get("spellId")}
    if rid:
        rec["ri"], rec["rq"] = rid, rq
    recipes["Enchanting"].append(rec)

for p in recipes:
    recipes[p].sort(key=lambda r: (r["sk"] if r["sk"] is not None else 999, r["n"]))

# what the gathering professions bring in: the materials the recipes above use
used = set(mats)
crafted = {r["i"] for lst in recipes.values() for r in lst if r.get("i")}
gather = {"Herbalism": [], "Mining": [], "Skinning": [], "Fishing": []}
for i in sorted(used):
    x = by[i]
    sub, n = x.get("subclass"), x["name"]
    if i in crafted:
        continue
    if sub == "Herb":
        gather["Herbalism"].append(i)
    elif (sub == "Metal & Stone" and re.search(r" Ore$| Stone$|^Blood of the Mountain$", n) and n != "Guardian Stone") or \
            (sub == "Simple" and x.get("class") == "Gem" and "Pearl" not in n):
        gather["Mining"].append(i)
    elif sub == "Leather" and not re.search(r"Salt|Murloc", n):
        gather["Skinning"].append(i)
    elif sub in ("Meat", "Cooking") and FISH.search(n):
        gather["Fishing"].append(i)

out = {"source": "wow-classic-items (MIT, github.com/Nakroma/wow-classic-items) and WoWSims Forever (MIT)",
       "professions": [{"n": n, "icon": ic, "kind": k, "line": ln} for n, ic, k, ln in PROFS],
       "recipes": recipes, "mats": {str(k): v for k, v in sorted(mats.items())}, "gather": gather}
json.dump(out, open(OUT, "w"), indent=0, sort_keys=False)
print(", ".join(f"{p}: {len(v)}" for p, v in recipes.items()), "|", len(mats), "materials")
