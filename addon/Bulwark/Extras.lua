-- Leon's Academy extras: what the game shows you while you play.
--  * Measured avoidance: every enemy swing at you (the game's combat feedback, UNIT_COMBAT for your own unit), counted
--    as missed, dodged, parried, blocked, crit, crushing or hit, for the Defense tab's "Measured in your fights".
--    Since Forever 1.60.1 a hit's size is hidden; whether it landed isn't, so the counts still work. While a bleed is
--    on you nothing is counted (its ticks look like swings), so the shares stay fair. Physical only.
--  * Session log: what changed since you logged in (a gear swap, a Defense skill-up, a level), and what each did to
--    your numbers. The snapshot it compares against is refreshed quietly, so a buff coming or going isn't news.
-- Upgrade marks and the What's new box are further down.
local ADDON, NS = ...
NS = NS or {}
local X = {}
NS.extras = X

local function now() return (GetServerTime and GetServerTime()) or (time and time()) or 0 end
local function issecret(v) return NS.Live and NS.Live.issecret and NS.Live.issecret(v) end
local function hasAura(name, filter)
  if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return false end
  local ok, a = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, filter or "HELPFUL")
  return ok and type(a) == "table"
end

-- ---------------------------------------------------------------- measured avoidance
local BLEEDS = {"Rend", "Deep Wound", "Garrote", "Rupture", "Rake", "Rip", "Pounce Bleed"}
local KINDS = {"miss", "dodge", "parry", "block", "crit", "crush", "hit"}
X.KINDS = KINDS
local function measured()
  local DB = NS.DB and NS.DB()
  if not DB then return nil end
  DB.measured = type(DB.measured) == "table" and DB.measured or {}
  for _, k in ipairs(KINDS) do DB.measured[k] = DB.measured[k] or 0 end
  DB.measured.n = DB.measured.n or 0
  return DB.measured
end
X.measured = measured
function X.bleeding()
  for _, n in ipairs(BLEEDS) do if hasAura(n, "HARMFUL") then return true end end
  return false
end
-- one swing at you: event is the combat feedback's action (WOUND, MISS, DODGE, PARRY, BLOCK...), flag its modifier
-- (CRITICAL, CRUSHING, BLOCK_REDUCED), school 1 = physical
function X.onSwing(event, flag, school)
  if issecret(event) or issecret(flag) then return end
  if school and not issecret(school) and school ~= 1 then return end
  local kind
  if event == "MISS" then kind = "miss"
  elseif event == "DODGE" then kind = "dodge"
  elseif event == "PARRY" then kind = "parry"
  elseif event == "BLOCK" then kind = "block"
  elseif event == "WOUND" then
    kind = (flag == "CRITICAL" and "crit") or (flag == "CRUSHING" and "crush") or (flag == "BLOCK_REDUCED" and "block") or "hit"
  end
  if not kind or X.bleeding() then return end
  local m = measured()
  if not m then return end
  m[kind] = m[kind] + 1
  m.n = m.n + 1
end
-- the shares in percent, or nil before any swing
function X.measuredShares()
  local m = measured()
  if not m or m.n == 0 then return nil end
  local s = {n = m.n}
  for _, k in ipairs(KINDS) do s[k] = m[k] / m.n * 100 end
  s.avoid = s.miss + s.dodge + s.parry
  return s
end
function X.resetMeasured()
  local DB = NS.DB and NS.DB()
  if DB then DB.measured = nil end
end

-- ---------------------------------------------------------------- session log
X.log = {}
local SHOW = {
  {"def", "Defense", "%d"}, {"avoid", "Avoidance", "%.2f%%"}, {"hp", "Health", "%d"}, {"armor", "Armor", "%d"},
  {"ehp", "Effective HP", "%d"}, {"hit", "Hit", "%.2f%%"}, {"ex", "Expertise", "%.2f%%"}, {"holy", "Spell power", "%d"},
}
X.SHOW = SHOW
local function snapshot()
  local ok, t = pcall(function() return NS.liveStats and NS.liveStats() end)
  if not ok or type(t) ~= "table" then return nil end
  local s = {}
  for _, f in ipairs(SHOW) do local v = t[f[1]]; if type(v) == "number" and not issecret(v) then s[f[1]] = v end end
  s.level = UnitLevel and UnitLevel("player") or nil
  return s
end
X.snapshot = snapshot
local function deltas(a, b)
  local out = {}
  if not (a and b) then return out end
  for _, f in ipairs(SHOW) do
    local x, y = a[f[1]], b[f[1]]
    if x and y and math.abs(y - x) > (f[3] == "%d" and 0.5 or 0.005) then table.insert(out, {f[2], y - x, f[3]}) end
  end
  return out
end
X.deltas = deltas
function X.addLog(title, icon, d)
  table.insert(X.log, 1, {at = now(), title = title, icon = icon, d = d or {}})
  while #X.log > 40 do table.remove(X.log) end
end
-- a quiet refresh: the stats as they are now, unless a gear swap is being worked out
function X.quiet()
  if X.pending then return end
  local s = snapshot()
  if not s then return end
  -- a level or a Defense skill-up since the last quiet look is news; anything else (a buff) isn't
  local o = X.snap
  if o and s.level and o.level and s.level > o.level then X.addLog("Reached level " .. s.level, nil, deltas(o, s))
  elseif o and s.def and o.def and s.def > o.def and (s.hp == o.hp) then X.addLog("Defense skill +" .. math.floor(s.def - o.def + 0.5), nil, deltas(o, s)) end
  X.snap = s
end
-- gear changed in slot inv: compare in a moment, once the game's numbers have caught up
function X.gearChanged(inv)
  if X.pending then return end
  X.pending = {before = X.snap or snapshot(), inv = inv}
  local function done()
    local p = X.pending
    X.pending = nil
    if not p then return end
    local after = snapshot()
    local link = GetInventoryItemLink and GetInventoryItemLink("player", p.inv)
    local icon = GetInventoryItemTexture and GetInventoryItemTexture("player", p.inv)
    X.addLog(link and ("Equipped " .. link) or "Took off an item", icon, deltas(p.before, after))
    X.snap = after
  end
  if C_Timer and C_Timer.After then C_Timer.After(0.6, done) else done() end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({"UNIT_COMBAT", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD", "UNIT_STATS", "UNIT_AURA"}) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, a5)
  if event == "UNIT_COMBAT" then
    if a1 == "player" then pcall(X.onSwing, a2, a3, a5) end
  elseif event == "PLAYER_EQUIPMENT_CHANGED" then
    if a1 and a1 >= 1 and a1 <= 19 then X.gearChanged(a1) end
  elseif event == "PLAYER_ENTERING_WORLD" then
    X.snap = nil
    if C_Timer and C_Timer.After then C_Timer.After(2, X.quiet) end
  else
    if (a1 == nil or a1 == "player") then pcall(X.quiet) end
  end
end)
X.frame = ev

-- ---------------------------------------------------------------- upgrade marks
-- A small mark on items around the game: a gold star on items in your plan, a green arrow on items that would beat
-- what you wear for your goal (rings and trinkets against the weaker one, a two-hander against both hands). On:
--  * bag slots: the game's and any bag addon built on its item buttons (EllesmereUIBags, for one). Both call the
--    game's SetItemButtonDesaturated on every refresh; the mark goes on only when the button's bag, slot and icon
--    match an item in your bags, so no other button gets one.
--  * the loot roll window (Need / Greed) and quest rewards and choices.
-- Settings, Items: "Upgrade marks on items" (cfg.marks, on unless turned off). Values are cached until your gear, goal or plan changes.
local PAIRS = {finger = {"finger1", "finger2"}, trinket = {"trinket1", "trinket2"}}
local markCache, markSig = {}, nil
local function marksOn() local DB = NS.DB and NS.DB(); return DB and DB.cfg.marks ~= false end
X.marksOn = marksOn
-- "plan", "up" or nil for an item link
function X.markFor(link)
  if not (link and NS.keyFromLink and NS.W and NS.I) then return nil end
  local key = NS.keyFromLink(link)
  local it = key and NS.I[key]
  if not it then return nil end
  local DB = NS.DB()
  for _, k in pairs(DB.plan or {}) do if k == key then return "plan" end end
  if not NS.canUse(it) then return nil end
  local W = NS.W
  local goal = W.current()
  local eq = NS.equippedKeys()
  -- (2.9.28) judge against the gear of the spec you're looking at: its Equipment Manager set (as saved, bank pieces
  -- included) when you aren't wearing it, so Holy loot in a dungeon in Prot gear is compared with your Holy set
  -- (read once a second: marks are drawn for every bag slot, and reading the sets looks through your bags)
  local now = GetTime and GetTime() or 0
  if not X.baseAt or now - X.baseAt > 1 or now < X.baseAt then
    X.baseAt, X.base, X.baseName = now, nil, "worn"
    local okS, sp = pcall(NS.spec)
    local set = okS and sp and NS.linkedSet and NS.linkedSet(sp.index)
    if set and not set.on and NS.setKeys then X.base, X.baseName = NS.setKeys(set), set.name end
  end
  local baseName = X.baseName or "worn"
  eq = X.base or eq
  local sig = goal .. "/" .. baseName .. "/" .. table.concat({eq.head or "", eq.chest or "", eq.mh or "", eq.oh or "", eq.finger1 or "", eq.trinket1 or "", tostring(DB.cfg.marks)}, ",")
  if sig ~= markSig then markCache, markSig = {}, sig end
  if markCache[key] ~= nil then return markCache[key] or nil end
  local st = NS.slotType and NS.slotType(it.s) or it.s
  local slots = PAIRS[st] or {it.s}
  local score = function(k, slot) local x = k and NS.I[k]; return x and W.score(x, goal, W.base(slot)) or 0 end
  local mine = W.score(it, goal, W.base(slots[1]))
  local worn
  if #slots == 2 then worn = math.min(score(eq[slots[1]], slots[1]), score(eq[slots[2]], slots[2]))
  elseif it.h == 4 then worn = score(eq.mh, "mh") + score(eq.oh, "oh")
  else worn = score(eq[slots[1]], slots[1]) end
  local up = mine > worn * 1.01 + 0.01
  markCache[key] = up and "up" or false
  return up and "up" or nil
end
-- ---------------------------------------------------------------- the item tooltip's verdict (2.9.31)
-- For the goal you're on: how much better or worse the item is than what's in that slot now (your worn gear, or the set
-- of the spec you're looking at when you aren't wearing it), as a percent of your goal's score, then every stat you'd
-- gain or lose. Then the same percent for your class's other specs, each against its own set (or what you wear).
X.STAT = {st = "Stamina", sr = "Strength", ag = "Agility", ["in"] = "Intellect", sv = "Spirit", ar = "Armor", ba = "Bonus armor",
  df = "Defense", dg = "Dodge", pa = "Parry", bl = "Block", bv = "Block value", hi = "Hit", cr = "Crit", ex = "Enemy dodge/parry reduction",
  hs = "Haste", ap = "Attack power", rap = "Ranged attack power", fap = "Feral attack power", dps = "Weapon DPS",
  rdps = "Ranged DPS", sp = "Spell damage", hl = "Healing", hd = "Holy damage", ad = "Arcane damage", fd = "Fire damage",
  frd = "Frost damage", nd = "Nature damage", shd = "Shadow damage", spn = "Spell penetration", mp = "Mana per 5",
  h5 = "Health per 5", rhi = "Ranged hit", scr = "Spell crit", fsk = "Feral skill", rF = "Fire resistance",
  rN = "Nature resistance", rR = "Frost resistance", rS = "Shadow resistance", rA = "Arcane resistance"}
X.STATORDER = {"st", "sr", "ag", "in", "sv", "ar", "ba", "df", "dg", "pa", "bl", "bv", "hi", "cr", "ex", "hs", "ap", "rap",
  "fap", "dps", "rdps", "sp", "hl", "hd", "ad", "fd", "frd", "nd", "shd", "spn", "mp", "h5", "rhi", "scr", "fsk",
  "rF", "rN", "rR", "rS", "rA"}
X.PCTSTAT = {hi = true, cr = true, ex = true, dg = true, pa = true, bl = true, hs = true, rhi = true, scr = true}
-- (2.9.56) each stat's name in the colour of what it's for: survival blue, physical damage orange, spells purple,
-- healing and mana green, each resistance (and school damage) in its school's colour; the number stays green or red
local C_TANK, C_PHYS, C_SPELL, C_HEAL = "|cff6fb7ff", "|cffffa25a", "|cffc79bff", "|cff7ee08a"
X.STATHEX = {st = C_TANK, ar = C_TANK, ba = C_TANK, df = C_TANK, dg = C_TANK, pa = C_TANK, bl = C_TANK, bv = C_TANK, h5 = C_TANK,
  sr = C_PHYS, ag = C_PHYS, hi = C_PHYS, cr = C_PHYS, ex = C_PHYS, hs = C_PHYS, ap = C_PHYS, rap = C_PHYS, fap = C_PHYS,
  dps = C_PHYS, rdps = C_PHYS, rhi = C_PHYS, fsk = C_PHYS,
  ["in"] = C_SPELL, sp = C_SPELL, spn = C_SPELL, scr = C_SPELL, ad = "|cffd7b5ff",
  sv = C_HEAL, hl = C_HEAL, mp = C_HEAL, hd = "|cfffff0a0",
  rF = "|cffff7a3d", fd = "|cffff7a3d", rN = "|cff6ee36e", nd = "|cff6ee36e", rR = "|cff7fd4ff", frd = "|cff7fd4ff",
  rS = "|cffb07dff", shd = "|cffb07dff", rA = "|cffe6c8ff"}
-- the tank numbers' rows, by the stat they stand for
X.ROWHEX = {Defense = C_TANK, ["Avoidance vs a boss"] = C_TANK, Health = C_TANK, ["Effective health"] = C_TANK, Armor = C_TANK,
  ["Block value"] = C_TANK, ["Spell power"] = C_SPELL, Hit = C_PHYS, ["Enemy dodge/parry reduction"] = C_PHYS}
local V_GREEN, V_RED, V_GREY, V_GOLD, V_WHITE = "|cff4fe0a0", "|cffff6b7f", "|cffaaaaaa", "|cffffd35a", "|cffffffff"
-- the goal a spec (its id: "paladin_holy") is set to, as W.current does for the spec on screen
function X.goalFor(id)
  local DB, W = NS.DB(), NS.W
  local list = W.forSpec(id)
  -- (2.9.57) a spec's preferred weights first
  local g = (DB.cfg.goalPref and DB.cfg.goalPref[id]) or (DB.cfg.goals and (DB.cfg.goals[id] or DB.cfg.goals[id:match("_(%a+)$") or id]))
  for _, e in ipairs(list) do if e[1] == g then return g, e[2] end end
  return list[1] and list[1][1], list[1] and list[1][2]
end
-- what the item would replace in gear (keys by slot) for a goal: the weaker ring or trinket, both hands for a two-hander
function X.replaced(it, gear, g)
  local W, I = NS.W, NS.I
  local st = NS.slotType and NS.slotType(it.s) or it.s
  local function sc(k, slot) local x = k and I[k]; return x and W.score(x, g, W.base(slot), slot == "oh") or 0 end
  if PAIRS[st] then
    local a, b = PAIRS[st][1], PAIRS[st][2]
    local sa, sb = sc(gear[a], a), sc(gear[b], b)
    local slot = (not gear[a] or (gear[b] and sa <= sb)) and a or b
    return {gear[slot]}, slot == a and sa or sb, slot
  elseif it.h == 4 then
    return {gear.mh, gear.oh}, sc(gear.mh, "mh") + sc(gear.oh, "oh"), "mh"
  end
  -- every other item slot is a slot key of its own (head, mh, oh, relic...)
  local slot = it.s
  return {gear[slot]}, sc(gear[slot], slot), slot
end
-- the gear a spec is judged against: its set when it has one you aren't wearing, else what you wear
function X.gearFor(tree)
  local set = NS.linkedSet and NS.linkedSet(tree)
  if set and not set.on and NS.setKeys then return NS.setKeys(set), set.name end
  return NS.equippedKeys(), nil
end
-- big text on one tooltip line, put back when the tooltip clears
function X.bigLine(tt)
  local name = tt.GetName and tt:GetName()
  local fs = name and _G[name .. "TextLeft" .. tt:NumLines()]
  if not (fs and fs.GetFont and GameTooltipHeaderText) then return end
  fs:SetFontObject(GameTooltipHeaderText)
  tt.bulwarkBig = tt.bulwarkBig or {}
  table.insert(tt.bulwarkBig, fs)
  if not rawget(tt, "bulwarkBigHooked") and tt.HookScript then
    tt.bulwarkBigHooked = true
    local function reset(self)
      for _, f in ipairs(self.bulwarkBig or {}) do if GameTooltipText then f:SetFontObject(GameTooltipText) end end
      self.bulwarkBig = {}
    end
    if tt.HasScript and tt:HasScript("OnTooltipCleared") then tt:HookScript("OnTooltipCleared", reset) end
    tt:HookScript("OnHide", reset)
  end
end
local function pctText(mine, theirs)
  if theirs <= 0.001 then
    if mine > 0.001 then return V_GREEN .. "new|r", 100 end
    return V_GREY .. "no value|r", 0
  end
  -- (2.9.43) an item worth nothing (or less) to these weights is a full loss, never past -100% (-141% seen in game)
  if mine <= 0.001 then return V_RED .. "no value|r", -100 end
  local p = (mine - theirs) / theirs * 100
  local c = p >= 0.5 and V_GREEN or (p <= -0.5 and V_RED or V_GREY)
  return string.format("%s%s%.1f%%|r", c, p >= 0 and "+" or "", p), p
end
X.pctText = pctText
-- every stat that changes, item against what it replaces: {key, label, delta}
function X.statChanges(it, olds)
  local I, before = NS.I, {}
  for _, k in ipairs(olds) do local o = k and I[k]; if o then for sk, v in pairs(o.st or {}) do before[sk] = (before[sk] or 0) + v end end end
  local out = {}
  for _, sk in ipairs(X.STATORDER) do
    local d = ((it.st or {})[sk] or 0) - (before[sk] or 0)
    if math.abs(d) >= (X.PCTSTAT[sk] and 0.05 or 0.5) then table.insert(out, {sk, X.STAT[sk], d}) end
  end
  return out
end
-- (2.9.46) your whole gear's score for a goal: the sum of each slot's item, so an upgrade reads as what it adds to all
-- of it ("+2.9% to your Threat"), the way OneForAll counts it, not only against the one item it replaces
function X.totalScore(gear, g)
  local W, I, t = NS.W, NS.I, 0
  for _, s in ipairs(NS.SLOTS) do
    local k = gear and gear[s.k]
    local x = k and I[k]
    if x then t = t + math.max(0, W.score(x, g, W.base(s.k), s.k == "oh")) end
  end
  return t
end
-- a place in a goal's list for the slot, in words
function X.rankWord(n)
  if n == 1 then return V_GOLD .. "BiS|r" end
  if n == 2 then return V_GOLD .. "2nd best|r" end
  if n == 3 then return V_GOLD .. "3rd best|r" end
  return V_WHITE .. "#" .. n .. "|r"
end
-- the change to your whole gear's score, in words: "+2.9%" (or the item's own change when there's nothing to add to)
function X.overall(mine, theirs, total)
  if mine <= 0.001 then return V_RED .. "no value|r", -100 end
  if total and total > 0.001 then
    local p = (mine - theirs) / total * 100
    local c = p >= 0.05 and V_GREEN or (p <= -0.05 and V_RED or V_GREY)
    return string.format("%s%s%.1f%%|r", c, p >= 0 and "+" or "", p), p
  end
  return pctText(mine, theirs)
end
-- (2.9.47) one "If you wear it" list: each change once. With the tank numbers (cmp, against what you wear) first:
-- Defense, avoidance, health, armor and the like as you'd really have them; then the item's stats those don't cover.
-- Returns whether it used cmp, so Core doesn't show it again.
local function sgn(v, pct, dec)
  if math.abs(v) < (dec and 0.005 or 0.5) then return nil end
  local s = dec and string.format("%.2f", math.abs(v)) or tostring(math.floor(math.abs(v) + 0.5))
  return (v > 0 and (V_GREEN .. "+") or (V_RED .. "-")) .. s .. (pct and "%" or "") .. "|r"
end
-- the list's rows: {coloured label, value text, plain label}
function X.wearRows(it, olds, cmp)
  local rows, covered = {}, {}
  local function row(label, v, note, keys, key)
    if not v then return end
    local hex = (key and X.STATHEX[key]) or X.ROWHEX[label] or "|cffd9d9d9"
    table.insert(rows, {hex .. label .. "|r", v .. (note and (V_GREY .. "  " .. note .. "|r") or ""), label})
    for _, k in ipairs(keys or {}) do covered[k] = true end
  end
  local used = false
  if cmp and cmp.d then
    used = true
    local d = cmp.d
    local short = cmp.after.target - cmp.after.def
    row("Defense", sgn(d.def), d.def ~= 0 and (short > 0 and (short .. " short of crit immune") or "crit immune") or nil, {"df"})
    row("Avoidance vs a boss", sgn(d.avoid, true, true), nil, {"dg", "pa", "bl"})
    row("Health", sgn(d.hp), nil, {"st"})
    row("Effective health", sgn(d.ehp), d.ehpPct and string.format("(%+.0f%%)", d.ehpPct) or nil)
    row("Armor", sgn(d.armor), nil, {"ar", "ba"})
    row("Block value", sgn(d.bv), d.noShield and "no shield" or nil, {"bv"})
    row("Spell power", sgn(d.sp), nil, {"sp"})
    row("Hit", sgn(d.hit, true, true), nil, {"hi"})
    row("Enemy dodge/parry reduction", sgn(d.ex, true, true), nil, {"ex"})
    -- a stat the tank numbers read but that didn't move them (a capped hit) is still covered
    for _, k in ipairs({"df", "st", "ar", "bv", "sp", "hi", "ex"}) do if d[({df = "def", st = "hp", ar = "armor", bv = "bv", sp = "sp", hi = "hit", ex = "ex"})[k]] ~= nil then covered[k] = true end end
  end
  local ch = X.statChanges(it, olds)
  table.sort(ch, function(a, b) if (a[3] > 0) ~= (b[3] > 0) then return a[3] > 0 end return math.abs(a[3]) > math.abs(b[3]) end)
  for _, c in ipairs(ch) do
    if not covered[c[1]] then row(c[2], sgn(c[3], X.PCTSTAT[c[1]], X.PCTSTAT[c[1]] and true or false), nil, nil, c[1]) end
  end
  return rows, used
end
-- (2.9.76) two = {{olds, cmp, name}, {olds, cmp, name}}: a ring or trinket, one column for each of the two you have
function X.wearList(tt, it, olds, cmp, head, two)
  tt:AddLine(" ")
  if two then
    local a, usedA = X.wearRows(it, two[1][1], two[1][2])
    local b, usedB = X.wearRows(it, two[2][1], two[2][2])
    local order, va, vb, lab = {}, {}, {}, {}
    for _, r in ipairs(a) do table.insert(order, r[3]); va[r[3]] = r[2]; lab[r[3]] = r[1] end
    for _, r in ipairs(b) do if not lab[r[3]] then table.insert(order, r[3]); lab[r[3]] = r[1] end; vb[r[3]] = r[2] end
    local q = function(n) return V_WHITE .. n .. "|r" end
    tt:AddLine(V_GOLD .. "If you wear it|r" .. V_GREY .. "  in place of " .. q(two[1][3]) .. V_GREY .. "  |  " .. q(two[2][3]) .. "|r", 1, 1, 1, true)
    if #order == 0 then tt:AddLine(V_GREY .. "  nothing changes|r") end
    local none = V_GREY .. "0|r"
    for _, l in ipairs(order) do tt:AddDoubleLine("  " .. lab[l], (va[l] or none) .. V_GREY .. "  |  |r" .. (vb[l] or none), 0.85, 0.85, 0.85) end
    return usedA or usedB
  end
  local rows, used = X.wearRows(it, olds, cmp)
  tt:AddLine(V_GOLD .. "If you wear it|r" .. (head ~= "" and (V_GREY .. "  " .. head .. "|r") or ""), 1, 1, 1, true)
  if #rows == 0 then tt:AddLine(V_GREY .. "  nothing changes|r") end
  for _, r in ipairs(rows) do tt:AddDoubleLine("  " .. r[1], r[2], 0.85, 0.85, 0.85) end
  return used
end
-- (2.9.54) class colours for the Best in slot lines, and a colour per spec role for your specs
X.CLASSHEX = {WARRIOR = "c79c6e", PALADIN = "f58cba", HUNTER = "abd473", ROGUE = "fff569", PRIEST = "ffffff",
  SHAMAN = "0070de", MAGE = "69ccf0", WARLOCK = "9482c9", DRUID = "ff7d0a"}
X.ROLEHEX = {tank = "5aa8ff", healer = "5ae07a", melee = "ff8a5a", caster = "c08aff", dps = "ff8a5a"}
local function ordBiS(n)
  local suf = (n % 100 >= 11 and n % 100 <= 13) and "th" or ({"st", "nd", "rd"})[n % 10] or "th"
  return n == 1 and "BiS" or (n .. suf .. " BiS")
end
-- every class's specs the item is in the top 15 for (W.TIPN), best first: "Retribution Paladin  BiS", "Balance Druid  3rd BiS".
-- Your class's from your live weights (W.rank); the others' from the item list's own ranks (Data.lua).
function X.bisLines(key, it)
  local W, G, out = NS.W, NS.D.goals or {}, {}
  local mineCls = NS.playerClass()
  local per = {}
  for _, g in pairs(G) do if g.spec then per[g.spec] = (per[g.spec] or 0) + 1 end end
  local function label(gid)
    local g = G[gid]
    if not (g and g.spec and g.spec ~= "any") then return nil end
    local c, t = g.spec:match("^(%a+)_(%a+)$")
    local cls = c and c:upper()
    if not cls then return nil end
    local tree = t
    for _, tr in ipairs(NS.CLASS_TREES[cls] or {}) do
      if tr[1]:lower():gsub("[^%a]", "") == t then tree = tr[1] end
    end
    local txt = tree .. " " .. (NS.CLASSLABEL[cls] or cls)
    if (per[g.spec] or 0) > 1 then txt = txt .. " · " .. (g.short or g.name or gid) end
    return "|cff" .. (X.CLASSHEX[cls] or "ffffff") .. txt .. "|r", cls
  end
  local ranks = it.r
  if NS.DB().cfg.rankRaid then ranks = it.raidRanks end
  for gid, n in pairs(ranks or {}) do
    local lab, cls = label(gid)
    if lab and cls ~= mineCls and n <= W.TIPN then table.insert(out, {n = n, class = cls, label = lab}) end
  end
  for gid, g in pairs(G) do
    local lab, cls = label(gid)
    if lab and cls == mineCls then
      local n = W.rank(key, gid)
      if n and n <= W.TIPN then table.insert(out, {n = n, class = cls, label = lab, mine = true}) end
    end
  end
  table.sort(out, function(a, b) if a.n ~= b.n then return a.n < b.n end if a.mine ~= b.mine then return a.mine and true or false end return a.label < b.label end)
  -- Reserve a row per qualifying class before filling spare rows with other goals.
  if #out > 8 then
    local seen, extra, first = {}, {}, {}
    for _, row in ipairs(out) do
      local list = seen[row.class] and extra or first
      list[#list + 1] = row
      seen[row.class] = true
    end
    for _, row in ipairs(extra) do first[#first + 1] = row end
    return first
  end
  return out
end
function NS.tipVerdict(tt, key, it, cmp)
  local DB, W, I = NS.DB(), NS.W, NS.I
  if DB.cfg.tipVerdict == false then return end
  -- best in slot first, for every class (like OneForAll's BiS lines)
  local bis = X.bisLines(key, it)
  if #bis > 0 then
    tt:AddLine(V_GOLD .. "BiS|r" .. V_GREY .. (DB.cfg.rankRaid and "  ·  including raids, by slot|r" or "  ·  pre-raid, by slot|r"))
    for i = 1, math.min(9, #bis) do tt:AddDoubleLine(bis[i].label, V_GOLD .. ordBiS(bis[i].n) .. "|r") end
  elseif it.later then
    -- (2.9.81) WoWSims Forever's phase data: nothing can get it yet (Amulet of the Dawn: the Scourge Invasion's insignias)
    tt:AddLine(V_GREY .. "Not obtainable in WoW: Forever yet, so it isn't ranked.|r", 1, 1, 1, true)
  elseif it.raid and not DB.cfg.rankRaid then
    tt:AddLine(V_GREY .. "Raid loot isn't ranked: Settings, Rank raid loot.|r", 1, 1, 1, true)
  elseif it.g == "PvP" and not DB.cfg.rankPvp then
    tt:AddLine(V_GREY .. "PvP gear isn't ranked: Settings, Rank PvP gear.|r", 1, 1, 1, true)
  end
  if not (NS.canUse and NS.canUse(it)) then
    tt:AddLine(V_GREY .. "Your class can't use it.|r")
    return
  end
  local okS, sp = pcall(NS.spec)
  if not okS or not sp then return end
  local goal = W.current()
  local gear, setName = X.gearFor(sp.index)
  local olds, theirs = X.replaced(it, gear, goal)
  local mine = W.score(it, goal, W.base(it.s == "oh" and "oh" or it.s), it.s == "oh")
  local same = false
  for _, k in ipairs(olds) do if k == key then same = true end end
  -- the verdict, in big letters: what it adds to your whole gear for your goal
  if #bis > 0 then tt:AddLine(" ") end
  if same then
    tt:AddLine(V_GOLD .. (setName and ("In your " .. setName .. " set") or "You're wearing it") .. "|r")
    X.bigLine(tt)
  else
    local pt, p = X.overall(mine, theirs, X.totalScore(gear, goal))
    local up, down = p >= 0.05, p <= -0.05
    local word = up and (V_GREEN .. "UPGRADE|r") or (down and (V_RED .. "DOWNGRADE|r") or (V_GREY .. "SIDEGRADE|r"))
    local icon = up and "|TInterface\\Buttons\\Arrow-Up-Up:16:16|t " or (down and "|TInterface\\Buttons\\Arrow-Down-Up:16:16|t " or "")
    tt:AddLine(icon .. word .. "  " .. pt)
    X.bigLine(tt)
    -- (2.9.80) what that percent is: your spec and goal, against which gear, like the lines for your other specs
    local trees0 = NS.CLASS_TREES[sp.class or NS.playerClass()] or {}
    local tr0 = sp.trees and sp.trees[sp.index]
    local role0 = trees0[sp.index] and trees0[sp.index][2] or "dps"
    local gname = NS.sim and NS.sim.goalName and NS.sim.goalName(goal) or goal
    tt:AddDoubleLine("  |cff" .. (X.ROLEHEX[role0] or "ffffff") .. (tr0 and tr0[1] or sp.name or "Your spec") .. "|r" .. V_GREY .. " · " .. tostring(gname) .. "  ·  your whole gear|r",
      V_GREY .. (setName and ("vs " .. setName .. " set") or "vs what you wear") .. "|r")
    -- (2.9.66) a ring or trinket: what it does in place of each of the two you have, not only the weaker one
    local pair = PAIRS[NS.slotType and NS.slotType(it.s) or it.s]
    if pair then
      local total = X.totalScore(gear, goal)
      for _, slot in ipairs(pair) do
        local k = gear[slot]
        local o = k and I[k]
        if o then
          local t = W.score(o, goal, W.base(slot), false)
          local q = NS.kit and NS.kit.qhex and NS.kit.qhex(o.q) or V_WHITE
          tt:AddDoubleLine("  " .. V_GREY .. "in place of|r " .. q .. (o.n or k) .. "|r", (X.overall(mine, t, total)))
        end
      end
    end
  end
  -- your other specs right under it, each in its role's colour, against its own gear
  local trees = NS.CLASS_TREES[sp.class or NS.playerClass()] or {}
  for i, tr in ipairs(sp.trees or {}) do
    if i ~= sp.index then
      local id = (sp.class or NS.playerClass()):lower() .. "_" .. tr[1]:lower():gsub("[^%a]", "")
      local g, gshort = X.goalFor(id)
      if g then
        local gg, gset = X.gearFor(i)
        local o2, t2 = X.replaced(it, gg, g)
        local m2 = W.score(it, g, W.base(it.s), it.s == "oh")
        local inIt = false
        for _, k in ipairs(o2) do if k == key then inIt = true end end
        local right = inIt and (V_GOLD .. (gset and ("in your " .. gset .. " set") or "worn") .. "|r")
          or (select(1, X.overall(m2, t2, X.totalScore(gg, g))) .. V_GREY .. (gset and ("  vs " .. gset .. " set") or "") .. "|r")
        local role = trees[i] and trees[i][2] or "dps"
        tt:AddDoubleLine("  |cff" .. (X.ROLEHEX[role] or "ffffff") .. tr[1] .. "|r" .. V_GREY .. " · " .. tostring(gshort or g) .. "|r", right)
      end
    end
  end
  -- every change, once: against what you wear with your tank numbers, or against the set it's judged by
  -- (2.9.66) a ring or trinket's list is against the weaker of your two: say which
  -- (2.9.76) a ring or trinket with two worn: one column for each, in the order of the "in place of" lines
  local head, two = "", nil
  local pr = PAIRS[NS.slotType and NS.slotType(it.s) or it.s]
  if pr and olds[1] and I[olds[1]] then head = "in place of " .. (I[olds[1]].n or olds[1]) end
  if pr and gear[pr[1]] and gear[pr[2]] and I[gear[pr[1]]] and I[gear[pr[2]]] then
    local INV = {finger1 = 11, finger2 = 12, trinket1 = 13, trinket2 = 14}
    local function cmpFor(slot)
      if setName or not cmp then return nil end
      for _, r in ipairs(cmp.all or {}) do if r.slot == INV[slot] then return r end end
      return cmp.slot == INV[slot] and cmp or nil
    end
    two = {}
    for i, slot in ipairs(pr) do two[i] = {{gear[slot]}, cmpFor(slot), I[gear[slot]].n or gear[slot]} end
  end
  if not same then X.cmpUsed = X.wearList(tt, it, olds, (not setName) and cmp or nil, head, two) end
end

function X.clearMarks() markCache, markSig, X.baseAt = {}, nil, nil end
-- put the mark (or none) on a button
function X.setMark(button, kind)
  if not button then return end
  local m = rawget(button, "leonsMark")
  if not kind then if m then m:Hide() end return end
  if not m then
    m = button:CreateTexture(nil, "OVERLAY", nil, 7)
    m:SetSize(14, 14)
    m:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
    button.leonsMark = m
  end
  if kind == "plan" then
    m:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"); m:SetVertexColor(1, 1, 1); m:SetTexCoord(0, 1, 0, 1)
  else
    m:SetTexture("Interface\\Buttons\\Arrow-Up-Up"); m:SetVertexColor(0.3, 1, 0.45); m:SetTexCoord(0, 1, 0, 1)
  end
  m:Show()
end
-- a bag slot button: its bag (the parent's ID, or GetBagID) and slot (its ID); only when the icon matches the item
function X.markBagButton(btn)
  local GetLink = C_Container and C_Container.GetContainerItemLink or GetContainerItemLink
  local GetInfo = C_Container and C_Container.GetContainerItemInfo
  if not btn or type(btn) ~= "table" then return end
  if not marksOn() then X.setMark(btn, nil) return end
  local ok, bag = pcall(function() return (btn.GetBagID and btn:GetBagID()) or (btn:GetParent() and btn:GetParent():GetID()) end)
  local ok2, slot = pcall(btn.GetID, btn)
  if not (ok and ok2 and type(bag) == "number" and type(slot) == "number" and bag >= -1 and bag <= 11 and slot >= 1) then return end
  local link = GetLink and GetLink(bag, slot)
  if not link then X.setMark(btn, nil) return end
  -- the button shows this item: its icon is the item's
  local icon = btn.icon or btn.Icon or (btn.GetName and btn:GetName() and _G[btn:GetName() .. "IconTexture"])
  local want = GetInfo and select(2, pcall(GetInfo, bag, slot))
  want = type(want) == "table" and want.iconFileID
  if icon and icon.GetTexture and want and icon:GetTexture() ~= want then return end
  local okM, kind = pcall(X.markFor, link)
  X.setMark(btn, okM and kind or nil)
end
if hooksecurefunc and type(SetItemButtonDesaturated) == "function" then
  hooksecurefunc("SetItemButtonDesaturated", function(btn) pcall(X.markBagButton, btn) end)
end
-- the loot roll window: GroupLootFrame1-4, each with its rollID
function X.markLootRolls()
  for i = 1, 4 do
    local f = _G["GroupLootFrame" .. i]
    if f and f:IsShown() and f.rollID and GetLootRollItemLink then
      local link = GetLootRollItemLink(f.rollID)
      local kind = marksOn() and link and select(2, pcall(X.markFor, link)) or nil
      X.setMark(f.IconFrame or f.Icon and f.Icon:GetParent() or f, type(kind) == "string" and kind or nil)
    end
  end
end
-- quest rewards and choices, in the quest window and the quest log
function X.markQuestRewards()
  local list = {}
  for _, b in ipairs((QuestInfoRewardsFrame and QuestInfoRewardsFrame.RewardButtons) or {}) do table.insert(list, b) end
  if #list == 0 then for i = 1, 10 do local b = _G["QuestInfoRewardsFrameQuestInfoItem" .. i]; if b then table.insert(list, b) end end end
  local inLog = QuestInfoFrame and QuestInfoFrame.questLog
  for _, b in ipairs(list) do
    if b:IsShown() and b.type and b.GetID then
      local link = inLog and GetQuestLogItemLink and GetQuestLogItemLink(b.type, b:GetID()) or (GetQuestItemLink and GetQuestItemLink(b.type, b:GetID()))
      local kind = marksOn() and link and select(2, pcall(X.markFor, link)) or nil
      X.setMark(b.Icon and b or b, type(kind) == "string" and kind or nil)
    else
      X.setMark(b, nil)
    end
  end
end
if hooksecurefunc and type(QuestInfo_Display) == "function" then
  hooksecurefunc("QuestInfo_Display", function() pcall(X.markQuestRewards) end)
end
local marks = CreateFrame("Frame")
for _, e in ipairs({"START_LOOT_ROLL", "PLAYER_EQUIPMENT_CHANGED", "QUEST_DETAIL", "QUEST_COMPLETE"}) do pcall(marks.RegisterEvent, marks, e) end
marks:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_EQUIPMENT_CHANGED" then X.clearMarks() return end
  if event == "START_LOOT_ROLL" then
    if C_Timer and C_Timer.After then C_Timer.After(0.1, function() pcall(X.markLootRolls) end) else pcall(X.markLootRolls) end
  else
    if C_Timer and C_Timer.After then C_Timer.After(0.1, function() pcall(X.markQuestRewards) end) end
  end
end)

-- ---------------------------------------------------------------- short stat lines (3.22.0)
-- With "Short stat lines in tooltips" on (off by default), an item tooltip's long Equip: lines read as short stat lines:
-- "Equip: Increases healing done by spells and effects by up to 22." becomes "+22 Healing". Only the shown text
-- changes: scoring reads the game's own tooltip data (Live.itemStats), never these lines. A line with a condition
-- ("when fighting Undead") or anything we don't know is left as the game wrote it.
do
local SCHOOL = {holy = "Holy", fire = "Fire", frost = "Frost", nature = "Nature", shadow = "Shadow", arcane = "Arcane"}
local N = "([%d%.]+)"
X.SHORT = {
  {"^increases healing done by up to " .. N .. " and damage done by up to " .. N .. " for all magical spells and effects$", "+%s Healing, +%s Spell Damage"},
  {"^increases damage and healing done by magical spells and effects by up to " .. N .. "$", "+%s Spell Damage and Healing"},
  {"^increases healing done by spells and effects by up to " .. N .. "$", "+%s Healing"},
  {"^increases healing done by magical spells and effects by up to " .. N .. "$", "+%s Healing"},
  {"^increases damage done by (%a+) spells and effects by up to " .. N .. "$", "school"},
  {"^increases spell power by " .. N .. "$", "+%s Spell Power"},
  {"^improves your chance to hit with spells by " .. N .. "%%$", "+%s%% Spell Hit"},
  {"^improves your chance to get a critical strike with spells by " .. N .. "%%$", "+%s%% Spell Crit"},
  {"^improves your chance to hit by " .. N .. "%%$", "+%s%% Hit"},
  {"^improves your chance to get a critical strike by " .. N .. "%%$", "+%s%% Crit"},
  {"^increases your chance to dodge an attack by " .. N .. "%%$", "+%s%% Dodge"},
  {"^increases your chance to parry an attack by " .. N .. "%%$", "+%s%% Parry"},
  {"^increases your chance to block attacks with a shield by " .. N .. "%%$", "+%s%% Block"},
  {"^increases the block value of your shield by " .. N .. "$", "+%s Block Value"},
  {"^increased defense %+" .. N .. "$", "+%s Defense"},
  {"^increases defense by " .. N .. "$", "+%s Defense"},
  {"^%+" .. N .. " ranged attack power$", "+%s Ranged Attack Power"},
  {"^%+" .. N .. " attack power in cat, bear, and dire bear forms only$", "+%s Feral Attack Power"},
  {"^%+" .. N .. " attack power in cat, bear, dire bear, and moonkin forms only$", "+%s Feral Attack Power"},
  {"^%+" .. N .. " attack power$", "+%s Attack Power"},
  {"^increases attack power by " .. N .. "$", "+%s Attack Power"},
  {"^restores " .. N .. " mana per 5 sec$", "+%s Mana per 5 sec"},
  {"^restores " .. N .. " mana every 5 sec$", "+%s Mana per 5 sec"},
  {"^restores " .. N .. " health per 5 sec$", "+%s Health per 5 sec"},
  {"^restores " .. N .. " health every 5 sec$", "+%s Health per 5 sec"},
  {"^decreases the magical resistances of your spell targets by " .. N .. "$", "+%s Spell Penetration"},
  {"^increases your attack speed by " .. N .. "%%$", "+%s%% Attack Speed"},
  {"^increases your spell casting speed by " .. N .. "%%$", "+%s%% Casting Speed"},
  -- weapon skills: "Increased Daggers +3" (defense is above)
  {"^increased ([%a][%a%- ]-) %+" .. N .. "$", "skill"},
}
-- The short form of one tooltip line, or nil to leave it alone.
function X.shortLine(s)
  if type(s) ~= "string" or issecret(s) then return nil end
  local plain = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  local body = plain:match("^[Ee]quip: (.+)$")
  if not body then return nil end
  local low = body:lower():gsub("%s+$", ""):gsub("%.$", "")
  for _, r in ipairs(X.SHORT) do
    local a, b = low:match(r[1])
    if a then
      if r[2] == "school" then
        return SCHOOL[a] and b and string.format("+%s %s Spell Damage", b, SCHOOL[a]) or nil
      elseif r[2] == "skill" then
        local name = body:match("^[Ii]ncreased (.-) %+[%d%.]+%.?%s*$")
        return name and b and string.format("+%s %s Skill", b, name) or nil
      end
      return string.format(r[2], a, b)
    end
  end
  return nil
end
-- Rewrites the Equip: lines of a shown item tooltip; true when any line changed.
function X.shortTips(tt)
  local DB = NS.DB and NS.DB()
  if not (DB and DB.cfg.shortTips) or not (tt and tt.GetName and tt.NumLines) then return false end
  local name = tt:GetName()
  if not name then return false end
  local changed = false
  for i = 2, tt:NumLines() do
    local fs = _G[name .. "TextLeft" .. i]
    local s = fs and fs.GetText and fs:GetText()
    local short = X.shortLine(s)
    if short then fs:SetText(short); changed = true end
  end
  return changed
end
end

-- ---------------------------------------------------------------- My sets
-- Gear sets you build yourself from items you own (Gear page): start from what you wear or from nothing, click a slot
-- for the items you own for it (best for your goal first; right-click empties it), pick an icon, then Equip (or
-- /lab set <name>), or Plan this set. DB.mysets = {{name, icon, items = {slot = item key}}}.
function NS.buildMySets(P, K, CW, MH)
  local C = K.C
  local W2 = 2 * CW + 14
  local card = K.card(P, W2, MH)
  card:SetPoint("TOPLEFT", CW + 14, 0)
  local t = K.text(card, 18, C.text, "", K.TITLEFONT); t:SetPoint("TOPLEFT", 16, -14); t:SetText("My sets")
  local n = K.text(card, 11, C.mute); n:SetPoint("TOPLEFT", 16, -42); n:SetWidth(W2 - 32); n:SetWordWrap(true)
  n:SetText("Build a set from items you own: click a slot for what you have for it, right-click to empty it, then Equip (or /lab set name).")
  local o = {sel = 1, rows = {}, slots = {}}
  X.sets = o
  local function DB() return NS.DB() end
  local function sets() local d = DB(); d.mysets = d.mysets or {}; return d.mysets end
  local function cur() return sets()[o.sel] end
  local LW = 170
  -- the list of sets
  local bNew = K.button(card, "New from what I wear", LW, 24, true); bNew:SetPoint("TOPLEFT", 16, -82)
  local bEmpty = K.button(card, "New empty set", LW, 24); bEmpty:SetPoint("TOPLEFT", 16, -110)
  for i = 1, 8 do
    local r = K.button(card, "", LW, 26)
    r:SetPoint("TOPLEFT", 16, -146 - (i - 1) * 29)
    r.ic = r:CreateTexture(nil, "ARTWORK"); r.ic:SetSize(20, 20); r.ic:SetPoint("LEFT", 4, 0); r.ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.t:ClearAllPoints(); r.t:SetPoint("LEFT", 30, 0); r.t:SetPoint("RIGHT", -4, 0); r.t:SetJustifyH("LEFT"); r.t:SetWordWrap(false)
    r:SetScript("OnClick", function() o.sel = i; o.draw() end)
    o.rows[i] = r
  end
  local function newSet(items)
    local list = sets()
    if #list >= 8 then NS.say("you have 8 sets; delete one first.") return end
    local m = {}
    for k, v in pairs(items or {}) do m[k] = v end
    local first
    for _, s in ipairs(NS.SLOTS) do if m[s.k] then first = m[s.k] break end end
    table.insert(list, {name = "Set " .. (#list + 1), icon = first and NS.I[first] and NS.I[first].id, items = m})
    o.sel = #list
    o.draw()
  end
  bNew:SetScript("OnClick", function() newSet((NS.equippedKeys())) end)
  bEmpty:SetScript("OnClick", function() newSet({}) end)
  -- the selected set: name, icon, slots, actions
  local RX = 16 + LW + 16
  local RWd = W2 - RX - 16
  local name = CreateFrame("EditBox", nil, card)
  name:SetSize(RWd - 44, 24); name:SetPoint("TOPLEFT", RX + 44, -82)
  name:SetFont(K.FONT, 14, ""); name:SetAutoFocus(false); name:SetTextInsets(6, 6, 0, 0)
  name:SetTextColor(C.text[1], C.text[2], C.text[3])
  do local bg = K.tex(name, "BACKGROUND", C.card2); bg:SetAllPoints(); K.border(name, C.line, 0.35) end
  name:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  name:SetScript("OnEditFocusLost", function(self) local st = cur(); if st and self:GetText() ~= "" then st.name = self:GetText(); o.draw() end end)
  local icon = CreateFrame("Button", nil, card)
  icon:SetSize(36, 36); icon:SetPoint("TOPLEFT", RX, -76)
  icon.t = icon:CreateTexture(nil, "ARTWORK"); icon.t:SetAllPoints(); icon.t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  K.border(icon, C.line, 0.6)
  -- the icon: click for the next of the set's items' icons
  icon:SetScript("OnClick", function()
    local st = cur(); if not st then return end
    local ids = {}
    for _, s in ipairs(NS.SLOTS) do local it = st.items[s.k] and NS.I[st.items[s.k]]; if it then table.insert(ids, it.id) end end
    if #ids == 0 then return end
    local at = 0
    for i, id in ipairs(ids) do if id == st.icon then at = i end end
    st.icon = ids[at % #ids + 1]
    o.draw()
  end)
  icon:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText("Set icon"); GameTooltip:AddLine("Click for the next of this set's items.", 1, 1, 1, true); GameTooltip:Show() end)
  icon:SetScript("OnLeave", K.hideTip)
  local cols, size = 9, math.min(40, math.floor((RWd - 8 * 4) / 9))
  for i, s in ipairs(NS.SLOTS) do
    local b = CreateFrame("Button", nil, card)
    b:SetSize(size, size)
    b:SetPoint("TOPLEFT", RX + ((i - 1) % cols) * (size + 4), -126 - math.floor((i - 1) / cols) * (size + 18))
    b.t = b:CreateTexture(nil, "ARTWORK"); b.t:SetAllPoints(); b.t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    K.border(b, C.line, 0.45)
    b.l = K.text(b, 9, C.mute); b.l:SetPoint("TOP", b, "BOTTOM", 0, -2); b.l:SetWidth(size + 4)
    b.k = s.k
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, btn)
      local st = cur(); if not st then return end
      if btn == "RightButton" then st.items[self.k] = nil; o.menu:Hide(); o.draw() return end
      o.pickFor = self.k
      o.drawMenu(self)
    end)
    b:SetScript("OnEnter", function(self)
      local st = cur(); local key = st and st.items[self.k]
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if key and NS.I[key] then GameTooltip:SetHyperlink("item:" .. NS.I[key].id) else GameTooltip:SetText(s.n); GameTooltip:AddLine("Click for the items you own for it.", 1, 1, 1, true) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", K.hideTip)
    o.slots[i] = b
  end
  local by = -126 - 2 * (size + 18) - 8
  local bEquip = K.button(card, "Equip", 90, 26, true); bEquip:SetPoint("TOPLEFT", RX, by)
  local bPlan = K.button(card, "Plan this set", 110, 26); bPlan:SetPoint("LEFT", bEquip, "RIGHT", 6, 0)
  local bDel = K.button(card, "Delete", 80, 26); bDel:SetPoint("LEFT", bPlan, "RIGHT", 6, 0)
  local sum = K.text(card, 10, C.mute); sum:SetPoint("TOPLEFT", RX, by - 36); sum:SetWidth(RWd); sum:SetWordWrap(true)
  bEquip:SetScript("OnClick", function() local st = cur(); if st then NS.equipMap(st.items, st.name) end end)
  bPlan:SetScript("OnClick", function()
    local st = cur(); if not st then return end
    local d = DB(); for k, v in pairs(st.items) do d.plan[k] = v end
    NS.say("your plan now has " .. st.name .. "'s items."); if NS.refreshAll then NS.refreshAll() end
  end)
  bDel:SetScript("OnClick", function() local list = sets(); if list[o.sel] then table.remove(list, o.sel); o.sel = math.max(1, o.sel - 1); o.draw() end end)
  -- the fold-out: items you own for the slot
  local menu = CreateFrame("Frame", nil, card)
  menu:SetFrameStrata("DIALOG"); menu:SetSize(280, 260); menu:EnableMouse(true); menu:Hide()
  do local bg = K.tex(menu, "BACKGROUND", C.card2); bg:SetAllPoints(); K.border(menu, C.line, 0.8) end
  local mlist, mbody = K.scroller(menu, 268, 248)
  mlist:SetPoint("TOPLEFT", 6, -6)
  o.menu, o.mrows = menu, {}
  function o.drawMenu(anchor)
    local keys = NS.ownedForSlot(o.pickFor)
    menu:ClearAllPoints(); menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    local y = 0
    for i, key in ipairs(keys) do
      local it = NS.I[key]
      local r = o.mrows[i]
      if not r then
        r = CreateFrame("Button", nil, mbody); r:SetSize(258, 24)
        r.hl = K.tex(r, "HIGHLIGHT", {1, 1, 1}, 0.08); r.hl:SetAllPoints()
        r.ic = r:CreateTexture(nil, "ARTWORK"); r.ic:SetSize(20, 20); r.ic:SetPoint("LEFT", 2, 0)
        r.n = K.text(r, 11, C.text); r.n:SetPoint("LEFT", 26, 0); r.n:SetWidth(228); r.n:SetWordWrap(false)
        o.mrows[i] = r
      end
      r:SetPoint("TOPLEFT", 0, -y); y = y + 26
      r.ic:SetTexture(K.iconOf(it.id))
      r.n:SetText(K.qhex(it.q) .. it.n .. "|r")
      r:SetScript("OnClick", function() local st = cur(); if st then st.items[o.pickFor] = key; if not st.icon then st.icon = it.id end end; menu:Hide(); o.draw() end)
      r:Show()
    end
    for i = #keys + 1, #o.mrows do o.mrows[i]:Hide() end
    mlist:SetContentHeight(math.max(y, 1))
    mlist:Top()
    if #keys == 0 then NS.say("you don't own anything for that slot in your bags or on you.") return end
    menu:Show()
  end
  card:HookScript("OnHide", function() menu:Hide() end)
  function o.draw()
    local list = sets()
    if o.sel > #list then o.sel = #list end
    for i, r in ipairs(o.rows) do
      local st = list[i]
      if st then r:SetLabel(st.name); r.ic:SetTexture(st.icon and K.iconOf(st.icon) or "Interface\\Icons\\INV_Misc_QuestionMark"); r:SetOn(i == o.sel); r:Show() else r:Hide() end
    end
    local st = cur()
    for _, w in ipairs({name, icon, bEquip, bPlan, bDel, sum}) do w:SetShown(st and true or false) end
    for _, b in ipairs(o.slots) do b:SetShown(st and true or false) end
    if not st then return end
    if not name:HasFocus() then name:SetText(st.name) end
    icon.t:SetTexture(st.icon and K.iconOf(st.icon) or "Interface\\Icons\\INV_Misc_QuestionMark")
    local have, total = 0, 0
    for _, b in ipairs(o.slots) do
      local key = st.items[b.k]
      local it = key and NS.I[key]
      b.t:SetTexture(it and K.iconOf(it.id) or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
      b.l:SetText(NS.SLOTBYKEY[b.k].n)
      if it then total = total + 1 end
    end
    local eq = NS.equippedKeys()
    for k, v in pairs(st.items) do if eq[k] == v then have = have + 1 end end
    sum:SetText(string.format("%d of %d slots filled; you're wearing %d of them. Equip swaps the rest in from your bags.", total, #NS.SLOTS, have))
  end
  X.mySetsDraw = o.draw
end
function NS.mySetsRefresh() if X.mySetsDraw then X.mySetsDraw() end end

-- ---------------------------------------------------------------- What's new
-- After an update, once per account: the newest CHANGELOG.md section (Data.lua's news, from build_addon_data.py), in a
-- box with a Got it button. /lab news shows it again. Seen versions are kept account-wide (BulwarkCheckDB.newsSeen).
-- (3.6.0) It follows the feature guide (Guide.lua) and has its own Don't show again (BulwarkCheckDB.newsNever): ticked,
-- it stops opening by itself after updates; /lab news, the guide's What's new button and Settings still open it.
function X.newsNever() return type(BulwarkCheckDB) == "table" and BulwarkCheckDB.newsNever and true or false end
function X.setNewsNever(v)
  if type(BulwarkCheckDB) ~= "table" then BulwarkCheckDB = {} end
  BulwarkCheckDB.newsNever = v and true or nil
  if X.newsFrame and X.newsFrame.never then X.newsFrame.never.Update() end
  if NS.ui and NS.ui.newsSetting then NS.ui.newsSetting() end
end
function X.showNews(force)
  local N = Bulwark_Data and Bulwark_Data.news
  if not (N and N.items and #N.items > 0) then return false end
  if type(BulwarkCheckDB) ~= "table" then BulwarkCheckDB = {} end
  if not force and (BulwarkCheckDB.newsNever or BulwarkCheckDB.newsSeen == N.version) then return false end
  local K = NS.kit
  local f = X.newsFrame
  if not f then
    f = CreateFrame("Frame", "LeonsAcademyNews", UIParent)
    f:SetSize(560, 460); f:SetPoint("CENTER", 0, 40); f:SetFrameStrata("DIALOG"); f:EnableMouse(true); f:SetMovable(true)
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
    if UISpecialFrames then table.insert(UISpecialFrames, "LeonsAcademyNews") end
    local C = K and K.C or {bg = {0.07, 0.04, 0.07}, text = {1, 1, 1}, mute = {0.7, 0.7, 0.7}, line = {0.96, 0.55, 0.73}, card = {0.1, 0.06, 0.09}}
    local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(C.bg[1], C.bg[2], C.bg[3], 0.97)
    if K then K.border(f, C.line, 0.7) end
    f.title = f:CreateFontString(nil, "OVERLAY"); f.title:SetFont((K and K.TITLEFONT) or STANDARD_TEXT_FONT, 22, ""); f.title:SetPoint("TOPLEFT", 18, -14)
    f.title:SetTextColor(C.text[1], C.text[2], C.text[3])
    f.sub = f:CreateFontString(nil, "OVERLAY"); f.sub:SetFont((K and K.FONT) or STANDARD_TEXT_FONT, 11, ""); f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 1, -4)
    f.sub:SetTextColor(C.mute[1], C.mute[2], C.mute[3])
    local sc, body
    if K then sc, body = K.scroller(f, 524, 340) else sc = CreateFrame("ScrollFrame", nil, f); sc:SetSize(524, 340); body = CreateFrame("Frame", nil, sc); body:SetSize(514, 1); sc:SetScrollChild(body) end
    sc:SetPoint("TOPLEFT", 18, -66)
    f.sc, f.body = sc, body
    f.text = body:CreateFontString(nil, "OVERLAY"); f.text:SetFont((K and K.FONT) or STANDARD_TEXT_FONT, 12, ""); f.text:SetPoint("TOPLEFT", 0, 0)
    f.text:SetWidth(500); f.text:SetJustifyH("LEFT"); f.text:SetWordWrap(true); f.text:SetSpacing(3)
    f.text:SetTextColor(C.text[1], C.text[2], C.text[3])
    local ok = K and K.button(f, "Got it", 110, 26, true) or CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    if not K then ok:SetSize(110, 26); ok:SetText("Got it") end
    ok:SetPoint("BOTTOMRIGHT", -16, 14)
    ok:SetScript("OnClick", function() f:Hide() end)
    f.ok = ok
    -- the feature guide (Guide.lua): every feature, page by page
    local gd = K and K.button(f, "Feature guide", 120, 26) or CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    if not K then gd:SetSize(120, 26); gd:SetText("Feature guide") end
    gd:SetPoint("RIGHT", ok, "LEFT", -8, 0)
    gd:SetScript("OnClick", function() f:Hide(); if NS.guide then NS.guide.show(true) end end)
    f.guideBtn = gd
    -- (3.6.0) Don't show again: What's new stops opening by itself after updates (account-wide)
    local cb = CreateFrame("Button", nil, f)
    cb:SetSize(200, 22); cb:SetPoint("BOTTOMLEFT", 18, 16)
    cb.box = CreateFrame("Frame", nil, cb); cb.box:SetSize(16, 16); cb.box:SetPoint("LEFT")
    local c2 = C.card2 or C.card or C.bg
    local cbg = cb.box:CreateTexture(nil, "BACKGROUND"); cbg:SetAllPoints(); cbg:SetColorTexture(c2[1], c2[2], c2[3], 1)
    if K then K.border(cb.box, C.line, 0.6) end
    cb.fill = cb.box:CreateTexture(nil, "ARTWORK"); cb.fill:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
    cb.fill:SetPoint("TOPLEFT", 3, -3); cb.fill:SetPoint("BOTTOMRIGHT", -3, 3)
    cb.t = cb:CreateFontString(nil, "OVERLAY"); cb.t:SetFont((K and K.FONT) or STANDARD_TEXT_FONT, 12, ""); cb.t:SetPoint("LEFT", 24, 0)
    cb.t:SetTextColor(C.text[1], C.text[2], C.text[3]); cb.t:SetText("Don't show again")
    cb.Update = function() cb.fill:SetShown(X.newsNever()) end
    cb:SetScript("OnClick", function() X.setNewsNever(not X.newsNever()) end)
    f.never = cb
    f:SetScript("OnHide", function()
      if type(BulwarkCheckDB) == "table" and Bulwark_Data.news then BulwarkCheckDB.newsSeen = Bulwark_Data.news.version end
    end)
    X.newsFrame = f
  end
  f.title:SetText("What's new in Leon's Academy " .. N.version)
  f.sub:SetText("Opens after an update, after the feature guide. /lab news shows it again.")
  f.never.Update()
  local parts = {}
  for _, it in ipairs(N.items) do table.insert(parts, "|cfff48cba•|r  " .. it) end
  f.text:SetText(table.concat(parts, "\n\n"))
  local h = (f.text.GetStringHeight and f.text:GetStringHeight()) or 600
  f.body:SetHeight(math.max(1, h + 10))
  if f.sc.SetContentHeight then f.sc:SetContentHeight(h + 10); f.sc:Top() end
  f:Show()
  return true
end
local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function()
  -- (3.6.0) the feature guide (Guide.lua) first, then What's new, once after an update
  if C_Timer and C_Timer.After then C_Timer.After(6, function() pcall(NS.guide and NS.guide.afterUpdate or X.showNews, false) end) end
end)

-- ---------------------------------------------------------------- the game's addon menu (by the minimap)
-- The TOC's AddonCompartmentFunc: a click opens or closes the window; hovering says what it is.
function LeonsAcademy_OnCompartmentClick()
  if NS.ui and NS.ui.toggle then NS.ui.toggle() end
end
function LeonsAcademy_OnCompartmentEnter(_, button)
  if not GameTooltip then return end
  GameTooltip:SetOwner(button or UIParent, "ANCHOR_LEFT")
  GameTooltip:SetText("Leon's Academy")
  GameTooltip:AddLine("Theorycrafting in game. Click to open (/lab).", 1, 1, 1, true)
  GameTooltip:Show()
end
function LeonsAcademy_OnCompartmentLeave() if GameTooltip then GameTooltip:Hide() end end

-- ---------------------------------------------------------------- search
-- One box in the window's header for everything: items (every one in the data, by name), the pages, every goal,
-- dungeons and raids, and their bosses. Up to 8 matches, best first (a name that starts with what you typed, then
-- rankable gear before greens, then higher quality). Enter or a click goes there: an item opens its slot on Character
-- (Shift-click links it in chat), a goal picks it (or shows it on Stat weights), a dungeon or boss opens it.
local function lower(s) return (s or ""):lower() end
-- (3.8.1) goals are read fresh on every search, so your own sets (New weights, Copy, Import) are found as soon as you
-- make them, under their new name after a rename, and not after you delete them; the rest is built once
local function goalEntries()
  local out = {}
  for g, G in pairs(NS.D and NS.D.goals or {}) do table.insert(out, {kind = "goal", n = G.name, key = g, q = 5, low = lower(G.name)}) end
  return out
end
function X.searchIndex()
  local idx = X.index
  if not idx then
    idx = {}
    for _, p in ipairs(NS.pageList or {}) do table.insert(idx, {kind = "page", n = p[2], key = p[1], q = 6}) end
    for _, d in ipairs(NS.D and NS.D.dungeons or {}) do
      table.insert(idx, {kind = "dungeon", n = d.n, key = d.n, q = 5})
      for _, b in ipairs(d.b or {}) do table.insert(idx, {kind = "boss", n = b.n, key = d.n, sub = d.n, q = 4}) end
    end
    local seenName = {}
    for key, it in pairs(NS.I or {}) do
      local nm = it.n
      -- one entry per name and level (random suffixes are separate names already)
      local sig = nm .. "/" .. (it.l or 0)
      if not seenName[sig] then seenName[sig] = true; table.insert(idx, {kind = "item", n = nm, key = key, q = it.q or 1, nr = it.nr}) end
    end
    for _, e in ipairs(idx) do e.low = lower(e.n) end
    X.index = idx
  end
  return idx, goalEntries()
end
function X.search(q, max)
  q = lower(q):gsub("^%s+", ""):gsub("%s+$", "")
  if #q < 2 then return {} end
  local out = {}
  local idx, goals = X.searchIndex()
  local function each(e)
    local at = e.low:find(q, 1, true)
    if at then
      local rank = (at == 1 and 0 or 1) * 10 + ((e.kind ~= "item") and 0 or (e.nr and 2 or 1)) * 3 - (e.q or 1) * 0.1
      table.insert(out, {e = e, r = rank})
    end
  end
  for _, e in ipairs(idx) do each(e) end
  for _, e in ipairs(goals) do each(e) end
  table.sort(out, function(a, b) if a.r ~= b.r then return a.r < b.r end return a.e.n < b.e.n end)
  local res = {}
  for i = 1, math.min(max or 8, #out) do res[i] = out[i].e end
  return res
end
function X.go(e)
  local ui = NS.ui
  if not (e and ui) then return end
  if e.kind == "page" then ui.open(e.key)
  elseif e.kind == "goal" then
    local inSpec = false
    for _, x in ipairs(select(2, NS.W.current()) or {}) do if x[1] == e.key then inSpec = true end end
    if inSpec then NS.W.pick(e.key); ui.open("char")
    else ui.open("weights"); if NS.weightsPage and NS.weightsPage.select then NS.weightsPage.select(e.key) end end
  elseif e.kind == "dungeon" or e.kind == "boss" then
    ui.open("dungeons")
    local P = ui.page and ui.page("dungeons")
    if P and P.select then P.select(e.key) end
  elseif e.kind == "item" then
    local it = NS.I[e.key]
    if IsShiftKeyDown and IsShiftKeyDown() and ChatEdit_InsertLink and it then
      local _, link = GetItemInfo and GetItemInfo(it.id)
      if link then ChatEdit_InsertLink(link) return end
    end
    local slot = it and (it.s == "finger" and "finger1" or it.s == "trinket" and "trinket1" or it.s)
    ui.suggest(slot)
    X.lastItem = e.key
  end
end
local KIND = {page = "Page", goal = "Goal", dungeon = "Dungeon", boss = "Boss", item = "Item"}
function NS.buildSearch(head, anchor, K)
  local C = K.C
  local box = CreateFrame("EditBox", nil, head)
  box:SetSize(200, 24)
  -- at the left, beside the title (2.9.15)
  box:SetPoint("LEFT", anchor, "RIGHT", 28, 0)
  box:SetFont(K.FONT, 12, ""); box:SetAutoFocus(false); box:SetTextInsets(24, 6, 0, 0)
  box:SetTextColor(C.text[1], C.text[2], C.text[3])
  local bg = K.tex(box, "BACKGROUND", C.card2); bg:SetAllPoints(); K.border(box, C.line, 0.4)
  local glass = box:CreateTexture(nil, "OVERLAY"); glass:SetSize(14, 14); glass:SetPoint("LEFT", 6, 0)
  glass:SetTexture("Interface\\Common\\UI-Searchbox-Icon"); glass:SetVertexColor(0.8, 0.8, 0.8)
  local hint = K.text(box, 11, C.mute); hint:SetPoint("LEFT", 24, 0); hint:SetText("Search items, goals, dungeons...")
  local list = CreateFrame("Frame", nil, box)
  list:SetFrameStrata("DIALOG"); list:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 0, -2); list:SetSize(340, 8 * 26 + 8); list:Hide()
  local lbg = K.tex(list, "BACKGROUND", C.card2); lbg:SetAllPoints(); K.border(list, C.line, 0.8)
  local rows = {}
  for i = 1, 8 do
    local r = CreateFrame("Button", nil, list); r:SetSize(332, 24); r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * 26)
    r.hl = K.tex(r, "HIGHLIGHT", {1, 1, 1}, 0.08); r.hl:SetAllPoints()
    r.on = K.tex(r, "BACKGROUND", C.line, 0.25); r.on:SetAllPoints(); r.on:Hide()
    r.ic = r:CreateTexture(nil, "ARTWORK"); r.ic:SetSize(20, 20); r.ic:SetPoint("LEFT", 2, 0); r.ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.n = K.text(r, 12, C.text); r.n:SetPoint("LEFT", 28, 0); r.n:SetWidth(230); r.n:SetWordWrap(false)
    r.k = K.text(r, 10, C.mute); r.k:SetPoint("RIGHT", -4, 0); r.k:SetJustifyH("RIGHT")
    r:SetScript("OnClick", function(self) box:ClearFocus(); list:Hide(); X.go(self.e) end)
    rows[i] = r
  end
  local found, at = {}, 1
  local function draw()
    for i, r in ipairs(rows) do
      local e = found[i]
      if e then
        r.e = e
        local it = e.kind == "item" and NS.I[e.key]
        r.ic:SetTexture(it and K.iconOf(it.id) or (e.kind == "dungeon" or e.kind == "boss") and "Interface\\Icons\\INV_Misc_Bone_HumanSkull_01" or e.kind == "goal" and "Interface\\Icons\\INV_Misc_Note_01" or "Interface\\Icons\\INV_Misc_Book_09")
        r.n:SetText(it and (K.qhex(it.q) .. e.n .. "|r") or e.n)
        r.k:SetText(e.sub and (KIND[e.kind] .. ", " .. e.sub) or KIND[e.kind])
        r.on:SetShown(i == at)
        r:Show()
      else r:Hide() end
    end
    list:SetHeight(math.max(1, #found) * 26 + 8)
    list:SetShown(#found > 0 and box:HasFocus())
  end
  box:SetScript("OnTextChanged", function(self) hint:SetShown(self:GetText() == ""); found = X.search(self:GetText(), 8); at = 1; draw() end)
  box:SetScript("OnEditFocusGained", function() draw() end)
  box:SetScript("OnEditFocusLost", function() if C_Timer and C_Timer.After then C_Timer.After(0.2, function() list:Hide() end) else list:Hide() end end)
  box:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus(); list:Hide() end)
  box:SetScript("OnEnterPressed", function(self) local e = found[at]; self:ClearFocus(); list:Hide(); if e then X.go(e) end end)
  box:SetScript("OnArrowPressed", function(_, key) if key == "DOWN" then at = math.min(#found, at + 1) elseif key == "UP" then at = math.max(1, at - 1) end; draw() end)
  if box.SetAltArrowKeyMode then box:SetAltArrowKeyMode(false) end
  X.searchBox = box
  return box
end

-- ---------------------------------------------------------------- Gold (2.9.77)
-- Every character's gold (account-wide, BulwarkCheckDB.gold), this session's earnings and spending with gold per hour,
-- and a daily log per character split by where the money came from or went: loot, quests, vendors, the auction house,
-- mail, trainers, flights, trades. The source is the window open when the money moved (or closed less than 2 s ago).
-- Tools, Gold (/lab gold) shows it; the dungeon tracker (Dungeons.lua) reads X.gold.money for a run's gold.
local GT = {sess = {i = 0, o = 0}, open = {}, shut = {}}
X.gold = GT
GT.SOURCES = {{"loot", "Loot"}, {"quest", "Quests"}, {"vendor", "Vendors and repairs"}, {"ah", "Auction house"},
  {"mail", "Mail"}, {"trainer", "Trainers"}, {"taxi", "Flights"}, {"trade", "Trades"}, {"other", "Other"}}
local SRCEV = {LOOT_OPENED = {"loot", true}, LOOT_CLOSED = {"loot"}, QUEST_COMPLETE = {"quest", true}, QUEST_FINISHED = {"quest"},
  MERCHANT_SHOW = {"vendor", true}, MERCHANT_CLOSED = {"vendor"}, AUCTION_HOUSE_SHOW = {"ah", true}, AUCTION_HOUSE_CLOSED = {"ah"},
  MAIL_SHOW = {"mail", true}, MAIL_CLOSED = {"mail"}, TRAINER_SHOW = {"trainer", true}, TRAINER_CLOSED = {"trainer"},
  TAXIMAP_OPENED = {"taxi", true}, TAXIMAP_CLOSED = {"taxi"}, TRADE_SHOW = {"trade", true}, TRADE_CLOSED = {"trade"}}
-- (2.25.0) all time: per character, every coin in and out by source since the log began (g.all[id] = {i, o, s, from}).
-- The daily log keeps 60 days; all time keeps adding up. The first time it runs, it starts from the daily log as it
-- stands (its oldest day is `from`), so nothing before the log is made up.
local function seedAll(g)
  for id, days in pairs(g.days) do
    if not g.all[id] then
      local a = {i = 0, o = 0, s = {}}
      for dk, e in pairs(days) do
        a.i, a.o = a.i + (e.i or 0), a.o + (e.o or 0)
        for src, x in pairs(e.s or {}) do
          local y = a.s[src] or {0, 0}; a.s[src] = y
          y[1], y[2] = y[1] + (x[1] or 0), y[2] + (x[2] or 0)
        end
        if not a.from or dk < a.from then a.from = dk end
      end
      g.all[id] = a
    end
  end
  g.allv = 1
end
local function acct()
  if type(BulwarkCheckDB) ~= "table" then BulwarkCheckDB = {} end
  local g = BulwarkCheckDB.gold
  if type(g) ~= "table" then g = {chars = {}, days = {}}; BulwarkCheckDB.gold = g end
  g.chars, g.days, g.all = g.chars or {}, g.days or {}, g.all or {}
  if g.allv ~= 1 then seedAll(g) end
  return g
end
GT.acct = acct
local function now() return (time and time()) or os.time() end
local function day(t) return ((date or os.date)("%Y-%m-%d", t or now())) end
GT.day = day
function GT.me()
  local n = UnitName and UnitName("player") or "?"
  local r = GetRealmName and GetRealmName() or ""
  return n .. "-" .. r, n, r
end
function GT.money() return GetMoney and GetMoney() or 0 end
-- the source of a change of money: the window open now, or the one closed last (within 2 s)
function GT.source()
  for _, s in ipairs(GT.SOURCES) do if GT.open[s[1]] then return s[1] end end
  local best, at = "other", 0
  local t = GetTime and GetTime() or 0
  for k, w in pairs(GT.shut) do if t >= w and t - w <= 2 and w > at then best, at = k, w end end
  return best
end
-- the character's own row, kept up to date
function GT.touch()
  local g = acct()
  local id, n, r = GT.me()
  local c = g.chars[id] or {}
  g.chars[id] = c
  c.n, c.r, c.money, c.seen = n, r, GT.money(), now()
  c.class = select(2, UnitClass and UnitClass("player")) or c.class
  c.level = UnitLevel and UnitLevel("player") or c.level
  c.faction = UnitFactionGroup and UnitFactionGroup("player") or c.faction
  return c
end
-- a change of money: session totals and today's line for its source; trims days older than 60
function GT.moved(d, src)
  if d == 0 then return end
  src = src or GT.source()
  local s = GT.sess
  if d > 0 then s.i = s.i + d else s.o = s.o - d end
  local g = acct()
  local id = GT.me()
  local mine = g.days[id] or {}
  g.days[id] = mine
  local k = day()
  local e = mine[k] or {i = 0, o = 0, s = {}}
  mine[k] = e
  local x = e.s[src] or {0, 0}
  e.s[src] = x
  if d > 0 then e.i = e.i + d; x[1] = x[1] + d else e.o = e.o - d; x[2] = x[2] - d end
  local a = g.all[id] or {i = 0, o = 0, s = {}, from = k}
  g.all[id] = a
  local y = a.s[src] or {0, 0}
  a.s[src] = y
  if d > 0 then a.i = a.i + d; y[1] = y[1] + d else a.o = a.o - d; y[2] = y[2] - d end
  local cut = day(now() - 60 * 86400)
  for dk in pairs(mine) do if dk < cut then mine[dk] = nil end end
  if GT.onMoved then pcall(GT.onMoved, d, src) end
end
-- totals over the last n days (1 = today; "y" = yesterday only; "all" = all time, with `from` its first day) for one
-- character id or all (nil)
function GT.period(n, id)
  local g = acct()
  local out = {i = 0, o = 0, s = {}}
  if n == "all" then
    for cid, a in pairs(g.all) do
      if not id or cid == id then
        out.i, out.o = out.i + (a.i or 0), out.o + (a.o or 0)
        for src, x in pairs(a.s or {}) do
          local y = out.s[src] or {0, 0}; out.s[src] = y
          y[1], y[2] = y[1] + x[1], y[2] + x[2]
        end
        if a.from and (not out.from or a.from < out.from) then out.from = a.from end
      end
    end
    return out
  end
  local first, last
  if n == "y" then first = day(now() - 86400); last = first else first = day(now() - (n - 1) * 86400); last = day() end
  for cid, days in pairs(g.days) do
    if not id or cid == id then
      for dk, e in pairs(days) do
        if dk >= first and dk <= last then
          out.i, out.o = out.i + (e.i or 0), out.o + (e.o or 0)
          for src, x in pairs(e.s or {}) do
            local y = out.s[src] or {0, 0}; out.s[src] = y
            y[1], y[2] = y[1] + x[1], y[2] + x[2]
          end
        end
      end
    end
  end
  return out
end
-- coins as text: 12g 34s 56c, each in its colour; sign for a change
function GT.coins(c, signed)
  c = math.floor((c or 0) + 0.5)
  local neg = c < 0
  c = math.abs(c)
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local parts = {}
  if g > 0 then table.insert(parts, (BreakUpLargeNumbers and BreakUpLargeNumbers(g) or tostring(g)) .. "|cffffd35ag|r") end
  if s > 0 or g > 0 then table.insert(parts, s .. "|cffc7c7cfs|r") end
  table.insert(parts, k .. "|cffeda55fc|r")
  local txt = table.concat(parts, " ")
  if signed then txt = (neg and "|cffff6b7f-|r" or (c > 0 and "|cff4fe0a0+|r" or "")) .. txt end
  return txt
end
-- per hour since login
function GT.perHour()
  local t = (GetTime and GetTime() or 0) - (GT.t0 or 0)
  if t < 60 then return nil end
  return (GT.sess.i - GT.sess.o) / t * 3600, t
end
function GT.forget(id)
  local g = acct()
  g.chars[id], g.days[id], g.all[id] = nil, nil, nil
end
-- (2.25.0) mail money you take: the money in the mail (read as you take it) and whether the Auction House sent it (a
-- sale, or your bid back when outbid). When that money reaches your bags it counts as Auction house, not Mail: auction
-- income counts the day it arrives, never at its listing price.
GT.mailq = {}
function GT.mailIsAH(i)
  if GetInboxInvoiceInfo and GetInboxInvoiceInfo(i) then return true end
  local sender = GetInboxHeaderInfo and select(3, GetInboxHeaderInfo(i))
  if type(sender) ~= "string" then return false end
  local ah = BUTTON_LAG_AUCTIONHOUSE
  return (type(ah) == "string" and sender == ah) or sender:lower():find("auction", 1, true) ~= nil
end
function GT.mailTook(i)
  if not GetInboxHeaderInfo or not i then return end
  local _, _, _, _, money, cod = GetInboxHeaderInfo(i)
  if type(money) ~= "number" or money <= 0 or (cod or 0) > 0 then return end
  local t = GetTime and GetTime() or 0
  for _, e in ipairs(GT.mailq) do if e.i == i and e.m == money and t - e.t < 2 then return end end
  table.insert(GT.mailq, {i = i, m = money, ah = GT.mailIsAH(i), t = t})
end
-- money in with mail waiting to arrive: each taken mail's money by its sender, the rest by the usual source
function GT.fromMail(d)
  local q, t = GT.mailq, GetTime and GetTime() or 0
  for j = #q, 1, -1 do if t - q[j].t > 10 then table.remove(q, j) end end
  local rest = d
  while q[1] and q[1].m <= rest do
    local e = table.remove(q, 1)
    GT.moved(e.m, e.ah and "ah" or "mail")
    rest = rest - e.m
  end
  if rest > 0 then GT.moved(rest) end
end
function GT.event(event)
  local e = SRCEV[event]
  if e then
    if e[2] then GT.open[e[1]] = true else GT.open[e[1]] = nil; GT.shut[e[1]] = GetTime and GetTime() or 0 end
    return
  end
  if event == "PLAYER_MONEY" then
    local m = GT.money()
    if GT.last then
      local d = m - GT.last
      if d > 0 and GT.mailq[1] then GT.fromMail(d) else GT.moved(d) end
    end
    GT.last = m
    GT.touch()
    if GT.page and GT.page:IsShown() then pcall(GT.page.Refresh, GT.page) end
  elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
    if not GT.t0 then GT.t0 = GetTime and GetTime() or 0 end
    GT.last = GT.money()
    GT.touch()
  elseif event == "PLAYER_LOGOUT" then
    GT.touch()
  end
end
do
  local gev = CreateFrame("Frame")
  for e in pairs(SRCEV) do pcall(gev.RegisterEvent, gev, e) end
  for _, e in ipairs({"PLAYER_MONEY", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT"}) do pcall(gev.RegisterEvent, gev, e) end
  gev:SetScript("OnEvent", function(_, event) local ok, err = pcall(GT.event, event); if not ok and NS.report then NS.report("gold", err) end end)
  GT.frame = gev
  if hooksecurefunc then
    for _, fn in ipairs({"TakeInboxMoney", "AutoLootMailItem"}) do
      if type(_G[fn]) == "function" then hooksecurefunc(fn, function(i) pcall(GT.mailTook, i) end) end
    end
  end
end

-- the Gold page (Tools): your characters, this session, the last days and where the money went
function NS.makeGoldPage(K, P, W0, H0)
  local C, text, card, label, button = K.C, K.text, K.card, K.label, K.button
  local CW = math.floor((W0 - 12) / 2)
  local cfg = function() return NS.DB().cfg end
  -- left top: totals and this session
  local top = card(P, CW, 148, C.card)
  top:SetPoint("TOPLEFT")
  local lt = label(top, "Gold"); lt:SetPoint("TOPLEFT", 14, -10)
  local big = text(top, 22, C.text); big:SetPoint("TOPLEFT", 14, -28) -- (3.10.1) body font, as the gold tracker's total
  local sub = text(top, 11, C.mute); sub:SetPoint("TOPLEFT", 14, -58); sub:SetWidth(CW - 28); sub:SetJustifyH("LEFT")
  local ls = label(top, "This session"); ls:SetPoint("TOPLEFT", 14, -84)
  local sess = text(top, 12, C.text); sess:SetPoint("TOPLEFT", 14, -100); sess:SetWidth(CW - 28); sess:SetJustifyH("LEFT")
  local sess2 = text(top, 11, C.mute); sess2:SetPoint("TOPLEFT", 14, -120); sess2:SetWidth(CW - 28); sess2:SetJustifyH("LEFT")
  -- (2.15.0) the gold tracker: pop it out (or back in)
  local bGT = button(top, "Pop out tracker", 116, 20)
  bGT.t:SetFont(K.FONT, 10, "")
  bGT:SetPoint("TOPRIGHT", -12, -8)
  bGT:SetScript("OnClick", function() if X.gtrack then X.gtrack.toggle() end end)
  bGT:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Gold tracker")
    GameTooltip:AddLine("This farming session in detail, in a small window you can move: coin, quest gold, your loot by quality at vendor and auction prices, gold an hour and your best loot.", 1, 1, 1, true)
    if X.gtrack then GameTooltip:AddLine(X.gtrack.keyHint("gold") .. " /lab gt works too.", 0.31, 0.88, 0.63, true) end
    GameTooltip:Show()
  end)
  bGT:SetScript("OnLeave", K.hideTip)
  P.gtBtn = bGT
  -- left bottom: periods, with this character or all of them
  local per = card(P, CW, H0 - 156, C.card)
  per:SetPoint("TOPLEFT", 0, -156)
  local lp = label(per, "Earned and spent"); lp:SetPoint("TOPLEFT", 14, -10)
  local bAll = button(per, "This character", 110, 20)
  bAll.t:SetFont(K.FONT, 10, "")
  bAll:SetPoint("TOPRIGHT", -12, -8)
  bAll:SetScript("OnClick", function() cfg().goldAll = not cfg().goldAll or nil; P:Refresh() end)
  local PER = {{1, "Today"}, {"y", "Yesterday"}, {7, "Last 7 days"}, {30, "Last 30 days"}, {"all", "All time"}}
  local pRows = {}
  for i, p in ipairs(PER) do
    local b = CreateFrame("Button", nil, per)
    b:SetSize(CW - 16, 22); b:SetPoint("TOPLEFT", 8, -36 - (i - 1) * 24)
    b.sel = K.tex(b, "BACKGROUND", C.line, 0.14); b.sel:SetAllPoints(); b.sel:Hide()
    local hl = K.tex(b, "HIGHLIGHT", {1, 1, 1}, 0.05); hl:SetAllPoints()
    b.n = text(b, 12, C.text); b.n:SetPoint("LEFT", 6, 0); b.n:SetText(p[2])
    b.v = text(b, 11, C.text); b.v:SetPoint("RIGHT", -6, 0); b.v:SetJustifyH("RIGHT")
    b:SetScript("OnClick", function() cfg().goldPer = i; P:Refresh() end)
    if p[1] == "all" then
      b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("All time")
        GameTooltip:AddLine("Every coin that came into or left your bags" .. (self.from and (" since " .. self.from .. ", the day the log began") or "") .. ". Auction house sales count when their money comes in the mail.", 1, 1, 1, true)
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", K.hideTip)
    end
    pRows[i] = b
  end
  local ld = label(per, "Where it came from and went"); ld:SetPoint("TOPLEFT", 14, -166)
  P.goldHdr = ld
  local srcRows = {}
  for i = 1, #GT.SOURCES do
    local r = CreateFrame("Frame", nil, per)
    r:SetSize(CW - 16, 20); r:SetPoint("TOPLEFT", 8, -184 - (i - 1) * 21)
    r.n = text(r, 11, C.text); r.n:SetPoint("LEFT", 6, 0)
    r.v = text(r, 11, C.text); r.v:SetPoint("RIGHT", -6, 0); r.v:SetJustifyH("RIGHT")
    srcRows[i] = r
  end
  -- right: every character, richest first, grouped by realm
  local RX = CW + 12
  local right = card(P, W0 - RX, H0, C.card)
  right:SetPoint("TOPLEFT", RX, 0)
  -- (3.1.0) two tabs: Characters and History (the gold tracker's sessions, with Clear history)
  local st = {}
  P.goldState = st
  local tabs = {}
  for i, tb in ipairs({{"chars", "Characters"}, {"hist", "History"}}) do
    local b = button(right, tb[2], 84, 20)
    b.t:SetFont(K.FONT, 10, "")
    b:SetPoint("TOPLEFT", 10 + (i - 1) * 88, -8)
    b:SetScript("OnClick", function() cfg().goldTab = tb[1] ~= "chars" and tb[1] or nil; st.armed = nil; P:Refresh() end)
    b.key = tb[1]
    tabs[i] = b
  end
  P.tabs = tabs
  local bClear = button(right, "Clear history", 96, 20)
  bClear.t:SetFont(K.FONT, 10, "")
  bClear:SetPoint("TOPRIGHT", -12, -8)
  bClear:SetScript("OnClick", function()
    local t = GetTime and GetTime() or 0
    if st.armed and t - st.armed <= 4 and t >= st.armed then
      if X.gtrack then X.gtrack.clearHist() end
      st.armed = nil
    else st.armed = t end
    P:Refresh()
  end)
  bClear:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Clear history")
    GameTooltip:AddLine("Removes every past session of this character. The session running now stays. Click twice.", 1, 1, 1, true); GameTooltip:Show()
  end)
  bClear:SetScript("OnLeave", K.hideTip)
  P.clearBtn = bClear
  local list = K.scroller(right, W0 - RX - 12, H0 - 36)
  list:SetPoint("TOPLEFT", 6, -34)
  local IW = W0 - RX - 22
  local rows, armed = {}, nil
  local hrows = {}
  P.histRows = hrows
  -- a session row: where, how long, when and the total; cash, loot and gold an hour under it
  local function hrow(i)
    local r = hrows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, list.child)
    r:SetSize(IW, 40)
    r:EnableMouse(true)
    r.hl = K.tex(r, "BACKGROUND", {1, 1, 1}, 0.03); r.hl:SetAllPoints(); r.hl:Hide()
    r.n = text(r, 12, C.text); r.n:SetPoint("TOPLEFT", 8, -4); r.n:SetWidth(IW * 0.62); r.n:SetJustifyH("LEFT"); r.n:SetWordWrap(false)
    r.v = text(r, 12, C.text); r.v:SetPoint("TOPRIGHT", -8, -4); r.v:SetJustifyH("RIGHT")
    r.s = text(r, 10, C.mute); r.s:SetPoint("TOPLEFT", 8, -22); r.s:SetWidth(IW * 0.7); r.s:SetJustifyH("LEFT"); r.s:SetWordWrap(false)
    r.p = text(r, 10, C.mute); r.p:SetPoint("TOPRIGHT", -8, -22); r.p:SetJustifyH("RIGHT")
    r.ln = K.tex(r, "BORDER", C.line, 0.18); r.ln:SetPoint("BOTTOMLEFT", 6, 0); r.ln:SetPoint("BOTTOMRIGHT", -6, 0); r.ln:SetHeight(1)
    r:SetScript("OnEnter", function(self)
      local h = self.h
      if not h then return end
      self.hl:Show()
      local _, loot = X.gtrack.split(h)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText((h.zone or "Session") .. (self.now and "  |cff4fe0a0now|r" or ""))
      local function line(l, v) GameTooltip:AddDoubleLine(l, GT.coins(v), 1, 1, 1, 1, 1, 1) end
      line("Cash: coin and shares", h.coin or 0)
      line("Cash: quest gold", h.quest or 0)
      line("Loot, estimated (" .. (h.n or 0) .. ")", h.items or loot)
      line("Total", X.gtrack.histTotal(h))
      if (h.secs or 0) >= 60 then line("Gold an hour", X.gtrack.histTotal(h) / h.secs * 3600) end
      if (h.xp or 0) > 0 then GameTooltip:AddDoubleLine("XP", tostring(h.xp), 1, 1, 1, 1, 1, 1) end
      if h.best then GameTooltip:AddDoubleLine("Best loot: " .. tostring(h.best), GT.coins(h.bestV or 0), 1, 1, 1, 1, 1, 1) end
      GameTooltip:AddLine(h.mode == "vendor" and "Loot valued at a vendor." or "Loot valued at your auction scan where it had a price above the vendor's, and at a vendor otherwise.", 0.72, 0.68, 0.70, true)
      GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function(self) self.hl:Hide(); K.hideTip() end)
    hrows[i] = r
    return r
  end
  local function row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Frame", nil, list.child)
    r:SetSize(IW, 22)
    r.n = text(r, 12, C.text); r.n:SetPoint("LEFT", 8, 0); r.n:SetWidth(IW * 0.5); r.n:SetJustifyH("LEFT"); r.n:SetWordWrap(false)
    r.v = text(r, 12, C.text); r.v:SetPoint("RIGHT", -64, 0); r.v:SetJustifyH("RIGHT")
    r.x = button(r, "Forget", 54, 18)
    r.x.t:SetFont(K.FONT, 9, "")
    r.x:SetPoint("RIGHT", -4, 0)
    r.x:SetScript("OnClick", function(self)
      if not self.id then return end
      if armed == self.id then GT.forget(self.id); armed = nil else armed = self.id end
      P:Refresh()
    end)
    r.x:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Forget this character")
      GameTooltip:AddLine("For a character you deleted or moved. Click twice. It comes back when you log in on it.", 1, 1, 1, true); GameTooltip:Show()
    end)
    r.x:SetScript("OnLeave", K.hideTip)
    r.h = text(r, 11, C.gold); r.h:SetPoint("LEFT", 4, 0)
    rows[i] = r
    return r
  end
  function P:Refresh()
    local g = acct()
    local id, _, realm = GT.me()
    local c = GT.touch()
    local realmTotal, all, n = 0, 0, 0
    for _, x in pairs(g.chars) do
      all = all + (x.money or 0); n = n + 1
      if x.r == realm then realmTotal = realmTotal + (x.money or 0) end
    end
    big:SetText(GT.coins(c.money))
    sub:SetText(string.format("%s on %s  ·  %s on all %d characters", GT.coins(realmTotal), realm ~= "" and realm or "this realm", GT.coins(all), n))
    local ph, secs = GT.perHour()
    sess:SetText(string.format("Earned %s   Spent %s   Net %s", GT.coins(GT.sess.i), GT.coins(GT.sess.o), GT.coins(GT.sess.i - GT.sess.o, true)))
    sess2:SetText(ph and string.format("%s an hour over %d min played", GT.coins(ph, true), math.floor(secs / 60)) or "Gold an hour shows after a minute.")
    bGT.t:SetText(cfg().goldTracker and "Pop in tracker" or "Pop out tracker")
    local who = (not cfg().goldAll) and id or nil
    bAll.t:SetText(who and "This character" or "All characters")
    local pick = cfg().goldPer or 1
    for i, p in ipairs(PER) do
      local t = GT.period(p[1], who)
      pRows[i].v:SetText(GT.coins(t.i) .. "|cffaaaaaa in  ·  |r" .. GT.coins(t.o) .. "|cffaaaaaa out  ·  |r" .. GT.coins(t.i - t.o, true))
      pRows[i].sel:SetShown(i == pick)
      pRows[i].from = t.from
    end
    local t = GT.period(PER[pick][1], who)
    ld:SetText(string.upper("Where it came from and went  ·  " .. PER[pick][2] .. (t.from and ("  since " .. t.from) or "")))
    for i, s in ipairs(GT.SOURCES) do
      local x = t.s[s[1]] or {0, 0}
      srcRows[i].n:SetText(s[2])
      srcRows[i].v:SetText((x[1] > 0 and GT.coins(x[1], true) or "|cffaaaaaa0|r") .. "|cffaaaaaa  ·  |r" .. (x[2] > 0 and ("|cffff6b7f-|r" .. GT.coins(x[2])) or "|cffaaaaaa0|r"))
    end
    -- characters: by realm, richest first
    local byRealm, realms = {}, {}
    for cid, x in pairs(g.chars) do
      local rr = x.r or ""
      if not byRealm[rr] then byRealm[rr] = {}; table.insert(realms, rr) end
      table.insert(byRealm[rr], {id = cid, x = x})
    end
    table.sort(realms, function(a, b) if (a == realm) ~= (b == realm) then return a == realm end return a < b end)
    local i, y = 0, 0
    for _, rr in ipairs(realms) do
      local l = byRealm[rr]
      table.sort(l, function(a, b) return (a.x.money or 0) > (b.x.money or 0) end)
      local sum = 0
      for _, e in ipairs(l) do sum = sum + (e.x.money or 0) end
      i = i + 1
      local h = row(i); h:Show(); h:ClearAllPoints(); h:SetPoint("TOPLEFT", 0, -y)
      h.n:SetText(""); h.x:Hide(); h.h:SetText((rr ~= "" and rr or "Realm") .. "|cffaaaaaa  ·  " .. #l .. " characters|r"); h.v:SetText(GT.coins(sum))
      y = y + 24
      for _, e in ipairs(l) do
        i = i + 1
        local r = row(i); r:Show(); r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
        local hex = e.x.class and X.CLASSHEX[e.x.class] or "ffffff"
        local ago = e.id == id and "|cff4fe0a0playing|r" or (e.x.seen and ("|cffaaaaaa" .. X.ago(e.x.seen) .. "|r") or "")
        r.h:SetText("")
        r.n:SetText("   |cff" .. hex .. (e.x.n or e.id) .. "|r" .. (e.x.level and ("|cffaaaaaa " .. e.x.level .. "|r") or "") .. "  " .. ago)
        r.v:SetText(GT.coins(e.x.money))
        r.x.id = e.id
        r.x:SetShown(e.id ~= id)
        r.x.t:SetText(armed == e.id and "Sure?" or "Forget")
        y = y + 22
      end
      y = y + 6
    end
    for j = i + 1, #rows do rows[j]:Hide() end
    list.child:SetHeight(math.max(1, y))
    P:History()
  end
  -- (3.1.0) the History tab: the session running now, then the last sessions, newest first
  function P:History()
    local tab = cfg().goldTab == "hist" and "hist" or "chars"
    for _, b in ipairs(tabs) do b:SetOn(b.key == tab) end
    local GKx = X.gtrack
    local s = GKx and GKx.store()
    local hist = s and s.hist or {}
    bClear:SetShown(tab == "hist" and #hist > 0)
    bClear.t:SetText(st.armed and "Sure?" or "Clear history")
    if tab ~= "hist" then
      for _, r in ipairs(hrows) do r:Hide() end
      if st.empty then st.empty:Hide() end
      return
    end
    for _, r in ipairs(rows) do r:Hide() end
    local show = {}
    local c = s and s.cur
    if c and c.started then
      local t = GKx.totals(c)
      table.insert(show, {now = true, h = {at = c.started, secs = t.secs, total = t.total, coin = t.coin, quest = t.quest, items = t.items, n = t.n,
        xp = c.xp, zone = c.zone, best = t.list[1] and t.list[1].e.l, bestV = t.list[1] and t.list[1].v, mode = cfg().gtValue}})
    end
    for _, h in ipairs(hist) do table.insert(show, {h = h}) end
    local y = 0
    for i, e in ipairs(show) do
      local r = hrow(i)
      local h = e.h
      r:Show(); r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
      r.h, r.now = h, e.now
      local cash, loot = GKx.split(h)
      r.n:SetText((h.zone or "Somewhere") .. "|cffaaaaaa  ·  " .. GKx.clock(h.secs) .. "  ·  " .. (e.now and "|cff4fe0a0now|r" or X.ago(h.at or 0)) .. "|r")
      local tot = GKx.histTotal(h)
      r.v:SetText(GT.coins(tot))
      r.s:SetText("cash " .. GKx.short(cash) .. "  ·  loot " .. GKx.short(loot))
      r.p:SetText((h.secs or 0) >= 60 and (GKx.short(tot / h.secs * 3600) .. " an hour") or "")
      y = y + 42
    end
    for j = #show + 1, #hrows do hrows[j]:Hide() end
    if not st.empty then
      st.empty = text(list.child, 11, C.mute); st.empty:SetPoint("TOPLEFT", 8, -6); st.empty:SetWidth(IW - 16); st.empty:SetJustifyH("LEFT")
      st.empty:SetText("No sessions yet. Pop out the gold tracker and press Start (or kill something); New session keeps each one here.")
    end
    st.empty:SetShown(#show == 0)
    list.child:SetHeight(math.max(1, y))
  end
  GT.page = P
  return P
end
-- "3 days ago", "5 h ago", "just now"
function X.ago(t)
  local d = now() - (t or 0)
  if d < 120 then return "just now" end
  if d < 7200 then return math.floor(d / 60) .. " min ago" end
  if d < 172800 then return math.floor(d / 3600) .. " h ago" end
  return math.floor(d / 86400) .. " days ago"
end

-- ---------------------------------------------------------------- Gold tracker (2.15.0)
-- A small window you pop out (the Gold page, /lab gt, or a key) with this farming session in detail: its clock (3.1.0:
-- from Start, or your first kill, loot or coin after a new session; it stops while paused or logged out), the coin you
-- looted and your shares,
-- quest gold, your loot at a vendor and at your last auction house scan, each quality's count and value, gold an hour,
-- XP an hour and time to level below max level, instances this hour and your best loot. A chat alert for loot worth
-- more than a set amount (1 gold by default). A new session keeps the last one in the history (3.1.0: 50, on the Gold
-- page's History tab, which can clear it). Cash (coin and quest gold) and loot, estimated, are shown apart (3.1.0).
-- Loot and coin come from the dungeon tracker's readers (Dungeons.lua: NS.runs.lootItem, NS.runs.partyLoot,
-- NS.runs.moneyMsg) and are counted by its shared gold counter (NS.ledger, 2.21.0), which (before 3.10.1) also counted your party's
-- loot; quest gold from Gold above (GT.onMoved). Saved per character: DB.gtrack {cur, hist}. Window settings in cfg: goldTracker
-- (shown), gtPos, gtLocked, gtMini (folded), gtValue ("vendor" or auction where known), gtAlert (copper, 0 = off).
-- Keys: the Key Bindings menu (Bindings.xml, under Leon's Academy) and two default keys, Alt+Shift+G (gold tracker) and
-- Alt+Shift+D (dungeon tracker), set as override bindings only while the key is free (cfg.trackerKeys = false: off).
do
local GK = {}
X.gtrack = GK
GK.W, GK.HEAD, GK.ROW, GK.ITEMS = 262, 30, 16, 6
GK.QNAMES = {[0] = "Poor", "Common", "Uncommon", "Rare", "Epic", "Legendary"}
GK.QHEX = {[0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000"}
GK.ALERT = 10000
GK.HISTMAX = 50
local function cfg() return NS.DB().cfg end
local function coins(c, signed) return GT.coins(c, signed) end
-- short coins: the two biggest (22g 44s), as the dungeon tracker shows them
local function short(c) if NS.runs and NS.runs.coins then return NS.runs.coins(c) end return GT.coins(c) end
GK.short = short
local function clock(s)
  s = math.max(0, math.floor(s or 0))
  local h, m, x = math.floor(s / 3600), math.floor(s / 60) % 60, s % 60
  if h > 0 then return string.format("%d:%02d:%02d", h, m, x) end
  return string.format("%d:%02d", m, x)
end
GK.clock = clock
local function num(n) n = math.floor((n or 0) + 0.5); return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) end
function GK.fresh() local c = NS.ledger.fresh(); c.xp, c.secs = 0, 0; return c end
function GK.store()
  local DB = NS.DB and NS.DB()
  if not DB then return nil end
  local s = DB.gtrack
  if type(s) ~= "table" then s = {}; DB.gtrack = s end
  s.hist = type(s.hist) == "table" and s.hist or {}
  if type(s.cur) ~= "table" then s.cur = GK.fresh() end
  s.cur.items = type(s.cur.items) == "table" and s.cur.items or {}
  return s
end
function GK.cur() local s = GK.store(); return s and s.cur end
-- the session's clock: banked seconds plus the running part (GK.since: when it last started running)
function GK.elapsed(c)
  c = c or GK.cur()
  if not c then return 0 end
  local run = (GK.since and c.started and not c.paused) and math.max(0, now() - GK.since) or 0
  return (c.secs or 0) + run
end
function GK.bank()
  local c = GK.cur()
  if not c then return end
  if GK.since and c.started and not c.paused then c.secs = (c.secs or 0) + math.max(0, now() - GK.since) end
  GK.since = (c.started and not c.paused) and now() or nil
end
local function zone()
  local z = (GetRealZoneText and GetRealZoneText()) or (GetZoneText and GetZoneText()) or ""
  return z ~= "" and z or nil
end
GK.zone = zone
-- the first kill, loot or coin of a session, or Start, starts its clock
function GK.begin(c)
  if c.started then return end
  c.started = now()
  c.zone = c.zone or zone()
  GK.since = now()
end
function GK.counting() local c = GK.cur(); return c and not c.paused and c or nil end
-- (3.1.0) Start: the clock runs from now (and a paused session resumes)
function GK.start()
  local c = GK.cur()
  if not c then return nil end
  if c.paused then GK.pause() end
  if not c.started then GK.begin(c) end
  GK.draw()
  return c
end
-- (3.1.0) your group killed a mob: its GUID (PARTY_KILL), or the kill XP line. Starts the clock.
function GK.kill(guid)
  local c = GK.counting()
  if not c or c.started then return false end
  if type(guid) == "string" then
    if issecretvalue and issecretvalue(guid) then return false end
    local kind = guid:match("^(%a+)%-")
    if kind ~= "Creature" and kind ~= "Vehicle" then return false end
  end
  GK.begin(c)
  return true
end
-- (2.21.0) the counting is the dungeon tracker's shared gold counter (Dungeons.lua, NS.ledger), so both trackers count
-- coin, quest gold and your loot the same way (3.10.1: other players' items aren't counted); the session adds its clock, XP and alerts
local LG = NS.ledger
GK.fill, GK.ahPrice, GK.each = LG.fill, LG.ahPrice, LG.each
function GK.prices(c, force) LG.prices(c, force) end
function GK.totals(c)
  c = c or GK.cur()
  local t = LG.totals(c, cfg().gtValue)
  t.secs = GK.elapsed(c)
  t.ph = t.secs >= 60 and t.total / t.secs * 3600 or nil
  t.xph = (t.secs >= 60 and (c.xp or 0) > 0) and c.xp / t.secs * 3600 or nil
  return t
end
-- what came in: coin lines, loot lines, quest gold and loot money a client shows no line for (the balance), XP
function GK.money(msg)
  local c = GK.counting()
  local v = c and NS.runs and NS.runs.moneyMsg and NS.runs.moneyMsg(msg)
  if not v then return nil end
  GK.begin(c)
  LG.money(c, v)
  return v
end
-- your loot (with the alert); from 2.21.0 your party's loot lines ("Hito Hitos receives loot: ...") were read too, and
-- from 3.10.1 they're ignored
function GK.loot(msg)
  local c = GK.counting()
  if not (c and NS.runs and NS.runs.lootItem) then return nil end
  local link, n = NS.runs.lootItem(msg)
  if link then
    local e = LG.add(c, link, n)
    if not e then return nil end
    GK.begin(c)
    GK.alert(e, n)
    return e
  end
  -- (3.14.2) a quest reward item ("You receive item: ..." right after a hand-in) counts, valued like any other item
  -- (soulbound at a vendor). Before, only "You receive loot" lines counted, so quest rewards were missed. Items you
  -- buy or take from mail come the same way and still don't count. (3.14.3) An item a quest gives you as you accept
  -- it counts too: every quest item counts at its real price, 0 when it has none.
  local pl, pn = NS.runs.pushedItem and NS.runs.pushedItem(msg)
  if pl then
    if not GK.questReward() then return nil end
    local e = LG.add(c, pl, pn)
    if not e then return nil end
    e.qr = (e.qr or 0) + pn
    GK.begin(c)
    GK.alert(e, pn)
    return e
  end
  -- (3.10.1) other players' items aren't yours: a party loot line counts nothing (your share of their coin is its
  -- own line, counted once in Coin looted)
  return nil
end
-- (3.14.2) a quest window: open now, or closed in the last 2 seconds, or a quest handed in then. (3.14.3) Any quest
-- window counts (accepting, handing in, the reward), so an item a quest gives you counts whether it comes as you
-- accept the quest or as its reward. 3.14.2 counted only the reward window. Vendor and mail windows aren't quest windows.
GK.qr = {}
function GK.questReward()
  if GK.qr.open then return true end
  local t = GetTime and GetTime() or 0
  for _, k in ipairs({"shut", "turned"}) do
    local w = GK.qr[k]
    if w and t >= w and t - w <= 2 then return true end
  end
  return false
end
GK.QUESTEV = {QUEST_COMPLETE = true, QUEST_FINISHED = true, QUEST_TURNED_IN = true, QUEST_DETAIL = true, QUEST_PROGRESS = true,
  QUEST_ACCEPTED = true}
function GK.questEvent(event)
  local t = GetTime and GetTime() or 0
  if event == "QUEST_COMPLETE" or event == "QUEST_DETAIL" or event == "QUEST_PROGRESS" then GK.qr.open = true
  elseif event == "QUEST_FINISHED" then if GK.qr.open then GK.qr.shut = t end; GK.qr.open = nil
  elseif event == "QUEST_TURNED_IN" or event == "QUEST_ACCEPTED" then GK.qr.turned = t end
end
function GK.moved(d, src)
  local c = GK.counting()
  if not c or d <= 0 then return end
  if src == "loot" or src == "quest" then GK.begin(c) end
  LG.moved(c, d, src)
end
local prevMoved = GT.onMoved
GT.onMoved = function(d, src)
  if prevMoved then pcall(prevMoved, d, src) end
  GK.moved(d, src)
end
function GK.xpUpdate()
  local xp, mx = UnitXP and UnitXP("player") or 0, UnitXPMax and UnitXPMax("player") or 0
  local d = xp - (GK.xpLast or xp)
  if d < 0 then d = ((GK.xpMax or 0) - (GK.xpLast or 0)) + xp end
  GK.xpLast, GK.xpMax = xp, mx
  local c = GK.counting()
  if c and d > 0 then GK.begin(c); c.xp = (c.xp or 0) + d end
end
-- loot worth more than the alert (1 gold by default; /lab gt alert 2 for 2 gold, 0 for off): a line in chat
function GK.alertAt()
  local a = cfg().gtAlert
  if a == nil then return GK.ALERT end
  return a
end
function GK.alert(e, n)
  local lim = GK.alertAt()
  if not lim or lim <= 0 then return false end
  local v = GK.each(e, cfg().gtValue) * (n or 1)
  if v < lim then return false end
  if NS.say then NS.say("loot worth " .. coins(v) .. ": " .. tostring(e.l) .. ((n or 1) > 1 and ("x" .. n) or "")) end
  if PlaySound and SOUNDKIT and SOUNDKIT.LOOT_WINDOW_COIN_SOUND then pcall(PlaySound, SOUNDKIT.LOOT_WINDOW_COIN_SOUND) end
  return true
end
-- pause and resume: nothing counts and the clock stops while paused
function GK.pause()
  local c = GK.cur()
  if not c then return end
  GK.bank()
  if c.paused then c.paused = nil; GK.since = c.started and now() or nil else c.paused = true; GK.since = nil end
  GK.draw()
  return c.paused
end
-- a new session; the last one goes into the history when it counted anything
function GK.reset()
  local s = GK.store()
  if not s then return end
  GK.bank()
  local c = s.cur
  local t = GK.totals(c)
  if c.started and (t.total > 0 or t.n > 0 or (c.xp or 0) > 0) then
    local best = t.list[1]
    table.insert(s.hist, 1, {at = c.started, secs = t.secs, total = t.total, coin = t.coin, quest = t.quest, items = t.items,
      n = t.n, xp = c.xp, zone = c.zone, best = best and best.e.l, bestV = best and best.v, mode = cfg().gtValue})
    while #s.hist > GK.HISTMAX do table.remove(s.hist) end
  end
  s.cur = GK.fresh()
  GK.since = nil
  GK.armed = nil
  GK.draw()
  if GT.page and GT.page:IsShown() then pcall(GT.page.Refresh, GT.page) end
  return s.cur
end
-- (3.1.0) clear the last sessions (the Gold page's History tab; the session running now stays)
function GK.clearHist()
  local s = GK.store()
  if not s then return 0 end
  local n = #s.hist
  s.hist = {}
  return n
end
-- a past session's cash and loot (sessions saved before 2.21.0 have no item split)
function GK.split(h)
  local cash = (h.coin or 0) + (h.quest or 0)
  return cash, math.max(0, GK.histTotal(h) - cash)
end
-- (3.10.1) a past session's total without other players' items, which sessions saved before 3.10.1 counted
function GK.histTotal(h)
  return math.max(0, (h.total or 0) - (h.party or 0))
end
-- instances this hour, and when the oldest of them drops off (seconds)
function GK.instances()
  local R = NS.runs
  local n = R and R.instancesThisHour and R.instancesThisHour() or 0
  local l = type(BulwarkCheckDB) == "table" and type(BulwarkCheckDB.inst) == "table" and BulwarkCheckDB.inst or {}
  local oldest
  for _, t in ipairs(l) do if not oldest or t < oldest then oldest = t end end
  return n, oldest and math.max(0, oldest + 3600 - now()) or nil
end
function GK.maxLevel()
  local m = (GetMaxPlayerLevel and GetMaxPlayerLevel()) or MAX_PLAYER_LEVEL or 60
  return m
end

-- the window
function GK.shown() return GK.win ~= nil and GK.win:IsShown() and true or false end
local function savePos(f)
  f:StopMovingOrSizing()
  local p, _, rp, x, y = f:GetPoint()
  cfg().gtPos = {p, rp, x, y}
end
function GK.build()
  if GK.win then return GK.win end
  local K = NS.kit
  if not K then return nil end
  local C, text, tex = K.C, K.text, K.tex
  local W = GK.W
  local f = CreateFrame("Frame", "LeonsAcademyGoldTracker", UIParent)
  f:SetSize(W, 120)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  -- (3.16.1) a rounded card in the theme's colour with the soft outline, like the window's (it was a square panel with
  -- a line in the theme's colour and a gold header)
  K.dress(f, C.card, 0.94, C.edge, 1, 12)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  local function dragStart() if not cfg().gtLocked then f:StartMoving() end end
  local function dragStop() savePos(f) end
  f:SetScript("OnDragStart", dragStart)
  f:SetScript("OnDragStop", dragStop)
  f.dragStart, f.dragStop = dragStart, dragStop
  local pos = cfg().gtPos
  if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -260, -240) end
  -- header: the title and six framed buttons, right to left: hide, Gold page, lock, new session, pause, fold
  -- (3.16.1) the header is the card itself (f.head stays as the anchor, drawn clear), with a divider in the theme's colour
  f.head = tex(f, "BORDER", C.card, 0); f.head:SetPoint("TOPLEFT", 1, -1); f.head:SetPoint("TOPRIGHT", -1, -1); f.head:SetHeight(GK.HEAD)
  f.hline = tex(f, "BORDER", C.line, 0.35); f.hline:SetPoint("TOPLEFT", 8, -(GK.HEAD + 1)); f.hline:SetPoint("TOPRIGHT", -8, -(GK.HEAD + 1)); f.hline:SetHeight(1)
  f.icon = f:CreateTexture(nil, "ARTWORK"); f.icon:SetSize(18, 18); f.icon:SetPoint("LEFT", f.head, "LEFT", 6, 0)
  f.icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_02"); f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  f.title = text(f, 14, C.line, "", K.TITLEFONT); f.title:SetPoint("LEFT", f.icon, "RIGHT", 6, 0); f.title:SetWidth(W - 160)
  f.title:SetText("Gold tracker")
  local function hbtn(i, tip, body)
    local b = CreateFrame("Button", nil, f); b:SetSize(18, 18); b:SetPoint("RIGHT", f.head, "RIGHT", -5 - (i - 1) * 21, 0)
    -- (3.16.1) rounded, the theme's slate and outline (they were square, gold-edged on brown)
    K.dress(b, C.card2, 1, C.edge, 1, 4)
    b.i = b:CreateTexture(nil, "ARTWORK"); b.i:SetPoint("TOPLEFT", 2, -2); b.i:SetPoint("BOTTOMRIGHT", -2, 2)
    b.t = text(b, 11, C.line); b.t:SetPoint("CENTER", 0, 1)
    K.shape(b, "HIGHLIGHT", {1, 1, 1}, 0.1, 4)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(tip(self)); GameTooltip:AddLine(body(self), 1, 1, 1, true); GameTooltip:Show() end)
    b:SetScript("OnLeave", K.hideTip)
    return b
  end
  f.x = hbtn(1, function() return "Pop in" end, function() return "Hides the tracker; it keeps counting. " .. GK.keyHint("gold") end)
  f.x.t:SetText("x")
  f.x:SetScript("OnClick", function() GK.toggle(false) end)
  f.gear = hbtn(2, function() return "Gold page" end, function() return "Every character's gold, where it came from and went, and your last sessions." end)
  f.gear.i:SetTexture("Interface\\Buttons\\UI-OptionsButton")
  f.gear:SetScript("OnClick", function() if NS.ui then NS.ui.open("gold") end end)
  f.lock = hbtn(3, function() return cfg().gtLocked and "Locked" or "Unlocked" end,
    function() return cfg().gtLocked and "Click to unlock and drag the window again." or "Drag to move. Click to lock it in place." end)
  f.lock:SetScript("OnClick", function() local c = cfg(); c.gtLocked = not c.gtLocked or nil; GK.draw() end)
  f.reset = hbtn(4, function() return GK.armed and "Click again for a new session" or "New session" end,
    function() return "Click twice. Starts counting from zero, and the clock waits for your first kill or Start. This session goes on the Gold page's History tab." end)
  f.reset.i:SetTexture("Interface\\Buttons\\UI-RefreshButton")
  f.reset:SetScript("OnClick", function(self)
    local t = GetTime and GetTime() or 0
    if GK.armed and t - GK.armed <= 4 and t >= GK.armed then GK.reset() else GK.armed = t end
    GK.draw()
    if self:GetScript("OnEnter") then self:GetScript("OnEnter")(self) end
  end)
  f.pause = hbtn(5, function() local c = GK.cur(); return c and c.paused and "Resume" or "Pause" end,
    function() return "While paused nothing counts and the clock stops. " .. GK.keyHint("pause") end)
  f.pause:SetScript("OnClick", function() GK.pause() end)
  f.fold = hbtn(6, function() return cfg().gtMini and "Show everything" or "Fold" end,
    function() return cfg().gtMini and "Every line: cash, your loot, items by quality, XP, instances and your best loot." or "Only the clock, the total and gold an hour." end)
  f.fold:SetScript("OnClick", function() local c = cfg(); c.gtMini = not c.gtMini or nil; GK.draw() end)
  -- zone and clock, then the total and gold an hour
  local top = -(GK.HEAD + 4)
  f.zone = text(f, 10, C.mute); f.zone:SetPoint("TOPLEFT", 9, top); f.zone:SetWidth(W - 90)
  f.clock = text(f, 12, C.green or {0.31, 0.88, 0.63}); f.clock:SetPoint("TOPRIGHT", -9, top + 1); f.clock:SetJustifyH("RIGHT")
  -- (3.10.1) the total in the body font: the title font's fallback draws a lowercase s like an 8 ("378 54C")
  f.big = text(f, 20, C.text); f.big:SetPoint("TOPLEFT", 9, top - 16); f.big:SetWidth(W - 110)
  f.bigL = text(f, 9, C.mute); f.bigL:SetPoint("TOPLEFT", 9, top - 40); f.bigL:SetText("SESSION TOTAL")
  f.ph = text(f, 14, C.text); f.ph:SetPoint("TOPRIGHT", -9, top - 19); f.ph:SetJustifyH("RIGHT")
  f.phL = text(f, 9, C.mute); f.phL:SetPoint("TOPRIGHT", -9, top - 40); f.phL:SetJustifyH("RIGHT"); f.phL:SetText("GOLD AN HOUR")
  -- (3.1.0) Start: shown until the session's clock runs, in gold an hour's place
  f.start = K.button(f, "Start", 72, 22, true)
  f.start.t:SetFont(K.FONT, 11, "")
  f.start:SetPoint("TOPRIGHT", -9, top - 18)
  f.start:SetScript("OnClick", function() GK.start() end)
  f.start:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Start the clock")
    GameTooltip:AddLine("The session's clock and gold an hour run from now. Without it, they start at your group's first kill, or your first loot, coin or XP.", 1, 1, 1, true)
    GameTooltip:AddLine("/lab gt start works too.", 0.31, 0.88, 0.63, true)
    GameTooltip:Show()
  end)
  f.start:SetScript("OnLeave", K.hideTip)
  f.start:Hide()
  -- hover the total: the last sessions
  f.bigB = CreateFrame("Frame", nil, f); f.bigB:SetPoint("TOPLEFT", 4, top - 14); f.bigB:SetSize(W - 8, 38); f.bigB:EnableMouse(true)
  f.bigB:SetScript("OnEnter", function(self) GK.histTip(self) end)
  f.bigB:SetScript("OnLeave", K.hideTip)
  f.bigB:SetScript("OnMouseUp", function(_, b) if b == "RightButton" and NS.ui then NS.ui.open("gold") end end)
  -- (3.1.1) Start sits inside the total's hover area, which is made after it and so takes its clicks: lift Start above it
  f.start:SetFrameLevel((f.bigB:GetFrameLevel() or 1) + 2)
  f.lines, f.items, f.seps = {}, {}, {}
  f:SetScript("OnMouseUp", function(_, b) if b == "RightButton" and NS.ui then NS.ui.open("gold") end end)
  local acc = 0
  f:SetScript("OnUpdate", function(_, e) acc = acc + (e or 0); if acc >= 1 then acc = 0; GK.draw() end end)
  f:Hide()
  GK.win = f
  return f
end
-- a detail line: label left, value right, a tooltip and a click
function GK.line(f, i)
  local r = f.lines[i]
  if r then return r end
  local K = NS.kit
  local C, text = K.C, K.text
  r = CreateFrame("Button", nil, f); r:SetSize(GK.W - 12, GK.ROW)
  r.hl = K.tex(r, "HIGHLIGHT", {1, 1, 1}, 0.05); r.hl:SetAllPoints()
  r.l = text(r, 11, C.text); r.l:SetPoint("LEFT", 3, 0); r.l:SetWidth(GK.W - 110)
  r.v = text(r, 11, C.text); r.v:SetPoint("RIGHT", -3, 0); r.v:SetJustifyH("RIGHT")
  r:RegisterForDrag("LeftButton"); r:SetScript("OnDragStart", f.dragStart); r:SetScript("OnDragStop", f.dragStop)
  r:SetScript("OnEnter", function(self)
    if not self.tip then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.tip[1]); GameTooltip:AddLine(self.tip[2], 1, 1, 1, true); GameTooltip:Show()
  end)
  r:SetScript("OnLeave", K.hideTip)
  r:SetScript("OnClick", function(self) if self.click then self.click() end end)
  f.lines[i] = r
  return r
end
-- (3.14.4) an item's prices for its tooltip, each for one: your auction scan's (and how many days old), the vendor's
-- and the one that counted, with why
function GK.priceLines(e)
  if type(e) ~= "table" then return nil end
  local LG = NS.ledger
  local id = type(e.l) == "string" and tonumber(e.l:match("item:(%d+)"))
  local scan, age
  if NS.ahPrice and id then local ok, p, a = pcall(NS.ahPrice, id); if ok then scan, age = p, a end end
  scan = scan or e.a
  local each, how = LG.each(e, cfg().gtValue)
  local why = how == "ah" and "auction" or how == "bound" and "vendor, soulbound"
    or (cfg().gtValue == "vendor" and "vendor, you chose vendor prices")
    or ((e.q or 1) < 1 and "vendor, Poor item")
    or (not e.a and "vendor, no scan")
    or "vendor, scan is under it"
  local out = {{" ", " "}}
  -- (3.17.0) with Leon's Loot Goblin on, the item tooltip above already has its prices (Goblin value, lowest, vendor):
  -- only how this item was counted is added
  if not (NS.priceSource and NS.priceSource() == "goblin") then
    table.insert(out, {"Auction scan", (type(scan) == "number" and scan > 0) and (coins(scan) .. ((type(age) == "number") and string.format(" |cffaaaaaa(%d %s old)|r", age, age == 1 and "day" or "days") or "")) or "|cffaaaaaanone|r"})
    table.insert(out, {"Vendor", coins(e.v or 0)})
  end
  table.insert(out, {"Counted at", coins(each) .. " |cffaaaaaa(" .. why .. ")|r"})
  return out
end
-- a best-loot row: icon, name and count, worth
function GK.itemRow(f, i)
  local r = f.items[i]
  if r then return r end
  local K = NS.kit
  local C, text = K.C, K.text
  r = CreateFrame("Button", nil, f); r:SetSize(GK.W - 12, 18)
  r.hl = K.tex(r, "HIGHLIGHT", {1, 1, 1}, 0.05); r.hl:SetAllPoints()
  r.pic = r:CreateTexture(nil, "ARTWORK"); r.pic:SetSize(15, 15); r.pic:SetPoint("LEFT", 3, 0)
  r.n = text(r, 11, C.text); r.n:SetPoint("LEFT", r.pic, "RIGHT", 5, 0); r.n:SetWidth(GK.W - 100)
  r.v = text(r, 11, C.text); r.v:SetPoint("RIGHT", -3, 0); r.v:SetJustifyH("RIGHT")
  r:RegisterForDrag("LeftButton"); r:SetScript("OnDragStart", f.dragStart); r:SetScript("OnDragStop", f.dragStop)
  r:SetScript("OnEnter", function(self)
    if not self.link then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); pcall(GameTooltip.SetHyperlink, GameTooltip, self.link)
    -- (3.14.4) how this item was counted: its scan price, its vendor price and which one counted, each for one
    for _, ln in ipairs(GK.priceLines(self.e) or {}) do GameTooltip:AddDoubleLine(ln[1], ln[2], 1, 0.82, 0.2, 1, 1, 1) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", K.hideTip)
  r:SetScript("OnClick", function(self)
    if self.link and IsShiftKeyDown and IsShiftKeyDown() and ChatEdit_InsertLink then ChatEdit_InsertLink(self.link) end
  end)
  f.items[i] = r
  return r
end
local function sep(f, i)
  local s = f.seps[i]
  if s then return s end
  s = NS.kit.tex(f, "BORDER", NS.kit.C.line, 0.35); s:SetHeight(1)
  f.seps[i] = s
  return s
end
-- the lines it shows now: {label, value, tooltip {title, body}, click}, with "-" for a divider and a heading as {h = text}
function GK.lines(c, t)
  local out = {}
  local mode = cfg().gtValue
  local flip = function() cfg().gtValue = (cfg().gtValue ~= "vendor") and "vendor" or nil; GK.draw() end
  local G = "|cffffd35a"
  -- (3.1.0) cash (in your bags) and loot, estimated (what it would bring), apart
  table.insert(out, {G .. "Cash|r", coins(t.cash), {"Cash", "Money in your bags: the coin you looted, your shares of the group's coin, and quest gold."}})
  table.insert(out, {"   Coin looted", coins(t.coin), {"Coin looted", c.coinSeen and "The coin you looted and your shares of the group's." or "Money that came in while a loot window was open, or with no vendor, mail or other window open."}})
  table.insert(out, {"   Quest gold", coins(t.quest), {"Quest gold", "Money from quests you handed in this session."}})
  local estTip = {"Loot, estimated", "What your loot would bring (other players' items aren't counted; your share of their coin is in Cash). Not sold yet. " .. NS.ledger.howText(mode) .. " Click to switch between auction and vendor prices."}
  table.insert(out, {G .. "Loot, estimated|r", coins(t.est), estTip, flip})
  table.insert(out, {string.format("   Your items |cffaaaaaa(%d)|r", t.n), coins(t.items), estTip, flip})
  -- (3.10.1) the two lines under Your items are its parts and add up to it: the items priced at auction and the rest
  -- at a vendor. Before, they were the vendor value of everything and the auction value of the scanned items, which
  -- read like two more sums.
  local partTip = {"Your items, by price", "Priced at auction: the items your last auction house scan has a price for. Priced at a vendor: soulbound and Poor items, items with no scan, and items whose scan is under the vendor price. The two add up to Your items. Click to switch between auction and vendor prices."}
  if mode == "vendor" then
    table.insert(out, {string.format("      priced at a vendor |cffaaaaaa(%d)|r", t.mineVn), "|cffaaaaaa" .. coins(t.mineV) .. "|r", partTip, flip})
    table.insert(out, {"      priced at auction", "|cffaaaaaaoff|r", partTip, flip})
  else
    table.insert(out, {string.format("      priced at auction |cffaaaaaa(%d)|r", t.mineAHn), t.ahN > 0 and ("|cffaaaaaa" .. coins(t.mineAH) .. "|r") or "|cffaaaaaano scan|r", partTip, flip})
    table.insert(out, {string.format("      priced at a vendor |cffaaaaaa(%d)|r", t.mineVn), "|cffaaaaaa" .. coins(t.mineV) .. "|r", partTip, flip})
  end
  local any = false
  for q = 0, 5 do
    local x = t.q[q]
    if x and x.n > 0 then
      if not any then table.insert(out, "-"); any = true end
      table.insert(out, {string.format("|cff%s%s|r |cffaaaaaax%d|r", GK.QHEX[q], GK.QNAMES[q], x.n), coins(x.v), {GK.QNAMES[q] .. " items", x.n .. " looted, worth " .. coins(x.v) .. "."}})
    end
  end
  table.insert(out, "-")
  local lvl = UnitLevel and UnitLevel("player") or 0
  if lvl > 0 and lvl < GK.maxLevel() then
    local need = (UnitXPMax and UnitXPMax("player") or 0) - (UnitXP and UnitXP("player") or 0)
    table.insert(out, {"XP an hour", t.xph and num(t.xph) or "|cffaaaaaa-|r", {"XP an hour", num(c.xp) .. " XP this session."}})
    table.insert(out, {"Level " .. (lvl + 1) .. " in", (t.xph and t.xph > 0) and clock(need / t.xph * 3600) or "|cffaaaaaa-|r", {"Time to level", num(need) .. " XP to go, at this session's pace."}})
  end
  local n, left = GK.instances()
  table.insert(out, {"Instances this hour", tostring(n) .. ((left and n > 0) and ("|cffaaaaaa  ·  next frees in " .. clock(left) .. "|r") or ""),
    {"Instances this hour", "Dungeons and raids you entered in the last hour, on every character. The game limits how many you can enter in an hour."}})
  return out
end
function GK.draw()
  local f = GK.win
  if not cfg or not NS.DB or not NS.DB() then return end
  if not cfg().goldTracker then if f then f:Hide() end return end
  f = GK.build()
  if not f then return end
  local c = GK.cur()
  GK.prices(c)
  local t = GK.totals(c)
  local C = NS.kit.C
  f:Show()
  f.lock.i:SetTexture(cfg().gtLocked and "Interface\\Buttons\\LockButton-Locked-Up" or "Interface\\Buttons\\LockButton-Unlocked-Up")
  f.pause.t:SetText(c.paused and ">" or "II")
  f.fold.t:SetText(cfg().gtMini and "+" or "-")
  -- (3.16.1) armed for a second click: red; otherwise the button's slate
  local rc = GK.armed and (C.red or {1, 0.42, 0.5}) or C.card2
  f.reset.bg:SetColorTexture(rc[1] * (GK.armed and 0.55 or 1), rc[2] * (GK.armed and 0.55 or 1), rc[3] * (GK.armed and 0.55 or 1), 1)
  f.zone:SetText((zone() or c.zone or "") .. ((c.zone and zone() and c.zone ~= zone()) and ("|cffaaaaaa  ·  started in " .. c.zone .. "|r") or ""))
  local waiting = not c.started and not c.paused
  if c.paused then f.clock:SetText("|cffaaaaaapaused " .. clock(t.secs) .. "|r")
  elseif not c.started then f.clock:SetText("|cffaaaaaastarts on first kill|r")
  else f.clock:SetText(clock(t.secs)) end
  f.big:SetText(coins(t.total))
  f.ph:SetText(t.ph and coins(t.ph) or "|cffaaaaaa-|r")
  f.ph:SetShown(not waiting); f.phL:SetShown(not waiting); f.start:SetShown(waiting)
  local y = -(GK.HEAD + 4 + 52)
  local li, si, ii = 0, 0, 0
  if not cfg().gtMini then
    for _, e in ipairs(GK.lines(c, t)) do
      if e == "-" then
        si = si + 1
        local s = sep(f, si); s:ClearAllPoints(); s:SetPoint("TOPLEFT", 8, y - 3); s:SetPoint("TOPRIGHT", -8, y - 3); s:Show()
        y = y - 7
      else
        li = li + 1
        local r = GK.line(f, li)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 6, y); r:Show()
        r.l:SetText(e[1]); r.v:SetText(e[2]); r.tip, r.click = e[3], e[4]
        y = y - GK.ROW
      end
    end
    -- (3.10.1) best loot leaves out what's worth nothing (quest items and the like)
    local worth = {}
    for _, x in ipairs(t.list) do if (x.v or 0) > 0 then table.insert(worth, x) end end
    if #worth > 0 then
      si = si + 1
      local s = sep(f, si); s:ClearAllPoints(); s:SetPoint("TOPLEFT", 8, y - 3); s:SetPoint("TOPRIGHT", -8, y - 3); s:Show()
      y = y - 7
      li = li + 1
      local h = GK.line(f, li)
      h:ClearAllPoints(); h:SetPoint("TOPLEFT", 6, y); h:Show()
      h.l:SetText("|cffffd35aBEST LOOT|r"); h.v:SetText(#worth > GK.ITEMS and ("|cffaaaaaa" .. #worth .. " kinds|r") or ""); h.tip = {"Best loot", "What you looted, most valuable first. Shift-click one to link it."}; h.click = nil
      y = y - GK.ROW
      for k = 1, math.min(GK.ITEMS, #worth) do
        local x = worth[k]
        ii = ii + 1
        local r = GK.itemRow(f, ii)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 6, y); r:Show()
        r.link, r.e = x.e.l, x.e
        r.pic:SetTexture(x.e.i or NS.ledger.icon(type(x.e.l) == "string" and tonumber(x.e.l:match("item:(%d+)"))) or 134400)
        local nm = type(x.e.l) == "string" and x.e.l:match("%[(.-)%]") or "?"
        r.n:SetText("|cff" .. (GK.QHEX[x.e.q or 1] or "ffffff") .. nm .. "|r" .. ((x.e.c or 1) > 1 and ("|cffaaaaaa x" .. x.e.c .. "|r") or ""))
        r.v:SetText(short(x.v))
        y = y - 18
      end
    end
  end
  for j = li + 1, #f.lines do f.lines[j]:Hide() end
  for j = si + 1, #f.seps do f.seps[j]:Hide() end
  for j = ii + 1, #f.items do f.items[j]:Hide() end
  f:SetHeight(-y + 6)
end
-- hover the total: where it came from and the last sessions
function GK.histTip(owner)
  local c = GK.cur()
  local s = GK.store()
  if not (c and s) then return end
  local t = GK.totals(c)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  GameTooltip:SetText("This session")
  local function line(l, v) GameTooltip:AddDoubleLine(l, v, 1, 1, 1, 1, 1, 1) end
  line("Cash: coin and quests", coins(t.cash))
  line("Loot, estimated: yours (" .. t.n .. ")", coins(t.items))
  line("Total", coins(t.total))
  if t.ph then line("Gold an hour", coins(t.ph)) end
  GameTooltip:AddLine(" ")
  GameTooltip:AddLine("Last sessions", 1, 0.82, 0.2)
  if #s.hist == 0 then GameTooltip:AddLine("None yet. New session (the arrows) keeps this one here and on the Gold page's History tab.", 0.72, 0.68, 0.70, true) end
  for k = 1, math.min(5, #s.hist) do
    local h = s.hist[k]
    local ph = (h.secs or 0) >= 60 and (h.total / h.secs * 3600) or nil
    line((h.zone or "?") .. "  |cffaaaaaa" .. clock(h.secs) .. "  " .. (X.ago and X.ago(h.at) or "") .. "|r", short(h.total) .. (ph and ("|cffaaaaaa  " .. short(ph) .. "/h|r") or ""))
  end
  GameTooltip:AddLine("Selling and repairs don't count. Right-click: the Gold page (every session on its History tab).", 0.72, 0.68, 0.70, true)
  GameTooltip:Show()
end
-- pop out and pop in (true, false, or nil to flip); it keeps counting while hidden
function GK.toggle(show)
  if not (NS.DB and NS.DB()) then return end
  if show == nil then show = not cfg().goldTracker end
  cfg().goldTracker = show and true or nil
  if not show and GK.win then GK.win:Hide() end
  GK.draw()
  if GT.page and GT.page.gtBtn and GT.page.gtBtn.t then GT.page.gtBtn.t:SetText(show and "Pop in tracker" or "Pop out tracker") end
  return show
end
-- the dungeon tracker from a key: hide it, or show it again (inside a dungeon or raid only)
function GK.toggleRun()
  local R = NS.runs
  if not R then return nil end
  if not R.inside then if NS.say then NS.say("the dungeon tracker shows inside dungeons and raids.") end return nil end
  local show = not (R.win and R.win:IsShown())
  if show then cfg().runTracker = nil; R.hidden = nil else R.hidden, R.hiddenFor = true, R.cur() end
  pcall(R.draw)
  return show
end

-- key bindings: the Key Bindings menu runs these (Bindings.xml)
BINDING_HEADER_LEONSACADEMY = "Leon's Academy"
BINDING_NAME_LEONSACADEMY_TOGGLE = "Open or close Leon's Academy"
BINDING_NAME_LEONSACADEMY_GOLDTRACKER = "Gold tracker: show or hide"
BINDING_NAME_LEONSACADEMY_GOLDPAUSE = "Gold tracker: pause or resume"
BINDING_NAME_LEONSACADEMY_GOLDRESET = "Gold tracker: new session"
BINDING_NAME_LEONSACADEMY_RUNTRACKER = "Dungeon tracker: show or hide"
BINDING_NAME_LEONSACADEMY_SKILLUPGUIDE = "Skill-Up guide: show or hide"
GK.ACTIONS = {toggle = function() if NS.ui then NS.ui.toggle() end end, gold = function() GK.toggle() end, pause = function() GK.pause() end,
  reset = function() GK.reset(); if NS.say then NS.say("gold tracker: new session.") end end, runs = function() GK.toggleRun() end,
  skillup = function() if NS.skillGuide then NS.skillGuide.toggle() end end}
GK.BIND = {toggle = "LEONSACADEMY_TOGGLE", gold = "LEONSACADEMY_GOLDTRACKER", pause = "LEONSACADEMY_GOLDPAUSE", reset = "LEONSACADEMY_GOLDRESET", runs = "LEONSACADEMY_RUNTRACKER", skillup = "LEONSACADEMY_SKILLUPGUIDE"}
function LeonsAcademy_Key(what)
  local fn = GK.ACTIONS[what]
  if fn and NS.DB and NS.DB() then local ok, err = pcall(fn); if not ok and NS.report then NS.report("keys", err) end end
end
-- the default keys: our own buttons, clicked through override bindings (not saved into your key bindings, never set in
-- combat), only while the key isn't bound to anything else and you haven't given the action a key of your own
GK.KEYS = {{"ALT-SHIFT-G", "LeonsAcademyGoldTrackerKey", "gold", "gold tracker"}, {"ALT-SHIFT-D", "LeonsAcademyRunTrackerKey", "runs", "dungeon tracker"}}
GK.keyOn, GK.keyState = {}, {}
GK.keyFrame = CreateFrame("Frame")
for _, k in ipairs(GK.KEYS) do
  local b = CreateFrame("Button", k[2], UIParent)
  b:RegisterForClicks("AnyUp", "AnyDown")
  local last
  b:SetScript("OnClick", function()
    local t = GetTime and GetTime() or 0
    if last and t - last < 0.3 and t >= last then return end
    last = t
    LeonsAcademy_Key(k[3])
  end)
end
function GK.pretty(key) return ((((key or ""):lower():gsub("(%a)(%a*)", function(a, b) return a:upper() .. b end)):gsub("%-", "+"))) end
-- the key that does an action now: yours from Key Bindings, or our default
function GK.keyFor(what)
  local own = GetBindingKey and GK.BIND[what] and GetBindingKey(GK.BIND[what])
  if own then return own end
  for _, k in ipairs(GK.KEYS) do if k[3] == what and GK.keyOn[k[1]] then return k[1] end end
  return nil
end
function GK.keyHint(what)
  local k = GK.keyFor(what)
  if k then return "Key: " .. GK.pretty(k) .. "." end
  return "Set a key in the game's Key Bindings, under Leon's Academy."
end
function GK.bindKeys()
  local kf = GK.keyFrame
  if InCombatLockdown and InCombatLockdown() then kf.pending = true; pcall(kf.RegisterEvent, kf, "PLAYER_REGEN_ENABLED"); return end
  if not (SetOverrideBindingClick and GetBindingAction and NS.DB and NS.DB()) then return end
  for _, k in ipairs(GK.KEYS) do
    local saved = GetBindingAction(k[1]) or ""
    local own = GetBindingKey and GetBindingKey(GK.BIND[k[3]])
    local state
    if cfg().trackerKeys == false then state = "off"
    elseif saved == GK.BIND[k[3]] then state = "yours"
    elseif saved ~= "" then state = "taken"
    elseif own then state = "moved"
    else state = "on" end
    local ours = GetBindingAction(k[1], true) == ("CLICK " .. k[2] .. ":LeftButton")
    kf.busy = true
    if state == "on" and not ours then pcall(SetOverrideBindingClick, kf, true, k[1], k[2])
    elseif state ~= "on" and ours then pcall(SetOverrideBinding, kf, true, k[1], nil) end
    kf.busy = nil
    GK.keyOn[k[1]] = state == "on" or nil
    GK.keyState[k[1]] = {state = state, saved = saved, own = own}
  end
end
-- what /lab keys says: each default key and what it does now
function GK.keyReport()
  local out = {}
  for _, k in ipairs(GK.KEYS) do
    local s = GK.keyState[k[1]] or {state = "?"}
    local p = GK.pretty(k[1])
    local txt
    if s.state == "on" then txt = p .. ": " .. k[4]
    elseif s.state == "yours" then txt = p .. ": " .. k[4] .. " (your key bindings)"
    elseif s.state == "taken" then txt = p .. " is bound to " .. tostring(s.saved) .. ", so the " .. k[4] .. " has no default key"
    elseif s.state == "moved" then txt = "the " .. k[4] .. " is on " .. GK.pretty(s.own) .. " (your key bindings)"
    elseif s.state == "off" then txt = p .. ": off (/lab keys on)"
    else txt = p .. ": not set yet" end
    table.insert(out, txt)
  end
  return out
end
GK.keyFrame:SetScript("OnEvent", function(self, e)
  if e == "PLAYER_REGEN_ENABLED" then
    self:UnregisterEvent("PLAYER_REGEN_ENABLED"); if self.pending then self.pending = nil; pcall(GK.bindKeys) end
  elseif e == "UPDATE_BINDINGS" and not self.busy then
    self.busy = true; pcall(GK.bindKeys); self.busy = nil
  end
end)
pcall(GK.keyFrame.RegisterEvent, GK.keyFrame, "UPDATE_BINDINGS")

-- events
function GK.event(event, a1, a2)
  if GK.QUESTEV[event] then GK.questEvent(event); return end
  if not (NS.DB and NS.DB()) then return end
  if event == "CHAT_MSG_MONEY" then GK.money(a1)
  elseif event == "CHAT_MSG_LOOT" then GK.loot(a1)
  -- (3.1.0) the first kill starts the clock
  elseif event == "PARTY_KILL" then GK.kill(a2)
  elseif event == "CHAT_MSG_COMBAT_XP_GAIN" then if NS.runs and NS.runs.killXP and NS.runs.killXP(a1) then GK.kill() end
  elseif event == "PLAYER_XP_UPDATE" then GK.xpUpdate()
  elseif event == "PLAYER_LOGIN" or event == "PLAYER_ENTERING_WORLD" then
    if not GK.live then
      GK.live = true
      local c = GK.cur()
      GK.since = (c and c.started and not c.paused) and now() or nil
      pcall(GK.bindKeys)
    end
    GK.xpLast, GK.xpMax = UnitXP and UnitXP("player") or 0, UnitXPMax and UnitXPMax("player") or 0
  elseif event == "PLAYER_LOGOUT" then GK.bank()
  end
  GK.draw()
end
do
  local f = CreateFrame("Frame")
  GK.frame = f
  for _, e in ipairs({"CHAT_MSG_MONEY", "CHAT_MSG_LOOT", "PLAYER_XP_UPDATE", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "PLAYER_LOGOUT", "ZONE_CHANGED_NEW_AREA",
    "PARTY_KILL", "CHAT_MSG_COMBAT_XP_GAIN", "QUEST_COMPLETE", "QUEST_FINISHED", "QUEST_TURNED_IN", "QUEST_DETAIL", "QUEST_PROGRESS",
    "QUEST_ACCEPTED"}) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function(_, event, a1, a2)
    local ok, err = pcall(GK.event, event, a1, a2)
    if not ok and NS.report then NS.report("gold tracker", err) end
  end)
end
-- /lab gt [reset|pause|alert <gold>] and /lab keys [on|off]
function GK.slash(arg)
  arg = arg or ""
  local say = NS.say or print
  if arg == "" or arg == "show" or arg == "hide" then
    -- (3.18.1) nil switches it: "arg == '' and nil or ..." gave false for a bare /lab gt, so it only ever hid
    local want
    if arg ~= "" then want = (arg == "show") end
    local on = GK.toggle(want)
    say(on and "gold tracker shown. /lab gt again hides it." or "gold tracker hidden; it keeps counting.")
  elseif arg == "reset" or arg == "new" then GK.reset(); say("gold tracker: new session. Its clock starts at your first kill, or /lab gt start.")
  elseif arg == "start" then GK.start(); say("gold tracker: the clock is running.")
  elseif arg == "pause" or arg == "resume" then
    -- (3.14.0) pause only pauses and resume only resumes; the window's Pause button and the key still switch
    local c = GK.cur()
    local want = arg == "pause"
    if not c then say("no gold tracker session yet.")
    elseif (c.paused and true or false) == want then say(want and "gold tracker is already paused." or "gold tracker is already counting.")
    else local p = GK.pause(); say(p and "gold tracker paused." or "gold tracker counting.") end
  elseif arg:match("^alert") then
    local g = tonumber(arg:match("^alert%s+([%d%.]+)"))
    if g then cfg().gtAlert = math.floor(g * 10000 + 0.5) end
    local a = GK.alertAt()
    say(a > 0 and ("loot worth " .. coins(a) .. " or more gets a line in chat. /lab gt alert 0 turns it off.") or "loot alerts off. /lab gt alert 1 for loot worth 1 gold or more.")
  else
    say("/lab gt  show or hide the gold tracker; /lab gt start  start the clock; /lab gt reset  new session; /lab gt pause, /lab gt resume; /lab gt alert 2  alert at 2 gold (0 off)")
  end
end
function GK.keysSlash(arg)
  local say = NS.say or print
  if arg == "off" then cfg().trackerKeys = false elseif arg == "on" then cfg().trackerKeys = nil end
  GK.bindKeys()
  for _, l in ipairs(GK.keyReport()) do say(l) end
  say("Change them in the game's Key Bindings, under Leon's Academy. /lab keys off turns the defaults off; /lab keys on brings them back.")
end
end
