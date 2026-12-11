-- Leon's Academy: the Gear sets page (Theory Crafter). Your custom sims for your class, each a full set of items and
-- enchants, filed under the spec it was made in: use one (Sim on, your theory follows it), copy, rename, export, import
-- and delete. The same sets show on Character's Custom row (under Sim) for the spec on screen.
local ADDON, NS = ...
local GREEN, GOLD, GREY = "|cff4fe0a0", "|cffffd35a", "|cffaaaaaa"

function NS.makeGearSetsPage(K, P, W0, H0)
  local C, S = K.C, NS.sim
  local o = {}
  local LW = 250
  local left = K.card(P, LW, H0, C.card)
  left:SetPoint("TOPLEFT")
  local lt = K.text(left, 18, C.text, "", K.TITLEFONT); lt:SetPoint("TOPLEFT", 16, -14); lt:SetText("Gear sets")
  local ln = K.text(left, 11, C.mute); ln:SetPoint("TOPLEFT", 16, -42); ln:SetWidth(LW - 32); ln:SetWordWrap(true)
  ln:SetText("Your custom sims: every item and enchant, under the spec you made them in. Change Best on Character and a new one is made here.")
  local list, body = K.scroller(left, LW - 24, H0 - 150)
  list:SetPoint("TOPLEFT", 12, -100)
  local bImp = K.button(left, "Import a set", LW - 32, 26, true); bImp:SetPoint("BOTTOMLEFT", 16, 14)
  o.bImp = bImp

  local RW = W0 - LW - 14
  local right = K.card(P, RW, H0, C.card)
  right:SetPoint("TOPLEFT", LW + 14, 0)
  local rt = K.text(right, 20, C.text, "", K.TITLEFONT); rt:SetPoint("TOPLEFT", 16, -14)
  local rs = K.text(right, 10, C.mute); rs:SetPoint("TOPLEFT", rt, "BOTTOMLEFT", 1, -2)
  local rd = K.text(right, 11, C.mute); rd:SetPoint("TOPLEFT", 16, -62); rd:SetWidth(RW - 32); rd:SetWordWrap(true)
  -- the actions, left to right: Sim it, Copy, Rename, Export, Delete
  local bUse = K.button(right, "Sim it", 90, 26, true); bUse:SetPoint("TOPLEFT", 16, -92)
  local bCopy = K.button(right, "Copy", 70, 26); bCopy:SetPoint("LEFT", bUse, "RIGHT", 6, 0)
  local bRen = K.button(right, "Rename", 80, 26); bRen:SetPoint("LEFT", bCopy, "RIGHT", 6, 0)
  local bExp = K.button(right, "Export", 76, 26); bExp:SetPoint("LEFT", bRen, "RIGHT", 6, 0)
  local bDel = K.button(right, "Delete", 76, 26); bDel:SetPoint("LEFT", bExp, "RIGHT", 6, 0); bDel.armed = false
  o.bUse, o.bCopy, o.bRen, o.bExp, o.bDel = bUse, bCopy, bRen, bExp, bDel
  local status = K.text(right, 11, C.mute); status:SetPoint("BOTTOMLEFT", 16, 14); status:SetWidth(RW - 32); status:SetWordWrap(true)
  o.status = status

  -- the slots, in two columns: icon, slot, item and its enchant
  local colW = (RW - 32 - 12) / 2
  local slots = {}
  local half = math.ceil(#NS.SLOTS / 2)
  for i, s in ipairs(NS.SLOTS) do
    local col, row = math.floor((i - 1) / half), (i - 1) % half
    local r = CreateFrame("Button", nil, right)
    r:SetSize(colW, 34)
    r:SetPoint("TOPLEFT", 16 + col * (colW + 12), -130 - row * 37)
    r.bg = K.tex(r, "BACKGROUND", {1, 1, 1}, 0.03); r.bg:SetAllPoints()
    r.icon = K.itemIcon(r, 28); r.icon:SetPoint("LEFT", 3, 0); r.icon:EnableMouse(false)
    r.sn = K.text(r, 9, C.mute); r.sn:SetPoint("TOPLEFT", 38, -3); r.sn:SetText(string.upper(s.n))
    r.n = K.text(r, 12, C.text); r.n:SetPoint("TOPLEFT", 38, -14); r.n:SetPoint("RIGHT", -4, 0); r.n:SetJustifyH("LEFT"); r.n:SetWordWrap(false)
    r.s = s
    r:SetScript("OnEnter", function(self)
      if self.key and NS.I[self.key] then K.showItemTip(self, NS.I[self.key].id)
      else GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.s.n); GameTooltip:AddLine("Nothing in this slot.", 1, 1, 1); GameTooltip:Show() end
    end)
    r:SetScript("OnLeave", K.hideTip)
    slots[i] = r
  end
  o.slots = slots

  -- the list: Best first, then a header for each of your class's specs with its sets under it
  local rows = {}
  o.rows = rows
  local function enchName(id)
    local e = NS.D.enchants and NS.D.enchants[id]
    if not e and NS.D.enchants then e = NS.D.enchants[tonumber(id) or id] end
    return e and e.n
  end
  local function specName(i)
    local trees = NS.CLASS_TREES and NS.CLASS_TREES[NS.playerClass()]
    return trees and trees[i] and trees[i][1] or nil
  end
  o.specName = specName
  local function sel()
    if o.id and S.byId(o.id) and (S.byId(o.id).cls or NS.playerClass()) == NS.playerClass() then return S.byId(o.id) end
    o.id = nil
  end
  local function row(i)
    local r = rows[i]
    if not r then
      r = CreateFrame("Button", nil, body)
      r:SetSize(LW - 30, 24)
      r.bg = K.tex(r, "BACKGROUND", C.line, 0); r.bg:SetAllPoints()
      r.hl = K.tex(r, "HIGHLIGHT", {1, 1, 1}, 0.07); r.hl:SetAllPoints()
      r.dot = K.tex(r, "ARTWORK", C.green); r.dot:SetSize(6, 6); r.dot:SetPoint("LEFT", 6, 0)
      r.t = K.text(r, 12, C.text); r.t:SetPoint("LEFT", 18, 0); r.t:SetPoint("RIGHT", -4, 0); r.t:SetJustifyH("LEFT"); r.t:SetWordWrap(false)
      rows[i] = r
    end
    r:ClearAllPoints()
    return r
  end
  local function drawList()
    for _, r in ipairs(rows) do r:Hide() end
    local entries = {{best = true}}
    local by, order = {}, {}
    for _, r in ipairs(S.list()) do
      local k = r.spec or 0
      if not by[k] then by[k] = {}; table.insert(order, k) end
      table.insert(by[k], r)
    end
    table.sort(order, function(a, b) if a == 0 then return false elseif b == 0 then return true end return a < b end)
    for _, k in ipairs(order) do
      table.insert(entries, {head = k == 0 and "Any spec" or (specName(k) or ("Spec " .. k))})
      for _, r in ipairs(by[k]) do table.insert(entries, {rec = r}) end
    end
    if #order == 0 then table.insert(entries, {note = "No sets yet. Pick an item on Character, or import one."}) end
    local y, act = 0, S.active()
    for i, e in ipairs(entries) do
      local r = row(i)
      r:SetPoint("TOPLEFT", 0, -y)
      r.rec, r.best, r.head = e.rec, e.best, e.head
      if e.head or e.note then
        r:EnableMouse(false); r.dot:Hide(); r.bg:SetAlpha(0)
        r.t:SetText(e.head and ("|cff8a8a8a" .. string.upper(e.head) .. "|r") or (GREY .. e.note .. "|r"))
        r:SetHeight(22); y = y + 22
      else
        r:EnableMouse(true); r:SetHeight(24); y = y + 25
        local on = e.best and (S.on() and not act) or (e.rec and act == e.rec)
        r.dot:SetShown(on and true or false)
        r.t:SetText(e.best and ("Best for " .. S.goalName(NS.W.current())) or e.rec.name)
        local picked = (e.best and o.id == nil) or (e.rec and o.id == e.rec.id)
        r.bg:SetAlpha(picked and 0.5 or 0)
        r:SetScript("OnClick", function(self) o.id = self.rec and self.rec.id or nil; o.draw() end)
      end
      r:Show()
    end
    list:SetContentHeight(y)
  end

  bUse:SetScript("OnClick", function()
    local r = sel()
    if r then S.use(r.id) else S.start() end
    o.draw()
  end)
  bCopy:SetScript("OnClick", function()
    local r = sel()
    local c
    if r then c = S.copy(r.id)
    else
      -- a copy of Best: what Best fills now, kept as a set of its own
      local DB = NS.DB()
      local keepPlan, keepOn, keepSet = {}, DB.cfg.simOn, DB.cfg.simSet
      for k, v in pairs(DB.plan) do keepPlan[k] = v end
      S.fillBest()
      c = S.new("Best copy")
      for k in pairs(DB.plan) do DB.plan[k] = nil end
      for k, v in pairs(keepPlan) do DB.plan[k] = v end
      DB.cfg.simOn, DB.cfg.simSet = keepOn, keepSet
      if NS.refreshAll then NS.refreshAll() end
    end
    if c then o.id = c.id; status:SetText("Copied to " .. c.name .. ".") end
    o.draw()
  end)
  bRen:SetScript("OnClick", function() local r = sel(); if r then S.askRename(r.id) end end)
  bExp:SetScript("OnClick", function()
    local r = sel()
    if r then NS.openBox("text", "Leon's Academy: " .. r.name, "Ctrl+C to copy. Anyone with Leon's Academy can paste it into Gear sets, Import a set.", S.export(r.id)) end
  end)
  bImp:SetScript("OnClick", function()
    NS.openBox("paste", "Leon's Academy: import a gear set", "Paste a Leon's Academy gear set string (Ctrl+V). It becomes a new set; nothing you have changes.", "",
      function(str) local r, msg = S.import(str); if r then o.id = r.id end; o.draw(); return r and true or false, msg end)
  end)
  -- Delete asks twice: the first click arms it for a few seconds
  bDel:SetScript("OnClick", function(self)
    local r = sel()
    if not r then return end
    local now = GetTime and GetTime() or 0
    if self.armed and now - self.armed < 4 then
      self.armed = false; self:SetLabel("Delete")
      S.delete(r.id); o.id = nil
      status:SetText(r.name .. " deleted.")
      o.draw()
    else
      self.armed = now; self:SetLabel("Sure?")
      if C_Timer then C_Timer.After(4, function() if self.armed and (GetTime and GetTime() or 0) - self.armed >= 4 then self.armed = false; self:SetLabel("Delete") end end) end
    end
  end)

  function o.draw()
    drawList()
    local r = sel()
    local act = S.active()
    local gear, ench
    if r then
      gear, ench = r.gear or {}, r.ench or {}
      rt:SetText(r.name)
      local inUse = act == r
      rs:SetText(string.upper((specName(r.spec) or "any spec") .. "  ·  " .. S.goalName(r.goal or NS.W.current()) .. "  ·  " .. (inUse and "simming it now" or "not in use")))
      rd:SetText("A set of your own. Sim it to make it your theory; changes you make on Character are kept in it while it's in use.")
    else
      gear, ench = {}, {}
      local bis = NS.W.bis(NS.W.current())
      for k, e in pairs(bis) do if type(e) == "table" and e.key then gear[k] = e.key end end
      rt:SetText("Best for " .. S.goalName(NS.W.current()))
      rs:SetText(string.upper("your goal's best in every slot  ·  " .. ((S.on() and not act) and "simming it now" or "not in use")))
      rd:SetText("Fills every slot with your goal's best item and follows the goal. It can't be renamed or deleted; Copy keeps it as a set of your own.")
    end
    bRen:SetEnabled(r ~= nil); bExp:SetEnabled(r ~= nil); bDel:SetEnabled(r ~= nil)
    bUse:SetLabel(((r and act == r) or (not r and S.on() and not act)) and "Simming" or "Sim it")
    for _, sl in ipairs(slots) do
      local key = gear[sl.s.k]
      local it = key and NS.I[key]
      sl.key = it and key or nil
      if it then
        sl.icon:SetItem(K.iconOf(it.id), it.q)
        local en = ench[sl.s.k] and enchName(ench[sl.s.k])
        sl.n:SetText(K.qhex(it.q) .. it.n .. "|r" .. (en and (GREY .. "  ·  " .. en .. "|r") or ""))
      else
        sl.icon:SetItem(nil)
        sl.n:SetText(GREY .. "-|r")
      end
    end
  end
  P.Refresh = function() o.draw() end
  P:HookScript("OnShow", function() o.draw() end)
  NS.gearSetsPage = o
  return o
end
