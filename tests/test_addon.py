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
res = L.execute('''local out, n = {}, 0
for _, f in ipairs(__frames) do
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
local h, o, t = rows("heal"), rows("off"), rows("tal")
NS.DB().cfg.fightLen = 60
local h1 = rows("heal")
NS.DB().cfg.fightLen = nil; NS.DB().cfg.sheetTab = "over"; NS.ui.refresh()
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

# 4e. talents: three trees from where talents sit, your spec from points, a plan you can click, goals per spec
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
page.mode = "plan"; page.draw()
NS.DB().talentPlan = {}
local n7 = T.nodes[7]
local before = NS.DB().talentPlan[7]
NS.setSpec(3)
local S3 = NS.spec()
local cur3 = NS.W.current()
NS.setSpec(nil)
NS.DB().cfg.spec = nil
return table.concat(names, ","), S.name, table.concat(prot, ","), table.concat(ret, ","), S3.name, cur3, #T.list
""", ns)
groups, spec, prot, ret, s3, cur3, nnodes = r
check("talents: the game's three trees, in order, on a 2x3 grid", groups == "Holy=5,Protection=15,Retribution=2,grid2x3", groups)
check("talents: spec from the most points", spec == "Protection", spec)
check("goals per spec: Protection has DPS, EHP, Threat, Avoid, 440 Defense", prot == "dungeon,ehp,threat,avoid,custom", prot)
check("goals per spec: Retribution has its DPS goals and Custom", ret == "ret,retshock,custom", ret)
check("picking a spec switches its goals", s3 == "Retribution" and cur3 == "ret", f"{s3} {cur3}")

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
local beside = box.alpha == 1 and s:IsShown()
local btn = NS.charButton ~= nil
_G.BulwarkWindow:Hide()
if btn then NS.charButton.scripts.OnClick(NS.charButton) end
local opened = _G.BulwarkWindow:IsShown()
CharacterFrame:Hide(); NS.ui.dock()
return over and true or false, beside and true or false, btn, opened and true or false, s:IsShown() and true or false
""", ns)
check("Forever: stat sheet covers the stats list on the Character tab", r[0], str(r))
check("Forever: beside the window on Equipment and Titles, game's list back", r[1], str(r))
check("Leon's Academy button on the character screen opens the window", r[2] and r[3], str(r))
check("stat sheet hides with the character screen", not r[4], str(r))
L3, ns3 = boot("{cfg = {charSheet = false}}")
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
