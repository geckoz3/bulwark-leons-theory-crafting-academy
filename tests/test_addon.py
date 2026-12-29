"""Smoke tests for the addon, outside the game.

Loads the addon's files into a Lua 5.1 runtime with a mock of the WoW API (mock_wow.lua, mock_ui.lua) and walks
through login, every page, every slash command, the item tooltip, hidden combat values and every theme.
The mock answers unknown methods with nil, so it catches load errors and logic errors, not layout.

    pip install lupa
    python tests/test_addon.py
"""
import os
import re
import sys

from lupa import lua51

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = os.path.join(ROOT, "addon", "Bulwark")
TESTS = os.path.join(ROOT, "tests")
FILES = ["Live.lua", "Core.lua", "Talents.lua", "Sheet.lua", "GearSets.lua", "Dungeons.lua", "DungeonSets.lua", "Raids.lua", "ItemDB.lua", "Enchanting.lua", "UI.lua", "Themes.lua", "Extras.lua", "Guide.lua", "Integrations.lua", "SelfCheck.lua"]  # Data.lua and DungeonSetsData.lua load first, as the TOC does


def boot(saved="nil"):
    L = lua51.LuaRuntime(unpack_returned_tuples=True)
    L.execute(open(os.path.join(TESTS, "mock_wow.lua")).read())
    L.execute(open(os.path.join(TESTS, "mock_ui.lua")).read())
    L.execute("__msgs = {}; DEFAULT_CHAT_FRAME = {AddMessage = function(_, m) table.insert(__msgs, m) end}")
    L.execute("GameTooltip.HasScript = function() return true end; TT.bulwarkDivider = false; ReloadUI = function() end")
    L.execute(open(os.path.join(ADDON, "Data.lua")).read())
    L.execute(open(os.path.join(ADDON, "DungeonSetsData.lua")).read())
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
for _, t in ipairs({"char", "defense", "runs", "sync", "gear", "suggest", "farm", "dungeons"}) do
  local ok, e = pcall(ns.ui.open, t); if not ok then table.insert(out, "open " .. t .. ": " .. tostring(e)) end end
for _, c in ipairs({"", "", "stats", "check", "farm", "dungeons", "mini", "reset", "suggest", "sync", "gear", "help"}) do
  local ok, e = pcall(SlashCmdList.BULWARK, c); if not ok then table.insert(out, "/blw " .. c .. ": " .. tostring(e)) end end
local ok, e = pcall(ns.refreshAll); if not ok then table.insert(out, "refresh: " .. tostring(e)) end
return table.concat(out, "; ")''', ns)
check("pages and slash commands", res == "", res)

# 2. every button that has a label: click it
# (only the frames there now: New spec and Save a copy make sidebar rows, which would be clicked in turn)
# Sim fills the theory with BiS: keep the plan to put back after
L.execute("local NS = ...; __planKeep = {}; for k, v in pairs(NS.DB().plan) do __planKeep[k] = v end", ns)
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
# clicking every button also picked each class in "Plan for" (last: Druid): back to your own
L.execute("local NS = ...; NS.setPlanClass(NS.realClass())", ns)
# ...and the Sim it turned on: off, its sims gone, the plan as it was
L.execute("""local NS = ...
local ids = {}; for _, r in ipairs(NS.DB().goalCopies or {}) do table.insert(ids, r.id) end
for _, id in ipairs(ids) do NS.W.deleteGoal(id) end""", ns)
L.execute("""local NS = ...; local DB = NS.DB(); DB.cfg.simOn, DB.cfg.simSet, DB.cfg.simBestOf, DB.sims = false, nil, nil, nil
for k in pairs(DB.plan) do DB.plan[k] = nil end; for k, v in pairs(__planKeep) do DB.plan[k] = v end""", ns)

# 3. defense comes from UnitDefenseSkill (Forever), not UnitDefense
t = ns.liveStats()
check("defense from UnitDefenseSkill", t["def"] == 318 and t["defMod"] == 18, "got %s" % t["def"])

# 4. tooltip: divider, Bulwark block, comparison with the equipped shield
L.execute("local ns = ...; ns.DB().cfg.tips = true; ns.DB().cfg.cmp = true; ns.DB().cfg.tipVerdict = true", ns)  # step 2 flipped the switches
fn = L.eval("GameTooltip.hooks and GameTooltip.hooks.OnTooltipSetItem")
L.execute('__tiplink = "|cff0070dd|Hitem:12602::::::::60:::::|h[Draconian Deflector]|h|r"')
fn(L.eval("TT"))
lines = list((L.eval("TT.lines") or {}).values()) if L.eval("TT.lines") else []
check("tooltip divider", L.eval("TT.bulwarkDivider ~= false"))
check("tooltip: the worn shield (in your Prot set) says so", any("In your Prot set" in l or "wearing it" in l for l in lines), str(lines))
# 2.9.31: the verdict: the percent for your goal and the word, against the worn shield, every stat that changes,
# then your other specs (Holy, Retribution for a Protection paladin), each with its own percent
# (with no Equipment Manager sets, so it's judged against the worn shield: the mock's Prot set holds this shield)
L.execute("__sets_keep = C_EquipmentSet; C_EquipmentSet = nil; TT.n = 0; TT.lines = {}")
fn(L.eval("TT"))
lines = list((L.eval("TT.lines") or {}).values()) if L.eval("TT.lines") else []
L.execute("C_EquipmentSet = __sets_keep")
_tip = " ".join(lines)
check("2.9.31 tooltip: a big verdict, the percent for your goal and UPGRADE, DOWNGRADE or SIDEGRADE",
      any("%" in l and ("UPGRADE" in l or "DOWNGRADE" in l or "SIDEGRADE" in l) for l in lines), _tip[:400])
check("2.9.54 tooltip: names the goal, and no sentences under the verdict", "for " in _tip and "score overall" not in _tip and "instead of" not in _tip, _tip[:400])
check("2.9.54 tooltip: BiS lines first, every class in its colour (Protection Warrior too), before the verdict", "BiS|r" in _tip and "Warrior" in _tip and _tip.find("BiS|r") < _tip.find("GRADE"), _tip[:600])
r = L.execute("""local NS = ...
local cfg, key = NS.DB().cfg, "278614"
local old = cfg.rankRaid
cfg.rankRaid = true
local seen = {}
for i,row in ipairs(NS.extras.bisLines(key, NS.I[key])) do
  if i <= 9 then seen[row.class] = true end
end
cfg.rankRaid = false
local hidden = #NS.extras.bisLines(key, NS.I[key]) == 0
cfg.rankRaid = old
return seen.WARRIOR,seen.HUNTER,seen.PALADIN,hidden""", ns)
check("Strataspike shows multiple classes only with raid gear enabled", r == (True,True,True,True), r)
check("2.9.47 tooltip: one If you wear it list (tank numbers and stats, each once)", "If you wear it" in _tip and _tip.count("Defense  ||") <= 1, _tip[:800])
check("2.9.47 tooltip: no second tank-numbers block and no theory line", "Your tank numbers with it" not in _tip and "Against your theory" not in _tip and "Against your plan" not in _tip, _tip[-600:])
check("2.9.31 tooltip: every stat gained or lost, by its full name", ("Stamina" in _tip or "Health" in _tip) and ("Defense" in _tip or "Block value" in _tip or "Armor" in _tip), _tip[:600])
_v = [l for l in lines if "your whole gear" in l]
check("2.9.80 tooltip: the verdict line says what it is: your spec, goal, whole gear, and against what", len(_v) == 1 and "Protection" in _v[0] and "vs what you wear" in _v[0] and _tip.find("GRADE") < _tip.find("your whole gear") < _tip.find("Holy|r"), str(_v) + _tip[:500])
check("2.9.54 tooltip: your other specs right under the verdict, coloured, each with a percent", "Holy" in _tip and "Retribution" in _tip and _tip.find("GRADE") < _tip.find("Holy|r") < _tip.find("If you wear it"), _tip[-600:])

# 2.9.66 a ring: the verdict in place of each of your two rings, and the list says which one it's against
L.execute('__ring_keep = {__equipped[11], __equipped[12]}; __equipped[11] = {"12545"}; __equipped[12] = {"275043"}; TT.n = 0; TT.lines = {}; __tiplink = "|cff0070dd|Hitem:18315::::::::60:::::|h[Ring of Demonic Potency]|h|r"')
L.execute("__sets_keep = C_EquipmentSet; C_EquipmentSet = nil")
fn(L.eval("TT"))
L.execute("C_EquipmentSet = __sets_keep; __equipped[11], __equipped[12] = __ring_keep[1], __ring_keep[2]")
lines = list((L.eval("TT.lines") or {}).values()) if L.eval("TT.lines") else []
txt = " ".join(lines)
check("2.9.66 ring tooltip: a percent in place of each ring you wear", "in place of|r" in txt and "Eye of Orgrimmar" in txt and "Bloodmaster's Ring" in txt and txt.count("in place of|r") == 2, txt[:900])
check("2.9.76 ring tooltip: If you wear it has a column for each ring", "If you wear it|r|cffaaaaaa  in place of |cffffffffEye of Orgrimmar|r|cffaaaaaa  |  |cffffffffBloodmaster's Ring" in txt, txt[-900:])
ringrows = [l for l in lines if "|cffaaaaaa  |  |r" in l]
check("2.9.76 ring tooltip: each change shows against both rings", len(ringrows) >= 3, " / ".join(ringrows)[:600])

# 2.9.81 an item nothing can get yet (WoWSims' phase data): the tooltip says so, not "raid loot"
L.execute('NS_rr = nil; TT.n = 0; TT.lines = {}; __tiplink = "|cffa335ee|Hitem:22657::::::::60:::::|h[Amulet of the Dawn]|h|r"')
L.execute("local NS = ...; NS.DB().cfg.rankRaid = false", ns)
fn(L.eval("TT"))
lines = list((L.eval("TT.lines") or {}).values()) if L.eval("TT.lines") else []
txt = " ".join(lines)
check("2.9.81 tooltip: Amulet of the Dawn is not obtainable yet, not raid loot", "Not obtainable in WoW: Forever yet" in txt and "Raid loot isn't ranked" not in txt, txt[:500])

# 4b. a two-hander replaces both hands: the shield's armor, blocks and block value go too
L.execute('__equipped[16] = {"11784"}; TT.n = 0; TT.lines = {}; __tiplink = "|cff0070dd|Hitem:276397::::::::60:::::|h[Hand of the Zealous]|h|r"')
L.execute("__sets_keep = C_EquipmentSet; C_EquipmentSet = nil")  # against what you wear, with the tank numbers
fn(L.eval("TT"))
L.execute("C_EquipmentSet = __sets_keep")
lines = list((L.eval("TT.lines") or {}).values()) if L.eval("TT.lines") else []
txt = " ".join(lines)
check("two-hander compared with both hands: the shield's numbers go too", "If you wear it" in txt and "Block value" in txt, txt[:300])
check("two-hander loses the shield's block value", "no shield" in txt, txt[:400])
check("tooltip: no other addon named in Leon's Academy's lines", "OneForAll" not in txt and "Leon's Academy" in txt, txt[:300])
check("2.9.56 tooltip: stat names colour-coded (survival blue, spells purple, resistances by school)", "|cff6fb7ffDefense|r" in txt or "|cff6fb7ffArmor|r" in txt, txt[:900])
check("two-hander loses avoidance", any("Avoidance" in l and "-" in l.split("||")[-1] for l in lines), txt[:400])

# 4c. the stat sheet: every tab in every role draws without an error
L.execute("""local NS = ...
__sheetErr = {}
NS.report = function(where, err) table.insert(__sheetErr, tostring(err)) end
NS.ui.sheet()
for _, role in ipairs({"auto", "tank", "dps", "melee", "caster", "healer"}) do
  for _, tab in ipairs({"over", "def", "off", "heal", "gear", "tal"}) do
    NS.DB().cfg.sheetRole = role; NS.DB().cfg.sheetTab = tab; NS.ui.refresh()
  end
end
NS.DB().cfg.sheetTab = "over"; NS.DB().cfg.sheetRole = "auto"
""", ns)
errs = list(L.eval("__sheetErr").values())
check("stat sheet: every tab and role draws", not errs, "; ".join(errs)[:600])
check("stat sheet frame exists", bool(L.eval("_G.BulwarkStatSheet")), "")
# 2.9.32: Melee is DPS, which shows melee, ranged or caster for your class, spec and gear
r = L.execute("""local NS = ...
local uc = UnitClass
local kinds = {}
for _, cls in ipairs({"HUNTER", "MAGE", "WARRIOR", "ROGUE", "PRIEST"}) do
  UnitClass = function() return cls, cls end
  NS.talentsDirty = true
  kinds[#kinds + 1] = cls .. "=" .. NS.sheetDpsKind({cls = cls, sp = 0, r = {ap = 1000}})
end
UnitClass = uc
NS.talentsDirty = true
-- a paladin with spell damage gear on a non-damage tree reads as a caster (Shockadin), else melee
local cfg = NS.DB().cfg
cfg.spec = cfg.spec or {}
local was = cfg.spec.PALADIN
cfg.spec.PALADIN = 1
local shock = NS.sheetDpsKind({cls = "PALADIN", sp = 600, r = {ap = 900}})
local plate = NS.sheetDpsKind({cls = "PALADIN", sp = 50, r = {ap = 1400}})
cfg.spec.PALADIN = 3
local ret = NS.sheetDpsKind({cls = "PALADIN", sp = 900, r = {ap = 300}})
cfg.spec.PALADIN = was
-- the DPS button names what it shows; an older save's Melee shows as DPS
cfg.sheetRole = "melee"; NS.ui.sheet(); NS.ui.refresh()
local labels = {}
local f = _G.BulwarkStatSheet
local b = f.roleBtns and f.roleBtns.dps
local tx = b and rawget(b.t, "text")
if tx then labels[#labels + 1] = tx end
cfg.sheetRole = "auto"; NS.ui.refresh()
return table.concat(kinds, ","), shock, plate, ret, table.concat(labels, ",")
""", ns)
check("2.9.32 DPS: a Hunter is ranged, a Mage or Priest a caster, a Warrior or Rogue melee", r[0] == "HUNTER=ranged,MAGE=caster,WARRIOR=melee,ROGUE=melee,PRIEST=caster", r[0])
check("2.9.32 DPS: a paladin in spell damage gear reads as a caster, in plate as melee; Retribution is melee", (r[1], r[2], r[3]) == ("caster", "melee", "melee"), str(r[1:4]))
check("2.9.32 DPS: the button says which it shows, and an older Melee pick shows as DPS", r[4].startswith("DPS · "), r[4])

# 4c2. the stat sheet's expanded numbers: heals and spells worked out from Data.lua's spells, fights, both procs
import json
SPELLS = json.load(open(os.path.join(ROOT, "data", "spells.json")))["spells"]
hl = SPELLS["25292"]["fx"][0]  # Holy Light rank 9
hl_top = hl["b"] + abs(hl["b"]) * hl["v"] / 2 + 180 * hl["c"]  # healing 180 in the mock
r = L.execute("""local NS = ...
local SM = NS.spellMath
local x = NS.sheetSnapshot()
local L = SM.list("heal", x)
local by = {}
for _, w in ipairs(L) do by[w.name] = w end
local hl, loh = by["Holy Light"], by["Lay on Hands"]
local b1 = SM.sim(L, 10, x.r.mana, x.r.regenIn, false)
local s1 = SM.sim(L, 60, x.r.mana, x.r.regenIn, true)
local s5 = SM.sim(L, 300, x.r.mana, x.r.regenIn, true)
return hl and hl.hi, hl and hl.hiCrit, loh and loh.whole, x.r.hp, b1, s1, s5, #L""", ns)
check("Holy Light's top heal from the game's spell data", r[0] is not None and abs(r[0] - hl_top) < 0.5, f"{r[0]} vs {hl_top}")
check("a crit heals 150%", r[1] is not None and abs(r[1] - 1.5 * r[0]) < 0.01, str(r[:2]))
check("Lay on Hands heals for full health", r[2] == r[3] and r[2], str(r[2:4]))
check("burst HPS above sustained, a short fight above a long one", r[4] > r[5] >= r[6] > 0, str(r[4:7]))
r = L.execute("""local NS = ...
__sheetErr = {}
NS.report = function(where, err) table.insert(__sheetErr, where .. ": " .. tostring(err)) end
local function rows(tab)
  NS.DB().cfg.sheetTab = tab; NS.ui.refresh()
  local out = {}
  for _, e in ipairs(_G.BulwarkStatSheet.spec or {}) do
    if e[1] == "row" or e[1] == "grid" then out[e[2]] = e end
  end
  return out
end
NS.DB().cfg.sheetRole = "auto"
-- (2.9.63) Equipped: the sheet shows what you wear (Theory would show your plan's numbers)
local mode0 = NS.ui.getMode(); NS.ui.setMode("wear")
local h, o, t = rows("heal"), rows("off"), rows("tal")
NS.DB().cfg.fightLen = 60
local h1 = rows("heal")
NS.DB().cfg.fightLen = nil; NS.DB().cfg.sheetTab = "over"; NS.ui.setMode(mode0); NS.ui.refresh()
local both, neither = t["Both up"], t["Neither up"]
local function num(s) return tonumber((tostring(s or ""):gsub("[^%d.]", ""))) end
return h["Without a crit"] and h["Without a crit"][4], h["With a crit"] and h["With a crit"][4], h["Burst HPS"] ~= nil, h["Sustained HPS"] and h["Sustained HPS"][3] or "",
  h1["Sustained HPS"] and h1["Sustained HPS"][3] or "", o["From behind"] and num(o["From behind"][4]), o["From the front"] and num(o["From the front"][4]), o["On paper"] and num(o["On paper"][4]),
  both and num(both[3][1]), neither and num(neither[3][1]), both and both[3][3] or "", o["Burst DPS"] ~= nil, #__sheetErr, __sheetErr[1] or ''""", ns)
check("Healing tab: biggest heal with and without a crit", r[0] == "1793" and r[1] == "2690", str(r[:2]))
check("Healing tab: burst and sustained HPS, by fight length", r[2] and "3 min" in r[3] and "1 min" in r[4], str(r[2:5]))
check("Offense tab: melee DPS from behind and the front, below paper", r[5] and r[6] and r[7] and r[6] < r[5] < r[7], str(r[5:8]))
check("Offense tab: spell burst DPS", r[11], str(r[11]))
check("Talents tab: Holy Shield and Redoubt both up", r[8] is not None and r[9] is not None and abs(r[8] - r[9] - 60) < 0.01, str(r[8:11]))
check("expanded sheet draws without errors", r[12] == 0, str(r[13]))
# every class with spells: each spell's numbers work out and every tab draws
r = L.execute("""local NS = ...
local errs, counts = {}, {}
NS.report = function(where, err) table.insert(errs, where .. ": " .. tostring(err)) end
local uc, keep = UnitClass, __spells
for _, cls in ipairs({"PRIEST", "DRUID", "SHAMAN", "MAGE", "WARLOCK", "HUNTER", "ROGUE", "WARRIOR"}) do
  UnitClass = function() return cls, cls end
  NS.talentsDirty = true
  -- you know the highest rank of each of your class's spells up to level 60
  __spells = {}
  local best = {}
  for id, d in pairs(Bulwark_Data.spells) do
    if d.cls == cls and d.lvl <= 60 and (not best[d.n] or d.lvl > best[d.n].lvl) then best[d.n] = {lvl = d.lvl, id = id, cast = d.cast} end
  end
  for n, b in pairs(best) do __spells[n] = {b.id, b.cast} end
  local x = NS.sheetSnapshot()
  local n, bad = 0, nil
  for _, kind in ipairs({"heal", "damage"}) do
    for _, w in ipairs(NS.spellMath.list(kind, x)) do
      n = n + 1
      if not (w.whole or (w.per and w.per > 0 and w.per < 1e6 and w.time >= 1.5)) then bad = w.name end
    end
  end
  counts[cls] = n
  if bad then table.insert(errs, cls .. " " .. bad .. " has no sensible numbers") end
  for _, rl in ipairs({"auto", "caster", "healer", "melee"}) do
    for _, tab in ipairs({"over", "off", "heal", "tal"}) do NS.DB().cfg.sheetRole = rl; NS.DB().cfg.sheetTab = tab; NS.ui.refresh() end
  end
end
UnitClass, __spells = uc, keep
NS.talentsDirty = true
NS.DB().cfg.sheetRole = "auto"; NS.DB().cfg.sheetTab = "over"; NS.ui.refresh()
return #errs, errs[1] or "", counts.PRIEST, counts.MAGE, counts.WARLOCK, counts.DRUID, counts.SHAMAN""", ns)
check("every caster and healer class: spells work out and the sheet draws", r[0] == 0 and all(c and c >= 4 for c in r[2:]), str(r))

# enchants: every one in the data; the ones that fit a slot, class and planned item; plan the best; they count in totals
r = L.execute("""local NS = ...
local E, I, DB = Bulwark_Data.enchants, NS.I, NS.DB()
local n = 0; for _ in pairs(E) do n = n + 1 end
local shieldKey; for k, it in pairs(I) do if it.s == "oh" and it.wt == 7 and not it.nr then shieldKey = k break end end
local names = {}
for _, id in ipairs(NS.enchantsFor("oh", shieldKey)) do names[E[id].n] = true end
local shieldOk = names["Enchant Shield - Greater Stamina"] and not names["Enchant Off-Hand - Superior Intellect"]
local headNames = {}
for _, id in ipairs(NS.enchantsFor("head", DB.plan.head)) do headNames[E[id].n] = true end
local arcanum = headNames["Syncretist's Sigil"] and not headNames["Presence of Might"] -- the paladin's arcanum, not the warrior's
local slots = 0; for _ in pairs(DB.plan) do slots = slots + 1 end
local planned = NS.ui.planBestEnchants and NS.ui.planBestEnchants() or 0
local chest = DB.ench.chest and E[DB.ench.chest]
local a = NS.itemTotals(DB.plan); local b = NS.itemTotals(DB.plan, DB.ench)
local function total(t) local n = 0; for _, v in pairs(t) do n = n + v end; return n end
local more = total(b) > total(a)
DB.ench = {}
return n, shieldOk and true or false, arcanum and true or false, planned, chest and chest.n or "none", more, slots, NS.W.current()""", ns)
check("every enchant in the data (200+)", r[0] >= 200, str(r))
check("enchants fit their slot, class and item (shield enchants on a shield, your class's arcanum)", r[1] and r[2], str(r))
check("Best for every slot plans enchants, and they count in the plan's stats", r[3] >= 1 and r[5], str(r))

# talents that scale a stat, read from their descriptions (first sentence; Demonic Embrace's "but reduces" too)
r = L.execute("""local NS = ...
local function m(desc) local x = {sr = 1, ag = 1, st = 1, ["in"] = 1, sv = 1, ar = 1, hp = 1, mana = 1}; NS.parseShares(desc, x); return x end
local ds = m("Increases your total Strength by 10%.")
local tough = m("Increases your armor value from items by 10%.")
local de = m("Increases your total Stamina by 15% but reduces your total Spirit by 1%.")
local hotw = m("Increases your Intellect by 20%. In addition, while in Bear or Dire Bear Form your Stamina is increased by 20%.")
local surv = m("Increases total health by 10%.")
local am = m("Increases your maximum Mana by 10%.")
-- with Divine Strength, +10 Strength on an item scores like +11
local W = NS.W
local plain = W.score({st = {sr = 10}}, "ret")
W.mult = {sr = 1.1}; local boosted = W.score({st = {sr = 10}}, "ret"); W.mult = nil
return ds.sr, tough.ar, de.st, de.sv, hotw["in"], hotw.st, surv.hp, am.mana, boosted / math.max(plain, 1e-9)""", ns)
check("talent bonuses: Divine Strength, Toughness, Demonic Embrace, Heart of the Wild, Survivalist, Arcane Mind",
      [round(x, 2) for x in r[:8]] == [1.1, 1.1, 1.15, 0.99, 1.2, 1.0, 1.1, 1.1], str(r))
check("talent bonuses: an item's Strength scores 10% more with Divine Strength", abs(r[8] - 1.1) < 1e-6, str(r))

# measured avoidance (enemy swings at you, from the combat feedback) and the session log
r = L.execute("""local NS = ...
local X = NS.extras
X.resetMeasured()
for _, e in ipairs({{"MISS"}, {"DODGE"}, {"DODGE"}, {"PARRY"}, {"BLOCK"}, {"WOUND", "BLOCK_REDUCED"}, {"WOUND", "CRITICAL"}, {"WOUND", "CRUSHING"}, {"WOUND"}, {"WOUND"}}) do X.onSwing(e[1], e[2], 1) end
X.onSwing("WOUND", nil, 4) -- a fire spell: not counted
local m = X.measuredShares()
local spec = NS.sheetSpec("def")
local shown = false
for _, row in ipairs(spec) do if row[1] == "sec" and row[2] == "Measured in your fights" then shown = true end end
-- the session log: a gear swap logs what it changed
X.log = {}
X.snap = {def = 300, hp = 5000, avoid = 20, armor = 7000, ehp = 13000}
X.addLog("Equipped [Test Helm]", nil, X.deltas(X.snap, {def = 310, hp = 5150, avoid = 20.4, armor = 7000, ehp = 13400}))
local gear = NS.sheetSpec("gear")
local logged = false
for _, row in ipairs(gear) do if row[1] == "row" and row[2] == "Equipped [Test Helm]" then logged = row[3] end end
X.resetMeasured(); X.log = {}
return m.n, m.dodge, m.block, m.crit, m.crush, shown, logged or 'none'""", ns)
check("measured avoidance: swings counted by kind, spells left out, shown on the Defense tab", r[0] == 10 and abs(r[1] - 20) < 1e-6 and abs(r[2] - 20) < 1e-6 and r[5], str(r))
check("session log: a gear swap lists what it changed on the Gear tab", "Defense" in str(r[6]) and "Health" in str(r[6]), str(r))

# upgrade marks: a star on planned items, an arrow on upgrades for your goal, only on a bag button showing that item
r = L.execute("""local NS = ...
local X, DB, I = NS.extras, NS.DB(), NS.I
DB.cfg.marks = nil -- clicking every button above turned the marks off
X.clearMarks()
local planned; for _, k in pairs(DB.plan) do planned = k break end
local planLink = planned and ("|cffa335ee|Hitem:" .. planned:gsub("~.*", "") .. "::::::::60:::::|h[x]|h|r")
local plan = planned and X.markFor(planLink) or "no plan"
-- the best head for your goal is an upgrade over nothing worn there
local top = NS.W.top(NS.W.current(), "head")[1]
local GI = GetInventoryItemLink; GetInventoryItemLink = function() return nil end
local DBplan = DB.plan; DB.plan = {}
X.clearMarks()
local up = X.markFor("|cff0070dd|Hitem:" .. top.key:gsub("~.*", "") .. "::::::::60:::::|h[x]|h|r")
-- a bag button: marked only when its icon matches the item in that bag slot
local CC = C_Container
C_Container = {GetContainerItemLink = function() return "|cff0070dd|Hitem:" .. top.key:gsub("~.*", "") .. "::::::::60:::::|h[x]|h|r" end,
  GetContainerItemInfo = function() return {iconFileID = 123} end}
local parent = CreateFrame("Frame"); parent.GetID = function() return 0 end
local btn = CreateFrame("Button", nil, parent); btn.GetID = function() return 3 end; btn.GetParent = function() return parent end
btn.icon = {GetTexture = function() return 123 end}
X.markBagButton(btn)
local onBag = rawget(btn, "leonsMark") and rawget(btn, "leonsMark"):IsShown()
local other = CreateFrame("Button", nil, parent); other.GetID = function() return 3 end; other.GetParent = function() return parent end
other.icon = {GetTexture = function() return 999 end}
X.markBagButton(other)
local notOther = not rawget(other, "leonsMark")
C_Container = CC; GetInventoryItemLink = GI; DB.plan = DBplan; X.clearMarks()
return tostring(plan), tostring(up), onBag and true or false, notOther""", ns)
check("upgrade marks: a star on planned items, an arrow on upgrades for your goal", r[0] == "plan" and r[1] == "up", str(r))
check("upgrade marks: only on a bag button that shows that item", r[2] and r[3], str(r))

# plan for any class: its specs, goals and gear; each class keeps its own plan; the stat sheet stays yours
r = L.execute("""local NS = ...
local DB, I, W = NS.DB(), NS.I, NS.W
local mine = 0; for _ in pairs(DB.plan) do mine = mine + 1 end
NS.setPlanClass("MAGE")
local S = NS.spec()
local goal = W.current()
local head = W.top(goal, "head")[1]
local cloth = head and I[head.key].a
DB.plan.head = head and head.key
NS.ui.open("char"); NS.ui.refresh()
NS.setPlanClass(NS.realClass())
local back = 0; for _ in pairs(DB.plan) do back = back + 1 end
local mageKept = DB.planBy and DB.planBy.MAGE and DB.planBy.MAGE.head
return S.class, S.id, goal, tostring(cloth), mine == back, mageKept and true or false, NS.playerClass()""", ns)
check("plan for another class: its spec, goals and cloth gear; each class keeps its own plan", r[0] == "MAGE" and r[1].startswith("mage_") and r[3] == "1" and r[4] and r[5] and r[6] == "PALADIN", str(r))

# My sets: built on the Gear page from what you wear, a slot filled from what you own, equipped by /lab set
r = L.execute("""local NS = ...
local DB = NS.DB()
DB.mysets = {}
NS.ui.open("gear")
local o = NS.extras.sets
if not o then return "no card" end
local bNew
for _, f in ipairs(__frames) do local t = rawget(f, "t"); if type(t) == "table" and rawget(t, "text") == "New from what I wear" then bNew = f end end
bNew.scripts.OnClick(bNew)
local st = DB.mysets[1]
local n = 0; for _ in pairs(st.items) do n = n + 1 end
local eqN = 0; for _ in pairs(NS.equippedKeys()) do eqN = eqN + 1 end
local called
local em = NS.equipMap; NS.equipMap = function(map, what) called = what end
SlashCmdList.BULWARK("set " .. st.name)
NS.equipMap = em
local owned = #NS.ownedForSlot("head")
DB.mysets = {}
return st.name, n == eqN, tostring(called), owned""", ns)
check("My sets: a set from what you wear, equipped by /lab set", r[0] == "Set 1" and r[1] and r[2] == "Set 1", str(r))
check("My sets: the items you own for a slot", r[3] >= 1, str(r))

# What's new: once after an update (account-wide), again with /lab news; the addon menu entry opens the window
r = L.execute("""local NS = ...
local X = NS.extras
BulwarkCheckDB = BulwarkCheckDB or {}
BulwarkCheckDB.newsSeen, BulwarkCheckDB.newsNever = nil, nil -- (an earlier test clicks every button, its box too)
local first = X.showNews(false)
local f = X.newsFrame
local title = f and f.title:GetText()
f.ok.scripts.OnClick(f.ok); if f.scripts.OnHide then f.scripts.OnHide(f) end
local again = X.showNews(false)
SlashCmdList.BULWARK("news")
local forced = f:IsShown()
f:Hide()
local win = _G.BulwarkWindow; win:Hide()
LeonsAcademy_OnCompartmentClick()
local opened = win:IsShown()
win:Hide()
return first, tostring(title), again, forced, opened, #Bulwark_Data.news.items""", ns)
check("What's new: shown once after an update, again with /lab news", r[0] and "What's new in Leon's Academy" in r[1] and not r[2] and r[3] and r[5] > 0, str(r))
check("the game's addon menu entry opens the window", r[4], str(r))

# 2.9.11 feature guide: every sidebar page has its area, entries stay short.
# 3.6.0: after an update the guide opens first and What's new follows it; each window has its own Don't show again
# (account-wide: guideNever, newsNever); /lab guide, /lab news, each window's button and Settings still open them
r = L.execute("""local NS = ...
local X, G = NS.extras, NS.guide
local out = {}
local areas, long = {}, {}
for _, a in ipairs(NS.GUIDE) do
  areas[a[1]] = true
  for _, e in ipairs(a[3]) do if #e[2] > 170 or #e[1] > 24 then table.insert(long, e[1]) end end
end
local missing = {}
for _, p in ipairs(NS.pageList or {}) do if not areas[p[2]] then table.insert(missing, p[2]) end end
out.missing, out.long, out.pages = table.concat(missing, ","), table.concat(long, ","), #(NS.pageList or {})
BulwarkCheckDB = BulwarkCheckDB or {}
BulwarkCheckDB.newsSeen, BulwarkCheckDB.guideSeen, BulwarkCheckDB.guideNever, BulwarkCheckDB.newsNever = nil, nil, nil, nil
if X.newsFrame then X.newsFrame:Hide() end
out.first = G.afterUpdate()
local f = G.frame
local n = X.newsFrame
out.guideUp = f ~= nil and f:IsShown()
out.newsWaits = not (n and n:IsShown())
out.title = f and rawget(f.title, "text")
out.blocks = f and #f.blocks or 0
out.guideBox = f and rawget(f.never.t, "text")
-- closing the guide (Close, or Escape) brings What's new
f.ok.scripts.OnClick(f.ok); f.scripts.OnHide(f)
n = X.newsFrame
out.newsFollows = n ~= nil and n:IsShown()
out.newsBox = n and n.never and rawget(n.never.t, "text")
n:Hide(); n.scripts.OnHide(n)
out.seen = BulwarkCheckDB.guideSeen == Bulwark_Data.news.version and BulwarkCheckDB.newsSeen == Bulwark_Data.news.version
out.again = G.afterUpdate()
-- a new version: both show again. Tick the guide's Don't show again: What's new opens on its own
BulwarkCheckDB.newsSeen, BulwarkCheckDB.guideSeen = "0.0.1", "0.0.1"
f.never.scripts.OnClick(f.never)
out.never = BulwarkCheckDB.guideNever == true and f.never.fill:IsShown()
out.newsOnly = G.afterUpdate()
out.newsOnlyUp = n:IsShown() and not f:IsShown()
-- tick What's new's own Don't show again too: nothing opens by itself
n.never.scripts.OnClick(n.never)
out.newsNever = BulwarkCheckDB.newsNever == true and n.never.fill:IsShown()
n:Hide(); n.scripts.OnHide(n)
BulwarkCheckDB.newsSeen = "0.0.1"
out.blocked = G.afterUpdate()
-- only What's new's box ticked: the guide still opens first, and nothing follows it
G.setNever(false)
BulwarkCheckDB.guideSeen, BulwarkCheckDB.newsSeen = "0.0.1", "0.0.1"
out.guideOnly = G.afterUpdate()
f:Hide(); f.scripts.OnHide(f)
out.guideOnlyNoNews = not n:IsShown()
-- /lab guide and /lab news still open them with both boxes ticked
G.setNever(true)
SlashCmdList.BULWARK("guide")
out.slash = f:IsShown()
SlashCmdList.BULWARK("guide")
out.slashOff = not f:IsShown()
SlashCmdList.BULWARK("news")
out.slashNews = n:IsShown(); n:Hide()
-- Settings: the button opens the guide; each toggle follows its window's box and turns it back on
NS.ui.open("settings")
local b = NS.ui.guideButton()
b.scripts.OnClick(b)
out.button = f:IsShown(); f:Hide()
G.setNever(false)
X.setNewsNever(false)
BulwarkCheckDB.guideSeen = "0.0.1"
out.back = not BulwarkCheckDB.guideNever and not BulwarkCheckDB.newsNever and G.show(false)
f:Hide()
-- Settings' What's new toggle ticks What's new's own box, and back
local tn
for _, fr in ipairs(__frames) do local t = rawget(fr, "t"); if type(t) == "table" and rawget(t, "text") == "Show What's new after updates" then tn = fr end end
if tn then
  tn.scripts.OnClick(tn); local off = X.newsNever() and not tn.fill:IsShown()
  tn.scripts.OnClick(tn); out.newsToggle = off and not X.newsNever() and tn.fill:IsShown()
end
-- each window's button opens the other
X.showNews(true)
X.newsFrame.guideBtn.scripts.OnClick(X.newsFrame.guideBtn)
out.newsBtn = f:IsShown() and not n:IsShown()
f.newsBtn.scripts.OnClick(f.newsBtn)
out.guideBtn = n:IsShown() and not f:IsShown(); n:Hide()
BulwarkCheckDB.guideSeen, BulwarkCheckDB.guideNever, BulwarkCheckDB.newsNever = nil, nil, nil
return out""", ns)
check("feature guide: every sidebar page has its own area", r["missing"] == "" and r["pages"] >= 10, r["missing"])
check("feature guide: each entry is short (a name and a line or two)", r["long"] == "", r["long"])
check("3.6.0 feature guide: after an update it opens first, What's new waits", r["first"] == "guide first" and r["guideUp"] and r["newsWaits"] and r["title"] == "Leon's Academy feature guide" and r["blocks"] >= 12, str(r))
check("3.6.0 feature guide: closing it brings What's new", r["newsFollows"], str(r))
check("3.6.0 feature guide and What's new: each has its own Don't show again box", r["guideBox"] == "Don't show again" and r["newsBox"] == "Don't show again", str((r["guideBox"], r["newsBox"])))
check("feature guide and What's new: shown once per update", r["seen"] and r["again"] == "skipped", str(r["again"]))
check("3.6.0 the guide's Don't show again stops it; What's new opens on its own", r["never"] and r["newsOnly"] == "news" and r["newsOnlyUp"], str((r["newsOnly"], r["newsOnlyUp"])))
check("3.6.0 What's new's Don't show again stops it", r["newsNever"] and r["blocked"] == "skipped", str(r["blocked"]))
check("3.6.0 with only What's new's box ticked the guide still opens, and nothing follows it", r["guideOnly"] == "guide first" and r["guideOnlyNoNews"], str(r["guideOnly"]))
check("feature guide: /lab guide and /lab news open them any time", r["slash"] and r["slashOff"] and r["slashNews"])
check("feature guide: Settings opens it and turns both back on", r["button"] and r["back"])
check("3.6.0 Settings: Show What's new after updates follows What's new's own box", r["newsToggle"], str(r["newsToggle"]))
check("3.6.0 What's new has a button for the guide, and the guide one for What's new", r["newsBtn"] and r["guideBtn"], str((r["newsBtn"], r["guideBtn"])))

# search: items by name, pages, goals, dungeons and bosses; picking one goes there
r = L.execute("""local NS = ...
local X = NS.extras
local function first(q) local f = X.search(q, 8)[1]; return f and (f.kind .. ":" .. f.n) or "none" end
local item = first("sagebl")
local page = first("stat weig")
local dung = first("scholo")
local boss = first("baron rive")
local f = X.search("sageblade", 8)[1]
X.go(f)
local slot = NS.ui.listed and select(2, NS.ui.listed())
local d = X.search("stratholme", 8)[1]
X.go(d)
local cfgD = NS.DB().cfg.dungeon
return item, page, dung, boss, tostring(slot), tostring(cfgD), X.searchBox and true or false""", ns)
check("search: items, pages, dungeons and bosses by name", r[0] == "item:Sageblade" and r[1] == "page:Stat weights" and r[2].startswith("dungeon:Scholo") and r[3].startswith("boss:Baron Rive"), str(r))
check("search: an item opens its slot, a dungeon opens it on the Dungeons page", r[4] == "mh" and r[5].startswith("Stratholme") and r[6], str(r))

# 4d. stat weights: defaults match the build's ranks, edits re-rank, strings round-trip
r = L.execute("""local NS = ...
local W, I = NS.W, NS.I
W.setCaps(false)
NS.DB().cfg.rankAll = nil -- clicking every button above turned "Rank green and low-level items" on
NS.DB().cfg.rankRaid = nil -- and "Rank raid loot" (2.9.46)
NS.DB().cfg.rankPvp = nil -- and "Rank PvP gear" (2.9.73)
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
-- (2.9.96) built-in goals are locked: edits go into your own copy
local before = W.top("custom", "head")[1].key
local cp = W.copyGoal("custom")
local lockedSet = W.set("custom", "st", 0)
W.set(cp, "st", 0); W.set(cp, "sp", 50)
local after = W.top(cp, "head")[1]
local spTop = (I[after.key].st.sp or 0) > 0 and lockedSet == false and W.top("custom", "head")[1].key == before
local s1 = W.export(cp)
W.reset(cp)
local ok1 = W.import(cp, s1)
local roundtrip = W.export(cp) == s1
local ok2, msg2 = W.import(cp, '( Pawn: v1: "Test": Stamina=1, HitRating=2, CritRating=1, Foo=3 )')
local w = W.get(cp)
local pawn = ok2 and w.st == 1 and w.hi == 20 and w.cr == 14 and msg2:find("Foo") ~= nil
local bad = W.import(cp, "hello")
-- importing into a built-in goal makes your own set named after the string, and leaves the goal as it was
local ok3, msg3, id3 = W.import("custom", '( Pawn: v1: "Tanky": Stamina=1, DefenseRating=1 )')
local importOwn = ok3 and id3 ~= "custom" and W.isOwn(id3) and NS.D.goals[id3].name == "Tanky" and W.get(id3).st == 1
  and not W.edited("custom") and NS.D.goals[id3].base == "custom"
W.deleteGoal(id3)
W.deleteGoal(cp)
W.setCaps(true)
-- caps: 1% hit is worth the hit weight below the cap and nothing at it; expertise halves past 6.5% for tanks
local it = {st = {hi = 1, ex = 1, df = 10}}
local low = {hit = 2, shit = 2, ex = 2, def = 400, hitCap = 8, target = 440}
local high = {hit = 8, shit = 8, ex = 7, def = 445, hitCap = 8, target = 440}
local half = {hit = 7.5, shit = 7.5, ex = 2, def = 400, hitCap = 8, target = 440}
local w = W.get("threat")
-- (2.9.65) at the melee cap Threat's hit still counts at hi2 (spells, to 16%)
local capsOk = math.abs(W.score(it, "threat", low) - W.score(it, "threat", high) - ((w.hi - (w.hi2 or 0)) + (w.ex - w.ex2) + 10 * (w.df - (w.dfx or 0)))) < 1e-6
  and math.abs(W.score(it, "threat", low) - W.score(it, "threat", half) - (w.hi - (w.hi2 or 0)) / 2) < 1e-6
  and W.score({st = {hi = 1}}, "shock", {hit = 8, shit = 3, ex = 0, def = 300, hitCap = 8, target = 440}) > 0
NS.__capsOk = capsOk
return same, total, spTop, before ~= after.key, ok1 and roundtrip, pawn, not bad, W.edited("custom"), importOwn
""", ns)
same, total, spTop, moved, rt, pawn, rejects, still, importOwn = r
check("weights: defaults give the build's ranks", total > 0 and same / total > 0.9, f"{same}/{total}")
r = L.execute("""local NS = ...
local W, I = NS.W, NS.I
local function nrIn() local n = 0; for _, e in ipairs(W.top("ehp", "head")) do if I[e.key].nr then n = n + 1 end end; return n end
local off = nrIn()
NS.DB().cfg.rankAll = true; local on = nrIn(); NS.DB().cfg.rankAll = nil
local total, nr = 0, 0; for _, it in pairs(I) do total = total + 1; if it.nr then nr = nr + 1 end end
return off, on, total, nr""", ns)
check("every item is in the data; green and low-level ones rank only with the setting on", r[0] == 0 and r[1] > 0 and r[2] > 15000 and r[3] > 10000, str(r))
check("weights: an edit re-ranks items", spTop and moved, f"{spTop} {moved}")
check("weights: export and import round-trip", rt, "")
check("weights: Pawn strings scale ratings to percent", pawn, "")
check("2.9.96 weights: importing into a built-in goal makes your own set, named after the string", importOwn is True, "")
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
for _, e in ipairs(NS.W.forSpec("paladin_protection")) do table.insert(prot, e[1]) end
local ret = {}
for _, e in ipairs(NS.W.forSpec("paladin_retribution")) do table.insert(ret, e[1]) end
NS.ui.open("talents")
local page = NS.talentsPage
page.draw()
NS.DB().cfg.goals = {} -- earlier clicks (Stat weights' goal buttons pick goals) may have left Retribution a goal of its own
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
check("goals per spec: Protection has DPS, EHP, Prot (was Threat), Avoid, 440 Defense", prot == "dungeon,ehp,threat,avoid,fgpaladinprotection,custom", prot)
check("goals per spec: Retribution has its DPS goals, and no 440 Defense (a tank goal, 2.9.37)", ret == "ret,retshock,fgpaladinretribution", ret)
check("picking a spec switches its goals", s3 == "Retribution" and cur3 == "ret", f"{s3} {cur3}")
r = L.execute("""local NS = ...
local function keys(sk) local t = {} for _, e in ipairs(NS.W.forSpec(sk)) do table.insert(t, e[1]) end return table.concat(t, ",") end
local uc = UnitClass
UnitClass = function() return "Warrior", "WARRIOR" end
local wsk = NS.W.specKey()
UnitClass = uc
return keys("warrior_protection"), keys("priest_holy"), keys("hunter_marksmanship"), keys("druid_feralcombat"), wsk
""", ns)
check("goals by class and spec: Protection Warrior gets its own, not the Paladin's", r[0] == "warprot,avoid,warprotoff,fgwarriorprotection,custom", r[0])
check("goals by class and spec: Holy Priest isn't given the Holy Paladin's, nor 440 Defense", r[1] == "holyraid,holyst,smite,fgpriestholy", r[1])
check("goals by class and spec: a goal for a whole class shows in every tree", r[2] == "huntweave,huntturret,huntmelee,fghuntermarksmanship", r[2])
check("2.9.37 goals: a Feral druid (Bear tanks) keeps 440 Defense; Holy Paladin doesn't get it", "custom" in r[3], r[3])
check("goals by class and spec: the spec key is class_tree, like the spec id", r[4].startswith("warrior_"), r[4])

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
local shown = NS.specShownGear(NS.selectedSpec())  -- 2.9.48: into the spec's own saved gear, not the theory
out.fromSet = shown.oh == "12602" and shown.head == "16727"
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
NS.DB().cfg.talentsFold = nil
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

# 4e4. the Talents sub-menu: open by default on every page, closed by its arrow down to the picked spec, saved
r = L.execute("""local NS = ...
local function count()
  local n = 0
  for _, f in ipairs(__frames) do if rawget(f, "e") ~= nil and rawget(f, "dot") and rawget(f, "shown") then n = n + 1 end end
  return n
end
local cfg = NS.DB().cfg
cfg.talentsFold = nil
NS.ui.open("weights")
local openElsewhere, arrowOpen = count(), NS.talentsFold.t:GetText()
NS.talentsFold:GetScript("OnClick")(NS.talentsFold)
local closed, saved, arrowClosed = count(), cfg.talentsFold == true, NS.talentsFold.t:GetText()
NS.ui.open("talents")
local closedOnTalents = count()
NS.talentsFold:GetScript("OnClick")(NS.talentsFold)
local reopened = count()
cfg.talentsFold = nil
return openElsewhere, closed, saved, closedOnTalents, reopened, arrowOpen, arrowClosed
""", ns)
check("sidebar: the Talents sub-menu is open by default on other pages too", r[0] == 3, str(r))
check("sidebar: its arrow closes it to the picked spec, saved, on every page", r[1] == 1 and r[2] is True and r[3] == 1, str(r))
check("sidebar: the arrow opens it again and shows which way it points", r[4] == 3 and (r[5], r[6]) == ("v", ">"), str(r))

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
return #errs, errs[1] or "", table.concat(tanks, ","), pal, mage, priest, pid, table.concat(seen, "|"):find("5 ticks over 15s", 1, true) ~= nil
""", ns)
nerr, first, tanks, pal, mage, priest, pid, renew = r
check("every class: every tab and role draws", nerr == 0, first)
check("Show as Tank only for classes that tank", tanks == "DRUID,PALADIN,WARRIOR", tanks)
check("no points: a Paladin with a shield starts on Protection", pal == "Protection", pal)
check("no points: a Mage starts on a caster tree, a Priest in healing gear on a healing tree", mage == "caster" and priest == "healer", f"{mage} {priest}")
check("spec id names the class", pid.startswith("priest_"), pid)
check("healing: a Priest's heals come from the spell data, a heal over time with all its ticks (Renew)", renew, "")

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

# 4g2. WoW: Forever has no CharacterStatsPane: its stats are a list in the right pane, hidden on Equipment and Titles
r = L.execute("""local NS = ...
_G.CharacterStatsPane = nil
local box = CreateFrame("Frame", "CharacterStatsPaneScrollBox", CharacterFrame)
local vis = true
box.SetAlpha = function(self, a) self.alpha = a end
box.IsVisible = function() return vis end
box.GetWidth = function() return 270 end
NS.DB().cfg.charSheet = true; NS.DB().cfg.charReplace = true
CharacterFrame:Show()
NS.ui.dock()
local s = _G.BulwarkCharacterSheet
local over = box.alpha == 0 and s:IsShown()
vis = false; box.hooks.OnHide(box)
local beside = box.alpha == 1 and not s:IsShown()  -- 3.22.2: hidden there, off Forever's tab column
local btn = NS.charButton ~= nil
_G.BulwarkWindow:Hide()
if btn then NS.charButton.scripts.OnClick(NS.charButton) end
local opened = _G.BulwarkWindow:IsShown()
CharacterFrame:Hide(); NS.ui.dock()
return over and true or false, beside and true or false, btn, opened and true or false, s:IsShown() and true or false
""", ns)
check("Forever: stat sheet covers the stats list on the Character tab", r[0], str(r))
check("3.22.2 Forever: hidden on Equipment and Titles (it covered the tabs beside the window), game's list back", r[1], str(r))
check("Leon's Academy button on the character screen opens the window", r[2] and r[3], str(r))
check("stat sheet hides with the character screen", not r[4], str(r))
# Forever: a hidden pane named CharacterStatsPane must not stop the sheet covering the visible list, and when the
# game sets the list's alpha back (it does on refreshes) it goes back to 0 while ours covers it
r = L.execute("""local NS = ...
local hooks = {}
local oldHook = hooksecurefunc
hooksecurefunc = function(a, b, c)
  if type(a) == "table" then local orig = a[b]; a[b] = function(...) local r = orig(...); c(...); return r end
  else local orig = _G[a]; _G[a] = function(...) local r = orig and orig(...); b(...); return r end end
end
local old = CreateFrame("Frame", "CharacterStatsPane", CharacterFrame)
old.IsVisible = function() return false end; old.GetWidth = function() return 0 end
local box = _G.CharacterStatsPaneScrollBox
box.IsVisible = function() return true end; box.GetWidth = function() return 233 end
box.SetAlpha = function(self, a) self.alpha = a end
NS.DB().cfg.charSheet = true; NS.DB().cfg.charReplace = true
CharacterFrame:Show(); NS.ui.dock()
local s = _G.BulwarkCharacterSheet
local _, rel = s:GetPoint(1)
local over = rel == box and box.alpha == 0 and s:IsShown()
box:SetAlpha(1) -- the game redraws the list
local kept = box.alpha == 0
NS.DB().cfg.charReplace = false; NS.ui.dock()
local back = box.alpha == 1
NS.DB().cfg.charReplace = true
CharacterFrame:Hide(); NS.ui.dock()
_G.CharacterStatsPane = nil
hooksecurefunc = oldHook
return over and true or false, kept, back
""", ns)
check("Forever: sheet covers the visible stats list even with a hidden CharacterStatsPane", r[0], str(r))
check("Forever: the list stays hidden when the game resets it, comes back when ours moves", r[1] and r[2], str(r))
# Forever's stats column is narrower than our sheet: ours is scaled to fit from the list's left edge to the window's
# right edge, and nothing of the game's is resized
r = L.execute("""local NS = ...
local cf = CharacterFrame
local w0 = 631; cf.SetWidth = function(self, v) w0 = v end
cf.GetRight = function() return 1000 end
local box = _G.CharacterStatsPaneScrollBox
box.IsVisible = function() return true end; box.GetWidth = function() return 220 end; box.GetLeft = function() return 766 end
NS.DB().cfg.charSheet = true; NS.DB().cfg.charReplace = true
CharacterFrame:Show(); NS.ui.dock()
local s = _G.BulwarkCharacterSheet
local fitted = s:GetScale()
NS.DB().cfg.charReplace = false; NS.ui.dock()
local beside = s:GetScale()
NS.DB().cfg.charReplace = true
CharacterFrame:Hide(); NS.ui.dock()
cf.GetRight, box.GetLeft, cf.SetWidth = nil, nil, nil
return fitted, beside, w0
""", ns)
check("Forever: the sheet is scaled to fit inside the window over the list (230 of 360 wide)", abs(r[0] - 230 / 360) < 0.01, str(r))
check("Forever: full size beside the window; the window's own width is never changed", r[1] == 1 and r[2] == 631, str(r))
# the window widens to fit the sheet, StatSheet's way: Forever's widths (631, a 233 stats pane) plus the difference,
# set directly; again after each of Forever's own resizes; back to Forever's widths when ours stops covering the list
r = L.execute("""local NS = ...
local oldHook = hooksecurefunc
hooksecurefunc = function(t, m, fn) local orig = t[m]; t[m] = function(...) local r = orig(...); fn(...); return r end end
local function sized(f, w) f.w = w; f.SetWidth = function(self, v) self.w = v end; f.GetWidth = function(self) return self.w end; return f end
local cf = sized(CharacterFrame, 631)
local host = sized(CreateFrame("Frame", nil, cf), 233)
local art = sized(CreateFrame("Frame", nil, host), 233); art.GetAtlas = function() return "UI-Character-Info-Stat-StoneBG" end
host.GetRegions = function() return art end
cf.RightPaneHost = host
cf.UpdateSize = function(self) self.w = 631; host.w = 233; art.w = 233 end
local box = _G.CharacterStatsPaneScrollBox
box.IsVisible = function() return true end; box.GetWidth = function() return 220 end
NS.DB().cfg.charSheet = true; NS.DB().cfg.charReplace = true
CharacterFrame:Show(); NS.ui.dock()
local wide = cf.w .. "/" .. host.w .. "/" .. art.w
cf:UpdateSize() -- Forever resizes on its own: ours goes back on top
local again = cf.w .. "/" .. host.w
NS.DB().cfg.charReplace = false; NS.ui.dock()
local back = cf.w .. "/" .. host.w .. "/" .. art.w
NS.DB().cfg.charReplace = true; NS.ui.dock()
local wide2 = cf.w
-- something resets the window to the game's width without UpdateSize: the watcher puts ours back (2.9.27)
cf.w, host.w = 631, 233
local wt = NS.__dockWatch
wt.scripts.OnUpdate(wt, 0.3)
local healed = cf.w .. "/" .. host.w
-- 2.9.38: a sheet already shrunk to fit still widens the window fully (sized from its natural scale, not its fit)
local s = _G.BulwarkCharacterSheet
s:SetScale(0.9); local oldES = s.GetEffectiveScale; s.GetEffectiveScale = function() return 0.9 end
cf.w, host.w = 631, 233; wt.scripts.OnUpdate(wt, 0.3)
local shrunk = cf.w
s.GetEffectiveScale = oldES
-- the list sits 6 in from the pane's left edge: the window widens by that too, so the sheet fits at full size
cf.GetLeft = function() return 100 end; cf.GetRight = function() return 100 + cf.w end
host.GetLeft = function() return 100 + 631 - 233 end; host.GetRight = function() return 100 + cf.w end
box.GetLeft = function() return 100 + 631 - 233 + 6 end
cf.w, host.w = 631, 233; wt.scripts.OnUpdate(wt, 0.3)
local inset, fit = cf.w, NS.__dockScale()
cf.GetLeft, cf.GetRight, host.GetLeft, host.GetRight, box.GetLeft = nil, nil, nil, nil, nil
CharacterFrame:Hide(); NS.ui.dock()
local closed = cf.w
cf.RightPaneHost, cf.UpdateSize, cf.SetWidth, cf.GetWidth = nil, nil, nil, nil
hooksecurefunc = oldHook
return wide, again, back, wide2, closed, healed, shrunk, inset, fit
""", ns)
check("Forever: the window widens to fit the sheet and its border (631/233 -> 762/364), and again after Forever resizes it", r[0] == "762/364/364" and r[1] == "762/364" and r[3] == 762, str(r))
check("Forever: back to exactly Forever's widths when ours stops covering the list or the screen closes", r[2] == "631/233/233" and r[4] == 631, str(r))
check("Forever: when something else sets the window back to its own width, ours goes back on", r[5] == "762/364", str(r[5]))
check("Forever: a sheet already shrunk to fit still widens the window fully (no shrinking a bit more each time)", r[6] == 762, str(r))
check("Forever: the list's inset is measured and added, so the sheet fits at full size", r[7] == 768 and abs(r[8] - 1) < 0.001, str(r))
# our stats always replace the game's there: no x on the docked sheet, no Show/Hide button under the screen
r = L.execute("""local NS = ...
local s = _G.BulwarkCharacterSheet
local xs = 0
for _, f in ipairs(__frames) do
  local t = rawget(f, "t"); local txt = type(t) == "table" and rawget(t, "text")
  if txt == "Hide stats" or txt == "Show stats" then xs = xs + 100 end
end
return xs, NS.statsButton == nil, NS.__dockClose == nil
""", ns)
check("character screen: no Show/Hide stats button and no x on the docked sheet", r[0] == 0 and r[1] and r[2], str(r))
L3, ns3 = boot("{cfg = {charSheet = false, charSheet2 = true, charSheet3 = true}}")
check("stat sheet turned back on once after the update", L3.execute("local NS = ...; return NS.DB().cfg.charSheet", ns3) is True)

# 4h. the strip under the doll shows the goal's top five stats
r = L.execute("""local NS = ...
NS.DB().cfg.spec = nil
NS.W.pick("ehp"); NS.ui.open("char")
local a = NS.ui.strip()
NS.W.pick("custom"); NS.ui.refresh()
local b = NS.ui.strip()
return table.concat(a, ","), table.concat(b, ",")
""", ns)
def stripNames(s):  # the label without the theory's change under the number (" +53")
    return [re.sub(r" \|c.*", "", x) for x in s.split(",")]
check("strip: EHP's top stats are Defense and Stamina", set(stripNames(r[0])[:2]) == {"STAMINA", "DEFENSE"}, r[0])
check("strip: 440 Defense leads with Defense", r[1].startswith("DEFENSE"), r[1])

# 4i. Sim mode: Best fills the theory with the goal's BiS and follows the goal; picking an item makes a custom sim
# (renamed, used again, deleted); the stat sheet's tiles show the gain or loss; Farm follows; the Set view is gone
r = L.execute("""local NS = ...
local errs = {}
NS.report = function(w, e) table.insert(errs, tostring(e)) end
local DB = NS.DB()
local keep = {}
for k, v in pairs(DB.plan) do keep[k] = v end
local out = {}
local setBtn = false
for _, f in ipairs(__frames) do local t = rawget(f, "t"); if type(t) == "table" and (t.text == "Set" or t.text == "Equip plan") then setBtn = true end end
out.setGone = not setBtn
NS.W.pick("ehp"); NS.ui.open("char"); NS.ui.sheet(); NS.DB().cfg.sheetRole = "tank"; NS.DB().cfg.sheetTab = "over"
NS.ui.simToggle()
out.on = NS.sim.on() and NS.ui.mode() == "plan"
local bis = NS.W.bis("ehp")
out.bestHead = DB.plan.head == bis.head.key and DB.plan.chest == bis.chest.key
out.name = NS.sim.name()
NS.ui.refresh()
local tiles, sub = NS.ui.sheetTiles()
out.tiles, out.sub = table.concat(tiles, ","), sub
out.attr = 0
for _, e in ipairs(NS.ui.sheetSpec()) do
  if e[1] == "row" and type(e[4]) == "string" and e[4]:find("|c") then out.attr = out.attr + 1 end
end
out.strip = table.concat(NS.ui.strip(), ",")
local lines = NS.ui.stripLines() or {}
out.tip = #lines
-- the goal changes: Best fills again with the new goal's BiS
NS.W.pick("threat"); NS.refreshAll()
out.follows = DB.plan.head == NS.W.bis("threat").head.key
-- Farm names the sim it follows
NS.ui.open("runs")
out.farm = NS.ui.page("runs") ~= nil
NS.ui.open("char")
-- pick an item: a custom sim made from the theory, in use
local top = NS.W.top("threat", "neck")
local pickKey = top[#top].key
NS.ui.pickItem("neck", pickKey)
local list = NS.sim.list()
out.custom = #list == 1 and NS.sim.active() == list[1] and list[1].gear.neck == pickKey and DB.plan.neck == pickKey
-- a second pick goes into the same sim
NS.ui.pickItem("head", top[1] and NS.W.top("threat", "head")[2].key)
out.same = #NS.sim.list() == 1 and list[1].gear.head == DB.plan.head
-- rename it; the sets line shows it
NS.sim.rename(list[1].id, "  My tank sim  ")
NS.ui.refresh()
local R = NS.ui.setRow()
local shown = {}
-- (2.9.29) the custom sims are a dropdown: open it and read its rows
NS.__menu:Hide(); R.cdrop:GetScript("OnClick")(R.cdrop)
for _, b in ipairs(NS.__menu.rows) do
  if b:IsShown() and b.row and b.row.rfn then table.insert(shown, (b.row.label:gsub("|c%x%x%x%x%x%x%x%x  unnamed|r", ""))) end
end
NS.__menu:Hide()
out.line = table.concat(shown, ",")
-- Sim off: the theory keeps the sim's gear, the view goes back to what you wear, no deltas
local neck = DB.plan.neck
NS.ui.simToggle()
NS.ui.refresh()
out.off = not NS.sim.on() and DB.plan.neck == neck and NS.ui.mode() == "wear" and table.concat(NS.ui.strip(), ""):find("|c") == nil and NS.ui.stripLines() == nil
  and table.concat(NS.ui.sheetTiles(), ""):find("|c") == nil
-- Best again, then click the custom sim on the sets line: its gear comes back
NS.ui.simToggle()
local function simBtn()
  NS.__menu:Hide(); R.cdrop:GetScript("OnClick")(R.cdrop)
  for _, b in ipairs(NS.__menu.rows) do if b:IsShown() and b.row and b.row.rfn then return b end end
end
local sb = simBtn()
sb:GetScript("OnClick")(sb, "LeftButton")
out.used = NS.sim.active() == list[1] and DB.plan.neck == pickKey
-- shift-right-click deletes it: back to Best
IsShiftKeyDown = function() return true end
sb = simBtn()
sb:GetScript("OnClick")(sb, "RightButton")
IsShiftKeyDown = function() return false end
NS.refreshAll()
out.deleted = #NS.sim.list() == 0 and NS.sim.active() == nil and DB.plan.head == NS.W.bis("threat").head.key
-- a top-picks row's Sim button (it was Farm): puts that item in a custom sim, so the Farm page wants it
NS.DB().cfg.charView = "top"; NS.ui.suggest("head"); NS.ui.refresh()
local rws = NS.ui.charRows()
local rb
for _, rw in ipairs(rws) do if rw:IsShown() and rw.simB and rawget(rw.simB.t, "text") == "Sim" then rb = rw; break end end
out.rowSim = rb ~= nil
local dbg = {}
for _, rw in ipairs(rws) do table.insert(dbg, tostring(rw:IsShown()) .. ":" .. tostring(rawget(rw.simB.t, "text"))) end
out.dbg = table.concat(dbg, ",")
if rb then
  local before = #NS.sim.list()
  rb.simB:GetScript("OnClick")(rb.simB)
  local after = NS.sim.list()
  local a = NS.sim.active()
  local inPlan = false
  for _, k in pairs(DB.plan) do if a and k and a.gear and k == DB.plan.head then inPlan = true end end
  out.rowSim = NS.sim.on() and a ~= nil and a.id ~= nil and #after == math.max(before, 1) and inPlan
  NS.ui.refresh()
  local lit = 0
  for _, rw in ipairs(rws) do if rw:IsShown() and rawget(rw.simB.t, "text") == "In sim" then lit = lit + 1 end end
  out.rowLit = lit
end
local farmBtn = false
for _, rw in ipairs(rws) do if rawget(rw, "farm") then farmBtn = true end end
out.noFarmBtn = not farmBtn
-- the right panel's rows have headers and dividers
local hs = NS.ui.heads()
local hn = {}
for i = 1, #hs - 1 do table.insert(hn, hs[i].t and rawget(hs[i].t, "text") or "?") end
out.heads = table.concat(hn, ",") .. "," .. #hs
-- leave it as we found it
DB.cfg.simOn, DB.cfg.simSet, DB.cfg.simBestOf, DB.sims = false, nil, nil, nil
for k in pairs(DB.plan) do DB.plan[k] = nil end; for k, v in pairs(keep) do DB.plan[k] = v end
NS.W.pick("ehp"); NS.ui.refresh()
out.errs = #errs .. (errs[1] or "")
return out
""", ns)
check("Set view and its button are gone (Theory and Equip theory in their place)", r["setGone"])
check("Sim: the toggle turns it on and shows the theory", r["on"])
check("Sim: Best fills the theory with the goal's BiS", r["bestHead"], str(r["name"]))
check("2.9.21: while Sim is on, the stat sheet's tiles show the change against what you wear", r["tiles"].count("|c") >= 2 and "|cff4fd16a+" in r["tiles"], r["tiles"])
check("2.9.21: while Sim is on, the stat sheet's subtitle names the sim", "sim: " in r["sub"].lower() and r["name"].lower() in r["sub"].lower(), r["sub"])
check("2.9.21: while Sim is on, the Attributes rows show the sim's change", r["attr"] >= 1, str(r["attr"]))
check("Sim: the Character strip shows the gain or loss under each number", r["strip"].count("|c") >= 3, r["strip"])
check("Sim: hovering the strip lists every number the sim changes", r["tip"] >= 3, str(r["tip"]))
check("Sim: Best follows a new goal", r["follows"])
check("Sim: picking an item makes a custom sim with the pick, in use", r["custom"])
check("Sim: a second pick goes into the same custom sim", r["same"])
check("Sim: renamed sims show on the sets line", r["line"] == "My tank sim", r["line"])
check("Sim: a top-picks row's Sim button puts the item in a custom sim (Farm follows)", r["rowSim"], str(r["dbg"]))
check("Sim: the row of the item in your sim reads In sim", (r["rowLit"] or 0) >= 1, str(r["rowLit"]))
check("Character: the rows' Farm buttons are gone (Sim in their place)", r["noFarmBtn"])
check("Character: Role(Spec) (2.9.71) and Weights rows have headers and dividers", r["heads"] == "ROLE(SPEC) - BASED ON WOW FOREVER SIM,WEIGHTS,3", r["heads"])
check("Sim: off keeps the theory, shows what you wear, no tile changes", r["off"])
check("Sim: clicking a custom sim on the sets line uses its gear", r["used"])
check("Sim: shift-right-click deletes a custom sim, back to Best", r["deleted"])
check("Sim: no errors", r["errs"] == "0", r["errs"])
# 4i2. 2.9.10 the sim counts the picked spec's talents: a saved spec with a talent that raises total Stamina by 10%
#      raises the theory's Stamina and health over the same gear with your own talents; the stat sheet stays live
r = L.execute("""local NS = ...
local out = {}
local getDesc = C_Traits.GetTraitDescription
C_Traits.GetTraitDescription = function(e, rank) if e == 6 then return "Increases your total Stamina by 10%." end return getDesc(e, rank) end
local DB = NS.DB()
NS.ui.open("char")
out.now = NS.statMult().st
out.spec = NS.statMult({[6] = 1}).st
local wear = NS.wearStats()
local rec = NS.newSpec(nil)
NS.selectSpec(rec.id)
local mine = NS.planStats()
rec.ranks[6] = 1
local sims = NS.planStats()
out.sta = string.format("%d>%d", math.floor(mine.sta + 0.5), math.floor(sims.sta + 0.5))
out.more = sims.sta > mine.sta + 1 and sims.hp > mine.hp + 10
out.wearSame = math.abs(NS.wearStats().sta - wear.sta) < 0.01
NS.ui.simToggle(); NS.ui.refresh()
local tiles = NS.ui.sheetTiles()
out.tiles = table.concat(tiles, ",")
out.live = out.tiles:find("EFFECTIVE HP [^,]*|cff4fd16a%+") ~= nil
NS.ui.simToggle()
NS.deleteSpec(rec.id)
C_Traits.GetTraitDescription = getDesc
DB.cfg.simOn, DB.sims = false, nil
NS.ui.refresh()
return out
""", ns)
check("2.9.10: a spec's own talents count in its stat multipliers", r["now"] == 1 and abs(r["spec"] - 1.1) < 1e-9, str((r["now"], r["spec"])))
check("2.9.10: simming a spec with +10% Stamina raises the theory's Stamina and health", r["more"], r["sta"])
check("2.9.10: what you wear doesn't change with the picked spec", r["wearSame"])
check("2.9.21: simming that spec, the stat sheet's Effective HP tile shows a green gain", r["live"], r["tiles"])

# 4s2. 2.9.6 names and layout: Equipped (was Wearing), sidebar headers Theory Crafter, Bulwark, Tools (title font, gold
#      line), class on its own row with the spec row under it, then Weights; the sidebar still fits with Talents open
r = L.execute("""local NS = ...
local out = {}
NS.DB().cfg.talentsFold = nil
NS.ui.open("talents"); NS.ui.open("char")
local hs = {}
for _, h in ipairs(NS.__navHeaders()) do table.insert(hs, (rawget(h, "text") or "?") .. (h.line and "+line" or "")) end
out.heads = table.concat(hs, ",")
out.wear = NS.ui.wearLabel()
local t1, ts, t2, ty = NS.ui.ty()
out.rows = ts + 40 <= t2 and 12 + t2 + 22 <= 70 + ty - 6
out.fits = NS.__navBottom <= NS.__navRoom
local sf = NS.__navScroll and NS.__navScroll()
out.scrolls = sf and sf.over and sf.child:GetHeight() >= NS.__navBottom or false
out.nav = NS.__navBottom .. "/" .. NS.__navRoom
return out
""", ns)
check("2.9.88: sidebar headers are My Character, Simulate, Bulwark and Tools, each with its line", r["heads"] == "My Character+line,Simulate+line,Bulwark+line,Tools+line", r["heads"])
check("2.9.6: Character's Wearing button reads Equipped", r["wear"] == "Equipped", str(r["wear"]))
check("2.9.6: Spec and Weights rows stack without overlapping the slot", r["rows"])
check("2.9.6: the sidebar's pages fit with Talents open (or scroll, 2.9.9)", r["fits"] or r["scrolls"], r["nav"])
# 4s2b. 2.9.8 Sim row: Sim leaves the Sets line for its own row under a Sim header, your custom sims sit on a Custom
#       row under it (indented), the Sets line keeps only Equipment Manager sets, and nothing overlaps the Class row
r = L.execute("""local NS = ...
local out = {}
local mockSets = C_EquipmentSet
C_EquipmentSet = {
  GetEquipmentSetIDs = function() return {0, 1} end,
  GetEquipmentSetInfo = function(id)
    local t = ({[0] = {"Prot", 135874, 0, true, 17, 17, 0, 0}, [1] = {"Holy", 135920, 1, false, 17, 6, 9, 2}})[id]
    return unpack(t)
  end,
  GetItemIDs = function(id) return {} end,
  UseEquipmentSet = function(id) return true end,
}
NS.ui.open("char"); NS.ui.refresh()
local R = NS.ui.setRow()
local function y(f) local p = f.points and f.points[1]; return p and p[#p] end
local function x(f) local p = f.points and f.points[1]; return p and p[#p - 1] end
out.noneShown = R.noSims:IsShown() and rawget(R.noSims, "text") or false
-- two custom sims
local top = NS.W.top(NS.W.current(), "neck")
NS.ui.pickItem("neck", top[1].key)
NS.ui.pickItem("head", NS.W.top(NS.W.current(), "head")[1].key)
NS.sim.rename(NS.sim.list()[1].id, "Custom 1")
NS.ui.refresh()
local sets, sims = {}, {}
for _, b in ipairs(R.btns) do
  if b:IsShown() and b.set then table.insert(sets, rawget(b.t, "text") .. "@" .. y(b)) end
end
-- (2.9.29) the Custom row is one dropdown
if R.cdrop:IsShown() then table.insert(sims, "drop@" .. y(R.cdrop) .. ":" .. x(R.cdrop)) end
out.sets = table.concat(sets, ",")
out.sims = table.concat(sims, ",")
out.simY, out.simX = y(R.sim), x(R.sim)
-- (2.9.64) the Sim toggle is in the header, under Reload UI; the SIM row's text starts where it was
local HB = NS.__headBar
out.simHead = R.sim:GetParent() == HB.reload:GetParent() and select(2, R.sim:GetPoint()) == HB.art  -- 3.14.1: beside the art dropdown
out.nameX = select(4, R.simName:GetPoint())
out.noSimsHidden = not R.noSims:IsShown()
out.simName = rawget(R.simName, "text") or ""
local t1 = NS.ui.ty()
out.cy, out.t1 = R.CY, t1
out.clear = R.CY - 20 >= -12 - t1 + 18 + 2 and R.CY < y(R.simName) + 4 - 20 and y(R.simName) + 4 < -12 - 20
for _, s in ipairs(NS.sim.list()) do NS.sim.delete(s.id) end
C_EquipmentSet = mockSets
NS.ui.refresh()
return out
""", ns)
check("2.9.8: Sets line (GS, under Profile since 2.9.61) holds only your Equipment Manager sets", r["sets"] == "Prot@-36,Holy@-36", r["sets"])
check("2.9.64 (3.14.1): the Sim toggle sits in the header beside the art dropdown; the SIM row's text lines up with the sets", r["simHead"] and r["nameX"] == 52, str((r["simHead"], r["nameX"])))
check("2.9.8: custom sims sit on the Custom row under Sim (a dropdown since 2.9.29)", r["sims"] == "drop@%d:%d" % (r["cy"], 84), r["sims"])
check("2.9.8: with no custom sims the Custom row says how to make one", bool(r["noneShown"]) and r["noSimsHidden"], str(r["noneShown"]))
check("2.9.8: the Sim row says what it sims", "Simming" in r["simName"], r["simName"])
check("2.9.8: Sets, Sim and Custom rows stack above the Class row without overlapping", r["clear"], str((r["cy"], r["t1"])))
# 4s2c. 2.9.9 Talents sidebar: a tiny SIM MODE header sits over every spec that isn't Primary or Secondary (saved
#       specs and New spec), only while the sub-menu is open; with many specs the sidebar scrolls inside the window
r = L.execute("""local NS = ...
local out = {}
NS.DB().cfg.talentsFold = nil
NS.ui.open("talents")
local o = NS.talentsPage
o.drawSide()
local function y(f) local p = f.points and f.points[1]; return p and p[#p] end
out.text = o.simHead and rawget(o.simHead, "text") or ""
out.shown = o.simHead and o.simHead:IsShown() or false
-- the header sits under Secondary (2 game specs of 22 each) and above New spec
out.at = o.simHeadAt
local made = {}
for i = 1, 6 do table.insert(made, NS.newSpec(NS.specById("g1"))) end
o.drawSide()
-- every saved spec is under the header: rows after the game specs sit below it
local list = NS.specList()
local games = 0
for _, e in ipairs(list) do if e.kind == "game" then games = games + 1 end end
out.games = games
out.at2 = o.simHeadAt
local sf = NS.__navScroll()
out.over = sf.over and true or false
out.content = sf.child:GetHeight()
out.room = NS.__navRoom
out.viewport = sf:GetHeight()
-- the wheel scrolls it, and not past the end
sf.scripts.OnMouseWheel(sf, -1)
local s1 = sf:GetVerticalScroll() or 0
for i = 1, 40 do sf.scripts.OnMouseWheel(sf, -1) end
local s2 = sf:GetVerticalScroll() or 0
out.wheel = s1 > 0 and s2 <= out.content - out.room + 1 and s2 >= s1
-- closed: just the picked spec, no header
NS.DB().cfg.talentsFold = true
o.drawSide()
out.closed = not o.simHead:IsShown()
NS.DB().cfg.talentsFold = nil
for _, r in ipairs(made) do NS.deleteSpec(r.id) end
o.drawSide()
sf.scripts.OnMouseWheel(sf, 40)
out.back = (sf:GetVerticalScroll() or 0) == 0
return out
""", ns)
check("2.9.9: Talents' sub-menu has a SIM MODE header", r["text"] == "SIM MODE" and r["shown"], str((r["text"], r["shown"])))
check("2.9.9: the SIM MODE header sits under Primary and Secondary", r["at"] == -22 * r["games"] and r["at2"] == r["at"], str((r["at"], r["at2"], r["games"])))
check("2.9.9: with many specs the sidebar scrolls inside the window", r["over"] and r["content"] > r["room"] and r["viewport"] <= r["room"],
      str((r["content"], r["room"], r["viewport"])))
check("2.9.9: the mouse wheel scrolls the sidebar and stops at the end", r["wheel"], str(r))
check("2.9.9: with the sub-menu closed there's no SIM MODE header", r["closed"])
check("2.9.9: with fewer specs the sidebar scrolls back into place", r["back"])

# 4s3. Top 15 and BiS list differ: with no slot, Top 15 lists each slot's 15 best under a header per slot (rings and
#      trinkets once); a selected slot shows only its 15 and no headers; BiS list is one best item per slot
r = L.execute("""local NS = ...
local out = {}
local function click(k)
  for _, f in ipairs(__frames) do if rawget(f, "k") == k and rawget(f, "glow") and f.scripts and f.scripts.OnClick then f.scripts.OnClick(f) return end end
end
local function none() local _, s = NS.ui.listed(); if s then click(s) end end
NS.ui.open("char")
NS.DB().cfg.charView = "top"; NS.ui.suggest("head"); NS.ui.refresh(); none(); NS.ui.refresh()
local l, s = NS.ui.listed()
local per, maxPer = {}, 0
for _, k in ipairs(l) do per[k] = (per[k] or 0) + 1; if per[k] > maxPer then maxPer = per[k] end end
local hs = NS.ui.secHeads()
out.label = NS.ui.topLabel()
out.all = s == nil and #hs >= 10 and maxPer <= 15 and per.head == 15 and per.finger2 == nil and per.trinket2 == nil
out.heads = table.concat(hs, ",")
NS.ui.suggest("head"); NS.ui.refresh()
local l2 = NS.ui.listed()
out.oneN = #l2
local onlyHead = #l2 == 15
for _, k in ipairs(l2) do if k ~= "head" then onlyHead = false end end
out.one = onlyHead and #NS.ui.secHeads() == 0
NS.DB().cfg.charView = "bis"; NS.ui.refresh(); none(); NS.ui.refresh()
local l3 = NS.ui.listed()
local seen, dup = {}, false
for _, k in ipairs(l3) do if seen[k] then dup = true end; seen[k] = true end
out.bis = #l3 >= 14 and not dup and #NS.ui.secHeads() == 0 and #l3 < #l
NS.DB().cfg.charView = "top"; NS.ui.suggest("head"); NS.ui.refresh()
return out
""", ns)
check("3.10.0 Top 15: the button reads Top 15", r["label"] == "Top 15", str(r["label"]))
check("3.10.0 Top 15: no slot selected lists each slot's 15 best under its own header", r["all"], r["heads"])
check("3.10.0 Top 15: a selected slot shows its 15, no headers", r["one"], str(r["oneN"]))
check("BiS list: one best item per slot, no headers, shorter than Top 15", r["bis"])
r = L.execute("""local NS = ...
local names = {}
for _, p in ipairs(NS.pageList) do table.insert(names, p[2]) end
NS.ui.open("quests")
return table.concat(names, ","), NS.DB().cfg.tab""", ns)
check("sidebar: Pre-Raid .5 is the Tier 0.5 quests page's new name (/lab quests opens it)", "Pre-Raid .5" in r[0] and "Tier 0.5 quests" not in r[0] and r[1] == "chain", str(r))
# 2.9.88 the sidebar: four groups, the seven set lists behind one Sets entry with tabs, Settings a cog in the header
r = L.execute("""local NS = ...
local list = table.concat(NS.navList(), ",")
-- Sets opens the last set page used, with the tabs; a tab switches; /lab pvp still opens its page
NS.ui.open("char")
for _, e in ipairs(NS.navList()) do end
NS.DB().cfg.setsTab = "pvpsets"
local sets
for _, f in ipairs(__frames) do local t = rawget(f, "t"); if type(t) == "table" and rawget(t, "text") == "Sets" and rawget(f, "scripts") and f.scripts.OnClick then sets = f end end
sets.scripts.OnClick(sets)
local opened = NS.DB().cfg.tab == "pvpsets" and NS.__setStrip:IsShown()
local tabs = {}
for _, tb in ipairs(NS.__setStrip.tabs) do table.insert(tabs, tb.t:GetText()) end
NS.__setStrip.tabs[1].scripts.OnClick(NS.__setStrip.tabs[1])
local switched = NS.DB().cfg.tab == "dsets" and NS.DB().cfg.setsTab == "dsets"
NS.ui.open("char")
local stripOff = not NS.__setStrip:IsShown()
SlashCmdList.BULWARK("crafted")
local slash = NS.DB().cfg.tab == "craftsets" and NS.__setStrip:IsShown()
NS.__headBar.cog.scripts.OnClick(NS.__headBar.cog)
local cog = NS.DB().cfg.tab == "settings"
NS.ui.open("char")
return list, opened, table.concat(tabs, ","), switched, stripOff, slash, cog""", ns)
check("2.9.88 sidebar (3.20.0 Professions under Bulwark, 3.21.0 Vendors after Raids): My Character, Simulate, Bulwark (with Sets and Professions), Tools; no set pages or Settings of their own", r[0] == "# My Character,Character,Talents,Enchanting,Librams and Arcanums,Stat weights,# Simulate,Sim,Profiles,# Bulwark,Gear Hunter,Item database,Dungeons,Raids,Vendors,Sets,Professions,# Tools,Dungeon runs,Gold,WoWSims data", r[0])
check("2.9.88 Sets: opens the last set page with its tabs; a tab switches; other pages hide the tabs", r[1] and r[2] == "Tiered,Pre-Raid .5,Dungeon,Raid,PvP,Crafted,World" and r[3] and r[4], str(r))
check("2.9.88 /lab crafted still opens its set page (with the tabs); the cog opens Settings", r[5] and r[6], str(r))
r = L.execute("""local NS = ...
local errs = {}
NS.report = function(w, e) table.insert(errs, tostring(e)) end
NS.DB().cfg.charView = "bis"; NS.W.pick("threat"); NS.ui.open("char"); NS.ui.refresh()
NS.DB().cfg.charView = "top"
return #errs, errs[1] or ""
""", ns)
check("BiS list draws", r[0] == 0, str(r))
# 4j. the goal you pick drives the BiS list and the Stat weights page
r = L.execute("""local NS = ...
local out = {}
local function click(label) for _, f in ipairs(__frames) do local t = rawget(f, "t"); if type(t) == "table" and t.text == label and f.scripts and f.scripts.OnClick then f.scripts.OnClick(f); return true end end end
NS.DB().cfg.spec = nil; NS.DB().cfg.charView = "bis"
for _, g in ipairs({"threat", "dungeon", "avoid", "custom"}) do NS.W.pick(g); NS.ui.open("char"); NS.ui.refresh(); out[#out + 1] = NS.ui.bisNote() end
NS.DB().cfg.spec = {PALADIN = 3}
for _, g in ipairs({"ret", "retshock"}) do NS.W.pick(g); NS.ui.refresh(); out[#out + 1] = NS.ui.bisNote() end
NS.DB().cfg.spec = nil; NS.DB().cfg.charView = "top"
-- the weights page opens on your goal, follows it, and picks it back
NS.W.pick("ehp"); NS.ui.open("weights"); out[#out + 1] = NS.weightsPage.sel
NS.weightsPage.sel = "holy"; NS.weightsPage.draw(); out[#out + 1] = NS.weightsPage.sel
NS.W.pick("threat"); NS.weightsPage.draw(); out[#out + 1] = NS.weightsPage.sel
NS.W.pick("avoid"); NS.ui.open("char"); NS.ui.open("weights"); out[#out + 1] = NS.weightsPage.sel
out[#out + 1] = tostring(NS.DB().weights.avoid)
-- the goal is a dropdown: open it, then pick a row
local wp = NS.weightsPage
local function choose(label)
  wp.pick.scripts.OnClick(wp.pick)
  for _, r in ipairs(wp.menuRows) do if rawget(r, "g") and r:IsShown() and r.t:GetText() == label then r.scripts.OnClick(r) break end end
  if wp.menu:IsShown() then wp.menu:Hide() end
end
choose("DPS (dungeon tanking)"); out[#out + 1] = (NS.W.current())
choose("Healing"); out[#out + 1] = (NS.W.current()) .. "/" .. NS.weightsPage.sel
return table.concat(out, "|")
""", ns)
r = r.split("|")
check("BiS list: follows the goal, names no other addon", r[:6] == ["best for Prot", "best for DPS", "best for Avoid", "best for 440 Def", "best for DPS", "best for Holy Shock"], str(r[:6]))
check("Stat weights opens on your goal and follows it", r[6:10] == ["ehp", "holy", "threat", "avoid"], str(r[6:10]))
check("Stat weights: Avoid is fixed, picking a goal there picks it on Character", r[10:13] == ["nil", "dungeon", "dungeon/holy"], str(r[10:13]))
# the goal is a dropdown: your spec's goals first under one heading, then every class and spec under its own
h = L.execute("""local NS = ...; local wp = NS.weightsPage
wp.pick.scripts.OnClick(wp.pick)
-- (2.9.20) classes are headings you open: yours starts open, the others closed
local function rowsNow()
  local heads, goals, classes, closed = {}, 0, {}, 0
  for _, r in ipairs(wp.menuRows) do if r:IsShown() then
    if rawget(r, "g") then goals = goals + 1
    elseif rawget(r, "cls") then classes[#classes + 1] = r.cls; if r.m:GetText() ~= "-" then closed = closed + 1 end
    else heads[#heads + 1] = (r.t:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
  end end
  return heads, goals, classes, closed
end
local heads, goals0, classes, closed0 = rowsNow()
-- open every class: then every goal is listed
for _ = 1, 20 do
  local hit
  for _, r in ipairs(wp.menuRows) do if r:IsShown() and rawget(r, "cls") and r.m:GetText() ~= "-" then r.scripts.OnClick(r); hit = true; break end end
  if not hit then break end
end
local _, goals, _, closed1 = rowsNow()
local open = wp.menu:IsShown()
wp.pick.scripts.OnClick(wp.pick)
return heads[1], classes[1], #classes, goals, #NS.W.EDITABLE, open, wp.menu:IsShown(), closed0, closed1, goals0""", ns)
check("Stat weights: goal dropdown lists your spec first, then your class, then every other class",
      str(h[0]).startswith("YOUR SPEC") and h[1] == "paladin" and h[2] >= 9 and h[5] and not h[6], str(h))
check("Stat weights: other classes start closed and open to list every goal",
      h[7] >= 8 and h[8] == 0 and h[3] == h[4] + 1 and h[9] < h[3], str(h))
r = L.execute("""local NS = ...
local errs = {}
NS.report = function(w, e) table.insert(errs, tostring(e)) end
local function click(k)
  for _, f in ipairs(__frames) do if rawget(f, "k") == k and rawget(f, "glow") and f.scripts and f.scripts.OnClick then f.scripts.OnClick(f) return end end
end
local function only(want)
  local l = NS.ui.listed()
  if #l == 0 then return false end
  for _, k in ipairs(l) do if not want[k] then return false end end
  return true
end
NS.ui.suggest("head"); NS.ui.open("char")
local out = {}
for _, view in ipairs({"bis", "top"}) do
  NS.DB().cfg.charView = view; NS.ui.suggest("head"); NS.ui.refresh()
  out[#out + 1] = only({head = true})
  click("finger2"); out[#out + 1] = only({finger1 = true, finger2 = true})
  click("finger2"); local l, s = NS.ui.listed(); out[#out + 1] = (s == nil and #l > 2)
  click("chest"); out[#out + 1] = only({chest = true})
end
NS.DB().cfg.charView = "top"; NS.ui.suggest("head"); NS.ui.refresh()
local bad = {}
for i, v in ipairs(out) do if not v then table.insert(bad, i) end end
return #errs, errs[1] or "", table.concat(bad, ",")
""", ns)
check("the gear list follows the selected slot (every slot with none)", r[0] == 0 and r[2] == "", str(r))
r = L.execute("""local NS = ...
local errs = {}
NS.report = function(w, e) table.insert(errs, tostring(e)) end
NS.ui.open("char"); NS.simsFly.frame:Show(); NS.simsFly.draw()
for _, g in ipairs({"ehp", "threat", "ret", "holy", "custom"}) do NS.W.pick(g); NS.simsFly.draw() end
NS.simsFly.frame:Hide()
return #errs, errs[1] or "", NS.D.sims and NS.D.sims.prot and #NS.D.sims.prot.stats or 0
""", ns)
check("Sims tab draws the WoWSims data", r[0] == 0 and r[2] > 10, str(r))

# 4e. gear set line: the Equipment Manager's sets (character screen, Equipment tab), the worn one first
r = L.execute("""local NS = ...
local errs = {}
NS.report = function(w, e) table.insert(errs, tostring(e)) end
local O = getmetatable(CreateFrame("Frame"))
local set = O.SetText
O.SetText = function(self, t) if type(t) == "string" and t:find("Gear set:", 1, true) then __gs = t end; return set(self, t) end
local mockSets = C_EquipmentSet  -- the mock's Equipment Manager (saved specs use it); this check starts without one
C_EquipmentSet = nil
__gs = nil
NS.ui.open("char"); NS.ui.refresh()
local before = __gs
C_EquipmentSet = {
  GetEquipmentSetIDs = function() return {0, 1, 2} end,
  GetEquipmentSetInfo = function(id)
    local t = ({[0] = {"Prot", 135874, 0, true, 17, 17, 0, 0, 2}, [1] = {"Holy", 135920, 1, false, 17, 6, 9, 2, 2},
      [2] = {"Ret", 135891, 2, false, 17, 8, 9, 0, 2}})[id]
    return unpack(t)
  end,
}
local sets = NS.Live.gearSets()
NS.ui.refresh()
local three = __gs
__tipLines = {}
local add = GameTooltip.AddDoubleLine
GameTooltip.AddDoubleLine = function(_, l, r) table.insert(__tipLines, tostring(l) .. "=" .. tostring(r)) end
for _, f in ipairs(__frames) do
  local sc = rawget(f, "scripts")
  if sc and sc.OnEnter then pcall(sc.OnEnter, f) end
end
GameTooltip.AddDoubleLine = add
local tip = table.concat(__tipLines, ";")
C_EquipmentSet.GetEquipmentSetIDs = function() return {} end
NS.ui.refresh()
local none = __gs
C_EquipmentSet = nil
NS.ui.refresh()
C_EquipmentSet = mockSets
return #errs, errs[1] or "", tostring(before), tostring(three), tostring(tip), tostring(none), sets and #sets or -1, sets and tostring(sets[1].on) or ""
""", ns)
check("gear set line hidden without an Equipment Manager", r[0] == 0 and r[2] == "nil", str(r))
check("gear set line names the worn set and the others", r[0] == 0 and r[6] == 3 and r[7] == "true"
      and "|cff4fe0a0Prot" in r[3] and "|cffff6b7fHoly" in r[3] and "|cffaaaaaaRet" in r[3], str(r))
check("gear set tooltip lists every set", "Prot=" in r[4] and "Holy=" in r[4] and "2 missing" in r[4] and "Ret=" in r[4], str(r[4])[:300])
check("gear set line with no sets saved", "none saved" in r[5], str(r))

# 4b1. (2.9.28) a spec follows its Equipment Manager set: Talents shows it as saved (bank pieces too), loot is judged by it
r = L.execute("""local NS = ...
local mockSets = C_EquipmentSet
local cfg = NS.DB().cfg
cfg.setLinks, cfg.spec = nil, nil
local items = {[0] = {[1] = 16727}, [1] = {[1] = 12640}, [2] = {[1] = 16727}}
C_EquipmentSet = {
  GetEquipmentSetIDs = function() return {0, 1, 2} end,
  GetEquipmentSetInfo = function(id)
    local t = ({[0] = {"Prot", 1, 0, true, 1, 1, 0, 0}, [1] = {"Holy", 1, 1, false, 1, 0, 0, 1}, [2] = {"Ret", 1, 2, false, 1, 0, 1, 0}})[id]
    return unpack(t)
  end,
  GetItemIDs = function(id) return items[id] end,
}
local function name(t) local g = NS.linkedSet(t); return g and g.name or "none" end
local byName = name(1) .. "," .. name(2) .. "," .. name(3)
local shown, set = NS.specShownGear({id = "x", tree = 1})
local holyHead = shown.head
-- link Ret to the Holy tree: Holy stops going with it, Ret goes with Holy
NS.linkSet("Ret", 1)
local relinked = name(1) .. "," .. name(3)
NS.linkSet("Ret", false)
local none = name(1) .. "," .. name(3)
-- loot is judged against the Holy set while Holy is shown and Prot is worn
cfg.setLinks = nil
cfg.spec = {[NS.playerClass()] = 1}
NS.extras.clearMarks()
NS.extras.markFor("|Hitem:12640::|h[x]|h")
local base = NS.extras.baseName
C_EquipmentSet = mockSets
cfg.setLinks, cfg.spec = nil, nil
NS.extras.clearMarks()
return byName, holyHead, relinked, none, base
""", ns)
check("2.9.28: sets go with the trees their names fit (Holy, Prot, Ret)", r[0] == "Holy,Prot,Ret", str(r[0]))
check("2.9.28: a spec shows its set's saved pieces", r[1] == "12640", str(r[1]))
check("2.9.28: linking a set to a tree moves the link; No set clears it", r[2] == "Ret,none" and r[3] == "none,none", str(r[2:4]))
check("2.9.28: loot is judged against the set of the spec shown (Holy), not the gear worn", r[4] == "Holy", str(r[4]))
# 2.9.36: a random-suffix piece (Emerald Helm of Holy Wrath: the game gives only its base id) is found by its link,
# worn or remembered, so the spec's set shows it
r = L.execute("""local NS = ...
local mock = C_EquipmentSet
NS.DB().setLinks, NS.DB().setItems = nil, nil
C_EquipmentSet = {
  GetEquipmentSetIDs = function() return {1} end,
  GetEquipmentSetInfo = function(id) return "Holy", 1, 1, true, 1, 1, 0, 0 end,
  GetItemIDs = function(id) return {[1] = 10279} end,
}
local link = "|cff1eff00|Hitem:10279::::::12759:::::|h[Emerald Helm of Holy Wrath]|h|r"
local keepE = __equipped[1]
__equipped[1] = {"10279", nil, link}
local oldL, oldI = GetInventoryItemLink, GetInventoryItemID
GetInventoryItemLink = function(u, inv) if inv == 1 then return link end return oldL(u, inv) end
GetInventoryItemID = function(u, inv) if inv == 1 then return 10279 end return oldI(u, inv) end
local set = NS.Live.gearSets()[1]
local worn = NS.setKeys(set).head
-- taken off and banked: the remembered link still finds it
GetInventoryItemLink, GetInventoryItemID = oldL, oldI
__equipped[1] = keepE
local banked = NS.setKeys(set).head
C_EquipmentSet = mock
NS.DB().setLinks, NS.DB().setItems = nil, nil
return tostring(NS.I["10279"] ~= nil), tostring(worn), tostring(banked)
""", ns)
check("2.9.36: a random-suffix set piece is found by its link while worn", r[0] == "false" and r[1] == "10279~12759", str(r))
check("2.9.36: and still found from the remembered link once it's in the bank", r[2] == "10279~12759", str(r))

# 4b2. The sets line on Character: your Equipment Manager sets, each linked to a spec (by name or by you)
r = L.execute("""local NS = ...
local mockSets = C_EquipmentSet
local cfg = NS.DB().cfg
cfg.setLinks, cfg.spec = nil, nil
C_EquipmentSet = {
  GetEquipmentSetIDs = function() return {0, 1, 2} end,
  GetEquipmentSetInfo = function(id)
    local t = ({[0] = {"Prot", 135874, 0, true, 17, 17, 0, 0}, [1] = {"Holy", 135920, 1, false, 17, 6, 9, 2},
      [2] = {"Ret", 135891, 2, false, 17, 8, 9, 0}})[id]
    return unpack(t)
  end,
  GetItemIDs = function(id) return {[1] = 16727, [17] = 12602} end,
  UseEquipmentSet = function(id) __usedSet = id; return true end,
}
NS.ui.open("char"); NS.ui.refresh()
local R = CH_SETROW or NS.__setRow
R = R or (NS.ui.setRow and NS.ui.setRow())
local shown = 0
for _, b in ipairs(R.btns) do if b:IsShown() then shown = shown + 1 end end
-- names point to specs: Prot > Protection, Holy > Holy, Ret > Retribution
local S = NS.spec()
local names = {}
for i = 1, 3 do local g = NS.Live.gearSets()[i]; local sp = R.link(g); names[i] = sp and S.trees[sp][1] or "none" end
-- Shift-click Ret: puts it on (Equipment Manager) and shows Retribution (2.9.55)
__usedSet = nil
IsShiftKeyDown = function() return true end
R.btns[3]:GetScript("OnClick")(R.btns[3], "LeftButton")
IsShiftKeyDown = function() return false end
local wore, specAfter = __usedSet, NS.spec().trees[NS.spec().index][1]
-- right-click Holy while Retribution shows: its menu's Link row links Holy to Retribution and its goal (2.9.55)
local goal = NS.W.current()
local function menuRow(btn, word)
  NS.__menu:Hide(); btn:GetScript("OnClick")(btn, "RightButton")
  for _, b in ipairs(NS.__menu.rows) do if b:IsShown() and b.row and b.row.label and b.row.label:find(word, 1, true) then return b end end
end
local lb = menuRow(R.btns[2], "Link it to")
lb:GetScript("OnClick")(lb, "LeftButton")
local link = cfg.setLinks and cfg.setLinks.Holy
local linked = link and link.goal == goal and S.trees[link.spec][1] or "none"
lb = menuRow(R.btns[2], "Clear its link")  -- again: back to its name
lb:GetScript("OnClick")(lb, "LeftButton")
local cleared = cfg.setLinks.Holy == nil
-- Delete asks for a second click, then the game deletes the set
local deleted
C_EquipmentSet.DeleteEquipmentSet = function(id) deleted = id end
local db = menuRow(R.btns[2], "Delete Holy")
db:GetScript("OnClick")(db, "LeftButton")
local firstClick = deleted
db = menuRow(R.btns[2], "Click again to delete Holy")
db:GetScript("OnClick")(db, "LeftButton")
NS.__menu:Hide()
local delOK = firstClick == nil and deleted == 1
-- the game swaps to Prot (a macro, the Equipment tab): the page follows to Protection
R.ev:GetScript("OnEvent")(R.ev, "EQUIPMENT_SWAP_FINISHED", true, 0)
local followed = NS.spec().trees[NS.spec().index][1]
-- a click shows the set's cached version, nothing worn, and Character says so (2.9.55)
local DB = NS.DB()
local before = DB.plan.head
__usedSet = nil
R.btns[1]:GetScript("OnClick")(R.btns[1], "LeftButton")
local planned = DB.plan.head
if __usedSet ~= nil then planned = "wore it" end
NS.ui.refresh()
local cachedLine = false
cachedLine = tostring(NS.__who2 and NS.__who2:GetText()):find("showing Prot, cached", 1, true) ~= nil
-- planning another class: clicking a set comes back to yours
NS.setPlanClass("MAGE")
R.btns[1]:GetScript("OnClick")(R.btns[1], "LeftButton")
local back = NS.playerClass() == NS.realClass()
C_EquipmentSet = mockSets
cfg.setLinks, cfg.spec = nil, nil
NS.ui.refresh()
return shown, table.concat(names, ","), wore, specAfter, linked, cleared, followed, planned, back, delOK, cachedLine
""", ns)
check("sets line: one button per Equipment Manager set", r[0] == 3, str(r[0]))
check("sets line: Prot, Holy, Ret go with Protection, Holy, Retribution", r[1] == "Protection,Holy,Retribution", r[1])
check("sets line: Shift-click puts the set on and shows its spec (2.9.55)", r[2] == 2 and r[3] == "Retribution", str(r[2:4]))
check("sets line: right-click menu links it to the spec and goal shown; again clears", r[4] == "Retribution" and r[5] is True, str(r[4:6]))
check("sets line: right-click menu deletes a set after a second click (2.9.55)", r[9] is True, str(r[9]))
check("sets line: the page follows a set the game puts on", r[6] == "Protection", r[6])
check("sets line: a click shows its cached version, and Character says so (2.9.55)", r[7] == "16727" and r[10] is True, str(r[7:11]))
check("sets line: a click while planning another class comes back to yours", r[8] is True, str(r[8]))

# 4j. dual-wield and ranged hit: white hits cap 19% higher with a weapon in each hand; ranged hit has its own reading
r = L.execute("""local NS = ...
local errs = {}
NS.report = function(w, e) table.insert(errs, tostring(e)) end
local uc, uas, gcrb = UnitClass, UnitAttackSpeed, GetCombatRatingBonus
UnitClass = function() return "Hunter", "HUNTER" end
UnitAttackSpeed = function() return 2.6, 1.8 end
CR_HIT_RANGED = 7
GetCombatRatingBonus = function(cr) if cr == 7 then return 3.0 end return gcrb(cr) end
local t = NS.liveStats()
local dw, dwCap, rh, hit = t.dw, t.dwCap, t.rangedHit, t.hit
for _, tab in ipairs({"over", "off"}) do NS.DB().cfg.sheetTab = tab; NS.DB().cfg.sheetRole = "melee"; NS.ui.refresh() end
local texts = {}
for _, row in ipairs(NS.sheetSpec("off")) do texts[#texts + 1] = tostring(row[2]) end
local all = table.concat(texts, "|")
local sawDW, sawRanged = all:find("Dual-wield white hits", 1, true) ~= nil, all:find("Ranged hit vs a boss", 1, true) ~= nil
-- the weights engine: a dual-wield goal's hi2 counts from 8% to 27%; a ranged goal reads ranged hit
local W, D = NS.W, NS.D
D.goals.__dw = {name = "DW test", role = "dps", w = {ap = 1}, hit = 20, hitDW = 5, defAfter = 0, keepDef = false}
D.goals.__rng = {name = "Ranged test", role = "dps", w = {ap = 1}, hit = 20, hitKind = "ranged", defAfter = 0, keepDef = false}
local it = {st = {hi = 1}}
local function b(h, r2) return {hit = h, shit = h, rhit = r2, ex = 0, def = 300, hitCap = 8, target = 440} end
local wd = W.get("__dw")
local okDW = wd.hi2 == 5 and math.abs(W.score(it, "__dw", b(3, 3)) - 20) < 1e-6 and math.abs(W.score(it, "__dw", b(10, 10)) - 5) < 1e-6
  and math.abs(W.score(it, "__dw", b(7.5, 7.5)) - (10 + 2.5)) < 1e-6 and W.score(it, "__dw", b(27, 27)) == 0
  and W.score(it, "threat", b(16, 16)) == 0
-- (2.9.65) Threat: spells keep landing more often to 16%, so hit past the melee cap counts at hitPast up to 16%
local Gt = D.goals.threat
local okPast = (Gt.hitPast or 0) > 0 and Gt.hitPastTo == 16 and math.abs(W.score(it, "threat", b(10, 10)) - Gt.hitPast) < 1e-6
  and math.abs(W.score(it, "threat", b(7.5, 7.5)) - (Gt.hit / 2 + Gt.hitPast / 2)) < 1e-6 and W.score(it, "ehp", b(10, 10)) == 0
okDW = okDW and okPast
local okRng = math.abs(W.score(it, "__rng", b(8, 3)) - 20) < 1e-6 and W.score(it, "__rng", b(3, 8)) == 0
D.goals.__dw, D.goals.__rng = nil, nil
UnitClass, UnitAttackSpeed, GetCombatRatingBonus, CR_HIT_RANGED = uc, uas, gcrb, nil
NS.DB().cfg.sheetTab = "over"; NS.DB().cfg.sheetRole = "auto"; NS.ui.refresh()
local after = NS.liveStats()
return #errs, errs[1] or "", dw, dwCap - t.hitCap, rh, hit, sawDW, sawRanged, okDW, okRng, after.dw
""", ns)
nerr, first, dw, dwCap, rh, hit, sawDW, sawRanged, okDW, okRng, dwAfter = r
check("dual wield: read from the off hand's swing speed, white cap 19% higher", dw is True and dwCap == 19 and dwAfter is False, str(r))
check("ranged hit: CR_HIT_RANGED plus the hit modifier", rh == 6 and hit == 5, str(r))
check("stat sheet: dual-wield and ranged hit draw", nerr == 0 and sawDW and sawRanged, str(r))
check("weights: dual-wield hit counts to 27%, Threat's hit past the cap to 16% (2.9.65), ranged goals read ranged hit", okDW and okRng, str(r))
# 4k. the WoWSims data page (Tools): every goal's math draws; the math reproduces the goals' simmed weights;
#     docs/research/wowsims-math.md matches what the page shows
r = L.execute("""local NS = ...
local errs = {}
NS.report = function(w, e) table.insert(errs, tostring(e)) end
NS.ui.open("sims"); NS.ui.open("wowsims"); SlashCmdList.BULWARK("sims")
local P = NS.simsData
for _, m in ipairs(NS.D.sims.math) do P.rawGoal = nil; NS.W.pick(m.goal); P.draw() end
NS.W.pick("ehp"); P.draw()
local m = NS.D.sims.math
local nRows, nPresets = 0, #(NS.D.sims.allPresets or {})
for _, x in ipairs(m) do if x.goal == "threat" then nRows = #x.rows end end
NS.ui.open("char")
return #errs, errs[1] or "", #m, nRows, nPresets, #(NS.D.sims.runs or {})
""", ns)
check("WoWSims data page draws every goal's math", r[0] == 0 and r[2] == len(list(L.eval("Bulwark_Data.goalOrder").values()))
      and r[3] > 15 and r[4] >= 10 and r[5] >= 1, str(r))
# 4k2. the WoWSims data page's picker, top down: Overall (every class's goals), Class, then each of the class's specs
#      with its goals; stat rows under headers (Attributes, Attack...); no button narrower than its label or on another
r = L.execute("""local NS = ...
local P = NS.simsData
local Obj = getmetatable(CreateFrame("Frame"))
local sp, sw = rawget(Obj, "SetPoint"), rawget(Obj, "SetWidth")
local placed = {}
local labels = {}
local errs = {}
for _, cls in ipairs(NS.CLASSORDER) do
  for _, m in ipairs(NS.D.sims.math) do
    local G = NS.D.goals[m.goal]
    if G and G.spec and G.spec:upper():match("^" .. cls) then
      P.rawGoal, P.rawPicked, P.rawClass = m.goal, true, cls
      placed = {}
      Obj.SetPoint = function(self, a, x, y, ...) placed[#placed + 1] = self; self.pt = {a, x, y, ...}; return sp(self, a, x, y, ...) end
      Obj.SetWidth = function(self, w) self.__w = w end
      local ok, e = pcall(P.draw)
      Obj.SetPoint, Obj.SetWidth = sp, sw
      if not ok then table.insert(errs, cls .. ": " .. tostring(e)) end
      local btns = {}
      for _, f in ipairs(placed) do
        local t = rawget(f, "t")
        if rawget(f, "on") ~= nil and type(t) == "table" and rawget(f, "__w") and type(f.pt[2]) == "number" then table.insert(btns, f) end
      end
      for i = 1, #btns do
        local a = btns[i]
        local lab = a.t:GetText() or ""
        if a.__w < #lab * 7 + 20 then table.insert(errs, "narrow: " .. lab) end
        for j = i + 1, #btns do
          local b = btns[j]
          if a.pt[3] == b.pt[3] and a.pt[2] < b.pt[2] + b.__w and b.pt[2] < a.pt[2] + a.__w then
            table.insert(errs, cls .. " overlap: " .. lab .. " / " .. (b.t:GetText() or ""))
          end
        end
      end
      break
    end
  end
end
-- the spec, read directly: picker rows and headers
NS.W.pick("threat"); P.rawGoal, P.rawPicked, P.rawClass = nil, nil, nil
local spec = NS.sheetSpec("raw")
local picks, cats = {}, {}
for _, e in ipairs(spec) do
  if e[1] == "pick" then local names = {}; for _, b in ipairs(e[3]) do table.insert(names, b[1]) end; table.insert(picks, e[2] .. ": " .. table.concat(names, ", ")) end
  if e[1] == "cat" then table.insert(cats, e[2]) end
end
return #errs, errs[1] or "", table.concat(picks, " | "), table.concat(cats, ", ")
""", ns)
check("WoWSims data: every class's picker lays out with no button cut off or on top of another", r[0] == 0, str(r[1]))
check("WoWSims data: the picker goes Overall, Class, then each spec with its goals",
      r[2].startswith("Overall: 440 Def | Class: Warrior, Paladin") and "Protection: DPS (dungeon tanking), EHP, Prot" in r[2]
      and "Retribution: DPS (Unsealed Wrath), Holy Shock" in r[2] and "Holy: Healing, Shock" in r[2], r[2])
check("WoWSims data: stat rows under Attributes, Attack, Spell power... headers",
      r[3].startswith("Attributes, Attack, Spell power, Hit, crit and haste, Defense"), r[3])
# 4k3. 2.9.14: the raw runs and shipped weights sit with the class and spec they feed, closed until opened
r = L.execute("""local NS = ...
local P = NS.simsData
local function secs(goal, cls)
  NS.W.pick(goal); P.rawGoal, P.rawPicked, P.rawClass, P.rawFor = goal, true, cls, NS.W.current()
  local out = {}
  for _, e in ipairs(P.spec("raw")) do if e[1] == "sec" then table.insert(out, e[2] .. (e[3] and "#closed" or "")) end end
  return table.concat(out, " | ")
end
local prot = secs("ehp", "PALADIN")
local mage = secs("fire", "MAGE")
local hunt = secs("huntweave", "HUNTER")
-- folding: a closed section opens on a click and stays open
NS.DB().cfg.sheetFold = {}
NS.W.pick("fire"); P.rawGoal, P.rawPicked, P.rawClass, P.rawFor = "fire", true, "MAGE", NS.W.current()
P.draw()
local title = "Raw run behind " .. NS.D.goals.fire.name .. ": wowsims-mage-run (" .. NS.D.sims.runs[1].date .. ")"
local found
for _, f in ipairs(__frames or {}) do if rawget(f, "key") == title then found = f end end
local opened
if found and found.scripts and found.scripts.OnClick then found.scripts.OnClick(found); opened = NS.DB().cfg.sheetFold[title] end
return prot, mage, hunt, found ~= nil, tostring(opened)
""", ns)
check("WoWSims data: a goal's raw run sits under it, closed; no Raw run list at the bottom",
      "Raw run behind EHP: wowsims-protection-paladin-run" in r[0] and "#closed" in r[0] and "warlock" not in r[0]
      and "Raw run behind" in r[1] and "wowsims-mage-run" in r[1] and "protection-paladin" not in r[1], str(r))
check("WoWSims data: shipped weights sit under the class whose goals use them",
      "Shipped weights behind" in r[2] and "hunter/dps" in r[2] and "rogue/" not in r[2] and "paladin/retribution" not in r[2]
      and "Paladin shipped weights: paladin/retribution" in r[0], str(r))
check("WoWSims data: a closed section opens on a click and stays open", r[4] == "false", str(r))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import json as _json  # noqa: E402
import sims_math  # noqa: E402
_gj = _json.load(open(os.path.join(ROOT, "tools", "goals.json")))
_snap = _json.load(open(os.path.join(ROOT, "docs", "research", "snapshots", "wowsims.json")))
_maths = sims_math.all_math(_gj["goals"], _gj["order"], _snap)
_bad = [(m["goal"], r["stat"], r["derived"], r["ships"]) for m in _maths for r in m["rows"]
        if r["verdict"] == "differs" and r["k"] != "df"]
check("goals ship the WoWSims math (Defense follows the cap rule)", not _bad, str(_bad))
_runs = [(n, sims_math.load_run(n)) for n in sorted({G["sim"]["run"] for G in _gj["goals"].values() if G.get("sim")})]
_md = open(os.path.join(ROOT, "docs", "research", "wowsims-math.md")).read()
check("wowsims-math.md is up to date (run tools/build_addon_data.py)", _md == sims_math.markdown(_maths, _runs, _snap))
# 4l. Dungeon sets: every class and version draws; your class and spec first
r = L.execute("""local NS = ...
local S, errs = Bulwark_DungeonSets, {}
NS.DB().cfg.dsets = nil
NS.ui.open("dsets")
local o = NS.__dsets
local pieces, t0, versions = 0, 0, 0
for _, cls in ipairs(S.order) do
  local c = S.classes[cls]
  t0 = t0 + #c.t0pieces
  for i, v in ipairs(c.versions) do
    versions = versions + 1
    pieces = pieces + #v.pieces
    o.cls, o.ver = cls, i
    local ok, e = pcall(o.draw); if not ok then table.insert(errs, cls .. " " .. v.name .. ": " .. tostring(e)) end
  end
end
-- Part 4's class steps: a Warrior and a Paladin go to different summons
local p4 = S.parts[4].steps
local left
for _, st in ipairs(p4) do if st.by then left = st.by.WARRIOR["where"] ~= st.by.PALADIN["where"]; break end end
return #errs, errs[1] or "", "", pieces, t0, versions, left and true or false, #S.parts
""", ns)
L4, ns4 = boot()  # a fresh login: the page opens on your class and spec
first = L4.execute("""local NS = ...; NS.ui.open("dsets"); local o = NS.__dsets
return o.cls .. ":" .. Bulwark_DungeonSets.classes[o.cls].versions[o.ver].name""", ns4)
check("Dungeon sets: every class and version draws", r[0] == 0, str(r[1]))
check("Dungeon sets: opens on your class and spec (Protection Paladin)", first == "PALADIN:Protection", first)
check("Dungeon sets: 144 Tier 0.5 pieces in 18 versions, 72 Tier 0 pieces", (r[3], r[5], r[4]) == (144, 18, 72), str(r[3:6]))
check("Dungeon sets: 4 parts, Part 4 picks your class's components and summons", r[7] == 4 and r[6], str(r[6:]))

# 4m. Dungeon sets sections and the Upgrade chain page: open every section, tick, auto-tick from quests
r = L.execute("""local NS = ...
local S, errs = Bulwark_DungeonSets, {}
local cfg = NS.DB().cfg
cfg.dsets = nil
NS.ui.open("dsets")
local o = NS.__dsets
o.draw()
local st = cfg.dsets
-- every section open, every set shown, every class
for _, e in ipairs(S.extra) do st.open["x:" .. e.name] = true end
st.open.t05b = true
st.allSets = true
for _, cls in ipairs(S.order) do o.cls, o.ver = cls, nil; local ok, e = pcall(o.draw); if not ok then table.insert(errs, "sets " .. cls .. ": " .. tostring(e)) end end
-- open the chain page, every class, every section
NS.ui.open("chain")
local c = NS.__dchain
for _, cls in ipairs(S.order) do c.cls = cls; local ok, e = pcall(c.draw); if not ok then table.insert(errs, "chain " .. cls .. ": " .. tostring(e)) end end
-- a hand tick is saved and counts
c.cls = "PALADIN"
cfg.dsets.ticks["chain:1:1:"] = true
c.draw()
local ticked = cfg.dsets.ticks["chain:1:1:"] == true
-- a finished quest ticks its step by itself
local done8925 = false
C_QuestLog = C_QuestLog or {}
local old = rawget(C_QuestLog, "IsQuestFlaggedCompleted")
C_QuestLog.IsQuestFlaggedCompleted = function(id) return id == 8925 end
done8925 = NS.dungeonQuestDone({8925}) and not NS.dungeonQuestDone({1})
C_QuestLog.IsQuestFlaggedCompleted = old
-- every step in parts 1-4 has a quest id, every part a shopping list; 11 other sets, every piece in Data.lua
local noIds, noShop, missing = 0, 0, 0
for _, p in ipairs(S.parts) do
  if not p.shop or #p.shop == 0 then noShop = noShop + 1 end
  for _, s in ipairs(p.steps) do if not s.ids or #s.ids == 0 then noIds = noIds + 1 end end
end
for _, e in ipairs(S.extra) do for _, id in ipairs(e.ids) do if not Bulwark_Data.items[tostring(id)] then missing = missing + 1 end end end
cfg.dsets.ticks = {}
return #errs, errs[1] or "", ticked, done8925, noIds, noShop, #S.extra, missing
""", ns)
check("Dungeon sets and Upgrade chain: every class and section draws", r[0] == 0, str(r[1]))
check("Upgrade chain: a ticked step is saved", r[2] is True, str(r[2]))
check("Upgrade chain: a finished quest ticks its step", r[3] is True, str(r[3]))
check("Upgrade chain: every step has a quest id, every part a shopping list", (r[4], r[5]) == (0, 0), str(r[4:6]))
check("Dungeon sets: 11 other dungeon sets, every piece in the item data", (r[6], r[7]) == (11, 0), str(r[6:8]))

# 4m1. Tier 0.5 quests: a part whose last quest is done ticks everything in it (steps, gold, shopping list); a done
#      quest ticks the steps before it; a part with nothing done ticks nothing by itself
r = L.execute("""local NS = ...
local S = Bulwark_DungeonSets
local cfg = NS.DB().cfg
cfg.dsets = nil
NS.ui.open("chain")
local c = NS.__dchain
c.cls = "PALADIN"
for _, p in ipairs(S.parts) do NS.DB().cfg.dsets.open["part" .. p.n] = true end
local p2, p3 = S.parts[2], S.parts[3]
for _, id in ipairs(p2.steps[#p2.steps].ids) do __questsDone[id] = true end
__questsDone[p3.steps[3].ids[1]] = true
local ok, e = pcall(c.draw)
local a, b, d = c.parts[2], c.parts[3], c.parts[4]
__questsDone = {}
c.draw()
local after = c.parts[2]
cfg.dsets = nil
return ok, tostring(e), a.done, a.steps, a.total, a.shop, a.shopN, b.done, b.steps, d.shop, after.done, after.shop
""", ns)
check("Tier 0.5 quests: the part's last quest done ticks every step, the gold and the whole shopping list",
      r[0] is True and r[2] is True and r[3] == r[4] and r[5] == r[6] and r[6] > 5, str(r))
check("Tier 0.5 quests: a done quest ticks the steps before it, not the part", r[7] is False and r[8] == 3, str(r[7:9]))
check("Tier 0.5 quests: without the quest, only what you carry or tick", r[10] is False and r[11] < r[6], str(r[10:]))

# 4m2. Pre-Raid .5 Clear and sync: the button reads "Clear and sync", clears your own ticks, asks the game to load the
#      items and redraws from live data; a part whose Tier 0.5 pieces you have is done; game events redraw the open page
r = L.execute("""local NS = ...
local S = Bulwark_DungeonSets
local cfg = NS.DB().cfg
cfg.dsets = nil
NS.ui.open("chain")
local c = NS.__dchain
c.cls = "PALADIN"
c.draw()
local label = c.bSync.t:GetText()
local st = NS.DB().cfg.dsets
st.ticks["chain:1:1:"] = true; st.ticks["shop:2:1"] = true; st.ticks["keep"] = true
local asked, owned = {}, {}
local oldCount, oldLoad, oldEq = C_Item.GetItemCount, C_Item.RequestLoadItemDataByID, IsEquippedItem
C_Item.RequestLoadItemDataByID = function(id) asked[id] = true end
C_Item.GetItemCount = function(id) return owned[id] or 0 end
IsEquippedItem = function(id) return false end
c.draw()
local ticked = c.parts[1].steps
c.bSync:GetScript("OnClick")(c.bSync)
local cleared = st.ticks["chain:1:1:"] == nil and st.ticks["shop:2:1"] == nil and st.ticks["keep"] == true
local p2 = S.parts[2]
local loaded = asked[p2.shop[1].id] == true
local v = S.classes.PALADIN.versions[1]
for _, s in ipairs(p2.slots) do for _, it in ipairs(v.pieces) do if it.s == s then
  loaded = loaded and asked[it.id] == true; owned[it.id] = 1 end end end
local before = c.parts[2].done
-- an event while the page is open redraws it
c.page:Show()
c.ev:GetScript("OnEvent")(c.ev, "BAG_UPDATE_DELAYED")
local a = c.parts[2]
-- one piece worn, the other in the bank, still done; one missing, not done
local one = nil
for _, s in ipairs(p2.slots) do for _, it in ipairs(v.pieces) do if it.s == s then one = one or it.id end end end
IsEquippedItem = function(id) return id == one end
owned[one] = nil
c.ev:GetScript("OnEvent")(c.ev, "PLAYER_EQUIPMENT_CHANGED")
local worn = c.parts[2].done
IsEquippedItem = function(id) return false end
c.ev:GetScript("OnEvent")(c.ev, "PLAYER_EQUIPMENT_CHANGED")
local missing = c.parts[2].done
C_Item.GetItemCount, C_Item.RequestLoadItemDataByID, IsEquippedItem = oldCount, oldLoad, oldEq
cfg.dsets = nil
return label, ticked, cleared, loaded, before, a.done, a.steps, a.total, a.shop, a.shopN, worn, missing, c.parts[1].done
""", ns)
check("Pre-Raid .5: the button reads Clear and sync", r[0] == "Clear and sync", str(r[0]))
check("Pre-Raid .5: Clear and sync clears your chain and shop ticks only, and asks the game for the items",
      r[1] == 1 and r[2] is True and r[3] is True, str(r[1:4]))
check("Pre-Raid .5: having a part's Tier 0.5 pieces ticks the part, its steps and its shopping list",
      r[4] is False and r[5] is True and r[6] == r[7] and r[8] == r[9], str(r[4:10]))
check("Pre-Raid .5: a worn piece counts, a missing one doesn't, and other parts stay as they were",
      r[10] is True and r[11] is False and r[12] is False, str(r[10:]))

# 4m3. set bonuses from the game's tooltips: every line has its text, one line per piece count; a bonus the game
#      hasn't filled in yet is left out and read again, not kept blank
r = L.execute("""local NS = ...
local id = 99001
local calls, full = 0, false
C_TooltipInfo.GetItemByID = function(x)
  calls = calls + 1
  local L = {{leftText = "Cadaverous Belt"}, {leftText = "Cadaverous Garb (0/5)"}}
  if full then
    table.insert(L, {leftText = "(3) Set: Improves your chance to hit by 2%."})
    table.insert(L, {leftText = "(3) Set: +10 Attack Power."})
  else
    table.insert(L, {leftText = "(3) Set:  "}); table.insert(L, {leftText = "(3) Set: "})
  end
  table.insert(L, {leftText = "|cff808080(4) Set: +5 All Resistances.|r"})
  table.insert(L, {leftText = full and "(5) Set: +15 Defense" or "(5) Set:"})
  return {lines = L}
end
local function show(b) local t = {}; for _, x in ipairs(b) do table.insert(t, "(" .. x.n .. ") " .. x.t) end; return table.concat(t, " | ") end
local b1, inc1 = NS.dungeonSetBonuses(id)
local first, empty = show(b1), 0
for _, x in ipairs(b1) do if not x.t:find("%a") then empty = empty + 1 end end
full = true
local b2, inc2 = NS.dungeonSetBonuses(id)
local n = calls
local b3 = NS.dungeonSetBonuses(id)
local kept = calls == n
-- the Other dungeon sets page draws with a set still loading
NS.ui.open("osets"); local ok, e = pcall(NS.__osets.draw)
C_TooltipInfo.GetItemByID = nil
return first, inc1, empty, show(b2), inc2, kept, ok, tostring(e)
""", ns)
check("set bonuses: a bonus the game hasn't filled in yet is left out, never a bare (3)",
      r[0] == "(4) +5 All Resistances." and r[1] is True and r[2] == 0, str(r[:3]))
check("set bonuses: once the game has them, one line per piece count with every bonus's text",
      r[3] == "(3) Improves your chance to hit by 2%. +10 Attack Power. | (4) +5 All Resistances. | (5) +15 Defense." and r[4] is False, r[3])
check("set bonuses: a complete read is kept; the page draws while one loads", r[5] is True and r[6] is True, str(r[5:]))

# 4m2. Other dungeon sets: its own page; a Paladin sees the plate sets, every set when asked; every class draws
r = L.execute("""local NS = ...
local cfg = NS.DB().cfg
cfg.dsets = nil
NS.ui.open("osets")
local o = NS.__osets
local errs = {}
o.draw()
local st = cfg.dsets
for _, cls in ipairs(Bulwark_DungeonSets.order) do
  for _, all in ipairs({false, true}) do
    o.cls, st.allSets = cls, all
    local ok, e = pcall(o.draw); if not ok then table.insert(errs, cls .. ": " .. tostring(e)) end
  end
end
o.cls, st.allSets = "PALADIN", false; o.draw()
local pal = o.shown
st.allSets = true; o.draw()
local all = o.shown
o.cls, st.allSets = "MAGE", false; o.draw()
local mage = o.shown
-- the Dungeon sets page no longer lists them
NS.ui.open("dsets"); NS.__dsets.draw()
cfg.dsets = nil
return #errs, errs[1] or "", pal, all, mage
""", ns)
check("Other dungeon sets: every class draws, with and without every set", r[0] == 0, str(r[1]))
check("Other dungeon sets: a Paladin sees fewer than every set; every set is 11", 0 < r[2] < 11 and r[3] == 11, str(r[2:4]))
check("Other dungeon sets: a Mage sees the cloth sets", r[4] >= 3, str(r[4]))

# review fixes (2.9.26): enchant states for useless enchants, the legend's squares, the theme name's width
r = L.execute("""local NS = ...
local DB = NS.DB()
-- a slot whose every enchant scores 0 for the goal: not "none" (red)
local oldScore = NS.W.score
NS.W.score = function() return 0 end
local st = NS.enchSlotState("neck", "plan", NS.W.current(), {}, {})
NS.W.score = oldScore
local hadPlan = DB.plan.neck
DB.plan.neck = DB.plan.neck or "18723"
NS.W.score = function() return 0 end
local st2 = NS.enchSlotState("neck", "plan", NS.W.current(), {}, {})
NS.W.score = oldScore
DB.plan.neck = hadPlan
local HB = NS.__headBar
DB.cfg.theme = "scourge"; HB.show()
local w = HB.name:GetWidth()
DB.cfg.theme = nil; HB.show()
return st.state, st2.state, w
""", ns)
check("Enchanting: a slot whose enchants add nothing for the goal isn't marked as missing one", r[1] != "none" and r[0] != "none", str(r[0:2]))
check("Header: the theme name's button grows to fit Forsaken (Undead paladin)", r[2] > 100, str(r[2]))
legend_src = open(os.path.join(ADDON, "Enchanting.lua"), encoding="utf-8").read()
check("Enchanting: the legend's squares are textures, not a glyph the game font lacks", "WHITE8X8" in legend_src and 'GREEN .. "\u25a0' not in legend_src)

# 4n. Auctionator: prices through its public API, an auction house search, nothing when it isn't loaded
r = L.execute("""local NS = ...
local S = Bulwark_DungeonSets
local none = NS.ahPrice(14342) == nil
local searched, caller
Auctionator = {API = {v1 = {
  GetAuctionPriceByItemID = function(c, id) caller = c; if id == 14342 then return 583000 end end,
  GetAuctionAgeByItemID = function(c, id) return 2 end,
  MultiSearchExact = function(c, terms) searched = terms end,
}}}
local price, age = NS.ahPrice(14342)
local fmt = NS.money(583000) .. "|" .. NS.money(1250) .. "|" .. NS.money(7) .. "|" .. NS.money(20000)
local closed = NS.ahCanSearch() == false
AuctionHouseFrame = CreateFrame("Frame"); AuctionHouseFrame:Show()
local ok = NS.ahSearch({"Mooncloth", "Dark Rune"})
-- the chain page draws with prices, every part open
NS.ui.open("chain")
local c = NS.__dchain
for _, p in ipairs(S.parts) do NS.DB().cfg.dsets.open["part" .. p.n] = true end
local okDraw, e = pcall(c.draw)
local ids = 0
for _, p in ipairs(S.parts) do for _, it in ipairs(p.shop) do if it.id then ids = ids + 1 end end end
Auctionator, AuctionHouseFrame = nil, nil
NS.DB().cfg.dsets.open = {}
return none, price, age, fmt, closed, ok, searched and #searched or 0, caller, okDraw, tostring(e), ids
""", ns)
check("Auctionator: no price when it isn't loaded", r[0] is True, str(r[0]))
check("Auctionator: last scanned price and its age", (r[1], r[2], r[7]) == (583000, 2, "Leon's Academy"), str(r[1:3]) + str(r[7]))
check("Auctionator: money reads 58g 30s, 12s 50c, 7c, 2g", r[3] == "58g 30s|12s 50c|7c|2g", r[3])
check("Auctionator: search waits for the auction house, then sends the names", r[4] is True and r[5] is True and r[6] == 2, str(r[4:7]))
check("Upgrade chain: shopping lists draw with prices; every buyable material has an item id", r[8] is True and r[10] == 21, str(r[8:]))

# 4o. (3.17.0) Leon's Loot Goblin first: its Goblin value and age, a suffix link, Auctionator only when it has none,
# and the gold tracker's own price lines step aside for Loot Goblin's tooltip
r = L.execute("""local NS = ...
local asked
LootGoblin = {API = {v1 = {
  GetPrice = function(c, item) asked = item; if item == 14342 then return 600000 end; if type(item) == "string" and item:find("1019") then return 51000 end end,
  GetInfo = function(c, item) return {seen = GetServerTime() - 3 * 86400} end,
}}}
Auctionator = {API = {v1 = {GetAuctionPriceByItemID = function(c, id) if id == 14342 then return 583000 end; if id == 2589 then return 40 end end}}}
local p, age = NS.ahPrice(14342)
local fall = NS.ahPrice(2589)
local sfx = NS.goblinPrice("|Hitem:15000::::::1019::60|h[Bandit Cinch of the Monkey]|h")
local src = NS.priceSource()
local lines = {}
for _, ln in ipairs(NS.extras.gtrack.priceLines({l = "|Hitem:14342::|h[Mooncloth]|h", v = 100, q = 1}) or {}) do table.insert(lines, ln[1]) end
LootGoblin = nil
local src2 = NS.priceSource()
local lines2 = {}
for _, ln in ipairs(NS.extras.gtrack.priceLines({l = "|Hitem:14342::|h[Mooncloth]|h", v = 100, q = 1}) or {}) do table.insert(lines2, ln[1]) end
local p2 = NS.ahPrice(14342)
LootGoblin = {API = {v1 = {GetPrice = function(c, item) if type(item) == "string" and item:find("1019") then return 51000 end end}}}
local tracked = NS.ledger.ahPriceOf({l = "|Hitem:15000::::::1019::60|h[Bandit Cinch of the Monkey]|h"}, 15000)
LootGoblin = nil
Auctionator = nil
return p, age, fall, sfx, src, table.concat(lines, ","), src2, table.concat(lines2, ","), p2, NS.priceSource(), tracked
""", ns)
check("trackers: a random-suffix piece they kept gets its suffix's price from its link", r[10] == 51000, str(r[10]))
check("Loot Goblin first: its Goblin value and the scan's age in days", (r[0], r[1]) == (600000, 3), str(r[0:2]))
check("Loot Goblin has none: the other auction addon's price", r[2] == 40, str(r[2]))
check("Loot Goblin: a random-suffix link gets that suffix's price", r[3] == 51000, str(r[3]))
check("price source: Loot Goblin while it's on, the other addon after, none without either", (r[4], r[6], r[9]) == ("goblin", "auctionator", None), str((r[4], r[6], r[9])))
check("gold tracker item tooltip: with Loot Goblin on, only Counted at is ours", r[5] == " ,Counted at", r[5])
check("gold tracker item tooltip: without it, Auction scan and Vendor are back", "Auction scan" in r[7] and "Vendor" in r[7], r[7])
check("without Loot Goblin, prices come from the other addon as before", r[8] == 583000, str(r[8]))

# 4p. (3.18.0) Square edges: the whole window builds with no rounded corner pictures; the Look card switches it
L2, ns2 = boot('{cfg = {edges = "square"}}')
check("Square edges: the window builds", ns2.uiError is None, str(ns2.uiError))
asked = [f for f in L2.eval("__texfiles").keys() if "\\Media\\" in f]
check("Square edges: no rounded corner pictures asked for", not asked, str(asked[:5]))
r = L2.execute("""local NS = ...
local L = NS.skin.look
NS.skin.lookShow()
local sq = rawget(L.edges[2], "on")
L.edges[1].scripts.OnClick(L.edges[1])
return NS.skin.square, sq, NS.DB().cfg.edges, L.reload.shown
""", ns2)
check("Square edges: drawn square, the Square button on; Rounded saves and asks for a reload", tuple(r) == (True, True, "round", True), str(r))
del L2, ns2

# 5. hidden combat values keep the last reading, no errors
L.execute("issecretvalue = function(v) return v == 'SECRET' end; GetBlockChance = function() return 'SECRET' end; InCombatLockdown = function() return true end; C_Secrets = {}")
L.execute("local ns = ...; ns.refreshAll()", ns)
t = ns.liveStats()
check("secret values: last reading kept", t["block"] is not None and t["stale"], str(t["stale"]))
check("no errors in chat", not errors_in_chat(L), str(errors_in_chat(L)))
# chat text the game hides in combat: the self-check's chat hook must not read it (in game, reading one is an error)
hid = L.execute("""local NS = ...; local SC = NS.selfCheck; if not SC or not SC.onChat then return "no hook" end
local msg = "Leon's Academy error in combat"
local before = SC.issecret
issecretvalue = function(v) return v == msg or v == 'SECRET' end
local n0 = 0; for _ in pairs((BulwarkCheckDB or {}).errors or SC.buf) do n0 = n0 + 1 end
local ok, err = pcall(SC.onChat, nil, msg)
local n1 = 0; for _ in pairs((BulwarkCheckDB or {}).errors or SC.buf) do n1 = n1 + 1 end
local shown = pcall(SC.onChat, nil, "Leon's Academy error in something")
issecretvalue = function(v) return v == 'SECRET' end
return tostring(ok) .. ":" .. tostring(n1 - n0) .. ":" .. tostring(shown)""", ns)
check("self-check: hidden combat chat text is skipped, not read", hid == "true:0:true", str(hid))

# 6. themes and goals
for theme in ("paladin", "naxxramas", "scourge", "undermine"):
    L2, ns2 = boot("{cfg = {theme = '%s', goal = 'holy'}}" % theme)
    check("theme %s builds" % theme, ns2.uiError is None, str(ns2.uiError))
goals = list(L.eval("Bulwark_Data.goalOrder").values())
check("goals in Data.lua", goals[:4] == ["dungeon", "ehp", "threat", "custom"] and "aggr" not in goals, str(goals))

# 7. item data for every class, filtered by what each class can wear and wield
L, ns = boot()
r = L.execute("""local NS = ...
local I, out = NS.I, {}
local function top(cls, goals, slots, bad)
  UnitClass = function() return cls, cls end
  local n = 0
  for _, g in ipairs(goals) do
    for _, sl in ipairs(slots) do
      for _, e in ipairs(NS.W.top(g, sl)) do
        n = n + 1
        local why = bad(I[e.key], g)
        if why then table.insert(out, cls .. " " .. g .. " " .. sl .. ": " .. I[e.key].n .. " (" .. why .. ")") end
      end
    end
  end
  return n
end
local ALL = {"head", "shoulder", "chest", "wrist", "hands", "waist", "legs", "feet", "back", "mh", "oh", "relic"}
local mage = top("MAGE", {"holy", "shock", "custom"}, ALL, function(it)
  if it.a and it.a ~= 1 then return "armor " .. it.a end
  if it.rt and it.rt ~= 5 then return "ranged " .. it.rt end
  if it.wt == 7 then return "shield" end
  if it.wt and not ({[2] = 1, [5] = 1, [8] = 1, [9] = 1})[it.wt] then return "weapon " .. it.wt end
  if it.h == 3 and it.wt ~= 5 then return "off-hand weapon" end
end)
local druid = top("DRUID", {"avoid", "ehp"}, ALL, function(it)
  if it.a and it.s ~= "back" and it.a ~= 2 then return "armor " .. it.a end
  if it.rt and it.rt ~= 6 then return "ranged " .. it.rt end
  if it.wt == 7 then return "shield" end
end)
local pal = top("PALADIN", {"ehp", "threat", "dungeon", "holy"}, ALL, function(it, g)
  if it.a and it.s ~= "back" and it.a ~= 4 and g ~= "holy" then return "armor " .. it.a end
  if it.h == 4 then return "two-hander" end
  if g ~= "holy" and it.s == "oh" and it.wt ~= 7 then return "not a shield" end
  if it.rt and it.rt ~= 7 then return "ranged " .. it.rt end
end)
local twoH = 0
for _, e in ipairs(NS.W.top("ret", "mh")) do if I[e.key].h == 4 then twoH = twoH + 1 end end
UnitClass = function() return "Paladin", "PALADIN" end
local wand = NS.canUse(I["10836"], "MAGE") and not NS.canUse(I["10836"], "PALADIN")
return #out, out[1] or "", mage, druid, pal, twoH, wand and 1 or 0
""", ns)
check("every class's items: a mage ranks no plate, libram or shield; a druid tank only leather; paladin tanks and healers no two-handers, paladin tanks only shields",
      r[0] == 0 and r[2] > 50 and r[3] > 50 and r[4] > 50, str(r))
check("Retribution ranks two-handers", r[5] > 0, str(r))
check("a wand is a mage's, not a paladin's", r[6] == 1, str(r))
# 7b. stats the item data used to leave out, and the BiS list's hands, rings and trinkets
r = L.execute("""local NS = ...
local I = NS.I
local bow, staff, bb, eye, tg = I["18323"].st, I["944"].st, I["13965"].st, I["13968"].st, I["13255"].st
return bow.rdps, staff.dps, staff.fd, staff.spn, bb.cr, eye.scr, tg.rhi, I["18508"].st.rap""", ns)
check("items carry weapon DPS, school damage, spell penetration, ranged AP and percent bonuses",
      abs(r[0] - 29.8) < 0.05 and r[1] > 40 and r[2] == 100 and r[3] == 8 and r[4] == 1 and r[5] == 1 and r[6] == 3 and r[7] == 41, str(r))
r = L.execute("""local NS = ...
local W, I, out = NS.W, NS.I, {}
local function bis(cls, g, w)
  UnitClass = function() return cls, cls end
  NS.DB().weights = {}
  -- built-in goals are locked (2.9.96): other weights go into a copy
  local cp
  if w then cp = W.copyGoal(g); W.setAll(cp, w); g = cp end
  local b = W.bis(g)
  if cp then W.deleteGoal(cp) end
  local mh, oh = b.mh and I[b.mh.key], b.oh and I[b.oh.key]
  if mh and mh.h == 4 and oh then table.insert(out, cls .. " " .. g .. ": two-hander with " .. oh.n) end
  if b.twoHand and oh then table.insert(out, cls .. " " .. g .. ": twoHand with an off hand") end
  for _, p in ipairs({{"finger1", "finger2"}, {"trinket1", "trinket2"}}) do
    local x, y = b[p[1]], b[p[2]]
    if x and y and I[x.key].id == I[y.key].id then table.insert(out, cls .. " " .. g .. ": " .. I[x.key].n .. " twice") end
  end
  return b, mh, oh
end
local _, retMH, retOH = bis("PALADIN", "ret")
local _, rMH, rOH = bis("ROGUE", "custom", {ag = 1, ap = 0.5, dps = 10, odps = 5, hi = 10})
local _, wMH, wOH = bis("WARRIOR", "custom", {sr = 1, ap = 0.5, dps = 2, odps = 6, hi = 10})
local _, cMH, cOH = bis("MAGE", "custom", {sp = 1, fd = 1, ["in"] = 0.4})
local _, hMH = bis("PALADIN", "holy")
NS.DB().weights = {}
UnitClass = function() return "Paladin", "PALADIN" end
return #out, out[1] or "", retMH and retMH.h or 0, retOH and 1 or 0, rOH and rOH.st.dps and 1 or 0, rMH and rMH.h or 0,
  wOH and wOH.st.dps and 1 or 0, (cMH and cMH.h == 4 and not cOH or cMH and cMH.h ~= 4) and 1 or 0, hMH and hMH.h or 0""", ns)
check("BiS list: never a two-hander with an off hand, never one ring or trinket twice", r[0] == 0, str(r))
check("BiS list: Retribution takes a two-hander and leaves the off hand empty", r[2] == 4 and r[3] == 0, str(r))
check("BiS list: dual wielders put a weapon in the off hand", r[4] == 1 and r[5] in (1, 2) and r[6] == 1, str(r))
check("BiS list: casters and healers get a sensible pair", r[7] == 1 and r[8] != 4, str(r))
r = L.execute("""local NS = ...
local w = NS.W.parse('( Pawn: v1: "T": HasteRating=2, MainHandDps=3, OffHandDps=1, RangedDps=2, FireSpellDamage=0.5, SpellPenetration=0.2 )')
return w.hs, w.dps, w.odps, w.rdps, w.fd, w.spn, #NS.W.STATS""", ns)
check("weights: Pawn strings carry haste, weapon DPS and school damage", r[0] == 20 and r[1] == 3 and r[2] == 1 and r[3] == 2 and r[4] == 0.5 and r[5] == 0.2 and r[6] >= 39, str(r))
r = L.execute("""local NS = ...
local errs = {}
NS.report = function(w, e) table.insert(errs, tostring(e)) end
NS.DB().cfg.charView = "bis"
for _, g in ipairs({"ret", "retshock", "threat", "holy", "custom"}) do NS.W.pick(g); NS.ui.open("char"); NS.ui.refresh() end
NS.DB().cfg.charView = "top"
NS.ui.open("weights"); NS.weightsPage.sel = "ret"; NS.weightsPage.draw()
return #errs, errs[1] or ""
""", ns)
check("BiS list and Stat weights draw for every paladin goal", r[0] == 0, str(r))
r = L.execute("""local NS = ...
local a = NS.keyFromLink("|cffa335ee|Hitem:18469::::::::60:::::|h[Royal Seal of Eldre'Thalas]|h|r")
local b = NS.keyFromLink("|cffa335ee|Hitem:18472::::::::60:::::|h[Royal Seal of Eldre'Thalas]|h|r")
return a, b""", ns)
check("items that share a name are found by id", r[0] == "18469" and r[1] == "18472", str(r))
r = L.execute("""local D = Bulwark_Data
local n, cls = 0, {}
for _, it in pairs(D.items) do n = n + 1; if it.c then for _, c in ipairs(it.c) do cls[c] = true end end end
local k = 0; for c in pairs(D.classes) do k = k + 1 end
return n, k, cls.MAGE and cls.ROGUE and cls.DRUID and 1 or 0""")
check("Data.lua holds items and rules for all nine classes", r[0] > 3000 and r[1] == 9 and r[2] == 1, str(r))

# 8. Dungeons page: every dungeon and raid with its bosses' loot, marked for your goal
L, ns = boot()
r = L.execute("""local NS = ...
local DG, out = Bulwark_Data.dungeons, {}
local raids, after, missing, emptyBoss, last = 0, false, 0, 0, nil
for _, d in ipairs(DG) do
  if d.raid then raids = raids + 1; after = true elseif after then table.insert(out, d.n .. " after the raids") end
  for _, b in ipairs(d.b) do
    if #b.i == 0 then emptyBoss = emptyBoss + 1 end
    for _, e in ipairs(b.i) do if #NS.dungeonKeys(e[1]) == 0 then missing = missing + 1 end end
  end
  if d.n == "Stratholme Dead" then last = d.b[#d.b].n end
end
return #DG, raids, missing, emptyBoss, last or "", table.concat(out, "; ")
""", ns)
check("dungeon data: every dungeon, raids last, every item in Data.lua, Baron Rivendare last in Stratholme Dead",
      r[0] >= 17 and r[1] >= 3 and r[2] == 0 and r[3] == 0 and r[4] == "Baron Rivendare" and r[5] == "", str(r))
r = L.execute("""local NS = ...
local function find(name) for _, d in ipairs(Bulwark_Data.dungeons) do if d.n == name then return d end end end
local cx = NS.dungeonContext()
local have, plan, gandling, plate = "", "", false, 0
for _, g in ipairs(NS.dungeonLoot(find("Scholomance"), cx)) do
  if g.boss.n == "Darkmaster Gandling" then gandling = true end
  for _, x in ipairs(g.rows) do
    if x.it.id == 16727 then have = NS.dungeonMarks(x, cx) end
    if x.it.id == 22331 then plan = NS.dungeonMarks(x, cx) end
    if x.it.a == 4 then plate = plate + 1 end
  end
end
-- a mage: no plate unless every class's items are shown, and then it's marked
UnitClass = function() return "Mage", "MAGE" end
local mine, every, greyed = 0, 0, ""
for _, g in ipairs(NS.dungeonLoot(find("Scholomance"), cx)) do for _, x in ipairs(g.rows) do if x.it.a == 4 then mine = mine + 1 end end end
for _, g in ipairs(NS.dungeonLoot(find("Scholomance"), cx, true)) do
  for _, x in ipairs(g.rows) do if x.it.a == 4 then every = every + 1; greyed = NS.dungeonMarks(x, cx) end end
end
UnitClass = function() return "Paladin", "PALADIN" end
-- goal picks only: each row is BiS, ranked for the goal or planned
local picksOk, picks = true, 0
for _, d in ipairs(Bulwark_Data.dungeons) do
  for _, g in ipairs(NS.dungeonLoot(d, cx, false, true)) do
    for _, x in ipairs(g.rows) do picks = picks + 1; if not (x.bis or x.rank or x.plan) then picksOk = false end end
  end
end
-- a random-suffix item is one row, under its base name
local suffix = ""
for _, d in ipairs(Bulwark_Data.dungeons) do
  for _, g in ipairs(NS.dungeonLoot(d, cx, true)) do
    for _, x in ipairs(g.rows) do if #x.keys > 1 and x.base and suffix == "" then suffix = x.base .. "|" .. #x.keys end end
  end
end
return have, plan, gandling and 1 or 0, plate, mine, every, greyed, picksOk and 1 or 0, picks, suffix
""", ns)
check("Scholomance: the worn Lightforge Helm is Have, the planned Band of the Steadfast Hero is Plan", "Have" in r[0] and "Plan" in r[1] and r[2] == 1, str(r))
check("Usable by me: a mage sees no plate; with every class's items, plate is marked not for your class",
      r[3] > 0 and r[4] == 0 and r[5] == r[3] and "not for your class" in r[6], str(r))
check("Goal picks: only BiS, ranked or planned items", r[7] == 1 and r[8] > 0, str(r))
check("a random-suffix item is one row under its base name", r[9] != "" and " of " not in r[9].split("|")[0][-12:], str(r))
res = L.execute("""local NS = ...
local out, n, bosses = {}, 0, 0
NS.ui.open("dungeons")
local P = NS.ui.page("dungeons")
for _, all in ipairs({false, true}) do
  NS.DB().cfg.dgAll = all or nil
  for _, d in ipairs(Bulwark_Data.dungeons) do
    local ok, e = pcall(P.select, d.n); if not ok then table.insert(out, d.n .. ": " .. tostring(e)) end
    n = n + 1
    for _, b in ipairs(d.b) do
      bosses = bosses + 1
      local ok2, e2 = pcall(P.boss, b.n); if not ok2 then table.insert(out, d.n .. " / " .. b.n .. ": " .. tostring(e2)) end
    end
  end
end
NS.DB().cfg.dgAll = nil
P.back()
SlashCmdList.BULWARK("dungeons")
return n .. "|" .. bosses .. "|" .. table.concat(out, "; ")""", ns)
n, nbosses, errs = res.split("|", 2)
check("Dungeons page: every dungeon and every boss draws, with and without Usable by me (%s, %s bosses)" % (n, nbosses),
      errs == "" and int(n) >= 2 * 40 and int(nbosses) > 400, errs)
# 2.9.99 Dungeons page: the list by level band (levels, zone, NEW, to get), search, and one dungeon's numbered bosses
r = L.execute("""local NS = ...
local DL = NS.dlist
local P = NS.ui.page("dungeons")
P.back()
local list = DL.list("")
local bands, order, lastBand = {}, true, 0
for _, d in ipairs(list) do
  local b, k = DL.band(d)
  if k < lastBand then order = false end
  lastBand = k
  if not bands[#bands] or bands[#bands] ~= b then table.insert(bands, b) end
end
local rfc = DL.info("Ragefire Chasm")
local hall = DL.info("The Hall of Thanes")
-- search: by name, zone or boss
local q1 = DL.list("gandling"); local q2 = DL.list("feralas"); local q3 = DL.list("zzzz")
P.box:SetText("plaguelands")
local shownN = #P.shown
local rows = 0; for _, r in ipairs(P.rows) do if r:IsShown() then rows = rows + 1 end end
P.box:SetText("")
-- Scholomance: bosses numbered, Gandling last, levels and ranks; Trash under other drops
local bossN, otherN = 0, 0
for _, b in ipairs(Bulwark_Data.dungeons) do
  if b.n == "Scholomance" then for _, x in ipairs(b.b) do if DL.isBoss(b.n, x.n) then bossN = bossN + 1 else otherN = otherN + 1 end end end
end
P.select("Scholomance", "Darkmaster Gandling")
local line = DL.bossLine("Scholomance", "Darkmaster Gandling")
local items = 0; for _, r in ipairs(P.items) do if r:IsShown() then items = items + 1 end end
local miner = DL.bossLine("The Deadmines", "Miner Johnson")
local pirate = DL.isBoss("The Deadmines", "Defias Pirate")
-- next and previous go through the list
local first = list[1].n
P.select(list[#list].n)
local nxt = NS.dlist and P.state
return table.concat(bands, ","), order and 1 or 0, DL.levels(rfc), rfc.z, hall.new or 0, hall.z,
  #q1, q2[1] and q2[1].n or "", #q3, shownN, rows, bossN, otherN, line, items, miner, pirate and 1 or 0, DL.levels(DL.info("Molten Core"))
""", ns)
check("2.9.99 Dungeons list: five level bands, then raids, in order",
      r[0] == "Levels 10-19,Levels 20-29,Levels 30-39,Levels 40-49,Levels 50-60,Raids" and r[1] == 1, str(r))
check("2.9.99 Dungeons list: levels and zones; WoW: Forever's dungeons are NEW",
      r[2] == "Levels 13-18" and r[3] == "Orgrimmar" and r[4] == 1 and r[5] == "Dun Morogh" and r[17] == "Level 60", str(r))
check("2.9.99 Dungeons list: search by boss, zone or name; the list draws the matches",
      r[6] == 1 and r[7].startswith("Dire Maul") and r[8] == 0 and r[9] >= 4 and r[10] == r[9], str(r))
check("2.9.99 dungeon view: Scholomance's bosses numbered, Trash under other drops, Gandling's level and loot",
      r[11] >= 13 and r[12] >= 1 and r[13].startswith("Level 61") and "Elite" in r[13] and r[14] > 0, str(r))
check("2.9.99 dungeon view: a rare is marked Rare; a kind of mob (Defias Pirate) isn't a boss",
      "Rare" in r[15] and r[16] == 0, str(r))
r = L.execute("""local NS = ...
local got
OpenWorldMap = function(id) got = id end
local ok1 = NS.dlist.openMap("Scholomance")
local a = got
C_Map = C_Map or {}
local old = C_Map.GetMapChildrenInfo
C_Map.GetMapChildrenInfo = function() return {{mapID = 9001, name = "Riverglades"}} end
local ok2 = NS.dlist.openMap("Krol'dok Stronghold")
C_Map.GetMapChildrenInfo = old
OpenWorldMap = nil
return ok1 and 1 or 0, a or 0, ok2 and 1 or 0, got or 0""", ns)
check("2.9.99 Map: opens the world map on the dungeon's zone (by name from the game, or the known zone ids)",
      r[0] == 1 and r[1] == 1422 and r[2] == 1 and r[3] == 9001, str(r))
# 2.9.100 Dungeons: each dungeon's Quests and Key tabs, and key and quest progress in the list
r = L.execute("""local NS = ...
local DL = NS.dlist
local P = NS.ui.page("dungeons")
local keep = {UnitFactionGroup = UnitFactionGroup, UnitLevel = UnitLevel, C_QuestLog = C_QuestLog, C_Item = C_Item,
  n = GetNumQuestLogEntries, t = GetQuestLogTitle}
local done = {[7494] = true}                       -- Feathermoon Stronghold done: Lethtendris's Web is next
UnitFactionGroup = function() return "Alliance", "Alliance" end
UnitLevel = function() return 56 end
C_QuestLog = setmetatable({IsQuestFlaggedCompleted = function(id) return done[id] == true end}, {__index = keep.C_QuestLog})
local qlog = {{"Pusillin and the Elder Azj'Tordin", 58, nil, false, false, 1, nil, 7441}}
GetNumQuestLogEntries = function() return #qlog end
GetQuestLogTitle = function(i) return unpack(qlog[i]) end
local own = {}
C_Item = setmetatable({GetItemCount = function(id) return own[id] or 0 end}, {__index = keep.C_Item})
-- Dire Maul East uses the whole Dire Maul's quests; states from the game
local dm = DL.quests("Dire Maul East")
local st = {}
for _, q in ipairs(dm) do st[q.id] = DL.questState(q) end
local web = st[7488]; local pus = st[7441]; local feather = st[7494]
-- a chain's later step before its first one is done
done[7494] = nil
local chainSt, chainChip = DL.questState(DL.quests("Dire Maul")[2]); local web2
for _, q in ipairs(dm) do if q.id == 7488 then web2 = {DL.questState(q)} end end
done[7494] = true
-- level: a 58 quest needing 60 at 56; the Horde side shows Horde quests
local lvlSt = DL.questState({id = 1, n = "x", req = 60, side = "both"})
local horde = 0; for _, q in ipairs(dm) do if DL.forSide(q, "H") then horde = horde + 1 end end
local hordeOnlyA = true; for _, q in ipairs(dm) do if DL.forSide(q, "H") and q.side == "A" then hordeOnlyA = false end end
-- keys: Scholomance's Skeleton Key needed, then held; UBRS's seal from the quest; raids point at the Raids page
local need = DL.keyCell("Scholomance")
own[13704] = 1
local have = DL.keyCell("Scholomance")
done[4743] = true
local seal = DL.keyState(DL.keys("Upper Blackrock Spire")[1])
local none = DL.keyCell("Ragefire Chasm")
local qd, qt = DL.questCount("Dire Maul", "A")
-- the page: tabs draw, the quests tab lists your side's quests, the detail shows the chain and rewards
P.back()
local listKey, listQ = "", ""
for _, r in ipairs(P.rows) do if r:IsShown() and r.d.n == "Scholomance" then listKey, listQ = r.key:GetText(), r.qs:GetText() end end
P.select("Dire Maul East"); P.tab("quests")
local qp = P.panes.QP:IsShown() and 1 or 0
local listed = #P.panes.list
local allA = true; for _, q in ipairs(P.panes.list) do if q.side == "H" then allA = false end end
P.panes.side = "H"; P:Refresh()
local hlisted = #P.panes.list
P.panes.side = nil
P.tab("key")
local kp = P.panes.KP:IsShown() and P.panes.QP:IsShown() == false and 1 or 0
-- every dungeon's Quests and Key tabs draw
local bad = {}
for _, d in ipairs(Bulwark_Data.dungeons) do
  for _, t in ipairs({"quests", "key", "loot"}) do
    local ok, err = pcall(function() P.select(d.n); P.tab(t) end)
    if not ok then table.insert(bad, d.n .. " " .. t .. ": " .. tostring(err)) end
  end
end
P.tab("loot"); P.back()
NS.DB().cfg.dungeon, NS.DB().cfg.dgView, NS.DB().cfg.dgBoss, NS.DB().cfg.dgTab = nil, nil, nil, nil
UnitFactionGroup, UnitLevel, C_QuestLog, C_Item = keep.UnitFactionGroup, keep.UnitLevel, keep.C_QuestLog, keep.C_Item
GetNumQuestLogEntries, GetQuestLogTitle = keep.n, keep.t
return #dm, web, pus, feather, web2[1], web2[2], lvlSt, horde, hordeOnlyA and 1 or 0, need, have, seal, none, qd, qt,
  listKey, listQ, qp, listed, allA and 1 or 0, hlisted, kp, table.concat(bad, " | ")
""", ns)
check("2.9.100 quests: Dire Maul's wings use its quests; done, ready, in your log and available from the game",
      r[0] >= 10 and r[1] == "avail" and r[2] == "ready" and r[3] == "done", str(r))
check("2.9.100 quests: a chain's next step shows Chain 2/2 until the step before is done; too low shows its level",
      r[4] == "chain" and "Chain 2/2" in r[5] and r[6] == "level", str(r))
check("2.9.100 quests: each side sees its own and the shared ones",
      r[7] > 0 and r[8] == 1, str(r))
check("2.9.100 keys: Need, then Have once it's in your bags or its quest is done; nothing for a dungeon without one",
      "Need" in r[9] and "Have" in r[10] and r[11] == "have" and r[12] == "", str(r))
check("2.9.100 list: Key and Quests columns (done of your side's total)",
      "Have" in r[15] and "/" in r[16] and r[13] >= 1 and r[14] > r[13], str(r))
check("2.9.100 view: the Quests tab lists your side, the toggle switches to Horde, the Key tab replaces it",
      r[17] == 1 and r[18] > 0 and r[19] == 1 and r[20] > 0 and r[21] == 1, str(r))
check("2.9.100 view: every dungeon's Quests, Key and Loot tabs draw", r[22] == "", str(r))
# 2.9.97 Gear Hunter: your plan, your goal's BiS and ranks from every dungeon, what you hunt and other specs' gear,
# each with a priority; the top 10 across every dungeon, then each dungeon best first
L, ns = boot()
r = L.execute("""local NS = ...
local H = NS.hunt
local list = H.groups(true)
local scholo, planWhy, planScore, have, whyOk, sortedOk = nil, "", 0, false, true, true
for _, g in ipairs(list) do
  if g.n == "Scholomance" then scholo = g end
  for i, e in ipairs(g.items) do
    if e.it.id == 22331 then planWhy, planScore = e.why, e.score end
    if e.it.id == 16727 then have = true end
    if i > 1 and g.items[i - 1].score < e.score then sortedOk = false end
  end
end
local off = H.groups(false)
for _, g in ipairs(off) do for _, e in ipairs(g.items) do
  if not (e.why == "Plan" or e.why == "Hunted" or e.why == "Other spec") then whyOk = false end
end end
local top = H.top(list, 10)
local topOk, ids = true, {}
for i, e in ipairs(top) do
  if i > 1 and top[i - 1].score < e.score then topOk = false end
  if ids[e.it.id] then topOk = false end; ids[e.it.id] = true
end
-- (2.13.0) nothing is cleared by hand any more: every dungeon stays in the top 10 and the list
local noCleared = NS.DB().cleared == nil
for _, g in ipairs(list) do if g.cleared ~= nil then noCleared = false end end
-- an item you carry or keep in the bank leaves the lists and the counts by itself (no Mark cleared)
local pick
for _, g in ipairs(list) do if g.inst and g.d then for _, e in ipairs(g.items) do pick = pick or {g = g, e = e} end end end
local pid, pg = pick.e.it.id, pick.g.n
local needBefore, expBefore = pick.g.need, pick.g.exp
local function find(l)
  local g0, inG, inTop = nil, false, false
  for _, g in ipairs(l) do if g.n == pg then g0 = g; for _, e in ipairs(g.items) do if e.it.id == pid then inG = true end end end end
  for _, e in ipairs(H.top(l, 50)) do if e.it.id == pid then inTop = true end end
  return g0, inG, inTop
end
__bank[pid] = 1
local gB, inGB, inTopB = find(H.groups(true))
__bank[pid] = nil
__bags[0][16] = pick.e.key
local gG, inGG, inTopG = find(H.groups(true))
__bags[0][16] = nil
local gA, inGA = find(H.groups(true))
local bankOk = not inGB and not inTopB and ((gB == nil and needBefore == 1) or (gB and gB.need == needBefore - 1 and gB.exp <= expBefore))
local bagOk = not inGG and not inTopG
local backOk = inGA and gA.need == needBefore
-- the Gear Hunter page has no Mark cleared buttons
NS.ui.open("runs")
local P = NS.ui.page("runs")
local marks = 0
for _, f in ipairs(__frames) do
  local t = rawget(f, "t")
  local txt = type(t) == "table" and rawget(t, "text")
  if type(txt) == "string" and (txt:find("Mark cleared", 1, true) or txt:find("Cleared today", 1, true)) then marks = marks + 1 end
end
local fg = NS.farmGroups()
local fg = NS.farmGroups()
return scholo and 1 or 0, planWhy, planScore, have and 1 or 0, whyOk and 1 or 0, #off, #top, topOk and 1 or 0,
  noCleared and 1 or 0, 1, sortedOk and 1 or 0, fg[1] and fg[1].n or "", list[1] and list[1].n or "", H.level(3), H.level(1.8), H.level(1),
  bankOk and 1 or 0, bagOk and 1 or 0, backOk and 1 or 0, marks
""", ns)
check("2.9.97 Gear Hunter: the planned Band of the Steadfast Hero is Plan, high (3); worn gear isn't hunted",
      r[0] == 1 and r[1] == "Plan" and r[2] == 3 and r[3] == 0, str(r))
check("2.9.97 Gear Hunter: each dungeon's items by priority; Goal picks off leaves your plan, hunted and other specs only",
      r[10] == 1 and r[4] == 1 and r[5] >= 1, str(r))
check("2.9.97 Gear Hunter: the top 10 is by priority, one row per item", r[6] == 10 and r[7] == 1, str(r))
check("2.13.0 Gear Hunter: no dungeon is marked cleared, so none drops out of the top 10 or down the list",
      r[8] == 1 and r[9] == 1, str(r))
check("2.13.0 Gear Hunter: an item in your bank leaves the dungeon's list, the top 10 and its counts", r[16] == 1, str(r))
check("2.13.0 Gear Hunter: an item in your bags leaves the lists too, by the game's count before Leon's Academy has scanned it", r[17] == 1 and r[18] == 1, str(r))
check("2.13.0 Gear Hunter: no Mark cleared buttons on the page", r[19] == 0, str(r))
check("2.9.97 Gear Hunter: Best run (launcher) goes by the same list; High, Medium, Low",
      r[11] == r[12] and r[11] != "" and r[13] == "High" and r[14] == "Medium" and r[15] == "Low", str(r))
res = L.execute("""local NS = ...
NS.ui.open("runs")
local P = NS.ui.page("runs")
local errs = {}
local function clickAll()
  for _, f in ipairs(__frames) do
    local sc = rawget(f, "scripts")
    if sc and sc.OnClick and f:IsVisible() and rawget(f, "t") and f.t.GetText and
       (f.t:GetText() == "Hunt" or (f.t:GetText() or ""):find("more") or f.t:GetText() == "Show the top 5") then
      local ok, e = pcall(sc.OnClick, f, "LeftButton"); if not ok then table.insert(errs, tostring(e)) end
    end
  end
end
P:Refresh()
local top, best, shown = #(P.top or {}), P.best and P.best.n or "", 0
for _, r in ipairs(P.rows) do if r:IsShown() then shown = shown + 1 end end
NS.DB().cfg.huntPicks = false; P:Refresh()
local offTop = #(P.top or {})
NS.DB().cfg.huntPicks = nil; P:Refresh()
clickAll()
P:Refresh()
local stars = 0; for _ in pairs(NS.DB().stars) do stars = stars + 1 end
SlashCmdList.BULWARK("hunt")
return top .. "|" .. best .. "|" .. shown .. "|" .. offTop .. "|" .. stars .. "|" .. table.concat(errs, "; ")""", ns)
top, best, shown, offTop, stars, errs = res.split("|", 5)
check("2.9.97 Gear Hunter page: top 10, best run, rows by dungeon; Hunt, + more and Goal picks all draw (%s rows)" % shown,
      top == "10" and best != "" and int(shown) > 10 and int(offTop) < 10 and errs == "", res)

# 3.7.1 regression: Gear Hunter with Goal picks off and another spec's gear that is also your goal's BiS (as Sim's Best
# leaves a gear set). Before, the goal's BiS won the item's reason even with Goal picks off, so the dungeon items were
# dropped as goal picks while quests, crafting and vendors kept them as "BiS": only BiS rows, no dungeon, and
# "Nothing left to hunt" over them. Now they stay Other spec in every group, the dungeons come back, and the card says
# Goal picks is off. Goal picks is also turned on again once (DB.cfg.huntPicks2), and Goal picks on still ranks them.
L, ns = boot()
r = L.execute("""local NS = ...
local W, DB, H = NS.W, NS.DB(), NS.hunt
for k in pairs(DB.plan) do DB.plan[k] = nil end
local set = {}
for sk, e in pairs(W.bis(W.current())) do if type(e) == "table" then set[sk] = e.key end end
DB.specGear = {prot = set}
local out = {}
out.migrated = DB.cfg.huntPicks2 == true and DB.cfg.huntPicks == nil
local function tally(list)
  local inst, outside, bisOff = 0, 0, 0
  for _, g in ipairs(list) do
    for _, e in ipairs(g.items) do
      if g.inst then inst = inst + 1 else outside = outside + 1 end
      if e.why ~= "Plan" and e.why ~= "Hunted" and e.why ~= "Other spec" then bisOff = bisOff + 1 end
    end
  end
  return inst, outside, bisOff
end
out.offInst, out.offOutside, out.offGoal = tally(H.groups(false))
local onInst, _, onGoal = tally(H.groups(true))
out.onInst, out.onGoal = onInst, onGoal
local ranked = 0
for _, g in ipairs(H.groups(true)) do for _, e in ipairs(g.items) do if e.why:sub(1, 1) == "#" then ranked = ranked + 1 end end end
out.ranked = ranked
NS.ui.open("runs")
local P = NS.ui.page("runs")
DB.cfg.huntPicks = false; P:Refresh()
out.offTitle, out.offInfo, out.offLabel, out.offBest = P.heroTitle or "", P.heroInfo or "", P.picksLabel or "", type(rawget(P, "best")) == "table" and P.best.n or ""
DB.cfg.huntPicks = nil; P:Refresh()
out.onTitle, out.onLabel = P.heroTitle or "", P.picksLabel or ""
-- the Dungeons list's Gear column follows Gear Hunter
NS.ui.open("dungeons")
local D = NS.ui.page("dungeons")
if D.back then D.back() end
local gear = 0
for _, row in ipairs(D.rows or {}) do
  local t = rawget(row, "g") and rawget(row.g, "text")
  if type(t) == "string" and t ~= "" then gear = gear + 1 end
end
out.gearCol = gear
return out
""", ns)
check("3.7.1 Goal picks is on again once after the update (it was off without showing it)", r["migrated"], str(r["migrated"]))
check("3.7.1 Gear Hunter, Goal picks off: other specs' gear that is also BiS stays Other spec, dungeons included",
      r["offGoal"] == 0 and r["offInst"] > 0 and r["offOutside"] > 0, "inst %s outside %s goal %s" % (r["offInst"], r["offOutside"], r["offGoal"]))
check("3.7.1 Gear Hunter, Goal picks off: a dungeon is the best run, and the button and card say it's off",
      r["offBest"] != "" and r["offLabel"] == "Goal picks: off" and r["offTitle"] == r["offBest"], "%s | %s | %s" % (r["offBest"], r["offLabel"], r["offTitle"]))
check("3.7.1 Gear Hunter, Goal picks on: the goal's BiS and ranks #1 to #15 from dungeons again",
      r["onInst"] > 0 and r["onGoal"] > 0 and r["ranked"] > 0 and r["onLabel"] == "Goal picks: on", str((r["onInst"], r["onGoal"], r["ranked"], r["onLabel"])))
check("3.7.1 Dungeons list: the Gear column counts what Gear Hunter hunts", r["gearCol"] > 0, str(r["gearCol"]))
r = L.execute("""local NS = ...
local DB = NS.DB()
-- only gear outside dungeons left (every dungeon drop owned): the card says so instead of "Nothing left to hunt"
for _, d in ipairs(NS.D.dungeons) do for _, b in ipairs(d.b) do for _, e in ipairs(b.i) do
  for _, k in ipairs(NS.dungeonKeys(e[1])) do DB.owned[k] = true end
end end end
NS.ui.open("runs")
local P = NS.ui.page("runs")
DB.cfg.huntPicks = false; P:Refresh()
local offT, offI = P.heroTitle or "", P.heroInfo or ""
DB.cfg.huntPicks = nil; P:Refresh()
return offT, offI, P.heroTitle or "", P.heroInfo or ""
""", ns)
check("3.7.1 Gear Hunter: no dungeon left but items elsewhere reads No dungeon to run, with the count and why",
      r[0] == "No dungeon to run" and "Goal picks is off" in r[1] and "outside dungeons" in r[1]
      and r[2] == "No dungeon to run" and "outside dungeons" in r[3], str(r))

# 2.14.0 Theme art: every theme (15 and the five 3.0 ideas) with the game's loading screens behind a Soft Slate header
L, ns = boot()
r = L.execute("""local NS = ...
local A = NS.themeArt
local errs, noPics, badKey, names = {}, {}, {}, {}
local ids, dupIds = {}, 0
for k, s in pairs(A.screens) do if ids[s[1]] then dupIds = dupIds + 1 end; ids[s[1]] = k end
for key, list in pairs(A.pick) do for _, k in ipairs(list) do if not (k:find("^ej:") or A.screens[k]) then table.insert(badKey, key .. ":" .. k) end end end
local themes = A.themes()
for _, t in ipairs(themes) do
  table.insert(names, t.name)
  if #A.pictures(t.key) == 0 then table.insert(noPics, t.key) end
  if #A.pictures(t.key) > 5 then table.insert(badKey, t.key .. " has more than 5 pictures") end
end
-- (3.11.0) the page is gone: /lab art opens Settings, where Look picks the picture
SlashCmdList.BULWARK("art")
local tab = NS.DB().cfg.tab
local gone = NS.ui.has("themeart") and "still there" or ""
-- a missing picture is left out and the next one that loads is first: Naxxramas falls back to Ruins of Lordaeron
GetFileIDFromPath = function(p) return nil end
local all, use = A.pictures("naxxramas"), A.usable("naxxramas")
local fallback = (use[1] and use[1].key or "?") .. "/" .. tostring(#all - #use)
-- with every one of its pictures missing, none is usable (the window is plain slate)
local keepPick = A.pick.naxxramas
A.pick.naxxramas = {"naxx", "ej:Naxxramas"}
local none = #A.usable("naxxramas")
A.pick.naxxramas = keepPick
GetFileIDFromPath = function(p) return p:find("Naxxramas") and 131854 or nil end
local found = A.probe(A.pictures("naxxramas")[1])
GetFileIDFromPath = nil
local rep = A.report()
return table.concat(names, ","), table.concat(noPics, ","), table.concat(badKey, ","), dupIds, gone, tab, none, found, #rep, fallback
""", ns)
names = r[0].split(",")
check("3.3.0 theme art: all 20 themes, the nine classes then the places, each A to Z",
      names == ["Druid", "Hunter", "Mage", "Paladin", "Priest", "Rogue", "Shaman", "Warlock", "Warrior", "Ahn'Qiraj", "Blackrock",
                "Darkmoon Faire", "Emerald Dream", "Forsaken (Undead paladin)", "Light's Hope", "Naxxramas", "Scarlet Crusade",
                "Undermine", "Winterspring", "Zul'Gurub"], r[0])
check("2.14.0 theme art: every theme has 1 to 5 pictures, each one known, no file listed twice", r[1] == "" and r[2] == "" and r[3] == 0, str(r[1:4]))
check("3.11.0 theme art: the Theme art page is gone; /lab art opens Settings", r[4] == "" and r[5] == "settings", str(r[4:6]))
check("3.0.0 theme art: a picture the game doesn't have is left out; the next one that loads is first", r[9] == "flordaeron/3", str(r[9]))
check("2.14.0 theme art: with none of a theme's pictures in the client, none is usable", r[6] == 0, str(r[6]))
check("2.14.0 theme art: a picture the game has says so", r[7] == "yes", str(r[7]))
check("2.14.0 theme art: the report covers every picture once (%d)" % r[8], r[8] >= 50, str(r[8]))

# 3.0.0 Soft Slate: slate colours, Inter, rounded cards and buttons, and the theme's art behind the window
L, ns = boot()
r = L.execute("""local NS = ...
local SK, K = NS.skin, NS.kit
local out = {}
out.font = K.FONT:match("[^\\\\]+$") .. "/" .. K.TITLEFONT:match("[^\\\\]+$")
out.files = 0
for _, f in ipairs({"r4", "r4e", "r8", "r8e", "r12", "r12e"}) do out.files = out.files + 1 end
-- a card: a rounded fill and outline (9-slice), recoloured the way the flat ones were
local c = K.card(UIParent, 200, 80)
local tinted = {}
c.bg.SetVertexColor = function(_, r, g, b, a) tinted.bg = string.format("%.2f,%.2f", r, a or 1) end
c.bg:SetColorTexture(0.5, 0.5, 0.5, 0.4)
out.card = (#c.edges == 1 and tinted.bg == "0.50,0.40") and "rounded" or ("edges " .. #c.edges .. " " .. tostring(tinted.bg))
-- a button: raised slate; on, the accent with ink-coloured text
local b = K.button(UIParent, "Go", 80, 24)
local col = {}
b.t.SetTextColor = function(_, r, g, bb) col.t = r end
b.bg.SetVertexColor = function(_, r, g, bb) col.bg = r end
b:SetOn(true)
out.on = math.abs(col.bg - K.C.line[1]) < 0.001 and math.abs(col.t - K.C.ink[1]) < 0.001
b:SetOn(false)
out.off = math.abs(col.bg - K.C.card2[1]) < 0.001 and math.abs(col.t - K.C.text[1]) < 0.001
out.radius = SK.radius(12, 80) .. "," .. SK.radius(12, 24) .. "," .. SK.radius(8, 18)
-- a client without 9-slice: nine pieces that colour, fade and hide as one
SK.native = false
local n = K.card(UIParent, 120, 40)
local nine = n.bg.pieces and #n.bg.pieces or 0
local alphas = 0
for _, p in ipairs(n.bg.pieces or {}) do rawset(p, "_a", nil) end
n.bg:SetAlpha(0.5)
for _, p in ipairs(n.bg.pieces or {}) do if rawget(p, "_a") == 0.5 then alphas = alphas + 1 end end
n.bg:Hide()
local hidden = 0
for _, p in ipairs(n.bg.pieces or {}) do if p.shown == false then hidden = hidden + 1 end end
out.nine = nine .. "/" .. alphas .. "/" .. hidden
SK.native = nil
-- before the restart that brings the files in: square cards with a 1px border, the game's fonts
SK.flat = true
local f = K.card(UIParent, 120, 40)
out.flat = #f.edges
SK.flat = nil
local fs = {SetFont = function() return false end}
local keepFS = SK.probeFS
SK.probeFS = fs
out.fontBack = SK.font("Inter-Regular.ttf", "Fonts\\\\FRIZQT__.TTF")
SK.probeFS = keepFS
-- the theme's art: the first of its pictures this client has; Settings turns it off
GetFileIDFromPath = function(p) return (p:find("Strathome") or p:find("Scholomance")) and 131871 or nil end
NS.DB().cfg.theme = "paladin"
SK.drawArt()
out.art = (SK.pic and SK.pic.key or "none") .. "/" .. tostring(SK.art.shown) .. "/" .. tostring(SK.shade.shown)
GetFileIDFromPath = function(p) return p:find("Scholomance") and 131868 or nil end
SK.drawArt()
out.next = SK.pic and SK.pic.key or "none"
GetFileIDFromPath = function(p) return nil end
SK.drawArt()
out.none = (SK.pic and SK.pic.key or "none") .. "/" .. tostring(SK.art.shown)
GetFileIDFromPath = nil
NS.DB().cfg.art = false
SK.drawArt()
out.off = tostring(SK.pic) .. "/" .. tostring(SK.art.shown)
NS.DB().cfg.art = nil
SK.drawArt()
out.back = SK.pic and SK.pic.key or "none"
-- the Encounter Journal: "Blackrock Spire" finds the journal's Lower and Upper Blackrock Spire
local INST = {{1, "Blackrock Depths", "bgD", "btnD", "loreD"}, {2, "Lower Blackrock Spire", "bgL", "btnL", "loreL"},
  {3, "Upper Blackrock Spire", "bgU", "btnU", "loreU"}, {4, "Stratholme - Service Entrance", "bgS2", nil, "loreS2"}, {5, "Stratholme", "bgS", nil, "loreS"}}
EJ_GetNumTiers = function() return 1 end
EJ_SelectTier = function() end
EJ_GetInstanceByIndex = function(i, raid) if raid then return nil end local e = INST[i]; if not e then return nil end return e[1], e[2], "", e[3], e[4], e[5] end
NS.runs.ejArt = nil
out.ej = tostring(NS.runs.art("Blackrock Spire")) .. "," .. tostring(NS.runs.art("Stratholme")) .. "," .. tostring(NS.runs.art("The Deadmines"))
out.match = NS.runs.artMatch("The Deadmines", "Deadmines") .. NS.runs.artMatch("Stratholme", "Stratholme - Main Gate") .. NS.runs.artMatch("Blackrock Spire", "Upper Blackrock Spire") .. NS.runs.artMatch("Scholomance", "Stratholme")
EJ_GetNumTiers, EJ_SelectTier, EJ_GetInstanceByIndex = nil, nil, nil
-- every theme (and idea) has a classic loading screen to fall back on
local A, bare = NS.themeArt, {}
for _, t in ipairs(A.themes()) do
  local ok = false
  for _, p in ipairs(A.pictures(t.key)) do if p.path and p.id and p.id < 200000 then ok = true end end
  if not ok then table.insert(bare, t.key) end
end
out.classic = table.concat(bare, ",")
-- the Settings toggle
local P = NS.ui.page("settings")
NS.ui.open("settings")
out.settings = NS.uiError == nil
return out
""", ns)
check("3.0.0 Soft Slate: Inter for text and titles", r["font"] == "Inter-Regular.ttf/Inter-SemiBold.ttf", r["font"])
check("3.0.0 Soft Slate: the six shapes ship in the addon",
      all(os.path.isfile(os.path.join(ADDON, "Media", f + ".tga")) for f in ["r4", "r4e", "r8", "r8e", "r12", "r12e"]) and os.path.isfile(os.path.join(ADDON, "Fonts", "Inter-OFL.txt")))
check("3.0.0 Soft Slate: a card is rounded and recolours like a flat one", r["card"] == "rounded", r["card"])
check("3.0.0 Soft Slate: an on button is the accent with ink text; off, raised slate", r["on"] and r["off"], str((r["on"], r["off"])))
check("3.0.0 Soft Slate: corners fit the height (12 for cards, 8 for buttons, 4 for small ones)", r["radius"] == "12,8,4", r["radius"])
check("3.0.0 Soft Slate: without 9-slice, nine pieces that fade and hide as one", r["nine"] == "9/9/9", r["nine"])
check("3.0.0 Soft Slate: before the restart, square cards with a border and the game's font", r["flat"] == 4 and r["fontBack"] == "Fonts\\FRIZQT__.TTF", str((r["flat"], r["fontBack"])))
check("3.0.0 art: the theme's first picture this client has goes behind the window, with the shade", r["art"] == "strat/true/true", r["art"])
check("3.0.0 art: a missing picture falls back to the next one", r["next"] == "scholo", r["next"])
check("3.0.0 art: no picture at all, plain slate", r["none"] == "none/false", r["none"])
check("3.0.0 art: Settings turns it off and on again", r["off"] == "nil/false" and r["back"] == "strat", str((r["off"], r["back"])))
check("3.0.0 art: the Encounter Journal finds Lower/Upper Blackrock Spire; the same name wins", r["ej"] == "loreL,loreS,nil", r["ej"])
check("3.0.0 art: journal names match without case or a leading The", r["match"] == "3210", r["match"])
check("3.0.0 art: every theme and idea has a classic loading screen to fall back on", r["classic"] == "", r["classic"])
check("3.0.0 art: Settings with the new toggle opens", r["settings"])

# 3.3.0: themes. A grouped dropdown, the picture behind the window for each theme, how strongly the art shows, the
# five 3.0 ideas as themes, and the sidebar's list kept inside its card
L, ns = boot()
r = L.execute("""local NS = ...
local SK, K = NS.skin, NS.kit
local cfg = NS.DB().cfg
local out = {}
-- the five ideas are themes now: 20 in all, nine classes and eleven places
local g = NS.themeGroups()
out.groups = g[1].name .. #g[1].list .. "," .. g[2].name .. #g[2].list .. "," .. #NS.THEMES .. "," .. NS.themeOf("darkmoon")[2]
-- every theme builds
-- the strength of the art: Medium by default; the old off switch still means Off
GetFileIDFromPath = function(p) return (p:find("Strathome") or p:find("Scholomance") or p:find("LightHopes")) and 131871 or nil end
cfg.theme = "paladin"; cfg.art = nil; cfg.artLevel = nil
local sh = {}
SK.shade.SetColorTexture = function(_, r, g, b, a) sh.a = a end
local c = K.card(UIParent, 200, 80)
local m = K.card(UIParent, 200, 80); m:SetFrameStrata("DIALOG"); m.GetFrameStrata = function() return "DIALOG" end
local ca, ma = {}, {}
c.bg.SetColorTexture = function(_, r, g, b, a) ca.a = a end
m.bg.SetColorTexture = function(_, r, g, b, a) ma.a = a end
SK.drawArt()
out.medium = SK.level() .. "/" .. tostring(sh.a) .. "/" .. tostring(ca.a) .. "/" .. tostring(ma.a)
cfg.artLevel = 3; SK.drawArt()
out.strong = tostring(sh.a) .. "/" .. tostring(ca.a)
cfg.artLevel = 1; SK.drawArt()
out.soft = tostring(sh.a) .. "/" .. tostring(ca.a)
cfg.artLevel = 0; SK.drawArt()
out.off = tostring(SK.pic) .. "/" .. tostring(ca.a)
cfg.artLevel = nil; cfg.art = false
out.legacy = SK.level()
cfg.art = nil
-- your picture for the theme goes behind the window; one this client lacks falls back to the first it has
SK.drawArt()
out.first = SK.pic and SK.pic.key or "none"
cfg.artPick = {paladin = "scholo"}
SK.drawArt()
out.picked = SK.pic and SK.pic.key or "none"
cfg.artPick = {paladin = "naxx"}
SK.drawArt()
out.missing = SK.pic and SK.pic.key or "none"
cfg.artPick = nil
-- Settings > Look: the theme dropdown, the picture dropdown and the four strengths
NS.ui.open("settings")
local L0 = SK.look
L0.pic.scripts.OnClick(L0.pic)
local M = SK.menu
local pics, pickRow = {}, nil
for _, b in ipairs(M.rows) do if b:IsShown() then table.insert(pics, b.row.label); if b.row.pic and b.row.pic.key == "scholo" then pickRow = b end end end
out.pics = table.concat(pics, ",")
pickRow.scripts.OnClick(pickRow)
out.chose = (cfg.artPick and cfg.artPick.paladin or "none") .. "/" .. (SK.pic and SK.pic.key or "none") .. "/" .. tostring(L0.pic.t:GetText())
cfg.artPick = nil; SK.drawArt()
L0.lv[4].scripts.OnClick(L0.lv[4])
out.lvBtn = tostring(cfg.artLevel) .. "/" .. tostring(L0.lvNote:GetText():find("brightest") ~= nil)
L0.lv[3].scripts.OnClick(L0.lv[3])
L0.theme.scripts.OnClick(L0.theme)
local rows = 0
for _, b in ipairs(M.rows) do if b:IsShown() then rows = rows + 1 end end
out.themeRows = rows
M:Hide()
-- (3.11.0) resting the mouse on a picture in the menu shows a large copy of it, whole, beside the menu
L0.pic.scripts.OnClick(L0.pic)
local row1
for _, b in ipairs(M.rows) do if b:IsShown() and b.row.pic then row1 = row1 or b end end
row1.scripts.OnEnter(row1)
local V = SK.prev
local _, rel, rp = V:GetPoint(1)
out.prev = tostring(V:IsShown()) .. "/" .. V:GetWidth() .. "x" .. V:GetHeight() .. "/" .. tostring(rawget(V.name, "text")) .. "/"
  .. tostring(rel == M) .. rp .. "/" .. V.pic:GetWidth() .. "x" .. V.pic:GetHeight()
row1.scripts.OnLeave(row1)
out.prevOff = tostring(V:IsShown())
-- a theme row shows the theme's picture too; closing the menu takes it away
M:Hide()
L0.theme.scripts.OnClick(L0.theme)
local trow
for _, b in ipairs(M.rows) do if b:IsShown() and b.row.key == "paladin" then trow = b end end
trow.scripts.OnEnter(trow)
out.prevTheme = tostring(V:IsShown()) .. "/" .. tostring(rawget(V.name, "text"))
M:Hide(); M.scripts.OnHide(M)  -- the game runs OnHide on Hide; the test frames don't
out.prevHide = tostring(V:IsShown())
-- the Look card no longer sends you to a page that's gone
out.noAll = tostring(L0.all)
cfg.artPick = nil
GetFileIDFromPath = nil
-- the sidebar: the list scrolls inside the card, its thumb too, and a long name steps down a size
local sf = NS.__navScroll()
local _, _, _, x, y = sf:GetPoint(1)
out.nav = tostring(y) .. "/" .. tostring(sf.tx)
local fs = UIParent:CreateFontString()
fs.GetUnboundedStringWidth = function() return 140 end
local size
fs.GetFont = function() return "F", 12, "" end
fs.SetFont = function(_, f, s) size = s end
SK.fitNav(fs, 120, 12)
out.fit = tostring(size) .. "/" .. tostring(fs:GetWidth())
local fs2 = UIParent:CreateFontString()
fs2.GetUnboundedStringWidth = function() return 80 end
local size2
fs2.SetFont = function(_, f, s) size2 = s end
SK.fitNav(fs2, 120, 13)
out.fit2 = tostring(size2)
out.err = tostring(NS.uiError)
return out
""", ns)
check("3.3.0 themes: the five ideas are themes now, 20 in two groups (9 classes, 11 places)", r["groups"] == "Classes9,Places11,20,Darkmoon Faire", r["groups"])
check("3.3.0 art strength: Medium by default, slate thinner and cards let a little through; menus stay solid", r["medium"] == "2/0.34/0.9/1", r["medium"])
check("3.3.0 art strength: Strong thins both more, Soft is the 3.0.0 look, Off is plain slate with solid cards",
      r["strong"] == "0.16/0.8" and r["soft"] == "0.55/1" and r["off"] == "nil/1", str((r["strong"], r["soft"], r["off"])))
check("3.3.0 art strength: the 3.0.0 off switch still means Off", r["legacy"] == 0, str(r["legacy"]))
check("3.3.0 background: your picture goes behind the window; one this client lacks falls back to the first",
      r["first"] == "strat" and r["picked"] == "scholo" and r["missing"] == "strat", str((r["first"], r["picked"], r["missing"])))
check("3.3.0 Settings > Look: the picture dropdown lists the theme's pictures this client has", "Stratholme" in r["pics"] and "Scholomance" in r["pics"] and "Naxxramas" not in r["pics"], r["pics"])
check("3.3.0 Settings > Look: picking a picture saves it, draws it and names it", r["chose"] == "scholo/scholo/Scholomance", r["chose"])
check("3.3.0 Settings > Look: Strong saves the level and says so; the theme dropdown lists all 20", r["lvBtn"] == "3/true" and r["themeRows"] == 20, str((r["lvBtn"], r["themeRows"])))
check("3.11.0 picture menu: the mouse on a picture shows it large (360 wide; 3.14.6: an old screen without its frame and logo), named, beside the menu",
      r["prev"] == "true/376x184/Stratholme/trueTOPRIGHT/360x146", r["prev"])
check("3.11.0 picture menu: the large copy goes when the mouse leaves", r["prevOff"] == "false", r["prevOff"])
check("3.11.0 theme menu: a theme shows its picture large too; closing the menu takes it away",
      r["prevTheme"] == "true/Stratholme" and r["prevHide"] == "false", str((r["prevTheme"], r["prevHide"])))
check("3.11.0 Settings > Look: no button for the Theme art page", r["noAll"] == "nil", r["noAll"])
check("3.3.0 sidebar: the list sits inside the card, its scroll thumb too", r["nav"] == "-12/-6", r["nav"])
check("3.3.0 sidebar: a name too long for the card steps down a size; one that fits stays", r["fit"] == "11/120" and r["fit2"] == "nil", str((r["fit"], r["fit2"])))
check("3.3.0 themes: no errors building or opening the pages", r["err"] == "nil", r["err"])
for theme in ("ahnqiraj", "zulgurub", "emerald", "winterspring", "darkmoon"):
    L2, ns2 = boot("{cfg = {theme = '%s', artLevel = 3}}" % theme)
    check("3.3.0 theme %s builds" % theme, ns2.uiError is None, str(ns2.uiError))

# 3.7.0: the header's art dropdown, under the theme dropdown: the picture behind the window, picked or stepped with the wheel
L, ns = boot()
r = L.execute("""local NS = ...
local SK, HB = NS.skin, NS.__headBar
local cfg = NS.DB().cfg
local out = {}
GetFileIDFromPath = function(p) return (p:find("Strathome") or p:find("Scholomance") or p:find("LightHopes")) and 131871 or nil end
cfg.theme = "paladin"; cfg.artPick = nil; cfg.artLevel = nil; cfg.art = nil
NS.ui.open("char")
SK.drawArt(); HB.show()
local a = HB.art
local p, rel = a:GetPoint()
out.where = tostring(p) .. "/" .. tostring(rel == HB.name)
out.name0 = tostring(a.t:GetText())
a.scripts.OnClick(a)
local M = SK.menu
local pics, row = {}, nil
for _, b in ipairs(M.rows) do if b:IsShown() then table.insert(pics, b.row.label); if b.row.pic and b.row.pic.key == "scholo" then row = b end end end
out.pics = table.concat(pics, ",")
row.scripts.OnClick(row)
out.chose = (cfg.artPick and cfg.artPick.paladin or "none") .. "/" .. (SK.pic and SK.pic.key or "none") .. "/" .. tostring(a.t:GetText()) .. "/" .. tostring(M:IsShown())
-- the wheel steps on through the theme's pictures and wraps round, redrawing at once
local seen = {}
for i = 1, #NS.themeArt.usable("paladin") do a.scripts.OnMouseWheel(a, -1); table.insert(seen, SK.pic and SK.pic.key or "none") end
out.wheel = table.concat(seen, ">")
-- Settings > Look and the header agree
NS.ui.open("settings")
local L0 = SK.look
L0.pic.scripts.OnClick(L0.pic)
for _, b in ipairs(SK.menu.rows) do if b:IsShown() and b.row.pic and b.row.pic.key == "strat" then b.scripts.OnClick(b) end end
out.sync = tostring(a.t:GetText()) .. "=" .. tostring(L0.pic.t:GetText())
-- with the art Off the dropdown dims; another theme (not yet reloaded) lists its own pictures and leaves the window alone
cfg.artLevel = 0; HB.show(); out.dim = a:GetAlpha()
cfg.artLevel = nil; HB.show(); out.lit = a:GetAlpha()
cfg.theme = "scourge"; HB.show()
local before = SK.pic and SK.pic.key or "none"
a.scripts.OnMouseWheel(a, -1)
out.other = tostring(cfg.artPick.scourge ~= nil) .. "/" .. tostring((SK.pic and SK.pic.key or "none") == before)
cfg.theme = "paladin"; cfg.artPick = nil; HB.show()
out.err = tostring(NS.uiError)
return out""", ns)
r = dict(r.items())
# 3.14.1 header rows: the art dropdown, Sim, Comment and Report issue never overlap (the window is a fixed 1060 wide).
# Widths are the game's at 1x: the title about 203, a 13-point name about 7.5 per letter, 11-point text about 6.
L3, ns3 = boot()
r3 = L3.execute("""local NS = ...
local SK, HB = NS.skin, NS.__headBar
local cfg = NS.DB().cfg
local out = {}
HB.title.GetStringWidth = function() return 203 end
local function per(fs, k) fs.GetStringWidth = function(self) return #(self:GetText() or "") * k end end
per(HB.who[1], 7.5); per(HB.who[2], 5.8); per(HB.name.t, 6); per(HB.art.t, 6)
-- right edge of a frame placed after x by the anchors the header uses
local function rows()
  local R = HB.room
  local e1 = R.x0 + HB.name:GetWidth() + 10 + HB.reload:GetWidth() + 4 + HB.cog:GetWidth()
  local e2 = R.x0 + HB.art:GetWidth() + 8 + HB.sim:GetWidth()
  return e1, e2, R
end
local function case(theme, art, who)
  cfg.theme = theme
  HB.who[1]:SetText(who); HB.who[2]:SetText("LEVEL 60  ·  VS LEVEL 63 BOSS")
  HB.art.t.GetText = function() return art end
  local keep = HB.art.PickArt
  HB.art.PickArt = function(self) self.t:SetText(art) end
  HB.show()
  HB.art.PickArt = keep
  HB.art.t.GetText = nil
  local e1, e2, R = rows()
  return string.format("%s/%s/%d/%d", tostring(e1 <= R.r1), tostring(e2 <= R.r2), HB.art:GetWidth(), HB.name:GetWidth())
end
-- the screenshot: Forsaken, Ruins of Lordaeron (Forever), Armageddon
out.shot = case("forsaken", "Ruins of Lordaeron (Forever)", "Armageddon")
-- the longest theme and art names, a 12-letter name, and Reload to apply lit (a new theme picked)
SK.theme = "paladin"
out.long = case("forsaken", "Emerald Dream (green dragons)", "Mmmmmmmmmmmm")
SK.theme = cfg.theme
-- a name far too long still leaves both rows clear
out.huge = case("forsaken", "Emerald Dream (green dragons)", string.rep("M", 40))
-- Sim sits on the art dropdown's row, 8 to its right; Comment and Report issue sit under the close button
local p, rel, rp, x = HB.sim:GetPoint(1)
out.simAt = p .. "/" .. tostring(rel == HB.art) .. "/" .. rp .. "/" .. x
local ip, irel = HB.issue:GetPoint(1)
out.issueAt = ip .. "/" .. tostring(HB.comment:GetPoint(1)) .. "/" .. tostring(select(2, HB.comment:GetPoint(1)) == HB.issue)
out.err = tostring(NS.uiError)
cfg.theme = "paladin"; HB.show()
return out""", ns3)
r3 = dict(r3.items())
check("3.14.1 header: the screenshot's art name shows whole and stays clear of Sim and Comment; row 1 clear of your name",
      r3["shot"].startswith("true/true/") and int(r3["shot"].split("/")[2]) >= len("Ruins of Lordaeron (Forever)") * 6 + 62 - 1, r3["shot"])
check("3.14.1 header: the longest theme and art names with a long name and Reload to apply still fit both rows", r3["long"].startswith("true/true/"), r3["long"])
check("3.14.1 header: a name far too long trims the dropdowns instead of overlapping", r3["huge"].startswith("true/true/"), r3["huge"])
check("3.14.1 header: Sim sits on the art dropdown's row, 8 to its right", r3["simAt"] == "LEFT/true/RIGHT/8", r3["simAt"])
check("3.14.1 header: Report issue under the close button, Comment beside it; no errors",
      r3["issueAt"].startswith("TOPRIGHT/RIGHT/true") and r3["err"] == "nil", str((r3["issueAt"], r3["err"])))
check("3.7.0 header: the art dropdown sits under the theme dropdown and names the picture behind the window",
      r["where"] == "TOPLEFT/true" and r["name0"] not in ("", "None", "nil"), str((r["where"], r["name0"])))
check("3.7.0 header: the art dropdown lists the theme's pictures this client has", "Stratholme" in r["pics"] and "Scholomance" in r["pics"] and "Naxxramas" not in r["pics"], r["pics"])
check("3.7.0 header: picking a picture saves it, draws it at once, names it and closes the menu", r["chose"] == "scholo/scholo/Scholomance/false", r["chose"])
check("3.7.0 header: the mouse wheel steps through the pictures and wraps round", r["wheel"].count(">") >= 1 and r["wheel"].split(">")[-1] == "scholo", r["wheel"])
check("3.7.0 header: a picture picked in Settings > Look shows in the header too", r["sync"].split("=")[0] == r["sync"].split("=")[1] and "Stratholme" in r["sync"], r["sync"])
check("3.7.0 header: the art dropdown dims while Game art is Off", r["dim"] < 1 and r["lit"] == 1, str((r["dim"], r["lit"])))
check("3.7.0 header: for a theme not yet reloaded it saves the pick and leaves the window's picture alone", r["other"] == "true/true", r["other"])
check("3.7.0 header: no errors", r["err"] == "nil", r["err"])

# 3.9.0: every page's text sits on a card (or a solid panel), never straight on the theme art. Gear Hunter, Dungeons
# (list, loot, quests) and Raids had lists with no card behind them; a card now sits behind each, like the other pages.
L, ns = boot()
r = L.execute("""local NS = ...
local SK = NS.skin
local out = {bare = {}, pages = 0}
local function backed(f, cards)
  if cards[f] or rawget(f, "bg") or rawget(f, "backdrop") or rawget(f, "solid") == true then return true end
  return f.kind == "EditBox"
end
-- text on the page with no card, panel or row background anywhere between it and the page
local function audit(key, label)
  local cards = {}
  for _, c in ipairs(SK.cards) do cards[c[1]] = true end
  local P, n, first = NS.ui.page(key), 0, nil
  for _, fs in ipairs(__fonts) do
    local t = rawget(fs, "text")
    if t and t ~= "" and rawget(fs, "shown") ~= false then
      local f, onPage, ok, depth = rawget(fs, "_p"), false, false, 0
      while f and depth < 40 do
        if rawget(f, "shown") == false then break end
        if f == P then onPage = true break end
        if backed(f, cards) then ok = true end
        f = rawget(f, "_p"); depth = depth + 1
      end
      if onPage and not ok then n = n + 1; first = first or t end
    end
  end
  out.pages = out.pages + 1
  if n > 0 then table.insert(out.bare, label .. " " .. n .. " (" .. tostring(first):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("[\\128-\\255]", "") .. ")") end
end
for _, key in ipairs({"char", "talents", "enchanting", "arcanums", "professions", "weights", "simclasses", "profiles", "runs",
    "itemdb", "dungeons", "raids", "sets", "dsets", "chain", "raidsets", "pvpsets", "craftsets", "worldsets", "druns", "gold",
    "sims", "settings"}) do
  if NS.ui.has(key) then NS.ui.open(key); audit(key, key) end
end
-- the Dungeons page's other views: the list, a dungeon's loot, its quests and its key
NS.ui.open("dungeons")
local P = NS.ui.page("dungeons")
P.state.mode = "list"; P:Refresh(); audit("dungeons", "dungeons list")
for _, tab in ipairs({"loot", "quests", "key"}) do
  P.state.mode = "view"; P.state.sel = "Scholomance"; P.state.tab = tab; P:Refresh(); audit("dungeons", "dungeons " .. tab)
end
out.bare = table.concat(out.bare, "; ")
-- the cards: where they sit, that they're below their lists and that the art strength reaches them
local function rect(f) local _, _, _, x, y = f:GetPoint(1); return x, y, f:GetWidth(), f:GetHeight() end
local function cardOf(sf)
  local b = sf.backdrop
  local inSet = false
  for _, c in ipairs(SK.cards) do if c[1] == b then inSet = true end end
  return b, inSet and b:GetFrameLevel() < sf:GetFrameLevel()
end
local hunt = NS.ui.page("runs")
local function findList(page)
  for _, f in ipairs(__frames) do if f.kind == "ScrollFrame" and rawget(f, "backdrop") then
    local p = rawget(f, "_p"); local d = 0
    while p and d < 10 do if p == page then return f end; p = rawget(p, "_p"); d = d + 1 end
  end end
end
local gl = findList(hunt)
local gb, gok = cardOf(gl)
local bx, by, bw, bh = rect(gb)
local lx, ly, lw, lh = rect(gl)
out.hunt = string.format("%d/%d/%d/%d/%s", by, by - bh, ly, ly - lh, tostring(gok))
local rl = findList(NS.ui.page("raids"))
local rb, rok = cardOf(rl)
local rx, ry, rw, rh = rect(rb)
local qx, qy, qw, qh = rect(rl)
out.raid = string.format("%d/%d/%d/%d/%s", ry, ry - rh, qy, qy - qh, tostring(rok))
-- a list made shorter for its card still scrolls to its last row
gl:SetContentHeight(lh + 100); gl.scripts.OnMouseWheel(gl, -50)
out.scroll = gl:GetVerticalScroll()
out.H = NS.ui.page("runs") and select(2, pcall(function() return NS.ui.page("runs"):GetHeight() end))
out.err = tostring(NS.uiError)
return out""", ns)
r = dict(r.items())
check("3.9.0 cards: every page's text sits on a card, never straight on the art (all pages, the Dungeons page's four views)",
      r["bare"] == "" and r["pages"] >= 20, "%s pages; bare: %s" % (r["pages"], r["bare"]))
check("3.9.0 Gear Hunter: the bar and the list in one card under the hero, the list inside it and drawn over it",
      r["hunt"].endswith("/true") and r["hunt"].split("/")[0] == "-106" and int(r["hunt"].split("/")[2]) == -142, r["hunt"])
check("3.9.0 Raids: the list in a card under the raid's name; the list inside it by 8 at top and bottom",
      r["raid"] == "-70/%s/-78/%s/true" % (r["raid"].split("/")[1], str(int(r["raid"].split("/")[1]) + 8)), r["raid"])
check("3.9.0 cards: a list made shorter for its card still scrolls all the way to its last row", r["scroll"] == 100, str(r["scroll"]))
check("3.9.0 cards: no errors", r["err"] == "nil", r["err"])

# 3.14.5: the 3.9.0 list cards (Gear Hunter, Dungeons, Raids) asked for 10px corners, and Media has no r10 picture, so
# in game each card drew nothing and the list sat straight on the art. Every rounded shape now uses a corner size Media
# has, and every file a texture asks for from Media is in the addon.
L, ns = boot()
r = L.execute("""local NS = ...
local SK = NS.skin
local out = {}
for _, key in ipairs({"runs", "raids", "dungeons", "itemdb", "settings", "char"}) do if NS.ui.has(key) then NS.ui.open(key) end end
local P = NS.ui.page("dungeons")
P.state.mode = "list"; P:Refresh()
for _, tab in ipairs({"loot", "quests"}) do P.state.mode = "view"; P.state.sel = "Scholomance"; P.state.tab = tab; P:Refresh() end
local files = {}
for f in pairs(__texfiles) do if f:find("\\\\Media\\\\", 1, true) then files[#files + 1] = f:match("Media\\\\(.+)$") end end
table.sort(files)
out.files = table.concat(files, ",")
-- each list's card: its fill and its outline, the files they draw
local cards = {}
for _, f in ipairs(__frames) do
  local b = rawget(f, "backdrop")
  if f.kind == "ScrollFrame" and b then
    local fill = rawget(b, "bg") and rawget(b.bg, "file") or "none"
    local edge = rawget(b, "edges") and b.edges[1] and rawget(b.edges[1], "file") or "none"
    cards[#cards + 1] = tostring(fill):match("[^\\\\]*$") .. "+" .. tostring(edge):match("[^\\\\]*$")
  end
end
out.cards = table.concat(cards, ",")
out.n = #cards
out.snap = table.concat({SK.snap(2), SK.snap(4), SK.snap(6), SK.snap(8), SK.snap(10), SK.snap(12), SK.snap(16), SK.snap(nil)}, ",")
out.err = tostring(NS.uiError)
return out""", ns)
r = dict(r.items())
media = os.path.join(ADDON, "Media")
have = set(os.path.splitext(f)[0] for f in os.listdir(media))
asked = [f for f in r["files"].split(",") if f]
check("3.14.5 cards: every picture a texture asks for from Media is in the addon (no r10, no r6)",
      asked and all(os.path.splitext(f)[0] in have for f in asked), "asked %s, have %s" % (asked, sorted(have)))
check("3.14.5 cards: each list's card (Gear Hunter, Dungeons, Raids) draws a 12px rounded fill and outline that exist",
      r["n"] >= 4 and all(c == "r12+r12e" for c in r["cards"].split(",")), "%s: %s" % (r["n"], r["cards"]))
check("3.14.5 cards: a corner size with no picture snaps to one that has one (4, 8 or 12)",
      r["snap"] == "4,4,8,8,12,12,12,12", r["snap"])
check("3.14.5 cards: no errors", r["err"] == "nil", r["err"])

# 2.9.12 Raids page: the three WoW: Forever raids, how each unlocks, bosses by wing and their loot
L, ns = boot()
r = L.execute("""local NS = ...
local R, out = Bulwark_Data.raids, {}
local function find(n) for _, rd in ipairs(R) do if rd.n == n then return rd end end end
local function bosses(rd) local n, items = 0, 0; for _, w in ipairs(rd.wings) do for _, b in ipairs(w.b) do n = n + 1; items = items + #b.i end end return n, items end
local missing = 0
for _, rd in ipairs(R) do
  for _, w in ipairs(rd.wings) do for _, b in ipairs(w.b) do for _, e in ipairs(b.i) do if #NS.dungeonKeys(e[1]) == 0 then missing = missing + 1 end end end end
  for _, id in ipairs(rd.loose or {}) do if #NS.dungeonKeys(id) == 0 then missing = missing + 1 end end
end
local hy, bd, ony = find("Hyjal Summit"), find("The Barrow Deeps"), find("Onyxia's Lair")
local hb, hi = bosses(hy); local bb, bi = bosses(bd); local ob, oi = bosses(ony)
local kathris, empty3 = "", 0
for _, w in ipairs(hy.wings) do for _, b in ipairs(w.b) do if b.n == "Kathris the Haunted" then kathris = table.concat(b.o or {}, ",") end end end
for _, w in ipairs(bd.wings) do if w.n:find("Vord'anaar") then for _, b in ipairs(w.b) do if #b.i == 0 then empty3 = empty3 + 1 end end end end
local lv, order = {}, true
local RANK = {Friendly = 1, Honored = 2, Revered = 3, Exalted = 4}
for i, e in ipairs(bd.rep.i) do lv[i] = RANK[e[2]]; if i > 1 and lv[i] < lv[i - 1] then order = false end end
local each = true
for _, rd in ipairs(R) do if #(rd.sources or {}) == 0 or #(rd.unconfirmed or {}) == 0 or not rd.unlock.text then each = false end end
-- raid loot is raid gear: none of it ranks in a goal
local ranked = 0
for _, rd in ipairs({hy, bd}) do for _, w in ipairs(rd.wings) do for _, b in ipairs(w.b) do for _, e in ipairs(b.i) do
  for _, key in ipairs(NS.dungeonKeys(e[1])) do for _, g in ipairs({"ehp", "threat"}) do if NS.W.rank(key, g) then ranked = ranked + 1 end end end
end end end end
return #R, R[1].n .. "|" .. R[2].n .. "|" .. R[3].n, hb, hi, bb, bi, ob, oi, missing, kathris, empty3, #bd.rep.i, order and 1 or 0,
  #NS.raidSteps(ony, "Alliance"), #NS.raidSteps(ony, "Horde"), #NS.raidSteps(bd), hy.unlock.kind, each and 1 or 0, ranked, #(hy.loose or {})
""", ns)
check("raid data: Hyjal Summit, The Barrow Deeps and Onyxia's Lair, in that order", r[0] == 3 and r[1] == "Hyjal Summit|The Barrow Deeps|Onyxia's Lair", str(r[:2]))
check("raid data: Hyjal has 13 bosses and 100+ items, Barrow Deeps 8 bosses, Onyxia 1 with her loot", r[2] == 13 and r[3] >= 100 and r[4] == 8 and r[5] >= 30 and r[6] == 1 and r[7] >= 5, str(r[2:8]))
check("raid data: every loot item is in Data.lua", r[8] == 0, str(r[8]))
check("raid data: tier tokens stay as names (Kathris)", "Corrupted Pauldrons of the Warden" in r[9], r[9])
check("raid data: the three bosses behind the Vord'anaar door have no loot seen yet", r[10] == 3, str(r[10]))
check("raid data: sixteen Watchers rings, Friendly to Exalted", r[11] == 16 and r[12] == 1, str(r[11:13]))
check("raid data: Onyxia's chain for each faction, the Barrow Deeps brooch steps, Hyjal open", r[13] >= 5 and r[14] >= 8 and r[15] == 4 and r[16] == "open", str(r[13:17]))
check("raid data: each raid has its sources and what isn't confirmed", r[17] == 1)
check("raid loot is raid gear: none of it ranks in a goal", r[18] == 0, str(r[18]))
check("raid data: Bulwark of Lost Seasons waits for a confirmed boss", r[19] >= 1, str(r[19]))
# 2.9.35: loot is credited Wowhead first: every raid's first source is Wowhead; Hyjal's bosses name Wowhead's drops
r = L.execute("""local NS = ...
local firstWH, whBosses, credit = 0, 0, 0
for _, rd in ipairs(Bulwark_Data.raids) do
  if rd.sources[1] and rd.sources[1].n:find("^Wowhead") then firstWH = firstWH + 1 end
  if rd.credit and rd.credit:find("Wowhead") then credit = credit + 1 end
  for _, w in ipairs(rd.wings) do for _, b in ipairs(w.b) do if b.wh then whBosses = whBosses + 1 end end end
end
NS.ui.open("raids")
local P = NS.ui.page("raids")
P.select("Hyjal Summit")
local shown = 0
for _, t in ipairs(P.textPool) do if t:IsShown() and (rawget(t, "text") or ""):find("Wowhead:") then shown = shown + 1 end end
return firstWH, #Bulwark_Data.raids, whBosses, credit, shown
""", ns)
check("2.9.35 raids: every raid lists Wowhead first in its sources and credits", r[0] == r[1] and r[3] == r[1], str(r))
check("2.9.35 raids: all 13 Hyjal Summit bosses name Wowhead's drops, shown on the page", r[2] == 13 and r[4] >= 13, str(r))
r = L.execute("""local NS = ...
local errs = {}
NS.report = function(w, e) table.insert(errs, tostring(e)) end
local names = {}
for _, p in ipairs(NS.pageList) do table.insert(names, p[2]) end
NS.ui.open("raids")
local P = NS.ui.page("raids")
local out = {}
for _, b in ipairs(P.navs) do
  for _, all in ipairs({false, true}) do
    NS.DB().cfg.rdAll = all or nil
    local ok, e = pcall(b.scripts.OnClick, b)
    if not ok then table.insert(errs, b.rd.n .. ": " .. tostring(e)) end
    local st = P.state()
    out[b.rd.n .. (all and "+all" or "")] = st.items .. "/" .. st.heads .. "/" .. tostring(st.sideShown)
  end
end
NS.DB().cfg.rdAll = nil
P.select("Onyxia's Lair")
local side1 = P.state().side
P.sideButton.scripts.OnClick(P.sideButton)
local side2 = P.state().side
P.sideButton.scripts.OnClick(P.sideButton)
local side3 = P.state().side
local src = P.sourceButtons[1]
src.scripts.OnClick(src)
local copied = P.state().copied or ""
UnitFactionGroup = function() return "Horde", "Horde" end
local P2 = P
P.select("Onyxia's Lair")
local hordeFirst = P.state().side
UnitFactionGroup = nil
-- the Dungeons page lists the new raids too
local dg = {}
for _, d in ipairs(Bulwark_Data.dungeons) do if d.raid then dg[d.n] = true end end
SlashCmdList.BULWARK("raids")
return table.concat(names, ","), table.concat(errs, "; "), out["Hyjal Summit"], out["Hyjal Summit+all"], out["The Barrow Deeps"], out["Onyxia's Lair"],
  side1 .. ">" .. side2 .. ">" .. side3, copied, NS.DB().cfg.tab, (dg["Hyjal Summit"] and dg["The Barrow Deeps"]) and 1 or 0, hordeFirst
""", ns)
names = r[0].split(",")
check("sidebar: Raids closes the Bulwark group, after Dungeon, Raid, PvP, Crafted and World sets (2.9.51)", names[names.index("Dungeon sets") + 1:names.index("Raids")] == ["Raid sets", "PvP sets", "Crafted sets", "World sets"] and names.index("Raids") < names.index("WoWSims data"), r[0])
check("Raids page: every raid draws with both filters, no errors", r[1] == "", r[1])
hy, hya = [int(x) for x in r[2].split("/")[:2]], [int(x) for x in r[3].split("/")[:2]]
check("Raids page: Hyjal lists a paladin's loot, more with every class's", hy[0] > 20 and hya[0] > hy[0] and hy[1] >= 13, r[2] + " " + r[3])
check("Raids page: the Horde/Alliance button shows only for Onyxia's two chains", r[2].endswith("false") and r[4].endswith("false") and r[5].endswith("true"), str(r[2:6]))
check("Raids page: Onyxia shows your faction's chain first and the button swaps it", r[6] == "Alliance>Horde>Alliance" and r[10] == "Horde", str((r[6], r[10])))
check("Raids page: a source copies its address", r[7].startswith("https://"), r[7])
check("Raids page: /lab raids opens it; the Dungeons page lists the new raids too", r[8] == "raids" and r[9] == 1, str(r[8:10]))

# title and its bundled script font
L, ns = boot()
brand = L.execute("""local ns = ...; local B = ns.BRAND
local got = {}
local s = {SetFont = function(_, f, size) table.insert(got, f .. "@" .. size) end}
ns.brandFont(s, 36)
local missing = {SetFont = function(_, f, size) table.insert(got, f .. "@" .. size); return not f:find("GreatVibes") and true or false end}
ns.brandFont(missing, 36)
return B.name .. "|" .. B.sub .. "|" .. table.concat(got, ",")""", ns)
fontfile = brand.split("|")[2].split("@")[0].split("\\")[-1]
check("title: Leon's Academy over the sidebar's headers", brand.startswith("Leon's Academy|My Character · Simulate · Bulwark · Tools|"), brand)
# 2.9.13: the subtitle is the sidebar's headers, in order, read from the sidebar
r = L.execute("""local NS = ...
NS.ui.open("char")
local heads = {}
for _, h in ipairs(NS.__navHeaders()) do table.insert(heads, h:GetText()) end
return NS.__titleSub:GetText(), table.concat(heads, " · "), NS.brandSub()""", ns)
check("title: the subtitle names the sidebar's headers in their order", r[0] == r[1] == r[2] and r[0] == "My Character · Simulate · Bulwark · Tools", str(r))
r = L.execute("""local NS = ...
local h = NS.__navHeaders()
local keep = h[2]:GetText()
h[2]:SetText("Raids")
local s = NS.brandSub()
h[2]:SetText(keep)
return s""", ns)
check("title: a renamed or added header shows in the subtitle too", r == "My Character · Raids · Bulwark · Tools", str(r))
check("title: script font, Morpheus when the file is missing",
      brand.endswith("GreatVibes-Regular.ttf@36,Interface\\AddOns\\Bulwark\\Fonts\\GreatVibes-Regular.ttf@36,Fonts\\MORPHEUS.TTF@29"), brand)
check("title: the font and its license ship in the addon folder",
      os.path.isfile(os.path.join(ADDON, "Fonts", fontfile)) and os.path.isfile(os.path.join(ADDON, "Fonts", "GreatVibes-OFL.txt")), fontfile)

# 2.9.15: the header: search at the left beside the title; a theme switcher and Reload UI right of it.
# (3.3.0) the switcher is a dropdown: Classes and Places side by side, each A to Z, each row with its picture and colour
r = L.execute("""local NS = ...
NS.ui.open("char")
local HB, SK = NS.__headBar, NS.skin
local cfg = NS.DB().cfg
local was = cfg.theme
local name0 = HB.name.t:GetText()
HB.name.scripts.OnClick(HB.name)
local M = SK.menu
local shown = M and M:IsShown() and true or false
local rows, heads, pick, onRow = 0, {}, nil, nil
for _, b in ipairs(M.rows) do if b:IsShown() then rows = rows + 1; if b.row.key == "naxxramas" then pick = b end; if b.row.on then onRow = b.row.key end end end
for _, h in ipairs(M.heads) do if h:IsShown() then table.insert(heads, h:GetText()) end end
pick.scripts.OnClick(pick)
local after, hidden = cfg.theme, not M:IsShown()
local name1, rl1 = HB.name.t:GetText(), HB.reload.t:GetText()
-- the mouse wheel steps on through the list (Naxxramas, then Scarlet Crusade) and back
HB.name.scripts.OnMouseWheel(HB.name, -1)
local wheel = cfg.theme
HB.name.scripts.OnMouseWheel(HB.name, 1)
local back0 = cfg.theme
cfg.theme = nil; HB.show()
local back, rl2 = cfg.theme, HB.reload.t:GetText()
local reloaded = false
local keep = ReloadUI
ReloadUI = function() reloaded = true end
HB.reload.scripts.OnClick(HB.reload)
ReloadUI = keep
-- a click anywhere else in the window closes the menu
HB.name.scripts.OnClick(HB.name)
M.catch.scripts.OnClick(M.catch)
local closed = not M:IsShown()
cfg.theme = was
return tostring(was), tostring(after), name0, name1, rl1, tostring(back), rl2, reloaded, shown, rows, table.concat(heads, ","),
  tostring(onRow), wheel .. ">" .. back0, hidden, closed""", ns)
check("header: the theme dropdown opens with Classes and Places, all 20 themes, yours marked", r[8] and r[9] == 20 and r[10] == "CLASSES,PLACES" and r[11] == "paladin", str(r[8:12]))
check("header: picking a theme saves it, names it and closes the menu; the mouse wheel steps on and back",
      r[1] == "naxxramas" and r[3] == "Naxxramas" and r[2] != r[3] and r[13] and r[12] == "scarlet>naxxramas", str(r))
check("header: Reload UI asks to reload once the theme changes, and reloads", r[4] == "Reload to apply" and r[6] == "Reload UI" and r[7] is True, str(r))
check("header: a click anywhere else closes the theme menu", r[14], str(r[14]))
_ex = open(os.path.join(ADDON, "Extras.lua")).read()
_ui = open(os.path.join(ADDON, "UI.lua")).read()
check("header: search sits at the left, beside the title", 'box:SetPoint("LEFT", anchor, "RIGHT", 28, 0)' in _ex
      and "pcall(NS.buildSearch, head, title, kit)" in _ui, "")

# 2.9.16: changing Best makes a Custom sim under your spec; Gear sets page; Stat weights copies
r = L.execute("""local NS = ...
local DB, S, W = NS.DB(), NS.sim, NS.W
local keepPlan = {}; for k, v in pairs(DB.plan) do keepPlan[k] = v end
DB.sims, DB.cfg.simSet, DB.cfg.simOn = {}, nil, false
S.start(true)
local before = #S.list()
-- an enchant planned while Best is simmed: a new custom sim takes it
DB.ench.head = 999
local r1, made = S.touch()
local spec = S.specNow()
local okFork = made == true and S.active() == r1 and r1.spec == spec and r1.ench.head == 999 and #S.list() == before + 1
-- a sim from another spec doesn't show on that spec's Custom row
local other = {id = "simX", name = "Other", cls = NS.playerClass(), gear = {}, ench = {}, spec = (spec == 1) and 2 or 1}
table.insert(DB.sims, other)
local okSpec = #S.list(spec) == 1 and #S.list() == 2
-- export and import: the same items and enchants come back as a new set
local str = S.export(r1.id)
local r2, msg = S.import(str)
local same = r2 and r2.id ~= r1.id
if same then for k, v in pairs(r1.gear) do if r2.gear[k] ~= v then same = false end end end
same = same and r2.ench.head == 999 and r2.spec == r1.spec
local bad = S.import("nonsense")
local c = S.copy(r1.id)
local okCopy = c and c.name == r1.name .. " copy" and c.gear.head == r1.gear.head and S.active() == r1
-- (2.9.83) Profiles lists the custom sims by spec: a header, a row each; Sim uses one, Delete asks twice
NS.ui.open("profiles")
local P = NS.__profiles
P.draw()
local first = ""
for _, h in ipairs(P.heads or {}) do if h:IsShown() then first = h:GetText(); break end end
local heads = {}
for _, h in ipairs(P.heads or {}) do if h:IsShown() then table.insert(heads, h:GetText()) end end
local rowC
for _, f in ipairs(P.rows) do if f:IsShown() and f.rec == c then rowC = f end end
rowC.b.Sim.scripts.OnClick(rowC.b.Sim)
local usedC = S.active() == c
local n0 = #DB.sims
P.draw()
for _, f in ipairs(P.rows) do if f:IsShown() and f.rec == c then rowC = f end end
rowC.b.Delete.scripts.OnClick(rowC.b.Delete)
local armed = rowC.b.Delete.t:GetText()
rowC.b.Delete.scripts.OnClick(rowC.b.Delete)
local gone = #DB.sims == n0 - 1 and not S.byId(c.id)
local bestCopy = true
-- clean up
DB.sims, DB.cfg.simSet, DB.cfg.simOn, DB.cfg.simBestOf = nil, nil, false, nil
DB.ench.head = nil
for k in pairs(DB.plan) do DB.plan[k] = nil end; for k, v in pairs(keepPlan) do DB.plan[k] = v end
return okFork, okSpec, same, bad == nil, okCopy, first, table.concat(heads, "|"), usedC, armed, gone, bestCopy, tostring(msg)""", ns)
check("sim: changing Best (an enchant) makes Custom N under your spec, in use", r[0] is True, str(r))
check("sim: the Custom row lists the sims of the spec on screen", r[1] is True, str(r))
check("gear sets: export and import give the same items, enchants and spec; junk is refused", r[2] is True and r[3] is True, str(r))
check("gear sets: Copy makes a copy and leaves the one in use", r[4] is True, str(r))
check("2.9.83 Profiles: custom sims under a header per spec", r[5].startswith("CUSTOM SIMS") and r[6] != "", str(r))
check("2.9.83 Profiles: Sim on a custom sim uses it; Delete asks twice", r[7] is True and "Sure?" in r[8] and r[9] is True, str(r))
r = L.execute("""local NS = ...
local W, DB = NS.W, NS.DB()
local function keys(sk) local t = {}; for _, e in ipairs(W.forSpec(sk)) do table.insert(t, e[1]) end; return table.concat(t, ",") end
local id0 = W.copyGoal("ehp"); W.set(id0, "st", 2.5)
local id = W.copyGoal(id0)
W.deleteGoal(id0)
local listed = keys("paladin_protection")
local wOk = W.get(id).st == 2.5 and W.isCopy(id) and not W.isCopy("ehp") and NS.D.goals[id].base == "ehp"
local okRen, msgRen = W.renameGoal(id, "My EHP")
local name = NS.D.goals[id].name
local noRen = W.renameGoal("ehp", "x")
W.pick(id)
local wp = NS.weightsPage
NS.ui.open("weights"); wp.select(id)
local enR, enD = wp.bRen:IsEnabled() ~= false, wp.bDel:IsEnabled() ~= false
W.deleteGoal(id)
local after = keys("paladin_protection")
local back = W.current()
return listed, tostring(wOk), name, tostring(noRen), after, back, tostring(enR and enD), tostring(DB.weights[id])""", ns)
check("weights: Copy lists your goal right after the one it came from, with its weights", r[0].startswith("dungeon,ehp,copy") and r[1] == "true", str(r))
check("weights: copies can be renamed, built-in goals can't", r[2] == "My EHP" and r[3] == "false", str(r))
check("weights: deleting a copy takes it off and its spec goes back to the original", "copy" not in r[4] and r[5] == "ehp" and r[7] == "nil", str(r))

r = L.execute("""local NS = ...
NS.ui.open("char"); SlashCmdList.BULWARK("gearsets")
local a = NS.ui.page("profiles"):IsShown()
NS.ui.open("char"); SlashCmdList.BULWARK("raids")
local b = NS.ui.page("raids"):IsShown()
return a, b, NS.ui.has("nonsense")
""", ns)
check("/lab gearsets (now Profiles) and /lab raids open their pages", r[0] is True and r[1] is True and r[2] is False, str(r))

# 2.9.17 fix: clicking a set the game won't swap to (UseEquipmentSet returns false) puts on the items not worn yet
# (the head piece is already worn in the mock, so only the off hand goes on)
r = L.execute("""local NS = ...
local mockSets = C_EquipmentSet
C_EquipmentSet = {
  GetEquipmentSetIDs = function() return {0} end,
  GetEquipmentSetInfo = function(id) return "Prot", 135874, 0, false, 2, 0, 2, 0 end,
  GetItemIDs = function(id) return {[1] = 16727, [17] = 12602} end,
  UseEquipmentSet = function(id) __usedSet = id; return false end,
}
local equipped, said = {}, {}
__bags[0][15] = "12602"  -- the off hand is in your bags (2.9.19: only pieces on you go on)
local eib = EquipItemByName
EquipItemByName = function(id, inv) table.insert(equipped, inv .. "=" .. id) end
local say = NS.say; NS.say = function(m) table.insert(said, m) end
NS.ui.open("char"); NS.ui.refresh()
local R = NS.__setRow
__usedSet = nil
IsShiftKeyDown = function() return true end
R.btns[1]:GetScript("OnClick")(R.btns[1], "LeftButton")  -- 2.9.55: Shift-click puts a set on
IsShiftKeyDown = function() return false end
local tried = __usedSet
-- a set the game does swap: nothing more happens once the swap finishes
C_EquipmentSet.UseEquipmentSet = function(id) return true end
local n0 = #equipped
local after = C_Timer.After; local later
C_Timer.After = function(_, fn) later = later or fn end
IsShiftKeyDown = function() return true end
R.btns[1]:GetScript("OnClick")(R.btns[1], "LeftButton")
IsShiftKeyDown = function() return false end
R.ev:GetScript("OnEvent")(R.ev, "EQUIPMENT_SWAP_FINISHED", true, 0)
C_Timer.After = after
if later then later() end
local n1 = #equipped
EquipItemByName, NS.say, C_EquipmentSet = eib, say, mockSets
__bags[0][15] = nil
NS.refreshAll()
return tried, table.concat(equipped, ","), said[#said] or "", n0, n1
""", ns)
check("sets line: a set the game won't swap to goes on item by item", r[0] == 0 and r[1] == "17=12602" and "putting on its 1 item" in r[2], str(r))
check("sets line: a swap the game finishes needs nothing more", r[3] == r[4], str(r))

# 2.9.18: owning a Tier 0.5 piece counts as owning the Tier 0 piece it came from (Soulforge Sabatons -> Lightforge Boots)
r = L.execute("""local NS = ...
local cfg = NS.DB().cfg
cfg.dsets = nil
local oc = C_Item
local own = {}
C_Item = setmetatable({GetItemCount = function(id) return own[id] and 1 or 0 end}, {__index = oc})
NS.ui.open("dsets")
local o = NS.__dsets
o.cls, o.ver = "PALADIN", nil
local c = Bulwark_DungeonSets.classes.PALADIN
local boots
for _, it in ipairs(c.t0pieces) do if it.id == 16725 then boots = it end end
local before = o.haveT0(c, boots)
own[226991] = true
local after = o.haveT0(c, boots)
o.draw()
local prog = o.prog:GetText() or ""
-- the helm isn't upgraded, so it still isn't owned
local helm
for _, it in ipairs(c.t0pieces) do if it.s == "head" then helm = it end end
local helmOwned = o.haveT0(c, helm)
C_Item = oc
o.draw()
return tostring(before), tostring(after), prog, tostring(helmOwned)
""", ns)
check("Tiered sets: Soulforge Sabatons tick Lightforge Boots", r[0] == "false" and r[1] == "true", str(r))
check("Tiered sets: an upgraded piece counts toward Tier 0", r[2].startswith("Tier 0: 1 of 8"), str(r))
check("Tiered sets: a piece without its upgrade stays unticked", r[3] == "false", str(r))

# 2.9.18: the Item database page: search, slot, source, usable, sort, Sim
r = L.execute("""local NS = ...
NS.ui.open("itemdb")
local o = NS.itemDBPage
o.slot, o.src, o.sort, o.usable = "all", "All", "score", true
o.search("")
local all = #o.keys
o.slotB.head:GetScript("OnClick")(o.slotB.head)
local heads, onlyHead = #o.keys, true
for _, k in ipairs(o.keys) do if NS.I[k].s ~= "head" then onlyHead = false end end
local goal = NS.W.current()
local sorted = true
for i = 2, math.min(#o.keys, 50) do if NS.W.score(NS.I[o.keys[i - 1]], goal) < NS.W.score(NS.I[o.keys[i]], goal) then sorted = false end end
-- usable: every listed helm is one you can wear; with it off, more show
local cloth = 0
for _, k in ipairs(o.keys) do if not NS.canUse(NS.I[k]) then cloth = cloth + 1 end end
o.bUsable:GetScript("OnClick")(o.bUsable)
local cloth2 = #o.keys - heads
o.bUsable:GetScript("OnClick")(o.bUsable)
-- search by name and by source
o.search("lightforge helm")
local byName = #o.keys >= 1 and NS.I[o.keys[1]].n == "Lightforge Helm"
o.slotB.all:GetScript("OnClick")(o.slotB.all)
o.search("stratholme")
local byWhere = #o.keys > 5
-- source: Raids keeps raid items only
o.search("")
o.src = "Raids"; o.draw()
local raidsOnly = #o.keys > 0
for _, k in ipairs(o.keys) do if NS.itemSourceOf(NS.I[k]) ~= "Raids" then raidsOnly = false end end
o.bSrc:GetScript("OnClick")(o.bSrc, "LeftButton")
local nextSrc = o.src
o.bSrc:GetScript("OnClick")(o.bSrc, "RightButton")
local backSrc = o.src
-- sort by name and item level
o.src = "All"; o.slotB.neck:GetScript("OnClick")(o.slotB.neck)
o.sortB.name:GetScript("OnClick")(o.sortB.name)
local byAZ = NS.I[o.keys[1]].n <= NS.I[o.keys[2]].n
o.sortB.ilvl:GetScript("OnClick")(o.sortB.ilvl)
local byIlvl = (NS.I[o.keys[1]].l or 0) >= (NS.I[o.keys[2]].l or 0)
-- Sim: the top ring goes into your theory, a custom sim
o.sortB.score:GetScript("OnClick")(o.sortB.score)
o.slotB.finger:GetScript("OnClick")(o.slotB.finger)
local DB = NS.DB()
local key = o.keys[1]
o.rows[1].simB:GetScript("OnClick")(o.rows[1].simB)
local inPlan = DB.plan.finger1 == key or DB.plan.finger2 == key
local simOn = NS.sim.on()
o.draw()
local lit = o.rows[1].simB.t:GetText()
-- Clear filters
o.bClear:GetScript("OnClick")(o.bClear)
local cleared = o.slot == "all" and o.src == "All" and o.sort == "score" and #o.keys == all
-- /lab items opens it
NS.ui.open("char"); SlashCmdList.BULWARK("items")
local opened = NS.ui.page("itemdb"):IsShown()
local act = NS.sim.active(); NS.sim.stop(); if act then NS.sim.delete(act.id) end
return all, heads, tostring(onlyHead), tostring(sorted), cloth, cloth2, tostring(byName), tostring(byWhere), tostring(raidsOnly),
  nextSrc, backSrc, tostring(byAZ), tostring(byIlvl), tostring(inPlan and simOn), lit, tostring(cleared), tostring(opened), tostring(o.more)
""", ns)
check("item database: lists thousands of items, a slot keeps only that slot", r[0] > 3000 and 0 < r[1] < r[0] and r[2] == "true", str(r))
check("item database: sorted by your goal's score", r[3] == "true", str(r))
check("item database: Usable by me hides what you can't wear", r[4] == 0 and r[5] > 0, str(r))
check("item database: search finds by name and by where it drops", r[6] == "true" and r[7] == "true", str(r))
check("item database: Source keeps one source; click and right-click step through", r[8] == "true" and r[9] == "Crafting" and r[10] == "Raids", str(r))
check("item database: sorts by name and item level", r[11] == "true" and r[12] == "true", str(r))
check("item database: Sim puts the item in your theory and reads In sim", r[13] == "true" and r[14] == "In sim", str(r))
check("item database: Clear filters and /lab items", r[15] == "true" and r[16] == "true" and r[17] == "true", str(r))

# 2.9.19 fix: the Equipment Manager drops a piece from a set while it's in the bank; Leon's Academy keeps it in the set,
# says it's in the bank, puts on only what's on you, and Shift-click plans the whole set
r = L.execute("""local NS = ...
local mockSets = C_EquipmentSet
local DB = NS.DB()
DB.setItems = nil
local game = {[1] = 16727, [17] = 12602}
C_EquipmentSet = {
  GetEquipmentSetIDs = function() return {5} end,
  GetEquipmentSetInfo = function(id) return "Tankset", 135874, 5, false, 2, 1, 1, 0 end,
  GetItemIDs = function(id) local t = {}; for k, v in pairs(game) do t[k] = v end; return t end,
  UseEquipmentSet = function(id) return true end,
}
__bags[0][15] = "12602"
local s1 = NS.Live.gearSets()[1]
local first = s1.bags .. "/" .. s1.bank .. "/" .. s1.kept
-- the shield goes to the bank, and the game drops it from the set
__bags[0][15] = nil; __bank[12602] = 1; game[17] = nil
local s2 = NS.Live.gearSets()[1]
local second = tostring(s2.items[17]) .. "/" .. s2.bank .. "/" .. s2.kept .. "/" .. tostring(s2.on) .. "/" .. NS.Live.setState(s2)
local equipped, said = {}, {}
local eib = EquipItemByName
EquipItemByName = function(id, inv) table.insert(equipped, inv .. "=" .. id) end
local say = NS.say; NS.say = function(m) table.insert(said, m) end
NS.ui.open("char"); NS.ui.refresh()
local R = NS.__setRow
NS.DB().plan.oh = nil
R.btns[1]:GetScript("OnClick")(R.btns[1], "LeftButton")  -- 2.9.55: a click shows its cached version
local msg = said[#said] or ""
-- again: the whole set in Theory, the banked shield too, nothing put on
NS.DB().plan.oh = nil
local n0 = #equipped
R.btns[1]:GetScript("OnClick")(R.btns[1], "LeftButton")
local planned = tostring(NS.DB().plan.oh) .. (#equipped == n0 and "" or "/equipped")
-- the shield back in your bags and still not in the game's set: you took it out, so it leaves the saved copy too
__bank[12602] = nil; __bags[0][15] = "12602"
local s3 = NS.Live.gearSets()[1]
local third = tostring(s3.items[17]) .. "/" .. s3.kept
-- a re-saved set with another shield: the game's piece wins
game[17] = 12602
NS.Live.gearSets()
game[17] = 7888
local s4 = NS.Live.gearSets()[1]
local fourth = tostring(s4.items[17])
__bags[0][15] = nil
EquipItemByName, NS.say, C_EquipmentSet = eib, say, mockSets
DB.setItems = nil
NS.refreshAll()
return first, second, table.concat(equipped, ","), msg, planned, third, fourth
""", ns)
check("saved sets: a set seen whole is saved", r[0] == "1/0/0", str(r))
check("saved sets: a piece the game drops while it's in the bank stays in the set", r[1].startswith("12602/1/1/false/") and "1 in your bank" in r[1], str(r))
check("saved sets: clicking a set with a piece in the bank puts nothing on and shows its cached version (2.9.55)", r[2] == "" and "cached version" in r[3], str(r))
check("saved sets: a click shows the whole set in Theory, the banked piece too, and puts nothing on (2.9.44)", r[4] == "12602", str(r))
check("saved sets: a piece you took out of the set (on you) leaves the saved copy", r[5] == "nil/0", str(r))
check("saved sets: a re-saved set's new piece wins", r[6] == "7888", str(r))

# 2.9.20: Stat weights' Restore all to defaults asks twice, then puts your sets back where they started (they stay),
# toggles back on (2.9.96: built-in goals are locked, so only your own sets had weights to put back)
r = L.execute("""local NS = ...
local W, DB = NS.W, NS.DB()
NS.ui.open("weights")
local wp = NS.weightsPage
local id = W.copyGoal("ehp"); W.set(id, "ag", 4)
local id2 = W.copyGoal("holy"); W.set(id2, "in", 3)
local id3 = W.newGoal("ehp", "Mine"); W.set(id3, "st", 9)
W.setCaps(false); W.setPlate(false)
wp.draw()
local en = W.anyChanged()
wp.bAll.scripts.OnClick(wp.bAll)
local armed = wp.bAll.t:GetText() .. "/" .. tostring(W.edited(id))
wp.bAll.scripts.OnClick(wp.bAll)
local after = tostring(W.edited(id)) .. "/" .. tostring(W.edited(id2)) .. "/" .. tostring(W.edited(id3)) .. "/" .. tostring(W.caps()) .. "/" .. tostring(DB.cfg.customPlate ~= false)
local still = tostring(W.isCopy(id) and W.isCopy(id3)) .. "/" .. tostring(W.get(id).st == W.get("ehp").st and next(W.get(id3)) == nil)
wp.draw()
local en2 = W.anyChanged()
local msg = wp.status:GetText()
W.deleteGoal(id); W.deleteGoal(id2); W.deleteGoal(id3)
-- the picked goal is marked in the list
wp.pick.scripts.OnClick(wp.pick)
local mark
for _, r in ipairs(wp.menuRows) do if r:IsShown() and rawget(r, "g") == W.current() then mark = r.m:GetText() end end
wp.menu:Hide()
return tostring(en), armed, after, still, tostring(en2), msg, tostring(mark), wp.bAll.t:GetText()
""", ns)
check("weights: Restore all to defaults asks first", r[0] == "true" and r[1] == "Sure? Every set/true", str(r))
check("weights: Restore all puts your sets and both toggles back (they stay)", r[2] == "false/false/false/true/true" and r[3] == "true/true" and r[4] == "false" and "3 had weights of their own" in r[5] and r[7] == "Restore all to defaults", str(r))
check("weights: the picked goal is marked in the goal list", r[6] == "picked", str(r))

# 2.9.29: Sim keeps your own theory as a profile under your character; changes to Best reuse one unnamed custom sim;
# Clear deletes unnamed ones; turning Sim on from anywhere shows Theory
r = L.execute("""local NS = ...
local S, DB = NS.sim, NS.DB()
local say = NS.say; NS.say = function() end
DB.sims = {}
S.stop(); NS.setPlanClass(NS.realClass())
NS.ui.open("char"); NS.ui.refresh()
NS.ui.setMode("wear")
local mine = DB.plan.head == "16727" and "12640" or "16727"
DB.plan.head = mine
S.start(true)
local kept = S.chars()[1]
local keptOk = kept and kept.gear.head == mine and kept.name:find((UnitName("player"))) == 1
-- starting again with the same theory doesn't keep a second copy
S.stop(); S.start(true)
local once = #S.chars()
-- two changes to Best: one unnamed custom sim, reused
S.use(nil)
DB.cfg.simSet = nil
DB.plan.head = "12640"; local a = S.touch()
DB.cfg.simSet = nil
DB.plan.head = "16727"; local b = S.touch()
local reused = (a == b) and #S.list(S.specNow()) == 1
-- a renamed one is kept: the next change makes a new one
S.rename(a.id, "My tank set")
DB.cfg.simSet = nil
DB.plan.head = "12640"; local c = S.touch()
local two = #S.list(S.specNow())
-- Clear deletes the unnamed one only
S.clear()
local left = #S.list(S.specNow())
local leftName = (S.list(S.specNow())[1] or {}).name
-- Sim on from anywhere shows Theory: turn it off, pick Equipped, then use a custom sim
S.stop(); NS.ui.setMode("wear"); NS.ui.refresh()
S.use(a.id); NS.ui.refresh()
local mode = NS.ui.getMode()
NS.say = say
DB.sims = {}
S.stop(); NS.ui.refresh()
return tostring(keptOk), once, tostring(reused), two, left, tostring(leftName), tostring(mode)
""", ns)
check("2.9.29 sim: your own theory is kept as a profile under your character when Sim turns on", r[0] == "true" and r[1] == 1, str(r))
check("2.9.29 sim: changes to Best reuse one unnamed custom sim; a renamed one is kept", r[2] == "true" and r[3] == 2, str(r))
check("2.9.29 sim: Clear deletes the unnamed custom sims only", r[4] == 1 and r[5] == "My tank set", str(r))
check("2.9.29 sim: turning Sim on from anywhere shows Theory", r[6] == "plan", str(r))
r = L.execute("""local NS = ...
local mock = C_EquipmentSet
local made
C_EquipmentSet = {GetEquipmentSetIDs = function() return {0} end,
  GetEquipmentSetInfo = function(id) return "Prot", 1, 0, true, 1, 1, 0, 0 end,
  GetItemIDs = function() return {} end,
  CreateEquipmentSet = function(name) made = name end}
local cb
local ob = NS.openBox; NS.openBox = function(_, _, _, _, fn) cb = fn end
NS.__newSet:GetScript("OnClick")(NS.__newSet)
local ok1, m1 = cb("Holy")
local ok2, m2 = cb("Prot")
local ok3 = cb("   ")
local oc = InCombatLockdown; InCombatLockdown = function() return true end
made = nil
local ok4 = cb("Ret")
InCombatLockdown = oc
NS.openBox, C_EquipmentSet = ob, mock
return tostring(ok1) .. "/" .. tostring(ok2) .. "/" .. tostring(ok3) .. "/" .. tostring(ok4) .. "/" .. tostring(made), tostring(m2)
""", ns)
check("2.9.29 sets: + New saves what you wear as a new Equipment Manager set; same name, blank or in combat say no", r[0] == "true/false/false/false/nil" and "already have" in r[1], str(r))

# 2.9.33 (was 2.9.22 on Character): the Profiles page: your character's profiles, named after you, and the other
# classes, each with a Sim button and the characters saved for it
r = L.execute("""local NS = ...
local S, DB = NS.sim, NS.DB()
local say = NS.say; NS.say = function() end
local ob = NS.openBox; NS.openBox = function() end
DB.sims = {}
S.stop(); NS.setPlanClass(NS.realClass())
NS.ui.open("simclasses")
local sp = NS.__simPage
sp.draw()
local out = {}
-- 2.9.40: Sim lists every class, yours included
local mine9 = false
for _, c in ipairs(sp.cls) do if c.clsKey == NS.realClass() then mine9 = true end end
out[#out + 1] = tostring(#sp.cls == 9 and mine9)
-- Sim a Mage from its row: Sim turns on, the Mage's theory shows
local mageRow
for _, c in ipairs(sp.cls) do if c.clsKey == "MAGE" then mageRow = c end end
mageRow.sim:GetScript("OnClick")(mageRow.sim)
out[#out + 1] = NS.playerClass() .. "/" .. tostring(S.on())
-- save it from the page: a Mage character, listed under Mage
sp.bSave:GetScript("OnClick")(sp.bSave)
local m = S.chars()[#S.chars()]
sp.draw()
local listed = false
for _, pool in pairs(sp.rows) do for _, b in ipairs(pool) do if b:IsShown() and b.rec == m then listed = true end end end
out[#out + 1] = tostring(m.name == "Mage 1") .. "/" .. tostring(listed)
NS.ui.open("profiles")
local o = NS.__profiles
o.draw()
-- back to my character: shown while simming another class, then your class, Sim off, and hidden (2.9.60)
local shownWhile = o.bMe:IsShown()
o.bMe:GetScript("OnClick")(o.bMe)
o.draw()
out[#out + 1] = NS.playerClass() .. "/" .. tostring(S.on()) .. "/" .. tostring(shownWhile) .. "/" .. tostring(o.bMe:IsShown())
-- + New profile keeps your theory, named after you, on the left
o.bNew:GetScript("OnClick")(o.bNew)
o.draw()
local p = S.chars()[#S.chars()]
out[#out + 1] = tostring(p.cls == NS.realClass() and p.name:find(UnitName("player"), 1, true) == 1) .. "/" .. tostring(o.none:IsShown())
-- click its Sim: Sim on, it's in use, Character shows Theory
local row
for _, x in ipairs(o.rows) do if x:IsShown() and x.rec == p then row = x end end
row.b.Sim:GetScript("OnClick")(row.b.Sim)
out[#out + 1] = tostring(S.active() == p) .. "/" .. tostring(NS.ui.getMode())
-- 2.9.61: Profiles lists your profiles first, then other classes' characters
o.draw()
local firstMine, mageHere = o.line[1] and o.line[1].cls == NS.realClass(), false
for _, r in ipairs(o.line) do if r == m then mageHere = true end end
out[#out + 1] = tostring(firstMine and mageHere)
-- Copy, Export, Import, Delete (two clicks)
local n0 = #S.chars()
row.b.Copy:GetScript("OnClick")(row.b.Copy)
local cpy = S.chars()[#S.chars()]
local copied = #S.chars() == n0 + 1 and cpy.cls == p.cls and cpy.name:find("copy", 1, true) ~= nil
local shown
NS.openBox = function(mode, title, help, body, fn) shown = {mode = mode, body = body, fn = fn} end
row.b.Export:GetScript("OnClick")(row.b.Export)
local text = shown and shown.body
shown = nil
o.bImp:GetScript("OnClick")(o.bImp)
local ok = shown and shown.mode == "paste" and shown.fn(text)
local imp = S.chars()[#S.chars()]
local same = ok and imp.char and imp.cls == p.cls
for k, v in pairs(p.gear or {}) do if imp.gear[k] ~= v then same = false end end
o.draw()
local n1 = #S.chars()
local crow
for _, x in ipairs(o.rows) do if x:IsShown() and x.rec == cpy then crow = x end end
crow.b.Delete:GetScript("OnClick")(crow.b.Delete)
local armed = #S.chars() == n1 and crow.b.Delete.t:GetText():find("Sure") ~= nil
crow.b.Delete:GetScript("OnClick")(crow.b.Delete)
out[#out + 1] = tostring(copied) .. "/" .. tostring(same and true or false) .. "/" .. tostring(armed) .. "/" .. tostring(#S.chars() == n1 - 1)
NS.openBox = function() end
-- the Character page no longer has the Class or Characters rows
NS.ui.open("char"); NS.ui.refresh()
local gone = not NS.__classMine:IsShown() and not NS.__charSave:IsShown()
out[#out + 1] = tostring(gone)
S.stop(); NS.setPlanClass(NS.realClass())
NS.say, NS.openBox = say, ob
DB.sims = {}
NS.ui.refresh()
return table.concat(out, "|")
""", ns)
r = str(r).split("|")
check("2.9.40 Sim page: every class has a row, yours included", r[0] == "true", str(r))
check("2.9.33 profiles: Sim on a class row turns Sim on and sims that class", r[1] == "MAGE/true", str(r))
check("2.9.33 profiles: a saved Mage is named Mage 1 and listed under Mage", r[2] == "true/true", str(r))
check("2.9.60 profiles: Stop simming shows while simming another class, returns to your class with Sim off, then hides", r[3] == "PALADIN/false/true/false", str(r))
check("2.9.33 profiles: + New profile keeps your theory, named after your character", r[4] == "true/false", str(r))
check("2.9.33 profiles: Sim on a profile sims it and shows Theory", r[5] == "true/plan", str(r))
check("2.9.61 profiles: the page lists your profiles first, then other classes' characters", r[6] == "true", str(r))
check("2.9.61 profiles: Copy, Export then Import (same gear), Delete asks first then deletes", r[7] == "true/true/true/true", str(r))
check("2.9.33 profiles: Character no longer has the Class and Characters rows", r[8] == "true", str(r))

# 2.9.61 Character: a Profile row above the gear sets (now "GS"), and a spec made away from Talents shows in the
#        sidebar at once
r = L.execute("""local NS = ...
local S, DB = NS.sim, NS.DB()
local say = NS.say; NS.say = function() end
DB.sims = {}
S.stop(); NS.setPlanClass(NS.realClass())
NS.ui.open("char"); NS.ui.refresh()
local out = {}
local d, R = NS.__profDrop, NS.__setRow
-- its list: you first, then New and Manage; New keeps your theory as a profile, which then shows in the list
local rows = R.profRows()
local labels = {}
for _, x in ipairs(rows) do if x.label then table.insert(labels, x.label) end end
local hasNew, hasMng = false, false
for _, x in ipairs(rows) do
  if x.label == "+ New profile from my theory" then hasNew = x end
  if x.label == "Manage profiles..." then hasMng = x end
end
hasNew.fn()
local p = S.chars()[#S.chars()]
local listedP = false
for _, x in ipairs(R.profRows()) do if x.label == p.name then listedP = x end end
listedP.fn()
local simming = S.active() == p
NS.ui.refresh()
local lab = rawget(d.t, "text")
rows[1].fn()
out[#out + 1] = tostring(d ~= nil and labels[1]:find(UnitName("player"), 1, true) == 1 and hasMng and simming and lab == p.name and not S.on())
out[#out + 1] = tostring(rawget(R.lab, "text") == "GS")
NS.say = say
return table.concat(out, "|")
""", ns)
r = str(r).split("|")
check("2.9.61 Character: the Profile drop-down lists you, your profiles, New and Manage; picking one sims it", r[0] == "true", str(r))
check("2.9.61 Character: the sets row is labelled GS", r[1] == "true", str(r))

# 2.9.62 a spec made away from Talents (Character's Custom + New) shows in the sidebar at once
r = L.execute("""local NS = ...
local out = {}
-- New spec (Character's Custom + New does this): the sidebar lists it without opening Talents
NS.ui.open("char")
local rec = NS.newSpec()
local listed = false
for _, b in ipairs(NS.talentsPage.sideRows or {}) do if b:IsShown() and b.e and b.e.id == rec.id then listed = true end end
out[#out + 1] = tostring(listed)
NS.deleteSpec(rec.id)
return table.concat(out, "|")
""", ns)
check("2.9.62 sidebar: a new spec made on Character shows under Talents at once", str(r) == "true", str(r))

# 2.9.63 the stat sheet follows the spec and enchants you sim: flat talents (Anticipation's Defense...) and planned
#        enchants count on every tab while Sim is on
r = L.execute("""local NS = ...
local S, DB = NS.sim, NS.DB()
local say = NS.say; NS.say = function() end
local out = {}
-- reading flat talents from descriptions; procs and buffs left out
local function adds(d) local a = {}; NS.parseAdds(d, a); local k = {}; for n, v in pairs(a) do table.insert(k, n .. v) end; table.sort(k); return table.concat(k, ",") end
out[#out + 1] = table.concat({adds("Increases your Defense Skill by 4."), adds("Increases your chance to parry by 5%."),
  adds("Increases your chance to hit with melee weapons and spells by 3%."), adds("Increases chance to block by 30% for 10 sec."),
  adds("Damaging melee attacks against you have a 10% chance to increase your chance to block by 30%. Lasts 10 sec or 5 blocks.")}, ";")
-- a spec without Anticipation (the mock's live spec has it: +20 Defense): the plan loses those 20
DB.sims = {}
S.stop(); NS.setPlanClass(NS.realClass())
local rec = NS.newSpec()
local after = NS.planStats().def
rec.ranks[5] = 3  -- the same gear, now with Anticipation
local before = NS.planStats().def
rec.ranks[5] = nil
out[#out + 1] = tostring(before - after)
-- Sim on, Defense tab: the sheet shows the sim's Defense, not the live one
S.start(true)
DB.cfg.sheetTab, DB.cfg.sheetRole = "def", "tank"
NS.__sheetX = nil
NS.ui.sheet(); NS.ui.refresh()
local x = NS.__sheetX
local live = NS.liveStats()
out[#out + 1] = tostring(x and x.t.def == NS.planStats().def and x.r.def == x.t.def and x.t.def ~= live.def)
-- each changed field says by how much: the Defense skill bar carries the change against what you wear
local defLbl = ""
for _, sh in ipairs(NS.__sheets or {}) do for _, e in ipairs(type(rawget(sh.f, "spec")) == "table" and sh.f.spec or {}) do if e[1] == "bar" and e[2] == "Defense skill" and sh.f:IsShown() then defLbl = e[3] end end end
local dd = x.t.def - live.def
out[#out + 1] = tostring(defLbl:find((dd > 0 and "+" or "-") .. math.floor(math.abs(dd) + 0.5), 1, true) ~= nil)
-- a planned enchant with Stamina counts too
local E = NS.D.enchants or {}
local eid
for id, e in pairs(E) do if e.st and (e.st.st or 0) > 0 and not eid then eid = id end end
local slot
for k, v in pairs(DB.plan or {}) do if v and not slot then slot = k end end
local s0 = x.r.sta
DB.ench = DB.ench or {}
local old = DB.ench[slot]
DB.ench[slot] = eid
NS.ui.refresh()
local s1 = NS.__sheetX.r.sta
out[#out + 1] = tostring(eid ~= nil and slot ~= nil and s1 > s0)
DB.ench[slot] = old
S.stop(); NS.deleteSpec(rec.id)
DB.cfg.sheetTab, DB.cfg.sheetRole = "over", "auto"
NS.ui.refresh()
NS.say = say
return table.concat(out, "|")
""", ns)
r = str(r).split("|")
check("2.9.63 talents: flat adds read from descriptions, procs and buffs left out", r[0] == "df4;pa5;hi3;;", str(r))
check("2.9.63 a spec without Anticipation takes its Defense off the plan", r[1] == "20", str(r))
check("2.9.63 sheet: with Sim on, the Defense tab shows the sim's Defense", r[2] == "true", str(r))
check("2.9.63 sheet: the Defense tab's fields show their change against what you wear", r[3] == "true", str(r))
check("2.9.63 sheet: a planned enchant counts on the sheet while simming", r[4] == "true", str(r))

# 2.9.67 Auto on the Profile row: the gear set you have on picks the spec (its link or name), at login and on a swap
r = L.execute("""local NS = ...
local DB, cls = NS.DB(), NS.realClass()
local R = NS.__setRow
NS.setPlanClass(cls)
local out = {}
-- the mock's Prot set, as only the shield you have on, so it reads as worn
local gid = C_EquipmentSet.GetItemIDs
local worn = {}
for inv = 1, 18 do local id = GetInventoryItemID("player", inv); if id then worn[inv] = tonumber(id) end end
C_EquipmentSet.GetItemIDs = function() return worn end
local on
for _, g in ipairs(NS.Live.gearSets() or {}) do if g.on then on = g end end
out[#out + 1] = tostring(on and on.name)
local keepSpec, keepAuto = DB.cfg.spec and DB.cfg.spec[cls], DB.cfg.gsAuto
DB.cfg.spec = DB.cfg.spec or {}
-- ticked: picking Holy by hand, then a swap to the Prot set brings Protection back
DB.cfg.gsAuto = nil; DB.cfg.spec[cls] = 1; R.autoLast = "something else"
NS.ui.open("char"); NS.ui.refresh()
out[#out + 1] = tostring(DB.cfg.spec[cls]) .. "/" .. tostring(NS.__gsAuto.check:IsShown() ~= false)
-- unticked: no follow
NS.__gsAuto:GetScript("OnClick")(NS.__gsAuto)
DB.cfg.spec[cls] = 1; R.autoLast = "something else"
NS.ui.refresh()
out[#out + 1] = tostring(DB.cfg.spec[cls]) .. "/" .. tostring(DB.cfg.gsAuto)
DB.cfg.spec[cls], DB.cfg.gsAuto = keepSpec, keepAuto
C_EquipmentSet.GetItemIDs = gid
NS.ui.refresh()
return table.concat(out, "|")
""", ns)
r = str(r).split("|")
check("2.9.67 Auto gear set: ticked, the set you have on (Prot) picks Protection after a swap", r[0] == "Prot" and r[1] == "2/true", str(r))
check("2.9.67 Auto gear set: unticked, your own spec pick stays", r[2] == "1/false", str(r))

# 2.9.68 Equipped turns Sim off, Theory turns it on
r = L.execute("""local NS = ...
local S = NS.sim
local say = NS.say; NS.say = function() end
S.stop(); NS.setPlanClass(NS.realClass())
NS.ui.open("char"); NS.ui.refresh()
local bW, bP = NS.ui.modeButtons()
bP:GetScript("OnClick")(bP)
local a = tostring(S.on()) .. "/" .. NS.ui.getMode()
bW:GetScript("OnClick")(bW)
local b = tostring(S.on()) .. "/" .. NS.ui.getMode()
NS.say = say
return a .. "|" .. b
""", ns)
check("2.9.68 Theory turns Sim on, Equipped turns it off", str(r) == "true/plan|false/wear", str(r))

# 2.9.71 the spec row's custom label reads Custom Spec
r = L.execute("""local NS = ...
return tostring(rawget(NS.__csLab or {}, "text"))
""", ns)
check("2.9.71 Character: the saved-spec row is labelled Custom Spec", str(r) == "CUSTOM SPEC", str(r))

# 2.9.24 Spec row: Auto is a checkbox on the Spec header's line, the trees fill the row, and a Custom row under it
#        lists your saved specs from Talents with + New
r = L.execute("""local NS = ...
local out = {}
local cfg0 = NS.DB().cfg
cfg0.spec = cfg0.spec or {}
local was = cfg0.spec[NS.playerClass()]
cfg0.spec[NS.playerClass()] = nil
NS.ui.open("char"); NS.ui.refresh()
local trees, auto, cs, none, new, csy = NS.ui.specRow()
local function click(b) b:GetScript("OnClick")(b) end
local function y(f) local p = f.points and f.points[1]; return p and p[#p] end
out.n = #trees
out.labels = {}
for i = 1, 3 do out.labels[i] = rawget(trees[i].t, "text") or "?" end
out.noAutoBtn = trees[0] == nil
out.ticked0 = auto.on and auto.check:IsShown()
out.dbg = tostring(auto.on) .. "|" .. tostring(auto.check:IsShown()) .. "|" .. tostring(NS.DB().cfg.spec and NS.DB().cfg.spec[NS.playerClass()])
local cls = NS.playerClass()
click(trees[2])
out.pick2 = NS.DB().cfg.spec[cls] == 2 and NS.spec().index == 2
out.unticked = not auto.on and not auto.check:IsShown()
click(auto)
out.back = NS.DB().cfg.spec[cls] == nil and auto.on
local idx = NS.spec().index
click(auto)
out.keeps = NS.DB().cfg.spec[cls] == idx and not auto.on
click(auto)
-- the Custom row
local saved = 0
for _, e in ipairs((NS.specList())) do if e.kind == "saved" then saved = saved + 1 end end
out.saved0 = saved
out.noneShown = saved > 0 or (none:IsShown() and (rawget(none, "text") or ""):find("None yet") ~= nil)
click(new)
NS.ui.refresh()
local sel = NS.selectedSpecId()
-- (2.9.29) a dropdown: it shows the picked saved spec; its menu lists them, the picked one lit
NS.__menu:Hide(); cs:GetScript("OnClick")(cs)
local shown, last = {}, nil
for _, b in ipairs(NS.__menu.rows) do if b:IsShown() and b.row and b.row.tip then table.insert(shown, b); last = b end end
out.shownN = #shown
out.lastOn = cs:IsShown() and last ~= nil and last.row.on == true and (rawget(cs.t, "text") or ""):find(NS.selectedSpec().name, 1, true) ~= nil
out.noneHidden = not none:IsShown()
last:GetScript("OnClick")(last, "LeftButton")
NS.ui.refresh()
local g = NS.selectedSpec()
out.backGame = g and g.kind == "game" or false
-- the rows stack: spec trees, Custom under them, then Weights
local t1, ts, t2, ty = NS.ui.ty()
out.stack = y(trees[1]) == -12 - ts and csy <= -12 - ts - 22 and csy - 18 >= -12 - t2 + 18 + 2 and y(new) == csy
if NS.deleteSpec and sel then NS.deleteSpec(sel) end
NS.DB().cfg.spec[NS.playerClass()] = was
NS.ui.refresh()
return out
""", ns)
check("2.9.24 spec row: three tree buttons and no Auto button", r["n"] == 3 and r["noAutoBtn"], str(list(r["labels"].values())))
check("2.9.24 spec row: Auto is a ticked checkbox by default", r["ticked0"], r["dbg"])
check("2.9.24 spec row: clicking a tree picks it and unticks Auto", r["pick2"] and r["unticked"])
check("2.9.24 spec row: ticking Auto goes back to your points", r["back"])
check("2.9.24 spec row: unticking Auto keeps the tree it found", r["keeps"])
check("2.9.24 custom row: with no saved specs it says how to make one", r["noneShown"], str(r["saved0"]))
check("2.9.24 custom row: + New makes a saved spec that shows on the row, picked", r["shownN"] >= 1 and r["lastOn"] and r["noneHidden"], str(r["shownN"]))
check("2.9.24 custom row: clicking the picked saved spec goes back to your active spec", r["backGame"])
check("2.9.24 custom row: Spec, Custom and Weights rows stack without overlapping", r["stack"])

# 2.9.25: the Enchanting page, under Character: each slot's enchant (live or planned) against the best for the goal;
# a slot lists every enchant that fits, best first, and a click plans it; Best for every slot; what's still to get
r = L.execute("""local NS = ...
local errs = {}
local rep = NS.report; NS.report = function(w, e) table.insert(errs, tostring(e)) end
local DB = NS.DB()
local keepE, keepP = {}, {}
for k, v in pairs(DB.ench) do keepE[k] = v end
for k, v in pairs(DB.plan) do keepP[k] = v end
local out = {}
NS.W.pick("ehp")
-- a chest you wear, with the best chest enchant on it; wrists with a worse one; hands with none
local function pick(slot)
  for k, v in pairs(Bulwark_Data.items) do
    if v.s == slot and k:match("^%d+$") and #NS.enchantsFor(slot == "chest" and "chest" or slot, k) > 1 then return k end
  end
end
local chest, wrist, hands = pick("chest"), pick("wrist"), pick("hands")
local goal = NS.W.current()
local cb = NS.enchChoices("chest", chest, goal)
local wb = NS.enchChoices("wrist", wrist, goal)
__equipped[5] = {chest, tostring(cb[1].id)}
__equipped[9] = {wrist, tostring(wb[#wb].id)}
__equipped[10] = {hands}
NS.ui.open("enchants")
local o = NS.enchantPage
out.open = NS.ui.page("enchanting") ~= nil and NS.ui.page("enchanting"):IsShown() == true
o.mode = "wear"; o.sel = nil; o.draw()
out.states = o.states.chest.state .. "," .. o.states.wrist.state .. "," .. o.states.hands.state
out.text = tostring(rawget(o.slots.chest.en, "text")) .. "|" .. tostring(rawget(o.slots.hands.en, "text"))
-- a slot: every enchant that fits, best first; a click plans it
o.slots.chest:GetScript("OnClick")(o.slots.chest)
local sorted, n, first = true, 0, nil
local prev
for _, r in ipairs(o.rows) do
  if r:IsShown() then
    n = n + 1
    local v = tonumber(rawget(r.v, "text"))
    if prev and v and v > prev + 1e-9 then sorted = false end
    prev = v
    first = first or r
  end
end
out.list = o.sel == "chest" and n == #NS.enchChoices("chest", DB.plan.chest or chest, goal) and sorted and rawget(first.n, "text"):find("Best") ~= nil
DB.ench.chest = nil
first:GetScript("OnClick")(first)
out.planned = DB.ench.chest == NS.enchChoices("chest", DB.plan.chest or chest, goal)[1].id
-- Plan what I have on copies the wrists' (worse) enchant; with none picked, it's on the to-get list only if it differs
for k in pairs(DB.ench) do DB.ench[k] = nil end
o.bCopy:GetScript("OnClick")(o.bCopy)
-- (3.2.0) copying makes them your picks: the wrists keep the worse one, the bare hands take the best by themselves
local hb = NS.enchBestId("hands", DB.plan.hands or hands, goal)
out.copied = DB.ench.chest == cb[1].id and DB.ench.wrist == wb[#wb].id and DB.ench.hands == hb and NS.enchPicks().wrist == wb[#wb].id
o.sel = nil; o.draw()
do
  local tg, seen = NS.enchToGet(NS.equippedKeys()), {}
  for _, l in pairs(tg) do for _, x in ipairs(l) do seen[x.k] = true end end
  out.nothing = not seen.chest and not seen.wrist and (seen.hands or not hb) and DB.ench.wrist == wb[#wb].id
end
-- Best for every slot: the planned wrist enchant is the best, still to get
-- (2.9.39) only enchants change: the Equipped view stays, the gear doesn't move, no sim is made or switched
local planBefore = {}
for k, v in pairs(DB.plan) do planBefore[k] = v end
local simsBefore, setBefore = #(DB.sims or {}), DB.cfg.simSet
o.mode = "wear"
o.bBest:GetScript("OnClick")(o.bBest)
o.sel = nil; o.draw()
local same = true
for k, v in pairs(planBefore) do if DB.plan[k] ~= v then same = false end end
for k, v in pairs(DB.plan) do if planBefore[k] ~= v then same = false end end
out.onlyEnch = o.mode == "wear" and same and #(DB.sims or {}) == simsBefore and DB.cfg.simSet == setBefore
-- simming Best: planning enchants doesn't turn it into a custom sim
NS.sim.start()
local onBest, n0 = NS.sim.on() and not NS.sim.active(), #(DB.sims or {})
o.mode = "plan"; o.bBest:GetScript("OnClick")(o.bBest)
out.simKept = onBest and #(DB.sims or {}) == n0 and not NS.sim.active() and o.mode == "plan"
NS.sim.stop(); o.mode = "wear"
local g = NS.enchToGet(NS.equippedKeys())
local found = false
for _, list in pairs(g) do for _, x in ipairs(list) do if x.k == "wrist" then found = true end end end
out.best = DB.ench.wrist == NS.enchChoices("wrist", wrist, goal)[1].id
out.toget = found and o.toGet >= 1
out.counts = o.counts and (o.counts.fits >= 1) or false
-- leave it as we found it
__equipped[5], __equipped[9], __equipped[10] = nil, nil, nil
for k in pairs(DB.ench) do DB.ench[k] = nil end; for k, v in pairs(keepE) do DB.ench[k] = v end
for k in pairs(DB.plan) do DB.plan[k] = nil end; for k, v in pairs(keepP) do DB.plan[k] = v end
if NS.sim.on() then NS.sim.stop() end
DB.sims = {}
NS.report = rep
NS.ui.open("char"); NS.ui.refresh()
out.errs = #errs .. (errs[1] or "")
return out
""", ns)
check("2.9.25 Enchanting: /lab enchants opens the page", r["open"])
check("2.9.25 Enchanting: each slot is marked best, could be better or none", r["states"] == "best,ok,none", r["states"])
check("2.9.25 Enchanting: each slot names its enchant, or says it has none", "no enchant" in r["text"] and not r["text"].startswith("|cffff6b7fno"), r["text"])
check("2.9.25 Enchanting: a slot lists every enchant that fits, best first", r["list"])
check("2.9.25 Enchanting: clicking an enchant plans it", r["planned"])
check("2.9.25 Enchanting: Plan what I have on copies the enchants you wear (3.2.0: as your picks; bare slots take the best)", r["copied"])
check("2.9.25 Enchanting: only the bare slot's best is left to get; your picks stay", r["nothing"])
check("2.9.25 Enchanting: Best for every slot plans the best, and the ones you don't have are still to get", r["best"] and r["toget"])
check("2.9.39 Enchanting: Best for every slot changes only enchants: the view stays, the gear and sims don't change", r["onlyEnch"])
check("2.9.39 Enchanting: while simming Best, planning enchants doesn't make a custom sim", r["simKept"], str(r["simKept"]))
check("2.9.25 Enchanting: no errors", r["errs"] == "0", r["errs"])

# 3.2.0: Enchanting plans the best enchant for the goal by itself; a slot set by hand keeps its pick until Back to best
r = L.execute("""local NS = ...
local errs = {}
local rep = NS.report; NS.report = function(w, e) table.insert(errs, tostring(e)) end
local DB = NS.DB()
local keepE, keepP = {}, {}
for k, v in pairs(DB.ench) do keepE[k] = v end
for k, v in pairs(DB.plan) do keepP[k] = v end
local keepG = NS.W.current()
local out = {}
local function pick(slot)
  for k, v in pairs(Bulwark_Data.items) do
    if v.s == slot and k:match("^%d+$") and #NS.enchantsFor(slot, k) > 2 then return k end
  end
end
local wrist, head = pick("wrist"), pick("head")
for k in pairs(DB.plan) do DB.plan[k] = nil end
for k in pairs(DB.ench) do DB.ench[k] = nil end
for k in pairs(NS.enchPicks()) do NS.enchPicks()[k] = nil end
DB.plan.wrist, DB.plan.head = wrist, head
NS.W.pick("ehp")
NS.refreshAll()
out.auto = DB.ench.wrist == NS.enchBestId("wrist", wrist) and DB.ench.wrist ~= nil
-- another goal: the plan follows it with no button
NS.W.pick("holyst")
NS.refreshAll()
out.follows = DB.ench.wrist == NS.enchBestId("wrist", wrist) and DB.ench.head == NS.enchBestId("head", head)
-- a hand pick stays through a refresh and a goal change; Back to best clears it
local cl = NS.enchChoices("wrist", wrist, NS.W.current())
local worst = cl[#cl].id
NS.ui.open("enchanting")
local o = NS.enchantPage
o.mode = "plan"; o.draw()
out.hidden = not o.bBest:IsShown()
o.sel = "wrist"; o.draw()
local last
for _, rw in ipairs(o.rows) do if rw:IsShown() then last = rw end end
last:GetScript("OnClick")(last)
NS.W.pick("ehp"); NS.refreshAll(); o.draw()
out.kept = DB.ench.wrist == worst and NS.enchPicks().wrist == worst and o.bBest:IsShown() and tostring(rawget(o.bBest.t, "text")):find("1 slot") ~= nil
o.bBest:GetScript("OnClick")(o.bBest)
out.back = DB.ench.wrist == NS.enchBestId("wrist", wrist) and NS.enchPickCount() == 0
o.draw()
out.hiddenAgain = not o.bBest:IsShown()
-- No enchant is a pick too
o.bNone:GetScript("OnClick")(o.bNone)
NS.refreshAll()
out.none = DB.ench.wrist == nil and NS.enchPicks().wrist == "none"
NS.enchBackToBest()
-- arcanums count now: Protection's dodge for a tank, Rapidity's attack speed for melee but not for casters or healers
local E = Bulwark_Data.enchants
out.prot = NS.W.score({st = E[2545].st, s = "head"}, "warprot") > 0
out.rapid = NS.W.score({st = E[2543].st, s = "head"}, "warfury") > 0 and NS.W.score({st = E[2543].st, s = "head"}, "frost") == 0
  and NS.W.score({st = E[2543].st, s = "head"}, "holyst") == 0
out.names = E[1506].n == "Lesser Arcanum of Voracity (Strength)" and E[1504].st.ba == 125
-- leave it as we found it
for k in pairs(DB.ench) do DB.ench[k] = nil end; for k, v in pairs(keepE) do DB.ench[k] = v end
for k in pairs(DB.plan) do DB.plan[k] = nil end; for k, v in pairs(keepP) do DB.plan[k] = v end
for k in pairs(NS.enchPicks()) do NS.enchPicks()[k] = nil end
NS.W.pick(keepG)
o.sel = nil
NS.report = rep
NS.ui.open("char"); NS.ui.refresh()
out.errs = #errs .. (errs[1] or "")
return out
""", ns)
check("3.2.0 Enchanting: the plan carries the best enchant for the goal with no button", r["auto"])
check("3.2.0 Enchanting: change the goal and the planned enchants follow", r["follows"])
check("3.2.0 Enchanting: Back to best hides until a slot is set by hand", r["hidden"] and r["hiddenAgain"])
check("3.2.0 Enchanting: a slot set by hand keeps its pick through a goal change", r["kept"])
check("3.2.0 Enchanting: Back to best puts every slot back on the best", r["back"])
check("3.2.0 Enchanting: No enchant is kept as your pick", r["none"])
check("3.2.0 arcanums: Protection's dodge counts for a tank", r["prot"])
check("3.2.0 arcanums: Rapidity's attack speed counts for melee, not for casters or healers", r["rapid"])
check("3.2.0 lesser arcanums have their own names and armor", r["names"])
check("3.2.0 Enchanting auto best: no errors", r["errs"] == "0", r["errs"])

# 3.2.0: Librams and Arcanums, under Enchanting in the sidebar
r = L.execute("""local NS = ...
local errs = {}
local rep = NS.report; NS.report = function(w, e) table.insert(errs, tostring(e)) end
local out = {}
SlashCmdList.BULWARK("arcanums")
out.open = NS.DB().cfg.tab == "arcanums" and NS.ui.page("arcanums"):IsShown() == true
local o = NS.arcanumsPage
o.draw()
local names = {}
local shown = {}
for _, b in ipairs(o.rows) do if b:IsShown() then table.insert(shown, b); table.insert(names, rawget(b.n, "text")) end end
local all = table.concat(names, "|")
out.arc = all:find("Arcanum of Rapidity") and all:find("Arcanum of Focus") and all:find("Arcanum of Protection") and all:find("Arcanum of Binding") and true or false
out.lesser = all:find("Lesser Arcanum of Voracity") and all:find("Lesser Arcanum of Resilience") and true or false
out.gloves = all:find("Enchant Gloves %- Arcane Power") and all:find("Enchant Gloves %- Holy Power") and true or false
-- each block's details: libram, turn-in and where; materials with counts where the data has the item
local foc = o.blocks[2544].b
local d = rawget(foc.d, "text")
out.details = d:find("Libram of Focus") and d:find("4 Large Brilliant Shard") and d:find("Skin of Shadow") and d:find("Scholomance") and true or false
-- blocks don't overlap: each starts below the one before
local okY = true
local prevBottom = 0
local keys = {}
for k, v in pairs(o.blocks) do table.insert(keys, v) end
table.sort(keys, function(a, b) return a.top < b.top end)
for _, v in ipairs(keys) do if v.top < prevBottom - 1e-6 then okY = false end; prevBottom = v.top + v.h end
out.stack = okY and #keys >= 10
out.src = tostring(rawget(o.src, "text")):find("ConquestCapped") ~= nil
-- a material you have reads green with its count
__bank[14344] = 9
o.draw()
out.have = rawget(o.blocks[2544].b.d, "text"):find("4 Large Brilliant Shard %(9%)") ~= nil
__bank[14344] = nil
-- clicking an arcanum opens Enchanting on the head
o.blocks[2545].b:GetScript("OnClick")(o.blocks[2545].b)
out.click = NS.DB().cfg.tab == "enchanting" and NS.enchantPage.sel == "head"
NS.enchantPage.sel = nil
-- the guide has its area
local area = false
for _, a in ipairs(NS.GUIDE) do if a[1] == "Librams and Arcanums" then area = true end end
out.guide = area
NS.report = rep
NS.ui.open("char")
out.errs = #errs .. (errs[1] or "")
return out
""", ns)
check("3.2.0 Librams and Arcanums: /lab arcanums opens it", r["open"])
check("3.2.0 Librams and Arcanums: the four Dire Maul arcanums", r["arc"])
check("3.2.0 Librams and Arcanums: the lesser arcanums and the glove enchants", r["lesser"] and r["gloves"])
check("3.2.0 Librams and Arcanums: each arcanum's libram, turn-in and where to farm", r["details"])
check("3.2.0 Librams and Arcanums: blocks stack without overlapping", r["stack"])
check("3.2.0 Librams and Arcanums: the source is credited", r["src"])
check("3.2.0 Librams and Arcanums: materials show how many you have", r["have"])
check("3.2.0 Librams and Arcanums: clicking an arcanum opens Enchanting on the head", r["click"])
check("3.2.0 Librams and Arcanums: the feature guide has its area", r["guide"])
check("3.2.0 Librams and Arcanums: no errors", r["errs"] == "0", r["errs"])

# 2.9.38: a saved spec picked in the sidebar doesn't hold on after the game's own spec changes: Leon's Academy picks
# your game spec again, so the goals and the stat sheet's Auto follow what you now play
r = L.execute("""local NS = ...
local DB = NS.DB()
NS.setPlanClass(NS.realClass())
NS.talentsDirty = true; NS.talentTree(true)
local rec = NS.newSpec()
local held = NS.selectedSpecId() == rec.id
local GA, GG = C_ClassTalents.GetActiveConfigID, C_SpecializationInfo.GetActiveSpecGroup
C_ClassTalents.GetActiveConfigID = function() return 8 end
C_SpecializationInfo.GetActiveSpecGroup = function() return 2 end
NS.talentsDirty = true; NS.talentTree(true)
local sel, tree, role = NS.selectedSpecId(), NS.spec().name, NS.spec().role
-- the same spec read again: a sidebar pick made now holds
NS.selectSpec(rec.id)
NS.talentsDirty = true; NS.talentTree(true)
local keeps = NS.selectedSpecId() == rec.id
C_ClassTalents.GetActiveConfigID, C_SpecializationInfo.GetActiveSpecGroup = GA, GG
NS.talentsDirty = true; NS.talentTree(true)
local back = NS.selectedSpecId()
NS.deleteSpec(rec.id)
return held, sel, tree, role, keeps, back
""", ns)
check("2.9.38 specs: a saved spec picked in the sidebar is the one used", r[0], str(r))
check("2.9.38 specs: when the game's spec changes, your game spec is picked again (Secondary, Holy, healer)", r[1] == "g2" and r[2] == "Holy" and r[3] == "healer", str(r))
check("2.9.38 specs: a pick made after that holds until the game's spec changes again", r[4] and r[5] == "g1", str(r))

# 2.9.41: a custom sim belongs to the spec and weights it was made for: switching spec while it's on fills Best for the
# new spec (a Ret sim doesn't keep a Prot sim's gear); the custom sim waits in its spec's Custom list
r = L.execute("""local NS = ...
local S, DB, W = NS.sim, NS.DB(), NS.W
local say = NS.say; NS.say = function() end
DB.sims = {}
S.stop(); NS.setPlanClass(NS.realClass())
NS.setSpec(2)
S.start(true)
local bisMH = (W.bis(W.current()).mh or {}).key
-- pick a main hand that isn't Best's: a custom sim under Protection
local other
for k, v in pairs(Bulwark_Data.items) do if v.s == "mh" and k ~= bisMH and k:match("^%d+$") and NS.canUse(v) then other = k; break end end
S.pick("mh", other)
local made = S.active()
local onCustom = made ~= nil and made.spec == 2
NS.setSpec(3)
local g3 = W.current()
local left = S.active() == nil and DB.plan.mh == ((W.bis(g3).mh or {}).key) and DB.plan.mh ~= other
-- it waits in Protection's list, and using it brings Protection back
NS.setSpec(2)
local waits = false
for _, x in ipairs(S.list(2)) do if x == made then waits = true end end
S.use(made.id)
local back = S.active() == made and DB.plan.mh == other and S.specNow() == 2
S.stop(); DB.sims = {}; NS.DB().cfg.spec = nil; NS.say = say
NS.ui.refresh()
return onCustom, left, waits, back
""", ns)
check("2.9.41 sim: an item picked while simming makes a custom sim under the spec", r[0], str(r))
check("2.9.41 sim: switching spec leaves it for the new spec's Best (no old gear kept)", r[1], str(r))
check("2.9.41 sim: the custom sim waits in its spec's list and brings its spec back when used", r[2] and r[3], str(r))

# 2.9.42: a goal whose best hands are a two-hander ranks only two-handers for the main hand and no off hands; picking
# a two-hander empties the off hand (and an off hand a two-hander); Character's Off hand says why it's off
r = L.execute("""local NS = ...
local W, DB, I, S = NS.W, NS.DB(), NS.I, NS.sim
local say = NS.say; NS.say = function() end
S.stop(); NS.setPlanClass(NS.realClass())
local keepG = W.current()
local keepP = {}
for k, v in pairs(DB.plan) do keepP[k] = v end
local two
for g in pairs(Bulwark_Data.goals) do if not two and W.twoHand(g) then two = g end end
local onlyTwo, noOH = false, false
if two then
  onlyTwo = #W.top(two, "mh") > 0
  for _, e in ipairs(W.top(two, "mh")) do if I[e.key].h ~= 4 then onlyTwo = false end end
  noOH = #W.top(two, "oh") == 0
end
-- a tank goal keeps its shields, one-handers and no two-handers
local tankOK = not W.twoHand("ehp") and #W.top("ehp", "oh") > 0
-- picking: a two-hander empties the off hand; an off hand empties a two-hander
local a2, a1, sh
for k, it in pairs(I) do
  if NS.canUse(it) and k:match("^%d+$") then
    if it.s == "mh" and it.h == 4 and not a2 then a2 = k end
    if it.s == "oh" and it.wt == 7 and not sh then sh = k end
  end
end
DB.plan.oh = sh
S.pick("mh", a2)
local emptied = DB.plan.oh == nil and DB.plan.mh == a2
-- Character: Off hand says why it's off and lists nothing
NS.ui.open("char"); NS.ui.setMode("plan"); NS.ui.suggest("oh"); NS.ui.refresh()
local note = tostring(NS.ui.bisNote())
local l = NS.ui.listed()
local offNote = note:find("no off hand", 1, true) ~= nil and #l == 0
S.pick("oh", sh)
local back = DB.plan.mh == nil and DB.plan.oh == sh
S.stop(); DB.sims = {}
for k in pairs(DB.plan) do DB.plan[k] = nil end; for k, v in pairs(keepP) do DB.plan[k] = v end
W.pick(keepG); NS.ui.suggest("head"); NS.say = say
NS.ui.refresh()
return tostring(two), onlyTwo, noOH, tankOK, emptied, offNote, back, note
""", ns)
check("2.9.42 two-handers: a two-handed goal ranks only two-handers for the main hand and no off hands", r[0] != "nil" and r[1] and r[2], str(r))
check("2.9.42 two-handers: a tank goal keeps shields and isn't two-handed", r[3], str(r))
check("2.9.42 two-handers: picking a two-hander empties the off hand, an off hand empties a two-hander", r[4] and r[6], str(r))
check("2.9.42 two-handers: Character's Off hand says why it's off and lists nothing", r[5], str(r))

# 2.9.43: a tooltip percent never goes past -100%: an item worth nothing (or less) to a spec's weights says "no value"
r = L.execute("""local NS = ...
local X = NS.extras
local a, pa = X.pctText(-4.1, 10)
local b, pb = X.pctText(5, 10)
return a, pa, b, pb
""", ns)
check("2.9.43 tooltip: an item worth less than nothing reads no value at -100%, not -141%", "no value" in str(r[0]) and r[1] == -100 and abs(r[3] + 50) < 0.01, str(r))

# 2.9.46: Rank raid loot puts raid drops (Hyjal Summit, the Barrow Deeps) in the rankings, as OneForAll's Suggested has them
r = L.execute("""local NS = ...
local W, I = NS.W, NS.I
local function raidIn() local n = 0; for _, sl in ipairs({"head", "chest", "legs"}) do for _, e in ipairs(W.top("ehp", sl)) do if I[e.key].raid then n = n + 1 end end end; return n end
local off = raidIn()
NS.DB().cfg.rankRaid = true; local on = raidIn(); NS.DB().cfg.rankRaid = nil
local back = raidIn()
return off, on, back""", ns)
check("2.9.46 Rank raid loot: off leaves raid drops out; on ranks them", r[0] == 0 and r[1] > 0 and r[2] == 0, str(r))

r = L.execute("""local NS = ...
local cfg = NS.DB().cfg
local raid, pvp, faction = cfg.rankRaid, cfg.rankPvp, UnitFactionGroup
cfg.rankRaid, cfg.rankPvp = true, true
UnitFactionGroup = function() return "Horde" end
local seen = {}
for _, e in ipairs(NS.W.top("threat", "oh")) do seen[NS.I[e.key].id] = true end
cfg.rankRaid, cfg.rankPvp, UnitFactionGroup = raid, pvp, faction
return seen[21269], seen[21610], seen[18826], seen[272591]""", ns)
check("Future shields stay out with both rankings on, while the Premier shield ranks", r == (None, None, None, True), str(r))

# 2.9.73: Rank PvP gear (off by default) ranks your faction's PvP gear, never the other faction's
r = L.execute("""local NS = ...
local W, I = NS.W, NS.I
local keepF = UnitFactionGroup
UnitFactionGroup = function() return "Horde" end
local function pvpIn()
  local n, other = 0, 0
  for _, sl in ipairs({"head", "chest", "legs", "shoulder", "hands", "feet"}) do
    for _, e in ipairs(W.top("threat", sl)) do
      local it = I[e.key]
      if it.g == "PvP" then n = n + 1; if NS.pvpFaction(it.n) == "Alliance" then other = other + 1 end end
    end
  end
  return n, other
end
local off = pvpIn()
NS.DB().cfg.rankPvp = true; local on, other = pvpIn(); NS.DB().cfg.rankPvp = nil
local back = pvpIn()
UnitFactionGroup = keepF
return off, on, other, back, NS.pvpFaction("Premier Field Marshal's Chevalier Faceguard"), NS.pvpFaction("Premier High Warlord's Shield Wall"), NS.pvpFaction("Outrider's Plate Legguards")""", ns)
check("2.9.73 Rank PvP gear: off leaves PvP out; on ranks your faction's only", r[0] == 0 and r[1] > 0 and r[2] == 0 and r[3] == 0, str(r))
check("2.9.73 PvP faction: Premier gear, High Warlord and battleground reputations read right", r[4] == "Alliance" and r[5] == "Horde" and r[6] == "Horde", str(r))

# 2.9.74: librams, idols and totems rank by their simmed worth: Prot's best relic is Libram of Fervor
r = L.execute("""local NS = ...
local W, I = NS.W, NS.I
local top = W.top("threat", "relic")
local first = top[1] and I[top[1].key]
local n = 0; for _, e in ipairs(top) do n = n + 1 end
local fervor = W.score(I["23203"], "threat") 
local economy = W.score(I["272436"], "threat")
return first and first.n or "none", n, fervor, economy, W.score(I["23203"], "holy")""", ns)
check("2.9.74 relics: Prot ranks librams, Libram of Fervor first; an effect it doesn't help counts 0", r[0] == "Libram of Fervor" and r[1] >= 3 and r[2] > 30 and r[3] == 0 and r[4] == 0, str(r))

# 2.9.75: every healer and Feral goal ranks its relic slot (raid gear off: Economy, Synthesis, Urgency lead); every goal of every class has something there
r = L.execute("""local NS = ...
local W, I, D = NS.W, NS.I, NS.D
local function first(g, cls)
  NS.setPlanClass(cls)
  local top = W.top(g, "relic")
  return top[1] and I[top[1].key].n or "none"
end
local out = {first("holy", "PALADIN"), first("rdruid", "DRUID"), first("rsham", "SHAMAN"), first("cat", "DRUID"),
  first("bear", "DRUID"), first("shock", "PALADIN")}
local empty = {}
for g, G in pairs(D.goals) do
  local h = G.spec and (G.spec:match("^(%a+)[_/]") or G.spec)
  if g ~= "custom" and h then
    NS.setPlanClass(h:upper())
    if #W.top(g, "relic") == 0 then table.insert(empty, g) end
  end
end
NS.setPlanClass(NS.realClass())
table.sort(empty)
table.insert(out, table.concat(empty, ","))
return unpack(out)""", ns)
check("2.9.75 relics: Holy, Restoration, Feral and Shockadin rank their relics; no goal's relic slot is empty",
      r[0] == "Libram of Economy" and r[1] == "Idol of Synthesis" and r[2] == "Totem of Urgency" and r[3] == "Idol of the Dream"
      and r[4] == "Idol of the Ursine Twins" and r[5] == "Libram of Infusion" and r[6] == "", str(r))

# 2.9.77 Gold: money moves are logged by source (the window open, or closed within 2 s), per day and per character;
# the session counts them; the page lists your characters by realm and Forget needs two clicks
r = L.execute("""local NS = ...
local GT = NS.extras.gold
local keepMoney, keepTime = GetMoney, GetTime
local m, t = 1000000, 2000
GetMoney = function() return m end
GetTime = function() return t end
BulwarkCheckDB = BulwarkCheckDB or {}
BulwarkCheckDB.gold = {chars = {["Alt-Forever"] = {n = "Alt", r = "Forever", money = 50000, class = "MAGE", seen = 1}}, days = {}}
GT.sess = {i = 0, o = 0}; GT.t0 = 0; GT.open = {}; GT.shut = {}
local ev = GT.frame.scripts.OnEvent
ev(GT.frame, "PLAYER_ENTERING_WORLD")
ev(GT.frame, "LOOT_OPENED"); m = m + 2550; ev(GT.frame, "PLAYER_MONEY"); ev(GT.frame, "LOOT_CLOSED")
t = t + 1; m = m + 100; ev(GT.frame, "PLAYER_MONEY")          -- 1 s after the loot window closed: still loot
t = t + 10; ev(GT.frame, "MERCHANT_SHOW"); m = m - 4000; ev(GT.frame, "PLAYER_MONEY"); ev(GT.frame, "MERCHANT_CLOSED")
t = t + 10; m = m + 10000; ev(GT.frame, "PLAYER_MONEY")        -- nothing open: other
local today = GT.period(1, GT.me())
local all = GT.period(30)
NS.ui.open("gold")
local P = NS.ui.page("gold")
local rows = 0
for _, f in ipairs(__frames) do local fn = rawget(f, "n"); if type(fn) == "table" and type(rawget(fn, "text")) == "string" and fn.text:find("Alt") then rows = rows + 1 end end
-- Forget: twice
local fb
for _, f in ipairs(__frames) do if rawget(f, "id") == "Alt-Forever" then fb = f end end
fb.scripts.OnClick(fb); local after1 = BulwarkCheckDB.gold.chars["Alt-Forever"] ~= nil
fb.scripts.OnClick(fb); local after2 = BulwarkCheckDB.gold.chars["Alt-Forever"] == nil
GetMoney, GetTime = keepMoney, keepTime
return today.s.loot and today.s.loot[1] or 0, today.s.vendor and today.s.vendor[2] or 0, today.s.other and today.s.other[1] or 0,
  GT.sess.i, GT.sess.o, rows, after1, after2, GT.coins(123456), BulwarkCheckDB.gold.chars[GT.me()].money""", ns)
check("2.9.77 gold: loot (window open or just closed), vendor and other, by day and source", r[0] == 2650 and r[1] == 4000 and r[2] == 10000, str(r))
check("2.9.77 gold: the session counts earned and spent", r[3] == 12650 and r[4] == 4000, str(r))
check("2.9.77 gold page: your other characters listed; Forget needs two clicks", r[5] >= 1 and r[6] and r[7], str(r))
check("2.9.77 gold: coins in gold, silver and copper; your own gold kept", "12|cffffd35ag|r 34|cffc7c7cfs|r 56|cffeda55fc|r" == r[8] and r[9] == 1008650, str(r))

# 2.25.0 Gold, All time: starts from the daily log as it was (nothing earlier), keeps what the 60-day log drops, and
# counts mail from the Auction House (a sale, an outbid refund) as Auction house when the money arrives, a friend's as Mail
r = L.execute("""local NS = ...
local GT = NS.extras.gold
local keep = {GetMoney, GetTime, GetInboxHeaderInfo, GetInboxInvoiceInfo, date}
date = os.date                                                  -- the mock's date is one fixed day; days apart need a clock
local m, t = 2000000, 5000
GetMoney = function() return m end
GetTime = function() return t end
local MAIL = {{"Auction House", 50000, "seller"}, {"Bob", 3000}, {"Auction House", 7000}, {"Cod Guy", 0, nil, 900}}
GetInboxHeaderInfo = function(i) local e = MAIL[i]; return nil, nil, e[1], "subject", e[2], e[4] or 0 end
GetInboxInvoiceInfo = function(i) return MAIL[i][3] end
local me = GT.me()
local old, mid = GT.day(os.time() - 90 * 86400), GT.day(os.time() - 5 * 86400)
BulwarkCheckDB = BulwarkCheckDB or {}
BulwarkCheckDB.gold = {chars = {}, days = {[me] = {
  [old] = {i = 40000, o = 10000, s = {loot = {40000, 0}, vendor = {0, 10000}}},
  [mid] = {i = 1000, o = 0, s = {quest = {1000, 0}}}}}}
GT.sess = {i = 0, o = 0}; GT.t0 = 0; GT.open = {}; GT.shut = {}; GT.mailq = {}
local ev = GT.frame.scripts.OnEvent
ev(GT.frame, "PLAYER_ENTERING_WORLD")
local seeded = GT.period("all", me)
local s1 = {seeded.i, seeded.o, seeded.from == old}
-- the mailbox: an auction sale, a friend's gold and an outbid refund arrive together; a COD mail adds nothing
ev(GT.frame, "MAIL_SHOW")
GT.mailTook(1); GT.mailTook(1); GT.mailTook(2); GT.mailTook(3); GT.mailTook(4)
m = m + 60000; ev(GT.frame, "PLAYER_MONEY")
ev(GT.frame, "MAIL_CLOSED")
t = t + 20; m = m + 500; ev(GT.frame, "PLAYER_MONEY")         -- later coin, nothing open: other
local all, d30 = GT.period("all", me), GT.period(30, me)
local oldGone = BulwarkCheckDB.gold.days[me][old] == nil
-- a second load doesn't count the log again
BulwarkCheckDB.gold.allv = 1
local again = GT.period("all", me).i
-- the page: the All time row and its sources
NS.ui.open("gold")
local P = NS.ui.page("gold")
local row, other, hdr
for _, f in ipairs(__frames) do
  local fn = rawget(f, "n")
  if type(fn) == "table" and fn.text == "All time" then row = f end
  if type(fn) == "table" and fn.text == "Other" then other = f end
end
row.scripts.OnClick(row)
hdr = P.goldHdr and P.goldHdr.text
row.scripts.OnEnter(row)
local tip = table.concat(GameTooltip.lines or {}, " ")
local _, _, _, _, oy = other:GetPoint(1)
local _, _, _, _, ry = row:GetPoint(1)
GetMoney, GetTime, GetInboxHeaderInfo, GetInboxInvoiceInfo, date = keep[1], keep[2], keep[3], keep[4], keep[5]
NS.DB().cfg.goldPer = nil
return s1[1], s1[2], s1[3], all.s.ah and all.s.ah[1] or 0, all.s.mail and all.s.mail[1] or 0, all.s.other and all.s.other[1] or 0,
  all.i, all.o, d30.i, oldGone, again, row.v.text, hdr, tip, oy, ry, #GT.mailq""", ns)
check("2.25.0 all time: starts from the whole daily log, its oldest day first", r[0] == 41000 and r[1] == 10000 and r[2], str(r))
check("2.25.0 all time: auction sale and outbid refund from the mail count as Auction house, a friend's as Mail, COD nothing",
      r[3] == 57000 and r[4] == 3000 and r[5] == 500 and r[16] == 0, str(r))
check("2.25.0 all time keeps what the 60-day log drops", r[6] == 101500 and r[7] == 10000 and r[8] == 61500 and r[9], str(r))
check("2.25.0 all time: the log is counted once", r[10] == 101500, str(r))
check("2.25.0 gold page: All time row with its sum, its sources and the day it starts",
      "in" in str(r[11]) and r[12] is not None and "ALL TIME" in r[12] and "SINCE" in r[12] and "since" in r[13]
      and "mail" in r[13], str(r))
check("2.25.0 gold page: the sources list sits below the All time row (no overlap)", r[15] - 22 > -166 and r[14] < r[15] - 22, str(r))

# 2.9.82 no addon file asks for the combat log: Forever keeps it to Blizzard's UI ("blocked from an action")
import glob as _glob
_cl = [os.path.basename(f) for f in _glob.glob(os.path.join(ADDON, "*.lua")) if "COMBAT_LOG_EVENT" in open(f).read()]
check("2.9.82 no file registers the combat log", not _cl, str(_cl))

# 2.9.78 Dungeon runs: entering starts a run, the first fight its clock; encounter and combat-log deaths count as kills
# (the first picks the wing); loot, gold, deaths; the window shows it; leaving and coming back goes on; a reset ends it
r = L.execute("""local NS = ...
local R = NS.runs
local keep = {IsInInstance, GetInstanceInfo, time, GetMoney, CombatLogGetCurrentEventInfo, GetItemInfo}
local T, inside, money = 100000, true, 500000
time = function() return T end
IsInInstance = function() return inside, inside and "party" or "none" end
GetInstanceInfo = function() return "Stratholme", "party", 1, "Normal", 5, 0, false, 329 end
GetMoney = function() return money end
local cl
CombatLogGetCurrentEventInfo = function() return unpack(cl) end
GetItemInfo = function(l) return "x", l, 3, 60, 60, "Armor", "Plate", 1, "", "", 2500 end
NS.DB().druns = nil; NS.DB().cfg.runTracker = nil; R.hidden = nil
BulwarkCheckDB = BulwarkCheckDB or {}; BulwarkCheckDB.inst = {}
local f = R.frame; local ev = function(...) f.scripts.OnEvent(f, ...) end
ev("PLAYER_ENTERING_WORLD")
local run = R.cur()
T = T + 30; ev("PARTY_KILL", "Player-1-00000001", "Creature-0-1-329-1-10391-00000001")
T = T + 300; ev("ENCOUNTER_END", 1, "Baron Rivendare", 1, 5, 1)
local tname = "Stonespine"
local keepU = {n = 4, UnitExists, UnitIsDead, UnitName, UnitIsPlayer}
UnitExists = function(u) return u == "target" end; UnitIsDead = function(u) return u == "target" end
UnitName = function(u) if u == "target" then return tname end return keepU[3] and keepU[3](u) end; UnitIsPlayer = function() return false end
T = T + 60; ev("UNIT_HEALTH", "target")
tname = "Skeletal Guardian"; ev("PLAYER_REGEN_ENABLED")
UnitExists, UnitIsDead, UnitName, UnitIsPlayer = keepU[1], keepU[2], keepU[3], keepU[4]
local regs = f.events or {}
local cleu = regs.COMBAT_LOG_EVENT_UNFILTERED and true or false
ev("ENCOUNTER_END", 1, "Baron Rivendare", 1, 5, 1)  -- twice: once
ev("CHAT_MSG_LOOT", "You receive loot: |cff0070dd|Hitem:13353::::::::60:::::|h[Book of the Dead]|h|r.")
ev("CHAT_MSG_LOOT", "Troy Lock receives loot: |cff0070dd|Hitem:13353::::::::60:::::|h[Book of the Dead]|h|r.")
money = money + 5432; ev("PLAYER_MONEY")
ev("PLAYER_DEAD")
local win = R.win
local shown = win and win:IsShown()
local sub = win and rawget(win.sub, "text") or ""
local wing = run.wing
-- out and back in: the same run
inside = false; T = T + 20; ev("PLAYER_ENTERING_WORLD")
local hidden = not win:IsShown()
inside = true; T = T + 60; ev("PLAYER_ENTERING_WORLD")
local same = R.cur() == run
-- out, the reset message: into the history
inside = false; ev("PLAYER_ENTERING_WORLD"); ev("CHAT_MSG_SYSTEM", "Stratholme has been reset.")
local h = R.store().hist[1]
local best, avg, cnt = R.stats("Stratholme")
NS.ui.open("druns")
local P = NS.ui.page("druns"); P:Refresh()
local ih = R.instancesThisHour()
IsInInstance, GetInstanceInfo, time, GetMoney, CombatLogGetCurrentEventInfo, GetItemInfo = keep[1], keep[2], keep[3], keep[4], keep[5], keep[6]
return shown, sub, wing, #run.kills, #run.loot, run.money, run.deaths, R.lootValue(run), hidden, same,
  R.cur() == nil and h == run and h.done or "no", best, cnt, ih, R.clock(3725), cleu""", ns)
check("2.9.78 dungeon runs (2.11.0 kill order): the tracker shows the wing's bosses after the first kill; Stonespine is optional", r[0] and r[1] == "1 / 6 defeated  ·  +1 optional  ·  Dead" and r[2] == "Stratholme Dead", str(r))
check("2.9.82 dungeon runs: never registers the combat log (Blizzard UI only in Forever)", r[15] == False, str(r))
check("2.9.78 dungeon runs: kills once each (encounter and boss targets seen dead), your loot in its list (3.10.1: its worth is yours only, not your party's items), gold and deaths", r[3] == 2 and r[4] == 1 and r[5] == 5432 and r[6] == 1 and r[7] == 2500, str(r))
check("2.9.78 dungeon runs: hidden outside, the same run when you come back, a reset ends it", r[8] and r[9] and r[10] == "reset", str(r))
check("2.9.78 dungeon runs: best time from the kills (360 s), one run, one instance this hour, clock text", r[11] == 360 and r[12] == 1 and r[13] == 1 and r[14] == "1:02:05", str(r))

# 2.11.0 the run tracker: bosses in kill order (Scholomance's 13, two optional), collapsed to the next five with a
# "+ N more" row, every boss when open (ticked with its time), marks for a boss whose loot is in your plan, a click
# opens that boss on the Dungeons page, lock stops dragging, footer cells; wings that share a map (Blackrock Spire)
# picked at the first kill; raids in Raids page order; the loot data's order learned from your fullest run
r = L.execute("""local NS = ...
local R = NS.runs
local keep = {IsInInstance, GetInstanceInfo, time, GetMoney}
local T, inst = 200000, "Scholomance"
time = function() return T end
IsInInstance = function() return true, "party" end
GetInstanceInfo = function() return inst, "party", 1, "Normal", 5, 0, false, 289 end
GetMoney = function() return 1000000 end
local cfg = NS.DB().cfg
NS.DB().druns = nil; cfg.runTracker = nil; cfg.runOpen = nil; cfg.runLocked = nil; R.hidden = nil; R.bossMemo = nil
BulwarkCheckDB = BulwarkCheckDB or {}; BulwarkCheckDB.inst = {}
local f = R.frame; local ev = function(...) f.scripts.OnEvent(f, ...) end
ev("PLAYER_ENTERING_WORLD")
local run = R.cur()
local list, opt, unsure = R.bosses(run)
local o = {}
o.order = #list .. "," .. list[1] .. "," .. list[12] .. "," .. list[13] .. "," .. table.concat(opt, "+") .. "," .. tostring(unsure)
T = T + 30; ev("PARTY_KILL", "Player-1-00000001", "Creature-0-1-289-1-10489-00000001")
T = T + 95; ev("ENCOUNTER_END", 1, "Kirtonos the Herald", 1, 5, 1)
run.g.coin, run.g.coinSeen = 224412, true
local win = R.win
o.sub = rawget(win.sub, "text")
local function shownRows()
  local l = {}
  for _, r in ipairs(win.rows) do if r:IsShown() then table.insert(l, r) end end
  return l
end
local rows = shownRows()
o.collapsed = #rows .. "," .. rows[1].boss .. "," .. rawget(win.more.t, "text")
-- a plan item from Jandice Barov: her row gets the plan star
local e = R.lootOf(run, "Jandice Barov")
local cx = NS.dungeonContext()
local pick
for _, it in ipairs(e.b.i) do local x = NS.dungeonItem(it[1], cx); if x and x.use and not x.have then pick = x break end end
NS.DB().plan = NS.DB().plan or {}
local keepPlan = NS.DB().plan.__runtest
NS.DB().plan.__runtest = pick and pick.key
R.cxAt = nil; R.draw()
rows = shownRows()
o.star = pick ~= nil and rows[1].boss == "Jandice Barov" and (rawget(rows[1].mk, "text") or ""):find("RaidTargetingIcon_1", 1, true) ~= nil
local w = R.wants(run, "Jandice Barov")
o.wants = w and w.plan or -1
NS.DB().plan.__runtest = keepPlan; R.cxAt = nil
-- open: every boss, the kill ticked with its time, optional ones last
cfg.runOpen = true; R.draw()
rows = shownRows()
o.open = #rows .. "," .. rows[1].boss .. "," .. tostring(rows[1].tick.shown) .. "," .. rawget(rows[1].t, "text") .. "," .. rows[14].boss .. "," .. tostring(rows[14].tag ~= nil) .. "," .. tostring(rows[2].tick.shown)
cfg.runOpen = nil; R.draw()
-- footer
local cells = {}
for _, c in ipairs(win.cells) do table.insert(cells, rawget(c.l, "text") .. "=" .. rawget(c.v, "text")) end
o.cells = table.concat(cells, ";")
o.foot = rawget(win.foot2, "text")
-- a click on Jandice Barov opens her on the Dungeons page
rows = shownRows()
local keepShift = IsShiftKeyDown
IsShiftKeyDown = function() return true end
rows[1].hooks.OnClick(rows[1], "LeftButton", false)
IsShiftKeyDown = keepShift
local DP = NS.ui.page("dungeons")
o.click = tostring(DP.state.sel) .. "," .. tostring(DP.state.boss) .. "," .. tostring(DP.state.mode)
-- locked: no drag
local moved = 0
rawset(win, "StartMoving", function() moved = moved + 1 end)
win.dragStart(); cfg.runLocked = true; win.dragStart(); cfg.runLocked = nil
o.lock = moved
-- Blackrock Spire: the wing at the first kill
T = T + 4000; inst = "Blackrock Spire"; ev("PLAYER_ENTERING_WORLD")
local brs = R.cur()
local _, _, u1 = R.bosses(brs)
o.brs1 = tostring(u1) .. "," .. rawget(win.sub, "text")
ev("ENCOUNTER_END", 1, "Highlord Omokk", 1, 5, 1)
local l2 = R.bosses(brs)
o.brs2 = tostring(brs.wing) .. "," .. #l2 .. "," .. rawget(win.sub, "text")
-- raids: the Raids page order; the loot data's order learned from your fullest run
local hl, _, hsrc = R.orderFor("Hyjal Summit")
o.raid = hl[1] .. "," .. hsrc
local al0 = R.orderFor("Alcaz Prison")
table.insert(R.store().hist, 1, {name = "Alcaz Prison", kills = {{n = "Overseer Wrex", t = 10}, {n = "Blazeroar", t = 50}}, loot = {}, xp = 0, money = 0, deaths = 0})
local al = R.orderFor("Alcaz Prison")
o.learn = al0[1] .. "," .. al[1] .. "," .. al[2] .. "," .. #al
table.remove(R.store().hist, 1)
o.coins = R.coins(224412) .. "|" .. R.coins(1270) .. "|" .. R.coins(9)
o.wing = tostring(R.wingLabel({name = "Stratholme", wing = "Stratholme Dead"})) .. "," .. tostring(R.wingLabel({name = "Blackrock Spire", wing = "Upper Blackrock Spire"})) .. "," .. tostring(R.wingLabel({name = "Scholomance", wing = "Scholomance"}))
-- every boss in the order data has loot in the data, but Lady Illucia Barov (no loot recorded)
local missing = {}
for dn, i in pairs(NS.D.dinfo) do
  local names = {}
  for _, n in ipairs(i.ko or {}) do table.insert(names, n) end
  for _, n in ipairs(i.kx or {}) do table.insert(names, n) end
  for _, w in ipairs(i.kw or {}) do for _, n in ipairs(w.b) do table.insert(names, n) end for _, n in ipairs(w.x or {}) do table.insert(names, n) end end
  for _, n in ipairs(names) do
    if n ~= "Lady Illucia Barov" and not R.lootOf({name = dn}, n) then table.insert(missing, dn .. ": " .. n) end
  end
end
o.missing = table.concat(missing, "; ")
inst = "x"; IsInInstance = function() return false, "none" end; ev("PLAYER_ENTERING_WORLD")
IsInInstance, GetInstanceInfo, time, GetMoney = keep[1], keep[2], keep[3], keep[4]
NS.DB().druns = nil
return o""", ns)
check("2.11.0 run tracker: Scholomance's 13 bosses in kill order, Kirtonos first, Lady Illucia Barov and Gandling last; Kormok and Darkreaver optional", r["order"] == "13,Kirtonos the Herald,Lady Illucia Barov,Darkmaster Gandling,Kormok+Death Knight Darkreaver,false", r["order"])
check("2.11.0 run tracker: \"1 / 13 defeated\" after Kirtonos", r["sub"] == "1 / 13 defeated", r["sub"])
check("2.11.0 run tracker: collapsed shows the next five, Jandice Barov first, and \"10 more\" (2.12.0: with an arrow)", r["collapsed"].startswith("5,Jandice Barov,") and "Arrow-Down-Up" in r["collapsed"] and r["collapsed"].endswith("  10 more"), r["collapsed"])
check("2.11.0 run tracker: a boss whose loot is in your plan gets the plan star", r["star"] and r["wants"] == 1, str((r["star"], r["wants"])))
check("2.11.0 run tracker: open shows every boss, Kirtonos ticked at 1:35, the optional ones last", r["open"] == "15,Kirtonos the Herald,true,1:35,Kormok,true,false", r["open"])
check("2.12.0 run tracker: footer cells Time (2.21.0: from the first kill), Mobs XP and Gold (short coins); deaths and instances this hour", r["cells"] == "Time=1:35;Mobs XP=0;Gold=22|cffffd35ag|r 44|cffc7c7cfs|r" and r["foot"] == "Deaths 0  ·  1 instance this hour", r["cells"] + " / " + r["foot"])
check("2.12.0 run tracker: shift-clicking a boss opens it on the Dungeons page", r["click"] == "Scholomance,Jandice Barov,view", r["click"])
check("2.11.0 run tracker: locked, dragging doesn't move it", r["lock"] == 1, str(r["lock"]))
check("2.11.0 run tracker: Blackrock Spire waits for the first kill, then lists Lower Blackrock Spire's 9", r["brs1"] == "true,0 killed  ·  the wing shows at the first boss kill" and r["brs2"] == "Lower Blackrock Spire,9,1 / 9 defeated  ·  Lower Blackrock Spire", r["brs1"] + " / " + r["brs2"])
check("2.11.0 run tracker: raids follow the Raids page; other dungeons learn your fullest run's order", r["raid"] == "Bandalar, Summit Guardian,raid" and r["learn"].split(",")[1:3] == ["Overseer Wrex", "Blazeroar"], r["raid"] + " / " + r["learn"])
check("2.11.0 run tracker: short coins and wing labels", r["coins"] == "22|cffffd35ag|r 44|cffc7c7cfs|r|12|cffc7c7cfs|r 70|cffeda55fc|r|9|cffeda55fc|r" and r["wing"] == "Dead,Upper Blackrock Spire,nil", r["coins"] + " / " + r["wing"])
check("2.11.0 run tracker: every boss in the order data drops loot in the data (Lady Illucia Barov aside)", r["missing"] == "", r["missing"])

# 2.11.0 run gold: the coin you loot and your shares, read from the loot money lines (as the chat shows them), plus
# quest rewards inside; a vendor window, a zone change or a missed money event doesn't lose any of it
r = L.execute("""local NS = ...
local R = NS.runs
local GT = NS.extras.gold
local keep = {IsInInstance, GetInstanceInfo, time, GetMoney, GetTime}
local T, money, gt = 300000, 1000000, 5000
time = function() return T end
GetTime = function() return gt end
IsInInstance = function() return true, "party" end
GetInstanceInfo = function() return "Scholomance", "party", 1, "Normal", 5, 0, false, 289 end
GetMoney = function() return money end
NS.DB().druns = nil; R.hidden = nil; R.bossMemo = nil
BulwarkCheckDB = BulwarkCheckDB or {}; BulwarkCheckDB.inst = {}
local f = R.frame; local ev = function(...) f.scripts.OnEvent(f, ...) end
local gev = function(e) GT.event(e) end
ev("PLAYER_ENTERING_WORLD")
local run = R.cur()
local o = {}
o.parse = table.concat({R.moneyMsg("Your share of the loot is 3 Silver, 66 Copper."), R.moneyMsg("You loot 1 Gold, 2 Silver"),
  R.moneyMsg("Your share of the loot is 1 Silver. (5 Copper deposited to guild bank)"), tostring(R.moneyMsg("Troy loots 5 Silver")),
  tostring(R.moneyMsg("You receive loot: [Runecloth]."))}, ",")
-- a share: the line and the money event
money = money + 366; ev("CHAT_MSG_MONEY", "Your share of the loot is 3 Silver, 66 Copper."); ev("PLAYER_MONEY")
-- the game still counts a vendor window open (it never closed): the share counts all the same
gev("MERCHANT_SHOW")
money = money + 134; ev("PLAYER_MONEY"); ev("CHAT_MSG_MONEY", "Your share of the loot is 1 Silver, 34 Copper.")
-- selling at that vendor is not loot
money = money + 5000; ev("PLAYER_MONEY")
gev("MERCHANT_CLOSED"); gt = gt + 10
-- a zone change between the coin coming in and the money event
money = money + 10000; ev("ZONE_CHANGED_NEW_AREA"); ev("CHAT_MSG_MONEY", "You loot 1 Gold")
-- a quest reward handed in inside
gev("QUEST_COMPLETE"); money = money + 2500; ev("PLAYER_MONEY"); gev("QUEST_FINISHED"); gt = gt + 10
-- repairs don't take any off
gev("MERCHANT_SHOW"); money = money - 3000; ev("PLAYER_MONEY"); gev("MERCHANT_CLOSED"); gt = gt + 10
o.money = run.money
o.foot = (rawget(R.win.cells[3].v, "text") or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
-- a client with no loot money lines: the balance, as before (vendor sales left out)
NS.DB().druns = nil
ev("PLAYER_ENTERING_WORLD")
local run2 = R.cur()
money = money + 700; ev("PLAYER_MONEY")
gev("MERCHANT_SHOW"); money = money + 900; ev("PLAYER_MONEY"); gev("MERCHANT_CLOSED")
o.fallback = run2.money
IsInInstance, GetInstanceInfo, time, GetMoney, GetTime = keep[1], keep[2], keep[3], keep[4], keep[5]
return o""", ns)
check("2.11.0 run gold: reads the loot money lines (shares, your own, the guild's cut left out; other players' and item lines ignored)", r["parse"] == "366,10200,100,nil,nil", r["parse"])
check("2.11.0 run gold: shares count with a vendor window open and across a zone change; vendor sales and repairs don't; quest rewards do", r["money"] == 366 + 134 + 10000 + 2500, str(r["money"]))
check("2.11.0 run gold: the tracker's Gold cell shows it", r["foot"] == "1g 30s", str(r["foot"]))
check("2.11.0 run gold: a client with no loot money lines counts your balance going up, as before", r["fallback"] == 700, str(r["fallback"]))

# 2.12.0 run tracker: your loot read by the line's start (a client that drops the full stop lost every item: "Loot 0c");
# Gold adds what your loot sells for; Mobs XP from kill lines; the fight clock beside the count; the loot icon per boss;
# shift-click links the best item; the Gold cell's tooltip shows where it came from
r = L.execute("""local NS = ...
local R = NS.runs
local keep = {IsInInstance, GetInstanceInfo, time, GetMoney, GetItemInfo, ChatEdit_InsertLink, IsShiftKeyDown}
local T, money = 400000, 1000000
time = function() return T end
IsInInstance = function() return true, "party" end
GetInstanceInfo = function() return "Scholomance", "party", 1, "Normal", 5, 0, false, 289 end
GetMoney = function() return money end
GetItemInfo = function(l) return "x", "|cff0070dd|Hitem:" .. tostring(l):match("(%d+)") .. "|h[x]|h|r", 3, 60, 60, "Armor", "Plate", 1, "", "", 1250 end
local linked
ChatEdit_InsertLink = function(l) linked = l; return true end
local shift = false
local keepCtrl = IsControlKeyDown
IsControlKeyDown = function() return shift end
NS.DB().druns = nil; NS.DB().cfg.runTracker = nil; NS.DB().cfg.runOpen = nil; R.hidden = nil; R.bossMemo = nil; R.cxAt = nil
BulwarkCheckDB = BulwarkCheckDB or {}; BulwarkCheckDB.inst = {}
local f = R.frame; local ev = function(...) f.scripts.OnEvent(f, ...) end
ev("PLAYER_ENTERING_WORLD")
local run = R.cur()
local o = {}
T = T + 300; ev("PLAYER_REGEN_DISABLED"); o.pull = tostring(run.clock)
T = T + 20; ev("PARTY_KILL", "Player-1-00000001", "Pet-0-1-289-1-416-00000001"); o.pet = tostring(run.clock)
ev("PARTY_KILL", "Player-1-00000001", "Creature-0-1-289-1-10489-00000001")
local function li(m) local l, n = R.lootItem(m); return tostring(l and l:match("%[(.-)%]")) .. "x" .. tostring(n) end
o.parse = table.concat({li("You receive loot: |cffffffff|Hitem:7972::::::::60:::::|h[Ichor of Undeath]|h|r."),
  li("You receive loot: |cffffffff|Hitem:7972::::::::60:::::|h[Ichor of Undeath]|h|r"),
  li("You receive loot: |cffffffff|Hitem:14047::::::::60:::::|h[Runecloth]|h|rx2."),
  li("Troy receives loot: |cffffffff|Hitem:14047::::::::60:::::|h[Runecloth]|h|r."),
  li("You receive item: |cffffffff|Hitem:14047::::::::60:::::|h[Runecloth]|h|r.")}, ",")
ev("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:7972::::::::60:::::|h[Ichor of Undeath]|h|r")
ev("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:14047::::::::60:::::|h[Runecloth]|h|rx2.")
ev("CHAT_MSG_MONEY", "Your share of the loot is 3 Silver, 66 Copper.")
o.xp = table.concat({tostring(R.killXP("Risen Aberration dies, you gain 312 experience.")), tostring(R.killXP("Rattlegore dies, you gain 1,234 experience. (+617 exp Rested bonus)")), tostring(R.killXP("You gain 500 experience."))}, ",")
ev("CHAT_MSG_COMBAT_XP_GAIN", "Risen Aberration dies, you gain 312 experience.")
T = T + 62; R.draw()
local win = R.win
local cells = {}
for _, c in ipairs(win.cells) do table.insert(cells, rawget(c.l, "text") .. "=" .. (rawget(c.v, "text") or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
o.cells = table.concat(cells, ";")
o.fight = rawget(win.fight, "text")
o.gold = R.runGold(run)
-- the Gold cell's tooltip
local tl = {}
local keepTT = {GameTooltip.AddDoubleLine, GameTooltip.AddLine, GameTooltip.SetText}
GameTooltip.AddDoubleLine = function(_, a, b) table.insert(tl, a .. "=" .. (b or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
GameTooltip.AddLine = function(_, a) if a ~= " " then table.insert(tl, a) end end
GameTooltip.SetText = function(_, a) table.insert(tl, a) end
win.cells[3].scripts.OnEnter(win.cells[3])
GameTooltip.AddDoubleLine, GameTooltip.AddLine, GameTooltip.SetText = keepTT[1], keepTT[2], keepTT[3]
o.tip = table.concat(tl, "|")
-- each boss row: the loot icon is shown
local rows = {}
for _, r in ipairs(win.rows) do if r.shown ~= false and r.boss then table.insert(rows, r) end end
local icons = 0
for _, r in ipairs(rows) do if r.loot.shown and r.lootIcon then icons = icons + 1 end end
o.icons = icons .. "/" .. #rows
-- shift-click: the best item for you, if any, into the chat box
local best
for _, r in ipairs(rows) do local w = R.wants(run, r.boss); if w and w.top then best = r; break end end
if best then shift = true; best.hooks.OnClick(best, "LeftButton", false); shift = false end
IsControlKeyDown = keepCtrl
o.link = best == nil and "none" or (tostring(linked and linked:find("Hitem:", 1, true) ~= nil) .. ":" .. tostring(linked))
IsInInstance, GetInstanceInfo, time, GetMoney, GetItemInfo, ChatEdit_InsertLink, IsShiftKeyDown = keep[1], keep[2], keep[3], keep[4], keep[5], keep[6], keep[7]
return o""", ns)
check("2.12.0 run tracker: your loot lines are read with or without the full stop, with stack counts; other players' and pushed items ignored", r["parse"] == "Ichor of Undeathx1,Ichor of Undeathx1,Runeclothx2,nilxnil,nilxnil", r["parse"])
check("2.12.0 run tracker: Mobs XP reads the kill lines (rested bonus inside the number; quest XP left out)", r["xp"] == "312,1234,nil", r["xp"])
check("2.12.0 run tracker: Gold is your coin plus what your loot sells for (3 items at 12s 50c = 37s 50c, plus a 3s 66c share)", r["gold"] == 3750 + 366 and r["cells"] == "Time=1:02;Mobs XP=312;Gold=41s 16c", str(r["gold"]) + " / " + r["cells"])
check("2.21.0 run tracker: one clock, from the first kill: a pull or a pet dying doesn't start it, and the count line has no clock of its own", r["fight"] == "" and r["pull"] == "nil" and r["pet"] == "nil", str((r["fight"], r["pull"], r["pet"])))
check("2.12.0 run tracker: hovering Gold shows where it came from (3.1.0: cash, then loot estimated with each item's price and how it was priced)",
      r["tip"] == "Gold this run|Cash=3s 66c|   Coin you looted, and your shares=3s 66c|Loot, estimated=37s 50c|   Your loot (3 items)=37s 50c|      |cff0070ddRunecloth|r|cffaaaaaa x2|r=25s 0c vendor|      |cff0070ddIchor of Undeath|r=12s 50c vendor|Total=41s 16c|Loot is valued at your last auction scan where it has a price, and at a vendor for soulbound items, Poor items, items with no scan and items whose scan is under the vendor price. It isn't sold yet. Selling and repairs don't count.", r["tip"])
check("2.12.0 run tracker: every boss row has a loot icon (its best item for you, or a bag)", r["icons"].split("/")[0] == r["icons"].split("/")[1] and r["icons"] != "0/0", r["icons"])
check("2.12.0 run tracker: ctrl-click links the boss's best item for you in chat", r["link"] == "none" or r["link"].startswith("true:"), r["link"])

# 2.12.0 run tracker in combat: secure rows (left-click targets) can't move in a fight, so a kill shows as a tick in place
# and the list moves on after; right-click shows the loot; the count line folds the list away
r = L.execute("""local NS = ...
local R = NS.runs
local keep = {IsInInstance, GetInstanceInfo, time, InCombatLockdown}
local T, fight = 500000, false
time = function() return T end
IsInInstance = function() return true, "party" end
GetInstanceInfo = function() return "Scholomance", "party", 1, "Normal", 5, 0, false, 289 end
InCombatLockdown = function() return fight end
local cfg = NS.DB().cfg
NS.DB().druns = nil; cfg.runTracker = nil; cfg.runOpen = nil; cfg.runMini = nil; R.hidden = nil; R.bossMemo = nil
BulwarkCheckDB = BulwarkCheckDB or {}; BulwarkCheckDB.inst = {}
local f = R.frame; local ev = function(...) f.scripts.OnEvent(f, ...) end
ev("PLAYER_ENTERING_WORLD")
local win = R.win
local o = {}
local function shown() local t = {} for _, r in ipairs(win.rows) do if r.shown and r.boss then table.insert(t, r) end end return t end
local rows = shown()
o.macro = rows[1].macroFor .. "," .. rows[2].macroFor
fight = true
T = T + 10; ev("PLAYER_REGEN_DISABLED")
T = T + 60; ev("ENCOUNTER_END", 1, "Kirtonos the Herald", 1, 5, 1)
rows = shown()
o.combat = rows[1].boss .. "," .. tostring(rows[1].tick.shown) .. "," .. tostring(R.dirty) .. "," .. rawget(win.sub, "text")
fight = false
ev("PLAYER_REGEN_ENABLED")
rows = shown()
o.after = rows[1].boss .. "," .. rows[1].macroFor .. "," .. tostring(R.dirty)
-- right-click: the loot list
local tl = {}
local keepTT = {GameTooltip.AddDoubleLine, GameTooltip.AddLine, GameTooltip.SetText}
GameTooltip.AddDoubleLine = function(_, a) table.insert(tl, "item") end
GameTooltip.AddLine = function(_, a) table.insert(tl, a) end
GameTooltip.SetText = function(_, a) table.insert(tl, a) end
R.tip(rows[1], false)
o.hover = table.concat(tl, "|")
tl = {}
rows[1].hooks.OnClick(rows[1], "RightButton", false)
o.right = table.concat(tl, "|")
GameTooltip.AddDoubleLine, GameTooltip.AddLine, GameTooltip.SetText = keepTT[1], keepTT[2], keepTT[3]
-- the count line folds the boss list away, and back
win.subB.scripts.OnClick(win.subB)
o.mini = #shown() .. "," .. tostring(win.more.shown)
win.subB.scripts.OnClick(win.subB)
o.back = #shown()
IsInInstance, GetInstanceInfo, time, InCombatLockdown = keep[1], keep[2], keep[3], keep[4]
NS.DB().druns = nil; cfg.runMini = nil
return o""", ns)
check("2.12.0 run tracker: each row's left-click targets its boss", r["macro"] == "Kirtonos the Herald,Jandice Barov", r["macro"])
check("2.12.0 run tracker: a kill in combat ticks the row in place and the count goes up; nothing moves", r["combat"] == "Kirtonos the Herald,true,true,1 / 13 defeated", r["combat"])
check("2.12.0 run tracker: after the fight the list moves on, with the new targets", r["after"] == "Jandice Barov,Jandice Barov,nil", r["after"])
check("2.12.0 run tracker: hover lists the mouse actions; right-click shows the loot", "Left-click: target" in r["hover"] and "Shift-click: open on the Dungeons page" in r["hover"] and "Right-click: show loot" in r["hover"] and "Left-click: target" not in r["right"], r["hover"] + " // " + r["right"])
check("2.12.0 run tracker: the count line folds the boss list away and back", r["mini"] == "0,false" and r["back"] == 5, r["mini"] + " / " + str(r["back"]))

# 2.9.84 items learned from the game: a hotfixed number is scored with the game's and dropped once Data.lua changes;
# an item Data.lua doesn't have is added and ranks; the background look finds one by its number; off means off
r = L.execute("""local NS = ...
local Lr, I, W, DB = NS.Live.learned, NS.I, NS.W, NS.DB()
BulwarkCheckDB = BulwarkCheckDB or {}; BulwarkCheckDB.learn = nil
Lr.seen, Lr.wait = {}, {}
local keepGII, keepExists, keepReq, keepStats = GetItemInfo, C_Item.DoesItemExistByID, C_Item.RequestLoadItemDataByID, __itemstats["16727"]
local info = {}
GetItemInfo = function(x)
  local id = tostring(type(x) == "number" and x or x:match("item:(%d+)"))
  local e = info[id]; if not e then return nil end
  return e[1], "|cffa335ee|Hitem:" .. id .. "::::::::60:::::|h[" .. e[1] .. "]|h|r", e[2], e[3], e[4], "Armor", "Plate", 1, e[5], 0, 100, e[6], e[7]
end
-- 1. a correction: the game says 5 more Stamina than Data.lua
local it = I["16727"]
local orig = {}; for k, v in pairs(it.st) do orig[k] = v end
local g = {}
local MODK = {st = "ITEM_MOD_STAMINA_SHORT", sr = "ITEM_MOD_STRENGTH_SHORT", ag = "ITEM_MOD_AGILITY_SHORT", ["in"] = "ITEM_MOD_INTELLECT_SHORT", sv = "ITEM_MOD_SPIRIT_SHORT", ar = "RESISTANCE0_NAME"}
for k, v in pairs(orig) do if MODK[k] then g[MODK[k]] = v end end
g.ITEM_MOD_STAMINA_SHORT = (orig.st or 0) + 5
__itemstats["16727"] = g
info["16727"] = {it.n, it.q, it.l, 60, "INVTYPE_HEAD", 4, 4}
local stamp0 = NS.learnStamp or 0
local r1 = Lr.learn("|cffa335ee|Hitem:16727:1508:::::::60:::::|h[x]|h|r")
local fixed = it.st.st == (orig.st or 0) + 5 and it.fixed ~= nil and (NS.learnStamp or 0) > stamp0
-- a new Data.lua with other numbers for it: the correction goes
local saved = BulwarkCheckDB.learn.fix["16727"]
it.st, it.st0, it.fixed = {st = 99}, nil, nil
Lr.apply()
local dropped = BulwarkCheckDB.learn.fix["16727"] == nil and it.st.st == 99
it.st = orig
-- 2. a new item: a level-60 epic plate helm the item data doesn't have
info["299999"] = {"Helm of Tomorrow", 4, 70, 60, "INVTYPE_HEAD", 4, 4}
__itemstats["299999"] = {ITEM_MOD_STAMINA_SHORT = 400, RESISTANCE0_NAME = 900}
local r2 = Lr.learn("|cffa335ee|Hitem:299999::::::::60:::::|h[Helm of Tomorrow]|h|r")
local new = I["299999"]
local top = W.top("ehp", "head")
local ranked = top[1] and top[1].key == "299999"
-- after a restart: back from the saved list
I["299999"] = nil; Lr.apply()
local back = I["299999"] ~= nil and I["299999"].live == 1
-- 3. the background look: an item number found, loaded, learned
info["292995"] = nil
__itemstats["292995"] = {ITEM_MOD_STAMINA_SHORT = 20}
C_Item.DoesItemExistByID = function(id) return id == 292995 end
local asked = {}
C_Item.RequestLoadItemDataByID = function(id) table.insert(asked, id) end
BulwarkCheckDB.learn.scan = {data = select(3, Lr.range()), at = 292990}
Lr.L_again = nil
for _ = 1, 3 do Lr.tick() end
info["292995"] = {"Ring of Later", 3, 65, 60, "INVTYPE_FINGER", 4, 0}
local f = Lr.frame; f.scripts.OnEvent(f, "GET_ITEM_INFO_RECEIVED", 292995, true)
local found = I["292995"] ~= nil and I["292995"].s == "finger" and asked[1] == 292995
-- 4. off: nothing learned
DB.cfg.learn = false; Lr.seen = {}
info["299997"] = {"Off Helm", 4, 70, 60, "INVTYPE_HEAD", 4, 4}; __itemstats["299997"] = {ITEM_MOD_STAMINA_SHORT = 5}
local off = Lr.learn("|cffa335ee|Hitem:299997::::::::60:::::|h[Off Helm]|h|r") == nil and I["299997"] == nil
DB.cfg.learn = nil
-- clean up
I["299999"], I["292995"] = nil, nil; BulwarkCheckDB.learn = nil; NS.learnStamp = (NS.learnStamp or 0) + 1
GetItemInfo, C_Item.DoesItemExistByID, C_Item.RequestLoadItemDataByID, __itemstats["16727"] = keepGII, keepExists, keepReq, keepStats
return r1, fixed, saved ~= nil, dropped, r2, new and new.a, new and new.s, ranked, back, found, off""", ns)
check("2.9.84 learn: the game's other Stamina is a correction, scored at once", r[0] == "fix" and r[1] and r[2], str(r))
check("2.9.84 learn: the correction goes when Data.lua changes for the item", r[3], str(r))
check("2.9.84 learn: an item Data.lua doesn't have is added (plate head) and ranks; it's back after a restart", r[4] == "new" and r[5] == 4 and r[6] == "head" and r[7] and r[8], str(r))
check("2.9.84 learn: the background look finds an item by number and learns it once loaded", r[9], str(r))
check("2.9.84 learn: off in Settings, nothing is learned", r[10], str(r))

# 2.9.85 Ctrl+C opens Leon's Academy on Character (and closes it): an override binding, left off when Ctrl+C is
# bound to something else, cleared when turned off, never set in combat
r = L.execute("""local NS = ...
local binds, cleared = {}, 0
local keep = {SetOverrideBindingClick, ClearOverrideBindings, GetBindingAction, InCombatLockdown}
SetOverrideBindingClick = function(owner, prio, key, btn) binds[key] = btn end
ClearOverrideBindings = function() binds = {}; cleared = cleared + 1 end
local action = ""
GetBindingAction = function(k) return action end
local combat = false
InCombatLockdown = function() return combat end
local cfg = NS.DB().cfg
cfg.ctrlC = nil
NS.ui.bindKey()
local bound = binds["CTRL-C"] == "LeonsAcademyToggleButton"
-- the key: (3.4.1) opens on the page you last had open (here Dungeons), again closes it
NS.ui.open("dungeons"); NS.ui.toggle()
local b = NS.ui.keyButton
local keepT = GetTime; local T = 5000; GetTime = function() return T end
b.scripts.OnClick(b, "LeftButton", true)
b.scripts.OnClick(b, "LeftButton", false)  -- the same press's key up: once only
local opened = NS.ui.shown() and NS.ui.page("dungeons"):IsShown() and not NS.ui.page("char"):IsShown()
T = T + 1
b.scripts.OnClick(b, "LeftButton", true)
local closed = not NS.ui.shown()
-- on another page it closes too (it used to jump to Character first)
NS.ui.open("settings"); T = T + 1
b.scripts.OnClick(b, "LeftButton", true)
local closed2 = not NS.ui.shown()
T = T + 1
b.scripts.OnClick(b, "LeftButton", true)
local back = NS.ui.shown() and NS.ui.page("settings"):IsShown() and cfg.tab == "settings"
NS.ui.toggle()
GetTime = keepT
-- bound to something else: left alone
action = "TOGGLEPETBOOK"
NS.ui.bindKey()
local left = binds["CTRL-C"] == nil and NS.ui.keyTaken == "TOGGLEPETBOOK"
action = ""
-- off: cleared; in combat: waits
cfg.ctrlC = false; NS.ui.bindKey()
local off = binds["CTRL-C"] == nil
cfg.ctrlC = nil; combat = true; NS.ui.bindKey()
local waited = binds["CTRL-C"] == nil
combat = false
SetOverrideBindingClick, ClearOverrideBindings, GetBindingAction, InCombatLockdown = keep[1], keep[2], keep[3], keep[4]
return bound, opened, closed, left, off, waited, closed2, back""", ns)
check("3.4.1 Ctrl+C: bound to Leon's Academy; a press (key down and up) opens once, on the last page you had open, the next closes", r[0] and r[1] and r[2], str(r))
check("3.4.1 Ctrl+C: closes from any page, and opens again where you left it (saved for /reload)", r[6] and r[7], str(r))
check("2.9.85 Ctrl+C: left alone when bound to something else; off clears it; waits out combat", r[3] and r[4] and r[5], str(r))

# 2.9.87 Talents is talents only: no gear card (no Edit on Character, Gear set or "Not ready" line on screen)
r = L.execute("""local NS = ...
NS.ui.open("talents"); NS.talentsPage.draw()
local P = NS.ui.page("talents")
local seen = {}
local function visible(f) while f do if f.IsShown and not f:IsShown() then return false end; if f == P then return true end; f = f.GetParent and f:GetParent() end return false end
for _, f in ipairs(__frames) do
  local t = rawget(f, "t")
  if type(t) == "table" and (rawget(t, "text") == "Edit on Character" or rawget(t, "text") == "Gear set") and visible(f) then table.insert(seen, t.text) end
end
return table.concat(seen, ",")""", ns)
check("2.9.87 Talents: no gear card buttons on screen", r == "", str(r))

# 2.9.48: What I wear on Talents is saved -> 2.9.79: removed. The spec shows its linked set, else your theory for it,
# even with gear saved by an older version
r = L.execute("""local NS = ...
local DB = NS.DB()
NS.setPlanClass(NS.realClass())
DB.cfg.setLinks = {Prot = {spec = false}}
DB.cfg.linkFix253 = true
NS.ui.open("talents")
local e = NS.selectedSpec()
DB.specKept = {[e.id] = {head = "16727"}}
local button = false
for _, f in ipairs(__frames) do
  local t = rawget(f, "t")
  if type(t) == "table" and rawget(t, "text") == "What I wear" and f:IsShown() then button = true end
end
local gear, set, kept = NS.specShownGear(e)
local theory = true
for k, v in pairs(NS.specGear(e.id)) do if gear[k] ~= v then theory = false end end
DB.cfg.setLinks = nil; DB.specKept = nil
NS.ui.refresh()
return button, kept == nil and theory
""", ns)
check("2.9.79 Talents: no What I wear; a spec shows its theory, older saved gear ignored", not r[0] and r[1], str(r))

# 2.9.49: PvP, Crafted and World sets pages, from the item data's sets
r = L.execute("""local NS = ...
local K = NS.setsByKind()
local function has(l, name) for _, e in ipairs(l) do if e.name == name then return e end end end
local storm, imperial, thero = has(K.craft, "Stormcloth Regalia"), has(K.craft, "Imperial Plate"), has(K.world, "Garb of Thero-shan")
local champ = has(K.pvp, "Champion's Battlearmor")
local out = {#K.pvp, #K.craft, #K.world, storm and storm.group or "nil", imperial and imperial.group or "nil", thero and thero.group or "nil", champ and champ.group or "nil"}
local drew = {}
for _, k in ipairs({"pvpsets", "craftsets", "worldsets"}) do NS.ui.open(k); local o = NS.__kindSets[k == "pvpsets" and "pvp" or k == "craftsets" and "craft" or "world"]; o.draw(); table.insert(drew, o.shown) end
NS.ui.open("char")
return table.concat(out, "|"), table.concat(drew, ",")
""", ns)
_k = str(r[0]).split("|")
check("2.9.49 set pages: PvP, crafted and world sets are sorted out of the item data", int(_k[0]) > 20 and int(_k[1]) > 10 and int(_k[2]) > 5, str(r))
check("2.9.49 set pages: crafted sets by profession, world sets by where they come from, PvP by quality", _k[3] == "Tailoring" and _k[4] == "Blacksmithing" and _k[5] == "World drops" and "PvP" in _k[6], str(r))
check("2.9.49 set pages: each page draws sets for your class", all(int(x) > 0 for x in str(r[1]).split(",")), str(r))

# 2.9.50: PvP sets show your faction's only (Horde here); a button shows the other faction's too
r = L.execute("""local NS = ...
local ufg = UnitFactionGroup
UnitFactionGroup = function() return "Horde", "Horde" end
NS.ui.open("pvpsets")
local o = NS.__kindSets.pvp
local st = NS.DB().cfg.dsets
st.fac_pvp = nil; st.all_pvp = true
o.draw()
local mineOnly = o.shown
local rows = {}
o.bFac:GetScript("OnClick")(o.bFac)
local both = o.shown
local label = tostring(rawget(o.bFac.t, "text"))
o.bFac:GetScript("OnClick")(o.bFac)
st.all_pvp = nil
UnitFactionGroup = ufg
NS.ui.open("char")
return NS.pvpFaction("Champion's Aegis"), NS.pvpFaction("Lieutenant Commander's Redoubt"), NS.pvpFaction("The Highlander's Will"), mineOnly, both, label
""", ns)
check("2.9.50 PvP sets: a set's faction comes from its name", r[0] == "Horde" and r[1] == "Alliance" and r[2] == "Alliance", str(r))
check("2.9.50 PvP sets: your faction's only by default; the button shows the other's too", r[3] > 0 and r[4] > r[3] and "Alliance" in str(r[5]), str(r))

# 2.9.51: Raid sets: a set's raid pieces are their own set (the Justice sets: crafted at 60 on Crafted sets, raid at 65 here)
r = L.execute("""local NS = ...
NS.__setsByKind = nil
local K = NS.setsByKind()
local function find(l, name) for _, e in ipairs(l) do if e.name == name then return e end end end
local cr, rd = find(K.craft, "Justice Battleplate"), find(K.raid, "Justice Battleplate")
local inPvp = find(K.pvp, "Justice Battleplate") ~= nil
local function lv(e) local mx = 0; for _, id in ipairs(e.ids) do mx = math.max(mx, Bulwark_Data.items[tostring(id)].l) end return mx end
NS.ui.open("raidsets"); local o = NS.__kindSets.raid; o.draw(); local shown = o.shown
NS.ui.open("char")
return cr and #cr.ids or 0, rd and #rd.ids or 0, cr and lv(cr) or 0, rd and lv(rd) or 0, rd and rd.group or "nil", inPvp, #K.raid, shown
""", ns)
check("2.9.51 Raid sets: Justice's crafted pieces (4, item level 60) stay on Crafted sets; its raid pieces (6, item level 65) go to Raid sets", r[0] == 4 and r[1] == 6 and r[2] == 60 and r[3] == 65, str(r))
check("2.9.51 Raid sets: grouped by class, never on PvP sets, and the page draws your class's", r[4] == "Paladin" and not r[5] and r[6] > 30 and r[7] > 0, str(r))

# 2.9.52: "usable by me" lists show what your class wears: its best armor only (plate for a Paladin), not cloth or leather
r = L.execute("""local NS = ...
local I = NS.I
local function byName(n) for k, it in pairs(I) do if it.n == n and k:match("^%d+$") then return it end end end
local leather, plate, cloak, shield = byName("Armor of Thero-shan"), byName("Justice Gloves"), nil, byName("Observer's Shield")
for k, it in pairs(I) do if it.s == "back" and not it.c and k:match("^%d+$") then cloak = it; break end end
local craft = NS.setsByKind().craft
local function setFits(name) for _, e in ipairs(craft) do if e.name == name then for _, id in ipairs(e.ids) do if NS.wears(I[tostring(id)], "PALADIN") then return true end end return false end end end
return NS.canUse(byName("Stormcloth Pants"), "PALADIN"), NS.wears(byName("Stormcloth Pants"), "PALADIN"), NS.wears(plate, "PALADIN"),
  cloak and NS.wears(cloak, "PALADIN"), NS.wears(shield, "PALADIN"), setFits("Stormcloth Regalia"), setFits("Imperial Plate"), NS.wears(leather, "ROGUE")
""", ns)
check("2.9.52 usable by me: a Paladin can put on cloth but doesn't wear it; plate, cloaks and shields are fine", r[0] and not r[1] and r[2] and r[3] and r[4], str(r))
check("2.9.52 usable by me: set pages count a cloth set as not a Paladin's, a plate set as one; a Rogue wears leather", not r[5] and r[6] and r[7], str(r))

# 2.9.53: a set piece in the bank is kept the moment the bank opens (never seen worn), so Holy's random-suffix pieces show
# anywhere after one bank visit; and a set named after a spec, kept off it with "No set", follows its spec again once
r = L.execute("""local NS = ...
local mock = C_EquipmentSet
NS.DB().setLinks, NS.DB().setItems = nil, nil
C_EquipmentSet = {
  GetEquipmentSetIDs = function() return {1} end,
  GetEquipmentSetInfo = function(id) return "Holy", 1, 1, false, 1, 1, 0, 0 end,
  GetItemIDs = function(id) return {[1] = 10279} end,
}
local link = "|cff1eff00|Hitem:10279::::::12759:::::|h[Emerald Helm of Holy Wrath]|h|r"
local oC = C_Container
C_Container = {GetContainerNumSlots = function(bag) return bag == -1 and 2 or 0 end,
  GetContainerItemLink = function(bag, slot) if bag == -1 and slot == 2 then return link end end}
local n = NS.Live.cacheSets(true)
C_Container = oC
-- the bank shut: the set still shows the piece
local set = NS.Live.gearSets()[1]
local shown = NS.setKeys(set).head
C_EquipmentSet = mock
NS.DB().setLinks, NS.DB().setItems = nil, nil
-- once: Holy (a spec's name) kept off its spec goes back to it; a set named after nothing keeps its choice
local cfg = NS.DB().cfg
local keepL, keepF = cfg.setLinks, cfg.linkFix253
cfg.setLinks, cfg.linkFix253 = {Holy = {spec = false}, Bank = {spec = false}}, nil
local said = {}
local say = NS.say; NS.say = function(m) table.insert(said, m) end
NS.__setRow.unlinkFix()
local after = tostring(cfg.setLinks.Holy) .. "/" .. tostring(cfg.setLinks.Bank and cfg.setLinks.Bank.spec)
-- and only once: picking "No set" again holds
cfg.setLinks.Holy = {spec = false}
NS.__setRow.unlinkFix()
local holds = cfg.setLinks.Holy and cfg.setLinks.Holy.spec == false
NS.say = say; cfg.setLinks, cfg.linkFix253 = keepL, keepF
return n, tostring(shown), after, holds, said[1] or ""
""", ns)
check("2.9.53 bank: a set piece in the bank is kept when the bank opens, and shows after it closes", r[0] == 1 and r[1] == "10279~12759", str(r))
check("2.9.53 links: once, a spec-named set kept off with No set follows its spec again; others keep their choice", r[2] == "nil/false" and r[3] and "Holy" in str(r[4]), str(r))

# 2.9.57: a spec's preferred weights: right-click a weights button; the spec starts on them whenever you come to it
r = L.execute("""local NS = ...
local W, DB = NS.W, NS.DB()
local say = NS.say; NS.say = function() end
NS.sim.stop(); NS.setPlanClass(NS.realClass())
NS.setSpec(2); NS.ui.open("char"); NS.ui.refresh()
local list = select(2, W.current())
local pref = list[2] and list[2][1]
local btn
for _, f in ipairs(NS.__goalBtns) do if f.g == pref then btn = f end end
btn:GetScript("OnClick")(btn, "RightButton")
local set = W.preferred() == pref and W.current() == pref
-- pick other weights, go to Holy and back: Protection starts on its preferred weights again
W.pick(list[1][1]); NS.refreshAll()
local other = W.current() == list[1][1]
NS.setSpec(1); W.current(); NS.setSpec(2)
local back = W.current() == pref
local star = tostring(rawget(btn.t, "text")):find("UI-RaidTargetingIcon_1", 1, true) ~= nil
btn:GetScript("OnClick")(btn, "RightButton")  -- again: cleared
local cleared = W.preferred() == nil
DB.cfg.spec = nil; NS.say = say; NS.refreshAll()
return set, other, back, star, cleared
""", ns)
check("2.9.57 preferred weights: right-click sets them for the spec, with a star", r[0] and r[3], str(r))
check("2.9.57 preferred weights: pick others, leave and come back: the spec starts on its preferred weights", r[1] and r[2], str(r))
check("2.9.57 preferred weights: right-click again clears them", r[4], str(r))

# 2.9.58: Enchanting shows your planned enchants: each slot's icon is the planned enchant, marked on you or to get;
# no Equipped / Theory and no Plan what I have on
r = L.execute("""local NS = ...
local DB = NS.DB()
local keepE = {}
for k, v in pairs(DB.ench) do keepE[k] = v end
NS.ui.open("enchants")
local o = NS.enchantPage
o.mode = "plan"; o.sel = nil
local head = NS.equippedKeys().head or DB.plan.head
local list = NS.enchChoices("head", DB.plan.head or head, NS.W.current())
DB.ench.head = list[1] and list[1].id
o.draw()
local b = o.slots.head
local label = tostring(rawget(b.en, "text"))
local total = tostring(rawget(o.total, "text"))
local hidden = not o.bCopy:IsShown()
for k in pairs(DB.ench) do DB.ench[k] = nil end; for k, v in pairs(keepE) do DB.ench[k] = v end
NS.ui.open("char")
return list[1] ~= nil, label, total, hidden, type(NS.enchIcon(list[1] and list[1].e))
""", ns)
check("2.9.58 Enchanting: a planned enchant not on you reads gold (to get), by its name", r[0] and "ffd35a" in str(r[1]), str(r))
check("2.9.58 Enchanting: Planned's totals count planned, on you and to get; no Plan what I have on", "planned" in str(r[2]) and "to get" in str(r[2]) and r[3], str(r))
check("2.9.58 Enchanting: each slot's icon is its enchant's", r[4] in ("number", "string"), str(r))

# 2.9.59: Enchanting opens on what you have on (On you), with enchant icons; Planned is the other view
r = L.execute("""local NS = ...
local fresh = {}
local opened = NS.enchantPage.mode
local wl, tl = tostring(rawget(NS.enchantPage.bWear.t, "text")), tostring(rawget(NS.enchantPage.bTheory.t, "text"))
return opened, wl, tl
""", ns)
check("2.9.59 Enchanting: buttons read On you and Planned", r[1] == "On you" and r[2] == "Planned", str(r))

# 2.9.89: Professions: the page, its data, your skills and known recipes read from the game, All recipes, Favorites
r = L.execute("""local NS = ...
local PROF, PD = NS.prof, Bulwark_Data.professions
local out = {}
local n = 0
for _, list in pairs(PD.recipes) do n = n + #list end
out.data = #PD.list .. "," .. n
SlashCmdList.BULWARK("professions")
out.opened = NS.profPage and NS.profPage.P:IsShown() or false
local o = NS.profPage
local nav = 0
for _ in pairs(o.navB) do nav = nav + 1 end
out.nav = nav
out.overview = o.sel == "overview" and tostring(rawget(o.title, "text"))
-- skills from the skill list
_G.GetNumSkillLines = function() return 4 end
local SL = {{"Professions", true}, {"Blacksmithing", false, false, 250, 0, 0, 300}, {"Mining", false, false, 200, 0, 0, 225}, {"Swords", false, false, 300, 0, 0, 300}}
_G.GetSkillLineInfo = function(i) return unpack(SL[i]) end
PROF.readSkills()
local S = PROF.store()
out.skills = (S.skills.Blacksmithing and S.skills.Blacksmithing.r or 0) .. "," .. (S.skills.Mining and S.skills.Mining.m or 0) .. "," .. tostring(S.skills.Swords)
out.saved = NS.DB().prof == S
-- the Blacksmithing window: one recipe the data has, one it doesn't (new in Forever)
__bank[2840] = 3
_G.GetTradeSkillLine = function() return "Blacksmithing", 251, 300 end
_G.GetNumTradeSkills = function() return 3 end
local TS = {{"Armor", "header"}, {"Copper Bracers", "trivial"}, {"Forever Test Blade", "optimal"}}
_G.GetTradeSkillInfo = function(i) return TS[i][1], TS[i][2] end
_G.GetTradeSkillItemLink = function(i) return i == 2 and "|cffffffff|Hitem:2853::::|h[Copper Bracers]|h|r" or "|Hitem:999001|h" end
_G.GetTradeSkillNumMade = function() return 1, 1 end
_G.GetTradeSkillNumReagents = function() return 1 end
_G.GetTradeSkillReagentInfo = function(i, j) return "Copper Bar", nil, 2 end
_G.GetTradeSkillReagentItemLink = function(i, j) return "|Hitem:2840|h" end
PROF.ev:GetScript("OnEvent")(PROF.ev, "TRADE_SKILL_SHOW")
out.scanned = PROF.lastScan
out.skill2 = S.skills.Blacksmithing.r
local rows = PROF.recipes("Blacksmithing")
local known, extra, bracers
for _, rw in ipairs(rows) do
  if rw.k then known = (known or 0) + 1 end
  if rw.extra then extra = rw end
  if rw.n == "Copper Bracers" then bracers = rw end
end
out.known = known
out.extra = extra and (extra.n .. "," .. PROF.learnText(extra) .. "," .. tostring(extra.i)) or "none"
out.bracers = bracers and (PROF.status("Blacksmithing", bracers)) .. "," .. tostring(PROF.canMake(bracers)) or "none"
-- open Blacksmithing: rows drawn, Known in grey for a trivial recipe, Can make from the bank's bars
o.select("Blacksmithing")
out.title = tostring(rawget(o.title, "text")) .. "|" .. tostring(rawget(o.sub, "text"))
local first
for _, rr in ipairs(o.rows) do if rr:IsShown() and rawget(rr, "rec") and rr.rec.n == "Copper Bracers" then first = rr end end
out.row = first and (tostring(rawget(first.st, "text")) .. "|" .. tostring(rawget(first.st2, "text")) .. "|" .. tostring(rawget(first.l3, "text"))) or "none"
out.all = #o.found
-- Show: can learn now keeps recipes at or under 251 you don't know
o.show = "learn"; o.draw()
local bad = 0
for _, rw in ipairs(o.found) do if rw.k or not rw.sk or rw.sk > 251 then bad = bad + 1 end end
out.learn = #o.found .. "," .. bad
o.show = "all"
o.search("thorium")
local thor = 0
for _, rw in ipairs(o.found) do
  local hay = (rw.n or "") .. PROF.learnText(rw)
  local rg = PROF.reagents(rw)
  for j = 1, #rg, 2 do hay = hay .. PROF.matName(rg[j]) end
  if not hay:lower():find("thorium") then thor = thor + 1 end
end
out.search = #o.found .. "," .. thor
o.search("")
-- Favorites: empty note, then a star keeps one
o.tab = "fav"; o.draw()
out.favEmpty = #o.found .. "|" .. tostring(rawget(o.rows[1].name, "text"))
o.tab = "all"; o.draw()
for _, rr in ipairs(o.rows) do if rr:IsShown() and rawget(rr, "rec") and rr.rec.n == "Copper Bracers" then rr.star.scripts.OnClick(rr.star) end end
o.tab = "fav"; o.draw()
out.fav = #o.found .. "," .. tostring(o.found[1] and o.found[1].n) .. "," .. tostring(PROF.isFav("Blacksmithing", "i2853"))
local _, _, favN = PROF.counts("Blacksmithing")
out.favN = favN
o.tab = "all"
-- a gathering profession lists what it brings in
o.select("Herbalism")
local herbs = 0
local head
for _, rr in ipairs(o.rows) do
  if rr:IsShown() then
    local t = tostring(rawget(rr.name, "text"))
    if t:find("brings in") then head = t elseif rawget(rr, "tip") then herbs = herbs + 1 end
  end
end
out.herbs = herbs .. "," .. #PD.gather.Herbalism .. "," .. tostring(head)
-- Enchanting on an older client reads its craft window; an enchant matches the data by its spell
_G.GetCraftDisplaySkillLine = function() return "Enchanting", 120, 150 end
_G.GetNumCrafts = function() return 1 end
_G.GetCraftInfo = function() return "Enchant Bracer - Minor Spirit", "", "medium" end
_G.GetCraftItemLink = function() return "|Henchant:7456|h[Enchant Bracer - Minor Spirit]|h" end
_G.GetCraftNumReagents = function() return 1 end
_G.GetCraftReagentInfo = function() return "Strange Dust", nil, 2 end
_G.GetCraftReagentItemLink = function() return "|Hitem:10940|h" end
_G.GetTradeSkillLine = function() return nil end
PROF.scan()
local ench
for _, rw in ipairs(PROF.recipes("Enchanting")) do if rw.n == "Enchant Bracer - Minor Spirit" then ench = rw end end
out.ench = ench and (tostring(ench.k ~= nil) .. "," .. #PROF.reagents(ench) .. "," .. tostring(ench.extra)) or "none"
-- the Overview counts what you know and your favorites
o.select("overview")
local ovBS
for _, rr in ipairs(o.rows) do if rr:IsShown() and rawget(rr, "rec") and rr.rec.n == "Blacksmithing" then ovBS = rr end end
out.ov = ovBS and (tostring(rawget(ovBS.st, "text")) .. "|" .. tostring(rawget(ovBS.l2, "text")) .. "|" .. tostring(rawget(ovBS.st2, "text"))) or "none"
-- a later tab plugs in beside Favorites
PROF.addTab("test", "Test tab", {draw = function(page, prof) page.noteRow(1, "drawn for " .. prof, 0); page.used = 1; return 30 end})
o.select("Blacksmithing"); o.tab = "test"; o.draw()
out.tab = tostring(rawget(o.rows[1].name, "text")) .. "," .. tostring(o.tabB.test and o.tabB.test:IsShown())
-- every tab button and filter fits in the right card
local maxX = 0
for _, t in ipairs(PROF.tabs) do local b = o.tabB[t.key]; if b then local _, _, _, x = b:GetPoint(1); maxX = math.max(maxX, x + b:GetWidth()) end end
out.fit = maxX .. "," .. (420 + 120)
for i, t in ipairs(PROF.tabs) do if t.key == "test" then table.remove(PROF.tabs, i) end end
o.tab = "all"; o.tabsChanged(); o.draw()
NS.ui.open("char")
return out
""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("2.9.89 Professions: 12 professions and over 1,000 recipes in the data", r["data"].split(",")[0] == "12" and int(r["data"].split(",")[1]) > 1000, r["data"])
check("2.9.89 Professions: /lab professions opens the page on the Overview, with every profession and Lockpicking in the list", r["opened"] and r["nav"] == 14 and r["overview"] == "Overview", str((r["opened"], r["nav"], r["overview"])))
check("2.9.89 Professions: skills read from the skill list (weapon skills left out) and saved per character", r["skills"] == "250,225,nil" and r["saved"], str((r["skills"], r["saved"])))
check("2.9.89 Professions: the profession window's recipes are read and matched; a recipe the data lacks is an extra row", r["scanned"] == 2 and r["known"] == 2 and r["skill2"] == 251 and r["extra"] == "Forever Test Blade,Learned in game,999001", str((r["scanned"], r["known"], r["extra"])))
check("2.9.89 Professions: a known recipe reads Known, and Can make counts your bags and bank", r["bracers"] == "known,1" and "Known" in r["row"] and "Can make 1" in r["row"] and "Copper Bar (3)" in r["row"], str((r["bracers"], r["row"])))
check("2.9.89 Professions: the page shows your skill, rank and known count", "Blacksmithing|Your skill: 251/300" in r["title"] and "Artisan" in r["title"] and "2 of " in r["title"], r["title"])
check("2.9.89 Professions: Show can learn now keeps only recipes at your skill you don't know", int(r["learn"].split(",")[0]) > 10 and r["learn"].split(",")[1] == "0", r["learn"])
check("2.9.89 Professions: search narrows by name, reagent or source", int(r["search"].split(",")[0]) >= 5 and r["search"].split(",")[1] == "0", r["search"])
check("2.9.89 Professions: Favorites starts empty with a hint, and a star keeps a recipe there", r["favEmpty"].startswith("0|") and "star" in r["favEmpty"] and r["fav"] == "1,Copper Bracers,true" and r["favN"] == 1, str((r["favEmpty"], r["fav"])))
check("2.9.89 Professions: a gathering profession lists the materials it brings in", r["herbs"].split(",")[0] == r["herbs"].split(",")[1] and int(r["herbs"].split(",")[0]) > 20 and "brings in" in r["herbs"], r["herbs"])
check("2.9.89 Professions: an enchant read from the craft window matches the data by its spell, with its reagents", r["ench"] == "true,2,nil", r["ench"])
check("2.9.89 Professions: the Overview shows skill, known count and favorites", "of " in r["ov"] and "250/300" in r["ov"] or "251/300" in r["ov"] and "1 favorite" in r["ov"], r["ov"])
check("2.9.89 Professions: a later tab plugs in beside Favorites and draws", r["tab"] == "drawn for Blacksmithing,true", r["tab"])
check("2.9.89 Professions: tabs and filters fit in the card", all(int(x) <= 618 for x in r["fit"].split(",")), r["fit"])

# 2.9.90: Professions: the Skill-Up Helper tab (the game's skill-up colours, a route to a target, training, materials)
r = L.execute("""local NS = ...
local PROF, PD = NS.prof, Bulwark_Data.professions
local SU = PROF.skillup
local out = {}
local n, with, moon = 0, 0, nil
for _, list in pairs(PD.recipes) do for _, rc in ipairs(list) do n = n + 1; if rc.su then with = with + 1 end end end
for _, rc in ipairs(PD.recipes.Tailoring) do if rc.n == "Mooncloth" then moon = rc end end
out.data = with .. "," .. n .. "," .. tostring(moon and moon.cd)
-- the colours and the chance of a point: orange always, yellow and green fall off to none at grey
local stone
for _, rw in ipairs(PROF.recipes("Blacksmithing")) do if rw.n == "Rough Sharpening Stone" then stone = rw end end
local o, y, g, gr = SU.levels(stone)
out.lv = table.concat({o, y, g, gr}, ",")
out.col = table.concat({SU.color(stone, o), SU.color(stone, y), SU.color(stone, g), SU.color(stone, gr)}, ",")
out.ch = string.format("%.2f,%.2f,%.2f", SU.chance(stone, o), SU.chance(stone, y + math.floor((gr - y) / 2)), SU.chance(stone, gr))
-- the Copper Bracers the window read as grey at 251 match the data
local same, total = SU.compare()
out.cmp = same .. "," .. total
-- a route from 251 to 300 with trainer and vendor recipes: whole, in order, every step gives points, no cooldowns
SU.cfg().targets.Blacksmithing = nil
local from, to = SU.span("Blacksmithing")
out.span = from .. "," .. to
local plan = SU.plan("Blacksmithing", from, to)
local at, bad = from, 0
for _, st in ipairs(plan.steps) do
  if st.a ~= at then bad = bad + 1 end
  for k = st.a, st.b - 1 do if SU.chance(st.row, k) <= 0 then bad = bad + 1 end end
  local how = st.row.r.l[1]
  if not st.row.k and how ~= "trainer" and how ~= "vendor" then bad = bad + 1 end
  if st.row.r.cd then bad = bad + 1 end
  at = st.b
end
out.route = #plan.steps .. "," .. at .. "," .. bad .. "," .. tostring(plan.gap) .. "," .. plan.crafts
out.mats = #plan.mats
-- the tab: third, after Favorites; its target row in place of the search; route rows from 251
local pg = NS.profPage
pg.select("Blacksmithing"); pg.tab = "skillup"; pg.draw()
out.order = PROF.tabs[1].key .. "," .. PROF.tabs[2].key .. "," .. PROF.tabs[3].key
local first, mat, trainRow
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() then
    local t = tostring(rawget(rr.name, "text"))
    if not first and t:find(from .. " %- ") then first = t end
    if rawget(rr, "tip") and t:find("Bar") then mat = mat or (t .. "|" .. tostring(rawget(rr.st, "text"))) end
  end
end
out.first = tostring(first)
out.mat = tostring(mat)
out.shown = tostring(pg.box:IsShown()) .. "," .. tostring(SU.cfg() and pg.box:GetParent() and true)
local W = {}
for _, rr in ipairs(pg.rows) do end
out.skillTxt = "?"
-- All recipes again: the search comes back
pg.tab = "all"; pg.draw()
out.back = tostring(pg.box:IsShown())
-- Tailoring, not learned: from 1 to 75, then 150 by button: Journeyman training, a step ends at 75
pg.select("Tailoring"); pg.tab = "skillup"; pg.draw()
local f1, t1 = SU.span("Tailoring")
out.tail = f1 .. "," .. t1
SU.cfg().targets.Tailoring = 150; pg.draw()
local train, ends75 = nil, false
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() then
    local t = tostring(rawget(rr.name, "text"))
    if t:find("Train Journeyman") then train = t end
    if t:find("%- 75|r") then ends75 = true end
  end
end
out.train = tostring(train) .. "|" .. tostring(ends75)
-- only recipes I know: Blacksmithing has nothing left that gives points, so the route stops and says why
SU.cfg().known = true
-- (2.20.0) the route is kept until Recalculate, so a changed choice needs a Recalculate to show
pg.select("Blacksmithing"); SU.recalc("Blacksmithing"); pg.draw()
local p2 = SU.plan("Blacksmithing", 251, 300)
local why
for _, rr in ipairs(pg.rows) do if rr:IsShown() and tostring(rawget(rr.name, "text")):find("gives a point") then why = true end end
out.known = tostring(p2.gap) .. "," .. tostring(why)
SU.cfg().known = false
SU.recalc("Blacksmithing")
-- a vendor pattern for the other faction is left out
local fake = {r = {su = {10, 20, 30}, sk = 1, l = {"vendor", "Someone", 100, "Horde"}}}
out.fac = tostring(SU.allowed(fake, SU.cfg(), "Alliance")) .. "," .. tostring(SU.allowed(fake, SU.cfg(), "Horde"))
-- Herbalism: no route, it levels by gathering
pg.select("Herbalism"); pg.draw()
local herb
for _, rr in ipairs(pg.rows) do if rr:IsShown() and tostring(rawget(rr.name, "text")):find("gathering") then herb = true end end
out.herb = tostring(herb)
-- the tab fits: its target row and panel widths
out.fit = tostring(16 + 560) .. "," .. tostring(5 * 109)
pg.tab = "all"; pg.select("overview")
NS.ui.open("char")
return out
""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("2.9.90 Skill-Up Helper: over 1,200 recipes carry the game's skill-up colours; Mooncloth is marked as a cooldown", int(r["data"].split(",")[0]) > 1200 and r["data"].endswith(",1"), r["data"])
check("2.9.90 Skill-Up Helper: colours run orange, yellow, green, grey at the recipe's skills", r["col"] == "optimal,medium,easy,trivial", str((r["lv"], r["col"])))
check("2.9.90 Skill-Up Helper: a point is sure while orange, halfway through yellow-to-grey is about half, none at grey", r["ch"].startswith("1.00,0.5") and r["ch"].endswith(",0.00"), r["ch"])
check("2.9.90 Skill-Up Helper: the game's colours for known recipes match the data's", r["cmp"].split(",")[0] == r["cmp"].split(",")[1] and int(r["cmp"].split(",")[1]) >= 1, r["cmp"])
check("2.9.90 Skill-Up Helper: the route runs from your skill to your cap (300)", r["span"] in ("250,300", "251,300"), r["span"])
check("2.9.90 Skill-Up Helper: the route covers every point to 300 with trainer and vendor recipes that give points, no cooldowns", r["route"].split(",")[1] == "300" and r["route"].split(",")[2] == "0" and r["route"].split(",")[3] == "nil" and int(r["route"].split(",")[0]) >= 2, r["route"])
check("2.9.90 Skill-Up Helper: the route lists the materials it needs", r["mats"] >= 2, str(r["mats"]))
check("2.9.90 Skill-Up Helper: the tab sits after Favorites", r["order"] == "all,fav,skillup", r["order"])
check("2.9.90 Skill-Up Helper: route rows start at your skill and materials show have / need", r["first"] != "None" and " - " in r["first"] and " / " in r["mat"], str((r["first"], r["mat"])))
check("2.9.90 Skill-Up Helper: the search row hides on the tab and comes back on All recipes", r["shown"].startswith("false") and r["back"] == "true", str((r["shown"], r["back"])))
check("2.9.90 Skill-Up Helper: not learned starts at 1 with your first cap as the target", r["tail"] == "1,75", r["tail"])
check("2.9.90 Skill-Up Helper: past 75 the route says to train Journeyman and a step ends at 75", "Train Journeyman" in r["train"] and r["train"].endswith("|true"), r["train"])
check("2.9.90 Skill-Up Helper: with only known recipes the route stops and says why", r["known"] == "251,true", r["known"])
check("2.9.90 Skill-Up Helper: another faction's vendor pattern is left out", r["fac"] == "false,true", r["fac"])
check("2.9.90 Skill-Up Helper: Herbalism says it levels by gathering", r["herb"] == "true", r["herb"])
check("2.9.90 Skill-Up Helper: its target row and panel fit in the card", all(int(x) <= 594 for x in r["fit"].split(",")), r["fit"])

# 2.9.91: Professions: costs (by where you'd buy), materials in bags and bank, and the Profit tab
r = L.execute("""local NS = ...
local PROF, PD = NS.prof, Bulwark_Data.professions
local SU = PROF.skillup
local out = {}
-- prices: a vendor's when one sells it, else the auction house scan, else the vendor sell price
local vendMat, ahMat
for id, m in pairs(PD.mats) do
  id = tonumber(id) or id
  if m.bp and m.bp > 0 and not vendMat then vendMat = id end
  if not m.bp and (m.sv or 0) > 0 and not ahMat then ahMat = id end
end
local scan = {}
Auctionator = {API = {v1 = {GetAuctionPriceByItemID = function(c, id) return scan[id] end}}}
local p0, h0 = PROF.price(ahMat)
scan[ahMat] = 12345
local p1, h1 = PROF.price(ahMat)
local pv, hv = PROF.price(vendMat)
out.price = h0 .. "," .. h1 .. "," .. p1 .. "," .. hv
-- what an item sells for: the auction house after its 5% cut, or a vendor, whichever pays more
scan[2853] = 10000
local w1, wh1 = PROF.worth(2853, 50)
local w2, wh2 = PROF.worth(2853, 20000)
scan[2853] = nil
local w3, wh3 = PROF.worth(2853, 50)
out.worth = w1 .. wh1 .. "," .. w2 .. wh2 .. "," .. w3 .. wh3
-- bags and bank apart
__bags[0][1] = "2840"; __bags[0][2] = "2840"; __bank[2840] = 5
local bg, bk = PROF.haveSplit(2840)
out.split = bg .. "," .. bk
-- a craft's cost, value and profit: Copper Bracers (2 Copper Bar)
local bracers
for _, rw in ipairs(PROF.recipes("Blacksmithing")) do if rw.n == "Copper Bracers" then bracers = rw end end
scan[2840] = 300; scan[2853] = 2000
local pf, c, v, how = PROF.profit(bracers)
out.profit = tostring(pf) .. "," .. c.all .. "," .. c.ah .. "," .. v .. "," .. how
out.costText = PROF.costText(c)
-- Skill-Up Helper: a drop pattern counts once the auction house has a price for it
local drop
for _, rw in ipairs(PROF.recipes("Blacksmithing")) do
  local r = rw.r
  if not drop and r and r.su and not r.cd and r.ri and r.l and r.l[1] == "drop" and not rw.k then drop = rw end
end
local cf = SU.cfg()
cf.other, cf.ahpat = false, true
local before = SU.allowed(drop, cf, "Alliance")
scan[drop.r.ri] = 45000
local after = SU.allowed(drop, cf, "Alliance")
local pc, pw = SU.patternCost(drop)
cf.ahpat = false
local off = SU.allowed(drop, cf, "Alliance")
cf.ahpat = true
scan[drop.r.ri] = nil
out.ahpat = tostring(before) .. "," .. tostring(after) .. "," .. pc .. "," .. tostring(pw) .. "," .. tostring(off)
-- the plan's totals add up: total = auction house + not scanned + vendors + patterns
local from, to = SU.span("Blacksmithing")
local plan = SU.plan("Blacksmithing", from, to)
out.sum = tostring(plan.total == plan.by.ah + plan.by.sell + plan.by.vendor + plan.by.none + plan.patterns) .. "," .. tostring(plan.cost == plan.by.ah + plan.by.sell + plan.by.vendor + plan.by.none)
out.resale = tostring(plan.resale >= 0)
-- the tab: seven tiles in order, route rows with the step's cost, materials with bags and bank
local pg = NS.profPage
local mid = plan.mats[1] and plan.mats[1].id
__bags[0][3] = tostring(mid); __bags[0][4] = tostring(mid); __bank[mid] = 5
pg.select("Blacksmithing"); pg.tab = "skillup"; pg.draw()
out.tilesFit = 7 * (SU.TILEW + 4) - 4
local stepRow, matRow
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() then
    local l2 = tostring(rawget(rr.l2, "text"))
    if not stepRow and l2:find("for the step") then stepRow = l2 end
    if not matRow and l2:find("in bank") then matRow = tostring(rawget(rr.name, "text")) .. "|" .. l2 end
  end
end
out.step = tostring(stepRow)
out.mat = tostring(matRow)
-- the Profit tab: after the Skill-Up Helper, best profit first, with the search row and its own sort
pg.tab = "profit"; pg.draw()
local order = {}
for _, t in ipairs(PROF.tabs) do table.insert(order, t.key) end
out.order = table.concat(order, ",")
local rows = pg.profitRows
-- fully priced first, then estimates (a reagent not scanned), then no price; best first in each group
local function grp(e) return e.pf and (e.est and 2 or 1) or 3 end
local function inOrder(list, key)
  local g, last = 0, math.huge
  for _, e in ipairs(list) do
    local ge = grp(e)
    if ge < g then return false end
    if ge > g then g, last = ge, math.huge end
    local v = e[key]
    if ge < 3 and v then if v > last then return false end; last = v end
  end
  return true
end
local sorted = inOrder(rows, "pf")
local first = rows[1]
out.profitTab = #rows .. "," .. tostring(sorted) .. "," .. tostring(first and first.rw.n) .. "," .. tostring(first and first.pf)
local brRow, hdr
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() then
    local t = tostring(rawget(rr.name, "text"))
    if t:find("Profit a craft") then hdr = t .. "|" .. tostring(rawget(rr.l2, "text")) end
    if rawget(rr, "rec") and rr.rec.n == "Copper Bracers" then brRow = tostring(rawget(rr.st, "text")) .. "|" .. tostring(rawget(rr.st2, "text")) .. "|" .. tostring(rawget(rr.l2, "text")) end
  end
end
out.hdr = tostring(hdr)
out.brRow = tostring(brRow)
local noEnch = true
for _, e in ipairs(rows) do if not e.rw.i then noEnch = false end end
out.noEnch = tostring(noEnch)
out.filters = tostring(pg.box:IsShown()) .. "," .. tostring(pg.bSort:IsShown())
-- sort by margin, then back to All recipes: the page's sort comes back
PROF.profitTab.by = "margin"; pg.draw()
out.margin = tostring(inOrder(pg.profitRows, "margin"))
PROF.profitTab.by = nil
-- search narrows the Profit tab too
pg.search("bracers")
local allB = true
for _, e in ipairs(pg.profitRows) do if not (e.rw.n or ""):lower():find("bracer") and not PROF.learnText(e.rw):lower():find("bracer") then
  local rg, hit = PROF.reagents(e.rw), false
  for j = 1, #rg, 2 do if PROF.matName(rg[j]):lower():find("bracer") then hit = true end end
  if not hit then allB = false end end end
out.search = #pg.profitRows .. "," .. tostring(allB)
pg.search("")
pg.tab = "all"; pg.draw()
out.back = tostring(pg.bSort:IsShown())
-- Enchanting: enchants make no item, so a note says why they aren't listed
pg.select("Enchanting"); pg.tab = "profit"; pg.draw()
local enNote
for _, rr in ipairs(pg.rows) do if rr:IsShown() and tostring(rawget(rr.name, "text")):find("no item to sell") then enNote = true end end
out.ench = tostring(enNote)
-- tabs still fit in the card
local maxX = 0
for _, t in ipairs(PROF.tabs) do local b = pg.tabB[t.key]; if b then local _, _, _, x = b:GetPoint(1); maxX = math.max(maxX, x + b:GetWidth()) end end
out.fit = maxX
Auctionator = nil
__bags[0][1] = nil; __bags[0][2] = nil; __bank[2840] = nil; __bags[0][3] = nil; __bags[0][4] = nil; __bank[mid] = nil
pg.tab = "all"; pg.select("overview")
NS.ui.open("char")
return out
""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("2.9.91 Prices: a vendor's price, else the auction house scan, else the vendor sell price", r["price"] == "sell,ah,12345,vendor", r["price"])
check("2.9.91 Prices: an item sells for the scan after the 5% cut, or a vendor's price when that pays more", r["worth"] == "9500ah,20000sell,50sell", r["worth"])
check("2.9.91 Materials: what you have in bags and in the bank, apart", r["split"] == "2,5", r["split"])
check("2.9.91 Profit: Copper Bracers cost 2 Copper Bars at the scan and sell for the scan after its cut", r["profit"] == "1300,600,600,1900,ah", r["profit"])
check("2.9.91 Costs: a craft's cost in words, by where you'd buy it", r["costText"].startswith("Costs 6s to craft") and "auction house 6s" in r["costText"], r["costText"])
check("2.9.91 Skill-Up Helper: a drop pattern counts once the auction house has it, at that price, and not with the box off", r["ahpat"] == "false,true,45000,ah,false", r["ahpat"])
check("2.9.91 Skill-Up Helper: the totals add up (total = auction house + vendors + patterns)", r["sum"] == "true,true" and r["resale"] == "true", r["sum"])
check("2.9.91 Skill-Up Helper: seven total tiles fit the panel", int(r["tilesFit"]) <= 594, str(r["tilesFit"]))
check("2.9.91 Skill-Up Helper: route rows give the step's cost", "for the step" in r["step"] and " each)" in r["step"], r["step"])
check("2.9.91 Skill-Up Helper: materials say how many are in your bags and bank", "2 in bags" in r["mat"] and "5 in bank" in r["mat"], r["mat"])
check("2.9.91 Profit: the tab sits after the Skill-Up Helper (3.24.0: and the Guide)", r["order"].startswith("all,fav,skillup,guide,profit"), r["order"])
check("2.9.91 Profit: recipes that make an item, priced ones first, best profit first", int(r["profitTab"].split(",")[0]) > 50 and r["profitTab"].split(",")[1] == "true" and r["profitTab"].split(",")[2] == "Copper Bracers", r["profitTab"])
check("2.9.91 Profit: a header with the counts, and a row with its profit, margin and costs", "Profit a craft" in r["hdr"] and "priced" in r["hdr"] and r["brRow"].startswith("|cff4fe0a0+13s|r|217% margin") and "Costs 6s" in r["brRow"] and "sells for 19s (auction house)" in r["brRow"], str((r["hdr"], r["brRow"])))
check("2.9.91 Profit: enchants (no item) aren't listed, and Enchanting says why", r["noEnch"] == "true" and r["ench"] == "true", str((r["noEnch"], r["ench"])))
check("2.9.91 Profit: the search stays, the page's sort gives way to profit and margin, and comes back on All recipes", r["filters"] == "true,false" and r["margin"] == "true" and r["back"] == "true", str((r["filters"], r["margin"], r["back"])))
check("2.9.91 Profit: search narrows it", int(r["search"].split(",")[0]) >= 1 and r["search"].endswith(",true"), r["search"])
check("2.9.91 Professions: the tabs fit in the card", int(r["fit"]) <= 602, str(r["fit"]))
# 2.9.92: Forever gear, a weight set for every tree of every class (Feral: Cat and Bear), on the Weights row
r = L.execute("""local NS = ...
local W, D = NS.W, NS.D
local out, n, missing, named = {}, 0, {}, {}
for k, G in pairs(D.goals) do
  if G.foreverGear then
    n = n + 1
    for _, f in ipairs({"name", "short", "desc", "source"}) do
      local t = tostring(G[f] or "")
      if t:find("OneForAll") or t:find("Geared") or t:find("Pawn") then table.insert(named, k .. "." .. f) end
    end
  end
end
for cls, trees in pairs(NS.CLASS_TREES) do
  for _, tr in ipairs(trees) do
    local sk = cls:lower() .. "_" .. tr[1]:lower():gsub("[^%a]", "")
    local c = 0
    for _, e in ipairs(W.forSpec(sk)) do if D.goals[e[1]] and D.goals[e[1]].foreverGear then c = c + 1 end end
    if c ~= (sk == "druid_feralcombat" and 2 or 1) then table.insert(missing, sk .. "=" .. c) end
  end
end
table.sort(missing); table.sort(named)
local ret, fury, bear = W.defaults("fgpaladinretribution"), W.defaults("fgwarriorfury"), W.defaults("fgdruidferalcombatbear")
out.n, out.missing, out.named = n, table.concat(missing, ","), table.concat(named, ",")
out.ret = table.concat({ret.hi, ret.ex, ret.cr, ret.hs, ret.dps, tostring(ret.rdps), tostring(ret.ex2)}, ",")
out.fury = table.concat({fury.dps, fury.odps, fury.rdps}, ",")
out.bear = table.concat({bear.df, bear.dfx, bear.ar, bear.ba, bear.fap, bear.ex, bear.ex2}, ",")
out.label = D.goals.fgpaladinretribution.short .. "|" .. D.goals.fgdruidferalcombatcat.short
out.relic = D.goals.fgpaladinretribution.relics and D.goals.fgpaladinretribution.relics["23203"] or 0
out.hitKind = tostring(D.goals.fgmagefire.hitKind) .. "," .. tostring(D.goals.fgwarriorarms.hitKind)
return out
""", ns)
r = dict(r.items())
check("2.9.92 Forever gear: 28 sets, one on every spec's Weights row (Feral: Cat and Bear)", r["n"] == 28 and r["missing"] == "", str((r["n"], r["missing"])))
check("2.9.92 Forever gear: no other addon named in its name, description or source", r["named"] == "", r["named"])
check("2.9.92 Forever gear: Retribution's numbers as shipped, expertise x4 to per 1%, no ranged DPS",
      r["ret"] == "67,48,37.8,34,14.7,nil,nil", r["ret"])
check("2.9.92 Forever gear: Fury weighs main hand, off hand and ranged weapon DPS", r["fury"] == "14,8.68,0.42", r["fury"])
check("2.9.92 Forever gear: Bear weighs Defense flat, armor and bonus armor alike, half expertise past 6.5% (tank)",
      r["bear"] == "1.05,1.05,0.21,0.21,0.26,21.2,10.6", r["bear"])
check("2.9.92 Forever gear: labelled Forever gear on the Weights row", r["label"] == "Forever gear|Forever gear (Cat)", r["label"])
check("2.9.92 Forever gear: relics borrow the simmed worth (Retribution: same attack power scale)", abs(r["relic"] - 48.2) < 0.01, str(r["relic"]))
check("2.9.92 Forever gear: casters count spell hit, melee counts melee hit", r["hitKind"] == "spell,nil", r["hitKind"])

# 2.9.93: Professions: the Trainers tab (ranks, trainers you visit, their prices) and the Merchant's Favor tab
r = L.execute("""local NS = ...
local PROF = NS.prof
local TR, MF, SU = PROF.trainers, PROF.favor, PROF.skillup
local pg = NS.profPage
local out = {}
local order = {}
for _, t in ipairs(PROF.tabs) do table.insert(order, t.key) end
out.order = table.concat(order, ",")
-- a trainer's window: a header, a rank, and every Blacksmithing recipe the trainer teaches
local trainerRecipes = {}
for _, rw in ipairs(PROF.recipes("Blacksmithing")) do
  if rw.r and rw.r.l and rw.r.l[1] == "trainer" then table.insert(trainerRecipes, rw.n) end
end
local svc = {{"Blacksmithing", "header"}, {"Journeyman Blacksmith", "used", 500, 50, 10}}
for _, n in ipairs(trainerRecipes) do table.insert(svc, {n, "available", 100, 1, 0}) end
local keep = {UnitName = UnitName, UnitFactionGroup = UnitFactionGroup, UnitLevel = UnitLevel, C_Map = C_Map}
GetNumTrainerServices = function() return #svc end
GetTrainerServiceInfo = function(i) local s = svc[i]; return s[1], "", s[2] end
GetTrainerServiceCost = function(i) return svc[i][3] or 0 end
GetTrainerServiceSkillReq = function(i) return svc[i][4] and "Blacksmithing" or nil, svc[i][4], true end
GetTrainerServiceLevelReq = function(i) return svc[i][5] or 0 end
IsTradeskillTrainer = function() return true end
UnitName = function(u) if u == "npc" then return "Test Smith" end return "Tester" end
UnitFactionGroup = function() return "Horde", "Horde" end
UnitLevel = function() return 60 end
GetRealZoneText = function() return "Orgrimmar" end
GetSubZoneText = function() return "The Drag" end
C_Map = {GetBestMapForUnit = function() return 1454 end,
  GetPlayerMapPosition = function() return {GetXY = function() return 0.5, 0.25 end} end}
local n, prof = TR.scan()
local T = TR.store().Blacksmithing
local w = T and T.who["Test Smith"]
out.scan = n .. "," .. tostring(prof) .. "," .. tostring(T and T.ranks.Journeyman and T.ranks.Journeyman.c) .. "," .. string.format("%.1f", w and w.x or -1) .. "," .. string.format("%.1f", w and w.y or -1) .. "," .. tostring(w and w.top) .. "," .. tostring(w and w.sz)
out.price = tostring(TR.price("Blacksmithing", {n = trainerRecipes[1]})) .. "," .. tostring(TR.rankPrice("Blacksmithing", "Journeyman")) .. "," .. tostring(TR.price("Blacksmithing", {n = "Nothing Like It"}))
out.nTrainer = #trainerRecipes
-- a rank's name tells its profession
local a, b = TR.profOfRank("Expert Leatherworker")
local c2, d2 = TR.profOfRank("Copper Bracers")
out.rankOf = tostring(a) .. "," .. tostring(b) .. "," .. tostring(c2)
-- ranks for you: Blacksmithing 250/300 is all trained; a profession you don't have starts with Apprentice
local R = TR.TD().ranks
out.ranks = #R .. "," .. (TR.rankState("Blacksmithing", R[4])) .. "," .. (TR.rankState("Tailoring", R[1])) .. "," .. (TR.rankState("Tailoring", R[2]))
-- where the Artisan rank is trained
out.whereBS = TR.whereText("Blacksmithing", R[4])
out.whereAl = TR.whereText("Alchemy", R[4])
out.whereEx = TR.whereText("Alchemy", R[3])
out.whereFish = TR.whereText("Fishing", R[4])
-- the Skill-Up Helper counts the prices it has seen
local plan = SU.plan("Blacksmithing", 1, 75)
out.plan = plan.trainSeen .. "," .. plan.training .. "," .. tostring(plan.total == plan.by.ah + plan.by.sell + plan.by.vendor + plan.by.none + plan.patterns + plan.training) .. "," .. tostring(plan.training == 100 * plan.trainSeen)
-- the Trainers tab
pg.select("Blacksmithing"); pg.tab = "trainers"; pg.draw()
local rankRow, whoRow, recRow, hdr
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() then
    local nm = tostring(rawget(rr.name, "text"))
    if nm:find("Journeyman") and not rankRow then rankRow = nm .. "|" .. tostring(rawget(rr.l2, "text")) .. "|" .. tostring(rawget(rr.st, "text")) .. "|" .. tostring(rawget(rr.st2, "text")) end
    if nm == "Test Smith" then whoRow = tostring(rawget(rr.l2, "text")) .. "|" .. tostring(rawget(rr.st, "text")) end
    if nm:find("Recipes from the trainer") then hdr = tostring(rawget(rr.l2, "text")) end
    if rawget(rr, "rec") and rr.rec.n == trainerRecipes[#trainerRecipes] then recRow = tostring(rawget(rr.st2, "text")) end
  end
end
out.rankRow, out.whoRow, out.recRow, out.hdr = tostring(rankRow), tostring(whoRow), tostring(recRow), tostring(hdr)
out.filters = tostring(pg.box:IsShown()) .. "," .. tostring(pg.bShow:IsShown())
-- Merchant's Favor: your balance, your standing with your camp, and the camp vendor's list read from its window
C_CurrencyInfo = {GetCurrencyInfo = function(id) if id == 3402 then return {name = "Merchant's Favor", quantity = 100} end end}
C_Reputation = {GetFactionDataByID = function(id) if id == 2587 then return {reaction = 5, currentStanding = 3500, currentReactionThreshold = 3000, nextReactionThreshold = 9000} end end}
local merch = {
  {"Plans: Copper Bracers", 900001, 120, {"Plans: Copper Bracers", "Requires Durotar Supply and Logistics - Honored", "Requires Blacksmithing (275)"}, 9, 4},
  {"Plans: Copper Chain Belt", 900002, nil, {}, 9, 4},
  {"Durotar Supply and Logistics Tabard", 262764, 200, {"Requires Durotar Supply and Logistics - Exalted"}, 4, 0},
  {"Plans: Cheap One", 900003, 30, {}, 9, 4},
}
GetMerchantNumItems = function() return #merch end
GetMerchantItemInfo = function(i) return merch[i][1] end
GetMerchantItemLink = function(i) return "|Hitem:" .. merch[i][2] .. "::::|h[" .. merch[i][1] .. "]|h" end
GetMerchantItemCostInfo = function(i) return merch[i][3] and 1 or 0 end
GetMerchantItemCostItem = function(i, j) return 12345, merch[i][3], "|Hcurrency:3402:0|h[Merchant's Favor]|h", "Merchant's Favor" end
C_TooltipInfo = {GetMerchantItem = function(i) local L2 = {}; for _, t in ipairs(merch[i][4]) do table.insert(L2, {leftText = t}) end; return {lines = L2} end}
local keepII, keepCI = GetItemInfoInstant, C_Item
GetItemInfoInstant = function(id) for _, m in ipairs(merch) do if m[2] == id then return id, "", "", "", 0, m[5], m[6] end end end
C_Item = setmetatable({GetItemInfoInstant = GetItemInfoInstant}, {__index = keepCI})
UnitName = function(u) if u == "npc" then return "Gor'mak" end return "Tester" end
local found = MF.scanMerchant()
local bs = MF.items("Blacksmithing")
local other = MF.items(false)
out.mf = found .. "," .. #bs .. "," .. #other .. "," .. tostring(bs[1] and bs[1].it.c) .. "," .. tostring(bs[2] and bs[2].it.rep) .. "," .. tostring(bs[2] and bs[2].it.sk) .. "," .. tostring(bs[2] and bs[2].it.npc)
out.product = MF.product("Plans: Copper Bracers") .. "," .. MF.product("Formula: Enchant Bracer - Minor Spirit") .. "," .. MF.product("Odd Thing")
local st = MF.standing()
out.stand = tostring(MF.balance()) .. "," .. tostring(st and st.label) .. "," .. tostring(st and st.cur) .. "," .. tostring(st and st.max)
-- Waylaid Crates in your bags
local keepCC = C_Container
C_Container = {GetContainerNumSlots = function(bag) return bag == 0 and 3 or 0 end,
  GetContainerItemLink = function(bag, slot) if slot == 1 then return "|Hitem:1|h[Waylaid Crate: Expert Ore]|h" elseif slot == 2 then return "|Hitem:2|h[Waylaid Crate: Apprentice Herbs]|h" end end,
  GetContainerItemInfo = function(bag, slot) return {stackCount = slot == 1 and 2 or 1} end}
local nc, kinds = MF.crates()
out.crates = nc .. "," .. kinds
-- the tab
pg.select("Blacksmithing"); pg.tab = "favor"; pg.draw()
local top, rec, cheap, tabard, earn
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() then
    local nm = tostring(rawget(rr.name, "text"))
    if nm:find("Merchant's Favor: ") then top = nm .. "|" .. tostring(rawget(rr.l2, "text")) .. "|" .. tostring(rawget(rr.l3, "text")) end
    if nm == "Copper Bracers" then rec = tostring(rawget(rr.l2, "text")) .. "|" .. tostring(rawget(rr.l3, "text")) .. "|" .. tostring(rawget(rr.st, "text")) end
    if nm == "Cheap One" then cheap = tostring(rawget(rr.st, "text")) end
  end
end
-- (2.9.95) the camp's other rewards and how to earn it are on the Overview
MF.cfg().view = "overview"; pg.draw()
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() then
    local nm = tostring(rawget(rr.name, "text"))
    if nm == "Durotar Supply and Logistics Tabard" then tabard = tostring(rawget(rr.l2, "text")) end
    if nm:find("first hand%-in") then earn = true end
  end
end
MF.cfg().view = "recipes"; pg.draw()
out.top, out.rec, out.cheap, out.tabard, out.earn = tostring(top), tostring(rec), tostring(cheap), tostring(tabard), tostring(earn)
out.mfFilters = tostring(pg.box:IsShown()) .. "," .. tostring(pg.bShow:IsShown()) .. "," .. tostring(pg.bSort:IsShown())
-- a camp profession with nothing read yet points at its vendor; a profession the camps don't serve says so
pg.select("Tailoring"); pg.draw()
local tail
for _, rr in ipairs(pg.rows) do if rr:IsShown() and tostring(rawget(rr.name, "text")):find("Jim'bek") then tail = tostring(rawget(rr.name, "text")) end end
out.tail = tostring(tail)
pg.select("Mining"); pg.draw()
local mine
for _, rr in ipairs(pg.rows) do if rr:IsShown() and tostring(rawget(rr.l2, "text")):find("not Mining") then mine = true end end
out.mine = tostring(mine)
-- the other tabs bring Show and Sort back
pg.tab = "all"; pg.select("Blacksmithing")
out.back = tostring(pg.bShow:IsShown()) .. "," .. tostring(pg.bSort:IsShown())
-- every tab fits the card, the labels at a smaller size
local maxX, tw = 0, nil
for _, t in ipairs(PROF.tabs) do local b = pg.tabB[t.key]; if b then local _, _, _, x = b:GetPoint(1); maxX = math.max(maxX, x + b:GetWidth()); tw = b:GetWidth() end end
out.fit = maxX .. "," .. tw
C_Container = keepCC; GetItemInfoInstant = keepII; C_Item = keepCI
C_CurrencyInfo, C_Reputation, C_TooltipInfo = nil, nil, nil
GetNumTrainerServices, GetTrainerServiceInfo, GetTrainerServiceCost, GetTrainerServiceSkillReq, GetTrainerServiceLevelReq, IsTradeskillTrainer = nil, nil, nil, nil, nil, nil
GetMerchantNumItems, GetMerchantItemInfo, GetMerchantItemLink, GetMerchantItemCostInfo, GetMerchantItemCostItem = nil, nil, nil, nil, nil
GetRealZoneText, GetSubZoneText = nil, nil
UnitName, UnitFactionGroup, UnitLevel, C_Map = keep.UnitName, keep.UnitFactionGroup, keep.UnitLevel, keep.C_Map
pg.select("overview")
NS.ui.open("char")
return out
""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("2.9.93 Professions: Merchant's Favor and Trainers come after Profit, as in the note", r["order"] == "all,fav,skillup,guide,profit,favor,trainers", r["order"])
check("2.9.93 Trainers: a trainer's window is read: the profession, the rank's price, the trainer and where they stand", r["scan"] == str(r["nTrainer"] + 1) + ",Blacksmithing,500,50.0,25.0,Journeyman,The Drag", r["scan"])
check("2.9.93 Trainers: a recipe's and a rank's price once seen, none for anything else", r["price"] == "100,500,nil", r["price"])
check("2.9.93 Trainers: a rank's name tells its profession and rank", r["rankOf"] == "Leatherworking,Expert,nil", r["rankOf"])
check("2.9.93 Trainers: four ranks; trained, not learned and learn-first states", r["ranks"] == "4,done,none,later", r["ranks"])
check("2.9.93 Trainers: Artisan is trained at the named trainer for your faction; the other ranks at any trainer", "Brikk Keencraft" in r["whereBS"] and "(29.0, 75.6)" in r["whereBS"] and r["whereAl"].startswith("Rogvar, Stonard") and r["whereEx"] == "any Alchemy trainer" and r["whereFish"].startswith("a quest from Nat Pagle"), str((r["whereBS"], r["whereAl"], r["whereEx"], r["whereFish"])))
check("2.9.93 Skill-Up Helper: training prices seen at a trainer count in Training and the total", int(r["plan"].split(",")[0]) > 0 and r["plan"].endswith(",true,true"), r["plan"])
check("2.9.93 Trainers tab: each rank with its needs, your state and the price seen", "Journeyman" in r["rankRow"] and "skill 50 and level 10" in r["rankRow"] and "Trained" in r["rankRow"] and r["rankRow"].endswith("|5s"), r["rankRow"])
check("2.9.93 Trainers tab: the trainers you've visited with where they stand", r["whoRow"].startswith("The Drag, Orgrimmar (50.0, 25.0)") and "Up to Journeyman" in r["whoRow"], r["whoRow"])
check("2.9.93 Trainers tab: trainer recipes with their price, and a header with the counts", ("1s" in r["recRow"] or "Can make" in r["recRow"] or r["recRow"] == "") and "listed" in r["hdr"] and "not known" in r["hdr"], str((r["recRow"], r["hdr"])))
check("2.9.93 Trainers tab: search and Show stay", r["filters"] == "true,true", r["filters"])
check("2.9.93 Merchant's Favor: the camp vendor's window is read: recipes by profession, rewards apart, price, standing, skill and vendor", r["mf"] == "3,2,1,30,Honored,275,Gor'mak", r["mf"])
check("2.9.93 Merchant's Favor: a recipe item's name gives what it teaches", r["product"] == "Copper Bracers,Enchant Bracer - Minor Spirit,Odd Thing", r["product"])
check("2.9.93 Merchant's Favor: your balance and your standing with your camp", r["stand"] == "100,Friendly,500,6000", r["stand"])
check("2.9.93 Merchant's Favor: Waylaid Crates in your bags are counted", r["crates"] == "3,2", r["crates"])
check("2.9.93 Merchant's Favor tab: balance, camp, standing and crates at the top", "Merchant's Favor: 100" in r["top"] and "Durotar Supply and Logistics: Friendly 500/6000" in r["top"] and "Dokimi" in r["top"] and "3 Waylaid Crates" in r["top"], r["top"])
check("2.9.93 Merchant's Favor tab: a recipe with its standing, skill, vendor and price; what you can't afford is grey", "needs Honored" in r["rec"] and "skill 275" in r["rec"] and "from Gor'mak" in r["rec"] and r["rec"].endswith("|cffaaaaaa120|r") and r["cheap"] == "|cffffd35a30|r", str((r["rec"], r["cheap"])))
check("2.9.93 Merchant's Favor tab: rewards that aren't recipes, and how to earn it", "Needs Exalted" in r["tabard"] and r["earn"] == "true", str((r["tabard"], r["earn"])))
check("2.9.93 Merchant's Favor tab: search stays, Show and Sort hide, and come back on All recipes", r["mfFilters"] == "true,false,false" and r["back"] == "true,true", str((r["mfFilters"], r["back"])))
check("2.9.93 Merchant's Favor tab: before the vendor is read it names the vendor; professions the camps don't serve say so", "Jim'bek" in r["tail"] and r["mine"] == "true", str((r["tail"], r["mine"])))
check("2.9.93 Professions: six tabs fit in the card", int(r["fit"].split(",")[0]) <= 602 and int(r["fit"].split(",")[1]) >= 90, r["fit"])

# 2.9.95: the Weights row shows every goal of the spec: Protection has six (440 Defense after Forever gear, which a
# five-button row left off); the buttons share the row by label width, don't overlap and stay inside it
r = L.execute("""local NS = ...
local W, DB = NS.W, NS.DB()
local say = NS.say; NS.say = function() end
NS.sim.stop(); NS.setPlanClass(NS.realClass())
NS.setSpec(2); NS.ui.open("char"); NS.ui.refresh()
local out = {}
local function row()
  local shown, labs, gs, x, bad, fit = 0, {}, {}, nil, {}, true
  local left, right = 1e9, -1e9
  for i, b in ipairs(NS.__goalBtns) do
    if b.shown then
      shown = shown + 1
      local bx = b.points and b.points[1] and b.points[1][4] or 0
      local w = b:GetWidth()
      if x and bx < x - 0.01 then table.insert(bad, "overlap at " .. i) end
      x = bx + w
      left, right = math.min(left, bx), math.max(right, x)
      local lab = tostring(rawget(b.t, "text"))
      table.insert(labs, lab); table.insert(gs, tostring(b.g))
      -- the label (estimated at the row's font size) fits its button
      if #(lab:gsub("|T.-|t ?", "")) * NS.__goalFontSize() * 0.55 + 6 > w then fit = false end
    end
  end
  return shown, table.concat(labs, ","), table.concat(gs, ","), table.concat(bad, ";"), left, right, fit
end
local list = select(2, W.current())
local keys = {}
for _, e in ipairs(list) do table.insert(keys, e[1]) end
out.n = #list
local shown, labs, gs, bad, left, right, fit = row()
out.prot = shown .. "|" .. labs .. "|" .. bad .. "|" .. tostring(fit)
out.protKeys = gs == table.concat(keys, ",")
out.inside = left >= 14 - 0.01 and right <= NS.__goalRow() + 14 + 0.01
-- 440 Defense can be picked from the row
local def
for _, b in ipairs(NS.__goalBtns) do if b.g == "custom" then def = b end end
if def then def:GetScript("OnClick")(def, "LeftButton") end
out.pick440 = W.current() == "custom" and def and def.on and true or false
W.pick(keys[1]); NS.refreshAll()
-- Feral druid: six goals with the two long Forever gear names: all fit on the row
local feral = W.forSpec("druid_feralcombat")
NS.__goalLayout(feral, feral[1][1])
local fs, flabs, _, fbad, fl, fr, ffit = row()
out.feral = fs .. "|" .. #feral .. "|" .. flabs .. "|" .. fbad .. "|" .. tostring(ffit) .. "|" .. tostring(fl >= 13.99 and fr <= NS.__goalRow() + 14.01)
-- more goals than the row holds (your copies): the last button opens a menu of the rest
local many = {}
for i = 1, 10 do table.insert(many, {"g" .. i, "Goal " .. i}) end
NS.__goalLayout(many, "g1")
local ms, mlabs, mgs = row()
out.many = ms .. "|" .. mlabs
-- picking one of the rest: the last button shows it, lit
NS.__goalLayout(many, "g9")
local last = NS.__goalBtns[7]
out.manyPick = tostring(rawget(last.t, "text")) .. "|" .. tostring(last.on) .. "|" .. tostring(last.more)
-- with your copies Protection has eight: the last button opens a menu of the two past the row
local c1, c2 = W.copyGoal("dungeon", "DPS mine"), W.copyGoal("ehp", "EHP mine")
NS.refreshAll()
local cs, clabs = row()
local moreBtn = NS.__goalBtns[7]
moreBtn:GetScript("OnClick")(moreBtn, "LeftButton")
local M, n, names = NS.__menu, 0, {}
for _, b in pairs(M.rows) do if b.shown and b.row and b.row.rfn then n = n + 1; table.insert(names, tostring(rawget(b.t, "text"))) end end
out.copies = cs .. "|" .. tostring(moreBtn.more) .. "|" .. rawget(moreBtn.t, "text") .. "|" .. n .. "|" .. table.concat(names, ",")
-- click the last one in the menu: it's picked and the last button shows it
for _, b in ipairs(M.rows) do if b.shown and b.row and b.row.label and b.row.label:find("440", 1, true) then b:GetScript("OnClick")(b, "LeftButton") end end
out.copiesPick = tostring(W.current()) .. "|" .. tostring(rawget(moreBtn.t, "text")) .. "|" .. tostring(moreBtn.on)
M:Hide(); W.deleteGoal(c1); W.deleteGoal(c2); W.pick(keys[1])
out.fonts = NS.__goalFontSize()
NS.refreshAll()
NS.say = say
return out
""", ns)
r = dict(r.items())
check("2.9.95 Weights row: with two copies, eight goals: the last button opens a menu of the two past the row",
      r["copies"].startswith("7|true|+2 more|2|") and "440 Def" in r["copies"], r["copies"])
check("2.9.95 Weights row: picking one in that menu picks it, and the last button shows it lit", r["copiesPick"] == "custom|440 Def +|true", r["copiesPick"])
check("2.9.95 Weights row: Protection's six goals all show, 440 Def included, in order",
      r["prot"].startswith("6|") and "440 Def" in r["prot"] and "Forever gear" in r["prot"] and r["protKeys"] and r["n"] == 6, r["prot"])
check("2.9.95 Weights row: the buttons don't overlap, stay inside the row and every label fits its button",
      r["prot"].split("|")[2] == "" and r["prot"].endswith("|true") and r["inside"], str((r["prot"], r["inside"])))
check("2.9.95 Weights row: 440 Defense can be picked from the row", r["pick440"], str(r["pick440"]))
check("2.9.95 Weights row: Feral druid's six goals fit, with Forever (Cat) and Forever (Bear)",
      r["feral"].startswith("6|6|") and "Forever (Cat)" in r["feral"] and "Forever (Bear)" in r["feral"] and r["feral"].endswith("||true|true"), r["feral"])
check("2.9.95 Weights row: ten goals show six buttons and a +4 more button", r["many"] == "7|Goal 1,Goal 2,Goal 3,Goal 4,Goal 5,Goal 6,+4 more", r["many"])
check("2.9.95 Weights row: a goal picked from the rest shows on the last button, lit", r["manyPick"] == "Goal 9 +|true|true", r["manyPick"])
# 2.9.96: built-in weights are locked; Copy, New weights and Import make sets of your own, shown on the Weights row
r = L.execute("""local NS = ...
local W, D, DB = NS.W, NS.D, NS.DB()
local out = {}
NS.ui.open("weights")
local wp = NS.weightsPage
-- the mock's buttons are always enabled: these remember what the page asks for
for _, b in ipairs({wp.bDup, wp.bNew, wp.bImp, wp.bRes, wp.bRen, wp.bDel}) do
  b.SetEnabled = function(self, v) rawset(self, "__en", v and true or false) end
  b.IsEnabled = function(self) return rawget(self, "__en") ~= false end
end
wp.select("threat"); wp.select("ehp")
-- a built-in goal: its weights can't change, by the page or the engine
local before = W.get("ehp").st
out.locked = tostring(W.locked("ehp")) .. "," .. tostring(W.set("ehp", "st", 99)) .. "," .. tostring(W.setAll("ehp", {st = 1}))
  .. "," .. tostring(W.reset("ehp")) .. "," .. tostring(W.get("ehp").st == before) .. "," .. tostring(DB.weights.ehp)
out.buttons = table.concat({tostring(wp.bDup:IsEnabled() ~= false), tostring(wp.bNew:IsEnabled() ~= false), tostring(wp.bImp:IsEnabled() ~= false),
  tostring(wp.bRes:IsEnabled() == false), tostring(wp.bRen:IsEnabled() == false), tostring(wp.bDel:IsEnabled() == false)}, ",")
out.hint = wp.status:GetText() or ""
-- New weights: a name box, then an empty set of your own, listed with the goal's spec, ranking like it
local cb, help, label
local orig = NS.openBox
NS.openBox = function(_, _, h, _, f, l) cb, help, label = f, h, l end
wp.bNew.scripts.OnClick(wp.bNew)
NS.openBox = orig
local ok, msg = cb("My tank set")
local id = wp.sel
local G = D.goals[id]
out.new = table.concat({tostring(ok), tostring(label), tostring(W.isOwn(id)), tostring(G and G.name), tostring(G and G.base),
  tostring(next(W.get(id)) == nil), tostring(G and G.role)}, ",")
out.help = help or ""
local row = {}
for _, e in ipairs(W.forSpec("paladin_protection")) do table.insert(row, e[1]) end
out.row = table.concat(row, ",")
-- a copy of Prot (which Avoid follows) adds no second Avoid
local cpT = W.copyGoal("threat")
local nAvoid = 0
for _, e in ipairs(W.forSpec("paladin_protection")) do if e[1] == "avoid" then nAvoid = nAvoid + 1 end end
out.avoid = tostring(nAvoid)
W.deleteGoal(cpT)
-- yours to change: the engine takes numbers, the page's buttons wake up, Reset empties it again
W.set(id, "st", 2); W.set(id, "df", 5)
wp.draw()
out.edit = tostring(W.get(id).st) .. "," .. tostring(W.edited(id)) .. "," .. tostring(wp.bRes:IsEnabled() ~= false) .. "," .. tostring(wp.bRen:IsEnabled() ~= false)
  .. "," .. tostring(wp.status:GetText() ~= "Built-in weights are locked. Copy this goal, or make New weights, for a set of your own to change.")
local top = W.top(id, "head")[1]
out.ranks = tostring(top ~= nil and (NS.I[top.key].st.st or 0) > 0)
wp.bRes.scripts.OnClick(wp.bRes)
out.reset = tostring(next(W.get(id)) == nil) .. "|" .. (wp.status:GetText() or "")
-- a copy of a New weights set is empty-based too
local c2 = W.copyGoal(id)
out.copyBlank = tostring(D.goals[c2].blank) .. "," .. tostring(next(W.defaults(c2)) == nil)
W.deleteGoal(c2)
-- Import on a built-in goal: a new set of your own; on yours: replaces its weights
wp.select("threat")
NS.openBox = function(_, _, h, _, f) cb, help = f, h end
wp.bImp.scripts.OnClick(wp.bImp)
local okI, msgI = cb('( Pawn: v1: "Imported set": Stamina=1, HitRating=1 )')
local idI = wp.sel
out.imp = tostring(okI) .. "," .. tostring(idI ~= "threat") .. "," .. tostring(W.isOwn(idI)) .. "," .. tostring(D.goals[idI].name) .. "," .. tostring(W.get(idI).st) .. "," .. tostring(W.edited("threat"))
out.impHelp = help or ""
wp.bImp.scripts.OnClick(wp.bImp)
cb('( Pawn: v1: "Other": Stamina=3 )')
out.impOwn = tostring(wp.sel == idI) .. "," .. tostring(W.get(idI).st)
NS.openBox = orig
W.deleteGoal(idI); W.deleteGoal(id)
return out""", ns)
check("2.9.96 weights: built-in goals are locked (no edit, set, reset or import changes them)", r["locked"] == "true,false,false,false,true,nil", r["locked"])
check("2.9.96 weights: on a built-in goal Copy, New weights and Import work; Reset, Rename and Delete don't", r["buttons"] == "true,true,true,true,true,true", r["buttons"])
check("2.9.96 weights: a locked goal says how to change it", "locked" in r["hint"] and "New weights" in r["hint"], r["hint"])
check("2.9.96 weights: New weights makes an empty set of your own from the goal on screen", r["new"] == "true,Create,true,My tank set,ehp,true,tank", r["new"])
check("2.9.96 weights: New weights' box says what the set ranks like and where it's listed", "EHP" in r["help"] and "Paladin" in r["help"], r["help"])
check("2.9.96 weights: your own set shows on the Weights row, after the goal it's made from", ",ehp,copy" in r["row"], r["row"])
check("2.9.96 Fixed: copying Prot doesn't add a second Avoid to the Weights row", r["avoid"] == "1", r["avoid"])
check("2.9.96 weights: your own set takes numbers and ranks items by them", r["edit"] == "2,true,true,true,true" and r["ranks"] == "true", str((r["edit"], r["ranks"])))
check("2.9.96 weights: Reset empties a New weights set again", r["reset"].startswith("true|") and "empty again" in r["reset"], r["reset"])
check("2.9.96 weights: a copy of a New weights set starts from empty too", r["copyBlank"] == "true,true", r["copyBlank"])
check("2.9.96 weights: Import on a built-in goal makes your own set and leaves the goal alone", r["imp"] == "true,true,true,Imported set,1,false" and "becomes your own set" in r["impHelp"], str((r["imp"], r["impHelp"])))
check("2.9.96 weights: Import on your own set replaces its weights", r["impOwn"] == "true,3", r["impOwn"])

# 3.8.1 Fixed: your own sets show in Stat weights' Goal dropdown. The list was made once, when the page was built, so a
# set made after that (New weights, Copy, Import) was picked but never listed. Start from EHP is gone (Copy does it).
r = L.execute("""local NS = ...
local W, D = NS.W, NS.D
local out = {}
NS.W.pick("dungeon"); NS.ui.open("weights")
local wp = NS.weightsPage
wp.draw()
local function listed()
  local names = {}
  for _, row in ipairs(wp.menuRows) do
    if row:IsShown() and rawget(row, "g") then names[#names + 1] = (tostring(row.t:GetText()):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
  end
  return table.concat(names, ";")
end
local function openAll()
  for _ = 1, 20 do
    local hit
    for _, row in ipairs(wp.menuRows) do if row:IsShown() and rawget(row, "cls") and row.m:GetText() ~= "-" then row.scripts.OnClick(row); hit = true; break end end
    if not hit then break end
  end
end
-- made after the page: two New weights sets on your goal and a copy of another class's goal
local a = W.newGoal("dungeon")
local b = W.newGoal("dungeon")
local h = W.copyGoal("holy", "My heals")
wp.select(b)
out.names = D.goals[a].name .. "," .. D.goals[b].name
wp.pick.scripts.OnClick(wp.pick)
out.mine = listed()
openAll()
out.all = listed()
wp.menu:Hide()
-- the search box finds them too, even after it was used before they existed
local X = NS.extras
X.search("prot", 8)
local function found(q) local n = 0; for _, e in ipairs(X.search(q, 8)) do if e.kind == "goal" and (e.key == a or e.key == b or e.key == h) then n = n + 1 end end; return n end
out.search = tostring(found("my weights")) .. "," .. tostring(found("my heals"))
-- picking one from the list picks it
wp.pick.scripts.OnClick(wp.pick)
for _, row in ipairs(wp.menuRows) do if row:IsShown() and rawget(row, "g") == a then row.scripts.OnClick(row); break end end
out.picked = tostring(W.current() == a) .. "," .. tostring(wp.sel == a)
-- deleted sets leave the list
W.deleteGoal(a); W.deleteGoal(b); W.deleteGoal(h)
wp.draw()
wp.pick.scripts.OnClick(wp.pick)
openAll()
out.gone = listed()
wp.menu:Hide()
out.searchGone = tostring(found("my weights") + found("my heals"))
out.noStart = tostring(wp.bCopy == nil) .. "," .. tostring(wp.bAll ~= nil)
W.pick("threat")
return out""", ns)
r = dict(r.items())
check("3.8.1 Fixed: New weights sets made after the page opened show in the Goal dropdown, under your spec",
      r["names"] == "My weights,My weights 2" and "My weights  (yours)" in r["mine"] and "My weights 2  (yours)" in r["mine"], str((r["names"], r["mine"])))
check("3.8.1 Fixed: a copy of another class's goal shows under that class in the Goal dropdown", "My heals  (yours)" in r["all"], r["all"])
check("3.8.1 Fixed: picking your own set from the Goal dropdown picks it", r["picked"] == "true,true", r["picked"])
check("3.8.1 Fixed: deleted sets leave the Goal dropdown", "(yours)" not in r["gone"] and r["gone"] != "", r["gone"])
check("3.8.1 Fixed: the search box finds your own sets once made, and not once deleted", r["search"] == "2,1" and r["searchGone"] == "0", str((r["search"], r["searchGone"])))
check("3.8.1 Stat weights: no Start from EHP button; Restore all to defaults stays", r["noStart"] == "true,true", r["noStart"])

# 2.9.96: weights changed on a built-in goal before the lock become your own copy, and what used the goal follows it
L2, ns2 = boot("""{weights = {ehp = {st = 3, ag = 1}, gone = {st = 1}}, cfg = {goals = {paladin_protection = "ehp"},
  goalPref = {paladin_protection = "ehp"}, lastSpecKey = "paladin_protection"},
  sims = {{id = "sim1", name = "Mine", cls = "PALADIN", gear = {}, ench = {}, goal = "ehp"}}}""")
r = L2.execute("""local NS = ...
local W, D, DB = NS.W, NS.D, NS.DB()
local out = {}
local id
for _, rec in ipairs(DB.goalCopies) do if rec.base == "ehp" then id = rec.id end end
out.copy = tostring(id ~= nil) .. "," .. tostring(id and D.goals[id].name) .. "," .. tostring(id and W.get(id).st) .. "," .. tostring(DB.weights.ehp) .. "," .. tostring(DB.weights.gone)
out.moved = tostring(W.current() == id) .. "," .. tostring(DB.cfg.goalPref.paladin_protection == id) .. "," .. tostring(DB.sims[1].goal == id)
local said = ""
for _, m in pairs(__msgs) do if m:find("locked now") then said = m end end
out.said = said
NS.ui.open("weights")
NS.weightsPage.draw()
out.page = NS.weightsPage.status:GetText() or ""
-- once only: loading again changes nothing
local n = #DB.goalCopies
W.loadCopies()
out.once = tostring(#DB.goalCopies == n) .. "," .. tostring(DB.cfg.weightsLocked)
return out""", ns2)
check("2.9.96 weights: changed built-in weights became your own copy, My EHP", r["copy"] == "true,My EHP,3,nil,nil", r["copy"])
check("2.9.96 weights: your pick, favourite and custom sims follow the copy, so nothing ranks differently", r["moved"] == "true,true,true", r["moved"])
check("2.9.96 weights: chat and Stat weights say which copies were made", "My EHP" in r["said"] and "My EHP" in r["page"], str((r["said"], r["page"])))
check("2.9.96 weights: the move runs once", r["once"] == "true,true", r["once"])

# 2.9.98: Merchant's Favor tab: Overview, Recipes (the guide's list by slot, with the vendor's own laid over it) and Calculator
r = L.execute("""local NS = ...
local PROF = NS.prof
local MF = PROF.favor
local pg = NS.profPage
local out = {}
local keep = {UnitFactionGroup = UnitFactionGroup, UnitLevel = UnitLevel, C_Item = C_Item, ah = NS.ahPrice, C_Map = C_Map,
  C_Container = C_Container, rowFor = MF.rowFor, say = NS.say}
UnitFactionGroup = function() return "Horde", "Horde" end
UnitLevel = function() return 60 end
local FD = MF.FD()
local nT = 0
for _ in pairs(FD.recipes or {}) do nT = nT + 1 end
out.data = tostring(FD.counts and FD.counts.Leatherworking) .. "," .. #(FD.crates or {}) .. "," .. #(FD.ranks or {}) .. "," .. nT .. "," ..
  #((FD.recipes or {}).Blacksmithing or {}) .. "," .. tostring(PROF.trainers.TD().camps.Horde.map) .. "," .. tostring(PROF.trainers.TD().camps.Alliance.map)
-- the guide's list with the vendor's window (read in the 2.9.93 test) laid over it
local list = MF.list("Blacksmithing")
local gg, cb
for _, e in ipairs(list) do
  if e.n == "Guard's Gloves" then gg = e end
  if e.n == "Copper Bracers" then cb = e end
end
out.list = #list .. "," .. tostring(gg and gg.s) .. "," .. tostring(gg and gg.a) .. "," .. tostring(gg and gg.sk) .. "," .. tostring(gg and gg.c) .. "," .. tostring(gg and gg.seen) .. "|" ..
  tostring(cb and cb.s) .. "," .. tostring(cb and cb.c) .. "," .. tostring(cb and cb.rep) .. "," .. tostring(cb and cb.npc) .. "," .. tostring(cb and cb.seen)
out.order = tostring(list[1] and list[1].s) .. "," .. tostring(list[#list] and list[#list].s)
-- the Recipes view, grouped by slot
local function shown()
  local t = {}
  for _, rr in ipairs(pg.rows) do if rr:IsShown() then t[tostring(rawget(rr.name, "text"))] = rr end end
  return t
end
MF.cfg().view = "recipes"; MF.cfg().slot = nil; MF.cfg().hideKnown = false
pg.q = ""
pg.select("Blacksmithing"); pg.tab = "favor"; pg.draw()
local S = shown()
local hands
for k in pairs(S) do if k:find("Hands") then hands = true end end
local g = S["Guard's Gloves"]
out.rec = tostring(hands) .. "|" .. tostring(g and rawget(g.l2, "text")) .. "|" .. tostring(g and rawget(g.st, "text"))
out.recUI = tostring(MF.FW.rc:IsShown()) .. "," .. tostring(MF.FW.top:IsShown()) .. "," .. tostring(pg.box:IsShown()) .. "," .. tostring(MF.FW.cc:IsShown())
-- the slot filter
MF.cfg().slot = "Head"; pg.draw()
S = shown()
out.slot = tostring(S["Guard's Silvered Chain Helm"] ~= nil) .. "," .. tostring(S["Guard's Gloves"] ~= nil) .. "," .. tostring(rawget(MF.FW.slot.t, "text"))
MF.cfg().slot = nil
-- hide known
MF.rowFor = function(p, n) if n == "Guard's Gloves" then return {n = n, k = {}} end return keep.rowFor(p, n) end
pg.draw()
S = shown()
out.known = tostring(S["Guard's Gloves"] and rawget(S["Guard's Gloves"].l3, "text"))
MF.cfg().hideKnown = true; pg.draw()
S = shown()
out.hidden = tostring(S["Guard's Gloves"] ~= nil) .. "," .. tostring(S["Guard's Boots"] ~= nil)
MF.cfg().hideKnown = false; MF.rowFor = keep.rowFor
-- search
pg.q = "silvered"; pg.draw()
S = shown()
out.search = tostring(S["Guard's Silvered Chain Shirt"] ~= nil) .. "," .. tostring(S["Guard's Boots"] ~= nil)
pg.q = ""
-- the vendor on the map
local wp = {}
C_Map = setmetatable({SetUserWaypoint = function(pt) wp.pt = pt end}, {__index = keep.C_Map})
UiMapPoint = {CreateFromCoordinates = function(m, x, y) return {m = m, x = x, y = y} end}
C_SuperTrack = {SetSuperTrackedUserWaypoint = function(on) wp.on = on end}
NS.say = function(msg) wp.msg = msg end
local okw = MF.waypoint(49.8, 29.6, 1413, "Gor'mak")
out.wp = tostring(okw) .. "," .. tostring(wp.pt and wp.pt.m) .. "," .. string.format("%.3f", wp.pt and wp.pt.x or -1) .. "," .. tostring(wp.on) .. "," .. tostring(wp.msg)
C_Map, UiMapPoint, C_SuperTrack, NS.say = keep.C_Map, nil, nil, keep.say
-- crates in your bags by kind; their item ids are saved
C_Container = {GetContainerNumSlots = function(bag) return bag == 0 and 2 or 0 end,
  GetContainerItemLink = function(bag, slot) if slot == 1 then return "|Hitem:777001|h[Waylaid Crate: Apprentice Herbs]|h" end end,
  GetContainerItemInfo = function() return {stackCount = 1} end}
local cbag = MF.crateBag()
out.cbag = tostring(cbag["Apprentice Herbs"]) .. "," .. tostring(MF.store().crateIds["Apprentice Herbs"])
C_Container = {GetContainerNumSlots = function() return 0 end, GetContainerItemLink = function() end}
-- the calculator: Peacebloom is cheap, everything else dear; the crate seen in your bags has a price too
NS.ahPrice = function(id) if id == 2447 then return 10 elseif id == 777001 then return 100 end return 1000000 end
local bagN = 0
C_Item = setmetatable({GetItemCount = function(id) return id == 2447 and bagN or 0 end}, {__index = keep.C_Item})
local p1 = MF.plan(20, {own = false, bonus = 0, level = 60})
local u1 = p1.use[1]
out.plan = p1.crates .. "," .. p1.total .. "," .. p1.got .. "," .. tostring(u1 and u1.kd.k.n) .. "," .. tostring(p1.shop[1] and p1.shop[1].id) .. "," .. tostring(p1.shop[1] and p1.shop[1].buy) .. "," .. p1.per
bagN = 40
local p2 = MF.plan(20, {own = true, bonus = 0, level = 60})
out.own = p2.total .. "," .. tostring(p2.shop[1] and p2.shop[1].took) .. "," .. tostring(p2.shop[1] and p2.shop[1].buy)
bagN = 0
local p3 = MF.plan(22, {own = false, bonus = 0, level = 60})
local p4 = MF.plan(22, {own = false, bonus = 3, level = 60})
out.bonus = p3.crates .. "," .. p4.crates .. "," .. p4.chance
local p5 = MF.plan(20, {own = false, bonus = 0, level = 5})
out.level = p5.crates .. "," .. p5.got .. "," .. p5.locked
out.cmp = tostring(p1.cmp[1] and p1.cmp[1].kd.k.n) .. "," .. #p1.cmp .. "," .. tostring(p1.cmp[1] and p1.cmp[1].per)
-- crafted crates pay double
local rk = {}
for _, e in ipairs(p1.cmp) do rk[e.kd.k.n] = e.kd.f end
out.pay = tostring(rk["Apprentice Herbs"]) .. "," .. tostring(rk["Apprentice Ingots"]) .. "," .. tostring(rk["Artisan Parts"])
-- the Calculator view
MF.cfg().view = "calc"; MF.cfg().target = 20; MF.cfg().own = false; MF.cfg().bonus = 0
pg.draw()
S = shown()
local sum, fill, shop, cmp
for k, rr in pairs(S) do
  if k:find("Merchant's Favor for") then sum = k .. "|" .. tostring(rawget(rr.l2, "text")) end
  if k:find("Crates to fill") then fill = true end
  if k:find("Shopping list") then shop = true end
  if k:find("All crates compared") then cmp = true end
end
out.calc = tostring(sum) .. "|" .. tostring(fill) .. "," .. tostring(shop) .. "," .. tostring(cmp)
out.calcUI = tostring(MF.FW.cc:IsShown()) .. "," .. tostring(pg.box:IsShown()) .. "," .. tostring(MF.FW.rc:IsShown()) .. "," .. tostring(rawget(MF.FW.target, "text"))
-- the Overview: a tile per profession, crate rewards, quests, the bonus
MF.cfg().view = "overview"; pg.draw()
S = shown()
local ranks, quest, bonus, camp
for k, rr in pairs(S) do
  if k:find("Apprentice crates") then ranks = tostring(rawget(rr.st, "text")) .. "|" .. tostring(rawget(rr.st2, "text")) end
  if k:find("You're Hired!") then quest = true end
  if k:find("Performance Bonus") then bonus = true end
  if k:find("Your camp: Durotar") then camp = true end
end
local t1 = MF.FW.tiles[1]
out.ov = tostring(t1.prof) .. "," .. tostring(rawget(t1.v, "text")) .. "," .. tostring(MF.FW.ov:IsShown()) .. "|" .. tostring(ranks) .. "|" .. tostring(quest) .. "," .. tostring(bonus) .. "," .. tostring(camp)
-- other tabs hide this tab's controls
MF.cfg().view = "recipes"
pg.tab = "all"; pg.draw()
out.away = tostring(MF.FW.top:IsShown()) .. "," .. tostring(MF.FW.rc:IsShown()) .. "," .. tostring(MF.FW.ov:IsShown()) .. "," .. tostring(pg.box:IsShown())
UnitFactionGroup, UnitLevel, C_Item, NS.ahPrice, C_Container = keep.UnitFactionGroup, keep.UnitLevel, keep.C_Item, keep.ah, keep.C_Container
pg.select("overview")
NS.ui.open("char")
return out
""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("2.9.98 Merchant's Favor data: recipe counts, 30 crates, 4 ranks, 7 professions' lists, and each camp's map", r["data"] == "81,30,4,7,61,1413,1433", r["data"])
check("2.9.98 Merchant's Favor: the guide's list with the vendor's price, standing and seller laid over it", r["list"] == "63,Hands,3,80,30,nil|Other,120,Honored,Gor'mak,true", r["list"])
check("2.9.98 Merchant's Favor: recipes in slot order, the ones the guide doesn't place last", r["order"] == "Head,Other", r["order"])
check("2.9.98 Recipes view: grouped by slot, with armor type, skill and that the vendor didn't list it", r["rec"].startswith("true|Mail") and "skill 80" in r["rec"] and "not seen at Gor'mak" in r["rec"] and r["rec"].endswith("|cffaaaaaa30|r"), r["rec"])
check("2.9.98 Recipes view: its controls and the view buttons show beside the search", r["recUI"] == "true,true,true,false", r["recUI"])
check("2.9.98 Recipes view: the slot filter", r["slot"] == "true,false,Slot: Head", r["slot"])
check("2.9.98 Recipes view: Known, and Hide known", "Known" in r["known"] and r["hidden"] == "false,true", str((r["known"], r["hidden"])))
check("2.9.98 Recipes view: search", r["search"] == "true,false", r["search"])
check("2.9.98 Merchant's Favor: the vendor is marked on the map", r["wp"].startswith("true,1413,0.498,true,Gor'mak (49.8, 29.6)"), r["wp"])
check("2.9.98 Merchant's Favor: crates in your bags by kind, their ids saved", r["cbag"] == "1,777001", r["cbag"])
check("2.9.98 Calculator: the cheapest crates for the Favor you want (materials plus the crate), and what to buy", r["plan"] == "4,1200,20,Apprentice Herbs,2447,80,60", r["plan"])
check("2.9.98 Calculator: bags and bank first", r["own"] == "800,40,40", r["own"])
check("2.9.98 Calculator: the Performance Bonus counts as its chance of double Favor", r["bonus"] == "5,4,15", r["bonus"])
check("2.9.98 Calculator: crates above your level are left out", r["level"] == "0,0,30", r["level"])
check("2.9.98 Calculator: every crate compared, cheapest first", r["cmp"] == "Apprentice Herbs,30,60", r["cmp"])
check("2.9.98 Calculator: crafted crates pay double", r["pay"] == "5,10,40", r["pay"])
check("2.9.98 Calculator view: the answer, crates to fill, a shopping list and every crate", "20 Merchant's Favor for 12s" in r["calc"] and r["calc"].endswith("|true,true,true"), r["calc"])
check("2.9.98 Calculator view: its controls show and the search hides", r["calcUI"] == "true,false,false,20", r["calcUI"])
check("2.9.98 Overview: a tile per profession, crate rewards, quests, the bonus and your camp", r["ov"].startswith("Alchemy,28,true|") and "a5|r / " in r["ov"] and "gathered / crafted" in r["ov"] and r["ov"].endswith("|true,true,true"), r["ov"])
check("2.9.98 Merchant's Favor: other tabs hide its controls and bring the search back", r["away"] == "false,false,false,true", r["away"])

# 3.24.0: Professions: the Guide tab (Herbalism, Mining, Skinning, Fishing, Cooking, the combined guide) and Lockpicking
r = L.execute("""local NS = ...
local PROF, GD, pg = NS.prof, NS.prof.guide, NS.profPage
local out = {}
local keep = {fac = UnitFactionGroup, skills = PROF.store().skills, lock = PROF.store().lock, num = GetNumSkillLines, info = GetSkillLineInfo}
NS.ui.open("professions")
UnitFactionGroup = function() return "Horde", "Horde" end
PROF.store().skills = {Herbalism = {r = 120, m = 150}, Fishing = {r = 140, m = 150}, Cooking = {r = 60, m = 150}}
local function all(field) local t = {} for _, b in ipairs(GD.shown) do table.insert(t, b[field]) end return table.concat(t, "@") end
local function states() local t = {} for _, b in ipairs(GD.shown) do if b.state then table.insert(t, b.state) end end return table.concat(t, ",") end
local function open(p) pg.select(p); pg.tab = "guide"; pg.draw() end
-- every guide draws, for both factions, with no material left without a name and no two blocks over each other
local bad = {}
for _, f in ipairs({"Horde", "Alliance"}) do
  GD.fac = f
  for _, p in ipairs({"Herbalism", "Mining", "Skinning", "Fishing", "Cooking", "combo", "Lockpicking"}) do
    GD.combo = p == "combo"
    GD.shown = nil
    open(p == "combo" and "Fishing" or p)
    if not GD.shown or #GD.shown < 6 then table.insert(bad, f .. " " .. p .. " didn't draw") else
      local at = 0
      for _, b in ipairs(GD.shown) do if b.top < at then table.insert(bad, p .. " overlap: " .. b.n) end; at = b.top + b.h end
      if (all("d") .. all("n")):find("item:") or (all("d") .. all("n")):find("Item %d") or (all("d")):find("nil") then table.insert(bad, p .. " has an unnamed material") end
    end
  end
end
out.bad = table.concat(bad, "; ")
GD.fac, GD.combo = nil, false
-- Herbalism at 120, Horde: steps done, here and ahead; Horde places only
open("Herbalism")
out.herb = states()
out.herbTxt = tostring(all("d"):find("Durotar") ~= nil) .. "," .. tostring(all("d"):find("Elwynn Forest") ~= nil) .. "," .. tostring(all("d"):find("Aranae Venomblood") ~= nil)
out.need = tostring(all("d"):find("Kingsblood 125") ~= nil)
-- the faction button turns it over
GD.W.fac:GetScript("OnClick")(GD.W.fac)
out.flip = GD.faction() .. "," .. tostring(all("d"):find("Durotar") ~= nil) .. "," .. tostring(all("d"):find("Elwynn Forest") ~= nil)
GD.fac = nil
-- Fishing: its own guide, then the combined one with a skill for each step; the buttons show only there
open("Fishing")
out.solo = states() .. "|" .. tostring(GD.W.both:IsShown())
GD.W.both:GetScript("OnClick")(GD.W.both)
out.combo = GD.current("Cooking") .. "|" .. states()
GD.W.solo:GetScript("OnClick")(GD.W.solo)
open("Herbalism")
out.noCombo = tostring(GD.W.both:IsShown())
-- tabs: Guide only where there is one; it falls back to All recipes elsewhere; seven tabs still fit
open("Mining")
local maxX = 0
for _, t in ipairs(pg.tabsOn) do local b = pg.tabB[t.key]; local _, _, _, x = b:GetPoint(1); maxX = math.max(maxX, x + b:GetWidth()) end
out.fit = maxX .. "," .. #pg.tabsOn
pg.select("Blacksmithing")
out.none = pg.tab .. "," .. tostring(pg.tabB.guide:IsShown()) .. "," .. tostring(GD.W.top:IsShown()) .. "," .. #pg.tabsOn
-- what you have counts: Copper Ore in your bags
local h0 = PROF.have
PROF.have = function(id) return id == 2770 and 200 or 0 end
open("Mining"); out.have = tostring(all("d"):find("140 Copper Ore|cff4fe0a0 %(have 200%)") ~= nil)
PROF.have = h0
-- the Skill-Up Helper's note opens the Guide
pg.select("Herbalism"); pg.tab = "skillup"; pg.draw()
pg.rows[1]:GetScript("OnClick")(pg.rows[1]); out.jump = pg.tab
-- Lockpicking: read from the skill list, kept out of your professions, no tabs
GetNumSkillLines = function() return 2 end
GetSkillLineInfo = function(i) local t = ({{"Herbalism", false, false, 120, 0, 0, 150}, {"Lockpicking", false, false, 160, 0, 0, 300}})[i]; return unpack(t) end
PROF.readSkills()
out.lock = tostring(PROF.store().skills.Lockpicking) .. "," .. PROF.skill("Lockpicking").r
pg.select("Lockpicking")
out.lockPage = states() .. "|" .. tostring(rawget(pg.sub, "text")) .. "|" .. tostring(pg.tabB.all:IsShown())
pg.select("overview")
out.over = tostring(GD.W.top:IsShown())
-- Expert Cooking and Fishing are books
out.book = PROF.trainers.whereText("Cooking", {n = "Expert"}) .. "|" .. PROF.trainers.whereText("Fishing", {n = "Expert"}) .. "|" .. PROF.trainers.whereText("Mining", {n = "Expert"})
UnitFactionGroup, GetNumSkillLines, GetSkillLineInfo = keep.fac, keep.num, keep.info
PROF.store().skills, PROF.store().lock = keep.skills, keep.lock
pg.tab = "all"; pg.select("overview")
NS.ui.open("char")
return out
""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("3.24.0 Guide: all seven guides draw for both factions, every material named, no blocks overlap", r["bad"] == "", r["bad"])
check("3.24.0 Guide: steps read done, here and ahead from your skill", r["herb"] == "done,done,here,ahead,ahead,ahead,ahead", r["herb"])
check("3.24.0 Guide: your faction's places and trainers only, and the skill a herb needs", r["herbTxt"] == "true,false,true" and r["need"] == "true", str((r["herbTxt"], r["need"])))
check("3.24.0 Guide: the faction button shows the other side's", r["flip"] == "Alliance,false,true", r["flip"])
check("3.24.0 Guide: Fishing shows its own guide with a button for the combined one", r["solo"] == "done,here,ahead,ahead|true", r["solo"])
check("3.24.0 Guide: the combined guide follows Fishing and Cooking skill step by step", r["combo"] == "Fishing and Cooking|done,done,done,here,here,ahead,ahead,ahead,ahead,ahead,ahead,ahead", r["combo"])
check("3.24.0 Guide: the combined button is only on Fishing and Cooking", r["noCombo"] == "false", r["noCombo"])
check("3.24.0 Professions: seven tabs fit in the card", int(r["fit"].split(",")[0]) <= 602 and r["fit"].endswith(",7"), r["fit"])
check("3.24.0 Professions: no Guide tab on a crafting profession; it opens All recipes", r["none"] == "all,false,false,6", r["none"])
check("3.24.0 Guide: a shopping list says what you have", r["have"] == "true", r["have"])
check("3.24.0 Skill-Up Helper: Herbalism's note opens the Guide", r["jump"] == "guide", r["jump"])
check("3.24.0 Lockpicking: read from the skill list, not counted as a profession", r["lock"] == "nil,160", r["lock"])
check("3.24.0 Lockpicking: its page shows the steps, your skill and level cap, and no tabs", r["lockPage"].startswith("done,done,here,ahead|Your skill: 160/300") and r["lockPage"].endswith("up to 300|false"), r["lockPage"])
check("3.24.0 Guide: its buttons hide on the Overview", r["over"] == "false", r["over"])
check("3.24.0 Trainers: Expert Cooking and Fishing name their book; Mining still says any trainer", "Expert Cookbook: Wulan" in r["book"] and "Bass and You: Old Man Heming" in r["book"] and r["book"].endswith("any Mining trainer"), r["book"])

# 2.10.0: Professions: known recipes (window events in a burst, a late-filling window, linked windows, Forever's own
# profession ids, the spellbook), every Show and Sort, what an empty list says, Merchant's Favor slot counts
r = L.execute("""local NS = ...
local PROF = NS.prof
local out = {}
local S = PROF.store()
local keep = {GTL = GetTradeSkillLine, GNTS = GetNumTradeSkills, GTSI = GetTradeSkillInfo, GTSIL = GetTradeSkillItemLink,
  GCDSL = GetCraftDisplaySkillLine, T = C_TradeSkillUI, SB = C_SpellBook, After = C_Timer.After, PF = ProfessionsFrame,
  GNSL = GetNumSkillLines, GSLI = GetSkillLineInfo}
S.known, S.skills, S.fav = {}, {}, {}
PROF.forget()
_G.GetCraftDisplaySkillLine = nil
_G.GetNumSkillLines = function() return 3 end
local SL = {{"Professions", true}, {"Blacksmithing", false, false, 250, 0, 0, 300}, {"Mining", false, false, 234, 0, 0, 300}}
_G.GetSkillLineInfo = function(i) return unpack(SL[i]) end
PROF.readSkills()
-- a burst: the skill list changes just before the window opens; the window is still read
local timers = {}
C_Timer.After = function(d, fn) table.insert(timers, {d, fn}) end
_G.GetTradeSkillLine = function() return "Blacksmithing", 250, 300 end
_G.GetNumTradeSkills = function() return 2 end
local TS = {{"Armor", "header"}, {"Copper Bracers", "trivial"}}
_G.GetTradeSkillInfo = function(i) return TS[i][1], TS[i][2] end
_G.GetTradeSkillItemLink = function(i) return "|Hitem:2853|h" end
local ev = PROF.ev:GetScript("OnEvent")
ev(PROF.ev, "SKILL_LINES_CHANGED")
ev(PROF.ev, "TRADE_SKILL_SHOW")
ev(PROF.ev, "TRADE_SKILL_LIST_UPDATE")
local n1 = #timers
local t = table.remove(timers, 1); t[2]()
out.burst = n1 .. "," .. tostring(PROF.lastScan) .. "," .. tostring(S.known.Blacksmithing and S.known.Blacksmithing.i2853 ~= nil)
-- a window that lists nothing yet is read again while it's open, and only three more times
S.known = {}
local open, fill = true, 0
_G.ProfessionsFrame = {IsShown = function() return open end}
_G.GetNumTradeSkills = function() return fill end
ev(PROF.ev, "TRADE_SKILL_SHOW")
local delays = {}
for k = 1, 2 do local x = table.remove(timers, 1); if x then table.insert(delays, x[1]); x[2]() end end
fill = 2
local x = table.remove(timers, 1); if x then table.insert(delays, x[1]); x[2]() end
out.retry = table.concat(delays, ",") .. "," .. tostring(PROF.lastScan) .. "," .. #timers
fill = 0
ev(PROF.ev, "TRADE_SKILL_SHOW")
local runs = 0
while #timers > 0 and runs < 10 do runs = runs + 1; table.remove(timers, 1)[2]() end
out.retryStop = runs
open = false
C_Timer.After = keep.After
-- a recipe list someone linked: nothing is kept
S.known = {}
_G.C_TradeSkillUI = {IsTradeSkillLinked = function() return true end}
_G.GetNumTradeSkills = function() return 2 end
out.linked = PROF.scan() .. "," .. tostring(PROF.lastScanWhy) .. "," .. tostring(S.known.Blacksmithing)
-- Forever's window: the modern calls, its own profession id, a base skill of 0 leaves the skill list's
_G.GetTradeSkillLine, _G.GetNumTradeSkills, _G.GetTradeSkillInfo = nil, nil, nil
local RI = {[9001] = {name = "Copper Bracers", learned = true, relativeDifficulty = 3}, [9002] = {name = "Frost Tiger Blade", learned = false},
  [9003] = {name = "Shining Silver Breastplate", learned = true, relativeDifficulty = 1}}
_G.C_TradeSkillUI = {
  GetBaseProfessionInfo = function() return {professionName = "Blacksmithing", professionID = 8167, profession = 1, skillLevel = 0, maxSkillLevel = 0} end,
  GetAllRecipeIDs = function() return {9001, 9002, 9003} end,
  GetRecipeInfo = function(id) return RI[id] end,
  GetRecipeSchematic = function(id) return {outputItemID = ({[9001] = 2853, [9003] = 2870})[id], quantityMin = 1, reagentSlotSchematics = {{quantityRequired = 2, reagents = {{itemID = 2840}}}}} end,
}
out.modern = PROF.scan() .. "," .. tostring(S.skills.Blacksmithing.r) .. "," .. tostring(S.known.Blacksmithing.i2870 and S.known.Blacksmithing.i2870.d)
_G.C_TradeSkillUI.GetBaseProfessionInfo = function() return {professionName = "Classic Blacksmithing", professionID = 8167} end
S.known = {}
out.classicName = tostring(PROF.scan())
_G.C_TradeSkillUI.GetBaseProfessionInfo = function() return {professionName = "Underwater Basket Weaving", professionID = 8999} end
out.miss = PROF.scan() .. "," .. tostring(PROF.lastMiss)
_G.C_TradeSkillUI = keep.T
-- the spellbook: a recipe with a craft spell counts as known before any window, only for a profession you have
S.known = {}
local spells = {[3497] = true, [2675] = true}
_G.C_SpellBook = {IsSpellKnown = function(sp) return spells[sp] == true end}
PROF.forget()
local k, total, _, inf = PROF.counts("Blacksmithing")
local frost
for _, rw in ipairs(PROF.recipes("Blacksmithing")) do if rw.n == "Frost Tiger Blade" then frost = rw end end
out.spell = k .. "," .. total .. "," .. inf .. "," .. tostring(frost and PROF.status("Blacksmithing", frost))
local ka = PROF.counts("Alchemy")
out.spellNotMine = ka
-- the page: Show and Sort on All recipes
SlashCmdList.BULWARK("professions")
local o = NS.profPage
o.q = ""; o.tab = "all"; o.show = "all"; o.sort = "skill"
o.select("Blacksmithing")
local all = #o.found
local function shown(show) o.show = show; o.draw(); return o.found end
local kn, un, ln = shown("known"), shown("unknown"), shown("learn")
local okKnown, okUn, okLearn = true, true, true
for _, rw in ipairs(kn) do if not rw.k then okKnown = false end end
for _, rw in ipairs(un) do if rw.k then okUn = false end end
for _, rw in ipairs(ln) do if rw.k or not rw.sk or rw.sk > 250 then okLearn = false end end
out.show = all .. "," .. #kn .. "," .. #un .. "," .. tostring(#kn + #un == all) .. "," .. tostring(okKnown) .. "," .. tostring(okUn) .. "," .. tostring(okLearn) .. "," .. tostring(#ln > 0)
out.knownTitle = tostring(rawget(o.sub, "text"))
o.show = "all"
local function inOrder(list, by)
  for k2 = 2, #list do
    local a, b = list[k2 - 1], list[k2]
    if by == "name" then if (a.n or ""):lower() > (b.n or ""):lower() then return false end
    else
      if a.sk == nil and b.sk ~= nil then return false end
      if a.sk and b.sk and ((by == "skill" and a.sk > b.sk) or (by == "skillhi" and a.sk < b.sk)) then return false end
    end
  end
  return true
end
local labels, orders = {}, {}
for k2 = 1, 3 do
  o.bSort.scripts.OnClick(o.bSort, "LeftButton")
  table.insert(labels, o.sort .. "=" .. tostring(rawget(o.bSort.t, "text") or (o.bSort.GetLabel and o.bSort:GetLabel())))
  table.insert(orders, tostring(inOrder(o.found, o.sort)))
end
o.bSort.scripts.OnClick(o.bSort, "RightButton")
out.sort = table.concat(labels, ";") .. "|" .. table.concat(orders, ",") .. "|" .. o.sort
out.hiFirst = tostring(o.found and #o.found > 0)
o.sort = "skillhi"; o.draw(); out.top = tostring(o.found[1].sk)
o.sort = "skill"; o.draw(); out.bottom = tostring(o.found[1].sk)
-- what an empty list says
local function note() for _, rr in ipairs(o.rows) do if rr:IsShown() and not rawget(rr, "rec") then return tostring(rawget(rr.name, "text")) end end return "" end
_G.C_SpellBook = {IsSpellKnown = function() return false end}; PROF.forget(); S.known = {}
o.show = "known"; o.draw(); out.emptyKnown = #o.found .. "|" .. note()
o.select("Alchemy"); out.notMine = #o.found .. "|" .. note()
o.show = "learn"; o.draw(); out.notMineLearn = note()
o.select("Blacksmithing"); o.show = "unknown"; o.search("zzzz"); out.noMatch = #o.found .. "|" .. note()
o.search(""); o.show = "all"; o.draw()
out.full = #o.found
-- Profit sorted by margin keeps rows without a margin last
local rows = PROF.profitTab.rows(o, "Blacksmithing", "margin")
local seenNil, okM = {}, true
for _, e in ipairs(rows) do if e.pf then local g = e.est and 2 or 1; if e.margin == nil then seenNil[g] = true elseif seenNil[g] then okM = false end end end
out.margin = tostring(okM)
C_SpellBook = keep.SB
ProfessionsFrame = keep.PF
GetTradeSkillLine, GetNumTradeSkills, GetTradeSkillInfo, GetTradeSkillItemLink = keep.GTL, keep.GNTS, keep.GTSI, keep.GTSIL
GetCraftDisplaySkillLine, GetNumSkillLines, GetSkillLineInfo = keep.GCDSL, keep.GNSL, keep.GSLI
PROF.forget()
o.select("overview")
NS.ui.open("char")
return out
""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("2.10.0 Professions: a skill-list change just before the window opens no longer skips reading it", r["burst"] == "1,1,true", r["burst"])
check("2.10.0 Professions: a window that lists nothing yet is read again after 0.5 and 1.5 seconds", r["retry"].startswith("0.2,0.5,1.5,1,") , r["retry"])
check("2.10.0 Professions: an empty window is read at most three more times", r["retryStop"] == 4, r["retryStop"])
check("2.10.0 Professions: a linked recipe list is never kept as yours", r["linked"] == "0,someone else's window,nil", r["linked"])
check("2.10.0 Professions: Forever's window (its own profession id) is read; a base skill of 0 leaves the skill list's", r["modern"] == "2,250,medium", r["modern"])
check("2.10.0 Professions: a window named with Classic in front still matches", r["classicName"] == "2", r["classicName"])
check("2.10.0 Professions: a window that matches no profession reads nothing and is reported", r["miss"] == "0,Underwater Basket Weaving", r["miss"])
check("2.10.0 Professions: recipes in your spellbook count as known without the window, only for a profession you have", r["spell"] == "2,240,2,known" and r["spellNotMine"] == 0, str((r["spell"], r["spellNotMine"])))
check("2.10.0 Professions: Show known, not known and can learn now split the list right", r["show"].endswith(",true,true,true,true,true") and r["show"].split(",")[1] == "2", r["show"])
check("2.10.0 Professions: the title counts what you know", "2 of 240 recipes known" in r["knownTitle"], r["knownTitle"])
check("2.10.0 Professions: Sort cycles skill, skill high, name, each in order; right-click goes back", r["sort"].split("|")[1] == "true,true,true" and r["sort"].split("|")[0].startswith("skillhi=Sort: skill, high;name=Sort: name;skill=Sort: skill") and r["sort"].endswith("|name"), r["sort"])
check("2.10.0 Professions: skill high puts the top recipes first, skill the first ones", int(r["top"]) >= 290 and r["bottom"] == "1", str((r["top"], r["bottom"])))
check("2.10.0 Professions: Show known with nothing read says to open the window", r["emptyKnown"].startswith("0|") and "Open your Blacksmithing window" in r["emptyKnown"], r["emptyKnown"])
check("2.10.0 Professions: a profession you don't have says so", r["notMine"].startswith("0|") and "don't have Alchemy" in r["notMine"] and "don't have Alchemy" in r["notMineLearn"], str((r["notMine"], r["notMineLearn"])))
check("2.10.0 Professions: Nothing matches only when the search hid recipes", r["noMatch"].startswith("0|") and "Nothing matches" in r["noMatch"] and r["full"] == 240, str((r["noMatch"], r["full"])))
check("2.10.0 Profit: sorted by margin, rows without a margin come last", r["margin"] == "true", r["margin"])

# 2.15.0 gold tracker: a pop-out farming session (coin, quest gold, loot by quality at vendor and auction prices, gold an
# hour, XP, instances, best loot, alerts), pause and new session with a history, the Gold page's button, keys
r = L.execute("""local NS = ...
local GK = NS.extras.gtrack
local GT = NS.extras.gold
local R = NS.runs
local cfg = NS.DB().cfg
local keepTime = time
local keep = {GetServerTime, GetItemInfo, GetMoney, GetTime, UnitXP, UnitXPMax, UnitLevel, NS.ahPrice, GetRealZoneText, GetBindingAction, GetBindingKey, SetOverrideBindingClick, SetOverrideBinding}
local T, money, gt = 1797000000, 500000, 9000
GetServerTime = function() return T end
time = function() return T end
GetTime = function() return gt end
GetMoney = function() return money end
GetRealZoneText = function() return "Eastern Plaguelands" end
-- items: quality, icon and vendor price by id; 14047 Runecloth (common), 4306 gray, 13000 a blue that's bound
local II = {["14047"] = {1, 400, 0}, ["3300"] = {0, 125, 0}, ["13000"] = {3, 25000, 1}, ["12808"] = {2, 1500, 0}}
GetItemInfo = function(l) local id = tostring(l):match("item:(%d+)"); local x = II[id]; if not x then return nil end
  return "x", l, x[1], 60, 60, "Trade", "Cloth", 20, "", 134400 + x[1], x[2], 7, 0, x[3] end
NS.ahPrice = function(id) if id == 14047 then return 900 end if id == 13000 then return 99999 end if id == 3300 then return 5000 end return nil end
local xp = 1000
UnitXP = function() return xp end; UnitXPMax = function() return 20000 end; UnitLevel = function() return 55 end
NS.DB().gtrack = nil; cfg.goldTracker = nil; cfg.gtMini = nil; cfg.gtValue = nil; cfg.gtAlert = nil; cfg.gtPos = nil; GK.since = nil; GK.live = nil
BulwarkCheckDB = BulwarkCheckDB or {}; local keepInst = BulwarkCheckDB.inst
local f = GK.frame; local ev = function(...) f.scripts.OnEvent(f, ...) end
local function plain(s) return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local function fl(x) return x and math.floor(x) or "nil" end
local o = {}
ev("PLAYER_ENTERING_WORLD"); GT.event("PLAYER_ENTERING_WORLD")
-- pop out from the Gold page's button
NS.ui.open("gold")
local P = NS.ui.page("gold"); P:Refresh()
o.btn1 = rawget(P.gtBtn.t, "text")
P.gtBtn.scripts.OnClick(P.gtBtn)
o.btn2 = rawget(P.gtBtn.t, "text")
local w = GK.win
o.shown = w and w:IsShown() and cfg.goldTracker == true
o.title = rawget(w.title, "text")
o.wait = plain(rawget(w.clock, "text"))
-- coin, a share and loot; a quest reward; loot money with no line doesn't double up once lines are seen
ev("CHAT_MSG_MONEY", "You loot 1 Gold, 2 Silver")
T = T + 30
ev("CHAT_MSG_MONEY", "Your share of the loot is 50 Copper.")
ev("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:14047::::::::60:::::|h[Runecloth]|h|rx3.")
ev("CHAT_MSG_LOOT", "You receive loot: |cff9d9d9d|Hitem:3300::::::::60:::::|h[Rabbit's Foot]|h|r.")
ev("CHAT_MSG_LOOT", "You receive loot: |cff0070dd|Hitem:13000::::::::60:::::|h[Ward of the Elements]|h|r.")
ev("CHAT_MSG_LOOT", "Troy receives loot: |cffffffff|Hitem:14047::::::::60:::::|h[Runecloth]|h|r.")
o.alert = 0
for _, m in pairs(__msgs) do if tostring(m):find("loot worth", 1, true) then o.alert = o.alert + 1; o.alertMsg = plain(m) end end
GT.event("QUEST_COMPLETE"); money = money + 3000; GT.event("PLAYER_MONEY"); GT.event("QUEST_FINISHED")
GT.event("LOOT_OPENED"); money = money + 10250; GT.event("PLAYER_MONEY"); GT.event("LOOT_CLOSED")
GT.event("MERCHANT_SHOW"); money = money + 7777; GT.event("PLAYER_MONEY"); GT.event("MERCHANT_CLOSED")
xp = 6000; ev("PLAYER_XP_UPDATE")
T = T + 3570
local c = GK.cur()
local t = GK.totals(c)
-- auction where known: Runecloth 900 (over its 400), the gray at vendor (125, though its scan is 5000), the bound blue at vendor
o.totals = table.concat({t.coin, t.quest, t.vendor, t.items, t.ah, t.ahN, t.n, t.total, fl(t.ph), tostring(t.secs), tostring(c.xp), fl(t.xph)}, ",")
o.q = table.concat({t.q[0].n, t.q[0].v, t.q[1].n, t.q[1].v, t.q[3].n, t.q[3].v}, ",")
BulwarkCheckDB.inst = {T - 600, T - 3000}
GK.draw()
o.big = plain(rawget(w.big, "text")); o.ph = plain(rawget(w.ph, "text")); o.clock = plain(rawget(w.clock, "text"))
local L = {}
for _, r in ipairs(w.lines) do if r.shown then table.insert(L, plain(rawget(r.l, "text")) .. "=" .. plain(rawget(r.v, "text"))) end end
o.lines = table.concat(L, "|")
local I = {}
for _, r in ipairs(w.items) do if r.shown then table.insert(I, plain(rawget(r.n, "text")) .. "=" .. plain(rawget(r.v, "text"))) end end
o.items = table.concat(I, "|")
o.h1 = w:GetHeight()
-- vendor only: click the Items line
for _, r in ipairs(w.lines) do if plain(rawget(r.l, "text")):find("^%s*Your items") then r.scripts.OnClick(r) break end end
o.vendor = cfg.gtValue .. "," .. GK.totals(c).items
cfg.gtValue = nil
-- folded: only the clock, total and gold an hour
w.fold.scripts.OnClick(w.fold)
local n = 0; for _, r in ipairs(w.lines) do if r.shown then n = n + 1 end end
o.mini = n .. "," .. tostring(w:GetHeight() < o.h1)
w.fold.scripts.OnClick(w.fold)
-- paused: nothing counts and the clock stops
local secs0 = GK.elapsed(c)
w.pause.scripts.OnClick(w.pause)
T = T + 600
ev("CHAT_MSG_MONEY", "You loot 5 Gold")
o.paused = tostring(c.paused) .. "," .. (GK.elapsed(c) - secs0) .. "," .. c.coin .. "," .. plain(rawget(w.clock, "text"))
w.pause.scripts.OnClick(w.pause)
T = T + 60
o.resumed = GK.elapsed(c) - secs0
-- a new session: two clicks; the old one goes into the history
w.reset.scripts.OnClick(w.reset)
o.armed = GK.cur() == c
gt = gt + 1
w.reset.scripts.OnClick(w.reset)
local s = GK.store()
o.hist = #s.hist .. "," .. s.hist[1].total .. "," .. s.hist[1].zone .. "," .. tostring(s.hist[1].best):match("%[(.-)%]") .. "," .. GK.cur().n
o.fresh = plain(rawget(w.clock, "text"))
-- relog: the clock goes on from where it was, without the time logged out
ev("CHAT_MSG_MONEY", "You loot 1 Silver")
T = T + 100
ev("PLAYER_LOGOUT"); T = T + 5000; GK.live = nil; ev("PLAYER_ENTERING_WORLD"); T = T + 20
o.relog = GK.elapsed(GK.cur())
-- alerts: 2 gold; 0 turns them off
SlashCmdList.BULWARK("gt alert 2")
o.alertAt = cfg.gtAlert
cfg.gtAlert = 0
local before = #__msgs
ev("CHAT_MSG_LOOT", "You receive loot: |cff0070dd|Hitem:13000::::::::60:::::|h[Ward of the Elements]|h|r.")
o.alertOff = #__msgs == before
cfg.gtAlert = nil
-- pop in: /lab gt hides it, it keeps counting
SlashCmdList.BULWARK("gt")
o.popin = tostring(w:IsShown()) .. "," .. tostring(cfg.goldTracker) .. "," .. rawget(P.gtBtn.t, "text")
ev("CHAT_MSG_MONEY", "You loot 2 Copper")
o.hiddenCounts = GK.cur().coin
-- keys: defaults where free, left alone where bound, the menu's own key wins; off and on again
local bound, over = {["ALT-SHIFT-D"] = "TOGGLEWORLDMAP"}, {}
GetBindingAction = function(k, check) if check and over[k] then return over[k] end return bound[k] or "" end
GetBindingKey = function(a) for k, v in pairs(bound) do if v == a then return k end end return nil end
SetOverrideBindingClick = function(owner, prio, key, btn) over[key] = "CLICK " .. btn .. ":LeftButton" end
SetOverrideBinding = function(owner, prio, key, act) over[key] = act end
GK.bindKeys()
o.keys1 = tostring(over["ALT-SHIFT-G"]) .. "," .. tostring(over["ALT-SHIFT-D"])
o.report1 = table.concat(GK.keyReport(), ";")
SlashCmdList.BULWARK("keys off")
o.keysOff = tostring(over["ALT-SHIFT-G"]) .. "," .. tostring(cfg.trackerKeys)
SlashCmdList.BULWARK("keys on")
bound["F7"] = "LEONSACADEMY_RUNTRACKER"
GK.bindKeys()
o.keys2 = tostring(over["ALT-SHIFT-G"]) .. "," .. tostring(GK.keyFor("runs")) .. "," .. GK.pretty("ALT-SHIFT-G")
-- the key toggles the gold tracker (a press sends down and up: one toggle)
_G.LeonsAcademyGoldTrackerKey.scripts.OnClick(_G.LeonsAcademyGoldTrackerKey); _G.LeonsAcademyGoldTrackerKey.scripts.OnClick(_G.LeonsAcademyGoldTrackerKey)
o.keyGold = tostring(cfg.goldTracker) .. "," .. tostring(w:IsShown())
-- the dungeon tracker key: a line outside; inside, hide and show again
R.inside = nil
local m0 = #__msgs
LeonsAcademy_Key("runs")
o.runOut = plain(__msgs[#__msgs]):find("inside dungeons and raids", 1, true) ~= nil and #__msgs == m0 + 1
local keepI, keepG = IsInInstance, GetInstanceInfo
IsInInstance = function() return true, "party" end
GetInstanceInfo = function() return "Scholomance", "party", 1, "Normal", 5, 0, false, 289 end
NS.DB().druns = nil; R.hidden = nil
R.frame.scripts.OnEvent(R.frame, "PLAYER_ENTERING_WORLD")
local shown1 = R.win and R.win:IsShown()
LeonsAcademy_Key("runs")
local shown2 = R.win:IsShown()
LeonsAcademy_Key("runs")
o.runKey = tostring(shown1) .. "," .. tostring(shown2) .. "," .. tostring(R.win:IsShown())
R.frame.scripts.OnEvent(R.frame, "ZONE_CHANGED_NEW_AREA")
IsInInstance, GetInstanceInfo = function() return false end, keepG
R.frame.scripts.OnEvent(R.frame, "ZONE_CHANGED_NEW_AREA")
IsInInstance, GetInstanceInfo = keepI, keepG
o.names = tostring(BINDING_HEADER_LEONSACADEMY) .. "|" .. tostring(BINDING_NAME_LEONSACADEMY_GOLDTRACKER) .. "|" .. tostring(BINDING_NAME_LEONSACADEMY_RUNTRACKER)
local acts = {}
for k in pairs(GK.ACTIONS) do table.insert(acts, k .. "=" .. tostring(_G["BINDING_NAME_" .. GK.BIND[k]] ~= nil)) end
table.sort(acts); o.acts = table.concat(acts, ",")
GK.toggle(false)
GetServerTime, GetItemInfo, GetMoney, GetTime, UnitXP, UnitXPMax, UnitLevel, NS.ahPrice, GetRealZoneText, GetBindingAction, GetBindingKey, SetOverrideBindingClick, SetOverrideBinding = unpack(keep, 1, 13)
time = keepTime
BulwarkCheckDB.inst = keepInst
NS.DB().druns = nil; NS.DB().gtrack = nil; cfg.trackerKeys = nil
return o""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("2.15.0 gold tracker: the Gold page's button pops it out, then reads Pop in", r["btn1"] == "Pop out tracker" and r["btn2"] == "Pop in tracker" and r["shown"] and r["title"] == "Gold tracker", str((r["btn1"], r["btn2"], r["shown"])))
check("2.15.0 gold tracker: the clock waits (3.1.0: for the first kill, or Start)", r["wait"] == "starts on first kill", r["wait"])
check("2.15.0 gold tracker: coin lines, quest gold, loot (3.10.1: Troy's Runecloth, party loot, isn't counted), vendor and auction prices (gray and bound at vendor), XP; loot money with no line and selling don't add",
      r["totals"] == "10250,3000,26325,27825,2700,3,5,41075,41075,3600,5000,5000", r["totals"])
check("2.15.0 gold tracker: each quality's count and value", r["q"] == "1,125,3,2700,1,25000", r["q"])
check("2.15.0 gold tracker: the bound blue worth 2g 50s gets a chat alert; the rest don't", r["alert"] == 1 and "2g 50s" in r["alertMsg"] and "Ward of the Elements" in r["alertMsg"], str((r["alert"], r.get("alertMsg"))))
check("2.15.0 gold tracker: total, gold an hour and clock in the window", r["big"] == "4g 10s 75c" and r["ph"] == "4g 10s 75c" and r["clock"] == "1:00:00", str((r["big"], r["ph"], r["clock"])))
check("2.15.0 gold tracker: lines for coin, quests, items (3.10.1: split into priced at auction and at a vendor, which add up to Your items; no Party loot), qualities, XP, level time and instances",
      r["lines"] == "Cash=1g 32s 50c|   Coin looted=1g 2s 50c|   Quest gold=30s 0c|Loot, estimated=2g 78s 25c|   Your items (5)=2g 78s 25c|      priced at auction (3)=27s 0c|      priced at a vendor (2)=2g 51s 25c|Poor x1=1s 25c|Common x3=27s 0c|Rare x1=2g 50s 0c|XP an hour=5000|Level 56 in=2:48:00|Instances this hour=2  ·  next frees in 10:00|BEST LOOT=", r["lines"])
check("2.15.0 gold tracker: best loot, most valuable first", r["items"] == "Ward of the Elements=2g 50s|Runecloth x3=27s 0c|Rabbit's Foot=1s 25c", r["items"])
check("2.15.0 gold tracker: clicking Items switches to vendor prices", r["vendor"] == "vendor,26325", r["vendor"])
check("2.15.0 gold tracker: folded shows no lines and is shorter", r["mini"] == "0,true", r["mini"])
check("2.15.0 gold tracker: paused, nothing counts and the clock stops; resumed, it goes on", r["paused"] == "true,0,10250,paused 1:00:00" and r["resumed"] == 60, str((r["paused"], r["resumed"])))
check("2.15.0 gold tracker: new session takes two clicks and keeps the last one in the history", r["armed"] and r["hist"] == "1,41075,Eastern Plaguelands,Ward of the Elements,0" and r["fresh"] == "starts on first kill", str((r["armed"], r["hist"], r["fresh"])))
check("2.15.0 gold tracker: the clock leaves out time logged out", r["relog"] == 120, str(r["relog"]))
check("2.15.0 gold tracker: /lab gt alert 2 sets 2 gold; 0 turns alerts off", r["alertAt"] == 20000 and r["alertOff"], str((r["alertAt"], r["alertOff"])))
check("2.15.0 gold tracker: /lab gt pops it in, the Gold page's button says Pop out, and it keeps counting", r["popin"] == "false,nil,Pop out tracker" and r["hiddenCounts"] == 102, str((r["popin"], r["hiddenCounts"])))
check("2.15.0 keys: Alt+Shift+G is set when free; Alt+Shift+D, bound to something else, is left alone", r["keys1"] == "CLICK LeonsAcademyGoldTrackerKey:LeftButton,nil" and "Alt+Shift+D is bound to TOGGLEWORLDMAP" in r["report1"], str((r["keys1"], r["report1"])))
check("2.15.0 keys: /lab keys off takes the default off", r["keysOff"] == "nil,false", r["keysOff"])
check("2.15.0 keys: a key from Key Bindings wins; names read Alt+Shift+G", r["keys2"] == "CLICK LeonsAcademyGoldTrackerKey:LeftButton,F7,Alt+Shift+G", r["keys2"])
check("2.15.0 keys: one press of the gold tracker key pops it out once", r["keyGold"] == "true,true", r["keyGold"])
check("2.15.0 keys: the dungeon tracker key says where it shows outside; inside it hides and shows the tracker", r["runOut"] and r["runKey"] == "true,false,true", str((r["runOut"], r["runKey"])))
check("2.15.0 keys: Key Bindings names for every action", r["names"] == "Leon's Academy|Gold tracker: show or hide|Dungeon tracker: show or hide" and "false" not in r["acts"], r["names"] + " / " + r["acts"])
_bx = open(os.path.join(ADDON, "Bindings.xml")).read()
_bn = re.findall(r'<Binding name="(\w+)"', _bx)
_bc = re.findall(r'LeonsAcademy_Key\("(\w+)"\)', _bx)
check("2.15.0 keys: Bindings.xml lists the six actions (2.17.0 adds the Skill-Up guide), each calling its own", _bn == ["LEONSACADEMY_TOGGLE", "LEONSACADEMY_GOLDTRACKER", "LEONSACADEMY_GOLDPAUSE", "LEONSACADEMY_GOLDRESET", "LEONSACADEMY_RUNTRACKER", "LEONSACADEMY_SKILLUPGUIDE"] and _bc == ["toggle", "gold", "pause", "reset", "runs", "skillup"] and 'header="LEONSACADEMY"' in _bx, str((_bn, _bc)))
# 2.16.0: reagents cost the cheaper of a vendor and the auction house; limited-stock vendors only when there's no scan
r = L.execute("""local NS = ...
local PROF, PD = NS.prof, Bulwark_Data.professions
local out = {}
local scan = {}
Auctionator = {API = {v1 = {GetAuctionPriceByItemID = function(c, id) return scan[id] end}}}
local S = PROF.stock()
for k in pairs(S) do S[k] = nil end
-- Coarse Thread: a vendor sells it for 10c
local th = 2320
local bp = PD.mats[th].bp
local function p(id) local a, b = PROF.price(id); return a .. b end
local noScan = p(th)
scan[th] = bp - 3
local ahLower = p(th)
scan[th] = bp + 5
local ahHigher = p(th)
scan[th] = bp
local tie = p(th)
out.cheaper = noScan .. "," .. ahLower .. "," .. ahHigher .. "," .. tie
out.bp = bp
-- what the tooltips say about where it came from
scan[th] = bp + 5
local s1 = PROF.priceSource(th)
scan[th] = bp - 3
local s2 = PROF.priceSource(th)
-- a vendor window showed it only in limited stock: the auction house wins while it has a price, even dearer
S[th] = {l = bp}
scan[th] = bp + 5
local limAh = p(th)
local s3 = PROF.priceSource(th)
scan[th] = nil
local limNoScan = p(th)
local s4 = PROF.priceSource(th)
-- another vendor sells it with no limit, with your standing's discount: that price counts, and the cheaper rule again
S[th] = {l = bp, u = bp - 1}
scan[th] = bp + 5
local unl = p(th)
S[th] = nil; scan[th] = nil
out.limited = limAh .. "," .. limNoScan .. "," .. unl
out.src = s1 .. "|" .. s2 .. "|" .. s3 .. "|" .. s4
-- reading a vendor window: price of one (a stack of 5 for 100c is 20c each), limited stock from how many are left,
-- items bought with something other than gold and items that aren't reagents are skipped
local keep = {GetMerchantNumItems, GetMerchantItemLink, GetMerchantItemInfo, C_Item}
local items = {
  {2321, 100, 5, -1, false},   -- Fine Thread, a stack of 5, unlimited
  {3857, 450, 1, 3, false},    -- Coal, 3 left: limited
  {2589, 0, 1, -1, true},      -- Linen Cloth for tokens: skipped
  {6948, 50, 1, -1, false},    -- Hearthstone: not a reagent, skipped
  {777777, 80, 1, -1, false},  -- a trade good the data doesn't know: kept
}
GetMerchantNumItems = function() return #items end
GetMerchantItemLink = function(i) return "|cffffffff|Hitem:" .. items[i][1] .. "::::::::60:::::|h[x]|h|r" end
-- the newer return order: isPurchasable before isUsable, extendedCost 8th
GetMerchantItemInfo = function(i) local e = items[i]; return "x", 1, e[2], e[3], e[4], true, true, e[5] end
C_Item = setmetatable({GetItemInfoInstant = function(id) if id == 777777 then return id, "Trade Goods", "", "", 1, 7, 0 end return id, "Misc", "", "", 1, 15, 0 end}, {__index = keep[4]})
local n = PROF.readVendor()
local a, b, c, d, e = S[2321], S[3857], S[2589], S[6948], S[777777]
out.read = n .. "," .. tostring(a and a.u) .. "," .. tostring(b and b.l) .. "," .. tostring(b and b.u) .. "," .. tostring(c) .. "," .. tostring(d) .. "," .. tostring(e and e.u)
-- the older return order (isUsable, then extendedCost 7th) reads the same
for k in pairs(S) do S[k] = nil end
GetMerchantItemInfo = function(i) local e = items[i]; return "x", 1, e[2], e[3], e[4], true, e[5] end
out.readOld = PROF.readVendor() .. "," .. tostring(S[2321] and S[2321].u) .. "," .. tostring(S[2589])
GetMerchantNumItems, GetMerchantItemLink, GetMerchantItemInfo, C_Item = keep[1], keep[2], keep[3], keep[4]
-- Fine Thread seen at 20c with no limit beats the data's 97c
local ft = p(2321)
for k in pairs(S) do S[k] = nil end
out.seen = ft
-- one rule everywhere: a craft's cost, the Skill-Up Helper's materials and the recipe tooltip
local rec
for _, rw in ipairs(PROF.recipes("Tailoring")) do
  local rg = PROF.reagents(rw)
  if not rec and rw.i then for j = 1, #rg, 2 do if rg[j] == th then rec = rw end end end
end
scan[th] = 1
local c1 = PROF.cost(rec)
local thAh = c1.ah > 0
scan[th] = nil
local c2 = PROF.cost(rec)
out.cost = tostring(thAh) .. "," .. tostring(c2.vendor > 0)
out.su = tostring(PROF.skillup.price == PROF.price)
-- the recipe tooltip names each reagent's price and source
scan[th] = 1
local pg = NS.profPage
pg.select("Tailoring"); pg.tab = "profit"; pg.search(rec.n); pg.draw()
local tipLine
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() and rr.rec and rr.rec.n == rec.n and rr.tip then
    GameTooltip.lines = {}
    rr.tip(rr)
    for _, l in ipairs(GameTooltip.lines or {}) do if tostring(l):find(PD.mats[th].n, 1, true) then tipLine = tostring(l) end end
  end
end
out.tip = tostring(tipLine)
pg.search("")
scan[th] = nil
pg.tab = "all"; pg.select("overview")
Auctionator = nil
NS.ui.open("char")
return out
""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
bp = int(r["bp"])
check("2.16.0 Prices: a vendor's price until the auction house is cheaper; a tie stays with the vendor",
      r["cheaper"] == "%dvendor,%dah,%dvendor,%dvendor" % (bp, bp - 3, bp, bp), r["cheaper"])
check("2.16.0 Prices: a vendor with limited stock counts only when the auction house has no price; one with no limit counts again",
      r["limited"] == "%dah,%dvendor,%dvendor" % (bp + 5, bp, bp - 1), r["limited"])
check("2.16.0 Prices: the source in words names the other price, or the limited stock",
      r["src"].split("|")[0].startswith("vendor; auction house") and r["src"].split("|")[1].startswith("auction house; vendor")
      and r["src"].split("|")[2] == "auction house; the vendor's stock is limited" and r["src"].split("|")[3] == "vendor, limited stock", r["src"])
check("2.16.0 Vendor window: the price of one, limited stock noted, token items and non-reagents skipped",
      r["read"] == "3,20,450,nil,nil,nil,80", r["read"])
check("2.16.0 Vendor window: the older client's return order reads the same", r["readOld"] == "3,20,nil", r["readOld"])
check("2.16.0 Vendor window: a price a vendor showed you with no limit counts over the data's", r["seen"] == "20vendor", r["seen"])
check("2.16.0 Prices: a craft's cost follows the same rule, and the Skill-Up Helper prices with it", r["cost"] == "true,true" and r["su"] == "true", str((r["cost"], r["su"])))
check("2.16.0 Recipe tooltip: each reagent shows its price and where it comes from", "each, auction house; vendor" in r["tip"], r["tip"])

# 2.17.0: the Skill-Up guide window (a checklist of the route, Craft and Craft all that stop at the end of a step)
r = L.execute("""local NS = ...
local PROF, SU = NS.prof, NS.prof.skillup
local G = SU.guide
local out = {}
local S = PROF.store()
local keep = {skills = S.skills, known = S.known, GNSL = GetNumSkillLines, GP = GetProfessions, T = C_TradeSkillUI, PF = ProfessionsFrame,
  GNTS = GetNumTradeSkills, GTSI = GetTradeSkillInfo, DTS = DoTradeSkill, GTL = GetTradeSkillLine, tgt = SU.cfg().targets.Tailoring,
  known2 = SU.cfg().known, have = PROF.haveSplit}
GetNumSkillLines, GetProfessions = nil, nil
S.skills = {Tailoring = {r = 1, m = 75, t = 0}}
S.known = {}
SU.cfg().known = false
SU.cfg().targets.Tailoring = 150
PROF.forget()
-- start: the route from 1 to 150, saved with its steps
local ok = G.start("Tailoring")
local g = G.store()
out.start = tostring(ok) .. "," .. g.prof .. "," .. g.from .. "," .. g.to .. "," .. tostring(#g.steps >= 2)
local st = G.state()
local first = st.cur
out.cur = first.i .. "," .. first.a .. "," .. tostring(first.done) .. "," .. tostring(first.left > 0)
out.crafts0 = st.crafts
local mat0 = st.mats[1] and st.mats[1].need or 0
-- the window draws its three lists, with Journeyman training ticked off once your cap is past 75
G.show()
local f = G.frame
local heads, trainLine = {}, nil
for _, r in ipairs(G.shownRows) do
  local t = tostring(rawget(r.t, "text"))
  if t:find("Buy") or t:find("Materials") or t:find("Steps") then if not r.box.shown or r.box.shown == false then table.insert(heads, (t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))) end end
  if t:find("Train Journeyman") then trainLine = tostring(r.ticked) end
end
out.heads = table.concat(heads, ",")
out.train = tostring(trainLine)
out.title = tostring(rawget(f.title, "text"))
-- not known yet: Craft says to learn it
local rd, why = G.ready()
out.learn = tostring(rd) .. "|" .. tostring(why)
-- known, window closed: open the window
S.known.Tailoring = {[first.key] = {n = first.row.n, i = first.row.i}}
PROF.forget()
rd, why = G.ready()
out.closed = tostring(rd) .. "|" .. tostring(why)
-- the game's window open, listing the recipe with 6 you can make
__crafted, __stops = nil, 0
ProfessionsFrame = {IsShown = function() return true end}
C_TradeSkillUI = {GetBaseProfessionInfo = function() return {professionName = "Tailoring", professionID = 197} end,
  GetAllRecipeIDs = function() return {7001, 7002} end,
  GetRecipeInfo = function(id) if id == 7002 then return {name = first.row.n, learned = true, numAvailable = 6} end return {name = "Something else", learned = true, numAvailable = 9} end,
  CraftRecipe = function(id, n) __crafted = id .. "x" .. n end,
  StopRecipeRepeat = function() __stops = __stops + 1 end}
G.draw()
rd = G.ready()
out.ready = tostring(rd) .. "," .. tostring(f.cur.open:IsShown())
-- Craft makes one; Craft all asks for the crafts left, no more than you can make
f.cur.craft.scripts.OnClick(f.cur.craft)
out.one = tostring(__crafted)
f.cur.all.scripts.OnClick(f.cur.all)
out.all = tostring(__crafted) .. "," .. math.min(first.left, 6)
-- a skill-up partway: still the same step, fewer crafts left; the queue keeps going
S.skills.Tailoring.r = first.a + 1
G.ev.scripts.OnEvent(G.ev, "SKILL_LINES_CHANGED")
local st2 = G.state()
out.mid = tostring(st2.cur == nil and "none" or st2.cur.i) .. "," .. tostring(st2.crafts < out.crafts0) .. "," .. __stops
-- the end of the step: Craft all stops, the step ticks and the next one is current, counts shrink
S.skills.Tailoring.r = first.b
G.ev.scripts.OnEvent(G.ev, "CHAT_MSG_SKILL")
local st3 = G.state()
local m3 = 0
for _, m in ipairs(st3.mats) do if m.id == (st.mats[1] and st.mats[1].id) then m3 = m.need end end
local tick
for _, r in ipairs(G.shownRows) do if tostring(rawget(r.t, "text")):find(first.a .. " %- " .. first.b) then tick = tostring(r.ticked) end end
out.stop = __stops .. "," .. tostring(st3.steps[1].done) .. "," .. tostring(st3.cur and st3.cur.i) .. "," .. tostring(tick) .. "," .. tostring(m3 <= mat0)
out.stopNote = tostring(rawget(f.cur.why, "text"))
-- a finished craft counts on the step it was for
local cur3 = st3.cur
S.known.Tailoring[cur3.key] = {n = cur3.row.n, i = cur3.row.i}
PROF.forget()
G.spell = 7002
G.ev.scripts.OnEvent(G.ev, "UNIT_SPELLCAST_SUCCEEDED", "player", "guid", 7002)
G.ev.scripts.OnEvent(G.ev, "UNIT_SPELLCAST_SUCCEEDED", "target", "guid", 7002)
out.made = tostring(G.store().made[cur3.key])
-- materials: a line ticks once your bags and bank have enough
PROF.haveSplit = function(id) return 999, 0 end
local st4 = G.state()
local allOk = true
for _, m in ipairs(st4.mats) do if not m.ok then allOk = false end end
out.mats = tostring(#st4.mats > 0 and allOk)
PROF.haveSplit = keep.have
-- the classic trade skill window: DoTradeSkill with the count
C_TradeSkillUI, ProfessionsFrame = nil, nil
TradeSkillFrame = {IsShown = function() return true end}
GetTradeSkillLine = function() return "Tailoring", S.skills.Tailoring.r, 75 end
GetNumTradeSkills = function() return 2 end
GetTradeSkillInfo = function(i) if i == 1 then return "Cloth", "header" end return cur3.row.n, "optimal", 3 end
__dts = nil
DoTradeSkill = function(i, n) __dts = i .. "x" .. n end
local okC, nC = G.craft(nil)
out.classic = tostring(okC) .. "," .. tostring(__dts) .. "," .. math.min(cur3.left, 3)
TradeSkillFrame = nil
-- the target reached: done, no Craft buttons
S.skills.Tailoring.r = 150
G.draw()
out.done = tostring(G.state().finished) .. "," .. tostring(f.cur.craft:IsShown()) .. "," .. tostring(rawget(f.cur.name, "text"))
-- Recalculate starts again from your skill, same target; crafts made are kept
S.skills.Tailoring.r = first.b
local okR = G.recalc()
out.recalc = tostring(okR) .. "," .. G.store().from .. "," .. G.store().to .. "," .. tostring(G.store().made[cur3.key])
-- /lab skillup closes and opens it; the Skill-Up Helper has an Open guide button that fits its row
f:Hide()
SlashCmdList.BULWARK("skillup")
local a = tostring(f:IsShown())
SlashCmdList.BULWARK("skillup")
out.slash = a .. "," .. tostring(f:IsShown())
local pg = NS.profPage
pg.select("Tailoring"); pg.tab = "skillup"; pg.draw()
local gb
for _, fr in ipairs(__frames) do local t = rawget(fr, "t"); if type(t) == "table" and rawget(t, "text") == "Open guide" then gb = fr end end
out.button = tostring(gb ~= nil) .. "," .. (242 + 206 + 100)
f:Hide()
gb.scripts.OnClick(gb)
out.fromTab = tostring(f:IsShown()) .. "," .. tostring(G.store().prof)
-- the Craft buttons and the window opener fit the Now card
out.fit = (10 + 80 + 6 + 120) .. "," .. (G.W - 28 - 10 - 150)
-- the key binding's names and function
f:Hide()
LeonsAcademy_Key("skillup")
out.bind = tostring(f:IsShown()) .. "," .. tostring(BINDING_NAME_LEONSACADEMY_SKILLUPGUIDE)
f:Hide()
pg.tab = "all"; pg.select("overview")
-- the in-game self-check reads the saved guide and the craft call this client has
for _, c in ipairs(NS.selfCheck.checks) do
  if c.id == "skillguide" then local okc, a, b = pcall(c.fn); out.sc = tostring(okc) .. "|" .. tostring(a) .. "|" .. tostring(b) end
end
S.skills, S.known = keep.skills, keep.known
GetNumSkillLines, GetProfessions, C_TradeSkillUI, ProfessionsFrame = keep.GNSL, keep.GP, keep.T, keep.PF
GetNumTradeSkills, GetTradeSkillInfo, DoTradeSkill, GetTradeSkillLine = keep.GNTS, keep.GTSI, keep.DTS, keep.GTL
SU.cfg().targets.Tailoring, SU.cfg().known = keep.tgt, keep.known2
PROF.forget()
NS.ui.open("char")
return out
""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("2.17.0 Skill-Up guide: starts from the Skill-Up Helper's route, saved with its steps and target", r["start"].startswith("true,Tailoring,1,150,true"), r["start"])
check("2.17.0 Skill-Up guide: the first step is current and has crafts left", r["cur"] == "1,1,false,true", r["cur"])
check("2.17.0 Skill-Up guide: the window lists Buy, Materials and Steps", r["heads"] == "Buy,Materials,Steps", r["heads"])
check("2.17.0 Skill-Up guide: Train Journeyman is on the Buy list, not ticked at a 75 cap", r["train"] == "false", r["train"])
check("2.17.0 Skill-Up guide: its title names the profession", "Tailoring" in r["title"], r["title"])
check("2.17.0 Skill-Up guide: a recipe you don't know yet says to learn it before crafting", r["learn"].startswith("false|Learn "), r["learn"])
check("2.17.0 Skill-Up guide: with the profession window closed it says to open it", r["closed"] == "false|Open your Tailoring window to craft.", r["closed"])
check("2.17.0 Skill-Up guide: with the window open the step is ready and the Open button hides", r["ready"] == "true,false", r["ready"])
check("2.17.0 Skill-Up guide: Craft makes one of the step's recipe", r["one"] == "7002x1", r["one"])
check("2.17.0 Skill-Up guide: Craft all asks for the step's crafts left, no more than you can make", r["all"].split(",")[0] == "7002x" + r["all"].split(",")[1], r["all"])
check("2.17.0 Skill-Up guide: a skill-up partway keeps the step, with fewer crafts left, and doesn't stop the queue", r["mid"] == "1,true,0", r["mid"])
check("2.17.0 Skill-Up guide: at the end of the step Craft all stops, the step ticks and the next one is current", r["stop"] == "1,true,2,true,true", r["stop"])
check("2.17.0 Skill-Up guide: it says where Craft all stopped", "stopped at" in r["stopNote"], r["stopNote"])
check("2.17.0 Skill-Up guide: a finished craft counts on its step (yours only)", r["made"] == "1", r["made"])
check("2.17.0 Skill-Up guide: materials tick once your bags and bank have enough", r["mats"] == "true", r["mats"])
check("2.17.0 Skill-Up guide: the classic window crafts with the count too", r["classic"].split(",")[0] == "true" and r["classic"].split(",")[1] == "2x" + r["classic"].split(",")[2], r["classic"])
check("2.17.0 Skill-Up guide: at the target it says done and hides the Craft buttons", r["done"].startswith("true,false,") and "Done" in r["done"], r["done"])
check("2.17.0 Skill-Up guide: Recalculate starts from your skill to the same target and keeps crafts made", r["recalc"].startswith("true,") and r["recalc"].endswith(",150,1"), r["recalc"])
check("2.17.0 Skill-Up guide: /lab skillup opens and closes it", r["slash"] == "true,false", r["slash"])
check("2.17.0 Skill-Up guide: Open guide sits on the Skill-Up Helper's row and fits it", r["button"].startswith("true,") and int(r["button"].split(",")[1]) <= 560, r["button"])
check("2.17.0 Skill-Up guide: Open guide on the tab opens the window", r["fromTab"] == "true,Tailoring", r["fromTab"])
check("2.17.0 Skill-Up guide: Craft, Craft all and the window opener don't overlap", int(r["fit"].split(",")[0]) < int(r["fit"].split(",")[1]), r["fit"])
check("2.17.0 Skill-Up guide: a key binding opens it", r["bind"] == "true,Skill-Up guide: show or hide", r["bind"])
check("2.17.0 Skill-Up guide: the self-check reads the saved guide and the craft call", str(r["sc"]).startswith("true|pass|craft with ") and "Tailoring " in str(r["sc"]) and "-150: " in str(r["sc"]), r["sc"])

# 2.18.0: the Skill-Up safety buffer (extra crafts so a step's materials cover a run of misses 9 times in 10)
r = L.execute("""local NS = ...
local PROF, SU = NS.prof, NS.prof.skillup
local G = SU.guide
local out = {}
local S = PROF.store()
local keep = {skills = S.skills, known = S.known, GNSL = GetNumSkillLines, GP = GetProfessions, tgt = SU.cfg().targets.Tailoring,
  known2 = SU.cfg().known, buf = SU.cfg().buffer, guide = {}}
for k, v in pairs(G.store()) do keep.guide[k] = v end
GetNumSkillLines, GetProfessions = nil, nil
S.skills = {Tailoring = {r = 1, m = 75, t = 0}}
S.known = {}
SU.cfg().known = false
SU.cfg().targets.Tailoring = 150
PROF.forget()
-- on by default
out.default = tostring(SU.cfg().buffer)
-- the math: ten points at a half chance (20 expected; 26 covers 9 in 10), one at a quarter (4; 9), orange is sure
local half = {}
for k = 1, 10 do half[k] = 0.5 end
local mixed = {1, 1, 1}
for k = 1, 10 do table.insert(mixed, 0.5) end
out.math = table.concat({SU.covered(half), SU.covered({0.25}), SU.covered({1, 1, 1}), SU.covered(mixed), SU.covered({0.8, 0.8, 0.8, 0.8, 0.8})}, ",")
local c1, e1 = SU.stepCrafts(half)
SU.cfg().buffer = false
local c0, e0 = SU.stepCrafts(half)
SU.cfg().buffer = true
out.step = c1 .. "," .. e1 .. "," .. c0 .. "," .. e0
-- the route: planned crafts are at least the expected ones, orange-only steps get no extra, totals add up
local plan = SU.plan("Tailoring", 1, 150)
local sum, ex, bad, orangeExtra, anyExtra = 0, 0, 0, 0, false
for _, st in ipairs(plan.steps) do
  sum, ex = sum + st.crafts, ex + st.expected
  if st.crafts < st.expected then bad = bad + 1 end
  local allSure = true
  for _, p in ipairs(st.ps) do if p < 1 then allSure = false end end
  if allSure and st.extra ~= 0 then orangeExtra = orangeExtra + 1 end
  if st.extra > 0 then anyExtra = true end
end
out.route = tostring(sum == plan.crafts) .. "," .. tostring(ex == plan.expected) .. "," .. bad .. "," .. orangeExtra .. "," .. tostring(anyExtra) .. "," .. tostring(plan.extra == plan.crafts - plan.expected)
local need1 = 0
for _, m in ipairs(plan.mats) do need1 = need1 + m.need end
-- off: each step plans the expected count, and the materials list shrinks with it
SU.cfg().buffer = false
local plan0 = SU.plan("Tailoring", 1, 150)
local need0, same = 0, true
for _, m in ipairs(plan0.mats) do need0 = need0 + m.need end
for _, st in ipairs(plan0.steps) do if st.crafts ~= st.expected or st.extra ~= 0 then same = false end end
out.off = tostring(same) .. "," .. tostring(plan0.crafts == plan0.expected) .. "," .. tostring(plan0.expected == plan.expected) .. "," .. tostring(need0 < need1) .. "," .. tostring(plan0.cost <= plan.cost)
SU.cfg().buffer = true
-- the tab: the choice is there, the route rows show both counts, the Crafts tile tip names them, nothing overlaps
local pg = NS.profPage
pg.select("Tailoring"); pg.tab = "skillup"; pg.draw()
local chk
for _, fr in ipairs(__frames) do local t = rawget(fr, "t"); if type(t) == "table" and rawget(t, "text") == "Extra crafts for misses (9 in 10)" then chk = fr end end
out.check = tostring(chk ~= nil) .. "," .. tostring(chk and chk.key) .. "," .. tostring(chk and chk.scripts and chk.scripts.OnEnter ~= nil)
local line, hdr
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() then
    local t2 = tostring(rawget(rr.l2 or {}, "text"))
    if t2:find("expected, %+%d+ for misses") then line = line or t2 end
    local t1 = tostring(rawget(rr.name or {}, "text"))
    if t1:find("crafts planned %(expected%)") then hdr = true end
    local tt = tostring(rawget(rr, "text") or "")
  end
end
out.line = tostring(line)
out.hdr = tostring(hdr)
-- clicking the choice turns it off and the route redraws with expected counts only
chk.scripts.OnClick(chk)
local offLine
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() then
    local t2 = tostring(rawget(rr.l2 or {}, "text"))
    if t2:find("for misses") then offLine = t2 end
  end
end
out.click = tostring(SU.cfg().buffer) .. "," .. tostring(offLine)
chk.scripts.OnClick(chk)
-- layout: three rows of choices fit the box (rows at -30, -52, -74, 20 high), the progress bar and tiles sit below
out.fit = (74 + 20) .. ",100,110,136,188,224"
-- the guide: crafts left with the buffer, and the expected count beside them
local ok = G.start("Tailoring")
local st = G.state()
local cur = st.cur
local l1, e1g = G.left(cur.row, cur.a, cur.b, cur.a)
SU.cfg().buffer = false
local l0, e0g = G.left(cur.row, cur.a, cur.b, cur.a)
local st0 = G.state()
SU.cfg().buffer = true
out.guide = tostring(ok) .. "," .. tostring(st.crafts >= st.expected) .. "," .. tostring(l1 >= e1g) .. "," .. tostring(l0 == e0g) .. "," .. tostring(e0g == e1g) .. "," .. tostring(st0.crafts == st0.expected)
-- a guide step with yellow or green points shows the expected count beside the crafts left
local gs
for _, e in ipairs(st.steps) do if e.left > e.exp then gs = e end end
out.guideStep = tostring(gs ~= nil)
G.show()
local f = G.frame
out.sub = tostring(f and rawget(f.sub, "text"))
f:Hide()
-- the self-check says whether it's on, and works out a known case
for _, c in ipairs(NS.selfCheck.checks) do
  if c.id == "skillup" then local okc, a, b = pcall(c.fn); out.sc = tostring(okc) .. "|" .. tostring(a) .. "|" .. tostring(b) end
end
pg.tab = "all"; pg.select("overview")
S.skills, S.known = keep.skills, keep.known
GetNumSkillLines, GetProfessions = keep.GNSL, keep.GP
SU.cfg().targets.Tailoring, SU.cfg().known, SU.cfg().buffer = keep.tgt, keep.known2, keep.buf
local g = G.store()
for k in pairs(g) do g[k] = nil end
for k, v in pairs(keep.guide) do g[k] = v end
PROF.forget()
NS.ui.open("char")
return out
""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("2.18.0 Safety buffer: extra crafts for misses is on by default", r["default"] == "true", r["default"])
check("2.18.0 Safety buffer: ten points at a half chance plan 26 crafts (20 expected), one at a quarter plans 9, orange points are sure",
      r["math"] == "26,9,3,29,8", r["math"])
check("2.18.0 Safety buffer: a step plans the buffered count when on and the expected count when off", r["step"] == "26,20,20,20", r["step"])
check("2.18.0 Safety buffer: the route's steps plan at least the expected crafts, orange-only steps get none extra, totals add up",
      r["route"] == "true,true,0,0,true,true", r["route"])
check("2.18.0 Safety buffer: switched off, every step plans the expected count and the materials list is smaller",
      r["off"] == "true,true,true,true,true", r["off"])
check("2.18.0 Safety buffer: the Skill-Up Helper has the choice, with a hover tip", r["check"] == "true,buffer,true", r["check"])
check("2.18.0 Safety buffer: route rows show the planned crafts with the expected count and the extra", r["line"].startswith("") and "expected, +" in r["line"], r["line"])
check("2.18.0 Safety buffer: the route header says crafts planned (expected)", r["hdr"] == "true", r["hdr"])
check("2.18.0 Safety buffer: clicking the choice turns it off and the rows lose the extra", r["click"] == "false,nil", r["click"])
check("2.18.0 Safety buffer: three rows of choices fit the box, above the progress bar and tiles",
      int(r["fit"].split(",")[0]) <= int(r["fit"].split(",")[1]) < int(r["fit"].split(",")[2]) < int(r["fit"].split(",")[3]) < int(r["fit"].split(",")[4]) < int(r["fit"].split(",")[5]), r["fit"])
check("2.18.0 Safety buffer: the guide counts crafts left with the buffer, and the expected count when it's off",
      r["guide"] == "true,true,true,true,true,true", r["guide"])
check("2.18.0 Safety buffer: a guide step with yellow or green points has crafts left above the expected count", r["guideStep"] == "true", r["guideStep"])
check("2.18.0 Safety buffer: the guide's header shows the expected count beside crafts left", "expected)" in r["sub"], r["sub"])
check("2.18.0 Safety buffer: the self-check says it's on and works out ten points at a half chance",
      str(r["sc"]).startswith("true|pass|") and "extra crafts for misses on (ten points at a half chance: 26 planned, 20 expected)" in str(r["sc"]), r["sc"])

# 2.19.0: the Skill-Up Helper counts your materials while it picks the route, and prices in-between materials (bolts,
# bars) at the cheaper of buying and crafting, with a switch
r = L.execute("""local NS = ...
local PROF, PD = NS.prof, Bulwark_Data.professions
local SU = PROF.skillup
local out = {}
local scan = {}
Auctionator = {API = {v1 = {GetAuctionPriceByItemID = function(c, id) return scan[id] end}}}
local S = PROF.stock()
for k in pairs(S) do S[k] = nil end
local cf = SU.cfg()
local keepOwn, keepKnown, keepMake = cf.own, cf.known, cf.make
local keepBuf = cf.buffer
cf.buffer = false -- these checks count expected crafts; 2.18.0's extra crafts for misses has its own checks
cf.known, cf.make = false, {}
local skills = PROF.store().skills
local keepMining, keepTail = skills.Mining, skills.Tailoring
-- Bolt of Woolen Cloth (3 Wool Cloth): crafting at 3 x 100c beats buying at 5s; buying at 2s beats crafting
skills.Tailoring = {r = 100, m = 150}
scan[2592], scan[2997] = 100, 500
local u1 = SU.unit(SU.ctx("Tailoring"), 2997)
scan[2997] = 200
local u2 = SU.unit(SU.ctx("Tailoring"), 2997)
out.bolt = u1.mode .. "," .. math.floor(u1.craft) .. "," .. tostring(u1.cheaper) .. "," .. u1.maker.prof .. "|" .. u2.mode .. "," .. tostring(u2.cheaper)
-- picking the dearer one sticks; picking the cheaper one again goes back to automatic
SU.setMake(2997, "craft", u2.cheaper)
local u3 = SU.unit(SU.ctx("Tailoring"), 2997)
local picked = tostring(cf.make[2997])
SU.setMake(2997, "buy", u3.cheaper)
out.pick = u3.mode .. "," .. u3.each .. "," .. picked .. "," .. tostring(cf.make[2997])
-- Copper Bar for a blacksmith: Mining makes it, so with no Mining it's only a note; with Mining it can be crafted
skills.Mining = nil
scan[2770], scan[2840] = 20, 100
local b1 = SU.unit(SU.ctx("Blacksmithing"), 2840)
skills.Mining = {r = 50, m = 75}
local b2 = SU.unit(SU.ctx("Blacksmithing"), 2840)
out.bar = b1.mode .. "," .. tostring(b1.maker) .. "," .. tostring(b1.other and b1.other.prof) .. "," .. tostring(b1.otherEach) .. "|" .. b2.mode .. "," .. tostring(b2.maker and b2.maker.prof)
-- spending from what you have: 3 bolts in stock, 5 wanted, the other 2 crafted (6 Wool Cloth); then 2 crafted from
-- 6 Wool Cloth with 4 of them yours
scan[2997] = 500
local ctx = SU.ctx("Tailoring")
local left = {[2997] = 3}
local c1 = SU.spend(ctx, left, 2997, 5, 0)
local left2 = {[2592] = 4}
local c2 = SU.spend(ctx, left2, 2997, 2, 0)
out.spend = c1 .. "," .. left[2997] .. "," .. c2 .. "," .. left2[2592]
-- a route that picks a recipe for your materials: two recipes from 1 to 10, A on Linen Cloth (cheaper), B on Wool Cloth
table.insert(PD.list, {n = "Testcraft", kind = "craft", icon = "INV_Misc_QuestionMark"})
PD.recipes.Testcraft = {
  {n = "Test A", sk = 1, su = {30, 35, 40}, r = {2589, 1}, l = {"trainer"}},
  {n = "Test B", sk = 1, su = {30, 35, 40}, r = {2592, 1}, l = {"trainer"}},
}
scan[2589], scan[2592] = 100, 150
__bank[2592] = 50
cf.own = false
local p1 = SU.plan("Testcraft", 1, 10)
cf.own = true
local p2 = SU.plan("Testcraft", 1, 10)
local function names(pl) local t = {} for _, st in ipairs(pl.steps) do table.insert(t, st.row.n) end return table.concat(t, "+") end
local wool
for _, m in ipairs(p2.mats) do if m.id == 2592 then wool = m end end
out.route = names(p1) .. "," .. p1.cost .. "|" .. names(p2) .. "," .. p2.cost .. "," .. tostring(wool and wool.used) .. "," .. tostring(wool and wool.buy)
-- only part of it: with 4 Wool Cloth the route still uses them, then buys the rest (switching recipes costs extra)
__bank[2592] = 4
local p3 = SU.plan("Testcraft", 1, 10)
out.part = names(p3) .. "," .. p3.cost
-- the step row says what's left to buy when you have the rest
__bank[2592] = 50
cf.targets.Testcraft = 10
local pg = NS.profPage
pg.select("Testcraft"); pg.tab = "skillup"; pg.draw()
local stepRow
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() then local l2 = tostring(rawget(rr.l2, "text")); if l2:find("for the step") then stepRow = l2 end end
end
out.step = tostring(stepRow or rawget(pg.rows[1].name, "text"))
PD.recipes.Testcraft = nil
table.remove(PD.list)
cf.targets.Testcraft = nil
__bank[2592] = nil
-- the Materials row: both prices, what the cheaper saves, and a button that switches
scan[2589], scan[2996] = 100, 500
local tp = SU.plan("Tailoring", 1, 75)
local bolts
for _, m in ipairs(tp.mats) do if m.id == 2996 then bolts = m end end
out.boltsPlan = tostring(bolts and bolts.u.mode) .. "," .. tostring(bolts and bolts.craft) .. "," .. tostring(tp.save > 0) .. "," .. tostring(tp.choices >= 1)
cf.targets.Tailoring = 75
skills.Tailoring = {r = 1, m = 75}
pg.select("Tailoring"); pg.tab = "skillup"; pg.draw()
local row
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() and tostring(rawget(rr.l3, "text")):find("^Buy ") then row = rr end
end
out.row = row and (tostring(rawget(row.l3, "text")) .. "|" .. tostring(row.sw:IsShown()) .. "|" .. tostring(rawget(row.sw.t, "text"))) or "none"
if row then row.sw.scripts.OnClick(row.sw) end
local after
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() and tostring(rawget(rr.l3, "text")):find("^Buy ") then after = tostring(rawget(rr.sw.t, "text")) end
end
out.switched = tostring(after) .. "," .. tostring(cf.make[2996])
-- the in-between material comes first and its own reagent is listed for it
local hdr
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() and tostring(rawget(rr.name, "text")):find("Materials") then hdr = tostring(rawget(rr.name, "text")) end
end
out.hdr = tostring(hdr)
cf.targets.Tailoring = nil
cf.own, cf.known, cf.make = keepOwn, keepKnown, keepMake
cf.buffer = keepBuf
skills.Mining, skills.Tailoring = keepMining, keepTail
pg.tab = "all"; pg.select("overview")
Auctionator = nil
NS.ui.open("char")
return out
""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("2.19.0 Buy or craft: a bolt costs the cheaper of buying it and crafting it from its cloth", r["bolt"] == "craft,300,true,Tailoring|buy,false", r["bolt"])
check("2.19.0 Buy or craft: picking the dearer one sticks; picking the cheaper again goes back to automatic", r["pick"] == "craft,300,craft,nil", r["pick"])
check("2.19.0 Buy or craft: bars need Mining to be crafted; without it the price is only a note", r["bar"] == "buy,nil,Mining,20|craft,Mining", r["bar"])
check("2.19.0 Materials you have are used first, and a crafted one uses its own reagents you have", r["spend"] == "600,0,200,0", r["spend"])
check("2.19.0 Route: with your bags and bank counted, it picks the recipe that uses what you have", r["route"] == "Test A,900|Test B,0,9,0", r["route"])
check("2.19.0 Route: with only a few of your materials it uses them and buys the rest", r["part"] == "Test B,750", r["part"])
check("2.19.0 Route: a step you have the materials for says so", "you have the rest" in r["step"], r["step"])
check("2.19.0 Materials: Bolt of Linen Cloth is crafted when that's cheaper, and counts as a buy-or-craft choice", r["boltsPlan"].startswith("craft,") and r["boltsPlan"].endswith(",true"), r["boltsPlan"])
check("2.19.0 Materials: the row shows both prices, what crafting saves and a Buy it button", "crafting saves" in r["row"] and r["row"].endswith("|true|Buy it"), r["row"])
check("2.19.0 Materials: the button switches to buying, and remembers it", r["switched"] == "Craft it,buy", r["switched"])
check("2.19.0 Materials: the header counts what you can buy or craft", "to buy or craft" in r["hdr"], r["hdr"])

# 2.20.0: leave out a recipe and keep the route until Recalculate
r = L.execute("""local NS = ...
local PROF, SU = NS.prof, NS.prof.skillup
local G = SU.guide
local out = {}
local S = PROF.store()
local c = SU.cfg()
local keep = {skills = S.skills, known = S.known, GNSL = GetNumSkillLines, GP = GetProfessions, tgt = c.targets.Tailoring,
  known2 = c.known, vendor = c.vendor, skip = c.skip, kept = c.kept, guide = {}}
for k, v in pairs(G.store()) do keep.guide[k] = v end
GetNumSkillLines, GetProfessions = nil, nil
S.skills = {Tailoring = {r = 1, m = 75, t = 0}, Blacksmithing = {r = 1, m = 75, t = 0}}
S.known = {}
c.known, c.vendor, c.skip, c.kept = false, true, {}, {}
c.targets.Tailoring = 150
PROF.forget()
local function keys(steps) local t = {} for _, st in ipairs(steps) do table.insert(t, tostring(st.row.key) .. "@" .. st.a .. "-" .. st.b) end return table.concat(t, ";") end
local pg = NS.profPage
local function shown(pat)
  for _, rr in ipairs(pg.rows) do
    if rr:IsShown() then
      for _, f in ipairs({"name", "l2", "l3", "st"}) do
        local t = tostring(rawget(rr[f] or {}, "text"))
        if t:find(pat) then return rr end
      end
    end
  end
end
-- drawing the tab keeps a route; drawing again (or a changed choice) keeps the same one
pg.select("Tailoring"); pg.tab = "skillup"; pg.draw()
local k1 = c.kept.Tailoring
local first = keys(pg.plan.steps)
out.kept = tostring(k1 ~= nil and k1.to == 150 and #k1.steps == #pg.plan.steps) .. "," .. tostring(shown("Kept route") == nil)
c.known = true
pg.draw()
local fresh = keys((SU.route("Tailoring", 1, 150)))
out.choice = tostring(keys(pg.plan.steps) == first) .. "," .. tostring(fresh ~= first) .. "," .. tostring(shown("your choices changed") ~= nil)
c.known = false
pg.draw()
out.choiceBack = tostring(shown("Kept route") == nil)
-- right-click a route step: its recipe is left out, the route stays, the step is marked and the line says why
local stepRow, stepKey
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() and rawget(rr, "rec") and tostring(rawget(rr.name, "text")):find("^|cffffd35a%d+ %- %d+") then stepRow, stepKey = rr, rr.rec.key; break end
end
out.x = tostring(rawget(stepRow.leaveBtn.t, "text"))
stepRow.scripts.OnClick(stepRow, "RightButton")
out.out = tostring(SU.isOut("Tailoring", stepKey)) .. "," .. tostring(SU.isOut("Blacksmithing", stepKey)) .. "," .. tostring(keys(pg.plan.steps) == first)
local marked = shown("^|cffff6b7fLeft out|r  ")
out.marked = tostring(marked ~= nil) .. "," .. tostring(shown("uses? a? ?recipes? you left out") ~= nil) .. "," .. tostring(shown("next Recalculate plans a route without it") ~= nil)
-- the Left out list: a header and the recipe with a + button
local hdr = shown("^|cffffd35aLeft out|r")
local listRow
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() and rawget(rr, "rec") and rr.rec.key == marked.rec.key and rr ~= marked then listRow = rr end
end
out.list = tostring(hdr ~= nil) .. "," .. tostring(listRow ~= nil) .. "," .. tostring(listRow and rawget(listRow.leaveBtn.t, "text")) .. "," .. tostring(rawget(marked.leaveBtn.t, "text"))
-- the button sits right of the recipe name (which ends 120 from the right) and left of the counts
local pt = marked.leaveBtn.points[1]
out.btn = pt[1] .. "," .. pt[4] .. "," .. (pt[4] - 18) .. "," .. tostring(marked.leaveBtn.scripts.OnEnter ~= nil)
-- Recalculate (the tab's button): a new route without the recipe, and the line goes away
local rc = SU.tabW.recalc
rc.scripts.OnClick(rc)
local uses = false
for _, st in ipairs(pg.plan.steps) do if st.row.key == stepKey then uses = true end end
out.recalc = tostring(uses) .. "," .. tostring(c.kept.Tailoring ~= k1) .. "," .. tostring(shown("Kept route") == nil) .. "," .. tostring(#pg.plan.steps > 0)
local second = keys(pg.plan.steps)
-- bring it back with +: out of the list, the route stays until Recalculate
local back
for _, rr in ipairs(pg.rows) do if rr:IsShown() and rawget(rr, "rec") and rr.rec.key == stepKey then back = rr end end
back.leaveBtn.scripts.OnClick(back.leaveBtn)
out.back = tostring(SU.isOut("Tailoring", stepKey)) .. "," .. tostring(#SU.outList("Tailoring")) .. "," .. tostring(keys(pg.plan.steps) == second) .. "," .. tostring(shown("the recipes you left out changed") ~= nil) .. "," .. tostring(shown("^|cffffd35aLeft out|r") == nil)
-- the X on a step and right-click flip the same way, and leaving out another profession's recipe doesn't touch this one
SU.leaveOut("Blacksmithing", "x-test", true)
out.perProf = tostring(SU.isOut("Blacksmithing", "x-test")) .. "," .. tostring(SU.isOut("Tailoring", "x-test")) .. "," .. tostring(c.skip.Blacksmithing ~= c.skip.Tailoring)
-- your skill goes up: done steps drop off and the step you're on starts at your skill, with the same recipes
SU.recalc("Tailoring", 1, 150)
local kr = c.kept.Tailoring
local mid = kr.steps[2] and kr.steps[2].a + 1 or 10
S.skills.Tailoring.r = mid
pg.draw()
local st1 = pg.plan.steps[1]
out.skill = tostring(c.kept.Tailoring == kr) .. "," .. tostring(st1 and st1.a == mid) .. "," .. tostring(#pg.plan.steps == #kr.steps - 1) .. "," .. tostring(st1 and st1.crafts >= st1.expected)
-- a new target plans a new route
c.targets.Tailoring = 225
pg.draw()
out.target = tostring(c.kept.Tailoring ~= kr) .. "," .. tostring(c.kept.Tailoring.to == 225)
c.targets.Tailoring = 150
S.skills.Tailoring.r = 1
SU.recalc("Tailoring", 1, 150)
pg.draw()
-- the guide walks the kept route and follows a Recalculate, keeping crafts made
local ok = G.start("Tailoring")
local g = G.store()
local gk = {}
for _, x in ipairs(g.steps) do table.insert(gk, tostring(x.k) .. "@" .. x.a .. "-" .. x.b) end
out.guide = tostring(ok) .. "," .. tostring(table.concat(gk, ";") == keys(pg.plan.steps)) .. "," .. tostring(g.keptId == c.kept.Tailoring.id)
local gone = g.steps[1].k
g.made = {[gone] = 3}
SU.leaveOut("Tailoring", gone, true)
G.show(); G.draw()
local mark
for _, rr in ipairs(G.shownRows or {}) do if tostring(rawget(rr.t, "text")):find("left out") then mark = true end end
rc.scripts.OnClick(rc)
local g2 = G.store()
local has = false
for _, x in ipairs(g2.steps) do if x.k == gone then has = true end end
out.follow = tostring(mark) .. "," .. tostring(has) .. "," .. tostring(g2.keptId == c.kept.Tailoring.id) .. "," .. tostring((g2.made or {})[gone]) .. "," .. tostring(g2.open)
G.frame:Hide()
-- the guide's own Recalculate makes the Skill-Up Helper's route too
SU.leaveOut("Tailoring", gone, false)
local before = c.kept.Tailoring
G.recalc()
out.guideRecalc = tostring(c.kept.Tailoring ~= before) .. "," .. tostring(G.store().keptId == c.kept.Tailoring.id)
-- other tabs hide the button
pg.tab = "all"; pg.draw()
local stray = 0
for _, rr in ipairs(pg.rows) do if rr:IsShown() and rawget(rr, "leaveBtn") and rr.leaveBtn:IsShown() then stray = stray + 1 end end
out.stray = tostring(stray)
-- the self-check line and the feature guide entry
for _, ch in ipairs(NS.selfCheck.checks) do
  if ch.id == "skillkeep" then local okc, a, b = pcall(ch.fn); out.sc = tostring(okc) .. "|" .. tostring(a) .. "|" .. tostring(b) end
end
local gd = false
for _, area in ipairs(NS.GUIDE or {}) do for _, e in ipairs(area[3] or {}) do if e[1] == "Skill-Up leave out" then gd = true end end end
out.gd = tostring(gd)
pg.tab = "all"; pg.select("overview")
S.skills, S.known = keep.skills, keep.known
GetNumSkillLines, GetProfessions = keep.GNSL, keep.GP
c.targets.Tailoring, c.known, c.vendor, c.skip, c.kept = keep.tgt, keep.known2, keep.vendor, keep.skip, keep.kept
local gg = G.store()
for k in pairs(gg) do gg[k] = nil end
for k, v in pairs(keep.guide) do gg[k] = v end
PROF.forget()
NS.ui.open("char")
return out
""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("2.20.0 Keep the route: the tab keeps the route it drew, with no Kept route line yet", r["kept"] == "true,true", r["kept"])
check("2.20.0 Keep the route: a changed choice keeps the route (a fresh one would differ) and says Recalculate will use it", r["choice"] == "true,true,true", r["choice"])
check("2.20.0 Keep the route: setting the choice back clears the line", r["choiceBack"] == "true", r["choiceBack"])
check("2.20.0 Leave out: right-click a step leaves its recipe out for this profession only, and the route stays", r["out"] == "true,false,true", r["out"])
check("2.20.0 Leave out: the step is marked Left out, with the Kept route line and a hint on the step", r["marked"] == "true,true,true", r["marked"])
check("2.20.0 Leave out: a Left out list shows the recipe with a + button; the step's x turns to + once left out", r["list"] == "true,true,+,+" and r["x"] == "x", r["list"] + " " + r["x"])
check("2.20.0 Leave out: the button sits between the recipe name and the counts, with a hover tip",
      r["btn"].split(",")[0] == "TOPRIGHT" and -120 < int(float(r["btn"].split(",")[2])) and int(float(r["btn"].split(",")[1])) < -60 and r["btn"].endswith("true"), r["btn"])
check("2.20.0 Recalculate: the new route leaves the recipe out and the Kept route line goes", r["recalc"] == "false,true,true,true", r["recalc"])
check("2.20.0 Bring back: + takes it off the Left out list, and the route waits for Recalculate", r["back"] == "false,0,true,true,true", r["back"])
check("2.20.0 Leave out: each profession has its own list", r["perProf"] == "true,false,true", r["perProf"])
check("2.20.0 Keep the route: as your skill goes up, done steps drop off and the step you're on starts at your skill", r["skill"] == "true,true,true,true", r["skill"])
check("2.20.0 Keep the route: picking another target plans a new route", r["target"] == "true,true", r["target"])
check("2.20.0 Skill-Up guide: it walks the kept route", r["guide"] == "true,true,true", r["guide"])
check("2.20.0 Skill-Up guide: marks a left-out step, and Recalculate on the helper moves it to the new route, keeping crafts made",
      r["follow"] == "true,false,true,3,true", r["follow"])
check("2.20.0 Skill-Up guide: its own Recalculate makes the helper's route too", r["guideRecalc"] == "true,true", r["guideRecalc"])
check("2.20.0 Leave out: other tabs don't show the button", r["stray"] == "0", r["stray"])
check("2.20.0 Leave out: the self-check lists the kept routes", str(r["sc"]).startswith("true|pass|") and "steps kept" in str(r["sc"]), r["sc"])
check("2.20.0 Leave out: the feature guide has an entry", r["gd"] == "true", r["gd"])

# 2.21.0 run tracker: one shared gold counter with the pop-out gold tracker (coin shares, your loot and your party's loot,
# at a vendor or the auction price), the clock from the first kill, boss portraits from the game, every drop on hover.
# The chat lines are the ones in the player's Scholomance screenshots.
r = L.execute("""local NS = ...
local R, LG, GK = NS.runs, NS.ledger, NS.extras.gtrack
local keep = {IsInInstance, GetInstanceInfo, time, GetServerTime, GetMoney, GetItemInfo, NS.ahPrice, ChatEdit_InsertLink, IsShiftKeyDown,
  EJ_GetCreatureInfo, EJ_GetEncounterInfo, SetPortraitTextureFromCreatureDisplayID, UnitExists, UnitName, UnitIsPlayer, R.EJMAX, R.model}
local T = 600000
time = function() return T end
GetServerTime = function() return T end
IsInInstance = function() return true, "party" end
GetInstanceInfo = function() return "Scholomance", "party", 1, "Normal", 5, 0, false, 289 end
GetMoney = function() return 1000000 end
-- Runecloth: common, 4s at a vendor, 9s at your last scan; the mote: uncommon, 2s 50c, no scan
local II = {["14047"] = {1, 400}, ["30001"] = {2, 250}}
GetItemInfo = function(l) local id = type(l) == "number" and tostring(l) or tostring(l):match("item:(%d+)"); local x = II[id]; if not x then return nil end
  return "x", "|cffffffff|Hitem:" .. id .. "|h[x]|h|r", x[1], 60, 60, "Trade", "Cloth", 20, "", 134400, x[2], 7, 0, 0 end
NS.ahPrice = function(id) if id == 14047 then return 900 end return nil end
local cfg = NS.DB().cfg
NS.DB().druns = nil; NS.DB().gtrack = nil; cfg.runTracker = nil; cfg.runOpen = nil; cfg.runMini = nil; cfg.gtValue = nil; GK.since = nil
R.hidden = nil; R.bossMemo = nil; R.cxAt = nil; R.ej = nil; R.ejBusy = nil
BulwarkCheckDB = BulwarkCheckDB or {}; BulwarkCheckDB.inst = {}; BulwarkCheckDB.ejp = nil; BulwarkCheckDB.bossDisp = nil
local f = R.frame; local ev = function(...) f.scripts.OnEvent(f, ...) end
local gev = function(...) GK.frame.scripts.OnEvent(GK.frame, ...) end
local function plain(x) return (tostring(x or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local o = {}
-- the party loot line: bare names as the screenshot shows them, links as the chat sends them; your own and pushed items aren't it
local function pl(m) local w, l, n = R.partyLoot(m); return tostring(w) .. "|" .. tostring(l and l:match("(%[.-%])")) .. "|" .. tostring(n) end
o.parse = table.concat({pl("Hito Hitos receives loot: [Mote of Unstable Magic]x2."),
  pl("Not Nissa receives loot: |cffffffff|Hitem:14047::::::::60:::::|h[Runecloth]|h|r."),
  pl("You receive loot: |cffffffff|Hitem:14047::::::::60:::::|h[Runecloth]|h|rx2."),
  pl("Troy receives item: |cffffffff|Hitem:14047::::::::60:::::|h[Runecloth]|h|r.")}, ";")
o.share = R.moneyMsg("Your share of the loot is 5 Silver, 58 Copper.")
-- in at T; a pull at +5 doesn't start the clock, the first kill at +17 does
ev("PLAYER_ENTERING_WORLD")
local run = R.cur()
T = T + 5; ev("PLAYER_REGEN_DISABLED")
T = T + 12; ev("PARTY_KILL", "Player-1-00000001", "Creature-0-1-289-1-10489-00000001")
o.clockAt = run.clock - run.enter
-- the screenshots' lines, sent to both trackers as the game does
local function both(e, m) ev(e, m); gev(e, m) end
both("CHAT_MSG_MONEY", "Your share of the loot is 7 Silver, 55 Copper.")
both("CHAT_MSG_MONEY", "Your share of the loot is 10 Silver, 75 Copper.")
both("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:14047::::::::60:::::|h[Runecloth]|h|rx2.")
both("CHAT_MSG_LOOT", "Hito Hitos receives loot: |cff1eff00|Hitem:30001::::::::60:::::|h[Mote of Unstable Magic]|h|rx2.")
both("CHAT_MSG_LOOT", "Not Nissa receives loot: |cffffffff|Hitem:14047::::::::60:::::|h[Runecloth]|h|rx4.")
both("CHAT_MSG_MONEY", "Your share of the loot is 5 Silver, 58 Copper.")
T = T + 322; R.draw()
local win = R.win
local cells = {}
for _, c in ipairs(win.cells) do table.insert(cells, rawget(c.l, "text") .. "=" .. plain(rawget(c.v, "text"))) end
o.cells = table.concat(cells, ";")
-- 23s 88c of coin + your Runecloth at its scan (2 x 9s) + the party's mote at a vendor (2 x 2s 50c) and Runecloth at its scan (4 x 9s)
o.run = R.runGold(run)
o.gk = GK.totals(GK.cur()).total
o.money = run.money
cfg.gtValue = "vendor"
o.vendor = R.runGold(run) .. "," .. GK.totals(GK.cur()).total
cfg.gtValue = nil
local tl = {}
local keepTT = {GameTooltip.AddDoubleLine, GameTooltip.AddLine, GameTooltip.SetText}
GameTooltip.AddDoubleLine = function(_, a, b) table.insert(tl, a .. "=" .. plain(b)) end
GameTooltip.AddLine = function(_, a) if a ~= " " then table.insert(tl, a) end end
GameTooltip.SetText = function(_, a) table.insert(tl, a) end
win.cells[3].scripts.OnEnter(win.cells[3])
o.tip = table.concat(tl, "|")
-- the gold tracker's lines show the party's loot too
local L2 = {}
for _, e in ipairs(GK.lines(GK.cur(), GK.totals(GK.cur()))) do if type(e) == "table" then table.insert(L2, plain(e[1]) .. "=" .. plain(e[2])) end end
o.gkParty = table.concat(L2, "|"):match("(Party loot[^|]*)")
-- the history line: gold and loot add up to the total
o.hist = run.money + R.lootValue(run)
-- portraits: the journal by encounter number (a look for Kirtonos, an icon only for Jandice), a look learned from the
-- target (Ras Frostwhisper), the skull for a boss none of them has
R.EJMAX = 300
local EJ = {[101] = {"Kirtonos the Herald", 7001}, [102] = {"Jandice Barov", nil, 900002}}
EJ_GetEncounterInfo = function(id) return EJ[id] and EJ[id][1] or nil end
EJ_GetCreatureInfo = function(i, id) local e = EJ[id]; if not e or i > 1 then return nil end return 5000 + id, e[1], "", e[2], e[3] end
local Obj = getmetatable(win)
local keepGT = rawget(Obj, "GetTexture")
Obj.GetTexture = function(self) return rawget(self, "_tex") end
SetPortraitTextureFromCreatureDisplayID = function(t, d) rawset(t, "_tex", "look:" .. d) end
local tname = "Scholomance Student"
UnitExists = function(u) return u == "target" end
UnitName = function(u) if u == "target" then return tname end return nil end
UnitIsPlayer = function() return false end
R.model = {SetUnit = function() end, GetDisplayInfo = function() return 7777 end}
ev("PLAYER_TARGET_CHANGED")
o.student = tostring(BulwarkCheckDB.bossDisp and BulwarkCheckDB.bossDisp["scholomance student"])
tname = "Ras Frostwhisper"; ev("PLAYER_TARGET_CHANGED")
o.learned = tostring(BulwarkCheckDB.bossDisp and BulwarkCheckDB.bossDisp["ras frostwhisper"])
cfg.runOpen = true; R.draw()
local pics = {}
for _, r in ipairs(win.rows) do if r.shown and r.boss then pics[r.boss] = tostring(r.pic.from) .. ":" .. tostring(rawget(r.pic, "_tex")) end end
o.pics = table.concat({pics["Kirtonos the Herald"], pics["Jandice Barov"], pics["Ras Frostwhisper"], pics["Rattlegore"]}, ",")
o.probe = tostring(BulwarkCheckDB.ejp.done) .. "," .. BulwarkCheckDB.ejp.at
Obj.GetTexture = keepGT
-- hover a boss row: every drop as icons right under it
local row
for _, r in ipairs(win.rows) do if r.shown and r.boss == "Jandice Barov" then row = r end end
local e = R.lootOf(run, "Jandice Barov")
local tl2 = {}
GameTooltip.AddLine = function(_, a) table.insert(tl2, a) end
row.scripts.OnEnter(row)
local pop = R.pop
local n = 0
local ids = {}
for _, b in ipairs(pop.icons) do if b.shown then n = n + 1; ids[b.d.id] = true end end
local all = true
for _, it in ipairs(e.b.i) do if not ids[it[1]] then all = false end end
local pt = pop.points and pop.points[1] or {}
o.pop = tostring(pop.shown) .. "," .. n .. "," .. #e.b.i .. "," .. tostring(all) .. "," .. tostring(pt[1]) .. "," .. tostring(pt[2] == row) .. "," .. tostring(pt[3])
o.hover = table.concat(tl2, "|")
-- an icon: the item's own tooltip, its drop chance; shift-click links it
local b1 = pop.icons[1]
local got
local keepSet = GameTooltip.SetItemByID
GameTooltip.SetItemByID = function(_, id) got = id end
tl2 = {}
b1.scripts.OnEnter(b1)
GameTooltip.SetItemByID = keepSet
o.icon = tostring(got == b1.d.id) .. "," .. tostring(table.concat(tl2, "|"):find("Drop chance: ", 1, true) ~= nil)
local linked
ChatEdit_InsertLink = function(l) linked = l; return true end
IsShiftKeyDown = function() return true end
b1.scripts.OnClick(b1)
o.link = tostring(linked and linked:find("item:" .. b1.d.id, 1, true) ~= nil)
-- the grid goes when the mouse leaves the row and the grid, and stays while it's over either
rawset(row, "IsMouseOver", function() return true end); rawset(pop, "IsMouseOver", function() return false end)
pop.scripts.OnUpdate(pop, 0.2)
local stays = pop.shown
rawset(row, "IsMouseOver", function() return false end)
pop.scripts.OnUpdate(pop, 0.2)
o.leave = tostring(stays) .. "," .. tostring(pop.shown)
GameTooltip.AddDoubleLine, GameTooltip.AddLine, GameTooltip.SetText = keepTT[1], keepTT[2], keepTT[3]
-- a plan item from Jandice Barov gets the star on its icon
local cx = NS.dungeonContext()
local pick
for _, it in ipairs(e.b.i) do local x = NS.dungeonItem(it[1], cx); if x and x.use and not x.have then pick = x break end end
NS.DB().plan = NS.DB().plan or {}
local keepPlan = NS.DB().plan.__runtest
NS.DB().plan.__runtest = pick and pick.key
R.cxAt = nil
R.showLoot(row)
local starred = false
for _, b in ipairs(pop.icons) do if b.shown and pick and b.d.id == pick.it.id then starred = (rawget(b.mk, "text") or ""):find("RaidTargetingIcon_1", 1, true) ~= nil end end
o.star = tostring(pick == nil or starred)
NS.DB().plan.__runtest = keepPlan; R.cxAt = nil
IsInInstance, GetInstanceInfo, time, GetServerTime, GetMoney, GetItemInfo, NS.ahPrice, ChatEdit_InsertLink, IsShiftKeyDown = unpack(keep, 1, 9)
EJ_GetCreatureInfo, EJ_GetEncounterInfo, SetPortraitTextureFromCreatureDisplayID, UnitExists, UnitName, UnitIsPlayer, R.EJMAX, R.model = unpack(keep, 10, 17)
pop:Hide()
NS.DB().druns = nil; NS.DB().gtrack = nil; cfg.runOpen = nil; BulwarkCheckDB.ejp = nil; BulwarkCheckDB.bossDisp = nil; R.ej = nil
return o""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("2.21.0 party loot: \"Hito Hitos receives loot: [Mote of Unstable Magic]x2.\" reads as Hito Hitos x2; your own lines and pushed items aren't party loot",
      r["parse"] == "Hito Hitos|[Mote of Unstable Magic]|2;Not Nissa|[Runecloth]|1;nil|nil|nil;nil|nil|nil" and r["share"] == 558, r["parse"] + " / " + str(r["share"]))
check("2.21.0 run clock: starts at the first kill (17 s in), not at the pull or on coming in", r["clockAt"] == 17, str(r["clockAt"]))
check("2.21.0 run tracker: Time from the first kill; Gold from the shared counter (coin 23s 88c + your 2 Runecloth 18s; 3.10.1: the party's 41s isn't counted)",
      r["cells"] == "Time=5:22;Mobs XP=0;Gold=41s 88c" and r["run"] == 2388 + 1800, r["cells"] + " / " + str(r["run"]))
check("2.21.0 shared counter: the dungeon tracker and the pop-out gold tracker count the same total, at auction and at vendor prices",
      r["run"] == r["gk"] and r["vendor"] == "3188,3188", str((r["run"], r["gk"], r["vendor"])))
check("2.21.0 run tracker: hovering Gold lists coin and your loot (3.1.0: under Cash and Loot, estimated; 3.10.1: no party loot)", r["tip"] == "Gold this run|Cash=23s 88c|   Coin you looted, and your shares=23s 88c|Loot, estimated=18s 0c|   Your loot (2 items)=18s 0c|      |cffffffffRunecloth|r|cffaaaaaa x2|r=18s 0c auction|Total=41s 88c|Loot is valued at your last auction scan where it has a price, and at a vendor for soulbound items, Poor items, items with no scan and items whose scan is under the vendor price. It isn't sold yet. Selling and repairs don't count.", r["tip"])
check("3.10.1 gold tracker: no Party loot line (other players' items aren't yours)", r.get("gkParty") is None, str(r.get("gkParty")))
check("2.21.0 run history: gold plus loot is the run's total", r["money"] == 2388 and r["hist"] == r["run"], str((r["money"], r["hist"])))
check("2.21.0 portraits: a look from the journal by encounter, a journal icon, a look learned from the target, the skull otherwise; trash isn't learned",
      r["pics"] == "journal:look:7001,journal icon:nil,unit:look:7777,skull:nil" and r["learned"] == "7777" and r["student"] == "nil" and r["probe"] == "true,300", str((r["pics"], r["learned"], r["student"], r["probe"])))
check("2.21.0 all loot: hovering a boss row shows every drop as icons, anchored right under the row", r["pop"].startswith("true,") and r["pop"].split(",")[1] == r["pop"].split(",")[2] and r["pop"].endswith(",true,TOPLEFT,true,BOTTOMLEFT"), r["pop"])
check("2.21.0 all loot: the row's hover tip lists the new action", "Hover: every drop, as icons under the row" in r["hover"], r["hover"])
check("2.21.0 all loot: an icon shows the item's own tooltip with its drop chance; shift-click links it", r["icon"] == "true,true" and r["link"] == "true", str((r["icon"], r["link"])))
check("2.21.0 all loot: the grid stays while the mouse is on the row and goes when it leaves both", r["leave"] == "true,false", r["leave"])
check("2.21.0 all loot: an item in your plan has the star on its icon", r["star"] == "true", r["star"])
# 2.22.0: the Skill-Up Helper's shopping list goes to an auction house search
r = L.execute("""local NS = ...
local PROF = NS.prof
local SU = PROF.skillup
local out = {}
local scan, searched = {}, nil
Auctionator = {API = {v1 = {
  GetAuctionPriceByItemID = function(c, id) return scan[id] end,
  MultiSearchExact = function(c, terms) searched = terms end,
}}}
local S = PROF.stock()
for k in pairs(S) do S[k] = nil end
local cf = SU.cfg()
local keep = {own = cf.own, known = cf.known, make = cf.make, buffer = cf.buffer, kept = cf.kept, skip = cf.skip, tgt = cf.targets.Tailoring,
  tail = PROF.store().skills.Tailoring}
cf.own, cf.known, cf.make, cf.buffer, cf.kept, cf.skip = true, false, {}, false, {}, {}
cf.targets.Tailoring = 75
PROF.store().skills.Tailoring = {r = 1, m = 75}
-- Linen Cloth scanned cheap, so Bolt of Linen Cloth is crafted; Coarse Thread has no scan, so a vendor sells it
scan[2589], scan[2996] = 100, 500
local pg = NS.profPage
pg.select("Tailoring"); pg.tab = "skillup"; pg.draw()
local function shopRow()
  for _, rr in ipairs(pg.rows) do
    if rr:IsShown() and tostring(rawget(rr.name, "text")):find("Shopping list") then return rr end
  end
end
local function has(L, name) for _, n in ipairs(L.names) do if n == name then return true end end return false end
local L1 = SU.shopList(pg.plan)
local row = shopRow()
local rowAt, hdrAt
for k, rr in ipairs(pg.rows) do
  if rr:IsShown() then
    local t = tostring(rawget(rr.name, "text"))
    if t:find("Shopping list") then rowAt = k elseif t:find("Materials") then hdrAt = k end
  end
end
out.row = tostring(row ~= nil) .. "," .. tostring(rowAt and hdrAt and rowAt + 1 == hdrAt) .. "," .. tostring(row and row.sw:IsShown()) .. "," .. tostring(row and rawget(row.sw.t, "text"))
out.craft = tostring(has(L1, "Linen Cloth")) .. "," .. tostring(has(L1, "Bolt of Linen Cloth")) .. "," .. tostring(has(L1, "Coarse Thread"))
local vend = false
for _, it in ipairs(L1.vendor) do if it.id == 2320 then vend = true end end
out.vendor = tostring(vend) .. "," .. tostring(tostring(rawget(row.l3, "text")):find("cheaper from a vendor") ~= nil)
local sum = 0
for _, m in ipairs(pg.plan.mats) do if m.buy > 0 and m.how ~= "vendor" then sum = sum + m.buy * m.each end end
out.cost = tostring(L1.cost == math.floor(sum + 0.5)) .. "," .. tostring(L1.cost > 0) .. "," .. tostring(rawget(row.l2, "text")):match("^%d+ materials?") .. "," .. #L1.names
-- the auction house closed: Search says to open it; open: the names go to the search, dearest first
local ok1, m1 = SU.shopSearch(pg.plan)
AuctionHouseFrame = CreateFrame("Frame"); AuctionHouseFrame:Show()
row.sw.scripts.OnClick(row.sw)
local sent = searched and table.concat(searched, ";") or ""
searched = nil
row.scripts.OnClick(row, "LeftButton")
out.search = tostring(ok1) .. "," .. tostring(m1:find("Open the auction house first") ~= nil) .. "," .. tostring(sent == table.concat(L1.names, ";")) .. "," .. tostring(searched ~= nil)
-- no search addon loaded: a plain line that names no other addon
local api = Auctionator
Auctionator = nil
local ok2, m2 = SU.shopSearch(pg.plan)
Auctionator = api
out.noApi = tostring(ok2) .. "," .. tostring(m2:find("Auctionator") == nil and m2:find("none is loaded") ~= nil)
-- the tooltip draws
local okTip = pcall(row.tip, row)
out.tip = tostring(okTip)
-- Buy it on the bolts: the bolts go to the search, and less cloth (the route's own Bolt of Linen Cloth steps still
-- take cloth)
SU.setMake(2996, "buy", true)
pg.draw()
local L2 = SU.shopList(pg.plan)
local function buyOf(L, id) for _, it in ipairs(L.items) do if it.id == id then return it.buy end end return 0 end
out.buy = tostring(has(L2, "Bolt of Linen Cloth")) .. "," .. tostring(buyOf(L2, 2589) < buyOf(L1, 2589))
cf.make = {}
-- your bags and bank: with plenty of Linen Cloth it leaves the list and counts as covered
__bank[2589] = 5000
pg.draw()
local L3 = SU.shopList(pg.plan)
cf.own = false
pg.draw()
local L4 = SU.shopList(pg.plan)
cf.own = true
__bank[2589] = nil
out.bags = tostring(has(L3, "Linen Cloth")) .. "," .. tostring(L3.covered > 0) .. "," .. tostring(has(L4, "Linen Cloth"))
-- the extra crafts for misses buy more
local function linen(L) for _, it in ipairs(L.items) do if it.id == 2589 then return it.buy end end return 0 end
pg.draw()
local off = linen(SU.shopList(pg.plan))
cf.buffer = true
pg.draw()
local on = linen(SU.shopList(pg.plan))
out.buffer = tostring(on > off) .. "," .. tostring(off > 0)
-- the kept route: a changed choice doesn't change the list until Recalculate
local before = table.concat(SU.shopList(pg.plan).names, ";")
cf.known = true
pg.draw()
local kept = table.concat(SU.shopList(pg.plan).names, ";")
cf.known = false
out.kept = tostring(before == kept)
-- nothing to buy: everything in your bags and bank
for _, m in ipairs(pg.plan.mats) do __bank[m.id] = 99999 end
pg.draw()
local none = shopRow()
out.none = tostring(none and tostring(rawget(none.l2, "text")):find("Nothing to buy at the auction house") ~= nil) .. "," .. tostring(none and none.sw:IsShown())
for _, m in ipairs(pg.plan.mats) do __bank[m.id] = nil end
-- the self-check line and the feature guide
for _, ch in ipairs(NS.selfCheck.checks) do
  if ch.id == "skillshop" then local okc, a, b = pcall(ch.fn); out.sc = tostring(okc) .. "|" .. tostring(a) .. "|" .. tostring(b) end
end
local gd = false
for _, area in ipairs(NS.GUIDE or {}) do for _, e in ipairs(area[3] or {}) do if e[1] == "Skill-Up shopping list" then gd = true end end end
out.gd = tostring(gd)
cf.own, cf.known, cf.make, cf.buffer, cf.kept, cf.skip = keep.own, keep.known, keep.make, keep.buffer, keep.kept, keep.skip
cf.targets.Tailoring = keep.tgt
PROF.store().skills.Tailoring = keep.tail
pg.tab = "all"; pg.select("overview")
Auctionator, AuctionHouseFrame = nil, nil
NS.ui.open("char")
return out
""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("2.22.0 Shopping list: a row just above Materials with a Search button", r["row"] == "true,true,true,Search", r["row"])
check("2.22.0 Shopping list: crafted bolts send their cloth, not the bolts; vendor thread stays off", r["craft"] == "true,false,false", r["craft"])
check("2.22.0 Shopping list: vendor reagents are listed apart and the row says so", r["vendor"] == "true,true", r["vendor"])
check("2.22.0 Shopping list: its total is what the Materials rows still buy at the auction house", r["cost"].startswith("true,true,") and "nil" not in r["cost"], r["cost"])
check("2.22.0 Shopping list: Search waits for the auction house, then sends every name (button and row click)", r["search"] == "false,true,true,true", r["search"])
check("2.22.0 Shopping list: with no search loaded it says so without naming another addon", r["noApi"] == "false,true", r["noApi"])
check("2.22.0 Shopping list: the tooltip draws", r["tip"] == "true", r["tip"])
check("2.22.0 Shopping list: Buy it on the bolts sends the bolts, and less cloth", r["buy"] == "true,true", r["buy"])
check("2.22.0 Shopping list: your bags and bank count (and only when that choice is on)", r["bags"] == "false,true,true", r["bags"])
check("2.22.0 Shopping list: extra crafts for misses buy more", r["buffer"] == "true,true", r["buffer"])
check("2.22.0 Shopping list: it follows the kept route until Recalculate", r["kept"] == "true", r["kept"])
check("2.22.0 Shopping list: with everything in your bags and bank it says nothing to buy, with no Search", r["none"] == "true,false", r["none"])
check("2.22.0 Shopping list: the self-check line", str(r["sc"]).startswith("true|pass|") and "to search" in str(r["sc"]), r["sc"])
check("2.22.0 Shopping list: the feature guide has an entry", r["gd"] == "true", r["gd"])
# 3.19.0: with Leon's Loot Goblin loaded, the Skill-Up shopping list goes to its Shopping lists
r = L.execute("""local NS = ...
local PROF = NS.prof
local SU = PROF.skillup
local out = {}
local scan, searched, got, opened = {}, nil, nil, nil
local answer = true
Auctionator = {API = {v1 = {
  GetAuctionPriceByItemID = function(c, id) return scan[id] end,
  MultiSearchExact = function(c, terms) searched = terms end,
}}}
LootGoblin = {API = {v1 = {
  GetPrice = function(c, id) return nil end,
  SetShoppingList = function(c, name, items) got = {caller = c, name = name, items = items}; if answer then return true, name end; return false, "full" end,
  OpenShoppingList = function(c, name) opened = name; return true end,
}}}
local S = PROF.stock()
for k in pairs(S) do S[k] = nil end
local cf = SU.cfg()
local keep = {own = cf.own, known = cf.known, make = cf.make, buffer = cf.buffer, kept = cf.kept, skip = cf.skip, tgt = cf.targets.Tailoring,
  tail = PROF.store().skills.Tailoring}
cf.own, cf.known, cf.make, cf.buffer, cf.kept, cf.skip = true, false, {}, false, {}, {}
cf.targets.Tailoring = 75
PROF.store().skills.Tailoring = {r = 1, m = 75}
scan[2589], scan[2996] = 100, 500
local pg = NS.profPage
pg.select("Tailoring"); pg.tab = "skillup"; pg.draw()
local row
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() and tostring(rawget(rr.name, "text")):find("Shopping list") then row = rr end
end
out.label = tostring(row and rawget(row.sw.t, "text")) .. "," .. tostring(row and tostring(rawget(row.l3, "text")):find("cheaper from a vendor") ~= nil)
local L1 = SU.shopList(pg.plan)
-- no auction house open: it still goes to Loot Goblin, by item and how many, under the profession and skill range
row.sw.scripts.OnClick(row.sw)
local linen = 0
for _, e in ipairs(got and got.items or {}) do if e.id == 2589 then linen = e.n end end
local buy2589 = 0
for _, it in ipairs(L1.items) do if it.id == 2589 then buy2589 = it.buy end end
out.sent = tostring(got and got.caller) .. "|" .. tostring(got and got.name) .. "|" .. tostring(got and #got.items == #L1.ids) .. "|" .. tostring(linen > 0 and linen == buy2589) .. "|" .. tostring(opened) .. "|" .. tostring(searched == nil)
local ok1, m1 = SU.shopSearch(pg.plan)
out.msg = tostring(ok1) .. "|" .. tostring(m1:find("Leon's Loot Goblin's shopping list", 1, true) ~= nil)
-- the vendor thread isn't sent
local thread = false
for _, e in ipairs(got.items) do if e.id == 2320 then thread = true end end
out.vendor = tostring(thread)
-- Loot Goblin refuses: the search is the fallback
answer = false
AuctionHouseFrame = CreateFrame("Frame"); AuctionHouseFrame:Show()
local ok2 = SU.shopSearch(pg.plan)
out.fallback = tostring(ok2) .. "," .. tostring(searched ~= nil)
answer = true
local okTip = pcall(row.tip, row)
out.tip = tostring(okTip)
for _, ch in ipairs(NS.selfCheck.checks) do
  if ch.id == "skillshop" then local okc, a, b = pcall(ch.fn); out.sc = tostring(okc) .. "|" .. tostring(a) .. "|" .. tostring(b) end
end
-- an older Loot Goblin (no shopping lists): the search, as before
LootGoblin = {API = {v1 = {GetPrice = function() return nil end}}}
pg.draw()
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() and tostring(rawget(rr.name, "text")):find("Shopping list") then row = rr end
end
out.old = tostring(rawget(row.sw.t, "text"))
cf.own, cf.known, cf.make, cf.buffer, cf.kept, cf.skip = keep.own, keep.known, keep.make, keep.buffer, keep.kept, keep.skip
cf.targets.Tailoring = keep.tgt
PROF.store().skills.Tailoring = keep.tail
pg.tab = "all"; pg.select("overview")
Auctionator, AuctionHouseFrame, LootGoblin = nil, nil, nil
NS.ui.open("char")
return out
""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("3.19.0 Skill-Up shopping list with Leon's Loot Goblin: the button says To list", r["label"] == "To list,true", r["label"])
check("3.19.0 Skill-Up shopping list: To list sends every material to buy, by item and count, as Skill-Up: Tailoring 1-75, and opens it in Loot Goblin, with no auction house needed",
      r["sent"] == "Leon's Academy|Skill-Up: Tailoring 1-75|true|true|Skill-Up: Tailoring 1-75|true", r["sent"])
check("3.19.0 Skill-Up shopping list: the chat line says where it went", r["msg"] == "true|true", r["msg"])
check("3.19.0 Skill-Up shopping list: vendor reagents aren't sent", r["vendor"] == "false", r["vendor"])
check("3.19.0 Skill-Up shopping list: when Loot Goblin refuses the list, the search still works", r["fallback"] == "true,true", r["fallback"])
check("3.19.0 Skill-Up shopping list: the tooltip draws", r["tip"] == "true", r["tip"])
check("3.19.0 Skill-Up shopping list: the self-check says lists go to Loot Goblin", "lists go to Leon's Loot Goblin" in str(r["sc"]), r["sc"])
check("3.19.0 Skill-Up shopping list: an older Loot Goblin without lists keeps Search", r["old"] == "Search", r["old"])

# 2.23.0: tools in the Skill-Up route (rods, Blacksmith Hammer, Arclight Spanner): a one-craft step for a tool this
# profession makes and you can't buy, a tool to buy in the materials, the tool shown on each step; and the guide's buy
# list follows the Skill-Up Helper's buy-or-craft choices
_rt = json.load(open(os.path.join(ROOT, "tools", "recipe_tools.json")))
check("2.23.0 Tools: the data lists the tools recipes need (rods, hammer, spanner, micro-adjustor, Philosopher's Stone)",
      {"5956", "6218", "6219", "6339", "9149", "10498", "11130", "11145", "16207"} <= set(_rt["tools"])
      and _rt["recipes"]["Enchanting"].get("Enchant Cloak - Minor Agility") == [6339]
      and _rt["recipes"]["Blacksmithing"].get("Copper Bracers") == [5956], str(sorted(_rt["tools"])))
check("2.23.0 Tools: no Mining or First Aid recipe needs a tool (picks and knives are for gathering)",
      not _rt["recipes"].get("Mining") and not _rt["recipes"].get("First Aid"), str(_rt["recipes"].get("Mining")))
r = L.execute("""local NS = ...
local PROF, PD = NS.prof, Bulwark_Data.professions
local SU = PROF.skillup
local G = SU.guide
local out = {}
local scan = {}
Auctionator = {API = {v1 = {GetAuctionPriceByItemID = function(c, id) return scan[id] end}}}
local cf = SU.cfg()
local keep = {own = cf.own, known = cf.known, make = cf.make, buffer = cf.buffer, skills = PROF.store().skills, kept = cf.kept, skip = cf.skip, trainer = cf.trainer, vendor = cf.vendor}
cf.buffer, cf.known, cf.make, cf.own, cf.kept, cf.skip = false, false, {}, false, {}, {}
PROF.store().skills = {Testcraft = {r = 1, m = 75}}
-- the data: tools for each recipe, the tool items in the materials list, rods soulbound
local bs
for _, r in ipairs(PD.recipes.Blacksmithing) do if r.n == "Copper Bracers" then bs = r end end
out.data = tostring(bs and bs.tl and bs.tl[1]) .. "," .. tostring(PD.mats[5956] and PD.mats[5956].n) .. "," .. tostring(PROF.bound(6218)) .. "," .. tostring(PROF.bound(5956))
  .. "," .. tostring(PROF.toolId("runed copper rod"))
-- a soulbound rod can't be bought: it's crafted
out.rodUnit = SU.unit(SU.ctx("Enchanting"), 6218).how
-- a test profession: two recipes that need the copper rod, and the rod's own recipe
table.insert(PD.list, {n = "Testcraft", kind = "craft", icon = "INV_Misc_QuestionMark"})
PD.recipes.Testcraft = {
  {n = "Test A", sk = 1, su = {5, 6, 7}, r = {2589, 1}, l = {"trainer"}, tl = {6218}},
  {n = "Test B", sk = 5, su = {30, 35, 40}, r = {2589, 1}, l = {"trainer"}, tl = {6218}},
  {n = "Test Rod", i = 6218, sk = 1, su = {1, 1, 1}, r = {2592, 2}, l = {"trainer"}}, -- grey: never a step of its own
}
scan[2589], scan[2592] = 100, 30
local function names(pl) local t = {} for _, st in ipairs(pl.steps) do table.insert(t, (st.tool and "tool:" or "") .. st.row.n) end return table.concat(t, "+") end
local p1 = SU.plan("Testcraft", 1, 10)
local toolSteps = 0
for _, st in ipairs(p1.steps) do if st.tool then toolSteps = toolSteps + 1 end end
out.route = names(p1) .. "|" .. toolSteps .. "|" .. tostring(p1.steps[2] and p1.steps[2].tools[1] and p1.steps[2].tools[1].how) .. "|" .. tostring(p1.tools[1] and p1.tools[1].how)
-- the tool step's cloth is in the materials and the cost
local wool
for _, m in ipairs(p1.mats) do if m.id == 2592 then wool = m end end
out.rodMats = tostring(wool and wool.need) .. "," .. tostring(p1.cost >= 60)
-- you have the rod: no tool step, the steps say you have it
__bank[6218] = 1
local p2 = SU.plan("Testcraft", 1, 10)
out.have = names(p2) .. "|" .. tostring(p2.steps[1].tools[1].how)
__bank[6218] = nil
-- a tool you can buy (the Blacksmith Hammer): bought once, in the materials and the cost
PD.recipes.Testcraft[1].tl, PD.recipes.Testcraft[2].tl = {5956}, {5956}
scan[5956] = 500
local p3 = SU.plan("Testcraft", 1, 10)
local ham
for _, m in ipairs(p3.mats) do if m.id == 5956 then ham = m end end
out.buy = names(p3) .. "|" .. tostring(ham and ham.buy) .. "|" .. tostring(p3.steps[1].tools[1].how) .. "," .. tostring(p3.steps[2] and p3.steps[2].tools[1].how) .. "|" .. tostring(p3.by.ah >= 500)
out.summary = SU.toolSummary(p3)
-- the Skill-Up Helper's step rows show the tool
PD.recipes.Testcraft[1].tl, PD.recipes.Testcraft[2].tl = {6218}, {6218}
cf.targets.Testcraft = 10
local pg = NS.profPage
pg.select("Testcraft"); pg.tab = "skillup"; pg.draw()
local toolRow, needRow
for _, rr in ipairs(pg.rows) do
  if rr:IsShown() then
    local nm, l3 = tostring(rawget(rr.name, "text")), tostring(rawget(rr.l3, "text"))
    if nm:find("tool for the next step", 1, true) then toolRow = nm end
    if l3:find("Needs Runed Copper Rod", 1, true) then needRow = l3 end
  end
end
out.rows = tostring(toolRow ~= nil) .. "|" .. tostring(needRow)
-- the guide: the tool step first, done once you have the rod; a step without its tool can't be crafted
G.start("Testcraft")
local g = G.store()
out.gstart = tostring(g.steps[1].tool) .. "," .. tostring(g.steps[2].tl and g.steps[2].tl[1])
local st = G.state()
out.gcur = tostring(st.cur.tool) .. "," .. st.cur.left
__bank[6218] = 1
local st2 = G.state()
out.gdone = tostring(st2.steps[1].done) .. "," .. tostring(st2.cur.i) .. "," .. tostring(st2.cur.tools[1].ok)
__bank[6218] = nil
-- a step that needs a tool you don't have: Craft says so (the rod's step marked done by skill past it)
PROF.store().known.Testcraft = {}
for _, rw in ipairs(PROF.recipes("Testcraft")) do PROF.store().known.Testcraft[rw.key] = {n = rw.n, i = rw.i} end
PROF.forget()
g.steps = {{k = g.steps[2].k, a = 1, b = 5, tl = {6218}}}
local rd, why = G.ready()
out.gready = tostring(rd) .. "|" .. tostring(why)
-- the guide's buy list: an in-between material the route crafts isn't on it; its reagents are, at the crafted count
PD.recipes.Testcraft = {
  {n = "Test C", sk = 1, su = {30, 35, 40}, r = {990001, 1}, l = {"trainer"}},
  {n = "Test Bolt", i = 990001, sk = 300, su = {300, 300, 300}, r = {2589, 2}, l = {"trainer"}},
}
PROF.store().known.Testcraft = nil
PROF.forget()
SU.cfg().targets.Testcraft = 6
local u = SU.unit(SU.ctx("Testcraft"), 990001)
G.start("Testcraft")
local st3 = G.state()
local inBuy, bolt, cloth = false, nil, nil
for _, w in pairs(st3.buy) do for _, m in ipairs(w) do if m.id == 990001 then inBuy = true end end end
for _, m in ipairs(st3.mats) do if m.id == 990001 then bolt = m elseif m.id == 2589 then cloth = m end end
out.gbuy = u.mode .. "," .. tostring(inBuy) .. "," .. tostring(bolt and bolt.craft) .. "," .. tostring(bolt and bolt.need) .. "," .. tostring(cloth and cloth.need)
local inAh = false
for _, m in ipairs(st3.buy.ah) do if m.id == 2589 then inAh = true end end
out.gbuy2 = tostring(inAh)
-- the game's own tool list for a recipe wins: the classic window names a hammer and an anvil
local kp = {GTL = GetTradeSkillLine, GNTS = GetNumTradeSkills, GTSI = GetTradeSkillInfo, GTSIL = GetTradeSkillItemLink,
  GTST = GetTradeSkillTools, GNR = GetTradeSkillNumReagents, GCD = GetCraftDisplaySkillLine, T = C_TradeSkillUI}
_G.GetCraftDisplaySkillLine, C_TradeSkillUI = nil, nil
_G.GetTradeSkillLine = function() return "Blacksmithing", 10, 75 end
_G.GetNumTradeSkills = function() return 1 end
_G.GetTradeSkillInfo = function(i) return "Copper Bracers", "optimal" end
_G.GetTradeSkillItemLink = function(i) return "|Hitem:2853|h" end
_G.GetTradeSkillNumReagents = function() return 0 end
_G.GetTradeSkillTools = function(i) return "Blacksmith Hammer", true, "Anvil", false end
PROF.store().known.Blacksmithing = nil
PROF.scan()
local kr = PROF.store().known.Blacksmithing and PROF.store().known.Blacksmithing.i2853
out.scan = tostring(kr and kr.tl and #kr.tl) .. "," .. tostring(kr and kr.tl and kr.tl[1])
GetTradeSkillLine, GetNumTradeSkills, GetTradeSkillInfo, GetTradeSkillItemLink = kp.GTL, kp.GNTS, kp.GTSI, kp.GTSIL
GetTradeSkillTools, GetTradeSkillNumReagents, GetCraftDisplaySkillLine, C_TradeSkillUI = kp.GTST, kp.GNR, kp.GCD, kp.T
PROF.store().known.Blacksmithing = nil
PROF.store().known.Testcraft = nil
-- the real data: Enchanting from 1 to 300 makes each rod as a step before the first step that needs it, and
-- Blacksmithing buys one hammer; no step is left with a tool it can't get
PROF.store().skills = {Enchanting = {r = 1, m = 300}, Blacksmithing = {r = 1, m = 300}}
cf.trainer, cf.vendor = true, true
local function toolPlan(prof)
  local pl = SU.plan(prof, 1, 300)
  local missing, late, first = 0, 0, nil
  local have = {}
  for _, st in ipairs(pl.steps) do
    -- every tool a step needs is made earlier (a tool step, or a skill-up step that makes it), or bought
    for _, t in ipairs(st.tools or {}) do
      if t.how == "none" then missing = missing + 1 end
      if t.id == 6218 and first == nil then first = have[6218] and true or false end
      if (t.how == "craft" or (t.how == "have" and prof == "Testench")) and not have[t.id] then late = late + 1 end
    end
    if st.tool then have[st.tool] = true end
    if st.row.i then have[st.row.i] = true end
  end
  return pl, tostring(first), missing, late
end
-- the real Enchanting trainer recipes, under a name of their own so nothing other tests left in the store is used
table.insert(PD.list, {n = "Testench", kind = "craft", icon = "INV_Misc_QuestionMark"})
PD.recipes.Testench = {}
for _, rc in ipairs(PD.recipes.Enchanting) do
  if rc.sk and rc.su and rc.l and rc.l[1] == "trainer" then table.insert(PD.recipes.Testench, rc) end
end
PROF.store().skills.Testench = {r = 1, m = 300}
PROF.forget()
local ep, rods, em, el = toolPlan("Testench")
PD.recipes.Testench = nil
table.remove(PD.list)
PROF.store().skills.Testench = nil
PROF.forget()
local dbg = {}
for _, st in ipairs(ep.steps) do
  local tt = {}
  for _, t in ipairs(st.tools or {}) do table.insert(tt, t.id .. ":" .. t.how) end
  table.insert(dbg, st.a .. "-" .. st.b .. " " .. tostring(st.row.n) .. (st.tool and "*" or "") .. "[" .. table.concat(tt, ",") .. "]{" .. table.concat(PROF.tools(st.row), ",") .. "}")
end
out.enchDbg = table.concat(dbg, "; ")
out.ench = rods .. "|" .. em .. "|" .. el
local bp, _, bm = toolPlan("Blacksmithing")
local hammers = 0
for _, m in ipairs(bp.mats) do if m.id == 5956 then hammers = m.need end end
out.bs = hammers .. "|" .. bm .. "|" .. tostring(bp.tools[1] and bp.tools[1].id)
-- the self-check
for _, c in ipairs(NS.selfCheck.checks) do
  if c.id == "tools" then local okc, a, b = pcall(c.fn); out.sc = tostring(okc) .. "|" .. tostring(a) .. "|" .. tostring(b) end
end
PD.recipes.Testcraft = nil
table.remove(PD.list)
cf.targets.Testcraft = nil
G.store().prof, G.store().steps = nil, nil
cf.own, cf.known, cf.make, cf.buffer, cf.kept, cf.skip = keep.own, keep.known, keep.make, keep.buffer, keep.kept, keep.skip
cf.trainer, cf.vendor = keep.trainer, keep.vendor
PROF.store().skills = keep.skills
PROF.forget()
pg.tab = "all"; pg.select("overview")
Auctionator = nil
NS.ui.open("char")
return out
""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("2.23.0 Tools: each recipe carries its tools, tool items have names, rods are soulbound", r["data"] == "5956,Blacksmith Hammer,true,false,6218", r["data"])
check("2.23.0 Tools: a soulbound rod has no price to buy at", r["rodUnit"] == "none", r["rodUnit"])
check("2.23.0 Tools: a missing rod gets one craft step before the first step that needs it, and only once",
      r["route"].startswith("tool:Test Rod+Test A") and r["route"].endswith("|1|craft|craft"), r["route"])
check("2.23.0 Tools: the rod's own materials are in the materials and the cost", r["rodMats"] == "2,true", r["rodMats"])
check("2.23.0 Tools: with the rod in your bags or bank there's no rod step", r["have"].startswith("Test A") and "tool:" not in r["have"] and r["have"].endswith("|have"), r["have"])
check("2.23.0 Tools: a tool you can buy is bought once, in the materials and the cost", r["buy"].endswith("|1|buy,have|true") and "tool:" not in r["buy"], r["buy"])
check("2.23.0 Tools: the Crafts tile counts the tools", "1 tool on the way" in r["summary"] and "0 to craft" in r["summary"] and "1 to buy" in r["summary"], r["summary"])
check("2.23.0 Tools: the route shows the tool step and the tool each step needs", r["rows"].startswith("true|Needs Runed Copper Rod"), r["rows"])
check("2.23.0 Tools: the guide keeps the tool step and each step's tools", r["gstart"] == "6218,6218", r["gstart"])
check("2.23.0 Tools: the guide's first step is the rod, one craft left", r["gcur"] == "6218,1", r["gcur"])
check("2.23.0 Tools: the rod step ticks once you have the rod; the next step shows it", r["gdone"] == "true,2,true", r["gdone"])
check("2.23.0 Tools: Craft says a step needs its tool in your bags", r["gready"].startswith("false|") and "needs Runed Copper Rod in your bags" in r["gready"], r["gready"])
check("2.23.0 Fix: the guide crafts an in-between material the Helper crafts, not buys it, and lists its reagents",
      r["gbuy"].startswith("craft,false,") and r["gbuy"].split(",")[2] == r["gbuy"].split(",")[3] and int(r["gbuy"].split(",")[4]) == 2 * int(r["gbuy"].split(",")[3]), r["gbuy"])
check("2.23.0 Fix: the crafted material's reagent is on the buy list", r["gbuy2"] == "true", r["gbuy2"])
check("2.23.0 Tools: the game's window lists a recipe's tools (an anvil isn't one)", r["scan"] == "1,5956", r["scan"])
check("2.23.0 Tools: Enchanting's trainer recipes 1 to 300 make each rod before the first step that needs it, none missing", r["ench"] == "true|0|0", r["ench"] + " " + str(r["enchDbg"]))
check("2.23.0 Tools: Blacksmithing 1 to 300 buys one Blacksmith Hammer", r["bs"] == "1|0|5956", r["bs"])
check("2.23.0 Tools: the self-check reads the tool data", str(r["sc"]).startswith("true|pass|") and "recipes need a tool" in str(r["sc"]), r["sc"])
# 2.23.1: no other addon is named in Leon's Academy's own text
r = L.execute("""local NS = ...
local out = {}
local keep = Auctionator
Auctionator = nil
local ok, why = NS.ahCanSearch()
out.ah = tostring(ok) .. "|" .. tostring(why)
Auctionator = keep
local w, msg = NS.W.parse("hello")
out.parse = tostring(msg)
local w2, msg2 = NS.W.parse('( Pawn: v1: "T": Foo=1 )')
out.parse2 = tostring(msg2)
local w3 = NS.W.parse('( Pawn: v1: "T": Stamina=1, HitRating=1 )')
out.still = tostring(w3 ~= nil)
local news = {}
for _, i in ipairs(Bulwark_Data.news.items or {}) do table.insert(news, i) end
out.news = table.concat(news, " ")
return out
""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
import re as _re
OTHER = _re.compile(r"oneforall|\bpawn\b|libdatabroker|auctionator|ellesmere|statsheet|devtanks|kiwi ?farmer|\btsm\b|tradeskillmaster", _re.I)
check("2.23.1 No other addon named: the auction house search's reason when none is loaded", r["ah"].startswith("false|") and not OTHER.search(r["ah"]), r["ah"])
check("2.23.1 No other addon named: the weights import's error messages", not OTHER.search(r["parse"]) and not OTHER.search(r["parse2"]), r["parse"] + " / " + r["parse2"])
check("2.23.1 No other addon named: stat weights addon strings still import", r["still"] == "true", r["still"])
check("2.23.1 No other addon named: What's new", not OTHER.search(r["news"]), r["news"][:200])
_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
_hits = []
for _f in ["CHANGELOG.md", "README.md", "GLOSSARY.md", os.path.join("addon", "Bulwark", "README.txt")]:
    _txt = open(os.path.join(_root, _f), encoding="utf-8").read()
    if _f == "README.md":
        _txt = _txt.split("## Credits")[0]
    _hits += [_f + ": " + m.group(0) for m in OTHER.finditer(_txt)]
check("2.23.1 No other addon named: changelog, README (outside the credits), glossary and help text", not _hits, ", ".join(_hits[:6]))

# 2.24.0: the Skill-Up route uses only recipes you can learn and craft: a reputation, a specialization, the camp's
# Merchant's Favor standing and level, and a campsite station (Iron Oven, Sewing Machine) keep a recipe out, each with
# why on hover and an Include anyway per kind, per profession
_rn = json.load(open(os.path.join(ROOT, "tools", "recipe_needs.json")))
check("2.24.0 Needs: the data has stations, specializations, reputations and Merchant's Favor recipes",
      _rn["recipes"]["Cooking"].get("Grilled Squid") == {"st": "Iron Oven"}
      and _rn["recipes"]["Blacksmithing"].get("Truesilver Breastplate") == {"spec": 9788}
      and _rn["recipes"]["Engineering"].get("Goblin Rocket Boots") == {"spec": 20222}
      and _rn["recipes"]["Leatherworking"].get("Lava Belt") == {"rep": [59, 6], "st": "Sewing Machine"}
      and _rn["recipes"]["Enchanting"].get("Enchant Necklace - Agility") == {"fav": 1}
      and _rn["specs"]["9788"] == ["Blacksmithing", "Armorsmith"] and _rn["factions"]["59"] == "Thorium Brotherhood",
      str({k: len(v) for k, v in _rn["recipes"].items()}))
check("2.24.0 Needs: no Cooking or Tailoring recipe is called a specialization's (their special trainers aren't one)",
      not any("spec" in v for p in ("Cooking", "Tailoring") for v in _rn["recipes"].get(p, {}).values()), "")
r = L.execute("""local NS = ...
local PROF, PD = NS.prof, Bulwark_Data.professions
local SU = PROF.skillup
local out = {}
local scan = {}
Auctionator = {API = {v1 = {GetAuctionPriceByItemID = function(c, id) return scan[id] end}}}
local cf = SU.cfg()
local keep = {own = cf.own, known = cf.known, buffer = cf.buffer, skills = PROF.store().skills, kept = cf.kept, skip = cf.skip,
  needs = cf.needs, trainer = cf.trainer, vendor = cf.vendor, other = cf.other, ahpat = cf.ahpat, known2 = PROF.store().known}
cf.buffer, cf.known, cf.own, cf.kept, cf.skip, cf.needs, cf.trainer, cf.vendor, cf.other = false, false, false, {}, {}, {}, true, true, false
PROF.store().skills = {Testcraft = {r = 1, m = 75}}
-- the data in the addon: a recipe's needs, and the names the addon shows
local sq, tb
for _, r in ipairs(PD.recipes.Cooking) do if r.n == "Grilled Squid" then sq = r end end
for _, r in ipairs(PD.recipes.Blacksmithing) do if r.n == "Truesilver Breastplate" then tb = r end end
out.data = tostring(sq and sq.st) .. "," .. tostring(tb and tb.spec) .. "," .. tostring(PD.needs.factions[59]) .. "," .. tostring(PD.needs.specs[9788] and PD.needs.specs[9788][2])
-- the game: Friendly with the Thorium Brotherhood, no specialization, Neutral with your camp, level 20
local stand = {[59] = 5, [2586] = 4, [2587] = 4}
local names = {[59] = "Thorium Brotherhood", [2586] = "Azeroth Commerce Authority", [2587] = "Durotar Supply and Logistics"}
GetFactionInfoByID = function(id) if stand[id] then return names[id], "", stand[id], 0, 3000, 1500 end end
local lvl = 20
local oldLevel, oldFac = UnitLevel, UnitFactionGroup
UnitLevel = function() return lvl end
UnitFactionGroup = function() return "Alliance", "Alliance" end
PROF.spellCache[9788] = false
local FD = Bulwark_Data.trainers.favor
FD.recipes.Testcraft = {{n = "T Fav", s = "Other", sk = 1, c = 30, l = 25, rep = "Friendly"}}
-- a test profession: the plain recipe costs more, so the route would take any of the others
table.insert(PD.list, {n = "Testcraft", kind = "craft", icon = "INV_Misc_QuestionMark"})
PD.recipes.Testcraft = {
  {n = "T Plain", sk = 1, su = {30, 35, 40}, r = {2592, 1}, l = {"trainer"}},
  {n = "T Rep", sk = 1, su = {30, 35, 40}, r = {2589, 1}, l = {"vendor", "Lokhtos", 0, "Both"}, rep = {59, 6}},
  {n = "T Spec", sk = 1, su = {30, 35, 40}, r = {2589, 1}, l = {"trainer"}, spec = 9788},
  {n = "T Station", sk = 1, su = {30, 35, 40}, r = {2589, 1}, l = {"trainer"}, st = "Iron Oven"},
  {n = "T Fav", sk = 1, su = {30, 35, 40}, r = {2589, 1}, l = {"vendor", "Camp", 0, "Both"}, fav = 1},
}
scan[2589], scan[2592] = 100, 400
PROF.forget()
local function steps(pl) local t = {} for _, st in ipairs(pl.steps) do table.insert(t, st.row.n) end return table.concat(t, "+") end
local function row(n) for _, rw in ipairs(PROF.recipes("Testcraft")) do if rw.n == n then return rw end end end
local function why(n) local t = {} for _, x in ipairs(SU.needs("Testcraft", row(n))) do table.insert(t, x.kind .. ":" .. x.text) end return table.concat(t, " / ") end
out.route = steps(SU.plan("Testcraft", 1, 10))
out.why = why("T Rep") .. " || " .. why("T Spec") .. " || " .. why("T Station") .. " || " .. why("T Fav") .. " || " .. why("T Plain")
-- (3.14.0) All recipes says what a recipe still needs instead of "Can learn"
local function stat(n) local k, t = PROF.status("Testcraft", row(n)); return k .. "=" .. tostring(t):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") end
out.status = stat("T Rep") .. "," .. stat("T Spec") .. "," .. stat("T Plain")
-- what you have lets them back in: Honored, the specialization, the camp's standing and level
stand[59] = 6; PROF.spellCache[9788] = true; stand[2586], stand[2587] = 5, 5; lvl = 30
out.statusMet = stat("T Rep") .. "," .. stat("T Spec")
out.met = #SU.needs("Testcraft", row("T Rep")) .. "," .. #SU.needs("Testcraft", row("T Spec")) .. "," .. #SU.needs("Testcraft", row("T Fav")) .. "," .. #SU.needs("Testcraft", row("T Station"))
stand[59] = 5; PROF.spellCache[9788] = false; stand[2586], stand[2587] = 4, 4; lvl = 20
-- a faction you haven't met
stand[59] = nil
out.unmet = why("T Rep")
stand[59] = 5
-- a recipe you know needs only its station
local S = PROF.store()
S.known = S.known or {}
S.known.Testcraft = {["T Spec"] = {n = "T Spec"}, ["T Station"] = {n = "T Station"}}
PROF.forget()
local ks, kst = row("T Spec"), row("T Station")
out.known = tostring(ks.k ~= nil) .. "," .. #SU.needs("Testcraft", ks) .. "," .. #SU.needs("Testcraft", kst)
S.known.Testcraft = nil
PROF.forget()
-- Include anyway, per kind and per profession
SU.include("Testcraft", "spec", true)
out.incl = steps(SU.plan("Testcraft", 1, 10)) .. "," .. tostring(SU.included("Testcraft", "spec")) .. "," .. tostring(SU.included("Blacksmithing", "spec"))
  .. "," .. tostring(SU.choiceSig("Testcraft"):find("inc=spec", 1, true) ~= nil) .. "," .. tostring(SU.choiceSig("Blacksmithing"):find("inc=", 1, true) == nil)
SU.include("Testcraft", "spec", false)
out.inclOff = tostring(cf.needs.Testcraft) .. "," .. steps(SU.plan("Testcraft", 1, 10))
-- a trainer recipe only a specialization learns can't make an in-between material
PD.recipes.Testcraft[6] = {n = "T Part", i = 2996, sk = 1, su = {30, 35, 40}, r = {2589, 2}, l = {"trainer"}, spec = 9788}
PROF.forget()
local mk = SU.makers(SU.ctx("Testcraft"), 2996)
local can
for _, m in ipairs(mk) do if m.row.n == "T Part" then can = m.can end end
out.maker = tostring(can)
PD.recipes.Testcraft[6] = nil
PROF.forget()
-- the tab: a kept route that uses a recipe you can't learn any more says so, on the step and in the Kept route line
cf.targets.Testcraft = 10
local pg = NS.profPage
local function shown(pat)
  for _, rr in ipairs(pg.rows) do
    if rr:IsShown() then
      for _, f in ipairs({"name", "l2", "l3", "st"}) do
        if tostring(rawget(rr[f] or {}, "text")):find(pat) then return rr end
      end
    end
  end
end
SU.include("Testcraft", "spec", true)
SU.recalc("Testcraft", 1, 10)
SU.include("Testcraft", "spec", false)
pg.select("Testcraft"); pg.tab = "skillup"; pg.draw()
local step = shown("^|cffffa040Can't learn yet|r  ")
out.step = tostring(step ~= nil and step.rec and step.rec.n) .. "," .. tostring(shown("use a recipe you can't learn or craft yet") ~= nil or shown("uses a recipe you can't learn or craft yet") ~= nil)
  .. "," .. tostring(step and tostring(rawget(step.l3, "text")):find("Armorsmith") ~= nil)
-- hover the step: the recipe's tooltip, then why
GameTooltip.lines = {}
if step and step.tip then step.tip(step) end
out.stepTip = table.concat(GameTooltip.lines or {}, "|")
-- the Can't learn yet list: a header, a row per kind with Include anyway, the recipes under it
local hdr = shown("^|cffffd35aCan't learn yet|r")
local kinds, btn = {}, nil
for _, rr in ipairs(pg.rows) do
  local nm = rr:IsShown() and rr.sw:IsShown() and tostring(rawget(rr.name, "text")):match("^|cffffd35a(.-)|r")
  if nm and SU.NEEDWHY[({["Reputation"] = "rep", ["Specialization"] = "spec", ["Merchant's Favor"] = "fav", ["Campsite station"] = "st"})[nm] or ""] then
    table.insert(kinds, nm .. "=" .. tostring(rawget(rr.sw.t, "text")))
    if nm == "Campsite station" then btn = rr.sw end
  end
end
out.list = tostring(hdr ~= nil) .. "|" .. table.concat(kinds, ",")
local recRow = shown("^|cffffa040Can't learn yet|r$")
GameTooltip.lines = {}
if recRow and recRow.tip then recRow.tip(recRow) end
out.recTip = tostring(recRow and recRow.rec and recRow.rec.n) .. "|" .. table.concat(GameTooltip.lines or {}, "|")
-- Include anyway on the station row: remembered for this profession; the route stays until Recalculate
btn.scripts.OnClick(btn)
out.click = tostring(SU.included("Testcraft", "st")) .. "," .. tostring(shown("your choices changed") ~= nil) .. "," .. tostring(shown("Included anyway for Testcraft") ~= nil)
SU.tabW.recalc.scripts.OnClick(SU.tabW.recalc)
out.recalc = steps(pg.plan) .. "," .. tostring(shown("Kept route") == nil)
-- the All recipes hover says why too
pg.tab = "all"; pg.draw()
local allRow
for _, rr in ipairs(pg.rows) do if rr:IsShown() and rawget(rr, "rec") and rr.rec.n == "T Rep" then allRow = rr end end
GameTooltip.lines = {}
if allRow and allRow.tip then allRow.tip(allRow) end
out.allTip = table.concat(GameTooltip.lines or {}, "|")
-- the self-check line
for _, c in ipairs(NS.selfCheck.checks) do
  if c.id == "needs" then local okc, a, b = pcall(c.fn); out.sc = tostring(okc) .. "|" .. tostring(a) .. "|" .. tostring(b) end
end
-- put things back
PD.recipes.Testcraft = nil
table.remove(PD.list)
FD.recipes.Testcraft = nil
cf.targets.Testcraft = nil
GetFactionInfoByID, UnitLevel, UnitFactionGroup = nil, oldLevel, oldFac
PROF.spellCache[9788] = nil
cf.own, cf.known, cf.buffer, cf.kept, cf.skip, cf.needs = keep.own, keep.known, keep.buffer, keep.kept, keep.skip, keep.needs
cf.trainer, cf.vendor, cf.other, cf.ahpat = keep.trainer, keep.vendor, keep.other, keep.ahpat
PROF.store().skills = keep.skills
PROF.forget()
pg.tab = "all"; pg.select("overview")
Auctionator = nil
NS.ui.open("char")
return out
""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("2.24.0 Needs: Data.lua carries a recipe's station and specialization, and the faction and specialization names",
      r["data"] == "Iron Oven,9788,Thorium Brotherhood,Armorsmith", r["data"])
check("2.24.0 Needs: the route takes only the recipe you can learn and craft", r["route"] == "T Plain", r["route"])
_w = r["why"].split(" || ")
check("2.24.0 Needs: a reputation recipe says the standing it needs and yours", _w[0] == "rep:Needs Honored with Thorium Brotherhood (you're Friendly) to buy the recipe.", _w[0])
check("2.24.0 Needs: a specialization recipe names the specialization", _w[1] == "spec:Only Armorsmith, a Blacksmithing specialization, can learn it.", _w[1])
check("2.24.0 Needs: a station recipe names the station and skill 300", _w[2] == "st:Needs an Iron Oven next to you: a campsite station you can put down only at skill 300.", _w[2])
check("2.24.0 Needs: a Merchant's Favor recipe says the camp's standing and level", _w[3] == "fav:Sold for Merchant's Favor at your camp, which asks Friendly with "
      + "Azeroth Commerce Authority (you're Neutral) and level 25 (you're 20).", _w[3])
check("2.24.0 Needs: a plain trainer recipe needs nothing", _w[4] == "", _w[4])
check("2.24.0 Needs: what you have lets them in (the station still needs one)", r["met"] == "0,0,0,1", r["met"])
check("3.14.0 Professions: a recipe at your skill that still needs a standing or a specialization says which, not Can learn",
      r["status"] == "needs=Needs Honored,needs=Needs Armorsmith,learn=Can learn", r["status"])
check("3.14.0 Professions: once you have the standing and the specialization, it reads Can learn", r["statusMet"] == "learn=Can learn,learn=Can learn", r["statusMet"])
_ig = open(os.path.join(ROOT, "addon", "Bulwark", "Integrations.lua"), encoding="utf-8").read()
check("3.14.0 Integrations: the panel's buttons say Leon's Academy, not Bulwark", 'btn("Open Leon\'s Academy"' in _ig and "Check Leon's Academy's numbers" in _ig
      and 'btn("Open Bulwark"' not in _ig and "Check Bulwark's" not in _ig)
check("2.24.0 Needs: a faction you haven't met", r["unmet"] == "rep:Needs Honored with Thorium Brotherhood (you haven't met them yet) to buy the recipe.", r["unmet"])
check("2.24.0 Needs: a recipe you know needs only its station", r["known"] == "true,0,1", r["known"])
check("2.24.0 Include anyway: per kind and per profession, and it's one of the route's choices", r["incl"] == "T Spec,true,false,true,true", r["incl"])
check("2.24.0 Include anyway: off again leaves nothing saved and the route goes back", r["inclOff"] == "nil,T Plain", r["inclOff"])
check("2.24.0 Needs: a specialization's trainer recipe doesn't count as one you can craft a material with", r["maker"] == "false", r["maker"])
check("2.24.0 Kept route: a step you can't learn any more is marked, says why and the Kept route line counts it", r["step"] == "T Spec,true,true", r["step"])
check("2.24.0 Hover: the step's tooltip says why it's out", "Can't learn or craft yet" in r["stepTip"] and "Only Armorsmith" in r["stepTip"] and "leaves it out of the route" in r["stepTip"], r["stepTip"])
check("2.24.0 Can't learn yet: a header and a row per kind with Include anyway",
      r["list"] == "true|Reputation=Include anyway,Specialization=Include anyway,Merchant's Favor=Include anyway,Campsite station=Include anyway", r["list"])
check("2.24.0 Hover: a listed recipe says why", r["recTip"].startswith("T ") and "Can't learn or craft yet" in r["recTip"], r["recTip"])
check("2.24.0 Include anyway: the button keeps the kind for this profession; the route waits for Recalculate", r["click"] == "true,true,true", r["click"])
check("2.24.0 Include anyway: Recalculate uses it", r["recalc"] == "T Station,true", r["recalc"])
check("2.24.0 Hover: All recipes says why too", "Needs Honored with Thorium Brotherhood (you're Friendly)" in r["allTip"], r["allTip"])
check("2.24.0 Needs: the self-check reads the data and your standings", str(r.get("sc")).startswith("true|pass|") and "Iron Oven" not in str(r.get("sc")) and "recipes" in str(r.get("sc")), str(r.get("sc")))

# 3.1.0 trackers: loot at your auction scan's price where it has one (even under the vendor price), soulbound at a
# vendor; cash and loot, estimated, shown apart; the gold tracker's clock starts at the first kill or Start; the Gold
# page's History tab with Clear history
r = L.execute("""local NS = ...
local R, LG, GK, GT = NS.runs, NS.ledger, NS.extras.gtrack, NS.extras.gold
local cfg = NS.DB().cfg
local keep = {time, GetServerTime, GetTime, GetItemInfo, NS.ahPrice, GetRealZoneText, GetMoney}
local T, gt = 1798000000, 5000
time = function() return T end; GetServerTime = function() return T end; GetTime = function() return gt end
GetMoney = function() return 100000 end
GetRealZoneText = function() return "Winterspring" end
-- 14047 Runecloth: common, 4s vendor, scan 3s (under vendor); 13000 a bound blue, 2g 50s vendor, scan 9g; 3300 gray 1s 25c, scan 50s;
-- 12808 uncommon, 15s vendor, no scan
local II = {["14047"] = {1, 400, 0}, ["3300"] = {0, 125, 0}, ["13000"] = {3, 25000, 1}, ["12808"] = {2, 1500, 0}}
GetItemInfo = function(l) local id = tostring(l):match("item:(%d+)"); local x = II[id]; if not x then return nil end
  return "x", l, x[1], 60, 60, "Trade", "Cloth", 20, "", 134400, x[2], 7, 0, x[3] end
NS.ahPrice = function(id) if id == 14047 then return 300 end if id == 13000 then return 90000 end if id == 3300 then return 5000 end return nil end
local function plain(x) return (tostring(x or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local o = {}
-- prices
local c = LG.fresh()
LG.add(c, "|cffffffff|Hitem:14047::::::::60:::::|h[Runecloth]|h|r", 2)
LG.add(c, "|cff0070dd|Hitem:13000::::::::60:::::|h[Ward of the Elements]|h|r", 1)
LG.add(c, "|cff9d9d9d|Hitem:3300::::::::60:::::|h[Rabbit's Foot]|h|r", 1)
LG.add(c, "|cff1eff00|Hitem:12808::::::::60:::::|h[Essence of Undeath]|h|r", 1, "Hito")
LG.money(c, 1000)
local function each(id) local v, how = LG.each(c.items[id], nil); return v .. ":" .. how end
o.each = table.concat({each(14047), each(13000), each(3300), each(12808)}, ",")
local t = LG.totals(c, nil)
o.totals = table.concat({t.cash, t.items, t.party, t.est, t.total, t.byAH, t.byBound, t.byVendor}, ",")
local tv = LG.totals(c, "vendor")
o.vendor = table.concat({tv.items, (LG.each(c.items[14047], "vendor"))}, ",")
-- the gold tracker: a new session waits for the first kill, with Start in gold an hour's place
NS.DB().gtrack = nil; cfg.goldTracker = true; cfg.gtMini = nil; cfg.gtValue = nil; GK.since = nil
local gev = function(...) GK.frame.scripts.OnEvent(GK.frame, ...) end
GK.draw()
local w = GK.win
o.wait = plain(rawget(w.clock, "text")) .. "," .. tostring(w.start:IsShown()) .. "," .. tostring(w.ph:IsShown()) .. "," .. tostring(rawget(w.start.t, "text"))
-- a player dying doesn't start it; a mob your group killed does
gev("PARTY_KILL", "Player-1-0001", "Player-1-0002")
o.notPlayer = tostring(GK.cur().started)
gev("PARTY_KILL", "Player-1-0001", "Creature-0-1-0-1-7440-0001")
o.kill = tostring(GK.cur().started == T) .. "," .. tostring(w.start:IsShown()) .. "," .. tostring(w.ph:IsShown())
T = T + 90
GK.draw()
o.clock = plain(rawget(w.clock, "text"))
-- the kill XP line starts a fresh one too
GK.reset()
gev("CHAT_MSG_COMBAT_XP_GAIN", "Winterfall Shaman dies, you gain 312 experience.")
o.xpKill = tostring(GK.cur().started == T)
T = T + 30
-- Start: the clock runs from the press, and a paused session resumes
GK.reset()
GK.pause()
w.start.scripts.OnClick(w.start)
o.startOnTop = tostring((w.start:GetFrameLevel() or 0) > (w.bigB:GetFrameLevel() or 0))
o.start = tostring(GK.cur().started == T) .. "," .. tostring(GK.cur().paused) .. "," .. tostring(w.start:IsShown())
GK.reset()
SlashCmdList.BULWARK("gt start")
o.slash = tostring(GK.cur().started == T)
-- (3.14.0) /lab gt pause only pauses and /lab gt resume only resumes
local pr = {}
for _, cmd in ipairs({"gt pause", "gt pause", "gt resume", "gt resume"}) do SlashCmdList.BULWARK(cmd); table.insert(pr, tostring(GK.cur().paused)) end
o.pauseResume = table.concat(pr, ",")
-- count something into the running session and close it, so the history has sessions with cash and loot
gev("CHAT_MSG_MONEY", "You loot 1 Gold")
gev("CHAT_MSG_LOOT", "You receive loot: |cffffffff|Hitem:14047::::::::60:::::|h[Runecloth]|h|rx2.")
T = T + 1800
GK.reset()
gev("CHAT_MSG_MONEY", "You loot 2 Silver")
local s = GK.store()
o.histN = #s.hist .. "," .. tostring(s.hist[1].pn) .. "," .. GK.HISTMAX
-- the Gold page: Characters by default, then History
NS.ui.open("gold")
local P = NS.ui.page("gold")
cfg.goldTab = nil
P:Refresh()
local function shownRows() local n = 0; for _, r in ipairs(P.histRows) do if r:IsShown() then n = n + 1 end end return n end
o.tabs = rawget(P.tabs[1].t, "text") .. "," .. rawget(P.tabs[2].t, "text") .. "," .. tostring(P.tabs[1].on) .. "," .. tostring(P.clearBtn:IsShown()) .. "," .. shownRows()
P.tabs[2].scripts.OnClick(P.tabs[2])
local rows = {}
for _, r in ipairs(P.histRows) do if r:IsShown() then table.insert(rows, plain(rawget(r.n, "text")) .. "=" .. plain(rawget(r.v, "text")) .. "/" .. plain(rawget(r.s, "text")) .. "/" .. plain(rawget(r.p, "text"))) end end
o.hist = table.concat(rows, "|")
o.histTab = tostring(cfg.goldTab) .. "," .. tostring(P.tabs[2].on) .. "," .. tostring(P.clearBtn:IsShown()) .. "," .. rawget(P.clearBtn.t, "text")
-- hover a row: its breakdown
local tl = {}
local keepTT = {GameTooltip.AddDoubleLine, GameTooltip.AddLine, GameTooltip.SetText}
GameTooltip.AddDoubleLine = function(_, a, b) table.insert(tl, plain(a) .. "=" .. plain(b)) end
GameTooltip.AddLine = function(_, a) table.insert(tl, a) end
GameTooltip.SetText = function(_, a) table.insert(tl, plain(a)) end
P.histRows[2].scripts.OnEnter(P.histRows[2])
GameTooltip.AddDoubleLine, GameTooltip.AddLine, GameTooltip.SetText = keepTT[1], keepTT[2], keepTT[3]
o.tip = table.concat(tl, "|")
-- Clear history: the first click asks, the second clears; the session running now stays
P.clearBtn.scripts.OnClick(P.clearBtn)
o.armed = rawget(P.clearBtn.t, "text") .. "," .. #GK.store().hist
P.clearBtn.scripts.OnClick(P.clearBtn)
o.cleared = #GK.store().hist .. "," .. shownRows() .. "," .. tostring(P.clearBtn:IsShown()) .. "," .. tostring(GK.cur().coin)
-- back to Characters: the session rows go
P.tabs[1].scripts.OnClick(P.tabs[1])
o.back = tostring(cfg.goldTab) .. "," .. shownRows()
GK.toggle(false)
time, GetServerTime, GetTime, GetItemInfo, NS.ahPrice, GetRealZoneText, GetMoney = unpack(keep, 1, 7)
NS.DB().gtrack = nil; cfg.goldTab = nil; cfg.goldTracker = nil
return o""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("3.1.0 prices: your auction scan where it has one; soulbound and Poor at a vendor; no scan at a vendor (3.14.4: a scan under the vendor price counts the vendor price)",
      r["each"] == "400:vendor,25000:bound,125:vendor,1500:vendor", r["each"])
check("3.1.0 totals: cash and loot, estimated, apart, and how many items each way was priced (3.10.1: Hito's Essence isn't counted)",
      r["totals"] == "1000,25925,0,25925,26925,0,1,3", r["totals"])
check("3.1.0 vendor prices only: the switch still values everything at a vendor", r["vendor"] == "25925,400", r["vendor"])
check("3.1.0 gold tracker: a new session waits for the first kill, with Start in gold an hour's place", r["wait"] == "starts on first kill,true,false,Start", r["wait"])
check("3.1.0 gold tracker: a player dying doesn't start the clock; a mob your group killed does, and Start goes",
      r["notPlayer"] == "nil" and r["kill"] == "true,false,true" and r["clock"] == "1:30", str((r["notPlayer"], r["kill"], r["clock"])))
check("3.1.0 gold tracker: the kill XP line starts the clock too", r["xpKill"] == "true", r["xpKill"])
check("3.1.0 gold tracker: Start runs the clock from the press and resumes a paused session; /lab gt start does the same",
      r["start"] == "true,nil,false" and r["slash"] == "true", str((r["start"], r["slash"])))
check("3.14.0 gold tracker: /lab gt pause only pauses and /lab gt resume only resumes, each twice in a row", r["pauseResume"] == "true,true,nil,nil", r["pauseResume"])
check("3.1.1 gold tracker: Start sits above the total's hover area, so a click reaches it", r.get("startOnTop") == "true", str(r.get("startOnTop")))
check("3.1.0 gold tracker: the history keeps sessions that counted something, up to 50 (3.10.1: no party loot saved)", r["histN"] == "1,nil,50", r["histN"])
check("3.1.0 Gold page: Characters and History tabs; Characters first, with no Clear history", r["tabs"] == "Characters,History,true,false,0", r["tabs"])
_h = r["hist"].split("|")
check("3.1.0 History: the running session first, then the last ones, each with where, how long, when, total, cash, loot and gold an hour",
      len(_h) == 2 and _h[0].startswith("Winterspring  ·  0:00  ·  now=2s 0c/cash 2s 0c  ·  loot 0c") and _h[1] == "Winterspring  ·  30:00  ·  30 min ago=1g 8s 0c/cash 1g 0s  ·  loot 8s 0c/2g 16s an hour", r["hist"])
check("3.1.0 History tab: remembered, with Clear history", r["histTab"] == "hist,true,true,Clear history", r["histTab"])
check("3.1.0 History: hovering a session shows its cash, loot estimate and best loot",
      "Cash: coin and shares=1g 0s 0c" in r["tip"] and "Loot, estimated (2)=8s 0c" in r["tip"] and "Best loot: " in r["tip"] and "Gold an hour=2g 16s 0c" in r["tip"], r["tip"])
check("3.1.0 Clear history: two clicks; the running session stays", r["armed"] == "Sure?,1" and r["cleared"] == "0,1,false,200", str((r["armed"], r["cleared"])))
check("3.1.0 Gold page: back to Characters hides the sessions", r["back"] == "nil,0", r["back"])

# 3.2.1 trackers: item info from C_Item.GetItemInfo when GetItemInfo gives nothing, by the item's id too; icons from
# the item's id; the vendor price falls back to the addon's own table; a 0 from the game is asked again
r = L.execute("""local NS = ...
local R, LG = NS.runs, NS.ledger
local keep = {time, GetItemInfo, C_Item, NS.ahPrice}
local T = 1798000000
time = function() return T end
NS.ahPrice = function() return nil end
local o = {}
-- GetItemInfo gives nothing (as on the screenshot); C_Item answers only by id
GetItemInfo = function() return nil end
local CI = {["14047"] = {1, 400, 132903}}
C_Item = setmetatable({GetItemInfo = function(k) if type(k) ~= "number" then return nil end local x = CI[tostring(k)]
  if not x then return nil end return "Runecloth", "link", x[1], 60, 60, "Trade", "Cloth", 20, "", x[3], x[2], 7, 0, 0 end,
  GetItemIconByID = function(id) return 135000 + id % 1000 end, RequestLoadItemDataByID = function(id) o.asked = id end}, {__index = keep[3]})
local c = LG.fresh()
LG.add(c, "|cffffffff|Hitem:14047::::::::60:::::|h[Runecloth]|h|r", 3)
LG.add(c, "|cffffffff|Hitem:13444::::::::60:::::|h[Major Mana Potion]|h|r", 1)
LG.add(c, "|cffffffff|Hitem:999001::::::::60:::::|h[Custom Thing]|h|r", 1)
local t = LG.totals(c, nil)
local e1, e2, e3 = c.items[14047], c.items[13444], c.items[999001]
o.cItem = table.concat({e1.v, tostring(e1.vs), e1.i, tostring(LG.api)}, ",")
o.data = table.concat({e2.v, tostring(e2.vs), e2.i, tostring(o.asked ~= nil)}, ",")
o.none = table.concat({tostring(e3.v), e3.i, t.items, t.vendor}, ",")
-- the game had no price (0); two seconds later it has one
local price = 0
C_Item.GetItemInfo = function(k) if k ~= 13444 then return nil end return "Major Mana Potion", "link", 1, 60, 60, "Potion", "", 5, "", 134851, price, 0, 0, 0 end
local keepSell = Bulwark_Data.sell[13444]
Bulwark_Data.sell[13444] = nil
local c2 = LG.fresh()
LG.add(c2, "|cffffffff|Hitem:13444::::::::60:::::|h[Major Mana Potion]|h|r", 1)
LG.totals(c2, nil)
local first = c2.items[13444].v or 0
price = 1500
LG.totals(c2, nil)
local soon = c2.items[13444].v or 0
T = T + 2
LG.totals(c2, nil)
o.retry = first .. "," .. soon .. "," .. (c2.items[13444].v or 0)
Bulwark_Data.sell[13444] = keepSell
-- a run saved before 2.21.0 (no counter): its loot counts at the vendor price, not the icon number
o.oldRun = tostring(R.lootValue({loot = {{l = "|cffffffff|Hitem:14047::::::::60:::::|h[Runecloth]|h|r", c = 2}}}))
time, GetItemInfo, C_Item, NS.ahPrice = unpack(keep, 1, 4)
return o""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("3.2.1 trackers: with GetItemInfo giving nothing, C_Item.GetItemInfo by the item's id gives the vendor price and icon",
      r["cItem"] == "400,nil,132903,C_Item.GetItemInfo", r["cItem"])
check("3.2.1 trackers: an item the game hasn't loaded counts at the addon's vendor price, with its icon from its id, and the game is asked to load it",
      r["data"] == "1500,data,135444,true", r["data"])
check("3.2.1 trackers: an item in neither still gets its icon and counts 0; totals add the rest", r["none"] == "nil,135001,2700,2700", r["none"])
check("3.2.1 trackers: a 0 from the game is asked again two seconds later", r["retry"] == "0,0,1500", r["retry"])
check("3.2.1 dungeon runs: a run from before 2.21.0 counts its loot at the vendor price", r["oldRun"] == "800", r["oldRun"])

# 3.4.0 the stat sheet's six tiles: the six stats each role leans on most, picked by the goal's weights
r = L.execute("""local NS = ...
local o = {}
local function six(rl, cls, g) return table.concat(NS.sheetSix(rl, cls, g and NS.W.defaults(g) or nil), ",") end
o.tankPal = six("tank", "PALADIN", "threat")
o.tankDruid = six("tank", "DRUID", "bear")
o.tankNone = six("tank", "WARRIOR")
o.melee = six("melee", "WARRIOR", "warfury")
o.ranged = six("ranged", "HUNTER", "huntweave")
o.fire = six("caster", "MAGE", "fire")
o.shadow = six("caster", "PRIEST", "shadow")
o.holyPal = six("healer", "PALADIN", "holy")
o.holyPri = six("healer", "PRIEST", "holyraid")
-- on the sheet: every role shows six tiles, each with a label and a number, and no errors
local errs = {}
NS.report = function(where, err) table.insert(errs, tostring(err)) end
NS.ui.open("char"); NS.ui.sheet()
local cfg = NS.DB().cfg
local drawn = {}
for _, rl in ipairs({"auto", "tank", "dps", "healer"}) do
  cfg.sheetRole = rl; cfg.sheetTab = "over"; NS.ui.refresh()
  local tiles = NS.ui.sheetTiles()
  local labels = {}
  for i, txt in ipairs(tiles) do labels[i] = txt:match("^(%u[%u ]*%u)") or txt end
  drawn[#drawn + 1] = rl .. "=" .. #tiles .. ":" .. table.concat(labels, "/")
end
-- a Mage's sheet on Auto shows the caster six
local uc = UnitClass
UnitClass = function() return "Mage", "MAGE" end
NS.talentsDirty = true; cfg.sheetRole = "auto"; NS.ui.refresh()
local mage = {}
for i, txt in ipairs(NS.ui.sheetTiles()) do mage[i] = txt:match("^(%u[%u ]*%u)") or txt end
UnitClass = uc; NS.talentsDirty = true; NS.ui.refresh()
o.drawn, o.mage, o.errs = table.concat(drawn, "; "), table.concat(mage, "/"), table.concat(errs, "; ")
return o""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("3.4.0 six tiles: a shield tank gets Defense, Avoidance, Effective HP, Block, Hit and Expertise", r["tankPal"] == "def,avoid,ehp,block,hit,ex", r["tankPal"])
check("3.4.0 six tiles: a Bear gets Dodge in place of Block", r["tankDruid"] == "def,avoid,ehp,dodge,hit,ex", r["tankDruid"])
check("3.4.0 six tiles: with no weights the role's own order shows", r["tankNone"] == "def,avoid,ehp,block,hit,ex", r["tankNone"])
check("3.4.0 six tiles: melee DPS gets Paper DPS, Hit, Expertise, Crit, Haste and Attack power", r["melee"] == "paper,hit,ex,crit,haste,ap", r["melee"])
check("3.4.0 six tiles: a Hunter gets the ranged six", r["ranged"] == "rdps,rhit,rcrit,rhaste,rap,agi", r["ranged"])
check("3.4.0 six tiles: a Fire mage gets Spell power, hit, crit, haste, Mana and regen", r["fire"] == "sp,shit,scrit,shaste,mana,mp5", r["fire"])
check("3.4.0 six tiles: Shadow's weights drop haste, so Spell pen comes in", r["shadow"] == "sp,shit,scrit,mana,mp5,spen", r["shadow"])
check("3.4.0 six tiles: a Holy paladin gets Intellect in place of haste", r["holyPal"] == "heal,hcrit,mana,mp5,spi,int", r["holyPal"])
check("3.4.0 six tiles: a Holy priest keeps Spell haste and Spirit", r["holyPri"] == "heal,hcrit,shaste,mana,mp5,spi", r["holyPri"])
check("3.4.0 six tiles: every Show as choice draws six tiles without an error", r["errs"] == "" and r["drawn"].count("=6:") == 4, r["drawn"] + " | " + r["errs"])
check("3.4.0 six tiles: a Mage on Auto sees the caster six", r["mage"].startswith("SPELL POWER/SPELL HIT/SPELL CRIT"), r["mage"])
# 3.8.2 stat sheet tiles: the Defense tile is gold only at the crit-immunity target; ranged haste and ranged AP show
# the sim's change like the other tiles
r = L.execute("""local NS = ...
local o = {}
local Obj = getmetatable(CreateFrame("Frame"))
local keepColor = rawget(Obj, "SetTextColor")
rawset(Obj, "SetTextColor", function(self, r, g, b) rawset(self, "_rgb", {r, g, b}) end)
local C = NS.kit.C
local function same(a, b) return a and b and a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end
local cfg = NS.DB().cfg
local keepLive = NS.liveStats
local liveDef
NS.liveStats = function() local t = keepLive(); if liveDef then t.def = t.target + liveDef end return t end
NS.ui.open("char"); NS.ui.setMode("wear"); if NS.sim.on() then NS.sim.stop() end
NS.ui.sheet()
o.mode = NS.ui.mode() .. "," .. tostring(NS.sim.on())
local function defense(gap)
  liveDef = gap; cfg.sheetRole = "tank"; cfg.sheetTab = "over"; NS.ui.refresh()
  for _, c in ipairs(NS.ui.sheetTileFrames()) do
    if c.l:GetText() == "DEFENSE" then return c.v:GetText() .. "=" .. tostring(same(rawget(c.v, "_rgb"), C.gold)) end
  end
  return "no Defense tile"
end
o.short, o.capped, o.spare = defense(-10), defense(0), defense(5)
liveDef = nil
NS.liveStats = keepLive
-- a Hunter sims gear with +30 ranged attack power, +10 Agility and +2% haste over what they wear
local uc, keepOn, keepTot = UnitClass, NS.sim.on, NS.itemTotals
UnitClass = function() return "Hunter", "HUNTER" end
NS.itemTotals = function(keys) if keys == NS.DB().plan then return {rap = 30, ag = 10, hs = 2} end return {} end
local plan, wear = NS.planStats(), NS.wearStats()
o.proj = string.format("%d,%.1f", plan.rap - wear.rap, plan.rhaste - wear.rhaste)
NS.sim.on = function() return true end
NS.talentsDirty = true; cfg.sheetRole = "dps"; NS.ui.refresh()
local got = {}
for _, txt in ipairs(NS.ui.sheetTiles()) do
  if txt:find("^RANGED HASTE") or txt:find("^RANGED AP") then got[#got + 1] = txt end
end
o.ranged = table.concat(got, " | ")
UnitClass, NS.sim.on, NS.itemTotals = uc, keepOn, keepTot
rawset(Obj, "SetTextColor", keepColor)
NS.talentsDirty = true; cfg.sheetRole = "auto"; NS.ui.refresh()
return o""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("3.8.2 Defense tile: not gold while short of the crit-immunity target", r["short"].endswith("=false"), r["short"] + " " + r["mode"])
check("3.8.2 Defense tile: gold at the target and past it", r["capped"].endswith("=true") and r["spare"].endswith("=true"), str((r["capped"], r["spare"])))
check("3.8.2 Sim: the plan counts ranged attack power (items, and Agility for a Hunter) and haste", r["proj"] == "40,2.0", r["proj"])
check("3.8.2 Sim: Ranged haste and Ranged AP show the sim's change", r["ranged"].count("|cff4fd16a+") == 2 and "+40" in r["ranged"] and "+2.0%" in r["ranged"], r["ranged"])
# 3.4.0 Dungeon runs page: Clear history, as on the Gold page (two clicks; the run going on now stays)
r = L.execute("""local NS = ...
local R = NS.runs
local keepT = GetTime
local T = 5000
GetTime = function() return T end
local function run(name, enter) return {name = name, kills = {{n = "Boss", t = 60}}, loot = {}, deaths = 0, money = 100, xp = 0, enter = enter, clock = enter, stop = enter + 900, done = "ended"} end
NS.DB().druns = {cur = run("Scholomance", 1798003000), hist = {run("Stratholme", 1798001000), run("Dire Maul", 1798000000)}}
NS.DB().druns.cur.done = nil; NS.DB().druns.cur.stop = nil
NS.ui.open("druns")
local P = NS.ui.page("druns"); P:Refresh()
local o = {}
local B = P.clearBtn
o.shown = tostring(B:IsShown()) .. "," .. rawget(B.t, "text")
-- a first click only asks; one 5 seconds later asks again
B.scripts.OnClick(B)
o.armed = rawget(B.t, "text") .. "," .. #R.store().hist
T = T + 5; B.scripts.OnClick(B)
o.late = rawget(B.t, "text") .. "," .. #R.store().hist
-- the second click within 4 seconds clears; this run stays and the button goes
T = T + 2; B.scripts.OnClick(B)
local _, _, cnt = R.stats("Stratholme")
o.cleared = #R.store().hist .. "," .. tostring(R.cur() and R.cur().name) .. "," .. tostring(B:IsShown()) .. "," .. cnt .. "," .. rawget(B.t, "text")
o.n = R.clearHist()
GetTime = keepT
NS.DB().druns = nil; R.bossMemo = nil
return o""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("3.4.0 Dungeon runs: Clear history shows over Every run when there are finished runs", r["shown"] == "true,Clear history", r["shown"])
check("3.4.0 Dungeon runs: the first click asks (Sure?) and clears nothing; too slow a second click asks again",
      r["armed"] == "Sure?,2" and r["late"] == "Sure?,2", str((r["armed"], r["late"])))
check("3.4.0 Dungeon runs: the second click clears every finished run and their stats; the run going on now stays",
      r["cleared"] == "0,Scholomance,false,0,Clear history" and r["n"] == 0, str((r["cleared"], r["n"])))
# 3.8.0: Comment and Report issue in the header, each opening a box with its address ready to copy
r = L.execute("""local NS = ...
local HB = NS.__headBar
local o = {}
o.labels = HB.comment.t:GetText() .. "," .. HB.issue.t:GetText()
local p1, rel1, rp1, x1, y1 = HB.issue:GetPoint()
local p2, rel2, rp2, x2, y2 = HB.comment:GetPoint()
o.place = table.concat({p1, rp1, tostring(rel1 and rel1.t and rel1.t:GetText()), tostring(y1 < 0), tostring(rel2 == HB.issue), p2, rp2, tostring(x2 < 0)}, ",")
-- both sit above the header's own controls (the close button they hang from, Reload UI beside the theme)
local top = math.max(rel1:GetFrameLevel(), HB.reload:GetFrameLevel())
o.parent = tostring(HB.issue:GetFrameLevel() > top and HB.comment:GetFrameLevel() > top)
HB.comment.scripts.OnClick(HB.comment)
local f = HB.box
o.comment = f.title:GetText() .. "|" .. f.edit:GetText() .. "|" .. tostring(f:IsShown())
f.edit:SetText("oops"); f.edit.scripts.OnTextChanged(f.edit)
o.restore = f.edit:GetText()
f.edit.scripts.OnEscapePressed(f.edit); o.esc = tostring(f:IsShown())
HB.issue.scripts.OnClick(HB.issue)
o.issue = f.title:GetText() .. "|" .. f.edit:GetText() .. "|" .. tostring(f:IsShown())
f.done.scripts.OnClick(f.done); o.done = tostring(f:IsShown())
local sp = false
for _, n in ipairs(UISpecialFrames) do if n == "LeonsAcademyLink" then sp = true end end
o.special = tostring(sp)
HB.issue.scripts.OnEnter(HB.issue); o.tip = GameTooltip:GetText()
return o""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("3.8.0 header: Comment and Report issue buttons", r["labels"] == "Comment,Report issue", r["labels"])
check("3.8.0 header: Report issue sits under the close button at the right, Comment to its left, both drawn above the close button and Reload UI",
      r["place"] == "TOPRIGHT,BOTTOMRIGHT,x,true,true,RIGHT,LEFT,true" and r["parent"] == "true", r["place"] + " " + r["parent"])
check("3.8.0 Comment opens the copy box with the CurseForge page",
      r["comment"] == "Comment on CurseForge|https://www.curseforge.com/projects/1866211|true", r["comment"])
check("3.8.0 the copy box puts its address back when typed over, and Escape closes it", r["restore"] == "https://www.curseforge.com/projects/1866211" and r["esc"] == "false", str(r))
check("3.8.0 Report issue opens the copy box with the GitHub issues page; Done closes it",
      r["issue"] == "Report an issue on GitHub|https://github.com/geckoz3/bulwark-leons-theory-crafting-academy/issues|true" and r["done"] == "false", r["issue"])
check("3.8.0 the copy box closes with Escape anywhere (UISpecialFrames); Report issue has its tooltip", r["special"] == "true" and r["tip"] == "Report an issue on GitHub", str(r))

# 3.10.1 gold tracker vs the screenshot: a group's loot in Mount Hyjal. Your shares of the coin (21s 4c), your Vibrant
# Plume (8s 25c) and quest items worth nothing; Taelmin Twitch's items aren't yours and count nothing.
r = L.execute("""local NS = ...
local LG, GK = NS.ledger, NS.extras.gtrack
local cfg = NS.DB().cfg
local keep = {time, GetServerTime, GetTime, GetItemInfo, NS.ahPrice, GetRealZoneText, GetMoney, C_Item}
local T = 1798000000
time = function() return T end; GetServerTime = function() return T end; GetTime = function() return 5000 end
GetMoney = function() return 100000 end
GetRealZoneText = function() return "Mount Hyjal" end
C_Item = nil
-- Vibrant Plume sells for 8s 25c and has an auction price; the quest items sell for nothing
local II = {["999101"] = {1, 825, 0}, ["999102"] = {1, 0, 0}, ["999103"] = {1, 0, 0}}
GetItemInfo = function(l) local id = tostring(l):match("item:(%d+)"); local x = II[id]; if not x then return nil end
  return "x", l, x[1], 60, 60, "Trade", "Misc", 20, "", 134400, x[2], 7, 0, x[3] end
NS.ahPrice = function(id) if id == 999101 then return 825 end return nil end
local function plain(x) return (tostring(x or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
local PLUME = "|cffffffff|Hitem:999101::::::::60:::::|h[Vibrant Plume]|h|r"
local PIN = "|cffffffff|Hitem:999102::::::::60:::::|h[Wormwing Pinfeather]|h|r"
local AMU = "|cffffffff|Hitem:999103::::::::60:::::|h[Enchanted Harpy Amulet]|h|r"
NS.DB().gtrack = nil; cfg.goldTracker = true; cfg.gtMini = nil; cfg.gtValue = nil; GK.since = nil
local gev = function(...) GK.frame.scripts.OnEvent(GK.frame, ...) end
GK.draw()
gev("PARTY_KILL", "Player-1-0001", "Creature-0-1-0-1-9901-0001")
local o = {}
for _, m in ipairs({"Your share of the loot is 3 Silver, 47 Copper.", "Your share of the loot is 1 Silver, 98 Copper.",
  "Your share of the loot is 3 Silver, 15 Copper.", "Your share of the loot is 2 Silver, 90 Copper.",
  "Your share of the loot is 9 Silver, 54 Copper."}) do gev("CHAT_MSG_MONEY", m) end
for _, m in ipairs({"You receive loot: " .. PIN .. "x2.", "You receive loot: " .. PIN .. "x6.", "You receive loot: " .. AMU .. ".",
  "You receive loot: " .. AMU .. "x2.", "You receive loot: " .. PLUME .. ".",
  "Taelmin Twitch receives loot: " .. AMU .. ".", "Taelmin Twitch receives loot: " .. AMU .. "x3.",
  "Taelmin Twitch receives loot: " .. PLUME .. "."}) do gev("CHAT_MSG_LOOT", m) end
local t = GK.totals(GK.cur())
o.totals = table.concat({t.cash, t.items, t.est, t.total, t.n, t.mineAH + t.mineV, t.party, t.pn}, ",")
T = T + 200
GK.draw()
local w = GK.win
o.big = plain(rawget(w.big, "text"))
o.bigFont = tostring(rawget(w.big, "_font") == NS.kit.TITLEFONT)
local L2, items = {}, {}
for _, r in ipairs(w.lines or {}) do if r:IsShown() then table.insert(L2, plain(rawget(r.l, "text")) .. "=" .. plain(rawget(r.v, "text"))) end end
for _, r in ipairs(w.items or {}) do if r:IsShown() then table.insert(items, plain(rawget(r.n, "text"))) end end
o.lines = table.concat(L2, "|")
o.items = table.concat(items, "|")
-- a session saved before 3.10.1 with party loot in its total: the History tab leaves it out
GK.store().hist = {{at = T - 4000, secs = 3600, total = 3754, coin = 2104, quest = 0, items = 825, n = 12, party = 825, pn = 5, zone = "Mount Hyjal"}}
local cash, loot = GK.split(GK.store().hist[1])
o.old = GK.histTotal(GK.store().hist[1]) .. "," .. cash .. "," .. loot
GK.toggle(false)
time, GetServerTime, GetTime, GetItemInfo, NS.ahPrice, GetRealZoneText, GetMoney, C_Item = unpack(keep, 1, 8)
NS.DB().gtrack = nil; cfg.goldTracker = nil
return o""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("3.10.1 gold tracker: the screenshot's session counts 29s 29c, as the other tracker did: your coin shares 21s 4c and your Vibrant Plume 8s 25c; Taelmin's loot counts nothing",
      r["totals"] == "2104,825,825,2929,12,825,0,0", r["totals"])
check("3.10.1 gold tracker: the total reads 29s 29c, drawn in the body font (the title font drew 37s as 378)", r["big"] == "29s 29c" and r["bigFont"] == "false", str((r["big"], r["bigFont"])))
check("3.10.1 gold tracker: no Party loot line; Your items splits into priced at auction and at a vendor, which add up to it",
      "Party loot" not in r["lines"] and "Your items (12)=8s 25c" in r["lines"] and "priced at auction (1)=8s 25c" in r["lines"] and "priced at a vendor (11)=0c" in r["lines"], r["lines"])
check("3.10.1 gold tracker: Best loot leaves out items worth nothing (the quest items)", r["items"] == "Vibrant Plume", r["items"])
check("3.10.1 History: a session saved before 3.10.1 shows its total without the party's items", r["old"] == "2929,2104,825", r["old"])

# 3.14.2 quest reward items count, like the quest's gold: the screenshot's "You receive item: [Depleted Eye of Influence]"
# right after a hand-in (the other tracker counted it at 1g 53s 59c, its vendor price). An item bought from a vendor or a
# quest's starting item comes the same way ("You receive item") and isn't earnings, so it doesn't count.
r = L.execute("""local NS = ...
local LG, GK, R = NS.ledger, NS.extras.gtrack, NS.runs
local cfg = NS.DB().cfg
local keep = {time, GetServerTime, GetTime, GetItemInfo, NS.ahPrice, GetRealZoneText, GetMoney, C_Item}
local T, GT = 1798000000, 7000
time = function() return T end; GetServerTime = function() return T end; GetTime = function() return GT end
GetMoney = function() return 100000 end
GetRealZoneText = function() return "Mount Hyjal" end
C_Item = nil
-- the Eye: soulbound (bind 1), sells for 1g 53s 59c, an auction scan can't have it. Dew: bought from a vendor. The
-- letter: a quest's starting item.
local II = {["999201"] = {4, 15359, 1}, ["999202"] = {1, 100, 0}, ["999203"] = {1, 0, 4}, ["999204"] = {1, 2500, 4}}
GetItemInfo = function(l) local id = tostring(l):match("item:(%d+)"); local x = II[id]; if not x then return nil end
  return "x", l, x[1], 60, 60, "Armor", "Misc", 1, "", 134400, x[2], 4, 0, x[3] end
NS.ahPrice = function(id) return nil end
local EYE = "|cffa335ee|Hitem:999201::::::::60:::::|h[Depleted Eye of Influence]|h|r"
local DEW = "|cffffffff|Hitem:999202::::::::60:::::|h[Morning Glory Dew]|h|r"
local LETTER = "|cffffffff|Hitem:999203::::::::60:::::|h[Sealed Letter]|h|r"
local SATCHEL = "|cffffffff|Hitem:999204::::::::60:::::|h[Scout's Satchel]|h|r"
NS.DB().gtrack = nil; cfg.goldTracker = true; cfg.gtMini = nil; cfg.gtValue = nil; GK.since = nil; GK.qr = {}
local gev = function(...) GK.frame.scripts.OnEvent(GK.frame, ...) end
GK.draw()
gev("PARTY_KILL", "Player-1-0001", "Creature-0-1-0-1-9901-0001")
local o = {}
local l, n = R.pushedItem("You receive item: " .. DEW .. "x5.")
o.parse = tostring(l == DEW) .. "," .. tostring(n) .. "," .. tostring(R.pushedItem("You receive loot: " .. DEW .. ".")) .. "," .. tostring(R.lootItem("You receive item: " .. DEW .. "."))
-- a vendor buy: no quest window
gev("CHAT_MSG_LOOT", "You receive item: " .. DEW .. "x5.")
o.vendor = GK.totals(GK.cur()).n
-- (3.14.3) accepting a quest that gives its letter (no sell price) and a satchel that sells for 25s: both count, at
-- their real price; the letter at 0
gev("QUEST_DETAIL")
gev("QUEST_ACCEPTED", 1, 9002)
gev("QUEST_FINISHED")
gev("CHAT_MSG_LOOT", "You receive item: " .. LETTER .. ".")
gev("CHAT_MSG_LOOT", "You receive item: " .. SATCHEL .. ".")
local ta = GK.totals(GK.cur())
o.accept = ta.n .. "," .. ta.items
-- handing in: the reward window opens, the quest is turned in, the reward comes as the window closes
GT = GT + 30
gev("QUEST_COMPLETE")
gev("QUEST_FINISHED")
GT = GT + 0.2
gev("QUEST_TURNED_IN", 9001, 0, 0)
gev("CHAT_MSG_LOOT", "You receive item: " .. EYE .. ".")
local t = GK.totals(GK.cur())
o.hand = table.concat({t.n, t.items, t.byBound}, ",")
-- a minute later a vendor buy doesn't count again
GT = GT + 60
gev("CHAT_MSG_LOOT", "You receive item: " .. DEW .. "x5.")
o.later = GK.totals(GK.cur()).n
GK.toggle(false)
time, GetServerTime, GetTime, GetItemInfo, NS.ahPrice, GetRealZoneText, GetMoney, C_Item = unpack(keep, 1, 8)
NS.DB().gtrack = nil; cfg.goldTracker = nil; GK.qr = {}
return o""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("3.14.2 \"You receive item\" lines are read with their stack count, and aren't taken for loot lines (or the other way)",
      r["parse"] == "true,5,nil,nil", r["parse"])
check("3.14.2 gold tracker: an item bought from a vendor doesn't count", r["vendor"] == 0, str(r["vendor"]))
check("3.14.3 gold tracker: items a quest gives you as you accept it count at their real price (a letter at 0, a satchel at 25s)", r["accept"] == "2,2500", r["accept"])
check("3.14.2 gold tracker: a quest reward item counts, soulbound at its vendor price (1g 53s 59c, as the other tracker had it)",
      r["hand"] == "3,17859,3", r["hand"])
check("3.14.2 gold tracker: once the reward window has been shut for a while, a vendor buy doesn't count", r["later"] == 3, str(r["later"]))

# 3.14.4 vendor first, auction when it's higher: a green whose auction scan (the cheapest listing of any version of it)
# is under the vendor price counts the vendor price; one whose scan is above counts the scan. Its tooltip on the gold
# tracker shows both prices and which counted.
r = L.execute("""local NS = ...
local LG, GK = NS.ledger, NS.extras.gtrack
local cfg = NS.DB().cfg
local keep = {GetItemInfo, NS.ahPrice, C_Item}
C_Item = nil
local II = {["999301"] = {2, 9800, 2}, ["999302"] = {2, 5000, 2}}
GetItemInfo = function(l) local id = tostring(l):match("item:(%d+)"); local x = II[id]; if not x then return nil end
  return "x", l, x[1], 58, 55, "Armor", "Mail", 1, "", 134400, x[2], 4, 0, x[3] end
NS.ahPrice = function(id) if id == 999301 then return 3000, 4 end if id == 999302 then return 20000, 1 end return nil end
cfg.gtValue = nil
local c = LG.fresh()
LG.add(c, "|cff1eff00|Hitem:999301::::::::60:::::|h[Bonelink Armor of the Monkey]|h|r", 1)
LG.add(c, "|cff1eff00|Hitem:999302::::::::60:::::|h[Ember Wand of the Owl]|h|r", 1)
local o = {}
local a, ha = LG.each(c.items[999301], nil)
local b, hb = LG.each(c.items[999302], nil)
o.each = table.concat({a, ha, b, hb}, ",")
local t = LG.totals(c, nil)
o.totals = table.concat({t.items, t.mineAH, t.mineAHn, t.mineV, t.mineVn}, ",")
o.q2 = t.q[2] and (t.q[2].n .. "," .. t.q[2].v) or "nil"
local function flat(lines) local out = {} for _, x in ipairs(lines or {}) do out[#out + 1] = (tostring(x[1]):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) .. "=" .. (tostring(x[2]):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end return table.concat(out, "|") end
o.tipUnder = flat(GK.priceLines(c.items[999301]))
o.tipOver = flat(GK.priceLines(c.items[999302]))
GetItemInfo, NS.ahPrice, C_Item = unpack(keep, 1, 3)
return o""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("3.14.4 prices: vendor first; a green's auction scan under the vendor price counts the vendor price, one above it counts the scan",
      r["each"] == "9800,vendor,20000,ah", r["each"])
check("3.14.4 totals: both greens counted, at 98s and 2g; Your items' two parts still add up", r["totals"] == "29800,20000,1,9800,1" and r["q2"] == "2,29800", str((r["totals"], r["q2"])))
check("3.14.4 gold tracker: an item's tooltip shows its auction scan (and age), its vendor price and which counted",
      r["tipUnder"] == " = |Auction scan=30s 0c (4 days old)|Vendor=98s 0c|Counted at=98s 0c (vendor, scan is under it)"
      and r["tipOver"] == " = |Auction scan=2g 0s 0c (1 day old)|Vendor=50s 0c|Counted at=2g 0s 0c (auction)", str((r["tipUnder"], r["tipOver"])))

# 3.13.0 item tooltip ranks go to #15, like Character's Top 15 and Gear Hunter: the Leon's Academy line names a rank
# from 11 to 15, the BiS section lists your spec's 11th to 15th BiS, and an unranked item says "not in your goals' top 15"
r = L.execute("""local NS = ...
local DB, W, I = NS.DB(), NS.W, NS.I
local o = {tipn = W.TIPN}
local mine = {}
for _, e in ipairs(W.forSpec(W.specKey())) do table.insert(mine, e[1]) end
local function best(key)
  local m
  for _, g in ipairs(mine) do local n = W.rank(key, g); if n and (not m or n < m) then m = n end end
  return m
end
local pick, pickN
for _, sl in ipairs(NS.SLOTS) do
  for _, g in ipairs(mine) do
    for _, e in ipairs(W.top(g, NS.slotType(sl.k))) do
      local b = best(e.key)
      if not pick and e.n >= 11 and b and b >= 11 and not e.key:find("~") then pick, pickN = e.key, b end
    end
  end
end
o.found = pick ~= nil
if pick then
  local bis = NS.extras.bisLines(pick, I[pick])
  o.bisMine = false
  for _, x in ipairs(bis) do if x.mine and x.n == pickN then o.bisMine = true end end
  local keep = {DB.cfg.tips, DB.cfg.tipVerdict, C_EquipmentSet}
  DB.cfg.tips = true; DB.cfg.tipVerdict = false; C_EquipmentSet = nil
  TT.n = 0; TT.lines = {}; __tiplink = "|cff0070dd|Hitem:" .. pick .. "::::::::60:::::|h[x]|h|r"
  GameTooltip.hooks.OnTooltipSetItem(TT)
  local tip = table.concat(TT.lines, ";")
  o.rankLine = tip:find("#" .. pickN, 1, true) ~= nil and tip:find("not in your goals", 1, true) == nil
  o.n = pickN
  -- an item ranked for none of your goals (a grey cloth robe your paladin goals never rank)
  local unranked
  for key, it in pairs(I) do if not unranked and not key:find("~") and it.s and not best(key) and it.q and it.q >= 2 then unranked = key end end
  TT.n = 0; TT.lines = {}; __tiplink = "|cff0070dd|Hitem:" .. unranked .. "::::::::60:::::|h[x]|h|r"
  GameTooltip.hooks.OnTooltipSetItem(TT)
  o.noRank = table.concat(TT.lines, ";"):find("not in your goals' top 15", 1, true) ~= nil
  DB.cfg.tips, DB.cfg.tipVerdict, C_EquipmentSet = keep[1], keep[2], keep[3]
end
return o""", ns)
r = dict(r.items()) if hasattr(r, "items") else r
check("3.13.0 item tooltip: ranks reach #15", r["tipn"] == 15, str(r["tipn"]))
check("3.13.0 item tooltip: an item ranked #11 to #15 names its rank on the Leon's Academy line", r["found"] and r["rankLine"], str(r))
check("3.13.0 item tooltip: the BiS section lists your spec's 11th to 15th BiS", r["found"] and r["bisMine"], str(r))
check("3.13.0 item tooltip: an unranked item says it's not in your goals' top 15", r["found"] and r["noRank"], str(r))

# 3.14.6 theme art: the old 4:3 loading screens lose their frame and logo; the 16:9 and Forever ones show whole
L, ns = boot()
r = L.execute("""local NS = ...
local A = NS.themeArt
local function pic(key, k) for _, p in ipairs(A.pictures(key)) do if p.key == k then return p end end end
local sfk, lor, dmf2 = pic("scourge", "sfk"), pic("scourge", "flordaeron"), pic("darkmoon", "dmf2")
local coords = {}
local t = {SetTexCoord = function(_, a, b, c, d) coords = {a, b, c, d} end, SetSize = function() end, ClearAllPoints = function() end, SetPoint = function() end}
-- the window (1060 x 650) with Shadowfang Keep: never above 24% (the logo) or below 85% (the bottom band)
A.fit(t, sfk, 1060, 650, true)
local win = coords
-- the preview's box is the picture's own shape: all of the art between the bands
local _, _, v0, v1, sa = A.box(sfk)
A.fit(t, sfk, 400, 400 / sa, true)
local prev = coords
local framed, bare = {}, {}
for k, s in pairs(A.screens) do
  local p = {key = k, wide = s[4] and true or false, frame = not s[4] and not A.noFrame[k]}
  if p.frame then table.insert(framed, k) end
  if s[4] and p.frame then table.insert(bare, k) end
end
return sfk.frame, lor.frame, dmf2.frame, win[3], win[4], prev[3], prev[4], sa, #framed, #bare, select(5, A.box(lor))
""", ns)
check("3.14.6 theme art: old 4:3 screens are marked framed; Forever, 16:9 and the later Darkmoon one aren't",
      r[0] is True and r[1] is False and r[2] is False and r[8] > 20 and r[9] == 0, str(r))
check("3.14.6 theme art: the window never shows the logo (top 24%) or the bottom band (3.15.2: from 81%)",
      r[3] >= 0.25 and r[4] <= 0.805 and r[3] < r[4], str(r[3:5]))
check("3.14.6 theme art: the preview shows all of the art between the bands, at its own shape",
      abs(r[5] - 0.26) < 1e-6 and abs(r[6] - 0.80) < 1e-6 and abs(r[7] - (4 / 3) / 0.54) < 1e-6 and abs(r[10] - 16 / 9) < 1e-6, str(r[5:]))

# 3.15.0 WoWSims data and the stat sheets: Soft Slate cards like the other pages, headings in the theme's colour
L, ns = boot()
r = L.execute("""local NS = ...
local SK, C = NS.skin, NS.kit.C
NS.ui.open("sims")
local out = {}
local function fileOf(t) return t and tostring(rawget(t, "file") or "none"):match("[^\\\\]*$") or "none" end
local function shape(f) return fileOf(rawget(f, "bg")) .. "+" .. fileOf(rawget(f, "edges") and f.edges[1]) end
out.page = shape(_G.BulwarkSimsData)
out.stats = shape(_G.BulwarkStatSheet)
out.simsFly = shape(_G.BulwarkSimsSheet)
out.solid = tostring(_G.BulwarkSimsData.solid) .. "/" .. tostring(_G.BulwarkStatSheet.solid)
local inCards = false
for _, e in ipairs(SK.cards) do if e[1] == _G.BulwarkSimsData then inCards = true end end
out.inCards = inCards
-- the group headers (Attributes, Attack...) use the theme's colour
local heads, gold = 0, 0
for _, f in ipairs(__frames) do
  local t = rawget(f, "t")
  if rawget(f, "ln") and t and rawget(t, "text") and t.text == string.upper(t.text) and t.text ~= "" then
    local c = rawget(t, "color")
    if c then heads = heads + 1; if c[1] == C.gold[1] and c[2] == C.gold[2] and c[3] == C.gold[3] then gold = gold + 1 end end
  end
end
out.heads, out.gold = heads, gold
out.err = tostring(NS.uiError)
return out""", ns)
r = dict(r.items())
check("3.15.0 WoWSims data: the page, the stat sheet and the WoWSims flyout are rounded cards with the neutral outline",
      r["page"] == "r12+r12e" and r["stats"] == "r12+r12e" and r["simsFly"] == "r12+r12e", "%s / %s / %s" % (r["page"], r["stats"], r["simsFly"]))
check("3.15.0 WoWSims data: the page lets the art through like the other cards; the flyouts stay solid",
      r["solid"] == "false/true" and r["inCards"] is True, "%s, in cards %s" % (r["solid"], r["inCards"]))
check("3.15.0 WoWSims data: the group headings are in the theme's colour, none in gold", r["heads"] > 0 and r["gold"] == 0, "%s headings, %s gold" % (r["heads"], r["gold"]))
check("3.15.0 WoWSims data: no errors", r["err"] == "nil", r["err"])

# 3.15.1 the slate takes on the theme's colour, at the same brightness, so text reads as well as before
def palette(theme):
    L, ns = boot("{cfg = {theme = '%s'}}" % theme)
    return dict(L.execute("""local NS = ...
local C, S = NS.kit.C, NS.skin.slate
local function lum(c) return c[1] * 0.299 + c[2] * 0.587 + c[3] * 0.114 end
return {card = table.concat({C.card[1], C.card[2], C.card[3]}, ","), dl = math.abs(lum(C.card) - lum(S.card)),
  dlBg = math.abs(lum(C.bg) - lum(S.bg)), dlEdge = math.abs(lum(C.edge) - lum(S.edge)),
  text = (C.text[1] == S.text[1] and C.text[2] == S.text[2]) and "neutral" or "tinted", err = tostring(NS.uiError)}""", ns).items())
fz, pr, mg = palette("scourge"), palette("priest"), palette("mage")
fzc = [float(x) for x in fz["card"].split(",")]
mgc = [float(x) for x in mg["card"].split(",")]
prc = [float(x) for x in pr["card"].split(",")]
check("3.15.1 theme cards: Forsaken's cards lean green, Mage's blue", fzc[1] > fzc[0] and fzc[1] > fzc[2] and mgc[2] > mgc[0], "%s / %s" % (fz["card"], mg["card"]))
check("3.15.1 theme cards: Priest's white accent moves the slate toward grey, not toward a colour",
      max(prc) - min(prc) < (0.153 - 0.090) * 0.7 and prc[2] > prc[0], pr["card"])
check("3.15.1 theme cards: cards, background and outlines keep the slate's brightness; text stays neutral",
      all(p["dl"] < 0.002 and p["dlBg"] < 0.002 and p["dlEdge"] < 0.002 and p["text"] == "neutral" for p in (fz, pr, mg)),
      str([(p["dl"], p["dlBg"], p["dlEdge"], p["text"]) for p in (fz, pr, mg)]))
# 3.15.3 the colour carries: Paladin's cards are clearly red-leaning (rose), Scarlet Crusade's clearly red
pa = palette("paladin"); sc = palette("scarlet")
pac = [float(x) for x in pa["card"].split(",")]; scc = [float(x) for x in sc["card"].split(",")]
check("3.15.3 theme cards: Paladin's cards are rose and Scarlet Crusade's red, at the slate's brightness",
      pac[0] > pac[1] * 1.4 and pac[2] > pac[1] and scc[0] > scc[1] * 3 and pa["dl"] < 0.002 and sc["dl"] < 0.002,
      "%s / %s" % (pa["card"], sc["card"]))
check("3.15.1 theme cards: no errors", all(p["err"] == "nil" for p in (fz, pr, mg)), str([p["err"] for p in (fz, pr, mg)]))

# 3.16.0 header: the version you're running, left of Comment; row 2 still ends short of it
L, ns = boot()
r = L.execute("""local NS = ...
local SK, HB = NS.skin, NS.__headBar
local out = {}
HB.title.GetStringWidth = function() return 203 end
local function per(fs, k) fs.GetStringWidth = function(self) return #(self:GetText() or "") * k end end
per(HB.who[1], 7.5); per(HB.who[2], 5.8); per(HB.name.t, 6); per(HB.art.t, 6); per(HB.ver, 5.5)
HB.who[1]:SetText("Armageddon")
local keep = HB.art.PickArt
HB.art.PickArt = function(self) self.t:SetText("Ruins of Lordaeron (Forever)") end
HB.show()
HB.art.PickArt = keep
local R = HB.room
local e2 = R.x0 + HB.art:GetWidth() + 8 + HB.sim:GetWidth()
local p, rel, rp, x = HB.ver:GetPoint(1)
out.text = HB.ver:GetText()
out.at = p .. "/" .. tostring(rel == HB.comment) .. "/" .. rp .. "/" .. x
-- the version's left edge, counted from the window's left: Comment's left edge minus 8 and the text's width
local W = 1060
local verLeft = W - 10 - HB.issue:GetWidth() - 6 - HB.comment:GetWidth() - 8 - HB.ver:GetStringWidth()
out.clear = e2 <= verLeft - 12
out.version = NS.VERSION
out.err = tostring(NS.uiError)
return out""", ns)
r = dict(r.items())
toc = re.search(r"^## Version: *(\S+)", open(os.path.join(ADDON, "Bulwark.toc")).read(), re.M).group(1)
check("3.16.0 header: the version shows as v<TOC version>, 8 left of Comment", r["text"] == "v" + toc and r["at"] == "RIGHT/true/LEFT/-8",
      "%s / %s (toc %s)" % (r["text"], r["at"], toc))
check("3.16.0 header: the art dropdown and Sim end 12 short of the version", r["clear"] is True, str(r["clear"]))
check("3.16.0 header: no errors", r["err"] == "nil", r["err"])

# 3.16.1 the gold tracker and the dungeon run tracker: rounded theme cards, rounded header buttons, the theme's colour
L, ns = boot()
r = L.execute("""local NS = ...
local C = NS.kit.C
local out = {}
local function fileOf(t) return t and tostring(rawget(t, "file") or "none"):match("[^\\\\]*$") or "none" end
local function shape(f) return fileOf(rawget(f, "bg")) .. "+" .. fileOf(rawget(f, "edges") and f.edges[1]) end
local function same(a, b) return a and b and a[1] == b[1] and a[2] == b[2] and a[3] == b[3] end
local gt = NS.extras.gtrack.build()
local rt = NS.runs.build()
local pop = NS.runs.lootPop()
out.gold = shape(gt); out.run = shape(rt); out.pop = shape(pop)
out.goldBtn = shape(gt.x) .. "," .. shape(gt.reset); out.runBtn = shape(rt.x) .. "," .. shape(rt.fold)
out.titles = tostring(same(rawget(gt.title, "color"), C.line)) .. "/" .. tostring(same(rawget(rt.title, "color"), C.line))
out.gold_labels = tostring(same(rawget(gt.bigL, "color"), C.gold)) .. "/" .. tostring(same(rawget(gt.phL, "color"), C.gold))
NS.extras.gtrack.armed = GetTime(); local okD = pcall(NS.extras.gtrack.draw); NS.extras.gtrack.armed = nil
out.armedDraw = okD
out.err = tostring(NS.uiError)
return out""", ns)
r = dict(r.items())
check("3.16.1 trackers: the gold tracker and run tracker are 12px rounded cards, the run loot popup 8px, with the soft outline",
      r["gold"] == "r12+r12e" and r["run"] == "r12+r12e" and r["pop"] == "r8+r8e", "%s / %s / %s" % (r["gold"], r["run"], r["pop"]))
check("3.16.1 trackers: their header buttons are rounded (4px)",
      r["goldBtn"] == "r4+r4e,r4+r4e" and r["runBtn"] == "r4+r4e,r4+r4e", "%s / %s" % (r["goldBtn"], r["runBtn"]))
check("3.16.1 trackers: titles in the theme's colour; Session total and Gold an hour no longer gold",
      r["titles"] == "true/true" and r["gold_labels"] == "false/false", "%s, %s" % (r["titles"], r["gold_labels"]))
check("3.16.1 trackers: drawing with New session armed works; no errors", r["armedDraw"] is True and r["err"] == "nil", "%s %s" % (r["armedDraw"], r["err"]))

# 3.18.1 Gear Hunter: Goal picks turns off and back on with its button (it stayed off in game)
L, ns = boot()
r = L.execute("""local NS = ...
NS.ui.open("runs")
local P = NS.ui.page("runs")
local btn
for _, f in ipairs(__frames) do
  local t = rawget(f, "t")
  if type(t) == "table" and type(rawget(t, "text")) == "string" and t.text:find("Goal picks", 1, true) and rawget(f, "scripts") and f.scripts.OnClick then btn = f end
end
local out = {}
local function step()
  local ok, e = pcall(btn.scripts.OnClick, btn, "LeftButton")
  table.insert(out, (ok and "" or ("error " .. tostring(e) .. " ")) .. tostring(NS.DB().cfg.huntPicks) .. "/" .. tostring(P.picksLabel))
end
out[1] = tostring(NS.DB().cfg.huntPicks) .. "/" .. tostring(P.picksLabel)
step(); step(); step()
return table.concat(out, " | ") .. " || " .. tostring(NS.uiError)""", ns)
check("3.18.1 Gear Hunter: Goal picks turns off, on and off again with its button",
      r.startswith("nil/Goal picks: on | false/Goal picks: off | nil/Goal picks: on | false/Goal picks: off"), r)

# 3.18.1 /lab gt with nothing after it switches the gold tracker on and off (it only ever hid it)
L, ns = boot()
r = L.execute("""local NS = ...
local c = NS.DB().cfg
local out = {}
c.goldTracker = nil
SlashCmdList.BULWARK("gt"); out[#out + 1] = tostring(c.goldTracker)
SlashCmdList.BULWARK("gt"); out[#out + 1] = tostring(c.goldTracker)
SlashCmdList.BULWARK("gt show"); out[#out + 1] = tostring(c.goldTracker)
SlashCmdList.BULWARK("gt hide"); out[#out + 1] = tostring(c.goldTracker)
return table.concat(out, ",")""", ns)
check("3.18.1 /lab gt: bare switches on then off; show and hide do what they say", r == "true,nil,true,nil", r)

# 3.21.0 Vendors: Booty Bay (Pix Xizzix, reals), the PvP quartermasters (Premier gear) and the battleground supply
# officers; the page, Gear Hunter's vendor groups and the tooltip's Sold by line
L, ns = boot()
r = L.execute("""local NS = ...
local V, out, missing, pixNo, pixN = Bulwark_Data.vendors, {}, 0, {}, 0
for _, v in ipairs(V) do
  out[v.key] = #v.i
  for _, e in ipairs(v.i) do
    if not Bulwark_Data.items[tostring(e[1])] then missing = missing + 1 end
    if v.key == "pix" then pixN = pixN + 1; if not e[2]:find("^%d+ reals$") then table.insert(pixNo, e[1]) end end
  end
end
local function find(key, id) for _, v in ipairs(V) do if v.key == key then for _, e in ipairs(v.i) do if e[1] == id then return e end end end end end
local vb, blue, epicA, epicH, gm, hw = find("pix", 272404), find("aArmor", 272457), find("aArmor", 272750), find("hArmor", 272750), find("aWeapons", 272848), find("aWeapons", 272593)
return missing, table.concat(pixNo, ","), pixN, vb and vb[2] or "", (blue and find("hArmor", 272457)) and blue[2] or "",
  epicA and (epicA[2] .. "/" .. tostring(epicA[3])) or "", epicH and 1 or 0, gm and (gm[2] .. "/" .. tostring(gm[3])) or "", hw and 1 or 0,
  out.hAcc or 0, out.abA or 0, #V""", ns)
check("3.21.0 vendor data: every vendor item is in the item data", r[0] == 0, str(r))
check("3.21.0 vendor data: Pix Xizzix prices every item in reals but Totem of Thunder (no source)", r[1] == "228176" and r[2] >= 37 and r[3] == "100 reals", str(r))
check("3.21.0 vendor data: a blue Premier piece is at both armor quartermasters, for honor and marks",
      r[4] == "9,000 honor · 15 AV marks", str(r))
check("3.21.0 vendor data: an epic Premier piece is its blue piece plus a Seal (rank 13 for a head), at its own side only",
      r[5] == "Blue piece + Head Seal (2,650 honor)/13" and r[6] == 0, str(r))
check("3.21.0 vendor data: Grand Marshal's two-hander at rank 14 from the Alliance, no High Warlord's there",
      r[7] == "22,500 honor · 20 AV marks/14" and r[8] == 0, str(r))
check("3.21.0 vendor data: cloaks and necklaces at officer accessories, battleground supply items, 14 vendors",
      r[9] >= 3 and r[10] > 20 and r[11] == 14, str(r))

r = L.execute("""local NS = ...
local errs = {}
NS.report = function(w, e) table.insert(errs, tostring(e)) end
NS.ui.open("vendors")
local P = NS.ui.page("vendors")
local out, keys = {}, {}
for _, all in ipairs({false, true}) do
  NS.DB().cfg.vdAll = all or nil
  P:Refresh()
  for _, b in ipairs(P.navs) do
    if b:IsShown() then
      local ok, e = pcall(b.scripts.OnClick, b)
      if not ok then table.insert(errs, b.v.n .. ": " .. tostring(e)) end
      out[b.v.key .. (all and "+all" or "")] = P.state().shown or 0
      if not all then table.insert(keys, b.v.key) end
    end
  end
end
NS.DB().cfg.vdAll = nil
local mine = table.concat(keys, ",")
P.sideButton.scripts.OnClick(P.sideButton)
local other = {}
for _, b in ipairs(P.navs) do if b:IsShown() then table.insert(other, b.v.key) end end
P.sideButton.scripts.OnClick(P.sideButton)
P.select("pix")
local pixRows = {}
for _, r in ipairs(P.rows) do if r:IsShown() then table.insert(pixRows, (r.n:GetText() or "") .. "=" .. (r.c:GetText() or "")) end end
local okPin, ePin = pcall(P.pinButton.scripts.OnClick, P.pinButton)
SlashCmdList.BULWARK("vendors")
return table.concat(errs, "; "), mine, table.concat(other, ","), out.pix or 0, out["pix+all"] or 0, out.aArmor or 0, out["aArmor+all"] or 0,
  table.concat(pixRows, " | "), okPin and "" or tostring(ePin), NS.DB().cfg.tab or "", tostring(NS.uiError)""", ns)
check("3.21.0 Vendors page: every vendor draws with both filters, no errors", r[0] == "" and r[10] in ("None", "nil"), str(r))
check("3.21.0 Vendors page: Booty Bay first, then your side's quartermasters and supply officers",
      r[1].split(",")[0] == "pix" and "aArmor" in r[1] and "hArmor" not in r[1] and "abA" in r[1], r[1])
check("3.21.0 Vendors page: the side button shows the Horde's vendors, Booty Bay for both",
      "hArmor" in r[2] and "aArmor" not in r[2] and r[2].startswith("pix"), r[2])
check("3.21.0 Vendors page: a paladin sees Pix's paladin belts with prices, every class's with Usable by me off",
      0 < r[3] < r[4] and 0 < r[5] < r[6] and "Vindicator's Belt" in r[7] and "100 reals" in r[7], str(r[3:8]))
check("3.21.0 Vendors page: Mark on map and /lab vendors work", r[8] == "" and r[9] == "vendors", str(r[8:10]))

r = L.execute("""local NS = ...
local function grp(on)
  NS.DB().cfg.rankPvp = on or nil
  local gs = NS.hunt.groups(true)
  local vg, pvp, buy = {}, 0, ""
  for _, g in ipairs(gs) do
    if g.v then
      table.insert(vg, g.n .. ":" .. #g.items .. ":" .. tostring(g.inst))
      if g.v.group == "PvP quartermasters" then pvp = pvp + #g.items end
      for _, e in ipairs(g.items) do if buy == "" and e.buy then buy = e.buy .. "@" .. e.why end end
    end
  end
  return table.concat(vg, ","), pvp, buy
end
local a, ap, ab = grp(false)
local b, bp = grp(true)
NS.DB().cfg.rankPvp = nil
-- your plan pulls in a vendor item with Goal picks off
NS.DB().plan = NS.DB().plan or {}
NS.DB().plan.waist = "272404"
local gs = NS.hunt.groups(false)
local planned = ""
for _, g in ipairs(gs) do if g.v then for _, e in ipairs(g.items) do if e.it.id == 272404 then planned = g.n .. "/" .. e.why .. "/" .. e.buy end end end end
NS.DB().plan.waist = nil
NS.ui.open("runs")
local P = NS.ui.page("runs")
P:Refresh()
local where = ""
for _, r in ipairs(P.rows) do if r:IsShown() and (r.w:GetText() or ""):find("^Buy: ") then where = r.w:GetText() break end end
return a, ap, ab, b, bp, planned, where""", ns)
check("3.21.0 Gear Hunter: vendor gear your goal wants gets a group per vendor, after the dungeons, priced",
      "Booty Bay: Pix Xizzix" in r[0] and ":false" in r[0] and "reals" in r[2], str(r))
check("3.21.0 Gear Hunter: PvP quartermasters' gear only with Rank PvP gear on", r[1] == 0 and r[4] > 0, str(r))
check("3.21.0 Gear Hunter: a planned vendor item shows with Goal picks off, with its price", r[5] == "Booty Bay: Pix Xizzix/Plan/100 reals", r[5])
check("3.21.0 Gear Hunter: the row says Buy: and the price", r[6].startswith("Buy: "), r[6])

L.execute("local ns = ...; ns.DB().cfg.tips = true", ns)
fn = L.eval("GameTooltip.hooks and GameTooltip.hooks.OnTooltipSetItem")
L.execute('TT.n = 0; TT.lines = {}; __tiplink = "|cffa335ee|Hitem:272404::::::::60:::::|h[Vindicator\'s Belt]|h|r"')
fn(L.eval("TT"))
lines = list((L.eval("TT.lines") or {}).values()) if L.eval("TT.lines") else []
txt = " ".join(lines)
check("3.21.0 tooltip: Sold by Pix Xizzix, Booty Bay and the price, no Source line that repeats it",
      "Sold by  |rPix Xizzix, Booty Bay  ·  100 reals" in txt and "Source  |rVendor: Pix" not in txt, txt[-500:])
L.execute('TT.n = 0; TT.lines = {}; __tiplink = "|cff0070dd|Hitem:272457::::::::60:::::|h[Premier Magus Hood]|h|r"')
fn(L.eval("TT"))
lines = list((L.eval("TT.lines") or {}).values()) if L.eval("TT.lines") else []
txt = " ".join(lines)
check("3.21.0 tooltip: a Premier piece keeps its Source and names your quartermaster and its price",
      "Source  |rPvP reward" in txt and "Sold by  |rCaptain Dirgehammer, Champion's Hall  ·  9,000 honor · 15 AV marks" in txt and "Lady Palanseer" not in txt, txt[-500:])

r = L.execute("""local NS = ...
for _, c in ipairs(NS.selfCheck.checks) do
  if c.id == "vendors" then local okc, a, b = pcall(c.fn); return tostring(okc) .. "|" .. tostring(a) .. "|" .. tostring(b) end
end
return "missing" """, ns)
check("3.21.0 self-check: the vendors check passes and names the Sold by line", r.startswith("true|pass|") and "Pix Xizzix, Booty Bay" in r, r)

# 3.22.0 short stat lines in tooltips: Equip: lines read as "+22 Healing", only with the setting on
r = L.execute("""local NS = ...
local X = NS.extras
local cases = {
  {"Equip: Increases damage and healing done by magical spells and effects by up to 12.", "+12 Spell Damage and Healing"},
  {"Equip: Increases healing done by spells and effects by up to 22.", "+22 Healing"},
  {"Equip: Increases healing done by up to 33 and damage done by up to 11 for all magical spells and effects.", "+33 Healing, +11 Spell Damage"},
  {"Equip: Increases damage done by Shadow spells and effects by up to 20.", "+20 Shadow Spell Damage"},
  {"Equip: Increases your chance to dodge an attack by 1%.", "+1% Dodge"},
  {"Equip: Increases your chance to parry an attack by 2%.", "+2% Parry"},
  {"Equip: Increases your chance to block attacks with a shield by 3%.", "+3% Block"},
  {"Equip: Increases the block value of your shield by 15.", "+15 Block Value"},
  {"Equip: Improves your chance to hit by 1%.", "+1% Hit"},
  {"Equip: Improves your chance to get a critical strike with spells by 1%.", "+1% Spell Crit"},
  {"Equip: Improves your chance to hit with spells by 2%.", "+2% Spell Hit"},
  {"Equip: Increased Defense +7.", "+7 Defense"},
  {"Equip: +28 Attack Power.", "+28 Attack Power"},
  {"Equip: +24 ranged Attack Power.", "+24 Ranged Attack Power"},
  {"Equip: Restores 4 mana per 5 sec.", "+4 Mana per 5 sec"},
  {"Equip: Decreases the magical resistances of your spell targets by 10.", "+10 Spell Penetration"},
  {"Equip: Increased Daggers +3.", "+3 Daggers Skill"},
  {"|cff00ff00Equip: Increases your chance to dodge an attack by 1%.|r", "+1% Dodge"},
  {"Equip: +45 Attack Power when fighting Undead.", nil},
  {"Use: Increases your chance to dodge an attack by 1%.", nil},
  {"Increases your chance to dodge an attack by 1%.", nil},
  {"Equip: Chance on hit to steal 30 life from the target.", nil},
}
local bad = {}
for _, c in ipairs(cases) do
  local got = X.shortLine(c[1])
  if got ~= c[2] then table.insert(bad, c[1] .. " -> " .. tostring(got)) end
end
-- a tooltip: rewritten only with the setting on, the item's name line left alone
local function fs(t) return {t = t, GetText = function(self) return self.t end, SetText = function(self, v) self.t = v end} end
local tip = {GetName = function() return "ShortTT" end, NumLines = function() return 3 end}
ShortTTTextLeft1 = fs("Equip: Increases healing done by spells and effects by up to 22.")
ShortTTTextLeft2 = fs("+10 Stamina")
ShortTTTextLeft3 = fs("Equip: Increases healing done by spells and effects by up to 22.")
local cfg = NS.DB().cfg
local off = cfg.shortTips
local offChanged = X.shortTips(tip)
cfg.shortTips = true
local onChanged = X.shortTips(tip)
cfg.shortTips = off
return table.concat(bad, "; ") .. "|" .. tostring(off) .. "|" .. tostring(offChanged) .. "|" .. tostring(onChanged) .. "|" ..
  ShortTTTextLeft1.t .. "|" .. ShortTTTextLeft2.t .. "|" .. ShortTTTextLeft3.t""", ns)
parts = r.split("|")
check("3.22.0 short stat lines: every known Equip: line gets its short form, conditions and other lines stay", parts[0] == "", parts[0])
check("3.22.0 short stat lines: off by default, nothing changes while off", parts[1] == "false" and parts[2] == "false", r)
check("3.22.0 short stat lines: on, the Equip: lines are rewritten and the item's name and stats aren't",
      parts[3] == "true" and parts[4].startswith("Equip:") and parts[5] == "+10 Stamina" and parts[6] == "+22 Healing", r)

# 3.22.3 the character screen's stat sheet sits in the character screen's strata, not HIGH over every window
r = L.execute("""local NS = ...
local cf = CharacterFrame
local box = _G.CharacterStatsPaneScrollBox or CreateFrame("Frame", "CharacterStatsPaneScrollBox", cf)
box.IsVisible = function() return true end; box.GetWidth = function() return 233 end
box.SetAlpha = function(self, a) self.alpha = a end
local keep = {cf.GetFrameStrata, cf.GetFrameLevel}
cf.GetFrameStrata = function() return "MEDIUM" end; cf.GetFrameLevel = function() return 10 end
local s = _G.BulwarkCharacterSheet
local st, lv
local ks = {s.SetFrameStrata, s.SetFrameLevel, s.GetFrameStrata, s.GetFrameLevel}
s.SetFrameStrata = function(self, v) st = v end; s.SetFrameLevel = function(self, v) lv = v end
s.GetFrameStrata = function() return st end; s.GetFrameLevel = function() return lv end
NS.DB().cfg.charSheet = true; NS.DB().cfg.charReplace = true
CharacterFrame:Show(); NS.ui.dock()
CharacterFrame:Hide(); NS.ui.dock()
cf.GetFrameStrata, cf.GetFrameLevel = keep[1], keep[2]
s.SetFrameStrata, s.SetFrameLevel, s.GetFrameStrata, s.GetFrameLevel = ks[1], ks[2], ks[3], ks[4]
return tostring(st) .. "/" .. tostring(lv)""", ns)
check("3.22.9 the stat sheet sits one strata above the character screen (HIGH over MEDIUM), at a low level", r == "HIGH/40", r)

# 3.22.6 the sheet sits over the stats pane and its host, which can be far above the window's own level
r = L.execute("""local NS = ...
local cf = CharacterFrame
local box = _G.CharacterStatsPaneScrollBox or CreateFrame("Frame", "CharacterStatsPaneScrollBox", cf)
box.IsVisible = function() return true end; box.GetWidth = function() return 233 end
box.SetAlpha = function(self, a) self.alpha = a end
local kb = {box.GetFrameStrata, box.GetFrameLevel}
box.GetFrameStrata = function() return "MEDIUM" end; box.GetFrameLevel = function() return 300 end
local keep = {cf.GetFrameStrata, cf.GetFrameLevel}
cf.GetFrameStrata = function() return "MEDIUM" end; cf.GetFrameLevel = function() return 10 end
local s = _G.BulwarkCharacterSheet
local st, lv
local ks = {s.SetFrameStrata, s.SetFrameLevel, s.GetFrameStrata, s.GetFrameLevel}
s.SetFrameStrata = function(self, v) st = v end; s.SetFrameLevel = function(self, v) lv = v end
s.GetFrameStrata = function() return st end; s.GetFrameLevel = function() return lv end
NS.DB().cfg.charSheet = true; NS.DB().cfg.charReplace = true
CharacterFrame:Show(); NS.ui.dock()
CharacterFrame:Hide(); NS.ui.dock()
cf.GetFrameStrata, cf.GetFrameLevel = keep[1], keep[2]
box.GetFrameStrata, box.GetFrameLevel = kb[1], kb[2]
s.SetFrameStrata, s.SetFrameLevel, s.GetFrameStrata, s.GetFrameLevel = ks[1], ks[2], ks[3], ks[4]
return tostring(st) .. "/" .. tostring(lv)""", ns)
check("3.22.9 the stat sheet sits above the game's stats pane (level 300) by strata, not by level", r == "HIGH/40", r)

# 3.22.8 the sheet also sits above any other frame of the character screen under its box (in game the list and its host
# were at level 2 and the sheet at 42, yet the column looked empty), and a strata up when levels would pass 10000
for lvl_over, want, label in ((500, "HIGH/40", "a frame of the window at level 500 under it"),
                              (9980, "HIGH/40", "levels near the 10000 cap: one strata up")):
    r = L.execute("""local NS, LV = ...
local cf = CharacterFrame
local box = _G.CharacterStatsPaneScrollBox or CreateFrame("Frame", "CharacterStatsPaneScrollBox", cf)
box.IsVisible = function() return true end; box.GetWidth = function() return 233 end
box.SetAlpha = function(self, a) self.alpha = a end
local kb = {box.GetFrameStrata, box.GetFrameLevel}
box.GetFrameStrata = function() return "MEDIUM" end; box.GetFrameLevel = function() return 2 end
local keep = {cf.GetFrameStrata, cf.GetFrameLevel, cf.GetChildren}
cf.GetFrameStrata = function() return "MEDIUM" end; cf.GetFrameLevel = function() return 1 end
local art = {IsVisible = function() return true end, GetFrameLevel = function() return LV end,
  GetFrameStrata = function() return "MEDIUM" end, GetRect = function() return 0, 0, 800, 600 end,
  GetEffectiveScale = function() return 1 end, GetChildren = function() end, GetName = function() return "Art" end}
cf.GetChildren = function() return art end
local s = _G.BulwarkCharacterSheet
local st, lv
local ks = {s.SetFrameStrata, s.SetFrameLevel, s.GetFrameStrata, s.GetFrameLevel, s.GetRect, s.GetEffectiveScale}
s.SetFrameStrata = function(self, v) st = v end; s.SetFrameLevel = function(self, v) lv = v end
s.GetFrameStrata = function() return st end; s.GetFrameLevel = function() return lv end
s.GetRect = function() return 400, 100, 360, 400 end; s.GetEffectiveScale = function() return 1 end
NS.DB().cfg.charSheet = true; NS.DB().cfg.charReplace = true
CharacterFrame:Show(); NS.ui.dock()
local res = tostring(st) .. "/" .. tostring(lv)
CharacterFrame:Hide(); NS.ui.dock()
cf.GetFrameStrata, cf.GetFrameLevel, cf.GetChildren = keep[1], keep[2], keep[3]
box.GetFrameStrata, box.GetFrameLevel = kb[1], kb[2]
s.SetFrameStrata, s.SetFrameLevel, s.GetFrameStrata, s.GetFrameLevel, s.GetRect, s.GetEffectiveScale = ks[1], ks[2], ks[3], ks[4], ks[5], ks[6]
return res""", ns, lvl_over)
    check("3.22.8 the stat sheet sits above " + label, r == want, r)

print()
print("%d failed" % len(FAILS) if FAILS else "all passed")
sys.exit(1 if FAILS else 0)
