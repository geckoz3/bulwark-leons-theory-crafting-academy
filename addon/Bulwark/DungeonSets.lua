-- Leon's Academy: the Dungeon sets page. Tier 0 (Dungeon Set 1) and Tier 0.5 (Dungeon Set 2) for every class, and the
-- four-part quest chain that upgrades one into the other. Data: DungeonSetsData.lua (tools/build_dungeon_sets.py).
local ADDON, NS = ...

local SLOTNAME = {head = "Head", shoulder = "Shoulders", chest = "Chest", wrist = "Wrists", hands = "Hands", waist = "Waist",
  legs = "Legs", feet = "Feet"}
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

function NS.makeDungeonSetsPage(K, P, W0, H0)
  local C = K.C
  local S = Bulwark_DungeonSets
  if not S then
    local t = K.text(P, 12, C.mute); t:SetPoint("TOPLEFT", 16, -16)
    t:SetText("DungeonSetsData.lua didn't load. Restart the game fully after updating the addon.")
    return
  end
  local GOLD, GREEN, MUTE = "|cffffd35a", "|cff4fe0a0", "|cffaaaaaa"
  local o = {view = "pieces"}
  local cfg = NS.DB().cfg
  cfg.dsets = cfg.dsets or {}
  local mine = UnitClass and select(2, UnitClass("player"))
  o.cls = (cfg.dsets.cls and S.classes[cfg.dsets.cls] and cfg.dsets.cls) or (mine and S.classes[mine] and mine) or S.order[1]
  o.view = cfg.dsets.view == "chain" and "chain" or "pieces"

  -- left: class, version, view
  local LW = 212
  local left = K.card(P, LW, H0, C.card)
  left:SetPoint("TOPLEFT")
  local lt = K.text(left, 18, C.text, "", K.TITLEFONT); lt:SetPoint("TOPLEFT", 16, -14); lt:SetText("Dungeon sets")
  local ln = K.text(left, 11, C.mute); ln:SetPoint("TOPLEFT", 16, -42); ln:SetWidth(LW - 32); ln:SetWordWrap(true)
  ln:SetText("Tier 0 drops in Scholomance, Stratholme and Blackrock Spire. A four-part quest chain trades it in for Tier 0.5.")
  local l1 = K.label(left, "Class"); l1:SetPoint("TOPLEFT", 16, -104)
  local cb = {}
  local bw = math.floor((LW - 32 - 8) / 3)
  for i, cls in ipairs(S.order) do
    local b = K.button(left, S.classes[cls].name, bw, 22)
    b:SetPoint("TOPLEFT", 16 + ((i - 1) % 3) * (bw + 4), -120 - math.floor((i - 1) / 3) * 26)
    b:SetScript("OnClick", function() o.cls = cls; o.ver = nil; cfg.dsets.cls = cls; cfg.dsets.ver = nil; o.draw() end)
    cb[cls] = b
  end
  local l2 = K.label(left, "Version"); l2:SetPoint("TOPLEFT", 16, -208)
  local vb = {}
  for i = 1, 4 do
    local b = K.button(left, "", LW - 32, 22)
    b:SetPoint("TOPLEFT", 16, -224 - (i - 1) * 25)
    b:SetScript("OnClick", function() o.ver = i; cfg.dsets.ver = i; o.draw() end)
    vb[i] = b
  end
  local l3 = K.label(left, "Show"); l3:SetPoint("TOPLEFT", 16, -330)
  local half = math.floor((LW - 36) / 2)
  local bPieces = K.button(left, "Pieces", half, 22); bPieces:SetPoint("TOPLEFT", 16, -346)
  local bChain = K.button(left, "Upgrade chain", half, 22); bChain:SetPoint("TOPLEFT", 20 + half, -346)
  bPieces:SetScript("OnClick", function() o.view = "pieces"; cfg.dsets.view = "pieces"; o.draw() end)
  bChain:SetScript("OnClick", function() o.view = "chain"; cfg.dsets.view = "chain"; o.draw() end)
  local foot = K.text(left, 10, C.mute); foot:SetPoint("BOTTOMLEFT", 16, 14); foot:SetWidth(LW - 32); foot:SetWordWrap(true)
  foot:SetText("Pieces and the chain: Method.gg's dungeon set guide. Stats and drops: WoWSims Forever. Hover an icon for the game's tooltip.")

  -- right: the set or the chain
  local RW = W0 - LW - 14
  local right = K.card(P, RW, H0, C.card)
  right:SetPoint("TOPLEFT", LW + 14, 0)
  local rt = K.text(right, 20, C.text, "", K.TITLEFONT); rt:SetPoint("TOPLEFT", 16, -14)
  local rs = K.text(right, 10, C.mute); rs:SetPoint("TOPLEFT", rt, "BOTTOMLEFT", 1, -2)
  local list, child = K.scroller(right, RW - 16, H0 - 70)
  list:SetPoint("TOPLEFT", 8, -62)
  local CWd = RW - 26

  -- pooled font strings and icons, reused on every draw
  local pool = {fs = {}, ic = {}, nfs = 0, nic = 0}
  local function fs(size, col, x, y, w, wrap, s)
    pool.nfs = pool.nfs + 1
    local t = pool.fs[pool.nfs]
    if not t then t = K.text(child, size, col); pool.fs[pool.nfs] = t end
    t:SetFont(K.FONT, size, "")
    t:SetTextColor(col[1], col[2], col[3], 1)
    t:ClearAllPoints(); t:SetPoint("TOPLEFT", x, y)
    t:SetWidth(w); t:SetWordWrap(wrap and true or false)
    t:SetText(s or "")
    t:Show()
    if not wrap then return t, size + 4 end
    local h = t.GetStringHeight and t:GetStringHeight()
    if type(h) ~= "number" or h <= 0 then
      local per = math.max(1, math.floor(w / (size * 0.5)))
      h = math.ceil(#(s or "") / per) * (size + 3)
    end
    return t, h + 2
  end
  local function icon(it, x, y, size)
    pool.nic = pool.nic + 1
    local f = pool.ic[pool.nic]
    if not f then
      f = K.itemIcon(child, size)
      f:EnableMouse(true)
      f:SetScript("OnEnter", function(self) if self.id then K.showItemTip(self, self.id) end end)
      f:SetScript("OnLeave", K.hideTip)
      pool.ic[pool.nic] = f
    end
    f:SetSize(size, size)
    f.id = it.id
    f:SetItem(K.iconOf(it.id), it.q)
    f:ClearAllPoints(); f:SetPoint("TOPLEFT", x, y)
    f:Show()
    return f
  end
  local function nameOf(it) return K.qhex(it.q) .. it.n .. "|r" .. (have(it.id) and (GREEN .. "  have|r") or "") end

  local function drawPieces(c, v)
    local y = 0
    local xp = CWd - 46
    local x0, w0 = 72, 190
    local x5 = x0 + w0 + 12
    local w5 = xp - x5 - 8
    fs(10, C.mute, 8, y, 60, false, "SLOT")
    fs(10, C.mute, x0, y, w0, false, "TIER 0 · " .. string.upper(c.t0))
    fs(10, C.mute, x5, y, w5, false, "TIER 0.5 · " .. string.upper(c.t05))
    fs(10, C.mute, xp, y, 46, false, "PART")
    y = y - 20
    local t0 = {}
    for _, it in ipairs(c.t0pieces) do t0[it.s] = it end
    for _, it in ipairs(v.pieces) do
      local old = t0[it.s]
      fs(12, C.text, 8, y - 10, 60, false, SLOTNAME[it.s] or it.s)
      if old then
        icon(old, x0, y, 34)
        fs(12, C.text, x0 + 40, y - 1, w0 - 40, false, nameOf(old))
        fs(10, C.mute, x0 + 40, y - 16, w0 - 40, true, table.concat(old.src or {"Source not in the database"}, "; "))
      end
      icon(it, x5, y, 34)
      fs(12, C.text, x5 + 40, y - 1, w5 - 40, false, nameOf(it))
      fs(10, C.mute, x5 + 40, y - 16, w5 - 40, true, "ilvl " .. (it.l or 0) .. "  " .. statText(it.st) .. (it.fx and ("  " .. GOLD .. it.fx .. "|r") or ""))
      fs(11, C.gold, xp, y - 10, 46, false, "Part " .. (it.part or "?"))
      y = y - 54
    end
    y = y - 10
    fs(10, C.mute, 8, y, CWd - 16, false, "SET BONUSES · " .. string.upper(c.t05))
    y = y - 18
    for _, b in ipairs(c.bonuses) do
      local _, h = fs(12, C.text, 8, y, CWd - 16, true, GOLD .. "(" .. b.n .. ")|r  " .. b.t)
      y = y - h
    end
    y = y - 10
    fs(10, C.mute, 8, y, CWd - 16, false, "GOOD TO KNOW")
    y = y - 18
    for _, n in ipairs(S.notes or {}) do
      local _, h = fs(11, C.mute, 8, y, CWd - 16, true, n)
      y = y - h - 2
    end
    return -y
  end

  local function drawChain(c, v)
    local y = 0
    local got, old = {}, {}
    for _, it in ipairs(v.pieces) do got[it.s] = it end
    for _, it in ipairs(c.t0pieces) do old[it.s] = it end
    for _, p in ipairs(S.parts) do
      fs(13, C.gold, 8, y, CWd - 16, false, "PART " .. p.n .. " · " .. string.upper(p.name))
      y = y - 20
      local gives, hands = {}, {}
      for _, s in ipairs(p.slots or {}) do
        if got[s] then table.insert(gives, nameOf(got[s])) end
        if old[s] then table.insert(hands, nameOf(old[s])) end
      end
      local _, h = fs(11, C.text, 8, y, CWd - 16, true, "You get: " .. table.concat(gives, ", "))
      y = y - h
      _, h = fs(11, C.text, 8, y, CWd - 16, true, "You hand in: " .. table.concat(hands, ", "))
      y = y - h
      if p.needs then _, h = fs(11, C.mute, 8, y, CWd - 16, true, "Needs: " .. p.needs); y = y - h end
      if p.cost then _, h = fs(11, C.mute, 8, y, CWd - 16, true, "Cost: " .. p.cost .. (p.level and ("  ·  " .. p.level) or "")); y = y - h end
      if p.unlocks then _, h = fs(11, C.mute, 8, y, CWd - 16, true, "Unlocks the " .. p.unlocks); y = y - h end
      y = y - 6
      for i, st in ipairs(p.steps) do
        local d = st.by and st.by[o.cls] or st
        fs(12, C.text, 16, y, CWd - 24, false, i .. ".  " .. st.q .. ((d.where and d.where ~= "") and (MUTE .. "  ·  " .. d.where .. "|r") or ""))
        y = y - 17
        if d["do"] and d["do"] ~= "" then
          _, h = fs(11, C.mute, 34, y, CWd - 42, true, d["do"])
          y = y - h
        end
        y = y - 5
      end
      y = y - 12
    end
    return -y
  end

  function o.draw()
    local c = S.classes[o.cls]
    if not o.ver then o.ver = (cfg.dsets.cls == o.cls and cfg.dsets.ver and c.versions[cfg.dsets.ver]) and cfg.dsets.ver or defaultVersion(c) end
    if not c.versions[o.ver] then o.ver = 1 end
    local v = c.versions[o.ver]
    for cls, b in pairs(cb) do b:SetOn(cls == o.cls) end
    for i, b in ipairs(vb) do
      local vv = c.versions[i]
      b:SetShown(vv ~= nil)
      if vv then b:SetLabel(vv.name); b:SetOn(i == o.ver) end
    end
    bPieces:SetOn(o.view == "pieces"); bChain:SetOn(o.view == "chain")
    rt:SetText(c.t05)
    rs:SetText(string.upper(c.name .. " · " .. v.name .. (o.view == "chain" and " · the upgrade chain" or " · Tier 0 to Tier 0.5")))
    pool.nfs, pool.nic = 0, 0
    local h = o.view == "chain" and drawChain(c, v) or drawPieces(c, v)
    for i = pool.nfs + 1, #pool.fs do pool.fs[i]:Hide() end
    for i = pool.nic + 1, #pool.ic do pool.ic[i]:Hide() end
    list:SetContentHeight(h + 8)
    list:Top()
  end
  P.Refresh = o.draw
  o.draw()
  NS.__dsets = o
end
