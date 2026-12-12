-- Leon's Academy: talent trees, your specs (your two in the game and saved ones), and the Talents page.
-- Forever's talents are one C_Traits tree per class holding the three vanilla trees as trait groups
-- (C_Traits.GetGroupDisplayInfoByTreeID: name and order; each node's groupIDs says which). Everything here is read
-- from the game: talent names, icons, ranks, descriptions at your rank, and where each sits (posX/posY on a grid).
-- Without groups, sub-trees or three columns of positions tell the trees apart.
local ADDON, NS = ...
NS = NS or {}

local function V(f, ...) local L = NS.Live; if not L then return nil end; return L.V(f, ...) end

-- each class's trees, left to right as the game draws them, and the role each plays
NS.CLASS_TREES = {
  PALADIN = {{"Holy", "healer"}, {"Protection", "tank"}, {"Retribution", "melee"}},
  WARRIOR = {{"Arms", "melee"}, {"Fury", "melee"}, {"Protection", "tank"}},
  DRUID = {{"Balance", "caster"}, {"Feral Combat", "melee"}, {"Restoration", "healer"}},
  PRIEST = {{"Discipline", "healer"}, {"Holy", "healer"}, {"Shadow", "caster"}},
  SHAMAN = {{"Elemental", "caster"}, {"Enhancement", "melee"}, {"Restoration", "healer"}},
  MAGE = {{"Arcane", "caster"}, {"Fire", "caster"}, {"Frost", "caster"}},
  WARLOCK = {{"Affliction", "caster"}, {"Demonology", "caster"}, {"Destruction", "caster"}},
  ROGUE = {{"Assassination", "melee"}, {"Combat", "melee"}, {"Subtlety", "melee"}},
  HUNTER = {{"Beast Mastery", "melee"}, {"Marksmanship", "melee"}, {"Survival", "melee"}},
}

local function className() return select(2, UnitClass("player")) or "PALADIN" end
NS.className = className

-- the roles each class can play: its trees' roles, and a Feral druid tanks in Bear Form
NS.CLASS_ROLES = {}
for cls, trees in pairs(NS.CLASS_TREES) do
  local have = {}
  for _, tr in ipairs(trees) do have[tr[2]] = true end
  if cls == "DRUID" then have.tank = true end
  have.dps = true -- (2.9.32) every class can show its damage: melee, ranged or caster, picked for it
  NS.CLASS_ROLES[cls] = have
end
function NS.canPlay(role, cls)
  local have = NS.CLASS_ROLES[cls or className()]
  return have == nil or have[role] == true
end
-- the tree a class starts on when it has no points and none is picked, if gear says nothing
NS.DEFAULT_SPEC = {PALADIN = 2}

-- a stance or form that says you tank: Righteous Fury, Defensive Stance, Bear Form
local function inTankStance(cls)
  local aura = NS.auraOf
  if cls == "PALADIN" and aura and type(aura("Righteous Fury")) == "table" then return true end
  local form = GetShapeshiftFormID and V(GetShapeshiftFormID)
  if cls == "DRUID" and (form == 5 or form == 8) then return true end
  if cls == "WARRIOR" and (form == 18 or (aura and type(aura("Defensive Stance")) == "table")) then return true end
  return false
end
NS.inTankStance = inTankStance

-- the role your gear and stance point to, among the roles your class can play (live numbers: NS.liveStats().live)
function NS.guessRole(r, cls)
  cls = cls or className()
  r = r or (NS.liveStats and NS.liveStats().live) or {}
  local can = function(role) return NS.canPlay(role, cls) end
  if can("tank") and inTankStance(cls) then return "tank" end
  local heal, sp, ap = r.heal or 0, r.holy or 0, r.ap or 0
  if can("healer") and heal > sp + 30 then return "healer" end
  if can("caster") and sp > ap / 2 then return "caster" end
  local shield = (r.blockSheet or 0) > 0 and GetInventoryItemLink and GetInventoryItemLink("player", 17)
  if can("tank") and shield and (cls == "WARRIOR" or cls == "PALADIN") then return "tank" end
  if can("melee") then return "melee" end
  if can("caster") then return "caster" end
  return "melee"
end

-- one axis of a tree's grid: first line, step (the smallest gap that's more than a quarter of the median gap), last line
function NS.gridAxis(values)
  local v = {}
  for i, x in ipairs(values) do v[i] = x end
  table.sort(v)
  local gaps = {}
  for i = 2, #v do local d = v[i] - v[i - 1]; if d > 0 then table.insert(gaps, d) end end
  local first = v[1] or 0
  if #gaps == 0 then return {first = first, step = 1, last = first} end
  table.sort(gaps)
  local least = gaps[math.floor(#gaps / 2) + 1] / 4
  local step = gaps[#gaps]
  for _, d in ipairs(gaps) do if d > least then step = d; break end end
  local last = first
  for i = 2, #v do
    if v[i] - v[i - 1] > 4 * step then break end
    last = v[i]
  end
  return {first = first, step = step, last = last}
end
function NS.gridLine(x, a)
  if x > a.last + 4 * a.step then
    local t = x / 10
    local k = (t - a.first) / a.step
    local r = math.floor(k + 0.5)
    if r >= 0 and t <= a.last + a.step / 4 and math.abs(k - r) < 0.25 then x = t end
  end
  return math.max(0, math.floor((x - a.first) / a.step + 0.5))
end

-- ---------------------------------------------------------------- reading the tree
-- a node's rank in a config (a choice node counts only its chosen entry)
local function rankIn(info, entryID)
  local rank = info.activeRank or info.currentRank or info.ranksPurchased or 0
  local active = type(info.activeEntry) == "table" and info.activeEntry.entryID
  if active and entryID and active ~= entryID then rank = 0 end
  return rank
end
-- the ranks a config holds, by node: how Bulwark reads your other spec (the tree's shape is the same for both)
local function readRanks(configID, T)
  if not configID or not C_Traits then return nil end
  local out, any = {}, false
  for _, n in ipairs(T.list) do
    local info = V(C_Traits.GetNodeInfo, configID, n.id)
    if type(info) == "table" then any = true; out[n.id] = rankIn(info, n.entryID) end
  end
  return any and out or nil
end
NS.readRanks = readRanks

-- your game specs: Forever has two (Primary, Secondary), one active. The active one is read with the tree; the other
-- through its config (C_SpecializationInfo.GetCombatConfigIDForSpecGroup). What was read is kept, so a spec the
-- game won't show right now still has its last reading.
local function readGameSpecs(T)
  local SI = C_SpecializationInfo
  local active = (SI and SI.GetActiveSpecGroup and V(SI.GetActiveSpecGroup)) or 1
  local num = SI and SI.GetNumSpecGroups and V(SI.GetNumSpecGroups)
  local DB = NS.DB and NS.DB()
  local mem = DB and DB.gameRanks
  if DB and not mem then DB.gameRanks = {}; mem = DB.gameRanks end
  local cls = className()
  local out = {}
  for g = 1, math.max(1, math.min(2, num or 2)) do
    local e = {id = "g" .. g, kind = "game", slot = g, name = g == 1 and "Primary" or "Secondary", active = g == active}
    if g == active then
      e.ranks = {}
      for _, n in ipairs(T.list) do e.ranks[n.id] = n.rank end
      if #T.list == 0 then e.ranks = nil end
    else
      local cid = SI and SI.GetCombatConfigIDForSpecGroup and V(SI.GetCombatConfigIDForSpecGroup, g)
      if cid and cid ~= T.configID then e.ranks = readRanks(cid, T) end
    end
    e.readable = e.ranks ~= nil
    if mem then
      if e.ranks then mem[g] = {cls = cls, ranks = e.ranks}
      elseif type(mem[g]) == "table" and mem[g].cls == cls then e.ranks, e.stale = mem[g].ranks, true end
    end
    e.ranks = e.ranks or {}
    table.insert(out, e)
  end
  return out
end

local cache, cacheAt = nil, -10
function NS.talentTree(force)
  local now = GetTime and GetTime() or 0
  if cache and not force and not NS.talentsDirty and now - cacheAt < 2 then return cache end
  local T = {groups = {}, nodes = {}, list = {}}
  local configID = C_ClassTalents and V(C_ClassTalents.GetActiveConfigID)
  if not configID and C_SpecializationInfo then
    local g = V(C_SpecializationInfo.GetActiveSpecGroup)
    configID = g and V(C_SpecializationInfo.GetCombatConfigIDForSpecGroup, g)
  end
  local config = configID and C_Traits and V(C_Traits.GetConfigInfo, configID)
  local treeID = type(config) == "table" and type(config.treeIDs) == "table" and config.treeIDs[1]
  T.configID, T.treeID = configID, treeID
  local ids = treeID and V(C_Traits.GetTreeNodes, treeID)
  for _, nodeID in ipairs(type(ids) == "table" and ids or {}) do
    local info = V(C_Traits.GetNodeInfo, configID, nodeID)
    if type(info) == "table" and (info.isVisible ~= false) then
      local active = type(info.activeEntry) == "table" and info.activeEntry.entryID
      local entryID = active or (type(info.entryIDs) == "table" and info.entryIDs[1])
      local entry = entryID and V(C_Traits.GetEntryInfo, configID, entryID)
      local def = type(entry) == "table" and entry.definitionID and V(C_Traits.GetDefinitionInfo, entry.definitionID)
      local spell = type(def) == "table" and def.spellID
      if spell then
        local n = {id = nodeID, entryID = entryID, spell = spell, rank = rankIn(info, entryID), max = info.maxRanks or 1,
          x = info.posX, y = info.posY, sub = info.subTreeID or (type(entry) == "table" and entry.subTreeID) or nil,
          groups = type(info.groupIDs) == "table" and info.groupIDs or nil, edges = info.visibleEdges, reqs = {}}
        n.name = (C_Spell and C_Spell.GetSpellName and V(C_Spell.GetSpellName, spell)) or (GetSpellInfo and V(GetSpellInfo, spell)) or ("Talent " .. nodeID)
        n.icon = (C_Spell and C_Spell.GetSpellTexture and V(C_Spell.GetSpellTexture, spell)) or 134400
        T.nodes[nodeID] = n
        table.insert(T.list, n)
      end
    end
  end
  -- arrows: a talent that needs another at full rank (the game's edges point from the one you need to the one it opens)
  for _, n in ipairs(T.list) do
    for _, e in ipairs(type(n.edges) == "table" and n.edges or {}) do
      local t = type(e) == "table" and T.nodes[e.targetNode]
      if t then table.insert(t.reqs, n) end
    end
  end
  -- group into specs
  local trees = NS.CLASS_TREES[className()] or {{"Talents", "melee"}}
  local bySub = {}
  for _, n in ipairs(T.list) do if n.sub then bySub[n.sub] = true end end
  local groups = {}
  local tg = treeID and C_Traits.GetGroupDisplayInfoByTreeID and V(C_Traits.GetGroupDisplayInfoByTreeID, treeID)
  if type(tg) == "table" and #tg > 0 then
    -- the game's own trees: trait groups in their order
    table.sort(tg, function(a, b) return (a.orderIndex or 0) < (b.orderIndex or 0) end)
    local byGroup = {}
    for i, gi in ipairs(tg) do
      groups[i] = {key = gi.groupID, name = gi.displayName or (trees[i] and trees[i][1]) or ("Tree " .. i), nodes = {}}
      byGroup[gi.groupID] = groups[i]
    end
    for _, n in ipairs(T.list) do
      for _, gid in ipairs(n.groups or {}) do
        local g = byGroup[gid]
        if g then table.insert(g.nodes, n); break end
      end
    end
  elseif next(bySub) then
    local subs = {}
    for id in pairs(bySub) do table.insert(subs, id) end
    table.sort(subs)
    for i, id in ipairs(subs) do
      local si = C_Traits and C_Traits.GetSubTreeInfo and V(C_Traits.GetSubTreeInfo, configID, id)
      groups[i] = {key = id, name = (type(si) == "table" and si.name) or (trees[i] and trees[i][1]) or ("Tree " .. i), nodes = {}}
      for _, n in ipairs(T.list) do if n.sub == id then table.insert(groups[i].nodes, n) end end
    end
  else
    -- three columns of talents: split where the gaps between talents' x are widest
    local xs = {}
    for _, n in ipairs(T.list) do if n.x then table.insert(xs, n.x) end end
    table.sort(xs)
    local k = #trees
    local cuts = {}
    if #xs >= k and k > 1 then
      local gaps = {}
      for i = 2, #xs do table.insert(gaps, {xs[i] - xs[i - 1], (xs[i] + xs[i - 1]) / 2}) end
      table.sort(gaps, function(a, b) return a[1] > b[1] end)
      for i = 1, k - 1 do if gaps[i] and gaps[i][1] > 0 then table.insert(cuts, gaps[i][2]) end end
      table.sort(cuts)
    end
    for i = 1, #cuts + 1 do groups[i] = {key = i, name = (trees[i] and trees[i][1]) or ("Tree " .. i), nodes = {}} end
    for _, n in ipairs(T.list) do
      local g = 1
      for i, c in ipairs(cuts) do if (n.x or 0) > c then g = i + 1 end end
      table.insert(groups[g].nodes, n)
    end
  end
  for i, g in ipairs(groups) do
    g.index = i
    g.role = trees[i] and trees[i][2] or "melee"
    g.points = 0
    for _, n in ipairs(g.nodes) do n.group = i; g.points = g.points + n.rank end
    -- a grid from the positions: talents a few units off their line stay on it, and a position with an extra zero
    -- (some trees have one) is read at a tenth
    local xs, ys = {}, {}
    for _, n in ipairs(g.nodes) do table.insert(xs, n.x or 0); table.insert(ys, n.y or 0) end
    local ax, ay = NS.gridAxis(xs), NS.gridAxis(ys)
    g.cols, g.rows = 1, 1
    for _, n in ipairs(g.nodes) do
      n.col, n.row = NS.gridLine(n.x or 0, ax) + 1, NS.gridLine(n.y or 0, ay) + 1
      g.cols, g.rows = math.max(g.cols, n.col), math.max(g.rows, n.row)
    end
  end
  T.groups = groups
  -- points you can spend
  local budget
  local cur = treeID and C_Traits.GetTreeCurrencyInfo and V(C_Traits.GetTreeCurrencyInfo, configID, treeID, false)
  if type(cur) == "table" then
    for _, c in ipairs(cur) do if c.maxQuantity then budget = (budget or 0) + c.maxQuantity end end
  end
  T.budget = budget or math.max(0, math.min(51, (UnitLevel("player") or 60) - 9))
  T.spent = 0
  for _, n in ipairs(T.list) do T.spent = T.spent + n.rank end
  T.game = readGameSpecs(T)
  cache, cacheAt, NS.talentsDirty = T, now, nil
  -- (2.9.38) the game's own spec changed (a respec, a loadout, the other spec group): pick your game spec again, so the
  -- goals, the stat sheet's Auto and the plan follow what you now play, not a saved spec or a tree picked before
  local DB = NS.DB and NS.DB()
  local act
  for _, e in ipairs(T.game) do if e.active then act = e end end
  local best, bp = nil, 0
  for i, g in ipairs(T.groups) do if (g.points or 0) > bp then best, bp = i, g.points end end
  if DB and act and best and #T.list > 0 then
    local sig = act.id .. ":" .. best
    if DB.cfg.liveSpec ~= sig then
      DB.cfg.liveSpec = sig
      local cls = className()
      local own = not (NS.playerClass and NS.playerClass() ~= cls)
      local off = (DB.cfg.specSel ~= nil and DB.cfg.specSel ~= act.id) or (DB.cfg.spec and DB.cfg.spec[cls] ~= nil)
      if own and off and NS.selectSpec then
        local id = act.id
        local function go() pcall(NS.selectSpec, id) end
        if C_Timer and C_Timer.After then C_Timer.After(0, go) else go() end
      end
    end
  end
  if NS.syncPlan then pcall(NS.syncPlan) end
  return T
end

-- ---------------------------------------------------------------- specs: your two from the game, and saved ones
-- A spec is {id, kind = "game" or "saved", name, ranks = {[nodeID] = rank}}. Saved specs (DB.specs) are theory: a Ret
-- spec you might play, with its own gear. The spec you pick (DB.cfg.specSel) drives the goals, the stat sheet's role
-- and the gear plan: DB.plan is always the picked spec's gear, and the others wait in DB.specGear by spec id.
local function saved()
  local DB = NS.DB()
  DB.specs = DB.specs or {}
  return DB.specs
end
local function treeOfRanks(T, ranks)
  local pts = {}
  for i in ipairs(T.groups) do pts[i] = 0 end
  for _, n in ipairs(T.list) do if n.group then pts[n.group] = pts[n.group] + (ranks[n.id] or 0) end end
  local best, bp = nil, 0
  for i, p in ipairs(pts) do if p > bp then best, bp = i, p end end
  return best, pts
end
NS.treeOfRanks = treeOfRanks

function NS.specList()
  local T = NS.talentTree()
  local DB = NS.DB()
  local cls = className()
  -- the old talent plan becomes a saved spec, once
  if DB.talentPlan and next(DB.talentPlan) and #T.list > 0 then
    local r = {}
    for _, n in ipairs(T.list) do r[n.id] = DB.talentPlan[n.id] or n.rank end
    DB.cfg.specSeq = (DB.cfg.specSeq or 0) + 1
    table.insert(saved(), {id = "s" .. DB.cfg.specSeq, cls = cls, name = "My plan", ranks = r})
    DB.talentPlan = nil
  end
  local out = {}
  for _, e in ipairs(T.game or {}) do table.insert(out, e) end
  for _, s in ipairs(saved()) do
    if (s.cls or cls) == cls then
      s.ranks = s.ranks or {}
      table.insert(out, {id = s.id, kind = "saved", name = s.name or "Saved spec", ranks = s.ranks, rec = s})
    end
  end
  for _, e in ipairs(out) do
    e.tree, e.pts = treeOfRanks(T, e.ranks)
    e.spent = 0
    for _, p in ipairs(e.pts) do e.spent = e.spent + p end
  end
  return out, T
end
function NS.specById(id)
  for _, e in ipairs((NS.specList())) do if e.id == id then return e end end
end
function NS.selectedSpecId()
  local DB = NS.DB()
  local list, T = NS.specList()
  local want = DB.cfg.specSel
  for _, e in ipairs(list) do if e.id == want then return want, e end end
  for _, e in ipairs(list) do if e.kind == "game" and e.active then return e.id, e end end
  return list[1] and list[1].id or "g1", list[1]
end
function NS.selectedSpec() return select(2, NS.selectedSpecId()) end
-- "Ret theory: Retribution 0/5/46"
function NS.specLine(e)
  if not e then return "" end
  local trees = NS.CLASS_TREES[className()] or {{"Talents", "melee"}}
  local tn = e.tree and trees[e.tree] and trees[e.tree][1] or "No points"
  return string.format("%s %s", tn, table.concat(e.pts or {}, "/"))
end

-- gear: the picked spec's is DB.plan; the rest wait in DB.specGear
local function gearStore()
  local DB = NS.DB()
  DB.specGear = DB.specGear or {}
  return DB.specGear
end
local function wornCopy()
  local m = {}
  for k, v in pairs(NS.equippedKeys and NS.equippedKeys() or {}) do m[k] = v end
  return m
end
function NS.syncPlan()
  local DB = NS.DB and NS.DB()
  if not DB or not DB.cfg then return end
  -- specs are your class's: while planning another class (Character's "Plan for") DB.plan is that class's, so leave it
  if DB.cfg.planClass and NS.playerClass and NS.playerClass() ~= className() then return end
  local sel = NS.selectedSpecId()
  local owner = DB.cfg.planOf
  if owner == nil then DB.cfg.planOf = sel; return end
  if owner == sel then return end
  local G = gearStore()
  G[owner] = DB.plan
  DB.plan = G[sel] or wornCopy()
  G[sel] = nil
  DB.cfg.planOf = sel
end
function NS.specGear(id)
  local DB = NS.DB()
  if id == DB.cfg.planOf then return DB.plan end
  return gearStore()[id] or {}
end
-- (2.9.28) the gear a spec shows and is judged by: the Equipment Manager set linked to its tree (Prot, Holy, Ret: by
-- name or by your link), as saved, pieces in your bank included; a spec with no linked set, its own planned gear
function NS.specSet(e)
  return e and e.tree and NS.linkedSet and NS.linkedSet(e.tree) or nil
end
-- (2.9.48) a spec's own saved gear (What I wear, or a set's pieces filled in): kept apart from your theory, so a sim
-- or an edit on Character doesn't overwrite it
function NS.specKept(id)
  local DB = NS.DB()
  DB.specKept = DB.specKept or {}
  return id and DB.specKept[id] or nil
end
function NS.setSpecKept(id, m)
  local DB = NS.DB()
  DB.specKept = DB.specKept or {}
  DB.specKept[id] = m
end
-- the gear a spec shows: its linked set, else its saved gear, else your theory for it; the second value names the set,
-- the third says it's saved gear
function NS.specShownGear(e)
  local set = NS.specSet(e)
  if set and NS.setKeys then return NS.setKeys(set), set end
  local kept = NS.specKept(e.id)
  if kept and next(kept) then return kept, nil, true end
  return NS.specGear(e.id), nil
end
function NS.setSpecGear(id, m)
  local DB = NS.DB()
  if id == DB.cfg.planOf then
    for k in pairs(DB.plan) do DB.plan[k] = nil end
    for k, v in pairs(m) do DB.plan[k] = v end
  else gearStore()[id] = m end
end
local function changed() NS.specStamp = (NS.specStamp or 0) + 1 end
NS.specsChanged = changed
function NS.selectSpec(id)
  -- picking one of your specs plans for your own class again
  if NS.setPlanClass and NS.realClass then NS.setPlanClass(NS.realClass()) end
  changed()
  local DB = NS.DB()
  DB.cfg.specSel = id
  -- the spec's own points pick its tree and goals again, not a tree picked by hand
  if DB.cfg.spec then DB.cfg.spec[className()] = nil end
  NS.syncPlan()
  if NS.refreshAll then NS.refreshAll() end
end
function NS.newSpec(from)
  local DB = NS.DB()
  DB.cfg.specSeq = (DB.cfg.specSeq or 0) + 1
  local r = {}
  for k, v in pairs(from and from.ranks or {}) do r[k] = v end
  local name = from and (from.name .. " copy") or ("New spec " .. DB.cfg.specSeq)
  local rec = {id = "s" .. DB.cfg.specSeq, cls = className(), name = name, ranks = r}
  table.insert(saved(), rec)
  -- its gear starts as the spec it came from, or what you wear
  local g = {}
  for k, v in pairs(from and NS.specGear(from.id) or wornCopy()) do g[k] = v end
  gearStore()[rec.id] = g
  NS.selectSpec(rec.id)
  return rec
end
function NS.deleteSpec(id)
  changed()
  local DB = NS.DB()
  local S = saved()
  for i = #S, 1, -1 do if S[i].id == id then table.remove(S, i) end end
  gearStore()[id] = nil
  if NS.DB().specKept then NS.DB().specKept[id] = nil end
  -- the plan was its gear: the spec you go back to takes the plan
  if DB.cfg.planOf == id then
    DB.cfg.planOf, DB.cfg.specSel = nil, nil
    local sel = NS.selectedSpecId()
    local G = gearStore()
    if G[sel] then DB.plan = G[sel]; G[sel] = nil end
    DB.cfg.planOf = sel
  elseif DB.cfg.specSel == id then DB.cfg.specSel = nil; NS.syncPlan() end
  if NS.refreshAll then NS.refreshAll() end
end

-- the game's rules for a saved spec: points to spend, 5 points a row above a talent in its tree, and a talent's
-- arrow needs the talent before it at full rank. Returns ok, why.
function NS.checkRanks(ranks, T)
  T = T or NS.talentTree()
  local spent = 0
  for _, g in ipairs(T.groups) do
    local byRow = {}
    for _, n in ipairs(g.nodes) do
      local r = ranks[n.id] or 0
      spent = spent + r
      byRow[n.row] = (byRow[n.row] or 0) + r
    end
    for _, n in ipairs(g.nodes) do
      if (ranks[n.id] or 0) > 0 then
        local above = 0
        for row = 1, n.row - 1 do above = above + (byRow[row] or 0) end
        if above < (n.row - 1) * 5 then
          return false, string.format("%s needs %d points in %s above it.", n.name, (n.row - 1) * 5, g.name)
        end
        for _, p in ipairs(n.reqs or {}) do
          if (ranks[p.id] or 0) < p.max then return false, string.format("%s needs %s at full rank.", n.name, p.name) end
        end
      end
    end
  end
  if spent > T.budget then return false, string.format("That's more than your %d points.", T.budget) end
  return true
end

-- is a spec ready to swap to? You own every piece of its gear (worn, in your bags, or seen in your bank), its points
-- fit, and its goal's key number holds with that gear: Defense for a tank, hit for melee.
function NS.specReady(e)
  local I, SLOTS = NS.I, NS.SLOTS
  local DB = NS.DB()
  local gear = NS.specShownGear(e)
  local eq = NS.equippedKeys()
  local r = {have = 0, total = 0, missing = {}, notes = {}}
  for _, s in ipairs(SLOTS) do
    local key = gear[s.k]
    if key and I[key] then
      r.total = r.total + 1
      if eq[s.k] == key or DB.owned[key] or (NS.findInBags and NS.findInBags(key)) then r.have = r.have + 1
      else table.insert(r.missing, {slot = s, key = key, name = I[key].n}) end
    end
  end
  local T = NS.talentTree()
  r.pointsOk = e.spent <= T.budget and (e.kind == "game" or (NS.checkRanks(e.ranks, T)))
  local trees = NS.CLASS_TREES[className()] or {}
  local role = e.tree and trees[e.tree] and trees[e.tree][2]
  r.goalOk = true
  local ok, live = pcall(NS.liveStats)
  if ok and type(live) == "table" and NS.itemTotals then
    local a, b = NS.itemTotals(eq), NS.itemTotals(gear)
    if role == "tank" and live.def and live.target then
      local def = live.def + (b.df or 0) - (a.df or 0)
      r.goalOk = def >= live.target
      r.goal = string.format("%d / %d Defense", def, live.target)
    elseif role == "melee" and live.hit then
      local hit, cap = live.hit + (b.hi or 0) - (a.hi or 0), live.hitCap or 8
      r.goalOk = hit >= cap
      r.goal = string.format("%s%% / %s%% hit", NS.f1 and NS.f1(hit) or hit, cap)
    end
  end
  r.ready = r.total > 0 and #r.missing == 0 and r.goalOk and r.pointsOk and e.spent > 0
  return r
end

-- the specs whose gear holds an item, for its tooltip: {name, have}
function NS.specsWithItem(key)
  local out = {}
  if not key then return out end
  local DB = NS.DB()
  local eq = NS.equippedKeys()
  local owned = DB.owned[key]
  if not owned then for _, v in pairs(eq) do if v == key then owned = true end end end
  for _, e in ipairs((NS.specList())) do
    for _, v in pairs((NS.specShownGear(e))) do
      if v == key then table.insert(out, {name = e.name, have = owned and true or false, picked = e.id == DB.cfg.planOf}); break end
    end
  end
  return out
end

-- your spec: the tree with the most points in the spec you picked (your active one unless you picked another), or a
-- tree picked by hand. {index, name, key, role, points, auto}
local specCache = {}
function NS.spec()
  -- the class you're planning for (yours unless Character's "Plan for" picked another); talent points are only yours
  local cls = (NS.playerClass and NS.playerClass()) or className()
  local trees = NS.CLASS_TREES[cls] or {{"Talents", "melee"}}
  local other = cls ~= className()
  local T = other and {groups = {}} or NS.talentTree()
  local DB = NS.DB and NS.DB()
  local pick = DB and DB.cfg.spec and DB.cfg.spec[cls]
  -- the weights ask for your spec for every item they score: keep the answer for a moment, until something changes
  local now = GetTime and GetTime() or 0
  local ck = table.concat({tostring(T), cls, tostring(pick), tostring(DB and DB.cfg.specSel), tostring(NS.specStamp or 0)}, "|")
  if specCache.key == ck and now - specCache.at < 0.5 then return specCache.v end
  local sel = DB and not other and NS.selectedSpec()
  local pts = {}
  if sel then local _, p = treeOfRanks(T, sel.ranks); pts = p
  else for i, g in ipairs(T.groups) do pts[i] = g.points end end
  local best, bestPts = 1, -1
  for i, p in ipairs(pts) do if p > bestPts then best, bestPts = i, p end end
  local auto = true
  if pick and trees[pick] then best, auto = pick, false end
  if bestPts <= 0 and auto then
    -- no points yet: the tree your gear and stance point to, else your class's usual start
    best = NS.DEFAULT_SPEC[cls] or 1
    local ok, want = pcall(NS.guessRole, nil, cls)
    if other then ok = false end
    if ok and want and not (want == "melee" and NS.DEFAULT_SPEC[cls]) then
      for i, tr in ipairs(trees) do if tr[2] == want or (want == "tank" and cls == "DRUID" and tr[2] == "melee") then best = i; break end end
    end
  end
  local tr = trees[best] or trees[1]
  local key = tr[1]:lower():gsub("[^%a]", "")
  -- key is the tree's name ("holy", for a Paladin or a Priest); id names the class too ("priest_holy")
  local v = {index = best, name = tr[1], key = key, id = cls:lower() .. "_" .. key, role = tr[2], points = pts[best] or 0,
    auto = auto, class = cls, trees = trees, specId = sel and sel.id, specName = sel and sel.name}
  specCache.key, specCache.at, specCache.v = ck, now, v
  return v
end
function NS.setSpec(i)
  local cfg = NS.DB().cfg
  cfg.spec = cfg.spec or {}
  cfg.spec[(NS.playerClass and NS.playerClass()) or className()] = i
  if NS.refreshAll then NS.refreshAll() end
end

-- ---------------------------------------------------------------- the Talents page
-- One spec at a time: the one picked in the sidebar (Talents' sub-entries: Primary, Secondary, your saved specs,
-- New spec). The trees are drawn on the game's grid, the rank in a badge on each icon's corner. Your game specs are
-- read-only here (the game's talent window changes them); a saved spec takes clicks. Under the header, the spec's
-- gear: what you own, what you still need, and whether you're ready to swap.
local GREEN, GOLD, RED, GREY = "|cff4fe0a0", "|cffffd35a", "|cffff6b7f", "|cffaaaaaa"
function NS.makeTalentsPage(K, P, W0, H0, side)
  local C = K.C
  local o = {}
  local TOPH, GEARH = 64, 88
  local top = K.card(P, W0, TOPH, C.card)
  top:SetPoint("TOPLEFT")
  local tt = K.text(top, 20, C.text, "", K.TITLEFONT); tt:SetPoint("TOPLEFT", 16, -10)
  local sub = K.text(top, 11, C.mute); sub:SetPoint("TOPLEFT", 16, -40); sub:SetWidth(W0 - 300)
  local pts = K.text(top, 11, C.gold); pts:SetPoint("TOPRIGHT", -16, -44); pts:SetJustifyH("RIGHT")
  -- buttons, right to left: Export always; Save a copy for a game spec; Rename, Clear, Delete for a saved one
  local bExp = K.button(top, "Export", 64, 24); bExp:SetPoint("TOPRIGHT", -16, -12)
  local bCopy = K.button(top, "Save a copy", 96, 24); bCopy:SetPoint("RIGHT", bExp, "LEFT", -6, 0)
  local bDel = K.button(top, "Delete", 64, 24); bDel:SetPoint("RIGHT", bExp, "LEFT", -6, 0); bDel.armed = false
  local bClear = K.button(top, "Clear", 56, 24); bClear:SetPoint("RIGHT", bDel, "LEFT", -2, 0)
  local bRen = K.button(top, "Rename", 70, 24); bRen:SetPoint("RIGHT", bClear, "LEFT", -2, 0)
  local bCopy2 = K.button(top, "Copy", 56, 24); bCopy2:SetPoint("RIGHT", bRen, "LEFT", -2, 0)

  -- the spec's gear
  local gc = K.card(P, W0, GEARH, C.card)
  gc:SetPoint("TOPLEFT", 0, -(TOPH + 8))
  local gl = K.label(gc, "Gear for this spec"); gl:SetPoint("TOPLEFT", 14, -10)
  local gs = K.text(gc, 11, C.text); gs:SetPoint("TOPLEFT", 14, -36); gs:SetWidth(W0 - 28)
  local bWorn = K.button(gc, "What I wear", 92, 22); bWorn:SetPoint("TOPRIGHT", -12, -8)
  local bSets = K.button(gc, "Gear set", 76, 22); bSets:SetPoint("RIGHT", bWorn, "LEFT", -4, 0)
  local bEdit = K.button(gc, "Edit on Character", 124, 22); bEdit:SetPoint("RIGHT", bSets, "LEFT", -4, 0)
  local slots = {}
  for i, s in ipairs(NS.SLOTS) do
    local b = CreateFrame("Button", nil, gc)
    b:SetSize(28, 28)
    b:SetPoint("BOTTOMLEFT", 14 + (i - 1) * 31, 8)
    b.icon = K.itemIcon(b, 28); b.icon:SetPoint("CENTER"); b.icon:EnableMouse(false)
    b.s = s
    b:SetScript("OnEnter", function(self)
      if self.key and NS.I[self.key] then K.showItemTip(self, NS.I[self.key].id)
      else GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.s.n); GameTooltip:AddLine("Nothing planned for this slot.", 1, 1, 1); GameTooltip:Show() end
    end)
    b:SetScript("OnLeave", K.hideTip)
    b:SetScript("OnClick", function(self) if NS.ui and NS.ui.suggest then NS.ui.suggest(self.s.k) end end)
    slots[i] = b
  end
  local gn = K.text(gc, 10, C.mute); gn:SetPoint("BOTTOMLEFT", 14 + #NS.SLOTS * 31 + 8, 8); gn:SetWidth(W0 - (14 + #NS.SLOTS * 31 + 22))
  gn:SetWordWrap(true); gn:SetHeight(28); gn:SetJustifyV("BOTTOM")

  -- the gear-set menu: your Equipment Manager sets
  local menu = K.card(P, 180, 30, C.card2)
  menu:SetFrameStrata("DIALOG")
  menu:Hide()
  menu.items = {}
  local function setsInGame()
    local out = {}
    local E = C_EquipmentSet
    local ids = E and E.GetEquipmentSetIDs and V(E.GetEquipmentSetIDs)
    for _, id in ipairs(type(ids) == "table" and ids or {}) do
      local name, icon = V(E.GetEquipmentSetInfo, id)
      if name then table.insert(out, {id = id, name = name, icon = icon}) end
    end
    return out
  end
  local function fillFromSet(set)
    -- the set's pieces as Leon's Academy saved them (a piece in your bank stays in the set)
    local e = NS.selectedSpec()
    if not e or not NS.setKeys then return end
    local keys, unknown = NS.setKeys(set)
    local g, n = {}, 0
    for k, v in pairs((select(1, NS.specShownGear(e)))) do g[k] = v end
    for k, key in pairs(keys) do g[k] = key; n = n + 1 end
    NS.setSpecKept(e.id, g)
    NS.say(string.format("%s's gear: %d slot%s from your %s set.%s", e.name, n, n == 1 and "" or "s", set.name,
      unknown > 0 and string.format(" %d item%s aren't in Leon's Academy's item list.", unknown, unknown == 1 and "" or "s") or ""))
    if NS.refreshAll then NS.refreshAll() end
  end
  bSets:SetScript("OnClick", function()
    if menu:IsShown() then menu:Hide() return end
    local list = setsInGame()
    if #list == 0 then NS.say("no gear sets saved in the game's Equipment Manager yet.") return end
    for _, it in ipairs(menu.items) do it:Hide() end
    -- (2.9.28) picking a set links it to this spec's tree: the spec then shows that set as saved, and follows it
    local e = NS.selectedSpec()
    local cur = e and NS.specSet(e)
    local rows = {}
    for _, set in ipairs(list) do table.insert(rows, {label = set.name, on = cur and cur.name == set.name, fn = function()
      if e and e.tree and NS.linkSet then
        NS.linkSet(set.name, e.tree)
        NS.say(string.format("%s now follows your %s set: what's saved in it, pieces in your bank too.", e.name, set.name))
        if NS.refreshAll then NS.refreshAll() end
      else fillFromSet(set) end
    end}) end
    if not cur and e and NS.specKept(e.id) then table.insert(rows, {label = "My theory (forget saved gear)", fn = function()
      NS.setSpecKept(e.id, nil)
      NS.say(e.name .. " shows your theory again.")
      if NS.refreshAll then NS.refreshAll() end
    end}) end
    if cur then table.insert(rows, {label = "No set: my own picks", fn = function()
      NS.linkSet(cur.name, false)
      NS.say(e.name .. " no longer follows " .. cur.name .. ": it shows its own planned gear.")
      if NS.refreshAll then NS.refreshAll() end
    end}) end
    for i, r in ipairs(rows) do
      local b = menu.items[i] or K.button(menu, "", 168, 22)
      menu.items[i] = b
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 24)
      b:SetLabel(r.label); b:SetOn(r.on and true or false); b:Show()
      b:SetScript("OnClick", function() menu:Hide(); r.fn() end)
    end
    menu:SetHeight(12 + #rows * 24)
    menu:ClearAllPoints(); menu:SetPoint("TOPRIGHT", bSets, "BOTTOMRIGHT", 0, -2)
    menu:Show()
  end)
  bWorn:SetScript("OnClick", function()
    local e = NS.selectedSpec()
    if not e then return end
    local m = {}
    for k, v in pairs(NS.equippedKeys()) do m[k] = v end
    -- (2.9.48) saved for this spec, apart from your theory: Sim and Character edits leave it alone
    NS.setSpecKept(e.id, m)
    NS.say(e.name .. "'s gear is now what you're wearing, saved for this spec (Sim and your theory don't change it).")
    if NS.refreshAll then NS.refreshAll() end
  end)
  bEdit:SetScript("OnClick", function() if NS.ui and NS.ui.open then NS.ui.open("char") end end)

  -- the three trees
  local TREEY = -(TOPH + 8 + GEARH + 8)
  local TH = H0 + TREEY
  local HEADH = 46
  local cards, cells = {}, {}
  local GW = (W0 - 2 * 10) / 3
  for i = 1, 3 do
    local c = K.card(P, GW, TH, C.card)
    c:SetPoint("TOPLEFT", (i - 1) * (GW + 10), TREEY)
    c.t = K.text(c, 16, C.text, "", K.TITLEFONT); c.t:SetPoint("TOPLEFT", 12, -10)
    c.p = K.text(c, 16, C.gold); c.p:SetPoint("TOPRIGHT", -12, -12); c.p:SetJustifyH("RIGHT")
    c.r = K.text(c, 10, C.mute); c.r:SetPoint("TOPLEFT", c.t, "BOTTOMLEFT", 0, -2)
    c.lines = {}
    cards[i] = c
  end

  local function spec() return NS.selectedSpec() end
  local function editable() local e = spec(); return e and e.kind == "saved" end
  local function rankOf(n) local e = spec(); return e and (e.ranks[n.id] or 0) or n.rank end

  local function cell(i)
    local b = cells[i]
    if b then return b end
    b = CreateFrame("Button", nil, P)
    b:SetSize(36, 36)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.icon = K.itemIcon(b, 36); b.icon:SetPoint("CENTER"); b.icon:EnableMouse(false)
    -- the rank sits in a small dark badge on the icon's corner, as the game draws it, so it never covers a neighbour
    b.badge = CreateFrame("Frame", nil, b)
    b.badge:SetSize(16, 13)
    b.badge:SetPoint("CENTER", b, "BOTTOMRIGHT", -2, 2)
    b.badge.bg = K.tex(b.badge, "BACKGROUND", {0.04, 0.02, 0.03}, 0.95); b.badge.bg:SetAllPoints()
    K.border(b.badge, C.line, 0.6)
    b.rk = K.text(b.badge, 10, C.gold, "OUTLINE"); b.rk:SetPoint("CENTER", 0, 0); b.rk:SetJustifyH("CENTER")
    b:SetScript("OnEnter", function(self)
      local n = self.n
      if not n then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(n.name)
      local r = rankOf(n)
      local e = spec()
      local live = (e and e.kind == "saved") and string.format("  (your active spec: %d)", n.rank) or ""
      GameTooltip:AddLine(string.format("Rank %d/%d%s", r, n.max, (r ~= n.rank) and live or ""), 1, 0.83, 0.35)
      local d = C_Traits and C_Traits.GetTraitDescription and V(C_Traits.GetTraitDescription, n.entryID, math.max(1, r))
      if d and d ~= "" then GameTooltip:AddLine(d, 1, 1, 1, true) end
      if r > 0 and r < n.max then
        local nx = V(C_Traits.GetTraitDescription, n.entryID, r + 1)
        if nx and nx ~= "" then GameTooltip:AddLine(" "); GameTooltip:AddLine("Next rank:", 1, 0.83, 0.35); GameTooltip:AddLine(nx, 1, 1, 1, true) end
      end
      for _, p in ipairs(n.reqs or {}) do
        local pr = e and (e.ranks[p.id] or 0) or p.rank
        if pr < p.max then GameTooltip:AddLine(string.format("Needs %s at full rank (%d/%d).", p.name, pr, p.max), 1, 0.42, 0.5, true) end
      end
      if editable() then GameTooltip:AddLine("Left-click: one more rank. Right-click: one less.", 0.6, 0.6, 0.6, true)
      else GameTooltip:AddLine("This spec is the game's. Save a copy to change it here.", 0.6, 0.6, 0.6, true) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", K.hideTip)
    b:SetScript("OnClick", function(self, btn)
      local n, e = self.n, spec()
      if not n or not e or e.kind ~= "saved" then return end
      local r = e.ranks[n.id] or 0
      local want = btn == "RightButton" and math.max(0, r - 1) or math.min(n.max, r + 1)
      if want == r then return end
      e.ranks[n.id] = want
      local ok, why = NS.checkRanks(e.ranks)
      if not ok then e.ranks[n.id] = r; NS.say(RED .. why .. "|r"); return end
      NS.specsChanged()
      if NS.refreshAll then NS.refreshAll() else o.draw() end
      if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
    end)
    cells[i] = b
    return b
  end

  local function exportText(e, T)
    local lines = {string.format("Leon's Academy: %s (%s, %s)", e.name, select(1, UnitClass("player")) or "", NS.specLine(e))}
    for _, g in ipairs(T.groups) do
      local parts, total = {}, 0
      local ns = {}
      for _, n in ipairs(g.nodes) do table.insert(ns, n) end
      table.sort(ns, function(a, b) if a.row ~= b.row then return a.row < b.row end return a.col < b.col end)
      for _, n in ipairs(ns) do
        local r = e.ranks[n.id] or 0
        if r > 0 then table.insert(parts, string.format("%s %d/%d", n.name, r, n.max)); total = total + r end
      end
      table.insert(lines, string.format("%s (%d): %s", g.name, total, #parts > 0 and table.concat(parts, ", ") or "-"))
    end
    local gear = NS.specShownGear(e)
    local items = {}
    for _, s in ipairs(NS.SLOTS) do local key = gear[s.k]; if key and NS.I[key] then table.insert(items, s.n .. ": " .. NS.I[key].n) end end
    if #items > 0 then table.insert(lines, "Gear: " .. table.concat(items, "; ")) end
    return table.concat(lines, "\n")
  end
  bExp:SetScript("OnClick", function() local e = spec(); if e then NS.openBox("text", "Leon's Academy: " .. e.name, "Ctrl+C to copy.", exportText(e, NS.talentTree())) end end)
  local function copySpec() local e = spec(); if e then local rec = NS.newSpec(e); NS.say("saved " .. rec.name .. ". Click talents to change it.") end end
  bCopy:SetScript("OnClick", copySpec)
  bCopy2:SetScript("OnClick", copySpec)
  bClear:SetScript("OnClick", function()
    local e = spec()
    if not e or e.kind ~= "saved" then return end
    for k in pairs(e.ranks) do e.ranks[k] = 0 end
    NS.specsChanged()
    if NS.refreshAll then NS.refreshAll() else o.draw() end
  end)
  bRen:SetScript("OnClick", function()
    local e = spec()
    if not e or e.kind ~= "saved" then return end
    NS.openBox("paste", "Leon's Academy: rename " .. e.name, "Type the spec's new name.", e.name, function(t)
      t = (t or ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("[|\n]", "")
      if t == "" then return false, "a spec needs a name." end
      e.rec.name = t:sub(1, 32)
      if NS.refreshAll then NS.refreshAll() end
      return true, "renamed to " .. e.rec.name .. "."
    end, "Save")
  end)
  -- Delete asks twice: the first click arms it for a few seconds
  bDel:SetScript("OnClick", function(self)
    local e = spec()
    if not e or e.kind ~= "saved" then return end
    local now = GetTime and GetTime() or 0
    if self.armed and now - self.armed < 4 then
      self.armed = false; self:SetLabel("Delete")
      NS.deleteSpec(e.id)
      NS.say("deleted " .. e.name .. ".")
    else
      self.armed = now; self:SetLabel("Sure?")
      if C_Timer then C_Timer.After(4, function() if self.armed and (GetTime and GetTime() or 0) - self.armed >= 4 then self.armed = false; self:SetLabel("Delete") end end) end
    end
  end)

  -- a line between two talents on a card: the arrow from a talent to the one it opens
  local function line(c, i, x1, y1, x2, y2, col)
    local l = c.lines[i]
    if not l then l = K.tex(c, "ARTWORK", col); c.lines[i] = l end
    l:SetColorTexture(col[1], col[2], col[3], col[4] or 1)
    l:ClearAllPoints()
    if x1 == x2 then
      l:SetPoint("TOPLEFT", c, "TOPLEFT", x1 - 1, math.max(y1, y2)); l:SetSize(3, math.abs(y1 - y2))
    else
      l:SetPoint("TOPLEFT", c, "TOPLEFT", math.min(x1, x2), y1 + 1); l:SetSize(math.abs(x1 - x2), 3)
    end
    l:Show()
  end

  local function drawGear(e)
    local gear, set, kept = NS.specShownGear(e)
    gl:SetText(string.upper(set and ("Gear for this spec  ·  your " .. set.name .. " set, as saved (bank pieces count)")
      or (kept and "Gear for this spec  ·  saved (What I wear)" or "Gear for this spec  ·  your theory")))
    bSets:SetLabel(set and ("Set: " .. set.name) or "Gear set")
    bSets:SetWidth(set and math.min(140, 50 + #set.name * 7) or 76)
    bWorn:SetShown(not set)
    local R = NS.specReady(e)
    local miss = {}
    for _, m in ipairs(R.missing) do miss[m.key] = true end
    for _, b in ipairs(slots) do
      local key = gear[b.s.k]
      local it = key and NS.I[key]
      b.key = it and key or nil
      if it then
        b.icon:SetItem(K.iconOf(it.id), it.q)
        b.icon.icon:SetDesaturated(miss[key] == true)
        b.icon.icon:SetAlpha(miss[key] and 0.55 or 1)
        if miss[key] then b.icon.edge:SetColorTexture(C.red[1], C.red[2], C.red[3], 1) end
      else
        b.icon:SetItem(nil)
      end
    end
    local parts = {}
    if R.total == 0 then
      gs:SetText(GREY .. "No gear planned yet. Use what you wear, a gear set, or pick items on Character.|r")
    elseif R.ready then
      gs:SetText(GREEN .. "Ready to swap|r" .. GREY .. string.format(": you own all %d pieces%s.|r", R.total, R.goal and (" · " .. R.goal) or ""))
    else
      if #R.missing > 0 then
        local names = {}
        for i, m in ipairs(R.missing) do if i <= 3 then table.insert(names, m.slot.n) end end
        table.insert(parts, string.format("%s%d to get|r (%s%s)", RED, #R.missing, table.concat(names, ", "), #R.missing > 3 and ", ..." or ""))
      end
      if R.goal then table.insert(parts, (R.goalOk and GREY or RED) .. R.goal .. "|r") end
      if not R.pointsOk then table.insert(parts, RED .. "talents don't fit the rules|r") end
      if e.spent == 0 then table.insert(parts, RED .. "no talents yet|r") end
      gs:SetText(GOLD .. "Not ready|r" .. GREY .. string.format(": own %d of %d. |r", R.have, R.total) .. table.concat(parts, GREY .. " · |r"))
    end
    gn:SetText(R.total > 0 and "Click a slot to change it on Character. Faded: you don't own it yet." or "")
  end

  function o.draw()
    local list, T = NS.specList()
    local e = spec()
    if not e then return end
    local editing = e.kind == "saved"
    tt:SetText(e.name)
    local state
    if e.kind == "game" then
      state = e.active and (GREEN .. "Active in the game|r") or ((e.readable or e.stale) and "Not active: swap in the game's talent window" or "Not read yet: open it once in the game's talent window")
      if e.stale and not e.active then state = state .. GREY .. " (last reading)|r" end
    else
      state = "Saved spec: click a talent for one more rank, right-click for one less"
    end
    local S = NS.spec()
    sub:SetText(string.format("%s  ·  %s  ·  %s", NS.specLine(e), S.role, state))
    pts:SetText(string.format("%d / %d points", e.spent, T.budget))
    if e.spent > T.budget then pts:SetTextColor(C.red[1], C.red[2], C.red[3]) else pts:SetTextColor(C.gold[1], C.gold[2], C.gold[3]) end
    bCopy:SetShown(not editing)
    bRen:SetShown(editing); bClear:SetShown(editing); bDel:SetShown(editing); bCopy2:SetShown(editing)
    drawGear(e)
    -- every tree on the same grid (the game's: four columns, seven rows), so rows line up across trees
    local cols, rows = 4, 7
    for _, g in ipairs(T.groups) do cols, rows = math.max(cols, g.cols), math.max(rows, g.rows) end
    local cw = (GW - 24) / cols
    local rh = (TH - HEADH - 10) / rows
    local isz = math.max(24, math.min(36, rh - 12, cw - 14))
    local used = 0
    for i, c in ipairs(cards) do
      local g = T.groups[i]
      c:SetShown(g ~= nil)
      for _, l in ipairs(c.lines) do l:Hide() end
      if g then
        local gp = e.pts[i] or 0
        c.t:SetText(g.name)
        c.p:SetText(tostring(gp))
        c.r:SetText(string.upper(g.role) .. (S.index == i and "  ·  THIS SPEC'S TREE" or ""))
        local function at(n) return 12 + (n.col - 0.5) * cw, -HEADH - (n.row - 0.5) * rh end
        -- arrows first, under the icons
        local li = 0
        for _, n in ipairs(g.nodes) do
          for _, p in ipairs(n.reqs or {}) do
            if p.group == i then
              local x1, y1 = at(p)
              local x2, y2 = at(n)
              local met = (e.ranks[p.id] or 0) >= p.max
              local col = met and {1, 0.83, 0.35, 0.9} or {0.45, 0.42, 0.44, 0.7}
              if p.col == n.col then li = li + 1; line(c, li, x1, y1 - isz / 2, x2, y2 + isz / 2, col)
              elseif p.row == n.row then li = li + 1; line(c, li, x1 + (x2 > x1 and 1 or -1) * isz / 2, y1, x2 - (x2 > x1 and 1 or -1) * isz / 2, y2, col)
              else li = li + 1; line(c, li, x1 + (x2 > x1 and 1 or -1) * isz / 2, y1, x2, y1, col); li = li + 1; line(c, li, x2, y1, x2, y2 + isz / 2, col) end
            end
          end
        end
        for _, n in ipairs(g.nodes) do
          used = used + 1
          local b = cell(used)
          b.n = n
          b:Show()
          b:SetSize(isz, isz); b.icon:SetSize(isz, isz)
          b:ClearAllPoints()
          local x, y = at(n)
          b:SetPoint("CENTER", c, "TOPLEFT", x, y)
          local r = e.ranks[n.id] or 0
          b.icon:SetItem(n.icon, 0)
          b.icon.icon:SetDesaturated(r == 0)
          b.icon.icon:SetAlpha(r == 0 and 0.6 or 1)
          -- border: gold at full rank, green part-way, dark with none (the game's colours)
          local ec = r >= n.max and {1, 0.83, 0.35} or r > 0 and {0.31, 0.88, 0.45} or {0.25, 0.22, 0.24}
          b.icon.edge:SetColorTexture(ec[1], ec[2], ec[3], 1)
          b.badge:SetShown(r > 0 or editing)
          b.rk:SetText(tostring(r))
          local tc = r >= n.max and C.gold or r > 0 and C.green or C.mute
          b.rk:SetTextColor(tc[1], tc[2], tc[3])
        end
      end
    end
    for i = used + 1, #cells do cells[i]:Hide(); cells[i].n = nil end
    if #T.list == 0 then sub:SetText("The game hasn't shown your talent tree yet. Open the talent window once, or wait a moment.") end
    o.drawSide()
  end

  -- ---------------------------------------------------------------- the sidebar's sub-entries under Talents
  -- A sub-menu you open and close with the arrow on Talents (saved; open by default). Open: every spec and New spec,
  -- on every page. Closed: just the spec you picked, so the sidebar still says whose gear you're planning.
  local rowsSide = {}
  o.sideRows = rowsSide
  local SF = side and side.frame
  local SW = (side and side.w) or 195
  local function sideRow(i)
    local b = rowsSide[i]
    if b then return b end
    b = CreateFrame("Button", nil, SF)
    b:SetSize(SW, 22)
    b.sel = K.tex(b, "BACKGROUND", C.line, 0.10); b.sel:SetAllPoints(); b.sel:Hide()
    local hl = K.tex(b, "HIGHLIGHT", {1, 1, 1}, 0.05); hl:SetAllPoints()
    b.dot = K.tex(b, "ARTWORK", C.green); b.dot:SetSize(5, 5); b.dot:SetPoint("LEFT", 38, 0)
    b.t = K.text(b, 11, C.text); b.t:SetPoint("LEFT", 48, 0); b.t:SetWidth(SW - 100)
    b.v = K.text(b, 10, C.mute); b.v:SetPoint("RIGHT", -10, 0); b.v:SetJustifyH("RIGHT")
    b:SetScript("OnEnter", function(self)
      local e = self.e
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if not e then
        GameTooltip:SetText("New spec")
        GameTooltip:AddLine("A spec to plan on paper, like a Ret spec you might play: its own talents and its own gear. It starts empty, with what you wear.", 1, 1, 1, true)
        GameTooltip:Show(); return
      end
      GameTooltip:SetText(e.name)
      local S = NS.CLASS_TREES[className()] or {}
      local tr = e.tree and S[e.tree]
      GameTooltip:AddLine(NS.specLine(e) .. (tr and ("  ·  " .. tr[2]) or ""), 1, 0.83, 0.35)
      GameTooltip:AddLine(e.kind == "game" and (e.active and "Your active spec in the game." or "Your other spec in the game.") or "Saved spec (theory).", 0.8, 0.8, 0.8)
      if tr and NS.W and NS.W.forSpec then
        local key = tr[1]:lower():gsub("[^%a]", "")
        local DB = NS.DB()
        local gk = DB.cfg.goals and DB.cfg.goals[key]
        local list = NS.W.forSpec(key)
        local gname = list[1] and list[1][2]
        for _, x in ipairs(list) do if x[1] == gk then gname = x[2] end end
        if gname then GameTooltip:AddLine("Goal: " .. gname, 1, 1, 1) end
      end
      local R = NS.specReady(e)
      if R.total > 0 then
        GameTooltip:AddLine(string.format("Gear: you own %d of %d pieces.", R.have, R.total), 1, 1, 1)
        for i, m in ipairs(R.missing) do
          if i > 5 then GameTooltip:AddLine(string.format("  and %d more", #R.missing - 5), 0.6, 0.6, 0.6); break end
          GameTooltip:AddLine("  Need " .. m.name .. GREY .. " (" .. m.slot.n .. ")|r", 1, 0.42, 0.5)
        end
        if R.goal then GameTooltip:AddLine(R.goal, R.goalOk and 0.31 or 1, R.goalOk and 0.88 or 0.42, R.goalOk and 0.63 or 0.5) end
        GameTooltip:AddLine(R.ready and "Ready to swap." or "Not ready to swap yet.", R.ready and 0.31 or 1, R.ready and 0.88 or 0.83, R.ready and 0.63 or 0.35)
      else
        GameTooltip:AddLine("No gear planned for it yet.", 0.6, 0.6, 0.6)
      end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", K.hideTip)
    b:SetScript("OnClick", function(self)
      if self.e then NS.selectSpec(self.e.id) else NS.newSpec() end
      if side.show then side.show() end
    end)
    b.e = false
    rowsSide[i] = b
    return b
  end
  function o.drawSide()
    if not SF then return end
    local list = NS.specList()
    local selId = NS.selectedSpecId()
    local open = not NS.DB().cfg.talentsFold
    if side.arrow then side.arrow:SetText(open and "v" or ">") end
    local show = {}
    for _, e in ipairs(list) do if open or e.id == selId then table.insert(show, e) end end
    if open then table.insert(show, false) end
    -- a tiny "Sim mode" header over every spec that isn't one of the game's two (Primary, Secondary): your saved
    -- specs and New spec, the ones you only sim
    if not o.simHead and SF then
      o.simHead = K.text(SF, 9, C.mute); o.simHead:SetText("SIM MODE")
      o.simLine = K.tex(SF, "ARTWORK", C.line, 0.35); o.simLine:SetHeight(1)
    end
    local y, headAt = 0, nil
    for i, e in ipairs(show) do
      if not headAt and open and not (e and e.kind == "game") then headAt = y; y = y - 18 end
      local b = sideRow(i)
      b.e = e or false
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, y)
      y = y - 22
      b:Show()
      if e then
        local on = e.id == selId
        b.t:SetText(e.name .. (e.kind == "saved" and GREY .. "  theory|r" or ""))
        local c = on and C.gold or C.text
        b.t:SetTextColor(c[1], c[2], c[3])
        b.v:SetText(table.concat(e.pts or {}, "/"))
        b.sel:SetShown(on)
        b.dot:SetShown(e.kind == "game" and e.active)
      else
        b.t:SetText("+ New spec"); b.t:SetTextColor(C.mute[1], C.mute[2], C.mute[3])
        b.v:SetText(""); b.sel:Hide(); b.dot:Hide()
      end
    end
    for i = #show + 1, #rowsSide do rowsSide[i]:Hide(); rowsSide[i].e = false end
    if o.simHead then
      o.simHead:ClearAllPoints(); o.simHead:SetShown(headAt ~= nil); o.simLine:SetShown(headAt ~= nil)
      if headAt then
        o.simHead:SetPoint("TOPLEFT", 38, headAt - 6)
        o.simLine:ClearAllPoints(); o.simLine:SetPoint("LEFT", o.simHead, "RIGHT", 6, 0); o.simLine:SetPoint("RIGHT", SF, "RIGHT", -14, 0)
      end
    end
    o.simHeadAt = headAt
    local h = -y + (#show > 0 and 4 or 0)
    if SF.h ~= h then SF.h = h; SF:SetHeight(math.max(1, h)); if side.relayout then side.relayout() end end
  end

  P.Refresh = function() o.draw() end
  P:HookScript("OnShow", o.draw)
  NS.talentsPage = o
  return o
end

-- ---------------------------------------------------------------- talents and buffs that scale a stat on an item
-- What a stat on an item is worth to you can be more than its number: Divine Strength (+10% Strength) makes +10
-- Strength on an item +11 on you, Toughness raises the armor items give, Survivalist your health, Arcane Mind your
-- mana. The game's live numbers already count these; what-if sums (the plan, "What +10 of each gets you", tooltips
-- and rankings) have to apply them. Read from each taken talent's own description at its rank (Forever's numbers change
-- with hotfixes), first sentence only (Heart of the Wild's form bonuses come later), and from Blessing of Kings on you.
-- mult[k]: 1 + the share, for sr ag st in sv (stats), ar (armor from items), hp (health), mana.
local STATWORD = {strength = "sr", agility = "ag", stamina = "st", intellect = "in", spirit = "sv"}
local multCache, multSig
local function parseShares(desc, mult)
  local first = (desc or ""):match("^[^%.]*") or ""
  local d = first:lower()
  local inc = d:gsub("but reduces.*", "") -- the increasing part only ("...but reduces your total Spirit by 1%")
  for word, k in pairs(STATWORD) do
    local up = inc:match("increases[^%.]-" .. word .. "[^%d%.]-by (%d+)%%")
    if up and not d:match("while in") then mult[k] = mult[k] + tonumber(up) / 100 end
  end
  -- "...but reduces your total Spirit by 1%" (Demonic Embrace)
  local rest = (desc or ""):lower()
  for word, k in pairs(STATWORD) do
    local down = rest:match("reduces your total " .. word .. " by (%d+)%%")
    if down then mult[k] = mult[k] - tonumber(down) / 100 end
  end
  local armor = d:match("armor[^%d%.]-from items[^%d%.]-by (%d+)%%") or d:match("armor contribution from items by (%d+)%%")
  if armor then mult.ar = mult.ar + tonumber(armor) / 100 end
  local hp = d:match("increases[^%.]-total health by (%d+)%%") or d:match("increases[^%.]-maximum health by (%d+)%%")
  if hp then mult.hp = mult.hp + tonumber(hp) / 100 end
  local mana = d:match("increases[^%.]-maximum mana by (%d+)%%")
  if mana then mult.mana = mult.mana + tonumber(mana) / 100 end
end
-- (2.9.63) talents that add a flat amount (Anticipation's Defense, Deflection's parry, Precision's hit, Conviction's
-- crit, Shield Specialization's block), so a sim of another spec counts them. Procs and buffs (a chance to, for 10
-- sec, after, while, when) are left out: the sheet shows what's always on.
local ADDS = {
  {"defense skill by (%d+)", "df"},
  {"chance to dodge[^%d]-by ([%d%.]+)%%", "dg"},
  {"chance to parry[^%d]-by ([%d%.]+)%%", "pa"},
  {"chance to block[^%d]-by ([%d%.]+)%%", "bl"},
  {"chance to hit[^%d]-by ([%d%.]+)%%", "hi"},
  {"chance to get a critical strike[^%d]-by ([%d%.]+)%%", "cr"},
}
local function parseAdds(desc, add)
  local d = tostring(desc or ""):lower()
  local first = d:match("^(.-)%.%s") or d:match("^(.-)%.$") or d
  for _, w in ipairs({"chance to increase", "for %d+ sec", "after ", "while ", "when ", "chance on hit", "%d+%% chance"}) do
    if first:find(w) then return end
  end
  for _, a in ipairs(ADDS) do
    local v = tonumber(first:match(a[1]) or "")
    if v then add[a[2]] = (add[a[2]] or 0) + v end
  end
end
NS.parseAdds = parseAdds
-- ranks (optional): a spec's own ranks by node id (a saved spec, or your other game spec) in place of the talents
-- you have now, so a sim of that spec counts its talents; Kings counts either way (it's a buff on you)
local specMults = {}
function NS.statMult(ranks)
  local T = NS.talentTree and NS.talentTree() or nil
  local kings = false
  if C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName then
    for _, n in ipairs({"Blessing of Kings", "Greater Blessing of Kings"}) do
      local ok, a = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", n, "HELPFUL")
      if ok and type(a) == "table" then kings = a.spellId or true end
    end
  end
  local sig = tostring(T) .. tostring(kings)
  if ranks then
    local keys = {}
    for id, r in pairs(ranks) do if (r or 0) > 0 then table.insert(keys, tostring(id) .. ":" .. r) end end
    table.sort(keys)
    sig = sig .. "|" .. table.concat(keys, ",")
    if specMults[sig] then return specMults[sig] end
  elseif multCache and sig == multSig then return multCache end
  local mult = {sr = 1, ag = 1, st = 1, ["in"] = 1, sv = 1, ar = 1, hp = 1, mana = 1}
  mult.from, mult.add = {}, {}
  for _, n in pairs((T and T.nodes) or {}) do
    local rank = ranks and (ranks[n.id] or 0) or (n.rank or 0)
    if rank > 0 and n.entryID and C_Traits and C_Traits.GetTraitDescription then
      local ok, desc = pcall(C_Traits.GetTraitDescription, n.entryID, rank)
      if ok and type(desc) == "string" and not (NS.Live and NS.Live.issecret and NS.Live.issecret(desc)) then
        local before = {}
        for k, v in pairs(mult) do if type(v) == "number" then before[k] = v end end
        parseShares(desc, mult)
        parseAdds(desc, mult.add)
        for k, v in pairs(before) do if mult[k] ~= v then table.insert(mult.from, (n.name or "?") .. " " .. string.format("%+d%%", math.floor((mult[k] - v) * 100 + 0.5))) break end end
      end
    end
  end
  if kings then
    local share = 0.10
    local desc = type(kings) == "number" and C_Spell and C_Spell.GetSpellDescription and select(2, pcall(C_Spell.GetSpellDescription, kings))
    local n = type(desc) == "string" and desc:lower():match("stats by (%d+)%%")
    if n then share = tonumber(n) / 100 end
    for _, k in ipairs({"sr", "ag", "st", "in", "sv"}) do mult[k] = mult[k] * (1 + share) end
    table.insert(mult.from, "Blessing of Kings " .. string.format("+%d%%", math.floor(share * 100 + 0.5)))
  end
  if ranks then specMults[sig] = mult else multCache, multSig = mult, sig end
  return mult
end
NS.parseShares = parseShares
