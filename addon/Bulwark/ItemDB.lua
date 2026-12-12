-- Leon's Academy: the Item database page (Bulwark). Every item the addon knows (Data.lua), searchable by name or
-- source, filtered by slot, where it comes from and what your class can use, and sorted by your goal's score, item
-- level or name. Hover a row for the game's tooltip; Sim puts the item in your theory (a custom sim), like Top 10.
local ADDON, NS = ...
local GREEN, GOLD, GREY, PINK = "|cff4fe0a0", "|cffffd35a", "|cffaaaaaa", "|cffff6fa8"

-- the slot filters, in paper-doll order; each matches the item data's slot type
local SLOTF = {
  {"all", "All"}, {"head", "Head"}, {"neck", "Neck"}, {"shoulder", "Shoulder"}, {"back", "Back"}, {"chest", "Chest"},
  {"wrist", "Wrist"}, {"hands", "Hands"}, {"waist", "Waist"}, {"legs", "Legs"}, {"feet", "Feet"}, {"finger", "Ring"},
  {"trinket", "Trinket"}, {"mh", "Main hand"}, {"oh", "Off hand"}, {"relic", "Relic"},
}
local SLOTNAME = {}
for _, s in ipairs(SLOTF) do SLOTNAME[s[1]] = s[2] end
-- where an item comes from, by the data's source group (g)
local SOURCES = {"All", "Dungeons", "Raids", "Crafting", "Quests", "Vendors", "Reputation", "PvP", "World drops"}
local PLAIN = {Crafting = true, Quests = true, Vendors = true, Reputation = true, PvP = true, ["World drops"] = true}
local RAIDS = {["Molten Core"] = true, ["Onyxia's Lair"] = true, ["Blackwing Lair"] = true, ["Zul'Gurub"] = true,
  ["Naxxramas"] = true, ["Hyjal Summit"] = true, ["The Barrow Deeps"] = true}
local function sourceOf(it)
  local g = it.g
  if not g then return "World drops" end
  if PLAIN[g] then return g end
  if RAIDS[g] then return "Raids" end
  for _, r in ipairs((NS.D and NS.D.raids) or {}) do if r.n == g then return "Raids" end end
  return "Dungeons"
end
NS.itemSourceOf = sourceOf

local SORTS = {{"score", "Score"}, {"ilvl", "Item level"}, {"name", "Name"}}
local SHOW = 100

function NS.makeItemDBPage(K, P, W0, H0)
  local C = K.C
  local o = {slot = "all", src = "All", sort = "score", usable = true, q = ""}
  local LW = 250
  local left = K.card(P, LW, H0, C.card)
  left:SetPoint("TOPLEFT")
  local lt = K.text(left, 18, C.text, "", K.TITLEFONT); lt:SetPoint("TOPLEFT", 16, -14); lt:SetText("Item database")
  local ln = K.text(left, 11, C.mute); ln:SetPoint("TOPLEFT", 16, -42); ln:SetWidth(LW - 32); ln:SetWordWrap(true)
  o.note = ln

  -- search: by name or source, as you type
  local box = CreateFrame("EditBox", nil, left)
  box:SetSize(LW - 32, 24); box:SetPoint("TOPLEFT", 16, -86)
  box:SetFont(K.FONT, 12, ""); box:SetAutoFocus(false); box:SetTextInsets(8, 6, 0, 0)
  box:SetTextColor(C.text[1], C.text[2], C.text[3])
  local bbg = K.tex(box, "BACKGROUND", C.card2 or C.card); bbg:SetAllPoints(); K.border(box, C.line, 0.4)
  local hint = K.text(box, 11, C.mute); hint:SetPoint("LEFT", 8, 0); hint:SetText("Name or source...")
  o.box = box

  -- slot buttons, three to a row
  local sl = K.text(left, 10, C.mute); sl:SetPoint("TOPLEFT", 16, -120); sl:SetText("SLOT")
  local bw = math.floor((LW - 32 - 8) / 3)
  o.slotB = {}
  for i, s in ipairs(SLOTF) do
    local b = K.button(left, s[2], bw, 22)
    b:SetPoint("TOPLEFT", 16 + ((i - 1) % 3) * (bw + 4), -134 - math.floor((i - 1) / 3) * 25)
    b.key = s[1]
    b:SetScript("OnClick", function(self) o.slot = self.key; o.draw() end)
    o.slotB[s[1]] = b
  end
  local y0 = -134 - math.ceil(#SLOTF / 3) * 25 - 8
  -- where it comes from: click for the next, right-click for the one before
  local srl = K.text(left, 10, C.mute); srl:SetPoint("TOPLEFT", 16, y0); srl:SetText("SOURCE")
  local bSrc = K.button(left, "All", LW - 32, 22); bSrc:SetPoint("TOPLEFT", 16, y0 - 14)
  bSrc:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  bSrc:SetScript("OnClick", function(_, btn)
    local at = 1
    for i, s in ipairs(SOURCES) do if s == o.src then at = i end end
    at = btn == "RightButton" and (at - 2) % #SOURCES + 1 or at % #SOURCES + 1
    o.src = SOURCES[at]; o.draw()
  end)
  o.bSrc = bSrc
  local sol = K.text(left, 10, C.mute); sol:SetPoint("TOPLEFT", 16, y0 - 46); sol:SetText("SORT BY")
  local sw = math.floor((LW - 32 - 8) / 3)
  o.sortB = {}
  for i, s in ipairs(SORTS) do
    local b = K.button(left, s[2], sw, 22)
    b:SetPoint("TOPLEFT", 16 + (i - 1) * (sw + 4), y0 - 60)
    b.key = s[1]
    b:SetScript("OnClick", function(self) o.sort = self.key; o.draw() end)
    o.sortB[s[1]] = b
  end
  local bUse = K.button(left, "Usable by me", LW - 32, 22); bUse:SetPoint("TOPLEFT", 16, y0 - 92)
  bUse:SetScript("OnClick", function() o.usable = not o.usable; o.draw() end)
  o.bUsable = bUse
  local bClear = K.button(left, "Clear filters", LW - 32, 24); bClear:SetPoint("BOTTOMLEFT", 16, 14)
  bClear:SetScript("OnClick", function()
    o.slot, o.src, o.sort, o.usable, o.q = "all", "All", "score", true, ""
    box:SetText(""); box:ClearFocus(); o.draw()
  end)
  o.bClear = bClear

  -- the list
  local RW = W0 - LW - 14
  local right = K.card(P, RW, H0, C.card)
  right:SetPoint("TOPLEFT", LW + 14, 0)
  local rt = K.text(right, 20, C.text, "", K.TITLEFONT); rt:SetPoint("TOPLEFT", 16, -14)
  local rs = K.text(right, 10, C.mute); rs:SetPoint("TOPLEFT", rt, "BOTTOMLEFT", 1, -2)
  o.title, o.sub = rt, rs
  local sf, body = K.scroller(right, RW - 24, H0 - 70)
  sf:SetPoint("TOPLEFT", 12, -58)
  local rows = {}
  o.rows = rows
  local function row(i)
    local r = rows[i]
    if not r then
      r = CreateFrame("Button", nil, body)
      r:SetSize(RW - 40, 50)
      r.bg = K.tex(r, "BACKGROUND", {1, 1, 1}, 0.03); r.bg:SetAllPoints()
      r.hl = K.tex(r, "HIGHLIGHT", {1, 1, 1}, 0.05); r.hl:SetAllPoints()
      r.icon = K.itemIcon(r, 34); r.icon:SetPoint("LEFT", 6, 0); r.icon:EnableMouse(false)
      r.name = K.text(r, 12, C.text); r.name:SetPoint("TOPLEFT", 48, -5); r.name:SetPoint("RIGHT", -150, 0)
      r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
      r.src = K.text(r, 10, C.mute); r.src:SetPoint("TOPLEFT", 48, -20); r.src:SetPoint("RIGHT", -150, 0)
      r.src:SetJustifyH("LEFT"); r.src:SetWordWrap(false)
      r.stats = K.text(r, 10, C.mute); r.stats:SetPoint("TOPLEFT", 48, -33); r.stats:SetPoint("RIGHT", -8, 0)
      r.stats:SetJustifyH("LEFT"); r.stats:SetWordWrap(false)
      r.score = K.text(r, 12, C.gold); r.score:SetPoint("TOPRIGHT", -62, -8); r.score:SetJustifyH("RIGHT")
      r.simB = K.button(r, "Sim", 50, 20); r.simB:SetPoint("TOPRIGHT", -6, -6)
      r:SetScript("OnEnter", function(self) if self.it then K.showItemTip(self, self.it.id) end end)
      r:SetScript("OnLeave", K.hideTip)
      rows[i] = r
    end
    r:ClearAllPoints()
    return r
  end

  -- every item key, once
  local ALL
  local function all()
    if ALL then return ALL end
    ALL = {}
    for k, it in pairs(NS.I or {}) do if type(it) == "table" and it.n and it.s then table.insert(ALL, k) end end
    return ALL
  end

  -- the slot a Sim click fills: the item's own, or for rings and trinkets the one whose theory item scores lower
  local function targetSlot(it, goal)
    local t = it.s
    if t ~= "finger" and t ~= "trinket" then return NS.SLOTBYKEY[t] and t or nil end
    local DB = NS.DB()
    local a, b = t .. "1", t .. "2"
    local ka, kb = DB.plan[a], DB.plan[b]
    if not ka then return a elseif not kb then return b end
    local sa = NS.W.score(NS.I[ka], goal)
    local sb = NS.W.score(NS.I[kb], goal)
    return sa <= sb and a or b
  end
  o.targetSlot = targetSlot

  -- the filtered, sorted list; returns the keys and how many matched
  function o.find()
    local goal = NS.W.current()
    local q = (o.q or ""):lower()
    local cls = NS.playerClass and NS.playerClass()
    local out, sc = {}, {}
    for _, k in ipairs(all()) do
      local it = NS.I[k]
      local ok = (o.slot == "all" or it.s == o.slot)
      if ok and o.src ~= "All" and sourceOf(it) ~= o.src then ok = false end
      if ok and q ~= "" then
        ok = it.n:lower():find(q, 1, true) ~= nil or (it.src and it.src:lower():find(q, 1, true) ~= nil) or false
      end
      if ok and o.usable and NS.canUse and not (NS.wears or NS.canUse)(it, cls) then ok = false end
      if ok then table.insert(out, k) end
    end
    -- scores are kept between keystrokes; a refresh (new gear, weights or goal) works them out again
    if o.scoreGoal ~= goal then o.scores, o.scoreGoal = {}, goal end
    sc = o.scores
    if o.sort == "score" then
      for _, k in ipairs(out) do if sc[k] == nil then sc[k] = NS.W.score(NS.I[k], goal) end end
    end
    table.sort(out, function(a, b)
      local A, B = NS.I[a], NS.I[b]
      if o.sort == "score" and sc[a] ~= sc[b] then return sc[a] > sc[b] end
      if o.sort ~= "name" and (A.l or 0) ~= (B.l or 0) then return (A.l or 0) > (B.l or 0) end
      if A.n ~= B.n then return A.n < B.n end
      return a < b
    end)
    return out, sc
  end

  function o.draw()
    local DB = NS.DB()
    local goal = NS.W.current()
    ln:SetText(string.format("Every item Leon's Academy knows: %d. Search by name or where it comes from.", #all()))
    for k, b in pairs(o.slotB) do b:SetOn(k == o.slot) end
    for k, b in pairs(o.sortB) do b:SetOn(k == o.sort) end
    bSrc:SetLabel(o.src == "All" and "Every source" or o.src)
    bUse:SetOn(o.usable)
    local keys, sc = o.find()
    o.keys = keys
    local gname = NS.sim and NS.sim.goalName and NS.sim.goalName(goal) or goal
    rt:SetText(o.slot == "all" and "Every slot" or SLOTNAME[o.slot])
    rs:SetText(string.upper(string.format("%d item%s  ·  %s  ·  %s", #keys, #keys == 1 and "" or "s",
      o.sort == "score" and ("best for " .. gname) or (o.sort == "ilvl" and "highest item level first" or "a to z"),
      o.usable and "usable by you" or "every class")))
    for _, r in ipairs(rows) do r:Hide() end
    local y, eq = 0, NS.equippedKeys and NS.equippedKeys() or {}
    local n = math.min(#keys, SHOW)
    for i = 1, n do
      local key = keys[i]
      local it = NS.I[key]
      local r = row(i)
      r:SetPoint("TOPLEFT", 0, -y)
      r.it, r.key = it, key
      r.icon:SetItem(K.iconOf(it.id), it.q)
      local have = eq[key] and (GREEN .. "Wearing|r  ·  ") or (DB.owned and DB.owned[key]) and (GREEN .. "Have|r  ·  ") or ""
      r.name:SetText(K.qhex(it.q) .. it.n .. "|r")
      r.src:SetText(have .. GREY .. (SLOTNAME[it.s] or it.s) .. "  ·  ilvl " .. (it.l or 0) .. "|r  ·  " .. (it.src or sourceOf(it)))
      r.stats:SetText(NS.dungeonSetStatText and NS.dungeonSetStatText(it.st or {}, 7) or "")
      local v = sc[key] or NS.W.score(it, goal)
      r.score:SetText(v > 0 and (string.format("%d", math.floor(v + 0.5)) .. " pts") or "")
      local slot = targetSlot(it, goal)
      local inSim = false
      for _, s in ipairs(NS.SLOTS) do if NS.slotType(s.k) == it.s and DB.plan[s.k] == key then inSim = true end end
      inSim = inSim and NS.sim.on()
      r.simB:SetShown(slot ~= nil)
      r.simB:SetOn(inSim)
      r.simB:SetLabel(inSim and "In sim" or "Sim")
      r.simB:SetScript("OnClick", function()
        if inSim or not slot then return end
        local rec, made = NS.sim.pick(slot, key)
        NS.say(string.format("%s for %s in %s.%s", it.n, NS.SLOTBYKEY[slot].n, rec.name,
          made and " Sim on: a custom sim keeps your picks." or ""))
        NS.refreshAll()
      end)
      r:Show()
      y = y + 53
    end
    if #keys > SHOW then
      local r = row(n + 1)
      r:SetPoint("TOPLEFT", 0, -y)
      r.it, r.key = nil, nil
      r.icon:Hide(); r.simB:Hide(); r.score:SetText(""); r.stats:SetText(""); r.src:SetText("")
      r.name:SetText(GREY .. string.format("Showing the first %d of %d. Search or pick a slot to narrow it.", SHOW, #keys) .. "|r")
      r:Show()
      y = y + 53
      o.more = true
    else
      o.more = false
    end
    if #keys == 0 then
      local r = row(1)
      r:SetPoint("TOPLEFT", 0, 0)
      r.it, r.key = nil, nil
      r.icon:Hide(); r.simB:Hide(); r.score:SetText(""); r.stats:SetText(""); r.src:SetText("")
      r.name:SetText(GREY .. "Nothing matches. Clear filters shows everything.|r")
      r:Show()
      y = 53
    end
    -- a row reused for a note lost its icon; give it back for the next item row
    for i = 1, n do rows[i].icon:Show() end
    sf:SetContentHeight(y)
  end

  -- typing redraws a moment after the last key, not on every one
  box:SetScript("OnTextChanged", function(self)
    local t = self:GetText() or ""
    hint:SetShown(t == "")
    if t == o.q then return end
    o.q = t
    o.typed = (o.typed or 0) + 1
    local n = o.typed
    C_Timer.After(0.25, function() if o.typed == n then o.draw() end end)
  end)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  function o.search(t) o.q = t or ""; box:SetText(t or ""); o.draw() end

  P.Refresh = function() o.scores = nil; o.scoreGoal = nil; o.draw() end
  o.draw()
  NS.itemDBPage = o
  return o
end
