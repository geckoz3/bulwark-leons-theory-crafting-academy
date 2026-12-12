-- Leon's Academy: the Dungeons page. Every dungeon and raid in the loot data (Data.lua's dungeons, built from each item's
-- drop sources), its bosses and what they drop, with marks for your goal: BiS, its rank in your goal's top 15, in your
-- plan, and collected or worn. UI.lua builds the page with its toolkit (NS.makeDungeonsPage).
local ADDON, NS = ...
NS = NS or {}

local GOLD, GREEN, GREY = "|cffffd35a", "|cff4fe0a0", "|cffaaaaaa"
local ARMOR = {"Cloth", "Leather", "Mail", "Plate"}
local SLOTNAME = {head = "Head", neck = "Neck", shoulder = "Shoulder", back = "Back", chest = "Chest", wrist = "Wrist",
  hands = "Hands", waist = "Waist", legs = "Legs", feet = "Feet", finger = "Ring", trinket = "Trinket"}
local WEAPON = {"Axe", "Dagger", "Fist weapon", "Mace", "Held in off hand", "Polearm", "Shield", "Staff", "Sword"}
local RANGED = {"Bow", "Crossbow", "Gun", "Thrown", "Wand", "Idol", "Libram", "Totem"}
local HANDS = {[1] = "Main hand", [2] = "One-hand", [3] = "Off hand", [4] = "Two-hand"}

-- what kind of item it is, in a few words: "Plate legs", "Two-hand sword", "Shield", "Libram"
function NS.itemKind(it)
  if not it then return "" end
  if it.wt then
    local w = WEAPON[it.wt] or "Weapon"
    if it.wt == 5 or it.wt == 7 then return w end
    return (HANDS[it.h] and (HANDS[it.h] .. " ") or "") .. w:lower()
  end
  if it.rt then return RANGED[it.rt] or "Ranged" end
  if it.s == "relic" then return "Relic" end
  local s = SLOTNAME[it.s] or it.s or ""
  if it.a and it.s ~= "back" and ARMOR[it.a] then return ARMOR[it.a] .. " " .. s:lower() end
  return s
end

-- an item id's keys in Data.lua: one, or one per random suffix ("of the Bear", "of the Owl" and the rest)
local KEYS
local function keysOf(id)
  if not KEYS then
    KEYS = {}
    for key, it in pairs(NS.I) do
      local l = KEYS[it.id]
      if not l then l = {}; KEYS[it.id] = l end
      table.insert(l, key)
    end
    for _, l in pairs(KEYS) do table.sort(l) end
  end
  return KEYS[id] or {}
end
NS.dungeonKeys = keysOf

-- what you have and what your goal wants, worked out once per refresh
local function context()
  local DB = NS.DB()
  local W = NS.W
  local goal, glist = W.current()
  local gname = goal
  for _, e in ipairs(glist or {}) do if e[1] == goal then gname = e[2] end end
  local bis, plan, have = {}, {}, {}
  for _, sl in ipairs(NS.SLOTS) do
    local tl = W.top(goal, NS.slotType(sl.k))
    local e = tl[(sl.k == "finger2" or sl.k == "trinket2") and 2 or 1]
    if e then bis[e.key] = true end
  end
  for _, key in pairs(DB.plan or {}) do plan[key] = true end
  for key in pairs(DB.owned or {}) do have[key] = true end
  for _, key in pairs(NS.equippedKeys and NS.equippedKeys() or {}) do have[key] = true end
  return {goal = goal, gname = gname, bis = bis, plan = plan, have = have, stars = DB.stars or {}}
end

-- one dropped item, by id: its record, its best key for your goal (the suffix that ranks highest), and its marks
function NS.dungeonItem(id, cx)
  local keys = keysOf(id)
  if #keys == 0 then return nil end
  local best, rank
  local out = {keys = keys, bis = false, plan = false, have = false, star = false}
  for _, key in ipairs(keys) do
    local n = NS.W.rank(key, cx.goal)
    if n and (not rank or n < rank) then rank, best = n, key end
    if cx.bis[key] then out.bis = true end
    if cx.plan[key] then out.plan = true end
    if cx.have[key] then out.have = true end
    if cx.stars[key] then out.star = true; best = best or key end
  end
  out.key = best or keys[1]
  out.it = NS.I[out.key]
  out.rank = rank
  -- (2.9.52) your class's best armor only (no cloth or leather for a Paladin), weapons and the rest as it can use
  out.use = NS.canUse == nil or (NS.wears or NS.canUse)(out.it)
  out.pick = out.bis or rank ~= nil or out.plan
  return out
end

-- a dungeon's loot as the page shows it: {{boss = boss, rows = {item, ...}}, ...}, each item from NS.dungeonItem with
-- its drop chance (p) and, for a random-suffix item, its base name (base). all: every class's items; picks: goal picks only
function NS.dungeonLoot(d, cx, all, picks)
  local out = {}
  for _, b in ipairs(d.b) do
    local rows = {}
    for _, e in ipairs(b.i) do
      local x = NS.dungeonItem(e[1], cx)
      if x and (all or x.use) and (not picks or (x.use and x.pick)) then
        x.p, x.base = e[2], e[3]
        table.insert(rows, x)
      end
    end
    if #rows > 0 then table.insert(out, {boss = b, rows = rows}) end
  end
  return out
end
NS.dungeonContext = context

-- an item's marks: BiS, or its rank in your goal's top 15; in your plan; collected or worn
function NS.dungeonMarks(x, cx, pink)
  if not x.use then return GREY .. "not for your class|r" end
  local m = {}
  if x.bis then table.insert(m, GOLD .. "BiS|r")
  elseif x.rank then table.insert(m, "|cffffffff#" .. x.rank .. " " .. cx.gname .. "|r") end
  if x.plan then table.insert(m, (pink or "|cfff48cba") .. "Plan|r") end
  if x.have then table.insert(m, GREEN .. "Have|r") end
  return table.concat(m, GREY .. "  ·  |r")
end

function NS.makeDungeonsPage(K, P, W0, H0)
  local C, text, card, label, button, tex, border = K.C, K.text, K.card, K.label, K.button, K.tex, K.border
  local PINK = K.PINK
  local D = NS.D
  local LIST = D.dungeons or {}
  local LW = 214
  local RX = LW + 12
  local RW = W0 - RX

  -- left: every dungeon, then the raids
  local left = card(P, LW, H0, C.card)
  left:SetPoint("TOPLEFT")
  local dl = K.scroller(left, LW - 8, H0 - 12)
  dl:SetPoint("TOPLEFT", 4, -6)
  local navs, heads = {}, {}
  local sel
  local page = {}

  local y = 0
  local lastRaid
  for i, d in ipairs(LIST) do
    if i == 1 or (d.raid and not lastRaid) then
      local l = label(dl.child, d.raid and "Raids" or "Dungeons")
      l:SetPoint("TOPLEFT", 12, -y - 8)
      heads[#heads + 1] = l
      y = y + 26
    end
    lastRaid = d.raid
    local b = CreateFrame("Button", nil, dl.child)
    b:SetSize(LW - 18, 24)
    b:SetPoint("TOPLEFT", 0, -y)
    b.sel = tex(b, "BACKGROUND", C.line, 0.14); b.sel:SetAllPoints(); b.sel:Hide()
    local hl = tex(b, "HIGHLIGHT", {1, 1, 1}, 0.05); hl:SetAllPoints()
    b.t = text(b, 12, C.text); b.t:SetPoint("LEFT", 12, 0); b.t:SetWidth(LW - 70); b.t:SetText(d.n)
    b.c = text(b, 11, C.gold); b.c:SetPoint("RIGHT", -8, 0); b.c:SetJustifyH("RIGHT")
    b.d = d
    b:SetScript("OnClick", function() sel = d.n; NS.DB().cfg.dungeon = d.n; P:Refresh() end)
    b:SetScript("OnEnter", function(self)
      if not self.tip then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(d.n); GameTooltip:AddLine(self.tip, 1, 1, 1, true); GameTooltip:Show()
    end)
    b:SetScript("OnLeave", K.hideTip)
    navs[#navs + 1] = b
    y = y + 26
  end
  dl:SetContentHeight(y + 6)

  -- right: the dungeon's name and counts, two filters, then each boss and its loot
  local head = card(P, RW, 62, C.card2)
  head:SetPoint("TOPLEFT", RX, 0)
  local hn = text(head, 22, C.gold, "", K.TITLEFONT)
  hn:SetPoint("TOPLEFT", 14, -9)
  local hi = text(head, 11, C.mute)
  hi:SetPoint("TOPLEFT", 14, -40)
  hi:SetWidth(RW - 220)
  local fMine = button(head, "Usable by me", 96, 20)
  fMine.t:SetFont(K.FONT, 10, "")
  fMine:SetPoint("TOPRIGHT", -12, -10)
  local fPick = button(head, "Goal picks", 96, 20)
  fPick.t:SetFont(K.FONT, 10, "")
  fPick:SetPoint("TOPRIGHT", fMine, "BOTTOMRIGHT", 0, -2)
  fMine:SetScript("OnClick", function() local c = NS.DB().cfg; c.dgAll = not c.dgAll or nil; P:Refresh() end)
  fPick:SetScript("OnClick", function() local c = NS.DB().cfg; c.dgPicks = not c.dgPicks or nil; P:Refresh() end)
  for _, f in ipairs({{fMine, "Usable by me", "Only items your class can wear and wield. Off: every class's, the rest greyed."},
      {fPick, "Goal picks", "Only your goal's picks: BiS, its top 15, and what's in your plan."}}) do
    f[1]:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(f[2]); GameTooltip:AddLine(f[3], 1, 1, 1, true); GameTooltip:Show() end)
    f[1]:SetScript("OnLeave", K.hideTip)
  end

  local list = K.scroller(P, RW, H0 - 70)
  list:SetPoint("TOPLEFT", RX, -70)
  local bPool, iPool = {}, {}
  local function bossRow(i)
    local r = bPool[i]
    if r then r:Show() return r end
    r = CreateFrame("Frame", nil, list.child)
    r:SetSize(RW - 10, 26)
    r.bg = tex(r, "BACKGROUND", C.card2); r.bg:SetAllPoints()
    border(r, C.line, 0.2)
    r.n = text(r, 13, C.text); r.n:SetPoint("LEFT", 12, 0)
    r.info = text(r, 10, C.mute); r.info:SetPoint("RIGHT", -12, 0); r.info:SetJustifyH("RIGHT")
    bPool[i] = r
    return r
  end
  local function itemRow(i)
    local r = iPool[i]
    if r then r:Show() return r end
    r = CreateFrame("Frame", nil, list.child)
    r:SetSize(RW - 10, 24)
    r.icon = K.itemIcon(r, 20); r.icon:SetPoint("LEFT", 12, 0)
    r.icon:EnableMouse(true)
    r.icon:SetScript("OnEnter", function(self) if self.id then K.showItemTip(self, self.id) end end)
    r.icon:SetScript("OnLeave", K.hideTip)
    r.n = text(r, 12, C.text); r.n:SetPoint("LEFT", r.icon, "RIGHT", 8, 0); r.n:SetWidth(216)
    r.k = text(r, 11, C.mute); r.k:SetPoint("LEFT", 262, 0); r.k:SetWidth(118)
    r.m = text(r, 11, C.text); r.m:SetPoint("LEFT", 384, 0); r.m:SetWidth(RW - 10 - 384 - 100)
    r.p = text(r, 11, C.mute); r.p:SetPoint("RIGHT", -54, 0); r.p:SetJustifyH("RIGHT")
    r.farm = button(r, "Hunt", 38, 18)
    r.farm.t:SetFont(K.FONT, 10, "")
    r.farm:SetPoint("RIGHT", -8, 0)
    iPool[i] = r
    return r
  end
  local empty = text(list.child, 12, C.mute)
  empty:SetPoint("TOPLEFT", 12, -12)
  empty:SetWidth(RW - 40)
  empty:SetWordWrap(true)

  local function pct(p)
    if not p or p < 0 then return "" end
    if p == 0 then return "under 0.1%" end
    return NS.f1(p):gsub("%.0$", "") .. "%"
  end
  -- what a dungeon holds for you: items, picks you still need, BiS and plan items
  local function tally(d, cx, all)
    local t = {items = 0, need = 0, bis = 0, plan = 0, have = 0}
    local seen = {}
    for _, b in ipairs(d.b) do
      for _, e in ipairs(b.i) do
        if not seen[e[1]] then
          seen[e[1]] = true
          local x = NS.dungeonItem(e[1], cx)
          if x and (all or x.use) then
            t.items = t.items + 1
            if x.use and x.pick and not x.have then t.need = t.need + 1 end
            if x.bis then t.bis = t.bis + 1 end
            if x.plan then t.plan = t.plan + 1 end
            if x.have then t.have = t.have + 1 end
          end
        end
      end
    end
    return t
  end

  -- the dungeon you're in, if the page doesn't have one picked yet
  local function here()
    local name = GetInstanceInfo and GetInstanceInfo()
    if not name or name == "" then return nil end
    for _, d in ipairs(LIST) do if d.n == name or d.n:find(name, 1, true) == 1 then return d.n end end
  end

  function P:Refresh()
    local DB = NS.DB()
    local all, picks = DB.cfg.dgAll, DB.cfg.dgPicks
    fMine:SetOn(not all); fPick:SetOn(picks and true or false)
    sel = sel or here() or DB.cfg.dungeon or (LIST[1] and LIST[1].n)
    local cx = context()
    local cur
    for _, b in ipairs(navs) do
      local on = b.d.n == sel
      if on then cur = b.d end
      b.sel:SetShown(on)
      local c = on and C.gold or C.text
      b.t:SetTextColor(c[1], c[2], c[3])
      local t = tally(b.d, cx, all)
      b.c:SetText(t.need > 0 and tostring(t.need) or "")
      b.tip = t.need > 0 and string.format("%d item%s for %s you don't have yet.", t.need, t.need == 1 and "" or "s", cx.gname) or nil
    end
    if not cur then
      hn:SetText("No loot data"); hi:SetText(""); empty:SetText("This build of Leon's Academy has no dungeon loot.")
      empty:Show()
      for _, r in ipairs(bPool) do r:Hide() end
      for _, r in ipairs(iPool) do r:Hide() end
      list:SetContentHeight(40)
      return
    end
    local t = tally(cur, cx, all)
    hn:SetText(cur.n .. (cur.raid and (GREY .. "  raid|r") or ""))
    local parts = {string.format("%d boss%s  ·  %d item%s", #cur.b, #cur.b == 1 and "" or "es", t.items, t.items == 1 and "" or "s")}
    if t.need > 0 then table.insert(parts, GOLD .. t.need .. " for " .. cx.gname .. " to get|r") end
    if t.bis > 0 then table.insert(parts, t.bis .. " BiS") end
    if t.plan > 0 then table.insert(parts, PINK .. t.plan .. " in your plan|r") end
    if t.have > 0 then table.insert(parts, GREEN .. t.have .. " collected|r") end
    hi:SetText(table.concat(parts, "  ·  "))

    local yy, nb, ni = 0, 0, 0
    for _, g in ipairs(NS.dungeonLoot(cur, cx, all, picks)) do
      local b, rows = g.boss, g.rows
      do
        nb = nb + 1
        local h = bossRow(nb)
        h:SetPoint("TOPLEFT", 0, -yy)
        h.n:SetText(b.n)
        h.info:SetText(b.k and string.format("%d item%s  ·  chances from %s kills", #rows, #rows == 1 and "" or "s", K.num(b.k)) or string.format("%d item%s", #rows, #rows == 1 and "" or "s"))
        yy = yy + 28
        for _, x in ipairs(rows) do
          ni = ni + 1
          local r = itemRow(ni)
          r:SetPoint("TOPLEFT", 0, -yy)
          local it = x.it
          r.icon:SetItem(K.iconOf(it.id), it.q); r.icon.id = it.id
          r.n:SetText((x.use and K.qhex(it.q) or GREY) .. (x.base and (x.base .. GREY .. "  random bonus|r") or it.n) .. "|r")
          r.k:SetText(NS.itemKind(it))
          r.m:SetText(NS.dungeonMarks(x, cx, PINK))
          r.p:SetText(pct(x.p))
          local key = x.key
          r.farm:SetOn(x.star)
          r.farm:SetShown(x.use)
          r.farm:SetScript("OnClick", function()
            local stars = NS.DB().stars
            if x.star then for _, k in ipairs(x.keys) do stars[k] = nil end else stars[key] = true end
            NS.refreshAll()
          end)
          yy = yy + 24
        end
        yy = yy + 8
      end
    end
    for i = nb + 1, #bPool do bPool[i]:Hide() end
    for i = ni + 1, #iPool do iPool[i]:Hide() end
    if nb == 0 then
      empty:SetText(picks and ("Nothing here is a pick for " .. cx.gname .. ". Turn off Goal picks to see all of it.")
        or "Nothing here your class can use. Turn off Usable by me to see all of it.")
      empty:Show()
      yy = 40
    else
      empty:Hide()
    end
    list:SetContentHeight(yy)
  end
  P.select = function(name) sel = name; NS.DB().cfg.dungeon = name; P:Refresh() end
  return P
end
