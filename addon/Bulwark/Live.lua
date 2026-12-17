-- Bulwark: live numbers from the game.
-- Every stat here comes from the game's own API at the moment you look. On this client some values can be
-- hidden from addons in combat ("secret values"): a hidden value keeps the last one we could read.
-- Item stats come from the game too (GetItemStats, then the item's own tooltip lines for anything it leaves out),
-- so the tooltip comparison works for any item, and Bulwark's database can be checked against the game.
local ADDON, NS = ...
NS = NS or {}
local Live = {}
NS.Live = Live
-- a dual-wielder's white swings miss this much more (percent): WoWSims Forever, sim/core/spell_outcome.go
NS.DW_PENALTY = 19

local issecret = issecretvalue or function() return false end
Live.issecret = issecret

-- call f; nil when it's missing, errors or hands back a hidden value
local function check(ok, ...)
  if not ok then return nil end
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    if v ~= nil and issecret(v) then return nil end
  end
  return ...
end
local function V(f, ...)
  if type(f) ~= "function" then return nil end
  return check(pcall(f, ...))
end
Live.V = V

-- ---------------------------------------------------------------- your character
local last = {}
local function crBonus(name)
  local cr = _G[name]
  if not cr then return nil end
  return V(GetCombatRatingBonus, cr)
end

-- how many of an item you have: in your bags (and worn), or with the bank counted too
local function itemCount(id, bank)
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  return V(f, id, bank) or 0
end
-- where one of a set's pieces is now: "worn" (in that slot), "bags" (on you, so it can go on), "bank" or "missing"
function Live.where(id, inv)
  if inv and V(GetInventoryItemID, "player", inv) == id then return "worn" end
  local onYou = itemCount(id)
  if onYou > 0 then return "bags" end
  -- worn in another slot (a ring on the other finger) still counts as on you
  for s = 1, 19 do if V(GetInventoryItemID, "player", s) == id then return "bags" end end
  if itemCount(id, true) > onYou then return "bank" end
  return "missing"
end
-- A set's items by inventory slot, as Leon's Academy last saw them whole (2.9.19). The Equipment Manager can drop a
-- piece from a set when the piece isn't on you (in the bank, say), so the set no longer holds what you saved. Leon's
-- Academy keeps its own copy of each set (DB.setItems, by set name): a slot the game still lists is taken from the
-- game (a re-saved set changes here), and a slot the game left empty keeps the saved piece unless that piece is on you
-- (then you took it out of the set yourself). Returns the items and how many came from the saved copy.
-- (2.9.36) the full item link of a set's piece (id) in slot inv: worn there, else in your bags or bank (the bank only
-- while it's open), else the last link seen for it. The Equipment Manager gives bare item ids, and a random-suffix item
-- ("Emerald Helm of Holy Wrath") is only known by its full link, so each link found is kept (DB.setLinks, by set name).
-- (2.9.53) keep every set piece's link while it's within reach: one look at your gear, bags and (when it's open) bank,
-- then each Equipment Manager set's pieces found there are kept, so a random-suffix piece in the bank (Emerald Helm of
-- Holy Wrath) shows anywhere after one bank visit. Core calls it at login, on opening the bank and when gear, bags or
-- sets change. Returns how many pieces it found.
function Live.cacheSets(bankOpen)
  local DB, E = NS.DB and NS.DB(), C_EquipmentSet
  if not (DB and E and E.GetEquipmentSetIDs and E.GetItemIDs) then return 0 end
  local function idOf(l) return l and tonumber(l:match("item:(%d+)")) end
  local seen = {}
  for inv = 1, 19 do
    local l = V(GetInventoryItemLink, "player", inv)
    local id = idOf(l)
    if id then seen[id] = seen[id] or l end
  end
  local CC = C_Container
  local nSlots = (CC and CC.GetContainerNumSlots) or GetContainerNumSlots
  local getLink = (CC and CC.GetContainerItemLink) or GetContainerItemLink
  local bags = {0, 1, 2, 3, 4}
  if bankOpen or (BankFrame and BankFrame.IsShown and BankFrame:IsShown()) then
    table.insert(bags, -1)
    for b = 5, 5 + (NUM_BANKBAGSLOTS or 7) do table.insert(bags, b) end
  end
  if nSlots and getLink then
    for _, bag in ipairs(bags) do
      for slot = 1, (nSlots(bag) or 0) do
        local l = getLink(bag, slot)
        local id = idOf(l)
        if id then seen[id] = seen[id] or l end
      end
    end
  end
  DB.setLinks = DB.setLinks or {}
  local n = 0
  for _, sid in ipairs(E.GetEquipmentSetIDs() or {}) do
    local name = E.GetEquipmentSetInfo and E.GetEquipmentSetInfo(sid)
    local ids = name and E.GetItemIDs(sid)
    if type(ids) == "table" then
      local keep = DB.setLinks[name] or {}
      DB.setLinks[name] = keep
      for inv, id in pairs(ids) do
        if type(id) == "number" and id > 0 and seen[id] then keep[inv] = seen[id]; n = n + 1 end
      end
    end
  end
  return n
end
function Live.setLink(setName, id, inv)
  local DB = NS.DB and NS.DB()
  if not (DB and id) then return nil end
  DB.setLinks = DB.setLinks or {}
  local keep = DB.setLinks[setName] or {}
  DB.setLinks[setName] = keep
  local function idOf(l) return l and tonumber(l:match("item:(%d+)")) end
  local link
  if inv and V(GetInventoryItemID, "player", inv) == id then link = V(GetInventoryItemLink, "player", inv) end
  if not link then
    local CC = C_Container
    local nSlots = (CC and CC.GetContainerNumSlots) or GetContainerNumSlots
    local getLink = (CC and CC.GetContainerItemLink) or GetContainerItemLink
    local bags = {0, 1, 2, 3, 4}
    if BankFrame and BankFrame.IsShown and BankFrame:IsShown() then
      table.insert(bags, -1)
      for b = 5, 5 + (NUM_BANKBAGSLOTS or 7) do table.insert(bags, b) end
    end
    if nSlots and getLink then
      for _, bag in ipairs(bags) do
        for slot = 1, (nSlots(bag) or 0) do
          local l = getLink(bag, slot)
          if idOf(l) == id then link = l; break end
        end
        if link then break end
      end
    end
  end
  if link then keep[inv or 0] = link; return link end
  local old = keep[inv or 0]
  if idOf(old) == id then return old end
  return nil
end
function Live.setItems(set)
  local ES = C_EquipmentSet
  local game = ES and ES.GetItemIDs and V(ES.GetItemIDs, set.id)
  if type(game) ~= "table" then game = nil end
  local DB = NS.DB and NS.DB()
  local keep = DB and DB.setItems
  if DB and not keep then DB.setItems = {}; keep = DB.setItems end
  local saved = keep and keep[set.name]
  local out, kept = {}, 0
  for inv = 1, 19 do
    local g = game and game[inv]
    g = type(g) == "number" and g > 1 and g or nil
    local s = saved and saved[inv]
    if g then out[inv] = g
    elseif s then
      local w = Live.where(s, inv)
      if w ~= "worn" and w ~= "bags" then out[inv] = s; kept = kept + 1 end
    end
  end
  if keep and (game or saved) then keep[set.name] = out end
  return out, kept
end

-- The Equipment Manager's sets (the character screen's Equipment tab), in the game's order.
-- Each: name, icon, id, items (by slot, see Live.setItems), n (items in it), worn, bags, bank, missing,
-- lost (bank + missing: can't go on now) and on (every piece is worn).
-- nil when the client has no Equipment Manager; an empty table when you've saved no sets.
function Live.gearSets()
  local ES = C_EquipmentSet
  if not (ES and ES.GetEquipmentSetIDs and ES.GetEquipmentSetInfo) then return nil end
  local ids = V(ES.GetEquipmentSetIDs)
  if type(ids) ~= "table" then return nil end
  local out = {}
  for _, id in ipairs(ids) do
    local name, icon, setID, on, n, worn, bags, lost = V(ES.GetEquipmentSetInfo, id)
    if name then
      local g = {name = name, icon = icon, id = setID or id, on = on and true or false,
        n = n or 0, worn = worn or 0, bags = bags or 0, bank = 0, missing = lost or 0, lost = lost or 0}
      local items, kept = Live.setItems(g)
      if ES.GetItemIDs then
        -- count from the set's own pieces (the game's counts skip what it dropped)
        local c = {worn = 0, bags = 0, bank = 0, missing = 0}
        local total = 0
        for inv, iid in pairs(items) do total = total + 1; local w = Live.where(iid, inv); c[w] = c[w] + 1 end
        if total > 0 or kept > 0 then
          g.n, g.worn, g.bags, g.bank, g.missing = total, c.worn, c.bags, c.bank, c.missing
          g.lost = c.bank + c.missing
          g.on = total > 0 and c.worn == total
        end
      end
      g.items, g.kept = items, kept
      table.insert(out, g)
    end
  end
  return out
end
-- a set's state in a few words: "wearing it", or "3 of 17 worn, 12 in your bags, 2 in your bank, 1 missing"
function Live.setState(g, RED)
  if g.on then return nil end
  local s = string.format("%d of %d worn, %d in your bags", g.worn, g.n, g.bags)
  if (g.bank or 0) > 0 then s = s .. ", " .. (RED or "") .. g.bank .. " in your bank" .. (RED and "|r" or "") end
  local miss = g.missing or (g.lost or 0) - (g.bank or 0)
  if miss > 0 then s = s .. ", " .. (RED or "") .. miss .. " missing" .. (RED and "|r" or "") end
  return s
end

-- The share of a physical hit armor takes off against an enemy of `level`, in percent: Forever works it out itself
-- (C_PaperDollInfo.GetArmorEffectiveness); Classic's rule is the fallback.
function Live.armorDR(armor, level)
  local api = C_PaperDollInfo and C_PaperDollInfo.GetArmorEffectiveness
  local r = api and V(api, armor, level)
  if type(r) == "number" then return math.min(75, math.max(0, r * 100)) end
  return math.min(75, 100 * armor / (armor + 400 + 85 * level))
end

-- level: the boss's level. Returns a table of numbers; t.stale lists what had to come from the last reading.
function Live.read(bossLevel)
  local t, stale = {}, {}
  local function put(k, v) if v == nil then t[k] = last[k]; if last[k] ~= nil then stale[k] = true end else t[k] = v; last[k] = v end end
  local lvl = V(UnitLevel, "player") or 60
  put("level", lvl)
  -- Forever: UnitDefenseSkill (base, bonus from gear and talents); UnitDefense on older clients
  local b, m = V(UnitDefenseSkill, "player")
  if b == nil then b, m = V(UnitDefense, "player") end
  put("defBase", b); put("defMod", m)
  put("dodgeSheet", V(GetDodgeChance)); put("parrySheet", V(GetParryChance)); put("blockSheet", V(GetBlockChance))
  local mh, mhPct = crBonus("CR_HIT_MELEE"), V(GetHitModifier)
  put("hit", (mh or mhPct) and ((mh or 0) + (mhPct or 0)) or nil)
  -- ranged: the same rating (Forever shares hit across melee, ranged and spells); CR_HIT_RANGED when the client has it
  local rh = crBonus("CR_HIT_RANGED")
  put("rangedHit", (rh or mh or mhPct) and ((rh or mh or 0) + (mhPct or 0)) or nil)
  -- dual wielding: the game gives an off-hand swing speed only when the off hand holds a weapon
  local mhSpeed, ohSpeed = V(UnitAttackSpeed, "player")
  if mhSpeed == nil then put("dualWield", nil) else put("dualWield", (ohSpeed or 0) > 0) end
  local sh, shPct = crBonus("CR_HIT_SPELL"), V(GetSpellHitModifier)
  put("spellHit", (sh or shPct) and ((sh or 0) + (shPct or 0)) or nil)
  put("ex", crBonus("CR_EXPERTISE") or V(GetExpertise))
  put("mcrit", V(GetCritChance)); put("scrit", V(GetSpellCritChance, 2))
  local _, eff = V(UnitArmor, "player"); put("armor", eff)
  put("bv", V(GetShieldBlock))
  put("hp", V(UnitHealthMax, "player")); put("mana", V(UnitPowerMax, "player", 0))
  put("holy", V(GetSpellBonusDamage, 2)); put("heal", V(GetSpellBonusHealing))
  local apB, apP, apN = V(UnitAttackPower, "player")
  put("ap", apB and (apB + (apP or 0) + (apN or 0)) or nil)
  local r1, r2 = V(GetManaRegen)
  put("regenOut", r1); put("regenIn", r2)
  for i, k in ipairs({"str", "agi", "sta", "int", "spi"}) do
    local base, effS, pos, neg = V(UnitStat, "player", i)
    put(k, effS); put(k .. "Buff", (pos or 0) + (neg or 0))
  end
  for i, k in ipairs({"rFire", "rNature", "rFrost", "rShadow", "rArcane"}) do
    local _, total = V(UnitResistance, "player", i + 1)
    put(k, total)
  end
  -- against the boss: the sheet's chances are against an enemy of your own level
  local L = bossLevel or 63
  t.boss = L
  t.def = (t.defBase or 300) + (t.defMod or 0)
  local skillGap = t.def - 5 * L
  local toBoss = (5 * (t.level or 60) - 5 * L) * 0.04
  t.miss = math.max(0, 5 + skillGap * 0.04)
  t.dodge = math.max(0, (t.dodgeSheet or 0) + toBoss)
  t.parry = math.max(0, (t.parrySheet or 0) + toBoss)
  t.block = (t.blockSheet or 0) > 0 and math.max(0, t.blockSheet + toBoss) or 0
  t.crit = math.max(0, 5 - skillGap * 0.04)
  t.avoid = t.miss + t.dodge + t.parry + t.block
  t.target = L >= 63 and 440 or 435
  t.dr = Live.armorDR(t.armor or 0, L)
  t.ehp = t.hp and math.floor(t.hp / (1 - t.dr / 100)) or nil
  t.stale = next(stale) and stale or nil
  return t
end

-- ---------------------------------------------------------------- an item's stats, from the game
local MOD = {
  ITEM_MOD_STAMINA_SHORT = "st", ITEM_MOD_STRENGTH_SHORT = "sr", ITEM_MOD_AGILITY_SHORT = "ag", ITEM_MOD_INTELLECT_SHORT = "in",
  ITEM_MOD_SPIRIT_SHORT = "sv", RESISTANCE0_NAME = "ar", ITEM_MOD_BLOCK_VALUE_SHORT = "bv", ITEM_MOD_ATTACK_POWER_SHORT = "ap",
  ITEM_MOD_SPELL_POWER_SHORT = "sp", ITEM_MOD_SPELL_DAMAGE_DONE_SHORT = "sp", ITEM_MOD_SPELL_HEALING_DONE_SHORT = "hl",
  ITEM_MOD_HEALTH_SHORT = "hp", ITEM_MOD_MANA_REGENERATION_SHORT = "mp", ITEM_MOD_POWER_REGEN0_SHORT = "mp",
  ITEM_MOD_DEFENSE_SKILL_RATING_SHORT = "df", ITEM_MOD_DEFENSE_SKILL_SHORT = "df",
  ITEM_MOD_SPELL_PENETRATION_SHORT = "spn", ITEM_MOD_RANGED_ATTACK_POWER_SHORT = "rap", ITEM_MOD_FERAL_ATTACK_POWER_SHORT = "fap",
}
-- ratings, turned into percent with the game's own conversion at your level when it has one
local RATING = {
  ITEM_MOD_DODGE_RATING_SHORT = {"dg", "CR_DODGE", 12}, ITEM_MOD_PARRY_RATING_SHORT = {"pa", "CR_PARRY", 15},
  ITEM_MOD_BLOCK_RATING_SHORT = {"bl", "CR_BLOCK", 5}, ITEM_MOD_HIT_RATING_SHORT = {"hi", "CR_HIT_MELEE", 10},
  ITEM_MOD_HIT_MELEE_RATING_SHORT = {"hi", "CR_HIT_MELEE", 10}, ITEM_MOD_CRIT_RATING_SHORT = {"cr", "CR_CRIT_MELEE", 14},
  ITEM_MOD_CRIT_MELEE_RATING_SHORT = {"cr", "CR_CRIT_MELEE", 14}, ITEM_MOD_EXPERTISE_RATING_SHORT = {"ex", "CR_EXPERTISE", 10},
  ITEM_MOD_HASTE_RATING_SHORT = {"hs", "CR_HASTE_MELEE", 10}, ITEM_MOD_HASTE_MELEE_RATING_SHORT = {"hs", "CR_HASTE_MELEE", 10},
}
local function perPoint(crName, default)
  local cr = _G[crName]
  if cr and GetCombatRating and GetCombatRatingBonus then
    local r, b = V(GetCombatRating, cr), V(GetCombatRatingBonus, cr)
    if r and b and r > 0 and b > 0 then return b / r end
  end
  return 1 / default
end
-- lines on the item's tooltip, for what GetItemStats leaves out (Equip: lines, a shield's own block)
local LINES = {
  {"^%+(%d+) defense$", "df"}, {"increased defense %+(%d+)", "df"}, {"increases defense by (%d+)", "df"}, {"defense skill by (%d+)", "df"},
  {"^%+([%d%.]+)%% dodge$", "dg"}, {"chance to dodge an attack by ([%d%.]+)%%", "dg"},
  {"^%+([%d%.]+)%% parry$", "pa"}, {"chance to parry an attack by ([%d%.]+)%%", "pa"},
  {"^%+([%d%.]+)%% block$", "bl"}, {"chance to block attacks with a shield by ([%d%.]+)%%", "bl"},
  {"^(%d+) block$", "bvBase"}, {"^%+(%d+) block value$", "bv"}, {"block value of your shield by (%d+)", "bv"},
  {"^%+([%d%.]+)%% hit$", "hi"}, {"chance to hit by ([%d%.]+)%%", "hi"},
  {"^%+([%d%.]+)%% expertise$", "ex"}, {"^%+([%d%.]+)%% crit", "cr"}, {"critical strike by ([%d%.]+)%%", "cr"},
  {"^%+(%d+) spell damage$", "sp"}, {"^%+(%d+) spell power$", "sp"}, {"magical spells and effects by up to (%d+)", "sp"},
  {"holy spells and effects by up to (%d+)", "hd"}, {"^%+(%d+) holy damage$", "hd"}, {"^%+(%d+) holy spell damage$", "hd"},
  {"arcane spells and effects by up to (%d+)", "ad"}, {"^%+(%d+) arcane spell damage$", "ad"}, {"^%+(%d+) arcane damage$", "ad"},
  {"fire spells and effects by up to (%d+)", "fd"}, {"^%+(%d+) fire spell damage$", "fd"}, {"^%+(%d+) fire damage$", "fd"},
  {"frost spells and effects by up to (%d+)", "frd"}, {"^%+(%d+) frost spell damage$", "frd"}, {"^%+(%d+) frost damage$", "frd"},
  {"nature spells and effects by up to (%d+)", "nd"}, {"^%+(%d+) nature spell damage$", "nd"}, {"^%+(%d+) nature damage$", "nd"},
  {"shadow spells and effects by up to (%d+)", "shd"}, {"^%+(%d+) shadow spell damage$", "shd"}, {"^%+(%d+) shadow damage$", "shd"},
  {"^(%d+) armor$", "ar"}, {"^%+(%d+) stamina$", "st"}, {"^%+(%d+) strength$", "sr"}, {"^%+(%d+) agility$", "ag"},
  {"^%+(%d+) intellect$", "in"}, {"^%+(%d+) spirit$", "sv"},
}
local function tooltipLines(link)
  local out = {}
  if C_TooltipInfo and C_TooltipInfo.GetHyperlink then
    local data = V(C_TooltipInfo.GetHyperlink, link)
    for _, l in ipairs(type(data) == "table" and data.lines or {}) do
      local s = l.leftText
      if type(s) == "string" and not issecret(s) then table.insert(out, s) end
    end
  end
  return out
end
local itemCache = {}
function Live.itemStats(link)
  if type(link) ~= "string" then return nil end
  local key = link:match("item:[%-%d:]+") or link
  if itemCache[key] then return itemCache[key] end
  local s, raw = {}, nil
  local get = (C_Item and C_Item.GetItemStats) or GetItemStats
  raw = V(get, link)
  local unknown = {}
  for k, v in pairs(type(raw) == "table" and raw or {}) do
    if MOD[k] then s[MOD[k]] = (s[MOD[k]] or 0) + v
    elseif RATING[k] then local r = RATING[k]; s[r[1]] = (s[r[1]] or 0) + v * perPoint(r[2], r[3])
    elseif k == "ITEM_MOD_DAMAGE_PER_SECOND_SHORT" then
      -- a weapon's damage per second: ranged weapons ("rdps") apart from melee ones ("dps")
      local _, _, _, loc = V((C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant, link)
      if v and v > 0 then s[(loc == "INVTYPE_RANGED" or loc == "INVTYPE_RANGEDRIGHT" or loc == "INVTYPE_THROWN") and "rdps" or "dps"] = v end
    elseif v ~= 0 then unknown[k] = v end
  end
  -- anything the stats call left out, from the tooltip (skipping enchants, set bonuses and sockets)
  local seen = {}
  for _, line in ipairs(tooltipLines(link)) do
    local low = line:lower():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    if not low:find("^enchanted") and not low:find("^%(") and not low:find("^set:") then
      for _, p in ipairs(LINES) do
        local v = tonumber(low:match(p[1]))
        if v then seen[p[2]] = (seen[p[2]] or 0) + v; break end
      end
    end
  end
  -- a shield's own block (its "39 Block" line) adds to any "+Block Value" from the stats call or the tooltip
  for k, v in pairs(seen) do
    if k ~= "bvBase" and s[k] == nil then s[k] = v end
  end
  if seen.bvBase then s.bv = (s.bv or 0) + seen.bvBase end
  s.unknown = next(unknown) and unknown or nil
  local got = next(s) ~= nil and (type(raw) == "table" or next(seen) ~= nil)
  if got then itemCache[key] = s end
  return s
end

-- ---------------------------------------------------------------- "instead of what you wear"
local SLOTS_FOR = {
  INVTYPE_HEAD = {1}, INVTYPE_NECK = {2}, INVTYPE_SHOULDER = {3}, INVTYPE_CLOAK = {15}, INVTYPE_CHEST = {5}, INVTYPE_ROBE = {5},
  INVTYPE_WRIST = {9}, INVTYPE_HAND = {10}, INVTYPE_WAIST = {6}, INVTYPE_LEGS = {7}, INVTYPE_FEET = {8},
  INVTYPE_FINGER = {11, 12}, INVTYPE_TRINKET = {13, 14}, INVTYPE_WEAPON = {16}, INVTYPE_WEAPONMAINHAND = {16},
  INVTYPE_2HWEAPON = {16}, INVTYPE_SHIELD = {17}, INVTYPE_WEAPONOFFHAND = {17}, INVTYPE_HOLDABLE = {17},
  INVTYPE_RELIC = {18}, INVTYPE_RANGED = {18}, INVTYPE_RANGEDRIGHT = {18}, INVTYPE_THROWN = {18},
}
local function equipLoc(link)
  local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local _, _, _, loc = V(f, link)
  return loc
end
-- a bow, gun, crossbow, wand or thrown weapon in the ranged slot (a relic, libram or totem doesn't count)
local RANGEDLOC = {INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_THROWN = true}
function Live.hasRangedWeapon()
  local link = GetInventoryItemLink and GetInventoryItemLink("player", 18)
  return link ~= nil and RANGEDLOC[equipLoc(link) or ""] == true
end
local function hasAura(name)
  local by = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
  return by and V(by, "player", name, "HELPFUL") ~= nil or false
end

-- What wearing `link` instead of what's in its slot changes, worked out on your live numbers.
-- Returns nil when it isn't gear, or {against = name or nil, slot = inv, d = {...}, after = {...}}.
-- What a set of item stats adds up to (two items for a two-hander replacing both hands).
local function sumStats(links)
  local out, names = {}, {}
  for _, l in ipairs(links) do
    for k, v in pairs(Live.itemStats(l) or {}) do if type(v) == "number" then out[k] = (out[k] or 0) + v end end
    table.insert(names, l:match("%[(.-)%]") or "?")
  end
  return out, names
end
local function sameItem(a, b) return a and b and a:match("item:[%-%d:]+") == b:match("item:[%-%d:]+") end

-- Per-point conversions, live where the game says (Forever has these calls), Classic's rules otherwise.
local function hpPerStamina() return V(UnitHPPerStamina, "player") or 15 end -- 15 since the 2026-12-01 server change
local function dodgePerAgility(agi)
  local d = V(GetDodgeChanceFromAttribute)
  if d and agi and agi > 0 then return d * 100 / agi end
  return 1 / 20
end

-- What wearing `link` instead of what it would replace changes, on your live numbers. A two-hander replaces
-- both hands; an off-hand that isn't a shield takes your shield's blocks away. Returns nil when it isn't gear.
function Live.compare(link, bossLevel)
  local loc = equipLoc(link)
  local slots = loc and SLOTS_FOR[loc]
  if not slots then return nil end
  local new = Live.itemStats(link)
  if not new then return nil end
  local t = Live.read(bossLevel)
  local ohLink = GetInventoryItemLink("player", 17)
  local wearsShield = ohLink and equipLoc(ohLink) == "INVTYPE_SHIELD" and (t.blockSheet or 0) > 0
  local parries = (t.parrySheet or 0) > 0
  -- talents and Kings that scale a stat (Divine Strength, Toughness, Survivalist...: NS.statMult in Talents.lua)
  local kings = (hasAura("Blessing of Kings") or hasAura("Greater Blessing of Kings")) and 1.1 or 1
  local M = NS.statMult and NS.statMult() or {sr = kings, ag = kings, st = kings, ar = 1, hp = 1}
  local perSta, perAgi = hpPerStamina(), dodgePerAgility(t.agi)
  -- the choices: each slot it can go in; a two-hander goes in both hands at once
  local choices = {}
  if loc == "INVTYPE_2HWEAPON" then
    choices[1] = {16, 17}
  else
    for _, inv in ipairs(slots) do choices[#choices + 1] = {inv} end
    -- dual-wielding: a one-hander can go in the off hand too
    if loc == "INVTYPE_WEAPON" and t.dualWield then choices[#choices + 1] = {17} end
  end
  local best, all = nil, {}
  for _, invs in ipairs(choices) do
    local links = {}
    for _, inv in ipairs(invs) do
      local cur = GetInventoryItemLink("player", inv)
      if cur then table.insert(links, cur) end
    end
    if #invs == 1 and sameItem(links[1], link) then return {equipped = true} end
    -- a one-hander replacing a two-hander: the off hand is empty already
    local old, names = sumStats(links)
    local function d(k) return (new[k] or 0) - (old[k] or 0) end
    local offHand = invs[#invs] == 17
    local losesShield = wearsShield and offHand and loc ~= "INVTYPE_SHIELD"
    local gainsShield = not wearsShield and loc == "INVTYPE_SHIELD"
    local blocks = wearsShield and not losesShield
    local r = {against = #names > 0 and table.concat(names, " + ") or nil, slot = invs[1], d = {}}
    local D = r.d
    D.def = d("df")
    -- each Defense point: 0.04% more misses and dodges, and parries and blocks when you have them
    D.avoid = D.def * 0.04 * (2 + (parries and 1 or 0) + (blocks and 1 or 0))
      + d("dg") + (parries and d("pa") or 0) + (blocks and d("bl") or 0) + d("ag") * (M.ag or 1) * perAgi
    if losesShield then D.avoid = D.avoid - (t.block or 0) end
    D.hp = (d("st") * (M.st or 1) * perSta + d("hp")) * (M.hp or 1)
    D.armor = d("ar") * (M.ar or 1) + d("ag") * (M.ag or 1) * 2
    if losesShield then
      D.bv = -(t.bv or 0); D.noShield = true
    elseif blocks or gainsShield then
      D.bv = d("bv") + math.floor(((t.str or 0) + d("sr") * (M.sr or 1)) / 20) - math.floor((t.str or 0) / 20)
    else
      D.bv = 0
    end
    D.sp = d("sp") + d("hd")
    D.hit, D.ex, D.crit = d("hi"), d("ex"), d("cr")
    local hp, armor = (t.hp or 0) + D.hp, (t.armor or 0) + D.armor
    local dr = Live.armorDR(armor, t.boss)
    local ehpNow = t.ehp or 0
    D.ehp = math.floor(hp / (1 - dr / 100)) - ehpNow
    D.ehpPct = ehpNow > 0 and (D.ehp / ehpNow * 100) or nil
    r.after = {def = t.def + D.def, target = t.target}
    r.score = D.def * 10 + D.ehp / 50
    all[#all + 1] = r
    if not best or r.score > best.score then best = r end
  end
  -- (2.9.76) every slot it could go in, for the ring and trinket tooltips' two columns
  if best then best.all = all end
  return best
end

-- ---------------------------------------------------------------- accuracy: Bulwark's database against the game
local CHECK = {"df", "st", "sr", "ag", "in", "sp", "bv", "ar", "hi", "ex", "dg", "pa", "bl"}
local NAME = {df = "Defense", st = "Stamina", sr = "Strength", ag = "Agility", ["in"] = "Intellect", sp = "Spell dmg",
  bv = "Block value", ar = "Armor", hi = "Hit %", ex = "Expertise %", dg = "Dodge %", pa = "Parry %", bl = "Block %"}
function Live.accuracy()
  local I, SL = NS.I, NS.SLOTS
  local lines, ok, bad, missing = {}, 0, 0, 0
  local sum = {}
  for _, s in ipairs(SL) do
    local link = GetInventoryItemLink("player", s.inv)
    if link then
      local game = Live.itemStats(link) or {}
      for _, k in ipairs(CHECK) do sum[k] = (sum[k] or 0) + (game[k] or 0) end
      local key = NS.keyFromLink(link)
      local it = key and I[key]
      local name = link:match("%[(.-)%]") or "?"
      if not it then
        missing = missing + 1
        table.insert(lines, string.format("%s (%s): not in Leon's Academy's list", s.n, name))
      else
        local diffs = {}
        for _, k in ipairs(CHECK) do
          local a, b = game[k] or 0, it.st[k] or 0
          if k == "ar" then b = b + (it.st.ba or 0) end -- bonus armor (ba) is armor in the game's numbers, not block value
          local tol = (k == "hi" or k == "ex" or k == "dg" or k == "pa" or k == "bl") and 0.06 or 0.5
          if math.abs(a - b) > tol then table.insert(diffs, string.format("%s game %s / ours %s", NAME[k], NS.f1(a), NS.f1(b))) end
        end
        if #diffs == 0 then ok = ok + 1
        else bad = bad + 1; table.insert(lines, string.format("%s (%s, %s): %s", s.n, name, key, table.concat(diffs, "; "))) end
        if game.unknown then
          local u = {}
          for k, v in pairs(game.unknown) do table.insert(u, k .. "=" .. tostring(v)) end
          table.insert(lines, "   unread stats on " .. name .. ": " .. table.concat(u, ", "))
        end
      end
    end
  end
  -- totals: what your gear adds by the game's item data, against what your character sheet shows
  local t = Live.read(NS.DB().cfg.boss)
  local totals = {
    {"Defense bonus (talents make up any gap)", t.defMod, sum.df},
    {"Melee hit % (talents make up any gap)", t.hit, sum.hi},
  }
  return {ok = ok, bad = bad, missing = missing, lines = lines, totals = totals}
end
function Live.report()
  local a = Live.accuracy()
  local out = {"Leon's Academy accuracy check  " .. (date and date("%Y-%m-%d %H:%M") or ""),
    string.format("%d items match the game, %d differ, %d not in Leon's Academy's list", a.ok, a.bad, a.missing)}
  for _, l in ipairs(a.lines) do table.insert(out, l) end
  if Live.learned then
    local f, n, sc = Live.learned.count()
    table.insert(out, string.format("Learned from the game: %d item%s scored with the game's numbers, %d new item%s%s", f, f == 1 and "" or "s", n, n == 1 and "" or "s",
      sc and sc.done and "; the look for new items is done" or (sc and sc.at and (", looking: up to " .. sc.at) or "")))
    for key, x in pairs(Live.learned.store().fix) do table.insert(out, "  " .. (x.n or key) .. " (" .. key .. "): " .. table.concat(x.k or {}, ", ")) end
  end
  table.insert(out, "Character sheet vs gear:")
  for _, r in ipairs(a.totals) do table.insert(out, string.format("  %s: sheet %s, items %s", r[1], r[2] and NS.f1(r[2]) or "?", r[3] and NS.f1(r[3]) or "?")) end
  return table.concat(out, "\n"), a
end

-- ---------------------------------------------------------------- items learned from the game (2.9.84)
-- Leon's Academy carries every item's stats (Data.lua, from the WoWSims Forever database), so nothing waits on the
-- server. On top of that it learns from the game, account-wide (BulwarkCheckDB.learn):
--  * a correction: an item you see (tooltip, worn, bags) whose stats the game gives differently (a hotfix) is scored
--    with the game's numbers from then on; when Data.lua changes for that item, the correction is dropped;
--  * a new item: one the game has that Data.lua doesn't is added (name, slot, armor or weapon type, stats), so it
--    ranks too; a slow background look through Forever's new item numbers finds them without you seeing them.
-- Settings, Items: "Learn items from the game" (cfg.learn, on unless turned off).
local L = {seen = {}, queue = {}, wait = {}}
Live.learned = L
-- slots, weapon and ranged types in Data.lua's codes (tools/build_items.py: WoWSims')
local LOC = {INVTYPE_HEAD = "head", INVTYPE_NECK = "neck", INVTYPE_SHOULDER = "shoulder", INVTYPE_CLOAK = "back",
  INVTYPE_CHEST = "chest", INVTYPE_ROBE = "chest", INVTYPE_WRIST = "wrist", INVTYPE_HAND = "hands", INVTYPE_WAIST = "waist",
  INVTYPE_LEGS = "legs", INVTYPE_FEET = "feet", INVTYPE_FINGER = "finger", INVTYPE_TRINKET = "trinket",
  INVTYPE_WEAPONMAINHAND = "mh", INVTYPE_WEAPON = "mh", INVTYPE_2HWEAPON = "mh", INVTYPE_WEAPONOFFHAND = "oh",
  INVTYPE_SHIELD = "oh", INVTYPE_HOLDABLE = "oh", INVTYPE_RANGED = "relic", INVTYPE_RANGEDRIGHT = "relic",
  INVTYPE_THROWN = "relic", INVTYPE_RELIC = "relic"}
local HANDS = {INVTYPE_WEAPONMAINHAND = 1, INVTYPE_WEAPON = 2, INVTYPE_WEAPONOFFHAND = 3, INVTYPE_2HWEAPON = 4, INVTYPE_SHIELD = 3, INVTYPE_HOLDABLE = 3}
local WSUB = {[0] = 1, [1] = 1, [4] = 4, [5] = 4, [6] = 6, [7] = 9, [8] = 9, [10] = 8, [13] = 3, [15] = 2}
local RSUB = {[2] = 1, [18] = 2, [3] = 3, [16] = 4, [19] = 5}
local ASUB_RELIC = {[7] = 7, [8] = 6, [9] = 8}
-- the stats a correction may change, and how close counts as the same
local FIX = {"st", "sr", "ag", "in", "sv", "ar", "sp", "hl", "ap", "mp", "df", "dg", "pa", "bl", "hi", "cr", "ex", "bv", "dps", "rdps"}
local PCT = {dg = true, pa = true, bl = true, hi = true, cr = true, ex = true}
-- the stats the game's stats call always gives when an item has them: missing there means the item has none
local SURE = {st = true, sr = true, ag = true, ["in"] = true, sv = true}
function L.on()
  local DB = NS.DB and NS.DB()
  return not DB or DB.cfg.learn ~= false
end
function L.store()
  if type(BulwarkCheckDB) ~= "table" then BulwarkCheckDB = {} end
  local s = BulwarkCheckDB.learn
  if type(s) ~= "table" then s = {fix = {}, new = {}, scan = {}}; BulwarkCheckDB.learn = s end
  s.fix, s.new, s.scan = s.fix or {}, s.new or {}, s.scan or {}
  return s
end
local function copy(t) local o = {}; for k, v in pairs(t or {}) do o[k] = v end; return o end
local function same(a, b)
  for k, v in pairs(a or {}) do if (b or {})[k] ~= v then return false end end
  for k, v in pairs(b or {}) do if (a or {})[k] ~= v then return false end end
  return true
end
local function bump() NS.learnStamp = (NS.learnStamp or 0) + 1 end
-- the game's stats for a link, in Data.lua's keys; nil when the game gave nothing readable
local function gameStats(link)
  local s = Live.itemStats(link)
  if not s then return nil end
  local out, n = {}, 0
  for k, v in pairs(s) do if k ~= "unknown" and type(v) == "number" then out[k] = v; n = n + 1 end end
  return n > 0 and out or nil
end
-- the class list on an item's tooltip ("Classes: Paladin"), as class tokens
local function classesOf(link)
  local names = {}
  for k, v in pairs(LOCALIZED_CLASS_NAMES_MALE or {}) do names[v:lower()] = k end
  for k, v in pairs(LOCALIZED_CLASS_NAMES_FEMALE or {}) do names[v:lower()] = k end
  for _, line in ipairs(tooltipLines(link)) do
    local list = line:match("^Classes: (.+)$")
    if list then
      local out = {}
      for n in list:gmatch("[^,]+") do local t = names[n:gsub("^%s+", ""):gsub("%s+$", ""):lower()]; if t then table.insert(out, t) end end
      return #out > 0 and out or nil
    end
  end
end
-- a correction for an item in Data.lua: the game's numbers where they differ, nil when they agree
function L.correction(it, game)
  local st, changed = copy(it.st), {}
  for _, k in ipairs(FIX) do
    local g = game[k]
    local mine = st[k] or 0
    if k == "ar" then mine = mine + (st.ba or 0) end
    if g == nil and SURE[k] then g = 0 end
    if g ~= nil then
      local tol = PCT[k] and 0.06 or 0.5
      if math.abs(g - mine) > tol then
        if k == "ar" then st.ar = g - (st.ba or 0) else st[k] = g end
        if st[k] == 0 then st[k] = nil end
        table.insert(changed, k)
      end
    end
  end
  if #changed == 0 then return nil end
  return st, changed
end
-- learn from one link: a correction, or a new item. Returns "fix", "new" or nil.
function L.learn(link)
  if not L.on() or type(link) ~= "string" then return nil end
  local id = tonumber(link:match("item:(%d+)"))
  if not id then return nil end
  local sig = link:match("item:[%-%d:]+") or link
  if L.seen[sig] then return nil end
  local I = NS.I
  local key = tostring(id)
  local it = I[key]
  -- a random-suffix item ("of the Bear") is keyed by name: left alone
  if not it and NS.keyFromLink and NS.keyFromLink(link) then L.seen[sig] = true; return nil end
  local name, _, q, ilvl, req, _, _, _, loc, _, _, classID, subID = V(GetItemInfo, link)
  if not name then return nil end -- not loaded yet: try again next time
  L.seen[sig] = true
  -- without its enchant: only the item's own numbers
  local game = gameStats((link:gsub("(item:%d+):%d*", "%1:")))
  local S = L.store()
  if it and not it.live then
    if not game then return nil end
    local orig = it.st0 or it.st
    local st, changed = L.correction({st = orig}, game)
    if not st then
      if S.fix[key] then S.fix[key] = nil; it.st, it.st0, it.fixed = orig, nil, nil; bump() end
      return nil
    end
    S.fix[key] = {was = copy(orig), st = st, n = name, t = time and time() or 0, k = changed}
    it.st0, it.st, it.fixed = orig, st, changed
    bump()
    return "fix"
  end
  -- not in Data.lua: an equippable item of rare quality or better at level 40 and up
  local s = LOC[loc or ""]
  if not s or (q or 0) < 2 or (req or 0) < 40 or it then return nil end
  local rec = {id = id, n = name, q = q, s = s, l = ilvl or 0, r = req, st = game or {}, g = "New",
    src = "Seen in the game (not in Leon's Academy's item data yet)", live = 1}
  if classID == 4 and subID and subID >= 1 and subID <= 4 and s ~= "back" and s ~= "neck" and s ~= "finger" and s ~= "trinket" then rec.a = subID end
  if classID == 4 and subID == 6 then rec.wt, rec.h = 7, 3 end
  if loc == "INVTYPE_HOLDABLE" then rec.wt, rec.h = 5, 3 end
  if classID == 2 and WSUB[subID] then rec.wt, rec.h = WSUB[subID], HANDS[loc] end
  if classID == 2 and RSUB[subID] then rec.rt = RSUB[subID] end
  if classID == 4 and ASUB_RELIC[subID] then rec.rt = ASUB_RELIC[subID] end
  if s == "relic" and not rec.rt then return nil end
  if s == "mh" and not rec.wt then return nil end
  rec.c = classesOf(link)
  if (req or 0) < 55 or q < 3 then rec.nr = 1 end
  S.new[key] = rec
  I[key] = rec
  bump()
  return "new"
end
Live.learn = L.learn
-- at login: put the saved corrections and new items in; a correction Data.lua has caught up with (or changed) goes
function L.apply()
  local S, I = L.store(), NS.I
  local n = 0
  for key, f in pairs(S.fix) do
    local it = I[key]
    if not it or it.live or not same(it.st, f.was) then S.fix[key] = nil
    else it.st0, it.st, it.fixed = it.st, f.st, f.k; n = n + 1 end
  end
  for key, rec in pairs(S.new) do
    if I[key] and not I[key].live then S.new[key] = nil else I[key] = rec; n = n + 1 end
  end
  if n > 0 then bump() end
  return n
end
-- what you wear and carry
function L.mine()
  if not L.on() then return end
  for inv = 1, 19 do local l = V(GetInventoryItemLink, "player", inv); if l then L.learn(l) end end
  local C = C_Container
  for bag = 0, 4 do
    local slots = (C and V(C.GetContainerNumSlots, bag)) or V(GetContainerNumSlots, bag) or 0
    for slot = 1, slots do
      local l = (C and V(C.GetContainerItemLink, bag, slot)) or V(GetContainerItemLink, bag, slot)
      if l then L.learn(l) end
    end
  end
end
-- the background look: Forever's new item numbers (from 270000 to a little past the highest Data.lua knows), a few
-- each tick and never in combat; once through for each Data.lua, then only past the highest number found
function L.range()
  if not L.hi then
    local hi = 270000
    for _, it in pairs(NS.I) do if not it.live and type(it.id) == "number" and it.id > hi and it.id < 400000 then hi = it.id end end
    L.hi = hi
  end
  return 270000, L.hi + 3000, L.hi
end
function L.tick()
  if not L.on() or (InCombatLockdown and InCombatLockdown()) then return end
  local S = L.store()
  local lo, top, hi = L.range()
  local sc = S.scan
  if sc.data ~= hi then sc.data, sc.at, sc.done = hi, lo, nil end
  if sc.done then
    -- later sessions: only past the highest number found
    if not L.again then L.again = true; sc.at = math.max(lo, (sc.found or hi) + 1); sc.done = nil else return end
  end
  local C = C_Item
  local exists = C and C.DoesItemExistByID
  for _ = 1, 8 do
    local id = sc.at or lo
    if id > math.max(top, (sc.found or 0) + 3000) then sc.done = true; return end
    sc.at = id + 1
    if not NS.I[tostring(id)] or NS.I[tostring(id)].live then
      local ok = true
      if exists then ok = V(exists, id) end
      if ok then
        sc.found = math.max(sc.found or 0, id)
        local _, link = V(GetItemInfo, id)
        if link then L.learn(link)
        elseif C and C.RequestLoadItemDataByID then L.wait[id] = true; pcall(C.RequestLoadItemDataByID, id) end
      end
    end
  end
end
function L.received(id, ok)
  if not L.wait[id] then return end
  L.wait[id] = nil
  if ok == false then return end
  local _, link = V(GetItemInfo, id)
  if link then L.learn(link) end
end
function L.count()
  local S = L.store()
  local f, n = 0, 0
  for _ in pairs(S.fix) do f = f + 1 end
  for _ in pairs(S.new) do n = n + 1 end
  return f, n, S.scan
end
do
  local f = CreateFrame("Frame")
  for _, e in ipairs({"ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_EQUIPMENT_CHANGED", "BAG_UPDATE_DELAYED", "GET_ITEM_INFO_RECEIVED"}) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function(_, e, a1, a2)
    if e == "ADDON_LOADED" then
      if a1 == ADDON then pcall(L.apply) end
    elseif e == "PLAYER_LOGIN" then
      pcall(L.mine)
      if C_Timer and C_Timer.NewTicker then L.ticker = C_Timer.NewTicker(0.25, function() pcall(L.tick) end) end
    elseif e == "GET_ITEM_INFO_RECEIVED" then
      pcall(L.received, a1, a2)
    elseif NS.DB and NS.DB() then
      pcall(L.mine)
    end
  end)
  L.frame = f
end
