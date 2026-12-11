-- Leon's Academy (Bulwark): the stat sheet.
-- Tabs: Overview, Defense, Offense, Healing, Gear, Talents. "Show as" picks the role the headline tiles speak to.
-- Every number is read live from the game (Live.lua); where the game hides a value in combat, the last reading stands.
-- Talents are read from your own talent tree, with numbers from each talent's description at your rank.
local ADDON, NS = ...
NS = NS or {}

local PINKH, GOLD, RED, GREEN, GREY = "|cfff48cba", "|cffffd35a", "|cffff6b7f", "|cff4fe0a0", "|cffaaaaaa"
local issecret = issecretvalue or function() return false end
-- every value the call returns (an "a and f()" would keep only the first: UnitDamage's max, GetAverageItemLevel's equipped)
local function V(f, ...) local L = NS.Live; if not L then return nil end; return L.V(f, ...) end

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

local function snapshot()
  local t = NS.liveStats()
  local r = t.live or {}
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
  local minD, maxD = V(UnitDamage, "player")
  local speed = V(UnitAttackSpeed, "player")
  x.minD, x.maxD, x.speed = minD, maxD, speed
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
local function role(x, pick)
  -- a role you picked, if your class can play it (a Mage's sheet never shows as Tank)
  if pick and pick ~= "auto" and (not NS.canPlay or NS.canPlay(pick, x.cls)) then return pick end
  -- your spec's role (from talent points, or the spec you picked); a Feral druid tanks in Bear Form
  local S = NS.spec and NS.spec()
  if S and (S.points > 0 or not S.auto) then
    if x.cls == "DRUID" and S.role == "melee" and NS.inTankStance and NS.inTankStance("DRUID") then return "tank" end
    return S.role
  end
  -- no talents yet: your stance and gear, among the roles your class plays
  if NS.guessRole then return NS.guessRole(x.r, x.cls) end
  return "melee"
end
NS.sheetRole = role -- for tests

-- ---------------------------------------------------------------- the sheet
function NS.makeSheet(K, parent, W0, H0, opts)
  local C = K.C
  local o = {}
  local f = CreateFrame("Frame", opts.name, parent)
  f:SetSize(W0, H0)
  f:EnableMouse(true)
  f:Hide()
  o.frame = f
  local bg = K.tex(f, "BACKGROUND", C.bg); bg:SetAllPoints()
  K.border(f, C.line, 0.55, "OVERLAY")
  local top = K.tex(f, "BACKGROUND", C.head, 1)
  top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(58)
  local tt = K.text(f, 22, C.text, "", K.TITLEFONT); tt:SetPoint("TOPLEFT", 16, -10); tt:SetText(opts.title or "Stat sheet")
  local st = K.text(f, 10, C.mute); st:SetPoint("TOPLEFT", tt, "BOTTOMLEFT", 1, -2)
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
  local ROLES = {{"auto", "Auto"}, {"tank", "Tank"}, {"melee", "Melee"}, {"caster", "Caster"}, {"healer", "Healer"}}
  local roleBtns = {}
  local rw = (IW - 62) / #ROLES
  for i, rl in ipairs(ROLES) do
    local b = K.button(f, rl[2], rw - 1, 20)
    b.t:SetFont(K.FONT, 10, "")
    b:SetPoint("TOPLEFT", 74 + (i - 1) * rw, -92)
    b:SetScript("OnClick", function() NS.DB().cfg.sheetRole = rl[1]; o.draw() end)
    roleBtns[rl[1]] = b
  end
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
  -- three headline tiles
  local tiles = {}
  local tW = (IW - 8) / 3
  for i = 1, 3 do
    local c = K.card(f, tW, 66, C.card2)
    c:SetPoint("TOPLEFT", 12 + (i - 1) * (tW + 4), -120)
    c.l = K.text(c, 9, C.mute); c.l:SetPoint("TOPLEFT", 8, -7)
    c.v = K.text(c, 20, C.text); c.v:SetPoint("TOPLEFT", 8, -20)
    c.s = K.text(c, 9, C.mute); c.s:SetPoint("TOPLEFT", 8, -44); c.s:SetWidth(tW - 14); c.s:SetWordWrap(true)
    if c.s.SetMaxLines then c.s:SetMaxLines(2) end
    tiles[i] = c
  end
  local bare = opts.sims or opts.raw
  local list = K.scroller(f, W0 - 16, bare and (H0 - 70) or (H0 - 196))
  list:SetPoint("TOPLEFT", 10, bare and -66 or -192)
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
    h:SetScript("OnClick", function(self) local fo = NS.DB().cfg.sheetFold or {}; NS.DB().cfg.sheetFold = fo; fo[self.key] = not fo[self.key] or nil; o.draw() end)
    return h
  end
  function MAKE.row()
    local r = CreateFrame("Frame", nil, body); r:SetSize(SR, 20)
    r.bg = K.tex(r, "BACKGROUND", {1, 1, 1}, 0.03); r.bg:SetAllPoints()
    r.l = K.text(r, 12, C.text); r.l:SetPoint("LEFT", 4, 0)
    r.v = K.text(r, 12, C.text); r.v:SetPoint("RIGHT", -4, 0); r.v:SetJustifyH("RIGHT")
    r.l:SetPoint("RIGHT", r.v, "LEFT", -6, 0)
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
    r.l = K.text(r, 12, C.text); r.l:SetPoint("TOPLEFT", 4, -2)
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
  -- a table row: a label, then columns left to right (widths, right-aligned unless the width is negative)
  function MAKE.cols()
    local r = CreateFrame("Frame", nil, body); r:SetSize(SR, 20)
    r.bg = K.tex(r, "BACKGROUND", {1, 1, 1}, 0.03); r.bg:SetAllPoints()
    r.l = K.text(r, 12, C.text); r.l:SetPoint("LEFT", 4, 0)
    r.c = {}
    for i = 1, 7 do r.c[i] = K.text(r, 11, C.text); r.c[i]:SetWordWrap(false) end
    return r
  end

  -- one layout pass: a list of entries, stacked top to bottom
  local function layout(spec)
    used = {}
    local y, folded = 0, false
    local fold = NS.DB().cfg.sheetFold or {}
    for _, e in ipairs(spec) do
      local k = e[1]
      if k == "sec" then
        local h = get("sec", MAKE.sec)
        h.key = e[2]; folded = fold[e[2]] and true or false
        h.a:SetText(folded and ">" or "v"); h.l:SetText(e[2])
        h:SetPoint("TOPLEFT", 0, -y); y = y + 30
      elseif folded then
        -- skipped
      elseif k == "row" then
        local r = get("row", MAKE.row)
        r.l:SetText(e[2] .. (e[3] and e[3] ~= "" and ("  " .. GREY .. e[3] .. "|r") or ""))
        r.v:SetText(e[4] or (GREY .. "-|r"))
        local c = e[5] or C.text; r.v:SetTextColor(c[1], c[2], c[3])
        r:SetPoint("TOPLEFT", 0, -y); y = y + 21
      elseif k == "pair" then
        local r = get("pair", MAKE.pair)
        r.l1:SetText(e[2]); r.v1:SetText(e[3] or "-"); r.l2:SetText(e[4] or ""); r.v2:SetText(e[5] or "")
        local c1, c2 = e[6] or C.text, e[7] or C.text
        r.v1:SetTextColor(c1[1], c1[2], c1[3]); r.v2:SetTextColor(c2[1], c2[2], c2[3])
        r:SetPoint("TOPLEFT", 0, -y); y = y + 21
      elseif k == "bar" then
        local r = get("bar", MAKE.bar)
        r.l:SetText(e[2]); r.v:SetText(e[3] or "-")
        local col = e[5] or C.line
        r.b:Set(e[4] or 0, col)
        r.n:SetText(e[6] or "")
        local h = 26 + ((e[6] and e[6] ~= "") and math.max(12, r.n:GetStringHeight() or 12) + 2 or 0)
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
        local h = math.max(40, 26 + math.min(c.s:GetStringHeight() or 12, 52))
        c:SetHeight(h)
        c:SetPoint("TOPLEFT", 0, -y); y = y + h + 4
      elseif k == "note" then
        local n = get("note", MAKE.note)
        n:SetText(e[2]); n:SetPoint("TOPLEFT", 4, -y)
        y = y + (n:GetStringHeight() or 14) + 8
      elseif k == "btns" then
        local x = 0
        for _, bd in ipairs(e[2]) do
          local b = get("btn", MAKE.btn)
          b:SetLabel(bd[1]); b:SetOn(bd[3] and true or false)
          b:SetScript("OnClick", bd[2])
          b:SetPoint("TOPLEFT", x, -y)
          x = x + 114
        end
        y = y + 28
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

  local function tile(i, l, v, s, col)
    local c = tiles[i]
    c.l:SetText(string.upper(l)); c.v:SetText(v or "-"); c.s:SetText(s or "")
    local cc = col or C.text; c.v:SetTextColor(cc[1], cc[2], cc[3])
  end

  -- ---------------------------------------------------------------- tabs
  local SW = K.SWING
  local function swingSegs(s)
    return {{"Miss", s.miss, SW[1][3]}, {"Dodge", s.dodge, SW[2][3]}, {"Parry", s.parry, SW[3][3]}, {"Block", s.block, SW[4][3]},
      {"Crit", s.crit, SW[5][3]}, {"Crush", s.crush, SW[6][3]}, {"Hit", s.hit, SW[7][3]}}
  end

  local TAB = {}
  NS.sheetSpec = function(name) return TAB[name](snapshot()) end -- for tests
  function TAB.over(x, rl)
    local t, r = x.t, x.r
    local spec = {{"sec", "Attributes"}}
    local blockNote = x.bvFromStr > 0 and string.format("  ·  +%d block value", x.bvFromStr) or ""
    table.insert(spec, {"row", "Strength", string.format("+%d AP%s", x.apFromStr, blockNote), n0(x.str), nil})
    table.insert(spec, {"row", "Agility", string.format("+%s crit  ·  +%s dodge  ·  +%d armor", pct(x.critFromAgi), pct(x.dodgeFromAgi), x.agi * 2), n0(x.agi)})
    table.insert(spec, {"row", "Stamina", string.format("+%s HP", n0(x.hpFromSta)), n0(x.sta)})
    table.insert(spec, {"row", "Intellect", string.format("+%s mana  ·  +%s spell crit", n0(x.manaFromInt), pct(x.scritFromInt)), n0(x.int)})
    table.insert(spec, {"row", "Spirit", string.format("+%d hp5  ·  +%d mp5", math.floor(x.hp5FromSpi + 0.5), math.floor(x.mp5FromSpi + 0.5)), n0(x.spi)})
    table.insert(spec, {"sec", "What +10 of each gets you"})
    local ehpNow = t.ehp or 0
    local function ehpWith(dhp, darmor)
      local hp, armor = (t.hp or 0) + dhp, (t.armor or 0) + darmor
      return hp / (1 - NS.Live.armorDR(armor, x.boss) / 100)
    end
    local items = {}
    local d10sta = 10 * x.perSta
    if rl == "tank" or rl == "melee" then
      local e1 = ehpWith(d10sta, 0) - ehpNow
      table.insert(items, {"+10 Stamina", "+" .. n0(d10sta) .. " HP", e1, string.format("%s%% more effective health", f1(e1 / math.max(1, ehpNow) * 100))})
    end
    if rl == "tank" then
      local need = t.target - t.def
      table.insert(items, {"+10 Defense", "+1.6% avoid", 1.6 * 160, string.format("+0.4%% each of miss, dodge, parry, block  ·  0.4%% fewer crits%s", need > 0 and string.format("  ·  %d more stops boss crits", math.max(0, need - 10)) or "")})
      local dAgi = 10 * x.dodgeFromAgi / math.max(1, x.agi)
      table.insert(items, {"+10 Agility", "+" .. pct(dAgi, 2) .. " dodge", dAgi * 160, string.format("+20 armor  ·  +%s crit", pct(10 * x.critFromAgi / math.max(1, x.agi), 2))})
      if BLOCKERS[x.cls] then table.insert(items, {"+10 Strength", "+" .. (10 * (CLASS_AP_STR[x.cls] or 1)) .. " AP", 40, "+0.5 block value"}) end
    elseif rl == "melee" then
      table.insert(items, {"+10 Strength", "+" .. (10 * (CLASS_AP_STR[x.cls] or 1)) .. " AP", 60, string.format("about +%s DPS", f1(10 * (CLASS_AP_STR[x.cls] or 1) / 14))})
      table.insert(items, {"+10 Agility", "+" .. pct(10 * x.critFromAgi / math.max(1, x.agi), 2) .. " crit", 50, x.apFromAgi > 0 and "+10 AP too" or "+20 armor"})
      table.insert(items, {"+1% hit", "fewer misses", 70, string.format("hit %s of %d%% vs a boss", pct(t.hit), t.hitCap) .. (t.dw and string.format("  ·  white hits to %d%%", t.dwCap) or "")})
    else
      table.insert(items, {"+10 Intellect", "+150 mana", 60, string.format("%s%% more mana  ·  +%s spell crit", f1(150 / math.max(1, r.mana or 1) * 100), pct(10 * x.scritFromInt / math.max(1, x.int), 2))})
      table.insert(items, {"+10 Spirit", "+" .. f1(10 * x.mp5FromSpi / math.max(1, x.spi)) .. " mp5", 40, "faster mana regen while not casting"})
      table.insert(items, {"+10 Stamina", "+" .. n0(d10sta) .. " HP", 30, ""})
      if rl == "healer" then table.insert(items, {"+10 healing", "bigger heals", 50, "about +10 on each heal, more on long casts"})
      else table.insert(items, {"+10 spell power", "bigger spells", 50, (SPELLS_HIT[x.cls] or "your spells") .. " hit harder"}) end
    end
    local mx = 1
    for _, it in ipairs(items) do mx = math.max(mx, it[3]) end
    for _, it in ipairs(items) do table.insert(spec, {"bar", it[1], it[2], it[3] / mx, nil, it[4]}) end
    local pt = NS.planStats and NS.planStats() or nil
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
      table.insert(spec, {"note", "Your plan: your character sheet with the plan's items swapped in (Wearing / Plan on the Character page)."})
    end
    return spec
  end

  function TAB.def(x)
    local t, r = x.t, x.r
    local spec = {{"sec", "Defense"}}
    local dr = t.dr or 0
    table.insert(spec, {"row", "Armor", pct(dr) .. " damage reduction vs boss", n0(t.armor)})
    table.insert(spec, {"pair", "Effective HP", n0(t.ehp), "Vs spells", n0(x.ehpSpell), nil, nil})
    table.insert(spec, {"note", "Effective HP: health ÷ the share of a boss's physical hit that gets through your armor. Vs spells: the same for your best-resisted school."})
    local cap = 5 * (r.level or 60)
    local over = t.def - cap
    table.insert(spec, {"bar", "Defense skill", string.format("%d/%d", t.def, cap), math.min(1, t.def / math.max(1, cap)), nil,
      over > 0 and string.format("+%s avoidance (%s each to miss, dodge%s), %s fewer crits taken", pct(over * 0.04 * (2 + ((r.parrySheet or 0) > 0 and 1 or 0) + ((r.blockSheet or 0) > 0 and 1 or 0)), 2), pct(over * 0.04, 2), ((r.parrySheet or 0) > 0 and ", parry" or "") .. ((r.blockSheet or 0) > 0 and ", block" or ""), pct(over * 0.04, 2)) or string.format("%d short of your level's cap", -over)})
    local short = t.target - t.def
    table.insert(spec, {"bar", "Crit immune vs level " .. x.boss, string.format("%d/%d", t.def, t.target), (t.def - 300) / math.max(1, t.target - 300),
      short > 0 and C.line or C.gold, short > 0 and string.format("%d short: bosses crit you %s of the time", short, pct(t.crit)) or "Bosses can't crit you"})
    table.insert(spec, {"pair", "Dodge", pct(r.dodgeSheet, 2), "Parry", pct(r.parrySheet, 2)})
    table.insert(spec, {"pair", "Block", pct(r.blockSheet, 2), "Block value", n0(r.bv)})
    local RC = {"|cffff7d3a", "|cff5ee05e", "|cff7ec8ff", "|cffb47cff", "|cfff2a8ff"}
    local FULL = {"Fire", "Nature", "Frost", "Shadow", "Arcane"}
    local chips = {}
    for i, v in ipairs(x.res) do table.insert(chips, RC[i] .. FULL[i] .. "|r " .. v[1] .. "  |cff8a8a8a" .. f1(v[2]) .. "%|r") end
    table.insert(spec, {"row", "Resistances", "points, and the average a boss's spells lose to them", ""})
    table.insert(spec, {"chips", chips})
    table.insert(spec, {"row", "Health regen", "out of combat", (x.hp5FromSpi and (math.floor(x.hp5FromSpi + 0.5) .. " per 5s")) or nil})
    table.insert(spec, {"sec", "When you're swung at"})
    local function av(s2) return string.format("avoid %s  |cff8a8a8a%s with block|r", pct(s2.miss + s2.dodge + s2.parry), pct(s2.avoid)) end
    table.insert(spec, {"stack", "Level " .. (r.level or 60) .. " enemy", av(x.s60), swingSegs(x.s60)})
    table.insert(spec, {"stack", "Raid boss (level " .. x.boss .. ")", av(x.sBoss), swingSegs(x.sBoss)})
    table.insert(spec, {"note", "Avoid is miss, dodge and parry: those swings do nothing. A block still lands, less your block value, so it's counted apart. Other stat sheets often show avoid against an enemy your own level; a level " .. x.boss .. " boss takes " .. pct((x.boss - (r.level or 60)) * 0.2, 1) .. " off each of miss, dodge, parry and block."})
    table.insert(spec, {"bar", "Uncrushable", pct(x.sBoss.avoid) .. " / 102.4%", x.sBoss.avoid / 102.4, x.sBoss.avoid >= 102.4 and C.gold or nil,
      x.sBoss.avoid >= 102.4 and "No crushing blows" or string.format("%s short: a boss's swing can still crush you (150%% damage)", pct(102.4 - x.sBoss.avoid))})
    return spec
  end

  function TAB.off(x)
    local t, r = x.t, x.r
    local spec = {{"sec", "Melee"}}
    table.insert(spec, {"row", "Attack power", x.paperDPS and string.format("+%s DPS", f1((r.ap or 0) / 14)) or nil, n0(r.ap)})
    table.insert(spec, {"pair", "Crit", pct(r.mcrit), "Haste", pct(x.haste)})
    if x.minD then table.insert(spec, {"row", "Weapon", string.format("%d-%d damage  ·  %.2fs swing", x.minD, x.maxD, x.speed or 0), x.paperDPS and (f1(x.paperDPS) .. " DPS") or nil}) end
    table.insert(spec, {"sec", "Caps"})
    local cap = 5 * (r.level or 60)
    if x.wskill then table.insert(spec, {"bar", "Weapon skill", string.format("%d/%d", x.wskill, cap), x.wskill / cap, x.wskill >= cap and C.gold or nil, "Short of the enemy's defense, you miss and glance more"}) end
    -- both units: percent (as the sheet and items show it) and rating (10 hit or expertise rating per 1%)
    local function rating(cr, p2) local v = _G[cr] and V(GetCombatRating, _G[cr]); return math.floor((v or (p2 or 0) * 10) + 0.5) end
    table.insert(spec, {"bar", t.dw and "Hit vs a boss (specials)" or "Hit vs a boss", pct(t.hit) .. " of " .. t.hitCap .. "%  |cff8a8a8a" .. rating("CR_HIT_MELEE", t.hit) .. " rating|r", t.hit / t.hitCap, t.hit >= t.hitCap and C.gold or nil,
      t.hitLive and "Melee hit from the game: gear, talents and buffs" or "From your gear (the game gave no hit number)"})
    if t.dw then
      local need = math.max(0, t.dwCap - t.hit)
      table.insert(spec, {"bar", "Dual-wield white hits", pct(t.hit) .. " of " .. t.dwCap .. "%  |cff8a8a8a" .. math.floor(need * 10 + 0.5) .. " rating to go|r", t.hit / t.dwCap, t.hit >= t.dwCap and C.gold or nil,
        string.format("With a weapon in each hand your auto attacks miss %d%% more, so they cap at %d%%. Specials, Heroic Strike and Cleave don't: hit past %d%% only helps white swings.", NS.DW_PENALTY, t.dwCap, t.hitCap)})
    end
    table.insert(spec, {"bar", "Expertise", pct(t.ex) .. " of 6.5%  |cff8a8a8a" .. rating("CR_EXPERTISE", t.ex) .. " rating|r", t.ex / 6.5, t.ex >= 6.5 and C.gold or nil,
      string.format("10 rating = 1%%: takes the boss's dodge off your swings up to 6.5%% (65 rating); past that, parries from the front, to 14%% (140). Some sheets count expertise in points: 1 point = 0.25%% = 2.5 rating, so you have %s points.", f1(t.ex * 4))})
    -- white swings: a dual-wielder's miss more
    local miss = math.max(0, (t.dw and t.dwCap or t.hitCap) - t.hit)
    local dodge = math.max(0, 6.5 - t.ex)
    local critCap = 100 - 40 - miss - dodge
    table.insert(spec, {"bar", "Crit cap (boss)", pct(r.mcrit) .. " of " .. pct(critCap), (r.mcrit or 0) / math.max(1, critCap), nil,
      string.format("%s more crit before white hits stop gaining (40%% glance, %s miss, %s dodge)", pct(math.max(0, critCap - (r.mcrit or 0))), pct(miss), pct(dodge))})
    table.insert(spec, {"sec", t.dw and "Where your white swings go (boss, from behind, both hands)" or "Where your swings go (boss, from behind)"})
    local glance = 40
    local crit = math.min(r.mcrit or 0, critCap)
    local hit = math.max(0, 100 - miss - dodge - glance - crit)
    table.insert(spec, {"stack", "Level " .. x.boss .. " boss", x.paperDPS and (f1(x.paperDPS * (hit / 100 + glance / 100 * 0.65 + crit / 100 * 2)) .. " real DPS") or "",
      {{"Miss", miss, SW[1][3]}, {"Dodge", dodge, SW[2][3]}, {"Glance", glance, {0.75, 0.6, 0.3}}, {"Crit", crit, SW[5][3]}, {"Hit", hit, SW[7][3]}}})
    if x.ranged or x.cls == "HUNTER" then
      local rh = t.rangedHit or t.hit or 0
      table.insert(spec, {"sec", "Ranged"})
      table.insert(spec, {"bar", "Ranged hit vs a boss", pct(rh) .. " of " .. t.hitCap .. "%  |cff8a8a8a" .. rating("CR_HIT_RANGED", rh) .. " rating|r", rh / t.hitCap, rh >= t.hitCap and C.gold or nil,
        t.rangedLive and "Ranged hit from the game. Hit rating counts for melee and ranged alike; a few talents add ranged hit only." or "Same as your melee hit (the game gave no ranged number)"})
      table.insert(spec, {"pair", "Ranged misses", pct(math.max(0, t.hitCap - rh)), "Shots that land", pct(100 - math.max(0, t.hitCap - rh))})
    end
    table.insert(spec, {"sec", "Spells and threat"})
    table.insert(spec, {"pair", x.spSchool .. " damage", n0(x.sp), "Spell crit", pct(r.scrit)})
    table.insert(spec, {"pair", "Spell hit", pct(r.spellHit), "Healing", n0(r.heal)})
    return spec
  end

  local HEALSBY = {
    PALADIN = {"Holy Light", "Flash of Light", "Holy Shock", "Lay on Hands"},
    PRIEST = {"Lesser Heal", "Heal", "Greater Heal", "Flash Heal", "Renew", "Prayer of Healing", "Power Word: Shield"},
    DRUID = {"Healing Touch", "Regrowth", "Rejuvenation", "Swiftmend", "Tranquility"},
    SHAMAN = {"Healing Wave", "Lesser Healing Wave", "Chain Heal", "Riptide"},
  }
  function TAB.heal(x)
    local r = x.r
    local spec = {{"sec", "Healing"}}
    table.insert(spec, {"pair", "Mana", n0(r.mana), "Healing", n0(r.heal)})
    table.insert(spec, {"pair", "Regen resting", math.floor((r.regenOut or 0) * 5 + 0.5) .. " mp5", "Casting", math.floor((r.regenIn or 0) * 5 + 0.5) .. " mp5"})
    table.insert(spec, {"note", string.format("While casting (the five-second rule) you keep %s of your resting regen: Spirit stops, mana per 5 from gear keeps going.", (r.regenOut and r.regenOut > 0) and pct((r.regenIn or 0) / r.regenOut * 100, 0) or "-")})
    table.insert(spec, {"sec", "Your heals"})
    local any = false
    for _, name in ipairs(HEALSBY[x.cls] or {}) do
      local info = C_Spell and C_Spell.GetSpellInfo and V(C_Spell.GetSpellInfo, name)
      local id = type(info) == "table" and info.spellID
      if id and (not IsPlayerSpell or V(IsPlayerSpell, id)) then
        any = true
        local cast = (info.castTime or 0) / 1000
        local desc = C_Spell.GetSpellDescription and V(C_Spell.GetSpellDescription, id) or ""
        local lo, hi = desc:match("(%d+) to (%d+)")
        lo, hi = tonumber(lo), tonumber(hi)
        -- a heal over time ("45 damage over 15 sec": Renew, Rejuvenation) gets duration / 15 of your healing, all of it at 15s or more;
        -- on a heal that lands at once too (Regrowth) only the part that lands at once is counted
        local hot, dur = desc:match("(%d+) [%a ]-over (%d+) sec")
        hot, dur = tonumber(hot), tonumber(dur)
        local absorb = tonumber(desc:match("[Aa]bsorb[^%d]-(%d+) damage") or "")
        local whole = desc:find("maximum health") and r.hp or nil
        local cost
        local pc = C_Spell.GetSpellPowerCost and V(C_Spell.GetSpellPowerCost, id)
        if type(pc) == "table" and pc[1] then cost = pc[1].cost end
        local coeff = math.min(3.5, math.max(1.5, cast)) / 3.5
        local avg = lo and hi and ((lo + hi) / 2 + (r.heal or 0) * coeff) or nil
        local over = false
        if not avg and hot and dur and dur > 0 then avg, over = hot + (r.heal or 0) * math.min(1, dur / 15), true end
        if not avg then avg = whole end
        local sub = {}
        if cast > 0 then table.insert(sub, string.format("%.1fs cast", cast)) else table.insert(sub, "instant") end
        if cost then table.insert(sub, n0(cost) .. " mana") end
        if absorb and not avg then
          table.insert(sub, string.format("absorbs %s", n0(absorb)))
        elseif avg then
          table.insert(sub, over and string.format("%s over %ds", n0(avg), dur) or string.format("%s a heal", n0(avg)))
          if lo and hot and dur then table.insert(sub, string.format("then %s over %ds", n0(hot), dur)) end
          if over then table.insert(sub, string.format("%s a second", n0(avg / dur)))
          elseif cast > 0 then table.insert(sub, string.format("%s a second", n0(avg / cast))) end
          if cost and cost > 0 then table.insert(sub, string.format("%s per mana", f1(avg / cost))) end
          if cost and cost > 0 and r.mana then table.insert(sub, string.format("%d casts from full", math.floor(r.mana / cost))) end
        end
        table.insert(spec, {"card", info.iconID or 134400, 1, name, (avg and n0(avg)) or (absorb and n0(absorb)) or "", C.gold, table.concat(sub, "  ·  ")})
      end
    end
    if not HEALSBY[x.cls] then
      local mana = x.cls ~= "WARRIOR" and x.cls ~= "ROGUE"
      table.insert(spec, {"note", string.format("%ss have no healing spells%s", (UnitClass("player")) or "Your class", mana and "; your mana and its regen are above." or ".")})
    elseif not any then table.insert(spec, {"note", "No healing spells known yet."})
    else
      table.insert(spec, {"note", "A heal's size is its tooltip's base plus your healing times its cast-time share (cast time / 3.5s, 1.5s at least). A heal over time gets its duration / 15s of your healing."})
    end
    return spec
  end

  function TAB.gear(x)
    local spec = {{"sec", "Summary"}}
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
    table.insert(spec, {"note", "Every item you wear: the game's own item data against Bulwark's database, and your character sheet against your gear."})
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
    local spec = {{"sec", any and "Procs and what they add" or "Damage taken"}}
    local hsInfo, hsA = tal["Holy Shield"], auraOf("Holy Shield")
    local hsP = pctFrom(WANT["Holy Shield"], 30)
    if hsInfo and hsInfo.rank > 0 then
      local add = (type(hsA) == "table") and 0 or (hsP or 0)
      table.insert(spec, {"bar", "With Holy Shield up", pct(x.sBoss.avoid + add) .. " / 102.4%", (x.sBoss.avoid + add) / 102.4, (x.sBoss.avoid + add) >= 102.4 and C.gold or nil,
        type(hsA) == "table" and "Up now: already in your block chance" or string.format("+%d%% block while it's up", hsP or 0)})
    end
    local rdInfo, rdA = tal["Redoubt"], auraOf("Redoubt")
    local rdP = pctFrom(WANT["Redoubt"])
    if rdInfo and rdInfo.rank > 0 and rdP then
      local add = (type(rdA) == "table") and 0 or rdP
      table.insert(spec, {"bar", "With a Redoubt proc", pct(x.sBoss.avoid + add) .. " / 102.4%", (x.sBoss.avoid + add) / 102.4, nil,
        type(rdA) == "table" and "Proc active: already in your block chance" or string.format("+%d%% block for a short while after it procs", rdP)})
    end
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
      table.insert(spec, {"note", "|cff8cc8ffSource|r  " .. (G.source or "Leon's Academy's own weights (WoWSims has none for this yet).")})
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
      table.insert(spec, {"note", NS.W.edited(goal) and "|cffffd35aYou've edited these weights|r (Stat weights page)." or "Default weights. Edit them on the Stat weights page."})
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
      table.insert(spec, {"note", "Threat is per Strength = 1, survival per Armor = 1. EHP = survival scaled to Stamina = 1; Threat = threat (spell power = 1) plus survival, one to one. Not measured: " .. table.concat(P.notMeasured or {}, ", ") .. "."})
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
    local shorts = {}
    for _, m in ipairs(maths) do local G = NS.D.goals[m.goal]; local sh = G and G.short or m.goal; shorts[sh] = (shorts[sh] or 0) + 1 end
    local spec = {{"note", "Every number WoWSims Forever gave us, and the math from it to each goal's default weights. Pick a goal to see its math. Units: hit, crit, expertise, dodge, parry and block per 1%; the rest per point."}}
    local row = {}
    for _, m in ipairs(maths) do
      local G = NS.D.goals[m.goal]
      local label = G and G.short or m.goal
      if shorts[label] > 1 and G then label = G.name:match("%((.-)%)") or G.name end
      table.insert(row, {label, function() o.rawGoal = m.goal; o.draw() end, m.goal == pick})
      if #row == 6 then table.insert(spec, {"btns", row}); row = {} end
    end
    if #row > 0 then table.insert(spec, {"btns", row}) end
    local m = byGoal[pick]
    if m then
      local G = NS.D.goals[m.goal] or {}
      table.insert(spec, {"sec", "How " .. (G.name or m.goal) .. " is worked out"})
      table.insert(spec, {"note", "|cff8cc8ffSource|r  " .. m.source .. "."})
      if m.recipe ~= "" then table.insert(spec, {"note", "|cff8cc8ffMath|r  " .. m.recipe .. "."}) end
      local WS = {-300, 78, 78, -96}
      table.insert(spec, {"cols", "STAT", {"RAW", "WORKED OUT", "GOAL SHIPS", ""}, WS, 150, nil, true})
      local why, seen = {}, {}
      for _, r in ipairs(m.rows) do
        local vd = VERDICT[r[5]] or VERDICT.own
        table.insert(spec, {"cols", r[1], {r[2] ~= "" and r[2] or "-", r[3], r[4], vd[1]}, WS, 150, {C.mute, C.text, vd[2], vd[2]}})
        if r[6] ~= "" and not seen[r[6]] then seen[r[6]] = true; table.insert(why, r[1] .. ": " .. r[6]) end
      end
      if #why > 0 then table.insert(spec, {"note", "|cffffd35aWhy some differ|r  " .. table.concat(why, ". ") .. "."}) end
      table.insert(spec, {"note", NS.W.edited(m.goal) and "|cffffd35aYou've edited this goal's weights|r: the ones you use are on the Stat weights page; these are the defaults." or "These are the weights the goal ships; edit yours on the Stat weights page."})
    end
    for _, run in ipairs(SM.runs or {}) do
      table.insert(spec, {"sec", "Raw run: " .. run.file:gsub("%.json$", "") .. " (" .. run.date .. ")"})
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
    for _, ps in ipairs(SM.allPresets or {}) do
      table.insert(spec, {"sec", "Shipped weights: " .. ps.spec})
      local ws = {}
      for i = 1, #ps.names do ws[i] = 110 end
      table.insert(spec, {"cols", "PER RATING POINT", ps.names, ws, 190, nil, true})
      for _, r in ipairs(ps.stats) do
        local v = {}
        for i = 2, #r do v[i - 1] = r[i] and g2(r[i]) or "-" end
        table.insert(spec, {"cols", r[1], v, ws, 190})
      end
    end
    table.insert(spec, {"sec", "Ratings, source and licence"})
    for _, r in ipairs(SM.ratings or {}) do table.insert(spec, {"row", (r[1]:gsub("RatingPer.*", "")), "rating per 1% (Defense: per point)", g2(r[2])}) end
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
        local c = (pick == "auto" and k == rl) and C.gold or C.text
        b.t:SetTextColor(c[1], c[2], c[3])
      end
      local t, r = x.t, x.r
      st:SetText(string.upper((t.stale and "some numbers hidden in combat: last reading" or "live from the game") .. " · vs level " .. x.boss .. " boss"))
      -- headline tiles speak to the role you show the sheet as, on every tab
      if rl == "healer" then
        tile(1, "Healing", "+" .. (n0(r.heal) or "0"), "+" .. (n0(r.holy) or "0") .. " spell damage", C.green)
        tile(2, "Heal crit", pct(r.scrit, 2), "crits heal 50% more")
        tile(3, "While casting", math.floor((r.regenIn or 0) * 5 + 0.5) .. " mp5", (r.regenOut and r.regenOut > 0) and (pct((r.regenIn or 0) / r.regenOut * 100, 0) .. " of " .. math.floor(r.regenOut * 5 + 0.5) .. " resting") or "")
      elseif rl == "melee" then
        tile(1, "Paper DPS", x.paperDPS and f1(x.paperDPS) or nil, x.minD and string.format("%d-%d per %.2fs swing", x.minD, x.maxD, x.speed or 0) or "on the sheet", C.gold)
        tile(2, "Hit", pct(t.hit), t.dw and ("of " .. t.hitCap .. "%  ·  white " .. t.dwCap .. "%") or ("of " .. t.hitCap .. "% vs a boss"), t.hit >= t.hitCap and C.gold or nil)
        tile(3, "Expertise", pct(t.ex), "of 6.5%  ·  crit " .. (pct(r.mcrit) or "-"), t.ex >= 6.5 and C.gold or nil)
      elseif rl == "caster" then
        local sh = r.spellHit or 0
        tile(1, "Spell power", "+" .. (n0(x.sp) or "0"), x.spSchool .. "  ·  +" .. (n0(r.heal) or "0") .. " healing", C.gold)
        tile(2, "Spell hit", pct(sh), "of 16% vs a boss", sh >= 16 and C.gold or nil)
        tile(3, "Spell crit", pct(r.scrit, 2), "mana " .. (n0(r.mana) or "-"), {0.55, 0.6, 1})
      else
        local mdp = x.sBoss.miss + x.sBoss.dodge + x.sBoss.parry
        local sub = string.format("%s with block", pct(x.sBoss.avoid, 2))
        local hsInfo = readTalents()["Holy Shield"]
        if hsInfo and hsInfo.rank > 0 and type(auraOf("Holy Shield")) ~= "table" then
          sub = sub .. string.format("\n%s with Holy Shield", pct(x.sBoss.avoid + (pctFrom(WANT["Holy Shield"], 30) or 30), 1))
        end
        tile(1, "Avoidance", pct(mdp, 2), sub, C.line)
        tile(2, "Effective HP", n0(t.ehp), n0(t.hp) .. " HP, armor " .. pct(t.dr, 0), {0.55, 0.8, 1})
        local short = t.target - t.def
        tile(3, "Defense", t.def .. "/" .. t.target, short > 0 and (short .. " short  ·  crit " .. pct(t.crit)) or "crit immune", short > 0 and nil or C.gold)
      end
      layout(TAB[tab](x, rl))
    end)
    if not ok and NS.report then NS.report("the stat sheet", err) elseif not ok then DEFAULT_CHAT_FRAME:AddMessage("Leon's Academy stat sheet: " .. tostring(err)) end
  end
  f:HookScript("OnShow", o.draw)
  return o
end

-- ---------------------------------------------------------------- the stat weights page
-- Every goal's weights, editable. Edits re-rank every item at once (the planner, the tooltips).
-- The page opens on the goal you picked on Character and follows it; picking one of your spec's goals here picks it there too.
-- Avoid (with Protection) is built in: its weights show here but can't be edited.
-- Export gives a string to share; Import takes a Leon's Academy string or a Pawn string.
-- rating per 1% at level 60, to show each weight per rating point too
local RPER = {hi = 10, cr = 14, ex = 10, ex2 = 10, dg = 12, pa = 15, bl = 5, hs = 10, rhi = 10, scr = 14}
function NS.makeWeightsPage(K, P, W0, H0)
  local C, W, D = K.C, NS.W, NS.D
  local o = {sel = W.current()}
  o.goal = o.sel
  local AVOID = {name = "Avoidance", short = "Avoid", role = "tank", spec = "protection",
    desc = "Miss, dodge, parry and block against a boss: Defense, dodge, parry, block and Agility. Built in: these weights are fixed."}
  local function goalOf(g) return g == "avoid" and AVOID or D.goals[g] end
  -- the goals listed: every editable goal, with Avoid after Threat
  local LIST = {}
  for _, g in ipairs(W.EDITABLE) do
    table.insert(LIST, g)
    if g == "threat" then table.insert(LIST, "avoid") end
  end
  -- is g one of the goals your spec shows (so picking it here picks it on Character)?
  local function inSpec(g) for _, e in ipairs(select(2, W.current())) do if e[1] == g then return true end end end
  local LW = 250
  local left = K.card(P, LW, H0, C.card)
  left:SetPoint("TOPLEFT", 0, 0)
  local lt = K.text(left, 18, C.text, "", K.TITLEFONT); lt:SetPoint("TOPLEFT", 16, -14); lt:SetText("Stat weights")
  local ln = K.text(left, 11, C.mute); ln:SetPoint("TOPLEFT", 16, -42); ln:SetWidth(LW - 32); ln:SetWordWrap(true)
  ln:SetText("How much each goal values a point of each stat. Change one and every ranking follows: the planner's top picks and the ranks in item tooltips.")
  local gb = {}
  for i, g in ipairs(LIST) do
    local G = goalOf(g)
    local b = K.button(left, "", LW - 32, 24)
    b:SetPoint("TOPLEFT", 16, -110 - (i - 1) * 27)
    b.g = g
    b:SetScript("OnClick", function()
      o.sel = g
      if inSpec(g) and g ~= W.current() then W.pick(g); o.goal = g; if NS.refreshAll then NS.refreshAll() end end
      o.draw()
    end)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(G.name); GameTooltip:AddLine(G.desc or "", 1, 1, 1, true); GameTooltip:Show() end)
    b:SetScript("OnLeave", K.hideTip)
    gb[g] = b
  end
  local plate = K.button(left, "", LW - 32, 24)
  plate:SetPoint("TOPLEFT", 16, -110 - #LIST * 27 - 10)
  plate:SetScript("OnClick", function() W.setPlate(NS.DB().cfg.customPlate == false); o.draw() end)
  local pn = K.text(left, 10, C.mute); pn:SetPoint("TOPLEFT", plate, "BOTTOMLEFT", 0, -6); pn:SetWidth(LW - 32); pn:SetWordWrap(true)
  pn:SetText("Custom ranks only the best armor your class wears (plate for paladins and warriors), as tank goals do; turn it off to rank any armor you can wear.")
  local capsB = K.button(left, "", LW - 32, 24)
  capsB:SetPoint("TOPLEFT", pn, "BOTTOMLEFT", 0, -14)
  capsB:SetScript("OnClick", function() W.setCaps(not W.caps()); o.draw() end)
  local cn = K.text(left, 10, C.mute); cn:SetPoint("TOPLEFT", capsB, "BOTTOMLEFT", 0, -6); cn:SetWidth(LW - 32); cn:SetWordWrap(true)
  cn:SetText("On: hit stops counting at the cap (8% melee and ranged, 16% spell; a dual-wield goal's white hits to 27%), expertise at 6.5% (14% for tanks) and Defense drops to its past-cap value at 440. Items are judged against your stats without what you wear in that slot.")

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
  local shown = math.min(perCol, 12)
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
  note:SetText("Scroll for every stat. Hit, crit, haste, expertise, dodge, parry and block are per 1%, as items show them in Forever; weapon DPS is per 1 damage per second. Each goal's scale is its own: only the ratios inside a goal matter. A Pawn string's ratings are turned into percent at level 60 (10 hit, 14 crit, 10 expertise, 12 dodge, 15 parry, 5 block rating per 1%).")
  local btnY = by - 52
  local bExp = K.button(right, "Export", 110, 26, true); bExp:SetPoint("TOPLEFT", 16, btnY)
  local bImp = K.button(right, "Import", 110, 26); bImp:SetPoint("LEFT", bExp, "RIGHT", 8, 0)
  local bRes = K.button(right, "Reset to default", 140, 26); bRes:SetPoint("LEFT", bImp, "RIGHT", 8, 0)
  local bCopy = K.button(right, "Start from EHP", 140, 26); bCopy:SetPoint("LEFT", bRes, "RIGHT", 8, 0)
  local status = K.text(right, 11, C.mute); status:SetPoint("TOPLEFT", 16, btnY - 36); status:SetWidth(RW - 32); status:SetWordWrap(true)
  local function nameOf(g) return goalOf(g) and goalOf(g).name or g end
  bExp:SetScript("OnClick", function()
    NS.openBox("text", "Leon's Academy: " .. nameOf(o.sel) .. " weights", "Ctrl+C to copy. Anyone with Leon's Academy can paste it into Stat weights, Import.", W.export(o.sel))
  end)
  bImp:SetScript("OnClick", function()
    local g = o.sel
    if g == "avoid" then return end
    NS.openBox("paste", "Leon's Academy: import into " .. nameOf(g), "Paste a Leon's Academy weights string or a Pawn string (Ctrl+V). It replaces the " .. nameOf(g) .. " weights; Reset to default brings them back.", "",
      function(str) local ok, msg = W.import(g, str); o.draw(); return ok, msg end)
  end)
  bRes:SetScript("OnClick", function() if o.sel == "avoid" then return end; W.reset(o.sel); status:SetText(nameOf(o.sel) .. " is back to its default weights."); o.draw() end)
  bCopy:SetScript("OnClick", function()
    if o.sel == "avoid" then return end
    local src = o.sel == "ehp" and "threat" or "ehp"
    W.setAll(o.sel, W.get(src)); status:SetText(nameOf(o.sel) .. " now starts from " .. nameOf(src) .. "'s weights."); o.draw()
  end)

  function o.draw()
    local DB = NS.DB()
    -- follow your goal: when it changes (on Character, or your spec changes), show it
    local cur = W.current()
    if cur ~= o.goal then o.goal = cur; o.sel = cur end
    if not goalOf(o.sel) then o.sel = W.EDITABLE[1] end
    local G = goalOf(o.sel)
    local fixed = o.sel == "avoid"
    for g, b in pairs(gb) do
      b:SetLabel((goalOf(g).name or g) .. (W.edited(g) and "  |cffffd35a(edited)|r" or ""))
      b:SetOn(g == o.sel)
    end
    plate:SetLabel("Custom: best armor only " .. (DB.cfg.customPlate ~= false and "ON" or "OFF"))
    plate:SetOn(DB.cfg.customPlate ~= false)
    capsB:SetLabel("Drop weights at caps: " .. (W.caps() and "ON" or "OFF")); capsB:SetOn(W.caps())
    rt:SetText(G.name)
    -- whether this is the goal your gear is ranked by now, or another spec's
    local whose = o.sel == cur and "your goal" or inSpec(o.sel) and "not picked" or (G.spec and G.spec ~= "any" and (G.spec .. " spec")) or "not picked"
    rs:SetText(string.upper((G.role == "tank" and "tank" or G.role == "heal" and "healer" or "damage") .. " goal  ·  " .. whose .. "  ·  " .. (fixed and "fixed weights" or W.edited(o.sel) and "your weights" or "default weights")))
    rd:SetText(G.desc or "")
    local w, def = W.get(o.sel), W.defaults(o.sel)
    for _, r in ipairs(rows) do
      local v, d = w[r.e.k], def[r.e.k]
      if fixed and r.e:HasFocus() then r.e:ClearFocus() end
      r.e:EnableMouse(not fixed)
      if not r.e:HasFocus() then r.e:SetText(v and tostring(math.floor(v * 1000 + 0.5) / 1000) or "") end
      local rp = RPER[r.e.k]
      r.l:SetText(r.st[2] .. "  |cff8a8a8a" .. (rp and ("/1%" .. (v and v ~= 0 and string.format(" · %s/rating", tostring(math.floor(v / rp * 1000 + 0.5) / 1000)) or "")) or (r.st[3] or "")) .. "|r")
      local diff = (v or 0) ~= (d or 0)
      r.d:SetText(diff and (d and tostring(d) or "0") or "")
      r.bg:SetColorTexture(1, 1, 1, diff and 0.08 or 0.03)
    end
    bCopy:SetLabel(o.sel == "ehp" and "Start from Threat" or "Start from EHP")
    bRes:SetEnabled(W.edited(o.sel))
    bImp:SetEnabled(not fixed); bCopy:SetEnabled(not fixed)
  end
  P.Refresh = function() o.draw() end
  -- opening the page shows the goal you picked, even after browsing another
  P:HookScript("OnShow", function() o.goal = W.current(); o.sel = o.goal; o.draw() end)
  NS.weightsPage = o
  return o
end
