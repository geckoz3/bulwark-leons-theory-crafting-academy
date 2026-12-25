-- Bulwark: Protection Paladin pre-raid companion for WoW: Forever.
-- Item data: WoWSims Forever database (MIT); drop chances: Wowhead loot data.
local ADDON, NS = ...
NS = NS or {}
local PINKC = "|cfff48cba"

-- The window title: "Leon's Academy" in a script font over the sidebar's headers in order
-- ("Theory Crafter · Bulwark · Tools"), read from the sidebar itself once the window is built.
-- The font ships in the addon (Fonts\GreatVibes-Regular.ttf, SIL Open Font License, Fonts\GreatVibes-OFL.txt).
NS.BRAND = {
  name = "Leon's Academy",
  sub = "My Character · Simulate · Bulwark · Tools",
  font = "Interface\\AddOns\\" .. (ADDON or "Bulwark") .. "\\Fonts\\GreatVibes-Regular.ttf",
  fallback = "Fonts\\MORPHEUS.TTF",
}
-- The subtitle: the sidebar's headers, in order, so the two always match; the default until the window is built
function NS.brandSub()
  local heads = NS.__navHeaders and NS.__navHeaders() or {}
  local out = {}
  for _, h in ipairs(heads) do
    local t = h.GetText and h:GetText()
    if type(t) == "string" and t ~= "" then table.insert(out, t) end
  end
  if #out == 0 then return NS.BRAND.sub end
  return table.concat(out, " · ")
end
-- Puts the title font on a font string. SetFont returns false when the file isn't there yet (a new file in the
-- addon folder needs a full game restart, not /reload); then the title uses the game's Morpheus instead.
function NS.brandFont(s, size)
  local B = NS.BRAND
  if s:SetFont(B.font, size, "") == false then s:SetFont(B.fallback, math.floor(size * 0.8 + 0.5), "") end
end

-- A fallback /blw that reports why loading failed, replaced by the real one at the end of main()
local LOADERR
SLASH_BULWARK1, SLASH_BULWARK2, SLASH_BULWARK3 = "/lab", "/blw", "/bulwark"
SlashCmdList.BULWARK = function()
  print(PINKC .. "Leon's Academy|r didn't finish loading: " .. tostring(LOADERR or "unknown error"))
end

local function main()
if not Bulwark_Data then error("Data.lua didn't load (is it in the Bulwark folder?)") end
local D = Bulwark_Data
local I = D.items
local PINK, GOLD, RED, GREEN, GREY = "|cfff48cba", "|cffffd35a", "|cffff6b7f", "|cff4fe0a0", "|cffaaaaaa"

local SLOTS = {
  {k = "head", inv = 1, n = "Head"}, {k = "neck", inv = 2, n = "Neck"}, {k = "shoulder", inv = 3, n = "Shoulder"},
  {k = "back", inv = 15, n = "Back"}, {k = "chest", inv = 5, n = "Chest"}, {k = "wrist", inv = 9, n = "Wrist"},
  {k = "hands", inv = 10, n = "Hands"}, {k = "waist", inv = 6, n = "Waist"}, {k = "legs", inv = 7, n = "Legs"},
  {k = "feet", inv = 8, n = "Feet"}, {k = "finger1", inv = 11, n = "Ring 1"}, {k = "finger2", inv = 12, n = "Ring 2"},
  {k = "trinket1", inv = 13, n = "Trinket 1"}, {k = "trinket2", inv = 14, n = "Trinket 2"}, {k = "mh", inv = 16, n = "Main hand"},
  {k = "oh", inv = 17, n = "Shield"}, {k = "relic", inv = 18, n = "Libram"},
}
local SLOTBYKEY = {}
for _, s in ipairs(SLOTS) do SLOTBYKEY[s.k] = s end
local TYPEOF = {finger1 = "finger", finger2 = "finger", trinket1 = "trinket", trinket2 = "trinket"}
local function slotType(k) return TYPEOF[k] or k end
local PCT = {hi = true, ex = true, dg = true, pa = true, bl = true, cr = true, hs = true, rhi = true, scr = true}
local LAB = {df = "Def", st = "Sta", hi = "Hit", ex = "Exp", sp = "Spell dmg", hd = "Holy dmg", dg = "Dodge", pa = "Parry", bl = "Block", bv = "Block value", sr = "Str", ag = "Agi"}
local LABORDER = {"df", "st", "hi", "ex", "sp", "hd", "dg", "pa", "bl", "bv", "sr", "ag"}
local SETS = {
  ["Soulforge Armor"] = {{6, {sp = 23}}},
  ["Deathbone Guardian"] = {{2, {df = 3}}, {5, {ex = 2}}},
  ["Justice Battleplate"] = {{2, {df = 7}}, {4, {ex = 1.2}}},
  ["Lightforge Armor"] = {{3, {sp = 18}}},
}
local PRI = {h = {"High priority", 3, GREEN}, l = {"Low priority", 1, GOLD}, d = {"Above vendor/DE", 0.3, GREY}}
local GOALNAME = {avoid = "avoidance"}
for k, g in pairs(D.goals or {}) do GOALNAME[k] = g.short or g.name end
local GOALKEYS = {}
for _, k in ipairs(D.goalOrder or {}) do table.insert(GOALKEYS, k) end
table.insert(GOALKEYS, "avoid")

-- ---------------------------------------------------------------- saved data
local DB
local function copy(t) local o = {} for k, v in pairs(t) do o[k] = v end return o end
local function initDB()
  BulwarkDB = BulwarkDB or {}
  DB = BulwarkDB
  -- the starter plan is Protection Paladin gear: other classes start empty
  DB.plan = DB.plan or ((NS.playerClass() == "PALADIN") and copy(D.preset) or {})
  DB.ench = DB.ench or {}
  DB.stars = DB.stars or {}
  DB.pri = DB.pri or {}
  DB.owned = DB.owned or {}
  -- (2.13.0) Mark cleared is gone: Gear Hunter follows what you own instead, so the old daily clears go too
  DB.cleared = nil
  DB.weights = DB.weights or {}
  DB.cfg = DB.cfg or {}
  if not DB.cfg.ui2 then DB.cfg.ui2 = 1; DB.cfg.panel = false; DB.cfg.firstOpen = true end
  local c = DB.cfg
  if c.boss == nil then c.boss = 63 end
  if c.prec == nil then c.prec = 3 end
  if c.panel == nil then c.panel = false end
  if c.tips == nil then c.tips = true end
  if c.cmp == nil then c.cmp = true end
  if c.shortTips == nil then c.shortTips = false end
  if c.charSheet == nil then c.charSheet = true end
  -- the character-screen sheet looked for a stats pane Forever doesn't have, and its x turned it off for good: on again once
  if not c.charSheet2 then c.charSheet2 = true; c.charSheet = true end
  -- its x still turned it off for good (now it only hides it until the character screen opens again): on again once more
  if not c.charSheet3 then c.charSheet3 = true; c.charSheet = true end
  -- the character screen's Show/Hide stats button is gone (our stats always replace the game's there): on once more
  if not c.charSheet4 then c.charSheet4 = true; c.charSheet = true end
  -- (3.7.1) Gear Hunter's Goal picks was easy to turn off without seeing it in the new look, which left only your plan,
  -- Hunt and other specs (and the Dungeons list's Gear column empty): on again once
  if not c.huntPicks2 then c.huntPicks2 = true; c.huntPicks = nil end
end

local function say(msg) DEFAULT_CHAT_FRAME:AddMessage(PINK .. "Leon's Academy|r " .. msg) end
local function f1(x) return string.format("%.1f", x + 0.0) end
local function now() return (GetServerTime and GetServerTime()) or time() end

-- ---------------------------------------------------------------- item keys
local BYNAME = {}
for k, v in pairs(I) do BYNAME[v.n] = k end

-- Returns the Bulwark key, enchant id and item id for an item link.
local function keyFromLink(link)
  if type(link) ~= "string" then return nil end
  local id = tonumber(link:match("item:(%d+)"))
  local ench = tonumber(link:match("item:%d+:(%d+)"))
  local name = link:match("|h%[(.-)%]|h") or link:match("%[(.-)%]")
  -- the id first: some names are shared (class versions of one item); random suffixes are found by name
  if id and I[tostring(id)] then return tostring(id), ench, id end
  if name and BYNAME[name] then return BYNAME[name], ench, id end
  return nil, ench, id
end

local function equippedKeys()
  local eq, en = {}, {}
  for _, s in ipairs(SLOTS) do
    local key, ench = keyFromLink(GetInventoryItemLink("player", s.inv))
    eq[s.k] = key
    if ench and ench > 0 then en[s.k] = ench end
  end
  return eq, en
end

-- ---------------------------------------------------------------- owned items
local bankOpen = false
local GetNumSlots = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
local GetSlotLink = (C_Container and C_Container.GetContainerItemLink) or GetContainerItemLink
local PickupSlot = (C_Container and C_Container.PickupContainerItem) or PickupContainerItem

local function bagList()
  local list = {0, 1, 2, 3, 4}
  if bankOpen then
    table.insert(list, -1)
    for b = 5, 5 + (NUM_BANKBAGSLOTS or 6) do table.insert(list, b) end
  end
  return list
end

local function wanted()
  local w = {}
  for slot, key in pairs(DB.plan) do if key and I[key] then w[key] = DB.pri[key] or "h" end end
  for key in pairs(DB.stars) do if I[key] and not w[key] then w[key] = DB.pri[key] or "l" end end
  -- your other specs' gear (Talents: Primary, Secondary, saved specs) is wanted too, at low priority unless set
  for _, g in pairs(DB.specGear or {}) do
    if type(g) == "table" then for _, key in pairs(g) do if key and I[key] and not w[key] then w[key] = DB.pri[key] or "l" end end end
  end
  return w
end

local function scanOwned(announce)
  local seen, newly = {}, {}
  for _, bag in ipairs(bagList()) do
    local n = GetNumSlots and GetNumSlots(bag) or 0
    for slot = 1, n do
      local key = keyFromLink(GetSlotLink(bag, slot))
      if key then seen[key] = true end
    end
  end
  for _, s in ipairs(SLOTS) do
    local key = keyFromLink(GetInventoryItemLink("player", s.inv))
    if key then seen[key] = true end
  end
  local w = wanted()
  for key in pairs(seen) do
    if not DB.owned[key] then
      DB.owned[key] = true
      if w[key] then table.insert(newly, key) end
    end
  end
  if announce then
    for _, key in ipairs(newly) do
      local it = I[key]
      local p = PRI[w[key]]
      say(string.format("collected %s|cffffffff%s|r (%s%s|r). Gear Hunter updated.", "", it.n, p[3], p[1]))
    end
  end
  return #newly
end

-- ---------------------------------------------------------------- stats
-- en: optional enchants per slot (effect ids, Bulwark_Data.enchants); an enchant counts only on a slot with an item
local function itemTotals(eq, en)
  local g, sets = {}, {}
  local E = D.enchants or {}
  for _, s in ipairs(SLOTS) do
    local it = eq[s.k] and I[eq[s.k]]
    if it then
      for k, v in pairs(it.st) do g[k] = (g[k] or 0) + v end
      if it.set then sets[it.set] = (sets[it.set] or 0) + 1 end
      local e = en and en[s.k] and E[en[s.k]]
      if e then for k, v in pairs(e.st or {}) do g[k] = (g[k] or 0) + v end end
    end
  end
  for name, n in pairs(sets) do
    for _, b in ipairs(SETS[name] or {}) do
      if n >= b[1] then for k, v in pairs(b[2]) do g[k] = (g[k] or 0) + v end end
    end
  end
  return g
end

-- Midnight-era clients hide some combat values from addons ("secret values"): they can't be compared
-- or used in sums. A hidden reading keeps the last one we could see.
local issecret = issecretvalue or function() return false end
local function N(v) if v ~= nil and issecret(v) then error("hidden", 0) end return v end
local lastStats
local function readStats()
  local c = DB.cfg
  local L = c.boss
  local t = NS.Live.read(L)
  local g = itemTotals((equippedKeys()))
  local _, race = UnitRace("player")
  -- hit and expertise from the game when it says; otherwise from your gear's item data
  local hit = t.hit or ((g.hi or 0) + (c.prec or 0) + (race == "Dwarf" and 1 or 0))
  -- caps (WoWSims Forever's attack table): 8% vs a level 63 boss (6% vs 62) for specials and ranged; a dual-wielder's
  -- white swings miss 19% more, so their cap is 27% (25%). Heroic Strike and Cleave don't take the penalty.
  local hitCap = L >= 63 and 8 or 6
  return {
    def = t.def, base = t.defBase or 300, defMod = t.defMod or 0, target = t.target, crit = t.crit,
    miss = t.miss, dodge = t.dodge, parry = t.parry, block = t.block, avoid = t.avoid,
    hit = hit, hitLive = t.hit ~= nil, hitCap = hitCap, ex = t.ex or g.ex or 0, exLive = t.ex ~= nil,
    rangedHit = t.rangedHit or hit, rangedLive = t.rangedHit ~= nil, dw = t.dualWield and true or false, dwCap = hitCap + NS.DW_PENALTY,
    hp = t.hp or 0, ehp = t.ehp or 0, armor = t.armor or 0, dr = t.dr, holy = t.holy or 0,
    stale = t.stale and true or nil, live = t,
  }
end
local function liveStats()
  local ok, t = pcall(readStats)
  if ok and not t.stale then lastStats = t end
  if ok then return t end
  if lastStats then
    local o = {}
    for k, v in pairs(lastStats) do o[k] = v end
    o.stale = true
    return o
  end
  return {def = 300, base = 300, defMod = 0, target = 440, crit = 5.6, miss = 4.4, dodge = 0, parry = 0, block = 0, avoid = 4.4,
    hit = 0, hitCap = 8, rangedHit = 0, dw = false, dwCap = 8 + NS.DW_PENALTY, ex = 0, hp = 0, ehp = 0, armor = 0, dr = 0, holy = 0, stale = true}
end

-- ---------------------------------------------------------------- the panel
local panel = CreateFrame("Frame", "BulwarkPanel", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
panel:SetSize(236, 176)
panel:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
panel:SetFrameStrata("HIGH")
if panel.SetBackdrop then
  panel:SetBackdrop({bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 1})
  panel:SetBackdropColor(0.055, 0.033, 0.05, 0.94)
  panel:SetBackdropBorderColor(0.96, 0.55, 0.73, 0.6)
end
panel:SetMovable(true)
panel:EnableMouse(true)
panel:RegisterForDrag("LeftButton")
panel:SetClampedToScreen(true)
panel:SetScript("OnDragStart", panel.StartMoving)
panel:SetScript("OnDragStop", function(self)
  self:StopMovingOrSizing()
  local p, _, rp, x, y = self:GetPoint()
  DB.cfg.pos = {p, rp, x, y}
end)
local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOPLEFT", 10, -9)
title:SetText(PINK .. "Leon's Academy|r")
local big = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightLarge")
big:SetPoint("TOPLEFT", 10, -26)
local verdict = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
verdict:SetPoint("TOPLEFT", 10, -48)
local rowsText = panel:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
rowsText:SetPoint("TOPLEFT", 10, -66)
rowsText:SetJustifyH("LEFT")
rowsText:SetSpacing(2)
local hint = panel:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
hint:SetPoint("BOTTOMLEFT", 10, 8)
hint:SetText("/lab opens Leon's Academy")

local function capLine(label, v, cap, unit)
  local col = v >= cap and GOLD or "|cffffffff"
  return string.format("%s  %s%s|r / %s%s", label, col, f1(v), f1(cap), unit or "")
end

local drawPanel
local lastErr
local function report(where, err)
  if err ~= lastErr then lastErr = err; DEFAULT_CHAT_FRAME:AddMessage(PINK .. "Leon's Academy|r error in " .. where .. ": " .. tostring(err)) end
end
local function refreshPanel()
  local ok, err = pcall(drawPanel)
  if not ok then report("the Defense panel", err) end
end
drawPanel = function()
  if not DB or not DB.cfg.panel then panel:Hide() return end
  panel:Show()
  local t = liveStats()
  local short = t.target - t.def
  big:SetText(string.format("%s%d|r / %d Defense", short > 0 and RED or GOLD, t.def, t.target))
  if short > 0 then
    verdict:SetText(string.format("%s%d short:|r bosses crit you %s%%", RED, short, f1(t.crit)))
  else
    verdict:SetText(GOLD .. "Crit immune|r" .. (short < 0 and string.format(", %d spare", -short) or ""))
  end
  local lines = {
    capLine("Hit", t.hit, t.hitCap, "%"),
    capLine("Expertise", t.ex, 6.5, "%"),
    capLine("Uncrushable", t.avoid, 102.4, "%"),
    string.format("Miss %s  Dodge %s  Parry %s  Block %s", f1(t.miss), f1(t.dodge), f1(t.parry), f1(t.block)),
    string.format("Health %d   Phys EHP %d", t.hp, t.ehp),
    string.format("Armor %d (%s%%)   Holy dmg %d", t.armor, f1(t.dr), t.holy),
  }
  rowsText:SetText(table.concat(lines, "\n"))
end

-- ---------------------------------------------------------------- tooltips
local function statDiff(a, b)
  local parts = {}
  for _, k in ipairs(LABORDER) do
    local d = ((a and a.st[k]) or 0) - ((b and b.st[k]) or 0)
    if math.abs(d) >= 0.05 then
      table.insert(parts, string.format("%s%s%s%s|r %s", d > 0 and GREEN or RED, d > 0 and "+" or "", PCT[k] and f1(d) or tostring(math.floor(d + 0.5)), PCT[k] and "%" or "", LAB[k]))
    end
  end
  return table.concat(parts, "  ")
end

-- a thin line across the tooltip, on the blank line before Bulwark's block
local function divider(tt)
  tt:AddLine(" ")
  local name = tt.GetName and tt:GetName()
  local fs = name and _G[name .. "TextLeft" .. tt:NumLines()]
  if not fs then return end
  local d = tt.bulwarkDivider
  if not d then
    d = tt:CreateTexture(nil, "ARTWORK")
    d:SetColorTexture(0.96, 0.55, 0.73, 0.55)
    d:SetHeight(1)
    tt.bulwarkDivider = d
    if tt.HookScript and tt.HasScript and tt:HasScript("OnTooltipCleared") then tt:HookScript("OnTooltipCleared", function(self) self.bulwarkDivider:Hide() end) end
    if tt.HookScript then tt:HookScript("OnHide", function(self) self.bulwarkDivider:Hide() end) end
  end
  d:ClearAllPoints()
  d:SetPoint("LEFT", fs, "LEFT", 0, 0)
  d:SetPoint("RIGHT", tt, "RIGHT", -10, 0)
  d:Show()
end
local function signed(v, pct, dec)
  if math.abs(v) < (dec and 0.005 or 0.5) then return nil end
  local s = dec and string.format("%.2f", v) or tostring(math.floor(v + 0.5))
  return (v > 0 and GREEN .. "+" or RED) .. s .. (pct and "%" or "") .. "|r"
end
local function onTooltip(tt)
  if not DB or not tt or not tt.GetItem then return end
  local _, link = tt:GetItem()
  if not link then return end
  -- (2.9.84) what the game says about it first: a hotfixed item's numbers, or an item Data.lua doesn't have yet
  if NS.Live and NS.Live.learn then pcall(NS.Live.learn, link) end
  -- (3.22.0) short stat lines: "+22 Healing" for the long Equip: lines, when that's turned on (Extras.lua)
  local short = NS.extras and NS.extras.shortTips and NS.extras.shortTips(tt)
  local key = keyFromLink(link)
  local it = key and I[key]
  local cmp = DB.cfg.cmp and NS.Live and NS.Live.compare(link, DB.cfg.boss)
  if not (DB.cfg.tips and it) and not (cmp and cmp.d) then if short then tt:Show() end return end
  divider(tt)
  if DB.cfg.tips and it then
    local ranked = {}
    local mine = {}
    for _, e in ipairs(NS.W.forSpec(NS.W.specKey())) do table.insert(mine, e[1]) end
    for _, g in ipairs(mine) do
      local n = NS.W.rank(key, g)
      if n and n <= NS.W.TIPN then table.insert(ranked, {n, g}) end
    end
    table.sort(ranked, function(a, b) return a[1] < b[1] end)
    -- ranks: gold for a top 3, white for the rest of the top 15
    local rk = {}
    for i = 1, math.min(3, #ranked) do
      local n = ranked[i][1]
      table.insert(rk, (n <= 3 and GOLD or "|cffffffff") .. "#" .. n .. "|r " .. (GOALNAME[ranked[i][2]] or ranked[i][2]))
    end
    -- (2.9.46) with the verdict on, its Best in slot section names the ranks in words: the header names the goal
    if DB.cfg.tipVerdict ~= false and NS.tipVerdict then
      local gk = NS.W.current()
      tt:AddDoubleLine(PINK .. "Leon's Academy|r", GREY .. "for " .. (GOALNAME[gk] or gk) .. "|r")
    else
      tt:AddDoubleLine(PINK .. "Leon's Academy|r", #rk > 0 and table.concat(rk, GREY .. "  ·  |r") or GREY .. "not in your goals' top " .. NS.W.TIPN .. "|r")
    end
    -- (2.9.31) the verdict: better or worse for your goal, every stat gained or lost, and your other specs
    if NS.extras then NS.extras.cmpUsed = false end
    if NS.tipVerdict then local okV, eV = pcall(NS.tipVerdict, tt, key, it, cmp); if not okV and NS.report then NS.report("tooltip", eV) end end
    local src = it.src
    if it.k then src = src .. string.format(" (%s kills)", it.k) end
    -- (3.21.0) who sells it on your side, and for what: "Sold by  Pix Xizzix, Booty Bay · 100 reals". The Source line
    -- goes when it only names the same vendor.
    local sold = NS.vendorsOf and NS.vendorsOf(it.id) or {}
    if not (#sold > 0 and src:find("^Vendor: " .. (sold[1].v.n:gsub("%p", "%%%0")))) then
      tt:AddLine(GREY .. "Source  |r" .. src, 0.85, 0.85, 0.85, true)
    end
    for i = 1, math.min(2, #sold) do tt:AddLine(GREY .. "Sold by  |r" .. NS.vendorTip(sold[i]), 0.85, 0.85, 0.85, true) end
    -- (2.9.84) numbers the game gives differently from the item data: scored with the game's
    if it.fixed then
      local names = {}
      for _, k in ipairs(it.fixed) do table.insert(names, (NS.extras and NS.extras.STAT and NS.extras.STAT[k]) or k) end
      tt:AddLine(GREY .. "Scored with the game's numbers for " .. table.concat(names, ", ") .. " (they differ from the item data)|r", 0.85, 0.85, 0.85, true)
    end
    local w = wanted()
    if DB.owned[key] then
      tt:AddLine(GREEN .. "Collected|r" .. (w[key] and GREY .. "  ·  in your plan|r" or ""))
    elseif w[key] then
      local p = PRI[w[key]]
      tt:AddLine(p[3] .. "In your plan: " .. p[1] .. "|r")
    end
    -- the specs whose gear holds it: yours in the game and saved ones (Talents page), have or still need
    local sw = NS.specsWithItem and NS.specsWithItem(key)
    if sw and #sw > 0 then
      local parts = {}
      for _, x in ipairs(sw) do table.insert(parts, "|cffffffff" .. x.name .. "|r" .. (x.have and (GREEN .. " have|r") or (RED .. " need|r"))) end
      tt:AddLine(GREY .. "Specs  |r" .. table.concat(parts, GREY .. ",  |r"), 0.85, 0.85, 0.85, true)
    end
  else
    tt:AddLine(PINK .. "Leon's Academy|r")
  end
  -- (2.9.47) the verdict's "If you wear it" list already holds these
  -- (2.9.54) with the verdict on, its "If you wear it" list is the only one
  if cmp and cmp.d and not (NS.extras and NS.extras.cmpUsed) and not (DB.cfg.tipVerdict ~= false and NS.tipVerdict) then
    local d = cmp.d
    tt:AddLine(" ")
    tt:AddLine("|cffffd35aYour tank numbers with it|r" .. GREY .. "  instead of " .. (cmp.against and ("|cffffffff" .. cmp.against .. "|r") or "an empty slot") .. "|r", 1, 1, 1, true)
    local rows = {}
    local function row(label, v, note) if v then table.insert(rows, {label, v .. (note and (GREY .. "  " .. note .. "|r") or "")}) end end
    local short = cmp.after.target - cmp.after.def
    row("Defense", signed(d.def), d.def ~= 0 and (short > 0 and (short .. " short of crit immune") or "crit immune") or nil)
    row("Avoidance (boss)", signed(d.avoid, true, true))
    row("Health", signed(d.hp)); row("Armor", signed(d.armor))
    row("Effective health", signed(d.ehp), d.ehpPct and string.format("(%+.0f%%)", d.ehpPct) or nil)
    row("Block value", signed(d.bv), d.noShield and "no shield" or nil); row("Spell power", signed(d.sp))
    row("Hit", signed(d.hit, true, true)); row("Enemy dodge/parry reduction", signed(d.ex, true, true))
    if #rows == 0 then tt:AddLine(GREY .. "  no change to your tank numbers|r") end
    for _, r in ipairs(rows) do tt:AddDoubleLine("  " .. r[1], r[2], 0.72, 0.68, 0.70) end
  end
  tt:Show()
end

local function hookTooltips()
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, function(tt) pcall(onTooltip, tt) end)
  else
    for _, tt in ipairs({GameTooltip, ItemRefTooltip, ShoppingTooltip1, ShoppingTooltip2}) do
      if tt and tt.HookScript and tt.HasScript and tt:HasScript("OnTooltipSetItem") then
        pcall(tt.HookScript, tt, "OnTooltipSetItem", onTooltip)
      end
    end
  end
end

local function refreshFarm() if NS.ui then NS.ui.refresh() end end
-- sim mode's Best follows your goal: it fills your theory again first, so every page draws the new gear
local function refreshAll()
  if NS.sim and NS.sim.tick then NS.sim.tick() end
  -- (3.2.0) the plan's enchants follow the best for your goal (Enchanting.lua), before anything draws
  if NS.autoEnchants then local ok, e = pcall(NS.autoEnchants); if not ok and NS.report then NS.report("auto enchants", e) end end
  refreshPanel()
  if NS.ui then NS.ui.refresh() end
  -- (2.9.62) the sidebar's spec list too, so a spec made on Character shows there at once
  if NS.talentsPage and NS.talentsPage.drawSide then pcall(NS.talentsPage.drawSide) end
  if NS.integrationsRefresh then NS.integrationsRefresh() end
end

-- ---------------------------------------------------------------- copy and paste box
local box = CreateFrame("Frame", "BulwarkSync", UIParent, "BasicFrameTemplateWithInset")
box:SetSize(460, 260)
box:SetPoint("CENTER", 0, 60)
box:SetFrameStrata("DIALOG")
box:Hide()
table.insert(UISpecialFrames, "BulwarkSync")
box.title = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
box.title:SetPoint("TOP", 0, -6)
box.help = box:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
box.help:SetPoint("TOPLEFT", 14, -32)
box.help:SetWidth(430)
box.help:SetJustifyH("LEFT")
local boxScroll = CreateFrame("ScrollFrame", "BulwarkSyncScroll", box, "UIPanelScrollFrameTemplate")
boxScroll:SetPoint("TOPLEFT", 14, -62)
boxScroll:SetPoint("BOTTOMRIGHT", -34, 44)
local edit = CreateFrame("EditBox", nil, boxScroll)
edit:SetMultiLine(true)
edit:SetFontObject(ChatFontNormal)
edit:SetWidth(400)
edit:SetAutoFocus(false)
edit:SetMaxLetters(0)
edit:SetScript("OnEscapePressed", function() box:Hide() end)
boxScroll:SetScrollChild(edit)
local boxBtn = CreateFrame("Button", nil, box, "UIPanelButtonTemplate")
boxBtn:SetSize(120, 24)
boxBtn:SetPoint("BOTTOMRIGHT", -14, 12)

local function openBox(mode, title, help, body, onImport, btnLabel)
  if mode == "paste" then
    box.title:SetText(title or "Leon's Academy")
    box.help:SetText(help or "Paste with Ctrl+V.")
    edit:SetText(body or "")
    boxBtn:SetText(btnLabel or "Import")
    boxBtn:SetScript("OnClick", function()
      local ok, msg = onImport(edit:GetText())
      say(ok and (GREEN .. msg .. "|r") or (RED .. msg .. "|r"))
      if ok then box:Hide() end
    end)
    box:Show()
    edit:SetFocus()
    return
  end
  if mode == "text" then
    box.title:SetText(title or "Leon's Academy")
    box.help:SetText(help or "Press Ctrl+C to copy.")
    edit:SetText(body or "")
    boxBtn:SetText("Done")
    boxBtn:SetScript("OnClick", function() box:Hide() end)
    box:Show()
    edit:SetFocus()
    edit:HighlightText()
    return
  end
end

-- ---------------------------------------------------------------- equip the plan
local function findInBags(key)
  for _, bag in ipairs(bagList()) do
    local n = GetNumSlots and GetNumSlots(bag) or 0
    for slot = 1, n do
      if keyFromLink(GetSlotLink(bag, slot)) == key then return bag, slot end
    end
  end
end

-- equip a map of slot -> item key from your bags (the plan, or one of My sets); what = how the message names it
local function equipMap(map, what)
  what = what or "your plan"
  if InCombatLockdown and InCombatLockdown() then say(RED .. "can't change gear in combat.|r") return end
  local eq = equippedKeys()
  local todo, missing = {}, {}
  for _, s in ipairs(SLOTS) do
    local key = map[s.k]
    if key and I[key] and eq[s.k] ~= key then
      local bag, slot = findInBags(key)
      if bag then table.insert(todo, {s = s, bag = bag, slot = slot}) else table.insert(missing, I[key].n) end
    end
  end
  local i = 0
  local function step()
    i = i + 1
    local t = todo[i]
    if not t then
      say(string.format("equipped %d item%s from %s.%s", #todo, #todo == 1 and "" or "s", what, #missing > 0 and (" Not in your bags: " .. table.concat(missing, ", ")) or ""))
      return
    end
    ClearCursor()
    local bag, slot = findInBags(map[t.s.k])
    if bag then PickupSlot(bag, slot); EquipCursorItem(t.s.inv) end
    C_Timer.After(0.25, step)
  end
  if #todo == 0 then
    say(#missing > 0 and ("nothing to swap. Not in your bags: " .. table.concat(missing, ", ")) or ("you're already wearing " .. what .. "."))
    return
  end
  step()
end
local function equipPlan() return equipMap(DB.plan, "your plan") end
-- the items you own for a slot key (bags and what you wear), as item keys, best for your goal first
function NS.ownedForSlot(k)
  local st = slotType(k)
  local seen, out = {}, {}
  local function add(key) local it = key and I[key]; if it and slotType(it.s) == st and not seen[key] then seen[key] = true; table.insert(out, key) end end
  local eq = equippedKeys()
  for _, s in ipairs(SLOTS) do add(eq[s.k]) end
  for _, bag in ipairs(bagList()) do
    local n = GetNumSlots and GetNumSlots(bag) or 0
    for slot = 1, n do add(keyFromLink(GetSlotLink(bag, slot))) end
  end
  local W = NS.W
  local goal = W.current()
  table.sort(out, function(a, b) return W.score(I[a], goal) > W.score(I[b], goal) end)
  return out
end
NS.equipMap = equipMap

-- ---------------------------------------------------------------- stat weights
-- A goal's weights are one flat table: points per stat as items carry it (hit, crit, expertise, dodge, parry and block
-- per 1%, the rest per point). Defaults come from tools/goals.json; your own sets' weights (DB.weights, 2.9.96: copies, New weights, imports; built-in goals are locked).
-- Item rankings are worked out here from whichever weights are in force, so an edit re-ranks everything.
local W = {twoCache = {}}
-- Weapon DPS is per 1 damage per second of the weapon: "dps" in the main hand (or a two-hander), "odps" for a weapon
-- in the off hand, "rdps" for a ranged weapon (bows, guns, crossbows, thrown, wands).
W.STATS = {
  {"st", "Stamina"}, {"hp", "Health"}, {"ar", "Armor"}, {"ba", "Bonus armor"}, {"df", "Defense to the cap", "per point"},
  {"dg", "Dodge", "per 1%"}, {"pa", "Parry", "per 1%"}, {"bl", "Block", "per 1%"}, {"bv", "Block value"},
  {"dfx", "Defense past the cap", "per point"},
  {"sr", "Strength"}, {"ag", "Agility"}, {"ap", "Attack power"}, {"rap", "Ranged attack power"}, {"fap", "Feral attack power"},
  {"hi", "Hit to the cap", "per 1%"}, {"hi2", "Hit past the cap", "per 1%"}, {"rhi", "Ranged hit", "per 1%"}, {"cr", "Crit", "per 1%"}, {"hs", "Haste", "per 1%"},
  {"ex", "Expertise to 6.5%", "per 1%"}, {"ex2", "Expertise 6.5-14%", "per 1%"},
  {"dps", "Main hand DPS", "per 1 DPS"}, {"odps", "Off hand DPS", "per 1 DPS"}, {"rdps", "Ranged DPS", "per 1 DPS"},
  {"fsk", "Feral combat skill", "per point"},
  {"sp", "Spell damage"}, {"hd", "Holy damage"}, {"ad", "Arcane damage"}, {"fd", "Fire damage"}, {"frd", "Frost damage"},
  {"nd", "Nature damage"}, {"shd", "Shadow damage"}, {"spn", "Spell penetration"}, {"scr", "Spell crit", "per 1%"},
  {"hl", "Healing"}, {"in", "Intellect"}, {"sv", "Spirit"}, {"mp", "Mana per 5"}, {"h5", "Health per 5"},
}
W.KNOWN = {}
for _, st in ipairs(W.STATS) do W.KNOWN[st[1]] = st end
W.EDITABLE = {}
for _, k in ipairs(D.goalOrder or {}) do if D.goals[k] then table.insert(W.EDITABLE, k) end end
-- every goal in order, your copies right after the goal they came from (the data's own list stays as shipped)
W.ORDER = {}
for _, k in ipairs(D.goalOrder or {}) do table.insert(W.ORDER, k) end
local ARMORSLOT = {head = true, shoulder = true, chest = true, wrist = true, hands = true, waist = true, legs = true, feet = true}
-- Caps: hit is worth "hi" up to the hit cap (8% melee and ranged, 16% spell); a dual-wield goal's "hi2" counts from
-- there to the white-hit cap (19% more) and nothing after; a goal's hitPastTo moves that end (Protection: spells keep
-- landing more often up to 16%, so hit past the melee cap is "hi2" to 16%); expertise is worth "ex" to 6.5% (no more dodges),
-- "ex2" from 6.5% to 14% (fewer parries, which only matter from the front) and nothing after; Defense is worth "df" up
-- to the crit-immune target and "dfx" after. An item is valued against your stats without what you wear in its slot.
function W.defaults(g)
  if g == "avoid" then return {df = 0.16, dfx = 0.16, dg = 1, pa = 1, bl = 1, ag = 0.05} end
  local G = D.goals and D.goals[g]
  if not G then return {} end
  -- (2.9.96) a set you made with New weights starts empty: its defaults are nothing
  if rawget(G, "blank") then return {} end
  local w = copy(G.w or {})
  if (G.hit or 0) ~= 0 then w.hi = (w.hi or 0) + G.hit end
  if (G.hitDW or 0) ~= 0 then w.hi2 = G.hitDW end
  if (G.hitPast or 0) ~= 0 then w.hi2 = G.hitPast end
  local after = G.defAfter or 0
  local df = G.keepDef and (G.defToCap or 1) or after
  if df ~= 0 then w.df = df end
  if after ~= 0 then w.dfx = after end
  if w.ex and G.role == "tank" then w.ex2 = w.ex / 2 end
  return w
end
-- the goals your spec shows, in order: {key, label}. A goal's spec is a class and tree ("warrior_protection"), a class
-- alone ("hunter": all three trees) or "any"; Avoid follows a goal marked avoidAfter, Custom (any) comes last
-- (2.9.37) a spec's role from its tree ("paladin_protection": tank); a Feral druid tanks as a Bear too
function W.specRoles(specKey)
  local cls, key = (specKey or ""):match("^(%a+)_(%a+)$")
  local roles = {}
  for _, tr in ipairs((cls and NS.CLASS_TREES and NS.CLASS_TREES[cls:upper()]) or {}) do
    if tr[1]:lower():gsub("[^%a]", "") == key then roles[tr[2]] = true end
  end
  if cls == "druid" and key == "feralcombat" then roles.tank = true end
  return roles, cls ~= nil
end
function W.forSpec(specKey)
  local out, last = {}, {}
  local cls = specKey and specKey:match("^(%a+)_") or specKey
  local roles, known = W.specRoles(specKey)
  for _, k in ipairs(W.ORDER) do
    local G = D.goals[k]
    -- a goal for every spec ("any") that's a tank goal (440 Defense) shows only on a spec that tanks, as WoWSims
    -- files tank weights only under tank specs
    local fits = G and (G.spec == specKey or G.spec == cls or G.spec == "any" or not G.spec)
    if fits and G.spec == "any" and G.role == "tank" and known and not roles.tank then fits = false end
    if fits then
      table.insert(G.spec == "any" and last or out, {k, G.short or G.name})
      -- Fixed (2.9.96): a copy of Prot inherits avoidAfter from it, which put a second Avoid after the copy
      if G.avoidAfter and not G.userCopy then table.insert(out, {"avoid", "Avoid"}) end
    end
  end
  for _, e in ipairs(last) do table.insert(out, e) end
  return out
end
-- class and tree, as NS.spec().id has it ("paladin_protection"): Protection Warrior and Protection Paladin, or Holy
-- Priest and Holy Paladin, keep their own goals and their own pick
function W.specKey()
  local s = NS.spec and NS.spec()
  if not s then return "paladin_protection" end
  return s.id or ((s.class or "PALADIN"):lower() .. "_" .. s.key)
end
-- the goal picked for your spec (each spec remembers its own; a pick saved under the tree alone, as before, still counts)
-- (2.9.57) a spec's preferred weights: what it starts on whenever you come to it (switching spec, logging in); you
-- can still pick others while on it. Right-click a weights button on Character sets it (W.prefer).
function W.preferred(sk) local P = DB.cfg.goalPref; return P and P[sk or W.specKey()] end
function W.prefer(g, sk)
  sk = sk or W.specKey()
  DB.cfg.goalPref = DB.cfg.goalPref or {}
  DB.cfg.goalPref[sk] = g
end
function W.current()
  local sk = W.specKey()
  local list = W.forSpec(sk)
  DB.cfg.goals = DB.cfg.goals or {}
  if DB.cfg.lastSpecKey ~= sk then
    DB.cfg.lastSpecKey = sk
    local p = W.preferred(sk)
    if p then DB.cfg.goals[sk] = p end
  end
  local g = DB.cfg.goals[sk]
  if g == nil then g = DB.cfg.goals[sk:match("_(%a+)$") or sk] end
  for _, e in ipairs(list) do if e[1] == g then return g, list end end
  return list[1] and list[1][1] or "custom", list
end
function W.pick(g) DB.cfg.goals = DB.cfg.goals or {}; DB.cfg.goals[W.specKey()] = g; DB.cfg.goal = g; DB.cfg.lastSpecKey = W.specKey() end
-- (2.9.96) built-in weights are locked: only your own sets (copies, New weights, imports) take edits
function W.isCopy(g) return D.goals[g] and D.goals[g].userCopy and true or false end
W.isOwn = W.isCopy
function W.locked(g) return not W.isCopy(g) end
function W.edited(g) return W.isCopy(g) and DB.weights[g] ~= nil end
-- your own sets (Stat weights' Copy, New weights and Import): DB.goalCopies {id, base, name, blank}. Each is a goal of
-- its own, listed with the spec of the goal it came from, right after it; its weights are yours (DB.weights[id]), its
-- defaults the original's (a copy) or nothing (blank: made with New weights). It ranks the way its original does
-- (role, hit and armor rules).
local function addCopy(rec)
  local base = D.goals[rec.base]
  if not base or D.goals[rec.id] then return end
  local G = {name = rec.name, short = rec.name, userCopy = true, base = rec.base}
  if rec.blank then
    G.blank = true
    G.desc = "Your own weights, made from nothing with New weights. Items rank the way " .. (base.name or rec.base)
      .. " ranks them (its role, hit and armor rules); the numbers are all yours."
  end
  D.goals[rec.id] = setmetatable(G, {__index = base})
  for i, k in ipairs(W.ORDER) do if k == rec.base then table.insert(W.ORDER, i + 1, rec.id); break end end
  for i, k in ipairs(W.EDITABLE) do if k == rec.base then table.insert(W.EDITABLE, i + 1, rec.id); break end end
end
local function dropCopy(id)
  D.goals[id] = nil
  for i = #W.ORDER, 1, -1 do if W.ORDER[i] == id then table.remove(W.ORDER, i) end end
  for i = #W.EDITABLE, 1, -1 do if W.EDITABLE[i] == id then table.remove(W.EDITABLE, i) end end
end
local function newRec(base, name, blank)
  DB.goalCopies = DB.goalCopies or {}
  DB.cfg.goalSeq = (DB.cfg.goalSeq or 0) + 1
  local rec = {id = "copy" .. DB.cfg.goalSeq, base = base, name = tostring(name):sub(1, 24), blank = blank or nil}
  table.insert(DB.goalCopies, rec)
  addCopy(rec)
  return rec
end
local function sameWeights(a, b)
  for k, v in pairs(a or {}) do if math.abs((b[k] or 0) - v) > 1e-9 then return false end end
  for k, v in pairs(b or {}) do if math.abs((a[k] or 0) - v) > 1e-9 then return false end end
  return true
end
function W.loadCopies()
  DB.goalCopies = DB.goalCopies or {}
  for _, rec in ipairs(DB.goalCopies) do addCopy(rec) end
  -- (2.9.96) built-in weights are locked. Weights you had changed on a built-in goal become your own copy of it
  -- ("My EHP"), and whatever used that goal (each spec's pick and favourite, custom sims and profiles) moves to the
  -- copy, so your rankings stay exactly as they were. Runs once per character.
  W.moved = nil
  if DB.cfg.weightsLocked then return end
  DB.cfg.weightsLocked = true
  local keys = {}
  for g in pairs(DB.weights) do if type(g) == "string" and not W.isCopy(g) then table.insert(keys, g) end end
  table.sort(keys)
  local map, names = {}, {}
  for _, g in ipairs(keys) do
    local w = DB.weights[g]
    DB.weights[g] = nil
    local G = rawget(D.goals, g) and D.goals[g]
    if G and type(w) == "table" and not sameWeights(w, W.defaults(g)) then
      local rec = newRec(g, "My " .. (G.short or G.name or g))
      DB.weights[rec.id] = w
      map[g] = rec.id
      table.insert(names, rec.name)
    end
  end
  if #names == 0 then return end
  local function move(t, k) if t and map[t[k]] then t[k] = map[t[k]] end end
  for sk in pairs(DB.cfg.goals or {}) do move(DB.cfg.goals, sk) end
  for sk in pairs(DB.cfg.goalPref or {}) do move(DB.cfg.goalPref, sk) end
  move(DB.cfg, "goal")
  for _, r in pairs(DB.sims or {}) do if type(r) == "table" then move(r, "goal") end end
  W.moved = names
  say("built-in weights are locked now. Your changed weights moved to your own copies, so nothing ranks differently: "
    .. table.concat(names, ", ") .. ". Edit them on the Stat weights page.")
end
function W.copyGoal(g, name)
  if g == "avoid" or not D.goals[g] then return nil end
  local G = D.goals[g]
  local base = G.userCopy and G.base or g
  local rec = newRec(base, name or ((G.short or G.name) .. " copy"), rawget(G, "blank"))
  DB.weights[rec.id] = W.edited(g) and copy(W.get(g)) or nil
  if NS.refreshAll then NS.refreshAll() end
  return rec.id
end
-- (2.9.96) New weights: your own set from nothing, every weight empty. It ranks like the goal it's made from (g: the
-- goal on screen; a copy's original) and is listed with that goal's spec
function W.newGoal(g, name)
  if g == "avoid" or not D.goals[g] then g = W.current() end
  if g == "avoid" or not D.goals[g] then return nil end
  local G = D.goals[g]
  local base = G.userCopy and G.base or g
  local n = 0
  for _, r in ipairs(DB.goalCopies or {}) do if r.blank then n = n + 1 end end
  name = (name or ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("[|\n:]", "")
  if name == "" then name = "My weights" .. (n > 0 and (" " .. (n + 1)) or "") end
  local rec = newRec(base, name, true)
  DB.weights[rec.id] = nil
  if NS.refreshAll then NS.refreshAll() end
  return rec.id
end
function W.renameGoal(g, name)
  name = (name or ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("[|\n:]", "")
  if not W.isCopy(g) then return false, "only your copies can be renamed." end
  if name == "" then return false, "a goal needs a name." end
  name = name:sub(1, 24)
  for _, rec in ipairs(DB.goalCopies or {}) do if rec.id == g then rec.name = name end end
  local G = rawget(D.goals, g)
  G.name, G.short = name, name
  if NS.refreshAll then NS.refreshAll() end
  return true, "renamed to " .. name .. "."
end
function W.deleteGoal(g)
  if not W.isCopy(g) then return false end
  local base = D.goals[g].base
  for i = #(DB.goalCopies or {}), 1, -1 do if DB.goalCopies[i].id == g then table.remove(DB.goalCopies, i) end end
  DB.weights[g] = nil
  dropCopy(g)
  -- a spec that had it picked goes back to the goal it came from
  for sk, v in pairs(DB.cfg.goals or {}) do if v == g then DB.cfg.goals[sk] = base end end
  if DB.cfg.goal == g then DB.cfg.goal = base end
  if NS.refreshAll then NS.refreshAll() end
  return true
end
function W.get(g) return (W.isCopy(g) and DB.weights[g]) or W.defaults(g) end
function W.caps() return DB.cfg.caps ~= false end
local wcache = {}
local function changed(g) if g then wcache[g] = nil; W.twoCache[g] = nil else wcache = {}; W.twoCache = {} end; if NS.refreshAll then NS.refreshAll() end end
-- built-in goals are locked (2.9.96): these change your own sets only, and return false for a built-in one
function W.set(g, k, v)
  if W.locked(g) then return false end
  local c = DB.weights[g] or W.defaults(g)
  c[k] = (v and v ~= 0) and v or nil
  DB.weights[g] = c
  changed(g)
  return true
end
function W.setAll(g, w) if W.locked(g) then return false end; DB.weights[g] = w; changed(g); return true end
function W.reset(g) if W.locked(g) then return false end; DB.weights[g] = nil; changed(g); return true end
-- Restore all to defaults (Stat weights): your sets back to where they started (a copy to the weights of the goal it
-- came from, a New weights set to empty), and Drop weights at caps and Custom's best armor only back on. Your sets
-- stay. Built-in goals are locked, so they're always at their defaults. Returns how many sets had weights of their own.
function W.resetAll()
  local n = 0
  for g in pairs(DB.weights) do n = n + 1; DB.weights[g] = nil end
  DB.cfg.caps, DB.cfg.customPlate = nil, nil
  changed()
  return n
end
-- is anything Restore all would change: a goal with weights of its own, or a toggle off
function W.anyChanged()
  return next(DB.weights) ~= nil or DB.cfg.caps == false or DB.cfg.customPlate == false
end
function W.setPlate(on) DB.cfg.customPlate = on; changed("custom") end
function W.setCaps(on) DB.cfg.caps = on; changed() end
-- which hit a goal counts (goals.json hitKind): "spell" (16% cap, Shockadin), "ranged" (ranged hit, 8%), melee otherwise
local function hitKind(g) local G = D.goals and D.goals[g]; return (G and G.hitKind) or "melee" end
W.hitKind = hitKind
-- your hit, expertise and Defense without what you wear in a slot type (read once a second at most)
local baseAt, baseLive = -1, nil
local INVOF = {head = 1, neck = 2, shoulder = 3, chest = 5, waist = 6, legs = 7, feet = 8, wrist = 9, hands = 10, finger = 11,
  trinket = 13, back = 15, mainhand = 16, onehand = 16, twohand = 16, shield = 17, offhand = 17, holdable = 17, relic = 18, ranged = 18}
function W.base(slot)
  local tnow = GetTime and GetTime() or 0
  if not baseLive or tnow - baseAt > 1 then baseLive = liveStats(); baseAt = tnow end
  local t = baseLive
  local b = {hit = t.hit or 0, shit = (t.live and t.live.spellHit) or t.hit or 0, rhit = t.rangedHit or t.hit or 0,
    ex = t.ex or 0, def = t.def or 300, hitCap = t.hitCap or 8, target = t.target or 440}
  local inv = INVOF[slot]
  local link = inv and GetInventoryItemLink("player", inv)
  if link then
    local k = keyFromLink(link)
    local st = (k and I[k] and I[k].st) or (NS.Live and NS.Live.itemStats(link)) or {}
    b.hit = b.hit - (st.hi or 0); b.shit = b.shit - (st.hi or 0); b.rhit = b.rhit - (st.hi or 0); b.ex = b.ex - (st.ex or 0); b.def = b.def - (st.df or 0)
  end
  return b
end
-- the share of `amount` that lands between `from` and `upto`, starting at `start`
local function band(start, amount, from, upto)
  local lo, hi = math.max(start, from), math.min(start + amount, upto)
  return math.max(0, hi - lo)
end
-- W.CAPPED: weights the loop leaves to the caps and hands below. off: score a weapon as it would be in the off hand
-- (its DPS counts at the off-hand weight); items whose slot is the off hand always score that way.
W.CAPPED = {hi = true, hi2 = true, ex = true, ex2 = true, df = true, dfx = true, dps = true, odps = true}
function W.score(it, g, b, off)
  local s = it and it.st
  if not s then return 0 end
  local w = W.get(g)
  local v = 0
  -- (2.9.74) a libram, idol or totem has no stats: its effect's worth, simmed by WoWSims Forever, in the goal's points
  if it.s == "relic" then
    local G = D.goals and D.goals[g]
    v = (G and G.relics and G.relics[tostring(it.id)]) or 0
  end
  -- talents and Kings that scale a stat (Divine Strength: +10 Strength on an item is +11 on you); 1 when none
  local M = W.mult or {}
  for k, x in pairs(w) do
    if not W.CAPPED[k] then v = v + x * (s[k] or 0) * (M[k] or 1) end
  end
  if s.dps then v = v + ((off or it.s == "oh") and (w.odps or 0) or (w.dps or 0)) * s.dps end
  -- (3.2.0) "mhs": attack speed that doesn't speed up spells (Arcanum of Rapidity): haste for melee and ranged goals
  -- (healers' and casters' haste weight is spell haste, so it doesn't count for them)
  if s.mhs and hitKind(g) ~= "spell" and not (D.goals and D.goals[g] and D.goals[g].role == "heal") then v = v + (w.hs or 0) * s.mhs end
  local hi, ex, df = s.hi or 0, s.ex or 0, s.df or 0
  if not b then
    return v + (w.hi or 0) * hi + (w.ex or 0) * ex + (w.df or 0) * df
  end
  local kind = hitKind(g)
  local hb = (kind == "spell" and b.shit) or (kind == "ranged" and (b.rhit or b.hit)) or b.hit
  local hcap = kind == "spell" and 16 or b.hitCap
  v = v + (w.hi or 0) * band(hb, hi, -1e9, hcap)
  -- a dual-wielder's white swings keep missing past the cap: "hi2" counts from there to 19% more
  if kind == "melee" then
    local G = D.goals and D.goals[g]
    local to = (G and G.hitPastTo) or (hcap + NS.DW_PENALTY)
    v = v + (w.hi2 or 0) * band(hb, hi, hcap, math.max(hcap, to))
  end
  v = v + (w.ex or 0) * band(b.ex, ex, -1e9, 6.5) + (w.ex2 or 0) * band(b.ex, ex, 6.5, 14)
  v = v + (w.df or 0) * band(b.def, df, -1e9, b.target) + (w.dfx or 0) * band(b.def, df, b.target, 1e9)
  return v
end
-- What each class can wear and wield (Data.lua's classes, from WoWSims Forever), as sets, built once per class
NS.classSets = {}
-- realClass: your character's. playerClass: the class you're planning for (Character's "Plan for", cfg.planClass),
-- which is yours unless you picked another: goals, what can be worn, rankings, the BiS list and enchants follow it.
-- The stat sheet and talent trees are always your character's own (the game only has yours).
function NS.realClass() return select(2, UnitClass("player")) or "PALADIN" end
function NS.playerClass()
  local c = DB and DB.cfg and DB.cfg.planClass
  if c and D.classes and D.classes[c] then return c end
  return NS.realClass()
end
NS.CLASSORDER = {"WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "SHAMAN", "MAGE", "WARLOCK", "DRUID"}
NS.CLASSLABEL = {WARRIOR = "Warrior", PALADIN = "Paladin", HUNTER = "Hunter", ROGUE = "Rogue", PRIEST = "Priest",
  SHAMAN = "Shaman", MAGE = "Mage", WARLOCK = "Warlock", DRUID = "Druid"}
-- plan for another class: each class keeps its own plan and enchants (DB.planBy, DB.enchBy), yours included
function NS.setPlanClass(cls)
  local real = NS.realClass()
  if cls == real then cls = nil end
  local old = NS.playerClass()
  local new = cls or real
  if old == new then return end
  DB.planBy, DB.enchBy = DB.planBy or {}, DB.enchBy or {}
  DB.planBy[old], DB.enchBy[old] = DB.plan, DB.ench
  DB.plan, DB.ench = DB.planBy[new] or {}, DB.enchBy[new] or {}
  DB.planBy[new], DB.enchBy[new] = nil, nil
  DB.cfg.planClass = cls
  NS.classSets = NS.classSets or {}
  if NS.W and NS.W.clearCache then NS.W.clearCache() end
  NS.specStamp = (NS.specStamp or 0) + 1
  refreshAll()
end
function NS.classInfo(cls)
  cls = cls or NS.playerClass()
  local c = NS.classSets[cls]
  if c then return c end
  local src = D.classes and D.classes[cls]
  if not src then return nil end
  c = {armor = {}, ranged = {}, weapons = {}, dw = src.dw, best = 0}
  for _, a in ipairs(src.armor) do c.armor[a] = true; if a > c.best then c.best = a end end
  for _, r in ipairs(src.ranged) do c.ranged[r] = true end
  for _, w in ipairs(src.weapons) do c.weapons[w[1]] = w[2] end
  c.shield = c.weapons[7] ~= nil
  NS.classSets[cls] = c
  return c
end
-- whether a class (yours if none given) can use an item: its class list, then its armor, weapon and ranged types.
-- Weapon types: 5 held in off hand, 7 shield; hands: 3 off hand only, 4 two-hand.
function NS.canUse(it, cls)
  cls = cls or NS.playerClass()
  local c = NS.classInfo(cls)
  if not c or not it then return true end
  if it.c then
    local ok = false
    for _, x in ipairs(it.c) do if x == cls then ok = true; break end end
    if not ok then return false end
  end
  if it.a and it.s ~= "back" and not c.armor[it.a] then return false end
  if it.wt then
    local hands = c.weapons[it.wt]
    if not hands or (it.h == 4 and hands < 2) then return false end
    if it.h == 3 and it.wt ~= 5 and it.wt ~= 7 and not c.dw then return false end
  end
  if it.rt and not c.ranged[it.rt] then return false end
  return true
end
-- (2.9.52) what your class wears, for "usable by me" lists: what it can use (NS.canUse), but body armor only of its best
-- type (plate for a Paladin, not the cloth, leather and mail it could put on); cloaks, shields and weapons as canUse
local BODY = {cloth = 1, leather = 2, mail = 3, plate = 4}
function NS.wears(it, cls)
  if not NS.canUse(it, cls) then return false end
  local c = NS.classInfo(cls or NS.playerClass())
  if c and it and it.a and it.a >= BODY.cloth and it.a <= BODY.plate and it.s ~= "back" and c.best and c.best >= BODY.cloth
    and c.best <= BODY.plate and it.a ~= c.best then return false end
  return true
end
-- the off hand and ranged slots are named for what your class puts there
do
  local c = NS.classInfo()
  if c then
    SLOTBYKEY.oh.n = (c.shield and not c.dw) and "Shield" or "Off hand"
    SLOTBYKEY.relic.n = c.ranged[7] and "Libram" or c.ranged[8] and "Totem" or c.ranged[6] and "Idol" or "Ranged"
  end
end
-- what a goal ranks: items your class can use, outside raids and PvP; tank goals (and Custom with "best armor only")
-- take only the best armor your class wears; a class that carries a shield keeps its off hand for it when tanking or
-- healing, so its tank and healing goals skip two-handers, and its tank goals rank only shields in the off hand
local function eligible(it, g)
  if it.later then return false end
  if it.raid and not DB.cfg.rankRaid then return false end
  -- (2.9.73) PvP gear only when Settings says so (Rank PvP gear), and only your faction's
  if it.g == "PvP" then
    if not DB.cfg.rankPvp then return false end
    local f = NS.pvpFaction and NS.pvpFaction(it.n)
    local mine = UnitFactionGroup and UnitFactionGroup("player")
    if f and mine and f ~= mine then return false end
  end
  -- green and low-level gear is in the data but ranks only when Settings says so (random world-drop greens would crowd
  -- out everything you can farm)
  if it.nr and not DB.cfg.rankAll then return false end
  if not NS.canUse(it) then return false end
  local G = D.goals and D.goals[g]
  local role = (g == "avoid") and "tank" or (G and G.role)
  local bestOnly = role == "tank"
  if g == "custom" then bestOnly = DB.cfg.customPlate ~= false end
  local c = NS.classInfo()
  -- the one armor type: the goal's own ("armor" in goals.json), else the best your class wears (plate, or a Bear's leather)
  local armor = (G and G.armor) or (c and c.best)
  if armor and bestOnly and ARMORSLOT[it.s] and it.a and it.a ~= armor then return false end
  if c and c.shield and it.h == 4 and (role == "tank" or role == "heal") then return false end
  if c and c.shield and role == "tank" and it.s == "oh" and it.wt ~= 7 then return false end
  -- (2.9.42) a goal whose best hands are a two-hander (Retribution, a caster's staff) ranks only two-handers for the
  -- main hand and nothing for the off hand: every list, mark and Best follow
  if (it.s == "oh" or (it.s == "mh" and it.h ~= 4)) and not W.inTwo and W.twoHand(g) then return false end
  return true
end
-- the best 15 items for a slot type under a goal: {key, v, n}. Rebuilt when your hit, expertise or Defense change.
function W.top(g, slot)
  local b = W.caps() and W.base(slot) or nil
  local M = NS.statMult and NS.statMult() or nil
  W.mult = M
  local msig = M and string.format("%.2f%.2f%.2f%.2f%.2f%.2f", M.sr, M.ag, M.st, M["in"], M.sv, M.ar) or ""
  local sig = NS.playerClass() .. msig .. (DB.cfg.rankAll and "/all" or "") .. (DB.cfg.rankRaid and "/raid" or "") .. (DB.cfg.rankPvp and "/pvp" or "") .. "/l" .. (NS.learnStamp or 0) .. "/" .. (b and string.format("%.2f/%.2f/%.2f/%.2f/%d/%d", b.hit, b.shit, b.rhit or 0, b.ex, b.def, b.target) or "off")
  wcache[g] = wcache[g] or {}
  local c = wcache[g][slot]
  if c and c.sig == sig then return c.l end
  local l = {}
  for key, it in pairs(I) do
    if it.s == slot and eligible(it, g) then
      local v = W.score(it, g, b)
      if v > 0 then table.insert(l, {key = key, v = v, df = it.st and it.st.df or 0}) end
    end
  end
  table.sort(l, function(a, c2) if a.v ~= c2.v then return a.v > c2.v end; if a.df ~= c2.df then return a.df > c2.df end; return a.key < c2.key end)
  for i = #l, 16, -1 do l[i] = nil end
  for i, e in ipairs(l) do e.n = i end
  wcache[g][slot] = {sig = sig, l = l}
  return l
end
-- Each slot's best item for a goal, as the BiS list shows it: {slot key = {key, v}}. Ring 2 and trinket 2 are the best
-- that isn't ring 1 or trinket 1. The hands are whichever scores more: the best two-hander alone (out.twoHand, the off
-- hand left empty) or the best one-hander with the best off hand, where a class that dual wields can put a one-hander
-- (scored at its off-hand DPS weight) and only one copy of the main hand's weapon is assumed.
function W.bis(g)
  local out = {}
  for _, sl in ipairs(SLOTS) do
    if sl.k ~= "mh" and sl.k ~= "oh" then
      local tl = W.top(g, slotType(sl.k))
      local e = tl[1]
      if sl.k == "finger2" or sl.k == "trinket2" then
        local first = out[sl.k == "finger2" and "finger1" or "trinket1"]
        local fid = first and I[first.key].id
        e = nil
        for _, x in ipairs(tl) do if I[x.key].id ~= fid then e = x; break end end
      end
      out[sl.k] = e
    end
  end
  local b = W.caps() and W.base("mh") or nil
  local function best(slot, ok, off, skipId)
    local bk, bv
    for key, it in pairs(I) do
      if it.s == slot and (not ok or ok(it)) and it.id ~= skipId and eligible(it, g) then
        local v = W.score(it, g, b, off)
        if v > 0 and (not bv or v > bv or (v == bv and key < bk)) then bk, bv = key, v end
      end
    end
    return bk and {key = bk, v = bv} or nil
  end
  local two = best("mh", function(it) return it.h == 4 end)
  local one = best("mh", function(it) return it.h ~= 4 end)
  local oh = best("oh", nil, true)
  local c = NS.classInfo()
  if c and c.dw and one then
    local o2 = best("mh", function(it) return it.h == 1 end, true, I[one.key].id)
    if o2 and (not oh or o2.v > oh.v) then oh = o2 end
  end
  if two and two.v > (one and one.v or 0) + (oh and oh.v or 0) then
    out.mh, out.twoHand = two, true
  else
    out.mh, out.oh = one, oh
  end
  return out
end
-- (2.9.42) whether a goal's best hands are a two-hander alone (W.bis decides, with one-handers and off hands allowed);
-- kept until your class, stats, settings or the goal's weights change, and only worked out once a frame
function W.twoHand(g)
  if not g then return false end
  local c = W.twoCache[g]
  local now = GetTime and GetTime() or 0
  if c and c.at == now then return c.v end
  local b = W.caps() and W.base("mh") or nil
  local M = NS.statMult and NS.statMult() or nil
  local sig = NS.playerClass() .. (M and string.format("%.2f%.2f%.2f%.2f%.2f%.2f", M.sr, M.ag, M.st, M["in"], M.sv, M.ar) or "")
    .. (DB.cfg.rankAll and "/all" or "") .. (DB.cfg.rankRaid and "/raid" or "") .. (DB.cfg.rankPvp and "/pvp" or "") .. "/" .. (b and string.format("%.2f/%.2f/%.2f/%d", b.hit, b.shit, b.ex, b.def) or "off")
    .. "/" .. tostring(DB.cfg.customPlate)
  if c and c.sig == sig then c.at = now; return c.v end
  W.inTwo = true
  local ok, bis = pcall(W.bis, g)
  W.inTwo = false
  local v = ok and bis and bis.twoHand and true or false
  W.twoCache[g] = {sig = sig, v = v, at = now}
  return v
end
-- (3.13.0) how deep the item tooltip names ranks: 15, like Character's Top 15 and Gear Hunter
W.TIPN = 15
function W.rank(key, g)
  local it = I[key]
  if not it then return nil end
  for _, e in ipairs(W.top(g, it.s)) do if e.key == key then return e.n end end
end

-- Sharing: "LeonsAcademy:1:<goal>:<name>:st=1,hi=12,..." Pawn strings work too: ( Pawn: v1: "Name": Stamina=1, HitRating=1.2 )
-- Pawn's rating weights are per rating point; Forever's items carry hit, crit and the rest as percent, so they're scaled up
-- by the rating per 1% at level 60 (WoWSims Forever's numbers).
local PAWN = {
  strength = {"sr"}, agility = {"ag"}, stamina = {"st"}, intellect = {"in"}, spirit = {"sv"}, armor = {"ar"}, bonusarmor = {"ba"},
  ap = {"ap"}, attackpower = {"ap"}, spelldamage = {"sp"}, spellpower = {"sp"}, holyspelldamage = {"hd"}, holydamage = {"hd"},
  healing = {"hl"}, mp5 = {"mp"}, hp5 = {"h5"}, health = {"hp"}, blockvalue = {"bv"},
  defenserating = {"df"}, defense = {"df"}, hitrating = {"hi", 10}, hit = {"hi"}, critrating = {"cr", 14}, crit = {"cr"},
  expertiserating = {"ex", 10}, expertise = {"ex"}, expertisepoint = {"ex", 4}, dodgerating = {"dg", 12}, dodge = {"dg"}, parryrating = {"pa", 15}, parry = {"pa"},
  blockrating = {"bl", 5}, block = {"bl"}, blockchance = {"bl"},
  hasterating = {"hs", 10}, haste = {"hs"}, spellpenetration = {"spn"}, spellcrit = {"scr"}, spellcritrating = {"scr", 14},
  arcanespelldamage = {"ad"}, firespelldamage = {"fd"}, frostspelldamage = {"frd"}, naturespelldamage = {"nd"},
  shadowspelldamage = {"shd"}, arcanedamage = {"ad"}, firedamage = {"fd"}, frostdamage = {"frd"}, naturedamage = {"nd"},
  shadowdamage = {"shd"}, rap = {"rap"}, rangedattackpower = {"rap"}, feralap = {"fap"}, feralattackpower = {"fap"},
  dps = {"dps"}, meleedps = {"dps"}, mainhanddps = {"dps"}, offhanddps = {"odps"}, rangeddps = {"rdps"},
}
local function num(v) local x = math.floor(v * 1000 + 0.5) / 1000; return (x == math.floor(x)) and tostring(math.floor(x)) or tostring(x) end
function W.export(g)
  local w = W.get(g)
  local parts = {}
  for _, st in ipairs(W.STATS) do if w[st[1]] then table.insert(parts, st[1] .. "=" .. num(w[st[1]])) end end
  local name = (D.goals[g] and D.goals[g].name or g):gsub("[:,]", " ")
  return "LeonsAcademy:1:" .. g .. ":" .. name .. ":" .. table.concat(parts, ",")
end
-- returns weights, name (or nil, why) and a list of names it skipped
function W.parse(str)
  str = (str or ""):gsub("^%s+", ""):gsub("%s+$", "")
  local w, skipped, n = {}, {}, 0
  local g, name, body = str:match("^LeonsAcademy:%d+:([^:]*):([^:]*):(.*)$")
  if body then
    for k, v in body:gmatch("([%a%d]+)%s*=%s*(%-?[%d%.]+)") do
      if W.KNOWN[k] then w[k] = tonumber(v); n = n + 1 else table.insert(skipped, k) end
    end
    if n == 0 then return nil, "no weights in that string" end
    return w, name, skipped
  end
  local pname, pbody = str:match('Pawn:%s*v%d+:%s*"([^"]*)"%s*:(.*)')
  if pbody then
    for k, v in pbody:gmatch("([%a%d]+)%s*=%s*(%-?[%d%.]+)") do
      local m = PAWN[k:lower()]
      if m then w[m[1]] = (w[m[1]] or 0) + tonumber(v) * (m[2] or 1); n = n + 1 else table.insert(skipped, k) end
    end
    if n == 0 then return nil, "no stats Leon's Academy knows in that weights string" end
    return w, pname, skipped
  end
  return nil, "that isn't a weights string Leon's Academy can read"
end
-- (2.9.96) importing into a built-in goal (locked) makes your own copy of it with the string's weights, named after the
-- string; importing into one of your own sets replaces its weights. Returns ok, message and the goal it went into.
function W.import(g, str)
  local w, name, skipped = W.parse(str)
  if not w then return false, name end
  if g == "avoid" or not D.goals[g] then return false, "pick a goal to import into" end
  -- a string without past-cap values (Pawn has none): tank goals keep half the expertise weight from 6.5% to 14%
  if w.ex and w.ex2 == nil and D.goals[g] and D.goals[g].role == "tank" then w.ex2 = w.ex / 2 end
  local made
  if W.locked(g) then
    local nm = (name or ""):gsub("[|\n:]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    g = W.copyGoal(g, nm ~= "" and nm or ((D.goals[g].short or D.goals[g].name) .. " import"))
    made = true
  end
  W.setAll(g, w)
  local msg = string.format(made and "imported %s as your own set, from %s" or "%s weights now from %s", D.goals[g] and D.goals[g].name or g, (name and name ~= "") and ('"' .. name .. '"') or "your string")
  if skipped and #skipped > 0 then msg = msg .. " (skipped: " .. table.concat(skipped, ", ") .. ")" end
  return true, msg, g
end

-- ---------------------------------------------------------------- shared with UI.lua
NS.D, NS.I, NS.SLOTS, NS.SLOTBYKEY, NS.slotType = D, I, SLOTS, SLOTBYKEY, slotType
NS.LAB, NS.LABORDER, NS.PCT, NS.PRI, NS.SETBONUS = LAB, LABORDER, PCT, PRI, SETS
NS.DB = function() return DB end
NS.W = W
NS.f1, NS.now, NS.say = f1, now, say
-- short stat names for lists ("+9 Stamina"), from the weights list; "wd" is flat weapon damage from an enchant
NS.STATNAME = {wd = "weapon damage", mhs = "Attack speed %"}
for _, st in ipairs(W.STATS or {}) do NS.STATNAME[st[1]] = NS.STATNAME[st[1]] or st[2] end
NS.keyFromLink, NS.equippedKeys, NS.itemTotals, NS.liveStats = keyFromLink, equippedKeys, itemTotals, liveStats
-- the enchants that fit slot k (a slot key: head, finger1, mh...) for your class, on item key ik (the planned one):
-- two-hander only on a two-hander, shield enchants on a shield, off-hand ones on a held-in-off-hand item
function NS.enchantsFor(k, ik)
  local out, E = {}, D.enchants or {}
  local st = slotType(k)
  local it = ik and I[ik]
  local cls = NS.playerClass and NS.playerClass()
  for id, e in pairs(E) do
    local fits = false
    for _, x in ipairs(e.s or {}) do if x == st or x == k then fits = true end end
    if fits and e.c then
      local any = false
      for _, c in ipairs(e.c) do if c == cls then any = true end end
      fits = any
    end
    if fits and it then
      if e.h2 and it.h ~= 4 then fits = false end
      if e.sh and it.wt ~= 7 then fits = false end
      if e.ho and not (it.s == "oh" and (it.wt == 5 or it.wt == nil) and it.h == 3) then fits = false end
      if k == "oh" and not (e.sh or e.ho) and it.wt == 7 then fits = false end
    end
    if fits then table.insert(out, id) end
  end
  return out
end
NS.statDiff, NS.equipPlan, NS.openBox = statDiff, equipPlan, openBox
-- (2.9.97) Gear Hunter (Dungeons.lua) builds its list from what you want
NS.wanted = wanted
NS.findInBags = findInBags

-- ---------------------------------------------------------------- sim mode (Character's Sim toggle)
-- Sim on: your theory (DB.plan, so the Farm page too) follows a sim. The Best sim fills every slot with your goal's
-- BiS (NS.W.bis) and follows the goal when it changes. Picking an item yourself makes a custom sim (DB.sims, one list
-- for every class: {id, name, cls, gear, ench, spec, goal}), which keeps your picks and can be renamed.
-- cfg.simOn: on or off. cfg.simSet: the custom sim's id, nil for Best. cfg.simBestOf: the class and goal Best last filled.
NS.sim = {}
do
  local S = NS.sim
  local function copyInto(dst, src) for k in pairs(dst) do dst[k] = nil end; for k, v in pairs(src or {}) do dst[k] = v end end
  local function cp(t) local o = {}; for k, v in pairs(t or {}) do o[k] = v end; return o end
  function S.on() return DB and DB.cfg.simOn == true end
  -- your class's custom sims; with spec (a tree's index), only those made under that spec (and any made before sims
  -- kept their spec)
  function S.list(spec)
    DB.sims = DB.sims or {}
    local out, cls = {}, NS.playerClass()
    for _, r in ipairs(DB.sims) do
      if not r.char and (r.cls or cls) == cls and (not spec or not r.spec or r.spec == spec) then table.insert(out, r) end
    end
    return out
  end
  -- (2.9.22) saved characters: a sim you saved with Save on Character's Characters row, any class (yours too). Each
  -- keeps its class, spec, goal, items, enchants and, for your own class, the talent spec picked on Talents. Using one
  -- makes it the sim in use, so what you change while it's on is kept in it, like a custom sim.
  function S.chars()
    local out = {}
    for _, r in ipairs(DB.sims or {}) do if r.char then table.insert(out, r) end end
    return out
  end
  -- Sim on, the class row picks the class you sim: yours or any other (each class keeps its own theory); Best fills it
  function S.useClass(cls)
    if not S.on() and cls ~= NS.realClass() then return false end
    DB.cfg.simSet, DB.cfg.simBestOf = nil, nil
    NS.setPlanClass(cls)
    refreshAll()
    return true
  end
  -- the spec a new sim is filed under: the one you picked, else the one Auto reads
  local function specNow()
    local cls = NS.playerClass()
    local pick = DB.cfg.spec and DB.cfg.spec[cls]
    if pick then return pick end
    local ok, sp = pcall(NS.spec)
    return ok and sp and sp.index or nil
  end
  S.specNow = specNow
  function S.byId(id) for _, r in ipairs(DB.sims or {}) do if r.id == id then return r end end end
  -- the custom sim in use (nil: Best, or sim off)
  function S.active()
    if not S.on() or not DB.cfg.simSet then return nil end
    local r = S.byId(DB.cfg.simSet)
    if r and (r.cls or NS.playerClass()) == NS.playerClass() then return r end
  end
  function S.goalName(g) local G = D.goals and D.goals[g]; return (G and (G.short or G.name)) or (g == "avoid" and "Avoid") or tostring(g) end
  function S.name()
    local r = S.active()
    if r then return r.name end
    return "Best for " .. S.goalName(W.current())
  end
  -- Best: each slot's BiS for the goal (the off hand empties for a two-hander); returns how many slots it filled
  function S.fillBest()
    local g = W.current()
    local bis = W.bis(g)
    local n = 0
    for _, sl in ipairs(SLOTS) do
      local e = bis[sl.k]
      if e then DB.plan[sl.k] = e.key; n = n + 1 elseif sl.k == "oh" and bis.twoHand then DB.plan.oh = nil end
    end
    DB.cfg.simBestOf = NS.playerClass() .. "/" .. tostring(g)
    return n
  end
  -- (2.9.29) your own theory, before Sim replaces it with Best: kept as a profile under your character (a saved
  -- character, on Character's Characters row), unless it's empty or already kept in a sim or profile
  local function same(a, b)
    for k, v in pairs(a or {}) do if (b or {})[k] ~= v then return false end end
    for k, v in pairs(b or {}) do if (a or {})[k] ~= v then return false end end
    return true
  end
  -- (2.9.33) a profile's name: your own class's profiles are named after your character ("Armageddon 2"), another
  -- class's after the class ("Mage 1"); the first free number
  function S.profileName(cls)
    cls = cls or NS.playerClass()
    local base = (cls == NS.realClass()) and ((UnitName and UnitName("player")) or "Me") or (NS.CLASSLABEL[cls] or cls)
    local taken = {}
    for _, r in ipairs(DB.sims or {}) do taken[r.name] = true end
    local n = 1
    while taken[base .. " " .. n] do n = n + 1 end
    return (base .. " " .. n):sub(1, 24)
  end
  -- your theory on screen kept as a profile (a saved character), Sim on or off; not put in use
  function S.saveProfile(name)
    local cls = NS.playerClass()
    DB.sims = DB.sims or {}
    DB.cfg.simSeq = (DB.cfg.simSeq or 0) + 1
    local r = {id = "sim" .. DB.cfg.simSeq, name = name or S.profileName(cls), cls = cls, gear = cp(DB.plan), ench = cp(DB.ench),
      spec = DB.cfg.spec and DB.cfg.spec[cls] or nil, goal = W.current(), char = true, auto = false}
    if cls == NS.realClass() then r.talents = DB.cfg.specSel end
    table.insert(DB.sims, r)
    refreshAll()
    return r
  end
  function S.keepTheory()
    if S.on() or not next(DB.plan or {}) then return nil end
    -- what Sim left in your theory when it stopped isn't your own: keep only a theory you changed since
    if DB.cfg.simLeft and same(DB.cfg.simLeft.gear, DB.plan) and same(DB.cfg.simLeft.ench, DB.ench) then return nil end
    for _, r in ipairs(DB.sims or {}) do if same(r.gear, DB.plan) and same(r.ench, DB.ench) then return nil end end
    local cls = NS.playerClass()
    local name = S.profileName(cls)
    DB.sims = DB.sims or {}
    DB.cfg.simSeq = (DB.cfg.simSeq or 0) + 1
    local r = {id = "sim" .. DB.cfg.simSeq, name = name:sub(1, 24), cls = cls, gear = cp(DB.plan), ench = cp(DB.ench),
      spec = DB.cfg.spec and DB.cfg.spec[cls] or nil, goal = W.current(), char = true, auto = false}
    if cls == NS.realClass() then r.talents = DB.cfg.specSel end
    table.insert(DB.sims, r)
    return r
  end
  function S.start(quiet)
    local kept = S.keepTheory()
    if kept and not quiet then say("kept your own theory as " .. kept.name .. " on the Profiles page, before Sim fills Best.") end
    DB.cfg.simOn, DB.cfg.simSet = true, nil
    local n = S.fillBest()
    if not quiet then say(string.format("Sim on: your theory is the best gear for %s (%d slots). Gear Hunter follows it.", S.goalName(W.current()), n)) end
    refreshAll()
  end
  function S.stop()
    DB.cfg.simOn = false
    DB.cfg.simLeft = {gear = cp(DB.plan), ench = cp(DB.ench)}
    -- other classes are for simming: Sim off, you're back on your own class (2.9.22)
    local back = NS.playerClass() ~= NS.realClass()
    if back then NS.setPlanClass(NS.realClass()) end
    say("Sim off: your theory keeps the last sim's gear." .. (back and " Back to your own class." or ""))
    refreshAll()
  end
  function S.toggle() if S.on() then S.stop() else S.start() end end
  -- Best follows your goal and class: fill again when either changed (called as the Character page draws)
  function S.tick()
    -- a saved character in use follows the spec, goal and talent spec you pick while it's on
    local a = S.active()
    if a and a.char then
      a.spec, a.goal = DB.cfg.spec and DB.cfg.spec[NS.playerClass()] or nil, W.current()
      if a.cls == NS.realClass() then a.talents = DB.cfg.specSel end
    end
    -- (2.9.41) a custom sim belongs to the spec and weights it was made for: change either while it's on (Ret after
    -- a Prot sim) and Best fills for the new ones; the custom sim waits in that spec's Custom list. Any class, spec
    -- and goal; saved characters follow your picks instead (above).
    if a and not a.char then
      local sp, g = specNow(), W.current()
      if (a.spec and sp and a.spec ~= sp) or (a.goal and g and a.goal ~= g) then
        DB.cfg.simSet, DB.cfg.simBestOf = nil, nil
        say("simming Best for " .. S.goalName(g) .. ": " .. a.name .. " was made for other weights, and waits in its spec's Custom list.")
      end
    end
    if S.on() and not S.active() then
      DB.cfg.simSet = nil
      local sig = NS.playerClass() .. "/" .. tostring(W.current())
      if DB.cfg.simBestOf ~= sig then S.fillBest(); return true end
    end
  end
  -- a custom sim keeps what's in your theory now (items and enchants). Changing Best (an item, an enchant, a set
  -- planned in) makes a new custom sim under your spec, so Best stays Best and your change is kept
  -- (2.9.29) a custom sim nobody named (made when you changed Best). Renaming one keeps it.
  function S.unnamed(r) return r and not r.char and (r.auto or (r.auto == nil and tostring(r.name):match("^Custom %d+$") ~= nil)) end
  function S.touch()
    local r = S.active()
    if r then r.gear, r.ench = cp(DB.plan), cp(DB.ench); return r, false end
    if S.on() then
      -- reuse this spec's newest unnamed custom sim instead of piling up Custom 1, Custom 2...: your change to Best
      -- replaces what was in it. Rename a sim to keep it.
      local list, reuse = S.list(specNow()), nil
      for i = #list, 1, -1 do if S.unnamed(list[i]) then reuse = list[i]; break end end
      if reuse then
        reuse.gear, reuse.ench, reuse.goal = cp(DB.plan), cp(DB.ench), W.current()
        DB.cfg.simSet = reuse.id
        say("you changed Best: your theory is now " .. reuse.name .. ", which held your last change. Rename it to keep it.")
        return reuse, false
      end
      r = S.new()
      r.auto = true
      say("you changed Best, so your theory is now " .. r.name .. ": it keeps your changes. Rename it to keep it; your next change to Best replaces it.")
      return r, true
    end
  end
  -- delete this spec's unnamed custom sims (all = every custom sim of this spec, named or not; saved characters stay)
  function S.clear(all)
    local spec, n = specNow(), 0
    DB.sims = DB.sims or {}
    local keep = {}
    for _, r in ipairs(DB.sims) do
      local mineNow = not r.char and (r.cls or NS.playerClass()) == NS.playerClass() and (not spec or not r.spec or r.spec == spec)
      if mineNow and (all or S.unnamed(r)) then
        n = n + 1
        if DB.cfg.simSet == r.id then DB.cfg.simSet, DB.cfg.simBestOf = nil, nil end
      else table.insert(keep, r) end
    end
    DB.sims = keep
    say(n == 0 and "no custom sims to delete." or string.format("deleted %d custom sim%s.", n, n == 1 and "" or "s"))
    refreshAll()
    return n
  end
  function S.new(name)
    DB.sims = DB.sims or {}
    DB.cfg.simSeq = (DB.cfg.simSeq or 0) + 1
    local spec = specNow()
    local r = {id = "sim" .. DB.cfg.simSeq, name = name or ("Custom " .. DB.cfg.simSeq), cls = NS.playerClass(),
      gear = cp(DB.plan), ench = cp(DB.ench), spec = spec, goal = W.current()}
    table.insert(DB.sims, r)
    DB.cfg.simOn, DB.cfg.simSet = true, r.id
    return r
  end
  -- Save: the sim on screen becomes a saved character (named "Mage 1" and so on until you rename it), and stays in use
  function S.saveChar(name)
    if not S.on() then return nil end
    DB.cfg.charSeq = (DB.cfg.charSeq or 0) + 1
    local cls = NS.playerClass()
    local r = S.new(name or S.profileName(cls))
    r.char = true
    r.spec = DB.cfg.spec and DB.cfg.spec[cls] or nil
    if cls == NS.realClass() then r.talents = DB.cfg.specSel end
    say("saved " .. r.name .. " as a character: a " .. (NS.CLASSLABEL[cls] or cls) .. " with this theory, spec and goal. Right-click it to rename it.")
    refreshAll()
    return r
  end
  -- use a saved character: its class, then (your own class) its talent spec, then its items, spec and goal
  function S.useChar(id)
    local r = S.byId(id)
    if not r or not r.char then return end
    if r.cls ~= NS.playerClass() then NS.setPlanClass(r.cls) end
    if r.talents and r.cls == NS.realClass() and DB.cfg.specSel ~= r.talents and NS.selectSpec and NS.specById and NS.specById(r.talents) then
      NS.selectSpec(r.talents)
    end
    S.use(id)
  end
  -- you picked an item for a slot: into the custom sim in use, or a new one (sim turns on)
  function S.pick(slot, key)
    local r = S.active()
    local made = false
    DB.plan[slot] = key
    -- (2.9.42) both hands, as the game does it: a two-hander empties the off hand, an off hand a two-hander
    local it = I[key]
    if slot == "mh" and it and it.h == 4 then DB.plan.oh, DB.ench.oh = nil, nil end
    local mh = DB.plan.mh and I[DB.plan.mh]
    if slot == "oh" and mh and mh.h == 4 then DB.plan.mh, DB.ench.mh = nil, nil end
    if r then S.touch() else r = S.new(); made = true end
    return r, made
  end
  -- use a custom sim: its items and enchants become your theory, and its goal (and spec, if you picked one) show
  function S.use(id)
    local r = S.byId(id)
    if not r then return end
    DB.cfg.simOn, DB.cfg.simSet = true, r.id
    copyInto(DB.plan, r.gear); copyInto(DB.ench, r.ench)
    -- its spec shows (left alone when Auto already reads it, so Auto stays on)
    if r.spec and r.spec ~= specNow() then DB.cfg.spec = DB.cfg.spec or {}; DB.cfg.spec[NS.playerClass()] = r.spec end
    -- a saved character saved on Auto goes back to Auto
    if r.char and not r.spec and DB.cfg.spec then DB.cfg.spec[NS.playerClass()] = nil end
    if r.goal then W.pick(r.goal) end
    say("simming " .. r.name .. ".")
    refreshAll()
  end
  function S.rename(id, name)
    local r = S.byId(id)
    name = (name or ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("[|\n]", "")
    if not r or name == "" then return false, "a sim needs a name." end
    r.name = name:sub(1, 24)
    r.auto = false
    refreshAll()
    return true, "renamed to " .. r.name .. "."
  end
  function S.askRename(id)
    local r = S.byId(id)
    if not r then return end
    openBox("paste", "Leon's Academy: rename " .. r.name, "Type the sim's new name.", r.name, function(t) return S.rename(id, t) end, "Save")
  end
  -- a copy, beside the original (not put in use)
  function S.copy(id)
    local r = S.byId(id)
    if not r then return end
    DB.sims = DB.sims or {}
    DB.cfg.simSeq = (DB.cfg.simSeq or 0) + 1
    local c = {id = "sim" .. DB.cfg.simSeq, name = (r.name .. " copy"):sub(1, 24), cls = r.cls, gear = cp(r.gear), ench = cp(r.ench),
      spec = r.spec, goal = r.goal, char = r.char, talents = r.talents and cp(r.talents)}
    table.insert(DB.sims, c)
    say("copied " .. r.name .. " to " .. c.name .. ".")
    refreshAll()
    return c
  end
  -- a set as one line: LeonsAcademySet:1:name:CLASS:spec:goal:slot=item/enchant,... (anyone with the addon can import it)
  function S.export(id)
    local r = S.byId(id)
    if not r then return "" end
    local parts = {}
    for _, sl in ipairs(SLOTS) do
      local k, e = r.gear and r.gear[sl.k], r.ench and r.ench[sl.k]
      if k or e then table.insert(parts, sl.k .. "=" .. tostring(k or "") .. (e and ("/" .. tostring(e)) or "")) end
    end
    local function clean(v) return (tostring(v or ""):gsub("[:,|\n]", " ")) end
    return "LeonsAcademySet:1:" .. clean(r.name) .. ":" .. clean(r.cls) .. ":" .. clean(r.spec) .. ":" .. clean(r.goal) .. ":" .. table.concat(parts, ",")
  end
  -- import a set string as a new custom sim; returns the record (or nil, why) and a message
  function S.import(str)
    str = (str or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local name, cls, spec, goal, body = str:match("^LeonsAcademySet:%d+:([^:]*):([^:]*):([^:]*):([^:]*):(.*)$")
    if not body then return nil, "that isn't a Leon's Academy gear set string." end
    local gear, ench, n, skipped = {}, {}, 0, 0
    for sk, v in body:gmatch("([%w]+)=([^,]*)") do
      local k, e = v:match("^([^/]*)/?(.*)$")
      if SLOTBYKEY[sk] then
        if k ~= "" then if I[k] then gear[sk] = k; n = n + 1 else skipped = skipped + 1 end end
        if e ~= "" then ench[sk] = tonumber(e) or e end
      end
    end
    if n == 0 then return nil, "no items Leon's Academy knows in that string." end
    DB.sims = DB.sims or {}
    DB.cfg.simSeq = (DB.cfg.simSeq or 0) + 1
    name = (name or ""):gsub("^%s+", ""):gsub("%s+$", "")
    local r = {id = "sim" .. DB.cfg.simSeq, name = (name ~= "" and name or ("Custom " .. DB.cfg.simSeq)):sub(1, 24),
      cls = (cls ~= "" and cls:upper()) or NS.playerClass(), gear = gear, ench = ench, spec = tonumber(spec), goal = goal ~= "" and goal or nil}
    table.insert(DB.sims, r)
    refreshAll()
    local msg = string.format("imported %s (%d items%s).", r.name, n, skipped > 0 and string.format(", %d skipped: not in the item list", skipped) or "")
    return r, msg
  end
  -- (2.9.61) the Profiles page: the same line as a gear set, and an import there is a profile (a character)
  S.exportText = S.export
  function S.importText(text)
    local r, msg = S.import(text)
    if not r then return false, msg end
    r.char, r.auto = true, false
    refreshAll()
    return true, msg
  end
  function S.delete(id)
    DB.sims = DB.sims or {}
    for i = #DB.sims, 1, -1 do
      if DB.sims[i].id == id then say(DB.sims[i].name .. " deleted."); table.remove(DB.sims, i) end
    end
    -- the sim in use is gone: back to Best (fills again on the next draw)
    if DB.cfg.simSet == id then DB.cfg.simSet, DB.cfg.simBestOf = nil, nil end
    refreshAll()
  end
end
NS.refreshPanel, NS.refreshAll, NS.issecret = refreshPanel, refreshAll, issecret

-- ---------------------------------------------------------------- events
local ev = CreateFrame("Frame")
-- pcall: some clients don't have every event, and an unknown one is an error
for _, e in ipairs({"ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_EQUIPMENT_CHANGED", "UNIT_INVENTORY_CHANGED", "UNIT_STATS",
    "UNIT_MAXHEALTH", "BAG_UPDATE_DELAYED", "BANKFRAME_OPENED", "BANKFRAME_CLOSED",
    "UNIT_AURA", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED", "TRAIT_CONFIG_UPDATED", "PLAYER_TALENT_UPDATE", "CHARACTER_POINTS_CHANGED",
    "EQUIPMENT_SETS_CHANGED", "EQUIPMENT_SWAP_FINISHED", "ACTIVE_TALENT_GROUP_CHANGED", "PLAYER_SPECIALIZATION_CHANGED"}) do
  pcall(ev.RegisterEvent, ev, e)
end
local pending = false
local function soon()
  if pending then return end
  pending = true
  C_Timer.After(0.3, function() pending = false; refreshAll() end)
end
ev:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, a5)
  if event == "ADDON_LOADED" and a1 == ADDON then
    initDB()
    W.loadCopies()
  elseif event == "PLAYER_LOGIN" then
    if not DB then initDB(); W.loadCopies() end
    if DB.cfg.pos then
      panel:ClearAllPoints()
      panel:SetPoint(DB.cfg.pos[1], UIParent, DB.cfg.pos[2], DB.cfg.pos[3], DB.cfg.pos[4])
    end
    -- (2.9.22) other classes are for simming: logging in with Sim off puts you back on your own class
    if not DB.cfg.simOn and DB.cfg.planClass then pcall(NS.setPlanClass, NS.realClass()) end
    -- (2.9.57) logging in counts as coming to your spec: it starts on its preferred weights
    DB.cfg.lastSpecKey = nil
    pcall(hookTooltips)
    scanOwned(false)
    if NS.buildUI and NS.buildUI() then
      pcall(NS.ui.minimap)
      if DB.cfg.firstOpen then DB.cfg.firstOpen = nil; NS.ui.open("loadout") end
    end
    if NS.Live and NS.Live.cacheSets then pcall(NS.Live.cacheSets, false) end
    say("loaded. /lab opens Leon's Academy (or click the shield on your minimap).")
    refreshPanel()
  elseif event == "BAG_UPDATE_DELAYED" then
    if scanOwned(true) > 0 then refreshFarm() end
    if NS.Live and NS.Live.cacheSets then pcall(NS.Live.cacheSets, bankOpen) end
  elseif event == "BANKFRAME_OPENED" then
    bankOpen = true
    scanOwned(true)
    -- (2.9.53) keep every set piece's link that's in the bank, a moment after it opens
    if NS.Live and NS.Live.cacheSets then
      C_Timer.After(0.3, function()
        local ok, n = pcall(NS.Live.cacheSets, true)
        if ok and n and n > 0 then soon() end
      end)
    end
  elseif event == "BANKFRAME_CLOSED" then
    bankOpen = false
  elseif event == "UNIT_INVENTORY_CHANGED" or event == "UNIT_STATS" or event == "UNIT_MAXHEALTH" or event == "UNIT_AURA" then
    if a1 == "player" then soon() end
  elseif event == "TRAIT_CONFIG_UPDATED" or event == "PLAYER_TALENT_UPDATE" or event == "CHARACTER_POINTS_CHANGED"
      or event == "ACTIVE_TALENT_GROUP_CHANGED" or event == "PLAYER_SPECIALIZATION_CHANGED" then
    NS.talentsDirty = true
    soon()
  elseif event == "PLAYER_EQUIPMENT_CHANGED" or event == "EQUIPMENT_SETS_CHANGED" or event == "EQUIPMENT_SWAP_FINISHED" then
    -- (2.9.53) a piece just put on or saved in a set: keep its link
    if NS.Live and NS.Live.cacheSets then pcall(NS.Live.cacheSets, bankOpen) end
    soon()
  else
    soon()
  end
end)

-- ---------------------------------------------------------------- slash commands
SLASH_BULWARK1, SLASH_BULWARK2, SLASH_BULWARK3 = "/lab", "/blw", "/bulwark"
local slash
SlashCmdList.BULWARK = function(msg)
  local ok, err = pcall(slash, msg)
  if not ok then report("/lab", err) end
end
slash = function(msg)
  if not DB then initDB() end
  local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
  if cmd == "" or cmd == "show" or cmd == "open" then
    if NS.ui then NS.ui.toggle() else say(RED .. "the window didn't build: " .. tostring(NS.uiError) .. "|r") end
  elseif cmd == "mini" or cmd == "panel" then
    DB.cfg.panel = not DB.cfg.panel
    refreshPanel()
    say(DB.cfg.panel and "small Defense panel shown (drag to move)." or "small Defense panel hidden.")
  elseif cmd == "check" or cmd == "accuracy" then
    local txt = NS.Live.report()
    openBox("text", "Leon's Academy: accuracy check", "Leon's Academy's item data against the game's, for what you're wearing. Ctrl+C to copy.", txt)
  elseif cmd == "stats" or cmd == "sheet" then
    if NS.ui then NS.ui.sheet() end
  elseif cmd == "suggest" or cmd == "gear" or cmd == "sync" or cmd == "loadout" then
    if NS.ui then NS.ui.open(cmd) end
  elseif cmd == "reset" then
    DB.cfg.pos, DB.cfg.winpos = nil, nil
    panel:ClearAllPoints(); panel:SetPoint("CENTER", UIParent, "CENTER", 0, 160)
    if NS.ui then NS.ui.open() end
    refreshPanel(); say("window and panel moved back to the middle of the screen.")
  elseif cmd == "talents" or cmd == "talent" then
    if NS.ui then NS.ui.open("talents") end
  elseif cmd == "spec" then
    local cfg = DB.cfg
    cfg.spec = cfg.spec or {}
    local cls = NS.playerClass()
    if arg == "auto" or arg == "" then cfg.spec[cls] = nil else cfg.spec[cls] = tonumber(arg) end
    refreshAll()
    if NS.spec then local sp = NS.spec(); say("spec: " .. sp.name .. (sp.auto and " (from your talent points)" or " (picked)") .. ".") end
  elseif cmd == "settings" or cmd == "options" then
    if NS.ui then NS.ui.open("settings") end
  elseif cmd == "weights" or cmd == "ep" then
    if NS.ui then NS.ui.open("weights") end
  elseif cmd == "sims" or cmd == "wowsims" then
    if NS.ui then NS.ui.open("sims") end
  elseif cmd == "hunt" or cmd == "hunter" or cmd == "farm" or cmd == "runs" then
    if NS.ui then NS.ui.open("runs") end
  elseif cmd == "dungeons" or cmd == "dungeon" or cmd == "loot" then
    if NS.ui then NS.ui.open("dungeons") end
  elseif cmd == "guide" or cmd == "features" then
    if NS.guide then NS.guide.toggle() end
  elseif cmd == "news" or cmd == "whatsnew" then
    if not (NS.extras and NS.extras.showNews(true)) then say("no news in this build.") end
  elseif cmd == "measured" then
    if arg == "reset" and NS.extras then NS.extras.resetMeasured(); say("measured swings cleared.") ; refreshAll()
    else local m = NS.extras and NS.extras.measuredShares and NS.extras.measuredShares(); say(m and string.format("%d swings at you: miss %.1f%%, dodge %.1f%%, parry %.1f%%, block %.1f%%, crit %.1f%%, crush %.1f%%.", m.n, m.miss, m.dodge, m.parry, m.block, m.crit, m.crush) or "no swings counted yet.") end
  elseif cmd == "set" then
    -- /lab set <name>: equip one of My sets (Gear page)
    local want = arg:lower()
    for _, st in ipairs(DB.mysets or {}) do
      if st.name:lower() == want or (want ~= "" and st.name:lower():find(want, 1, true)) then NS.equipMap(st.items, st.name); return end
    end
    say("no set of yours called \"" .. arg .. "\".")
  elseif cmd == "equip" then
    equipPlan()
  elseif cmd == "boss" and (arg == "62" or arg == "63") then
    DB.cfg.boss = tonumber(arg)
    say("Defense target set for level " .. arg .. " bosses (" .. (arg == "63" and "440" or "435") .. ").")
    refreshPanel()
  elseif cmd == "precision" and tonumber(arg) then
    DB.cfg.prec = tonumber(arg)
    say("Precision set to " .. arg .. "% hit.")
    refreshPanel()
  elseif cmd == "key" or cmd == "ctrlc" then
    -- (2.9.86) what Ctrl+C does now
    if NS.ui and NS.ui.keyState then
      if InCombatLockdown and not InCombatLockdown() then NS.ui.bindKey(true) end
      local now2, saved, on, taken = NS.ui.keyState()
      say(string.format("Ctrl+C: %s.%s", (now2 == "CLICK LeonsAcademyToggleButton:LeftButton") and "opens Leon's Academy" or ("does \"" .. tostring(now2) .. "\"" .. (on and "" or ", not ours")),
        taken and (" Your key bindings have it as " .. taken .. ", so it's left alone.") or (DB.cfg.ctrlC == false and " Turned off in Settings, General." or "")))
    end
  elseif cmd == "tracker" then
    -- (2.9.78) the dungeon tracker window: back on, shown again if you hid it here
    if NS.runs then DB.cfg.runTracker = nil; NS.runs.hidden = nil; pcall(NS.runs.draw)
      say(NS.runs.inside and "dungeon tracker shown." or "dungeon tracker on: it shows in dungeons and raids. History: /lab history.") end
  elseif cmd == "gt" or cmd == "goldtracker" or cmd == "gtrack" then
    -- (2.13.0) the gold tracker (Extras.lua): show or hide, new session, pause, loot alerts
    if NS.extras and NS.extras.gtrack then NS.extras.gtrack.slash(arg) end
  elseif cmd == "keys" or cmd == "binds" or cmd == "keybinds" or cmd == "bindings" then
    -- (2.13.0) the default keys for the gold and dungeon trackers
    if NS.extras and NS.extras.gtrack then NS.extras.gtrack.keysSlash(arg) end
  elseif cmd == "tips" then
    DB.cfg.tips = not DB.cfg.tips
    say("item tooltips " .. (DB.cfg.tips and "on." or "off."))
  elseif cmd ~= "" and NS.ui and NS.ui.has and NS.ui.has(cmd) then
    NS.ui.open(cmd)
  else
    say("commands:")
    say("/lab  open or close the window")
    say("/lab talents, profiles, weights, hunt, dungeons, raids, sims, settings  open that page; /lab stats opens the stat sheet")
    say("/lab enchants, arcanums, professions  open Enchanting, Librams and Arcanums, Professions; /lab gear opens Character")
    say("/lab spec auto|1|2|3  your spec (1-3 = your class's trees, left to right)")
    say("/lab mini  show or hide the small Defense panel; /lab reset recentres both")
    say("/lab equip  put on your plan's gear from your bags; /lab check  the accuracy check")
    say("/lab guide  the feature guide; /lab news  what's new")
    say("/lab gold  your gold; /lab gt  the gold tracker (start, reset, pause, alert 2); /lab history  dungeon runs; /lab tracker  show the dungeon tracker")
    say("/lab keys  the trackers' keys (Alt+Shift+G gold, Alt+Shift+D dungeon); change them in Key Bindings, under Leon's Academy")
    say("/lab boss 62 or 63, /lab precision 0-3, /lab tips")
    say("/blw and /bulwark still work.")
  end
end
end -- main

local ok, err = xpcall(main, function(e) return tostring(e) .. (debugstack and ("\n" .. debugstack(2, 3, 0)) or "") end)
if not ok then
  LOADERR = err
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_LOGIN")
  f:SetScript("OnEvent", function() print(PINKC .. "Leon's Academy|r failed to load: " .. tostring(err)) end)
end
