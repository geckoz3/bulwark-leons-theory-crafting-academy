"""Smoke tests for the addon, outside the game.

Loads the addon's files into a Lua 5.1 runtime with a mock of the WoW API (mock_wow.lua, mock_ui.lua) and walks
through login, every page, every slash command, the item tooltip, hidden combat values and every theme.
The mock answers unknown methods with nil, so it catches load errors and logic errors, not layout.

    pip install lupa
    python tests/test_addon.py
"""
import os
import sys

from lupa import lua51

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = os.path.join(ROOT, "addon", "Bulwark")
TESTS = os.path.join(ROOT, "tests")
FILES = ["Live.lua", "Core.lua", "Talents.lua", "Sheet.lua", "UI.lua", "Integrations.lua"]  # Data.lua is loaded first, as the TOC does


def boot(saved="nil"):
    L = lua51.LuaRuntime(unpack_returned_tuples=True)
    L.execute(open(os.path.join(TESTS, "mock_wow.lua")).read())
    L.execute(open(os.path.join(TESTS, "mock_ui.lua")).read())
    L.execute("__msgs = {}; DEFAULT_CHAT_FRAME = {AddMessage = function(_, m) table.insert(__msgs, m) end}")
    L.execute("GameTooltip.HasScript = function() return true end; TT.bulwarkDivider = false; ReloadUI = function() end")
    L.execute(open(os.path.join(ADDON, "Data.lua")).read())
    L.execute("BulwarkDB = " + saved)
    ns = L.eval("{}")
    for f in FILES:
        L.execute("local src, ns = ...; local f = assert(loadstring(src, '" + f + "')); f('Bulwark', ns)",
                  open(os.path.join(ADDON, f)).read(), ns)
    L.execute('__equipped[1] = {"16727"}; __equipped[2] = {"7888"}; __equipped[17] = {"18696", "463"}')
    for fr in list(L.eval("__frames").values()):
        if fr.scripts and fr.scripts.OnEvent and fr.events and fr.events["PLAYER_LOGIN"]:
            L.execute("local ev = ...; ev.scripts.OnEvent(ev, 'ADDON_LOADED', 'Bulwark'); ev.scripts.OnEvent(ev, 'PLAYER_LOGIN')", fr)
    return L, ns


FAILS = []


def check(name, ok, detail=""):
    print(("ok    " if ok else "FAIL  ") + name + (("  " + detail) if detail and not ok else ""))
    if not ok:
        FAILS.append(name)


def errors_in_chat(L):
    return [m for m in L.eval("__msgs").values() if "error" in m.lower() or "couldn't" in m.lower() or "failed" in m.lower()]


# 1. login, window, pages, commands
L, ns = boot()
check("window builds", ns.uiError is None, str(ns.uiError))
res = L.execute('''local ns = ... local out = {}
for _, t in ipairs({"char", "defense", "runs", "sync", "gear", "suggest", "farm"}) do
  local ok, e = pcall(ns.ui.open, t); if not ok then table.insert(out, "open " .. t .. ": " .. tostring(e)) end end
for _, c in ipairs({"", "", "stats", "check", "farm", "mini", "reset", "suggest", "sync", "gear", "help"}) do
  local ok, e = pcall(SlashCmdList.BULWARK, c); if not ok then table.insert(out, "/blw " .. c .. ": " .. tostring(e)) end end
local ok, e = pcall(ns.refreshAll); if not ok then table.insert(out, "refresh: " .. tostring(e)) end
return table.concat(out, "; ")''', ns)
check("pages and slash commands", res == "", res)

# 2. every button that has a label: click it
# (only the frames there now: New spec and Save a copy make sidebar rows, which would be clicked in turn)
res = L.execute('''local out, n = {}, 0
local frames = {}
for i, f in ipairs(__frames) do frames[i] = f end
for _, f in ipairs(frames) do
  local t, sc = rawget(f, "t"), rawget(f, "scripts")
  if type(t) == "table" and rawget(t, "text") and sc and sc.OnClick and t.text ~= "Reload to apply" and t.text ~= "Reload" then
    n = n + 1
    local ok, e = pcall(sc.OnClick, f, "LeftButton"); if not ok then table.insert(out, t.text .. ": " .. tostring(e)) end
  end
end
return n .. "|" .. table.concat(out, "; ")''')
n, errs = res.split("|", 1)
check("click every labelled button (%s)" % n, errs == "", errs)

# 3. defense comes from UnitDefenseSkill (Forever), not UnitDefense
t = ns.liveStats()
check("defense from UnitDefenseSkill", t["def"] == 318 and t["defMod"] == 18, "got %s" % t["def"])

# 4. tooltip: divider, Bulwark block, comparison with the equipped shield
L.execute("local ns = ...; ns.DB().cfg.tips = true; ns.DB().cfg.cmp = true", ns)  # step 2 flipped the switches
fn = L.eval("GameTooltip.hooks and GameTooltip.hooks.OnTooltipSetItem")
L.execute('__tiplink = "|cff0070dd|Hitem:12602::::::::60:::::|h[Draconian Deflector]|h|r"')
fn(L.eval("TT"))
lines = list((L.eval("TT.lines") or {}).values()) if L.eval("TT.lines") else []
check("tooltip divider", L.eval("TT.bulwarkDivider ~= false"))
check("tooltip compares with the worn shield", any("instead of" in l for l in lines) and any("+10" in l for l in lines), str(lines))

# 4b. a two-hander replaces both hands: the shield's armor, blocks and block value go too
L.execute('__equipped[16] = {"11784"}; TT.n = 0; TT.lines = {}; __tiplink = "|cff0070dd|Hitem:276397::::::::60:::::|h[Hand of the Zealous]|h|r"')
fn(L.eval("TT"))
lines = list((L.eval("TT.lines") or {}).values()) if L.eval("TT.lines") else []
txt = " ".join(lines)
check("two-hander compared with both hands", "Arbiter" in txt and "Intricately Runed Shield" in txt, txt[:300])
check("two-hander loses the shield's block value", "no shield" in txt, txt[:400])
check("tooltip: OneForAll BiS rank for your class only", "OneForAll BiS" in txt and "#2 Protection" in txt and "Arms" not in txt, txt[:300])
check("two-hander loses avoidance", any("Avoidance" in l and "-" in l.split("||")[-1] for l in lines), txt[:400])

# 4c. the stat sheet: every tab in every role draws without an error
L.execute("""local NS = ...
__sheetErr = {}
NS.report = function(where, err) table.insert(__sheetErr, tostring(err)) end
NS.ui.sheet()
for _, role in ipairs({"auto", "tank", "melee", "caster", "healer"}) do
  for _, tab in ipairs({"over", "def", "off", "heal", "gear", "tal"}) do
    NS.DB().cfg.sheetRole = role; NS.DB().cfg.sheetTab = tab; NS.ui.refresh()
  end
end
NS.DB().cfg.sheetTab = "over"; NS.DB().cfg.sheetRole = "auto"
""", ns)
errs = list(L.eval("__sheetErr").values())
check("stat sheet: every tab and role draws", not errs, "; ".join(errs)[:600])
check("stat sheet frame exists", bool(L.eval("_G.BulwarkStatSheet")), "")

# 4d. stat weights: defaults match the build's ranks, edits re-rank, strings round-trip
r = L.execute("""local NS = ...
local W, I = NS.W, NS.I
W.setCaps(false)
local same, total = 0, 0
for _, g in ipairs({"ehp", "threat", "ret", "holy", "avoid"}) do
  for _, slot in ipairs({"head", "chest", "finger", "trinket", "shield"}) do
    for _, e in ipairs(W.top(g, slot)) do
      total = total + 1
      if I[e.key].r and I[e.key].r[g] == e.n then same = same + 1 end
    end
  end
end
NS.DB().weights = {}
local before = W.top("custom", "head")[1].key
W.set("custom", "st", 0); W.set("custom", "sp", 50)
local after = W.top("custom", "head")[1]
local spTop = (I[after.key].st.sp or 0) > 0
local s1 = W.export("custom")
W.reset("custom")
local ok1 = W.import("custom", s1)
local roundtrip = W.export("custom") == s1
local ok2, msg2 = W.import("custom", '( Pawn: v1: "Test": Stamina=1, HitRating=2, CritRating=1, Foo=3 )')
local w = W.get("custom")
local pawn = ok2 and w.st == 1 and w.hi == 20 and w.cr == 14 and msg2:find("Foo") ~= nil
local bad = W.import("custom", "hello")
W.reset("custom")
W.setCaps(true)
-- caps: 1% hit is worth the hit weight below the cap and nothing at it; expertise halves past 6.5% for tanks
local it = {st = {hi = 1, ex = 1, df = 10}}
local low = {hit = 2, shit = 2, ex = 2, def = 400, hitCap = 8, target = 440}
local high = {hit = 8, shit = 8, ex = 7, def = 445, hitCap = 8, target = 440}
local half = {hit = 7.5, shit = 7.5, ex = 2, def = 400, hitCap = 8, target = 440}
local w = W.get("threat")
local capsOk = math.abs(W.score(it, "threat", low) - W.score(it, "threat", high) - (w.hi + (w.ex - w.ex2) + 10 * (w.df - (w.dfx or 0)))) < 1e-6
  and math.abs(W.score(it, "threat", low) - W.score(it, "threat", half) - w.hi / 2) < 1e-6
  and W.score({st = {hi = 1}}, "shock", {hit = 8, shit = 3, ex = 0, def = 300, hitCap = 8, target = 440}) > 0
NS.__capsOk = capsOk
return same, total, spTop, before ~= after.key, ok1 and roundtrip, pawn, not bad, W.edited("custom")
""", ns)
same, total, spTop, moved, rt, pawn, rejects, still = r
check("weights: defaults give the build's ranks", total > 0 and same / total > 0.9, f"{same}/{total}")
check("weights: an edit re-ranks items", spTop and moved, f"{spTop} {moved}")
check("weights: export and import round-trip", rt, "")
check("weights: Pawn strings scale ratings to percent", pawn, "")
check("weights: junk strings are refused, reset clears edits", rejects and not still, "")
check("weights: hit, expertise and Defense drop at their caps", L.execute("local NS = ...; return NS.__capsOk", ns), "")
L.execute("local NS = ...; NS.ui.open('weights'); NS.weightsPage.sel = 'holy'; NS.weightsPage.draw()", ns)

# 4e. talents: three trees from where talents sit, your spec from points, goals per spec
r = L.execute("""local NS = ...
NS.DB().cfg.spec = nil
local T = NS.talentTree(true)
local names = {}
for i, g in ipairs(T.groups) do names[i] = g.name .. "=" .. g.points end
local S = NS.spec()
local pg = T.groups[2]
names[#names + 1] = "grid" .. pg.cols .. "x" .. pg.rows
local prot = {}
for _, e in ipairs(NS.W.forSpec("protection")) do table.insert(prot, e[1]) end
local ret = {}
for _, e in ipairs(NS.W.forSpec("retribution")) do table.insert(ret, e[1]) end
NS.ui.open("talents")
local page = NS.talentsPage
page.draw()
NS.setSpec(3)
local S3 = NS.spec()
local cur3 = NS.W.current()
NS.setSpec(nil)
NS.DB().cfg.spec = nil
return table.concat(names, ","), S.name, table.concat(prot, ","), table.concat(ret, ","), S3.name, cur3, #T.list
""", ns)
groups, spec, prot, ret, s3, cur3, nnodes = r
check("talents: the game's three trees, in order, on a 2x3 grid", groups == "Holy=5,Protection=17,Retribution=2,grid2x3", groups)
check("talents: spec from the most points", spec == "Protection", spec)
check("goals per spec: Protection has DPS, EHP, Threat, Avoid, 440 Defense", prot == "dungeon,ehp,threat,avoid,custom", prot)
check("goals per spec: Retribution has its DPS goals and Custom", ret == "ret,retshock,custom", ret)
check("picking a spec switches its goals", s3 == "Retribution" and cur3 == "ret", f"{s3} {cur3}")

# 4e2. specs: Primary and Secondary from the game, saved specs with their own talents and gear, ready to swap
r = L.execute("""local NS = ...
local out = {}
local DB = NS.DB()
-- start clean: the button clicks above made saved specs
DB.cfg.spec = nil; DB.cfg.specSel = nil; DB.specs = {}; DB.specGear = {}; DB.cfg.planOf = nil
NS.talentsDirty = true
local list = NS.specList()
local names = {}
for _, e in ipairs(list) do table.insert(names, e.id .. ":" .. e.name .. "=" .. table.concat(e.pts, "/") .. (e.active and "*" or "")) end
out.list = table.concat(names, ",")
-- the plan belongs to your active spec; picking Secondary gives it its own plan and its tree's goals
local primaryPlan = DB.plan
primaryPlan.head = "16727"; primaryPlan.oh = "12602"
NS.selectSpec("g2")
out.secTree = NS.spec().name
out.secGoal = NS.W.current()
out.secPlanNew = DB.plan ~= primaryPlan
DB.plan.head = "12602"
NS.selectSpec("g1")
out.backHead = DB.plan.head
out.backTree = NS.spec().name
-- a saved copy of Primary: its own ranks; the rules hold (rows need 5 points above, arrows need the talent before at full)
local rec = NS.newSpec(NS.specById("g1"))
out.savedSel = NS.selectedSpecId() == rec.id
out.savedPlanCopied = DB.plan.head == "16727"
local e = NS.selectedSpec()
e.ranks[1] = 4
out.arrowRule = select(2, NS.checkRanks(e.ranks)) or ""
e.ranks[1] = 5
local saveR = {}
for k, v in pairs(e.ranks) do saveR[k] = v end
for k in pairs(e.ranks) do e.ranks[k] = 0 end
e.ranks[5] = 1
out.rowRule = select(2, NS.checkRanks(e.ranks)) or ""
for k in pairs(e.ranks) do e.ranks[k] = saveR[k] end
local GTC = C_Traits.GetTreeCurrencyInfo
C_Traits.GetTreeCurrencyInfo = function() return {{maxQuantity = 20}} end
NS.talentsDirty = true
out.budget = select(2, NS.checkRanks(e.ranks, NS.talentTree(true))) or ""
C_Traits.GetTreeCurrencyInfo = GTC
NS.talentsDirty = true
out.okNow = NS.checkRanks(e.ranks, NS.talentTree(true))
-- clicking talents on the page: a saved spec takes clicks, a game spec doesn't
NS.ui.open("talents")
local page = NS.talentsPage
page.draw()
-- ready to swap: own every piece
DB.owned = {}
local R1 = NS.specReady(NS.selectedSpec())
out.notReady = (not R1.ready) and #R1.missing > 0
for _, key in pairs(DB.plan) do DB.owned[key] = true end
local R2 = NS.specReady(NS.selectedSpec())
out.ownAll = #R2.missing == 0 and R2.have == R2.total and R2.total > 0
out.goal = R2.goal or ""
-- tooltip: the specs whose gear holds an item
local sw = NS.specsWithItem("12602")
local swn = {}
for _, x in ipairs(sw) do table.insert(swn, x.name .. (x.have and "+" or "-")) end
table.sort(swn)
out.tipSpecs = table.concat(swn, ",")
TT.n = 0; TT.lines = {}; __tiplink = "|cff0070dd|Hitem:12602::::::::60:::::|h[Draconian Deflector]|h|r"
GameTooltip.hooks.OnTooltipSetItem(TT)
out.tipLine = false
for _, l in ipairs(TT.lines) do if l:find("Specs") and l:find("Secondary") and l:find("have") then out.tipLine = true end end
-- a gear set from the Equipment Manager fills the spec's gear
local before = DB.plan.oh
DB.plan.oh = nil
for _, f in ipairs(__frames) do
  local t, sc = rawget(f, "t"), rawget(f, "scripts")
  if type(t) == "table" and rawget(t, "text") == "Gear set" and sc and sc.OnClick then sc.OnClick(f) end
end
for _, f in ipairs(__frames) do
  local t, sc = rawget(f, "t"), rawget(f, "scripts")
  if type(t) == "table" and rawget(t, "text") == "Prot" and sc and sc.OnClick then sc.OnClick(f) end
end
out.fromSet = DB.plan.oh == "12602" and DB.plan.head == "16727"
-- deleting the saved spec hands the plan back to your active spec
NS.deleteSpec(rec.id)
out.afterDelete = NS.selectedSpecId()
out.afterDeleteHead = DB.plan.head
-- the old talent plan becomes a saved spec
DB.talentPlan = {[7] = 5, [8] = 2}
local l2 = NS.specList()
out.migrated = l2[#l2].name == "My plan" and l2[#l2].ranks[8] == 2 and DB.talentPlan == nil
NS.deleteSpec(l2[#l2].id)
DB.cfg.specSel = nil
return out
""", ns)
o = {k: r[k] for k in r.keys()}
check("specs: Primary and Secondary read from the game", o["list"] == "g1:Primary=5/17/2*,g2:Secondary=10/0/2", o["list"])
check("specs: picking Secondary picks its tree and goals", o["secTree"] == "Holy" and o["secGoal"] not in ("ehp", "dungeon"), f"{o['secTree']} {o['secGoal']}")
check("specs: each spec keeps its own gear plan", o["secPlanNew"] and o["backHead"] == "16727" and o["backTree"] == "Protection", str(o))
check("specs: Save a copy makes a saved spec with the same gear", o["savedSel"] and o["savedPlanCopied"], str(o))
check("specs: an arrow needs the talent before it at full rank", "full rank" in o["arrowRule"], o["arrowRule"])
check("specs: a row needs 5 points a row above it", "points in Protection above it" in o["rowRule"], o["rowRule"])
check("specs: no more points than you have", "more than your" in o["budget"], o["budget"])
check("specs: a legal spec passes", o["okNow"] is True, str(o["okNow"]))
check("specs: not ready while you're missing gear", o["notReady"], "")
check("specs: owning every piece counts", o["ownAll"], "")
check("specs: a tank spec checks Defense", "Defense" in o["goal"], o["goal"])
check("specs: item tooltip lists the specs that use it", o["tipSpecs"] == "Primary copy+,Primary+,Secondary+", o["tipSpecs"])
check("specs: the item tooltip shows them", o["tipLine"], "")
check("specs: a gear set fills the spec's gear", o["fromSet"], "")
check("specs: deleting a saved spec goes back to the active one", o["afterDelete"] == "g1" and o["afterDeleteHead"] == "16727", f"{o['afterDelete']} {o['afterDeleteHead']}")
check("specs: the old talent plan becomes a saved spec", o["migrated"], "")

# 4e3. layout: no two talents share a spot, every rank sits in its badge, arrows draw
r = L.execute("""local NS = ...
local Obj = getmetatable(CreateFrame("Frame"))
local sp, ss = rawget(Obj, "SetPoint"), rawget(Obj, "SetSize")
Obj.SetPoint = function(self, ...) self.pt = {...} end
Obj.SetSize = function(self, w, h) self.w, self.h = w, h end
NS.DB().cfg.specSel = "g1"
NS.ui.open("talents")
NS.talentsPage.draw()
Obj.SetPoint, Obj.SetSize = sp, ss
local cells, clash, badges, lines = {}, 0, 0, 0
for _, f in ipairs(__frames) do
  local n = rawget(f, "n")
  if type(n) == "table" and n.id and rawget(f, "shown") and rawget(f, "pt") then
    table.insert(cells, f)
    local rk = rawget(f, "rk")
    if rawget(f, "badge") and rk and rawget(rk, "text") then badges = badges + 1 end
  end
end
for i = 1, #cells do for j = i + 1, #cells do
  local a, b = rawget(cells[i], "pt"), rawget(cells[j], "pt")
  local w, h = rawget(cells[i], "w"), rawget(cells[i], "h")
  if a[2] == b[2] and math.abs(a[4] - b[4]) < w and math.abs(a[5] - b[5]) < h then clash = clash + 1 end
end end
for _, f in ipairs(__frames) do
  local ls = rawget(f, "lines")
  if type(ls) == "table" then for _, l in ipairs(ls) do if type(l) == "table" and rawget(l, "shown") ~= false then lines = lines + 1 end end end
end
local side = 0
for _, f in ipairs(__frames) do if rawget(f, "e") ~= nil and rawget(f, "dot") and rawget(f, "shown") then side = side + 1 end end
return #cells, clash, badges, lines, side
""", ns)
ncells, clash, badges, nlines, side = r
check("talents layout: every talent drawn, none on top of another", ncells == 9 and clash == 0, f"{ncells} cells, {clash} clashes")
check("talents layout: ranks in badges", badges == ncells, f"{badges}/{ncells}")
check("talents layout: an arrow from Redoubt to Improved Righteous Fury", nlines >= 1, str(nlines))
check("sidebar: Talents lists Primary, Secondary and New spec", side == 3, str(side))

# 4f. another class: a Warrior's sheet and talents draw, and paper DPS reads both of UnitDamage's numbers
r = L.execute("""local NS = ...
local errs = {}
NS.report = function(w, e) table.insert(errs, tostring(e)) end
local uc = UnitClass
UnitClass = function() return "Warrior", "WARRIOR" end
NS.talentsDirty = true
for _, tab in ipairs({"over", "def", "off", "heal", "gear", "tal"}) do NS.DB().cfg.sheetTab = tab; NS.ui.refresh() end
NS.ui.open("talents")
local wname = NS.spec().name
UnitClass = uc
NS.talentsDirty = true
NS.DB().cfg.sheetTab = "off"; NS.ui.refresh()
local found = false
for _, f in ipairs(__frames) do if f.text and type(f.text) == "string" and f.text:match("^%d+%.%d$") and f ~= nil then found = true end end
NS.DB().cfg.sheetTab = "over"
return #errs, errs[1] or "", wname
""", ns)
nerr, first, wname = r
check("another class: Warrior sheet and talents draw", nerr == 0, first)
snap = L.execute("local NS = ...; local x = NS.sheetSnapshot(); return x.paperDPS, x.durability, x.ilvl, x.wskill", ns)
check("paper DPS from both of UnitDamage's numbers", snap[0] is not None and abs(snap[0] - 79.7) < 0.1, str(snap))
check("durability and item level read in full", snap[1] == 30 and snap[2] == 56.8, str(snap))
check("another class: Warrior trees", wname in ("Arms", "Fury", "Protection"), wname)

# 4f2. class-aware: Show as offers only your class's roles, spec without points follows gear, heals over time count
r = L.execute("""local NS = ...
local errs = {}
NS.report = function(w, e) table.insert(errs, tostring(e)) end
local uc = UnitClass
local NAMES = {PALADIN = "Paladin", WARRIOR = "Warrior", DRUID = "Druid", PRIEST = "Priest", SHAMAN = "Shaman", MAGE = "Mage",
  WARLOCK = "Warlock", ROGUE = "Rogue", HUNTER = "Hunter"}
local tanks = {}
for cls, nm in pairs(NAMES) do
  UnitClass = function() return nm, cls end
  NS.talentsDirty = true
  for _, rl in ipairs({"auto", "tank", "melee", "caster", "healer"}) do
    for _, tab in ipairs({"over", "def", "off", "heal", "gear", "tal"}) do NS.DB().cfg.sheetRole = rl; NS.DB().cfg.sheetTab = tab; NS.ui.refresh() end
  end
  if NS.sheetRole(NS.sheetSnapshot(), "tank") == "tank" then table.insert(tanks, cls) end
end
table.sort(tanks)
local GN = C_Traits.GetNodeInfo
C_Traits.GetNodeInfo = function(...) local i = GN(...); if type(i) == "table" then i.activeRank, i.currentRank, i.ranksPurchased = 0, 0, 0 end return i end
UnitClass = uc; NS.talentsDirty = true
local pal = NS.spec().name
UnitClass = function() return "Mage", "MAGE" end; NS.talentsDirty = true
local mage = NS.spec().role
UnitClass = function() return "Priest", "PRIEST" end; NS.talentsDirty = true
GetSpellBonusHealing = function() return 400 end
local priest, pid = NS.spec().role, NS.spec().id
C_Traits.GetNodeInfo = GN
local GSI, GSD, IPS = C_Spell.GetSpellInfo, C_Spell.GetSpellDescription, IsPlayerSpell
C_Spell.GetSpellInfo = function(n) if n == "Renew" then return {spellID = 139, castTime = 0, iconID = 1} end end
C_Spell.GetSpellDescription = function() return "Heals the target of 45 damage over 15 sec." end
IsPlayerSpell = function() return true end
GetSpellBonusHealing = function() return 100 end
local Obj = getmetatable(CreateFrame("Frame")); local st = Obj.SetText
local seen = {}
Obj.SetText = function(self, t) if type(t) == "string" then table.insert(seen, t) end return st(self, t) end
NS.talentsDirty = true; NS.DB().cfg.sheetRole = "auto"; NS.DB().cfg.sheetTab = "heal"; NS.ui.sheet(); NS.ui.refresh()
Obj.SetText = st
C_Spell.GetSpellInfo, C_Spell.GetSpellDescription, IsPlayerSpell, GetSpellBonusHealing = GSI, GSD, IPS, nil
UnitClass = uc; NS.talentsDirty = true; NS.DB().cfg.sheetTab = "over"; NS.ui.refresh()
return #errs, errs[1] or "", table.concat(tanks, ","), pal, mage, priest, pid, table.concat(seen, "|"):find("145 over 15s") ~= nil
""", ns)
nerr, first, tanks, pal, mage, priest, pid, renew = r
check("every class: every tab and role draws", nerr == 0, first)
check("Show as Tank only for classes that tank", tanks == "DRUID,PALADIN,WARRIOR", tanks)
check("no points: a Paladin with a shield starts on Protection", pal == "Protection", pal)
check("no points: a Mage starts on a caster tree, a Priest in healing gear on a healing tree", mage == "caster" and priest == "healer", f"{mage} {priest}")
check("spec id names the class", pid.startswith("priest_"), pid)
check("healing: a heal over time counts duration / 15 of your healing", renew, "")

# 4g. the stat sheet in the character screen, in place of the game's stats pane, and beside it when that's off
r = L.execute("""local NS = ...
CharacterFrame = CharacterFrame or CreateFrame("Frame", "CharacterFrame")
CharacterStatsPane = CreateFrame("Frame", "CharacterStatsPane", CharacterFrame)
CharacterStatsPane.SetAlpha = function(self, a) self.alpha = a end
CharacterStatsPane.IsVisible = function() return true end
CharacterStatsPane.GetWidth = function() return 340 end
NS.DB().cfg.charSheet = true; NS.DB().cfg.charReplace = true
CharacterFrame:Show()
NS.ui.dock()
local replaced = CharacterStatsPane.alpha == 0 and _G.BulwarkCharacterSheet and _G.BulwarkCharacterSheet:IsShown()
NS.DB().cfg.charReplace = false
NS.ui.dock()
local restored = CharacterStatsPane.alpha == 1
CharacterFrame:Hide(); NS.ui.dock()
return replaced and true or false, restored
""", ns)
check("stat sheet replaces the character screen's stats", r[0], str(r))
check("turning that off gives the game's stats back", r[1], str(r))

# 4h. the strip under the doll shows the goal's top five stats
r = L.execute("""local NS = ...
NS.DB().cfg.spec = nil
NS.W.pick("ehp"); NS.ui.open("char")
local a = NS.ui.strip()
NS.W.pick("custom"); NS.ui.refresh()
local b = NS.ui.strip()
return table.concat(a, ","), table.concat(b, ",")
""", ns)
check("strip: EHP's top stats are Defense and Stamina", set(r[0].split(",")[:2]) == {"STAMINA", "DEFENSE"}, r[0])
check("strip: 440 Defense leads with Defense", r[1].startswith("DEFENSE"), r[1])

# 4i. the Set view: an item set on you, its numbers, and planning it
r = L.execute("""local NS = ...
local errs = {}
NS.report = function(w, e) table.insert(errs, tostring(e)) end
NS.ui.open("char")
for _, f in ipairs(__frames) do local t = rawget(f, "t"); if type(t) == "table" and t.text == "Set" and f.scripts and f.scripts.OnClick then f.scripts.OnClick(f) end end
NS.DB().cfg.viewSet = 1; NS.ui.refresh()
local before = 0
for _ in pairs(NS.DB().plan) do before = before + 1 end
for _, f in ipairs(__frames) do local t = rawget(f, "t"); if type(t) == "table" and t.text == "Plan this set" and f.scripts and f.scripts.OnClick then f.scripts.OnClick(f) end end
local hasSet = false
for _, key in pairs(NS.DB().plan) do if NS.I[key] and NS.I[key].set then hasSet = true end end
return #errs, errs[1] or "", hasSet
""", ns)
check("Set view draws and plans a set", r[0] == 0 and r[2], str(r))
r = L.execute("""local NS = ...
local errs = {}
NS.report = function(w, e) table.insert(errs, tostring(e)) end
NS.DB().cfg.charView = "bis"; NS.W.pick("threat"); NS.ui.open("char"); NS.ui.refresh()
NS.DB().cfg.charView = "top"
return #errs, errs[1] or ""
""", ns)
check("BiS list draws with OneForAll's picks", r[0] == 0, str(r))
r = L.execute("""local NS = ...
local errs = {}
NS.report = function(w, e) table.insert(errs, tostring(e)) end
NS.ui.open("char"); NS.simsFly.frame:Show(); NS.simsFly.draw()
for _, g in ipairs({"ehp", "threat", "ret", "holy", "custom"}) do NS.W.pick(g); NS.simsFly.draw() end
NS.simsFly.frame:Hide()
return #errs, errs[1] or "", NS.D.sims and NS.D.sims.prot and #NS.D.sims.prot.stats or 0
""", ns)
check("Sims tab draws the WoWSims data", r[0] == 0 and r[2] > 10, str(r))

# 5. hidden combat values keep the last reading, no errors
L.execute("issecretvalue = function(v) return v == 'SECRET' end; GetBlockChance = function() return 'SECRET' end; InCombatLockdown = function() return true end; C_Secrets = {}")
L.execute("local ns = ...; ns.refreshAll()", ns)
t = ns.liveStats()
check("secret values: last reading kept", t["block"] is not None and t["stale"], str(t["stale"]))
check("no errors in chat", not errors_in_chat(L), str(errors_in_chat(L)))

# 6. themes and goals
for theme in ("paladin", "naxxramas", "scourge", "undermine"):
    L2, ns2 = boot("{cfg = {theme = '%s', goal = 'holy'}}" % theme)
    check("theme %s builds" % theme, ns2.uiError is None, str(ns2.uiError))
goals = list(L.eval("Bulwark_Data.goalOrder").values())
check("goals in Data.lua", goals[:4] == ["dungeon", "ehp", "threat", "custom"] and "aggr" not in goals, str(goals))

print()
print("%d failed" % len(FAILS) if FAILS else "all passed")
sys.exit(1 if FAILS else 0)
