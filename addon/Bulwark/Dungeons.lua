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

-- ---------------------------------------------------------------- Gear Hunter (2.9.97)
-- What to farm, in one list: your plan (high), your goal's BiS and its top 15 from every dungeon, what you marked Hunt
-- and your other specs' gear, all of it only while you don't have it. Each item gets a priority score; a dungeon's value
-- is the score of each item times its drop chance, summed, so the best run is the one with the most of what matters per
-- clear. (Before 2.9.97 the goal's picks only showed on the Dungeons page and Gear Hunter listed your plan alone.)
local H = {}
NS.hunt = H
-- the score of each reason, highest first: in your plan, BiS, ranked in your goal's top 15, hunted, another spec's
H.SCORE = {plan = 3, bis = 2.5, hunt = 1, spec = 1, low = 0.3}
function H.rankScore(n) return 2.2 - 0.08 * math.min(15, n) end
-- High, Medium or Low, from the score
function H.level(score)
  if score >= 2.5 then return "High", GREEN end
  if score >= 1.5 then return "Medium", GOLD end
  return "Low", GREY
end
local NONDUNGEON = {["World drops"] = true, Quests = true, Crafting = true, Vendors = true, Reputation = true, PvP = true}
-- why you want an item, and its score: plan and hunt from your saved lists (priority set on Character wins), then the goal
local function reason(x, cx, w, DB)
  local score, why = 0, nil
  for _, k in ipairs(x.keys) do
    local p = w[k]
    if p then
      local s = (p == "h" and H.SCORE.plan) or (p == "l" and H.SCORE.hunt) or H.SCORE.low
      local y = cx.plan[k] and "Plan" or ((DB.stars or {})[k] and "Hunted") or "Other spec"
      if s > score then score, why = s, y end
    end
  end
  if x.use and x.bis and H.SCORE.bis > score then score, why = H.SCORE.bis, "BiS" end
  if x.use and x.rank and H.rankScore(x.rank) > score then score, why = H.rankScore(x.rank), "#" .. x.rank .. " " .. cx.gname end
  return score, why
end
-- every item worth farming, by dungeon: {{n, inst, d, items = {...}, ev, exp, need, high, cleared}, ...}, best first.
-- picks = false leaves out the goal's picks (your plan, hunted and other specs only)
function H.groups(picks)
  local DB = NS.DB()
  local cx = context()
  local w = NS.wanted and NS.wanted() or {}
  local groups, seenKey, list = {}, {}, {}
  local function group(n, inst, d)
    local g = groups[n]
    if not g then g = {n = n, inst = inst, d = d, items = {}, ev = 0, exp = 0, high = 0, need = 0}; groups[n] = g end
    return g
  end
  for _, d in ipairs(NS.D.dungeons or {}) do
    local byId = {}
    for _, b in ipairs(d.b) do
      for _, e in ipairs(b.i) do
        local x = NS.dungeonItem(e[1], cx)
        if x and not x.have then
          for _, k in ipairs(x.keys) do seenKey[k] = true end
          local score, why = reason(x, cx, w, DB)
          if why and (picks ~= false or why == "Plan" or why == "Hunted" or why == "Other spec") then
            local cur = byId[e[1]]
            local p = e[2] and e[2] >= 0 and e[2] or nil
            if not cur then
              x.base = e[3]
              cur = {key = x.key, it = x.it, x = x, score = score, why = why, chance = p, boss = b.n, g = d.n}
              byId[e[1]] = cur
              table.insert(group(d.n, true, d).items, cur)
            elseif p and (not cur.chance or p > cur.chance) then
              cur.chance, cur.boss = p, b.n
            end
          end
        end
      end
    end
  end
  -- what you want from elsewhere: quests, crafting, vendors, world drops (grouped as the item data groups them)
  for key, p in pairs(w) do
    local it = NS.I[key]
    if it and not seenKey[key] and not (DB.owned or {})[key] then
      local x = NS.dungeonItem(it.id, cx)
      if x and not x.have then
        local score, why = reason(x, cx, w, DB)
        if why then
          local g = group(it.g or "World drops", not NONDUNGEON[it.g or "World drops"])
          local dup = false
          for _, e in ipairs(g.items) do if e.it.id == it.id then dup = true end end
          if not dup then table.insert(g.items, {key = key, it = it, x = x, score = score, why = why, chance = it.p, g = g.n}) end
        end
      end
    end
  end
  local lr = NS.lastReset and NS.lastReset() or 0
  for _, g in pairs(groups) do
    for _, e in ipairs(g.items) do
      local c = e.chance and math.max(e.chance, 0.05) / 100 or nil
      g.ev = g.ev + e.score * (c or 0.15)
      g.exp = g.exp + (c or 0)
      g.need = g.need + 1
      if e.score >= 2.5 then g.high = g.high + 1 end
    end
    table.sort(g.items, function(a, b)
      if a.score ~= b.score then return a.score > b.score end
      if (a.chance or -1) ~= (b.chance or -1) then return (a.chance or -1) > (b.chance or -1) end
      return a.it.n < b.it.n
    end)
    g.cleared = g.inst and ((DB.cleared or {})[g.n] or 0) >= lr
    -- the old farm list's fields: each item's priority key (h, l, d)
    for _, e in ipairs(g.items) do e.p = e.score >= 2.5 and "h" or (e.score >= 1 and "l" or "d") end
    if #g.items > 0 then table.insert(list, g) end
  end
  table.sort(list, function(a, b)
    if a.inst ~= b.inst then return a.inst end
    if a.cleared ~= b.cleared then return not a.cleared end
    if a.ev ~= b.ev then return a.ev > b.ev end
    return a.n < b.n
  end)
  return list, cx
end
-- the top items to farm across every dungeon you haven't cleared today: highest score, then best drop chance
function H.top(list, n)
  local all, seen = {}, {}
  for _, g in ipairs(list) do
    if g.inst and not g.cleared then
      for _, e in ipairs(g.items) do
        local s = seen[e.it.id]
        if not s then seen[e.it.id] = #all + 1; table.insert(all, e)
        elseif (e.chance or -1) > (all[s].chance or -1) then all[s] = e end
      end
    end
  end
  table.sort(all, function(a, b)
    if a.score ~= b.score then return a.score > b.score end
    if (a.chance or -1) ~= (b.chance or -1) then return (a.chance or -1) > (b.chance or -1) end
    return a.it.n < b.it.n
  end)
  local out = {}
  for i = 1, math.min(n or 10, #all) do out[i] = all[i] end
  return out
end
-- the launcher's Best run and /lab cleared go by the same list
NS.farmGroups = function() return (H.groups(NS.DB().cfg.huntPicks ~= false)) end

function NS.makeHunterPage(K, P, W0, H0)
  local C, text, card, label, button, tex, border = K.C, K.text, K.card, K.label, K.button, K.tex, K.border
  local PINK = K.PINK
  local open = {}
  -- the best run: its name, what it holds for you, Mark cleared and its top items
  local hero = card(P, W0, 96, C.card2)
  hero:SetPoint("TOPLEFT")
  local glow = tex(hero, "ARTWORK", C.gold, 0.9)
  glow:SetPoint("TOPLEFT"); glow:SetPoint("BOTTOMLEFT"); glow:SetWidth(3)
  local heroL = label(hero, "Best run right now")
  heroL:SetPoint("TOPLEFT", 18, -12)
  local heroN = text(hero, 26, C.gold, "", K.TITLEFONT)
  heroN:SetPoint("TOPLEFT", 18, -28)
  local heroI = text(hero, 12, C.text)
  heroI:SetPoint("TOPLEFT", 18, -66)
  local heroB = button(hero, "Mark cleared", 116, 26, true)
  heroB:SetPoint("RIGHT", -18, 0)
  local heroIcons = {}
  for i = 1, 6 do
    local ic = K.itemIcon(hero, 34)
    ic:SetPoint("RIGHT", heroB, "LEFT", -16 - (i - 1) * 38, 0)
    ic:EnableMouse(true)
    ic:SetScript("OnEnter", function(self) if self.id then K.showItemTip(self, self.id) end end)
    ic:SetScript("OnLeave", K.hideTip)
    heroIcons[i] = ic
  end
  -- the bar: what counts, and the score key
  local bar = CreateFrame("Frame", nil, P)
  bar:SetSize(W0, 26)
  bar:SetPoint("TOPLEFT", 0, -102)
  local fPicks = button(bar, "Goal picks", 96, 22)
  fPicks.t:SetFont(K.FONT, 10, "")
  fPicks:SetPoint("LEFT", 0, 0)
  fPicks:SetScript("OnClick", function() local c = NS.DB().cfg; c.huntPicks = (c.huntPicks == false) and nil or false; NS.refreshAll() end)
  fPicks:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Goal picks")
    GameTooltip:AddLine("On: your goal's BiS and its top 15 from every dungeon are hunted too, after your plan. Off: your plan, what you marked Hunt and your other specs' gear only.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  fPicks:SetScript("OnLeave", K.hideTip)
  local key = text(bar, 10, C.mute)
  key:SetPoint("LEFT", fPicks, "RIGHT", 12, 0)
  key:SetWidth(W0 - 120)
  key:SetText("Sorted by priority: " .. GREEN .. "Plan|r and " .. GOLD .. "BiS|r first, then your goal's ranks (#1 to #15), then Hunted and other specs. A dungeon's place is each item's priority times its drop chance.")
  key:SetWordWrap(false)

  local list = K.scroller(P, W0, H0 - 134)
  list:SetPoint("TOPLEFT", 0, -134)
  local hPool, gPool, iPool, mPool = {}, {}, {}, {}
  local function sect(i)
    local t = hPool[i]
    if t then t:Show() return t end
    t = label(list.child, "")
    hPool[i] = t
    return t
  end
  local function gHead(i)
    local r = gPool[i]
    if r then r:Show() return r end
    r = CreateFrame("Frame", nil, list.child)
    r:SetSize(W0 - 10, 30)
    r.bg = tex(r, "BACKGROUND", C.card2); r.bg:SetAllPoints()
    border(r, C.line, 0.2)
    r.n = text(r, 14, C.text); r.n:SetPoint("LEFT", 12, 0)
    r.info = text(r, 11, C.mute); r.info:SetPoint("LEFT", r.n, "RIGHT", 12, 0)
    r.clr = button(r, "Mark cleared", 92, 20); r.clr.t:SetFont(K.FONT, 10, ""); r.clr:SetPoint("RIGHT", -8, 0)
    r.go = button(r, "Dungeon", 64, 20); r.go.t:SetFont(K.FONT, 10, ""); r.go:SetPoint("RIGHT", r.clr, "LEFT", -6, 0)
    r.go:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Open on the Dungeons page"); GameTooltip:AddLine("Every boss, its loot and drop chances.", 1, 1, 1, true); GameTooltip:Show() end)
    r.go:SetScript("OnLeave", K.hideTip)
    gPool[i] = r
    return r
  end
  local function iRow(i)
    local r = iPool[i]
    if r then r:Show() return r end
    r = CreateFrame("Frame", nil, list.child)
    r:SetSize(W0 - 10, 24)
    r.icon = K.itemIcon(r, 20); r.icon:SetPoint("LEFT", 14, 0)
    r.icon:EnableMouse(true)
    r.icon:SetScript("OnEnter", function(self) if self.id then K.showItemTip(self, self.id) end end)
    r.icon:SetScript("OnLeave", K.hideTip)
    r.n = text(r, 12, C.text); r.n:SetPoint("LEFT", r.icon, "RIGHT", 8, 0); r.n:SetWidth(232); r.n:SetWordWrap(false)
    r.w = text(r, 11, C.mute); r.w:SetPoint("LEFT", 280, 0); r.w:SetWidth(250); r.w:SetWordWrap(false)
    r.why = text(r, 11, C.text); r.why:SetPoint("LEFT", 536, 0); r.why:SetWidth(120); r.why:SetWordWrap(false)
    r.p = text(r, 11, C.mute); r.p:SetPoint("RIGHT", -118, 0); r.p:SetJustifyH("RIGHT")
    r.lv = text(r, 11, C.mute); r.lv:SetPoint("RIGHT", -54, 0); r.lv:SetJustifyH("RIGHT")
    r.farm = button(r, "Hunt", 38, 18); r.farm.t:SetFont(K.FONT, 10, ""); r.farm:SetPoint("RIGHT", -8, 0)
    iPool[i] = r
    return r
  end
  local function more(i)
    local b = mPool[i]
    if b then b:Show() return b end
    b = CreateFrame("Button", nil, list.child)
    b:SetSize(W0 - 10, 20)
    local hl = tex(b, "HIGHLIGHT", {1, 1, 1}, 0.05); hl:SetAllPoints()
    b.t = text(b, 11, C.gold); b.t:SetPoint("LEFT", 42, 0)
    mPool[i] = b
    return b
  end
  local function pct(p)
    if not p then return "" end
    if p < 0.1 then return "under 0.1%" end
    return NS.f1(p):gsub("%.0$", "") .. "%"
  end
  P.rows = iPool

  function P:Refresh()
    local DB = NS.DB()
    local picks = DB.cfg.huntPicks ~= false
    fPicks:SetOn(picks)
    local groups, cx = H.groups(picks)
    P.groups = groups
    heroL:SetText(string.upper(NS.sim and NS.sim.on() and ("Best run right now  ·  for your sim, " .. NS.sim.name()) or "Best run right now"))
    local best
    for _, g in ipairs(groups) do if g.inst and not g.cleared and g.need > 0 then best = g break end end
    P.best = best
    if best then
      heroN:SetText(best.n)
      heroI:SetText(string.format("%d high priority  ·  about %s wanted drops per clear  ·  %d item%s to get", best.high, NS.f1(best.exp), best.need, best.need == 1 and "" or "s"))
      heroB:Show()
      heroB:SetScript("OnClick", function() DB.cleared[best.n] = NS.now(); NS.refreshAll() end)
      for i = 1, 6 do
        local e = best.items[i]
        if e then heroIcons[i]:Show(); heroIcons[i]:SetItem(K.iconOf(e.it.id), e.it.q); heroIcons[i].id = e.it.id else heroIcons[i]:Hide() end
      end
    else
      heroN:SetText("Nothing left to hunt")
      heroI:SetText("You have everything your plan and goal want from dungeons, or every dungeon is cleared for today.")
      heroB:Hide()
      for i = 1, 6 do heroIcons[i]:Hide() end
    end

    local y, ns, ng, ni, nm = 0, 0, 0, 0, 0
    local function head(s)
      ns = ns + 1
      local t = sect(ns)
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", 4, -y - 6); t:SetText(string.upper(s))
      y = y + 24
    end
    local function item(e, where)
      ni = ni + 1
      local r = iRow(ni)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
      r.icon:SetItem(K.iconOf(e.it.id), e.it.q); r.icon.id = e.it.id
      r.n:SetText(K.qhex(e.it.q) .. ((e.x and e.x.base) or e.it.n) .. "|r")
      r.w:SetText(where)
      local why = e.why or ""
      local col = (why == "Plan" and PINK) or (why == "BiS" and GOLD) or (why:sub(1, 1) == "#" and "|cffffffff") or GREY
      r.why:SetText(col .. why .. "|r")
      r.p:SetText(pct(e.chance))
      local lv, lc = H.level(e.score)
      r.lv:SetText(lc .. lv .. "|r")
      local starred = false
      for _, k in ipairs(e.x and e.x.keys or {e.key}) do if DB.stars[k] then starred = true end end
      r.farm:SetOn(starred)
      r.farm:SetScript("OnClick", function()
        if starred then for _, k in ipairs(e.x and e.x.keys or {e.key}) do DB.stars[k] = nil end else DB.stars[e.key] = true end
        NS.refreshAll()
      end)
      y = y + 24
    end
    -- the top 10 across every dungeon you can still run today
    local top = H.top(groups, 10)
    P.top = top
    if #top > 0 then
      head("Top " .. #top .. " to farm  ·  " .. cx.gname)
      for _, e in ipairs(top) do item(e, e.g .. (e.boss and (GREY .. "  ·  " .. e.boss .. "|r") or "")) end
      y = y + 6
    end
    head("By dungeon  ·  best first")
    for _, g in ipairs(groups) do
      ng = ng + 1
      local h = gHead(ng)
      h:ClearAllPoints(); h:SetPoint("TOPLEFT", 0, -y)
      h.n:SetText((g.cleared and GREY or (g == best and GOLD or "|cffffffff")) .. g.n .. "|r")
      local bits = {string.format("%d to get", g.need)}
      if g.high > 0 then table.insert(bits, GREEN .. g.high .. " high|r") end
      if g.inst and g.exp > 0 then table.insert(bits, "~" .. NS.f1(g.exp) .. " wanted drops a clear") end
      h.info:SetText(table.concat(bits, GREY .. "  ·  |r"))
      h.clr:SetShown(g.inst)
      h.clr:SetLabel(g.cleared and "Cleared today" or "Mark cleared")
      h.clr:SetOn(g.cleared)
      h.clr:SetScript("OnClick", function() if g.cleared then DB.cleared[g.n] = nil else DB.cleared[g.n] = NS.now() end; NS.refreshAll() end)
      h.go:SetShown(g.d ~= nil)
      h.go:SetScript("OnClick", function() if NS.ui then NS.ui.open("dungeons"); local pd = NS.ui.page("dungeons"); if pd and pd.select then pd.select(g.n) end end end)
      y = y + 32
      if not g.cleared or open[g.n] then
        local cap = open[g.n] and #g.items or math.min(5, #g.items)
        for i = 1, cap do
          local e = g.items[i]
          item(e, (e.boss or (e.it.src or "")):gsub("^" .. g.n:gsub("%p", "%%%0") .. " · ", "") .. "  " .. GREY .. NS.itemKind(e.it) .. "|r")
        end
        if #g.items > 5 then
          nm = nm + 1
          local b = more(nm)
          b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, -y)
          b.t:SetText(open[g.n] and "Show the top 5" or string.format("+ %d more", #g.items - 5))
          b:SetScript("OnClick", function() open[g.n] = not open[g.n] or nil; P:Refresh() end)
          y = y + 20
        end
      end
      y = y + 10
    end
    if #groups == 0 then
      ns = ns + 1
      local t = sect(ns)
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", 4, -y - 6)
      t:SetText(picks and "NOTHING TO HUNT: YOU HAVE YOUR PLAN AND YOUR GOAL'S PICKS." or "NOTHING TO HUNT: TURN ON GOAL PICKS, OR PLAN GEAR ON CHARACTER.")
      y = y + 24
    end
    for i = ns + 1, #hPool do hPool[i]:Hide() end
    for i = ng + 1, #gPool do gPool[i]:Hide() end
    for i = ni + 1, #iPool do iPool[i]:Hide() end
    for i = nm + 1, #mPool do mPool[i]:Hide() end
    list:SetContentHeight(y)
  end
  return P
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

-- ---------------------------------------------------------------- Dungeon runs (2.9.78)
-- A run starts when you enter a dungeon or raid and goes on if you come back to the same one within an hour (after a
-- death, say). It ends when the game says the instance was reset, when you go into another one, or with End run. The
-- clock starts at your first fight or kill. Bosses come from the game's encounter events, and from targets seen dead
-- that are bosses in the loot data (Data.lua's dungeons) as a fallback; the boss list is that data's, narrowed to a wing at the
-- first kill (Dire Maul, Stratholme). Gold looted, mob XP, your loot with its vendor value, and deaths are counted.
-- Saved per character (DB.druns: cur, hist); instances entered in the last hour, account-wide (BulwarkCheckDB.inst).
-- The small tracker window shows the run in the instance; Tools, Dungeon runs (/lab runs) has the history.
local R = {}
NS.runs = R
local NOTBOSS = {Trash = true, ["Multiple NPCs"] = true, ["Boss not confirmed"] = true}
local function now() return (time and time()) or os.time() end
R.now = now
local function store()
  local DB = NS.DB()
  DB.druns = DB.druns or {hist = {}}
  DB.druns.hist = DB.druns.hist or {}
  return DB.druns
end
R.store = store
function R.cur() return store().cur end
-- 75 s -> "1:15", 3725 -> "1:02:05"
function R.clock(s)
  s = math.max(0, math.floor(s or 0))
  local h, m, x = math.floor(s / 3600), math.floor(s / 60) % 60, s % 60
  if h > 0 then return string.format("%d:%02d:%02d", h, m, x) end
  return string.format("%d:%02d", m, x)
end
local function plainName(n) return (n or ""):lower():gsub("^%s+", ""):gsub("%s+$", "") end
local function isBoss(n)
  if NOTBOSS[n] then return false end
  for _, w in ipairs({"Chest", "Coffer", "Heirlooms", "Tribute", "Plunder", "Minibosses"}) do if n:find(w, 1, true) then return false end end
  return true
end
-- the loot data's entries for an instance: wings (names that start with it) or the one with its name;
-- with wings, the entry named for the whole instance holds its rares
function R.entries(name)
  local wings, whole = {}, nil
  for _, d in ipairs(NS.D.dungeons or {}) do
    if d.n == name then whole = d
    elseif name and name ~= "" and d.n:sub(1, #name + 1) == name .. " " then table.insert(wings, d) end
  end
  if #wings == 0 then return whole and {whole} or {}, nil end
  return wings, whole
end
-- the bosses to show for a run: {name, ...} (the wing's once it's known) and the rares
function R.bosses(run)
  local wings, whole = R.entries(run.name)
  local list, rares, seen = {}, {}, {}
  local function add(t, d)
    for _, b in ipairs(d.b or {}) do
      for part in (b.n .. " / "):gmatch("(.-) / ") do
        if isBoss(part) and not seen[part] then seen[part] = true; table.insert(t, part) end
      end
    end
  end
  for _, d in ipairs(wings) do if not run.wing or run.wing == d.n then add(list, d) end end
  if whole then add(rares, whole) end
  return list, rares, #wings > 1 and not run.wing
end
-- every boss name of the instance (all wings, rares), lower case -> its wing's name
function R.bossIndex(name)
  local out = {}
  local wings, whole = R.entries(name)
  for _, d in ipairs(wings) do for _, b in ipairs(d.b or {}) do for part in (b.n .. " / "):gmatch("(.-) / ") do if isBoss(part) then out[plainName(part)] = d.n end end end end
  if whole then for _, b in ipairs(whole.b or {}) do if isBoss(b.n) then out[plainName(b.n)] = out[plainName(b.n)] or false end end end
  return out
end
local function instancesThisHour(add)
  if type(BulwarkCheckDB) ~= "table" then BulwarkCheckDB = {} end
  local l = type(BulwarkCheckDB.inst) == "table" and BulwarkCheckDB.inst or {}
  BulwarkCheckDB.inst = l
  local t, keep = now(), {}
  for _, e in ipairs(l) do if t - e < 3600 then table.insert(keep, e) end end
  if add then table.insert(keep, t) end
  BulwarkCheckDB.inst = keep
  return #keep
end
R.instancesThisHour = instancesThisHour
-- seconds on the run's clock
function R.elapsed(run)
  if not run or not run.clock then return 0 end
  return (run.stop or (run.left or now())) - run.clock
end
function R.start(name, kind, map, size)
  local run = {name = name, kind = kind, map = map, size = size, enter = now(), kills = {}, xp = 0, money = 0, loot = {}, deaths = 0}
  store().cur = run
  instancesThisHour(true)
  return run
end
-- ends the current run: into the history (newest first, 200 kept), unless nothing happened in it
function R.finish(why)
  local s = store()
  local run = s.cur
  if not run then return end
  s.cur = nil
  if #run.kills == 0 and run.xp == 0 and run.money == 0 and #run.loot == 0 then return end
  run.done = why or "ended"
  if not run.stop then
    local last = run.kills[#run.kills]
    run.stop = (last and run.clock and (run.clock + last.t)) or run.left or now()
  end
  run.left = nil
  table.insert(s.hist, 1, run)
  while #s.hist > 200 do table.remove(s.hist) end
end
function R.enter(name, kind, map, size)
  local run = R.cur()
  if run and run.map == map and run.name == name and (not run.left or now() - run.left < 3600) then
    run.left = nil
    return run, false
  end
  if run then R.finish("left") end
  return R.start(name, kind, map, size), true
end
function R.leave()
  local run = R.cur()
  if run and not run.left then run.left = now() end
  R.inside = nil
end
function R.fight()
  local run = R.inside and R.cur()
  if run and not run.clock then run.clock = now() end
end
-- a boss died: once per name; the first kill picks the wing
function R.kill(name)
  local run = R.inside and R.cur()
  if not run or not name or name == "" then return false end
  local key = plainName(name)
  for _, k in ipairs(run.kills) do if plainName(k.n) == key then return false end end
  if not run.clock then run.clock = now() end
  local idx = R.bossIndex(run.name)
  if not run.wing and idx[key] then run.wing = idx[key] end
  table.insert(run.kills, {n = name, t = now() - run.clock})
  if R.draw then pcall(R.draw) end
  return true
end
-- "You receive loot: %s." in the game's language, as a pattern
local function lootPattern(fmt, def)
  fmt = fmt or def
  local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
  return "^" .. p .. "$"
end
function R.lootMsg(msg)
  local run = R.inside and R.cur()
  if not run or type(msg) ~= "string" then return end
  local link, n = msg:match(lootPattern(LOOT_ITEM_SELF_MULTIPLE, "You receive loot: %sx%d."))
  if not link then link = msg:match(lootPattern(LOOT_ITEM_SELF, "You receive loot: %s.")) end
  if not link then return end
  table.insert(run.loot, {l = link, c = tonumber(n) or 1})
end
-- vendor value of what you looted (items the game hasn't loaded yet count when it has)
function R.lootValue(run)
  local v = 0
  for _, e in ipairs(run.loot or {}) do
    if not e.v and GetItemInfo then
      local price = select(11, GetItemInfo(e.l))
      if price then e.v = price end
    end
    v = v + (e.v or 0) * (e.c or 1)
  end
  return v
end
-- best and average clock of the finished runs of a dungeon with at least as many kills as its fullest run
function R.stats(name)
  local most, list = 0, {}
  for _, run in ipairs(store().hist) do
    if run.name == name and run.clock then most = math.max(most, #run.kills); table.insert(list, run) end
  end
  local best, sum, n = nil, 0, 0
  for _, run in ipairs(list) do
    if most > 0 and #run.kills >= most then
      local e = R.elapsed(run)
      best = best and math.min(best, e) or e
      sum, n = sum + e, n + 1
    end
  end
  local count = 0
  for _, run in ipairs(store().hist) do if run.name == name then count = count + 1 end end
  return best, n > 0 and sum / n or nil, count
end
function R.where()
  local inInst, typ = false, nil
  if IsInInstance then inInst, typ = IsInInstance() end
  if not inInst or (typ ~= "party" and typ ~= "raid") then return nil end
  local name, _, _, _, size, _, _, map = GetInstanceInfo()
  return name, typ, map, size
end
function R.event(event, a1, a2, a3, a4, a5)
  if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    local name, typ, map, size = R.where()
    if name then
      R.enter(name, typ, map, size)
      R.inside = true
      R.xpLast, R.xpMax = UnitXP and UnitXP("player") or 0, UnitXPMax and UnitXPMax("player") or 0
      R.moneyLast = GetMoney and GetMoney() or 0
      R.hidden = R.hiddenFor == R.cur() and R.hidden or nil
    else
      if R.inside then R.leave() end
    end
  elseif not R.inside then
    if event == "CHAT_MSG_SYSTEM" then R.systemMsg(a1) end
    return
  elseif event == "ENCOUNTER_END" then
    if a5 == 1 or a5 == true then R.kill(a2) end
  elseif event == "BOSS_KILL" then
    R.kill(a2)
  elseif event == "UNIT_HEALTH" or event == "UNIT_FLAGS" then
    if a1 == "target" or a1 == "focus" or a1 == "mouseover" or (type(a1) == "string" and a1:match("^boss%d$")) then R.deadUnit(a1) end
  elseif event == "PLAYER_REGEN_ENABLED" then
    for _, u in ipairs({"target", "focus", "mouseover", "party1target", "party2target", "party3target", "party4target"}) do R.deadUnit(u) end
  elseif event == "PLAYER_REGEN_DISABLED" then
    R.fight()
  elseif event == "PLAYER_XP_UPDATE" then
    local run = R.cur()
    local xp, mx = UnitXP and UnitXP("player") or 0, UnitXPMax and UnitXPMax("player") or 0
    local d = xp - (R.xpLast or xp)
    if d < 0 then d = ((R.xpMax or 0) - (R.xpLast or 0)) + xp end
    if run and d > 0 then run.xp = run.xp + d end
    R.xpLast, R.xpMax = xp, mx
  elseif event == "PLAYER_MONEY" then
    local run = R.cur()
    local m = GetMoney and GetMoney() or 0
    local d = m - (R.moneyLast or m)
    -- only money that came in, and not at a vendor
    if run and d > 0 and not (NS.extras and NS.extras.gold and NS.extras.gold.open.vendor) then run.money = run.money + d end
    R.moneyLast = m
  elseif event == "CHAT_MSG_LOOT" then
    R.lootMsg(a1)
  elseif event == "PLAYER_DEAD" then
    local run = R.cur()
    if run then run.deaths = run.deaths + 1 end
  elseif event == "CHAT_MSG_SYSTEM" then
    R.systemMsg(a1)
  end
  if R.draw then pcall(R.draw) end
end
-- "Stratholme has been reset.": that run is over
function R.systemMsg(msg)
  local run = R.cur()
  if not run or type(msg) ~= "string" then return end
  local who = msg:match(lootPattern(INSTANCE_RESET_SUCCESS, "%s has been reset."))
  if who and who == run.name and not R.inside then R.finish("reset") end
end
-- the fallback for bosses the game doesn't send an encounter for: a boss in the loot data you (or your party) had
-- targeted, seen dead. (2.9.82: not the combat log. Forever, like the newest clients, keeps it to Blizzard's own UI:
-- registering for it brought up "blocked from an action only available to the Blizzard UI".)
function R.deadUnit(u)
  if not (UnitExists and UnitIsDead and UnitName) then return end
  local okE, ex = pcall(UnitExists, u)
  if not okE or not ex or (issecretvalue and issecretvalue(ex)) then return end
  local okD, dead = pcall(UnitIsDead, u)
  if not okD or (issecretvalue and issecretvalue(dead)) or not dead then return end
  if UnitIsPlayer and UnitIsPlayer(u) then return end
  local okN, name = pcall(UnitName, u)
  if not okN or type(name) ~= "string" or (issecretvalue and issecretvalue(name)) then return end
  local run = R.cur()
  if not run then return end
  R.idx = (R.idxFor == run.name and R.idx) or R.bossIndex(run.name)
  R.idxFor = run.name
  if R.idx[plainName(name)] ~= nil then R.kill(name) end
end
do
  local f = CreateFrame("Frame")
  R.frame = f
  for _, e in ipairs({"PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ENCOUNTER_END", "BOSS_KILL", "PLAYER_REGEN_DISABLED",
    "PLAYER_XP_UPDATE", "PLAYER_MONEY", "CHAT_MSG_LOOT", "PLAYER_DEAD", "CHAT_MSG_SYSTEM", "PLAYER_REGEN_ENABLED", "UNIT_HEALTH", "UNIT_FLAGS"}) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function(_, event, ...)
    if not NS.DB or not NS.DB() then return end
    local ok, err = pcall(R.event, event, ...)
    if not ok and NS.report then NS.report("dungeon runs", err) end
  end)
end

-- the small tracker window, in dungeons and raids (Settings on the Dungeon runs page: cfg.runTracker)
function R.wanted()
  local cfg = NS.DB().cfg
  return R.inside and cfg.runTracker ~= false and not R.hidden and R.cur() ~= nil
end
function R.build()
  if R.win then return R.win end
  local K = NS.kit
  if not K then return nil end
  local C, text = K.C, K.text
  local f = CreateFrame("Frame", "LeonsAcademyRunTracker", UIParent)
  f:SetSize(232, 120)
  f:SetFrameStrata("MEDIUM")
  f.bg = K.tex(f, "BACKGROUND", C.bg); f.bg:SetAllPoints(); f.bg:SetAlpha(0.88)
  K.border(f, C.line, 0.5)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function(self) self:StartMoving() end)
  f:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local p, _, rp, x, y = self:GetPoint()
    NS.DB().cfg.runPos = {p, rp, x, y}
  end)
  local pos = NS.DB().cfg.runPos
  if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -240) end
  f.title = text(f, 13, C.gold, "", K.TITLEFONT); f.title:SetPoint("TOPLEFT", 10, -8); f.title:SetWidth(150); f.title:SetJustifyH("LEFT"); f.title:SetWordWrap(false)
  f.time = text(f, 13, C.text); f.time:SetPoint("TOPRIGHT", -26, -8); f.time:SetJustifyH("RIGHT")
  f.x = CreateFrame("Button", nil, f); f.x:SetSize(16, 16); f.x:SetPoint("TOPRIGHT", -6, -7)
  f.x.t = text(f.x, 12, C.mute); f.x.t:SetPoint("CENTER"); f.x.t:SetText("x")
  f.x:SetScript("OnClick", function() R.hidden, R.hiddenFor = true, R.cur(); f:Hide() end)
  f.x:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Hide until you leave"); GameTooltip:AddLine("/lab tracker shows it again.", 1, 1, 1, true); GameTooltip:Show() end)
  f.x:SetScript("OnLeave", K.hideTip)
  f.sub = text(f, 10, C.mute); f.sub:SetPoint("TOPLEFT", 10, -26)
  f.rows = {}
  f.foot = text(f, 10, C.mute); f.foot:SetJustifyH("LEFT"); f.foot:SetWidth(212)
  f.foot2 = text(f, 10, C.mute); f.foot2:SetJustifyH("LEFT"); f.foot2:SetWidth(212)
  f:SetScript("OnMouseUp", function(_, b) if b == "RightButton" and NS.ui then NS.ui.open("druns") end end)
  local acc = 0
  f:SetScript("OnUpdate", function(_, e) acc = acc + (e or 0); if acc >= 1 then acc = 0; pcall(R.draw) end end)
  R.win = f
  return f
end
function R.draw()
  if not R.wanted() then if R.win then R.win:Hide() end return end
  local f = R.build()
  if not f then return end
  local K, run = NS.kit, R.cur()
  local C = K.C
  f.title:SetText(run.name or "")
  f.time:SetText(run.clock and R.clock(R.elapsed(run)) or "|cffaaaaaa0:00|r")
  local list, rares, unsure = R.bosses(run)
  local killed = {}
  for _, k in ipairs(run.kills) do killed[plainName(k.n)] = k end
  local n = 0
  for _, b in ipairs(list) do if killed[plainName(b)] then n = n + 1 end end
  f.sub:SetText(unsure and string.format("%d killed  ·  the wing shows at the first kill", #run.kills)
    or (#list > 0 and string.format("%d / %d bosses", n, #list)) or string.format("%d killed", #run.kills))
  -- rows: kills in order, then the bosses still up (with wings unknown: the kills only), 14 at most
  local show = {}
  for _, k in ipairs(run.kills) do table.insert(show, {k.n, R.clock(k.t), true}) end
  if not unsure then
    for _, b in ipairs(list) do if not killed[plainName(b)] then table.insert(show, {b}) end end
    for _, b in ipairs(rares) do if not killed[plainName(b)] then table.insert(show, {b, "rare"}) end end
  end
  local y = -42
  for i = 1, math.min(14, #show) do
    local r = f.rows[i]
    if not r then
      r = CreateFrame("Frame", nil, f); r:SetSize(212, 16)
      r.n = K.text(r, 11, C.text); r.n:SetPoint("LEFT"); r.n:SetWidth(160); r.n:SetJustifyH("LEFT"); r.n:SetWordWrap(false)
      r.t = K.text(r, 10, C.mute); r.t:SetPoint("RIGHT"); r.t:SetJustifyH("RIGHT")
      f.rows[i] = r
    end
    local e = show[i]
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 10, y); r:Show()
    r.n:SetText(e[3] and ("|cff4fe0a0+|r " .. e[1]) or ("|cffaaaaaa  " .. e[1] .. "|r"))
    r.t:SetText(e[2] or "")
    y = y - 16
  end
  for i = math.min(14, #show) + 1, #f.rows do f.rows[i]:Hide() end
  if #show > 14 then y = y - 2 end
  local GT = NS.extras and NS.extras.gold
  local coins = GT and GT.coins or function(c) return tostring(c) end
  f.foot:ClearAllPoints(); f.foot:SetPoint("TOPLEFT", 10, y - 4)
  f.foot:SetText(string.format("Gold %s  ·  Loot %s", coins(run.money), coins(R.lootValue(run))))
  local best = R.stats(run.name)
  f.foot2:ClearAllPoints(); f.foot2:SetPoint("TOPLEFT", 10, y - 18)
  f.foot2:SetText(string.format("%sDeaths %d  ·  %d instances this hour%s", run.xp > 0 and ("XP " .. (BreakUpLargeNumbers and BreakUpLargeNumbers(run.xp) or run.xp) .. "  ·  ") or "",
    run.deaths, instancesThisHour(), best and ("  ·  best " .. R.clock(best)) or ""))
  f:SetHeight(-y + 40)
  f:Show()
end

-- the Dungeon runs page (Tools): this run, each dungeon's best and average, and every run, newest first
function NS.makeRunsPage(K, P, W0, H0)
  local C, text, card, label, button = K.C, K.text, K.card, K.label, K.button
  local LW = 300
  local cfg = function() return NS.DB().cfg end
  local now1 = card(P, LW, 150, C.card)
  now1:SetPoint("TOPLEFT")
  local ln = label(now1, "This run"); ln:SetPoint("TOPLEFT", 14, -10)
  local cn = text(now1, 18, C.gold, "", K.TITLEFONT); cn:SetPoint("TOPLEFT", 14, -26); cn:SetWidth(LW - 28); cn:SetJustifyH("LEFT")
  local cs = text(now1, 11, C.text); cs:SetPoint("TOPLEFT", 14, -52); cs:SetWidth(LW - 28); cs:SetJustifyH("LEFT"); cs:SetWordWrap(true)
  local bEnd = button(now1, "End run", 84, 22); bEnd.t:SetFont(K.FONT, 11, ""); bEnd:SetPoint("BOTTOMLEFT", 12, 12)
  bEnd:SetScript("OnClick", function() R.finish("ended"); if R.inside then local n, t, m, s = R.where(); if n then R.start(n, t, m, s) end end; P:Refresh(); pcall(R.draw) end)
  bEnd:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("End run"); GameTooltip:AddLine("Puts this run in the history. Inside, a new one starts at once (after a reset the game didn't tell us about).", 1, 1, 1, true); GameTooltip:Show() end)
  bEnd:SetScript("OnLeave", K.hideTip)
  local bTr = button(now1, "Tracker: on", 110, 22); bTr.t:SetFont(K.FONT, 11, ""); bTr:SetPoint("LEFT", bEnd, "RIGHT", 8, 0)
  bTr:SetScript("OnClick", function() local c = cfg(); if c.runTracker == false then c.runTracker = nil; R.hidden = nil else c.runTracker = false end; P:Refresh(); pcall(R.draw) end)
  bTr:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Tracker window"); GameTooltip:AddLine("The small window in dungeons and raids: time, bosses, gold, loot. Drag to move; right-click opens this page.", 1, 1, 1, true); GameTooltip:Show() end)
  bTr:SetScript("OnLeave", K.hideTip)
  local per = card(P, LW, H0 - 158, C.card)
  per:SetPoint("TOPLEFT", 0, -158)
  local lp = label(per, "By dungeon"); lp:SetPoint("TOPLEFT", 14, -10)
  local lpr = text(per, 9, C.mute); lpr:SetPoint("TOPRIGHT", -14, -11); lpr:SetText("RUNS  ·  BEST  ·  AVERAGE")
  local plist = K.scroller(per, LW - 8, H0 - 158 - 34)
  plist:SetPoint("TOPLEFT", 4, -28)
  local pRows = {}
  local RX = LW + 12
  local right = card(P, W0 - RX, H0, C.card)
  right:SetPoint("TOPLEFT", RX, 0)
  local lh = label(right, "Every run"); lh:SetPoint("TOPLEFT", 14, -10)
  local list = K.scroller(right, W0 - RX - 12, H0 - 36)
  list:SetPoint("TOPLEFT", 6, -30)
  local IW = W0 - RX - 22
  local hRows, tRows, open = {}, {}, {}
  function P:Refresh()
    local run = R.cur()
    if run then
      cn:SetText(run.name)
      local where = R.inside and "|cff4fe0a0inside|r" or (run.left and ("|cffaaaaaaleft " .. NS.extras.ago(run.left) .. "|r") or "")
      cs:SetText(string.format("%s  ·  %s  ·  %d bosses\nGold %s  ·  Loot %s  ·  Deaths %d%s", where, run.clock and R.clock(R.elapsed(run)) or "not started",
        #run.kills, NS.extras.gold.coins(run.money), NS.extras.gold.coins(R.lootValue(run)), run.deaths, run.xp > 0 and ("  ·  XP " .. run.xp) or ""))
    else
      cn:SetText("No run")
      cs:SetText("A run starts when you go into a dungeon or raid. " .. instancesThisHour() .. " instances entered in the last hour.")
    end
    bEnd:SetShown(run ~= nil)
    bTr.t:SetText(cfg().runTracker == false and "Tracker: off" or "Tracker: on")
    -- by dungeon
    local hist = store().hist
    local names, seenN = {}, {}
    for _, r in ipairs(hist) do if not seenN[r.name] then seenN[r.name] = true; table.insert(names, r.name) end end
    table.sort(names)
    local y = 0
    for i, nme in ipairs(names) do
      local r = pRows[i]
      if not r then
        r = CreateFrame("Frame", nil, plist.child); r:SetSize(LW - 18, 20)
        r.n = text(r, 11, C.text); r.n:SetPoint("LEFT", 8, 0); r.n:SetWidth(150); r.n:SetJustifyH("LEFT"); r.n:SetWordWrap(false)
        r.v = text(r, 11, C.text); r.v:SetPoint("RIGHT", -4, 0); r.v:SetJustifyH("RIGHT")
        pRows[i] = r
      end
      local best, avg, cnt = R.stats(nme)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y); r:Show()
      r.n:SetText(nme)
      r.v:SetText(string.format("%d  ·  %s  ·  %s", cnt, best and R.clock(best) or "-", avg and R.clock(avg) or "-"))
      y = y + 21
    end
    for i = #names + 1, #pRows do pRows[i]:Hide() end
    plist:SetContentHeight(y + 4)
    -- every run: a button per run, its kills and loot under it when opened
    local nh, nt = 0, 0
    y = 0
    local function tline(s)
      nt = nt + 1
      local t = tRows[nt]
      if not t then t = text(list.child, 11, C.text); t:SetJustifyH("LEFT"); t:SetWidth(IW - 40); t:SetWordWrap(false); tRows[nt] = t end
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", 30, -y); t:SetText(s); t:Show()
      y = y + 16
    end
    if #hist == 0 then tline("|cffaaaaaaNo finished runs yet.|r") end
    for i, r in ipairs(hist) do
      nh = nh + 1
      local b = hRows[nh]
      if not b then
        b = CreateFrame("Button", nil, list.child); b:SetSize(IW, 36)
        local hl = K.tex(b, "HIGHLIGHT", {1, 1, 1}, 0.05); hl:SetAllPoints()
        b.n = text(b, 12, C.text); b.n:SetPoint("TOPLEFT", 8, -4)
        b.d = text(b, 10, C.mute); b.d:SetPoint("TOPLEFT", 8, -20)
        b.v = text(b, 12, C.text); b.v:SetPoint("TOPRIGHT", -8, -4); b.v:SetJustifyH("RIGHT")
        b.w = text(b, 10, C.mute); b.w:SetPoint("TOPRIGHT", -8, -20); b.w:SetJustifyH("RIGHT")
        b:SetScript("OnClick", function(self) open[self.run] = not open[self.run] or nil; P:Refresh() end)
        hRows[nh] = b
      end
      b.run = r
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, -y); b:Show()
      b.n:SetText((open[r] and "- " or "+ ") .. r.name .. (r.wing and r.wing ~= r.name and ("|cffaaaaaa  " .. r.wing:sub(#r.name + 2) .. "|r") or ""))
      b.d:SetText(((date or os.date)("%b %d, %H:%M", r.enter)) .. "  ·  " .. #r.kills .. " bosses  ·  " .. r.deaths .. " deaths" .. (r.done == "reset" and "  ·  reset" or ""))
      b.v:SetText(r.clock and R.clock(R.elapsed(r)) or "|cffaaaaaa-|r")
      b.w:SetText("Gold " .. NS.extras.gold.coins(r.money) .. "  ·  Loot " .. NS.extras.gold.coins(R.lootValue(r)) .. (r.xp > 0 and ("  ·  XP " .. r.xp) or ""))
      y = y + 38
      if open[r] then
        for _, k in ipairs(r.kills) do tline("|cff4fe0a0+|r " .. k.n .. "|cffaaaaaa  " .. R.clock(k.t) .. "|r") end
        for _, e in ipairs(r.loot) do tline(e.l .. ((e.c or 1) > 1 and ("|cffaaaaaa x" .. e.c .. "|r") or "")) end
        if #r.kills == 0 and #r.loot == 0 then tline("|cffaaaaaaNo bosses or loot.|r") end
        y = y + 6
      end
      if i >= 200 then break end
    end
    for i = nh + 1, #hRows do hRows[i]:Hide() end
    for i = nt + 1, #tRows do tRows[i]:Hide() end
    list:SetContentHeight(y + 4)
  end
  R.page = P
  return P
end
