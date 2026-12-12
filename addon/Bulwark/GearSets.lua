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

-- ---------------------------------------------------------------- Profiles (2.9.33)
-- Your character and its profiles (saved theories, named after your character: "Armageddon 1"), then the other classes,
-- each with the characters you saved for it. Click a profile or a class to sim it (Sim turns on); right-click renames,
-- Shift-right-click deletes. Character's Sim and Custom rows work on whatever is picked here.
-- (2.9.40) a profile row and its line, shared by Profiles and Sim: name, its spec and goal and how many items, lit when
-- in use. Click sims it, right-click renames, Shift-right-click deletes.
local function profileRows(K, o)
  local C, S = K.C, NS.sim
  local function row(parent, i, w)
    local pool = o.rows[parent] or {}
    o.rows[parent] = pool
    local b = pool[i]
    if not b then
      b = K.button(parent, "", w, 34)
      b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
      b.t:ClearAllPoints(); b.t:SetPoint("TOPLEFT", 10, -5); b.t:SetJustifyH("LEFT"); b.t:SetFont(K.FONT, 12, "")
      b.sub = K.text(b, 10, C.mute); b.sub:SetPoint("TOPLEFT", 10, -20); b.sub:SetWidth(w - 20); b.sub:SetJustifyH("LEFT"); b.sub:SetWordWrap(false)
      b:SetScript("OnMouseDown", nil); b:SetScript("OnMouseUp", nil)
      b:SetScript("OnClick", function(self, mb)
        local r = self.rec
        if not r then return end
        if mb == "RightButton" and IsShiftKeyDown and IsShiftKeyDown() then S.delete(r.id)
        elseif mb == "RightButton" then S.askRename(r.id)
        else
          if not S.on() then S.start(true) end
          S.useChar(r.id)
          if NS.ui and NS.ui.setMode then NS.ui.setMode("plan") end
        end
      end)
      b:SetScript("OnEnter", function(self)
        local r = self.rec
        if not r then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(r.name)
        GameTooltip:AddLine(string.format("A %s profile%s.", NS.CLASSLABEL[r.cls] or r.cls or "", r.goal and (" for " .. S.goalName(r.goal)) or ""), 1, 1, 1, true)
        GameTooltip:AddLine("Click: sim it (what you change while it's on is kept in it)", 0.6, 0.85, 1)
        GameTooltip:AddLine("Right-click: rename it", 0.6, 0.85, 1)
        GameTooltip:AddLine("Shift-right-click: delete it", 0.6, 0.85, 1)
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", K.hideTip)
      pool[i] = b
    end
    b:SetWidth(w)
    return b
  end
  local function describe(r)
    local n = 0
    for _ in pairs(r.gear or {}) do n = n + 1 end
    local trees = NS.CLASS_TREES[r.cls] or {}
    local tree = r.spec and trees[r.spec] and trees[r.spec][1] or "Auto spec"
    return string.format("%s  ·  %s  ·  %d items", tree, r.goal and S.goalName(r.goal) or "-", n)
  end
  return row, describe
end

-- (2.9.33, 2.9.40, 2.9.61) Profiles: the place to manage them. Your profiles, then other classes' saved characters,
-- each with Sim, Copy, Rename, Export and Delete (two clicks); + New keeps your theory, Import takes a pasted one.
-- (Picking one to sim is on Character's Profile row.)
function NS.makeProfilesPage(K, P, W0, H0)
  local C, S = K.C, NS.sim
  local o = {rows = {}, line = {}}
  local LW = W0
  local left = K.card(P, LW, H0, C.card)
  left:SetPoint("TOPLEFT")
  local me = (UnitName and UnitName("player")) or "You"
  local lt = K.text(left, 22, C.text, "", K.TITLEFONT); lt:SetPoint("TOPLEFT", 16, -14); lt:SetText("Profiles")
  local ls = K.text(left, 10, C.mute); ls:SetPoint("TOPLEFT", lt, "BOTTOMLEFT", 1, -2)
  local ln = K.text(left, 11, C.mute); ln:SetPoint("TOPLEFT", 16, -62); ln:SetWidth(LW - 32); ln:SetWordWrap(true)
  ln:SetText("Copy, rename, export, import or delete your profiles and saved characters. Pick one to sim on Character's Profile row, or with Sim here.")
  local bNew = K.button(left, "+ New profile from my theory", 220, 26, true); bNew:SetPoint("TOPLEFT", 16, -100)
  bNew:SetScript("OnClick", function()
    if NS.playerClass() ~= NS.realClass() then NS.say("pick yourself first: profiles here are " .. me .. "'s."); return end
    local r = S.saveProfile()
    NS.say("kept your theory as " .. r.name .. ". Rename it here.")
  end)
  local bImp = K.button(left, "Import", 90, 26); bImp:SetPoint("LEFT", bNew, "RIGHT", 8, 0)
  bImp:SetScript("OnClick", function()
    NS.openBox("paste", "Leon's Academy: import a profile", "Paste a profile's text (it starts with LA1;), then Import.", "",
      function(t) local ok, msg = S.importText(t); NS.say(msg); return ok, msg end, "Import")
  end)
  -- (2.9.60) only while you sim another class or a profile
  local bMe = K.button(left, "Stop simming, back to " .. me, 280, 26)
  bMe:SetPoint("LEFT", bImp, "RIGHT", 8, 0)
  bMe:SetScript("OnClick", function()
    if NS.setPlanClass then NS.setPlanClass(NS.realClass()) end
    S.stop()
  end)
  o.bMe, o.bNew, o.bImp = bMe, bNew, bImp
  local list, body = K.scroller(left, LW - 24, H0 - 152)
  list:SetPoint("TOPLEFT", 12, -140)
  local RWW = LW - 48
  local ACTS = {{"Sim", 50}, {"Copy", 54}, {"Rename", 66}, {"Export", 62}, {"Delete", 62}}
  local function row(i)
    local f = o.rows[i]
    if f then return f end
    f = CreateFrame("Frame", nil, body)
    f:SetSize(RWW, 38)
    f.bg = K.tex(f, "BACKGROUND", C.line, 0.06); f.bg:SetAllPoints()
    f.n = K.text(f, 12, C.text); f.n:SetPoint("TOPLEFT", 10, -5); f.n:SetWidth(RWW - 340); f.n:SetJustifyH("LEFT"); f.n:SetWordWrap(false)
    f.sub = K.text(f, 10, C.mute); f.sub:SetPoint("TOPLEFT", 10, -21); f.sub:SetWidth(RWW - 340); f.sub:SetJustifyH("LEFT"); f.sub:SetWordWrap(false)
    f.b = {}
    local x = -6
    for k = #ACTS, 1, -1 do
      local a = ACTS[k]
      local b = K.button(f, a[1], a[2], 22); b:SetPoint("RIGHT", x, 0); x = x - a[2] - 4
      b.t:SetFont(K.FONT, 10, "")
      f.b[a[1]] = b
    end
    f.b.Sim:SetScript("OnClick", function()
      local r = f.rec; if not r then return end
      if not S.on() then S.start(true) end
      S.useChar(r.id)
      if NS.ui and NS.ui.setMode then NS.ui.setMode("plan") end
    end)
    f.b.Copy:SetScript("OnClick", function() if f.rec then S.copy(f.rec.id) end end)
    f.b.Rename:SetScript("OnClick", function() if f.rec then S.askRename(f.rec.id) end end)
    f.b.Export:SetScript("OnClick", function()
      local r = f.rec; if not r then return end
      NS.openBox("text", "Leon's Academy: " .. r.name, "Ctrl+C to copy. Import pastes it back, here or on another character.", S.exportText(r.id))
    end)
    f.b.Delete:SetScript("OnClick", function()
      local r = f.rec; if not r then return end
      if o.armed ~= r.id then o.armed = r.id; o.draw(); return end
      o.armed = nil
      S.delete(r.id)
    end)
    o.rows[i] = f
    return f
  end
  local function describe(r)
    local n = 0
    for _ in pairs(r.gear or {}) do n = n + 1 end
    local trees = NS.CLASS_TREES[r.cls] or {}
    local tree = r.spec and trees[r.spec] and trees[r.spec][1] or "Auto spec"
    return string.format("%s  ·  %s  ·  %s  ·  %d items", NS.CLASSLABEL[r.cls] or r.cls or "?", tree, r.goal and S.goalName(r.goal) or "-", n)
  end

  function o.draw()
    local real, pc, act = NS.realClass(), NS.playerClass(), S.active()
    ls:SetText(string.upper(me .. "  ·  level " .. ((UnitLevel and UnitLevel("player")) or 60) .. " " .. (NS.CLASSLABEL[real] or real)))
    bMe:SetShown(pc ~= real or (act and act.char) and true or false)
    bNew:SetAlpha(pc == real and 1 or 0.45)
    local all = {}
    for _, r in ipairs(S.chars()) do if r.cls == real then table.insert(all, r) end end
    for _, r in ipairs(S.chars()) do if r.cls ~= real then table.insert(all, r) end end
    for _, f in ipairs(o.rows) do f:Hide() end
    o.line = {}
    local y = 0
    for i, r in ipairs(all) do
      local f = row(i)
      f.rec = r
      f:ClearAllPoints(); f:SetPoint("TOPLEFT", 4, -y)
      f.n:SetText((act == r and "|cffffd35a" or "") .. r.name .. (act == r and "  ·  simming|r" or ""))
      f.sub:SetText(describe(r))
      f.b.Delete:SetLabel(o.armed == r.id and "|cffff6b7fSure?|r" or "Delete")
      f.b.Sim:SetOn(act == r)
      f:Show()
      o.line[i] = r
      y = y + 42
    end
    o.none = o.none or K.text(body, 11, C.mute)
    o.none:ClearAllPoints(); o.none:SetPoint("TOPLEFT", 6, -4); o.none:SetWidth(RWW); o.none:SetWordWrap(true)
    o.none:SetText("No profiles yet. + New profile keeps your theory as one; Import takes one someone shared.")
    o.none:SetShown(#all == 0)
    body:SetHeight(math.max(10, y))
  end
  P.Refresh = o.draw
  o.draw()
  NS.__profiles = o
end

-- (2.9.40) Sim: every class, yours included, each with a Sim button and the characters saved for it (your own class's
-- are your profiles, the same ones Profiles lists)
function NS.makeSimPage(K, P, W0, H0)
  local C, S = K.C, NS.sim
  local o = {rows = {}, cls = {}}
  local row, describe = profileRows(K, o)
  local RW = W0
  local right = K.card(P, RW, H0, C.card)
  right:SetPoint("TOPLEFT")
  local rt = K.text(right, 22, C.text, "", K.TITLEFONT); rt:SetPoint("TOPLEFT", 16, -14); rt:SetText("Sim")
  local rn = K.text(right, 11, C.mute); rn:SetPoint("TOPLEFT", 16, -46); rn:SetWidth(RW - 32); rn:SetWordWrap(true)
  rn:SetText("Sim any class, yours too: its specs, goals, the gear it can wear and its best. Each keeps its own theory. Save one as a character to come back to it.")
  local rlist, rbody = K.scroller(right, RW - 24, H0 - 136)
  rlist:SetPoint("TOPLEFT", 12, -88)
  local bSave = K.button(right, "Save the sim as a character", 300, 24, true); bSave:SetPoint("BOTTOMLEFT", 16, 14)
  bSave:SetScript("OnClick", function()
    if not S.on() then NS.say("Sim a class first (its Sim button), then save it."); return end
    local r = S.saveChar()
    if r then S.askRename(r.id) end
  end)
  o.bSave = bSave
  local CW = math.min(560, RW - 40)
  local function classRow(i)
    local c = o.cls[i]
    if c then return c end
    c = CreateFrame("Frame", nil, rbody)
    c:SetSize(CW, 30)
    c.ic = c:CreateTexture(nil, "ARTWORK"); c.ic:SetSize(22, 22); c.ic:SetPoint("TOPLEFT", 4, -4)
    c.t = K.text(c, 13, C.text); c.t:SetPoint("LEFT", c.ic, "RIGHT", 8, 0)
    c.sim = K.button(c, "Sim", 60, 22); c.sim:SetPoint("TOPRIGHT", 0, -4)
    c.sim:SetScript("OnClick", function()
      if not S.on() then S.start(true) end
      S.useClass(c.clsKey)
      if NS.ui and NS.ui.setMode then NS.ui.setMode("plan") end
    end)
    o.cls[i] = c
    return c
  end

  function o.draw()
    local real, pc, act = NS.realClass(), NS.playerClass(), S.active()
    local by = {}
    for _, r in ipairs(S.chars()) do by[r.cls] = by[r.cls] or {}; table.insert(by[r.cls], r) end
    for _, c in ipairs(o.cls) do c:Hide() end
    for _, b in ipairs(o.rows[rbody] or {}) do b:Hide() end
    local ry, k, ri = 0, 0, 0
    for _, cls in ipairs(NS.CLASSORDER) do
      k = k + 1
      local c = classRow(k)
      c.clsKey = cls
      local tc = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[cls]
      if tc then c.ic:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"); c.ic:SetTexCoord(tc[1], tc[2], tc[3], tc[4]) end
      local simming = S.on() and pc == cls
      c.t:SetText((NS.CLASSLABEL[cls] or cls) .. (cls == real and "  |cff999999your class|r" or "") .. (simming and ("  |cffffd35asimming|r") or ""))
      c.sim:SetOn(simming)
      c:ClearAllPoints(); c:SetPoint("TOPLEFT", 4, -ry); c:Show()
      ry = ry + 32
      for _, r in ipairs(by[cls] or {}) do
        ri = ri + 1
        local b = row(rbody, ri, CW - 30)
        b.rec = r
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", 34, -ry)
        b:SetLabel(r.name); b:SetOn(act == r)
        b.sub:SetText(describe(r))
        b:Show()
        ry = ry + 38
      end
    end
    rbody:SetHeight(math.max(10, ry))
    bSave:SetAlpha(S.on() and 1 or 0.45)
    bSave:SetLabel(S.on() and ("Save this " .. (NS.CLASSLABEL[pc] or pc) .. " as a character") or "Save the sim as a character")
  end
  P.Refresh = o.draw
  o.draw()
  NS.__simPage = o
end
