-- Leon's Academy: the Tiered sets, Pre-Raid .5 and Dungeon sets pages, checklists of sections you open and close.
--  * Tiered sets (Dungeon sets before 2.9.18): for a class, Tier 0 (Dungeon Set 1), Tier 0.5 (Dungeon Set 2, the version for your spec) and its
--    bonuses. A piece is ticked when it's in your bags, bank or worn, or when you tick it.
--  * Dungeon sets (Other dungeon sets before 2.9.18): every other level 50-60 dungeon set (Scholomance's class sets, Ironweave, the Postmaster and
--    the rest, the ones new in Forever), the same way.
--  * Pre-Raid .5 (once "Upgrade chain", then "Tier 0.5 quests"): the four parts that turn Tier 0 into Tier 0.5, each with what you get and
--    hand in, a shopping list (with how many you carry) and its steps. A step ticks itself when the game says its quest
--    (or a later one in the part) is done; a part whose last quest is done ticks everything in it.
-- Data: DungeonSetsData.lua (tools/build_dungeon_sets.py); the other sets' items from Data.lua, their bonuses from the
-- game's own tooltips.
local ADDON, NS = ...

local SLOTNAME = {head = "Head", shoulder = "Shoulders", chest = "Chest", wrist = "Wrists", hands = "Hands", waist = "Waist",
  legs = "Legs", feet = "Feet", neck = "Neck", back = "Back", finger = "Ring", trinket = "Trinket", mh = "Main hand",
  oh = "Off hand", ranged = "Ranged"}
-- stat keys as items.json has them, in the order the page lists them
local STATS = {
  {"df", "Defense"}, {"st", "Sta"}, {"sr", "Str"}, {"ag", "Agi"}, {"in", "Int"}, {"sv", "Spi"},
  {"sp", "Spell dmg"}, {"hl", "Healing"}, {"hd", "Holy dmg"}, {"ap", "AP"}, {"hi", "Hit", true}, {"cr", "Crit", true},
  {"ex", "Exp", true}, {"dg", "Dodge", true}, {"pa", "Parry", true}, {"bl", "Block", true}, {"bv", "Block value"},
  {"mp", "Mp5"}, {"h5", "Hp5"}, {"pn", "Spell pen"}, {"wd", "Weapon dmg"}, {"ba", "Bonus armor"},
}

local function statText(st, n)
  local out = {}
  for _, s in ipairs(STATS) do
    local v = st[s[1]]
    if v and v ~= 0 then
      local num = s[3] and (string.format("%.1f", v):gsub("%.0$", "") .. "%") or tostring(math.floor(v + 0.5))
      table.insert(out, "+" .. num .. " " .. s[2])
      if n and #out >= n then break end
    end
  end
  return table.concat(out, "  ")
end
NS.dungeonSetStatText = statText

local function have(id)
  local ok, n = pcall(function()
    if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(id, true) end
    if GetItemCount then return GetItemCount(id, true) end
  end)
  if ok and type(n) == "number" and n > 0 then return true end
  local ok2, eq = pcall(function() return IsEquippedItem and IsEquippedItem(id) end)
  return ok2 and eq == true
end

-- the version that fits your spec: the first whose specs (and role, for Feral) match
local function defaultVersion(c)
  local ok, s = pcall(function() return NS.spec and NS.spec() end)
  if not ok or type(s) ~= "table" then return 1 end
  local firstName
  for i, v in ipairs(c.versions) do
    for _, n in ipairs(v.specs or {}) do
      if n == s.name then
        if not v.role or v.role == s.role then return i end
        firstName = firstName or i
      end
    end
  end
  return firstName or 1
end

-- a quest is done when the game flags any of its ids (Alliance and Horde, or each class's, have their own)
local function questDone(ids)
  for _, id in ipairs(ids or {}) do
    local ok, done = pcall(function()
      if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then return C_QuestLog.IsQuestFlaggedCompleted(id) end
      if IsQuestFlaggedCompleted then return IsQuestFlaggedCompleted(id) end
    end)
    if ok and done == true then return true end
  end
  return false
end
NS.dungeonQuestDone = questDone

-- a set's bonuses, read from the game's tooltip of one of its pieces ("(2) Set: ..."), one line per piece count.
-- The game fills a bonus's text in from its spell, which it may not have loaded on the first read: such a line comes
-- back as "(3) Set: " with nothing after it. Those are left out and the read isn't kept, so the next draw reads again
-- (incomplete = true tells the page to ask once more in a moment). Two bonuses at one count share its line.
local bonusCache = {}
local function bonusLine(t)
  if type(t) ~= "string" then return nil end
  t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  local n, b = t:match("^%s*%((%d+)%)%s*Set:(.*)$")
  if not n then return nil end
  return tonumber(n), (b:gsub("^%s+", ""):gsub("%s+$", ""))
end
local function liveBonuses(id)
  if bonusCache[id] then return bonusCache[id], false end
  local out, incomplete = {}, false
  local ok = pcall(function()
    local lines = {}
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
      local d = C_TooltipInfo.GetItemByID(id)
      for _, l in ipairs(d and d.lines or {}) do table.insert(lines, l.leftText or "") end
    end
    local byN, order = {}, {}
    for _, t in ipairs(lines) do
      local n, b = bonusLine(t)
      if n then
        if not byN[n] then byN[n] = {}; table.insert(order, n) end
        if b == "" then incomplete = true
        else
          local dup = false
          for _, x in ipairs(byN[n]) do if x == b then dup = true end end
          if not dup then table.insert(byN[n], b) end
        end
      end
    end
    table.sort(order)
    for _, n in ipairs(order) do
      local parts = {}
      for _, b in ipairs(byN[n]) do table.insert(parts, b:find("[%.!]$") and b or (b .. ".")) end
      if #parts > 0 then table.insert(out, {n = n, t = table.concat(parts, " ")}) end
    end
  end)
  if not ok then incomplete = true end
  if incomplete and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
  if ok and #out > 0 and not incomplete then bonusCache[id] = out end
  return out, incomplete
end
NS.dungeonSetBonuses = liveBonuses

-- how many of an item you carry (bags and bank), by name; nil when the game can't say
local function countOf(name)
  local base = type(name) == "number" and name or (name:gsub("%s*%b()", ""))
  local ok, n = pcall(function()
    if C_Item and C_Item.GetItemCount then return C_Item.GetItemCount(base, true) end
    if GetItemCount then return GetItemCount(base, true) end
  end)
  return ok and type(n) == "number" and n or nil
end

local function store()
  local cfg = NS.DB().cfg
  cfg.dsets = cfg.dsets or {}
  cfg.dsets.open = cfg.dsets.open or {}
  cfg.dsets.ticks = cfg.dsets.ticks or {}
  return cfg.dsets
end

-- ---------------------------------------------------------------- a checklist of sections, opened and closed
-- One per page. begin(), then head / item / step / text lines in order, then finish(). Lines are pooled buttons,
-- reused on every draw. open[key] keeps which sections are open (saved), ticks[key] what you ticked by hand.
local function checklist(K, parent, W, H, store)
  local C = K.C
  local GREEN, MUTE = "|cff4fe0a0", "|cffaaaaaa"
  local list, child = K.scroller(parent, W, H)
  local L = {list = list, pool = {}, n = 0, y = 0, W = W - 12}
  local function line()
    L.n = L.n + 1
    local r = L.pool[L.n]
    if not r then
      r = CreateFrame("Button", nil, child)
      r.bg = K.tex(r, "BACKGROUND", C.card2 or C.card, 0); r.bg:SetAllPoints()
      r.hl = K.tex(r, "HIGHLIGHT", {1, 1, 1}, 0.04); r.hl:SetAllPoints()
      r.arrow = r:CreateTexture(nil, "ARTWORK"); r.arrow:SetSize(14, 14)
      r.box = CreateFrame("Button", nil, r); r.box:SetSize(16, 16)
      r.box.bg = K.tex(r.box, "BACKGROUND", C.card2 or C.card); r.box.bg:SetAllPoints()
      K.border(r.box, C.line, 0.6)
      r.box.check = r.box:CreateTexture(nil, "OVERLAY"); r.box.check:SetAllPoints(); r.box.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
      r.ic = K.itemIcon(r, 30); r.ic:EnableMouse(true)
      r.ic:SetScript("OnEnter", function(self) if self.id then K.showItemTip(self, self.id) end end)
      r.ic:SetScript("OnLeave", K.hideTip)
      r.t1 = K.text(r, 12, C.text); r.t1:SetJustifyH("LEFT"); r.t1:SetWordWrap(false)
      r.t2 = K.text(r, 10, C.mute); r.t2:SetJustifyH("LEFT"); r.t2:SetWordWrap(true)
      r.tr = K.text(r, 11, C.gold); r.tr:SetJustifyH("RIGHT")
      L.pool[L.n] = r
    end
    for _, f in ipairs({r.arrow, r.box, r.ic, r.t1, r.t2, r.tr}) do f:Hide() end
    r.bg:SetAlpha(0)
    r:SetScript("OnClick", nil); r.box:SetScript("OnClick", nil)
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -L.y); r:SetWidth(L.W)
    r:Show()
    return r
  end
  local function wrapH(fs, w, s, size)
    fs:SetWidth(w); fs:SetText(s or "")
    local h = fs.GetStringHeight and fs:GetStringHeight()
    if type(h) ~= "number" or h <= 0 then
      local per = math.max(1, math.floor(w / (size * 0.5)))
      h = math.ceil(#(s or "") / per) * (size + 3)
    end
    return h
  end
  function L.begin() L.n, L.y = 0, 0 end
  function L.isOpen(key, default) local v = store().open[key]; if v == nil then return default end return v end
  -- a section heading: click to open or close; right = progress ("3/8")
  function L.head(key, title, right, default, level)
    local open = L.isOpen(key, default)
    local r = line()
    local x = (level or 0) * 14
    r:SetHeight(26)
    r.bg:SetAlpha(level and level > 0 and 0.35 or 0.7)
    r.arrow:SetTexture(open and "Interface\\Buttons\\UI-MinusButton-Up" or "Interface\\Buttons\\UI-PlusButton-Up")
    r.arrow:ClearAllPoints(); r.arrow:SetPoint("LEFT", 6 + x, 0); r.arrow:Show()
    r.t1:SetFont(level and level > 0 and K.FONT or K.TITLEFONT, level and level > 0 and 12 or 14, "")
    r.t1:ClearAllPoints(); r.t1:SetPoint("LEFT", 26 + x, 0); r.t1:SetPoint("RIGHT", -70, 0); r.t1:SetText(title); r.t1:Show()
    r.tr:ClearAllPoints(); r.tr:SetPoint("RIGHT", -8, 0); r.tr:SetText(right or ""); r.tr:Show()
    r:SetScript("OnClick", function() store().open[key] = not open; L.redraw() end)
    L.y = L.y + 28
    return open
  end
  -- a plain group label (not a section)
  function L.label(s)
    local r = line()
    r:SetHeight(20)
    r.t1:SetFont(K.FONT, 10, ""); r.t1:ClearAllPoints(); r.t1:SetPoint("LEFT", 8, -2); r.t1:SetPoint("RIGHT", -8, 0)
    r.t1:SetText(MUTE .. string.upper(s) .. "|r"); r.t1:Show()
    L.y = L.y + 20
  end
  -- a checkbox line: done = auto (from the game) or ticked by hand (key in ticks); it = an item to show
  function L.check(key, auto, title, sub, right, it, indent)
    local r = line()
    local x = 8 + (indent or 0) * 14
    local ticked = store().ticks[key] and true or false
    local done = auto or ticked
    r.box:ClearAllPoints(); r.box:SetPoint("TOPLEFT", x, -(it and 8 or 3)); r.box:Show()
    r.box.check:SetShown(done)
    r.box.check:SetVertexColor(auto and 0.3 or 1, auto and 1 or 0.85, auto and 0.45 or 0.2)
    r.box:SetScript("OnClick", function() if not auto then store().ticks[key] = not ticked or nil; L.redraw() end end)
    local tx = x + 24
    if it then
      r.ic:ClearAllPoints(); r.ic:SetPoint("TOPLEFT", tx, -2); r.ic:SetSize(30, 30)
      r.ic.id = it.id; r.ic:SetItem(K.iconOf(it.id), it.q); r.ic:Show()
      tx = tx + 36
    end
    r.t1:SetFont(K.FONT, 12, ""); r.t1:ClearAllPoints(); r.t1:SetPoint("TOPLEFT", tx, -3); r.t1:SetPoint("RIGHT", -90, 0)
    r.t1:SetText((done and (GREEN .. "") or "") .. title .. (done and "|r" or "")); r.t1:Show()
    r.tr:ClearAllPoints(); r.tr:SetPoint("TOPRIGHT", -8, -4); r.tr:SetText(right or ""); r.tr:Show()
    local h = 18
    if sub and sub ~= "" then
      r.t2:ClearAllPoints(); r.t2:SetPoint("TOPLEFT", tx, -19)
      h = 19 + wrapH(r.t2, L.W - tx - 12, sub, 10); r.t2:Show()
    end
    h = math.max(h, it and 36 or 20) + 4
    r:SetHeight(h)
    r:SetScript("OnClick", function() r.box:Click() end)
    L.y = L.y + h
    return done
  end
  -- wrapped text inside a section
  function L.text(s, col, indent)
    local r = line()
    local x = 8 + (indent or 0) * 14
    r.t2:SetTextColor((col or C.mute)[1], (col or C.mute)[2], (col or C.mute)[3])
    r.t2:ClearAllPoints(); r.t2:SetPoint("TOPLEFT", x, -2)
    local h = wrapH(r.t2, L.W - x - 8, s, 10) + 6
    r.t2:Show()
    r:SetHeight(h)
    L.y = L.y + h
    r.t2Reset = true
  end
  -- a line you click to do something (a link-coloured title and a hint)
  function L.action(title, sub, fn, indent)
    local r = line()
    local x = 8 + (indent or 0) * 14
    r.bg:SetAlpha(0.25)
    r.t1:SetFont(K.FONT, 12, ""); r.t1:ClearAllPoints(); r.t1:SetPoint("TOPLEFT", x + 24, -4); r.t1:SetPoint("RIGHT", -8, 0)
    r.t1:SetText("|cff7fc8ff" .. title .. "|r"); r.t1:Show()
    local h = 22
    if sub and sub ~= "" then
      r.t2:ClearAllPoints(); r.t2:SetPoint("TOPLEFT", x + 24, -20)
      h = 20 + wrapH(r.t2, L.W - x - 36, sub, 10); r.t2:Show()
    end
    r:SetHeight(h + 4)
    r:SetScript("OnClick", function() fn(); L.redraw() end)
    L.y = L.y + h + 6
  end
  function L.gap(h) L.y = L.y + (h or 8) end
  function L.finish()
    for i = L.n + 1, #L.pool do L.pool[i]:Hide() end
    for i = 1, L.n do local r = L.pool[i]; if not r.t2Reset then r.t2:SetTextColor(C.mute[1], C.mute[2], C.mute[3]) end; r.t2Reset = nil end
    list:SetContentHeight(L.y + 8)
  end
  return L
end

-- a class picker on a left card, shared by both pages (cfg.dsets.cls)
local function classPicker(K, left, LW, S, y, onPick)
  local bw = math.floor((LW - 32 - 8) / 3)
  local cb = {}
  for i, cls in ipairs(S.order) do
    local b = K.button(left, S.classes[cls].name, bw, 22)
    b:SetPoint("TOPLEFT", 16 + ((i - 1) % 3) * (bw + 4), y - math.floor((i - 1) / 3) * 26)
    b:SetScript("OnClick", function() onPick(cls) end)
    cb[cls] = b
  end
  return cb
end


-- ---------------------------------------------------------------- page 1: Dungeon sets
function NS.makeDungeonSetsPage(K, P, W0, H0)
  local C = K.C
  local S = Bulwark_DungeonSets
  if not S then
    local t = K.text(P, 12, C.mute); t:SetPoint("TOPLEFT", 16, -16)
    t:SetText("DungeonSetsData.lua didn't load. Restart the game fully after updating the addon.")
    return
  end
  local GOLD, GREEN, MUTE = "|cffffd35a", "|cff4fe0a0", "|cffaaaaaa"
  local st = store()
  local o = {}
  local mine = NS.playerClass and NS.playerClass() or (UnitClass and select(2, UnitClass("player")))
  o.cls = (st.cls and S.classes[st.cls] and st.cls) or (mine and S.classes[mine] and mine) or S.order[1]

  local LW = 212
  local left = K.card(P, LW, H0, C.card)
  left:SetPoint("TOPLEFT")
  local lt = K.text(left, 18, C.text, "", K.TITLEFONT); lt:SetPoint("TOPLEFT", 16, -14); lt:SetText("Tiered sets")
  local ln = K.text(left, 11, C.mute); ln:SetPoint("TOPLEFT", 16, -42); ln:SetWidth(LW - 32); ln:SetWordWrap(true)
  ln:SetText("Tier 0 (Dungeon Set 1) and its Tier 0.5 upgrade for each class. Pieces you own tick themselves; tick the rest.")
  local l1 = K.label(left, "Class"); l1:SetPoint("TOPLEFT", 16, -104)
  local cb = classPicker(K, left, LW, S, -120, function(cls) o.cls = cls; o.ver = nil; st.cls = cls; st.ver = nil; o.draw() end)
  local l2 = K.label(left, "Tier 0.5 version"); l2:SetPoint("TOPLEFT", 16, -208)
  local vb = {}
  for i = 1, 4 do
    local b = K.button(left, "", LW - 32, 22)
    b:SetPoint("TOPLEFT", 16, -224 - (i - 1) * 25)
    b:SetScript("OnClick", function() o.ver = i; st.ver = i; o.draw() end)
    vb[i] = b
  end
  local prog = K.text(left, 11, C.text); prog:SetPoint("TOPLEFT", 16, -334); prog:SetWidth(LW - 32); prog:SetWordWrap(true); prog:SetSpacing(4)
  local bOther = K.button(left, "Dungeon sets", LW - 32, 24); bOther:SetPoint("BOTTOMLEFT", 16, 72)
  bOther:SetScript("OnClick", function() if NS.ui and NS.ui.open then NS.ui.open("osets") end end)
  local bChain = K.button(left, "Pre-Raid .5", LW - 32, 24, true); bChain:SetPoint("BOTTOMLEFT", 16, 44)
  bChain:SetScript("OnClick", function() if NS.ui and NS.ui.open then NS.ui.open("chain") end end)
  local foot = K.text(left, 10, C.mute); foot:SetPoint("BOTTOMLEFT", 16, 12); foot:SetWidth(LW - 32); foot:SetWordWrap(true)
  foot:SetText("Facts: Method.gg's guide. Items: WoWSims Forever. Set bonuses: the game's tooltips.")

  local RW = W0 - LW - 14
  local right = K.card(P, RW, H0, C.card)
  right:SetPoint("TOPLEFT", LW + 14, 0)
  local rt = K.text(right, 20, C.text, "", K.TITLEFONT); rt:SetPoint("TOPLEFT", 16, -14)
  local rs = K.text(right, 10, C.mute); rs:SetPoint("TOPLEFT", rt, "BOTTOMLEFT", 1, -2)
  local L = checklist(K, right, RW - 16, H0 - 70, store)
  L.list:SetPoint("TOPLEFT", 8, -62)

  local function srcOf(it) return table.concat(it.src or {"Source not in the database"}, "; ") end
  local function itemKey(id) return "item:" .. id end
  -- Auctionator's last scanned price, for pieces that sell (bind on equip)
  local function priceTag(id)
    local p = NS.ahPrice and NS.ahPrice(id)
    return p and ("|cffffd35a" .. NS.money(p) .. "|r") or ""
  end
  local function haveIt(id) return have(id) end
  -- a Tier 0 piece counts as owned when you have it, or the Tier 0.5 piece it becomes (any version, same slot):
  -- the Pre-Raid .5 quests take the Tier 0 piece, so owning the upgrade means you had it (2.9.18)
  local function upgradeOf(c, it)
    for _, v in ipairs(c.versions or {}) do
      for _, p in ipairs(v.pieces or {}) do if p.s == it.s and p.id and haveIt(p.id) then return p end end
    end
  end
  local function haveT0(c, it) return haveIt(it.id) or upgradeOf(c, it) ~= nil end
  o.haveT0 = haveT0

  function o.draw()
    st = store()
    local c = S.classes[o.cls]
    if not o.ver then o.ver = (st.cls == o.cls and st.ver and c.versions[st.ver]) and st.ver or defaultVersion(c) end
    if not c.versions[o.ver] then o.ver = 1 end
    local v = c.versions[o.ver]
    for cls, b in pairs(cb) do b:SetOn(cls == o.cls) end
    for i, b in ipairs(vb) do
      local vv = c.versions[i]
      b:SetShown(vv ~= nil)
      if vv then b:SetLabel(vv.name); b:SetOn(i == o.ver) end
    end
    rt:SetText(c.name .. " tiered sets")
    rs:SetText(string.upper(c.t0 .. "  >  " .. c.t05 .. "  ·  " .. v.name))
    L.begin()
    local done0, done05 = 0, 0
    -- Tier 0
    local function count(list, t0) local n = 0; for _, it in ipairs(list) do if (t0 and haveT0(c, it) or haveIt(it.id)) or st.ticks[itemKey(it.id)] then n = n + 1 end end; return n end
    done0, done05 = count(c.t0pieces, true), count(v.pieces)
    if L.head("t0", "Tier 0  ·  " .. c.t0, done0 .. "/" .. #c.t0pieces, true) then
      L.text("Dungeon Set 1. Wrists, belt and gloves are bind on equip; the rest bind on pickup. A piece you've already upgraded to Tier 0.5 counts as yours.", nil, 0)
      for _, it in ipairs(c.t0pieces) do
        local up = not haveIt(it.id) and upgradeOf(c, it) or nil
        L.check(itemKey(it.id), haveT0(c, it), K.qhex(it.q) .. it.n .. "|r",
          (SLOTNAME[it.s] or it.s) .. "  ·  " .. (up and (GREEN .. "Upgraded: you have " .. up.n .. "|r") or srcOf(it)), up and "" or priceTag(it.id), it, 0)
      end
    end
    L.gap(4)
    if L.head("t05", "Tier 0.5  ·  " .. c.t05 .. "  (" .. v.name .. ")", done05 .. "/" .. #v.pieces, true) then
      L.text("Dungeon Set 2: each piece is a Tier 0 piece traded in through the Pre-Raid .5 quests; the part is on the right.", nil, 0)
      for _, it in ipairs(v.pieces) do
        L.check(itemKey(it.id), haveIt(it.id), K.qhex(it.q) .. it.n .. "|r",
          (SLOTNAME[it.s] or it.s) .. "  ·  ilvl " .. (it.l or 0) .. "  " .. statText(it.st) .. (it.fx and ("  " .. GOLD .. it.fx .. "|r") or ""),
          "Part " .. (it.part or "?"), it, 0)
      end
    end
    L.gap(4)
    if L.head("t05b", "Tier 0.5 set bonuses", #c.bonuses .. "", false) then
      for _, b in ipairs(c.bonuses) do L.text(GOLD .. "(" .. b.n .. ")|r  " .. b.t, C.text, 0) end
      for _, n in ipairs(S.notes or {}) do L.text(n, nil, 0) end
    end
    L.finish()
    prog:SetText(string.format("Tier 0: %d of 8\nTier 0.5: %d of 8", done0, done05))
    o.prog = prog
  end
  o.redraw = o.draw
  L.redraw = function() o.draw() end
  P.Refresh = o.draw
  o.draw()
  NS.__dsets = o
end

-- ---------------------------------------------------------------- page 2: Pre-Raid .5
function NS.makeChainPage(K, P, W0, H0)
  local C = K.C
  local S = Bulwark_DungeonSets
  if not S then return end
  local GOLD, GREEN, MUTE = "|cffffd35a", "|cff4fe0a0", "|cffaaaaaa"
  local st = store()
  local o = {}
  local mine = NS.playerClass and NS.playerClass() or (UnitClass and select(2, UnitClass("player")))
  o.cls = (st.cls and S.classes[st.cls] and st.cls) or (mine and S.classes[mine] and mine) or S.order[1]

  local LW = 212
  local left = K.card(P, LW, H0, C.card)
  left:SetPoint("TOPLEFT")
  local lt = K.text(left, 18, C.text, "", K.TITLEFONT); lt:SetPoint("TOPLEFT", 16, -14); lt:SetText("Pre-Raid .5")
  local ln = K.text(left, 11, C.mute); ln:SetPoint("TOPLEFT", 16, -42); ln:SetWidth(LW - 32); ln:SetWordWrap(true)
  ln:SetText("Tier 0 to Tier 0.5 in four parts. Steps, parts and the shopping list follow your quests, bags, bank and gear.")
  local l1 = K.label(left, "Class"); l1:SetPoint("TOPLEFT", 16, -104)
  local cb = classPicker(K, left, LW, S, -120, function(cls) o.cls = cls; st.cls = cls; st.ver = nil; o.draw() end)
  local l2 = K.label(left, "Progress"); l2:SetPoint("TOPLEFT", 16, -208)
  local prog = K.text(left, 12, C.text); prog:SetPoint("TOPLEFT", 16, -226); prog:SetWidth(LW - 32); prog:SetWordWrap(true); prog:SetSpacing(4)
  -- Clear and sync: drop your own ticks and read it all again from the game (quests, bags and bank, what you wear,
  -- your gold), asking the game to load any item it hasn't yet
  function o.sync()
    if C_Item and C_Item.RequestLoadItemDataByID then
      local ids = {}
      for _, p in ipairs(S.parts) do for _, it in ipairs(p.shop or {}) do if it.id then ids[it.id] = true end end end
      local c = S.classes[o.cls]
      for _, v in ipairs(c and c.versions or {}) do for _, it in ipairs(v.pieces or {}) do if it.id then ids[it.id] = true end end end
      for id in pairs(ids) do pcall(C_Item.RequestLoadItemDataByID, id) end
    end
    o.draw()
  end
  local bReset = K.button(left, "Clear and sync", LW - 32, 22); bReset:SetPoint("BOTTOMLEFT", 16, 72)
  bReset:SetScript("OnClick", function()
    st = store()
    for k in pairs(st.ticks) do if k:find("^chain:") or k:find("^shop:") then st.ticks[k] = nil end end
    o.sync()
  end)
  o.bSync = bReset
  -- the page follows the game while it's open: a quest handed in, an item looted or banked, gear or gold changing
  local ev = CreateFrame("Frame")
  for _, e in ipairs({"QUEST_TURNED_IN", "QUEST_LOG_UPDATE", "BAG_UPDATE_DELAYED", "PLAYERBANKSLOTS_CHANGED",
    "BANKFRAME_OPENED", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_MONEY"}) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", function()
    if o.waiting or not (P.IsShown and P:IsShown()) then return end
    o.waiting = true
    local function go() o.waiting = nil; if P:IsShown() then o.draw() end end
    if C_Timer and C_Timer.After then C_Timer.After(0.5, go) else go() end
  end)
  o.ev, o.page = ev, P
  local bSets = K.button(left, "Tiered sets", LW - 32, 24, true); bSets:SetPoint("BOTTOMLEFT", 16, 44)
  bSets:SetScript("OnClick", function() if NS.ui and NS.ui.open then NS.ui.open("dsets") end end)
  local foot = K.text(left, 10, C.mute); foot:SetPoint("BOTTOMLEFT", 16, 12); foot:SetWidth(LW - 32); foot:SetWordWrap(true)
  foot:SetText("Steps and costs: Method.gg's guide, in our words. Quest ids tick the steps.")

  local RW = W0 - LW - 14
  local right = K.card(P, RW, H0, C.card)
  right:SetPoint("TOPLEFT", LW + 14, 0)
  local rt = K.text(right, 20, C.text, "", K.TITLEFONT); rt:SetPoint("TOPLEFT", 16, -14)
  local rs = K.text(right, 10, C.mute); rs:SetPoint("TOPLEFT", rt, "BOTTOMLEFT", 1, -2)
  local L = checklist(K, right, RW - 16, H0 - 70, store)
  L.list:SetPoint("TOPLEFT", 8, -62)

  function o.draw()
    st = store()
    local c = S.classes[o.cls]
    local ver = (st.ver and c.versions[st.ver]) and st.ver or defaultVersion(c)
    local v = c.versions[ver] or c.versions[1]
    for cls, b in pairs(cb) do b:SetOn(cls == o.cls) end
    rt:SetText("Tier 0  >  Tier 0.5")
    rs:SetText(string.upper(c.name .. "  ·  " .. c.t0 .. " into " .. c.t05 .. " (" .. v.name .. ")"))
    local got, old = {}, {}
    for _, it in ipairs(v.pieces) do got[it.s] = it end
    for _, it in ipairs(c.t0pieces) do old[it.s] = it end
    L.begin()
    local lines = {}
    o.parts = {}
    for _, p in ipairs(S.parts) do
      local done, total = 0, #p.steps
      local stepDone = {}
      -- each part's quests go in order: a quest the game says is done means every step before it is done too, and
      -- the part's last quest done means the whole part is, so its gold and shopping list tick themselves (handed in)
      local qDone, later = {}, false
      for i = total, 1, -1 do later = later or questDone(p.steps[i].ids); qDone[i] = later end
      -- the part is also done when you have its Tier 0.5 pieces (any version of your class's set), in your bags,
      -- the bank or on you: then every step and the shopping list behind it is too
      local pieces = false
      for _, vv in ipairs(c.versions) do
        local all = p.slots and #p.slots > 0
        for _, s in ipairs(p.slots or {}) do
          local it
          for _, x in ipairs(vv.pieces) do if x.s == s then it = x end end
          if not (it and it.id and have(it.id)) then all = false end
        end
        if all then pieces = true end
      end
      if pieces then for i = 1, total do qDone[i] = true end end
      local partDone = qDone[total] or false
      for i, s in ipairs(p.steps) do
        local auto = qDone[i]
        stepDone[i] = auto or st.ticks["chain:" .. p.n .. ":" .. i .. ":" .. (s.by and o.cls or "")] and true or false
        if stepDone[i] then done = done + 1 end
      end
      local shopTicked, shopN = 0, 0
      if p.gold then
        shopN = shopN + 1
        if partDone or (GetMoney and GetMoney() or 0) >= p.gold * 10000 or st.ticks["shop:" .. p.n .. ":gold"] then shopTicked = shopTicked + 1 end
      end
      for i, item in ipairs(p.shop or {}) do
        shopN = shopN + 1
        local n = item.id and countOf(item.id) or nil
        if partDone or (n and n >= item.c) or st.ticks["shop:" .. p.n .. ":" .. i] then shopTicked = shopTicked + 1 end
      end
      o.parts[p.n] = {done = partDone, steps = done, total = total, shop = shopTicked, shopN = shopN}
      table.insert(lines, string.format("%sPart %d  ·  %s|r  %d/%d", done == total and GREEN or "", p.n, p.name, done, total))
      local open = L.head("part" .. p.n, "Part " .. p.n .. "  ·  " .. p.name, done .. "/" .. total, done < total)
      if open then
        local gives, hands = {}, {}
        for _, s in ipairs(p.slots or {}) do
          if got[s] then table.insert(gives, K.qhex(got[s].q) .. got[s].n .. "|r") end
          if old[s] then table.insert(hands, K.qhex(old[s].q) .. old[s].n .. "|r") end
        end
        L.text(GOLD .. "You get|r  " .. table.concat(gives, ", "), C.text, 0)
        L.text(GOLD .. "You hand in|r  " .. table.concat(hands, ", "), C.text, 0)
        local facts = {}
        if p.level then table.insert(facts, p.level) end
        if p.cost then table.insert(facts, p.cost) end
        if p.unlocks then table.insert(facts, "unlocks the " .. p.unlocks) end
        if #facts > 0 then L.text(table.concat(facts, "  ·  "), nil, 0) end
        if (p.shop and #p.shop > 0) or p.gold then
          -- what's still to buy, priced from Auctionator's last scan where it has one
          local rows, cost, priced, toBuy = {}, 0, 0, {}
          for i, item in ipairs(p.shop or {}) do
            local n = item.id and countOf(item.id) or nil
            local need = partDone and 0 or math.max(0, item.c - (n or 0))
            local price, age = NS.ahPrice and NS.ahPrice(item.id)
            if price and need > 0 then cost = cost + price * need; priced = priced + 1; table.insert(toBuy, item.n) end
            rows[i] = {n = n, need = need, price = price, age = age}
          end
          local headRight = cost > 0 and ("about " .. NS.money(cost) .. " to buy") or ""
          if L.head("shop" .. p.n, "Shopping list", headRight, true, 1) then
            if p.gold then
              local money = GetMoney and GetMoney() or 0
              local enough = money >= p.gold * 10000
              L.check("shop:" .. p.n .. ":gold", enough or partDone, GOLD .. p.gold .. " gold|r", "Quest fees and vendor items in this part.",
                partDone and (GREEN .. "paid|r") or ((enough and GREEN or MUTE) .. "have " .. (NS.money and NS.money(money) or math.floor(money / 10000) .. "g") .. "|r"), nil, 1)
            end
            for i, item in ipairs(p.shop or {}) do
              local r = rows[i]
              local enough = partDone or (r.n and r.n >= item.c)
              local sub = {}
              if item.note then table.insert(sub, item.note) end
              if r.price then
                table.insert(sub, "Auction house " .. NS.money(r.price) .. " each" ..
                  (r.need > 0 and item.c > 1 and (", " .. NS.money(r.price * r.need) .. " for the " .. r.need .. " you need") or "") ..
                  (r.age and r.age > 0 and (MUTE .. " (scanned " .. r.age .. (r.age == 1 and " day" or " days") .. " ago)|r") or ""))
              end
              L.check("shop:" .. p.n .. ":" .. i, enough and true or false, item.c .. "  " .. item.n, table.concat(sub, "  ·  "),
                partDone and (GREEN .. "handed in|r") or (r.n and ((enough and GREEN or MUTE) .. "have " .. r.n .. "|r") or ""), item.id and {id = item.id} or nil, 1)
            end
            if #toBuy > 0 and NS.ahSearch then
              local can, why = NS.ahCanSearch()
              L.action("Search the auction house for " .. #toBuy .. (#toBuy == 1 and " item" or " items") .. " you still need",
                can and "Opens your auction house addon's shopping search with them." or ("Auction house search: " .. tostring(why) .. "."),
                function() NS.ahSearch(toBuy) end, 1)
            end
          end
        end
        if L.head("steps" .. p.n, "Steps", done .. "/" .. total, true, 1) then
          for i, s in ipairs(p.steps) do
            local d = s.by and s.by[o.cls] or s
            local key = "chain:" .. p.n .. ":" .. i .. ":" .. (s.by and o.cls or "")
            local auto = qDone[i]
            L.check(key, auto, i .. ".  " .. s.q .. ((d.where and d.where ~= "") and (MUTE .. "  ·  " .. d.where .. "|r") or ""),
              d["do"], auto and (GREEN .. "done|r") or "", nil, 1)
          end
        end
      end
      L.gap(6)
    end
    L.finish()
    prog:SetText(table.concat(lines, "\n"))
  end
  L.redraw = function() o.draw() end
  P.Refresh = o.draw
  o.draw()
  NS.__dchain = o
end

-- ---------------------------------------------------------------- page 3: Dungeon sets (once Other dungeon sets)
-- Every other level 50-60 dungeon set (Scholomance's class sets, Ironweave, the Postmaster and the rest, Forever's own),
-- by group: pieces, where they drop, auction prices, the game's own set bonus text, and a have-checklist.
-- (2.9.49) the same page shows PvP, crafted and world sets: opt names the page and gives its sets ({name, ids, group,
-- note}) as a function, worked out from the item data when the page draws
local function setListPage(K, P, W0, H0, opt)
  local C = K.C
  local S = Bulwark_DungeonSets
  if not (S and S.classes) then return end
  local GOLD, MUTE = "|cffffd35a", "|cffaaaaaa"
  local st = store()
  local o = {}
  local id = opt.id
  local function allKey() return id == "x" and "allSets" or ("all_" .. id) end
  local mine = NS.playerClass and NS.playerClass() or (UnitClass and select(2, UnitClass("player")))
  o.cls = (st.cls and S.classes[st.cls] and st.cls) or (mine and S.classes[mine] and mine) or S.order[1]

  local LW = 212
  local left = K.card(P, LW, H0, C.card)
  left:SetPoint("TOPLEFT")
  local lt = K.text(left, 18, C.text, "", K.TITLEFONT); lt:SetPoint("TOPLEFT", 16, -14); lt:SetText(opt.title)
  local ln = K.text(left, 11, C.mute); ln:SetPoint("TOPLEFT", 16, -42); ln:SetWidth(LW - 32); ln:SetWordWrap(true)
  ln:SetText(opt.note)
  local l1 = K.label(left, "Class"); l1:SetPoint("TOPLEFT", 16, -104)
  local cb = classPicker(K, left, LW, S, -120, function(cls) o.cls = cls; st.cls = cls; st.ver = nil; o.draw() end)
  local l2 = K.label(left, "Show"); l2:SetPoint("TOPLEFT", 16, -208)
  local fit = K.button(left, "", LW - 32, 22); fit:SetPoint("TOPLEFT", 16, -224)
  fit:SetScript("OnClick", function() st[allKey()] = not st[allKey()]; o.draw() end)
  local bOpen = K.button(left, "Open all", math.floor((LW - 36) / 2), 22); bOpen:SetPoint("TOPLEFT", 16, -250)
  local bShut = K.button(left, "Close all", math.floor((LW - 36) / 2), 22); bShut:SetPoint("LEFT", bOpen, "RIGHT", 4, 0)
  bOpen:SetScript("OnClick", function() for _, e in ipairs(opt.sets()) do st.open[id .. ":" .. e.name] = true end; o.draw() end)
  bShut:SetScript("OnClick", function() for _, e in ipairs(opt.sets()) do st.open[id .. ":" .. e.name] = false end; o.draw() end)
  -- (2.9.50) PvP sets: your faction's only, unless you ask for the other's too
  local myFac, otherFac
  local facKey = "fac_" .. id
  if opt.faction then
    o.bFac = K.button(left, "", LW - 32, 22); o.bFac:SetPoint("TOPLEFT", 16, -276)
    o.bFac:SetScript("OnClick", function() st[facKey] = not st[facKey]; o.draw() end)
  end
  local prog = K.text(left, 11, C.text); prog:SetPoint("TOPLEFT", 16, o.bFac and -306 or -290); prog:SetWidth(LW - 32); prog:SetWordWrap(true); prog:SetSpacing(4)
  if opt.back then
    local bSets = K.button(left, opt.back[2], LW - 32, 24, true); bSets:SetPoint("BOTTOMLEFT", 16, 44)
    bSets:SetScript("OnClick", function() if NS.ui and NS.ui.open then NS.ui.open(opt.back[1]) end end)
  end
  local foot = K.text(left, 10, C.mute); foot:SetPoint("BOTTOMLEFT", 16, 12); foot:SetWidth(LW - 32); foot:SetWordWrap(true)
  foot:SetText(opt.foot or "Items: WoWSims Forever. Set bonuses: the game's tooltips. Prices: your auction house addon's last scan.")

  local RW = W0 - LW - 14
  local right = K.card(P, RW, H0, C.card)
  right:SetPoint("TOPLEFT", LW + 14, 0)
  local rt = K.text(right, 20, C.text, "", K.TITLEFONT); rt:SetPoint("TOPLEFT", 16, -14)
  local rs = K.text(right, 10, C.mute); rs:SetPoint("TOPLEFT", rt, "BOTTOMLEFT", 1, -2)
  local L = checklist(K, right, RW - 16, H0 - 70, store)
  L.list:SetPoint("TOPLEFT", 8, -62)

  local function itemKey(iid) return "item:" .. iid end
  local function priceTag(iid)
    local p = NS.ahPrice and NS.ahPrice(iid)
    return p and (GOLD .. NS.money(p) .. "|r") or ""
  end

  function o.draw()
    st = store()
    local c = S.classes[o.cls]
    local all = st[allKey()]
    for cls, b in pairs(cb) do b:SetOn(cls == o.cls) end
    fit:SetLabel(all and ("Showing every " .. opt.word) or "Only sets a " .. c.name .. " wears")
    fit:SetOn(not all)
    rt:SetText(opt.title)
    -- your faction, read as the page draws (nil before the game says: then every set shows)
    myFac = UnitFactionGroup and UnitFactionGroup("player") or nil
    otherFac = myFac == "Horde" and "Alliance" or (myFac == "Alliance" and "Horde" or nil)
    local filt = o.bFac and otherFac
    if o.bFac then o.bFac:SetShown(otherFac ~= nil) end
    local both = filt and st[facKey]
    if filt then o.bFac:SetLabel(both and ("Showing " .. otherFac .. " sets too") or ("Show " .. otherFac .. " sets too")); o.bFac:SetOn(both and true or false) end
    rs:SetText(string.upper((all and "every set" or ("for a " .. c.name)) .. "  ·  " .. opt.sub .. (filt and not both and ("  ·  " .. myFac) or "")))
    L.begin()
    local group
    local shown, full, lines = 0, 0, {}
    for _, e in ipairs(opt.sets()) do
      local items = {}
      for _, iid in ipairs(e.ids) do local it = Bulwark_Data and Bulwark_Data.items and Bulwark_Data.items[tostring(iid)]; if it then table.insert(items, it) end end
      local fits = false
      -- (2.9.52) a set the class wears: its best armor type (a Paladin's plate, not cloth or leather sets)
      for _, it in ipairs(items) do if not NS.canUse or (NS.wears or NS.canUse)(it, o.cls) then fits = true end end
      local facOK = not (filt and not st[facKey] and e.faction and e.faction ~= myFac)
      if #items > 0 and (fits or all) and facOK then
        if e.group ~= group then L.gap(group and 8 or 0); L.label(e.group); group = e.group end
        local n = 0
        for _, it in ipairs(items) do if have(it.id) or st.ticks[itemKey(it.id)] then n = n + 1 end end
        if n == #items then full = full + 1 end
        if n > 0 then table.insert(lines, e.name .. ": " .. n .. "/" .. #items) end
        -- sets your class wears start open on the Dungeon sets page; the long lists start closed
        if L.head(id .. ":" .. e.name, e.name .. (fits and "" or (MUTE .. "  ·  not for a " .. c.name .. "|r")), n .. "/" .. #items, opt.openFits and fits and not all, 0) then
          if e.note then L.text(e.note, nil, 0) end
          for _, it in ipairs(items) do
            L.check(itemKey(it.id), have(it.id), K.qhex(it.q) .. it.n .. "|r",
              (SLOTNAME[it.s] or it.s) .. "  ·  " .. (type(it.src) == "string" and it.src or table.concat(it.src or {}, "; ")), priceTag(it.id), it, 0)
          end
          local bon, incomplete = liveBonuses(e.ids[1])
          for _, b in ipairs(bon) do L.text(GOLD .. "(" .. b.n .. ")|r  " .. b.t, C.text, 0) end
          if incomplete then
            L.text(#bon > 0 and "More bonuses: the game is still loading their text." or "Set bonuses: the game is still loading their text.", nil, 0)
            o.retry = o.retry or {}
            local first = e.ids[1]
            if (o.retry[first] or 0) < 5 and C_Timer and C_Timer.After then
              o.retry[first] = (o.retry[first] or 0) + 1
              C_Timer.After(1, function() if P:IsShown() then o.draw() end end)
            end
          elseif #bon == 0 then
            L.text("Set bonuses: hover a piece for the game's tooltip.", nil, 0)
          end
        end
        L.gap(2)
        shown = shown + 1
      end
    end
    o.shown = shown
    if shown == 0 then L.text("No " .. opt.word .. "s for a " .. c.name .. ". Click \"Only sets a " .. c.name .. " wears\" to show every one.", nil, 0) end
    L.finish()
    prog:SetText(string.format("%d sets listed, %d complete", shown, full) .. (#lines > 0 and ("\n" .. table.concat(lines, "\n")) or ""))
  end
  L.redraw = function() o.draw() end
  P.Refresh = o.draw
  o.draw()
  return o
end

function NS.makeOtherSetsPage(K, P, W0, H0)
  local S = Bulwark_DungeonSets
  if not (S and S.extra) then return end
  NS.__osets = setListPage(K, P, W0, H0, {id = "x", title = "Dungeon sets", word = "dungeon set", sub = "level 50-60 dungeons",
    note = "Every other set from level 50-60 dungeons. Pieces you own tick themselves; tick the rest.",
    sets = function() return S.extra end, openFits = true, back = {"dsets", "Tier 0 and 0.5"}})
end

-- (2.9.49) PvP, crafted and world sets, from the item data's set names: every set with a piece from PvP; with a crafted
-- piece; and the rest that come from the world (drops outside dungeons and raids, quests, vendors, reputation)
local WORLDG = {["World drops"] = true, Quests = true, Vendors = true, Reputation = true}
local QNAME = {[2] = "Uncommon", [3] = "Rare", [4] = "Epic", [5] = "Legendary"}
-- (2.9.50) a PvP set's faction, by the rank or battleground in its name (the item data doesn't say)
local FACTION = {{"^Champion's ", "Horde"}, {"^Warlord's ", "Horde"}, {"^The Defiler's ", "Horde"}, {"^Legionnaire's ", "Horde"},
  {"^Blood Guard's ", "Horde"}, {"^General's ", "Horde"}, {"^Lieutenant Commander's ", "Alliance"}, {"^Field Marshal's ", "Alliance"},
  {"^The Highlander's ", "Alliance"}, {"^Knight%-Lieutenant's ", "Alliance"}, {"^Marshal's ", "Alliance"}, {"^Commander's ", "Alliance"}}
-- (2.9.73) more ranks and the battleground reputations; "Premier " (Forever's later PvP gear) is read past
local FACTION2 = {{"^High Warlord's ", "Horde"}, {"^Lieutenant General's ", "Horde"}, {"^Centurion's ", "Horde"},
  {"^Knight%-Captain's ", "Alliance"}, {"^Knight%-Champion's ", "Alliance"}, {"^Grand Marshal's ", "Alliance"},
  {"^Sentinel's ", "Alliance"}, {"^Outrider's ", "Horde"}, {"^Highlander's ", "Alliance"}, {"^Defiler's ", "Horde"}}
function NS.pvpFaction(name)
  local n = tostring(name):gsub("^Premier ", "")
  for _, f in ipairs(FACTION) do if n:match(f[1]) then return f[2] end end
  for _, f in ipairs(FACTION2) do if n:match(f[1]) then return f[2] end end
end
function NS.setsByKind()
  if NS.__setsByKind then return NS.__setsByKind end
  -- (2.9.51) a set's raid pieces (raid loot, not PvP) are a set of their own: the Justice sets come crafted at item
  -- level 60 and from raids at 65 under one name, and the raid ones belong on Raid sets
  local by, raidOf = {}, {}
  for key, it in pairs(Bulwark_Data and Bulwark_Data.items or {}) do
    if it.set and key:match("^%d+$") then
      local raid = it.raid and not (it.pvp or it.g == "PvP")
      local k = raid and (it.set .. " |raid") or it.set
      by[k] = by[k] or {}; table.insert(by[k], it)
      if raid then raidOf[k] = it.set end
    end
  end
  local out = {pvp = {}, craft = {}, world = {}, raid = {}}
  for k, items in pairs(by) do
    local name = raidOf[k] or k
    local pvp, craft, world, inst, lvl, q, prof = false, false, true, false, 0, 0, nil
    for _, it in ipairs(items) do
      if it.pvp or it.g == "PvP" then pvp = true end
      if it.g == "Crafting" then craft = true; prof = prof or (type(it.src) == "string" and it.src:match("^Crafted: (.+)$")) end
      if not WORLDG[it.g] then world = false end
      lvl, q = math.max(lvl, it.l or 0), math.max(q, it.q or 0)
    end
    table.sort(items, function(a, b) return (a.id or 0) < (b.id or 0) end)
    local ids = {}
    for _, it in ipairs(items) do table.insert(ids, it.id) end
    local e = {name = name, ids = ids, lvl = lvl, note = "Item level " .. lvl .. "  ·  " .. #items .. " pieces"}
    if raidOf[k] then
      local cls = items[1].c and items[1].c[1]
      e.group = (cls and NS.CLASSLABEL and NS.CLASSLABEL[cls]) or "Any class"
      local where = items[1].src
      if type(where) ~= "string" or where:find("unconfirmed") then where = "where it drops isn't confirmed yet" end
      e.note = e.note .. "  ·  raid loot: " .. where
      table.insert(out.raid, e)
    elseif pvp then
      e.group = QNAME[q] and (QNAME[q] .. " PvP sets") or "PvP sets"
      e.faction = NS.pvpFaction(name)
      if e.faction then e.note = e.note .. "  ·  " .. e.faction end
      table.insert(out.pvp, e)
    elseif craft then e.group = prof or "Crafted"; table.insert(out.craft, e)
    elseif world then e.group = items[1].g; table.insert(out.world, e) end
  end
  for _, l in pairs(out) do
    table.sort(l, function(a, b) if a.group ~= b.group then return a.group < b.group end if a.lvl ~= b.lvl then return a.lvl > b.lvl end return a.name < b.name end)
  end
  NS.__setsByKind = out
  return out
end
function NS.makeKindSetsPage(K, P, W0, H0, kind)
  local T = {
    pvp = {title = "PvP sets", word = "PvP set", sub = "honor, ranks and battlegrounds", faction = true, note = "PvP sets for your faction: honor ranks and battleground reputations. Pieces you own tick themselves."},
    craft = {title = "Crafted sets", word = "crafted set", sub = "by profession", note = "Every crafted set, by profession. Pieces you own tick themselves; tick the rest."},
    world = {title = "World sets", word = "world set", sub = "world drops, quests, vendors", note = "Sets from the world: drops outside dungeons, quests, vendors and reputation."},
    raid = {title = "Raid sets", word = "raid set", sub = "raid loot, by class", note = "Raid sets: the tier sets and the rest from raids. A set also crafted (Justice) shows its crafted pieces on Crafted sets."},
  }
  local t = T[kind]
  if not t then return end
  t.id, t.sets = kind, function() return NS.setsByKind()[kind] end
  local o = setListPage(K, P, W0, H0, t)
  NS.__kindSets = NS.__kindSets or {}
  NS.__kindSets[kind] = o
  return o
end
