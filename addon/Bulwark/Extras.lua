-- Leon's Academy extras: what the game shows you while you play.
--  * Measured avoidance: every enemy swing at you (the game's combat feedback, UNIT_COMBAT for your own unit), counted
--    as missed, dodged, parried, blocked, crit, crushing or hit, for the Defense tab's "Measured in your fights".
--    Since Forever 1.60.1 a hit's size is hidden; whether it landed isn't, so the counts still work. While a bleed is
--    on you nothing is counted (its ticks look like swings), so the shares stay fair. Physical only.
--  * Session log: what changed since you logged in (a gear swap, a Defense skill-up, a level), and what each did to
--    your numbers. The snapshot it compares against is refreshed quietly, so a buff coming or going isn't news.
-- Upgrade marks and the What's new box are further down.
local ADDON, NS = ...
NS = NS or {}
local X = {}
NS.extras = X

local function now() return (GetServerTime and GetServerTime()) or (time and time()) or 0 end
local function issecret(v) return NS.Live and NS.Live.issecret and NS.Live.issecret(v) end
local function hasAura(name, filter)
  if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return false end
  local ok, a = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, filter or "HELPFUL")
  return ok and type(a) == "table"
end

-- ---------------------------------------------------------------- measured avoidance
local BLEEDS = {"Rend", "Deep Wound", "Garrote", "Rupture", "Rake", "Rip", "Pounce Bleed"}
local KINDS = {"miss", "dodge", "parry", "block", "crit", "crush", "hit"}
X.KINDS = KINDS
local function measured()
  local DB = NS.DB and NS.DB()
  if not DB then return nil end
  DB.measured = type(DB.measured) == "table" and DB.measured or {}
  for _, k in ipairs(KINDS) do DB.measured[k] = DB.measured[k] or 0 end
  DB.measured.n = DB.measured.n or 0
  return DB.measured
end
X.measured = measured
function X.bleeding()
  for _, n in ipairs(BLEEDS) do if hasAura(n, "HARMFUL") then return true end end
  return false
end
-- one swing at you: event is the combat feedback's action (WOUND, MISS, DODGE, PARRY, BLOCK...), flag its modifier
-- (CRITICAL, CRUSHING, BLOCK_REDUCED), school 1 = physical
function X.onSwing(event, flag, school)
  if issecret(event) or issecret(flag) then return end
  if school and not issecret(school) and school ~= 1 then return end
  local kind
  if event == "MISS" then kind = "miss"
  elseif event == "DODGE" then kind = "dodge"
  elseif event == "PARRY" then kind = "parry"
  elseif event == "BLOCK" then kind = "block"
  elseif event == "WOUND" then
    kind = (flag == "CRITICAL" and "crit") or (flag == "CRUSHING" and "crush") or (flag == "BLOCK_REDUCED" and "block") or "hit"
  end
  if not kind or X.bleeding() then return end
  local m = measured()
  if not m then return end
  m[kind] = m[kind] + 1
  m.n = m.n + 1
end
-- the shares in percent, or nil before any swing
function X.measuredShares()
  local m = measured()
  if not m or m.n == 0 then return nil end
  local s = {n = m.n}
  for _, k in ipairs(KINDS) do s[k] = m[k] / m.n * 100 end
  s.avoid = s.miss + s.dodge + s.parry
  return s
end
function X.resetMeasured()
  local DB = NS.DB and NS.DB()
  if DB then DB.measured = nil end
end

-- ---------------------------------------------------------------- session log
X.log = {}
local SHOW = {
  {"def", "Defense", "%d"}, {"avoid", "Avoidance", "%.2f%%"}, {"hp", "Health", "%d"}, {"armor", "Armor", "%d"},
  {"ehp", "Effective HP", "%d"}, {"hit", "Hit", "%.2f%%"}, {"ex", "Expertise", "%.2f%%"}, {"holy", "Spell power", "%d"},
}
X.SHOW = SHOW
local function snapshot()
  local ok, t = pcall(function() return NS.liveStats and NS.liveStats() end)
  if not ok or type(t) ~= "table" then return nil end
  local s = {}
  for _, f in ipairs(SHOW) do local v = t[f[1]]; if type(v) == "number" and not issecret(v) then s[f[1]] = v end end
  s.level = UnitLevel and UnitLevel("player") or nil
  return s
end
X.snapshot = snapshot
local function deltas(a, b)
  local out = {}
  if not (a and b) then return out end
  for _, f in ipairs(SHOW) do
    local x, y = a[f[1]], b[f[1]]
    if x and y and math.abs(y - x) > (f[3] == "%d" and 0.5 or 0.005) then table.insert(out, {f[2], y - x, f[3]}) end
  end
  return out
end
X.deltas = deltas
function X.addLog(title, icon, d)
  table.insert(X.log, 1, {at = now(), title = title, icon = icon, d = d or {}})
  while #X.log > 40 do table.remove(X.log) end
end
-- a quiet refresh: the stats as they are now, unless a gear swap is being worked out
function X.quiet()
  if X.pending then return end
  local s = snapshot()
  if not s then return end
  -- a level or a Defense skill-up since the last quiet look is news; anything else (a buff) isn't
  local o = X.snap
  if o and s.level and o.level and s.level > o.level then X.addLog("Reached level " .. s.level, nil, deltas(o, s))
  elseif o and s.def and o.def and s.def > o.def and (s.hp == o.hp) then X.addLog("Defense skill +" .. math.floor(s.def - o.def + 0.5), nil, deltas(o, s)) end
  X.snap = s
end
-- gear changed in slot inv: compare in a moment, once the game's numbers have caught up
function X.gearChanged(inv)
  if X.pending then return end
  X.pending = {before = X.snap or snapshot(), inv = inv}
  local function done()
    local p = X.pending
    X.pending = nil
    if not p then return end
    local after = snapshot()
    local link = GetInventoryItemLink and GetInventoryItemLink("player", p.inv)
    local icon = GetInventoryItemTexture and GetInventoryItemTexture("player", p.inv)
    X.addLog(link and ("Equipped " .. link) or "Took off an item", icon, deltas(p.before, after))
    X.snap = after
  end
  if C_Timer and C_Timer.After then C_Timer.After(0.6, done) else done() end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({"UNIT_COMBAT", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD", "UNIT_STATS", "UNIT_AURA"}) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, a5)
  if event == "UNIT_COMBAT" then
    if a1 == "player" then pcall(X.onSwing, a2, a3, a5) end
  elseif event == "PLAYER_EQUIPMENT_CHANGED" then
    if a1 and a1 >= 1 and a1 <= 19 then X.gearChanged(a1) end
  elseif event == "PLAYER_ENTERING_WORLD" then
    X.snap = nil
    if C_Timer and C_Timer.After then C_Timer.After(2, X.quiet) end
  else
    if (a1 == nil or a1 == "player") then pcall(X.quiet) end
  end
end)
X.frame = ev

-- ---------------------------------------------------------------- upgrade marks
-- A small mark on items around the game: a gold star on items in your plan, a green arrow on items that would beat
-- what you wear for your goal (rings and trinkets against the weaker one, a two-hander against both hands). On:
--  * bag slots: the game's and any bag addon built on its item buttons (EllesmereUIBags, for one). Both call the
--    game's SetItemButtonDesaturated on every refresh; the mark goes on only when the button's bag, slot and icon
--    match an item in your bags, so no other button gets one.
--  * the loot roll window (Need / Greed) and quest rewards and choices.
-- Settings: "Upgrade marks" (cfg.marks, on unless turned off). Values are cached until your gear, goal or plan changes.
local PAIRS = {finger = {"finger1", "finger2"}, trinket = {"trinket1", "trinket2"}}
local markCache, markSig = {}, nil
local function marksOn() local DB = NS.DB and NS.DB(); return DB and DB.cfg.marks ~= false end
X.marksOn = marksOn
-- "plan", "up" or nil for an item link
function X.markFor(link)
  if not (link and NS.keyFromLink and NS.W and NS.I) then return nil end
  local key = NS.keyFromLink(link)
  local it = key and NS.I[key]
  if not it then return nil end
  local DB = NS.DB()
  for _, k in pairs(DB.plan or {}) do if k == key then return "plan" end end
  if not NS.canUse(it) then return nil end
  local W = NS.W
  local goal = W.current()
  local eq = NS.equippedKeys()
  local sig = goal .. "/" .. table.concat({eq.head or "", eq.chest or "", eq.mh or "", eq.oh or "", eq.finger1 or "", eq.trinket1 or "", tostring(DB.cfg.marks)}, ",")
  if sig ~= markSig then markCache, markSig = {}, sig end
  if markCache[key] ~= nil then return markCache[key] or nil end
  local st = NS.slotType and NS.slotType(it.s) or it.s
  local slots = PAIRS[st] or {it.s}
  local score = function(k, slot) local x = k and NS.I[k]; return x and W.score(x, goal, W.base(slot)) or 0 end
  local mine = W.score(it, goal, W.base(slots[1]))
  local worn
  if #slots == 2 then worn = math.min(score(eq[slots[1]], slots[1]), score(eq[slots[2]], slots[2]))
  elseif it.h == 4 then worn = score(eq.mh, "mh") + score(eq.oh, "oh")
  else worn = score(eq[slots[1]], slots[1]) end
  local up = mine > worn * 1.01 + 0.01
  markCache[key] = up and "up" or false
  return up and "up" or nil
end
function X.clearMarks() markCache, markSig = {}, nil end
-- put the mark (or none) on a button
function X.setMark(button, kind)
  if not button then return end
  local m = rawget(button, "leonsMark")
  if not kind then if m then m:Hide() end return end
  if not m then
    m = button:CreateTexture(nil, "OVERLAY", nil, 7)
    m:SetSize(14, 14)
    m:SetPoint("TOPLEFT", button, "TOPLEFT", 1, -1)
    button.leonsMark = m
  end
  if kind == "plan" then
    m:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"); m:SetVertexColor(1, 1, 1); m:SetTexCoord(0, 1, 0, 1)
  else
    m:SetTexture("Interface\\Buttons\\Arrow-Up-Up"); m:SetVertexColor(0.3, 1, 0.45); m:SetTexCoord(0, 1, 0, 1)
  end
  m:Show()
end
-- a bag slot button: its bag (the parent's ID, or GetBagID) and slot (its ID); only when the icon matches the item
function X.markBagButton(btn)
  local GetLink = C_Container and C_Container.GetContainerItemLink or GetContainerItemLink
  local GetInfo = C_Container and C_Container.GetContainerItemInfo
  if not btn or type(btn) ~= "table" then return end
  if not marksOn() then X.setMark(btn, nil) return end
  local ok, bag = pcall(function() return (btn.GetBagID and btn:GetBagID()) or (btn:GetParent() and btn:GetParent():GetID()) end)
  local ok2, slot = pcall(btn.GetID, btn)
  if not (ok and ok2 and type(bag) == "number" and type(slot) == "number" and bag >= -1 and bag <= 11 and slot >= 1) then return end
  local link = GetLink and GetLink(bag, slot)
  if not link then X.setMark(btn, nil) return end
  -- the button shows this item: its icon is the item's
  local icon = btn.icon or btn.Icon or (btn.GetName and btn:GetName() and _G[btn:GetName() .. "IconTexture"])
  local want = GetInfo and select(2, pcall(GetInfo, bag, slot))
  want = type(want) == "table" and want.iconFileID
  if icon and icon.GetTexture and want and icon:GetTexture() ~= want then return end
  local okM, kind = pcall(X.markFor, link)
  X.setMark(btn, okM and kind or nil)
end
if hooksecurefunc and type(SetItemButtonDesaturated) == "function" then
  hooksecurefunc("SetItemButtonDesaturated", function(btn) pcall(X.markBagButton, btn) end)
end
-- the loot roll window: GroupLootFrame1-4, each with its rollID
function X.markLootRolls()
  for i = 1, 4 do
    local f = _G["GroupLootFrame" .. i]
    if f and f:IsShown() and f.rollID and GetLootRollItemLink then
      local link = GetLootRollItemLink(f.rollID)
      local kind = marksOn() and link and select(2, pcall(X.markFor, link)) or nil
      X.setMark(f.IconFrame or f.Icon and f.Icon:GetParent() or f, type(kind) == "string" and kind or nil)
    end
  end
end
-- quest rewards and choices, in the quest window and the quest log
function X.markQuestRewards()
  local list = {}
  for _, b in ipairs((QuestInfoRewardsFrame and QuestInfoRewardsFrame.RewardButtons) or {}) do table.insert(list, b) end
  if #list == 0 then for i = 1, 10 do local b = _G["QuestInfoRewardsFrameQuestInfoItem" .. i]; if b then table.insert(list, b) end end end
  local inLog = QuestInfoFrame and QuestInfoFrame.questLog
  for _, b in ipairs(list) do
    if b:IsShown() and b.type and b.GetID then
      local link = inLog and GetQuestLogItemLink and GetQuestLogItemLink(b.type, b:GetID()) or (GetQuestItemLink and GetQuestItemLink(b.type, b:GetID()))
      local kind = marksOn() and link and select(2, pcall(X.markFor, link)) or nil
      X.setMark(b.Icon and b or b, type(kind) == "string" and kind or nil)
    else
      X.setMark(b, nil)
    end
  end
end
if hooksecurefunc and type(QuestInfo_Display) == "function" then
  hooksecurefunc("QuestInfo_Display", function() pcall(X.markQuestRewards) end)
end
local marks = CreateFrame("Frame")
for _, e in ipairs({"START_LOOT_ROLL", "PLAYER_EQUIPMENT_CHANGED", "QUEST_DETAIL", "QUEST_COMPLETE"}) do pcall(marks.RegisterEvent, marks, e) end
marks:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_EQUIPMENT_CHANGED" then X.clearMarks() return end
  if event == "START_LOOT_ROLL" then
    if C_Timer and C_Timer.After then C_Timer.After(0.1, function() pcall(X.markLootRolls) end) else pcall(X.markLootRolls) end
  else
    if C_Timer and C_Timer.After then C_Timer.After(0.1, function() pcall(X.markQuestRewards) end) end
  end
end)

-- ---------------------------------------------------------------- My sets
-- Gear sets you build yourself from items you own (Gear page): start from what you wear or from nothing, click a slot
-- for the items you own for it (best for your goal first; right-click empties it), pick an icon, then Equip (or
-- /lab set <name>), or Plan this set. DB.mysets = {{name, icon, items = {slot = item key}}}.
function NS.buildMySets(P, K, CW, MH)
  local C = K.C
  local W2 = 2 * CW + 14
  local card = K.card(P, W2, MH)
  card:SetPoint("TOPLEFT", CW + 14, 0)
  local t = K.text(card, 18, C.text, "", K.TITLEFONT); t:SetPoint("TOPLEFT", 16, -14); t:SetText("My sets")
  local n = K.text(card, 11, C.mute); n:SetPoint("TOPLEFT", 16, -42); n:SetWidth(W2 - 32); n:SetWordWrap(true)
  n:SetText("Build a set from items you own: click a slot for what you have for it, right-click to empty it, then Equip (or /lab set name).")
  local o = {sel = 1, rows = {}, slots = {}}
  X.sets = o
  local function DB() return NS.DB() end
  local function sets() local d = DB(); d.mysets = d.mysets or {}; return d.mysets end
  local function cur() return sets()[o.sel] end
  local LW = 170
  -- the list of sets
  local bNew = K.button(card, "New from what I wear", LW, 24, true); bNew:SetPoint("TOPLEFT", 16, -82)
  local bEmpty = K.button(card, "New empty set", LW, 24); bEmpty:SetPoint("TOPLEFT", 16, -110)
  for i = 1, 8 do
    local r = K.button(card, "", LW, 26)
    r:SetPoint("TOPLEFT", 16, -146 - (i - 1) * 29)
    r.ic = r:CreateTexture(nil, "ARTWORK"); r.ic:SetSize(20, 20); r.ic:SetPoint("LEFT", 4, 0); r.ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    r.t:ClearAllPoints(); r.t:SetPoint("LEFT", 30, 0); r.t:SetPoint("RIGHT", -4, 0); r.t:SetJustifyH("LEFT"); r.t:SetWordWrap(false)
    r:SetScript("OnClick", function() o.sel = i; o.draw() end)
    o.rows[i] = r
  end
  local function newSet(items)
    local list = sets()
    if #list >= 8 then NS.say("you have 8 sets; delete one first.") return end
    local m = {}
    for k, v in pairs(items or {}) do m[k] = v end
    local first
    for _, s in ipairs(NS.SLOTS) do if m[s.k] then first = m[s.k] break end end
    table.insert(list, {name = "Set " .. (#list + 1), icon = first and NS.I[first] and NS.I[first].id, items = m})
    o.sel = #list
    o.draw()
  end
  bNew:SetScript("OnClick", function() newSet((NS.equippedKeys())) end)
  bEmpty:SetScript("OnClick", function() newSet({}) end)
  -- the selected set: name, icon, slots, actions
  local RX = 16 + LW + 16
  local RWd = W2 - RX - 16
  local name = CreateFrame("EditBox", nil, card)
  name:SetSize(RWd - 44, 24); name:SetPoint("TOPLEFT", RX + 44, -82)
  name:SetFont(K.FONT, 14, ""); name:SetAutoFocus(false); name:SetTextInsets(6, 6, 0, 0)
  name:SetTextColor(C.text[1], C.text[2], C.text[3])
  do local bg = K.tex(name, "BACKGROUND", C.card2); bg:SetAllPoints(); K.border(name, C.line, 0.35) end
  name:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  name:SetScript("OnEditFocusLost", function(self) local st = cur(); if st and self:GetText() ~= "" then st.name = self:GetText(); o.draw() end end)
  local icon = CreateFrame("Button", nil, card)
  icon:SetSize(36, 36); icon:SetPoint("TOPLEFT", RX, -76)
  icon.t = icon:CreateTexture(nil, "ARTWORK"); icon.t:SetAllPoints(); icon.t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  K.border(icon, C.line, 0.6)
  -- the icon: click for the next of the set's items' icons
  icon:SetScript("OnClick", function()
    local st = cur(); if not st then return end
    local ids = {}
    for _, s in ipairs(NS.SLOTS) do local it = st.items[s.k] and NS.I[st.items[s.k]]; if it then table.insert(ids, it.id) end end
    if #ids == 0 then return end
    local at = 0
    for i, id in ipairs(ids) do if id == st.icon then at = i end end
    st.icon = ids[at % #ids + 1]
    o.draw()
  end)
  icon:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText("Set icon"); GameTooltip:AddLine("Click for the next of this set's items.", 1, 1, 1, true); GameTooltip:Show() end)
  icon:SetScript("OnLeave", K.hideTip)
  local cols, size = 9, math.min(40, math.floor((RWd - 8 * 4) / 9))
  for i, s in ipairs(NS.SLOTS) do
    local b = CreateFrame("Button", nil, card)
    b:SetSize(size, size)
    b:SetPoint("TOPLEFT", RX + ((i - 1) % cols) * (size + 4), -126 - math.floor((i - 1) / cols) * (size + 18))
    b.t = b:CreateTexture(nil, "ARTWORK"); b.t:SetAllPoints(); b.t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    K.border(b, C.line, 0.45)
    b.l = K.text(b, 9, C.mute); b.l:SetPoint("TOP", b, "BOTTOM", 0, -2); b.l:SetWidth(size + 4)
    b.k = s.k
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, btn)
      local st = cur(); if not st then return end
      if btn == "RightButton" then st.items[self.k] = nil; o.menu:Hide(); o.draw() return end
      o.pickFor = self.k
      o.drawMenu(self)
    end)
    b:SetScript("OnEnter", function(self)
      local st = cur(); local key = st and st.items[self.k]
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      if key and NS.I[key] then GameTooltip:SetHyperlink("item:" .. NS.I[key].id) else GameTooltip:SetText(s.n); GameTooltip:AddLine("Click for the items you own for it.", 1, 1, 1, true) end
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", K.hideTip)
    o.slots[i] = b
  end
  local by = -126 - 2 * (size + 18) - 8
  local bEquip = K.button(card, "Equip", 90, 26, true); bEquip:SetPoint("TOPLEFT", RX, by)
  local bPlan = K.button(card, "Plan this set", 110, 26); bPlan:SetPoint("LEFT", bEquip, "RIGHT", 6, 0)
  local bDel = K.button(card, "Delete", 80, 26); bDel:SetPoint("LEFT", bPlan, "RIGHT", 6, 0)
  local sum = K.text(card, 10, C.mute); sum:SetPoint("TOPLEFT", RX, by - 36); sum:SetWidth(RWd); sum:SetWordWrap(true)
  bEquip:SetScript("OnClick", function() local st = cur(); if st then NS.equipMap(st.items, st.name) end end)
  bPlan:SetScript("OnClick", function()
    local st = cur(); if not st then return end
    local d = DB(); for k, v in pairs(st.items) do d.plan[k] = v end
    NS.say("your plan now has " .. st.name .. "'s items."); if NS.refreshAll then NS.refreshAll() end
  end)
  bDel:SetScript("OnClick", function() local list = sets(); if list[o.sel] then table.remove(list, o.sel); o.sel = math.max(1, o.sel - 1); o.draw() end end)
  -- the fold-out: items you own for the slot
  local menu = CreateFrame("Frame", nil, card)
  menu:SetFrameStrata("DIALOG"); menu:SetSize(280, 260); menu:EnableMouse(true); menu:Hide()
  do local bg = K.tex(menu, "BACKGROUND", C.card2); bg:SetAllPoints(); K.border(menu, C.line, 0.8) end
  local mlist, mbody = K.scroller(menu, 268, 248)
  mlist:SetPoint("TOPLEFT", 6, -6)
  o.menu, o.mrows = menu, {}
  function o.drawMenu(anchor)
    local keys = NS.ownedForSlot(o.pickFor)
    menu:ClearAllPoints(); menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    local y = 0
    for i, key in ipairs(keys) do
      local it = NS.I[key]
      local r = o.mrows[i]
      if not r then
        r = CreateFrame("Button", nil, mbody); r:SetSize(258, 24)
        r.hl = K.tex(r, "HIGHLIGHT", {1, 1, 1}, 0.08); r.hl:SetAllPoints()
        r.ic = r:CreateTexture(nil, "ARTWORK"); r.ic:SetSize(20, 20); r.ic:SetPoint("LEFT", 2, 0)
        r.n = K.text(r, 11, C.text); r.n:SetPoint("LEFT", 26, 0); r.n:SetWidth(228); r.n:SetWordWrap(false)
        o.mrows[i] = r
      end
      r:SetPoint("TOPLEFT", 0, -y); y = y + 26
      r.ic:SetTexture(K.iconOf(it.id))
      r.n:SetText(K.qhex(it.q) .. it.n .. "|r")
      r:SetScript("OnClick", function() local st = cur(); if st then st.items[o.pickFor] = key; if not st.icon then st.icon = it.id end end; menu:Hide(); o.draw() end)
      r:Show()
    end
    for i = #keys + 1, #o.mrows do o.mrows[i]:Hide() end
    mlist:SetContentHeight(math.max(y, 1))
    mlist:Top()
    if #keys == 0 then NS.say("you don't own anything for that slot in your bags or on you.") return end
    menu:Show()
  end
  card:HookScript("OnHide", function() menu:Hide() end)
  function o.draw()
    local list = sets()
    if o.sel > #list then o.sel = #list end
    for i, r in ipairs(o.rows) do
      local st = list[i]
      if st then r:SetLabel(st.name); r.ic:SetTexture(st.icon and K.iconOf(st.icon) or "Interface\\Icons\\INV_Misc_QuestionMark"); r:SetOn(i == o.sel); r:Show() else r:Hide() end
    end
    local st = cur()
    for _, w in ipairs({name, icon, bEquip, bPlan, bDel, sum}) do w:SetShown(st and true or false) end
    for _, b in ipairs(o.slots) do b:SetShown(st and true or false) end
    if not st then return end
    if not name:HasFocus() then name:SetText(st.name) end
    icon.t:SetTexture(st.icon and K.iconOf(st.icon) or "Interface\\Icons\\INV_Misc_QuestionMark")
    local have, total = 0, 0
    for _, b in ipairs(o.slots) do
      local key = st.items[b.k]
      local it = key and NS.I[key]
      b.t:SetTexture(it and K.iconOf(it.id) or "Interface\\PaperDoll\\UI-Backpack-EmptySlot")
      b.l:SetText(NS.SLOTBYKEY[b.k].n)
      if it then total = total + 1 end
    end
    local eq = NS.equippedKeys()
    for k, v in pairs(st.items) do if eq[k] == v then have = have + 1 end end
    sum:SetText(string.format("%d of %d slots filled; you're wearing %d of them. Equip swaps the rest in from your bags.", total, #NS.SLOTS, have))
  end
  X.mySetsDraw = o.draw
end
function NS.mySetsRefresh() if X.mySetsDraw then X.mySetsDraw() end end
