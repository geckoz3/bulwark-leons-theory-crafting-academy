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
  local have = (mode == "wear") and en[k] or DB.ench[k]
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
        GameTooltip:AddLine((o.mode == "wear" and "On it now: " or "Planned: ") .. (he and (GREEN .. he.n .. "|r") or (s.have and ("enchant " .. s.have) or (GREY .. "no enchant|r"))), 1, 1, 1, true)
        if s.best then GameTooltip:AddLine("Best for your goal: " .. s.best.e.n .. " (" .. statText(s.best.e) .. ")", 1, 0.83, 0.35, true)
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
  o.bBest = K.button(doll, "Best for every slot", 140, 22, true); o.bBest:SetPoint("BOTTOMLEFT", 14, 12)
  o.bBest:SetScript("OnClick", function()
    -- (2.9.39) only enchants: the view stays where it is, and on Equipped they fit what you wear
    local items = o.mode == "wear" and (NS.equippedKeys()) or nil
    -- (2.9.58) your theory's items, and what you wear where it has none
    if not items then
      local eqk = NS.equippedKeys()
      items = {}
      for _, sl in ipairs(NS.SLOTS) do items[sl.k] = NS.DB().plan[sl.k] or eqk[sl.k] end
    end
    local n = NS.ui and NS.ui.planBestEnchants and NS.ui.planBestEnchants(items) or 0
    o.keepSim()
    NS.say(string.format("planned the best enchant for your goal on %d slots.", n))
    NS.refreshAll()
  end)
  o.bCopy = K.button(doll, "Plan what I have on", 140, 22); o.bCopy:SetPoint("LEFT", o.bBest, "RIGHT", 6, 0)
  o.bCopy:Hide()  -- (2.9.58) gone from the page: the plan is what you want, not what you wear
  o.bCopy:SetScript("OnClick", function()
    local DB = NS.DB()
    local _, en = NS.equippedKeys()
    local n = 0
    for _, s in ipairs(NS.SLOTS) do if en[s.k] and E()[en[s.k]] then DB.ench[s.k] = en[s.k]; n = n + 1 end end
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
    NS.DB().ench[o.sel] = nil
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
    local DB, goal = NS.DB(), NS.W.current()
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
      local pname = pk and I[pk] and I[pk].n or "nothing planned"
      o.note:SetText("On now: " .. wname .. "  ·  " .. (we and (GREEN .. we.n .. "|r") or (en[k] and "an enchant" or (GREY .. "no enchant|r")))
        .. "\nPlanned: " .. pname .. "  ·  " .. (pe and (GREEN .. pe.n .. "|r") or (GREY .. "none|r"))
        .. "\n" .. GREY .. "Every enchant that fits " .. (pk and "the planned item" or "it") .. ", best for your goal first. Click one to plan it.|r")
      -- the enchants for the planned item (or what you wear when nothing is planned)
      local cl = choices(k, pk or wk, goal)
      if #cl == 0 then H("Nothing to enchant on this slot") end
      for i, c in ipairs(cl) do
        local tags = {}
        if en[k] == c.id then table.insert(tags, GREEN .. "on now|r") end
        if DB.ench[k] == c.id then table.insert(tags, "|cfff48cbaplanned|r") end
        R((i == 1 and (GOLD .. "Best  |r") or "") .. K.qhex(c.e.q or 1) .. c.e.n .. "|r",
          statText(c.e) .. (c.e.src and (GREY .. "  ·  " .. c.e.src .. "|r") or ""),
          string.format("%.1f", c.v), table.concat(tags, " "), DB.ench[k] == c.id,
          function()
            DB.ench[k] = c.id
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
        R(GREY .. "Nothing: every planned enchant is on you|r", "Plan enchants here or with Best for every slot.", "", "", false, nil)
      end
    end
    for i = ri + 1, #rows do rows[i]:Hide() end
    for i = hi + 1, #heads do heads[i]:Hide() end
    list:SetContentHeight(y + 8)
  end
  P.Refresh = function() o.draw() end
  return o
end
