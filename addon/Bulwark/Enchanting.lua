-- Leon's Academy: the Enchanting page (Theory Crafter, under Character). Laid out like Character: your model with
-- every slot around it, Equipped or Theory, but each slot shows its enchant: the one on it now (read live from the
-- game) or the one you planned, marked against the best enchant for your goal. The right side lists every enchant
-- that fits the slot you pick, best for your goal first, with what it gives and where it comes from; click one to
-- plan it. With no slot picked, it lists every slot and what's still to get.
local ADDON, NS = ...
local GREEN, GOLD, GREY, RED = "|cff4fe0a0", "|cffffd35a", "|cffaaaaaa", "|cffff6b7f"

-- an enchant's short name: "Enchant Chest - Greater Stats" reads "Greater Stats"
local function short(e) return e and (e.n:gsub("^Enchant [%w%s%-]- %- ", "")) or nil end
NS.enchShort = short
local function E() return (Bulwark_Data and Bulwark_Data.enchants) or {} end
local function statText(e)
  local parts = {}
  for k, v in pairs(e.st or {}) do table.insert(parts, "+" .. NS.f1(v) .. " " .. ((NS.STATNAME and NS.STATNAME[k]) or k)) end
  table.sort(parts)
  return #parts > 0 and table.concat(parts, ", ") or "an effect (no stats to count)"
end

-- the enchants that fit slot k on item key ik, best for the goal first ({id, e, v})
local function choices(k, ik, goal)
  local list, EN = {}, E()
  for _, id in ipairs(NS.enchantsFor(k, ik)) do
    if EN[id] then table.insert(list, {id = id, e = EN[id], v = NS.W.score({st = EN[id].st, s = k}, goal)}) end
  end
  table.sort(list, function(x, y) if x.v ~= y.v then return x.v > y.v end return x.e.n < y.e.n end)
  return list
end
NS.enchChoices = choices

-- one slot as the page reads it: the item (worn or planned), its enchant (live or planned), the best one for the goal
-- and a state: "best" (has the best), "ok" (has one, a better one fits), "none" (can be enchanted, has none),
-- "na" (nothing there, or nothing fits)
local function slotState(k, mode, goal, eq, en)
  local DB = NS.DB()
  -- (2.9.58) the plan fits your theory's item, or what you wear where the theory has none
  local ik = (mode == "wear") and eq[k] or (DB.plan[k] or eq[k])
  -- (3.2.0) On you reads only what's on you: a bare slot no longer shows the planned enchant
  local have
  if mode == "wear" then have = en and en[k] else have = DB.ench[k] end
  local list = choices(k, ik, goal)
  local best = list[1]
  local st = "na"
  if mode == "wear" and not GetInventoryItemLink("player", NS.SLOTBYKEY[k].inv) then st = "na"
  elseif mode ~= "wear" and not ik then st = "na"
  elseif #list == 0 then st = have and "ok" or "na"
  -- nothing that fits adds to your goal (a spell power necklace for a tank): nothing to get, so not red
  elseif best and best.v <= 0 then st = have and "best" or "na"
  elseif have and best and (have == best.id or (E()[have] and NS.W.score({st = E()[have].st, s = k}, goal) >= best.v - 1e-9)) then st = "best"
  elseif have then st = "ok"
  else st = "none" end
  return {k = k, ik = ik, have = have, best = best, list = list, state = st, on = en and en[k]}
end
NS.enchSlotState = slotState

-- what's still to get: every slot whose planned enchant isn't on you now, grouped by where it comes from
local function toGet(eq, en)
  local DB, groups, order = NS.DB(), {}, {}
  for _, s in ipairs(NS.SLOTS) do
    local id = DB.ench[s.k]
    local e = id and E()[id]
    if e and en[s.k] ~= id then
      local src = e.src or "Enchanting"
      if not groups[src] then groups[src] = {}; table.insert(order, src) end
      table.insert(groups[src], {k = s.k, id = id, e = e})
    end
  end
  table.sort(order)
  return groups, order
end
NS.enchToGet = toGet

-- (3.2.0) the plan always carries the best enchant for your goal: every slot follows it on its own (no button), on the
-- planned item, or what you wear where the plan has none. A slot you set by hand (another enchant, or No enchant) keeps
-- your pick until you go back to best; picks are per class (DB.enchPick[class][slot] = enchant id or "none") and a
-- pick that no longer fits the slot's item is dropped.
function NS.enchPicks()
  local DB = NS.DB()
  DB.enchPick = DB.enchPick or {}
  local cls = (NS.playerClass and NS.playerClass()) or "any"
  DB.enchPick[cls] = DB.enchPick[cls] or {}
  return DB.enchPick[cls]
end
-- the best enchant for slot k on item ik for the goal: its id, or nil when nothing that fits adds to the goal
function NS.enchBestId(k, ik, goal)
  local best = choices(k, ik, goal or NS.W.current())[1]
  return (best and best.v > 0) and best.id or nil
end
-- plan enchant id (or nil for No enchant) by hand on slot k: the best clears the pick, anything else keeps it
function NS.enchPick(k, id)
  local DB, picks = NS.DB(), NS.enchPicks()
  local eq = NS.equippedKeys()
  DB.ench[k] = id
  if id and id == NS.enchBestId(k, DB.plan[k] or eq[k]) then picks[k] = nil else picks[k] = id or "none" end
end
-- every slot back to the best for your goal: picks cleared
function NS.enchBackToBest()
  local picks = NS.enchPicks()
  for k in pairs(picks) do picks[k] = nil end
  return NS.autoEnchants()
end
function NS.enchPickCount()
  local n = 0
  for _ in pairs(NS.enchPicks()) do n = n + 1 end
  return n
end
-- apply the best to every slot without a pick; returns how many changed (the custom sim you're on follows)
function NS.autoEnchants()
  if not (NS.DB and NS.W and NS.W.current and NS.SLOTS) then return 0 end
  local DB, goal, picks = NS.DB(), NS.W.current(), NS.enchPicks()
  local eq = NS.equippedKeys()
  local n = 0
  for _, s in ipairs(NS.SLOTS) do
    local k = s.k
    local ik = DB.plan[k] or eq[k]
    local p = picks[k]
    if p and p ~= "none" then
      local fits = false
      for _, id in ipairs(NS.enchantsFor(k, ik)) do if id == p then fits = true end end
      if not fits then picks[k] = nil; p = nil end
    end
    if not p and ik then
      local b = NS.enchBestId(k, ik, goal)
      if b and DB.ench[k] ~= b then DB.ench[k] = b; n = n + 1 end
    end
  end
  if n > 0 then
    local S = NS.sim
    if S and S.active and S.active() and S.touch then S.touch() end
  end
  return n
end

local STATECOL = {best = {0.31, 0.88, 0.63}, ok = {1, 0.83, 0.35}, none = {1, 0.42, 0.5}}
local SLOTTEX = {head = "HeadSlot", neck = "NeckSlot", shoulder = "ShoulderSlot", back = "BackSlot", chest = "ChestSlot",
  wrist = "WristSlot", hands = "HandsSlot", waist = "WaistSlot", legs = "LegsSlot", feet = "FeetSlot",
  finger1 = "Finger0Slot", finger2 = "Finger1Slot", trinket1 = "Trinket0Slot", trinket2 = "Trinket1Slot",
  mh = "MainHandSlot", oh = "SecondaryHandSlot", relic = "RangedSlot"}
local function emptyTex(k)
  local ok, _, t = pcall(GetInventorySlotInfo, SLOTTEX[k])
  return ok and t or 134400
end

-- (2.9.58) an enchant's icon: its spell's, else its scroll's or kit's
local function enchIcon(e)
  local t = e and e.sp and GetSpellTexture and GetSpellTexture(e.sp)
  if not t and e and e.i then t = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(e.i)) or (GetItemIcon and GetItemIcon(e.i)) end
  return t or 136244
end
NS.enchIcon = enchIcon
-- a wrapped text's height: the game's when it knows it, else from its lines and length
function NS.textHeight(fs, s, size, width)
  local h = fs.GetStringHeight and fs:GetStringHeight()
  if type(h) == "number" and h > 0 then return h end
  local n = 0
  for line in (tostring(s) .. "\n"):gmatch("(.-)\n") do
    local plain = line:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    n = n + math.max(1, math.ceil(#plain * size * 0.5 / width))
  end
  return n * (size + 3)
end
function NS.makeEnchantPage(K, P, W0, H0)
  local C = K.C
  -- (2.9.58) the page shows your planned enchants (no Equipped / Theory): each slot's icon is its planned enchant,
  -- its mark says whether it's on you now
  -- (2.9.59) it opens on what you have on; Planned shows your plan. Enchant icons in both
  local o = {mode = "wear", sel = nil, slots = {}}
  -- (2.9.39) a planned enchant goes into the custom sim you're on; it never makes a new sim or changes the gear
  function o.keepSim()
    local S = NS.sim
    if S and S.active and S.active() and S.touch then S.touch() end
  end
  NS.enchantPage = o
  local I = Bulwark_Data.items
  -- ---------------------------------------------------------------- the doll: model, slots, each slot's enchant
  local DW = 452
  local doll = K.card(P, DW, H0, C.card)
  doll:SetPoint("TOPLEFT")
  local tt = K.text(doll, 16, C.line, "", K.TITLEFONT); tt:SetPoint("TOPLEFT", 16, -12); tt:SetText("Enchanting")
  o.sub = K.text(doll, 11, C.mute); o.sub:SetPoint("TOPLEFT", tt, "BOTTOMLEFT", 0, -3); o.sub:SetWidth(250); o.sub:SetJustifyH("LEFT")
  o.bTheory = K.button(doll, "Planned", 64, 22); o.bTheory:SetPoint("TOPRIGHT", -14, -14)
  o.bWear = K.button(doll, "On you", 64, 22); o.bWear:SetPoint("RIGHT", o.bTheory, "LEFT", -1, 0)
  o.bWear:SetScript("OnClick", function() o.mode = "wear"; o.draw() end)
  o.bTheory:SetScript("OnClick", function() o.mode = "plan"; o.draw() end)
  local stage = CreateFrame("Frame", nil, doll)
  stage:SetPoint("TOPLEFT", 66, -60); stage:SetSize(320, 382)
  local sbg = K.tex(stage, "BACKGROUND", {0.03, 0.015, 0.03}, 0.9); sbg:SetAllPoints()
  K.border(stage, C.line, 0.12)
  local okM, model = pcall(CreateFrame, "PlayerModel", nil, stage)
  if okM and model then
    model:SetAllPoints()
    model:SetScript("OnShow", function(self) pcall(self.SetUnit, self, "player") end)
  end
  local SZ, STEP = 40, 48
  local function slotButton(k, x, y, side)
    local b = CreateFrame("Button", nil, doll)
    b:SetSize(SZ, SZ); b:SetPoint("TOPLEFT", x, y)
    b.ring = K.tex(b, "BACKGROUND", C.line); b.ring:SetPoint("TOPLEFT", -3, 3); b.ring:SetPoint("BOTTOMRIGHT", 3, -3); b.ring:Hide()
    b.icon = K.itemIcon(b, SZ); b.icon:SetAllPoints(); b.icon:EnableMouse(false)
    b.dot = K.tex(b, "OVERLAY", C.green); b.dot:SetSize(9, 9); b.dot:SetPoint("BOTTOMRIGHT", -2, 2)
    local hl = K.tex(b, "HIGHLIGHT", {1, 1, 1}, 0.15); hl:SetAllPoints()
    -- the enchant's name beside the slot, over the model's edge (under the weapons, a line at the bottom)
    b.en = false
    if side then
      b.en = K.text(stage, 10, C.text); b.en:SetWidth(128); b.en:SetWordWrap(true)
      if b.en.SetMaxLines then b.en:SetMaxLines(2) end
      if side == "L" then b.en:SetPoint("LEFT", b, "RIGHT", 8, 0); b.en:SetJustifyH("LEFT")
      else b.en:SetPoint("RIGHT", b, "LEFT", -8, 0); b.en:SetJustifyH("RIGHT") end
    end
    b.slotKey, b.s = k, false
    b:SetScript("OnEnter", function(self)
      local s = self.s
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
      GameTooltip:SetText(NS.SLOTBYKEY[k].n)
      if s then
        local he = s.have and E()[s.have]
        GameTooltip:AddLine((o.mode == "wear" and "On it now: " or "Planned: ") .. (he and (GREEN .. he.n .. "|r") or (s.have and ("an enchant (id " .. s.have .. ")") or (GREY .. "no enchant|r"))), 1, 1, 1, true)
        if s.best and (s.best.v or 0) > 0 then GameTooltip:AddLine("Best for your goal: " .. s.best.e.n .. " (" .. statText(s.best.e) .. ")", 1, 0.83, 0.35, true)
        elseif s.state == "na" then GameTooltip:AddLine("Nothing to enchant here.", 0.6, 0.6, 0.6) end
      end
      GameTooltip:AddLine(o.sel == k and "Click again to see every slot" or "Click to see every enchant for this slot", 0.6, 0.6, 0.6)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", K.hideTip)
    b:SetScript("OnClick", function(self) o.sel = (o.sel ~= self.slotKey) and self.slotKey or nil; o.draw() end)
    o.slots[k] = b
    return b
  end
  for i, k in ipairs({"head", "neck", "shoulder", "back", "chest", "wrist"}) do slotButton(k, 16, -60 - (i - 1) * STEP * 1.2, "L") end
  for i, k in ipairs({"hands", "waist", "legs", "feet", "finger1", "finger2", "trinket1", "trinket2"}) do slotButton(k, DW - 16 - SZ, -60 - (i - 1) * STEP, "R") end
  for i, k in ipairs({"mh", "oh", "relic"}) do slotButton(k, 226 - 70 + (i - 1) * (SZ + 10), -452) end
  -- the weapons' enchants and the page's totals, under the doll
  o.wline = K.text(doll, 10, C.text); o.wline:SetPoint("TOPLEFT", 16, -498); o.wline:SetWidth(DW - 32); o.wline:SetJustifyH("LEFT"); o.wline:SetWordWrap(false)
  -- the counts and what the marks mean, at the stage's bottom left (under the left column of slots)
  o.legend = K.text(stage, 10, C.mute); o.legend:SetPoint("BOTTOMLEFT", 8, 6); o.legend:SetWidth(200); o.legend:SetJustifyH("LEFT")
  -- the game font has no "■", so the squares are textures, tinted (r, g, b as 0-255)
  local function sq(hex)
    local r, g, b = tonumber(hex:sub(5, 6), 16), tonumber(hex:sub(7, 8), 16), tonumber(hex:sub(9, 10), 16)
    return string.format("|TInterface\\Buttons\\WHITE8X8:9:9:0:0:8:8:0:8:0:8:%d:%d:%d|t", r, g, b)
  end
  o.legend:SetText(sq(GREEN) .. " best   " .. sq(GOLD) .. " a better one fits   " .. sq(RED) .. " none")
  o.legendSq = sq
  o.total = K.text(stage, 10, C.text); o.total:SetPoint("BOTTOMLEFT", o.legend, "TOPLEFT", 0, 3); o.total:SetWidth(200); o.total:SetJustifyH("LEFT"); o.total:SetWordWrap(true)
  -- (3.2.0) the plan follows the best for your goal by itself; Back to best (shown once you've set a slot by hand)
  -- puts every slot back on it. Only enchants change: the view, the gear and the sims stay.
  o.bBest = K.button(doll, "Back to best", 140, 22, true); o.bBest:SetPoint("BOTTOMLEFT", 14, 12)
  o.bBest:SetScript("OnClick", function()
    local n = NS.enchPickCount()
    NS.enchBackToBest()
    NS.say(string.format("back to the best enchant for your goal on every slot (%d set by hand before).", n))
    NS.refreshAll()
  end)
  o.bBest:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Back to best")
    GameTooltip:AddLine("Your plan always carries the best enchant for your goal. Slots you set by hand keep your pick: this puts them back on the best.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  o.bBest:SetScript("OnLeave", K.hideTip)
  o.bCopy = K.button(doll, "Plan what I have on", 140, 22); o.bCopy:SetPoint("LEFT", o.bBest, "RIGHT", 6, 0)
  o.bCopy:Hide()  -- (2.9.58) gone from the page: the plan is what you want, not what you wear
  o.bCopy:SetScript("OnClick", function()
    local DB = NS.DB()
    local _, en = NS.equippedKeys()
    local n = 0
    for _, s in ipairs(NS.SLOTS) do if en[s.k] and E()[en[s.k]] then NS.enchPick(s.k, en[s.k]); n = n + 1 end end
    o.keepSim()
    NS.say(string.format("planned the %d enchants you have on now.", n))
    NS.refreshAll()
  end)

  -- ---------------------------------------------------------------- the right side: a slot's enchants, or every slot
  local RX, RW = DW + 8, W0 - DW - 8
  local right = K.card(P, RW, H0, C.card)
  right:SetPoint("TOPLEFT", RX, 0)
  o.head = K.text(right, 16, C.text, "", K.TITLEFONT); o.head:SetPoint("TOPLEFT", 14, -12)
  o.note = K.text(right, 11, C.mute); o.note:SetPoint("TOPLEFT", 14, -36); o.note:SetWidth(RW - 28); o.note:SetJustifyH("LEFT"); o.note:SetWordWrap(true)
  o.bNone = K.button(right, "No enchant", 90, 20); o.bNone:SetPoint("TOPRIGHT", -14, -12)
  o.bNone:SetScript("OnClick", function()
    if not o.sel then return end
    NS.enchPick(o.sel, nil)
    o.keepSim()
    NS.refreshAll()
  end)
  local list = K.scroller(right, RW - 16, H0 - 96)
  list:SetPoint("TOPLEFT", 8, -88)
  o.list = list
  local rows, heads = {}, {}
  local function row(i)
    local r = rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, list.child)
    r:SetSize(RW - 30, 40)
    r.bg = K.tex(r, "BACKGROUND", C.card2, 0.55); r.bg:SetAllPoints()
    r.mark = K.tex(r, "ARTWORK", C.line); r.mark:SetPoint("TOPLEFT"); r.mark:SetPoint("BOTTOMLEFT"); r.mark:SetWidth(3)
    r.hl = K.tex(r, "HIGHLIGHT", {1, 1, 1}, 0.06); r.hl:SetAllPoints()
    r.n = K.text(r, 12, C.text); r.n:SetPoint("TOPLEFT", 10, -5); r.n:SetPoint("RIGHT", r, "RIGHT", -80, 0); r.n:SetWordWrap(false); r.n:SetJustifyH("LEFT")
    r.d = K.text(r, 10, C.mute); r.d:SetPoint("TOPLEFT", 10, -22); r.d:SetPoint("RIGHT", r, "RIGHT", -80, 0); r.d:SetWordWrap(false); r.d:SetJustifyH("LEFT")
    r.v = K.text(r, 12, C.text); r.v:SetPoint("RIGHT", -10, 6); r.v:SetJustifyH("RIGHT")
    r.tag = K.text(r, 9, C.mute); r.tag:SetPoint("RIGHT", -10, -9); r.tag:SetJustifyH("RIGHT")
    rows[i] = r
    return r
  end
  local function headRow(i)
    local h = heads[i]
    if h then return h end
    h = K.text(list.child, 10, C.gold); h:SetWidth(RW - 30); h:SetJustifyH("LEFT")
    heads[i] = h
    return h
  end
  o.rows = rows

  local function slotLabel(k) return NS.SLOTBYKEY[k] and NS.SLOTBYKEY[k].n or k end
  function o.draw()
    if not (NS.DB and NS.W) then return end
    pcall(NS.autoEnchants)
    local DB, goal = NS.DB(), NS.W.current()
    local picks = NS.enchPicks()
    local np = NS.enchPickCount()
    o.bBest:SetShown(np > 0)
    o.bBest:SetLabel(np == 1 and "Back to best (1 slot)" or ("Back to best (" .. np .. " slots)"))
    local eq, en = NS.equippedKeys()
    o.bWear:SetOn(o.mode == "wear"); o.bTheory:SetOn(o.mode ~= "wear")
    local gname = (NS.sim and NS.sim.goalName) and NS.sim.goalName(goal) or tostring(goal)
    o.sub:SetText((o.mode == "wear" and "What you have on now" or "Your planned enchants") .. ", against the best for " .. tostring(gname))
    -- the slots
    local states, have, best, none, fits = {}, 0, 0, 0, 0
    local wparts = {}
    for _, s in ipairs(NS.SLOTS) do
      local b = o.slots[s.k]
      local st = slotState(s.k, o.mode, goal, eq, en)
      states[s.k] = st
      b.s = st
      local it = st.ik and I[st.ik]
      local pe = st.have and E()[st.have]
      if o.mode ~= "wear" then
        if pe then b.icon:SetItem(enchIcon(pe), pe.q or 1); b.icon.icon:SetAlpha(st.on == st.have and 1 or 0.8)
        else b.icon:SetItem(emptyTex(s.k)); b.icon.icon:SetAlpha(0.35) end
      elseif o.mode == "wear" then
        -- (2.9.59) the enchant on you now, by its icon (an empty slot when there's none)
        local we = st.have and E()[st.have]
        if we then b.icon:SetItem(enchIcon(we), we.q or 1)
        else b.icon:SetItem(emptyTex(s.k)); b.icon.icon:SetAlpha(0.35) end
      elseif it then b.icon:SetItem(K.iconOf(it.id), it.q)
      else b.icon:SetItem(emptyTex(s.k)); b.icon.icon:SetAlpha(0.5) end
      local c = STATECOL[st.state]
      -- (2.9.58) the plan's marks: green on you, gold to get, red nothing planned (where one would help)
      if o.mode ~= "wear" and st.state ~= "na" then
        c = (st.have and st.on == st.have) and STATECOL.best or (st.have and STATECOL.ok) or STATECOL.none
      end
      b.dot:SetShown(c ~= nil)
      if c then b.dot:SetColorTexture(c[1], c[2], c[3], 1) end
      b.ring:SetShown(o.sel == s.k)
      local he = st.have and E()[st.have]
      local txt
      if st.state == "na" then txt = ""
      elseif he and o.mode ~= "wear" then txt = (st.on == st.have and GREEN or GOLD) .. short(he) .. "|r"
      elseif he then txt = (st.state == "best" and GREEN or GOLD) .. short(he) .. "|r"
      elseif st.have then txt = GOLD .. "enchanted|r"
      else txt = RED .. (o.mode ~= "wear" and "nothing planned" or "no enchant") .. "|r" end
      if b.en then b.en:SetText(txt)
      elseif txt ~= "" then table.insert(wparts, slotLabel(s.k) .. ": " .. txt) end
      if st.state ~= "na" then
        fits = fits + 1
        if st.have then have = have + 1 end
        if st.state == "best" then best = best + 1 end
        if st.state == "none" then none = none + 1 end
      end
    end
    o.states = states
    o.wline:SetText(#wparts > 0 and table.concat(wparts, "   ") or "")
    o.legend:SetText(o.mode == "wear" and (o.legendSq(GREEN) .. " best   " .. o.legendSq(GOLD) .. " a better one fits   " .. o.legendSq(RED) .. " none")
      or (o.legendSq(GREEN) .. " on you   " .. o.legendSq(GOLD) .. " to get   " .. o.legendSq(RED) .. " nothing planned"))
    if o.mode ~= "wear" then
      local onYou = 0
      for _, st in pairs(states) do if st.state ~= "na" and st.have and st.on == st.have then onYou = onYou + 1 end end
      o.total:SetText(string.format("%d of %d slots planned\n%s%d on you|r  ·  %s%d to get|r  ·  %s%d nothing planned|r",
        have, fits, GREEN, onYou, GOLD, have - onYou, RED, none))
    else
      o.total:SetText(string.format("%d of %d slots enchanted\n%s%d best|r  ·  %s%d could be better|r  ·  %s%d none|r",
        have, fits, GREEN, best, GOLD, have - best, RED, none))
    end
    o.counts = {have = have, fits = fits, best = best, none = none}
    -- the right side
    local y, ri, hi = 0, 0, 0
    local function H(s)
      hi = hi + 1
      local h = headRow(hi)
      h:ClearAllPoints(); h:SetPoint("TOPLEFT", 4, -y - 6); h:SetText(string.upper(s)); h:Show()
      y = y + 24
    end
    local function R(n, d, v, tag, marked, click)
      ri = ri + 1
      local r = row(ri)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); y = y + 42
      r.n:SetText(n); r.d:SetText(d or ""); r.v:SetText(v or ""); r.tag:SetText(tag or "")
      r.mark:SetShown(marked and true or false)
      r:SetScript("OnClick", click)
      r:Show()
      return r
    end
    if o.sel then
      local k = o.sel
      local st = states[k]
      o.head:SetText(slotLabel(k))
      o.bNone:Show()
      local wk, pk = eq[k], DB.plan[k]
      local we, pe = en[k] and E()[en[k]], DB.ench[k] and E()[DB.ench[k]]
      local wname = wk and I[wk] and I[wk].n or (GetInventoryItemLink("player", NS.SLOTBYKEY[k].inv) and "your item") or "nothing"
      local pname = pk and I[pk] and I[pk].n or (wk and "no item planned, so the one you have on" or "nothing planned")
      o.note:SetText("On now: " .. wname .. "  ·  " .. (we and (GREEN .. we.n .. "|r") or (en[k] and "an enchant" or (GREY .. "no enchant|r")))
        .. "\nPlanned: " .. pname .. "  ·  " .. (pe and (GREEN .. pe.n .. "|r") or (GREY .. "none|r"))
        .. "\n" .. GREY .. "Every enchant that fits " .. (pk and "the planned item" or wk and "the item you have on" or "it") .. ", best for your goal first. Your plan takes the best by itself; click another to keep it instead.|r")
      -- the enchants for the planned item (or what you wear when nothing is planned)
      local cl = choices(k, pk or wk, goal)
      if #cl == 0 then H("Nothing to enchant on this slot") end
      for i, c in ipairs(cl) do
        local tags = {}
        if en[k] == c.id then table.insert(tags, GREEN .. "on now|r") end
        if DB.ench[k] == c.id then table.insert(tags, picks[k] and "|cfff48cbayour pick|r" or "|cfff48cbaplanned|r") end
        R(((i == 1 and (c.v or 0) > 0) and (GOLD .. "Best  |r") or "") .. K.qhex(c.e.q or 1) .. c.e.n .. "|r",
          statText(c.e) .. (c.e.src and (GREY .. "  ·  " .. c.e.src .. "|r") or ""),
          string.format("%.1f", c.v), table.concat(tags, " "), DB.ench[k] == c.id,
          function()
            NS.enchPick(k, c.id)
            o.keepSim()
            NS.say("planned " .. c.e.n .. " for " .. slotLabel(k) .. ".")
            NS.refreshAll()
          end)
      end
    else
      o.head:SetText("Every slot")
      o.bNone:Hide()
      o.note:SetText("What's on each slot now and what you planned. Click a slot for every enchant that fits it.")
      H("Slots")
      for _, s in ipairs(NS.SLOTS) do
        local st = slotState(s.k, "wear", goal, eq, en)
        local ps = slotState(s.k, "plan", goal, eq, en)
        if st.state ~= "na" or ps.state ~= "na" then
          local we, pe = en[s.k] and E()[en[s.k]], DB.ench[s.k] and E()[DB.ench[s.k]]
          local same = en[s.k] and en[s.k] == DB.ench[s.k]
          local d = "Planned: " .. (pe and ((same and GREEN or GOLD) .. short(pe) .. "|r") or (GREY .. "none|r"))
            .. ((ps.best and ps.best.v > 0 and ps.best.id ~= DB.ench[s.k]) and (GREY .. "  ·  best: " .. short(ps.best.e) .. "|r") or "")
          R(slotLabel(s.k) .. ":  " .. (we and ((st.state == "best" and GREEN or GOLD) .. short(we) .. "|r") or (en[s.k] and "enchanted" or (RED .. "no enchant|r"))),
            d, "", same and (GREEN .. "on|r") or (pe and (GOLD .. "to get|r") or ""), false,
            function() o.sel = s.k; o.draw() end)
        end
      end
      -- still to get: planned enchants that aren't on you yet, by where they come from
      local groups, order = toGet(eq, en)
      o.toGet = 0
      if #order > 0 then
        for _, src in ipairs(order) do
          H("To get: " .. src)
          for _, g in ipairs(groups[src]) do
            o.toGet = o.toGet + 1
            R(K.qhex(g.e.q or 1) .. g.e.n .. "|r", slotLabel(g.k) .. "  ·  " .. statText(g.e), "", "", false,
              function() o.sel = g.k; o.draw() end)
          end
        end
      else
        H("To get")
        R(GREY .. "Nothing: every planned enchant is on you|r", "Your plan takes the best enchant for your goal by itself.", "", "", false, nil)
      end
    end
    for i = ri + 1, #rows do rows[i]:Hide() end
    for i = hi + 1, #heads do heads[i]:Hide() end
    list:SetContentHeight(y + 8)
  end
  P.Refresh = function() o.draw() end
  return o
end

-- ================================================================ Librams and Arcanums (3.2.0)
-- Leon's Academy: Librams and Arcanums, under Enchanting in the sidebar. The head and legs arcanums Lorekeeper Lydros
-- makes in Dire Maul from a libram and its materials, the lesser ones from Mathredis Firestar, the two glove enchants
-- that share their reagents, and what each is worth for your goal. Facts from tools/librams.json (Data.lua's librams;
-- sources in THIRD_PARTY.md). Clicking an arcanum opens Enchanting on the head slot.
do
  local function LD() return (Bulwark_Data and Bulwark_Data.librams) or {} end
  NS.librams = LD
  -- how many of an item you have, bags and bank (nil when the data has no id for it)
  local function have(id)
    if not id then return nil end
    local n
    if C_Item and C_Item.GetItemCount then local ok, v = pcall(C_Item.GetItemCount, id, true); if ok then n = v end end
    if n == nil and GetItemCount then local ok, v = pcall(GetItemCount, id, true); if ok then n = v end end
    return tonumber(n) or 0
  end
  -- a material list: "1 Pristine Black Diamond, 2 Large Brilliant Shard (you have 3)", green once you have enough
  local function matText(mats)
    local parts = {}
    for _, m in ipairs(mats or {}) do
      local h = have(m[3])
      local s = m[2] .. " " .. m[1]
      if h then s = ((h >= m[2]) and GREEN or GREY) .. s .. " (" .. h .. ")|r" end
      table.insert(parts, s)
    end
    return table.concat(parts, ", ")
  end
  NS.libramMats = matText
  -- an arcanum's worth for your goal on the head, and whether it's the best there (or on the legs)
  local function worth(id, goal)
    local e = E()[id]
    if not (e and NS.W) then return 0, false end
    local DB, eq = NS.DB(), NS.equippedKeys()
    local v = NS.W.score({st = e.st, s = "head"}, goal)
    local bestHere = false
    for _, k in ipairs({"head", "legs"}) do
      if NS.enchBestId(k, DB.plan[k] or eq[k], goal) == id then bestHere = true end
    end
    return v, bestHere
  end
  NS.arcanumWorth = worth

  function NS.makeArcanumsPage(K, P, W0, H0)
    local C = K.C
    local o = {rows = {}, heads = {}}
    NS.arcanumsPage = o
    local card = K.card(P, W0, H0, C.card)
    card:SetPoint("TOPLEFT")
    local tt = K.text(card, 16, C.line, "", K.TITLEFONT); tt:SetPoint("TOPLEFT", 16, -12); tt:SetText("Librams and Arcanums")
    o.sub = K.text(card, 11, C.mute); o.sub:SetPoint("TOPLEFT", tt, "BOTTOMLEFT", 0, -3); o.sub:SetWidth(W0 - 32)
    o.sub:SetJustifyH("LEFT"); o.sub:SetWordWrap(true)
    o.src = K.text(card, 10, C.mute); o.src:SetPoint("BOTTOMLEFT", 16, 10); o.src:SetWidth(W0 - 32); o.src:SetJustifyH("LEFT")
    local LW = W0 - 32
    local list = K.scroller(card, W0 - 16, H0 - 96)
    list:SetPoint("TOPLEFT", 8, -64)
    o.list = list
    -- a block: a name line with a value on the right, then wrapped lines under it
    local function block(i)
      local b = o.rows[i]
      if b then return b end
      b = CreateFrame("Button", nil, list.child)
      b:SetWidth(LW)
      b.bg = K.tex(b, "BACKGROUND", C.card2, 0.55); b.bg:SetAllPoints()
      b.mark = K.tex(b, "ARTWORK", C.line); b.mark:SetPoint("TOPLEFT"); b.mark:SetPoint("BOTTOMLEFT"); b.mark:SetWidth(3)
      b.hl = K.tex(b, "HIGHLIGHT", {1, 1, 1}, 0.05); b.hl:SetAllPoints()
      b.n = K.text(b, 12, C.text); b.n:SetPoint("TOPLEFT", 10, -6); b.n:SetWidth(LW - 190); b.n:SetJustifyH("LEFT"); b.n:SetWordWrap(false)
      b.v = K.text(b, 11, C.text); b.v:SetPoint("TOPRIGHT", -10, -6); b.v:SetWidth(170); b.v:SetJustifyH("RIGHT"); b.v:SetWordWrap(false)
      b.d = K.text(b, 10, C.text); b.d:SetPoint("TOPLEFT", 10, -24); b.d:SetWidth(LW - 20); b.d:SetJustifyH("LEFT"); b.d:SetWordWrap(true)
      o.rows[i] = b
      return b
    end
    local function headRow(i)
      local h = o.heads[i]
      if h then return h end
      h = K.text(list.child, 10, C.gold); h:SetWidth(LW); h:SetJustifyH("LEFT")
      o.heads[i] = h
      return h
    end
    local textH = NS.textHeight
    o.textH = textH
    function o.draw()
      local D = LD()
      local goal = NS.W and NS.W.current() or nil
      local gname = (NS.sim and NS.sim.goalName and goal) and NS.sim.goalName(goal) or tostring(goal)
      local DB = NS.DB()
      o.sub:SetText("The best head and legs enchants come from Dire Maul's library, not an enchanter: one arcanum on your head, one on your legs. "
        .. "Worth shown for " .. tostring(gname) .. "; your Enchanting plan takes the best by itself. Click an arcanum to see it on Enchanting.")
      o.src:SetText("Source: " .. tostring(D.source or "ConquestCapped") .. ", in our own words. The number after a material: how many you have, bags and bank.")
      local y, ri, hi = 0, 0, 0
      o.blocks = {}
      local function H(s)
        hi = hi + 1
        local h = headRow(hi)
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", 4, -y - 6); h:SetText(string.upper(s)); h:Show()
        y = y + 24
      end
      local function B(key, name, value, lines, marked, click)
        ri = ri + 1
        local b = block(ri)
        local body = table.concat(lines, "\n")
        b.n:SetText(name); b.v:SetText(value or ""); b.d:SetText(body)
        local h = 30 + textH(b.d, body, 10, LW - 20) + 6
        b:SetHeight(h)
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, -y); y = y + h + 4
        b.mark:SetShown(marked and true or false)
        b:SetScript("OnClick", click)
        b:Show()
        o.blocks[key] = {b = b, h = h, top = y - h - 4}
        return b
      end
      local npc, un = D.npc or {}, D.unlock or {}
      H("Dire Maul arcanums: " .. tostring(npc.n or "Lorekeeper Lydros"))
      B("lydros", (npc.n or "Lorekeeper Lydros"), "",
        {tostring(npc.where or ""),
         GOLD .. "First: " .. tostring(un.quest or "Elven Legends") .. ".|r " .. tostring(un.how or ""),
         "Horde: " .. tostring(un.horde or "") .. ".  Alliance: " .. tostring(un.alliance or "") .. "."}, false, nil)
      for _, a in ipairs(D.arcanums or {}) do
        local e = E()[a.e]
        local v, isBest = 0, false
        if goal and e then v, isBest = worth(a.e, goal) end
        local tags = {}
        for _, k in ipairs({"head", "legs"}) do
          if DB.ench[k] == a.e then table.insert(tags, "planned on " .. (k == "head" and "head" or "legs")) end
        end
        local val = (isBest and (GREEN .. "best for your goal|r  ") or "") .. (v > 0 and string.format("%.1f", v) or (GREY .. "0|r"))
        local lines = {
          GREEN .. tostring(a.effect) .. "|r  ·  " .. GREY .. "head or legs  ·  for " .. tostring(a["for"] or "") .. "|r",
          "Turn in: 1 " .. tostring(a.libram) .. ", " .. matText(a.mats),
          "Libram: " .. tostring(a.drops or ""),
        }
        if a.reagent then table.insert(lines, "Soulbound " .. a.reagent .. ": " .. tostring(a.farm or "")) end
        if #tags > 0 then table.insert(lines, "|cfff48cba" .. table.concat(tags, ", ") .. "|r") end
        B(a.e, K.qhex((e and e.q) or 2) .. tostring(a.n) .. "|r" .. (a.new and (GOLD .. "  new in Forever|r") or ""), val, lines, isBest,
          function()
            local p = NS.enchantPage
            if p then p.sel = "head"; p.mode = "plan" end
            if NS.ui then NS.ui.open("enchanting") end
          end)
      end
      H("Good to know")
      B("rules", "Arcanums and librams", "", (function() local t = {} for _, r in ipairs(D.rules or {}) do table.insert(t, "- " .. r) end return t end)(), false, nil)
      local L = D.lesser or {}
      H("Lesser arcanums: " .. tostring(L.npc and L.npc.n or "Mathredis Firestar"))
      B("mathredis", tostring(L.npc and L.npc.n or "Mathredis Firestar"), "", {tostring(L.npc and L.npc.where or ""), tostring(L.how or "")}, false, nil)
      for i, l in ipairs(L.list or {}) do
        -- its worth: the best of its versions (Voracity's five) for your goal
        local v, best = 0, false
        for _, id in ipairs(l.e or {}) do
          if goal and E()[id] then local x, b = worth(id, goal); if x > v then v = x end; best = best or b end
        end
        B("lesser" .. i, K.qhex(2) .. tostring(l.n) .. "|r", (best and (GREEN .. "best for your goal|r  ") or "") .. (v > 0 and string.format("%.1f", v) or (GREY .. "0|r")),
          {GREEN .. tostring(l.effect) .. "|r  ·  " .. GREY .. "head or legs|r",
           "Turn in: 1 " .. tostring(l.libram) .. ", 30 gold, " .. matText(l.mats)}, best, nil)
      end
      local G = D.gloves or {}
      H("Glove enchants from the same reagents")
      B("gloves", "For enchanters", "", {tostring(G.how or "")}, false, nil)
      for _, g in ipairs(G.list or {}) do
        local e = E()[g.e]
        local v = (goal and e and NS.W) and NS.W.score({st = e.st, s = "hands"}, goal) or 0
        B(g.e, K.qhex((e and e.q) or 2) .. tostring(g.n) .. "|r", v > 0 and string.format("%.1f", v) or (GREY .. "0|r"),
          {GREEN .. tostring(g.effect) .. "|r", "Materials: " .. matText(g.mats)}, false, nil)
      end
      if D.zanza then
        H("Zul'Gurub")
        B("zanza", "Savage Guard", "", {tostring(D.zanza)}, false, nil)
      end
      for i = ri + 1, #o.rows do o.rows[i]:Hide() end
      for i = hi + 1, #o.heads do o.heads[i]:Hide() end
      o.height = y
      list:SetContentHeight(y + 8)
    end
    P.Refresh = function() o.draw() end
    return o
  end
end

-- ================================================================ Professions (2.9.89)
-- Leon's Academy: the Professions page (Bulwark, since 3.20.0). Every profession with its recipes, built from the recipe data
-- in Data.lua (tools/build_professions.py), and what you know, read from the game: your skill from the skill list, and
-- each recipe you know (with its difficulty and reagents) from your profession window whenever you open it. Recipes
-- Forever added that the data doesn't have show up once you've opened the window that knows them. Tabs: All recipes,
-- Favorites, and any tab a later module adds with NS.prof.addTab.
do
  local GREEN2, GOLD2, GREY2, RED2 = "|cff4fe0a0", "|cffffd35a", "|cffaaaaaa", "|cffff6b7f"
  local PROF = {tabs = {}}
  NS.prof = PROF
  local function PD() return (Bulwark_Data and Bulwark_Data.professions) or {list = {}, recipes = {}, mats = {}, gather = {}} end
  local RANKS = {{75, "Apprentice"}, {150, "Journeyman"}, {225, "Expert"}, {300, "Artisan"}}
  -- the game's difficulty for a known recipe: its colour and word
  local DIFF = {optimal = {"|cffff8040", "Orange"}, medium = {"|cffffff00", "Yellow"}, easy = {"|cff40c040", "Green"},
    trivial = {"|cff808080", "Grey"}}
  local function stamp() return (NS.now and NS.now()) or (GetServerTime and GetServerTime()) or 0 end
  local DIFFENUM = {[0] = "optimal", [1] = "medium", [2] = "easy", [3] = "trivial"}
  PROF.DIFF = DIFF

  function PROF.list() return PD().list or {} end
  function PROF.info(name)
    for _, p in ipairs(PROF.list()) do if p.n == name then return p end end
  end
  local function byLine(line)
    for _, p in ipairs(PROF.list()) do if p.line == line then return p end end
  end
  function PROF.rankName(max)
    for _, r in ipairs(RANKS) do if (max or 0) <= r[1] then return r[2] end end
    return "Artisan"
  end
  -- what Leon's Academy keeps per character: skills {[prof] = {r, m, t}}, known {[prof] = {[key] = recipe}},
  -- fav {[prof] = {[key] = true}}
  function PROF.store()
    local DB = NS.DB and NS.DB()
    if not DB then PROF.tmp = PROF.tmp or {skills = {}, known = {}, fav = {}}; return PROF.tmp end
    DB.prof = DB.prof or {}
    local s = DB.prof
    s.skills, s.known, s.fav = s.skills or {}, s.known or {}, s.fav or {}
    return s
  end
  function PROF.skill(name)
    if name == "Lockpicking" then return PROF.store().lock end -- (3.24.0) not a profession: kept apart from their count
    return PROF.store().skills[name]
  end

  -- a recipe's key: its product, else its spell, else its name
  local function keyOf(i, sp, n)
    if i then return "i" .. i end
    if sp then return "s" .. sp end
    return "n" .. tostring(n)
  end
  PROF.keyOf = keyOf
  local function idOf(link) return link and tonumber(tostring(link):match("item:(%d+)")) end
  local function spellOf(link) return link and tonumber(tostring(link):match("enchant:(%d+)") or tostring(link):match("spell:(%d+)")) end

  -- how many of an item you have, bags and bank
  function PROF.have(id)
    if not id then return 0 end
    local ok, n = false, nil
    if C_Item and C_Item.GetItemCount then ok, n = pcall(C_Item.GetItemCount, id, true) end
    if (not ok or type(n) ~= "number") and GetItemCount then ok, n = pcall(GetItemCount, id, true) end
    return (ok and type(n) == "number") and n or 0
  end
  function PROF.matName(id)
    local m = PD().mats[id]
    if m then return m.n, m.q end
    local n, _, q = nil, nil, nil
    if GetItemInfo then local ok, a, _, c = pcall(GetItemInfo, id); if ok then n, q = a, c end end
    return n or ("item " .. tostring(id)), q
  end
  -- (2.9.91) how many you have in your bags and in your bank, apart: bags, bank. The bank count is what the game
  -- remembers from your last visit.
  function PROF.haveSplit(id)
    local all = PROF.have(id)
    if not id then return 0, 0 end
    local ok, n = false, nil
    if C_Item and C_Item.GetItemCount then ok, n = pcall(C_Item.GetItemCount, id, false) end
    if (not ok or type(n) ~= "number") and GetItemCount then ok, n = pcall(GetItemCount, id, false) end
    local bags = math.min(all, (ok and type(n) == "number") and n or 0)
    return bags, all - bags
  end

  -- ---------------------------------------------------------------- prices (2.9.91, 2.16.0)
  PROF.AHCUT = 0.95 -- the auction house keeps 5% of a sale
  -- (2.16.0) what vendor windows have shown you: per item, the price of one from a vendor that sells it without a
  -- limit (u) and from one that sells only a few at a time (l, limited stock), with when (t)
  function PROF.stock()
    local s = PROF.store()
    s.stock = s.stock or {}
    return s.stock
  end
  -- what a vendor sells one for, and whether that's only in limited stock: a vendor you've seen selling it with no
  -- limit first (its price, your standing's discount included), else the data's vendor price (limited when the only
  -- vendors you've seen sell it in limited stock), else a limited vendor's price you've seen. nil when no vendor sells it.
  function PROF.vendorBuy(id)
    local seen = id and PROF.stock()[id]
    if seen and seen.u then return seen.u, false end
    local m = PD().mats[id]
    if m and m.bp and m.bp > 0 then return m.bp, (seen and seen.l) and true or false end
    if seen and seen.l then return seen.l, true end
    return nil, false
  end
  -- what a reagent costs to buy: the cheaper of a vendor's price and your last auction house scan (a vendor on a tie).
  -- A vendor with only limited stock counts only when the auction house has no price. With neither, what it sells to
  -- a vendor for (the least it's worth). Returns copper, how ("vendor", "ah", "sell" or "none"), then the vendor's
  -- price, the scan's price (nil when there's none) and whether the vendor's stock is limited.
  function PROF.price(id)
    local vp, lim = PROF.vendorBuy(id)
    local ah = NS.ahPrice and NS.ahPrice(id)
    if not (type(ah) == "number" and ah > 0) then ah = nil end
    if vp and not lim then
      if ah and ah < vp then return ah, "ah", vp, ah, lim end
      return vp, "vendor", vp, ah, lim
    end
    if ah then return ah, "ah", vp, ah, lim end
    if vp then return vp, "vendor", vp, ah, lim end
    local m = PD().mats[id] or {}
    if m.sv and m.sv > 0 then return m.sv, "sell", vp, ah, lim end
    return 0, "none", vp, ah, lim
  end
  -- (2.16.0) where a reagent's price comes from, in a few words: "vendor; auction house 1s 20c",
  -- "auction house; vendor 97c", "vendor, limited stock", "not scanned, at vendor sell price"
  function PROF.priceSource(id)
    local _, how, vp, ah, lim = PROF.price(id)
    if how == "vendor" then
      if lim then return "vendor, limited stock" end
      return ah and ("vendor; auction house " .. NS.money(ah)) or "vendor"
    elseif how == "ah" then
      if vp and lim then return "auction house; the vendor's stock is limited" end
      return vp and ("auction house; vendor " .. NS.money(vp)) or "auction house"
    elseif how == "sell" then
      return "not scanned, at vendor sell price"
    end
    return "no price"
  end
  -- read the open vendor window: every reagent it sells for gold, with the price of one and whether its stock is
  -- limited (the game gives how many are left; unlimited reads -1). Items the profession data doesn't know are kept
  -- only when they're trade goods. Returns how many it saved.
  function PROF.readVendor()
    if type(GetMerchantNumItems) ~= "function" then return 0 end
    local ok, n = pcall(GetMerchantNumItems)
    n = ok and tonumber(n) or 0
    local S, now, saved = PROF.stock(), stamp(), 0
    for i = 1, n do
      local okl, link = pcall(GetMerchantItemLink, i)
      local id = okl and idOf(link)
      local price, qty, avail, ext
      if type(GetMerchantItemInfo) == "function" then
        -- (name, texture, price, quantity, numAvailable, isUsable, extendedCost) on older clients; newer ones put
        -- isPurchasable before isUsable, so extendedCost is the 8th value there
        local r = {pcall(GetMerchantItemInfo, i)}
        if r[1] then price, qty, avail = r[4], r[5], r[6]; if r[9] ~= nil then ext = r[9] else ext = r[8] end end
      elseif C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local oki, t = pcall(C_MerchantFrame.GetItemInfo, i)
        if oki and type(t) == "table" then price, qty, avail, ext = t.price, t.stackCount, t.numAvailable, t.hasExtendedCost end
      end
      price, qty, avail = tonumber(price) or 0, math.max(1, tonumber(qty) or 1), tonumber(avail) or -1
      local want = id and (PD().mats[id] ~= nil)
      if id and not want then
        local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
        if f then local okc, _, _, _, _, _, cls = pcall(f, id); want = okc and cls == 7 end
      end
      if want and price > 0 and ext ~= true then
        local each = math.floor(price / qty + 0.5)
        local e = S[id] or {}
        local k = (avail >= 0) and "l" or "u"
        e[k] = e[k] and math.min(e[k], each) or each
        e.t = now
        S[id] = e
        saved = saved + 1
      end
    end
    return saved
  end
  do
    local f = CreateFrame and CreateFrame("Frame")
    if f then
      pcall(f.RegisterEvent, f, "MERCHANT_SHOW")
      -- a moment after it opens, when the window has its items (as the Merchant's Favor reader does)
      f:SetScript("OnEvent", function()
        if C_Timer and C_Timer.After then C_Timer.After(0.3, function() pcall(PROF.readVendor) end) else pcall(PROF.readVendor) end
      end)
      PROF.vendorEv = f
    end
  end
  -- what one of an item sells for: the auction house (your last scan, after its cut) or a vendor, whichever pays more
  function PROF.worth(id, sv)
    if not id then return 0, "none" end
    local m = PD().mats[id]
    sv = tonumber(sv) or (m and m.sv) or 0
    local ah = NS.ahPrice and NS.ahPrice(id)
    local a = (ah and ah > 0) and math.floor(ah * PROF.AHCUT) or 0
    if a > 0 and a >= sv then return a, "ah" end
    if sv > 0 then return sv, "sell" end
    return 0, "none"
  end
  -- how many one craft makes (the middle of a range)
  function PROF.made(row)
    local mk = (row.r and row.r.mk) or (row.k and row.k.mk) or 1
    if type(mk) == "table" then return ((tonumber(mk[1]) or 1) + (tonumber(mk[2]) or 1)) / 2 end
    return tonumber(mk) or 1
  end
  -- one craft's reagents at those prices: {all, vendor, ah, sell, none = copper by how it was priced, missing =
  -- reagents with no price, n = reagents}
  function PROF.cost(row)
    local rg = PROF.reagents(row)
    local t = {all = 0, vendor = 0, ah = 0, sell = 0, none = 0, missing = 0, n = 0}
    for j = 1, #rg, 2 do
      local p, how = PROF.price(rg[j])
      local c = p * (rg[j + 1] or 1)
      t.all, t[how], t.n = t.all + c, t[how] + c, t.n + 1
      if how == "none" then t.missing = t.missing + 1 end
    end
    return t
  end
  -- what one craft's product sells for, and how it was priced (enchants make no item: 0, "none")
  function PROF.value(row)
    if not row.i then return 0, "none" end
    local each, how = PROF.worth(row.i, row.r and row.r.sv)
    return each * PROF.made(row), how
  end
  -- a craft's cost in words: "Costs 1g 20s to craft (auction house 1g, vendors 20s)"
  function PROF.costText(c)
    if c.n == 0 then return "Reagents not known yet" end
    local parts = {}
    if c.ah > 0 then table.insert(parts, "auction house " .. NS.money(c.ah)) end
    if c.vendor > 0 then table.insert(parts, "vendors " .. NS.money(c.vendor)) end
    if c.sell > 0 then table.insert(parts, "vendor sell price " .. NS.money(c.sell) .. " (no scan)") end
    local s = "Costs " .. NS.money(c.all) .. " to craft" .. (#parts > 0 and (" (" .. table.concat(parts, ", ") .. ")") or "")
    if c.missing > 0 then s = s .. ", " .. c.missing .. " reagent" .. (c.missing == 1 and "" or "s") .. " with no price" end
    return s
  end
  -- a craft's profit: value - cost, or nil when either side has no price (no reagents known, or nothing to sell)
  function PROF.profit(row)
    local c = PROF.cost(row)
    local v, how = PROF.value(row)
    if c.n == 0 or c.missing > 0 or v <= 0 then return nil, c, v, how end
    return v - c.all, c, v, how
  end

  -- ---------------------------------------------------------------- reading the game
  -- your professions and skill, from the skill list (classic) or the profession list (modern clients)
  function PROF.readSkills()
    if not (NS.DB and NS.DB()) then return end
    local found, n, lock = {}, 0, nil
    if type(GetNumSkillLines) == "function" and type(GetSkillLineInfo) == "function" then
      local ok, cnt = pcall(GetNumSkillLines)
      for i = 1, (ok and tonumber(cnt) or 0) do
        local ok2, name, header, _, rank, _, _, max = pcall(GetSkillLineInfo, i)
        if ok2 and name and not header and PROF.info(name) then found[name] = {r = rank or 0, m = max or 0, t = stamp()}; n = n + 1 end
        if ok2 and name == "Lockpicking" and not header then lock = {r = rank or 0, m = max or 0, t = stamp()} end
      end
    end
    if lock then PROF.store().lock = lock end
    if n == 0 and type(GetProfessions) == "function" and type(GetProfessionInfo) == "function" then
      local ok, a, b, c, d, e, f = pcall(GetProfessions)
      for _, idx in ipairs(ok and {a, b, c, d, e, f} or {}) do
        local ok2, name, _, rank, max, _, _, line = pcall(GetProfessionInfo, idx)
        local p = ok2 and ((line and byLine(line)) or PROF.info(name))
        if p then found[p.n] = {r = rank or 0, m = max or 0, t = stamp()}; n = n + 1 end
      end
    end
    if n > 0 then PROF.store().skills = found end
    return n
  end

  -- (2.10.0) a profession by the window's name or skill line. Forever's profession calls report their own ids (not
  -- the classic skill lines), so the name decides; it's matched without case and without a "Classic " in front.
  -- A name that matches nothing is kept in PROF.lastMiss for /lab selftest.
  local function profFor(name, line)
    local p = name and PROF.info(name)
    if not p and type(name) == "string" and name ~= "" then
      local plain = name:gsub("^%s+", ""):gsub("%s+$", ""):gsub("^[Cc]lassic%s+", ""):lower()
      for _, x in ipairs(PROF.list()) do if x.n:lower() == plain then p = x end end
    end
    p = p or (line and byLine(line))
    if not p and type(name) == "string" and name ~= "" and name ~= "UNKNOWN" then PROF.lastMiss = name end
    return p and p.n
  end
  PROF.profFor = profFor
  -- (2.10.0) a window that shows someone else's recipes (a link in chat, a guild list): never yours to keep
  function PROF.othersWindow()
    local T = C_TradeSkillUI
    local function yes(f) if type(f) ~= "function" then return false end local ok, v = pcall(f); return ok and v == true end
    return yes(T and T.IsTradeSkillLinked) or yes(T and T.IsTradeSkillGuild) or yes(_G.IsTradeSkillLinked)
  end
  -- (2.10.0) whether a profession window is open: the game's own or the classic ones
  function PROF.windowOpen()
    for _, n in ipairs({"ProfessionsFrame", "TradeSkillFrame", "CraftFrame"}) do
      local f = _G[n]
      if type(f) == "table" and f.IsShown then local ok, v = pcall(f.IsShown, f); if ok and v then return true end end
    end
    return false
  end
  -- (2.10.0) whether you know a recipe's craft spell, without opening the window: the spellbook knows every recipe
  -- you've learned. Cached until a skill, spell or recipe event (PROF.forget).
  PROF.spellCache = {}
  local function askSpell(sp)
    if C_SpellBook and C_SpellBook.IsSpellKnown and C_SpellBook.IsSpellKnown(sp) then return true end
    if type(IsPlayerSpell) == "function" and IsPlayerSpell(sp) then return true end
    if type(IsSpellKnown) == "function" and IsSpellKnown(sp) then return true end
    return false
  end
  function PROF.spellKnown(sp)
    sp = tonumber(sp)
    if not sp then return false end
    local c = PROF.spellCache[sp]
    if c == nil then
      local ok, v = pcall(askSpell, sp)
      c = (ok and v == true) and true or false
      PROF.spellCache[sp] = c
    end
    return c
  end
  function PROF.forget() PROF.spellCache = {} end
  -- (2.23.0) the tools recipes need (rods, Blacksmith Hammer, Arclight Spanner, ...): {[id] = {n, q, sv, b}}, b = soulbound
  -- when made, so it can only be crafted. The game's own list of a recipe's tools wins over the data's.
  function PROF.toolInfo(id) return id and (PD().tools or {})[id] end
  function PROF.bound(id) local t = PROF.toolInfo(id); return (t and t.b) and true or false end
  local toolByName, toolFrom
  function PROF.toolId(name)
    if type(name) ~= "string" then return nil end
    if not toolByName or toolFrom ~= PD().tools then
      toolByName, toolFrom = {}, PD().tools
      for id, t in pairs(PD().tools or {}) do if t.n then toolByName[t.n:lower()] = id end end
    end
    return toolByName[name:lower()]
  end
  -- the tool names the game lists (any number of them, with or without a has-it flag after each) as tool ids. A
  -- workstation (an anvil, a forge) isn't an item, so it's left out.
  local function toolIds(...)
    local out = {}
    for i = 1, select("#", ...) do
      local id = PROF.toolId((select(i, ...)))
      if id then table.insert(out, id) end
    end
    return out
  end
  PROF.toolIds = toolIds
  local function keep(prof, rec)
    local S = PROF.store()
    S.known[prof] = S.known[prof] or {}
    rec.t = stamp()
    rec.at = S.skills[prof] and S.skills[prof].r or nil -- your skill when the window showed its colour
    S.known[prof][keyOf(rec.i, rec.s, rec.n)] = rec
  end
  local function setSkill(prof, rank, max)
    if prof and rank then PROF.store().skills[prof] = {r = rank, m = max or 0, t = stamp()} end
  end

  -- the open profession window: every recipe it lists is one you know. Only adds (a filtered window lists fewer).
  function PROF.scan()
    if not (NS.DB and NS.DB()) then return 0 end
    local got = 0
    -- (2.10.0) a linked or guild window lists someone else's recipes: read nothing from it
    if PROF.othersWindow() then PROF.lastScan, PROF.lastScanWhy = 0, "someone else's window"; return 0 end
    PROF.lastScanWhy = nil
    -- classic trade skills
    if type(GetTradeSkillLine) == "function" and type(GetNumTradeSkills) == "function" then
      local ok, name, rank, max = pcall(GetTradeSkillLine)
      local prof = ok and profFor(name)
      if prof then
        setSkill(prof, rank, max)
        local ok2, cnt = pcall(GetNumTradeSkills)
        for i = 1, (ok2 and tonumber(cnt) or 0) do
          local ok3, sname, stype = pcall(GetTradeSkillInfo, i)
          if ok3 and sname and stype ~= "header" and stype ~= "subheader" then
            local rec = {n = sname, d = DIFF[stype] and stype or nil, r = {}}
            local _, link = pcall(GetTradeSkillItemLink, i)
            rec.i = idOf(link)
            if not rec.i then rec.s = spellOf(link) end
            local _, lo, hi = pcall(GetTradeSkillNumMade, i)
            if tonumber(lo) then rec.mk = (tonumber(hi) and hi > lo) and {lo, hi} or lo end
            local _, nr = pcall(GetTradeSkillNumReagents, i)
            for j = 1, tonumber(nr) or 0 do
              local _, _, _, need = pcall(GetTradeSkillReagentInfo, i, j)
              local _, rl = pcall(GetTradeSkillReagentItemLink, i, j)
              local rid = idOf(rl)
              if rid then table.insert(rec.r, rid); table.insert(rec.r, tonumber(need) or 1) end
            end
            if type(GetTradeSkillTools) == "function" then
              local tr = {pcall(GetTradeSkillTools, i)}
              if tr[1] then rec.tl = toolIds(unpack(tr, 2)) end
            end
            keep(prof, rec); got = got + 1
          end
        end
      end
    end
    -- classic crafts (the Enchanting window on older clients)
    if type(GetCraftDisplaySkillLine) == "function" and type(GetNumCrafts) == "function" then
      local ok, name, rank, max = pcall(GetCraftDisplaySkillLine)
      local prof = ok and profFor(name)
      if prof then
        setSkill(prof, rank, max)
        local ok2, cnt = pcall(GetNumCrafts)
        for i = 1, (ok2 and tonumber(cnt) or 0) do
          local ok3, cname, _, ctype = pcall(GetCraftInfo, i)
          if ok3 and cname and ctype ~= "header" then
            local rec = {n = cname, d = DIFF[ctype] and ctype or nil, r = {}}
            local _, link = pcall(GetCraftItemLink, i)
            rec.i = idOf(link)
            if not rec.i then rec.s = spellOf(link) end
            local _, nr = pcall(GetCraftNumReagents, i)
            for j = 1, tonumber(nr) or 0 do
              local _, _, _, need = pcall(GetCraftReagentInfo, i, j)
              local _, rl = pcall(GetCraftReagentItemLink, i, j)
              local rid = idOf(rl)
              if rid then table.insert(rec.r, rid); table.insert(rec.r, tonumber(need) or 1) end
            end
            if type(GetCraftSpellFocus) == "function" then
              local tr = {pcall(GetCraftSpellFocus, i)}
              if tr[1] then rec.tl = toolIds(unpack(tr, 2)) end
            end
            keep(prof, rec); got = got + 1
          end
        end
      end
    end
    -- modern clients
    local T = C_TradeSkillUI
    if got == 0 and T and T.GetAllRecipeIDs and T.GetRecipeInfo then
      local prof
      if T.GetBaseProfessionInfo then
        local ok, info = pcall(T.GetBaseProfessionInfo)
        if ok and type(info) == "table" then
          prof = profFor(info.professionName, info.professionID)
            or profFor(info.parentProfessionName, info.parentProfessionID)
          -- the base profession can read 0 skill on newer clients: keep the skill list's then
          if prof and tonumber(info.skillLevel) and info.skillLevel > 0 then setSkill(prof, info.skillLevel, info.maxSkillLevel) end
        end
      end
      -- (2.10.0) older modern clients name the open profession through GetTradeSkillLine
      if not prof and T.GetTradeSkillLine then
        local ok, _, name, rank, max = pcall(T.GetTradeSkillLine)
        prof = ok and profFor(name) or nil
        if prof and tonumber(rank) and rank > 0 then setSkill(prof, rank, max) end
      end
      local ok, ids = pcall(T.GetAllRecipeIDs)
      if prof and ok and type(ids) == "table" then
        for _, rid in ipairs(ids) do
          local ok2, info = pcall(T.GetRecipeInfo, rid)
          if ok2 and type(info) == "table" and info.learned and info.name then
            local rec = {n = info.name, d = DIFFENUM[info.relativeDifficulty], r = {}, s = rid}
            local ok3, sc = false, nil
            if T.GetRecipeSchematic then ok3, sc = pcall(T.GetRecipeSchematic, rid, false) end
            if ok3 and type(sc) == "table" then
              rec.i = sc.outputItemID
              if sc.outputItemID then rec.s = nil end
              if sc.quantityMin then rec.mk = (sc.quantityMax and sc.quantityMax > sc.quantityMin) and {sc.quantityMin, sc.quantityMax} or sc.quantityMin end
              for _, slot in ipairs(sc.reagentSlotSchematics or {}) do
                local first = slot.reagents and slot.reagents[1]
                if first and first.itemID then table.insert(rec.r, first.itemID); table.insert(rec.r, slot.quantityRequired or 1) end
              end
            end
            if not rec.i then rec.i = idOf(info.hyperlink) end
            if T.GetRecipeRequirements then
              local ok4, req = pcall(T.GetRecipeRequirements, rid)
              if ok4 and type(req) == "table" then
                rec.tl = {}
                for _, q in ipairs(req) do
                  local id = type(q) == "table" and PROF.toolId(q.name)
                  if id then table.insert(rec.tl, id) end
                end
              end
            end
            keep(prof, rec); got = got + 1
          end
        end
      end
    end
    PROF.lastScan = got
    if got > 0 then PROF.lastScanAt = stamp() end
    return got
  end

  -- ---------------------------------------------------------------- the merged list
  -- one row per recipe: the data's recipe (r), what you know of it (k) and its key. Recipes you know that the data
  -- doesn't have come last as extra rows (r = nil).
  function PROF.recipes(prof)
    local out, data = {}, PD().recipes[prof] or {}
    local known = PROF.store().known[prof] or {}
    local byName, used = {}, {}
    for key, k in pairs(known) do if k.n then byName[k.n:lower()] = key end end
    -- (2.10.0) a recipe the window hasn't shown yet still counts as known when your spellbook has its craft spell
    -- (only for a profession you have). k.inf marks it: no difficulty or reagents read from the game yet.
    local mine = PROF.skill(prof) ~= nil
    for _, r in ipairs(data) do
      local key = keyOf(r.i, r.sp, r.n)
      local kk = known[key] and key or byName[r.n:lower()]
      if kk then used[kk] = true end
      local k = kk and known[kk] or nil
      if not k and mine and r.sp and PROF.spellKnown(r.sp) then k = {n = r.n, i = r.i, s = r.sp, inf = true} end
      table.insert(out, {r = r, k = k, key = key, n = r.n, sk = r.sk, i = r.i})
    end
    for key, k in pairs(known) do
      if not used[key] then table.insert(out, {k = k, key = key, n = k.n, i = k.i, extra = true}) end
    end
    return out
  end
  -- a row's reagents: the data's, else the game's
  function PROF.reagents(row)
    if row.r and row.r.r and #row.r.r > 0 then return row.r.r end
    return (row.k and row.k.r) or {}
  end
  -- (2.23.0) a row's tools (item ids): the game's, when its window listed them, else the data's
  function PROF.tools(row)
    if row.k and row.k.tl then return row.k.tl end
    return (row.r and row.r.tl) or {}
  end
  -- how many you could make now from your bags and bank (nil when the reagents aren't known)
  function PROF.canMake(row)
    local rg = PROF.reagents(row)
    if #rg == 0 then return nil end
    local n
    for j = 1, #rg, 2 do
      local c = math.floor(PROF.have(rg[j]) / math.max(1, rg[j + 1] or 1))
      n = n and math.min(n, c) or c
    end
    return n
  end
  -- where a recipe comes from, in words
  local function coins(c)
    c = tonumber(c) or 0
    if c <= 0 then return nil end
    local g, s, cp = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
    local t = {}
    if g > 0 then table.insert(t, g .. "g") end
    if s > 0 then table.insert(t, s .. "s") end
    if cp > 0 then table.insert(t, cp .. "c") end
    return table.concat(t, " ")
  end
  function PROF.learnText(row)
    if row.extra then return "Learned in game" end
    local l = row.r and row.r.l or {}
    local how = l[1]
    if how == "trainer" then return "Trainer" end
    if how == "vendor" then
      local f = (l[4] and l[4] ~= "Both") and (" (" .. l[4] .. ")") or ""
      local c = coins(l[3])
      return "Vendor: " .. tostring(l[2] or "?") .. f .. (c and (", " .. c) or "")
    end
    if how == "quest" then return "Quest: " .. tostring(l[2] or "?") .. ((l[3] and l[3] ~= "Both") and (" (" .. l[3] .. ")") or "") end
    if how == "drop" then
      local kind = ({boss = "Boss drop", rare = "Rare drop", zone = "World drop"})[l[2]] or "Drop"
      return kind .. ((tonumber(l[3]) and l[3] > 0) and string.format(" (%s%%)", NS.f1 and NS.f1(l[3]) or l[3]) or "")
    end
    if how == "item" then return "Recipe item" end
    return "Unknown source"
  end
  -- known, can learn now, or the skill it needs
  function PROF.status(prof, row)
    if row.k then
      local d = DIFF[row.k.d or ""]
      return "known", d and (d[1] .. "Known|r") or (GREEN2 .. "Known|r")
    end
    local s = PROF.skill(prof)
    if not row.sk then return "unknown", GREY2 .. "Skill ?|r" end
    if not s then return "nolearn", GREY2 .. "Skill " .. row.sk .. "|r" end
    if s.r >= row.sk then
      -- (3.14.0) the skill is there, but a faction standing or a specialization may still be missing: say which,
      -- instead of "Can learn" (Skill-Up already left these out of its route)
      local SUx = PROF.skillup
      if SUx and SUx.needs then
        local ok, nd = pcall(SUx.needs, prof, row)
        if ok and type(nd) == "table" then
          local r = row.r or {}
          for _, n in ipairs(nd) do
            if n.kind == "rep" and r.rep then return "needs", "|cffffa040Needs " .. SUx.standingName(r.rep[2]) .. "|r", n.text end
            if n.kind == "spec" and r.spec then return "needs", "|cffffa040Needs " .. (SUx.specName(r.spec)) .. "|r", n.text end
          end
        end
      end
      return "learn", GREEN2 .. "Can learn|r"
    end
    return "short", RED2 .. "Needs " .. row.sk .. "|r"
  end
  function PROF.counts(prof)
    local rows, known, inf = PROF.recipes(prof), 0, 0
    for _, r in ipairs(rows) do if r.k then known = known + 1; if r.k.inf then inf = inf + 1 end end end
    local fav = 0
    for _ in pairs(PROF.store().fav[prof] or {}) do fav = fav + 1 end
    return known, #rows, fav, inf
  end
  function PROF.isFav(prof, key) local f = PROF.store().fav[prof]; return f and f[key] or false end
  function PROF.toggleFav(prof, key)
    local S = PROF.store()
    S.fav[prof] = S.fav[prof] or {}
    if S.fav[prof][key] then S.fav[prof][key] = nil else S.fav[prof][key] = true end
    return S.fav[prof][key] == true
  end
  -- a tab beside All recipes and Favorites: draw(page, prof) draws into page.body and returns the content height;
  -- or give filter(row, prof) to show the recipe rows it keeps. hide(page) hides what a tab drew of its own (every
  -- tab's runs before each draw); after = "key" puts the tab right after that one. (3.24.0) only(prof) shows the tab
  -- just for the professions it's true for; short is the button's label once the tabs get narrow.
  function PROF.addTab(key, name, spec)
    for _, t in ipairs(PROF.tabs) do if t.key == key then t.name = name; t.draw, t.filter, t.hide, t.only, t.short = spec.draw, spec.filter, spec.hide, spec.only, spec.short; return t end end
    local t = {key = key, name = name, draw = spec.draw, filter = spec.filter, hide = spec.hide, only = spec.only, short = spec.short}
    local at = #PROF.tabs + 1
    for i, x in ipairs(PROF.tabs) do if spec.after and x.key == spec.after then at = i + 1 end end
    table.insert(PROF.tabs, at, t)
    if PROF.page then PROF.page.tabsChanged() end
    return t
  end
  -- (2.9.93) the tab buttons share the card's width: 112 wide while they fit, narrower once more tabs come. Width, step.
  function PROF.tabLayout(n, avail)
    avail = avail or 586
    local w = math.min(112, math.floor((avail - (n - 1) * 4) / math.max(1, n)))
    return w, w + 4
  end
  PROF.addTab("all", "All recipes", {filter = function() return true end})
  PROF.addTab("fav", "Favorites", {filter = function(row, prof) return PROF.isFav(prof, row.key) end})

  -- ---------------------------------------------------------------- events
  local pev = CreateFrame("Frame")
  for _, e in ipairs({"PLAYER_LOGIN", "SKILL_LINES_CHANGED", "TRADE_SKILL_SHOW", "TRADE_SKILL_UPDATE", "TRADE_SKILL_LIST_UPDATE",
      "TRADE_SKILL_DATA_SOURCE_CHANGED", "CRAFT_SHOW", "CRAFT_UPDATE", "NEW_RECIPE_LEARNED", "LEARNED_SPELL_IN_TAB",
      "SPELLS_CHANGED", "BAG_UPDATE_DELAYED"}) do
    pcall(pev.RegisterEvent, pev, e)
  end
  PROF.ev = pev
  -- (2.10.0) events come in bursts: one run 0.2s after the first, which reads the window if any event of the burst
  -- asked for it (before, the burst's first event decided, so a skill-list change just before the window opened
  -- skipped the read). A window that lists nothing yet (the game fills it a moment later) is read again after 0.5,
  -- 1.5 and 3 seconds while it's open.
  local EV = {due = false, scan = false, tries = 0, RETRY = {0.5, 1.5, 3}}
  PROF.evState = EV
  local NOSCAN = {PLAYER_LOGIN = true, SKILL_LINES_CHANGED = true, SPELLS_CHANGED = true}
  local function redraw()
    local o = PROF.page
    if o and o.P and o.P:IsShown() then o.draw() end
  end
  local run
  local function later(delay)
    if EV.due then return end
    EV.due = true
    if C_Timer and C_Timer.After then C_Timer.After(delay, run) else run() end
  end
  run = function()
    EV.due = false
    local want = EV.scan
    EV.scan = false
    PROF.readSkills()
    if want then
      local n = PROF.scan()
      if n > 0 or PROF.lastScanWhy then EV.tries = 0
      elseif EV.tries < #EV.RETRY and PROF.windowOpen() then
        EV.tries = EV.tries + 1
        EV.scan = true
        later(EV.RETRY[EV.tries])
      end
    end
    redraw()
  end
  pev:SetScript("OnEvent", function(_, event)
    if event == "BAG_UPDATE_DELAYED" then redraw(); return end
    PROF.forget()
    if event == "TRADE_SKILL_SHOW" or event == "CRAFT_SHOW" then EV.tries = 0 end
    if not NOSCAN[event] then EV.scan = true end
    later(0.2)
  end)

  -- ---------------------------------------------------------------- the page
  local SHOWS = {{"all", "Show: all"}, {"learn", "Show: can learn now"}, {"known", "Show: known"}, {"unknown", "Show: not known"}}
  -- (2.10.0) Sort: skill low to high, skill high to low, or name. Recipes with no skill in the data stay last.
  local SORTS = {{"skill", "Sort: skill"}, {"skillhi", "Sort: skill, high"}, {"name", "Sort: name"}}
  PROF.SHOWS, PROF.SORTS = SHOWS, SORTS
  -- the order a recipe list is drawn in, for a Sort key
  function PROF.sortRows(list, by)
    local function nm(x) return (x.n or ""):lower() end
    table.sort(list, function(a, b)
      if by ~= "name" then
        local sa, sb = a.sk, b.sk
        if (sa == nil) ~= (sb == nil) then return sb == nil end
        if sa and sa ~= sb then
          if by == "skillhi" then return sa > sb end
          return sa < sb
        end
      end
      if nm(a) ~= nm(b) then return nm(a) < nm(b) end
      return tostring(a.key) < tostring(b.key)
    end)
    return list
  end
  local SHOWCAP = 150
  function NS.makeProfessionsPage(K, P, W0, H0)
    local C = K.C
    local DB = NS.DB and NS.DB() or {}
    DB.cfg = DB.cfg or {}
    local o = {P = P, sel = DB.cfg.profSel or "overview", tab = "all", show = "all", sort = "skill", q = ""}
    PROF.page = o
    local LW = 200
    local left = K.card(P, LW, H0, C.card)
    left:SetPoint("TOPLEFT")
    local lt = K.text(left, 18, C.text, "", K.TITLEFONT); lt:SetPoint("TOPLEFT", 14, -14); lt:SetText("Professions")
    o.navB = {}
    local function nav(key, txt, icon, y)
      local b = CreateFrame("Button", nil, left)
      b:SetSize(LW - 16, 26); b:SetPoint("TOPLEFT", 8, y)
      b.bg = K.tex(b, "BACKGROUND", {1, 1, 1}, 0); b.bg:SetAllPoints()
      b.hl = K.tex(b, "HIGHLIGHT", {1, 1, 1}, 0.06); b.hl:SetAllPoints()
      b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetSize(18, 18); b.ic:SetPoint("LEFT", 6, 0)
      b.ic:SetTexture("Interface\\Icons\\" .. icon); b.ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
      b.t = K.text(b, 12, C.text); b.t:SetPoint("LEFT", 30, 0); b.t:SetText(txt)
      b.v = K.text(b, 11, C.mute); b.v:SetPoint("RIGHT", -6, 0); b.v:SetJustifyH("RIGHT")
      b.key = key
      b:SetScript("OnClick", function(self) o.select(self.key) end)
      o.navB[key] = b
      return b
    end
    local y = -44
    nav("overview", "Overview", "INV_Misc_Book_09", y)
    y = y - 32
    for _, grp in ipairs({{"craft", "CRAFTING"}, {"secondary", "SECONDARY"}, {"gather", "GATHERING"}}) do
      local gl = K.text(left, 10, C.mute); gl:SetPoint("TOPLEFT", 16, y); gl:SetText(grp[2])
      y = y - 16
      for _, p in ipairs(PROF.list()) do
        if p.kind == grp[1] then nav(p.n, p.n, p.icon or "INV_Misc_QuestionMark", y); y = y - 27 end
      end
      y = y - 6
    end
    -- (3.24.0) Lockpicking: a rogue's skill, not a profession, so it's only its guide
    if PROF.guide and PROF.guide.has("Lockpicking") then nav("Lockpicking", "Lockpicking", PROF.guide.of("Lockpicking").icon, y + 6) end
    local foot = K.text(left, 10, C.mute); foot:SetPoint("BOTTOMLEFT", 14, 12); foot:SetWidth(LW - 28)
    foot:SetWordWrap(true); foot:SetText("Open a profession window in game to update the recipes you know.")

    local RW = W0 - LW - 14
    local right = K.card(P, RW, H0, C.card)
    right:SetPoint("TOPLEFT", LW + 14, 0)
    local hic = right:CreateTexture(nil, "ARTWORK"); hic:SetSize(36, 36); hic:SetPoint("TOPLEFT", 16, -14)
    hic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local rt = K.text(right, 20, C.text, "", K.TITLEFONT); rt:SetPoint("TOPLEFT", 62, -12)
    local rs = K.text(right, 11, C.mute); rs:SetPoint("TOPLEFT", 62, -38); rs:SetWidth(RW - 80)
    local sbar = K.bar(right, RW - 78, 5); sbar:SetPoint("TOPLEFT", 62, -54)
    o.title, o.sub, o.bar, o.icon = rt, rs, sbar, hic
    -- tabs
    o.tabB = {}
    function o.tabsChanged()
      for _, b in pairs(o.tabB) do b:Hide() end
      local tabs = {}
      for _, t in ipairs(PROF.tabs) do if not t.only or t.only(o.sel) then table.insert(tabs, t) end end
      o.tabsOn = tabs
      local tw, step = PROF.tabLayout(#tabs, RW - 32)
      for i, t in ipairs(tabs) do
        local b = o.tabB[t.key]
        if not b then
          b = K.button(right, t.name, 112, 22)
          b.key = t.key
          b:SetScript("OnClick", function(self) o.tab = self.key; o.list:Top(); o.draw() end)
          o.tabB[t.key] = b
        end
        b:SetLabel((tw < 90 and t.short) or t.name)
        b:SetSize(tw, 22)
        if b.t.SetFont and K.FONT then b.t:SetFont(K.FONT, tw < 104 and 11 or 12, "") end
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", 16 + (i - 1) * step, -68)
      end
    end
    -- filters: search, show, sort
    local box = CreateFrame("EditBox", nil, right)
    box:SetSize(220, 22); box:SetPoint("TOPLEFT", 16, -98)
    box:SetFont(K.FONT, 12, ""); box:SetAutoFocus(false); box:SetTextInsets(8, 6, 0, 0)
    box:SetTextColor(C.text[1], C.text[2], C.text[3])
    local bbg = K.tex(box, "BACKGROUND", C.card2 or C.card); bbg:SetAllPoints(); K.border(box, C.line, 0.4)
    local hint = K.text(box, 11, C.mute); hint:SetPoint("LEFT", 8, 0); hint:SetText("Recipe, reagent or source...")
    o.box = box
    local bShow = K.button(right, "Show: all", 170, 22); bShow:SetPoint("TOPLEFT", 244, -98)
    bShow:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    bShow:SetScript("OnClick", function(_, btn)
      local at = 1
      for i, s in ipairs(SHOWS) do if s[1] == o.show then at = i end end
      at = btn == "RightButton" and (at - 2) % #SHOWS + 1 or at % #SHOWS + 1
      o.show = SHOWS[at][1]; o.list:Top(); o.draw()
    end)
    o.bShow = bShow
    local bSort = K.button(right, "Sort: skill", 140, 22); bSort:SetPoint("TOPLEFT", 420, -98)
    bSort:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    bSort:SetScript("OnClick", function(_, btn)
      local at = 1
      for i, s in ipairs(SORTS) do if s[1] == o.sort then at = i end end
      at = btn == "RightButton" and (at - 2) % #SORTS + 1 or at % #SORTS + 1
      o.sort = SORTS[at][1]; o.list:Top(); o.draw()
    end)
    o.bSort = bSort
    o.filters = {box, bShow, bSort}

    local LT = 128
    local sf, body = K.scroller(right, RW - 24, H0 - LT - 10)
    sf:SetPoint("TOPLEFT", 12, -LT)
    o.list, o.body = sf, body
    local rows = {}
    o.rows = rows
    local RWID = RW - 40
    o.rowW = RWID
    local function row(i)
      local r = rows[i]
      if not r then
        r = CreateFrame("Button", nil, body)
        r:SetSize(RWID, 46)
        r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        r.bg = K.tex(r, "BACKGROUND", {1, 1, 1}, 0.03); r.bg:SetAllPoints()
        r.hl = K.tex(r, "HIGHLIGHT", {1, 1, 1}, 0.05); r.hl:SetAllPoints()
        r.star = CreateFrame("Button", nil, r); r.star:SetSize(16, 16); r.star:SetPoint("LEFT", 4, 0)
        r.star.t = r.star:CreateTexture(nil, "ARTWORK"); r.star.t:SetAllPoints()
        r.star.t:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_1")
        r.icon = K.itemIcon(r, 32); r.icon:SetPoint("LEFT", 24, 0); r.icon:EnableMouse(false)
        r.name = K.text(r, 12, C.text); r.name:SetPoint("TOPLEFT", 64, -4); r.name:SetPoint("RIGHT", -120, 0)
        r.l2 = K.text(r, 10, C.mute); r.l2:SetPoint("TOPLEFT", 64, -18); r.l2:SetPoint("RIGHT", -120, 0)
        r.l3 = K.text(r, 10, C.mute); r.l3:SetPoint("TOPLEFT", 64, -31); r.l3:SetPoint("RIGHT", -8, 0)
        r.st = K.text(r, 12, C.text); r.st:SetPoint("TOPRIGHT", -8, -5); r.st:SetJustifyH("RIGHT")
        r.st2 = K.text(r, 10, C.mute); r.st2:SetPoint("TOPRIGHT", -8, -19); r.st2:SetJustifyH("RIGHT")
        -- (2.19.0) the Skill-Up Helper's buy-or-craft switch on a Materials row
        r.sw = K.button(r, "Craft it", 62, 18); r.sw:SetPoint("BOTTOMRIGHT", -8, 5); r.sw:Hide()
        r:SetScript("OnEnter", function(self) if self.tip then self.tip(self) end end)
        r:SetScript("OnLeave", K.hideTip)
        rows[i] = r
      end
      r:ClearAllPoints()
      r.tip, r.rec = false, false
      r:SetScript("OnClick", nil)
      r.star:Hide(); r.icon:Show(); r.l3:SetText(""); r.st2:SetText(""); r.st:SetText("")
      if rawget(r, "leaveBtn") then r.leaveBtn:Hide() end -- (2.20.0) the Skill-Up Helper's leave out / bring back button
      r.sw:Hide(); r.sw:SetWidth(62) -- (2.24.0) the Can't learn yet rows widen it
      r.l3:SetPoint("RIGHT", -8, 0)
      r.bg:SetAlpha(1); r:SetHeight(46)
      return r
    end
    o.row = row

    function o.select(key)
      o.sel = key
      DB.cfg.profSel = key
      o.list:Top()
      o.draw()
    end

    -- reagents in a line: "2 Thorium Bar (5)" green when you have enough
    local function reagentLine(rg)
      if #rg == 0 then return nil end
      local parts = {}
      for j = 1, #rg, 2 do
        local id, need = rg[j], rg[j + 1] or 1
        local n = PROF.matName(id)
        local have = PROF.have(id)
        table.insert(parts, (have >= need and GREEN2 or GREY2) .. need .. " " .. n .. " (" .. have .. ")|r")
      end
      return table.concat(parts, ",  ")
    end
    o.reagentLine = reagentLine
    local function recipeIcon(row)
      if row.i then return K.iconOf(row.i) end
      local sp = (row.r and row.r.sp) or (row.k and row.k.s)
      if sp and GetSpellTexture then local ok, t = pcall(GetSpellTexture, sp); if ok and t then return t end end
      if row.r and row.r.ri then return K.iconOf(row.r.ri) end
      return "Interface\\Icons\\Trade_Engraving"
    end
    local function tipFor(prof, rw)
      return function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        local sp = (rw.r and rw.r.sp) or (rw.k and rw.k.s)
        local ok = false
        if rw.i then ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. rw.i)
        elseif sp then ok = pcall(GameTooltip.SetHyperlink, GameTooltip, "spell:" .. sp) end
        if not ok then GameTooltip:SetText(rw.n or "?") end
        if GameTooltip.AddLine then
          GameTooltip:AddLine(" ")
          GameTooltip:AddLine(prof .. "  ·  " .. (rw.sk and ("skill " .. rw.sk) or "skill not in the data") .. "  ·  " .. PROF.learnText(rw), 0.8, 0.8, 0.8)
          local rg = PROF.reagents(rw)
          if #rg > 0 then
            GameTooltip:AddLine("Reagents (you have):", 1, 0.83, 0.35)
            for j = 1, #rg, 2 do
              local have, need = PROF.have(rg[j]), rg[j + 1] or 1
              local g = have >= need
              -- (2.16.0) each reagent's price and where it comes from
              local ea = PROF.price(rg[j])
              GameTooltip:AddLine("  " .. need .. "x " .. PROF.matName(rg[j]) .. "  (" .. have .. ")" .. (ea > 0 and ("  " .. NS.money(ea) .. " each, " .. PROF.priceSource(rg[j])) or "  no price"), g and 0.31 or 0.7, g and 0.88 or 0.7, g and 0.63 or 0.7)
            end
          elseif not rw.k then
            GameTooltip:AddLine("Reagents show once you know it and open the window.", 0.7, 0.7, 0.7)
          end
          -- (2.9.91) what a craft costs and what it sells for
          local pf, c, v, how = PROF.profit(rw)
          if c.n > 0 then
            GameTooltip:AddLine(PROF.costText(c), 1, 0.83, 0.35)
          end
          if v > 0 then
            GameTooltip:AddLine("Sells for " .. NS.money(v) .. (how == "ah" and " (auction house, after its 5% cut)" or " (to a vendor)"), 0.8, 0.8, 0.8)
          end
          if pf then
            GameTooltip:AddLine((pf >= 0 and "Profit " or "Loss ") .. NS.money(math.abs(pf)) .. " a craft" .. (c.sell > 0 and " (estimate: scan the auction house)" or ""), pf >= 0 and 0.31 or 1, pf >= 0 and 0.88 or 0.42, pf >= 0 and 0.63 or 0.5)
          end
          -- (2.24.0) what it needs beyond the skill: a reputation, a specialization, Merchant's Favor or a station
          if PROF.skillup and PROF.skillup.addNeedLines then pcall(PROF.skillup.addNeedLines, prof, rw) end
          if rw.i then GameTooltip:AddLine("Shift-click to link it in chat.", 0.6, 0.6, 0.6) end
        end
        GameTooltip:Show()
      end
    end
    local function linkIt(id)
      if not (id and IsShiftKeyDown and IsShiftKeyDown()) then return false end
      local link
      if GetItemInfo then local ok, _, l = pcall(GetItemInfo, id); if ok then link = l end end
      link = link or ("item:" .. id)
      if ChatEdit_InsertLink then pcall(ChatEdit_InsertLink, link) end
      return true
    end
    o.linkIt = linkIt

    -- the rows a recipe tab keeps, after search and Show
    function o.find(prof, tab)
      local q = (o.q or ""):lower()
      local out = {}
      for _, rw in ipairs(PROF.recipes(prof)) do
        local keepIt = (not tab.filter) or tab.filter(rw, prof)
        if keepIt and o.show ~= "all" then
          local st = PROF.status(prof, rw)
          keepIt = (o.show == "known" and st == "known") or (o.show == "unknown" and st ~= "known") or (o.show == "learn" and st == "learn")
        end
        if keepIt and q ~= "" then
          local hay = (rw.n or ""):lower() .. "|" .. ((rw.r and rw.r.ty) or ""):lower() .. "|" .. PROF.learnText(rw):lower()
          local rg = PROF.reagents(rw)
          for j = 1, #rg, 2 do hay = hay .. "|" .. (PROF.matName(rg[j]) or ""):lower() end
          keepIt = hay:find(q, 1, true) ~= nil
        end
        if keepIt then table.insert(out, rw) end
      end
      return PROF.sortRows(out, o.sort)
    end

    -- (2.10.0) why a recipe list is empty, in words that say what to do: "Nothing matches" only when the search or
    -- Show really hid recipes that are there
    function o.emptyWhy(prof, tab)
      local s = PROF.skill(prof)
      local known, total = PROF.counts(prof)
      if total == 0 then return prof .. " has no recipes to craft." end
      local q, sh = o.q, o.show
      o.q, o.show = "", "all"
      local everything = #o.find(prof, tab or {})
      o.q, o.show = q, sh
      if everything == 0 then
        if tab and tab.key == "fav" then return "No favorites yet. Click a recipe's star (or right-click it) to keep it here." end
        return "No recipes here."
      end
      if (o.q or "") == "" then
        if o.show == "known" and known == 0 then
          if not s then return "You don't have " .. prof .. " on this character, so you know none of its recipes." end
          return "No " .. prof .. " recipes read yet. Open your " .. prof .. " window once and Leon's Academy reads every recipe you know."
        end
        if o.show == "learn" then
          if not s then return "Can learn now goes by your " .. prof .. " skill, and you don't have " .. prof .. " on this character." end
          return "Nothing here to learn now at your skill (" .. s.r .. "), or each one still needs a standing or a specialization. Set Show to not known to see what's ahead."
        end
        if o.show == "unknown" then return "You know every recipe here." end
        if o.show == "known" then return "You know none of these yet. Set Show to all to see them." end
      end
      return "Nothing matches. Clear the search or set Show to all."
    end

    -- one recipe row
    function o.recipeRow(i, prof, rw, y0)
      local r = row(i)
      r:SetPoint("TOPLEFT", 0, -y0)
      r.rec = rw
      local q = (rw.r and rw.r.q) or select(2, PROF.matName(rw.i or 0)) or 1
      r.icon:SetItem(recipeIcon(rw), rw.i and q or nil)
      local mk = (rw.r and rw.r.mk) or (rw.k and rw.k.mk)
      local made = type(mk) == "table" and (" x" .. mk[1] .. "-" .. mk[2]) or ((tonumber(mk) or 1) > 1 and (" x" .. mk) or "")
      r.name:SetText(K.qhex(q) .. (rw.n or "?") .. "|r" .. GREY2 .. made .. "|r")
      local ty = (rw.r and rw.r.ty) or (rw.extra and "new in Forever" or nil)
      r.l2:SetText((rw.sk and ("Skill " .. rw.sk) or "Skill ?") .. (ty and ("  ·  " .. ty) or "") .. "  ·  " .. PROF.learnText(rw))
      local rl = reagentLine(PROF.reagents(rw))
      r.l3:SetText(rl or (GREY2 .. (rw.k and "Reagents not read yet" or "Reagents show once you know it") .. "|r"))
      local _, stTxt = PROF.status(prof, rw)
      r.st:SetText(stTxt)
      local can = PROF.canMake(rw)
      r.st2:SetText((can and can > 0) and (GREEN2 .. "Can make " .. can .. "|r") or "")
      local fav = PROF.isFav(prof, rw.key)
      r.star:Show()
      r.star.t:SetDesaturated(not fav); r.star.t:SetAlpha(fav and 1 or 0.35)
      r.star:SetScript("OnClick", function() PROF.toggleFav(prof, rw.key); o.draw() end)
      r:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then PROF.toggleFav(prof, rw.key); o.draw(); return end
        linkIt(rw.i)
      end)
      r.tip = tipFor(prof, rw)
      r:Show()
      return r
    end
    -- a note row
    function o.noteRow(i, txt, y0, h)
      local r = row(i)
      r:SetPoint("TOPLEFT", 0, -y0)
      r.icon:Hide()
      r.name:SetText(txt); r.l2:SetText("")
      r:SetHeight(h or 30)
      r:Show()
      return r
    end
    local function header(i, txt, y0)
      local r = o.noteRow(i, GOLD2 .. txt .. "|r", y0, 26)
      r.bg:SetAlpha(0)
      return r
    end

    local function drawOverview()
      hic:SetTexture("Interface\\Icons\\INV_Misc_Book_09")
      rt:SetText("Overview")
      local S = PROF.store()
      local mine, kn = 0, 0
      for _, p in ipairs(PROF.list()) do if S.skills[p.n] then mine = mine + 1 end end
      for _, p in ipairs(PROF.list()) do kn = kn + (PROF.counts(p.n)) end
      rs:SetText(mine > 0 and string.format("You have %d profession%s and know %d recipe%s. Click one to open it.", mine, mine == 1 and "" or "s", kn, kn == 1 and "" or "s")
        or "No professions read yet. Open your skills or a profession window, or click one to browse it.")
      sbar:Hide()
      for _, b in pairs(o.tabB) do b:Hide() end
      for _, f in ipairs(o.filters) do f:Hide() end
      sf:ClearAllPoints(); sf:SetPoint("TOPLEFT", 12, -68)
      local yy, i = 0, 0
      for _, p in ipairs(PROF.list()) do
        i = i + 1
        local r = row(i)
        r:SetHeight(46)
        r:SetPoint("TOPLEFT", 0, -yy)
        r.icon:SetItem("Interface\\Icons\\" .. (p.icon or "INV_Misc_QuestionMark"), nil)
        local s = S.skills[p.n]
        local known, total, fav = PROF.counts(p.n)
        r.name:SetText(p.n .. (s and "" or (GREY2 .. "  ·  not learned|r")))
        local g = PD().gather[p.n]
        r.l2:SetText(s and string.format("Skill %d/%d  ·  %s", s.r, s.m, PROF.rankName(s.m)) or (p.kind == "gather" and "Gathering" or (p.kind == "secondary" and "Secondary" or "Crafting")))
        r.l3:SetText(string.format("%d recipe%s in the data", total, total == 1 and "" or "s") .. ((g and #g > 0) and string.format("  ·  brings in %d material%s", #g, #g == 1 and "" or "s") or ""))
        r.st:SetText(total > 0 and string.format("%s%d|r of %d known", known > 0 and GREEN2 or GREY2, known, total) or "")
        r.st2:SetText(fav > 0 and (fav .. " favorite" .. (fav == 1 and "" or "s")) or "")
        r.rec = p
        r:SetScript("OnClick", function() o.select(p.n) end)
        r:Show()
        yy = yy + 49
      end
      return yy, i
    end

    local function drawGather(prof, i, yy)
      local g = PD().gather[prof] or {}
      if #g == 0 then return yy, i end
      i = i + 1
      header(i, "What " .. prof .. " brings in", yy); yy = yy + 28
      -- how many recipes use each material
      local uses = {}
      for _, list in pairs(PD().recipes) do
        for _, rc in ipairs(list) do
          for j = 1, #(rc.r or {}), 2 do uses[rc.r[j]] = (uses[rc.r[j]] or 0) + 1 end
        end
      end
      local q = (o.q or ""):lower()
      for _, id in ipairs(g) do
        local n, mq = PROF.matName(id)
        if q == "" or n:lower():find(q, 1, true) then
          i = i + 1
          local r = row(i)
          r:SetHeight(46)
          r:SetPoint("TOPLEFT", 0, -yy)
          r.icon:SetItem(K.iconOf(id), mq)
          r.name:SetText(K.qhex(mq or 1) .. n .. "|r")
          local m = PD().mats[id]
          r.l2:SetText((m and m.ty or "Material") .. "  ·  used by " .. (uses[id] or 0) .. " recipe" .. ((uses[id] or 0) == 1 and "" or "s"))
          local have = PROF.have(id)
          r.st:SetText(have > 0 and (GREEN2 .. "Have " .. have .. "|r") or (GREY2 .. "None|r"))
          r.tip = function(self) K.showItemTip(self, id) end
          r:SetScript("OnClick", function() linkIt(id) end)
          r:Show()
          yy = yy + 49
        end
      end
      return yy, i
    end

    local function drawProf(prof)
      local p = PROF.info(prof) or {}
      hic:SetTexture("Interface\\Icons\\" .. (p.icon or "INV_Misc_QuestionMark"))
      rt:SetText(prof)
      local s = PROF.skill(prof)
      local known, total = PROF.counts(prof)
      if s then
        rs:SetText(string.format("Your skill: %d/%d  ·  %s  ·  %d of %d recipes known", s.r, s.m, PROF.rankName(s.m), known, total))
        sbar:Show(); sbar:Set(s.r / math.max(1, (s.m and s.m > 0) and s.m or 300), C.green)
      else
        rs:SetText(string.format("Not learned on this character (or not read yet)  ·  %d recipes", total))
        sbar:Hide()
      end
      o.tabsChanged()
      local has
      for _, t in ipairs(o.tabsOn) do o.tabB[t.key]:Show(); has = has or t.key == o.tab end
      if not has then o.tab = "all" end -- (3.24.0) the Guide tab, on a profession without one
      for k, b in pairs(o.tabB) do b:SetOn(k == o.tab) end
      for _, f in ipairs(o.filters) do f:Show() end
      for _, sh in ipairs(SHOWS) do if sh[1] == o.show then bShow:SetLabel(sh[2]) end end
      for _, so in ipairs(SORTS) do if so[1] == o.sort then bSort:SetLabel(so[2]) end end
      sf:ClearAllPoints(); sf:SetPoint("TOPLEFT", 12, -LT)
      local tab
      for _, t in ipairs(PROF.tabs) do if t.key == o.tab then tab = t end end
      if not tab then o.tab = "all"; tab = PROF.tabs[1] end
      if tab.draw then
        local okd, h = pcall(tab.draw, o, prof)
        if not okd then return o.noteRow(1, RED2 .. "This tab couldn't draw: " .. tostring(h) .. "|r", 0) and 30, 1 end
        return h or 0, o.used or 0
      end
      local list = o.find(prof, tab)
      o.found = list
      local yy, i = 0, 0
      local n = math.min(#list, SHOWCAP)
      for k = 1, n do
        i = i + 1
        local r = o.recipeRow(i, prof, list[k], yy)
        r:SetHeight(46)
        yy = yy + 49
      end
      if #list > SHOWCAP then
        i = i + 1
        o.noteRow(i, GREY2 .. string.format("Showing the first %d of %d. Search or change Show to narrow it.", SHOWCAP, #list) .. "|r", yy)
        yy = yy + 33
      end
      if #list == 0 then
        i = i + 1
        local why = o.emptyWhy(prof, tab)
        o.noteRow(i, GREY2 .. why .. "|r", yy)
        yy = yy + 33
      end
      if o.tab == "all" then yy, i = drawGather(prof, i, yy) end
      return yy, i
    end

    -- (3.24.0) Lockpicking: no recipes or tabs, just its guide
    local function drawLock()
      local g, s = PROF.guide.of("Lockpicking"), PROF.skill("Lockpicking")
      hic:SetTexture("Interface\\Icons\\" .. g.icon)
      rt:SetText("Lockpicking")
      local cap = math.min(300, (g.perLevel or 5) * ((UnitLevel and UnitLevel("player")) or 60))
      if s then
        rs:SetText(string.format("Your skill: %d/%d  ·  your level allows up to %d", s.r, s.m, cap))
        sbar:Show(); sbar:Set(s.r / math.max(1, s.m > 0 and s.m or 300), C.green)
      else
        rs:SetText("A rogue's skill: this character doesn't have it (or it's not read yet)")
        sbar:Hide()
      end
      for _, b in pairs(o.tabB) do b:Hide() end
      sf:ClearAllPoints(); sf:SetPoint("TOPLEFT", 12, -LT)
      return PROF.guide.draw(o, "Lockpicking"), 0
    end

    function o.draw()
      for k, b in pairs(o.navB) do
        local on = (k == o.sel)
        b.bg:SetColorTexture(0.62, 0.25, 0.45, on and 0.55 or 0)
        local s = k ~= "overview" and PROF.skill(k)
        b.v:SetText(s and tostring(s.r) or (k == "Lockpicking" and "Rogue" or ""))
      end
      for _, r in ipairs(rows) do r:Hide() end
      for _, t in ipairs(PROF.tabs) do if t.hide then pcall(t.hide, o) end end
      o.used = 0
      local h, used
      if o.sel == "Lockpicking" and o.navB.Lockpicking then h, used = drawLock()
      elseif o.sel == "overview" or not PROF.info(o.sel) then o.sel = "overview"; h, used = drawOverview()
      else h, used = drawProf(o.sel) end
      for k = (used or 0) + 1, #rows do rows[k]:Hide() end
      sf:SetContentHeight(h or 0)
    end

    box:SetScript("OnTextChanged", function(self)
      local t = self:GetText() or ""
      hint:SetShown(t == "")
      if t == o.q then return end
      o.q = t
      o.typed = (o.typed or 0) + 1
      local n = o.typed
      C_Timer.After(0.25, function() if o.typed == n then o.list:Top(); o.draw() end end)
    end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    function o.search(t) o.q = t or ""; box:SetText(t or ""); o.draw() end

    P.Refresh = function() PROF.readSkills(); o.draw() end
    o.tabsChanged()
    o.draw()
    NS.profPage = o
    return o
  end
end

-- Leon's Academy: the Professions page's Skill-Up Helper tab. The cheapest run of recipes from your skill to a target:
-- each recipe's skill-up colours come from the game's own table (tools/build_skillups.py, su = {yellow, green, grey} in
-- Data.lua), so the chance of a point at each skill is known: orange always, yellow and green fall off to none at grey
-- ((grey - skill) / (grey - yellow)). Every point picks the recipe with the lowest expected cost (reagents per craft
-- over the chance), and switching recipes costs a little extra so the route keeps to a few steps.
do
  local PROF = NS.prof
  local GREEN2, GOLD2, GREY2, RED2 = "|cff4fe0a0", "|cffffd35a", "|cffaaaaaa", "|cffff6b7f"
  local ORANGE2 = "|cffffa040" -- (2.24.0) recipes you can't learn or craft yet
  local COL = {optimal = "|cffff8040", medium = "|cffffff00", easy = "|cff40c040", trivial = "|cff808080"}
  local SU = {}
  PROF.skillup = SU
  -- the ranks you train to go past each cap: {cap, skill to train it, level, rank, new cap}
  SU.TRAIN = {{75, 50, 10, "Journeyman", 150}, {150, 125, 20, "Expert", 225}, {225, 200, 35, "Artisan", 300}}
  SU.TARGETS = {75, 150, 225, 300}
  SU.CAP = {[75] = true, [150] = true, [225] = true} -- a step ends at each cap, where the training goes
  SU.TILEW = 78 -- (2.9.91) seven total tiles across the panel
  local OVER = 50 -- every craft costs a little on its own (time), so a cheap recipe with poor odds loses to a sure one

  -- what you picked, per account: target (nil = your next cap) and which recipes the route may use
  function SU.cfg()
    local DB = NS.DB and NS.DB()
    local c = DB and DB.cfg or (SU.tmp or {})
    if not DB then SU.tmp = c end
    c.skillup = c.skillup or {}
    local s = c.skillup
    if s.trainer == nil then s.trainer = true end
    if s.vendor == nil then s.vendor = true end
    if s.other == nil then s.other = false end
    if s.known == nil then s.known = false end
    if s.own == nil then s.own = true end
    if s.ahpat == nil then s.ahpat = true end -- (2.9.91) patterns you can buy on the auction house
    if s.buffer == nil then s.buffer = true end -- (2.18.0) plan extra crafts for a run of misses
    s.needs = s.needs or {} -- (2.24.0) per profession, the kinds of recipe you can't learn yet that you include anyway
    s.targets = s.targets or {}
    s.make = s.make or {} -- (2.19.0) buy or craft, per in-between material (nil = whichever is cheaper)
    return s
  end

  -- a recipe's colours: orange from the skill that learns it, then yellow, green and grey (nil when unknown)
  function SU.levels(row)
    local r = row and row.r
    if not (r and r.su) then return nil end
    return r.sk or r.so or r.su[1], r.su[1], r.su[2], r.su[3]
  end
  -- the colour at skill k: "optimal" (orange), "medium" (yellow), "easy" (green), "trivial" (grey), or nil when you
  -- can't learn it yet
  function SU.color(row, k)
    local o, y, g, gr = SU.levels(row)
    if not o or k < o then return nil end
    if k >= gr then return "trivial" end
    if k < y then return "optimal" end
    if k < g then return "medium" end
    return "easy"
  end
  -- the chance a craft at skill k gives a point
  function SU.chance(row, k)
    local o, y, _, gr = SU.levels(row)
    if not o or k < o or k >= gr then return 0 end
    if k < y then return 1 end
    return math.min(1, (gr - k) / math.max(1, gr - y))
  end

  -- (2.18.0) the safety buffer. A step's crafts aren't a fixed number: each point at a yellow or green skill is a
  -- string of misses and one hit (a geometric count with that skill's chance), so the step's crafts are the sum of
  -- those counts. SU.covered works out that sum's spread exactly (one pass per uncertain point, P(t) = p * P'(t - 1)
  -- + (1 - p) * P(t - 1)) and returns the fewest crafts that are enough SU.BUFFER of the time (9 times in 10).
  -- Orange points are sure, so an all-orange step needs no extra.
  SU.BUFFER = 0.9
  local coverCache, coverN = {}, 0
  function SU.covered(ps, q)
    q = q or SU.BUFFER
    local sure, live, mean, var = 0, {}, 0, 0
    for _, p in ipairs(ps) do
      if p >= 1 or p <= 0 then sure = sure + 1 -- a point with no chance counts as one craft, as the route does
      else
        table.insert(live, p)
        mean, var = mean + 1 / p, var + (1 - p) / (p * p)
      end
    end
    if #live == 0 then return sure end
    local key = q .. ":" .. table.concat(live, ",")
    local hit = coverCache[key]
    if hit then return sure + hit end
    -- far enough past the mean that the 9-in-10 mark is always inside (the spread's tail is thin)
    local T = math.min(20000, math.ceil(mean + 10 * math.sqrt(var)) + #live + 5)
    local d = {[0] = 1}
    for t = 1, T do d[t] = 0 end
    for _, p in ipairs(live) do
      local nd = {[0] = 0}
      for t = 1, T do nd[t] = p * d[t - 1] + (1 - p) * nd[t - 1] end
      d = nd
    end
    local cum, n = 0, T
    for t = 1, T do
      cum = cum + d[t]
      if cum >= q - 1e-9 then n = t; break end
    end
    if coverN > 500 then coverCache, coverN = {}, 0 end
    coverCache[key], coverN = n, coverN + 1
    return sure + n
  end
  -- a step's crafts: what you'd plan with the buffer as picked (on: 9 times in 10; off: the expected count), and the
  -- expected count. ps = each point's chance.
  function SU.stepCrafts(ps)
    local e = 0
    for _, p in ipairs(ps) do e = e + ((p > 0 and p < 1) and (1 / p) or 1) end
    local exp = math.ceil(e - 0.001)
    if not SU.cfg().buffer then return exp, exp end
    return math.max(exp, SU.covered(ps)), exp
  end

  -- what a reagent costs (the cheaper of a vendor and your last auction house scan, then its vendor sell price): PROF.price
  SU.price = PROF.price

  -- (2.19.0) buy or craft. A route works in a context: what you picked, the recipes that make each reagent, each
  -- reagent's price for this route and what you have. An in-between material (bolts, bars, cured hides, blasting
  -- powder) that one of your professions makes costs the cheaper of buying it and crafting it from its own reagents,
  -- unless you picked one (cfg.make). Crafting goes at most three materials deep.
  SU.DEPTH = 3
  function SU.ctx(prof)
    return {prof = prof, c = SU.cfg(), units = {}, stock = {}}
  end
  -- the recipes that make an item, in any profession: {prof, row, can}. can = you could craft it: the profession you
  -- are levelling or one you have, a recipe you know or a trainer's (in another profession, one your skill reaches),
  -- and not a cooldown craft
  function SU.makers(ctx, id)
    if not ctx.makers then
      local idx = {}
      for _, p in ipairs(PROF.list()) do
        local s = PROF.skill(p.n)
        local mine = (p.n == ctx.prof) or s ~= nil
        for _, rw in ipairs(PROF.recipes(p.n)) do
          local r = rw.r
          if rw.i and not (r and r.cd) and #PROF.reagents(rw) > 0 then
            local can = false
            if mine then
              if rw.k then can = true
              elseif r and r.l and r.l[1] == "trainer" then can = (p.n == ctx.prof) or ((s and s.r or 0) >= (r.sk or 0)) end
              -- (2.24.0) not a recipe you can't learn or craft yet (a specialization's, one that needs a station)
              if can and SU.blocked(p.n, rw, ctx) then can = false end
            end
            idx[rw.i] = idx[rw.i] or {}
            table.insert(idx[rw.i], {prof = p.n, row = rw, can = can})
          end
        end
      end
      ctx.makers = idx
    end
    return ctx.makers[id] or {}
  end
  -- one of a reagent for this route: {buy, how (as PROF.price), craft (each, when you can craft it), maker, other
  -- (a maker in a profession you don't have) and otherEach, cheaper (crafting is), mode ("buy" or "craft"), each}
  function SU.unit(ctx, id, seen, depth)
    local top = not seen
    if top and ctx.units[id] then return ctx.units[id] end
    seen, depth = seen or {}, depth or 0
    local buy, how = SU.price(id)
    -- (2.23.0) a soulbound tool (an enchanting rod, the Philosopher's Stone) can't be bought, only crafted
    if PROF.bound(id) then buy, how = 0, "none" end
    local u = {id = id, buy = buy, how = how, mode = "buy", each = buy}
    if not seen[id] and depth < SU.DEPTH then
      seen[id] = true
      for _, m in ipairs(SU.makers(ctx, id)) do
        local rg, mk = PROF.reagents(m.row), math.max(0.01, PROF.made(m.row))
        local c, ok = 0, true
        for j = 1, #rg, 2 do
          local ru = SU.unit(ctx, rg[j], seen, depth + 1)
          if ru.each <= 0 then ok = false end
          c = c + ru.each * (rg[j + 1] or 1)
        end
        local each = c / mk
        if ok and m.can then
          if not u.craft or each < u.craft then u.craft, u.maker = each, m end
        elseif ok and (not u.otherEach or each < u.otherEach) then u.other, u.otherEach = m, each end
      end
      seen[id] = nil
    end
    if u.maker then
      u.cheaper = (u.buy <= 0) or (u.craft < u.buy)
      local pick = ctx.c.make and ctx.c.make[id]
      if how == "none" or pick == "craft" or (pick == nil and u.cheaper) then u.mode, u.each = "craft", u.craft end
    end
    if top then ctx.units[id] = u end
    return u
  end
  -- switch an in-between material to buying or crafting; picking the cheaper one goes back to automatic
  function SU.setMake(id, want, cheaper)
    local m = SU.cfg().make
    if (want == "craft") == (cheaper and true or false) then m[id] = nil else m[id] = want end
  end
  -- what getting n of a reagent costs, taking what's in `left` first (and writing back what's used). A crafted
  -- material takes its own reagents the same way.
  function SU.spend(ctx, left, id, n, depth)
    depth = depth or 0
    local have = left[id]
    if have and have > 0 then
      local use = math.min(have, n)
      left[id] = have - use
      n = n - use
    end
    if n <= 1e-9 then return 0 end
    local u = SU.unit(ctx, id)
    if u.mode == "craft" and depth < SU.DEPTH then
      local rg, mk = PROF.reagents(u.maker.row), math.max(0.01, PROF.made(u.maker.row))
      local c = 0
      for j = 1, #rg, 2 do c = c + SU.spend(ctx, left, rg[j], n * (rg[j + 1] or 1) / mk, depth + 1) end
      return c
    end
    return u.each * n
  end
  -- one craft's reagents at this route's prices (buying or crafting each, whichever counts)
  function SU.craftCost(row, ctx)
    ctx = ctx or SU.ctx()
    local rg, c = PROF.reagents(row), 0
    for j = 1, #rg, 2 do c = c + SU.unit(ctx, rg[j]).each * (rg[j + 1] or 1) end
    return c
  end
  -- what a pattern costs and where you'd buy it: a vendor's price, or (2.9.91) the auction house's for a pattern
  -- that drops or comes from a quest, when your last scan has one. 0 for trainer recipes and ones you know.
  local function ahPattern(row)
    local ri = row.r and row.r.ri
    local p = ri and NS.ahPrice and NS.ahPrice(ri)
    return (p and p > 0) and p or nil
  end
  local function patternCost(row)
    if row.k then return 0, nil end
    local l = row.r and row.r.l or {}
    if l[1] == "vendor" then return tonumber(l[3]) or 0, "vendor" end
    if l[1] == "trainer" then return 0, nil end
    local p = SU.cfg().ahpat and ahPattern(row)
    if p then return p, "ah" end
    return 0, nil
  end
  SU.patternCost = patternCost

  -- may the route use this recipe, with what you picked?
  function SU.allowed(row, c, fac)
    if not (row.r and row.r.su) or row.r.cd then return false end
    if row.k then return true end
    if c.known then return false end
    local l = row.r.l or {}
    local how = l[1]
    if how == "trainer" then return c.trainer end
    if how == "vendor" then
      if fac and l[4] and l[4] ~= "Both" and l[4] ~= fac then return false end
      return c.vendor
    end
    if how == "quest" and fac and l[3] and l[3] ~= "Both" and l[3] ~= fac then return false end
    if c.other then return true end
    return (c.ahpat and ahPattern(row)) and true or false
  end

  -- (2.24.0) recipes you can't learn or craft yet. Some recipes need more than the skill (from the game's own tables,
  -- in Data.lua): a standing with a faction (rep), a specialization (spec), the camps' Merchant's Favor vendor (fav:
  -- its standing and level) or a campsite station you can put down only at skill 300 (st). A recipe you already know
  -- needs only its station. The route leaves them out; each kind can be let back in per profession
  -- (SU.cfg().needs[prof][kind] = true: include anyway).
  SU.NEEDS = {"rep", "spec", "fav", "st"}
  SU.NEEDNAME = {rep = "Reputation", spec = "Specialization", fav = "Merchant's Favor", st = "Campsite station"}
  SU.NEEDWHY = {
    rep = "Sold only at a faction standing you don't have yet (Thorium Brotherhood, Timbermaw Hold, ...).",
    spec = "Needs a specialization you don't have (a smith's, a leatherworking school, Gnomish or Goblin Engineering).",
    fav = "Sold for Merchant's Favor at your camp, which asks a standing or a level you don't have yet.",
    st = "Needs a campsite station (Iron Oven, Sewing Machine) next to you, and you can put one down only at skill 300.",
  }
  SU.NEEDICON = {rep = "Interface\\Icons\\INV_Misc_Note_02", spec = "Interface\\Icons\\INV_Misc_Book_09",
    fav = "Interface\\Icons\\INV_Misc_Coin_17", st = "Interface\\Icons\\INV_Misc_Bag_09"}
  SU.NEEDSHOW = 6 -- recipes listed under each kind; the rest are counted
  local STANDING = {"Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted"}
  function SU.standingName(id) return (_G["FACTION_STANDING_LABEL" .. tostring(id)]) or STANDING[id] or "?" end
  -- your standing with a faction (1 Hated .. 8 Exalted) and its name, or nil when the game doesn't know it (a faction
  -- you haven't met yet)
  function SU.standing(fid)
    if C_Reputation and C_Reputation.GetFactionDataByID then
      local ok, d = pcall(C_Reputation.GetFactionDataByID, fid)
      if ok and type(d) == "table" and d.reaction then return d.reaction, d.name end
    end
    if type(GetFactionInfoByID) == "function" then
      local ok, name, _, st = pcall(GetFactionInfoByID, fid)
      if ok and name and st then return st, name end
    end
    return nil
  end
  local function needData() return (Bulwark_Data and Bulwark_Data.professions and Bulwark_Data.professions.needs) or {} end
  function SU.factionName(fid)
    local _, n = SU.standing(fid)
    return n or (needData().factions or {})[fid] or "its faction"
  end
  function SU.specName(sp)
    local d = (needData().specs or {})[sp]
    if d then return d[2], d[1] end
    local ok, n = pcall(GetSpellInfo or function() end, sp)
    return (ok and n) or "a specialization"
  end
  -- what the camps' Merchant's Favor vendor asks of each of a profession's recipes: {[row key] = guide entry}
  function SU.favRows(prof)
    local MF = PROF.favor
    local out = {}
    if not (MF and MF.list) then return out end
    local ok, list = pcall(MF.list, prof)
    if not ok then return out end
    for _, e in ipairs(list) do if e.row then out[e.row.key] = e end end
    return out
  end
  -- every need a recipe doesn't meet, whether you include that kind anyway or not: {kind, text}
  -- ctx (optional) keeps the Merchant's Favor list for one pass
  function SU.needs(prof, row, ctx)
    local out = {}
    local r = row and row.r
    if not r then return out end
    local known = row.k and true or false
    if r.rep and not known then
      local fid, want = r.rep[1], r.rep[2]
      local have = SU.standing(fid)
      if not have or have < want then
        table.insert(out, {kind = "rep", text = "Needs " .. SU.standingName(want) .. " with " .. SU.factionName(fid)
          .. (have and (" (you're " .. SU.standingName(have) .. ")") or " (you haven't met them yet)") .. " to buy the recipe."})
      end
    end
    if r.spec and not known and not PROF.spellKnown(r.spec) then
      local sn, sp = SU.specName(r.spec)
      table.insert(out, {kind = "spec", text = "Only " .. sn .. (sp and (", a " .. sp .. " specialization,") or "") .. " can learn it."})
    end
    if not known then
      local fav
      if ctx then ctx.fav = ctx.fav or {}; ctx.fav[prof] = ctx.fav[prof] or SU.favRows(prof); fav = ctx.fav[prof][row.key]
      else fav = SU.favRows(prof)[row.key] end
      if fav or r.fav then
        local MF = PROF.favor
        local camp = MF and MF.camp and MF.camp()
        local why = {}
        local want = fav and fav.rep and MF.standingId and MF.standingId(fav.rep)
        if want and camp then
          local st = MF.standing and MF.standing()
          if not st or st.id < want then
            table.insert(why, SU.standingName(want) .. " with " .. tostring(camp.n or "your camp")
              .. (st and (" (you're " .. tostring(st.label or SU.standingName(st.id)) .. ")") or " (not read yet)"))
          end
        end
        local lvl = UnitLevel and tonumber((select(2, pcall(UnitLevel, "player"))))
        if fav and fav.l and lvl and lvl < fav.l then table.insert(why, "level " .. fav.l .. " (you're " .. lvl .. ")") end
        if #why > 0 then
          table.insert(out, {kind = "fav", text = "Sold for Merchant's Favor at your camp, which asks " .. table.concat(why, " and ") .. "."})
        end
      end
    end
    if r.st then
      local an = (tostring(r.st):match("^[AEIOUaeiou]") and "an " or "a ")
      table.insert(out, {kind = "st", text = "Needs " .. an .. r.st .. " next to you: a campsite station you can put down only at skill 300."})
    end
    return out
  end
  -- whether you let a kind of recipe in anyway, for a profession
  function SU.included(prof, kind)
    local n = SU.cfg().needs[prof]
    return (n and n[kind]) and true or false
  end
  function SU.include(prof, kind, on)
    local c = SU.cfg()
    c.needs[prof] = c.needs[prof] or {}
    if on == nil then on = not c.needs[prof][kind] end
    c.needs[prof][kind] = on and true or nil
    if next(c.needs[prof]) == nil then c.needs[prof] = nil end
    return on and true or false
  end
  -- the first need that keeps a recipe out of the route ({kind, text}), or nil when it can go in
  function SU.blocked(prof, row, ctx)
    for _, n in ipairs(SU.needs(prof, row, ctx)) do
      if not SU.included(prof, n.kind) then return n end
    end
    return nil
  end
  -- the recipes a route from `from` to `to` would use but can't, by kind: {[kind] = {rows}}, n = how many. Only
  -- recipes your choices above let in and that give points somewhere in the range.
  function SU.blockedList(prof, from, to)
    local by, n = {}, 0
    local ctx = SU.ctx(prof)
    local c = ctx.c
    local fac = UnitFactionGroup and UnitFactionGroup("player") or nil
    for _, rw in ipairs(PROF.recipes(prof)) do
      if SU.allowed(rw, c, fac) and not SU.isOut(prof, rw.key) then
        local o, _, _, gr = SU.levels(rw)
        if o and o < to and gr > from then
          for _, nd in ipairs(SU.needs(prof, rw, ctx)) do
            by[nd.kind] = by[nd.kind] or {}
            table.insert(by[nd.kind], {row = rw, text = nd.text})
            n = n + 1
          end
        end
      end
    end
    for _, l in pairs(by) do
      table.sort(l, function(a, b)
        local x, y = SU.levels(a.row), SU.levels(b.row)
        if x ~= y then return (x or 0) < (y or 0) end
        return (a.row.n or "") < (b.row.n or "")
      end)
    end
    return by, n
  end

  -- the route from skill `from` to `to`: steps {a, b, row, crafts, each}, and what stopped it (a skill no recipe
  -- gives a point at), or nil. (2.19.0) With "Count my bags and bank" on, what you have counts as free while the route
  -- is picked: each path through the recipes carries what it hasn't used yet, so a recipe that uses your own
  -- materials costs only what's left to get.
  function SU.route(prof, from, to, ctx)
    ctx = ctx or SU.ctx(prof)
    local c = ctx.c
    local fac = UnitFactionGroup and UnitFactionGroup("player") or nil
    local list = {}
    for _, rw in ipairs(PROF.recipes(prof)) do
      -- (2.20.0) recipes you left out aren't used; (2.24.0) nor recipes you can't learn or craft yet
      if SU.allowed(rw, c, fac) and not SU.isOut(prof, rw.key) and not SU.blocked(prof, rw, ctx) then
        local unit = SU.craftCost(rw, ctx)
        table.insert(list, {rw = rw, unit = unit, cost = unit + OVER, pat = patternCost(rw)})
      end
    end
    -- what you have of every reagent the route could use (crafted materials' own reagents too)
    ctx.stock = {}
    if c.own then
      local walked = {}
      local function walk(id, d)
        if walked[id] then return end
        walked[id] = true
        local h = PROF.have(id)
        if h > 0 then ctx.stock[id] = h end
        local u = SU.unit(ctx, id)
        if u.mode == "craft" and d < SU.DEPTH then
          local rg = PROF.reagents(u.maker.row)
          for j = 1, #rg, 2 do walk(rg[j], d + 1) end
        end
      end
      for _, x in ipairs(list) do
        local rg = PROF.reagents(x.rw)
        for j = 1, #rg, 2 do walk(rg[j], 0) end
      end
    end
    local function touches(id, d)
      if (ctx.stock[id] or 0) > 0 then return true end
      local u = SU.unit(ctx, id)
      if u.mode == "craft" and d < SU.DEPTH then
        local rg = PROF.reagents(u.maker.row)
        for j = 1, #rg, 2 do if touches(rg[j], d + 1) then return true end end
      end
      return false
    end
    if next(ctx.stock) then
      for _, x in ipairs(list) do
        local rg = PROF.reagents(x.rw)
        for j = 1, #rg, 2 do if touches(rg[j], 0) then x.touch = true end end
      end
    end
    -- what one point costs with recipe x at chance p, from the stock `tbl`: the cost, and what it used (a table that
    -- reads through to tbl), or nil when it used nothing
    local function pointCost(x, tbl, p)
      if not (x.touch and next(tbl)) then return x.cost / p, nil end
      local ov = setmetatable({}, {__index = tbl})
      local rg, cc = PROF.reagents(x.rw), 0
      for j = 1, #rg, 2 do cc = cc + SU.spend(ctx, ov, rg[j], (rg[j + 1] or 1) / p, 0) end
      return cc + OVER / p, ov
    end
    local best, hist, gap = {}, {}, nil
    local stk = {} -- the stock left on the best path into each recipe
    local hadPrev = false
    for k = from, to - 1 do
      local bi, bv = nil, 0
      for i, v in pairs(best) do if not bi or v < bv then bi, bv = i, v end end
      local base = bi and stk[bi] or ctx.stock
      local nb, back, nst = {}, {}, {}
      for i, x in ipairs(list) do
        local p = SU.chance(x.rw, k)
        if p > 0 then
          local stay = best[i]
          local enter = bv + x.pat + (hadPrev and (2 * x.cost + 100) or 0)
          local es, eov = pointCost(x, base, p)
          local ss, sov
          if stay then ss, sov = pointCost(x, stk[i], p) end
          if stay and stay + ss <= enter + es then nb[i] = stay + ss; back[i] = i; nst[i] = {stk[i], sov}
          else nb[i] = enter + es; back[i] = bi or 0; nst[i] = {base, eov} end
        end
      end
      if not next(nb) then gap = k; break end
      table.insert(hist, back)
      local ns = {}
      for i, pr in pairs(nst) do
        local b0, ov = pr[1], pr[2]
        if ov then
          local t = {}
          for id, v in pairs(b0) do t[id] = v end
          for id, v in pairs(ov) do t[id] = v end
          ns[i] = t
        else ns[i] = b0 end
      end
      best, stk, hadPrev = nb, ns, true
    end
    local steps = {}
    if #hist == 0 then return steps, gap, list end
    local i, bv = nil, 0
    for j, v in pairs(best) do if not i or v < bv then i, bv = j, v end end
    local path = {}
    for h = #hist, 1, -1 do path[h] = i; i = hist[h][i] end
    for h, idx in ipairs(path) do
      local k = from + h - 1
      local x = list[idx]
      local cr = 1 / SU.chance(x.rw, k)
      local last = steps[#steps]
      if last and last.x == x and not SU.CAP[k] then last.b = k + 1; last.exp = last.exp + cr; table.insert(last.ps, 1 / cr)
      else table.insert(steps, {a = k, b = k + 1, x = x, row = x.rw, exp = cr, ps = {1 / cr}, each = x.unit}) end
    end
    -- (2.18.0) crafts = what the step plans (with the buffer when it's on), expected = the average, extra = the buffer
    for _, st in ipairs(steps) do
      st.crafts, st.expected = SU.stepCrafts(st.ps)
      st.extra = st.crafts - st.expected
    end
    return steps, gap, list
  end

  -- what the route needs: materials {id, need, have, bags, bank, each, how, buy, craft, crafts, used, u, via} and
  -- totals: cost (what's left to buy), split by where you'd buy it (ah, vendor; sell = no scan, at its vendor sell
  -- price), patterns (vendor and auction house), trainer recipes to learn, and what the crafts are worth (resale).
  -- (2.19.0) The route is walked in order: what a step makes is there for later steps, then what you have (with
  -- "Count my bags and bank" on), then a crafted material is made from its own reagents, and the rest is bought.
  -- (2.23.0) a step's tools in words: "Needs Runed Silver Rod (you have it)", with each one's colour by how you get it
  local TOOLHOW = {have = {GREEN, "you have it"}, craft = {GOLD, "crafted in the step before"}, buy = {GOLD, "buy one"},
    make = {GOLD, "craft one in another profession"}, none = {RED, "you can't get one yet"}}
  SU.TOOLHOW = TOOLHOW
  function SU.toolText(list)
    if not (list and #list > 0) then return nil end
    local parts = {}
    for _, t in ipairs(list) do
      local h = TOOLHOW[t.how] or TOOLHOW.none
      table.insert(parts, (PROF.matName(t.id) or ("item " .. t.id)) .. " " .. h[1] .. "(" .. h[2] .. ")|r")
    end
    return "Needs " .. table.concat(parts, ", ")
  end
  -- the tools in one line for the Crafts tile: how many the route needs, and how many you'd craft or buy
  function SU.toolSummary(plan)
    local n, craft, buy = 0, 0, 0
    for _, t in ipairs(plan.tools or {}) do
      n = n + 1
      if t.how == "craft" then craft = craft + 1 elseif t.how == "buy" or t.how == "make" then buy = buy + 1 end
    end
    if n == 0 then return "No step needs a tool." end
    return string.format("%d tool%s on the way (rods, hammer and the like): %d to craft as a step of its own, %d to buy or craft elsewhere (in Materials), the rest you have or can't get yet.",
      n, n == 1 and "" or "s", craft, buy)
  end
  function SU.plan(prof, from, to, kept)
    local c = SU.cfg()
    local ctx = SU.ctx(prof)
    local steps, gap
    if kept then steps, gap = SU.keptRoute(prof, from, to, ctx) else steps, gap = SU.route(prof, from, to, ctx) end -- (2.20.0)
    local crafts, patterns, learn, seen = 0, 0, 0, {}
    local expected = 0
    local pat = {vendor = 0, ah = 0}
    local trainer, resale, unsold = 0, 0, 0
    local TR = PROF.trainers
    local tcost, tseen = 0, 0 -- (2.9.93) training prices seen at a trainer
    local acc, order = {}, {}
    local left, spare, made, madeUsed = {}, {}, {}, {}
    for id, v in pairs(ctx.stock) do left[id] = v end
    local by = {vendor = 0, ah = 0, sell = 0, none = 0}
    local function take(pool, id, n)
      local h = pool[id]
      if not (h and h > 0 and n > 0) then return 0 end
      local use = math.min(h, n)
      pool[id] = h - use
      return use
    end
    local function get(id, n, depth, via)
      local a = acc[id]
      if not a then a = {need = 0, used = 0, buy = 0, craft = 0, crafts = 0, made = 0}; acc[id] = a; table.insert(order, id) end
      a.need = a.need + n
      if depth == 0 then a.direct = true elseif not a.via then a.via = via end
      n = n - take(spare, id, n)
      local m = take(made, id, n)
      madeUsed[id] = (madeUsed[id] or 0) + m
      a.made, n = a.made + m, n - m
      local o = take(left, id, n)
      a.used, n = a.used + o, n - o
      if n <= 1e-9 then return 0 end
      local u = SU.unit(ctx, id)
      if u.mode == "craft" and depth < SU.DEPTH then
        local rg, mk = PROF.reagents(u.maker.row), math.max(0.01, PROF.made(u.maker.row))
        local cc = math.ceil(n / mk - 1e-9)
        a.craft, a.crafts = a.craft + n, a.crafts + cc
        spare[id] = (spare[id] or 0) + cc * mk - n
        local cost = 0
        for j = 1, #rg, 2 do cost = cost + get(rg[j], cc * (rg[j + 1] or 1), depth + 1, id) end
        return cost
      end
      a.buy = a.buy + n
      by[u.how] = by[u.how] + u.buy * n
      return u.buy * n
    end
    -- (2.23.0) the tools the steps need: what you own, what the route makes, and what it buys for them
    local bought, toolMade, tools, toolAt = {}, {}, {}, {}
    local fac = UnitFactionGroup and UnitFactionGroup("player") or nil
    if c.own then
      for _, st in ipairs(steps) do
        for _, t in ipairs(PROF.tools(st.row)) do if left[t] == nil then left[t] = PROF.have(t) end end
      end
    end
    local function toolCount(id)
      return (c.own and (left[id] or 0) or PROF.have(id)) + (made[id] or 0) + (spare[id] or 0) + (bought[id] or 0)
    end
    local out = {}
    local doStep
    -- a tool you don't have yet: a one-craft step when this profession makes it (a rod, a spanner when crafting it
    -- is the cheaper way or it can't be bought), else bought (or crafted in another profession) like a material
    local function getTool(st, id, depth)
      if toolCount(id) > 0 then return "have" end
      local u = SU.unit(ctx, id)
      local m = u.mode == "craft" and u.maker or nil
      -- one that can't be bought (soulbound) may come from a pattern your picks allow, like a vendor's
      if not m and u.buy <= 0 then
        for _, mk in ipairs(SU.makers(ctx, id)) do
          if not m and mk.prof == prof and SU.allowed(mk.row, c, fac) and not SU.isOut(prof, mk.row.key) then m = mk end
        end
      end
      if m and m.prof == prof and depth < 2 then
        doStep({a = st.a, b = st.a, row = m.row, crafts = 1, expected = 1, extra = 0, exp = 0, ps = {},
          each = SU.craftCost(m.row, ctx), tool = id, x = {rw = m.row}}, depth + 1)
        return "craft"
      end
      if u.mode ~= "craft" and u.buy <= 0 then return "none" end -- nothing you could buy, nor a recipe you'd learn
      get(id, 1, 0)
      bought[id] = (bought[id] or 0) + 1
      return u.mode == "craft" and "make" or "buy"
    end
    doStep = function(st, depth)
      st.tools = {}
      for _, t in ipairs(PROF.tools(st.row)) do
        local how = getTool(st, t, depth)
        table.insert(st.tools, {id = t, how = how})
        if not toolAt[t] then
          toolAt[t] = {id = t, how = how, step = st}
          table.insert(tools, toolAt[t])
        end
      end
      table.insert(out, st)
      crafts = crafts + st.crafts
      expected = expected + st.expected
      if not seen[st.row.key] then
        seen[st.row.key] = true
        if not st.row.k then
          learn = learn + 1
          local pc, where = patternCost(st.row)
          patterns = patterns + pc
          if where then pat[where] = pat[where] + pc end
          if (st.row.r and st.row.r.l or {})[1] == "trainer" then
            trainer = trainer + 1
            local tp = TR and TR.price(prof, st.row)
            if tp then tcost, tseen = tcost + tp, tseen + 1 end
          end
        end
      end
      local v = PROF.value(st.row)
      if st.tool then toolMade[st.tool] = (toolMade[st.tool] or 0) + st.crafts -- a tool you keep, not one to sell
      elseif v > 0 then resale = resale + v * st.crafts else unsold = unsold + st.crafts end
      local rg = PROF.reagents(st.row)
      local sc = 0
      for j = 1, #rg, 2 do sc = sc + get(rg[j], st.crafts * (rg[j + 1] or 1), 0) end
      st.spend = math.max(0, math.floor(sc + 0.5)) -- whole coppers, never below zero
      if st.row.i then made[st.row.i] = (made[st.row.i] or 0) + st.crafts * PROF.made(st.row) end
    end
    for _, st in ipairs(steps) do doStep(st, 0) end
    steps = out
    -- what the route makes and then uses itself isn't there to sell (a tool it made was never counted)
    for id, n in pairs(madeUsed) do
      n = n - math.min(n, toolMade[id] or 0)
      if n > 0 then resale = resale - PROF.worth(id) * n end
    end
    resale = math.max(0, math.floor(resale + 0.5))
    local mats, priced = {}, {vendor = 0, ah = 0, sell = 0, none = 0}
    for k, v in pairs(by) do by[k] = math.floor(v + 0.5) end
    local cost = by.vendor + by.ah + by.sell + by.none
    local save, choices = 0, 0
    for _, id in ipairs(order) do
      local a = acc[id]
      local bags, bank = PROF.haveSplit(id)
      local u = SU.unit(ctx, id)
      if a.buy > 0 then priced[u.how] = priced[u.how] + 1 end
      if u.maker and u.how ~= "none" then choices = choices + 1 end
      if u.maker and u.mode == "craft" and u.buy > 0 then save = save + (u.buy - u.craft) * a.craft end
      table.insert(mats, {id = id, need = math.ceil(a.need - 1e-9), have = bags + bank, bags = bags, bank = bank, each = u.buy, how = u.how,
        buy = math.max(0, math.ceil(a.buy - 1e-9)), craft = math.max(0, math.ceil(a.craft - 1e-9)), crafts = a.crafts, used = a.used, made = a.made, u = u,
        direct = a.direct, via = a.via, src = PROF.priceSource(id)})
    end
    -- in-between materials you can buy or craft first, then by what's left to spend
    table.sort(mats, function(a, b)
      local ca, cb = (a.u.maker and a.how ~= "none") and 1 or 0, (b.u.maker and b.how ~= "none") and 1 or 0
      if ca ~= cb then return ca > cb end
      if a.buy * a.each ~= b.buy * b.each then return a.buy * a.each > b.buy * b.each end
      return a.id < b.id
    end)
    -- (2.9.93) the ranks to train on the way, at the price a trainer showed you
    local ranks = SU.training(from, to, PROF.skill(prof))
    for _, t in ipairs(ranks) do
      local rp = TR and TR.rankPrice(prof, t[4])
      if rp then tcost, tseen = tcost + rp, tseen + 1 end
    end
    return {steps = steps, gap = gap, mats = mats, crafts = crafts, expected = expected, extra = crafts - expected,
      buffer = c.buffer and true or false, cost = cost, patterns = patterns, learn = learn, priced = priced,
      by = by, pat = pat, trainer = trainer, resale = resale, unsold = unsold, total = cost + patterns + tcost,
      training = tcost, trainSeen = tseen, trainAll = trainer + #ranks, save = math.floor(save + 0.5), choices = choices,
      tools = tools}
  end

  -- (2.20.0) leave out a recipe and keep the route. The route you see is kept per profession (SU.cfg().kept) and
  -- changes only when you press Recalculate, pick another target or reach it. Your choices, and the recipes you
  -- leave out (SU.cfg().skip, per profession), go into the next route. A kept step is {k = recipe key, a, b}.
  local function bucket(name)
    local c = SU.cfg()
    c[name] = c[name] or {}
    return c[name]
  end
  function SU.skipped(prof)
    local s = bucket("skip")
    s[prof] = s[prof] or {}
    return s[prof]
  end
  function SU.isOut(prof, key)
    local s = prof and bucket("skip")[prof]
    return (s and key ~= nil and s[key]) and true or false
  end
  -- leave a recipe out (out = true), bring it back (false), or flip it (nil); returns whether it's out now
  function SU.leaveOut(prof, key, out)
    if not (prof and key ~= nil) then return false end
    local s = SU.skipped(prof)
    if out == nil then out = not s[key] end
    s[key] = out and true or nil
    return out and true or false
  end
  -- the recipes left out for a profession, by skill then name
  function SU.outList(prof)
    local out = {}
    local s = bucket("skip")[prof]
    if not s then return out end
    for _, rw in ipairs(PROF.recipes(prof)) do if s[rw.key] then table.insert(out, rw) end end
    table.sort(out, function(a, b)
      local x, y = tonumber(a.sk) or 0, tonumber(b.sk) or 0
      if x ~= y then return x < y end
      return (a.n or "") < (b.n or "")
    end)
    return out
  end
  -- what a route was planned with: the choices that pick recipes (and buy or craft picks) and the recipes left out
  function SU.choiceSig(prof)
    local c = SU.cfg()
    local t = {}
    for _, k in ipairs({"trainer", "vendor", "ahpat", "other", "known", "own"}) do table.insert(t, c[k] and "1" or "0") end
    -- buy or craft picks on in-between materials change what a recipe costs, so they pick the route too
    local mk = {}
    for id, v in pairs(c.make or {}) do table.insert(mk, tostring(id) .. "=" .. tostring(v)) end
    table.sort(mk)
    table.insert(t, ";" .. table.concat(mk, ","))
    -- (2.24.0) the kinds of recipe you can't learn yet that you include anyway, for this profession
    local inc = {}
    for _, kind in ipairs(SU.NEEDS) do if SU.included(prof, kind) then table.insert(inc, kind) end end
    if #inc > 0 then table.insert(t, ";inc=" .. table.concat(inc, ",")) end
    local out = {}
    for key in pairs(bucket("skip")[prof] or {}) do table.insert(out, tostring(key)) end
    table.sort(out)
    return table.concat(t) .. "|" .. table.concat(out, ",")
  end
  SU.keptN = 0
  -- Recalculate: a fresh route from `from` to `to` (your skill and target by default), kept until the next one
  function SU.recalc(prof, from, to)
    if not (from and to) then from, to = SU.span(prof) end
    local steps, gap = SU.route(prof, from, to, SU.ctx(prof))
    SU.keptN = SU.keptN + 1
    local now = (NS.now and NS.now()) or (GetServerTime and GetServerTime()) or 0
    local k = {from = from, to = to, gap = gap, steps = {}, sig = SU.choiceSig(prof), id = tostring(now) .. "." .. SU.keptN}
    for _, st in ipairs(steps) do table.insert(k.steps, {k = st.row.key, a = st.a, b = st.b}) end
    bucket("kept")[prof] = k
    return k
  end
  -- the kept route for a profession: made fresh when there's none yet, the target changed or your skill is below
  -- where it starts
  function SU.keep(prof, from, to)
    local k = bucket("kept")[prof]
    if type(k) ~= "table" or type(k.steps) ~= "table" or k.to ~= to or from < (k.from or 1) then k = SU.recalc(prof, from, to) end
    return k
  end
  -- the kept route as steps from your skill now, shaped like SU.route's: done steps drop off, the step you're on
  -- starts at your skill, crafts come from each point's chance, out = you've left its recipe out since. A step whose
  -- recipe is no longer in the data is dropped and counted in missing.
  function SU.keptRoute(prof, from, to, ctx)
    ctx = ctx or SU.ctx(prof)
    local k = SU.keep(prof, from, to)
    local byKey = {}
    for _, rw in ipairs(PROF.recipes(prof)) do byKey[rw.key] = rw end
    local steps, missing = {}, 0
    for _, x in ipairs(k.steps) do
      if x.b > from then
        local row = byKey[x.k]
        if not row then missing = missing + 1
        else
          local a = math.max(x.a, from)
          local ps = {}
          for s = a, x.b - 1 do table.insert(ps, SU.chance(row, s)) end
          local st = {a = a, b = x.b, row = row, ps = ps, each = SU.craftCost(row, ctx), out = SU.isOut(prof, x.k)}
          st.need = SU.blocked(prof, row, ctx) -- (2.24.0) a recipe you can't learn or craft yet, since the route was made
          st.crafts, st.expected = SU.stepCrafts(ps)
          st.extra = st.crafts - st.expected
          table.insert(steps, st)
        end
      end
    end
    -- what you have of the reagents these steps use (crafted materials' own reagents too), as SU.route reads it
    ctx.stock = ctx.stock or {}
    if SU.cfg().own then
      local walked = {}
      local function walk(id, d)
        if walked[id] then return end
        walked[id] = true
        local h = PROF.have(id)
        if h > 0 then ctx.stock[id] = h end
        local u = SU.unit(ctx, id)
        if u.mode == "craft" and d < SU.DEPTH then
          local rg = PROF.reagents(u.maker.row)
          for j = 1, #rg, 2 do walk(rg[j], d + 1) end
        end
      end
      for _, st in ipairs(steps) do
        local rg = PROF.reagents(st.row)
        for j = 1, #rg, 2 do walk(rg[j], 0) end
      end
    end
    local gap = (k.gap and k.gap >= from) and k.gap or nil
    return steps, gap, k, missing
  end
  -- SU.plan on the kept route, with what's changed since it was made: changed = your choices or left-out recipes
  -- differ, out = steps whose recipe you've left out, missing = steps whose recipe left the data
  function SU.keptPlan(prof, from, to)
    local plan = SU.plan(prof, from, to, true)
    local _, _, k, missing = SU.keptRoute(prof, from, to)
    k.prof = prof
    plan.kept, plan.missing, plan.sig = k, missing, SU.choiceSig(prof)
    plan.prof, plan.from, plan.to = prof, from, to -- (3.19.0) for the shopping list's name in Leon's Loot Goblin
    plan.changed = k.sig ~= plan.sig
    plan.out, plan.need = 0, 0
    for _, st in ipairs(plan.steps) do
      if st.out then plan.out = plan.out + 1 end
      if st.need and not st.out then plan.need = plan.need + 1 end -- (2.24.0)
    end
    return plan
  end

  -- (2.22.0) the shopping list: what a plan still needs from the auction house, for one search. It reads the plan's
  -- Materials, so it follows the kept route, its crafts (with the extra crafts for misses when that's on), what your
  -- bags and bank cover and each buy-or-craft choice (a crafted material sends its own reagents instead). Reagents a
  -- vendor sells for less are left out, and so are items with no name to search for.
  -- Returns {items = {id, n, buy, each, how}, names, cost, vendor = {id, n, buy, each}, covered, unnamed, ids}.
  -- (3.19.0) ids: every material to buy at the auction house as {id, n}, named or not yet, for Leon's Loot Goblin's
  -- shopping list (it goes by item, not by name).
  function SU.shopList(plan)
    local L = {items = {}, names = {}, cost = 0, vendor = {}, covered = 0, unnamed = 0, ids = {}}
    for _, m in ipairs(plan and plan.mats or {}) do
      local n = PROF.matName(m.id)
      if (m.buy or 0) > 0 then
        if m.how ~= "vendor" then table.insert(L.ids, {id = m.id, n = m.buy}) end
        if m.how == "vendor" then
          table.insert(L.vendor, {id = m.id, n = n, buy = m.buy, each = m.each})
        elseif not tostring(n):find("^item %d+$") then -- PROF.matName's stand-in when the game has no name yet
          table.insert(L.items, {id = m.id, n = n, buy = m.buy, each = m.each, how = m.how})
        else
          L.unnamed = L.unnamed + 1
        end
      elseif (m.craft or 0) <= 0 and (m.need or 0) > 0 then
        L.covered = L.covered + 1 -- all of it in your bags and bank, or made on the way
      end
    end
    -- the dearest first, so the search starts with what matters most
    table.sort(L.items, function(a, b)
      local ca, cb = a.buy * a.each, b.buy * b.each
      if ca ~= cb then return ca > cb end
      return tostring(a.n) < tostring(b.n)
    end)
    local seen = {}
    for _, it in ipairs(L.items) do
      L.cost = L.cost + it.buy * it.each
      if not seen[it.n] then seen[it.n] = true; table.insert(L.names, it.n) end
    end
    L.cost = math.floor(L.cost + 0.5)
    return L
  end
  -- (3.19.0) the list's name in Leon's Loot Goblin: "Skill-Up: Tailoring 75-150"
  function SU.listName(plan)
    local prof = plan and (plan.prof or (plan.kept and plan.kept.prof)) or "Profession"
    if plan and plan.from and plan.to then return string.format("Skill-Up: %s %d-%d", prof, plan.from, plan.to) end
    return "Skill-Up: " .. prof
  end
  -- send a plan's shopping list to an auction house search. Returns ok and a line for the chat.
  -- (3.19.0) With Leon's Loot Goblin loaded (2.17.0 or later), the list goes to its Shopping lists instead, by item and
  -- how many, and Loot Goblin opens on it; sending it again replaces that list there. The search is the fallback.
  function SU.shopSearch(plan)
    local L = SU.shopList(plan)
    if #L.ids > 0 and NS.goblinCanShop and NS.goblinCanShop() then
      local ok, res = NS.goblinShop(SU.listName(plan), L.ids)
      local k = #L.ids
      if ok then
        return true, "Sent the " .. k .. " material" .. (k == 1 and "" or "s") .. " the route still needs to Leon's Loot Goblin's shopping list \"" .. tostring(res) .. "\"."
      end
      if NS.say then pcall(NS.say, "Leon's Loot Goblin didn't take the shopping list: " .. tostring(res)) end
    end
    local n = #L.names
    if n == 0 then return false, "Nothing on this route to buy at the auction house." end
    if not NS.ahSearch then return false, "The auction house search isn't in this build." end
    local ok, why = NS.ahSearch(L.names)
    if ok then
      return true, "Searching the auction house for the " .. n .. " material" .. (n == 1 and "" or "s") .. " the route still needs."
    end
    if tostring(why):find("open the auction house") then return false, "Open the auction house first, then press Search again." end
    return false, "The auction house search needs an auction house scanning addon with a shopping search, and none is loaded."
  end

  -- where you start and where you're going: your skill (1 if not learned), your target (your next cap by default)
  function SU.span(prof)
    local s = PROF.skill(prof)
    local from = s and s.r or 1
    local c = SU.cfg()
    local to = c.targets[prof]
    if not to then
      to = (s and s.m and s.m > from) and s.m or nil
      for _, t in ipairs(SU.TARGETS) do if not to and t > from then to = t end end
    end
    to = to or 300
    return math.max(1, from), math.min(300, to), s
  end

  -- the ranks you'd have to train on the way: {cap, need, level, rank}
  function SU.training(from, to, s)
    local out = {}
    local max = (s and s.m and s.m > 0) and s.m or 75
    for _, t in ipairs(SU.TRAIN) do
      if t[1] < to and max <= t[1] then table.insert(out, t) end
    end
    return out
  end

  -- the game's colours for the recipes you know (read when you opened the window) against the helper's at that
  -- skill: {match, total, first mismatches}
  function SU.compare()
    local same, total, off = 0, 0, {}
    for _, p in ipairs(PROF.list()) do
      for _, rw in ipairs(PROF.recipes(p.n)) do
        if rw.k and rw.k.d and rw.k.at and rw.r and rw.r.su then
          total = total + 1
          local mine = SU.color(rw, rw.k.at)
          if mine == rw.k.d then same = same + 1
          elseif #off < 5 then table.insert(off, string.format("%s at %d: game %s, data %s", rw.n, rw.k.at, rw.k.d, tostring(mine))) end
        end
      end
    end
    return same, total, off
  end

  -- ---------------------------------------------------------------- the tab
  local W = {} -- this tab's own widgets, made once
  -- (2.18.0) hover text for a choice
  SU.TIPS = {buffer = {
    "Yellow and green recipes don't always give a point, and a run of misses can leave you short.",
    "On: each step plans enough crafts, and the materials for them, to cover a run of misses 9 times in 10. Steps that are orange all the way need no extra.",
    "Off: each step plans the average number of crafts, which runs short about half the time."}}
  local function hideAll() if W.top then W.top:Hide() end; if W.pn then W.pn:Hide() end end
  -- (2.20.0) the line under the route's header when you've changed something the kept route doesn't use yet, or nil
  function SU.pendingText(plan)
    local k = plan and plan.kept
    if not k then return nil end
    local parts = {}
    if (plan.out or 0) > 0 then
      table.insert(parts, plan.out .. " step" .. (plan.out == 1 and " uses a recipe" or "s use recipes") .. " you left out")
    end
    if (plan.need or 0) > 0 then -- (2.24.0)
      table.insert(parts, plan.need .. " step" .. (plan.need == 1 and " uses a recipe" or "s use recipes") .. " you can't learn or craft yet")
    end
    local kc, ks = tostring(k.sig):match("^([^|]*)|(.*)$")
    local nc, ns = tostring(plan.sig or ""):match("^([^|]*)|(.*)$")
    if kc and nc then
      if kc ~= nc then table.insert(parts, "your choices changed") end
      if ks ~= ns and (plan.out or 0) == 0 then table.insert(parts, "the recipes you left out changed") end
    end
    if (plan.missing or 0) > 0 then
      table.insert(parts, plan.missing .. " step" .. (plan.missing == 1 and "'s recipe is" or "s' recipes are") .. " no longer in the data")
    end
    if #parts == 0 then return nil end
    return GOLD2 .. "Kept route|r" .. GREY2 .. "  ·  it stays as planned until you press Recalculate: " .. table.concat(parts, ", ") .. ".|r"
  end
  -- (2.20.0) a route step's or a Left out row's controls: the X (leave out) or + (bring back) button at the right,
  -- right-click does the same, left-click still links the item; a left-out step says so on its last line
  function SU.stepControls(o, r, prof, rw, out, inList, need)
    local K = NS.kit
    if not rawget(r, "leaveBtn") then
      local b = K.button(r, "x", 18, 18)
      b:SetPoint("TOPRIGHT", -96, -4)
      b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(self.out and "Bring back" or "Leave out", 1, 0.83, 0.35)
        GameTooltip:AddLine(self.out and "Lets the route use this recipe again. The route stays as it is until you press Recalculate."
          or "Keeps this recipe out of the route, for this profession. The route stays as it is until you press Recalculate.", 0.85, 0.85, 0.85, true)
        GameTooltip:AddLine("Right-clicking the row does the same.", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", K.hideTip)
      r.leaveBtn = b
    end
    local b = r.leaveBtn
    b.out = out and true or false
    b:SetLabel(out and "+" or "x")
    local function flip() SU.leaveOut(prof, rw.key, not out); o.draw() end
    b:SetScript("OnClick", flip)
    b:Show()
    r:SetScript("OnClick", function(_, btn)
      if btn == "RightButton" then flip(); return end
      if rw.i and o.linkIt then o.linkIt(rw.i) end
    end)
    if out and not inList then
      r.name:SetText(RED2 .. "Left out|r  " .. tostring(r.name:GetText() or ""))
      r.l3:SetText(RED2 .. "Left out: the next Recalculate plans a route without it. + or right-click brings it back.|r")
    elseif need and not inList then
      -- (2.24.0) a step whose recipe you can't learn or craft yet: say why, here and on hover
      r.name:SetText(ORANGE2 .. "Can't learn yet|r  " .. tostring(r.name:GetText() or ""))
      r.l3:SetText(ORANGE2 .. need.text .. " The next Recalculate plans without it.|r")
      SU.needTip(r, prof, rw)
    end
  end
  -- (2.24.0) a recipe row's hover with why it's out of the route: the recipe's own tooltip, then each need it misses
  function SU.needTip(r, prof, rw)
    local base = r.tip
    r.tip = function(self)
      if base then base(self) else GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(rw.n or "?") end
      SU.addNeedLines(prof, rw)
      GameTooltip:Show()
    end
  end
  -- the lines a tooltip gets for a recipe you can't learn or craft yet (none when it has no needs)
  function SU.addNeedLines(prof, rw)
    local list = SU.needs(prof, rw)
    if #list == 0 or not GameTooltip.AddLine then return 0 end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Can't learn or craft yet", 1, 0.6, 0.25)
    for _, n in ipairs(list) do
      local inc = SU.included(prof, n.kind)
      GameTooltip:AddLine(n.text .. (inc and " You include these anyway." or ""), 0.85, 0.85, 0.85, true)
    end
    local out = false
    for _, n in ipairs(list) do if not SU.included(prof, n.kind) then out = true end end
    GameTooltip:AddLine(out and "The Skill-Up Helper leaves it out of the route. Include anyway, in Can't learn yet under the route, lets it back in."
      or "The Skill-Up Helper uses it anyway, as you picked.", 0.6, 0.6, 0.6, true)
    return #list
  end
  local function check(parent, txt, key, o)
    local K = NS.kit
    local C = K.C
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(250, 20)
    b.box = CreateFrame("Frame", nil, b); b.box:SetSize(14, 14); b.box:SetPoint("LEFT")
    local bg = K.tex(b.box, "BACKGROUND", C.card2 or C.card); bg:SetAllPoints()
    K.border(b.box, C.line, 0.6)
    b.fill = K.tex(b.box, "ARTWORK", C.line); b.fill:SetPoint("TOPLEFT", 3, -3); b.fill:SetPoint("BOTTOMRIGHT", -3, 3)
    b.t = K.text(b, 11, C.text); b.t:SetPoint("LEFT", 20, 0); b.t:SetText(txt)
    b.key = key
    function b.Update() b.fill:SetShown(SU.cfg()[key] and true or false) end
    b:SetScript("OnClick", function() local c = SU.cfg(); c[key] = not c[key]; b.Update(); o.draw() end)
    if SU.TIPS[key] then
      b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(txt, 1, 0.83, 0.35)
        for _, line in ipairs(SU.TIPS[key]) do GameTooltip:AddLine(line, 0.85, 0.85, 0.85, true) end
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", K.hideTip)
    end
    return b
  end
  local function build(o)
    local K = NS.kit
    local C = K.C
    local right = o.box:GetParent()
    -- the row the search and Show buttons use on the other tabs: target buttons and Recalculate
    local top = CreateFrame("Frame", nil, right)
    top:SetSize(560, 22); top:SetPoint("TOPLEFT", 16, -98)
    W.top = top
    local tl = K.text(top, 12, C.text); tl:SetPoint("LEFT", 0, 0); tl:SetText("Target")
    W.tgt = {}
    local x = 50
    for _, t in ipairs(SU.TARGETS) do
      local b = K.button(top, tostring(t), 44, 22)
      b:SetPoint("LEFT", x, 0); x = x + 48
      b.v = t
      b:SetScript("OnClick", function(self) SU.cfg().targets[o.sel] = self.v; o.draw() end)
      W.tgt[t] = b
    end
    local auto = K.button(top, "Next cap", 80, 22); auto:SetPoint("LEFT", x + 4, 0)
    auto:SetScript("OnClick", function() SU.cfg().targets[o.sel] = nil; o.draw() end)
    W.auto = auto
    local rc = K.button(top, "Recalculate", 110, 22, true); rc:SetPoint("LEFT", x + 92, 0)
    rc:SetScript("OnClick", function()
      PROF.readSkills()
      -- (2.20.0) a fresh route with your choices and what you left out; the guide follows it
      if o.sel then
        local from, to = SU.span(o.sel)
        if from < to then SU.recalc(o.sel, from, to) end
        if SU.guide and SU.guide.follow then pcall(SU.guide.follow, o.sel) end
      end
      o.draw()
    end)
    W.recalc = rc
    SU.tabW = W -- (2.20.0) the tab's widgets, for the tests
    -- (2.17.0) the Skill-Up guide: this route as a checklist window with Craft buttons
    local gb = K.button(top, "Open guide", 100, 22); gb:SetPoint("LEFT", x + 206, 0)
    gb:SetScript("OnClick", function()
      local G = SU.guide
      if not (G and o.sel) then return end
      local g = G.store()
      local _, to = SU.span(o.sel)
      if g.prof == o.sel and g.to == to then if G.follow then G.follow(o.sel) end; G.show(); return end
      local ok, why = G.start(o.sel)
      if ok then G.show() elseif NS.say then NS.say(why) end
    end)
    W.guide = gb
    -- the panel at the top of the list: skill, choices, progress and totals
    local pn = CreateFrame("Frame", nil, o.body)
    pn:SetSize(o.body:GetWidth() > 10 and o.body:GetWidth() or 560, 218)
    pn:SetPoint("TOPLEFT")
    W.pn = pn
    local box = K.card(pn, nil, nil, C.card2 or C.card); box:SetPoint("TOPLEFT", 0, 0); box:SetPoint("TOPRIGHT", -10, 0); box:SetHeight(100) -- (2.18.0) a third row of choices
    W.skill = K.text(box, 13, C.text); W.skill:SetPoint("TOPLEFT", 10, -8)
    W.note = K.text(box, 10, C.mute); W.note:SetPoint("TOPRIGHT", -10, -10); W.note:SetJustifyH("RIGHT")
    W.checks = {}
    local opts = {{"trainer", "Trainer recipes"}, {"vendor", "Patterns from vendors"}, {"ahpat", "Patterns from the auction house"},
      {"other", "Patterns from drops and quests"}, {"known", "Only recipes I know"}, {"own", "Count my bags and bank"},
      {"buffer", "Extra crafts for misses (9 in 10)"}}
    for i, op in ipairs(opts) do
      local b = check(box, op[2], op[1], o)
      local col, rowi = (i - 1) % 3, math.floor((i - 1) / 3)
      b:SetPoint("TOPLEFT", 10 + col * 186, -30 - rowi * 22)
      b:SetWidth(186)
      W.checks[i] = b
    end
    -- progress
    W.bar = K.bar(pn, 540, 18); W.bar:SetPoint("TOPLEFT", 0, -110)
    W.barT = K.text(W.bar, 11, C.text, "OUTLINE"); W.barT:SetPoint("CENTER")
    W.ticks = {}
    for i = 1, 3 do
      local t = K.tex(W.bar, "OVERLAY", {1, 1, 1}, 0.35); t:SetWidth(1); t:SetPoint("TOP"); t:SetPoint("BOTTOM")
      W.ticks[i] = t
    end
    -- totals (2.9.91): what the route costs, split by where you'd buy it, and what the crafts are worth
    W.tiles = {}
    local names = {"TOTAL", "AUCTION HOUSE", "VENDORS", "PATTERNS", "TRAINING", "CRAFTS", "RESALE VALUE"}
    for i, n in ipairs(names) do
      local t = K.card(pn, SU.TILEW, 44, C.card2 or C.card)
      t:SetPoint("TOPLEFT", (i - 1) * (SU.TILEW + 4), -136)
      t.l = K.text(t, 9, C.mute); t.l:SetPoint("TOP", 0, -6); t.l:SetText(n); t.l:SetJustifyH("CENTER")
      t.v = K.text(t, 13, C.text); t.v:SetPoint("TOP", 0, -22); t.v:SetJustifyH("CENTER")
      t:EnableMouse(true)
      t:SetScript("OnEnter", function(self)
        if not self.tipText then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(n, 1, 0.83, 0.35)
        for _, line in ipairs(self.tipText) do GameTooltip:AddLine(line, 0.85, 0.85, 0.85, true) end
        GameTooltip:Show()
      end)
      t:SetScript("OnLeave", K.hideTip)
      W.tiles[i] = t
    end
    W.prices = K.text(pn, 10, C.mute); W.prices:SetPoint("TOPLEFT", 0, -188); W.prices:SetWidth(540); W.prices:SetWordWrap(true)
  end

  local function draw(o, prof)
    if not W.top then build(o) end
    for _, f in ipairs(o.filters) do f:Hide() end
    W.top:Show(); W.pn:Show()
    local from, to, s = SU.span(prof)
    local c = SU.cfg()
    for t, b in pairs(W.tgt) do b:SetOn(t == to and c.targets[prof] ~= nil) end
    W.auto:SetOn(c.targets[prof] == nil)
    for _, b in ipairs(W.checks) do b.Update() end
    local p = PROF.info(prof) or {}
    W.skill:SetText(s and string.format("Your skill: %s%d|r/%d   Target %s%d|r", GOLD2, s.r, s.m, GOLD2, to)
      or string.format("Not learned on this character: route from 1   Target %s%d|r", GOLD2, to))
    local yy, i = 0, 0
    -- progress bar: your skill against the target, with the rank caps marked
    W.bar:Set((s and s.r or 0) / math.max(1, to), (from >= to) and (NS.kit.C.green) or {0.85, 0.62, 0.2})
    W.barT:SetText(string.format("Skill %d / %d (%d%%)", s and s.r or 0, to, math.floor(100 * (s and s.r or 0) / math.max(1, to))))
    for k, t in ipairs(W.ticks) do
      local cap = SU.TARGETS[k]
      if cap < to then t:Show(); t:ClearAllPoints(); t:SetPoint("TOP", W.bar, "TOPLEFT", 540 * cap / to, 0); t:SetPoint("BOTTOM", W.bar, "BOTTOMLEFT", 540 * cap / to, 0) else t:Hide() end
    end
    local function tiles(v, tips)
      for k, t in ipairs(W.tiles) do t.v:SetText(v[k] or "-"); t.tipText = tips and tips[k] or nil end
    end
    yy = 224
    if (p.kind == "gather" and prof ~= "Mining") or prof == "Fishing" then
      tiles({})
      W.note:SetText("")
      W.prices:SetText("")
      i = i + 1
      -- (3.24.0) the Guide tab has where to go; clicking the note opens it
      local nr = o.noteRow(i, prof .. " levels by " .. (prof == "Fishing" and "fishing" or "gathering") .. ", so there's no route to plan here.", yy, 40)
      nr.l2:SetText(GOLD2 .. "The Guide tab shows where to go at your skill: click to open it.|r")
      nr:SetScript("OnClick", function() o.tab = "guide"; o.list:Top(); o.draw() end)
      o.used = i
      return yy + 44
    end
    if from >= to then
      tiles({"-", "-", "-", "-", "-", "0", "-"})
      W.note:SetText("")
      W.prices:SetText("")
      i = i + 1
      o.noteRow(i, GREEN2 .. "You're at your target. Pick a higher one above.|r", yy, 34)
      o.used = i
      return yy + 38
    end
    if prof == "Mining" then
      i = i + 1
      o.noteRow(i, GREY2 .. "Mining levels mostly by mining ore. Smelting gives points only where the route shows it.|r", yy, 30)
      yy = yy + 33
    end
    local plan = SU.keptPlan(prof, from, to) -- (2.20.0) the route stays until Recalculate
    o.plan = plan
    local nAll, nSu = 0, 0
    for _, rw in ipairs(PROF.recipes(prof)) do nAll = nAll + 1; if rw.r and rw.r.su then nSu = nSu + 1 end end
    W.note:SetText(string.format("Skill-up colours for %d of %d recipes", nSu, nAll))
    local mon = function(v) return v > 0 and NS.money(v) or "-" end
    local ranks = #SU.training(from, to, s)
    local trainTxt = (plan.trainer + ranks) > 0 and (plan.trainer .. (ranks > 0 and (" + " .. ranks .. " rank" .. (ranks == 1 and "" or "s")) or "")) or "-"
    if plan.trainSeen > 0 then trainTxt = NS.money(plan.training) .. ((plan.trainSeen < plan.trainAll) and "+" or "") end
    local ahAll = plan.by.ah + plan.by.sell
    tiles({mon(plan.total), mon(ahAll), mon(plan.by.vendor), mon(plan.patterns), trainTxt, plan.crafts .. " (" .. #plan.steps .. ")", mon(plan.resale)}, {
      {"Everything the route costs that has a price: reagents still to get, patterns to buy, and training at the prices a trainer showed you.",
        plan.trainSeen < plan.trainAll and ((plan.trainAll - plan.trainSeen) .. " training price" .. ((plan.trainAll - plan.trainSeen) == 1 and "" or "s") .. " not seen yet, so not counted: open your trainer's window once.") or "Every training price on the route is counted.",
        c.own and "What's in your bags and bank counts as free, and the route leans toward recipes that use it." or "Your own materials are priced as if you bought them.",
        plan.save > 0 and ("Crafting in-between materials yourself saves " .. NS.money(plan.save) .. " over buying them.") or nil},
      {"Reagents you'd buy from other players, at your last auction house scan: where it's cheaper than a vendor, or no vendor sells them in full stock.",
        plan.by.sell > 0 and ("Of that, " .. NS.money(plan.by.sell) .. " is for reagents with no scan, at what they sell to a vendor for: scan the auction house for real prices.") or "Every reagent here has a scanned price."},
      {"Reagents you'd buy from a vendor (thread, vials, flux and the like), where the vendor is cheaper than your last auction house scan.",
        "A vendor that sells only a few at a time (limited stock) counts only when the auction house has no price. Open a vendor's window once and Leon's Academy notes its stock."},
      {(plan.learn - plan.trainer) .. " recipe" .. ((plan.learn - plan.trainer) == 1 and "" or "s") .. " to learn on the way from vendors and drops (trainer recipes are under Training).",
        "From vendors: " .. NS.money(plan.pat.vendor) .. ".  From the auction house: " .. NS.money(plan.pat.ah) .. "."},
      {plan.trainer .. " recipe" .. (plan.trainer == 1 and "" or "s") .. " to learn from your trainer" .. (ranks > 0 and (", and " .. ranks .. " rank" .. (ranks == 1 and "" or "s") .. " to train") or "") .. ".",
        plan.trainSeen > 0 and (NS.money(plan.training) .. " for the " .. plan.trainSeen .. " price" .. (plan.trainSeen == 1 and "" or "s") .. " a trainer has shown you" .. (plan.trainSeen < plan.trainAll and "; the rest show once you open your trainer's window." or ".")) or "Open your trainer's window once and Leon's Academy saves its prices; they go into the total."},
      {plan.crafts .. " crafts planned over " .. #plan.steps .. " step" .. (#plan.steps == 1 and "" or "s") .. ": " .. plan.expected .. " expected"
        .. (plan.extra > 0 and (", plus " .. plan.extra .. " for a run of misses.") or "."),
        "Yellow and green recipes don't always give a point, so the expected count already includes the usual misses.",
        plan.buffer and "Extra crafts for misses is on: each step's materials cover a run of misses 9 times in 10. The costs and materials count the extra crafts."
          or "Extra crafts for misses is off: each step plans the average, which runs short about half the time.",
        SU.toolSummary(plan)},
      {"What the crafted items sell for: the auction house after its 5% cut (your last scan), or a vendor, whichever pays more.",
        plan.unsold > 0 and (plan.unsold .. " craft" .. (plan.unsold == 1 and "" or "s") .. " make nothing to sell (enchants) or have no price.") or "Every craft on the route has a price.",
        plan.resale > 0 and ("Total less resale: " .. NS.money(math.max(0, plan.total - plan.resale)) .. (plan.resale > plan.total and " (the route pays for itself)" or "")) or nil},
    })
    local pr = plan.priced
    W.prices:SetText(string.format("Reagents at the cheaper source: %d from vendors, %d from your last auction house scan, %d at what they sell to a vendor for (scan the auction house).",
      pr.vendor, pr.ah, pr.sell + pr.none) .. (c.own and " What you already have counts as free." or ""))
    i = i + 1
    local hdr = o.noteRow(i, GOLD2 .. "Route|r" .. GREY2 .. "   skill range  ·  recipe  ·  crafts planned (expected)  ·  cost  ·  where to learn it|r", yy, 26)
    hdr.bg:SetAlpha(0)
    yy = yy + 28
    -- (2.20.0) the route stays as it was planned: say so when you've changed something it doesn't use yet
    local pend = SU.pendingText(plan)
    if pend then
      i = i + 1
      o.noteRow(i, pend, yy, 30)
      yy = yy + 33
    end
    -- the training you need on the way, placed before the step that crosses each cap
    local train = SU.training(from, to, s)
    local ti = 1
    local function trainRow(t)
      i = i + 1
      local rp = PROF.trainers and PROF.trainers.rankPrice(prof, t[4])
      local r = o.noteRow(i, string.format("%sTrain %s|r at a trainer (skill %d, level %d) to go past %d, up to %d%s.", GOLD2, t[4], t[2], t[3], t[1], t[5],
        rp and (", " .. NS.money(rp)) or ""), yy, 30)
      r.icon:Show(); r.icon:SetItem("Interface\\Icons\\INV_Misc_Book_11", nil)
      yy = yy + 33
    end
    for _, st in ipairs(plan.steps) do
      while train[ti] and train[ti][1] < st.b do trainRow(train[ti]); ti = ti + 1 end
      i = i + 1
      local r = o.recipeRow(i, prof, st.row, yy)
      local col = SU.color(st.row, st.a)
      if st.tool then
        -- (2.23.0) a one-craft step for a tool the next steps need
        r.name:SetText(string.format("%sat %d|r   %s%s|r%s   tool for the next step|r", GOLD2, st.a, COL[col or "trivial"] or "", st.row.n or "?", GREY2))
      else
        r.name:SetText(string.format("%s%d - %d|r   %s%s|r", GOLD2, st.a, st.b, COL[col or "trivial"] or "", st.row.n or "?"))
      end
      local tt = SU.toolText(st.tools)
      if tt then r.l3:SetText(tt .. GREY2 .. "  ·  |r" .. (r.l3:GetText() or "")) end
      local pc, pwhere = patternCost(st.row)
      r.l2:SetText(string.format("%d craft%s%s  ·  %s  ·  %s%s", st.crafts, st.crafts == 1 and "" or "s",
        st.tool and ", to keep" or (st.extra > 0 and (" (" .. st.expected .. " expected, +" .. st.extra .. " for misses)") or " expected"),
        st.each > 0 and ((st.spend and st.spend < st.each * st.crafts - 0.5)
          and (GOLD2 .. NS.money(math.floor(st.spend + 0.5)) .. "|r for the step (" .. NS.money(math.floor(st.each + 0.5)) .. " each; you have the rest)")
          or (GOLD2 .. NS.money(math.floor(st.each * st.crafts + 0.5)) .. "|r for the step (" .. NS.money(math.floor(st.each + 0.5)) .. " each)")) or "no price",
        st.row.k and (GREEN2 .. "Known|r") or ((pwhere == "ah") and "Pattern from the auction house" or PROF.learnText(st.row)),
        (not st.row.k and pc > 0) and ("  ·  pattern " .. NS.money(pc)) or "")
        .. ((not st.row.k and PROF.trainers and PROF.trainers.price(prof, st.row)) and ("  ·  training " .. NS.money(PROF.trainers.price(prof, st.row))) or ""))
      r.st:SetText(tostring(st.crafts))
      local can = PROF.canMake(st.row)
      r.st2:SetText(can and (((can >= st.crafts) and GREEN2 or GREY2) .. "can make " .. can .. "|r") or "")
      SU.stepControls(o, r, prof, st.row, st.out, false, st.need)
      yy = yy + 49
    end
    while train[ti] do trainRow(train[ti]); ti = ti + 1 end
    if plan.gap then
      i = i + 1
      o.noteRow(i, RED2 .. string.format("No recipe the route can use gives a point at skill %d. Turn on more pattern sources above, or let a recipe back in below.", plan.gap) .. "|r", yy, 34)
      yy = yy + 37
    end
    -- (2.20.0) Left out: the recipes you took out of the route, each with a button to bring it back
    local outList = SU.outList(prof)
    if #outList > 0 then
      i = i + 1
      local h3 = o.noteRow(i, GOLD2 .. "Left out|r" .. GREY2 .. "   never used in a route for " .. prof .. "  ·  + or right-click brings one back|r", yy, 26)
      h3.bg:SetAlpha(0)
      yy = yy + 28
      for _, rw in ipairs(outList) do
        i = i + 1
        local r = o.recipeRow(i, prof, rw, yy)
        r.st:SetText(RED2 .. "Left out|r")
        r.st2:SetText("")
        SU.stepControls(o, r, prof, rw, true, true)
        yy = yy + 49
      end
    end
    -- (2.24.0) Can't learn yet: recipes your choices let in that need a reputation, a specialization, the camp's
    -- Merchant's Favor vendor or a campsite station you don't have, by kind, each kind with Include anyway
    local blocked, nBlocked = SU.blockedList(prof, from, to)
    if nBlocked > 0 then
      i = i + 1
      local h4 = o.noteRow(i, GOLD2 .. "Can't learn yet|r" .. GREY2 .. "   recipes in this range the route leaves out  ·  hover one for why|r", yy, 26)
      h4.bg:SetAlpha(0)
      yy = yy + 28
      for _, kind in ipairs(SU.NEEDS) do
        local l = blocked[kind]
        if l then
          local inc = SU.included(prof, kind)
          i = i + 1
          local kr = o.row(i)
          kr:SetPoint("TOPLEFT", 0, -yy); kr:SetHeight(46)
          kr.icon:SetItem(SU.NEEDICON[kind], nil)
          kr.name:SetText(GOLD2 .. SU.NEEDNAME[kind] .. "|r" .. GREY2 .. "   " .. #l .. " recipe" .. (#l == 1 and "" or "s") .. "|r")
          kr.l2:SetText(SU.NEEDWHY[kind])
          kr.l3:SetText(inc and (GREEN2 .. "Included anyway for " .. prof .. ": the next Recalculate may use them.|r")
            or (GREY2 .. "Left out of " .. prof .. " routes. Include anyway lets the next Recalculate use them.|r"))
          kr.l3:SetPoint("RIGHT", -110, 0)
          kr.st:SetText(inc and (GREEN2 .. "Included|r") or (ORANGE2 .. "Left out|r"))
          kr.sw:SetWidth(100)
          kr.sw:SetLabel(inc and "Leave out" or "Include anyway")
          local k2 = kind
          kr.sw:SetScript("OnClick", function() SU.include(prof, k2, not inc); o.draw() end)
          kr.sw:Show()
          kr.tip = function(self)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(SU.NEEDNAME[k2], 1, 0.83, 0.35)
            GameTooltip:AddLine(SU.NEEDWHY[k2], 0.85, 0.85, 0.85, true)
            GameTooltip:AddLine(inc and "You include these anyway for " .. prof .. ". Leave out takes them out of the next route."
              or "Include anyway lets the next route use them, for " .. prof .. " only. The route stays as it is until you press Recalculate.", 0.6, 0.6, 0.6, true)
            GameTooltip:Show()
          end
          kr:Show()
          yy = yy + 49
          for j, e in ipairs(l) do
            if j > SU.NEEDSHOW then
              i = i + 1
              o.noteRow(i, GREY2 .. "and " .. (#l - SU.NEEDSHOW) .. " more: every recipe's hover in All recipes says what it needs.|r", yy, 26)
              yy = yy + 29
              break
            end
            i = i + 1
            local r = o.recipeRow(i, prof, e.row, yy)
            r.st:SetText(inc and (GREEN2 .. "Included|r") or (ORANGE2 .. "Can't learn yet|r"))
            r.st2:SetText("")
            r.l3:SetText((inc and GREY2 or ORANGE2) .. e.text .. "|r")
            SU.needTip(r, prof, e.row)
            yy = yy + 49
          end
        end
      end
    end
    if #plan.mats > 0 then
      -- (2.22.0) the shopping list: one click sends what the route still needs from the auction house to a search
      local shop = SU.shopList(plan)
      i = i + 1
      local sr = o.row(i)
      sr:SetPoint("TOPLEFT", 0, -yy); sr:SetHeight(46)
      sr.icon:SetItem("Interface\\Icons\\INV_Misc_Coin_02", nil)
      sr.name:SetText(GOLD2 .. "Shopping list|r" .. GREY2 .. "   what the route still needs from the auction house|r")
      local nS = #shop.names
      -- (3.19.0) with Leon's Loot Goblin loaded, the list goes to its Shopping lists (by item, so unnamed ones go too)
      local gob = NS.goblinCanShop and NS.goblinCanShop()
      local skip = {}
      if #shop.vendor > 0 then table.insert(skip, #shop.vendor .. " cheaper from a vendor") end
      if shop.covered > 0 then table.insert(skip, shop.covered .. " your bags and bank cover") end
      if shop.unnamed > 0 and not gob then table.insert(skip, shop.unnamed .. " with no name yet (hover it in Materials once)") end
      if nS > 0 or (gob and #shop.ids > 0) then
        local shown = {}
        for k = 1, math.min(4, nS) do shown[k] = shop.names[k] end
        local nAll = gob and #shop.ids or nS
        sr.l2:SetText(nAll .. " material" .. (nAll == 1 and "" or "s") .. " to buy: " .. table.concat(shown, ", ") .. (nAll > #shown and (" and " .. (nAll - #shown) .. " more") or ""))
        sr.l3:SetText(GREY2 .. (#skip > 0 and ("Left out: " .. table.concat(skip, ", ") .. ".")
          or (gob and "Click To list: it goes to Leon's Loot Goblin's Shopping lists." or "Click Search with the auction house open.")) .. "|r")
        sr.l3:SetPoint("RIGHT", -76, 0)
        sr.st:SetText(shop.cost > 0 and (GOLD2 .. NS.money(shop.cost) .. "|r") or "")
        sr.st2:SetText(shop.cost > 0 and "to buy" or "")
        local function search()
          local ok, msg = SU.shopSearch(o.plan)
          if NS.say then pcall(NS.say, msg) end
          return ok
        end
        sr.sw:SetLabel(gob and "To list" or "Search")
        sr.sw:SetScript("OnClick", search)
        sr.sw:Show()
        sr:SetScript("OnClick", search)
        sr.tip = function(self)
          GameTooltip:SetOwner(self, "ANCHOR_LEFT")
          GameTooltip:SetText("Shopping list", 1, 0.83, 0.35)
          GameTooltip:AddLine(gob and "Click, or press To list: every material below goes to Leon's Loot Goblin as the shopping list \"" .. SU.listName(plan) .. "\", and Loot Goblin opens on it. Sending it again replaces that list."
            or "Click, or press Search, with the auction house open: it searches for every material below.", 0.85, 0.85, 0.85, true)
          for _, it in ipairs(shop.items) do
            GameTooltip:AddDoubleLine(it.buy .. "  " .. it.n, it.each > 0 and (NS.money(it.buy * it.each) .. ((it.how == "ah") and "" or " (not scanned)")) or "no price",
              1, 1, 1, 0.85, 0.85, 0.85)
          end
          if #shop.vendor > 0 then
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine("From a vendor (cheaper there, not searched):", 0.6, 0.6, 0.6, true)
            for _, it in ipairs(shop.vendor) do
              GameTooltip:AddDoubleLine(it.buy .. "  " .. it.n, NS.money(it.buy * it.each), 0.75, 0.75, 0.75, 0.6, 0.6, 0.6)
            end
          end
          GameTooltip:AddLine(" ")
          GameTooltip:AddLine("It follows this route as planned: its crafts" .. (plan.buffer and " with the extra crafts for misses" or "") ..
            (c.own and ", what your bags and bank have" or "") .. " and each buy or craft choice.", 0.6, 0.6, 0.6, true)
          GameTooltip:Show()
        end
      else
        sr.l2:SetText(GREEN2 .. "Nothing to buy at the auction house.|r" .. (#skip > 0 and (GREY2 .. "  Left out: " .. table.concat(skip, ", ") .. ".|r") or ""))
      end
      sr:Show()
      yy = yy + 49
      i = i + 1
      local h2 = o.noteRow(i, GOLD2 .. "Materials|r" .. GREY2 .. "   have / need  ·  cost of what's left to get"
        .. ((plan.choices > 0) and ("  ·  " .. plan.choices .. " to buy or craft" .. (plan.save > 0 and (", crafting saves " .. NS.money(plan.save)) or "")) or "") .. "|r", yy, 26)
      h2.bg:SetAlpha(0)
      yy = yy + 28
      for _, m in ipairs(plan.mats) do
        i = i + 1
        local r = o.row(i)
        local u = m.u
        local choice = u.maker and m.how ~= "none"
        local n, q = PROF.matName(m.id)
        r.icon:SetItem(NS.kit.iconOf(m.id), q)
        r.name:SetText(NS.kit.qhex(q or 1) .. n .. "|r")
        local how = m.src or ({vendor = "vendor", ah = "auction house", sell = "vendor sell price"})[m.how] or "no price"
        local where = {}
        if m.bags > 0 then table.insert(where, m.bags .. " in bags") end
        if m.bank > 0 then table.insert(where, m.bank .. " in bank") end
        if m.made > 0 then table.insert(where, math.floor(m.made + 0.5) .. " made on the way") end
        local price
        if u.mode == "craft" and u.maker then
          price = GREEN2 .. "crafted|r for " .. NS.money(u.craft) .. " each (" .. u.maker.prof .. ")"
        else
          price = m.each > 0 and (NS.money(m.each) .. " each (" .. how .. ")") or "no price"
        end
        local extra = (#where > 0 and ("  ·  " .. GREEN2 .. table.concat(where, ", ") .. "|r") or "")
        if not m.direct and m.via then extra = extra .. "  ·  for " .. (PROF.matName(m.via)) end
        r.l2:SetText(price .. extra)
        -- (2.19.0) buy or craft: both prices, what the cheaper one saves, and a button to switch
        local h = 34
        if choice then
          local rg, parts = PROF.reagents(u.maker.row), {}
          local mk = PROF.made(u.maker.row)
          for j = 1, #rg, 2 do table.insert(parts, (rg[j + 1] or 1) .. " " .. (PROF.matName(rg[j]))) end
          local diff = math.abs(u.buy - u.craft)
          local verdict = (diff < 0.5) and "the same either way"
            or ((u.craft < u.buy) and (GREEN2 .. "crafting saves " .. NS.money(diff) .. " each|r") or (GOLD2 .. "buying saves " .. NS.money(diff) .. " each|r"))
          r.l3:SetText(string.format("Buy %s  ·  craft %s from %s%s  ·  %s", NS.money(u.buy), NS.money(u.craft), table.concat(parts, ", "),
            mk ~= 1 and (" (makes " .. mk .. ")") or "", verdict))
          r.l3:SetPoint("RIGHT", -76, 0)
          r.sw:SetLabel(u.mode == "craft" and "Buy it" or "Craft it")
          local want = (u.mode == "craft") and "buy" or "craft"
          local id, cheaper = m.id, u.cheaper
          r.sw:SetScript("OnClick", function() SU.setMake(id, want, cheaper); o.draw() end)
          r.sw:Show()
          h = 46
        elseif u.other then
          r.l3:SetText(string.format("%s makes it for %s each (you don't have %s)", u.other.prof, NS.money(u.otherEach), u.other.prof))
          h = 46
        end
        r:SetPoint("TOPLEFT", 0, -yy); r:SetHeight(h)
        r.st:SetText(((m.have >= m.need) and GREEN2 or "") .. m.have .. " / " .. m.need .. "|r")
        if m.buy > 0 and m.each > 0 then r.st2:SetText(NS.money(m.buy * m.each))
        elseif m.craft > 0 then r.st2:SetText(GREEN2 .. "craft " .. m.craft .. "|r") end
        r.tip = function(self) NS.kit.showItemTip(self, m.id) end
        r:SetScript("OnClick", function() o.linkIt(m.id) end)
        r:Show()
        yy = yy + h + 3
      end
    end
    o.used = i
    return yy
  end

  PROF.addTab("skillup", "Skill-Up Helper", {draw = draw, hide = hideAll, after = "fav", short = "Skill-Up"})
end

-- ================================================================ Skill-Up guide (2.17.0)
-- Leon's Academy: the Skill-Up guide window, opened from the Skill-Up Helper's route (Open guide) or with /lab skillup
-- and a key binding. It keeps the route you started with (DB.skillGuide: the profession, the target and each step's
-- recipe and skill range) and walks you through it: the step you're on with Craft and Craft all, what to buy (auction
-- house, vendors, patterns, training), the materials still needed and every step. Lines tick off and counts shrink as
-- you craft: crafts left come from your skill now (each point's chance, as the route works it out), materials from
-- your bags and bank. Craft all asks for the step's crafts left (no more than you can make) and stops the queue when
-- your skill reaches the end of the step. Recalculate makes a fresh route from your skill.
do
  local PROF = NS.prof
  local SU = PROF.skillup
  local GREEN2, GOLD2, GREY2, RED2 = "|cff4fe0a0", "|cffffd35a", "|cffaaaaaa", "|cffff6b7f"
  local COL = {optimal = "|cffff8040", medium = "|cffffff00", easy = "|cff40c040", trivial = "|cff808080"}
  local G = {W = 420, H = 600, ROWH = 20}
  SU.guide = G
  NS.skillGuide = G

  -- the guide you started, per character: {prof, to, steps = {{k = recipe key, a, b}}, made = {[key] = crafts}}
  function G.store()
    local DB = NS.DB and NS.DB()
    if not DB then G.tmp = G.tmp or {}; return G.tmp end
    DB.skillGuide = DB.skillGuide or {}
    return DB.skillGuide
  end
  local function skillOf(prof)
    local s = PROF.skill(prof)
    return (s and s.r) or 1, s
  end

  -- start a guide for a profession: the Skill-Up Helper's route from your skill to its target. false and why when
  -- there's nothing to walk through.
  function G.start(prof)
    if not prof then return false, "pick a profession first" end
    local from, to = SU.span(prof)
    if from >= to then return false, "you're at your target already: pick a higher one" end
    local plan = SU.keptPlan(prof, from, to) -- (2.20.0) the Skill-Up Helper's kept route, not a fresh one
    if #plan.steps == 0 then return false, "no recipe you picked gives a point at skill " .. tostring(plan.gap or from) end
    local g = G.store()
    for k in pairs(g) do if k ~= "pos" and k ~= "open" then g[k] = nil end end
    g.prof, g.from, g.to, g.gap, g.steps, g.made, g.learn = prof, from, to, plan.gap, {}, {}, {}
    g.keptId = plan.kept and plan.kept.id
    local seen = {}
    for _, st in ipairs(plan.steps) do
      -- (2.23.0) tool = a one-craft step for that tool; tl = the tools the step needs
      local tl
      for _, t in ipairs(st.tools or {}) do tl = tl or {}; table.insert(tl, t.id) end
      table.insert(g.steps, {k = st.row.key, a = st.a, b = st.b, tool = st.tool, tl = tl})
      if not st.row.k and not seen[st.row.key] then seen[st.row.key] = true; table.insert(g.learn, st.row.key) end
    end
    G.run, G.stopped = nil, nil
    return true
  end
  -- Recalculate: a fresh route for the same profession and target, from your skill now (crafts made are kept).
  -- (2.20.0) It's the Skill-Up Helper's Recalculate too: the new route is kept there, without recipes you left out.
  function G.recalc()
    local g = G.store()
    if not g.prof then return false, "no guide yet" end
    local made = g.made or {}
    local keepTo = SU.cfg().targets[g.prof]
    SU.cfg().targets[g.prof] = g.to
    local from, to = SU.span(g.prof)
    if SU.recalc and from < to then SU.recalc(g.prof, from, to) end
    local ok, why = G.start(g.prof)
    SU.cfg().targets[g.prof] = keepTo
    if ok then G.store().made = made end
    return ok, why
  end
  -- (2.20.0) follow the Skill-Up Helper: when its kept route for this guide's profession and target is newer than
  -- the one the guide walks (a Recalculate there), take it, keeping crafts made. true when the guide changed.
  function G.follow(prof)
    local g = G.store()
    if not (g.prof and g.prof == prof) then return false end
    local k = SU.cfg().kept and SU.cfg().kept[prof]
    if type(k) ~= "table" or k.id == g.keptId or k.to ~= g.to then return false end
    local made = g.made or {}
    local keepTo = SU.cfg().targets[prof]
    SU.cfg().targets[prof] = g.to
    local ok = G.start(prof)
    SU.cfg().targets[prof] = keepTo
    if ok then G.store().made = made end
    if ok and G.frame and G.frame:IsShown() then pcall(G.draw) end
    return ok and true or false
  end

  -- crafts left in a step at skill k: one point each, at its chance (a step you haven't reached counts in full).
  -- (2.18.0) returns the crafts to plan (with the safety buffer when it's on) and the expected count.
  function G.left(row, a, b, k)
    if not row or k >= b then return 0, 0 end
    local ps = {}
    for x = math.max(k, a), b - 1 do table.insert(ps, SU.chance(row, x)) end
    return SU.stepCrafts(ps)
  end

  -- where the guide stands now: steps (done, current, crafts left), materials still needed, what to buy, training
  function G.state()
    local g = G.store()
    if not (g.prof and g.steps) then return nil end
    local prof = g.prof
    local skill, s = skillOf(prof)
    local byKey = {}
    for _, rw in ipairs(PROF.recipes(prof)) do byKey[rw.key] = rw end
    local st = {prof = prof, skill = skill, s = s, from = g.from or skill, to = g.to, gap = g.gap, steps = {}, crafts = 0, done = 0, expected = 0}
    local need, order, madeLeft = {}, {}, {}
    local function add(id, n)
      if not need[id] then need[id] = 0; table.insert(order, id) end
      need[id] = need[id] + n
    end
    -- (2.23.0) the tools still to get: one you don't have that a step left needs and no tool step left makes
    local toolLeft = {}
    for i, x in ipairs(g.steps) do
      local row = byKey[x.k]
      local e = {i = i, key = x.k, a = x.a, b = x.b, row = row, made = (g.made or {})[x.k] or 0, tool = x.tool}
      if x.tool then
        -- a tool step: done once you have the tool (or you're past the step that needed it)
        local nx = g.steps[i + 1]
        e.done = PROF.have(x.tool) > 0 or skill >= ((nx and nx.b) or x.b)
        e.left, e.exp = e.done and 0 or 1, e.done and 0 or 1
        if not e.done then toolLeft[x.tool] = "craft" end
      else
        e.left, e.exp = G.left(row, x.a, x.b, skill)
        e.done = skill >= x.b
      end
      e.tools = {}
      for _, t in ipairs(x.tl or (row and PROF.tools(row)) or {}) do
        local has = PROF.have(t) > 0
        table.insert(e.tools, {id = t, ok = has})
        if not e.done and not has and not toolLeft[t] then toolLeft[t] = "buy" end
      end
      if e.done then st.done = st.done + 1 elseif not st.cur then st.cur = e end
      st.crafts = st.crafts + e.left
      st.expected = st.expected + e.exp
      if row and e.left > 0 then
        local rg = PROF.reagents(row)
        for j = 1, #rg, 2 do add(rg[j], e.left * (rg[j + 1] or 1)) end
        -- what this step makes is there for later steps (a bolt, a bar)
        if row.i then madeLeft[row.i] = (madeLeft[row.i] or 0) + e.left * PROF.made(row) end
      end
      table.insert(st.steps, e)
    end
    for t, how in pairs(toolLeft) do if how == "buy" then add(t, 1) end end
    st.finished = skill >= (g.to or 0) or (not st.cur)
    -- materials: have (bags and bank) against what the steps left need. (2.23.0) An in-between material the Skill-Up
    -- Helper crafts (its buy-or-craft choice) is crafted here too: what's short of it is made from its own reagents,
    -- which join the list, and isn't on the buy list. What the steps left make themselves counts as yours.
    local ctx = SU.ctx(prof)
    local expanded = {}
    for _ = 1, SU.DEPTH + 2 do
      local changed = false
      for _, id in ipairs(order) do
        local u = SU.unit(ctx, id)
        if u.mode == "craft" and u.maker then
          local mk = math.max(0.01, PROF.made(u.maker.row))
          local bags, bank = PROF.haveSplit(id)
          local short = math.max(0, need[id] - bags - bank - (madeLeft[id] or 0))
          local cc = math.ceil(short / mk - 1e-9)
          local done = expanded[id] or 0
          if cc > done then
            local rg = PROF.reagents(u.maker.row)
            for j = 1, #rg, 2 do add(rg[j], (cc - done) * (rg[j + 1] or 1)) end
            expanded[id], changed = cc, true
          end
        end
      end
      if not changed then break end
    end
    st.mats, st.buy = {}, {ah = {}, vendor = {}, none = {}}
    for _, id in ipairs(order) do
      local bags, bank = PROF.haveSplit(id)
      local p, how = SU.price(id)
      local m = {id = id, need = math.ceil(need[id] - 1e-9), bags = bags, bank = bank, have = bags + bank, each = p, how = how,
        made = madeLeft[id] or 0, craft = expanded[id], tool = toolLeft[id] ~= nil}
      m.short = math.max(0, m.need - m.have - m.made)
      m.ok = m.short == 0
      table.insert(st.mats, m)
      if not (m.craft and m.craft > 0) then
        local where = (how == "vendor") and "vendor" or ((how == "ah" or how == "sell") and "ah" or "none")
        table.insert(st.buy[where], m)
      end
    end
    table.sort(st.mats, function(a, b) if a.ok ~= b.ok then return not a.ok end return a.id < b.id end)
    -- recipes to learn on the way (patterns to buy, trainer recipes): the ones you didn't know when the guide
    -- started, in route order, ticked once you know them
    st.learn = {}
    for _, key in ipairs(g.learn or {}) do
      local row = byKey[key]
      if row then
        local l = row.r and row.r.l or {}
        local how, cost = "other", nil
        if l[1] == "trainer" then how, cost = "trainer", PROF.trainers and PROF.trainers.price(prof, row)
        elseif l[1] == "vendor" then how, cost = "vendor", tonumber(l[3])
        else
          local pc, where = SU.patternCost(row)
          if where == "ah" then how, cost = "ah", pc end
        end
        table.insert(st.learn, {row = row, how = how, cost = cost, ok = row.k ~= nil})
      end
    end
    -- ranks to train: ticked once your cap is past them
    st.train = {}
    local max = (s and s.m and s.m > 0) and s.m or 75
    for _, t in ipairs(SU.TRAIN) do
      if t[1] < (g.to or 0) and t[1] >= (g.from or 1) then
        local rp = PROF.trainers and PROF.trainers.rankPrice(prof, t[4])
        table.insert(st.train, {t = t, ok = max > t[1], cost = rp})
      end
    end
    return st
  end

  -- ---------------------------------------------------------------- the profession window and crafting
  local function pass(ok, ...) if ok then return ... end return nil end
  local function call(f, ...) if type(f) ~= "function" then return nil end return pass(pcall(f, ...)) end
  -- which profession the open window is (the game's, or the classic ones), or nil
  function G.windowProf()
    if not PROF.windowOpen() then return nil end
    local T = C_TradeSkillUI
    if T and T.GetBaseProfessionInfo then
      local info = call(T.GetBaseProfessionInfo)
      if type(info) == "table" then
        local p = PROF.profFor(info.professionName, info.professionID) or PROF.profFor(info.parentProfessionName, info.parentProfessionID)
        if p then return p end
      end
    end
    local n = call(_G.GetTradeSkillLine)
    if n and PROF.profFor(n) then return PROF.profFor(n) end
    n = call(_G.GetCraftDisplaySkillLine)
    if n and PROF.profFor(n) then return PROF.profFor(n) end
    return nil
  end
  -- where the open window lists a recipe: {kind = "modern" | "trade" | "craft", id or i, avail = how many you can make}
  function G.find(row)
    if not row then return nil end
    local sp = (row.r and row.r.sp) or (row.k and row.k.s)
    local T = C_TradeSkillUI
    if T and T.GetAllRecipeIDs and T.GetRecipeInfo and T.CraftRecipe then
      local ids = call(T.GetAllRecipeIDs)
      for _, rid in ipairs(type(ids) == "table" and ids or {}) do
        local info = call(T.GetRecipeInfo, rid)
        if type(info) == "table" and info.learned then
          local hit = (sp and rid == sp) or (info.name and row.n and info.name == row.n)
          if not hit and row.i and T.GetRecipeSchematic then
            local sc = call(T.GetRecipeSchematic, rid, false)
            hit = type(sc) == "table" and sc.outputItemID == row.i
          end
          if hit then return {kind = "modern", id = rid, avail = tonumber(info.numAvailable)} end
        end
      end
    end
    if type(_G.GetNumTradeSkills) == "function" and type(_G.GetTradeSkillInfo) == "function" and type(_G.DoTradeSkill) == "function" then
      for i = 1, tonumber(call(_G.GetNumTradeSkills)) or 0 do
        local name, kind, avail = call(_G.GetTradeSkillInfo, i)
        if name and kind ~= "header" and kind ~= "subheader" and name == row.n then return {kind = "trade", i = i, avail = tonumber(avail)} end
      end
    end
    if type(_G.GetNumCrafts) == "function" and type(_G.GetCraftInfo) == "function" and type(_G.DoCraft) == "function" then
      for i = 1, tonumber(call(_G.GetNumCrafts)) or 0 do
        local name, _, kind, avail = call(_G.GetCraftInfo, i)
        if name and kind ~= "header" and name == row.n then return {kind = "craft", i = i, avail = tonumber(avail)} end
      end
    end
    return nil
  end
  -- can you craft the step you're on now? true, or false and why (in words for the window)
  function G.ready(st)
    st = st or G.state()
    if not st then return false, "Start a guide from the Skill-Up Helper." end
    local cur = st.cur
    if st.finished or not cur then return false, "Done: you reached " .. tostring(st.to) .. "." end
    if not cur.row then return false, "This step's recipe isn't in the data any more: press Recalculate." end
    if not cur.row.k then return false, "Learn " .. (cur.row.n or "this recipe") .. " first (" .. PROF.learnText(cur.row) .. ")." end
    -- (2.23.0) a tool the step needs and you don't have (the game won't craft without it in your bags)
    for _, t in ipairs(cur.tools or {}) do
      if not t.ok then return false, (cur.row.n or "This recipe") .. " needs " .. PROF.matName(t.id) .. " in your bags: it's on the Buy list or a step before this one." end
    end
    local wp = G.windowProf()
    if wp ~= st.prof then return false, "Open your " .. st.prof .. " window to craft." end
    local w = G.find(cur.row)
    if not w then return false, "Your " .. st.prof .. " window doesn't list " .. (cur.row.n or "this recipe") .. ": clear its search or filters." end
    if w.avail and w.avail <= 0 then return false, "Not enough materials for " .. (cur.row.n or "this recipe") .. " in your bags." end
    return true, w
  end
  -- Craft (n = 1) or Craft all (n = nil: the step's crafts left, no more than you can make). The queue stops when your
  -- skill reaches the end of the step (G.update).
  function G.craft(n)
    local st = G.state()
    local ok, w = G.ready(st)
    if not ok then return false, w end
    local cur = st.cur
    local want = n or cur.left
    if w.avail then want = math.min(want, w.avail) end
    want = math.max(1, want)
    local done, spell
    if w.kind == "modern" then done = pcall(C_TradeSkillUI.CraftRecipe, w.id, want); spell = w.id
    elseif w.kind == "trade" then
      if type(_G.SelectTradeSkill) == "function" then pcall(_G.SelectTradeSkill, w.i) end
      done = pcall(_G.DoTradeSkill, w.i, want)
    else
      want = 1 -- the classic Craft window makes one at a time
      done = pcall(_G.DoCraft, w.i)
    end
    if not done then return false, "The game didn't take the craft." end
    G.spell = spell or (cur.row.r and cur.row.r.sp) or (cur.row.k and cur.row.k.s)
    -- a tool step has no skill range to stop at: it ends once you have the tool
    G.run, G.stopped = {key = cur.key, b = cur.tool and math.huge or cur.b, n = want, prof = st.prof}, nil
    return true, want
  end
  -- stop the game's craft queue (Craft all) when a step ends
  function G.stopQueue()
    local T = C_TradeSkillUI
    if T and T.StopRecipeRepeat then pcall(T.StopRecipeRepeat) end
    if type(_G.StopTradeSkillRepeat) == "function" then pcall(_G.StopTradeSkillRepeat) end
  end
  -- after a skill-up or a bag change: end Craft all at the end of its step, then redraw
  function G.update()
    local run = G.run
    if run then
      local skill = skillOf(run.prof)
      if skill >= run.b then G.stopQueue(); G.run = nil; G.stopped = run.b end
    end
    if G.frame and G.frame:IsShown() then G.draw() end
  end
  -- a craft finished: count it on the step it was for
  function G.counted(spellID)
    local g = G.store()
    local st = g.prof and G.state()
    local cur = st and st.cur
    if not (cur and cur.row) then return false end
    local sp = (cur.row.r and cur.row.r.sp) or (cur.row.k and cur.row.k.s)
    if spellID and (spellID == sp or spellID == G.spell) then
      g.made = g.made or {}
      g.made[cur.key] = (g.made[cur.key] or 0) + 1
      return true
    end
    return false
  end

  -- ---------------------------------------------------------------- the window
  local function fs(K, parent, size, col, font)
    return K.text(parent, size, col, "", font)
  end
  local function iconFor(K, row)
    if not row then return 134400 end
    if row.i then return K.iconOf(row.i) end
    local sp = (row.r and row.r.sp) or (row.k and row.k.s)
    if sp and GetSpellTexture then local ok, t = pcall(GetSpellTexture, sp); if ok and t then return t end end
    if row.r and row.r.ri then return K.iconOf(row.r.ri) end
    return "Interface\\Icons\\Trade_Engraving"
  end
  -- a spell that opens a profession's window (Mining's is Smelting)
  local OPEN = {Mining = "Smelting"}
  function G.build()
    if G.frame then return G.frame end
    local K = NS.kit
    local C = K.C
    local W, H = G.W, G.H
    local f = CreateFrame("Frame", "LeonsAcademySkillUpGuide", UIParent)
    f:SetSize(W, H); f:SetFrameStrata("HIGH"); f:EnableMouse(true); f:SetMovable(true); f:SetClampedToScreen(true)
    local pos = G.store().pos
    if pos and pos[1] then f:SetPoint(pos[1], UIParent, pos[1], pos[2] or 0, pos[3] or 0) else f:SetPoint("RIGHT", UIParent, "RIGHT", -80, 40) end
    f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
      self:StopMovingOrSizing()
      local p, _, _, x, y = self:GetPoint(1)
      G.store().pos = {p, x, y}
    end)
    if UISpecialFrames then table.insert(UISpecialFrames, "LeonsAcademySkillUpGuide") end
    local bg = K.tex(f, "BACKGROUND", C.bg); bg:SetAllPoints()
    K.border(f, C.line, 0.7)
    f.title = fs(K, f, 20, C.text, K.TITLEFONT); f.title:SetPoint("TOPLEFT", 14, -10); f.title:SetText("Skill-Up guide")
    f.sub = fs(K, f, 11, C.mute); f.sub:SetPoint("TOPLEFT", 15, -36); f.sub:SetWidth(W - 60)
    local x = K.button(f, "x", 22, 22); x:SetPoint("TOPRIGHT", -8, -8)
    x:SetScript("OnClick", function() f:Hide() end)
    f.x = x
    -- progress from where the guide started to the target
    f.bar = K.bar(f, W - 28, 16); f.bar:SetPoint("TOPLEFT", 14, -56)
    f.barT = K.text(f.bar, 10, C.text, "OUTLINE"); f.barT:SetPoint("CENTER")
    -- the step you're on: icon, recipe, range, crafts left, and the buttons
    local cur = K.card(f, W - 28, 104, C.card2 or C.card); cur:SetPoint("TOPLEFT", 14, -80)
    f.cur = cur
    cur.label = K.label(cur, "Now"); cur.label:SetPoint("TOPLEFT", 10, -8)
    cur.icon = K.itemIcon(cur, 36); cur.icon:SetPoint("TOPLEFT", 10, -24)
    cur.name = fs(K, cur, 13, C.text); cur.name:SetPoint("TOPLEFT", 54, -24); cur.name:SetWidth(W - 92)
    cur.l2 = fs(K, cur, 11, C.mute); cur.l2:SetPoint("TOPLEFT", 54, -42); cur.l2:SetWidth(W - 92)
    cur.why = fs(K, cur, 10, C.mute); cur.why:SetPoint("BOTTOMLEFT", 10, 38); cur.why:SetWidth(W - 48)
    cur.craft = K.button(cur, "Craft", 80, 24, true); cur.craft:SetPoint("BOTTOMLEFT", 10, 8)
    cur.all = K.button(cur, "Craft all", 120, 24); cur.all:SetPoint("LEFT", cur.craft, "RIGHT", 6, 0)
    cur.craft:SetScript("OnClick", function() local ok, why = G.craft(1); G.note = (not ok) and why or nil; G.draw() end)
    cur.all:SetScript("OnClick", function() local ok, why = G.craft(nil); G.note = (not ok) and why or nil; G.draw() end)
    -- a secure button that casts the profession's spell, so the window opens (set only out of combat)
    local open = CreateFrame("Button", "LeonsAcademySkillUpGuideOpen", cur, "SecureActionButtonTemplate")
    open:SetSize(150, 24); open:SetPoint("BOTTOMRIGHT", -10, 8)
    if open.RegisterForClicks then open:RegisterForClicks("AnyUp", "AnyDown") end
    open.bg = K.tex(open, "BACKGROUND", C.card); open.bg:SetAllPoints()
    K.border(open, C.line, 0.45)
    open.t = fs(K, open, 12, C.text); open.t:SetPoint("CENTER")
    cur.open = open
    -- the lists: Buy, Materials and Steps
    local sc, body = K.scroller(f, W - 28, H - 236)
    sc:SetPoint("TOPLEFT", 14, -192)
    f.sc, f.body = sc, body
    f.rows = {}
    -- footer: Recalculate and Close
    local rc = K.button(f, "Recalculate", 110, 24); rc:SetPoint("BOTTOMLEFT", 14, 10)
    rc:SetScript("OnClick", function() PROF.readSkills(); local ok, why = G.recalc(); G.note = (not ok) and why or nil; G.draw() end)
    f.recalc = rc
    local cl = K.button(f, "Close", 90, 24); cl:SetPoint("BOTTOMRIGHT", -14, 10)
    cl:SetScript("OnClick", function() f:Hide() end)
    f.close = cl
    f.foot = fs(K, f, 10, C.mute); f.foot:SetPoint("BOTTOMLEFT", 132, 16); f.foot:SetWidth(W - 250)
    f:SetScript("OnHide", function() G.store().open = nil end)
    f:Hide()
    G.frame = f
    return f
  end
  -- one line in the lists: a tick box (or none for a header), its text and a number on the right
  local function line(i)
    local f, K = G.frame, NS.kit
    local C = K.C
    local r = f.rows[i]
    if not r then
      r = CreateFrame("Button", nil, f.body)
      r:SetSize(G.W - 40, G.ROWH)
      r.hl = K.tex(r, "HIGHLIGHT", {1, 1, 1}, 0.05); r.hl:SetAllPoints()
      r.box = CreateFrame("Frame", nil, r); r.box:SetSize(12, 12); r.box:SetPoint("LEFT", 2, 0)
      r.boxbg = K.tex(r.box, "BACKGROUND", C.card2 or C.card); r.boxbg:SetAllPoints()
      K.border(r.box, C.line, 0.6)
      r.tick = r.box:CreateTexture(nil, "OVERLAY"); r.tick:SetSize(16, 16); r.tick:SetPoint("CENTER", 1, 1)
      r.tick:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
      r.t = fs(K, r, 11, C.text); r.t:SetPoint("LEFT", 20, 0); r.t:SetPoint("RIGHT", -80, 0)
      r.v = fs(K, r, 11, C.mute); r.v:SetPoint("RIGHT", -4, 0); r.v:SetJustifyH("RIGHT")
      r:SetScript("OnEnter", function(self) if self.tip then self.tip(self) end end)
      r:SetScript("OnLeave", K.hideTip)
      f.rows[i] = r
    end
    r:ClearAllPoints()
    r.tip, r.ticked = nil, nil
    r:SetScript("OnClick", nil)
    r.t:SetPoint("LEFT", 20, 0)
    r.box:Show(); r.tick:Hide(); r.v:SetText("")
    return r
  end
  G.line = line

  local function money(v) return (v and v > 0) and NS.money(v) or nil end
  -- (2.23.0) the tools the step you're on needs: "  ·  needs Runed Silver Rod (have)"
  function G.toolLine(list)
    if not (list and #list > 0) then return "" end
    local parts = {}
    for _, t in ipairs(list) do
      table.insert(parts, PROF.matName(t.id) .. " " .. (t.ok and (GREEN2 .. "(have)|r") or (RED2 .. "(missing)|r")))
    end
    return "  ·  needs " .. table.concat(parts, ", ")
  end
  function G.draw()
    local f = G.build()
    local K = NS.kit
    local st = G.state()
    local g = G.store()
    local cur = f.cur
    local rows = {}
    local i, y = 0, 0
    local function add(txt, val, ok, opts)
      i = i + 1
      local r = line(i)
      r:SetPoint("TOPLEFT", 0, -y)
      opts = opts or {}
      if opts.head then
        r.box:Hide(); r.t:SetPoint("LEFT", 2, 0)
        r.t:SetText(GOLD2 .. txt .. "|r")
        y = y + G.ROWH + 2
      else
        r.ticked = ok and true or false
        r.tick:SetShown(r.ticked)
        r.t:SetText(ok and (GREY2 .. txt .. "|r") or txt)
        y = y + G.ROWH
      end
      r.v:SetText(val or "")
      if opts.id then
        local id = opts.id
        r.tip = function(self) K.showItemTip(self, id) end
        r:SetScript("OnClick", function()
          if not (IsShiftKeyDown and IsShiftKeyDown()) then return end
          local link
          if GetItemInfo then local ok2, _, l = pcall(GetItemInfo, id); if ok2 then link = l end end
          if ChatEdit_InsertLink then pcall(ChatEdit_InsertLink, link or ("item:" .. id)) end
        end)
      end
      r:Show()
      table.insert(rows, r)
      return r
    end
    local function gap() y = y + 6 end
    if not st then
      f.title:SetText("Skill-Up guide")
      f.sub:SetText("No guide yet: pick a profession on the Skill-Up Helper and press Open guide.")
      f.bar:Set(0); f.barT:SetText("")
      cur:Hide()
    else
      cur:Show()
      f.title:SetText("Skill-Up guide: " .. st.prof)
      local skill = st.skill
      f.sub:SetText(string.format("Skill %s%d|r, target %s%d|r  ·  %d of %d steps done  ·  %s%d|r craft%s left%s",
        GOLD2, skill, GOLD2, st.to, st.done, #st.steps, GOLD2, st.crafts, st.crafts == 1 and "" or "s",
        st.crafts > st.expected and (" (" .. st.expected .. " expected)") or ""))
      local span = math.max(1, st.to - st.from)
      f.bar:Set((skill - st.from) / span, st.finished and K.C.green or {0.85, 0.62, 0.2})
      f.barT:SetText(string.format("%d / %d", skill, st.to))
      -- the step you're on
      local e = st.cur
      if e then
        local col = e.row and SU.color(e.row, math.max(skill, e.a))
        cur.icon:SetItem(iconFor(K, e.row), e.row and e.row.i and select(2, PROF.matName(e.row.i)) or nil)
        if e.tool then
          cur.name:SetText(string.format("%sat %d|r   %s%s|r%s  tool for the next step|r", GOLD2, e.a, COL[col or "trivial"] or "", (e.row and e.row.n) or "?", GREY2))
        else
          cur.name:SetText(string.format("%s%d - %d|r   %s%s|r", GOLD2, e.a, e.b, COL[col or "trivial"] or "", (e.row and e.row.n) or "?"))
        end
        local can = e.row and PROF.canMake(e.row)
        cur.l2:SetText(string.format("%s%d|r craft%s left%s%s%s%s", GOLD2, e.left, e.left == 1 and "" or "s",
          e.left > e.exp and (" (" .. e.exp .. " expected)") or "",
          e.made > 0 and ("  ·  " .. e.made .. " made") or "",
          can and ("  ·  " .. ((can >= e.left) and GREEN2 or GREY2) .. "can make " .. can .. "|r") or "",
          G.toolLine(e.tools)))
        cur.all:SetLabel("Craft all (" .. e.left .. ")")
      else
        cur.icon:SetItem("Interface\\RaidFrame\\ReadyCheck-Ready", nil)
        cur.name:SetText(GREEN2 .. "Done: you reached " .. st.to .. "|r")
        cur.l2:SetText(GREY2 .. "Pick a higher target on the Skill-Up Helper and open a new guide.|r")
      end
      local ok, why = G.ready(st)
      cur.craft:SetShown(e ~= nil); cur.all:SetShown(e ~= nil)
      local a = ok and 1 or 0.45
      cur.craft:SetAlpha(a); cur.all:SetAlpha(a)
      local stopped = (G.stopped and e and e.a == G.stopped) and (GREEN2 .. "Craft all stopped at " .. G.stopped .. ": on to the next step.|r") or nil
      local msg = G.note or (stopped and (stopped .. ((not ok and why) and (" " .. why) or ""))) or (not ok and why)
        or (GREEN2 .. ((e and e.tool) and "Ready: Craft makes the tool the next steps need." or ("Ready: Craft makes one, Craft all makes the step's crafts left and stops at " .. (e and e.b or "") .. ".")) .. "|r")
      cur.why:SetText(msg)
      G.note = nil
      -- the window opener: only out of combat, only while the window isn't open
      local open = cur.open
      local free = not (InCombatLockdown and InCombatLockdown())
      local wantOpen = e and G.windowProf() ~= st.prof
      if free then
        if wantOpen then
          if open.SetAttribute then open:SetAttribute("type", "spell"); open:SetAttribute("spell", OPEN[st.prof] or st.prof) end
          open.t:SetText("Open " .. st.prof)
          open:Show()
        else open:Hide() end
      end
      -- Buy: the auction house, vendors, patterns and training still to get
      add("Buy", nil, nil, {head = true})
      local any = false
      local function buyRows(list, where)
        for _, m in ipairs(list) do
          if m.short > 0 or m.ok then
            local n = PROF.matName(m.id)
            if m.short > 0 then
              any = true
              add(string.format("%d %s  %s(%s%s)|r", m.short, n, GREY2, m.tool and "tool, " or "", where), money(m.each * m.short) or "no price", false, {id = m.id})
            end
          end
        end
      end
      buyRows(st.buy.ah, "auction house")
      buyRows(st.buy.vendor, "vendor")
      buyRows(st.buy.none, "no price")
      for _, l in ipairs(st.learn) do
        local how = ({trainer = "trainer", vendor = "vendor pattern", ah = "pattern, auction house", other = PROF.learnText(l.row)})[l.how] or l.how
        if not l.ok then any = true end
        add(string.format("Learn %s  %s(%s)|r", l.row.n or "?", GREY2, how), money(l.cost), l.ok)
      end
      for _, t in ipairs(st.train) do
        if not t.ok then any = true end
        add(string.format("Train %s  %s(skill %d, level %d)|r", t.t[4], GREY2, t.t[2], t.t[3]), money(t.cost), t.ok)
      end
      if not any then add("Nothing to buy: you have what the route needs.", nil, true) end
      gap()
      -- Materials: have / need for the crafts left
      add("Materials", nil, nil, {head = true})
      if #st.mats == 0 then add("No materials left to gather.", nil, true) end
      for _, m in ipairs(st.mats) do
        local n, q = PROF.matName(m.id)
        local bank = (m.bank > 0 and m.bags < m.need) and (GREY2 .. "  (" .. m.bank .. " in bank)|r") or ""
        -- (2.23.0) an in-between material the route crafts, and what the steps left make themselves
        if m.craft and m.craft > 0 and not m.ok then bank = bank .. GOLD2 .. "  craft " .. m.craft .. "|r" end
        if m.made > 0 then bank = bank .. GREY2 .. "  (" .. m.made .. " from the steps)|r" end
        add(K.qhex(q or 1) .. n .. "|r" .. bank, ((m.ok and GREEN2) or "") .. m.have .. " / " .. m.need .. "|r", m.ok, {id = m.id})
      end
      gap()
      -- Steps: each one, ticked when done, the one you're on in gold
      add("Steps", nil, nil, {head = true})
      for _, s in ipairs(st.steps) do
        local nm = (s.row and s.row.n) or "?"
        local txt = s.tool and string.format("at %d  %s (tool)", s.a, nm) or string.format("%d - %d  %s", s.a, s.b, nm)
        if s == st.cur then txt = GOLD2 .. txt .. "|r" end
        if not s.done and SU.isOut and SU.isOut(st.prof, s.key) then txt = txt .. RED2 .. "  left out|r" -- (2.20.0)
        elseif not s.done and not s.tool and s.row and SU.blocked and SU.blocked(st.prof, s.row) then
          txt = txt .. "|cffffa040  can't learn yet|r" -- (2.24.0) hover the step in the Skill-Up Helper for why
        end
        add(txt, s.done and (GREEN2 .. "done|r") or (s.left .. " craft" .. (s.left == 1 and "" or "s")), s.done)
      end
      if st.gap then add(RED2 .. "No recipe you picked gives a point at skill " .. st.gap .. ".|r", nil, false) end
    end
    for j = i + 1, #f.rows do f.rows[j]:Hide() end
    f.body:SetHeight(math.max(1, y))
    if f.sc.SetContentHeight then f.sc:SetContentHeight(y) end
    f.foot:SetText(st and "Shift-click a material to link it." or "")
    G.shownRows = rows
    return f
  end

  function G.show()
    local f = G.build()
    G.store().open = true
    f:Show()
    G.draw()
    return f
  end
  -- open (or close) the last guide; with none, open the Skill-Up Helper to start one
  function G.toggle()
    local f = G.build()
    if f:IsShown() then f:Hide(); return false end
    if not G.store().prof then
      if NS.ui and NS.ui.open then pcall(NS.ui.open, "professions") end
      local pg = NS.profPage
      if pg and pg.select then
        local mine
        for name in pairs(PROF.store().skills) do local p = PROF.info(name); if p and p.kind ~= "gather" then mine = mine or name end end
        if mine then pcall(pg.select, mine) end
        pg.tab = "skillup"; pcall(pg.draw)
      end
      NS.say("no Skill-Up guide yet: pick a profession and press Open guide on the Skill-Up Helper.")
      return false
    end
    G.show()
    return true
  end
  -- the guide's own events (its key binding, Skill-Up guide: show or hide, is in Bindings.xml and Extras.lua)

  local ev = CreateFrame("Frame")
  for _, e in ipairs({"SKILL_LINES_CHANGED", "CHAT_MSG_SKILL", "BAG_UPDATE_DELAYED", "TRADE_SKILL_SHOW", "TRADE_SKILL_CLOSE",
      "TRADE_SKILL_LIST_UPDATE", "CRAFT_SHOW", "CRAFT_CLOSE", "NEW_RECIPE_LEARNED", "LEARNED_SPELL_IN_TAB",
      "UNIT_SPELLCAST_SUCCEEDED", "PLAYER_REGEN_ENABLED", "PLAYER_LOGIN"}) do
    pcall(ev.RegisterEvent, ev, e)
  end
  G.ev = ev
  local due = false
  local function soon()
    if due then return end
    due = true
    local function go() due = false; pcall(G.update) end
    if C_Timer and C_Timer.After then C_Timer.After(0.25, go) else go() end
  end
  ev:SetScript("OnEvent", function(_, event, unit, guid, spellID)
    if event == "PLAYER_LOGIN" then
      -- open again if it was open when you logged out
      if G.store().open and G.store().prof then
        local function go() pcall(G.show) end
        if C_Timer and C_Timer.After then C_Timer.After(1, go) else go() end
      end
      return
    end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
      if unit ~= "player" or not G.store().prof then return end
      if G.counted(spellID) then soon() end
      return
    end
    if event == "SKILL_LINES_CHANGED" or event == "CHAT_MSG_SKILL" then PROF.readSkills() end
    if event == "NEW_RECIPE_LEARNED" or event == "LEARNED_SPELL_IN_TAB" then PROF.forget() end
    soon()
  end)

  -- /lab skillup opens or closes the guide
  local base = SlashCmdList.BULWARK
  SlashCmdList.BULWARK = function(msg)
    local cmd = (msg or ""):lower():match("^%s*(%S*)")
    if cmd == "skillup" or cmd == "skillguide" then G.toggle(); return end
    if base then base(msg) end
    if cmd == "help" and NS.say then NS.say("/lab skillup  open or close the Skill-Up guide; set a key for it in Key Bindings, under Leon's Academy") end
  end
end

-- ================================================================ Profit (2.9.91)
-- Leon's Academy: the Professions page's Profit tab. What each recipe that makes an item costs to craft (its reagents
-- at the cheaper of a vendor's price and your last auction house scan, or their vendor sell price with neither) against what
-- the item sells for (the auction house after its 5% cut, or a vendor, whichever pays more), best first. Prices come
-- from PROF.cost and PROF.value; reagents count at their price even when you have them (they could be sold too).
do
  local PROF = NS.prof
  local GREEN2, GOLD2, GREY2, RED2 = "|cff4fe0a0", "|cffffd35a", "|cffaaaaaa", "|cffff6b7f"
  local PF = {cap = 150}
  PROF.profitTab = PF
  local W = {}
  local function hideAll() if W.sort then W.sort:Hide() end end

  -- the rows the tab lists for a profession, after the page's search and Show: {rw, pf (profit or nil), c, v, how,
  -- margin, est}, best profit (or margin) first: fully priced ones, then estimates (a reagent with no auction house
  -- scan, counted at its vendor sell price, so the real cost is likely higher), then no price; and counts
  -- {n, priced, est, ah, gain}
  function PF.rows(o, prof, by)
    local list = o.find(prof, {filter = function(rw) return rw.i ~= nil end})
    local out, n = {}, {n = 0, priced = 0, est = 0, ah = 0, gain = 0}
    for _, rw in ipairs(list) do
      local pf, c, v, how = PROF.profit(rw)
      local e = {rw = rw, pf = pf, c = c, v = v, how = how, margin = (pf and c.all > 0) and (pf / c.all) or nil, est = pf and c.sell > 0}
      table.insert(out, e)
      n.n = n.n + 1
      if pf and e.est then n.est = n.est + 1
      elseif pf then n.priced = n.priced + 1; if pf > 0 then n.gain = n.gain + 1 end end
      if how == "ah" then n.ah = n.ah + 1 end
    end
    table.sort(out, function(a, b)
      local ga, gb = a.pf and (a.est and 2 or 1) or 3, b.pf and (b.est and 2 or 1) or 3
      if ga ~= gb then return ga < gb end
      if a.pf and b.pf then
        local ka, kb = a.pf, b.pf
        if by == "margin" then ka, kb = a.margin or -math.huge, b.margin or -math.huge end
        if ka ~= kb then return ka > kb end
      end
      if (a.rw.n or "") ~= (b.rw.n or "") then return (a.rw.n or "") < (b.rw.n or "") end
      return a.rw.key < b.rw.key
    end)
    return out, n
  end

  local function signed(v)
    if v >= 0 then return GREEN2 .. "+" .. NS.money(v) .. "|r" end
    return RED2 .. "-" .. NS.money(-v) .. "|r"
  end
  PF.signed = signed

  local function draw(o, prof)
    local K = NS.kit
    if not W.sort then
      W.sort = K.button(o.box:GetParent(), "Sort: profit", 120, 22)
      W.sort:SetPoint("TOPLEFT", 420, -98)
      W.sort:SetScript("OnClick", function() PF.by = (PF.by == "margin") and "profit" or "margin"; o.list:Top(); o.draw() end)
    end
    o.bSort:Hide()
    W.sort:Show()
    W.sort:SetLabel(PF.by == "margin" and "Sort: margin" or "Sort: profit")
    local yy, i = 0, 0
    local p = PROF.info(prof) or {}
    local rows, n = PF.rows(o, prof, PF.by)
    o.found = {}
    for _, e in ipairs(rows) do table.insert(o.found, e.rw) end
    o.profitRows = rows
    i = i + 1
    local hdr = o.noteRow(i, GOLD2 .. "Profit a craft|r", yy, 36)
    hdr.bg:SetAlpha(0)
    hdr.l2:SetText(string.format("%d of %d recipes priced  ·  %d make money  ·  %d estimated (a reagent not scanned)  ·  %d sell at your scan's price",
      n.priced, n.n, n.gain, n.est, n.ah))
    hdr.l3:SetText("Reagents at the cheaper of a vendor and your scan; the item at the auction house after its 5% cut, or a vendor, whichever pays more.")
    hdr:SetHeight(46)
    yy = yy + 49
    if n.n == 0 then
      i = i + 1
      local why = (p.kind == "gather" and (prof .. " makes nothing to sell here. All recipes lists what it brings in."))
        or ((o.q ~= "" or o.show ~= "all") and o.emptyWhy(prof, {filter = function(rw) return rw.i ~= nil end}))
        or (prof .. " has no recipes that make an item.")
      o.noteRow(i, GREY2 .. why .. "|r", yy)
      o.used = i
      return yy + 33
    end
    for k = 1, math.min(#rows, PF.cap) do
      local e = rows[k]
      i = i + 1
      local r = o.recipeRow(i, prof, e.rw, yy)
      local _, stTxt = PROF.status(prof, e.rw)
      local can = PROF.canMake(e.rw)
      local parts = {}
      table.insert(parts, e.c.n > 0 and (e.c.missing > 0 and ("Costs " .. NS.money(e.c.all) .. "+ (" .. e.c.missing .. " unpriced)") or ("Costs " .. NS.money(e.c.all))) or "Reagents not known yet")
      table.insert(parts, e.v > 0 and ("sells for " .. NS.money(e.v) .. (e.how == "ah" and " (auction house)" or " (vendor)")) or "no sell price")
      table.insert(parts, stTxt)
      if can and can > 0 and e.pf then table.insert(parts, "can make " .. can .. " now (" .. signed(e.pf * can) .. ")") end
      r.l2:SetText(table.concat(parts, "  ·  "))
      if e.pf and e.est then
        r.st:SetText(GREY2 .. "about|r " .. signed(e.pf))
        r.st2:SetText("estimate")
      elseif e.pf then
        r.st:SetText(signed(e.pf))
        r.st2:SetText(e.margin and (string.format("%d%% margin", math.floor(e.margin * 100 + 0.5))) or "")
      else
        r.st:SetText(GREY2 .. "no price|r")
        r.st2:SetText("")
      end
      yy = yy + 49
    end
    if #rows > PF.cap then
      i = i + 1
      o.noteRow(i, GREY2 .. string.format("Showing the first %d of %d. Search or change Show to narrow it.", PF.cap, #rows) .. "|r", yy)
      yy = yy + 33
    end
    if prof == "Enchanting" then
      i = i + 1
      o.noteRow(i, GREY2 .. "Enchants put on gear make no item to sell, so only what Enchanting makes (rods, oils, wands and the like) is here.|r", yy)
      yy = yy + 33
    end
    o.used = i
    return yy
  end

  PROF.addTab("profit", "Profit", {draw = draw, hide = hideAll, after = "skillup"})
end

-- ================================================================ Trainers (2.9.93)
-- Leon's Academy: the Professions page's Trainers tab. The four ranks (what each needs and where to train it), the
-- trainers you've visited and the recipes a trainer teaches. Prices come from the game: open a profession trainer's
-- window and every price it lists is saved (per character, since standing with a city changes them), with the
-- trainer's name and where they stand. The Skill-Up Helper counts those prices in its Training total. The rank
-- rules and the Artisan trainers come from tools/trainers.json (sources in docs/research/professions-trainers.md).
do
  local PROF = NS.prof
  local GREEN2, GOLD2, GREY2, RED2 = "|cff4fe0a0", "|cffffd35a", "|cffaaaaaa", "|cffff6b7f"
  local TR = {}
  PROF.trainers = TR
  local function TD() return (Bulwark_Data and Bulwark_Data.trainers) or {ranks = {}, artisan = {}, camps = {}} end
  TR.TD = TD
  local function stamp() return (NS.now and NS.now()) or (GetServerTime and GetServerTime()) or 0 end
  TR.stamp = stamp
  -- the word a rank's name uses for each profession ("Journeyman Blacksmith")
  local NOUN = {Alchemist = "Alchemy", Blacksmith = "Blacksmithing", Enchanter = "Enchanting", Engineer = "Engineering",
    Leatherworker = "Leatherworking", Tailor = "Tailoring", Cook = "Cooking", Fisherman = "Fishing", Herbalist = "Herbalism",
    Miner = "Mining", Skinner = "Skinning"}
  local RANKI = {Apprentice = 1, Journeyman = 2, Expert = 3, Artisan = 4}

  -- what's saved per character: {[prof] = {rec = {[recipe name] = {c, sk, lv, at}}, ranks = {[rank] = {c, sk, lv, at}},
  -- who = {[trainer] = {z, sz, x, y, top, n, at, fac}}}
  function TR.store()
    local S = PROF.store()
    S.train = S.train or {}
    return S.train
  end
  function TR.forProf(prof)
    local T = TR.store()
    T[prof] = T[prof] or {rec = {}, ranks = {}, who = {}}
    return T[prof]
  end
  -- a rank service's profession and rank: "Journeyman Blacksmith" -> Blacksmithing, Journeyman
  function TR.profOfRank(name)
    local rk, rest = tostring(name or ""):match("^(%a+) (.+)$")
    if not (rk and RANKI[rk]) then return nil end
    if NOUN[rest] then return NOUN[rest], rk end
    if PROF.info(rest) then return rest, rk end
    return nil, rk
  end
  local byName
  local function recipeProf(name)
    if not byName then
      byName = {}
      local R = (Bulwark_Data and Bulwark_Data.professions and Bulwark_Data.professions.recipes) or {}
      for _, p in ipairs(PROF.list()) do
        for _, r in ipairs(R[p.n] or {}) do local k = r.n:lower(); byName[k] = byName[k] or p.n end
      end
    end
    return byName[tostring(name or ""):lower()]
  end
  -- where you stand: zone, subzone, x, y (map percent)
  function TR.where()
    local z = GetRealZoneText and GetRealZoneText() or ""
    local sz = GetSubZoneText and GetSubZoneText() or ""
    local x, y
    if C_Map and C_Map.GetBestMapForUnit and C_Map.GetPlayerMapPosition then
      local ok, m = pcall(C_Map.GetBestMapForUnit, "player")
      if ok and m then
        local ok2, p = pcall(C_Map.GetPlayerMapPosition, m, "player")
        if ok2 and p and p.GetXY then
          local a, b = p:GetXY()
          if a and b then x, y = math.floor(a * 1000 + 0.5) / 10, math.floor(b * 1000 + 0.5) / 10 end
        end
      end
    end
    return z, sz, x, y
  end
  local function pass(ok, ...) if ok then return ... end return nil end
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    return pass(pcall(f, ...))
  end

  -- read the open trainer window: every service it lists with its price, skill and level, the trainer's name and
  -- where they stand. Returns how many services were read and the profession.
  function TR.scan()
    if type(GetNumTrainerServices) ~= "function" or type(GetTrainerServiceInfo) ~= "function" then return 0 end
    if type(IsTradeskillTrainer) == "function" and call(IsTradeskillTrainer) == false then return 0 end
    local n = tonumber(call(GetNumTrainerServices)) or 0
    local svc, votes = {}, {}
    for i = 1, n do
      local name, _, kind = call(GetTrainerServiceInfo, i)
      if name and kind ~= "header" then
        local cost = tonumber((call(GetTrainerServiceCost, i))) or 0
        local skName, skRank = call(GetTrainerServiceSkillReq, i)
        local lv = tonumber((call(GetTrainerServiceLevelReq, i)))
        local line = call(GetTrainerServiceSkillLine, i)
        local rp, rk = TR.profOfRank(name)
        local p = (line and PROF.info(line) and line) or rp or (skName and PROF.info(skName) and skName) or recipeProf(name)
        if p then votes[p] = (votes[p] or 0) + 1 end
        table.insert(svc, {n = name, c = cost, sk = tonumber(skRank), lv = lv, rk = rk, p = p})
      end
    end
    local prof, best = nil, 0
    for p, v in pairs(votes) do if v > best or (v == best and prof and p < prof) then prof, best = p, v end end
    if not prof then return 0 end
    local T = TR.forProf(prof)
    local now, top, kept = stamp(), nil, 0
    for _, s in ipairs(svc) do
      if (s.p or prof) == prof then
        local e = {c = s.c, sk = s.sk, lv = (s.lv and s.lv > 0) and s.lv or nil, at = now}
        if s.rk then
          T.ranks[s.rk] = e
          if not top or RANKI[s.rk] > RANKI[top] then top = s.rk end
        else
          T.rec[s.n:lower()] = e
        end
        kept = kept + 1
      end
    end
    local who = UnitName and call(UnitName, "npc")
    if who then
      local z, sz, x, y = TR.where()
      local old = T.who[who] or {}
      if old.top and (not top or RANKI[old.top] > RANKI[top]) then top = old.top end
      T.who[who] = {z = z, sz = sz, x = x, y = y, top = top, n = kept, at = now, fac = UnitFactionGroup and call(UnitFactionGroup, "player")}
    end
    TR.last = {prof = prof, n = kept, who = who}
    return kept, prof
  end

  -- a trainer recipe's price, as a trainer showed it (nil when not seen)
  function TR.price(prof, row)
    local T = TR.store()[prof]
    local e = T and row and T.rec[tostring(row.n or ""):lower()]
    return e and e.c or nil, e
  end
  function TR.rankPrice(prof, rk)
    local T = TR.store()[prof]
    local e = T and T.ranks[rk]
    return e and e.c or nil, e
  end

  -- a rank for you: state ("done", "now", "skill", "level", "later", "none") and its words
  function TR.rankState(prof, rk)
    local s = PROF.skill(prof)
    local p = PROF.info(prof) or {}
    local lvNeed = (p.kind == "gather" and rk.glevel or rk.level) or 0
    local myLv = (UnitLevel and call(UnitLevel, "player")) or 0
    local max = s and s.m or 0
    if max >= rk.cap then return "done", GREEN2 .. "Trained|r" end
    if not s then
      if rk.cap == 75 then return "none", GREY2 .. "Not learned|r" end
      return "later", GREY2 .. "Learn " .. prof .. " first|r"
    end
    if max < rk.cap - 75 then return "later", GREY2 .. "After the rank before|r" end
    if rk.skill > 0 and s.r < rk.skill then return "skill", RED2 .. "Needs skill " .. rk.skill .. "|r" end
    if lvNeed > 0 and myLv < lvNeed then return "level", RED2 .. "Needs level " .. lvNeed .. "|r" end
    return "now", GOLD2 .. "Train now|r"
  end
  local function coords(x, y) return (x and y) and string.format(" (%.1f, %.1f)", x, y) or "" end
  TR.coords = coords
  -- where to train a rank, in words
  function TR.whereText(prof, rk)
    local p = PROF.info(prof) or {}
    -- (3.24.0) Expert Cooking and Fishing come from a book, not a trainer
    local bk = rk.n == "Expert" and TD().expert and TD().expert[prof]
    if bk then
      local f = UnitFactionGroup and call(UnitFactionGroup, "player")
      local t = bk[f or ""] or bk.Both or bk.Alliance
      return "the book " .. t[1] .. ": " .. t[2]
    end
    if rk.n ~= "Artisan" or p.kind == "gather" then return "any " .. prof .. " trainer" end
    local a = TD().artisan[prof]
    if not a then return "an Artisan " .. prof .. " trainer" end
    local fac = UnitFactionGroup and call(UnitFactionGroup, "player")
    local t = a[fac or ""] or a.Both
    if not t then t = a.Alliance or a.Horde end
    if not t then return "an Artisan " .. prof .. " trainer" end
    return (a.quest and "a quest from " or "") .. t[1] .. ", " .. t[2] .. coords(t[3], t[4])
  end
  local function when(at)
    if not (at and at > 0) then return "" end
    return (date and date("%b %d", at)) or ""
  end

  -- ---------------------------------------------------------------- the tab
  local function header(o, i, txt, sub, yy)
    local r = o.noteRow(i, GOLD2 .. txt .. "|r", yy, sub and 40 or 26)
    r.bg:SetAlpha(0)
    if sub then r.l2:SetText(sub) end
    return r
  end
  local function draw(o, prof)
    local yy, i = 0, 0
    local p = PROF.info(prof) or {}
    local s = PROF.skill(prof)
    local T = TR.store()[prof] or {rec = {}, ranks = {}, who = {}}
    -- ranks
    i = i + 1
    local myLv = (UnitLevel and call(UnitLevel, "player")) or 0
    header(o, i, "Ranks", (s and string.format("Your skill %d/%d (%s)", s.r, s.m, PROF.rankName(s.m)) or "Not learned on this character")
      .. "  ·  level " .. myLv .. "  ·  prices show once you open a trainer's window", yy)
    yy = yy + 43
    for _, rk in ipairs(TD().ranks or {}) do
      i = i + 1
      local r = o.row(i)
      r:SetPoint("TOPLEFT", 0, -yy)
      r.icon:SetItem("Interface\\Icons\\INV_Misc_Book_11", nil)
      local lvNeed = (p.kind == "gather" and rk.glevel or rk.level) or 0
      local needs = {}
      if rk.skill > 0 then table.insert(needs, "skill " .. rk.skill) end
      if lvNeed > 0 then table.insert(needs, "level " .. lvNeed) end
      r.name:SetText(GOLD2 .. rk.n .. "|r" .. GREY2 .. "   skill up to " .. rk.cap .. "|r")
      r.l2:SetText((#needs > 0 and ("Needs " .. table.concat(needs, " and ")) or "No skill or level needed") .. "  ·  " .. TR.whereText(prof, rk))
      local _, stTxt = TR.rankState(prof, rk)
      r.st:SetText(stTxt)
      local rp = TR.rankPrice(prof, rk.n)
      r.st2:SetText(rp and NS.money(rp) or "price not seen")
      r:Show()
      yy = yy + 49
    end
    -- trainers you've visited
    local seen = {}
    for name, w in pairs(T.who or {}) do table.insert(seen, {n = name, w = w}) end
    table.sort(seen, function(a, b) if (a.w.at or 0) ~= (b.w.at or 0) then return (a.w.at or 0) > (b.w.at or 0) end return a.n < b.n end)
    i = i + 1
    header(o, i, "Trainers you've visited", nil, yy)
    yy = yy + 28
    if #seen == 0 then
      i = i + 1
      o.noteRow(i, GREY2 .. "None yet. Open a " .. prof .. " trainer's window and Leon's Academy saves who they are, where they stand and every price they list.|r", yy, 34)
      yy = yy + 37
    end
    for _, t in ipairs(seen) do
      i = i + 1
      local r = o.row(i)
      r:SetPoint("TOPLEFT", 0, -yy)
      r.icon:SetItem("Interface\\Icons\\" .. (p.icon or "INV_Misc_QuestionMark"), nil)
      r.name:SetText(t.n)
      local place = (t.w.sz and t.w.sz ~= "" and t.w.sz ~= t.w.z) and (t.w.sz .. ", " .. (t.w.z or "")) or (t.w.z or "")
      r.l2:SetText(place .. coords(t.w.x, t.w.y) .. "  ·  " .. (t.w.n or 0) .. " listed")
      r.st:SetText(t.w.top and ("Up to " .. t.w.top) or "")
      r.st2:SetText(when(t.w.at))
      r:Show()
      yy = yy + 49
    end
    -- recipes the trainer teaches
    local list = o.find(prof, {filter = function(rw) return rw.r and rw.r.l and rw.r.l[1] == "trainer" end})
    o.found = list
    local notKnown, priced, cost, learnNow = 0, 0, 0, 0
    for _, rw in ipairs(list) do
      if not rw.k then
        notKnown = notKnown + 1
        local c = TR.price(prof, rw)
        if c then priced, cost = priced + 1, cost + c end
        if PROF.status(prof, rw) == "learn" then learnNow = learnNow + 1 end
      end
    end
    i = i + 1
    header(o, i, "Recipes from the trainer", string.format("%d listed  ·  %d not known (%d you can learn now)  ·  %s", #list, notKnown, learnNow,
      notKnown == 0 and "nothing left to train" or (priced > 0 and (NS.money(cost) .. " for the " .. priced .. " with a price seen" .. (priced < notKnown and (", " .. (notKnown - priced) .. " not seen yet") or ""))
      or "no prices seen yet")), yy)
    yy = yy + 43
    local n = math.min(#list, 150)
    for k = 1, n do
      local rw = list[k]
      i = i + 1
      local r = o.recipeRow(i, prof, rw, yy)
      local c = TR.price(prof, rw)
      local can = PROF.canMake(rw)
      r.st2:SetText(rw.k and ((can and can > 0) and (GREEN2 .. "Can make " .. can .. "|r") or "")
        or (c and (GOLD2 .. NS.money(c) .. "|r") or (GREY2 .. "price not seen|r")))
      yy = yy + 49
    end
    if #list > n then
      i = i + 1
      o.noteRow(i, GREY2 .. string.format("Showing the first %d of %d. Search or change Show to narrow it.", n, #list) .. "|r", yy)
      yy = yy + 33
    elseif #list == 0 then
      i = i + 1
      o.noteRow(i, GREY2 .. ((o.q ~= "" or o.show ~= "all") and o.emptyWhy(prof, {filter = function(rw) return rw.r and rw.r.l and rw.r.l[1] == "trainer" end})
        or (prof .. " has no recipes from a trainer in the data: you learn it at the trainer and level it by " .. (p.kind == "gather" and "gathering." or "doing it."))) .. "|r", yy, 34)
      yy = yy + 37
    end
    o.used = i
    return yy
  end

  PROF.addTab("trainers", "Trainers", {draw = draw, after = "profit"})

  -- read a trainer's window when it opens and whenever it changes
  local ev = CreateFrame("Frame")
  for _, e in ipairs({"TRAINER_SHOW", "TRAINER_UPDATE"}) do pcall(ev.RegisterEvent, ev, e) end
  TR.ev = ev
  local due = false
  ev:SetScript("OnEvent", function()
    if due then return end
    due = true
    local function run()
      due = false
      local okk, n = pcall(TR.scan)
      local pg = PROF.page
      if okk and n and n > 0 and pg and pg.P and pg.P:IsShown() then pg.draw() end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0.3, run) else run() end
  end)
end

-- ================================================================ Merchant's Favor (2.9.93)
-- Leon's Academy: the Professions page's Merchant's Favor tab. WoW: Forever's currency from Waylaid Crates, spent at
-- your faction's camp (the Azeroth Commerce Authority in Redridge, Durotar Supply and Logistics by the Crossroads).
-- Your balance and standing come from the game; so does each camp vendor's list: open a vendor's window there and
-- every item it sells for Merchant's Favor is saved with its price and the standing it needs. The camps, their
-- vendors and the rewards come from tools/trainers.json (sources in docs/research/professions-trainers.md).
do
  local PROF = NS.prof
  local TR = PROF.trainers
  local GREEN2, GOLD2, GREY2, RED2 = "|cff4fe0a0", "|cffffd35a", "|cffaaaaaa", "|cffff6b7f"
  local MF = {}
  PROF.favor = MF
  local TD = TR.TD
  -- an item's recipe kind (the Recipe class's subclasses) -> profession
  local SUBCLASS = {[1] = "Leatherworking", [2] = "Tailoring", [3] = "Engineering", [4] = "Blacksmithing", [5] = "Cooking",
    [6] = "Alchemy", [7] = "First Aid", [8] = "Enchanting", [9] = "Fishing"}
  local STAND = {"Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted"}
  MF.STAND = STAND
  local PREFIX = {"Pattern", "Plans", "Formula", "Recipe", "Schematic", "Manual", "Design"}
  local function pass(ok, ...) if ok then return ... end return nil end
  local function call(f, ...)
    if type(f) ~= "function" then return nil end
    return pass(pcall(f, ...))
  end

  function MF.store()
    local S = PROF.store()
    S.favor = S.favor or {}
    S.favor.items, S.favor.vendors = S.favor.items or {}, S.favor.vendors or {}
    S.favor.crateIds = S.favor.crateIds or {}
    return S.favor
  end
  -- your faction's camp (nil when the faction isn't known)
  function MF.camp()
    local fac = UnitFactionGroup and call(UnitFactionGroup, "player")
    return (TD().camps or {})[fac or ""], fac
  end
  -- how much Merchant's Favor you have (nil when the game doesn't say)
  function MF.balance()
    local id = TD().currency or 3402
    if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then
      local info = call(C_CurrencyInfo.GetCurrencyInfo, id)
      if type(info) == "table" and info.quantity then return tonumber(info.quantity) end
    end
    if type(GetCurrencyInfo) == "function" then
      local name, q = call(GetCurrencyInfo, id)
      if name and q then return tonumber(q) end
    end
    return nil
  end
  local function label(id) return (_G["FACTION_STANDING_LABEL" .. tostring(id)]) or STAND[id] or "?" end
  -- your standing with your camp: {id (1 Hated .. 8 Exalted), label, cur, max} or nil
  function MF.standing()
    local camp = MF.camp()
    if not camp then return nil end
    if C_Reputation and C_Reputation.GetFactionDataByID then
      local d = call(C_Reputation.GetFactionDataByID, camp.faction)
      if type(d) == "table" and d.reaction then
        local lo = d.currentReactionThreshold or 0
        return {id = d.reaction, label = label(d.reaction), cur = (d.currentStanding or lo) - lo, max = (d.nextReactionThreshold or lo) - lo}
      end
    end
    if type(GetFactionInfoByID) == "function" then
      local name, _, st, lo, hi, v = call(GetFactionInfoByID, camp.faction)
      if name and st then return {id = st, label = label(st), cur = (v or 0) - (lo or 0), max = (hi or 0) - (lo or 0)} end
    end
    return nil
  end
  local function standingId(word)
    for k, v in ipairs(STAND) do if v == word or label(k) == word then return k end end
  end
  MF.standingId = standingId

  -- what a recipe item teaches: "Pattern: Mender's Leather Gloves" -> "Mender's Leather Gloves"
  function MF.product(name)
    name = tostring(name or "")
    for _, pf in ipairs(PREFIX) do
      local rest = name:match("^" .. pf .. ": (.+)$")
      if rest then return rest end
    end
    return name
  end
  local function classOf(id)
    local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if type(f) ~= "function" then return nil end
    return select(6, call(f, id)) -- classID, subclassID
  end
  -- the Merchant's Favor an item on the open vendor costs (nil when it costs none)
  local function favorCost(i, cid)
    local n = tonumber((call(GetMerchantItemCostInfo, i))) or 0
    for j = 1, n do
      local _, val, link, name = call(GetMerchantItemCostItem, i, j)
      if (link and tostring(link):match("currency:(%d+)") == tostring(cid)) or name == "Merchant's Favor" then return tonumber(val) end
    end
  end
  -- what the item's tooltip says it needs: a standing ("Requires Durotar Supply and Logistics - Friendly") and a skill
  local function needs(i)
    local lines = {}
    if C_TooltipInfo and C_TooltipInfo.GetMerchantItem then
      local d = call(C_TooltipInfo.GetMerchantItem, i)
      if type(d) == "table" and d.lines then for _, l in ipairs(d.lines) do table.insert(lines, tostring(l.leftText or "")) end end
    end
    local rep, sk
    for _, t in ipairs(lines) do
      local f, st = t:match("^Requires (.+) %- (%a+)$")
      if f and st and standingId(st) then rep = st end
      local s = t:match("^Requires [%a ]+ %((%d+)%)$")
      if s then sk = tonumber(s) end
    end
    return rep, sk
  end

  -- read the open vendor: every item it sells for Merchant's Favor, with its price and what it needs
  function MF.scanMerchant()
    if type(GetMerchantNumItems) ~= "function" then return 0 end
    local n = tonumber((call(GetMerchantNumItems))) or 0
    local cid = TD().currency or 3402
    local S = MF.store()
    local who = (UnitName and call(UnitName, "npc")) or "?"
    local now = TR.stamp()
    local found = 0
    for i = 1, n do
      local cost = favorCost(i, cid)
      if cost then
        local link = call(GetMerchantItemLink, i)
        local id = link and tonumber(tostring(link):match("item:(%d+)"))
        local name = (call(GetMerchantItemInfo, i)) or (link and tostring(link):match("%[(.-)%]"))
        if id then
          local cls, sub = classOf(id)
          local prof = (cls == 9) and SUBCLASS[sub] or nil
          if not prof and MF.product(name) ~= name then
            local pn = MF.product(name):lower()
            for _, p in ipairs(PROF.list()) do
              for _, rw in ipairs(PROF.recipes(p.n)) do if not prof and (rw.n or ""):lower() == pn then prof = p.n end end
            end
          end
          local rep, sk = needs(i)
          S.items[id] = {n = name, c = cost, rep = rep, sk = sk, p = prof, npc = who, at = now}
          found = found + 1
        end
      end
    end
    if found > 0 then S.vendors[who] = {n = found, at = now} end
    return found
  end

  -- the saved items for a profession (prof = false: the ones that aren't recipes), cheapest first
  function MF.items(prof)
    local out = {}
    for id, it in pairs(MF.store().items) do
      if (prof == false and not it.p) or (prof and it.p == prof) then table.insert(out, {id = id, it = it}) end
    end
    table.sort(out, function(a, b) if a.it.c ~= b.it.c then return a.it.c < b.it.c end return (a.it.n or "") < (b.it.n or "") end)
    return out
  end
  -- the recipe row an item teaches (matched by what it makes), or nil
  function MF.rowFor(prof, name)
    local pn = MF.product(name):lower()
    for _, rw in ipairs(PROF.recipes(prof)) do if (rw.n or ""):lower() == pn then return rw end end
  end
  -- ---------------------------------------------------------------- the guide's data (2.9.98)
  -- tools/trainers.json "favor": each camp profession's recipes, the crate kinds and what fills them, what each crate
  -- rank pays, the quests that pay Merchant's Favor and the Performance Bonus. What the game shows wins: once you open a
  -- camp vendor's window, its own prices, standings and skills replace the guide's.
  function MF.FD() return TD().favor or {} end
  function MF.cfg()
    local DB = NS.DB and NS.DB()
    local c = DB and DB.cfg or (MF.tmp or {})
    if not DB then MF.tmp = c end
    c.favor = c.favor or {}
    local f = c.favor
    if f.view ~= "overview" and f.view ~= "calc" then f.view = "recipes" end
    f.target = math.max(1, math.min(20000, math.floor(tonumber(f.target) or 300)))
    if f.own == nil then f.own = true end
    f.bonus = math.max(0, math.min(3, math.floor(tonumber(f.bonus) or 0)))
    return f
  end
  MF.SLOTS = {"Head", "Neck", "Shoulder", "Back", "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "One-Hand", "Two-Hand",
    "Off-Hand", "Ranged", "Relic", "Trinket", "Weapon", "Potion", "Elixir", "Drink", "Explosive", "Device", "Part", "Armor kit", "Other"}
  local SLOTAT = {}
  for k, s in ipairs(MF.SLOTS) do SLOTAT[s] = k end
  MF.ARMOR = {"Cloth", "Leather", "Mail", "Plate"}

  -- Waylaid Crates in your bags by kind ("Expert Ore" = 2). Each crate's item id is saved so the auction house can price it.
  function MF.crateBag()
    local CC = C_Container
    local nSlots = (CC and CC.GetContainerNumSlots) or GetContainerNumSlots
    local getLink = (CC and CC.GetContainerItemLink) or GetContainerItemLink
    local getInfo = CC and CC.GetContainerItemInfo
    local want = TD().crate or "Waylaid Crate"
    local out = {}
    if type(nSlots) ~= "function" or type(getLink) ~= "function" then return out end
    local S = MF.store()
    for bag = 0, 4 do
      for slot = 1, tonumber((call(nSlots, bag))) or 0 do
        local l = call(getLink, bag, slot)
        local nm = l and tostring(l):match("%[(.-)%]")
        if nm and nm:sub(1, #want) == want then
          local info = getInfo and call(getInfo, bag, slot)
          local kind = nm:match("^.-:%s*(.+)$") or nm
          out[kind] = (out[kind] or 0) + ((type(info) == "table" and info.stackCount) or 1)
          local id = tonumber(tostring(l):match("item:(%d+)"))
          if id then S.crateIds[kind] = id end
        end
      end
    end
    return out
  end
  -- Waylaid Crates in your bags: count and how many kinds
  function MF.crates()
    local n, kinds = 0, 0
    for _, c in pairs(MF.crateBag()) do n, kinds = n + c, kinds + 1 end
    return n, kinds
  end

  -- a camp profession's Merchant's Favor recipes: the guide's list, with what the vendor showed you laid over it, and
  -- anything the vendor sells that the guide doesn't list. Each: {n (what it makes), s (slot), sk, c, l, rep, a (armor 1-4),
  -- made (the crafted item), id (the recipe item, once seen), full (the recipe item's name), npc, seen, guide, row, known}
  function MF.list(prof)
    local out, by = {}, {}
    for _, g in ipairs((MF.FD().recipes or {})[prof] or {}) do
      local e = {n = g.n, s = g.s or "Other", sk = g.sk, c = g.c, l = g.l, rep = g.rep, a = g.a, made = g.i, guide = true}
      table.insert(out, e); by[g.n:lower()] = e
    end
    for _, v in ipairs(MF.items(prof)) do
      local pn = MF.product(v.it.n)
      local e = by[pn:lower()]
      if not e then e = {n = pn, s = "Other"}; table.insert(out, e); by[pn:lower()] = e end
      e.id, e.full, e.c, e.npc, e.seen = v.id, v.it.n, v.it.c, v.it.npc, true
      if v.it.rep then e.rep = v.it.rep end
      if v.it.sk then e.sk = v.it.sk end
    end
    for _, e in ipairs(out) do
      e.row = MF.rowFor(prof, e.n)
      e.known = (e.row and e.row.k) and true or false
    end
    table.sort(out, function(a, b)
      local sa, sb = SLOTAT[a.s] or 99, SLOTAT[b.s] or 99
      if sa ~= sb then return sa < sb end
      if a.s ~= b.s then return tostring(a.s) < tostring(b.s) end -- (2.10.0) two slots the order doesn't name stay apart
      if (a.sk or 0) ~= (b.sk or 0) then return (a.sk or 0) < (b.sk or 0) end
      return a.n < b.n
    end)
    return out
  end

  -- what Merchant's Favor costs: the cheapest crates to fill for `target` Favor at your auction house and vendor prices.
  -- opt: own (use crates and materials in your bags and bank first), bonus (Performance Bonus rank 0-3), level.
  -- Each step picks the crate with the lowest cost per Favor right now, so what you have is used before you buy.
  function MF.plan(target, opt)
    opt = opt or {}
    local FD = MF.FD()
    local ranks, crafted = {}, {}
    for _, r in ipairs(FD.ranks or {}) do ranks[r[1]] = {lv = r[2], g = r[3], c = r[4]} end
    for _, k in ipairs(FD.crafted or {}) do crafted[k] = true end
    local chance = ((FD.bonus and FD.bonus.chance) or {})[opt.bonus or 0] or 0
    local mult = 1 + chance / 100 -- the bonus doubles a hand-in now and then: its chance is the Favor it adds on average
    local level = tonumber(opt.level) or 60
    local P = {price = {}, how = {}, stock = {}, crates = opt.own and MF.crateBag() or {}}
    local function pr(id)
      if P.price[id] == nil then
        local p, h = PROF.price(id)
        P.price[id], P.how[id] = tonumber(p) or 0, h or "none"
      end
      return P.price[id]
    end
    local function have(id)
      if P.stock[id] == nil then P.stock[id] = opt.own and PROF.have(id) or 0 end
      return P.stock[id]
    end
    local ids = MF.store().crateIds
    local function crateCost(kd, market)
      if not market and (P.crates[kd.k.n] or 0) > 0 then return 0, "bags" end
      local id = ids[kd.k.n]
      local p = id and NS.ahPrice and NS.ahPrice(id)
      if p and p > 0 then return p, "ah" end
      return 0, "none"
    end
    -- the cheapest way to fill one crate of a kind: option index and what the materials you'd buy cost
    local function best(kd, market)
      local bi, bc
      for j, op in ipairs(kd.k.o or {}) do
        local n = op[2] or 1
        local from = market and 0 or math.min(n, have(op[1]))
        local p = pr(op[1])
        if from >= n or p > 0 then
          local c = (n - from) * p
          if not bc or c < bc then bi, bc = j, c end
        end
      end
      return bi, bc
    end
    local kinds = {}
    for _, k in ipairs(FD.crates or {}) do
      local rk = ranks[k.t] or {}
      local f = (crafted[k.k] and rk.c or rk.g) or 0
      table.insert(kinds, {k = k, f = f, ef = f * mult, lv = rk.lv or 0, ok = level >= (rk.lv or 0), crafted = crafted[k.k] and true or false})
    end
    -- every crate side by side at market prices (nothing from your bags)
    local cmp = {}
    for _, kd in ipairs(kinds) do
      local j, c = best(kd, true)
      local cc = crateCost(kd, true)
      table.insert(cmp, {kd = kd, j = j, cost = j and (c + cc) or nil, per = (j and kd.ef > 0) and ((c + cc) / kd.ef) or nil})
    end
    table.sort(cmp, function(a, b)
      if (a.per ~= nil) ~= (b.per ~= nil) then return a.per ~= nil end
      if a.per and b.per and a.per ~= b.per then return a.per < b.per end
      return a.kd.k.n < b.kd.k.n
    end)
    -- fill crates until the target is met
    local got, total, steps, cratesBought, crateUnpriced = 0, 0, 0, 0, 0
    local use, useAt, buy, took = {}, {}, {}, {}
    target = math.max(0, tonumber(target) or 0)
    while got < target and steps < 400 do
      local pick, pj, pc, pcr, pcw, pper
      for _, kd in ipairs(kinds) do
        if kd.ok and kd.ef > 0 then
          local j, c = best(kd)
          if j then
            local cr, crw = crateCost(kd)
            local per = (c + cr) / kd.ef
            if not pick or per < pper or (per == pper and kd.ef > pick.ef) then pick, pj, pc, pcr, pcw, pper = kd, j, c, cr, crw, per end
          end
        end
      end
      if not pick then break end
      local op = pick.k.o[pj]
      local n = op[2] or 1
      local from = math.min(n, have(op[1]))
      P.stock[op[1]] = have(op[1]) - from
      if from > 0 then took[op[1]] = (took[op[1]] or 0) + from end
      if n - from > 0 then buy[op[1]] = (buy[op[1]] or 0) + (n - from) end
      if pcw == "bags" then P.crates[pick.k.n] = P.crates[pick.k.n] - 1
      else cratesBought = cratesBought + 1; if pcw == "none" then crateUnpriced = crateUnpriced + 1 end end
      local u = useAt[pick.k.n]
      if not u then u = {kd = pick, n = 0, cost = 0, f = 0, by = {}, byAt = {}}; useAt[pick.k.n] = u; table.insert(use, u) end
      u.n, u.cost, u.f = u.n + 1, u.cost + pc + pcr, u.f + pick.ef
      if not u.byAt[pj] then u.byAt[pj] = {op = op, n = 0}; table.insert(u.by, u.byAt[pj]) end
      u.byAt[pj].n = u.byAt[pj].n + 1
      got, total, steps = got + pick.ef, total + pc + pcr, steps + 1
    end
    local shop = {}
    local seen = {}
    for id, n in pairs(buy) do seen[id] = true; table.insert(shop, {id = id, buy = n, took = took[id] or 0, each = P.price[id], how = P.how[id]}) end
    for id, n in pairs(took) do if not seen[id] then table.insert(shop, {id = id, buy = 0, took = n, each = P.price[id], how = P.how[id]}) end end
    table.sort(shop, function(a, b)
      if a.buy * a.each ~= b.buy * b.each then return a.buy * a.each > b.buy * b.each end
      return a.id < b.id
    end)
    local priced = {vendor = 0, ah = 0, sell = 0, none = 0}
    for _, s in ipairs(shop) do if s.buy > 0 then priced[s.how] = (priced[s.how] or 0) + 1 end end
    local locked = 0
    for _, kd in ipairs(kinds) do if not kd.ok then locked = locked + 1 end end
    return {target = target, got = got, total = total, crates = steps, per = got > 0 and total / got or 0, use = use, shop = shop,
      cmp = cmp, cratesBought = cratesBought, crateUnpriced = crateUnpriced, priced = priced, locked = locked, mult = mult,
      chance = chance, short = got < target}
  end

  -- mark a spot on the world map and say where it is in chat
  function MF.waypoint(x, y, map, who)
    local ok = false
    if map and x and y and C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates then
      local pt = call(UiMapPoint.CreateFromCoordinates, map, x / 100, y / 100)
      if pt and pcall(C_Map.SetUserWaypoint, pt) then
        ok = true
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
      end
    end
    if NS.say then pcall(NS.say, (who or "Your camp") .. TR.coords(x, y) .. (ok and ": marked on your map." or ".")) end
    return ok
  end

  -- ---------------------------------------------------------------- the tab
  local FW = {} -- this tab's own widgets, made once
  MF.FW = FW
  local function hideAll() for _, k in ipairs({"top", "rc", "cc", "ov"}) do if FW[k] then FW[k]:Hide() end end end
  local function header(o, i, txt, sub, yy)
    local r = o.noteRow(i, GOLD2 .. txt .. "|r", yy, sub and 40 or 26)
    r.bg:SetAlpha(0)
    if sub then r.l2:SetText(sub) end
    return r
  end
  local function npc(t) return t and (t[1] .. TR.coords(t[2], t[3])) or "?" end
  local function check(parent, txt, key, o, w)
    local K = NS.kit
    local C = K.C
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w or 250, 20)
    b.box = CreateFrame("Frame", nil, b); b.box:SetSize(14, 14); b.box:SetPoint("LEFT")
    local bg = K.tex(b.box, "BACKGROUND", C.card2 or C.card); bg:SetAllPoints()
    K.border(b.box, C.line, 0.6)
    b.fill = K.tex(b.box, "ARTWORK", C.line); b.fill:SetPoint("TOPLEFT", 3, -3); b.fill:SetPoint("BOTTOMRIGHT", -3, 3)
    b.t = K.text(b, 11, C.text); b.t:SetPoint("LEFT", 20, 0); b.t:SetText(txt)
    function b.Update() b.fill:SetShown(MF.cfg()[key] and true or false) end
    b:SetScript("OnClick", function() local c = MF.cfg(); c[key] = not c[key]; b.Update(); o.draw() end)
    return b
  end
  local function setView(o, v) MF.cfg().view = v; if o.list and o.list.Top then o.list:Top() end; o.draw() end
  local function build(o)
    local K = NS.kit
    local C = K.C
    local right = o.box:GetParent()
    -- the three views, beside the search box
    local top = CreateFrame("Frame", nil, right)
    top:SetSize(340, 22); top:SetPoint("TOPLEFT", 244, -98)
    FW.top, FW.view = top, {}
    local x = 0
    for _, v in ipairs({{"overview", "Overview", 84}, {"recipes", "Recipes", 76}, {"calc", "Calculator", 90}}) do
      local b = K.button(top, v[2], v[3], 22)
      b:SetPoint("LEFT", x, 0); x = x + v[3] + 4
      b:SetScript("OnClick", function() setView(o, v[1]) end)
      FW.view[v[1]] = b
    end
    -- Recipes: slot, hide known, how to earn it, the vendor on the map
    local rc = CreateFrame("Frame", nil, o.body)
    rc:SetSize(560, 24)
    FW.rc = rc
    local slot = K.button(rc, "Slot: all", 140, 22); slot:SetPoint("LEFT", 0, 0)
    slot:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    slot:SetScript("OnClick", function(_, btn)
      local have = FW.slots or {}
      local at = 0
      for k, s in ipairs(have) do if s == MF.cfg().slot then at = k end end
      at = (btn == "RightButton") and (at - 1) or (at + 1)
      if at > #have then at = 0 elseif at < 0 then at = #have end
      MF.cfg().slot = have[at]
      o.draw()
    end)
    FW.slot = slot
    FW.hide = check(rc, "Hide known", "hideKnown", o, 110); FW.hide:SetPoint("LEFT", 148, 0)
    local how = K.button(rc, "How to earn Favor", 140, 22); how:SetPoint("LEFT", 262, 0)
    how:SetScript("OnClick", function() setView(o, "overview") end)
    local vb = K.button(rc, "Vendor (map)", 110, 22); vb:SetPoint("LEFT", 406, 0)
    vb:SetScript("OnClick", function()
      local camp = MF.camp()
      local v = camp and camp.vendors and camp.vendors[o.sel]
      if v then MF.waypoint(v[2], v[3], camp.map, v[1]) end
    end)
    FW.vendor = vb
    -- Calculator: how much Favor, bags and bank first, the Performance Bonus
    local cc = CreateFrame("Frame", nil, o.body)
    cc:SetSize(560, 52)
    FW.cc = cc
    local tl = K.text(cc, 12, C.text); tl:SetPoint("TOPLEFT", 0, -4); tl:SetText("Favor to earn")
    local eb = CreateFrame("EditBox", nil, cc)
    eb:SetSize(70, 22); eb:SetPoint("TOPLEFT", 90, 0)
    eb:SetFont(K.FONT, 12, ""); eb:SetAutoFocus(false); eb:SetTextInsets(8, 6, 0, 0)
    eb:SetTextColor(C.text[1], C.text[2], C.text[3])
    local ebg = K.tex(eb, "BACKGROUND", C.card2 or C.card); ebg:SetAllPoints(); K.border(eb, C.line, 0.4)
    local function take()
      local v = tonumber(eb:GetText())
      if v then MF.cfg().target = v end
      eb:ClearFocus()
      o.draw()
    end
    eb:SetScript("OnEnterPressed", take)
    eb:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    FW.target = eb
    local calc = K.button(cc, "Calculate", 100, 22, true); calc:SetPoint("TOPLEFT", 168, 0)
    calc:SetScript("OnClick", take)
    FW.calc = calc
    FW.bal = K.text(cc, 11, C.mute); FW.bal:SetPoint("TOPLEFT", 280, -5)
    FW.own = check(cc, "Use crates and materials from my bags and bank first", "own", o, 340); FW.own:SetPoint("TOPLEFT", 0, -28)
    local bonus = K.button(cc, "Performance Bonus: off", 196, 22); bonus:SetPoint("TOPLEFT", 350, -27)
    bonus:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    bonus:SetScript("OnClick", function(_, btn)
      local c = MF.cfg()
      c.bonus = (btn == "RightButton") and ((c.bonus - 1) % 4) or ((c.bonus + 1) % 4)
      o.draw()
    end)
    bonus:SetScript("OnEnter", function(self)
      if not GameTooltip then return end
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:AddLine("Performance Bonus")
      GameTooltip:AddLine("A Professions legacy talent with three ranks: a 5, 10 or 15% chance that a hand-in pays double. The plan counts it as that much more Merchant's Favor on average.", 0.8, 0.8, 0.8, true)
      GameTooltip:AddLine("Click for the next rank, right-click for the one before.", 0.6, 0.6, 0.6)
      GameTooltip:Show()
    end)
    bonus:SetScript("OnLeave", function() if GameTooltip then GameTooltip:Hide() end end)
    FW.bonus = bonus
    -- Overview: a tile for each profession's recipe count
    local ov = CreateFrame("Frame", nil, o.body)
    ov:SetSize(560, 54)
    FW.ov, FW.tiles = ov, {}
    for k = 1, 7 do
      local t = CreateFrame("Button", nil, ov)
      t:SetSize(76, 50); t:SetPoint("TOPLEFT", (k - 1) * 80, 0)
      local tb = K.tex(t, "BACKGROUND", C.card2 or C.card); tb:SetAllPoints()
      K.border(t, C.line, 0.45)
      local hl = K.tex(t, "HIGHLIGHT", {1, 1, 1}, 0.07); hl:SetAllPoints()
      t.v = K.text(t, 15, C.text); t.v:SetPoint("TOP", 0, -8); t.v:SetJustifyH("CENTER")
      t.l = K.text(t, 9, C.mute); t.l:SetPoint("BOTTOM", 0, 7); t.l:SetJustifyH("CENTER")
      t:SetScript("OnClick", function(self) if self.prof then MF.cfg().view = "recipes"; o.select(self.prof) end end)
      FW.tiles[k] = t
    end
  end

  -- your Merchant's Favor, your camp and your crates: the first row on every view
  local function topRow(o, camp, bal, st)
    local top = o.row(1)
    top:SetPoint("TOPLEFT", 0, 0); top:SetHeight(58)
    top.icon:SetItem("Interface\\Icons\\INV_Misc_Coin_17", nil)
    top.name:SetText(GOLD2 .. "Merchant's Favor: " .. (bal and tostring(bal) or "?") .. "|r" ..
      (camp and ("   " .. camp.n .. ": " .. (st and (st.label .. ((st.max and st.max > 0) and string.format(" %d/%d", st.cur, st.max) or "")) or "standing not read")) or ""))
    if camp then
      top.l2:SetText("Your camp: " .. camp.where .. TR.coords(camp.x, camp.y) .. "  ·  crates to " .. npc(camp.crates) .. "  ·  rewards from " .. npc(camp.rewards))
      local nc, kinds = MF.crates()
      top.l3:SetText(nc > 0 and (GREEN2 .. nc .. " Waylaid Crate" .. (nc == 1 and "" or "s") .. " in your bags" .. (kinds > 1 and (" (" .. kinds .. " kinds)") or "") .. "|r: fill each with one of the materials it asks for, then hand it in.")
        or "No Waylaid Crates in your bags. They drop all over the world and in dungeons, and sell on the auction house.")
    else
      top.l2:SetText("Your faction isn't known yet, so neither is your camp.")
    end
    top:Show()
    return 61, 1
  end

  -- Recipes: this profession's Merchant's Favor recipes, grouped by slot
  local function drawRecipes(o, prof, i, yy, camp, bal, st)
    local c = MF.cfg()
    local vend = camp and camp.vendors and camp.vendors[prof]
    local list = MF.list(prof)
    local seen, known, afford = 0, 0, 0
    for _, e in ipairs(list) do
      if e.seen then seen = seen + 1 end
      if e.known then known = known + 1 end
      if bal and e.c and bal >= e.c and not e.known then afford = afford + 1 end
    end
    i = i + 1
    header(o, i, prof .. " recipes for Merchant's Favor",
      vend and ((#list > 0 and (#list .. " recipes  ·  " .. known .. " known  ·  " .. afford .. " you can afford  ·  ") or "") .. "Sold by " .. npc(vend) .. " at your camp")
      or ("The camps sell recipes for Alchemy, Blacksmithing, Cooking, Enchanting, Engineering, Leatherworking and Tailoring, not " .. prof .. "."), yy)
    yy = yy + 43
    if not vend and #list == 0 then return yy, i end
    -- the slots this list has, for the Slot button
    local slots, has = {}, {}
    for _, e in ipairs(list) do if not has[e.s] then has[e.s] = true; table.insert(slots, e.s) end end
    FW.slots = slots
    if c.slot and not has[c.slot] then c.slot = nil end
    FW.slot:SetLabel("Slot: " .. (c.slot or "all"))
    FW.slot:SetOn(c.slot ~= nil)
    FW.hide.Update()
    FW.vendor:SetShown(vend ~= nil)
    FW.rc:ClearAllPoints(); FW.rc:SetPoint("TOPLEFT", 0, -yy); FW.rc:Show()
    yy = yy + 30
    if vend and seen == 0 then
      i = i + 1
      local r = o.noteRow(i, GREY2 .. "These come from a guide. Open " .. vend[1] .. "'s window at your camp and Leon's Academy reads the game's own prices, standings and skills.|r", yy, 46)
      r.l3:SetText(GREY2 .. "The cheapest need no standing, most of the middle ones Friendly and the top ones Honored.|r")
      yy = yy + 49
    end
    local q = (o.q or ""):lower()
    local sk = PROF.skill(prof)
    local shown, group = 0, nil
    -- (2.10.0) which rows the slot, Hide known and the search keep; a slot's header counts only those
    local keepRow, inSlot = {}, {}
    for k, e in ipairs(list) do
      local ok = (not c.slot or e.s == c.slot) and not (c.hideKnown and e.known)
      if ok and q ~= "" then
        ok = e.n:lower():find(q, 1, true) or (e.full and e.full:lower():find(q, 1, true)) or e.s:lower():find(q, 1, true)
      end
      keepRow[k] = ok and true or false
      if ok then inSlot[e.s] = (inSlot[e.s] or 0) + 1 end
    end
    MF.lastCounts = inSlot
    for k, e in ipairs(list) do
      local ok = keepRow[k]
      if ok and shown < 200 then
        if e.s ~= group then
          group = e.s
          local cnt = inSlot[group] or 0
          i = i + 1
          header(o, i, group .. GREY2 .. "   " .. cnt .. " recipe" .. (cnt == 1 and "" or "s") .. "|r", nil, yy)
          yy = yy + 28
        end
        shown = shown + 1
        i = i + 1
        local r = o.row(i)
        r:SetPoint("TOPLEFT", 0, -yy)
        local icon = e.id or e.made
        r.icon:SetItem(icon and NS.kit.iconOf(icon) or "Interface\\Icons\\INV_Scroll_03", nil)
        r.name:SetText(e.n)
        local bits = {}
        if e.a then table.insert(bits, MF.ARMOR[e.a]) end
        if e.full then table.insert(bits, e.full) end
        if e.sk then table.insert(bits, "skill " .. e.sk) end
        if e.l then table.insert(bits, "level " .. e.l) end
        table.insert(bits, e.rep and ("needs " .. e.rep) or "no standing needed")
        if e.npc then table.insert(bits, "from " .. e.npc)
        elseif seen > 0 then table.insert(bits, GREY2 .. "not seen at " .. vend[1] .. "|r")
        else table.insert(bits, "from the guide") end
        r.l2:SetText(table.concat(bits, "  ·  "))
        local repOk = (not e.rep) or (st and st.id >= (standingId(e.rep) or 0))
        local status
        if e.known then status = GREEN2 .. "Known|r"
        elseif not repOk then status = RED2 .. "Needs " .. e.rep .. "|r"
        elseif e.sk and not (sk and sk.r >= e.sk) then status = RED2 .. "Needs skill " .. e.sk .. "|r"
        else status = (e.row and select(2, PROF.status(prof, e.row))) or "" end
        r.l3:SetText(status)
        if e.c then
          r.st:SetText(((bal and bal >= e.c) and GOLD2 or GREY2) .. e.c .. "|r")
          r.st2:SetText(e.known and (GREEN2 .. "Known|r") or "Merchant's Favor")
        end
        r.tip = icon and function(self) NS.kit.showItemTip(self, icon) end or false
        if icon then r:SetScript("OnClick", function() o.linkIt(icon) end) end
        r:Show()
        yy = yy + 49
      end
    end
    if shown == 0 and #list > 0 then
      i = i + 1
      o.noteRow(i, GREY2 .. "Nothing matches. Clear the search, set Slot to all or turn off Hide known.|r", yy)
      yy = yy + 33
    end
    return yy, i
  end

  -- Overview: recipe counts, how it works, what crates pay, your camp and its rewards
  local function drawOverview(o, prof, i, yy, camp, bal, st)
    local FD = MF.FD()
    i = i + 1
    header(o, i, "Merchant's Favor recipes by profession", "Click one to see its list. Counts from the guide; a vendor you've opened adds what it sells.", yy)
    yy = yy + 43
    local profs = {}
    for p in pairs(FD.counts or {}) do table.insert(profs, p) end
    table.sort(profs)
    for k, t in ipairs(FW.tiles) do
      local p = profs[k]
      t.prof = p
      if p then
        local n = math.max(FD.counts[p] or 0, #MF.items(p))
        t.v:SetText(((p == prof) and GOLD2 or "") .. n .. ((p == prof) and "|r" or ""))
        t.l:SetText(p == "Leatherworking" and "Leatherwork." or (p == "Blacksmithing" and "Blacksmith." or p))
        t:Show()
      else t:Hide() end
    end
    FW.ov:ClearAllPoints(); FW.ov:SetPoint("TOPLEFT", 0, -yy); FW.ov:Show()
    yy = yy + 58
    -- how it works
    i = i + 1
    header(o, i, "How to get Merchant's Favor", nil, yy)
    yy = yy + 28
    local q1 = (FD.quests or {})[1]
    local steps = {
      "Pick up Waylaid Crates. They turn up while you gather, craft and adventure, and sell on the auction house.",
      "Each crate names a kind (Herbs, Ore, Textiles, Curiosities, Fabrics, Ingots or Parts) and a rank. Fill it with one of the materials it lists.",
      "Hand the filled crate to " .. ((camp and camp.crates and camp.crates[1]) or "the crate taker at your camp") .. " for Merchant's Favor and standing with " .. ((camp and camp.n) or "your camp") .. ".",
      "Spend it at the camp: recipes for seven professions, a title, a toy, a pet, a tabard and a mount.",
      "Your first hand-in also gives a Shipping Label: its quest gives " .. ((q1 and q1[2]) or 50) .. " Merchant's Favor.",
    }
    for k, line in ipairs(steps) do
      i = i + 1
      o.noteRow(i, GOLD2 .. k .. ".|r  " .. line, yy, 26)
      yy = yy + 28
    end
    -- what crates pay
    i = i + 1
    header(o, i, "Crate rewards", "Merchant's Favor for one filled crate. Crafted crates (" .. table.concat(FD.crafted or {}, ", ") .. ") pay double.", yy)
    yy = yy + 43
    local lv = (UnitLevel and call(UnitLevel, "player")) or 60
    for _, rk in ipairs(FD.ranks or {}) do
      i = i + 1
      local r = o.noteRow(i, GOLD2 .. rk[1] .. " crates|r" .. GREY2 .. "   from level " .. rk[2] .. "|r" .. ((lv < rk[2]) and (RED2 .. "  ·  you're level " .. lv .. "|r") or ""), yy, 26)
      r.st:SetText(GOLD2 .. rk[3] .. "|r / " .. GOLD2 .. rk[4] .. "|r")
      r.st2:SetText("gathered / crafted")
      yy = yy + 28
    end
    for _, qq in ipairs(FD.quests or {}) do
      i = i + 1
      local r = o.noteRow(i, "Quest: " .. qq[1] .. GREY2 .. "   after " .. qq[4] .. "|r", yy, 26)
      r.st:SetText(GOLD2 .. qq[2] .. "|r")
      r.st2:SetText("+" .. qq[3] .. " standing")
      yy = yy + 28
    end
    if FD.bonus then
      i = i + 1
      local ch = FD.bonus.chance or {}
      o.noteRow(i, GREY2 .. FD.bonus.n .. ", a Professions legacy talent with " .. #ch .. " ranks: a " .. table.concat(ch, ", ", 1, math.max(1, #ch - 1)) .. " or " .. (ch[#ch] or "?") .. "% chance that a hand-in pays double.|r", yy, 26)
      yy = yy + 28
    end
    i = i + 1
    o.noteRow(i, GREY2 .. "From guides; the Artisan values aren't confirmed yet. What the game gives you at the hand-in is what counts.|r", yy, 26)
    yy = yy + 28
    -- your camp
    if camp then
      i = i + 1
      local r = header(o, i, "Your camp: " .. camp.n, camp.where .. TR.coords(camp.x, camp.y) .. "  ·  click to mark it on your map", yy)
      r:SetScript("OnClick", function() MF.waypoint(camp.x, camp.y, camp.map, camp.n) end)
      yy = yy + 43
      for _, ln in ipairs({{"Turn in crates", camp.crates}, {"Rewards", camp.rewards}, {"Mount", camp.mount},
          {prof .. " recipes", camp.vendors and camp.vendors[prof]}}) do
        if ln[2] then
          i = i + 1
          local rr = o.noteRow(i, ln[1] .. ": " .. npc(ln[2]), yy, 26)
          local t = ln[2]
          rr:SetScript("OnClick", function() MF.waypoint(t[2], t[3], camp.map, t[1]) end)
          yy = yy + 28
        end
      end
      -- the camp's other rewards
      i = i + 1
      header(o, i, "Other rewards at your camp", "From " .. npc(camp.rewards) .. ", and the mount from " .. npc(camp.mount), yy)
      yy = yy + 43
      local others = MF.items(false)
      if #others > 0 then
        for _, e in ipairs(others) do
          i = i + 1
          local r2 = o.row(i)
          r2:SetPoint("TOPLEFT", 0, -yy)
          r2.icon:SetItem(NS.kit.iconOf(e.id), nil)
          r2.name:SetText(e.it.n or "?")
          r2.l2:SetText((e.it.rep and ("Needs " .. e.it.rep) or "No standing needed") .. (e.it.npc and ("  ·  from " .. e.it.npc) or ""))
          r2.st:SetText(((bal and bal >= e.it.c) and GOLD2 or GREY2) .. e.it.c .. "|r")
          r2.st2:SetText("Merchant's Favor")
          r2.tip = function(self) NS.kit.showItemTip(self, e.id) end
          r2:Show()
          yy = yy + 49
        end
      else
        for _, rwd in ipairs(TD().rewards or {}) do
          i = i + 1
          local r2 = o.noteRow(i, rwd[1] .. GREY2 .. "   " .. (rwd[3] and ("needs " .. rwd[3]) or "no standing needed") .. "|r", yy, 26)
          r2.st:SetText(((bal and bal >= rwd[2]) and GOLD2 or GREY2) .. rwd[2] .. "|r")
          yy = yy + 28
        end
        i = i + 1
        o.noteRow(i, GREY2 .. "Prices from guides. Open the rewards vendor's window for the game's own list.|r", yy, 26)
        yy = yy + 28
      end
    end
    return yy, i
  end

  -- Calculator: what the Favor you want costs, which crates to fill and what to buy
  local function drawCalc(o, prof, i, yy, camp, bal, st)
    local c = MF.cfg()
    if not (FW.target.HasFocus and FW.target:HasFocus()) then FW.target:SetText(tostring(c.target)) end
    FW.bal:SetText("You have " .. (bal and tostring(bal) or "?") .. " Merchant's Favor")
    FW.own.Update()
    local ch = ((MF.FD().bonus or {}).chance or {})[c.bonus]
    FW.bonus:SetLabel("Performance Bonus: " .. (ch and ("rank " .. c.bonus .. ", +" .. ch .. "%") or "off"))
    FW.bonus:SetOn(ch ~= nil)
    FW.cc:ClearAllPoints(); FW.cc:SetPoint("TOPLEFT", 0, -yy); FW.cc:Show()
    yy = yy + 58
    local lv = (UnitLevel and call(UnitLevel, "player")) or 60
    local plan = MF.plan(c.target, {own = c.own, bonus = c.bonus, level = lv})
    MF.last = plan
    -- the answer
    i = i + 1
    local r = o.row(i)
    r:SetPoint("TOPLEFT", 0, -yy); r:SetHeight(58)
    r.icon:SetItem("Interface\\Icons\\INV_Misc_Coin_02", nil)
    if plan.crates == 0 then
      r.name:SetText(GREY2 .. "No crate can be priced yet|r")
      r.l2:SetText((plan.locked > 0 and (tonumber(lv) or 0) < 10) and ("Crates open from level 10; you're level " .. lv .. ".") or "Scan the auction house so the materials have prices, then calculate again.")
    else
      r.name:SetText(GOLD2 .. math.floor(plan.got + 0.5) .. " Merchant's Favor for " .. NS.money(plan.total) .. "|r")
      r.l2:SetText(NS.money(plan.per) .. " per Merchant's Favor  ·  " .. plan.crates .. " crate" .. (plan.crates == 1 and "" or "s") ..
        (plan.mult > 1 and ("  ·  counts the Performance Bonus as +" .. plan.chance .. "%") or "") ..
        (plan.short and (RED2 .. "  ·  short of " .. plan.target .. ": no more crates have prices|r") or ""))
      local pr = plan.priced
      local notes = {}
      if pr.sell + pr.none > 0 then table.insert(notes, (pr.sell + pr.none) .. " material" .. ((pr.sell + pr.none) == 1 and "" or "s") .. " at what they sell to a vendor for (scan the auction house for real prices)") end
      if plan.crateUnpriced > 0 then table.insert(notes, "plus " .. plan.crateUnpriced .. " crate" .. (plan.crateUnpriced == 1 and "" or "s") .. " to find or buy, not in the total") end
      if plan.locked > 0 then table.insert(notes, plan.locked .. " crate kinds need a higher level") end
      r.l3:SetText(GREY2 .. (#notes > 0 and table.concat(notes, "  ·  ") or "Prices from vendors and your last auction house scan.") .. "|r")
      r.st:SetText(GOLD2 .. NS.money(plan.total) .. "|r")
      r.st2:SetText("to buy")
    end
    r:Show()
    yy = yy + 61
    local function nm(id) return (PROF.matName(id)) end
    -- crates to fill
    if #plan.use > 0 then
      i = i + 1
      header(o, i, "Crates to fill", nil, yy)
      yy = yy + 28
      for _, u in ipairs(plan.use) do
        i = i + 1
        local rr = o.row(i)
        rr:SetPoint("TOPLEFT", 0, -yy)
        rr.icon:SetItem(NS.kit.iconOf(u.by[1].op[1]), nil)
        rr.name:SetText(u.n .. " x " .. u.kd.k.n .. GREY2 .. "   " .. (u.kd.crafted and "crafted" or "gathered") .. "|r")
        local parts = {}
        for _, b in ipairs(u.by) do table.insert(parts, b.n .. " with " .. b.op[2] .. " " .. nm(b.op[1])) end
        rr.l2:SetText(table.concat(parts, "  ·  "))
        rr.l3:SetText(GREY2 .. math.floor(u.f + 0.5) .. " Merchant's Favor|r")
        rr.st:SetText(NS.money(u.cost))
        rr.st2:SetText(NS.money(u.f > 0 and u.cost / u.f or 0) .. " per Favor")
        rr:Show()
        yy = yy + 49
      end
    end
    -- shopping list
    if #plan.shop > 0 then
      i = i + 1
      local names, nBuy = {}, 0
      for _, s in ipairs(plan.shop) do if s.buy > 0 then nBuy = nBuy + 1; table.insert(names, nm(s.id)) end end
      local h = header(o, i, "Shopping list", nBuy > 0 and ("Click here to search the auction house for the " .. nBuy .. " material" .. (nBuy == 1 and "" or "s") .. " to buy.") or "Everything is in your bags and bank.", yy)
      if nBuy > 0 then
        h:SetScript("OnClick", function()
          local ok, why = false, nil
          if NS.ahSearch then ok, why = NS.ahSearch(names) end
          if not ok and NS.say then pcall(NS.say, tostring(why or ""):find("open the auction house") and "Open the auction house first, then click the shopping list again." or "The auction house search needs an auction house scanning addon with a shopping search, and none is loaded.") end
        end)
      end
      yy = yy + 43
      for _, s in ipairs(plan.shop) do
        i = i + 1
        local rr = o.row(i)
        rr:SetPoint("TOPLEFT", 0, -yy)
        local n, q = PROF.matName(s.id)
        rr.icon:SetItem(NS.kit.iconOf(s.id), q)
        rr.name:SetText(NS.kit.qhex(q or 1) .. n .. "|r")
        local bits = {}
        if s.buy > 0 then table.insert(bits, "Buy " .. s.buy .. " at " .. NS.money(s.each) .. " each" .. ((s.how == "vendor") and " from a vendor" or ((s.how == "ah") and " (auction house)" or " (vendor sell price)"))) end
        if s.took > 0 then table.insert(bits, GREEN2 .. s.took .. " from your bags and bank|r") end
        rr.l2:SetText(table.concat(bits, "  ·  "))
        rr.st:SetText(s.buy > 0 and NS.money(s.buy * s.each) or (GREEN2 .. "have|r"))
        rr.tip = function(self) NS.kit.showItemTip(self, s.id) end
        rr:SetScript("OnClick", function() o.linkIt(s.id) end)
        rr:Show()
        yy = yy + 49
      end
    end
    -- every crate compared
    i = i + 1
    header(o, i, "All crates compared", "Cheapest Merchant's Favor first, at market prices: the cheapest material each crate takes.", yy)
    yy = yy + 43
    for _, e in ipairs(plan.cmp) do
      local kd = e.kd
      i = i + 1
      local rr = o.row(i)
      rr:SetPoint("TOPLEFT", 0, -yy)
      local first = kd.k.o and kd.k.o[e.j or 1]
      rr.icon:SetItem(first and NS.kit.iconOf(first[1]) or "Interface\\Icons\\INV_Crate_01", nil)
      rr.name:SetText(kd.k.n .. GREY2 .. "   " .. math.floor(kd.ef * 100 + 0.5) / 100 .. " Merchant's Favor|r")
      local parts = {}
      for j, op in ipairs(kd.k.o or {}) do
        local p = PROF.price(op[1])
        local s = op[2] .. " " .. nm(op[1]) .. " " .. ((p and p > 0) and NS.money(p * op[2]) or "no price")
        table.insert(parts, (j == e.j) and (GOLD2 .. s .. "|r") or s)
      end
      rr.l2:SetText(table.concat(parts, "  ·  "))
      rr.l3:SetText(kd.ok and (GREY2 .. kd.k.t .. ", from level " .. kd.lv .. "|r") or (RED2 .. "Needs level " .. kd.lv .. "|r"))
      rr.st:SetText(e.per and NS.money(e.per) or (GREY2 .. "no price|r"))
      rr.st2:SetText(e.per and "per Favor" or "")
      rr:Show()
      yy = yy + 49
    end
    return yy, i
  end

  local function draw(o, prof)
    if not FW.top then build(o) end
    o.bShow:Hide(); o.bSort:Hide()
    local c = MF.cfg()
    if c.view ~= "recipes" then o.box:Hide() end
    FW.top:ClearAllPoints(); FW.top:SetPoint("TOPLEFT", (c.view == "recipes") and 244 or 16, -98); FW.top:Show()
    for k, b in pairs(FW.view) do b:SetOn(k == c.view) end
    local camp = MF.camp()
    local bal = MF.balance()
    local st = MF.standing()
    local yy, i = topRow(o, camp, bal, st)
    if c.view == "overview" then yy, i = drawOverview(o, prof, i, yy, camp, bal, st)
    elseif c.view == "calc" then yy, i = drawCalc(o, prof, i, yy, camp, bal, st)
    else yy, i = drawRecipes(o, prof, i, yy, camp, bal, st) end
    o.used = i
    return yy
  end

  PROF.addTab("favor", "Merchant's Favor", {short = "Favor", draw = draw, hide = hideAll, after = "profit"})

  -- read a vendor's window when it opens, and redraw when your balance or standing changes
  local ev = CreateFrame("Frame")
  for _, e in ipairs({"MERCHANT_SHOW", "MERCHANT_UPDATE", "CURRENCY_DISPLAY_UPDATE", "UPDATE_FACTION"}) do pcall(ev.RegisterEvent, ev, e) end
  MF.ev = ev
  local due = false
  ev:SetScript("OnEvent", function(_, event)
    if due then return end
    due = true
    local function run()
      due = false
      local okk, n = true, 1
      if event == "MERCHANT_SHOW" or event == "MERCHANT_UPDATE" then okk, n = pcall(MF.scanMerchant) end
      local pg = PROF.page
      if okk and n and n > 0 and pg and pg.P and pg.P:IsShown() and pg.tab == "favor" then pg.draw() end
    end
    if C_Timer and C_Timer.After then C_Timer.After(0.3, run) else run() end
  end)
end

-- ================================================================ Guide (3.24.0)
-- Leon's Academy: the Professions page's Guide tab: where to level Herbalism, Mining, Skinning, Fishing and Cooking, and
-- Lockpicking for rogues (its own entry in the list, with no recipes and so no other tabs). The steps come from
-- tools/guides.json (sources in docs/research/gathering-guides.md); your skill, your faction and what you have in bags
-- and bank come from the game, and mark the step you're on.
do
  local PROF = NS.prof
  local GREEN2, GOLD2, GREY2 = "|cff4fe0a0", "|cffffd35a", "|cffaaaaaa"
  local GD = {}
  PROF.guide = GD
  local COMBO = "Fishing and Cooking"
  local function DD() return (Bulwark_Data and Bulwark_Data.guides) or {list = {}} end
  function GD.of(prof) return prof and DD().list and DD().list[prof] or nil end
  function GD.has(prof) return GD.of(prof) ~= nil end
  -- the guide a profession's tab shows: its own, or the combined one for Fishing and Cooking once picked
  function GD.current(prof)
    if (prof == "Fishing" or prof == "Cooking") and GD.combo and GD.has(COMBO) then return COMBO end
    return prof
  end
  function GD.faction()
    if GD.fac then return GD.fac end
    local ok, f = pcall(UnitFactionGroup or function() end, "player")
    return (ok and f == "Horde") and "Horde" or "Alliance"
  end
  -- where you are in a step: "done", "here", "ahead", or nil when the skill isn't learned
  function GD.state(step, prof)
    local s = PROF.skill(step.k or prof)
    if not s then return nil end
    local r = math.max(1, s.r or 0)
    if r >= step.r[2] then return "done" end
    return r >= step.r[1] and "here" or "ahead"
  end
  local function mine(f) return f == nil or f == GD.faction() end
  -- a guide's lines for your faction: a string, or {faction, string}
  local function linesOf(list, out)
    for _, d in ipairs(list or {}) do
      if type(d) == "string" then table.insert(out, d) elseif mine(d[1]) then table.insert(out, d[2]) end
    end
    return out
  end
  local function placesOf(list, out)
    for _, z in ipairs(list or {}) do
      if mine(z[3]) then table.insert(out, GOLD2 .. z[1] .. "|r" .. ((z[2] or "") ~= "" and (": " .. z[2]) or "")) end
    end
    return out
  end
  -- materials in a line, each with how many you have once you have any (green when that's enough)
  local function matsOf(list)
    local t = {}
    for j = 1, #list, 2 do
      local id, n = list[j], list[j + 1]
      local have = PROF.have(id)
      table.insert(t, n .. " " .. (PROF.matName(id)) .. (have > 0 and ((have >= n and GREEN2 or GREY2) .. " (have " .. have .. ")|r") or ""))
    end
    return table.concat(t, ", ")
  end
  -- what a step gathers, with the skill each needs; the ones above your skill are grey
  local function gathersOf(step, prof)
    local s = PROF.skill(step.k or prof)
    local t = {}
    for _, g in ipairs(step.g or {}) do
      local n = PROF.matName(g[1])
      local txt = n .. ((g[2] or 1) > 1 and (" " .. g[2]) or "")
      table.insert(t, (s and g[2] and s.r < g[2]) and (GREY2 .. txt .. "|r") or txt)
    end
    return table.concat(t, ", ")
  end
  function GD.stepLines(step, prof)
    local out = {}
    if step.train then table.insert(out, GREEN2 .. "Train first:|r " .. step.train) end
    if step.g then table.insert(out, GREY2 .. (step.gl or "Gather") .. ":|r " .. gathersOf(step, prof)) end
    if step.buy then table.insert(out, GREY2 .. "Needs:|r " .. matsOf(step.buy) .. (step["or"] and (GREY2 .. "  or  |r" .. matsOf(step["or"])) or "")) end
    linesOf(step.d, out)
    placesOf(step.z, out)
    return out
  end

  -- ---------------------------------------------------------------- the tab
  local W = {blocks = {}}
  GD.W = W
  local function hideAll()
    if W.top then W.top:Hide() end
    for _, b in ipairs(W.blocks) do b:Hide() end
  end
  local function block(o, i)
    local b = W.blocks[i]
    if b then return b end
    local K = NS.kit
    local C, w = K.C, o.rowW
    b = CreateFrame("Frame", nil, o.body)
    b:SetWidth(w)
    b.bg = K.tex(b, "BACKGROUND", {1, 1, 1}, 0.03); b.bg:SetAllPoints()
    b.mark = K.tex(b, "ARTWORK", C.line); b.mark:SetPoint("TOPLEFT"); b.mark:SetPoint("BOTTOMLEFT"); b.mark:SetWidth(3)
    b.icon = K.itemIcon(b, 28); b.icon:SetPoint("TOPLEFT", 10, -8)
    b.n = K.text(b, 12, C.text)
    b.v = K.text(b, 11, C.text); b.v:SetPoint("TOPRIGHT", -10, -8); b.v:SetWidth(110); b.v:SetJustifyH("RIGHT")
    b.d = K.text(b, 11, C.text); b.d:SetWordWrap(true)
    if b.d.SetSpacing then b.d:SetSpacing(2) end
    W.blocks[i] = b
    return b
  end
  local function build(o)
    local K = NS.kit
    local top = CreateFrame("Frame", nil, o.box:GetParent())
    top:SetSize(586, 22); top:SetPoint("TOPLEFT", 16, -98)
    W.top = top
    W.fac = K.button(top, "Alliance", 120, 22); W.fac:SetPoint("LEFT", 0, 0)
    W.fac:SetScript("OnClick", function() GD.fac = GD.faction() == "Horde" and "Alliance" or "Horde"; o.list:Top(); o.draw() end)
    W.solo = K.button(top, "Fishing only", 130, 22); W.solo:SetPoint("LEFT", 240, 0)
    W.solo:SetScript("OnClick", function() GD.combo = false; o.list:Top(); o.draw() end)
    W.both = K.button(top, "Fishing and Cooking together", 208, 22); W.both:SetPoint("LEFT", 374, 0)
    W.both:SetScript("OnClick", function() GD.combo = true; o.list:Top(); o.draw() end)
  end

  function GD.draw(o, prof)
    if not W.top then build(o) end
    for _, f in ipairs(o.filters) do f:Hide() end
    local cur = GD.current(prof)
    local g = GD.of(cur)
    W.top:Show()
    W.fac:SetLabel("Faction: " .. GD.faction())
    local two = (prof == "Fishing" or prof == "Cooking") and GD.has(COMBO)
    W.solo:SetShown(two and true or false); W.both:SetShown(two and true or false)
    W.solo:SetLabel(prof .. " only"); W.solo:SetOn(cur ~= COMBO); W.both:SetOn(cur == COMBO)
    local yy, i, w = 0, 0, o.rowW
    GD.shown = {}
    -- a block: a title (with a value on the right) over wrapped lines, as tall as its text. Not body: a heading.
    local function B(title, value, body, icon, state)
      i = i + 1
      local b = block(o, i)
      local x = icon and 48 or 10
      b.n:ClearAllPoints(); b.n:SetPoint("TOPLEFT", x, -8); b.n:SetWidth(w - x - (value and 124 or 10)); b.n:SetText(title)
      b.v:SetText(value or "")
      b.d:ClearAllPoints(); b.d:SetPoint("TOPLEFT", x, -25); b.d:SetWidth(w - x - 10)
      local txt = body and table.concat(body, "\n") or ""
      b.d:SetText(txt)
      b.icon:SetShown(icon and true or false)
      if icon then b.icon:SetItem(icon, 1) end
      b.mark:SetShown(state == "here")
      b.bg:SetAlpha(body and 1 or 0)
      b:SetAlpha(state == "done" and 0.55 or 1)
      local h = 26
      if txt ~= "" then h = 25 + NS.textHeight(b.d, txt, 11, w - x - 10) + 9 end
      if icon then h = math.max(h, 44) end
      b:SetHeight(h)
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, -yy)
      b:Show()
      table.insert(GD.shown, {n = title, v = value or "", d = txt, top = yy, h = h, state = state})
      yy = yy + h + (body and 4 or 2)
    end
    local function H(t) B(GOLD2 .. t .. "|r") end
    local function steps(list)
      for _, s in ipairs(list or {}) do
        if mine(s.f) then
          local st = GD.state(s, cur)
          local word = st == "here" and (GREEN2 .. "You're here|r") or st == "done" and (GREY2 .. "Done|r") or ""
          local icon = s.i and NS.kit.iconOf(s.i) or ("Interface\\Icons\\" .. (g.icon or "INV_Misc_QuestionMark"))
          B(GOLD2 .. s.r[1] .. "-" .. s.r[2] .. "|r  " .. (s.k and (GREY2 .. s.k .. ":|r ") or "") .. s.t, word, GD.stepLines(s, cur), icon, st)
        end
      end
    end
    B("Before you start", nil, linesOf(g.start, {}))
    H("Where to level")
    steps(g.steps)
    local q = g.quest or (g.questFrom and (GD.of(g.questFrom) or {}).quest)
    if q then
      local t = {}
      if q.buy then table.insert(t, matsOf(q.buy)) end
      linesOf(q.d, t); placesOf(q.z, t)
      B(q.t, nil, t)
    end
    if g.alt then
      H(g.alt.t)
      B("Shopping list", nil, {matsOf(g.alt.buy), GREY2 .. g.alt.sub .. "|r"})
      steps(g.alt.steps)
    end
    if g.bonus then
      local t = {}
      for _, x in ipairs(g.bonus) do table.insert(t, (x[2] ~= "" and (GREEN2 .. x[2] .. "|r  ") or "") .. x[1] .. GREY2 .. ": " .. x[3] .. "|r") end
      B("Gear that helps", nil, t)
    end
    local tr = g.trainers and g.trainers[GD.faction()]
    if tr then
      local t = placesOf(tr, {})
      if g.isle then table.insert(t, g.isle) end
      B("Trainers", nil, t)
    end
    B(GREY2 .. "Facts from " .. tostring(DD().source) .. "'s WoW: Forever guide, in our own words.|r")
    for k = i + 1, #W.blocks do W.blocks[k]:Hide() end
    o.used = 0
    return yy
  end

  PROF.addTab("guide", "Guide", {draw = GD.draw, hide = hideAll, after = "skillup", only = GD.has})
end
