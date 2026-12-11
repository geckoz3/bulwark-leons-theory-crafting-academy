-- Leon's Academy: talent trees, your spec, and the Talents page (current and plan).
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
        local rank = info.activeRank or info.currentRank or info.ranksPurchased or 0
        if active and active ~= entryID then rank = 0 end
        local n = {id = nodeID, entryID = entryID, spell = spell, rank = rank, max = info.maxRanks or 1,
          x = info.posX, y = info.posY, sub = info.subTreeID or (type(entry) == "table" and entry.subTreeID) or nil,
          groups = type(info.groupIDs) == "table" and info.groupIDs or nil, edges = info.visibleEdges}
        n.name = (C_Spell and C_Spell.GetSpellName and V(C_Spell.GetSpellName, spell)) or (GetSpellInfo and V(GetSpellInfo, spell)) or ("Talent " .. nodeID)
        n.icon = (C_Spell and C_Spell.GetSpellTexture and V(C_Spell.GetSpellTexture, spell)) or 134400
        T.nodes[nodeID] = n
        table.insert(T.list, n)
      end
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
  cache, cacheAt, NS.talentsDirty = T, now, nil
  return T
end

-- your spec: the tree with the most points, or the one you picked. {index, name, key, role, points, auto}
function NS.spec()
  local cls = className()
  local trees = NS.CLASS_TREES[cls] or {{"Talents", "melee"}}
  local T = NS.talentTree()
  local pick = NS.DB and NS.DB().cfg.spec and NS.DB().cfg.spec[cls]
  local best, bestPts = 1, -1
  for i, g in ipairs(T.groups) do if g.points > bestPts then best, bestPts = i, g.points end end
  local auto = true
  if pick and trees[pick] then best, auto = pick, false end
  if bestPts <= 0 and auto then
    -- no points yet: the tree your gear and stance point to, else your class's usual start
    best = NS.DEFAULT_SPEC[cls] or 1
    local ok, want = pcall(NS.guessRole, nil, cls)
    if ok and want and not (want == "melee" and NS.DEFAULT_SPEC[cls]) then
      for i, tr in ipairs(trees) do if tr[2] == want or (want == "tank" and cls == "DRUID" and tr[2] == "melee") then best = i; break end end
    end
  end
  local tr = trees[best] or trees[1]
  local g = T.groups[best]
  local key = tr[1]:lower():gsub("[^%a]", "")
  -- key is the tree's name ("holy", for a Paladin or a Priest); id names the class too ("priest_holy")
  return {index = best, name = tr[1], key = key, id = cls:lower() .. "_" .. key, role = tr[2], points = g and g.points or 0,
    auto = auto, class = cls, trees = trees}
end
function NS.setSpec(i)
  local cfg = NS.DB().cfg
  cfg.spec = cfg.spec or {}
  cfg.spec[className()] = i
  if NS.refreshAll then NS.refreshAll() end
end

-- ---------------------------------------------------------------- the Talents page
function NS.makeTalentsPage(K, P, W0, H0)
  local C = K.C
  local o = {mode = "current"}
  local top = K.card(P, W0, 64, C.card)
  top:SetPoint("TOPLEFT")
  local tt = K.text(top, 20, C.text, "", K.TITLEFONT); tt:SetPoint("TOPLEFT", 16, -10); tt:SetText("Talents")
  local sub = K.text(top, 11, C.mute); sub:SetPoint("TOPLEFT", 16, -38); sub:SetWidth(W0 - 380)
  local bCur = K.button(top, "Current", 80, 24); bCur:SetPoint("TOPRIGHT", -270, -12)
  local bPlan = K.button(top, "Plan", 80, 24); bPlan:SetPoint("LEFT", bCur, "RIGHT", 2, 0)
  bCur:SetScript("OnClick", function() o.mode = "current"; o.draw() end)
  bPlan:SetScript("OnClick", function() o.mode = "plan"; o.draw() end)
  local bCopy = K.button(top, "Copy current", 100, 24); bCopy:SetPoint("LEFT", bPlan, "RIGHT", 8, 0)
  local bClear = K.button(top, "Clear", 70, 24); bClear:SetPoint("LEFT", bCopy, "RIGHT", 2, 0)
  local bExp = K.button(top, "Export", 70, 24); bExp:SetPoint("TOPRIGHT", -16, -38)
  local pts = K.text(top, 11, C.gold); pts:SetPoint("TOPRIGHT", bExp, "TOPLEFT", -10, -5); pts:SetJustifyH("RIGHT")

  local cards, cells = {}, {}
  local GW = (W0 - 2 * 10) / 3
  for i = 1, 3 do
    local c = K.card(P, GW, H0 - 74, C.card)
    c:SetPoint("TOPLEFT", (i - 1) * (GW + 10), -74)
    c.t = K.text(c, 16, C.text, "", K.TITLEFONT); c.t:SetPoint("TOPLEFT", 12, -10)
    c.p = K.text(c, 12, C.gold); c.p:SetPoint("TOPRIGHT", -12, -14); c.p:SetJustifyH("RIGHT")
    c.r = K.text(c, 10, C.mute); c.r:SetPoint("TOPLEFT", c.t, "BOTTOMLEFT", 0, -2)
    c.spec = K.button(c, "Use this spec", 110, 20); c.spec:SetPoint("TOPRIGHT", -10, -34)
    c.spec:SetScript("OnClick", function() NS.setSpec(i); o.draw() end)
    cards[i] = c
  end

  local function plan()
    local DB = NS.DB()
    DB.talentPlan = DB.talentPlan or {}
    return DB.talentPlan
  end
  local function rankOf(n)
    if o.mode == "plan" then local p = plan()[n.id]; if p == nil then return n.rank end return p end
    return n.rank
  end

  local function cell(i)
    local b = cells[i]
    if b then return b end
    b = CreateFrame("Button", nil, P)
    b:SetSize(36, 36)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.icon = K.itemIcon(b, 34); b.icon:SetPoint("CENTER"); b.icon:EnableMouse(false)
    b.rk = K.text(b, 10, C.text, "OUTLINE"); b.rk:SetPoint("BOTTOMRIGHT", 3, -3)
    b:SetScript("OnEnter", function(self)
      local n = self.n
      if not n then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(n.name)
      local r = rankOf(n)
      GameTooltip:AddLine(string.format("Rank %d/%d%s", r, n.max, o.mode == "plan" and r ~= n.rank and string.format("  (now %d)", n.rank) or ""), 1, 0.83, 0.35)
      local d = C_Traits and C_Traits.GetTraitDescription and V(C_Traits.GetTraitDescription, n.entryID, math.max(1, r))
      if d and d ~= "" then GameTooltip:AddLine(d, 1, 1, 1, true) end
      if o.mode == "plan" then GameTooltip:AddLine("Left-click: one more rank. Right-click: one less.", 0.6, 0.6, 0.6, true) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", K.hideTip)
    b:SetScript("OnClick", function(self, btn)
      local n = self.n
      if o.mode ~= "plan" or not n then return end
      local p = plan()
      local r = rankOf(n)
      if btn == "RightButton" then r = math.max(0, r - 1) else r = math.min(n.max, r + 1) end
      p[n.id] = r
      o.draw()
      if GameTooltip:IsOwned(self) then self:GetScript("OnEnter")(self) end
    end)
    cells[i] = b
    return b
  end

  local function exportText(T)
    local lines = {"Leon's Academy talent plan (" .. (select(1, UnitClass("player")) or "") .. ")"}
    for _, g in ipairs(T.groups) do
      local parts, total = {}, 0
      table.sort(g.nodes, function(a, b) if a.row ~= b.row then return a.row < b.row end return a.col < b.col end)
      for _, n in ipairs(g.nodes) do
        local r = rankOf(n)
        if r > 0 then table.insert(parts, string.format("%s %d/%d", n.name, r, n.max)); total = total + r end
      end
      table.insert(lines, string.format("%s (%d): %s", g.name, total, #parts > 0 and table.concat(parts, ", ") or "-"))
    end
    return table.concat(lines, "\n")
  end
  bExp:SetScript("OnClick", function() NS.openBox("text", "Leon's Academy: talents", "Ctrl+C to copy.", exportText(NS.talentTree())) end)
  bCopy:SetScript("OnClick", function()
    local p = plan()
    for k in pairs(p) do p[k] = nil end
    for id, n in pairs(NS.talentTree(true).nodes) do p[id] = n.rank end
    o.mode = "plan"; o.draw()
  end)
  bClear:SetScript("OnClick", function()
    local p = plan()
    for k in pairs(p) do p[k] = nil end
    for id in pairs(NS.talentTree(true).nodes) do p[id] = 0 end
    o.mode = "plan"; o.draw()
  end)

  function o.draw()
    local T = NS.talentTree(true)
    local S = NS.spec()
    bCur:SetOn(o.mode == "current"); bPlan:SetOn(o.mode == "plan")
    bCopy:SetShown(true); bClear:SetShown(true)
    local spent = 0
    for _, n in ipairs(T.list) do spent = spent + rankOf(n) end
    pts:SetText(string.format("%s: %d / %d points", o.mode == "plan" and "Plan" or "Spent", spent, T.budget))
    if spent > T.budget then pts:SetTextColor(C.red[1], C.red[2], C.red[3]) else pts:SetTextColor(C.gold[1], C.gold[2], C.gold[3]) end
    sub:SetText(string.format("Spec: %s%s · %s. %s", S.name, S.auto and " (from your points)" or " (picked)", S.role,
      o.mode == "plan" and "Plan: click talents to plan ranks; the game still checks the rules when you learn them." or "What you have now, from the game."))
    local used = 0
    for i, c in ipairs(cards) do
      local g = T.groups[i]
      c:SetShown(g ~= nil)
      if g then
        local gp = 0
        for _, n in ipairs(g.nodes) do gp = gp + rankOf(n) end
        c.t:SetText(g.name)
        c.p:SetText(o.mode == "plan" and gp ~= g.points and string.format("%d  |cff8a8a8a(now %d)|r", gp, g.points) or tostring(gp))
        c.r:SetText(string.upper(g.role) .. (S.index == i and "  ·  YOUR SPEC" or ""))
        c.spec:SetOn(S.index == i and not S.auto)
        local cw = (GW - 24) / math.max(1, g.cols)
        local rh = math.min(46, (H0 - 74 - 80) / math.max(1, g.rows))
        for _, n in ipairs(g.nodes) do
          used = used + 1
          local b = cell(used)
          b.n = n
          b:Show()
          b:ClearAllPoints()
          b:SetPoint("CENTER", c, "TOPLEFT", 12 + (n.col - 0.5) * cw, -70 - (n.row - 0.5) * rh)
          local r = rankOf(n)
          b.icon:SetItem(n.icon, r > 0 and 1 or 0)
          b.icon.icon:SetDesaturated(r == 0)
          local col = (o.mode == "plan" and r > n.rank) and "|cff4fe0a0" or (o.mode == "plan" and r < n.rank) and "|cffff6b7f" or (r >= n.max and "|cffffd35a" or "|cffffffff")
          b.rk:SetText(col .. r .. "/" .. n.max .. "|r")
        end
      end
    end
    for i = used + 1, #cells do cells[i]:Hide(); cells[i].n = nil end
    if #T.list == 0 then sub:SetText("The game hasn't shown your talent tree yet. Open the talent window once, or wait a moment.") end
  end
  P.Refresh = function() o.draw() end
  P:HookScript("OnShow", o.draw)
  NS.talentsPage = o
  return o
end
