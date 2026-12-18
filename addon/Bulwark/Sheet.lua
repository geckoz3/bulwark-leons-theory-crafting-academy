-- Leon's Academy (Bulwark): the stat sheet.
-- Tabs: Overview, Defense, Offense, Healing, Gear, Talents. "Show as" picks the role the six headline tiles speak to.
-- Every number is read live from the game (Live.lua); where the game hides a value in combat, the last reading stands.
-- Talents are read from your own talent tree, with numbers from each talent's description at your rank.
local ADDON, NS = ...
NS = NS or {}

local PINKH, GOLD, RED, GREEN, GREY = "|cfff48cba", "|cffffd35a", "|cffff6b7f", "|cff4fe0a0", "|cffaaaaaa"
local issecret = issecretvalue or function() return false end
-- every value the call returns (an "a and f()" would keep only the first: UnitDamage's max, GetAverageItemLevel's equipped)
local function V(f, ...) local L = NS.Live; if not L then return nil end; return L.V(f, ...) end
-- a combat rating's bonus in percent (CR_HASTE_SPELL and the like), nil when the client has no such rating
local function crB(name) local cr = _G[name]; if not cr then return nil end; return V(GetCombatRatingBonus, cr) end

-- ---------------------------------------------------------------- talents and auras
local TANK = {
  {n = "Anticipation"}, {n = "Deflection"}, {n = "Toughness"}, {n = "Precision"},
  {n = "Redoubt", aura = "Redoubt", pat = {"block[^%d]-(%d+)%%"}},
  {n = "Holy Shield", aura = "Holy Shield", pat = {"block[^%d]-(%d+)%%"}},
  {n = "Shield Specialization"},
  {n = "Improved Righteous Fury", needs = "Righteous Fury", pat = {"reduced by (%d+)%%", "(%d+)%%"}},
  {n = "Iron Creed", aura = "Iron Creed", pat = {"damage taken by (%d+)%%", "reduces[^%d]-(%d+)%%"}},
  {n = "Reckoning", aura = "Reckoning"},
  {n = "Shieldsworn"},
  {n = "Templar's Bulwark", aura = "Templar's Bulwark"},
  {n = "Sacred Duty"}, {n = "Stoicism"}, {n = "Guardian's Favor"},
}
local WANT = {}
for _, t in ipairs(TANK) do WANT[t.n] = t end
local talentCache
local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then return (V(C_Spell.GetSpellName, id)) end
  if GetSpellInfo then return (V(GetSpellInfo, id)) end
end
local function spellIcon(id)
  if C_Spell and C_Spell.GetSpellTexture then return (V(C_Spell.GetSpellTexture, id)) end
  if GetSpellTexture then return (V(GetSpellTexture, id)) end
end
local function readTalents()
  if talentCache and not NS.talentsDirty then return talentCache end
  local out = {}
  local configID = C_ClassTalents and V(C_ClassTalents.GetActiveConfigID)
  if not configID and C_SpecializationInfo then
    local g = V(C_SpecializationInfo.GetActiveSpecGroup)
    configID = g and V(C_SpecializationInfo.GetCombatConfigIDForSpecGroup, g)
  end
  local config = configID and C_Traits and V(C_Traits.GetConfigInfo, configID)
  local treeID = type(config) == "table" and type(config.treeIDs) == "table" and config.treeIDs[1]
  local nodes = treeID and V(C_Traits.GetTreeNodes, treeID)
  for _, nodeID in ipairs(type(nodes) == "table" and nodes or {}) do
    local node = V(C_Traits.GetNodeInfo, configID, nodeID)
    if type(node) == "table" then
      for _, entryID in ipairs(node.entryIDs or {}) do
        local entry = V(C_Traits.GetEntryInfo, configID, entryID)
        local def = type(entry) == "table" and entry.definitionID and V(C_Traits.GetDefinitionInfo, entry.definitionID)
        local sid = type(def) == "table" and def.spellID
        local name = sid and spellName(sid)
        if name and WANT[name] then
          local rank = node.currentRank or node.activeRank or 0
          local active = node.activeEntry and node.activeEntry.entryID
          if active and active ~= entryID then rank = 0 end
          local desc = C_Traits.GetTraitDescription and V(C_Traits.GetTraitDescription, entryID, math.max(rank, 1))
          if not desc or desc == "" then desc = C_Spell and C_Spell.GetSpellDescription and V(C_Spell.GetSpellDescription, sid) end
          out[name] = {rank = rank, max = node.maxRanks or 1, spell = sid, desc = desc or "", icon = spellIcon(sid)}
        end
      end
    end
  end
  if not next(out) and GetNumTalentTabs then
    for tab = 1, (V(GetNumTalentTabs) or 0) do
      for i = 1, (V(GetNumTalents, tab) or 0) do
        local name, icon, _, _, rank, max = V(GetTalentInfo, tab, i)
        if name and WANT[name] then out[name] = {rank = rank or 0, max = max or 1, desc = "", icon = icon} end
      end
    end
  end
  talentCache = out
  NS.talentsDirty = nil
  return out
end
local function pctFrom(t, def)
  local info = readTalents()[t.n]
  if not info or info.rank == 0 or not t.pat then return nil end
  for _, p in ipairs(t.pat) do
    local v = tonumber((info.desc or ""):match(p))
    if v then return v end
  end
  return def
end
-- an aura on you: table, false, or "hidden" (kept from addons in combat)
local function auraOf(name)
  local by = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
  local a
  if by then
    local ok, r = pcall(by, "player", name, "HELPFUL")
    if not ok or (r ~= nil and issecret(r)) then return "hidden" end
    a = r
  elseif AuraUtil and AuraUtil.FindAuraByName then
    local n, _, count, _, dur, exp = V(AuraUtil.FindAuraByName, name, "player", "HELPFUL")
    a = n and {applications = count, duration = dur, expirationTime = exp} or nil
  end
  if a then return a end
  if InCombatLockdown() and C_Secrets then return "hidden" end
  return false
end
NS.readTalents, NS.auraOf = readTalents, auraOf

-- ---------------------------------------------------------------- numbers the sheet shows
local CLASS_AP_STR = {WARRIOR = 2, PALADIN = 2, SHAMAN = 2, DRUID = 2, ROGUE = 1, HUNTER = 1}
local CLASS_AP_AGI = {ROGUE = 1, HUNTER = 1}
local BLOCKERS = {WARRIOR = true, PALADIN = true, SHAMAN = true}
-- what +spell power makes hit harder, by class
local SPELLS_HIT = {
  PALADIN = "Holy Shield, Consecration, Judgement and Holy Strike",
  MAGE = "Frostbolt, Fireball, Arcane Missiles and Arcane Explosion",
  WARLOCK = "Shadow Bolt, Corruption, Immolate and Searing Pain",
  PRIEST = "Mind Blast, Mind Flay, Shadow Word: Pain and Smite",
  DRUID = "Wrath, Starfire, Moonfire and Insect Swarm",
  SHAMAN = "Lightning Bolt, Chain Lightning, Earth Shock and Flame Shock",
}
-- spell schools (GetSpellBonusDamage's index) each caster spec casts in, then each class's
local SCHOOL_NAME = {[2] = "Holy", [3] = "Fire", [4] = "Nature", [5] = "Frost", [6] = "Shadow", [7] = "Arcane"}
local SPEC_SCHOOL = {fire = 3, frost = 5, arcane = 7, affliction = 6, demonology = 6, destruction = 6, shadow = 6, balance = 7, elemental = 4,
  holy = 2, protection = 2, retribution = 2, discipline = 2}
local CLASS_SCHOOLS = {PALADIN = {2}, MAGE = {5, 3, 7}, WARLOCK = {6, 3}, PRIEST = {6, 2}, DRUID = {7, 4}, SHAMAN = {4, 3, 5}}
local function pct(v, d) if not v then return nil end return string.format("%." .. (d or 1) .. "f%%", v) end
local function f1(v) return NS.f1 and NS.f1(v) or string.format("%.1f", v) end
local function n0(v) if not v then return nil end v = math.floor(v + 0.5); return BreakUpLargeNumbers and BreakUpLargeNumbers(v) or tostring(v) end

-- ---------------------------------------------------------------- spells: heals and damage, worked out
-- Base amounts, spell power coefficients, ticks and mana come from the game's own spell files (Data.lua's spells,
-- built by tools/build_spells.py from WoWSims Forever's copy). Cast time, mana cost, spell power, healing, crit and
-- hit are read live. Crits: spells and heals 150%, melee and ranged 200% (WoWSims Forever, Spell.CritDamageMultiplier).
-- Spell miss against a boss 3 levels up: 17% before hit, 1% always misses (references/forever/STATS.md in the D:\git workspace). Damage-raising talents and
-- set bonuses aren't counted, nor ticks of a DoT or HoT critting: the sheet labels these numbers as estimates.
local SM = {FIGHTS = {60, 180, 300}, BURST = 10}
local SCHOOL_IDX = {[1] = 1, [2] = 2, [4] = 3, [8] = 4, [16] = 5, [32] = 6, [64] = 7}
SM.SCHOOL_IDX = SCHOOL_IDX
SM.CRIT_SPELL, SM.CRIT_MELEE = 1.5, 2.0
SM.GCD = 1.5
-- spells that only work some of the time: shown, but left out of burst and sustained
SM.ONLY = {["Exorcism"] = "undead and demons only", ["Holy Wrath"] = "undead and demons only", ["Hammer of Wrath"] = "below 20% health only"}
-- the rank you know: its id, the game's spell info, and its row in Data.lua
function SM.find(name, cls, lvl)
  local info = C_Spell and C_Spell.GetSpellInfo and V(C_Spell.GetSpellInfo, name)
  if type(info) ~= "table" then
    local sid, castMs, icon
    if GetSpellInfo then local r = {V(GetSpellInfo, name)}; icon, castMs, sid = r[3], r[4], r[7] end
    info = sid and {spellID = sid, castTime = castMs, iconID = icon} or nil
  end
  local id = info and info.spellID
  if not id then return nil end
  if IsPlayerSpell and not V(IsPlayerSpell, id) then return nil end
  local all = NS.D and NS.D.spells or {}
  local d = all[id]
  if not d then
    -- an id the data doesn't know: the highest rank of that name you could have at your level
    for _, s in pairs(all) do
      if s.n == name and s.cls == cls and s.lvl <= (lvl or 60) and (not d or s.lvl > d.lvl) then d = s end
    end
  end
  return id, info, d
end
-- an effect's amount at your level, and half its roll
local function amountAt(fx, lvl)
  local top = (fx.ml and fx.ml > 0) and math.min(lvl, fx.ml) or lvl
  return fx.b + math.max(0, top - (fx.bl or lvl)) * (fx.ppl or 0), math.abs(fx.b) * (fx.v or 0) / 2
end
-- one spell, for "heal" or "damage": nil when you don't know it
function SM.work(name, kind, x)
  local r = x.r
  local lvl = r.level or 60
  local id, info, d = SM.find(name, x.cls, lvl)
  if not id then return nil end
  local w = {name = name, id = id, icon = info.iconID or 134400, rank = d and d.r, only = SM.ONLY[name]}
  local school = d and SCHOOL_IDX[d.s] or 2
  local heal = kind == "heal"
  local power = heal and (r.heal or 0) or (V(GetSpellBonusDamage, school) or r.holy or 0)
  w.power = power
  w.crit = V(GetSpellCritChance, school) or r.scrit or 0
  -- your chance to land it: heals always land; spells against the boss, 1% always misses
  if heal then w.land = 1
  else
    local over = math.max(0, (x.boss or 63) - lvl)
    local miss = over >= 3 and 17 or (4 + over)
    w.land = math.min(99, 100 - miss + (r.spellHit or 0)) / 100
  end
  -- time: the cast (live, with haste and talents), a channel's length; never under the global cooldown
  local cast = (info.castTime or 0) / 1000
  w.channel = d and d.ch or false
  if w.channel and cast == 0 then cast = (d.dur or 0) / 1000 end
  w.cast, w.time = cast, math.max(cast, SM.GCD)
  w.cd = d and (d.cd or 0) / 1000 or 0
  local pc = C_Spell and C_Spell.GetSpellPowerCost and V(C_Spell.GetSpellPowerCost, id)
  if type(pc) == "table" and type(pc[1]) == "table" and pc[1].cost then w.cost = pc[1].cost
  elseif d and d.mana and d.mana > 0 then w.cost = d.mana
  elseif d and d.pct and d.pct > 0 then
    -- a share of base mana (Arcane Blast): your mana less Intellect's, roughly
    w.cost, w.costGuess = d.pct / 100 * math.max(0, (r.mana or 0) - (x.manaFromInt or 0)), true
  end
  -- the amounts: what lands at once (it can crit) and what ticks (it doesn't)
  local lo, hi, tick, ticks, dur, absorb, whole, direct = 0, 0, 0, 0, 0, nil, false, false
  local want = heal and {heal = 1, hot = 2, absorb = 3, whole = 4} or {dmg = 1, dot = 2}
  for _, fx in ipairs(d and d.fx or {}) do
    local k = want[fx.k]
    if k then
      local a, half = amountAt(fx, lvl)
      local bonus = power * (fx.c or 0)
      if k == 1 then
        -- n: bolts a channel fires (Penance's three)
        local nb = fx.n or 1
        lo, hi, direct = lo + nb * (a - half + bonus), hi + nb * (a + half + bonus), true
        if nb > 1 then w.bolts = nb end
      elseif k == 2 then
        tick = tick + a + bonus; ticks = math.max(ticks, fx.t or 1); dur = math.max(dur, (fx.t or 1) * (fx.p or 3000) / 1000)
      elseif k == 3 then absorb = (absorb or 0) + a + bonus
      else whole = true end
    end
  end
  if not d then
    -- not in the data: the tooltip's "X to Y" plus your power at its cast-time share (cast / 3.5s, 1.5s at least)
    local desc = C_Spell and C_Spell.GetSpellDescription and V(C_Spell.GetSpellDescription, id)
    local a, b = tostring(desc or ""):match("(%d+) to (%d+)")
    a, b = tonumber(a), tonumber(b)
    if not a then return nil end
    local coeff = math.min(3.5, math.max(1.5, cast)) / 3.5
    lo, hi, direct, w.guess = a + power * coeff, b + power * coeff, true, true
  end
  if whole then w.whole = r.hp; return w end
  -- a heal of a token 1 (Swiftmend's, which eats a HoT) says nothing on its own
  if direct and hi <= 2 then direct = false end
  if not direct and ticks == 0 and not absorb then return nil end
  w.direct = direct
  local now = 0
  if direct then
    w.lo, w.hi, w.avg = lo, hi, (lo + hi) / 2
    w.hiCrit = hi * SM.CRIT_SPELL
    now = w.avg * (1 + math.min(100, w.crit) / 100 * (SM.CRIT_SPELL - 1))
  end
  if ticks > 0 then w.tick, w.ticks, w.dur, w.overTime = tick, ticks, dur, tick * ticks end
  if absorb then w.absorb = absorb; now = now + absorb end
  -- expected per cast: lands x (what lands at once, crits averaged in, plus every tick)
  w.per = w.land * (now + (w.overTime or 0))
  if w.per <= 0 then return nil end
  w.rate = w.per / w.time
  if w.cost and w.cost > 0 then w.perMana = w.per / w.cost end
  -- a DoT or HoT (not a channel) is kept up, not cast again before it ends; a shield waits out Weakened Soul
  if ticks > 0 and not w.channel then w.keep = dur end
  if absorb then w.keep = 15 end
  return w
end
-- every spell of a kind you know, worked out
function SM.list(kind, x)
  local L = NS.D and NS.D.spellList and NS.D.spellList[x.cls]
  local out = {}
  for _, name in ipairs(L and L[kind] or {}) do
    local ok, w = pcall(SM.work, name, kind, x)
    if ok and w then table.insert(out, w)
    elseif not ok and NS.report then NS.report(name .. "'s numbers", w) end
  end
  return out
end
-- A fight of T seconds on one target. Each cast goes to the ready spell worth the most per second of casting;
-- with mana counted, only among spells your mana keeps up to the end of the fight (mana left plus regen over the
-- time left), else the one that gives the most per mana. Ticks past the end don't count.
-- Returns the amount per second, the casting time each spell got, and when mana ran out (without mana counted).
function SM.sim(list, T, mana, regen, useMana)
  local pool = {}
  for _, w in ipairs(list) do if w.per and not w.only and not w.whole then table.insert(pool, w) end end
  if #pool == 0 then return nil end
  local t, m, total, oom = 0, mana or 0, 0, nil
  local ready, kept, share = {}, {}, {}
  local function worth(w, left)
    if w.keep and not w.direct and w.dur and w.dur > left then return w.per * left / w.dur end
    return w.per
  end
  local n = 0
  while t < T - 0.001 and n < 5000 do
    n = n + 1
    local left = T - t
    local budget = useMana and (m + (regen or 0) * left) / left or math.huge
    local best, bestV, thrift, thriftV
    for _, w in ipairs(pool) do
      local cost = w.cost or 0
      if (ready[w] or 0) <= t + 0.001 and (kept[w] or 0) <= t + 0.001 and (not useMana or m >= cost) then
        local v = worth(w, left)
        if cost / w.time <= budget + 1e-6 and (not best or v / w.time > bestV) then best, bestV = w, v / w.time end
        local pm = cost > 0 and v / cost or math.huge
        if not thrift or pm > thriftV then thrift, thriftV = w, pm end
      end
    end
    local w = best or thrift
    if not w then
      -- nothing ready or affordable: wait for the next cooldown, or a second of regen
      local step = 1
      for _, p in ipairs(pool) do
        local at = math.max(ready[p] or 0, kept[p] or 0)
        if at > t + 0.001 then step = math.min(step, at - t) end
      end
      t = t + step; m = math.min(mana or 0, m + (regen or 0) * step)
    else
      total = total + worth(w, left)
      m = m - (w.cost or 0)
      if m < 0 and not oom then oom = t end
      ready[w] = t + math.max(w.cd or 0, w.time)
      if w.keep then kept[w] = t + w.keep end
      share[w] = (share[w] or 0) + w.time
      t = t + w.time
      m = m + (regen or 0) * w.time
      if useMana then m = math.min(mana, m) end
    end
  end
  return total / T, share, oom
end
-- the spells a sim leaned on, most-cast first: "60% Flash of Light, 40% Holy Light"
function SM.mix(share)
  local L, sum = {}, 0
  for w, s in pairs(share or {}) do table.insert(L, {w.name, s}); sum = sum + s end
  table.sort(L, function(a, b) return a[2] > b[2] end)
  local out = {}
  for i = 1, math.min(3, #L) do
    local p = math.floor(L[i][2] / math.max(0.001, sum) * 100 + 0.5)
    if p >= 5 then table.insert(out, p .. "% " .. L[i][1]) end
  end
  return table.concat(out, ", ")
end
NS.spellMath = SM

-- What a swing does against you: miss, dodge, parry, block, crit, crush, hit, for an enemy `over` levels above you.
local function swingTable(r, over)
  local lvl = r.level or 60
  local skillGap = r.def - 5 * (lvl + over)
  local drop = over * 5 * 0.04
  local s = {}
  s.miss = math.max(0, 5 + skillGap * 0.04)
  s.dodge = math.max(0, (r.dodgeSheet or 0) - drop)
  s.parry = (r.parrySheet or 0) > 0 and math.max(0, r.parrySheet - drop) or 0
  s.block = (r.blockSheet or 0) > 0 and math.max(0, r.blockSheet - drop) or 0
  s.crit = math.max(0, 5 - skillGap * 0.04)
  local used = s.miss + s.dodge + s.parry + s.block + s.crit
  s.crush = over >= 3 and math.max(0, math.min(15, 100 - used)) or 0
  s.hit = math.max(0, 100 - used - s.crush)
  s.avoid = s.miss + s.dodge + s.parry + s.block
  return s
end

-- Your white swings at a boss (WoWSims Forever's attack table, sim/core/target.go): with your weapon skill's bonus
-- over 5 x your level, against a boss up to 3 levels over you. Glances: 10% + 2% a level-skill point (40% at +3),
-- for 65% damage at no bonus skill (more with it). The boss takes 3% off your crit at +3, and up to 1.8% more
-- of crit that isn't your base or Agility's. Expertise takes dodge off first (6.5%), and parry from the front (14%).
local function meleeTable(x, front)
  local t, r = x.t, x.r
  local lvl = r.level or 60
  local diff = math.min(3, math.max(0, x.boss - lvl))
  local bonus = (x.wskill or 5 * lvl) - 5 * lvl
  local sd = 5 * diff - bonus
  local base = 5 * diff - math.min(bonus, 0)
  local m = {}
  m.glance = math.min(100, math.max(0, 10 + base * 2))
  local gmin = math.min(0.91, math.max(0.01, 1.3 - 0.05 * sd))
  local gmax = math.min(0.99, math.max(0.2, 1.2 - 0.03 * sd))
  m.glanceDmg = (gmin + gmax) / 2
  -- the released game works glancing out itself from your weapon skill and the enemy's defense (both as fractions):
  -- GetGlancingBlowChance / GetGlancingBlowPenalty(skill, defense); the formula above is for clients without them
  local skill, edef = x.wskill or 5 * lvl, 5 * (lvl + diff)
  local okC, gc = pcall(function() return GetGlancingBlowChance and GetGlancingBlowChance(skill, edef) end)
  if okC and type(gc) == "number" and not (NS.Live and NS.Live.issecret and NS.Live.issecret(gc)) then m.glance = math.max(0, math.min(100, gc * 100)); m.glanceGame = true end
  local okP, gp = pcall(function() return GetGlancingBlowPenalty and GetGlancingBlowPenalty(skill, edef) end)
  if okP and type(gp) == "number" and not (NS.Live and NS.Live.issecret and NS.Live.issecret(gp)) then m.glanceDmg = math.max(0, math.min(1, 1 - gp)) end
  local aura = math.max(0, (r.mcrit or 0) - (x.critFromAgi or 0))
  m.supp = (base > 0 and base * 0.2 or 0) + (diff >= 3 and math.min(1.8, aura) or 0)
  -- a dual-wielder's white swings miss more (to 27% at +3)
  m.miss = math.max(0, ((t.dw and t.dwCap) or t.hitCap or 8) - (t.hit or 0))
  m.dodge = math.max(0, 6.5 - (t.ex or 0))
  m.parry = front and math.max(0, 14 - (t.ex or 0)) or 0
  m.cap = 100 - m.glance - m.miss - m.dodge - m.parry + m.supp
  m.crit = math.max(0, math.min((r.mcrit or 0) - m.supp, 100 - m.glance - m.miss - m.dodge - m.parry))
  m.hit = math.max(0, 100 - m.miss - m.dodge - m.parry - m.glance - m.crit)
  -- what a swing does on average, as a share of a plain hit
  m.mult = (m.hit + m.glance * m.glanceDmg + m.crit * 2) / 100
  m.dps = x.paperDPS and x.paperDPS * m.mult or nil
  return m
end
NS.meleeTable = meleeTable

-- tSim (2.9.63): the sim's numbers (UI's projected plan) in place of the live ones, so every tab shows the gear,
-- enchants and spec you sim. Weapon damage, haste and the client's conversions stay live.
local function simLive(t)
  local L = t.live or {}
  local r = {}
  for k, v in pairs(L) do r[k] = v end
  r.defMod = (t.def or 0) - (r.defBase or 300)
  r.def = t.def
  local function shift(sheet, k) if (r[sheet] or 0) > 0 or (t[k] or 0) > (L[k] or 0) then r[sheet] = math.max(0, (r[sheet] or 0) + (t[k] or 0) - (L[k] or 0)) end end
  shift("dodgeSheet", "dodge"); shift("parrySheet", "parry"); shift("blockSheet", "block")
  for _, k in ipairs({"str", "agi", "sta", "int", "spi", "ap", "bv", "hp", "armor", "mana", "spellHit", "heal", "mcrit", "scrit", "holy", "hit", "ex"}) do
    if type(t[k]) == "number" then r[k] = t[k] end
  end
  if type(t.mp5) == "number" then r.regenIn = t.mp5 / 5 end
  return r
end
local function snapshot(tSim)
  local t = tSim or NS.liveStats()
  local r = tSim and simLive(tSim) or t.live or {}
  local cls = select(2, UnitClass("player")) or "PALADIN"
  local x = {t = t, r = r, cls = cls, boss = NS.DB().cfg.boss}
  x.str, x.agi, x.sta, x.int, x.spi = r.str or 0, r.agi or 0, r.sta or 0, r.int or 0, r.spi or 0
  x.perSta = V(UnitHPPerStamina, "player") or 15
  local dfa = V(GetDodgeChanceFromAttribute)
  x.dodgeFromAgi = dfa and dfa * 100 or x.agi / 20
  -- the client's conversions give fractions (GetCritChanceFromStat(2, agi) = 0.041 for 4.1%)
  local cfa = V(GetCritChanceFromStat, 2, x.agi)
  x.critFromAgi = cfa and cfa * 100 or x.agi / 19.8
  local sfi = V(GetSpellCritChanceFromStat, 4, x.int)
  x.scritFromInt = sfi and sfi * 100 or x.int / 59.9
  x.apFromStrLive = V(GetAttackPowerForStat, 1, x.str)
  x.manaFromInt = math.min(20, x.int) + math.max(0, x.int - 20) * 15
  x.hpFromSta = math.min(20, x.sta) + math.max(0, x.sta - 20) * x.perSta
  x.apFromStr = x.apFromStrLive or x.str * (CLASS_AP_STR[cls] or 1)
  x.apFromAgi = x.agi * (CLASS_AP_AGI[cls] or 0)
  x.bvFromStr = BLOCKERS[cls] and math.floor(x.str / 20) or 0
  -- spell power in the school your spec casts in (your class's best school if the spec has none); holy for the rest
  local S = NS.spec and NS.spec() or {}
  local school = (S.class == cls and SPEC_SCHOOL[S.key or ""]) or nil
  if cls ~= "PALADIN" and school == 2 and cls ~= "PRIEST" then school = nil end
  local best, bestSchool = nil, nil
  for _, i in ipairs(school and {school} or CLASS_SCHOOLS[cls] or {2}) do
    local v = V(GetSpellBonusDamage, i)
    if type(v) == "number" and (not best or v > best) then best, bestSchool = v, i end
  end
  x.sp = best or r.holy or 0
  x.spSchool = SCHOOL_NAME[bestSchool or school or 2] or "Holy"
  local spMana = V(GetManaRegenFromSpirit)
  x.mp5FromSpi = spMana and spMana * 5 or x.spi / 4 + 3
  -- per second; standing regen is a quarter lower than sitting
  local spHp = V(GetHealthRegenFromSpirit)
  x.hp5FromSpi = spHp and spHp * 0.75 * 5 or x.spi * 0.75
  -- offense
  local minD, maxD, minOff, maxOff = V(UnitDamage, "player")
  local speed, offSpeed = V(UnitAttackSpeed, "player")
  x.minD, x.maxD, x.speed = minD, maxD, speed
  if minOff and maxOff and maxOff > 0 and offSpeed and offSpeed > 0 then x.minOff, x.maxOff, x.offSpeed = minOff, maxOff, offSpeed end
  x.paperDPS = (minD and maxD and speed and speed > 0) and ((minD + maxD) / 2 / speed) or nil
  local wb, wm = V(UnitAttackBothHands, "player")
  x.wskill = wb and (wb + (wm or 0)) or nil
  x.haste = V(GetMeleeHaste) or 0
  x.ranged = NS.Live.hasRangedWeapon and NS.Live.hasRangedWeapon() or false
  -- defense extras
  x.s60, x.sBoss = swingTable(r, 0), swingTable(r, x.boss - (r.level or 60))
  local res = {}
  local bestRes = 0
  for i, k in ipairs({"rFire", "rNature", "rFrost", "rShadow", "rArcane"}) do
    local v = r[k] or 0
    local m = math.min(75, v / (5 * x.boss) * 75)
    res[i] = {v, m}
    if m > bestRes then bestRes = m end
  end
  x.res, x.bestRes = res, bestRes
  x.ehpSpell = (t.hp or 0) / (1 - bestRes / 100)
  -- gear
  local _, ilvl = V(GetAverageItemLevel)
  x.ilvl = ilvl
  local low = 1
  for inv = 1, 18 do
    local cur, max = V(GetInventoryItemDurability, inv)
    if cur and max and max > 0 then low = math.min(low, cur / max) end
  end
  x.durability = low * 100
  return x
end

NS.sheetSnapshot = snapshot -- for tests and /lab check
-- (2.9.32) DPS shows the damage you do: ranged for a Hunter; caster for a Mage, Warlock or Priest, and for a Balance
-- druid or Elemental shaman; melee for a Rogue or Warrior and the other hybrid trees, unless your gear carries more spell
-- damage than half your attack power (a Shockadin): caster then
local CASTER_CLASS = {MAGE = true, WARLOCK = true, PRIEST = true}
local function dpsKind(x)
  if x.cls == "HUNTER" then return "ranged" end
  if CASTER_CLASS[x.cls] then return "caster" end
  if x.cls == "ROGUE" or x.cls == "WARRIOR" then return "melee" end
  local S = NS.spec and NS.spec()
  if S and S.role == "caster" then return "caster" end
  if S and S.role == "melee" then return "melee" end
  local sp, ap = x.sp or 0, (x.r and x.r.ap) or 0
  return (sp > 0 and sp * 2 >= ap) and "caster" or "melee"
end
NS.sheetDpsKind = dpsKind
local function role(x, pick)
  -- older saves picked Melee or Caster: both are DPS now
  if pick == "melee" or pick == "caster" or pick == "ranged" then pick = "dps" end
  if pick == "dps" then return dpsKind(x) end
  -- a role you picked, if your class can play it (a Mage's sheet never shows as Tank)
  if pick and pick ~= "auto" and (not NS.canPlay or NS.canPlay(pick, x.cls)) then return pick end
  -- your spec's role (from talent points, or the spec you picked); a Feral druid tanks in Bear Form
  local S = NS.spec and NS.spec()
  if S and (S.points > 0 or not S.auto) then
    if x.cls == "DRUID" and S.role == "melee" and NS.inTankStance and NS.inTankStance("DRUID") then return "tank" end
    if S.role == "melee" or S.role == "caster" then return dpsKind(x) end
    return S.role
  end
  -- no talents yet: your stance and gear, among the roles your class plays
  if NS.guessRole then return NS.guessRole(x.r, x.cls) end
  return "melee"
end
NS.sheetRole = role -- for tests

-- (3.4.0) the six headline tiles: the stats each role leans on most, in order. An entry with weight keys shows only
-- when the goal's weights (your own set too) give one of them more than 0; with no weights for the role, the list's
-- own order counts. Entries left out fill in after, so there are always six. blocker: shield classes only; noBlock: the rest.
local SIX = {
  tank = {{"def"}, {"avoid"}, {"ehp"}, {"block", {"bl", "bv"}, blocker = true}, {"dodge", {"dg", "ag"}, noBlock = true},
    {"hit", {"hi"}}, {"ex", {"ex"}}, {"armor", {"ar"}}},
  melee = {{"paper"}, {"hit", {"hi"}}, {"ex", {"ex"}}, {"crit", {"cr"}}, {"haste", {"hs"}}, {"ap", {"ap", "sr", "fap"}},
    {"agi", {"ag"}}, {"str", {"sr"}}},
  ranged = {{"rdps"}, {"rhit", {"hi"}}, {"rcrit", {"cr"}}, {"rhaste", {"hs"}}, {"rap", {"rap", "ap"}}, {"agi", {"ag"}},
    {"int", {"in"}}},
  caster = {{"sp"}, {"shit", {"hi"}}, {"scrit", {"cr"}}, {"shaste", {"hs"}}, {"mana", {"in"}}, {"mp5", {"mp", "sv"}},
    {"spen", {"spn"}}, {"spi", {"sv"}}},
  healer = {{"heal"}, {"hcrit", {"cr"}}, {"shaste", {"hs"}}, {"mana", {"in"}}, {"mp5", {"mp", "sv"}}, {"spi", {"sv"}},
    {"int", {"in"}}, {"hp", {"st"}}},
}
NS.SHEET_SIX = SIX
-- rl: tank, healer, melee, ranged or caster; w: the goal's weights (nil or empty: the list's order)
function NS.sheetSix(rl, cls, w)
  local list = SIX[rl] or SIX.tank
  local any = false
  for _, v in pairs(w or {}) do if type(v) == "number" and v ~= 0 then any = true; break end end
  local out, later = {}, {}
  for _, e in ipairs(list) do
    local fits = not (e.blocker and not BLOCKERS[cls]) and not (e.noBlock and BLOCKERS[cls])
    if fits then
      local keep = not e[2] or not any
      if not keep then for _, k in ipairs(e[2]) do if type(w[k]) == "number" and w[k] > 0 then keep = true end end end
      if keep and #out < 6 then table.insert(out, e[1]) elseif not keep then table.insert(later, e[1]) end
    end
  end
  for _, id in ipairs(later) do if #out >= 6 then break end; table.insert(out, id) end
  return out
end
-- the weights behind the role: your goal's when it's for that role, else your spec's first goal for it (nil: none)
local SIX_GOAL_ROLE = {tank = "tank", healer = "heal", melee = "dps", ranged = "dps", caster = "dps"}
function NS.sheetSixWeights(rl)
  local W, D = NS.W, NS.D
  if not (W and W.current and D and D.goals) then return nil end
  local want = SIX_GOAL_ROLE[rl]
  local ok, g, list = pcall(W.current)
  if not ok then return nil end
  local function roleOf(k) if k == "avoid" then return "tank" end; local G = D.goals[k]; return G and G.role end
  if g and roleOf(g) == want then return W.get(g), g end
  for _, e in ipairs(list or {}) do if roleOf(e[1]) == want then return W.get(e[1]), e[1] end end
  return nil
end

-- ---------------------------------------------------------------- the sheet
function NS.makeSheet(K, parent, W0, H0, opts)
  local C = K.C
  local o = {}
  local f = CreateFrame("Frame", opts.name, parent)
  f:SetSize(W0, H0)
  f:EnableMouse(true)
  f:Hide()
  o.frame = f
  -- (3.15.0) a Soft Slate card like every other page: rounded, the neutral outline, a divider under the title. It was a
  -- square panel with a line in the theme's colour round it. On a page (WoWSims data) it lets the art through like the
  -- other cards; the flyouts and the character screen's sheet stay solid, since they sit outside the window.
  local skin = NS.skin
  f.solid = not opts.raw
  K.dress(f, C.card, f.solid and 1 or (skin and skin.cardA) or 1, C.edge, 1, 12)
  if not f.solid and skin and skin.cards and f.bg then skin.cards[#skin.cards + 1] = {f, f.bg, C.card} end
  local top = K.tex(f, "ARTWORK", C.edge, 1)
  top:SetPoint("TOPLEFT", 12, -58); top:SetPoint("TOPRIGHT", -12, -58); top:SetHeight(1)
  o.divider = top
  local tt = K.text(f, 22, C.text, "", K.TITLEFONT); tt:SetPoint("TOPLEFT", 16, -10); tt:SetText(opts.title or "Stat sheet")
  local st = K.text(f, 10, C.mute); st:SetPoint("TOPLEFT", tt, "BOTTOMLEFT", 1, -2)
  st:SetPoint("RIGHT", f, "RIGHT", -16, 0); st:SetJustifyH("LEFT"); st:SetWordWrap(false)
  if opts.onClose then
    local xb = CreateFrame("Button", nil, f)
    xb:SetSize(24, 24); xb:SetPoint("TOPRIGHT", -10, -10)
    xb.t = K.text(xb, 14, C.mute); xb.t:SetPoint("CENTER"); xb.t:SetText(opts.closeText or "x")
    xb:SetScript("OnClick", opts.onClose)
  end
  local IW = W0 - 24
  -- tabs
  local TABS = {{"over", "Overview"}, {"def", "Defense"}, {"off", "Offense"}, {"heal", "Healing"}, {"gear", "Gear"}, {"tal", "Talents"}}
  local tabBtns = {}
  local tw = IW / #TABS
  for i, tb in ipairs(TABS) do
    local b = CreateFrame("Button", nil, f)
    b:SetSize(tw, 24); b:SetPoint("TOPLEFT", 12 + (i - 1) * tw, -62)
    b.t = K.text(b, 11, C.mute); b.t:SetPoint("CENTER"); b.t:SetText(tb[2])
    b.u = K.tex(b, "OVERLAY", C.line); b.u:SetPoint("BOTTOMLEFT", 6, 0); b.u:SetPoint("BOTTOMRIGHT", -6, 0); b.u:SetHeight(2); b.u:Hide()
    local hl = K.tex(b, "HIGHLIGHT", {1, 1, 1}, 0.05); hl:SetAllPoints()
    b:SetScript("OnClick", function() NS.DB().cfg.sheetTab = tb[1]; o.draw() end)
    tabBtns[tb[1]] = b
  end
  -- show as
  local sa = K.text(f, 10, C.mute); sa:SetPoint("TOPLEFT", 14, -96); sa:SetText("SHOW AS")
  local ROLES = {{"auto", "Auto"}, {"tank", "Tank"}, {"dps", "DPS"}, {"healer", "Healer"}}
  local DPSKIND = {melee = true, ranged = true, caster = true}
  local roleBtns = {}
  local rw = (IW - 62) / #ROLES
  for i, rl in ipairs(ROLES) do
    local b = K.button(f, rl[2], rw - 1, 20)
    b.t:SetFont(K.FONT, 10, "")
    b:SetPoint("TOPLEFT", 74 + (i - 1) * rw, -92)
    b:SetScript("OnClick", function() NS.DB().cfg.sheetRole = rl[1]; o.draw() end)
    roleBtns[rl[1]] = b
  end
  f.roleBtns = roleBtns -- for tests
  -- only the roles your class can play: a Mage sees Auto and Caster, a Warrior Auto, Tank and Melee
  local function layRoles(cls)
    local shown = {}
    for _, rl in ipairs(ROLES) do
      local ok = rl[1] == "auto" or not NS.canPlay or NS.canPlay(rl[1], cls)
      roleBtns[rl[1]]:SetShown(ok and not opts.sims)
      if ok then table.insert(shown, rl[1]) end
    end
    local w = rw
    for i, k in ipairs(shown) do
      local b = roleBtns[k]
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", 74 + (i - 1) * w, -92); b:SetWidth(w - 1)
    end
  end
  -- (3.4.0) six headline tiles, two rows of three: the six stats the role you show the sheet as leans on most
  local tiles = {}
  local tW, tH = (IW - 8) / 3, 54
  for i = 1, 6 do
    local c = K.card(f, tW, tH, C.card2)
    c:SetPoint("TOPLEFT", 12 + ((i - 1) % 3) * (tW + 4), -120 - math.floor((i - 1) / 3) * (tH + 4))
    c.l = K.text(c, 9, C.mute); c.l:SetPoint("TOPLEFT", 8, -6)
    c.v = K.text(c, 16, C.text); c.v:SetPoint("TOPLEFT", 8, -18)
    -- (2.9.21) while Sim is on: what the sim gains (green) or loses (red) against what you wear, beside the number
    c.d = K.text(c, 10, C.text); c.d:SetPoint("BOTTOMLEFT", c.v, "BOTTOMRIGHT", 5, 1)
    c.s = K.text(c, 9, C.mute); c.s:SetPoint("TOPLEFT", 8, -38); c.s:SetWidth(tW - 14); c.s:SetJustifyH("LEFT"); c.s:SetWordWrap(false)
    tiles[i] = c
  end
  -- live from the game; while Sim is on, the tiles and Attributes show the sim'd character, with its change against what you wear
  o.tiles, o.st = tiles, st -- for tests (each tile's change is c.d)
  local bare = opts.sims or opts.raw
  local list = K.scroller(f, W0 - 16, bare and (H0 - 70) or (H0 - 242))
  list:SetPoint("TOPLEFT", 10, bare and -66 or -238)
  -- a sheet whose height changes (the character screen's) lets its list follow the bottom edge
  if opts.fill then list:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -6, 8) end
  if bare then
    for _, b in pairs(tabBtns) do b:Hide() end
    for _, b in pairs(roleBtns) do b:Hide() end
    sa:Hide()
    for _, c in ipairs(tiles) do c:Hide() end
  end
  local SR = W0 - 30
  local body = list.child

  -- widget pools: every draw lays the tab out again, reusing frames
  local pools, used = {}, {}
  local function get(kind, make)
    local p = pools[kind] or {}; pools[kind] = p
    used[kind] = (used[kind] or 0) + 1
    local w = p[used[kind]]
    if not w then w = make(); p[used[kind]] = w end
    w:ClearAllPoints(); w:Show()
    return w
  end
  local MAKE = {}
  function MAKE.sec()
    local h = CreateFrame("Button", nil, body); h:SetSize(SR, 26)
    h.a = K.text(h, 12, C.line); h.a:SetPoint("BOTTOMLEFT", 2, 5)
    h.l = K.text(h, 13, C.text); h.l:SetPoint("LEFT", h.a, "RIGHT", 5, 0)
    local ln = K.tex(h, "ARTWORK", C.line, 0.3); ln:SetPoint("BOTTOMLEFT"); ln:SetPoint("BOTTOMRIGHT"); ln:SetHeight(1)
    h:SetScript("OnClick", function(self)
      local fo = NS.DB().cfg.sheetFold or {}; NS.DB().cfg.sheetFold = fo
      -- a section that starts closed keeps an explicit false once you open it
      local now = not self.folded
      if now then fo[self.key] = true elseif self.shut then fo[self.key] = false else fo[self.key] = nil end
      o.draw()
    end)
    return h
  end
  -- a row's label wraps onto more lines beside its value, rather than running under it or being cut off
  function MAKE.row()
    local r = CreateFrame("Frame", nil, body); r:SetSize(SR, 20)
    r.bg = K.tex(r, "BACKGROUND", {1, 1, 1}, 0.03); r.bg:SetAllPoints()
    r.l = K.text(r, 12, C.text); r.l:SetPoint("TOPLEFT", 4, -4); r.l:SetJustifyH("LEFT"); r.l:SetWordWrap(true)
    r.v = K.text(r, 12, C.text); r.v:SetPoint("TOPRIGHT", -4, -4); r.v:SetJustifyH("RIGHT")
    return r
  end
  -- a table row: a label (and a muted line under it) and three right-aligned columns
  local GW = 60
  function MAKE.grid()
    local r = CreateFrame("Frame", nil, body); r:SetSize(SR, 20)
    r.bg = K.tex(r, "BACKGROUND", {1, 1, 1}, 0.03); r.bg:SetAllPoints()
    r.l = K.text(r, 12, C.text); r.l:SetPoint("TOPLEFT", 4, -4); r.l:SetJustifyH("LEFT"); r.l:SetWordWrap(true); r.l:SetWidth(SR - 14 - 3 * GW)
    r.s = K.text(r, 10, C.mute); r.s:SetPoint("TOPLEFT", r.l, "BOTTOMLEFT", 0, -2); r.s:SetJustifyH("LEFT"); r.s:SetWordWrap(true); r.s:SetWidth(SR - 14 - 3 * GW)
    r.c = {}
    for i = 1, 3 do
      local c = K.text(r, 12, C.text); c:SetJustifyH("RIGHT"); c:SetWidth(GW)
      c:SetPoint("TOPRIGHT", -4 - (3 - i) * GW, -4)
      r.c[i] = c
    end
    return r
  end
  function MAKE.pair()
    local r = CreateFrame("Frame", nil, body); r:SetSize(SR, 20)
    r.bg = K.tex(r, "BACKGROUND", {1, 1, 1}, 0.03); r.bg:SetAllPoints()
    r.l1 = K.text(r, 12, C.text); r.l1:SetPoint("LEFT", 4, 0)
    r.v1 = K.text(r, 12, C.text); r.v1:SetPoint("RIGHT", r, "CENTER", -8, 0); r.v1:SetJustifyH("RIGHT")
    r.l2 = K.text(r, 12, C.text); r.l2:SetPoint("LEFT", r, "CENTER", 8, 0)
    r.v2 = K.text(r, 12, C.text); r.v2:SetPoint("RIGHT", -4, 0); r.v2:SetJustifyH("RIGHT")
    return r
  end
  function MAKE.bar()
    local r = CreateFrame("Frame", nil, body); r:SetSize(SR, 34)
    r.l = K.text(r, 12, C.text); r.l:SetPoint("TOPLEFT", 4, -2); r.l:SetJustifyH("LEFT"); r.l:SetWordWrap(true)
    r.v = K.text(r, 12, C.text); r.v:SetPoint("TOPRIGHT", -4, -2); r.v:SetJustifyH("RIGHT")
    r.b = K.bar(r, SR - 8, 4); r.b:SetPoint("TOPLEFT", 4, -19)
    r.n = K.text(r, 10, C.mute); r.n:SetPoint("TOPLEFT", 4, -26); r.n:SetWidth(SR - 8); r.n:SetWordWrap(true)
    return r
  end
  function MAKE.stack()
    local r = CreateFrame("Frame", nil, body); r:SetSize(SR, 70)
    r.l = K.text(r, 12, C.text); r.l:SetPoint("TOPLEFT", 4, -2)
    r.v = K.text(r, 12, C.text); r.v:SetPoint("TOPRIGHT", -4, -2); r.v:SetJustifyH("RIGHT")
    r.track = CreateFrame("Frame", nil, r); r.track:SetSize(SR - 8, 12); r.track:SetPoint("TOPLEFT", 4, -20)
    r.segs, r.leg = {}, {}
    for i = 1, 8 do
      r.segs[i] = K.tex(r.track, "ARTWORK", {1, 1, 1})
      local lg = CreateFrame("Frame", nil, r); lg:SetSize((SR - 8) / 3, 13)
      lg.d = K.tex(lg, "ARTWORK", {1, 1, 1}); lg.d:SetSize(8, 8); lg.d:SetPoint("LEFT")
      lg.t = K.text(lg, 10, C.text); lg.t:SetPoint("LEFT", 12, 0)
      r.leg[i] = lg
    end
    return r
  end
  function MAKE.chip()
    local c = CreateFrame("Frame", nil, body); c:SetSize(40, 20)
    c.bg = K.tex(c, "BACKGROUND", C.card2); c.bg:SetAllPoints()
    K.border(c, C.line, 0.25)
    c.t = K.text(c, 11, C.text); c.t:SetPoint("CENTER")
    return c
  end
  function MAKE.card()
    local c = CreateFrame("Frame", nil, body); c:SetSize(SR, 44)
    c.bg = K.tex(c, "BACKGROUND", C.card); c.bg:SetAllPoints()
    K.border(c, C.line, 0.15)
    c.i = K.itemIcon(c, 28); c.i:SetPoint("TOPLEFT", 6, -6); c.i:EnableMouse(true)
    c.i:SetScript("OnEnter", function(self) if self.link then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetHyperlink(self.link); GameTooltip:Show() end end)
    c.i:SetScript("OnLeave", K.hideTip)
    c.t = K.text(c, 12, C.text); c.t:SetPoint("TOPLEFT", 42, -6); c.t:SetPoint("RIGHT", -90, 0)
    c.r = K.text(c, 11, C.mute); c.r:SetPoint("TOPRIGHT", -8, -7); c.r:SetJustifyH("RIGHT")
    c.s = K.text(c, 10, C.mute); c.s:SetPoint("TOPLEFT", 42, -22); c.s:SetWidth(SR - 50); c.s:SetWordWrap(true)
    return c
  end
  function MAKE.note()
    local n = K.text(body, 10, C.mute); n:SetWidth(SR - 8); n:SetWordWrap(true)
    return n
  end
  function MAKE.btn() return K.button(body, "", 110, 22) end
  -- a group header inside a table (the WoWSims data page's Attributes, Attack...), and a picker row's label
  function MAKE.cat()
    local h = CreateFrame("Frame", nil, body); h:SetSize(SR, 20)
    -- (3.15.0) in the theme's colour, like the other pages' headings (it was gold whatever the theme)
    h.t = K.text(h, 10, C.line); h.t:SetPoint("BOTTOMLEFT", 4, 3)
    h.ln = K.tex(h, "ARTWORK", C.line, 0.3); h.ln:SetPoint("BOTTOMLEFT", 4, 0); h.ln:SetPoint("BOTTOMRIGHT", -4, 0); h.ln:SetHeight(1)
    return h
  end
  function MAKE.pickl()
    local t = K.text(body, 10, C.mute); t:SetJustifyH("LEFT"); t:SetWordWrap(false)
    return t
  end
  -- a button wide enough for its label: never narrower than w, never cut off or running into its neighbour
  local function fitBtn(b, label, w)
    b:SetLabel(label)
    local tw = b.t and b.t.GetStringWidth and b.t:GetStringWidth()
    if type(tw) ~= "number" or tw <= 0 then tw = #label * 7 end
    local bw = math.max(w, math.floor(tw + 20))
    b:SetWidth(bw)
    return bw
  end
  -- a table row: a label, then columns left to right (widths, right-aligned unless the width is negative)
  function MAKE.cols()
    local r = CreateFrame("Frame", nil, body); r:SetSize(SR, 20)
    r.bg = K.tex(r, "BACKGROUND", {1, 1, 1}, 0.03); r.bg:SetAllPoints()
    r.l = K.text(r, 12, C.text); r.l:SetPoint("LEFT", 4, 0)
    r.c = {}
    for i = 1, 7 do r.c[i] = K.text(r, 11, C.text); r.c[i]:SetWordWrap(false) end
    return r
  end

  local PICKL = 104 -- the picker rows' label column
  -- one layout pass: a list of entries, stacked top to bottom
  local function layout(spec)
    used = {}
    local y, folded = 0, false
    local fold = NS.DB().cfg.sheetFold or {}
    for _, e in ipairs(spec) do
      local k = e[1]
      if k == "sec" then
        local h = get("sec", MAKE.sec)
        -- {"sec", title, true}: a section that starts closed until you open it
        h.key, h.shut = e[2], e[3] and true or nil
        if fold[e[2]] == nil then folded = e[3] and true or false else folded = fold[e[2]] and true or false end
        h.folded = folded
        h.a:SetText(folded and ">" or "v"); h.l:SetText(e[2])
        h:SetPoint("TOPLEFT", 0, -y); y = y + 30
      elseif folded then
        -- skipped
      elseif k == "row" then
        local r = get("row", MAKE.row)
        r.v:SetText(e[4] or (GREY .. "-|r"))
        local c = e[5] or C.text; r.v:SetTextColor(c[1], c[2], c[3])
        local vw = r.v:GetStringWidth() or 60
        r.l:SetWidth(math.max(90, SR - 16 - vw))
        r.l:SetText(e[2] .. (e[3] and e[3] ~= "" and ("  " .. GREY .. e[3] .. "|r") or ""))
        local h = math.max(20, (r.l:GetStringHeight() or 12) + 8)
        r:SetHeight(h)
        r:SetPoint("TOPLEFT", 0, -y); y = y + h + 1
      elseif k == "grid" then
        -- {"grid", label, {three cells}, sub, colour, head}
        local r = get("grid", MAKE.grid)
        local head = e[6]
        r.bg:SetShown(not head)
        local lc = head and C.mute or C.text
        r.l:SetTextColor(lc[1], lc[2], lc[3]); r.l:SetText(e[2] or "")
        for i = 1, 3 do
          local cc = head and C.mute or (i == 3 and e[5]) or C.text
          r.c[i]:SetTextColor(cc[1], cc[2], cc[3]); r.c[i]:SetText(e[3][i] or "")
        end
        local h = 8 + ((e[2] and e[2] ~= "") and (r.l:GetStringHeight() or 12) or 12)
        if e[4] and e[4] ~= "" then r.s:Show(); r.s:SetText(e[4]); h = h + (r.s:GetStringHeight() or 11) + 2 else r.s:Hide() end
        h = math.max(head and 18 or 20, h)
        r:SetHeight(h)
        r:SetPoint("TOPLEFT", 0, -y); y = y + h + 1
      elseif k == "pair" then
        local r = get("pair", MAKE.pair)
        r.l1:SetText(e[2]); r.v1:SetText(e[3] or "-"); r.l2:SetText(e[4] or ""); r.v2:SetText(e[5] or "")
        local c1, c2 = e[6] or C.text, e[7] or C.text
        r.v1:SetTextColor(c1[1], c1[2], c1[3]); r.v2:SetTextColor(c2[1], c2[2], c2[3])
        r:SetPoint("TOPLEFT", 0, -y); y = y + 21
      elseif k == "bar" then
        local r = get("bar", MAKE.bar)
        r.v:SetText(e[3] or "-")
        r.l:SetWidth(math.max(90, SR - 16 - (r.v:GetStringWidth() or 60)))
        r.l:SetText(e[2])
        local lh = math.max(12, r.l:GetStringHeight() or 12)
        local col = e[5] or C.line
        r.b:Set(e[4] or 0, col)
        r.b:ClearAllPoints(); r.b:SetPoint("TOPLEFT", 4, -(lh + 7))
        r.n:ClearAllPoints(); r.n:SetPoint("TOPLEFT", 4, -(lh + 14))
        r.n:SetText(e[6] or "")
        local h = lh + 14 + ((e[6] and e[6] ~= "") and math.max(12, r.n:GetStringHeight() or 12) + 2 or 0)
        r:SetHeight(h)
        r:SetPoint("TOPLEFT", 0, -y); y = y + h + 4
      elseif k == "stack" then
        local r = get("stack", MAKE.stack)
        r.l:SetText(e[2]); r.v:SetText(e[3] or "")
        local x, W = 0, SR - 8
        local segs = {}
        for _, sg in ipairs(e[4]) do if sg[2] > 0.005 then table.insert(segs, sg) end end
        e = {e[1], e[2], e[3], segs}
        for i, sg in ipairs(e[4]) do
          local w = W * math.max(0, sg[2]) / 100
          local s = r.segs[i]
          s:ClearAllPoints()
          if w >= 0.5 then s:Show(); s:SetColorTexture(sg[3][1], sg[3][2], sg[3][3], 1); s:SetPoint("TOPLEFT", r.track, "TOPLEFT", x, 0); s:SetSize(w, 12) else s:Hide() end
          x = x + w
          local lg = r.leg[i]
          lg:ClearAllPoints(); lg:Show()
          lg:SetPoint("TOPLEFT", 4 + ((i - 1) % 3) * (W / 3), -38 - math.floor((i - 1) / 3) * 14)
          lg.d:SetColorTexture(sg[3][1], sg[3][2], sg[3][3], 1)
          lg.t:SetText(sg[1] .. " " .. f1(sg[2]) .. "%")
        end
        for i = #e[4] + 1, 8 do r.segs[i]:Hide(); r.leg[i]:Hide() end
        local h = 40 + math.ceil(#e[4] / 3) * 14
        r:SetHeight(h)
        r:SetPoint("TOPLEFT", 0, -y); y = y + h + 6
      elseif k == "chips" then
        local x = 0
        for _, s in ipairs(e[2]) do
          local c = get("chip", MAKE.chip)
          c.t:SetText(s)
          local w = math.floor((c.t:GetStringWidth() or (#s * 6)) + 16)
          if x + w > SR then x = 0; y = y + 24 end
          c:SetSize(w, 20); c:SetPoint("TOPLEFT", x, -y)
          x = x + w + 4
        end
        y = y + 26
      elseif k == "card" then
        local c = get("card", MAKE.card)
        c.i:SetItem(e[2], e[3]); c.i.link = e[8]
        if e[9] ~= nil then c.i.icon:SetDesaturated(e[9]) else c.i.icon:SetDesaturated(false) end
        c.t:SetText(e[4] or ""); c.r:SetText(e[5] or "")
        local col = e[6] or C.mute; c.r:SetTextColor(col[1], col[2], col[3])
        c.s:SetText(e[7] or "")
        local h = math.max(40, 28 + (c.s:GetStringHeight() or 12))
        c:SetHeight(h)
        c:SetPoint("TOPLEFT", 0, -y); y = y + h + 4
      elseif k == "note" then
        local n = get("note", MAKE.note)
        n:SetText(e[2]); n:SetPoint("TOPLEFT", 4, -y)
        y = y + (n:GetStringHeight() or 14) + 8
      elseif k == "btns" then
        -- a label wider than the button widens it; a row that runs out of room goes on to the next line
        local x, bw = 0, e[3] or 110
        for _, bd in ipairs(e[2]) do
          local b = get("btn", MAKE.btn)
          local w = fitBtn(b, bd[1], bw)
          b:SetOn(bd[3] and true or false)
          b:SetScript("OnClick", bd[2])
          if x > 0 and x + w > SR then x = 0; y = y + 26 end
          b:SetPoint("TOPLEFT", x, -y)
          x = x + w + 4
        end
        y = y + 28
      elseif k == "pick" then
        -- {"pick", label, buttons, min width}: a muted label on the left, the buttons beside it, wrapping under
        -- themselves (the WoWSims data page's Overall, Class and each spec's goals)
        local l = get("pickl", MAKE.pickl)
        l:SetText(string.upper(e[2])); l:SetWidth(PICKL - 8); l:SetPoint("TOPLEFT", 4, -(y + 6))
        local x0 = PICKL
        local x = x0
        for _, bd in ipairs(e[3]) do
          local b = get("btn", MAKE.btn)
          local w = fitBtn(b, bd[1], e[4] or 64)
          b:SetOn(bd[3] and true or false)
          b:SetScript("OnClick", bd[2])
          if x > x0 and x + w > SR then x = x0; y = y + 26 end
          b:SetPoint("TOPLEFT", x, -y)
          x = x + w + 4
        end
        y = y + 28
      elseif k == "cat" then
        local h = get("cat", MAKE.cat)
        h.t:SetText(string.upper(e[2]))
        h:SetPoint("TOPLEFT", 0, -(y + 4)); y = y + 25
      elseif k == "cols" then
        local r = get("cols", MAKE.cols)
        local LW, ws, cs = e[5] or 150, e[4] or {}, e[6] or {}
        r.l:SetWidth(LW - 6); r.l:SetJustifyH("LEFT"); r.l:SetText(e[2] or "")
        local hc = e[7] and C.mute or C.text
        r.l:SetTextColor(hc[1], hc[2], hc[3])
        r.bg:SetShown(not e[7])
        local x = LW
        for i = 1, 7 do
          local fs, v = r.c[i], e[3][i]
          if v ~= nil and v ~= false then
            local w = ws[i] or 64
            fs:ClearAllPoints(); fs:Show()
            fs:SetWidth(math.abs(w) - 6); fs:SetJustifyH(w < 0 and "LEFT" or "RIGHT")
            fs:SetPoint("LEFT", r, "LEFT", x, 0)
            fs:SetText(tostring(v))
            local c = cs[i] or hc; fs:SetTextColor(c[1], c[2], c[3])
            x = x + math.abs(w)
          else
            fs:Hide()
          end
        end
        r:SetPoint("TOPLEFT", 0, -y); y = y + 21
      elseif k == "gap" then
        y = y + (e[2] or 8)
      end
    end
    for kind, p in pairs(pools) do for i = (used[kind] or 0) + 1, #p do p[i]:Hide() end end
    list:SetContentHeight(y + 12)
  end

  -- the sim's numbers and what you wear, filled in the same way (nil when Sim is off)
  local SIM = {}
  local CUR -- the snapshot the tabs draw (the sim's while it's on)
  local function simPair()
    -- (2.9.63) Sim on, or Character showing Theory: your theory (gear, enchants, spec) against what you wear
    local theory = NS.ui and NS.ui.getMode and NS.ui.getMode() == "plan"
    if not (NS.sim and NS.sim.on and (NS.sim.on() or theory) and NS.planStats and NS.wearStats) then return nil end
    local ok, a, b = pcall(function() return NS.wearStats(), NS.planStats() end)
    if ok and type(a) == "table" and type(b) == "table" then return a, b end
  end
  -- the sim's change in one number (0 when Sim is off or the number is missing)
  local function dOf(k)
    if not SIM.w then return 0 end
    local a, b = SIM.w[k], SIM.s[k]
    if type(k) == "function" then a, b = k(SIM.w), k(SIM.s) end
    if type(a) ~= "number" or type(b) ~= "number" then return 0 end
    return b - a
  end
  -- the change as green +n, red -n or grey = (only while Sim is on); min: the smallest change worth showing
  local function dTxt(dv, fmt, min)
    if not SIM.w then return "" end
    if math.abs(dv) >= (min or 0.005) then return (dv > 0 and "|cff4fd16a+" or "|cffff5a5a-") .. fmt(math.abs(dv)) .. "|r" end
    return "|cff8a8a8a=|r"
  end
  NS.sheetDelta = dTxt -- for tests
  -- (2.9.63) in the tabs: the change against what you wear, after a value (only when it changed; inv: lower is better)
  local BX
  local function DX(get, fmt, min, inv)
    if not (SIM.w and BX and CUR) then return "" end
    local okA, a = pcall(get, BX)
    local okB, b = pcall(get, CUR)
    if not (okA and okB) or type(a) ~= "number" or type(b) ~= "number" then return "" end
    local dv = b - a
    if math.abs(dv) < (min or 0.005) then return "" end
    local good = (dv > 0) ~= (inv and true or false)
    return "  " .. (good and "|cff4fd16a" or "|cffff5a5a") .. (dv > 0 and "+" or "-") .. fmt(math.abs(dv)) .. "|r"
  end
  local D0 = function(v) return tostring(math.floor(v + 0.5)) end
  local DN = function(v) return n0(v) or D0(v) end
  local DP = function(v) return string.format("%.2f%%", v) end
  NS.__sheetDX = DX
  -- d: {change, format, smallest}, shown beside the number while Sim is on
  local function tile(i, l, v, s, col, d)
    local c = tiles[i]
    c.l:SetText(string.upper(l)); c.v:SetText(v or "-"); c.s:SetText(s or "")
    local cc = col or C.text; c.v:SetTextColor(cc[1], cc[2], cc[3])
    c.d:SetText(d and dTxt(d[1], d[2], d[3]) or "")
  end

  -- ---------------------------------------------------------------- tabs
  local SW = K.SWING
  local function swingSegs(s)
    return {{"Miss", s.miss, SW[1][3]}, {"Dodge", s.dodge, SW[2][3]}, {"Parry", s.parry, SW[3][3]}, {"Block", s.block, SW[4][3]},
      {"Crit", s.crit, SW[5][3]}, {"Crush", s.crush, SW[6][3]}, {"Hit", s.hit, SW[7][3]}}
  end

  local TAB = {}
  NS.sheetSpec = function(name) return TAB[name](snapshot()) end -- for tests
  o.spec = function(name) return TAB[name](snapshot()) end -- this sheet's own (tests)
  function TAB.over(x, rl)
    local t, r = x.t, x.r
    local spec = {{"sec", SIM.w and "Attributes (simmed, against what you wear)" or "Attributes"}}
    -- while Sim is on: the sim'd number, then its change against what you wear
    local fI = function(v) return n0(v) or tostring(math.floor(v + 0.5)) end
    local function A(v, k)
      local dv = dOf(k)
      local txt = n0(v + dv) or tostring(math.floor(v + dv + 0.5))
      if SIM.w then txt = txt .. "  " .. dTxt(dv, fI, 0.5) end
      return txt
    end
    local blockNote = x.bvFromStr > 0 and string.format("  ·  +%d block value", x.bvFromStr) or ""
    table.insert(spec, {"row", "Strength", string.format("+%d AP%s", x.apFromStr, blockNote), A(x.str, "str"), nil})
    table.insert(spec, {"row", "Agility", string.format("+%s crit  ·  +%s dodge  ·  +%d armor", pct(x.critFromAgi), pct(x.dodgeFromAgi), x.agi * 2), A(x.agi, "agi")})
    table.insert(spec, {"row", "Stamina", string.format("+%s HP", n0(x.hpFromSta)), A(x.sta, "sta")})
    table.insert(spec, {"row", "Intellect", string.format("+%s mana  ·  +%s spell crit", n0(x.manaFromInt), pct(x.scritFromInt)), A(x.int, "int")})
    table.insert(spec, {"row", "Spirit", string.format("+%d hp5  ·  +%d mp5", math.floor(x.hp5FromSpi + 0.5), math.floor(x.mp5FromSpi + 0.5)), A(x.spi, "spi")})
    table.insert(spec, {"sec", "What +10 of each gets you"})
    -- talents and Kings that scale a stat count: +10 Strength on items is +11 on you with Divine Strength
    local M = NS.statMult and NS.statMult() or {}
    local mS, mA, mT, mI, mP = M.sr or 1, M.ag or 1, (M.st or 1) * (M.hp or 1), (M["in"] or 1) * (M.mana or 1), M.sv or 1
    if M.from and #M.from > 0 then table.insert(spec, {"row", "Counting", table.concat(M.from, "  ·  "), "", nil}) end
    local ehpNow = t.ehp or 0
    local function ehpWith(dhp, darmor)
      local hp, armor = (t.hp or 0) + dhp, (t.armor or 0) + darmor
      return hp / (1 - NS.Live.armorDR(armor, x.boss) / 100)
    end
    local items = {}
    local d10sta = 10 * x.perSta * mT
    if rl == "tank" or rl == "melee" then
      local e1 = ehpWith(d10sta, 0) - ehpNow
      table.insert(items, {"+10 Stamina", "+" .. n0(d10sta) .. " HP", e1, string.format("%s%% more effective health", f1(e1 / math.max(1, ehpNow) * 100))})
    end
    if rl == "tank" then
      local need = t.target - t.def
      table.insert(items, {"+10 Defense", "+1.6% avoid", 1.6 * 160, string.format("+0.4%% each of miss, dodge, parry, block  ·  0.4%% fewer crits%s", need > 0 and string.format("  ·  %d more stops boss crits", math.max(0, need - 10)) or "")})
      local dAgi = 10 * mA * x.dodgeFromAgi / math.max(1, x.agi)
      table.insert(items, {"+10 Agility", "+" .. pct(dAgi, 2) .. " dodge", dAgi * 160, string.format("+%d armor  ·  +%s crit", math.floor(20 * mA + 0.5), pct(10 * mA * x.critFromAgi / math.max(1, x.agi), 2))})
      if BLOCKERS[x.cls] then table.insert(items, {"+10 Strength", "+" .. math.floor(10 * mS * (CLASS_AP_STR[x.cls] or 1) + 0.5) .. " AP", 40, "+" .. f1(0.5 * mS) .. " block value"}) end
    elseif rl == "melee" or rl == "ranged" then
      table.insert(items, {"+10 Strength", "+" .. math.floor(10 * mS * (CLASS_AP_STR[x.cls] or 1) + 0.5) .. " AP", 60, string.format("about +%s DPS", f1(10 * mS * (CLASS_AP_STR[x.cls] or 1) / 14))})
      table.insert(items, {"+10 Agility", "+" .. pct(10 * mA * x.critFromAgi / math.max(1, x.agi), 2) .. " crit", 50, x.apFromAgi > 0 and ("+" .. math.floor(10 * mA + 0.5) .. " AP too") or ("+" .. math.floor(20 * mA + 0.5) .. " armor")})
      table.insert(items, {"+1% hit", "fewer misses", 70, string.format("hit %s of %d%% vs a boss", pct(t.hit), t.hitCap) .. (t.dw and string.format("  ·  white hits to %d%%", t.dwCap) or "")})
    else
      table.insert(items, {"+10 Intellect", "+" .. math.floor(150 * mI + 0.5) .. " mana", 60, string.format("%s%% more mana  ·  +%s spell crit", f1(150 * mI / math.max(1, r.mana or 1) * 100), pct(10 * (M["in"] or 1) * x.scritFromInt / math.max(1, x.int), 2))})
      table.insert(items, {"+10 Spirit", "+" .. f1(10 * mP * x.mp5FromSpi / math.max(1, x.spi)) .. " mp5", 40, "faster mana regen while not casting"})
      table.insert(items, {"+10 Stamina", "+" .. n0(d10sta) .. " HP", 30, ""})
      if rl == "healer" then table.insert(items, {"+10 healing", "bigger heals", 50, "about +10 on each heal, more on long casts"})
      else table.insert(items, {"+10 spell power", "bigger spells", 50, (SPELLS_HIT[x.cls] or "your spells") .. " hit harder"}) end
    end
    local mx = 1
    for _, it in ipairs(items) do mx = math.max(mx, it[3]) end
    for _, it in ipairs(items) do table.insert(spec, {"bar", it[1], it[2], it[3] / mx, nil, it[4]}) end
    -- your theory against what you wear; hidden while Sim is on (the tiles and Attributes show the sim then)
    local simming = NS.sim and NS.sim.on and NS.sim.on()
    local pt = (not simming) and NS.planStats and NS.planStats() or nil
    if pt then
      table.insert(spec, {"sec", "Now and with your plan"})
      local function line(name, a, b, good, fmt, better)
        local up = b > a + 0.001
        local down = b < a - 0.001
        local col = (up == better and up) and C.green or ((down == better and down) and C.green) or ((up or down) and C.red) or nil
        if not up and not down then col = nil end
        table.insert(spec, {"row", name, nil, fmt(a) .. "  |cff8a8a8a>|r  " .. fmt(b), (good and good(b)) and C.gold or col})
      end
      local P2 = function(v) return pct(v, 2) end
      line("Defense", t.def, pt.def, function(v) return v >= pt.target end, function(v) return tostring(math.floor(v)) .. "/" .. pt.target end, true)
      line("Boss crits you", t.crit, pt.crit, function(v) return v <= 0 end, P2, false)
      line("Miss + dodge + parry", t.miss + t.dodge + t.parry, pt.miss + pt.dodge + pt.parry, nil, P2, true)
      line("With block (uncrushable 102.4%)", t.avoid, pt.avoid, function(v) return v >= 102.4 end, P2, true)
      line("Hit", t.hit, pt.hit, function(v) return v >= t.hitCap end, P2, true)
      line("Expertise", t.ex, pt.ex, function(v) return v >= 6.5 end, P2, true)
      line("Health", t.hp, pt.hp, nil, n0, true)
      line("Effective health", t.ehp, pt.ehp, nil, n0, true)
      table.insert(spec, {"note", "Your plan: your character sheet with the plan's items swapped in (Equipped / Theory on the Character page)."})
    end
    return spec
  end

  function TAB.def(x)
    local t, r = x.t, x.r
    local spec = {{"sec", "Defense"}}
    local dr = t.dr or 0
    table.insert(spec, {"row", "Armor", pct(dr) .. " damage reduction vs boss", n0(t.armor) .. DX(function(z) return z.t.armor end, DN, 0.5)})
    table.insert(spec, {"pair", "Effective HP", n0(t.ehp) .. DX(function(z) return z.t.ehp end, DN, 0.5), "Vs spells", n0(x.ehpSpell) .. DX(function(z) return z.ehpSpell end, DN, 0.5), nil, nil})
    table.insert(spec, {"note", "Effective HP: health ÷ the share of a boss's physical hit that gets through your armor. Vs spells: the same for your best-resisted school."})
    local cap = 5 * (r.level or 60)
    local over = t.def - cap
    local dDef = DX(function(z) return z.t.def end, D0, 0.5)
    table.insert(spec, {"bar", "Defense skill", string.format("%d/%d", t.def, cap) .. dDef, math.min(1, t.def / math.max(1, cap)), nil,
      over > 0 and string.format("+%s avoidance (%s each to miss, dodge%s), %s fewer crits taken", pct(over * 0.04 * (2 + ((r.parrySheet or 0) > 0 and 1 or 0) + ((r.blockSheet or 0) > 0 and 1 or 0)), 2), pct(over * 0.04, 2), ((r.parrySheet or 0) > 0 and ", parry" or "") .. ((r.blockSheet or 0) > 0 and ", block" or ""), pct(over * 0.04, 2)) or string.format("%d short of your level's cap", -over)})
    local short = t.target - t.def
    table.insert(spec, {"bar", "Crit immune vs level " .. x.boss, string.format("%d/%d", t.def, t.target) .. dDef, (t.def - 300) / math.max(1, t.target - 300),
      short > 0 and C.line or C.gold, short > 0 and string.format("%d short: bosses crit you %s of the time", short, pct(t.crit)) or "Bosses can't crit you"})
    table.insert(spec, {"pair", "Dodge", (pct(r.dodgeSheet, 2) or "-") .. DX(function(z) return z.r.dodgeSheet end, DP), "Parry", (pct(r.parrySheet, 2) or "-") .. DX(function(z) return z.r.parrySheet end, DP)})
    table.insert(spec, {"pair", "Block", (pct(r.blockSheet, 2) or "-") .. DX(function(z) return z.r.blockSheet end, DP), "Block value", (n0(r.bv) or "-") .. DX(function(z) return z.r.bv end, D0, 0.5)})
    local RC = {"|cffff7d3a", "|cff5ee05e", "|cff7ec8ff", "|cffb47cff", "|cfff2a8ff"}
    local FULL = {"Fire", "Nature", "Frost", "Shadow", "Arcane"}
    local chips = {}
    for i, v in ipairs(x.res) do table.insert(chips, RC[i] .. FULL[i] .. "|r " .. v[1] .. "  |cff8a8a8a" .. f1(v[2]) .. "%|r") end
    table.insert(spec, {"row", "Resistances", "points, and the average a boss's spells lose to them", ""})
    table.insert(spec, {"chips", chips})
    table.insert(spec, {"row", "Health regen", "out of combat", (x.hp5FromSpi and (math.floor(x.hp5FromSpi + 0.5) .. " per 5s")) or nil})
    table.insert(spec, {"sec", "When you're swung at"})
    local function av(s2, k) return string.format("avoid %s%s  |cff8a8a8a%s with block|r", pct(s2.miss + s2.dodge + s2.parry), DX(function(z) local q = z[k]; return q.miss + q.dodge + q.parry end, DP), pct(s2.avoid)) end
    table.insert(spec, {"stack", "Level " .. (r.level or 60) .. " enemy", av(x.s60, "s60"), swingSegs(x.s60)})
    table.insert(spec, {"stack", "Raid boss (level " .. x.boss .. ")", av(x.sBoss, "sBoss"), swingSegs(x.sBoss)})
    table.insert(spec, {"note", "Avoid is miss, dodge and parry: those swings do nothing. A block still lands, less your block value, so it's counted apart. Other stat sheets often show avoid against an enemy your own level; a level " .. x.boss .. " boss takes " .. pct((x.boss - (r.level or 60)) * 0.2, 1) .. " off each of miss, dodge, parry and block."})
    table.insert(spec, {"bar", "Uncrushable", pct(x.sBoss.avoid) .. " / 102.4%" .. DX(function(z) return z.sBoss.avoid end, DP), x.sBoss.avoid / 102.4, x.sBoss.avoid >= 102.4 and C.gold or nil,
      x.sBoss.avoid >= 102.4 and "No crushing blows" or string.format("%s short: a boss's swing can still crush you (150%% damage)", pct(102.4 - x.sBoss.avoid))})
    -- what enemies' swings have actually done (Extras.lua counts them): a check on the numbers above
    local ms = NS.extras and NS.extras.measuredShares and NS.extras.measuredShares()
    table.insert(spec, {"sec", "Measured in your fights"})
    if ms then
      table.insert(spec, {"stack", string.format("%s swings at you", n0(ms.n)), string.format("avoid %s  |cff8a8a8a%s with block|r", pct(ms.avoid), pct(ms.avoid + ms.block)), swingSegs(ms)})
      table.insert(spec, {"note", "Every physical swing enemies have aimed at you, all levels mixed (the boss row above is against a level " .. x.boss .. "), not counted while a bleed is on you. Fewer than a few hundred swings and the shares still wander. /lab measured reset starts again."})
    else
      table.insert(spec, {"note", "No swings counted yet. Every physical swing an enemy aims at you is counted here (missed, dodged, parried, blocked, crit, crushing or hit), to check the numbers above against your fights."})
    end
    return spec
  end

  -- ---------------------------------------------------------------- spells, for the Healing and Offense tabs
  local SMx = NS.spellMath
  local function dur(s)
    if not s then return "-" end
    s = math.floor(s + 0.5)
    if s < 60 then return s .. "s" end
    return string.format("%dm %02ds", math.floor(s / 60), s % 60)
  end
  local function fightBtns(spec)
    local cur = NS.DB().cfg.fightLen or 180
    local b = {}
    for _, sec in ipairs(SMx.FIGHTS) do
      table.insert(b, {(sec / 60) .. " min fight", function() NS.DB().cfg.fightLen = sec; o.draw() end, cur == sec})
    end
    table.insert(spec, {"btns", b, 96})
  end
  local function castWords(w)
    local s = w.channel and ("channel " .. f1(w.cast) .. "s") or (w.cast > 0 and (f1(w.cast) .. "s cast") or "instant")
    if (w.cd or 0) > SMx.GCD then s = s .. ", " .. dur(w.cd) .. " cooldown" end
    if w.rank and w.rank ~= "" then s = "rank " .. w.rank .. ", " .. s end
    return s
  end
  -- kind: "heal" or "damage". Adds the biggest, per second and each-spell sections to spec.
  local function spellSpec(x, kind, spec)
    local heal = kind == "heal"
    local r = x.r
    local L = SMx.list(kind, x)
    if #L == 0 then
      table.insert(spec, {"note", heal and "No healing spells known yet." or "No damage spells known yet."})
      return spec
    end
    local mana, regen = r.mana or 0, r.regenIn or 0
    local fight = NS.DB().cfg.fightLen or 180
    local PS = heal and "HPS" or "DPS"
    -- the biggest
    local big, thrift, wholes = nil, nil, {}
    for _, w in ipairs(L) do
      if w.whole then table.insert(wholes, w)
      else
        if w.direct and not w.only and (not big or w.hi > big.hi) then big = w end
        if w.perMana and not w.only and (not thrift or w.perMana > thrift.perMana) then thrift = w end
      end
    end
    table.insert(spec, {"sec", heal and "Your biggest heal" or "Your biggest hit"})
    if big then
      table.insert(spec, {"row", "Without a crit", big.name .. ", top of its roll", n0(big.hi)})
      table.insert(spec, {"row", "With a crit", "spell and heal crits do 150%", n0(big.hiCrit), C.gold})
      table.insert(spec, {"row", "On average", string.format("one %s, with your %s crit%s", big.name, pct(big.crit), heal and "" or " and chance to land"), n0(big.per)})
    end
    for _, w in ipairs(wholes) do
      table.insert(spec, {"row", w.name, "heals for the target's full health; yours is shown", n0(w.whole)})
    end
    if not heal then
      local land = L[1].land * 100
      table.insert(spec, {"row", "Spells landing", string.format("on a level %d boss: spell hit %s of 16%%", x.boss, pct(r.spellHit or 0)), pct(land), land >= 99 and C.gold or nil})
    end
    -- per second
    table.insert(spec, {"sec", heal and "Healing per second (HPS)" or "Spell damage per second (DPS)"})
    fightBtns(spec)
    local burst, bShare = SMx.sim(L, SMx.BURST, mana, regen, false)
    local sus, sShare = SMx.sim(L, fight, mana, regen, true)
    local _, _, oom = SMx.sim(L, 600, mana, regen, false)
    if burst then
      table.insert(spec, {"row", "Burst " .. PS, "your first " .. SMx.BURST .. " seconds, cooldowns used: " .. SMx.mix(bShare), n0(burst), C.gold})
      table.insert(spec, {"row", "Sustained " .. PS, string.format("a %d min fight on the mana you have: %s", math.floor(fight / 60 + 0.5), SMx.mix(sShare)), n0(sus)})
      table.insert(spec, {"row", "Out of mana", "casting at burst pace from a full bar", oom and ("after " .. dur(oom)) or "not in 10 min"})
    end
    if thrift and mana > 0 then
      table.insert(spec, {"row", "From a full bar", string.format("all of it into %s, no regen", thrift.name), n0(mana * thrift.perMana)})
    end
    table.insert(spec, {"note", string.format("Estimates for one target%s. Each cast goes to the ready spell worth the most per second; Sustained keeps to what your mana and %d mp5 while casting can pay for. Talents and set bonuses that add %s aren't counted, nor ticks critting.",
      heal and ", every point landing (no overhealing)" or ", crits and misses averaged in", math.floor(regen * 5 + 0.5), heal and "healing" or "damage")})
    -- each spell
    table.insert(spec, {"sec", heal and "Each heal" or "Each spell"})
    table.insert(spec, {"grid", "", {"Average", "Top", "Crit top"}, nil, nil, true})
    for _, w in ipairs(L) do
      local sub = castWords(w)
      if w.only then sub = sub .. ", " .. w.only end
      if w.guess then sub = sub .. ", from its tooltip" end
      if w.bolts then sub = sub .. ", " .. w.bolts .. " bolts" end
      if w.whole then
        table.insert(spec, {"grid", w.name, {n0(w.whole), n0(w.whole), "-"}, sub .. ", the target's full health"})
      elseif w.direct then
        if w.overTime then sub = sub .. string.format(", then %s over %s", n0(w.overTime), dur(w.dur)) end
        table.insert(spec, {"grid", w.name, {n0(w.avg), n0(w.hi), n0(w.hiCrit)}, sub, C.gold})
      elseif w.absorb then
        table.insert(spec, {"grid", w.name, {n0(w.absorb), n0(w.absorb), "-"}, sub .. ", absorbs damage"})
      else
        table.insert(spec, {"grid", w.name, {n0(w.overTime), n0(w.overTime), "-"}, sub .. string.format(", %s ticks over %s", w.ticks, dur(w.dur))})
      end
    end
    table.insert(spec, {"grid", "", {"Per sec", "Per mana", "Casts"}, nil, nil, true})
    for _, w in ipairs(L) do
      if not w.whole then
        local casts = (w.cost and w.cost > 0) and tostring(math.floor(mana / w.cost)) or "-"
        table.insert(spec, {"grid", w.name, {n0(w.rate), w.perMana and f1(w.perMana) or "-", casts}, w.cost and ((w.costGuess and "about " or "") .. n0(w.cost) .. " mana") or "no mana cost in the spell data"})
      end
    end
    table.insert(spec, {"note", string.format("Average and Top: one cast, without a crit (Top is the top of its roll; a DoT or HoT shows all its ticks). Per sec: per second of casting, %s. Casts: from a full bar. Base amounts, %s coefficients and mana come from the game's spell files; cast times, costs, %s and crit are live.",
      heal and "crits counted" or "crits and misses counted", heal and "healing" or "spell power", heal and "healing" or "spell power")})
    return spec
  end

  -- both units: percent (as the sheet and items show it) and rating (10 hit or expertise rating per 1%)
  local function rating(cr, p2) local v = _G[cr] and V(GetCombatRating, _G[cr]); return math.floor((v or (p2 or 0) * 10) + 0.5) end
  local MELEE_CLASS = {WARRIOR = true, PALADIN = true, SHAMAN = true, DRUID = true, ROGUE = true, HUNTER = true}
  local function meleeSpec(x, spec)
    local t, r = x.t, x.r
    table.insert(spec, {"sec", "Melee"})
    table.insert(spec, {"row", "Attack power", x.paperDPS and string.format("+%s DPS", f1((r.ap or 0) / 14)) or nil, (n0(r.ap) or "-") .. DX(function(z) return z.r.ap end, D0, 0.5)})
    table.insert(spec, {"pair", "Crit", (pct(r.mcrit) or "-") .. DX(function(z) return z.r.mcrit end, DP), "Haste", pct(x.haste)})
    if x.minD then table.insert(spec, {"row", "Weapon", string.format("%d-%d damage, %.2fs swing", x.minD, x.maxD, x.speed or 0), x.paperDPS and (f1(x.paperDPS) .. " DPS") or nil}) end
    if x.maxD then
      table.insert(spec, {"sec", "Your biggest swing"})
      table.insert(spec, {"grid", "", {"Average", "Top", "Crit top"}, nil, nil, true})
      table.insert(spec, {"grid", "Main hand", {n0((x.minD + x.maxD) / 2), n0(x.maxD), n0(x.maxD * 2)}, "white hit, from the character sheet", C.gold})
      if x.maxOff then table.insert(spec, {"grid", "Off hand", {n0((x.minOff + x.maxOff) / 2), n0(x.maxOff), n0(x.maxOff * 2)}, "white hit, already halved", C.gold}) end
      table.insert(spec, {"note", "Melee and ranged crits do 200%. Abilities, seals and weapon procs add their own amounts on top."})
    end
    table.insert(spec, {"sec", "Caps"})
    local cap = 5 * (r.level or 60)
    if x.wskill then table.insert(spec, {"bar", "Weapon skill", string.format("%d/%d", x.wskill, cap), x.wskill / cap, x.wskill >= cap and C.gold or nil, "Short of the enemy's defense, you miss and glance more"}) end
    table.insert(spec, {"bar", t.dw and "Hit vs a boss (specials)" or "Hit vs a boss", pct(t.hit) .. " of " .. t.hitCap .. "%" .. DX(function(z) return z.t.hit end, DP) .. "  |cff8a8a8a" .. rating("CR_HIT_MELEE", t.hit) .. " rating|r", t.hit / t.hitCap, t.hit >= t.hitCap and C.gold or nil,
      t.hitLive and "Melee hit from the game: gear, talents and buffs" or "From your gear (the game gave no hit number)"})
    if t.dw then
      local need = math.max(0, t.dwCap - t.hit)
      table.insert(spec, {"bar", "Dual-wield white hits", pct(t.hit) .. " of " .. t.dwCap .. "%  |cff8a8a8a" .. math.floor(need * 10 + 0.5) .. " rating to go|r", t.hit / t.dwCap, t.hit >= t.dwCap and C.gold or nil,
        string.format("With a weapon in each hand your auto attacks miss %d%% more, so they cap at %d%%. Specials, Heroic Strike and Cleave don't: hit past %d%% only helps white swings.", NS.DW_PENALTY, t.dwCap, t.hitCap)})
    end
    table.insert(spec, {"bar", "Expertise", pct(t.ex) .. " of 6.5%" .. DX(function(z) return z.t.ex end, DP) .. "  |cff8a8a8a" .. rating("CR_EXPERTISE", t.ex) .. " rating|r", t.ex / 6.5, t.ex >= 6.5 and C.gold or nil,
      string.format("10 rating = 1%%: takes the boss's dodge off your swings up to 6.5%% (65 rating); past that, parries from the front, to 14%% (140). Some sheets count expertise in points: 1 point = 0.25%% = 2.5 rating, so you have %s points.", f1(t.ex * 4))})
    local back, front = meleeTable(x, false), meleeTable(x, true)
    table.insert(spec, {"bar", "Crit cap (boss)", pct(r.mcrit) .. " of " .. pct(back.cap), (r.mcrit or 0) / math.max(1, back.cap), nil,
      string.format("%s more crit before white hits stop gaining: %s%% glance, %s miss, %s dodge, and the boss takes %s off your crit", pct(math.max(0, back.cap - (r.mcrit or 0))), f1(back.glance), pct(back.miss), pct(back.dodge), pct(back.supp))})
    table.insert(spec, {"sec", "Melee damage per second (boss)"})
    table.insert(spec, {"row", "On paper", "the character sheet's: every swing a plain hit", x.paperDPS and f1(x.paperDPS) or nil})
    table.insert(spec, {"row", "From behind", "misses, dodges, glances and crits counted", back.dps and f1(back.dps) or nil, C.gold})
    table.insert(spec, {"row", "From the front", "parries too: " .. pct(front.parry), front.dps and f1(front.dps) or nil})
    table.insert(spec, {"note", string.format("Main-hand white swings only, the same every second: burst and sustained are the same for them. Glancing blows do %s%% damage at your weapon skill.%s Off hand, abilities, seals and procs aren't counted yet.", f1(back.glanceDmg * 100), x.t.dw and string.format(" With a weapon in each hand, white swings miss up to %d%%.", x.t.dwCap) or "")})
    table.insert(spec, {"sec", x.t.dw and "Where your white swings go (boss, from behind, both hands)" or "Where your swings go (boss, from behind)"})
    table.insert(spec, {"stack", "Level " .. x.boss .. " boss", back.dps and (f1(back.dps) .. " DPS") or "",
      {{"Miss", back.miss, SW[1][3]}, {"Dodge", back.dodge, SW[2][3]}, {"Glance", back.glance, {0.75, 0.6, 0.3}}, {"Crit", back.crit, SW[5][3]}, {"Hit", back.hit, SW[7][3]}}})
  end
  -- Auto Shot: misses and crits on their own rolls, no dodge or glance from behind (WoWSims Forever, outcomeRangedHitAndCrit)
  local function rangedSpec(x, spec)
    local t, r = x.t, x.r
    local speed, minR, maxR = V(UnitRangedDamage, "player")
    if not speed or speed <= 0 or not maxR or maxR <= 0 then return end
    local crit = V(GetRangedCritChance) or r.mcrit or 0
    local m = meleeTable(x, false)
    local rh = t.rangedHit or t.hit or 0
    local rmiss = math.max(0, (t.hitCap or 8) - rh)
    local landing = (100 - rmiss) / 100
    local critOn = math.max(0, crit - m.supp)
    local paper = (minR + maxR) / 2 / speed
    table.insert(spec, {"sec", "Ranged"})
    table.insert(spec, {"bar", "Ranged hit vs a boss", pct(rh) .. " of " .. t.hitCap .. "%  |cff8a8a8a" .. rating("CR_HIT_RANGED", rh) .. " rating|r", rh / t.hitCap, rh >= t.hitCap and C.gold or nil,
      t.rangedLive and "Ranged hit from the game. Hit rating counts for melee and ranged alike; a few talents add ranged hit only." or "Same as your melee hit (the game gave no ranged number)"})
    table.insert(spec, {"pair", "Ranged misses", pct(rmiss), "Shots that land", pct(100 - rmiss)})
    table.insert(spec, {"pair", "Ranged crit", pct(crit), "Speed", string.format("%.2fs", speed)})
    table.insert(spec, {"grid", "", {"Average", "Top", "Crit top"}, nil, nil, true})
    table.insert(spec, {"grid", "Auto Shot", {n0((minR + maxR) / 2), n0(maxR), n0(maxR * 2)}, "from the character sheet", C.gold})
    table.insert(spec, {"row", "On paper", "every shot a plain hit", f1(paper)})
    table.insert(spec, {"row", "Vs the boss", string.format("%s miss, the boss takes %s off your crit", pct(rmiss), pct(m.supp)), f1(paper * landing * (1 + critOn / 100)), C.gold})
    table.insert(spec, {"note", "Auto Shot only, with your ranged hit: shots like Aimed, Multi and Arcane Shot aren't counted yet."})
  end
  function TAB.off(x, rl)
    local r = x.r
    local spec = {}
    local casterFirst = rl == "caster" or rl == "healer" or not MELEE_CLASS[x.cls]
    local function spells()
      table.insert(spec, {"sec", "Spells"})
      table.insert(spec, {"pair", x.spSchool .. " damage", (n0(x.sp) or "-") .. DX(function(z) return z.r.holy end, D0, 0.5), "Spell crit", (pct(r.scrit) or "-") .. DX(function(z) return z.r.scrit end, DP)})
      table.insert(spec, {"pair", "Spell hit", (pct(r.spellHit) or "-") .. DX(function(z) return z.r.spellHit end, DP), "Healing", (n0(r.heal) or "-") .. DX(function(z) return z.r.heal end, D0, 0.5)})
      spellSpec(x, "damage", spec)
    end
    local hasSpells = NS.D and NS.D.spellList and NS.D.spellList[x.cls] and true or false
    if casterFirst and hasSpells then spells() end
    if x.cls == "HUNTER" or x.ranged then rangedSpec(x, spec) end
    if (MELEE_CLASS[x.cls] and rl ~= "ranged") or rl == "melee" or rl == "tank" then meleeSpec(x, spec) end
    if not casterFirst and hasSpells then spells() end
    return spec
  end

  function TAB.heal(x)
    local r = x.r
    local spec = {{"sec", "Healing"}}
    table.insert(spec, {"pair", "Mana", (n0(r.mana) or "-") .. DX(function(z) return z.r.mana end, DN, 0.5), "Healing", (n0(r.heal) or "-") .. DX(function(z) return z.r.heal end, D0, 0.5)})
    table.insert(spec, {"pair", "Heal crit", (pct(r.scrit, 2) or "-") .. DX(function(z) return z.r.scrit end, DP), "Spell damage", (n0(r.holy) or "-") .. DX(function(z) return z.r.holy end, D0, 0.5)})
    table.insert(spec, {"pair", "Regen resting", math.floor((r.regenOut or 0) * 5 + 0.5) .. " mp5", "Casting", math.floor((r.regenIn or 0) * 5 + 0.5) .. " mp5" .. DX(function(z) return (z.r.regenIn or 0) * 5 end, D0, 0.5)})
    table.insert(spec, {"note", string.format("While casting (the five-second rule) you keep %s of your resting regen: Spirit stops, mana per 5 from gear keeps going.", (r.regenOut and r.regenOut > 0) and pct((r.regenIn or 0) / r.regenOut * 100, 0) or "-")})
    if not (NS.D and NS.D.spellList and NS.D.spellList[x.cls] and NS.D.spellList[x.cls].heal) then
      local mana = x.cls ~= "WARRIOR" and x.cls ~= "ROGUE"
      table.insert(spec, {"note", string.format("%ss have no healing spells%s", (UnitClass("player")) or "Your class", mana and "; your mana and its regen are above." or ".")})
      return spec
    end
    return spellSpec(x, "heal", spec)
  end

  function TAB.gear(x)
    local spec = {{"sec", "Summary"}}
    -- what changed since you logged in (Extras.lua): gear swaps, skill-ups, levels, each with what it did
    local log = NS.extras and NS.extras.log
    if log and #log > 0 then
      table.insert(spec, {"sec", "This session"})
      for i = 1, math.min(8, #log) do
        local e = log[i]
        local parts = {}
        for _, d in ipairs(e.d) do
          local v = string.format(d[3], math.abs(d[2]))
          table.insert(parts, (d[2] > 0 and "|cff4fe0a0+" or "|cffff6b7f-") .. v .. "|r " .. d[1])
        end
        table.insert(spec, {"row", e.title, #parts > 0 and table.concat(parts, "  ·  ") or "no change to your numbers", date and date("%H:%M", e.at) or "", nil})
      end
      table.insert(spec, {"sec", "Summary"})
      table.remove(spec, 1)
    end
    table.insert(spec, {"pair", "Item level", x.ilvl and f1(x.ilvl) or nil, "Durability", pct(x.durability, 0), nil, x.durability < 25 and C.red or nil})
    table.insert(spec, {"row", "Weapon", x.minD and string.format("%d-%d damage  ·  %.2fs swing", x.minD, x.maxD, x.speed or 0) or nil, x.paperDPS and (f1(x.paperDPS) .. " DPS") or nil})
    table.insert(spec, {"sec", "Your items give"})
    local sum = {}
    for _, s in ipairs(NS.SLOTS) do
      local l = GetInventoryItemLink("player", s.inv)
      for k, v in pairs(l and NS.Live.itemStats(l) or {}) do if type(v) == "number" then sum[k] = (sum[k] or 0) + v end end
    end
    local chips = {}
    local ORDER = {{"sr", "Str"}, {"ag", "Agi"}, {"st", "Sta"}, {"in", "Int"}, {"sv", "Spi"}, {"sp", "SP"}, {"hd", "Holy"}, {"hl", "Healing"},
      {"hi", "Hit", true}, {"cr", "Crit", true}, {"ex", "Exp", true}, {"df", "Def"}, {"dg", "Dodge", true}, {"pa", "Parry", true}, {"bl", "Block", true}, {"bv", "Block value"}, {"mp", "MP5"}, {"ar", "Armor"}}
    for _, o2 in ipairs(ORDER) do
      local v = sum[o2[1]]
      if v and v ~= 0 then table.insert(chips, (o2[3] and (string.format("+%.1f%%", v)) or ("+" .. n0(v))) .. " " .. o2[2]) end
    end
    table.insert(spec, {"chips", chips})
    table.insert(spec, {"note", "Enchants and buffs aren't included."})
    table.insert(spec, {"sec", "Weakest pieces"})
    local pieces = {}
    for _, s in ipairs(NS.SLOTS) do
      local l = GetInventoryItemLink("player", s.inv)
      if l then
        local il = (C_Item and C_Item.GetDetailedItemLevelInfo and V(C_Item.GetDetailedItemLevelInfo, l)) or select(4, V(GetItemInfo, l)) or 0
        table.insert(pieces, {s = s, l = l, il = il, q = V(GetInventoryItemQuality, "player", s.inv) or 1, tex = V(GetInventoryItemTexture, "player", s.inv)})
      end
    end
    table.sort(pieces, function(a, b) return a.il < b.il end)
    local QN = {[0] = "grey", "white", "green", "blue", "purple", "orange"}
    for i = 1, math.min(4, #pieces) do
      local p = pieces[i]
      local plan = NS.DB().plan[p.s.k]
      local pit = plan and NS.I[plan]
      table.insert(spec, {"card", p.tex, p.q, K.qhex(p.q) .. (p.l:match("%[(.-)%]") or "?") .. "|r", "item level " .. p.il, nil,
        p.s.n .. "  ·  " .. (QN[p.q] or "") .. (pit and ("  ·  plan: " .. pit.n) or ""), p.l})
    end
    table.insert(spec, {"sec", "Accuracy check"})
    table.insert(spec, {"note", "Every item you wear: the game's own item data against Leon's Academy's, and your character sheet against your gear."})
    table.insert(spec, {"btns", {{"Check my gear", function() o.report = NS.Live.report(); o.draw() end, true},
      {"Copy report", function() NS.openBox("text", "Leon's Academy: accuracy check", "Ctrl+C to copy.", o.report or NS.Live.report()) end}}})
    if o.report then
      for line in o.report:gmatch("[^\n]+") do table.insert(spec, {"note", line}) end
    end
    return spec
  end

  function TAB.talList(x, spec)
    -- every talent you have, by tree, from the game: rank, its description at your rank, and whether it's up
    local T = NS.talentTree and NS.talentTree() or {groups = {}}
    for _, g in ipairs(T.groups) do
      local have = {}
      for _, n in ipairs(g.nodes) do if n.rank > 0 then table.insert(have, n) end end
      if #have > 0 then
        table.sort(have, function(a, b) if (a.row or 0) ~= (b.row or 0) then return (a.row or 0) < (b.row or 0) end return (a.col or 0) < (b.col or 0) end)
        table.insert(spec, {"sec", g.name .. " (" .. g.points .. ")"})
        for _, n in ipairs(have) do
          local a = auraOf(n.name)
          local state, col = "passive", C.mute
          if a == "hidden" then state = "hidden in combat"
          elseif type(a) == "table" then
            local left = a.expirationTime and not issecret(a.expirationTime) and a.expirationTime > 0 and (a.expirationTime - GetTime()) or nil
            local stacks = a.applications and not issecret(a.applications) and a.applications > 1 and a.applications or nil
            state = "ACTIVE" .. (stacks and (" x" .. stacks) or "") .. (left and string.format("  %ds", math.floor(left + 0.5)) or ""); col = C.green
          elseif WANT[n.name] and WANT[n.name].aura then state = "ready"
          elseif WANT[n.name] and WANT[n.name].needs then
            local nb = auraOf(WANT[n.name].needs)
            state = type(nb) == "table" and "on" or (nb == "hidden" and "" or WANT[n.name].needs .. " off"); col = type(nb) == "table" and C.green or C.red
          end
          local desc = C_Traits and C_Traits.GetTraitDescription and V(C_Traits.GetTraitDescription, n.entryID, n.rank) or ""
          table.insert(spec, {"card", n.icon, 5, "|cffffffff" .. n.name .. "|r  " .. GREY .. n.rank .. "/" .. n.max .. "|r", state, col, desc or ""})
        end
      end
    end
    if #T.groups == 0 or (T.spent or 0) == 0 then table.insert(spec, {"note", "No talents read yet: open your talent window once, or wait a moment."}) end
    return spec
  end

  function TAB.tal(x, rl)
    local t = x.t
    local tal = readTalents()
    -- the tanking section: for a tank, or anyone with a tanking talent the sheet reads (Holy Shield, Redoubt and the rest)
    local any = false
    for _, w in ipairs(TANK) do if w.pat and tal[w.n] and tal[w.n].rank > 0 then any = true end end
    if rl ~= "tank" and not any then return TAB.talList(x, {}) end
    local spec = {}
    local hsInfo, hsA = tal["Holy Shield"], auraOf("Holy Shield")
    local hsP = pctFrom(WANT["Holy Shield"], 30)
    local rdInfo, rdA = tal["Redoubt"], auraOf("Redoubt")
    local rdP = pctFrom(WANT["Redoubt"])
    local hasHS = hsInfo and hsInfo.rank > 0 and hsP and true or false
    local hasRD = rdInfo and rdInfo.rank > 0 and rdP and true or false
    if hasHS or hasRD then
      table.insert(spec, {"sec", "Block procs, alone and together"})
      -- your block chance right now has any proc that's up in it: take those out, then add each case back
      local s = x.sBoss
      local hsUp, rdUp = hasHS and type(hsA) == "table", hasRD and type(rdA) == "table"
      local baseBlock = math.max(0, s.block - (hsUp and hsP or 0) - (rdUp and rdP or 0))
      local crushes = (x.boss - (x.r.level or 60)) >= 3
      local function case(add)
        local c = {}
        for k2, v in pairs(s) do c[k2] = v end
        c.block = baseBlock + add
        local used = c.miss + c.dodge + c.parry + c.block + c.crit
        c.crush = crushes and math.max(0, math.min(15, 100 - used)) or 0
        c.hit = math.max(0, 100 - used - c.crush)
        c.avoid = c.miss + c.dodge + c.parry + c.block
        return c
      end
      local rows = {{"Neither up", 0, not hsUp and not rdUp}}
      if hasHS then table.insert(rows, {"Holy Shield up", hsP, hsUp and not rdUp}) end
      if hasRD then table.insert(rows, {"Redoubt proc up", rdP, rdUp and not hsUp}) end
      if hasHS and hasRD then table.insert(rows, {"Both up", hsP + rdP, hsUp and rdUp}) end
      table.insert(spec, {"grid", "Level " .. x.boss .. " boss", {"Block", "With block", "Crush"}, nil, nil, true})
      local last
      for _, rw in ipairs(rows) do
        last = case(rw[2])
        local sub = (rw[2] > 0 and ("+" .. rw[2] .. "% block") or "your block alone") .. (rw[3] and ", as you are now" or "")
        table.insert(spec, {"grid", rw[1], {pct(last.block), pct(last.avoid), last.crush > 0.005 and pct(last.crush) or "none"}, sub, last.avoid >= 102.4 and C.gold or nil})
      end
      table.insert(spec, {"stack", rows[#rows][1], string.format("avoid %s  |cff8a8a8a%s with block|r", pct(last.miss + last.dodge + last.parry), pct(last.avoid)), swingSegs(last)})
      table.insert(spec, {"note", "With block: miss, dodge, parry and block together. At 102.4% a boss can't crush you (150% damage). "
        .. (hasHS and string.format("Holy Shield: +%d%% block while it's up. ", hsP) or "")
        .. (hasRD and string.format("Redoubt: +%d%% block for a short while after a hit procs it. ", rdP) or "")
        .. "Procs that are up now are taken out of your block first, so no case counts one twice."})
    end
    table.insert(spec, {"sec", "Damage taken"})
    local irfP = pctFrom(WANT["Improved Righteous Fury"])
    local icP = pctFrom(WANT["Iron Creed"])
    local rf = auraOf("Righteous Fury")
    if irfP then table.insert(spec, {"row", "Improved Righteous Fury", rf == "hidden" and "while Righteous Fury is on" or (type(rf) == "table" and "Righteous Fury is on" or RED .. "Righteous Fury is OFF|r"), "-" .. irfP .. "%", type(rf) == "table" and C.green or nil}) end
    if icP then table.insert(spec, {"row", "Iron Creed", "after Holy Strike, in Righteous Fury", "-" .. icP .. "%"}) end
    local mult = 1 - (t.dr or 0) / 100
    local mult2 = mult * (1 - (irfP or 0) / 100) * (1 - (icP or 0) / 100)
    table.insert(spec, {"row", "Physical damage taken", string.format("%s from armor alone", pct(mult * 100)), pct(mult2 * 100)})
    table.insert(spec, {"pair", "Physical EHP", n0(t.ehp), "With talents up", n0((t.hp or 0) / math.max(0.05, mult2)), nil, C.gold})
    TAB.talList(x, spec)
    if irfP or icP then
      table.insert(spec, {"note", "The game's character sheet counts talents and any proc that's up right now. Damage-taken reductions like Improved Righteous Fury and Iron Creed never show on it."})
    end
    return spec
  end

  -- the WoWSims data: where your goal's weights come from, the Protection run, the Retribution presets
  local SIMNAME = {Strength = "sr", Agility = "ag", Stamina = "st", Intellect = "in", Spirit = "sv", ["Spell Damage"] = "sp",
    ["Holy Spell Damage"] = "hd", ["Attack Power"] = "ap", Hit = "hi", Crit = "cr", Expertise = "ex", Defense = "df",
    Block = "bl", ["Block Value"] = "bv", Dodge = "dg", Parry = "pa", Armor = "ar", ["Bonus Armor"] = "ba", HP5 = "h5"}
  local function g2(v) return v and (math.abs(v) >= 10 and string.format("%.1f", v) or string.format("%.2f", v)) or "-" end
  function TAB.sims()
    local D = NS.D
    local SM = D.sims or {}
    local goal = NS.W.current()
    local G = D.goals[goal]
    local spec = {{"sec", "Your goal: " .. (G and G.name or "Avoidance")}}
    if G then
      table.insert(spec, {"note", G.desc or ""})
      table.insert(spec, {"note", "|cff8cc8ffSource|r  " .. ((rawget(G, "blank") and "Your own weights, made with New weights.") or G.source or "Leon's Academy's own weights (WoWSims has none for this yet).")})
      local w = NS.W.get(goal)
      local order = {}
      for k, v in pairs(w) do table.insert(order, {k, v}) end
      table.sort(order, function(a, b) return a[2] > b[2] end)
      local RP = {hi = 10, hi2 = 10, cr = 14, ex = 10, ex2 = 10, dg = 12, pa = 15, bl = 5}
      for _, e in ipairs(order) do
        local st = NS.W.KNOWN[e[1]]
        local name = st and st[2] or e[1]
        local unit = RP[e[1]] and string.format("per 1%%  ·  %s per rating", g2(e[2] / RP[e[1]])) or "per point"
        table.insert(spec, {"row", name, unit, g2(e[2])})
      end
      table.insert(spec, {"note", NS.W.isOwn(goal) and "|cffffd35aYour own weights|r: change them on the Stat weights page." or "Built-in weights, locked. Copy them on the Stat weights page to make your own."})
    end
    -- the Protection Paladin run backs the Paladin tank goals (and Avoid and Custom); other specs skip it
    if SM.prot and (not G or G.spec == "paladin_protection" or G.spec == "any") then
      local P = SM.prot
      table.insert(spec, {"sec", "WoWSims Protection run (" .. P.date .. ")"})
      table.insert(spec, {"note", P.run .. ". " .. P.units})
      table.insert(spec, {"row", "Stat", "threat (TPS)  ·  survival (TMI)", "spikes (DTPS)"})
      for _, r in ipairs(P.stats) do
        if SIMNAME[r[1]] then
          table.insert(spec, {"row", r[1], string.format("%s  ·  %s", g2(r[3]), g2(r[5])), g2(r[4])})
        end
      end
      table.insert(spec, {"note", "Threat is per Strength = 1, survival per Armor = 1. EHP = survival scaled to Stamina = 1; Prot = threat (spell power = 1) plus survival, one to one. Not measured: " .. table.concat(P.notMeasured or {}, ", ") .. "."})
    end
    -- the shipped WoWSims weights your goal copies, as WoWSims has them
    local src = G and G.wowsims
    for _, ps in ipairs(SM.presets or {}) do
      if src and ps.spec == src.spec and ps.name == src.preset then
        table.insert(spec, {"sec", "WoWSims " .. ps.spec .. ", " .. ps.name .. " (shipped)"})
        for _, r in ipairs(ps.stats) do table.insert(spec, {"row", r[1], "per rating point", g2(r[2])}) end
      end
    end
    table.insert(spec, {"sec", "WoWSims Forever"})
    if SM.ratings then
      local rr = {}
      for _, r in ipairs(SM.ratings) do table.insert(rr, r[1]:gsub("RatingPer.*", "") .. " " .. r[2]) end
      table.insert(spec, {"note", "Rating per 1% (or per Defense point): " .. table.concat(rr, ", ") .. "."})
    end
    if SM.noWeights and #SM.noWeights > 0 then table.insert(spec, {"note", "Specs with a sim but no shipped weights: " .. table.concat(SM.noWeights, ", ") .. "."}) end
    table.insert(spec, {"note", "Checked " .. (SM.checked or "?") .. " at commit " .. (SM.commit or "?") .. ". Recheck: python tools/research_check.py. Sim it yourself: wowsims.com/forever, Stat Weights."})
    return spec
  end

  -- the WoWSims data page (Tools): every raw number and the math from it to each goal's weights (tools/sims_math.py)
  local VERDICT = {same = {"same", C.gold}, differs = {"differs", {1, 0.42, 0.5}}, own = {"own", C.mute}, unused = {"not used", C.mute}}
  function TAB.raw()
    local SM = NS.D.sims or {}
    local DB = NS.DB()
    local maths, byGoal = SM.math or {}, {}
    for _, m in ipairs(maths) do byGoal[m.goal] = m end
    local cur = NS.W.current()
    if o.rawFor ~= cur then o.rawGoal, o.rawFor = nil, cur end  -- follow the goal you pick elsewhere
    local pick = o.rawGoal or cur
    if not byGoal[pick] then pick = maths[1] and maths[1].goal end
    o.rawGoal = pick
    local spec = {{"note", "Every number WoWSims Forever gave us, and the math from it to each goal's default weights. Pick a goal for every class, or a class and then one of its specs' goals, to see its math. Units: hit, crit, expertise, dodge, parry and block per 1%; the rest per point."}}
    -- top down: goals for every class (Overall), the class, then that class's specs, each with its goals.
    -- A goal's spec is "class_tree" (paladin_protection), a class alone (hunter, all its specs), or any (every class).
    local function classOf(g)
      local G = NS.D.goals[g]
      local sp = G and G.spec or "any"
      local c = sp:match("^(%a+)_") or (NS.CLASSLABEL and NS.CLASSLABEL[sp:upper()] and sp) or nil
      return c and c:upper() or nil
    end
    local function treeOf(g)
      local G = NS.D.goals[g]
      local tr = G and G.spec and G.spec:match("^%a+_(%a+)$")
      if not tr then return nil end
      tr = tr == "feralcombat" and "Feral" or tr == "beastmastery" and "Beast Mastery" or (tr:sub(1, 1):upper() .. tr:sub(2))
      return tr
    end
    local have = {}
    for _, m in ipairs(maths) do local c = classOf(m.goal); if c then have[c] = true end end
    local mine = NS.playerClass and NS.playerClass() or nil
    if not (o.rawClass and have[o.rawClass]) then o.rawClass = (mine and have[mine] and mine) or nil end
    if classOf(pick) and (not o.rawPicked or not o.rawClass) then o.rawClass = classOf(pick) end
    if not o.rawClass then for _, cls in ipairs(NS.CLASSORDER or {}) do if have[cls] then o.rawClass = cls; break end end end
    -- a goal's button: its short name, or its full name where two of the class's goals share the short one
    local function goalBtn(m, shorts)
      local G = NS.D.goals[m.goal]
      local label = G and G.short or m.goal
      if shorts and shorts[label] and shorts[label] > 1 and G then label = G.name end
      return {label, function() o.rawGoal = m.goal; o.rawPicked = true; o.draw() end, m.goal == pick}
    end
    local overall = {}
    for _, m in ipairs(maths) do if not classOf(m.goal) then table.insert(overall, goalBtn(m)) end end
    if #overall > 0 then table.insert(spec, {"pick", "Overall", overall}) end
    local crow = {}
    for _, cls in ipairs(NS.CLASSORDER or {}) do
      if have[cls] then
        table.insert(crow, {NS.CLASSLABEL[cls], function() o.rawClass = cls; o.rawPicked = true
          for _, m in ipairs(maths) do if classOf(m.goal) == cls then o.rawGoal = m.goal; break end end
          o.draw() end, cls == o.rawClass})
      end
    end
    if #crow > 0 then table.insert(spec, {"pick", "Class", crow, 84}) end
    local shorts, trees, byTree = {}, {}, {}
    for _, m in ipairs(maths) do
      if classOf(m.goal) == o.rawClass then
        local G = NS.D.goals[m.goal]
        local sh = G and G.short or m.goal
        shorts[sh] = (shorts[sh] or 0) + 1
        local tr = treeOf(m.goal) or "All specs"
        if not byTree[tr] then byTree[tr] = {}; table.insert(trees, tr) end
        table.insert(byTree[tr], m)
      end
    end
    for _, tr in ipairs(trees) do
      local row = {}
      for _, m in ipairs(byTree[tr]) do table.insert(row, goalBtn(m, shorts)) end
      table.insert(spec, {"pick", tr, row})
    end
    table.insert(spec, {"gap", 2})
    local m = byGoal[pick]
    if m then
      local G = NS.D.goals[m.goal] or {}
      table.insert(spec, {"sec", "How " .. (G.name or m.goal) .. " is worked out"})
      table.insert(spec, {"note", "|cff8cc8ffSource|r  " .. m.source .. "."})
      if m.recipe ~= "" then table.insert(spec, {"note", "|cff8cc8ffMath|r  " .. m.recipe .. "."}) end
      local WS = {-300, 78, 78, -96}
      table.insert(spec, {"cols", "STAT", {"RAW", "WORKED OUT", "GOAL SHIPS", ""}, WS, 150, nil, true})
      local why, seen = {}, {}
      local cat
      for _, r in ipairs(m.rows) do
        -- the rows come grouped (Attributes, Attack, Spell power...): a header where the group changes
        if r[7] and r[7] ~= cat then cat = r[7]; table.insert(spec, {"cat", cat}) end
        local vd = VERDICT[r[5]] or VERDICT.own
        table.insert(spec, {"cols", r[1], {r[2] ~= "" and r[2] or "-", r[3], r[4], vd[1]}, WS, 150, {C.mute, C.text, vd[2], vd[2]}})
        if r[6] ~= "" and not seen[r[6]] then seen[r[6]] = true; table.insert(why, r[1] .. ": " .. r[6]) end
      end
      if #why > 0 then table.insert(spec, {"note", "|cffffd35aWhy some differ|r  " .. table.concat(why, ". ") .. "."}) end
      table.insert(spec, {"note", "These are the weights the goal ships. Built-in weights are locked: copy the goal on the Stat weights page to make your own."})
    end
    -- the raw runs and shipped weights sit with the class and spec they feed, closed until you open them:
    -- the one behind the goal you picked first, then the class's others. Any no goal uses go at the bottom.
    local function addRun(run, title)
      table.insert(spec, {"sec", title, true})
      local refs = {}
      for _, rf in ipairs(run.references or {}) do table.insert(refs, rf[1] .. " per " .. rf[2]) end
      table.insert(spec, {"note", run.run .. ", WoWSims " .. run.wowsims .. ". " .. table.concat(refs, "; ") .. ". " .. run.units})
      local ws = {}
      for i = 1, #run.columns do ws[i] = 84 end
      table.insert(spec, {"cols", "STAT", run.columns, ws, 190, nil, true})
      for _, r in ipairs(run.stats) do
        local v, cs = {}, {}
        for i = 2, #r do v[i - 1] = g2(r[i]); cs[i - 1] = r[i] < 0 and VERDICT.differs[2] or C.text end
        table.insert(spec, {"cols", r[1], v, ws, 190, cs})
      end
      table.insert(spec, {"note", "Not measured: " .. table.concat(run.notMeasured or {}, ", ") .. ". " .. (run.stdev or "")})
    end
    local function addPresets(ps, title)
      table.insert(spec, {"sec", title, true})
      local ws = {}
      for i = 1, #ps.names do ws[i] = 110 end
      table.insert(spec, {"cols", "PER RATING POINT", ps.names, ws, 190, nil, true})
      for _, r in ipairs(ps.stats) do
        local v = {}
        for i = 2, #r do v[i - 1] = r[i] and g2(r[i]) or "-" end
        table.insert(spec, {"cols", r[1], v, ws, 190})
      end
    end
    local function feeds(d, g) for _, k in ipairs(d.goals or {}) do if k == g then return true end end end
    local function forClass(d, cls) for _, k in ipairs(d.goals or {}) do if classOf(k) == cls then return true end end end
    local function runName(run) return run.file:gsub("%.json$", "") .. " (" .. run.date .. ")" end
    local srcs = {}  -- {kind, data}
    for _, run in ipairs(SM.runs or {}) do table.insert(srcs, {"run", run}) end
    for _, ps in ipairs(SM.allPresets or {}) do table.insert(srcs, {"ps", ps}) end
    local shown, mineRows, classRows = {}, {}, {}
    for _, sr in ipairs(srcs) do
      if feeds(sr[2], pick) then table.insert(mineRows, sr); shown[sr] = true
      elseif o.rawClass and forClass(sr[2], o.rawClass) then table.insert(classRows, sr); shown[sr] = true end
    end
    local gname = (NS.D.goals[pick] or {}).name or pick
    for _, sr in ipairs(mineRows) do
      if sr[1] == "run" then addRun(sr[2], "Raw run behind " .. gname .. ": " .. runName(sr[2]))
      else addPresets(sr[2], "Shipped weights behind " .. gname .. ": " .. sr[2].spec) end
    end
    local cname = (#mineRows > 0 and "Other " or "") .. ((o.rawClass and NS.CLASSLABEL and NS.CLASSLABEL[o.rawClass]) or o.rawClass or "")
    for _, sr in ipairs(classRows) do
      if sr[1] == "run" then addRun(sr[2], cname .. " raw run: " .. runName(sr[2]))
      else
        -- a set from another class's sim that this class's goals borrow (Druid healing uses priest/healer)
        local owner = tostring(sr[2].spec or ""):match("^(%a+)/")
        local mine = owner and o.rawClass and owner:upper() == o.rawClass
        addPresets(sr[2], cname .. " shipped weights: " .. sr[2].spec .. ((owner and not mine) and
          (" (borrowed from " .. owner:sub(1, 1):upper() .. owner:sub(2) .. ")") or ""))
      end
    end
    local loose = {}
    for _, sr in ipairs(srcs) do if not shown[sr] and #(sr[2].goals or {}) == 0 then table.insert(loose, sr) end end
    for _, sr in ipairs(loose) do
      if sr[1] == "run" then addRun(sr[2], "Raw run no goal uses: " .. runName(sr[2]))
      else addPresets(sr[2], "Shipped weights no goal uses: " .. sr[2].spec) end
    end
    table.insert(spec, {"sec", "Ratings, source and licence"})
    for _, r in ipairs(SM.ratings or {}) do
      local nm = (r[1]:gsub("RatingPer.*", ""))
      table.insert(spec, {"row", nm, nm == "Defense" and "rating per Defense point" or "rating per 1%", g2(r[2])})
    end
    if SM.noWeights and #SM.noWeights > 0 then table.insert(spec, {"note", "Specs WoWSims sims but ships no weights for (you run Stat Weights yourself): " .. table.concat(SM.noWeights, ", ") .. "."}) end
    if SM.unread and #SM.unread > 0 then table.insert(spec, {"note", "Shipped but not read into our snapshot yet: " .. table.concat(SM.unread, ", ") .. "."}) end
    table.insert(spec, {"note", "Data: " .. (SM.licence or "WoWSims Forever, MIT License") .. ". Snapshot checked " .. (SM.checked or "?") .. " at commit " .. (SM.commit or "?") .. "."})
    table.insert(spec, {"note", "Think a number is wrong? Sim it yourself at wowsims.com/forever (Stat Weights) with the settings above and compare. The same tables are in the project's docs/research/wowsims-math.md; open an issue on GitHub with your settings."})
    return spec
  end

  -- ---------------------------------------------------------------- draw
  function o.draw()
    if not f:IsShown() then return end
    local DB = NS.DB()
    if opts.raw then
      st:SetText(string.upper("Raw numbers and the math behind each goal"))
      local ok, err = pcall(function() layout(TAB.raw()) end)
      if not ok and NS.report then NS.report("the WoWSims data page", err) end
      return
    end
    if opts.sims then
      st:SetText(string.upper("WoWSims Forever data behind your goals"))
      local ok, err = pcall(function() layout(TAB.sims()) end)
      if not ok and NS.report then NS.report("the Sims tab", err) end
      return
    end
    local tab = DB.cfg.sheetTab or "over"
    if not TAB[tab] then tab = "over" end
    local pick = DB.cfg.sheetRole or "auto"
    local cls = select(2, UnitClass("player")) or "PALADIN"
    if pick == "melee" or pick == "caster" or pick == "ranged" then pick = "dps" end
    if pick ~= "auto" and NS.canPlay and not NS.canPlay(pick, cls) then pick = "auto" end
    layRoles(cls)
    for k, b in pairs(tabBtns) do
      local on = k == tab
      b.u:SetShown(on); local c = on and C.text or C.mute; b.t:SetTextColor(c[1], c[2], c[3])
    end
    for k, b in pairs(roleBtns) do b:SetOn(k == pick) end
    local ok, err = pcall(function()
      local x = snapshot()
      local rl = role(x, pick)
      for k, b in pairs(roleBtns) do
        local c = (pick == "auto" and (k == rl or (k == "dps" and DPSKIND[rl]))) and C.gold or C.text
        b.t:SetTextColor(c[1], c[2], c[3])
      end
      -- DPS says which it shows: melee, ranged or caster
      if roleBtns.dps then roleBtns.dps:SetLabel(DPSKIND[rl] and ("DPS · " .. (rl == "melee" and "Melee" or rl == "ranged" and "Ranged" or "Caster")) or "DPS") end
      local t, r = x.t, x.r
      -- (2.9.21) while Sim is on: each tile shows the sim'd number, and its change against what you wear beside it
      SIM.w, SIM.s = simPair()
      local simName = SIM.w and (NS.sim.on() and NS.sim.name and NS.sim.name() or "your theory") or nil
      st:SetText(string.upper((simName and ("sim: " .. simName)
        or (t.stale and "some numbers hidden in combat: last reading" or "live from the game")) .. " · vs level " .. x.boss .. " boss"))
      local fP2 = function(v) return f1(v) .. "%" end
      local fN = function(v) return n0(v) or tostring(math.floor(v + 0.5)) end
      local fI = function(v) return tostring(math.floor(v + 0.5)) end
      local function D(k, fmt, min) local dv = dOf(k); return {dv, fmt, min}, dv end
      -- (3.4.0) headline tiles speak to the role you show the sheet as, on every tab: the six stats it leans on most,
      -- picked by your goal's weights (NS.sheetSix)
      local ids = NS.sheetSix(rl, x.cls, (NS.sheetSixWeights(rl)))
      local T = {}
      local function hitNow() local dH, hv = D("hit", fP2); return t.hit + hv, dH end
      local function exNow() local dE, ev = D("ex", fP2); return (t.ex or 0) + ev, dE end
      local function spellHaste() return crB("CR_HASTE_SPELL") or V(UnitSpellHaste, "player") or V(GetHaste) or 0 end
      -- tank
      function T.def(i)
        local dD, dfv = D("def", fI, 0.5)
        local def = math.floor(t.def + dfv + 0.5)
        local crit = SIM.s and SIM.s.crit or t.crit
        local short = t.target - def
        -- (3.8.2) gold only once you reach the target ("short > 0 and nil or C.gold" was always gold)
        local col = short <= 0 and C.gold or nil
        tile(i, "Defense", def .. "/" .. t.target, short > 0 and (short .. " short  ·  crit " .. pct(crit)) or "crit immune", col, dD)
      end
      function T.avoid(i)
        local mdp = x.sBoss.miss + x.sBoss.dodge + x.sBoss.parry
        local sub = BLOCKERS[x.cls] and string.format("%s with block", pct(x.sBoss.avoid, 2)) or ("vs a level " .. x.boss .. " boss")
        local tl = readTalents()
        local hsInfo, rdInfo = tl["Holy Shield"], tl["Redoubt"]
        local hsP, rdP = pctFrom(WANT["Holy Shield"], 30) or 30, pctFrom(WANT["Redoubt"])
        if hsInfo and hsInfo.rank > 0 then
          -- the most block your procs give: both up when you have both (what's up now is already counted)
          local add = type(auraOf("Holy Shield")) == "table" and 0 or hsP
          local both = rdInfo and rdInfo.rank > 0 and rdP
          if both and type(auraOf("Redoubt")) ~= "table" then add = add + rdP end
          if add > 0 then sub = string.format("%s with %s", pct(x.sBoss.avoid + add, 1), both and "procs" or "Holy Shield") end
        end
        local dA, av = D(function(p) return p.miss + p.dodge + p.parry end, function(v) return string.format("%.2f%%", v) end)
        tile(i, "Avoidance", pct(mdp + av, 2), sub, C.line, dA)
      end
      function T.ehp(i)
        local dE, ehv = D("ehp", fN, 0.5)
        local hp, dr = t.hp + dOf("hp"), (t.dr or 0) + dOf("dr")
        tile(i, "Effective HP", n0(t.ehp + ehv), n0(hp) .. " HP  ·  armor " .. pct(dr, 0), {0.55, 0.8, 1}, dE)
      end
      function T.block(i)
        local dB, bv = D("block", fP2)
        local blk = (x.sBoss.block or 0) + bv
        local val = math.floor((r.bv or 0) + dOf("bv") + 0.5)
        tile(i, "Block", pct(blk, 2), blk > 0 and ("blocks " .. val .. " damage") or "no shield on", nil, dB)
      end
      function T.dodge(i)
        local dG, gv = D("dodge", fP2)
        tile(i, "Dodge", pct(x.sBoss.dodge + gv, 2), "and " .. pct(x.sBoss.miss, 2) .. " miss", nil, dG)
      end
      function T.armor(i)
        local dR, rv = D("armor", fN, 0.5)
        local dr = (t.dr or 0) + dOf("dr")
        tile(i, "Armor", n0((t.armor or r.armor or 0) + rv), pct(dr, 1) .. " less damage", nil, dR)
      end
      function T.hit(i)
        local hit, dH = hitNow()
        local sub = rl == "melee" and t.dw and ("of " .. t.hitCap .. "%  ·  white " .. t.dwCap .. "%") or ("of " .. t.hitCap .. "% vs a boss")
        tile(i, "Hit", pct(hit), sub, hit >= t.hitCap and C.gold or nil, dH)
      end
      function T.ex(i)
        local ex, dE = exNow()
        local sub = rl == "tank" and "parries end at 14%" or "of 6.5% vs a boss"
        tile(i, "Expertise", pct(ex), sub, ex >= 6.5 and C.gold or nil, dE)
      end
      -- melee
      function T.paper(i)
        -- paper DPS comes from the game's weapon swing, so the sim shows its attack power change beside it
        tile(i, "Paper DPS", x.paperDPS and f1(x.paperDPS) or nil, x.minD and string.format("%d-%d, %.2fs swing", x.minD, x.maxD, x.speed or 0) or "on the sheet", C.gold,
          (D("ap", function(v) return fI(v) .. " AP" end, 0.5)))
      end
      function T.crit(i)
        local dC, cv = D("mcrit", fP2)
        tile(i, "Crit", pct((r.mcrit or 0) + cv, 2), "+" .. pct(x.critFromAgi, 2) .. " from Agility", {0.55, 0.6, 1}, dC)
      end
      function T.haste(i)
        tile(i, "Haste", pct(x.haste or 0), x.speed and string.format("%.2fs swing", x.speed) or "faster swings")
      end
      function T.ap(i)
        local dP, pv = D("ap", fI, 0.5)
        local ap = (r.ap or 0) + pv
        tile(i, "Attack power", n0(ap), "about +" .. f1(ap / 14) .. " DPS", nil, dP)
      end
      function T.agi(i)
        local dG, gv = D("agi", fI, 0.5)
        tile(i, "Agility", n0(x.agi + gv), "+" .. pct(x.critFromAgi, 2) .. " crit", nil, dG)
      end
      function T.str(i)
        local dS, sv = D("str", fI, 0.5)
        tile(i, "Strength", n0(x.str + sv), "+" .. x.apFromStr .. " attack power", nil, dS)
      end
      -- ranged: Auto Shot from the game's ranged swing; hit and crit as the Offense tab counts them
      local rSpeed, rMin, rMax = V(UnitRangedDamage, "player")
      function T.rdps(i)
        local paper = (rSpeed and rSpeed > 0 and rMax) and (((rMin or 0) + rMax) / 2 / rSpeed) or nil
        tile(i, "Ranged DPS", paper and f1(paper) or nil, (rSpeed and rMax) and string.format("%d-%d, %.2fs shot", rMin or 0, rMax, rSpeed) or "no ranged weapon", C.gold)
      end
      function T.rhit(i)
        local dH, hv = D("hit", fP2)
        local rh = (t.rangedHit or t.hit or 0) + hv
        tile(i, "Ranged hit", pct(rh), "of " .. (t.hitCap or 8) .. "% vs a boss", rh >= (t.hitCap or 8) and C.gold or nil, dH)
      end
      function T.rcrit(i)
        tile(i, "Ranged crit", pct(V(GetRangedCritChance) or r.mcrit or 0, 2), "+" .. pct(x.critFromAgi, 2) .. " from Agility", {0.55, 0.6, 1})
      end
      -- (3.8.2) ranged haste and ranged AP follow Sim mode too: the live number plus the sim's change, shown beside it
      function T.rhaste(i)
        local dH, hv = D("rhaste", fP2)
        tile(i, "Ranged haste", pct((V(GetRangedHaste) or crB("CR_HASTE_RANGED") or 0) + hv), (rSpeed and rSpeed > 0) and string.format("%.2fs shot", rSpeed) or "faster shots", nil, dH)
      end
      function T.rap(i)
        local dP, pv = D("rap", fI, 0.5)
        local b, p, n = V(UnitRangedAttackPower, "player")
        local rap = (b and (b + (p or 0) + (n or 0)) or (r.ap or 0)) + pv
        tile(i, "Ranged AP", n0(rap), "about +" .. f1(rap / 14) .. " DPS", nil, dP)
      end
      -- caster and healer
      function T.sp(i)
        local dS, spv = D("holy", fN, 0.5)
        tile(i, "Spell power", "+" .. (n0(x.sp + spv) or "0"), x.spSchool .. "  ·  +" .. (n0((r.heal or 0) + dOf("heal")) or "0") .. " healing", C.gold, dS)
      end
      function T.shit(i)
        local dH, hv = D("spellHit", fP2)
        local sh = (r.spellHit or 0) + hv
        tile(i, "Spell hit", pct(sh), "of 16% vs a boss", sh >= 16 and C.gold or nil, dH)
      end
      function T.scrit(i)
        local dC, cv = D("scrit", fP2)
        tile(i, "Spell crit", pct((r.scrit or 0) + cv, 2), "+" .. pct(x.scritFromInt, 1) .. " from Intellect", {0.55, 0.6, 1}, dC)
      end
      function T.hcrit(i)
        local dC, cv = D("scrit", fP2)
        tile(i, "Heal crit", pct((r.scrit or 0) + cv, 2), "crits heal 50% more", nil, dC)
      end
      function T.shaste(i)
        tile(i, "Spell haste", pct(spellHaste()), "faster casts")
      end
      function T.heal(i)
        local dH, hv = D("heal", fN, 0.5)
        tile(i, "Healing", "+" .. (n0((r.heal or 0) + hv) or "0"), "+" .. (n0((r.holy or 0) + dOf("holy")) or "0") .. " spell damage", C.green, dH)
      end
      function T.mana(i)
        local dM, mv = D("mana", fN, 0.5)
        tile(i, "Mana", n0((r.mana or 0) + mv), "+" .. n0(x.manaFromInt) .. " from Intellect", {0.45, 0.65, 1}, dM)
      end
      function T.mp5(i)
        local dM, mv = D("mp5", fI, 0.5)
        tile(i, "While casting", math.floor((r.regenIn or 0) * 5 + mv + 0.5) .. " mp5", (r.regenOut and r.regenOut > 0) and (pct((r.regenIn or 0) / r.regenOut * 100, 0) .. " of " .. math.floor(r.regenOut * 5 + 0.5) .. " resting") or "", nil, dM)
      end
      function T.spen(i)
        tile(i, "Spell pen", n0(V(GetSpellPenetration) or 0), "lowers resistances")
      end
      function T.spi(i)
        local dS, sv = D("spi", fI, 0.5)
        tile(i, "Spirit", n0(x.spi + sv), "+" .. math.floor(x.mp5FromSpi + 0.5) .. " mp5 resting", nil, dS)
      end
      function T.int(i)
        local dN, nv = D("int", fI, 0.5)
        tile(i, "Intellect", n0(x.int + nv), "+" .. pct(x.scritFromInt, 2) .. " spell crit", nil, dN)
      end
      function T.hp(i)
        local dH, hv = D("hp", fN, 0.5)
        tile(i, "Health", n0((t.hp or 0) + hv), "+" .. n0(x.hpFromSta) .. " from Stamina", nil, dH)
      end
      for i, c in ipairs(tiles) do
        local fn = T[ids[i] or ""]
        c:SetShown(fn ~= nil)
        if fn then fn(i) end
      end
      o.tileIds = ids -- for tests
      -- (2.9.63) while Sim is on, every tab but Overview (which shows the sim against what you wear) shows the sim
      local sx = x
      if SIM.s and tab ~= "over" then
        local ok2, s2 = pcall(snapshot, SIM.s)
        if ok2 and s2 then sx = s2 end
      end
      NS.__sheetX = sx
      BX, CUR = (sx ~= x) and x or nil, sx
      local spec = TAB[tab](sx, rl)
      f.spec = spec -- what's on the sheet, for tests and /lab check
      layout(spec)
    end)
    if not ok and NS.report then NS.report("the stat sheet", err) elseif not ok then DEFAULT_CHAT_FRAME:AddMessage("Leon's Academy stat sheet: " .. tostring(err)) end
  end
  f:HookScript("OnShow", o.draw)
  -- (2.9.63) Equipped / Theory on Character redraws every open sheet
  NS.__sheets = NS.__sheets or {}
  table.insert(NS.__sheets, {f = f, o = o})
  NS.sheetRefresh = function()
    for _, e in ipairs(NS.__sheets) do if e.f:IsShown() then pcall(e.o.draw) end end
  end
  return o
end

-- ---------------------------------------------------------------- the stat weights page
-- Every goal's weights. Built-in goals are locked (2.9.96); your own sets (Copy, New weights, Import) are editable, and
-- edits re-rank every item at once (the planner, the tooltips).
-- The page opens on the goal you picked on Character and follows it; picking one of your spec's goals here picks it there too.
-- Avoid (with Protection) is built in: its weights show here but can't be edited.
-- Export gives a string to share; Import takes a Leon's Academy string or a Pawn string (as your own set).
-- rating per 1% at level 60, to show each weight per rating point too
local RPER = {hi = 10, cr = 14, ex = 10, ex2 = 10, dg = 12, pa = 15, bl = 5, hs = 10, rhi = 10, scr = 14}
function NS.makeWeightsPage(K, P, W0, H0)
  local C, W, D = K.C, NS.W, NS.D
  local o = {sel = W.current()}
  o.goal = o.sel
  local AVOID = {name = "Avoidance", short = "Avoid", role = "tank", spec = "protection",
    desc = "Miss, dodge, parry and block against a boss: Defense, dodge, parry, block and Agility. Built in: these weights are fixed."}
  local function goalOf(g) return g == "avoid" and AVOID or D.goals[g] end
  -- the goals listed: every editable goal, with Avoid after Prot. (3.8.2) Made fresh each time the list opens, so your
  -- own sets (New weights, Copy, Import) show as soon as you make them; it was made once, when the page was built.
  local function goalList()
    local list = {}
    for _, g in ipairs(W.EDITABLE) do
      if D.goals[g] then table.insert(list, g) end
      if g == "threat" then table.insert(list, "avoid") end
    end
    return list
  end
  -- is g one of the goals your spec shows (so picking it here picks it on Character)?
  local function inSpec(g) for _, e in ipairs(select(2, W.current())) do if e[1] == g then return true end end end
  local LW = 250
  local left = K.card(P, LW, H0, C.card)
  left:SetPoint("TOPLEFT", 0, 0)
  local lt = K.text(left, 18, C.text, "", K.TITLEFONT); lt:SetPoint("TOPLEFT", 16, -14); lt:SetText("Stat weights")
  local ln = K.text(left, 11, C.mute); ln:SetPoint("TOPLEFT", 16, -42); ln:SetWidth(LW - 32); ln:SetWordWrap(true)
  ln:SetText("How much each goal values a point of each stat. Every ranking follows: Top 15, the BiS list and item tooltips.")
  -- the goal: a dropdown (every class and spec has goals, too many for a column of buttons).
  -- Your spec's goals come first, then every class and spec under its own heading.
  local CLASSNAME = {paladin = "Paladin", warrior = "Warrior", rogue = "Rogue", hunter = "Hunter", priest = "Priest",
    shaman = "Shaman", druid = "Druid", mage = "Mage", warlock = "Warlock"}
  local function specLabel(G)
    local sp = G and G.spec
    if not sp or sp == "any" or sp == "protection" then return sp == "protection" and "Paladin · Protection" or "Any spec" end
    local cl, tr = sp:match("^(%a+)_(%a+)$")
    cl = cl or sp
    local name = CLASSNAME[cl] or (cl:sub(1, 1):upper() .. cl:sub(2))
    if not tr then return name end
    tr = tr == "feralcombat" and "Feral" or tr == "beastmastery" and "Beast Mastery" or (tr:sub(1, 1):upper() .. tr:sub(2))
    return name .. " · " .. tr
  end
  o.specLabel = specLabel
  -- keep: the status line says what an action just did (Copy, New weights, Import); otherwise picking a goal clears it
  local function selectGoal(g, keep)
    if not keep and o.status and g ~= o.sel then o.status:SetText("") end
    o.sel = g
    if inSpec(g) and g ~= W.current() then W.pick(g); o.goal = g; if NS.refreshAll then NS.refreshAll() end end
    o.draw()
  end
  o.select = selectGoal
  -- (2.9.20) each part of the card under its own label, placed under the one before, so the text never runs into it
  local lg = K.text(left, 10, C.mute); lg:SetPoint("TOPLEFT", ln, "BOTTOMLEFT", 0, -14); lg:SetText("GOAL")
  local pick = K.button(left, "", LW - 32, 28, true)
  pick:SetPoint("TOPLEFT", lg, "BOTTOMLEFT", 0, -4)
  pick.t:ClearAllPoints(); pick.t:SetPoint("LEFT", 10, 0); pick.t:SetPoint("RIGHT", -24, 0); pick.t:SetJustifyH("LEFT"); pick.t:SetWordWrap(false)
  local arrow = pick:CreateTexture(nil, "OVERLAY")
  arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow"); arrow:SetSize(14, 14); arrow:SetPoint("RIGHT", -8, 0)
  if arrow.SetRotation then arrow:SetRotation(-math.pi / 2) end
  local pickSub = K.text(left, 10, C.mute); pickSub:SetPoint("TOPLEFT", pick, "BOTTOMLEFT", 2, -4); pickSub:SetWidth(LW - 36); pickSub:SetWordWrap(false)
  o.pick = pick
  -- the list that drops down: over the page, scrolls, closes when you pick or click the box again
  local menu = CreateFrame("Frame", nil, left)
  menu:SetFrameStrata("DIALOG")
  menu:SetPoint("TOPLEFT", pick, "BOTTOMLEFT", 0, -2)
  local MH = math.min(H0 - 150, 420)
  menu:SetSize(LW - 32, MH)
  local mbg = K.tex(menu, "BACKGROUND", C.card2 or {0.1, 0.05, 0.08}); mbg:SetAllPoints()
  K.border(menu, C.line, 0.8)
  menu:EnableMouse(true)
  menu:Hide()
  local mlist, mbody = K.scroller(menu, LW - 40, MH - 8)
  mlist:SetPoint("TOPLEFT", 4, -4)
  local mrows = {}
  o.menu, o.menuRows = menu, mrows
  -- (2.9.20) grouped by class: your spec's goals first, then your class's other specs, then every other class. A class
  -- is a heading you click to open or close (yours starts open, and so does the class of the goal on screen); its specs
  -- are subheadings under it, and goals for any spec come last
  local CLASSHEX = {paladin = "f58cba", warrior = "c79c6e", rogue = "fff569", hunter = "abd473", priest = "ffffff",
    shaman = "0070de", druid = "ff7d0a", mage = "69ccf0", warlock = "9482c9"}
  o.open = {}
  local function classOf(G)
    local sp = G and G.spec
    if not sp or sp == "any" then return "any" end
    if sp == "protection" then return "paladin" end
    return sp:match("^(%a+)_") or sp
  end
  local function treeOf(G)
    local lab = specLabel(G)
    return lab:match(" · (.+)$") or "All specs"
  end
  o.classOf = classOf
  local function buildMenu()
    for _, r in ipairs(mrows) do r:Hide() end
    local entries, seen = {}, {}
    local mine, picked, LIST = {}, W.current(), goalList()
    for _, g in ipairs(LIST) do if inSpec(g) then table.insert(mine, g) end end
    if #mine > 0 then
      table.insert(entries, {head = "Your spec · " .. ((NS.spec and NS.spec().name) or ""), gold = true})
      for _, g in ipairs(mine) do table.insert(entries, {g = g, x = 8}); seen[g] = true end
    end
    -- the rest by class, in the list's order, with your class first and goals for any spec last
    local myCls = (NS.realClass and NS.realClass() or NS.playerClass and NS.playerClass() or "PALADIN"):lower()
    local order, groups = {}, {}
    for _, g in ipairs(LIST) do
      if not seen[g] then
        local c = classOf(goalOf(g))
        if not groups[c] then groups[c] = {}; table.insert(order, c) end
        table.insert(groups[c], g)
      end
    end
    table.sort(order, function(a, b)
      local ra = a == myCls and 0 or a == "any" and 2 or 1
      local rb = b == myCls and 0 or b == "any" and 2 or 1
      if ra ~= rb then return ra < rb end
      return false
    end)
    if o.open[myCls] == nil then o.open[myCls] = true end
    local selCls = goalOf(o.sel) and not seen[o.sel] and classOf(goalOf(o.sel))
    if selCls then o.open[selCls] = true end
    for _, c in ipairs(order) do
      local list = groups[c]
      local name = c == "any" and "Any spec" or (CLASSNAME[c] or (c:sub(1, 1):upper() .. c:sub(2)))
      table.insert(entries, {cls = c, name = name, n = #list})
      if o.open[c] then
        local last
        for _, g in ipairs(list) do
          local tr = c ~= "any" and treeOf(goalOf(g)) or nil
          if tr and tr ~= last then table.insert(entries, {head = tr, x = 14}); last = tr end
          table.insert(entries, {g = g, x = c ~= "any" and 22 or 14})
        end
      end
    end
    local y = 0
    for i, e in ipairs(entries) do
      local r = mrows[i]
      if not r then
        r = CreateFrame("Button", nil, mbody)
        r.bg = K.tex(r, "BACKGROUND", C.line, 0); r.bg:SetAllPoints()
        r.hl = K.tex(r, "HIGHLIGHT", {1, 1, 1}, 0.08); r.hl:SetAllPoints()
        r.t = K.text(r, 12, C.text); r.t:SetPoint("RIGHT", -40, 0); r.t:SetJustifyH("LEFT"); r.t:SetWordWrap(false)
        r.m = K.text(r, 9, C.mute); r.m:SetPoint("RIGHT", -6, 0); r.m:SetJustifyH("RIGHT")
        mrows[i] = r
      end
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:SetWidth(LW - 50)
      r.t:SetPoint("LEFT", 8 + (e.x or 0), 0)
      r.g, r.cls = e.g, e.cls
      r.m:SetText("")
      r:SetScript("OnEnter", nil); r:SetScript("OnLeave", nil)
      if e.cls then
        -- a class: click to open or close it
        r:SetHeight(24); r:EnableMouse(true)
        r.t:SetFont(K.FONT, 12, "")
        r.t:SetText("|cff" .. (CLASSHEX[e.cls] or "c8c8c8") .. e.name .. "|r")
        r.m:SetText(o.open[e.cls] and "-" or ("+ " .. e.n))
        r.bg:SetColorTexture(1, 1, 1, 1); r.bg:SetAlpha(0.05)
        r:SetScript("OnClick", function() o.open[e.cls] = not o.open[e.cls]; buildMenu() end)
        y = y + 25
      elseif e.head then
        r:SetHeight(e.gold and 22 or 18); r:EnableMouse(false)
        r.t:SetFont(K.FONT, e.gold and 11 or 10, "")
        r.t:SetText((e.gold and "|cffffd35a" or "|cff8a8a8a") .. string.upper(e.head) .. "|r"); r.bg:SetAlpha(0)
        r:SetScript("OnClick", nil)
        y = y + (e.gold and 22 or 18)
      else
        local G = goalOf(e.g)
        r:SetHeight(22); r:EnableMouse(true)
        r.t:SetFont(K.FONT, 12, "")
        r.t:SetText((G.name or e.g) .. (W.isOwn(e.g) and "  |cffffd35a(yours)|r" or ""))
        r.m:SetText(e.g == picked and "picked" or "")
        r.bg:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
        r.bg:SetAlpha(e.g == o.sel and 0.55 or 0)
        r:SetScript("OnClick", function() menu:Hide(); selectGoal(e.g) end)
        r:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(G.name); GameTooltip:AddLine(specLabel(G), 0.6, 0.6, 0.6); GameTooltip:AddLine(G.desc or "", 1, 1, 1, true); GameTooltip:Show() end)
        r:SetScript("OnLeave", K.hideTip)
        y = y + 22
      end
      r:Show()
    end
    mlist:SetContentHeight(y)
    -- keep the goal on screen in view when the list opens
    mlist:Top()
  end
  o.buildMenu = buildMenu
  pick:SetScript("OnClick", function() if menu:IsShown() then menu:Hide() else buildMenu(); menu:Show() end end)
  P:HookScript("OnHide", function() menu:Hide() end)
  local lr = K.text(left, 10, C.mute); lr:SetPoint("TOPLEFT", pickSub, "BOTTOMLEFT", -2, -18); lr:SetText("RANKING, EVERY GOAL")
  local plate = K.button(left, "", LW - 32, 24)
  plate:SetPoint("TOPLEFT", lr, "BOTTOMLEFT", 0, -4)
  plate:SetScript("OnClick", function() W.setPlate(NS.DB().cfg.customPlate == false); o.draw() end)
  local pn = K.text(left, 10, C.mute); pn:SetPoint("TOPLEFT", plate, "BOTTOMLEFT", 0, -6); pn:SetWidth(LW - 32); pn:SetWordWrap(true)
  pn:SetText("Custom ranks only the best armor your class wears (plate for paladins and warriors), as tank goals do; turn it off to rank any armor you can wear.")
  local capsB = K.button(left, "", LW - 32, 24)
  capsB:SetPoint("TOPLEFT", pn, "BOTTOMLEFT", 0, -14)
  capsB:SetScript("OnClick", function() W.setCaps(not W.caps()); o.draw() end)
  local cn = K.text(left, 10, C.mute); cn:SetPoint("TOPLEFT", capsB, "BOTTOMLEFT", 0, -6); cn:SetWidth(LW - 32); cn:SetWordWrap(true)
  cn:SetText("On: hit stops counting at the cap (8% melee and ranged, 16% spell; a dual-wield goal's white hits to 27%), expertise at 6.5% (14% for tanks) and Defense drops to its past-cap value at the crit-immune mark (440, or 435 against a level 62 boss). Items are judged against your stats without what you wear in that slot.")

  local RW = W0 - LW - 14
  local right = K.card(P, RW, H0, C.card)
  right:SetPoint("TOPLEFT", LW + 14, 0)
  local rt = K.text(right, 20, C.text, "", K.TITLEFONT); rt:SetPoint("TOPLEFT", 16, -14)
  local rs = K.text(right, 10, C.mute); rs:SetPoint("TOPLEFT", rt, "BOTTOMLEFT", 1, -2)
  local rd = K.text(right, 11, C.mute); rd:SetPoint("TOPLEFT", 16, -62); rd:SetWidth(RW - 32); rd:SetWordWrap(true)
  local hd = K.text(right, 10, C.mute); hd:SetPoint("TOPLEFT", 16, -96); hd:SetText("STAT")
  -- the stats scroll in two columns; twelve rows show at once
  local colW = (RW - 32 - 10 - 16) / 2
  local hd2 = K.text(right, 10, C.mute); hd2:SetPoint("TOPLEFT", 16 + colW + 16, -96); hd2:SetText("STAT")
  for _, x in ipairs({16 + colW - 96, 16 + colW + 16 + colW - 96}) do
    local a = K.text(right, 10, C.mute); a:SetPoint("TOPLEFT", x, -96); a:SetText("WEIGHT")
    local b = K.text(right, 10, C.mute); b:SetPoint("TOPLEFT", x + 64, -96); b:SetText("WAS")
  end
  local rows = {}
  local perCol = math.ceil(#W.STATS / 2)
  local shown = math.min(perCol, 11)
  local list, body = K.scroller(right, RW - 32, shown * 23)
  list:SetPoint("TOPLEFT", 16, -114)
  list:SetContentHeight(perCol * 23)
  for i, st in ipairs(W.STATS) do
    local col, rr = math.floor((i - 1) / perCol), (i - 1) % perCol
    local x, y = col * (colW + 16), -rr * 23
    local r = CreateFrame("Frame", nil, body); r:SetSize(colW, 21); r:SetPoint("TOPLEFT", x, y)
    r.bg = K.tex(r, "BACKGROUND", {1, 1, 1}, 0.03); r.bg:SetAllPoints()
    r.l = K.text(r, 12, C.text); r.l:SetPoint("LEFT", 6, 0)
    r.l:SetText(st[2] .. (st[3] and ("  |cff8a8a8a" .. st[3] .. "|r") or ""))
    r.st = st
    local e = CreateFrame("EditBox", nil, r)
    e:SetSize(58, 19); e:SetPoint("RIGHT", -38, 0)
    e:SetFont(K.FONT, 12, ""); e:SetJustifyH("RIGHT"); e:SetAutoFocus(false); e:SetTextInsets(4, 4, 0, 0)
    e:SetTextColor(C.text[1], C.text[2], C.text[3])
    e.bg = K.tex(e, "BACKGROUND", C.card2); e.bg:SetAllPoints()
    K.border(e, C.line, 0.35)
    e.k = st[1]
    local function apply(self)
      if o.sel == "avoid" then o.draw() return end
      local v = tonumber(((self:GetText() or ""):gsub(",", ".")))
      local cur = W.get(o.sel)[self.k] or 0
      if v and v ~= cur then W.set(o.sel, self.k, v) end
      o.draw()
    end
    e:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEditFocusLost", apply)
    e:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    e:SetScript("OnTabPressed", function(self) self:ClearFocus(); local nx = rows[i + 1] or rows[1]; nx.e:SetFocus() end)
    -- keep the box you're typing in on screen
    e:SetScript("OnEditFocusGained", function()
      local top, cur = rr * 23, list:GetVerticalScroll() or 0
      if top < cur then list:SetVerticalScroll(top) elseif top + 23 > cur + shown * 23 then list:SetVerticalScroll(top + 23 - shown * 23) end
    end)
    r.e = e
    r.l:SetPoint("RIGHT", e, "LEFT", -4, 0); r.l:SetJustifyH("LEFT"); r.l:SetWordWrap(false)
    r.d = K.text(r, 10, C.mute); r.d:SetPoint("RIGHT", -4, 0); r.d:SetJustifyH("RIGHT")
    rows[i] = r
  end
  local by = -114 - shown * 23 - 10
  local note = K.text(right, 10, C.mute); note:SetPoint("TOPLEFT", 16, by); note:SetWidth(RW - 32); note:SetWordWrap(true)
  note:SetText("Scroll for every stat. Hit, crit, haste, expertise, dodge, parry and block are per 1%; weapon DPS per 1 damage per second. Only the ratios inside a goal matter. Imported rating weights turn into percent at level 60 (10 hit, 14 crit, 10 expertise, 12 dodge, 15 parry, 5 block per 1%).")
  -- (2.9.96) the buttons in two labelled rows: your own sets (New, Copy, Rename, Delete, Reset), then sharing and
  -- starting over. Built-in goals are locked: Copy, New weights or Import make a set of your own to change.
  local btnY = by - 46
  local l1 = K.text(right, 10, C.mute); l1:SetPoint("TOPLEFT", 16, btnY); l1:SetText("YOUR OWN WEIGHTS")
  local bNew = K.button(right, "New weights", 104, 26, true); bNew:SetPoint("TOPLEFT", 16, btnY - 14)
  -- your own copies of a goal: Copy makes one (listed with the goal's spec, right after it), Rename and Delete for yours
  local bDup = K.button(right, "Copy", 80, 26); bDup:SetPoint("LEFT", bNew, "RIGHT", 6, 0)
  local bRen = K.button(right, "Rename", 84, 26); bRen:SetPoint("LEFT", bDup, "RIGHT", 6, 0)
  local bDel = K.button(right, "Delete", 80, 26); bDel:SetPoint("LEFT", bRen, "RIGHT", 6, 0); bDel.armed = false
  local bRes = K.button(right, "Reset this set", 130, 26); bRes:SetPoint("LEFT", bDel, "RIGHT", 22, 0)
  local l2 = K.text(right, 10, C.mute); l2:SetPoint("TOPLEFT", 16, btnY - 50); l2:SetText("SHARE")
  local bExp = K.button(right, "Export", 88, 26); bExp:SetPoint("TOPLEFT", 16, btnY - 64)
  local bImp = K.button(right, "Import", 88, 26); bImp:SetPoint("LEFT", bExp, "RIGHT", 6, 0)
  -- Restore all to defaults: every set at once, so it asks twice, like Delete. (3.8.2) Start from EHP is gone: Copy
  -- makes a set from any goal, EHP included
  local bAll = K.button(right, "Restore all to defaults", 172, 26); bAll:SetPoint("LEFT", bImp, "RIGHT", 22, 0); bAll.armed = false
  local l3 = K.text(right, 10, C.mute); l3:SetPoint("BOTTOMLEFT", bAll, "TOPLEFT", 0, 4); l3:SetText("START OVER")
  o.bDup, o.bRen, o.bDel, o.bAll, o.bRes, o.bNew, o.bImp, o.bExp = bDup, bRen, bDel, bAll, bRes, bNew, bImp, bExp
  local status = K.text(right, 11, C.mute); status:SetPoint("TOPLEFT", 16, btnY - 98); status:SetWidth(RW - 32); status:SetWordWrap(true)
  o.status = status
  local function nameOf(g) return goalOf(g) and goalOf(g).name or g end
  bExp:SetScript("OnClick", function()
    NS.openBox("text", "Leon's Academy: " .. nameOf(o.sel) .. " weights", "Ctrl+C to copy. Anyone with Leon's Academy can paste it into Stat weights, Import.", W.export(o.sel))
  end)
  bImp:SetScript("OnClick", function()
    local g = o.sel
    if g == "avoid" then return end
    local own = W.isOwn(g)
    NS.openBox("paste", "Leon's Academy: import " .. (own and ("into " .. nameOf(g)) or "weights"),
      "Paste a weights string from Leon's Academy or a stat weights addon (Ctrl+V). " .. (own and ("It replaces " .. nameOf(g) .. "'s weights.")
        or ("It becomes your own set, named after the string, ranking like " .. nameOf(g) .. ". " .. nameOf(g) .. " stays as it is.")), "",
      function(str)
        local ok, msg, id = W.import(g, str)
        if ok and id and id ~= g then status:SetText(msg .. ". It's listed with " .. specLabel(goalOf(id)) .. "'s goals."); selectGoal(id, true) else o.draw() end
        return ok, msg
      end)
  end)
  bNew:SetScript("OnClick", function()
    local g = (o.sel ~= "avoid" and goalOf(o.sel)) and o.sel or W.current()
    if g == "avoid" then g = "threat" end
    local base = goalOf(g) and (goalOf(g).base or g) or g
    NS.openBox("paste", "Leon's Academy: new weights", "Type a name for your new set, then Create. It starts with every weight empty for you to fill in, ranks items the way "
      .. nameOf(base) .. " does (its role, hit and armor rules) and is listed with " .. specLabel(goalOf(base)) .. "'s goals.", "",
      function(t)
        local id = W.newGoal(g, t)
        if not id then return false, "couldn't make a set from " .. nameOf(g) .. "." end
        status:SetText(nameOf(id) .. " is your own set, every weight empty: type a number into a box and press Enter.")
        selectGoal(id, true)
        return true, "made " .. nameOf(id) .. "."
      end, "Create")
  end)
  bRes:SetScript("OnClick", function()
    if not W.isOwn(o.sel) then return end
    W.reset(o.sel)
    status:SetText(nameOf(o.sel) .. (goalOf(o.sel).blank and " is empty again." or (" is back to " .. nameOf(goalOf(o.sel).base) .. "'s weights.")))
    o.draw()
  end)
  bAll:SetScript("OnClick", function(self)
    local now = GetTime and GetTime() or 0
    if self.armed and now - self.armed < 4 then
      self.armed = false; self:SetLabel("Restore all to defaults")
      local n = W.resetAll()
      status:SetText(string.format("Your sets are back where they started (%d had weights of their own), and Drop weights at caps and best armor only are on again. Your sets stay.", n))
      o.draw()
    else
      self.armed = now; self:SetLabel("Sure? Every set")
      status:SetText("Click again to put every set of yours back where it started: copies take the weights of the goal they came from, New weights sets go empty. Your sets stay.")
      if C_Timer then C_Timer.After(4, function() if self.armed and (GetTime and GetTime() or 0) - self.armed >= 4 then self.armed = false; self:SetLabel("Restore all to defaults") end end) end
    end
  end)

  bDup:SetScript("OnClick", function()
    if o.sel == "avoid" then return end
    local id = W.copyGoal(o.sel)
    if not id then return end
    status:SetText("Copied " .. nameOf(o.sel) .. " to " .. nameOf(id) .. ", your own set. It's listed with " .. specLabel(goalOf(id)) .. "'s goals; change its weights here.")
    selectGoal(id, true)
  end)
  bRen:SetScript("OnClick", function()
    local g = o.sel
    if not W.isCopy(g) then return end
    NS.openBox("paste", "Leon's Academy: rename " .. nameOf(g), "Type the goal's new name.", nameOf(g), function(t) local ok, msg = W.renameGoal(g, t); o.draw(); return ok, msg end, "Save")
  end)
  -- Delete asks twice: the first click arms it for a few seconds
  bDel:SetScript("OnClick", function(self)
    local g = o.sel
    if not W.isCopy(g) then return end
    local now = GetTime and GetTime() or 0
    if self.armed and now - self.armed < 4 then
      self.armed = false; self:SetLabel("Delete")
      local name, base = nameOf(g), goalOf(g).base
      W.deleteGoal(g)
      status:SetText(name .. " deleted.")
      o.goal = W.current(); o.sel = base or o.goal
      o.draw()
    else
      self.armed = now; self:SetLabel("Sure?")
      if C_Timer then C_Timer.After(4, function() if self.armed and (GetTime and GetTime() or 0) - self.armed >= 4 then self.armed = false; self:SetLabel("Delete") end end) end
    end
  end)

  function o.draw()
    local DB = NS.DB()
    -- follow your goal: when it changes (on Character, or your spec changes), show it
    local cur = W.current()
    if cur ~= o.goal then o.goal = cur; o.sel = cur end
    if not goalOf(o.sel) then o.sel = W.EDITABLE[1] end
    local G = goalOf(o.sel)
    -- built-in goals (and Avoid) are locked: their weights show but can't be changed
    local fixed = o.sel == "avoid" or W.locked(o.sel)
    local own = W.isOwn(o.sel)
    pick:SetLabel((G.name or o.sel) .. (own and "  |cffffd35a(yours)|r" or ""))
    pickSub:SetText(specLabel(G) .. (o.sel == cur and "  ·  your goal" or ""))
    if menu:IsShown() then buildMenu() end
    plate:SetLabel("Custom: best armor only " .. (DB.cfg.customPlate ~= false and "ON" or "OFF"))
    plate:SetOn(DB.cfg.customPlate ~= false)
    capsB:SetLabel("Drop weights at caps: " .. (W.caps() and "ON" or "OFF")); capsB:SetOn(W.caps())
    rt:SetText(G.name)
    -- whether this is the goal your gear is ranked by now, or another spec's
    local whose = o.sel == cur and "your goal" or inSpec(o.sel) and "not picked" or (G.spec and G.spec ~= "any" and (specLabel(G) .. " spec")) or "not picked"
    rs:SetText(string.upper((G.role == "tank" and "tank" or G.role == "heal" and "healer" or "damage") .. " goal  ·  " .. whose .. "  ·  " .. (o.sel == "avoid" and "fixed weights" or own and "your own weights" or "built-in, locked")))
    rd:SetText(G.desc or "")
    -- (2.9.96) the line under the buttons says why a built-in goal's boxes don't take numbers, and once after the
    -- update which of your changed weights became your own copies
    local LOCKHINT = "Built-in weights are locked. Copy this goal, or make New weights, for a set of your own to change."
    if W.moved and P:IsShown() then
      status:SetText("Built-in weights are locked now. Your changed weights became your own copies, so nothing ranks differently: " .. table.concat(W.moved, ", ") .. ".")
      W.moved = nil
    elseif fixed and o.sel ~= "avoid" and (status:GetText() or "") == "" then status:SetText(LOCKHINT)
    elseif not fixed and status:GetText() == LOCKHINT then status:SetText("") end
    local w, def = W.get(o.sel), W.defaults(o.sel)
    for _, r in ipairs(rows) do
      local v, d = w[r.e.k], def[r.e.k]
      if fixed and r.e:HasFocus() then r.e:ClearFocus() end
      r.e:EnableMouse(not fixed)
      local tc = fixed and C.mute or C.text
      r.e:SetTextColor(tc[1], tc[2], tc[3])
      if not r.e:HasFocus() then r.e:SetText(v and tostring(math.floor(v * 1000 + 0.5) / 1000) or "") end
      local rp = RPER[r.e.k]
      r.l:SetText(r.st[2] .. "  |cff8a8a8a" .. (rp and ("/1%" .. (v and v ~= 0 and string.format(" · %s/rating", tostring(math.floor(v / rp * 1000 + 0.5) / 1000)) or "")) or (r.st[3] or "")) .. "|r")
      local diff = own and (v or 0) ~= (d or 0)
      r.d:SetText(diff and (d and tostring(d) or "0") or "")
      r.bg:SetColorTexture(1, 1, 1, diff and 0.08 or 0.03)
    end
    bRes:SetEnabled(W.edited(o.sel))
    bImp:SetEnabled(o.sel ~= "avoid")
    bDup:SetEnabled(o.sel ~= "avoid")
    bRen:SetEnabled(W.isCopy(o.sel)); bDel:SetEnabled(W.isCopy(o.sel))
    bAll:SetEnabled(W.anyChanged() or bAll.armed and true or false)
  end
  P.Refresh = function() o.draw() end
  -- opening the page shows the goal you picked, even after browsing another
  P:HookScript("OnShow", function() o.goal = W.current(); o.sel = o.goal; o.status:SetText(""); o.draw() end)
  NS.weightsPage = o
  return o
end
