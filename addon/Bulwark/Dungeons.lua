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
  -- (2.13.0) and what the game says you carry right now: bags, worn and the bank (the game keeps the bank's count once
  -- it knows it), so an item counts as yours even before the addon has seen it in a bag or the open bank
  local counted = {}
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  local function owns(id)
    local c = counted[id]
    if c == nil then
      local ok, n = false, nil
      if f then ok, n = pcall(f, id, true) end
      c = ok and type(n) == "number" and n > 0 or false
      counted[id] = c
    end
    return c
  end
  return {goal = goal, gname = gname, bis = bis, plan = plan, have = have, owns = owns, stars = DB.stars or {}}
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
  if not out.have and cx.owns and cx.owns(id) then out.have = true end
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
-- why you want an item, and its score: plan and hunt from your saved lists (priority set on Character wins), then the goal.
-- picks = false (Goal picks off) leaves the goal out: an item keeps its Plan, Hunted or Other spec reason. (3.7.1) Before,
-- the goal's BiS and ranks still won here, so with Goal picks off another spec's gear that was also BiS turned into
-- "BiS": the dungeon loop then dropped it as a goal pick while the quest, crafting and vendor groups kept it, and Gear
-- Hunter showed only BiS rows outside dungeons and "Nothing left to hunt" above them.
local function reason(x, cx, w, DB, picks)
  local score, why = 0, nil
  for _, k in ipairs(x.keys) do
    local p = w[k]
    if p then
      local s = (p == "h" and H.SCORE.plan) or (p == "l" and H.SCORE.hunt) or H.SCORE.low
      local y = cx.plan[k] and "Plan" or ((DB.stars or {})[k] and "Hunted") or "Other spec"
      if s > score then score, why = s, y end
    end
  end
  if picks == false then return score, why end
  if x.use and x.bis and H.SCORE.bis > score then score, why = H.SCORE.bis, "BiS" end
  if x.use and x.rank and H.rankScore(x.rank) > score then score, why = H.rankScore(x.rank), "#" .. x.rank .. " " .. cx.gname end
  return score, why
end
-- every item worth farming, by dungeon: {{n, inst, d, items = {...}, ev, exp, need, high}, ...}, best first. Items you
-- have (worn, in your bags or bank, or collected before) are left out, so each count is only what you still need.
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
          local score, why = reason(x, cx, w, DB, picks)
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
  -- (3.21.0) vendor gear: each vendor on your side (Booty Bay, the PvP quartermasters, the battleground supply officers)
  -- is a group of its own, with each item's price (e.buy). Your goal's picks come in as from a dungeon: BiS and the top
  -- 15, so PvP gear only with Rank PvP gear on. Items a dungeon already lists stay there.
  for _, v in ipairs(NS.vendorList and NS.vendorList() or {}) do
    for _, e in ipairs(v.i or {}) do
      local x = NS.dungeonItem(e[1], cx)
      if x and not x.have and not seenKey[x.key] then
        local score, why = reason(x, cx, w, DB, picks)
        for _, k in ipairs(x.keys) do seenKey[k] = true end
        if why and (picks ~= false or why == "Plan" or why == "Hunted" or why == "Other spec") then
          local g = group(v.label or v.n, false)
          g.v = v
          table.insert(g.items, {key = x.key, it = x.it, x = x, score = score, why = why, g = g.n, vendor = v,
            buy = NS.vendorCost and NS.vendorCost({v = v, cost = e[2], rank = e[3]}) or e[2]})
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
        local score, why = reason(x, cx, w, DB, picks)
        if why then
          local g = group(it.g or "World drops", not NONDUNGEON[it.g or "World drops"])
          local dup = false
          for _, e in ipairs(g.items) do if e.it.id == it.id then dup = true end end
          if not dup then table.insert(g.items, {key = key, it = it, x = x, score = score, why = why, chance = it.p, g = g.n}) end
        end
      end
    end
  end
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
    -- the old farm list's fields: each item's priority key (h, l, d)
    for _, e in ipairs(g.items) do e.p = e.score >= 2.5 and "h" or (e.score >= 1 and "l" or "d") end
    if #g.items > 0 then table.insert(list, g) end
  end
  table.sort(list, function(a, b)
    if a.inst ~= b.inst then return a.inst end
    if a.ev ~= b.ev then return a.ev > b.ev end
    return a.n < b.n
  end)
  return list, cx
end
-- the top items to farm across every dungeon: highest score, then best drop chance
function H.top(list, n)
  local all, seen = {}, {}
  for _, g in ipairs(list) do
    if g.inst then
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
-- the launcher's Best run goes by the same list
NS.farmGroups = function() return (H.groups(NS.DB().cfg.huntPicks ~= false)) end

function NS.makeHunterPage(K, P, W0, H0)
  local C, text, card, label, button, tex, border = K.C, K.text, K.card, K.label, K.button, K.tex, K.border
  local PINK = K.PINK
  local open = {}
  -- the best run: its name, what it holds for you and its top items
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
  local heroIcons = {}
  for i = 1, 6 do
    local ic = K.itemIcon(hero, 34)
    ic:SetPoint("RIGHT", hero, "RIGHT", -18 - (i - 1) * 38, 0)
    ic:EnableMouse(true)
    ic:SetScript("OnEnter", function(self) if self.id then K.showItemTip(self, self.id) end end)
    ic:SetScript("OnLeave", K.hideTip)
    heroIcons[i] = ic
  end
  -- the bar: what counts, and the score key
  local bar = CreateFrame("Frame", nil, P)
  bar:SetSize(W0 - 16, 26)
  bar:SetPoint("TOPLEFT", 8, -112)
  local fPicks = button(bar, "Goal picks: on", 110, 22)
  fPicks.t:SetFont(K.FONT, 10, "")
  fPicks:SetPoint("LEFT", 0, 0)
  -- (3.18.1) "(c.huntPicks == false) and nil or false" was false both ways (nil or false is false): off for good
  fPicks:SetScript("OnClick", function()
    local c = NS.DB().cfg
    if c.huntPicks == false then c.huntPicks = nil else c.huntPicks = false end
    NS.refreshAll()
  end)
  fPicks:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Goal picks")
    GameTooltip:AddLine("On: your goal's BiS and its top 15 from every dungeon are hunted too, after your plan. Off: your plan, what you marked Hunt and your other specs' gear only.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  fPicks:SetScript("OnLeave", K.hideTip)
  local key = text(bar, 10, C.mute)
  key:SetPoint("LEFT", fPicks, "RIGHT", 12, 0)
  key:SetWidth(W0 - 150)
  key:SetText("Sorted by priority: " .. GREEN .. "Plan|r and " .. GOLD .. "BiS|r first, then your goal's ranks (#1 to #15), then Hunted and other specs. A dungeon ranks by priority times drop chance.")
  key:SetWordWrap(false)

  -- (3.9.0) the bar and the list sit in a card, like every other page's lists, so they read over the art
  local list = K.scroller(P, W0, H0 - 142)
  list:SetPoint("TOPLEFT", 0, -142)
  bar:SetParent(K.backdrop(list, 36))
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
    r.go = button(r, "Dungeon", 64, 20); r.go.t:SetFont(K.FONT, 10, ""); r.go:SetPoint("RIGHT", -8, 0)
    r.go:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      if self.vendor then GameTooltip:SetText("Open on the Vendors page"); GameTooltip:AddLine("Where the vendor stands and everything it sells, with prices.", 1, 1, 1, true)
      else GameTooltip:SetText("Open on the Dungeons page"); GameTooltip:AddLine("Every boss, its loot and drop chances.", 1, 1, 1, true) end
      GameTooltip:Show()
    end)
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
    -- (3.7.1) the button says whether it's on: off, the goal's BiS and ranks aren't hunted (easy to miss in the new look)
    if fPicks.SetLabel then fPicks:SetLabel(picks and "Goal picks: on" or "Goal picks: off") end
    P.picksLabel = picks and "Goal picks: on" or "Goal picks: off"
    local groups, cx = H.groups(picks)
    P.groups = groups
    heroL:SetText(string.upper(NS.sim and NS.sim.on() and ("Best run right now  ·  for your sim, " .. NS.sim.name()) or "Best run right now"))
    local best
    for _, g in ipairs(groups) do if g.inst and g.need > 0 then best = g break end end
    P.best = best
    -- what the hero card says, kept for the tests and /lab selftest
    local function hero(t, i) heroN:SetText(t); heroI:SetText(i); P.heroTitle, P.heroInfo = t, i end
    if best then
      hero(best.n, string.format("%d high priority  ·  about %s wanted drops per clear  ·  %d item%s to get", best.high, NS.f1(best.exp), best.need, best.need == 1 and "" or "s"))
      for i = 1, 6 do
        local e = best.items[i]
        if e then heroIcons[i]:Show(); heroIcons[i]:SetItem(K.iconOf(e.it.id), e.it.q); heroIcons[i].id = e.it.id else heroIcons[i]:Hide() end
      end
    else
      -- (3.7.1) no dungeon to run, but quests, crafting or vendors may still hold items: say so instead of "Nothing left
      -- to hunt" over a list of rows, and say when Goal picks is off (your goal's BiS and ranks aren't counted then)
      local elsewhere = 0
      for _, g in ipairs(groups) do if not g.inst then elsewhere = elsewhere + g.need end end
      local where = elsewhere > 0 and string.format("%d item%s to get outside dungeons, below.", elsewhere, elsewhere == 1 and "" or "s") or nil
      local title = elsewhere > 0 and "No dungeon to run" or "Nothing left to hunt"
      if not picks then
        hero(title, "Goal picks is off, so only your plan, Hunt and other specs count. Turn it on for your goal's BiS and top 15."
          .. (where and ("  " .. where) or ""))
      elseif where then
        hero(title, "You have everything your plan and goal want from dungeons. " .. where)
      else
        hero(title, "You have everything your plan and goal want from dungeons.")
      end
      for i = 1, 6 do heroIcons[i]:Hide() end
    end

    local y, ns, ng, ni, nm = 0, 0, 0, 0, 0
    local function head(s)
      ns = ns + 1
      local t = sect(ns)
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", 12, -y - 6); t:SetText(string.upper(s))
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
    -- the top 10 across every dungeon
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
      h.n:SetText((g == best and GOLD or "|cffffffff") .. g.n .. "|r")
      local bits = {string.format("%d to get", g.need)}
      if g.high > 0 then table.insert(bits, GREEN .. g.high .. " high|r") end
      if g.inst and g.exp > 0 then table.insert(bits, "~" .. NS.f1(g.exp) .. " wanted drops a clear") end
      h.info:SetText(table.concat(bits, GREY .. "  ·  |r"))
      h.go:SetShown(g.d ~= nil or g.v ~= nil)
      if h.go.SetLabel then h.go:SetLabel(g.v and "Vendor" or "Dungeon") else h.go.t:SetText(g.v and "Vendor" or "Dungeon") end
      h.go.vendor = g.v ~= nil
      h.go:SetScript("OnClick", function()
        if not NS.ui then return end
        if g.v then NS.ui.open("vendors"); local pv = NS.ui.page("vendors"); if pv and pv.select then pv.select(g.v.key) end; return end
        NS.ui.open("dungeons"); local pd = NS.ui.page("dungeons"); if pd and pd.select then pd.select(g.n) end
      end)
      y = y + 32
      do
        local cap = open[g.n] and #g.items or math.min(5, #g.items)
        for i = 1, cap do
          local e = g.items[i]
          local where = e.buy and ("Buy: " .. e.buy) or (e.boss or (e.it.src or "")):gsub("^" .. g.n:gsub("%p", "%%%0") .. " · ", "")
          item(e, where .. "  " .. GREY .. NS.itemKind(e.it) .. "|r")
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
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", 12, -y - 6)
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

-- (2.9.99) the Dungeons page is the reference: every dungeon and raid by level band (levels, zone, what you still
-- need from it, the map), and one dungeon at a time: its bosses, numbered, with level and rank, and each boss's loot
-- with drop chances. What's worth farming is on Gear Hunter. Levels and zones: tools/dungeon_info.json (Data.lua
-- dinfo); boss levels and ranks: QuestieDB's NPC data.
local BANDS = {{10, 19}, {20, 29}, {30, 39}, {40, 49}, {50, 60}}
-- the world map's zone ids, for when the game can't find a zone by name
local MAPID = {["Orgrimmar"] = 1454, ["The Barrens"] = 1413, ["Westfall"] = 1436, ["Silverpine Forest"] = 1421,
  ["Stormwind City"] = 1453, ["Dun Morogh"] = 1426, ["Tirisfal Glades"] = 1420, ["Badlands"] = 1418, ["Tanaris"] = 1446,
  ["Desolace"] = 1443, ["Swamp of Sorrows"] = 1435, ["Burning Steppes"] = 1428, ["Feralas"] = 1444,
  ["Eastern Plaguelands"] = 1423, ["Western Plaguelands"] = 1422, ["Wetlands"] = 1437, ["Alterac Mountains"] = 1416,
  ["Stranglethorn Vale"] = 1434, ["Dustwallow Marsh"] = 1445, ["Azshara"] = 1447, ["Un'Goro Crater"] = 1449,
  ["Ashenvale"] = 1440, ["Winterspring"] = 1452}
local DL = {}
NS.dlist = DL
-- a dungeon's info: levels, zone, entrance, new in WoW: Forever, boss levels and ranks
function DL.info(name) return (NS.D.dinfo or {})[name] or {} end
-- "Levels 58-60", "Level 60"
function DL.levels(i)
  if not i.lo then return "" end
  return i.lo == i.hi and ("Level " .. i.lo) or ("Levels " .. i.lo .. "-" .. i.hi)
end
-- the band a dungeon sits in: "Levels 10-19" ... "Levels 50-60", "Raids"
function DL.band(d)
  if d.raid then return "Raids", 99 end
  local lo = DL.info(d.n).lo or 60
  for i, b in ipairs(BANDS) do if lo >= b[1] and lo <= b[2] then return "Levels " .. b[1] .. "-" .. b[2], i end end
  return "Levels 50-60", #BANDS
end
-- a boss's line: "Level 61  ·  Elite", or the rank alone
function DL.bossLine(dn, bn)
  local b = (DL.info(dn).b or {})
  local parts = {}
  for part in (bn .. " / "):gmatch("(.-) / ") do
    local e = b[part]
    if e and e.l then
      local lv = type(e.l) == "table" and (e.l[1] .. "-" .. e.l[2]) or tostring(e.l)
      if e.l == 63 or (type(e.l) ~= "table" and e.l > 62) then lv = "??" end
      table.insert(parts, "Level " .. lv .. (e.r == "rare" and "  ·  |cffc0c0ffRare|r" or (e.r == "boss" and "  ·  Boss" or (e.r == "elite" and "  ·  Elite" or ""))))
      break
    end
  end
  return parts[1] or ""
end
-- is this loot entry a boss (numbered) or other drops (trash, a kind of mob, a chest)?
function DL.isBoss(dn, bn)
  if bn == "Trash" or bn == "Multiple NPCs" or bn == "Boss not confirmed" then return false end
  for _, w in ipairs({"Chest", "Coffer", "Heirlooms", "Tribute", "Plunder", "Minibosses"}) do
    if bn:find(w, 1, true) and bn ~= "Plunder" then return false end
  end
  local i = DL.info(dn)
  if i.out then return false end
  local e = (i.b or {})[bn]
  return not (e and e.m)
end
-- every dungeon in list order: by band, then level, then name; search matches name, zone, entrance or a boss
function DL.list(q)
  q = q and q:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
  local out = {}
  for _, d in ipairs(NS.D.dungeons or {}) do
    local i = DL.info(d.n)
    local hit = q == "" or d.n:lower():find(q, 1, true) or (i.z or ""):lower():find(q, 1, true) or (i.w or ""):lower():find(q, 1, true)
    if not hit then for _, b in ipairs(d.b) do if b.n:lower():find(q, 1, true) then hit = true break end end end
    if hit then table.insert(out, d) end
  end
  table.sort(out, function(a, b)
    local _, ba = DL.band(a); local _, bb = DL.band(b)
    if ba ~= bb then return ba < bb end
    local ia, ib = DL.info(a.n), DL.info(b.n)
    if (ia.lo or 0) ~= (ib.lo or 0) then return (ia.lo or 0) < (ib.lo or 0) end
    return a.n < b.n
  end)
  return out
end
-- opens the world map on the dungeon's zone; false when the game has no map for it
function DL.openMap(name)
  local z = DL.info(name).z
  if not z then return false end
  local id
  if C_Map and C_Map.GetMapChildrenInfo then
    local ok, kids = pcall(C_Map.GetMapChildrenInfo, 947, (Enum and Enum.UIMapType and Enum.UIMapType.Zone) or 3, true)
    if ok and type(kids) == "table" then for _, m in ipairs(kids) do if m.name == z then id = m.mapID break end end end
  end
  id = id or MAPID[z]
  if not id then return false end
  if OpenWorldMap then OpenWorldMap(id)
  elseif WorldMapFrame then
    if ShowUIPanel then ShowUIPanel(WorldMapFrame) else WorldMapFrame:Show() end
    if WorldMapFrame.SetMapID then WorldMapFrame:SetMapID(id) end
  else return false end
  return true
end
-- (2.9.100) a dungeon's quests and its key. Quests: QuestieDB's classic quests filed under the dungeon, and WoW:
-- Forever's dungeon quests that reward gear (WoWSims); an instance with wings keeps them on its whole entry (Dire Maul).
-- Their state is the game's: done (the server's completed list), ready to turn in or in your log (the quest log),
-- a later step of a chain you've started, available at your level, or not yet (level).
local function whole(name)
  for n, i in pairs(NS.D.dinfo or {}) do
    if i.whole and n ~= name and name:find(n, 1, true) then return i end
  end
end
function DL.quests(name)
  local i = DL.info(name)
  return i.q or (whole(name) or {}).q or {}
end
function DL.keys(name)
  local i = DL.info(name)
  return i.k or (whole(name) or {}).k or {}
end
function DL.item(id) local k = keysOf(id)[1]; return k and NS.I[k] or nil end
function DL.mySide()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f == "Horde" and "H" or "A"
end
function DL.forSide(q, side) return q.side == "both" or q.side == side end
local function completed(id)
  if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then
    local ok, v = pcall(C_QuestLog.IsQuestFlaggedCompleted, id)
    if ok then return v and true or false end
  end
  if IsQuestFlaggedCompleted then return IsQuestFlaggedCompleted(id) and true or false end
  return false
end
DL.completed = completed
-- your quest log: {[id] = {complete = true/false}, names = {[title] = entry}}
function DL.questLog()
  local log = {names = {}}
  local n = GetNumQuestLogEntries and GetNumQuestLogEntries() or 0
  for i = 1, n do
    local title, _, _, isHeader, _, isComplete, _, qid = GetQuestLogTitle(i)
    if title and not isHeader then
      local e = {complete = isComplete == 1 or isComplete == true}
      if qid then log[qid] = e end
      log.names[title] = e
    end
  end
  return log
end
DL.STATES = {
  done = {"Completed", "|cff4fe0a0"}, ready = {"Ready to turn in", "|cffffd35a"}, log = {"In log", "|cff6fb8ff"},
  chain = {"Chain", "|cffc89bff"}, avail = {"Available", "|cffffffff"}, level = {"Level", "|cffaaaaaa"},
}
-- a quest's state: "done", "ready", "log", "chain", "avail" or "level", and its chip ("Chain 2/3", "Level 55")
function DL.questState(q, log, lvl)
  log = log or DL.questLog()
  lvl = lvl or (UnitLevel and UnitLevel("player")) or 60
  local e = log[q.id] or (not q.c and log.names[q.n]) or nil
  local step, steps = nil, q.c and #q.c or 0
  if q.c then for k, s in ipairs(q.c) do if s[1] == q.id then step = k end end end
  local chip = function(st) return DL.STATES[st][2] .. DL.STATES[st][1] .. "|r" end
  if completed(q.id) then return "done", chip("done") end
  if e then return e.complete and "ready" or "log", chip(e.complete and "ready" or "log") end
  -- a later step of a chain whose step before isn't done yet
  if step and step > 1 and not completed(q.c[step - 1][1]) then
    return "chain", DL.STATES.chain[2] .. "Chain " .. step .. "/" .. steps .. "|r"
  end
  if (q.req or 0) > lvl then return "level", DL.STATES.level[2] .. "Level " .. q.req .. "|r" end
  if q.c and steps > 1 then return "avail", chip("avail") .. DL.STATES.chain[2] .. "  ·  Chain " .. (step or 1) .. "/" .. steps .. "|r" end
  return "avail", chip("avail")
end
-- done and total for your side: "3/12"
function DL.questCount(name, side)
  local log, done, total = DL.questLog(), 0, 0
  for _, q in ipairs(DL.quests(name)) do
    if DL.forSide(q, side or DL.mySide()) then
      total = total + 1
      if DL.questState(q, log) == "done" then done = done + 1 end
    end
  end
  return done, total
end
-- a key's state: "have" (the item, in bags or bank, or the quest done), "need" or "raids" (on the Raids page)
function DL.keyState(k)
  if k.raids then return "raids" end
  local count = (C_Item and C_Item.GetItemCount) or GetItemCount
  if k.item and count and (count(k.item, true) or 0) > 0 then return "have" end
  for _, id in ipairs(k.quest or {}) do if completed(id) then return "have" end end
  return "need"
end
-- the list's Key column: Have, Need or Optional; "" with no key
function DL.keyCell(name)
  local ks = DL.keys(name)
  if #ks == 0 then return "" end
  local need, have = false, true
  for _, k in ipairs(ks) do
    local st = DL.keyState(k)
    if st == "raids" then return GREY .. "Raids page|r" end
    if st ~= "have" then have = false; if k.need == "required" then need = true end end
  end
  if have then return GREEN .. "Have|r" end
  return need and "|cffff6b6bNeed|r" or (GREY .. "Optional|r")
end

-- the Quests and Key panes of a dungeon: o.draw(cur, tab)
function DL.buildPanes(K, parent, W0, H0, y0)
  local C, text, button, tex, label = K.C, K.text, K.button, K.tex, K.label
  local o = {side = nil}
  local QP = CreateFrame("Frame", nil, parent); QP:SetSize(W0, H0 - y0); QP:SetPoint("TOPLEFT", 0, -y0)
  local KP = CreateFrame("Frame", nil, parent); KP:SetSize(W0, H0 - y0); KP:SetPoint("TOPLEFT", 0, -y0)
  o.QP, o.KP = QP, KP
  -- (3.9.0) a strip card for the side and the legend, then the list and the detail each in a card
  local strip = K.card(QP, W0, 32, C.card)
  strip:SetPoint("TOPLEFT", 0, 0)
  local bA = button(strip, "Alliance", 70, 20); bA.t:SetFont(K.FONT, 10, ""); bA:SetPoint("TOPLEFT", 8, -6)
  local bH = button(strip, "Horde", 60, 20); bH.t:SetFont(K.FONT, 10, ""); bH:SetPoint("LEFT", bA, "RIGHT", 4, 0)
  bA:SetScript("OnClick", function() o.side = "A"; o.redraw() end)
  bH:SetScript("OnClick", function() o.side = "H"; o.redraw() end)
  local legend = text(strip, 10, C.mute); legend:SetPoint("LEFT", bH, "RIGHT", 12, 0)
  local parts = {}
  for _, k in ipairs({"done", "ready", "log", "chain", "avail"}) do table.insert(parts, DL.STATES[k][2] .. DL.STATES[k][1] .. "|r") end
  legend:SetText(table.concat(parts, "   "))
  local QW = 330
  local ql = K.scroller(QP, QW, H0 - y0 - 42); ql:SetPoint("TOPLEFT", 0, -42)
  local qd = K.scroller(QP, W0 - QW - 12, H0 - y0 - 42); qd:SetPoint("TOPLEFT", QW + 12, -42)
  K.backdrop(ql); K.backdrop(qd) -- (3.9.0) each in a card
  local qPool, dPool, rPool = {}, {}, {}
  local qempty = text(ql.child, 12, C.mute); qempty:SetPoint("TOPLEFT", 8, -10); qempty:SetWidth(QW - 30); qempty:SetWordWrap(true)
  local function qrow(i)
    local r = qPool[i]
    if r then r:Show() return r end
    r = CreateFrame("Button", nil, ql.child); r:SetSize(QW - 14, 34)
    r.sel = tex(r, "BACKGROUND", C.line, 0.14); r.sel:SetAllPoints(); r.sel:Hide()
    local hl = tex(r, "HIGHLIGHT", {1, 1, 1}, 0.05); hl:SetAllPoints()
    r.n = text(r, 12, C.text); r.n:SetPoint("TOPLEFT", 8, -4); r.n:SetWidth(QW - 30); r.n:SetWordWrap(false)
    r.sub = text(r, 10, C.mute); r.sub:SetPoint("TOPLEFT", 8, -19); r.sub:SetWidth(QW - 30); r.sub:SetWordWrap(false)
    r:SetScript("OnClick", function(self) o.sel = self.q.id; o.redraw() end)
    qPool[i] = r
    return r
  end
  local function dline(i)
    local t = dPool[i]
    if t then t:Show() return t end
    t = text(qd.child, 12, C.text); t:SetWidth(W0 - QW - 40); t:SetWordWrap(true); t:SetJustifyH("LEFT")
    dPool[i] = t
    return t
  end
  local function reward(i)
    local r = rPool[i]
    if r then r:Show() return r end
    r = CreateFrame("Frame", nil, qd.child); r:SetSize(W0 - QW - 40, 24)
    r.icon = K.itemIcon(r, 20); r.icon:SetPoint("LEFT", 12, 0); r.icon:EnableMouse(true)
    r.icon:SetScript("OnEnter", function(self) if self.id then K.showItemTip(self, self.id) end end)
    r.icon:SetScript("OnLeave", K.hideTip)
    r.n = text(r, 12, C.text); r.n:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
    rPool[i] = r
    return r
  end
  local SIDE = {A = "Alliance", H = "Horde", both = "Both"}
  local function where(w) return w and (w[1] .. (w[2] and w[2] ~= "" and (GREY .. "  ·  " .. w[2] .. "|r") or "")) or nil end
  function o.drawQuests(cur)
    o.side = o.side or DL.mySide()
    bA:SetOn(o.side == "A"); bH:SetOn(o.side == "H")
    local log = DL.questLog()
    local lvl = (UnitLevel and UnitLevel("player")) or 60
    local list = {}
    for _, q in ipairs(DL.quests(cur.n)) do if DL.forSide(q, o.side) then table.insert(list, q) end end
    o.list = list
    local y, sel = 0, nil
    for k, q in ipairs(list) do
      local r = qrow(k)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
      r.q = q
      local st, chip = DL.questState(q, log, lvl)
      if o.sel == q.id then sel = q end
      r.sel:SetShown(o.sel == q.id)
      r.n:SetText((st == "done" and GREY or "") .. q.n .. (st == "done" and "|r" or ""))
      local bits = {}
      if q.lvl and q.lvl > 0 then table.insert(bits, "Level " .. q.lvl) end
      if q.req and q.req > 0 then table.insert(bits, "Req. " .. q.req) end
      table.insert(bits, chip)
      r.sub:SetText(table.concat(bits, GREY .. "  ·  |r"))
      y = y + 36
    end
    for k = #list + 1, #qPool do qPool[k]:Hide() end
    qempty:SetText(#list == 0 and (#DL.quests(cur.n) == 0 and "No quests known for this one." or ("No " .. SIDE[o.side] .. " quests here.")) or "")
    ql:SetContentHeight(math.max(y, 40))
    sel = sel or list[1]
    o.sel = sel and sel.id or nil
    for _, r in ipairs(qPool) do if r:IsShown() then r.sel:SetShown(sel and r.q == sel) end end
    -- the quest's detail
    local dy, nd, nr = 0, 0, 0
    local function line(s, size, col)
      nd = nd + 1
      local t = dline(nd)
      t:SetFont(K.FONT, size or 12, ""); local c = col or C.text; t:SetTextColor(c[1], c[2], c[3])
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", 12, -dy); t:SetText(s)
      dy = dy + math.max(16, t:GetStringHeight() or 16) + 6
    end
    if sel then
      local st, chip = DL.questState(sel, log, lvl)
      line(sel.n, 16, C.gold)
      local bits = {}
      if sel.req and sel.req > 0 then table.insert(bits, "Req. " .. sel.req) end
      if sel.lvl and sel.lvl > 0 then table.insert(bits, "Level " .. sel.lvl) end
      table.insert(bits, SIDE[sel.side] or "")
      table.insert(bits, chip)
      line(table.concat(bits, GREY .. "  ·  |r"), 11, C.mute)
      if sel.s then line(GREY .. "Starts at|r   " .. where(sel.s)) end
      if sel.e then line(GREY .. "Turn in|r   " .. where(sel.e)) end
      if sel.o then line(GREY .. "Objective|r   " .. sel.o) end
      if sel.c then
        line("QUEST CHAIN  ·  " .. #sel.c .. " STEPS", 10, C.mute)
        for k, s in ipairs(sel.c) do
          local mark = completed(s[1]) and (GREEN .. "done|r") or (log[s[1]] and ("|cff6fb8ff" .. "in log|r") or "")
          line(k .. ".  " .. (s[1] == sel.id and ("|cffffd35a" .. s[2] .. "|r") or s[2]) .. (mark ~= "" and ("   " .. mark) or ""), 11)
        end
      end
      if sel.r then
        line("REWARDS", 10, C.mute)
        for _, id in ipairs(sel.r) do
          local it = DL.item(id)
          nr = nr + 1
          local r = reward(nr)
          r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -dy)
          r.icon:SetItem(K.iconOf(id), it and it.q or 1); r.icon.id = id
          r.n:SetText(it and (K.qhex(it.q) .. it.n .. "|r" .. GREY .. "   " .. NS.itemKind(it) .. "|r") or ((GetItemInfo and GetItemInfo(id)) or ("Item " .. id)))
          dy = dy + 26
        end
      end
      if not sel.lvl then line("Known from its gear rewards; WoW: Forever's quest details aren't in the data yet.", 10, C.mute) end
    end
    for k = nd + 1, #dPool do dPool[k]:Hide() end
    for k = nr + 1, #rPool do rPool[k]:Hide() end
    qd:SetContentHeight(math.max(dy, 40))
  end
  -- the key: each key, required or optional, yours or not, what it opens and how to get it
  local kl = K.scroller(KP, W0, H0 - y0); kl:SetPoint("TOPLEFT", 0, 0)
  local kPool = {}
  local kempty = text(kl.child, 12, C.mute); kempty:SetPoint("TOPLEFT", 8, -10)
  local function kcard(i)
    local c = kPool[i]
    if c then c:Show() return c end
    c = K.card(kl.child, W0 - 10, 110, C.card2)
    c.icon = K.itemIcon(c, 36); c.icon:SetPoint("TOPLEFT", 12, -12); c.icon:EnableMouse(true)
    c.icon:SetScript("OnEnter", function(self) if self.id then K.showItemTip(self, self.id) end end)
    c.icon:SetScript("OnLeave", K.hideTip)
    c.n = text(c, 15, C.text); c.n:SetPoint("TOPLEFT", 60, -12)
    c.st = text(c, 11, C.mute); c.st:SetPoint("TOPLEFT", 60, -32)
    c.op = text(c, 12, C.text); c.op:SetPoint("TOPLEFT", 60, -52); c.op:SetWidth(W0 - 200); c.op:SetWordWrap(true); c.op:SetJustifyH("LEFT")
    c.how = text(c, 12, C.text); c.how:SetPoint("TOPLEFT", 60, -72); c.how:SetWidth(W0 - 200); c.how:SetWordWrap(true); c.how:SetJustifyH("LEFT")
    c.go = button(c, "Raids page", 90, 22); c.go.t:SetFont(K.FONT, 10, ""); c.go:SetPoint("TOPRIGHT", -12, -12)
    c.go:SetScript("OnClick", function() if NS.ui then NS.ui.open("raids") end end)
    kPool[i] = c
    return c
  end
  function o.drawKey(cur)
    local ks = DL.keys(cur.n)
    local y = 0
    for k, key in ipairs(ks) do
      local c = kcard(k)
      c:ClearAllPoints(); c:SetPoint("TOPLEFT", 0, -y)
      local it = key.item and DL.item(key.item)
      c.icon:SetShown(key.item ~= nil)
      if key.item then c.icon:SetItem(K.iconOf(key.item), it and it.q or 1); c.icon.id = key.item end
      c.n:SetText(key.n)
      local st = DL.keyState(key)
      local need = key.need == "required" and "Required" or "Optional"
      c.st:SetText(need .. GREY .. "  ·  |r" .. (st == "have" and (GREEN .. (key.item and "You have it|r" or "Done|r"))
        or (st == "raids" and (GREY .. "How it unlocks is on the Raids page|r") or (key.need == "required" and "|cffff6b6bYou don't have it yet|r" or (GREY .. "You don't have it|r")))))
      c.op:SetText(GREY .. "Opens|r   " .. (key.opens or ""))
      c.how:SetText(GREY .. "How|r   " .. (key.how or ""))
      c.go:SetShown(key.raids and NS.ui and NS.ui.has and NS.ui.has("raids") or false)
      local h = 76 + (c.how:GetStringHeight() or 16) + 14
      c:SetHeight(math.max(110, h))
      y = y + math.max(110, h) + 8
    end
    for k = #ks + 1, #kPool do kPool[k]:Hide() end
    kempty:SetText(#ks == 0 and "No key or attunement needed. Walk in." or "")
    kl:SetContentHeight(math.max(y, 40))
  end
  return o
end

-- an item that beats what you wear for your goal (the upgrade arrow in bags)
local function upgrade(x)
  if not (NS.extras and NS.extras.markFor) or #x.keys > 1 then return false end
  local ok, m = pcall(NS.extras.markFor, "item:" .. x.it.id)
  return ok and m == "up"
end

function NS.makeDungeonsPage(K, P, W0, H0)
  local C, text, card, label, button, tex, border = K.C, K.text, K.card, K.label, K.button, K.tex, K.border
  local PINK = K.PINK
  local S = {}            -- the page's state: mode ("list" or "view"), sel (dungeon), boss, q (search)
  P.state = S
  local LV = CreateFrame("Frame", nil, P); LV:SetAllPoints()
  local VV = CreateFrame("Frame", nil, P); VV:SetAllPoints()

  -- ---------------- the list
  local box = CreateFrame("EditBox", nil, LV)
  box:SetSize(300, 26); box:SetPoint("TOPLEFT", 12, -10)
  box:SetFont(K.FONT, 12, ""); box:SetAutoFocus(false); box:SetTextInsets(8, 6, 0, 0)
  box:SetTextColor(C.text[1], C.text[2], C.text[3])
  local bbg = tex(box, "BACKGROUND", C.card2 or C.card); bbg:SetAllPoints(); border(box, C.line, 0.4)
  local hint = text(box, 11, C.mute); hint:SetPoint("LEFT", 8, 0); hint:SetText("Search name, zone or boss")
  box:SetScript("OnTextChanged", function(self) S.q = self:GetText(); hint:SetShown(S.q == ""); P:Refresh() end)
  box:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
  box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  P.box = box
  local count = text(LV, 11, C.mute); count:SetPoint("LEFT", box, "RIGHT", 12, 0)
  local gh = button(LV, "What to farm: Gear Hunter", 190, 24)
  gh.t:SetFont(K.FONT, 10, ""); gh:SetPoint("TOPRIGHT", -12, -11)
  gh:SetScript("OnClick", function() if NS.ui then NS.ui.open("runs") end end)
  -- columns
  local COL = {{"DUNGEON", 12}, {"LEVELS", 282}, {"ZONE", 350}, {"KEY", 548}, {"QUESTS", 622}, {"TO GET", 690}, {"", 0}}
  local hdr = CreateFrame("Frame", nil, LV); hdr:SetSize(W0, 18); hdr:SetPoint("TOPLEFT", 0, -44)
  for _, c in ipairs(COL) do if c[1] ~= "" then local t = text(hdr, 10, C.mute); t:SetPoint("LEFT", c[2], 0); t:SetText(c[1]) end end
  local ls = K.scroller(LV, W0, H0 - 64)
  ls:SetPoint("TOPLEFT", 0, -64)
  -- (3.9.0) the search, the column names and the list in one card
  local lcard = K.backdrop(ls, 64)
  for _, f in ipairs({box, gh, hdr}) do f:SetParent(lcard) end
  count:SetParent(lcard)
  local bandPool, rowPool = {}, {}
  local function bandHead(i)
    local h = bandPool[i]
    if h then h:Show() return h end
    h = CreateFrame("Frame", nil, ls.child); h:SetSize(W0 - 10, 26)
    h.bg = tex(h, "BACKGROUND", C.card2); h.bg:SetAllPoints(); border(h, C.line, 0.2)
    h.t = text(h, 13, C.gold); h.t:SetPoint("LEFT", 12, 0)
    bandPool[i] = h
    return h
  end
  local function row(i)
    local r = rowPool[i]
    if r then r:Show() return r end
    r = CreateFrame("Button", nil, ls.child); r:SetSize(W0 - 10, 26)
    local hl = tex(r, "HIGHLIGHT", {1, 1, 1}, 0.05); hl:SetAllPoints()
    r.n = text(r, 13, C.text); r.n:SetPoint("LEFT", 12, 0); r.n:SetWidth(264); r.n:SetWordWrap(false)
    r.l = text(r, 12, C.text); r.l:SetPoint("LEFT", 282, 0)
    r.z = text(r, 11, C.mute); r.z:SetPoint("LEFT", 350, 0); r.z:SetWidth(192); r.z:SetWordWrap(false)
    r.key = text(r, 11, C.text); r.key:SetPoint("LEFT", 548, 0); r.key:SetWidth(70); r.key:SetWordWrap(false)
    r.qs = text(r, 11, C.text); r.qs:SetPoint("LEFT", 622, 0); r.qs:SetWidth(64); r.qs:SetWordWrap(false)
    r.g = text(r, 11, C.gold); r.g:SetPoint("LEFT", 690, 0); r.g:SetWidth(78); r.g:SetWordWrap(false)
    r.map = button(r, "Map", 44, 20); r.map.t:SetFont(K.FONT, 10, ""); r.map:SetPoint("RIGHT", -8, 0)
    r.map:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Open the world map on " .. (self.z or "its zone")); GameTooltip:Show() end)
    r.map:SetScript("OnLeave", K.hideTip)
    r:SetScript("OnClick", function(self) P.select(self.d.n) end)
    r:SetScript("OnEnter", function(self)
      if not self.tip then return end
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.d.n); GameTooltip:AddLine(self.tip, 1, 1, 1, true); GameTooltip:Show()
    end)
    r:SetScript("OnLeave", K.hideTip)
    rowPool[i] = r
    return r
  end
  local lempty = text(ls.child, 12, C.mute); lempty:SetPoint("TOPLEFT", 12, -12)

  -- how many items each place holds that Gear Hunter would hunt
  local function needs()
    local out = {}
    local ok, groups = pcall(function() return NS.hunt and (NS.hunt.groups(NS.DB().cfg.huntPicks ~= false)) or {} end)
    for _, g in ipairs(ok and groups or {}) do out[g.n] = g end
    return out
  end

  local function drawList()
    local list = DL.list(S.q)
    P.shown = list
    local need = needs()
    local side = DL.mySide()
    count:SetText(#list .. " of " .. #(NS.D.dungeons or {}))
    local y, nb, nr, band = 0, 0, 0, nil
    local per = {}
    for _, d in ipairs(list) do local b = DL.band(d); per[b] = (per[b] or 0) + 1 end
    for _, d in ipairs(list) do
      local b = DL.band(d)
      if b ~= band then
        band = b; nb = nb + 1
        local h = bandHead(nb)
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", 0, -y)
        h.t:SetText(b .. GREY .. "   " .. per[b] .. "|r")
        y = y + 28
      end
      nr = nr + 1
      local r = row(nr)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
      r.d = d
      local i = DL.info(d.n)
      local tags = ""
      if i.new then tags = tags .. "  " .. PINK .. "NEW|r" end
      if i.out then tags = tags .. "  " .. GREY .. "zone|r"
      elseif i.whole then tags = tags .. "  " .. GREY .. "rares and trash|r" end
      r.n:SetText(d.n .. tags)
      r.l:SetText(i.lo and (i.lo == i.hi and tostring(i.lo) or (i.lo .. "-" .. i.hi)) or "")
      r.z:SetText((i.z or "") .. (i.w and (GREY .. "  ·  " .. i.w .. "|r") or ""))
      r.key:SetText(DL.keyCell(d.n))
      local qd, qt = DL.questCount(d.n, side)
      r.qs:SetText(qt > 0 and ((qd == qt and GREEN or "") .. qd .. "/" .. qt .. (qd == qt and "|r" or "")) or "")
      local g = need[d.n]
      r.g:SetText(g and g.need > 0 and (g.need .. (g.high > 0 and (GREEN .. "  " .. g.high .. " high|r") or "")) or "")
      r.tip = (i.note and (i.note .. ". ") or "") .. (g and g.need > 0 and string.format("%d item%s Gear Hunter would hunt here.", g.need, g.need == 1 and "" or "s") or "")
      if r.tip == "" then r.tip = nil end
      r.map.z = i.z
      r.map:SetShown(i.z ~= nil)
      r.map:SetScript("OnClick", function() DL.openMap(d.n) end)
      y = y + 26
    end
    for k = nb + 1, #bandPool do bandPool[k]:Hide() end
    for k = nr + 1, #rowPool do rowPool[k]:Hide() end
    lempty:SetText(#list == 0 and ("Nothing matches \"" .. (S.q or "") .. "\".") or "")
    ls:SetContentHeight(math.max(y, 40))
  end

  -- ---------------- one dungeon
  local head = card(VV, W0, 62, C.card2)
  head:SetPoint("TOPLEFT")
  local back = button(head, "< Dungeons", 92, 22); back.t:SetFont(K.FONT, 10, ""); back:SetPoint("TOPLEFT", 10, -8)
  back:SetScript("OnClick", function() S.mode = "list"; NS.DB().cfg.dgView = nil; P:Refresh() end)
  local prev = button(head, "<", 24, 22); prev:SetPoint("LEFT", back, "RIGHT", 6, 0)
  local nxt = button(head, ">", 24, 22); nxt:SetPoint("LEFT", prev, "RIGHT", 4, 0)
  local hn = text(head, 20, C.gold, "", K.TITLEFONT); hn:SetPoint("LEFT", nxt, "RIGHT", 14, 0)
  local hi = text(head, 11, C.mute); hi:SetPoint("TOPLEFT", 12, -38); hi:SetWidth(W0 - 340); hi:SetWordWrap(false)
  local fMine = button(head, "Usable by me", 96, 20); fMine.t:SetFont(K.FONT, 10, ""); fMine:SetPoint("TOPRIGHT", -12, -8)
  local vmap = button(head, "Map", 50, 20); vmap.t:SetFont(K.FONT, 10, ""); vmap:SetPoint("RIGHT", fMine, "LEFT", -6, 0)
  local vgh = button(head, "Gear Hunter", 86, 20); vgh.t:SetFont(K.FONT, 10, ""); vgh:SetPoint("TOPRIGHT", fMine, "BOTTOMRIGHT", 0, -4)
  vgh:SetScript("OnClick", function() if NS.ui then NS.ui.open("runs") end end)
  fMine:SetScript("OnClick", function() local c = NS.DB().cfg; c.dgAll = not c.dgAll or nil; P:Refresh() end)
  fMine:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Usable by me"); GameTooltip:AddLine("Only items your class can wear and wield. Off: every class's, the rest greyed.", 1, 1, 1, true); GameTooltip:Show() end)
  fMine:SetScript("OnLeave", K.hideTip)
  local function step(dir)
    local list = DL.list(S.q)
    for k, d in ipairs(list) do
      if d.n == S.sel then local o = list[(k - 1 + dir) % #list + 1]; if o then P.select(o.n) end return end
    end
  end
  prev:SetScript("OnClick", function() step(-1) end)
  nxt:SetScript("OnClick", function() step(1) end)

  -- tabs: Bosses & Loot, Quests, Key
  local TY = 100
  local tabs = {}
  local LT = CreateFrame("Frame", nil, VV); LT:SetAllPoints()
  local function tab(key, label0, w, prevB)
    local b = button(VV, label0, w, 22); b.t:SetFont(K.FONT, 11, "")
    if prevB then b:SetPoint("LEFT", prevB, "RIGHT", 4, 0) else b:SetPoint("TOPLEFT", 0, -70) end
    b:SetScript("OnClick", function() S.tab = key; NS.DB().cfg.dgTab = key ~= "loot" and key or nil; P:Refresh() end)
    tabs[key] = b
    return b
  end
  local tL = tab("loot", "Bosses & Loot", 110)
  local tQ = tab("quests", "Quests", 96, tL)
  tab("key", "Key", 70, tQ)
  local panes = DL.buildPanes(K, VV, W0, H0, TY)
  P.panes = panes
  panes.redraw = function() P:Refresh() end
  local BW = 268
  local bl = card(LT, BW, H0 - TY, C.card)
  bl:SetPoint("TOPLEFT", 0, -TY)
  local bs = K.scroller(bl, BW - 8, H0 - TY - 12); bs:SetPoint("TOPLEFT", 4, -6)
  local RX = BW + 12
  local RW = W0 - RX
  local ph = CreateFrame("Frame", nil, LT); ph:SetSize(RW, 52); ph:SetPoint("TOPLEFT", RX, -TY)
  local pn = text(ph, 17, C.text, "", K.TITLEFONT); pn:SetPoint("TOPLEFT", 12, -8)
  local pi = text(ph, 11, C.mute); pi:SetPoint("TOPLEFT", 12, -32); pi:SetWidth(RW - 24); pi:SetWordWrap(false)
  local il = K.scroller(LT, RW, H0 - TY - 54); il:SetPoint("TOPLEFT", RX, -TY - 54)
  ph:SetParent(K.backdrop(il, 54)) -- (3.9.0) the boss's name and its loot in a card, beside the bosses' card
  local bPool, sPool, iPool = {}, {}, {}
  local function bossBtn(i)
    local b = bPool[i]
    if b then b:Show() return b end
    b = CreateFrame("Button", nil, bs.child); b:SetSize(BW - 18, 34)
    b.sel = tex(b, "BACKGROUND", C.line, 0.14); b.sel:SetAllPoints(); b.sel:Hide()
    local hl = tex(b, "HIGHLIGHT", {1, 1, 1}, 0.05); hl:SetAllPoints()
    b.num = text(b, 12, C.mute); b.num:SetPoint("LEFT", 8, 6); b.num:SetWidth(20)
    b.n = text(b, 12, C.text); b.n:SetPoint("LEFT", 30, 6); b.n:SetWidth(BW - 60); b.n:SetWordWrap(false)
    b.sub = text(b, 10, C.mute); b.sub:SetPoint("LEFT", 30, -8); b.sub:SetWidth(BW - 60); b.sub:SetWordWrap(false)
    b:SetScript("OnClick", function(self) S.boss = self.bn; NS.DB().cfg.dgBoss = self.bn; P:Refresh() end)
    bPool[i] = b
    return b
  end
  local function sect(i)
    local t = sPool[i]
    if t then t:Show() return t end
    t = label(bs.child, ""); sPool[i] = t
    return t
  end
  local function itemRow(i)
    local r = iPool[i]
    if r then r:Show() return r end
    r = CreateFrame("Frame", nil, il.child); r:SetSize(RW - 10, 26)
    r.icon = K.itemIcon(r, 22); r.icon:SetPoint("LEFT", 6, 0)
    r.icon:EnableMouse(true)
    r.icon:SetScript("OnEnter", function(self) if self.id then K.showItemTip(self, self.id) end end)
    r.icon:SetScript("OnLeave", K.hideTip)
    r.n = text(r, 12, C.text); r.n:SetPoint("LEFT", r.icon, "RIGHT", 8, 0); r.n:SetWidth(186); r.n:SetWordWrap(false)
    r.k = text(r, 11, C.mute); r.k:SetPoint("LEFT", 224, 0); r.k:SetWidth(98); r.k:SetWordWrap(false)
    r.m = text(r, 11, C.text); r.m:SetPoint("LEFT", 326, 0); r.m:SetWidth(RW - 10 - 326 - 124); r.m:SetWordWrap(false)
    r.p = text(r, 11, C.text); r.p:SetPoint("RIGHT", -54, 0); r.p:SetJustifyH("RIGHT")
    r.farm = button(r, "Hunt", 38, 18); r.farm.t:SetFont(K.FONT, 10, ""); r.farm:SetPoint("RIGHT", -8, 0)
    iPool[i] = r
    return r
  end
  local vempty = text(il.child, 12, C.mute); vempty:SetPoint("TOPLEFT", 8, -12); vempty:SetWidth(RW - 30); vempty:SetWordWrap(true)
  local function pct(p)
    if not p or p < 0 then return GREY .. "unknown|r" end
    if p == 0 then return "under 0.1%" end
    return NS.f1(p):gsub("%.0$", "") .. "%"
  end
  -- light marks: Have, Plan, the upgrade arrow, Hunted
  local function marks(x)
    if not x.use then return GREY .. "not for your class|r" end
    local m = {}
    if x.have then table.insert(m, GREEN .. "Have|r") end
    if x.plan then table.insert(m, PINK .. "Plan|r") end
    if not x.have and upgrade(x) then table.insert(m, GREEN .. "^ upgrade|r") end
    return table.concat(m, GREY .. "  ·  |r")
  end

  local function drawView()
    local DB = NS.DB()
    local all = DB.cfg.dgAll
    fMine:SetOn(not all)
    local cur
    for _, d in ipairs(NS.D.dungeons or {}) do if d.n == S.sel then cur = d end end
    if not cur then S.mode = "list"; return drawList() end
    local i = DL.info(cur.n)
    hn:SetText(cur.n .. (i.new and ("  " .. PINK .. "NEW|r") or ""))
    local bits = {}
    if i.lo then table.insert(bits, DL.levels(i)) end
    if i.z then table.insert(bits, i.z .. (i.w and (" (" .. i.w .. ")") or "")) end
    if cur.raid then table.insert(bits, "Raid") end
    if i.note then table.insert(bits, i.note) end
    hi:SetText(table.concat(bits, "  ·  "))
    vmap:SetShown(i.z ~= nil)
    vmap:SetScript("OnClick", function() DL.openMap(cur.n) end)
    -- the tabs
    S.tab = S.tab or "loot"
    local side = panes.side or DL.mySide()
    local qd, qt = DL.questCount(cur.n, side)
    tabs.quests:SetLabel(qt > 0 and ("Quests  " .. qd .. "/" .. qt) or "Quests")
    local nk = #DL.keys(cur.n)
    tabs.key:SetLabel(nk > 0 and "Key" or (GREY .. "Key|r"))
    for k, b in pairs(tabs) do b:SetOn(S.tab == k) end
    LT:SetShown(S.tab == "loot")
    panes.QP:SetShown(S.tab == "quests")
    panes.KP:SetShown(S.tab == "key")
    if S.tab == "quests" then panes.drawQuests(cur) return end
    if S.tab == "key" then panes.drawKey(cur) return end
    -- the boss list: bosses numbered, then other drops
    local cx = context()
    local loot = NS.dungeonLoot(cur, cx, true)
    local byBoss = {}
    for _, g in ipairs(loot) do byBoss[g.boss.n] = g end
    local bosses, other = {}, {}
    for _, b in ipairs(cur.b) do table.insert(DL.isBoss(cur.n, b.n) and bosses or other, b) end
    local found = false
    for _, b in ipairs(cur.b) do if b.n == S.boss then found = true end end
    if not found then S.boss = (bosses[1] or other[1] or {}).n end
    local y, nb, ns = 0, 0, 0
    local function add(b, num)
      nb = nb + 1
      local w = bossBtn(nb)
      w:ClearAllPoints(); w:SetPoint("TOPLEFT", 0, -y)
      w.bn = b.n
      local on = b.n == S.boss
      w.sel:SetShown(on)
      local c = on and C.gold or C.text
      w.n:SetTextColor(c[1], c[2], c[3])
      w.num:SetText(num and tostring(num) or "")
      w.n:SetText(b.n)
      local line = DL.bossLine(cur.n, b.n)
      local nItems = #b.i
      w.sub:SetText((line ~= "" and (line .. "  ·  ") or "") .. nItems .. " item" .. (nItems == 1 and "" or "s"))
      y = y + 36
    end
    local function head2(s)
      ns = ns + 1
      local t = sect(ns)
      t:ClearAllPoints(); t:SetPoint("TOPLEFT", 8, -y - 6); t:SetText(string.upper(s))
      y = y + 24
    end
    if #bosses > 0 then head2(i.out and "Elites and rares" or ("Bosses  ·  " .. #bosses)) end
    for k, b in ipairs(bosses) do add(b, k) end
    if #other > 0 then head2(i.out and "Elites and rares" or "Other drops") end
    for _, b in ipairs(other) do add(b) end
    for k = nb + 1, #bPool do bPool[k]:Hide() end
    for k = ns + 1, #sPool do sPool[k]:Hide() end
    bs:SetContentHeight(y + 6)
    -- the boss's loot
    local sb
    for _, b in ipairs(cur.b) do if b.n == S.boss then sb = b end end
    local g = sb and byBoss[sb.n]
    local num
    for k, b in ipairs(bosses) do if b == sb then num = k end end
    pn:SetText(sb and sb.n or "")
    local pb = {}
    local line = sb and DL.bossLine(cur.n, sb.n) or ""
    if line ~= "" then table.insert(pb, line) end
    if num then table.insert(pb, "Boss " .. num .. " of " .. #bosses) end
    if sb and sb.k then table.insert(pb, "drop chances from " .. K.num(sb.k) .. " kills") end
    pi:SetText(table.concat(pb, "  ·  "))
    local yy, ni = 0, 0
    for _, x in ipairs(g and g.rows or {}) do
      if all or x.use then
        ni = ni + 1
        local r = itemRow(ni)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -yy)
        local it = x.it
        r.icon:SetItem(K.iconOf(it.id), it.q); r.icon.id = it.id
        r.n:SetText((x.use and K.qhex(it.q) or GREY) .. (x.base and (x.base .. GREY .. "  random bonus|r") or it.n) .. "|r")
        r.k:SetText(NS.itemKind(it))
        r.m:SetText(marks(x))
        r.p:SetText(pct(x.p))
        r.farm:SetOn(x.star)
        r.farm:SetShown(x.use)
        local key = x.key
        r.farm:SetScript("OnClick", function()
          local stars = NS.DB().stars
          if x.star then for _, k in ipairs(x.keys) do stars[k] = nil end else stars[key] = true end
          NS.refreshAll()
        end)
        yy = yy + 26
      end
    end
    for k = ni + 1, #iPool do iPool[k]:Hide() end
    if ni == 0 then
      vempty:SetText(g and "Nothing here your class can use. Turn off Usable by me to see all of it." or "No loot recorded for this one.")
      vempty:Show(); yy = 40
    else vempty:Hide() end
    il:SetContentHeight(yy)
  end

  -- the dungeon you're in, if you open the page inside one
  local function here()
    local name = GetInstanceInfo and GetInstanceInfo()
    if not name or name == "" then return nil end
    for _, d in ipairs(NS.D.dungeons or {}) do if d.n == name or d.n:find(name, 1, true) == 1 then return d.n end end
  end

  function P:Refresh()
    local DB = NS.DB()
    if not S.mode then
      local h = here()
      if h then S.sel, S.mode = h, "view"
      else S.sel = DB.cfg.dungeon; S.mode = (DB.cfg.dgView and S.sel) and "view" or "list" end
      S.boss = DB.cfg.dgBoss
      S.tab = DB.cfg.dgTab
    end
    LV:SetShown(S.mode == "list"); VV:SetShown(S.mode == "view")
    if S.mode == "view" then drawView() else drawList() end
    LV:SetShown(S.mode == "list"); VV:SetShown(S.mode == "view")
  end
  P.select = function(name, boss)
    S.sel, S.mode, S.boss = name, "view", boss
    local c = NS.DB().cfg
    c.dungeon, c.dgView, c.dgBoss = name, true, boss
    P:Refresh()
  end
  P.boss = function(bn) S.boss = bn; NS.DB().cfg.dgBoss = bn; P:Refresh() end
  P.tab = function(t) S.tab = t; NS.DB().cfg.dgTab = t ~= "loot" and t or nil; P:Refresh() end
  P.back = function() S.mode = "list"; NS.DB().cfg.dgView = nil; P:Refresh() end
  P.rows, P.items = rowPool, iPool
  return P
end

-- ---------------------------------------------------------------- Dungeon runs (2.9.78)
-- A run starts when you enter a dungeon or raid and goes on if you come back to the same one within an hour (after a
-- death, say). It ends when the game says the instance was reset, when you go into another one, or with End run. The
-- clock starts at the group's first kill (2.21.0; it was the first fight). Bosses come from the game's encounter events,
-- and from targets seen dead that are bosses in the loot data (Data.lua's dungeons) as a fallback; the boss list is that
-- data's, narrowed to a wing at the first kill (Dire Maul, Stratholme). Gold (coin and your shares, quest rewards and your
-- own loot, through the shared gold counter NS.ledger, 2.21.0; other players' items stopped counting in 3.10.1), mob XP and deaths are counted.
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
-- (3.4.0) clear the finished runs (the Dungeon runs page's Clear history; the run going on now stays)
function R.clearHist()
  local s = store()
  local n = #s.hist
  s.hist = {}
  R.bossMemo = nil
  return n
end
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
-- (2.11.0) the bosses to show for a run, in kill order. The order comes from, first to last: Data.lua's dinfo (ko, the
-- usual kill order, kx the optional ones: rares, summons, one of several; kw wings that share one map, picked at the
-- first kill), the Raids page for WoW: Forever's raids, then the loot data's bosses with your fullest past run's kills
-- first. Returns the bosses ({name, ...}), the optional ones, and whether the wing isn't known yet.
local function dinfo(n) return (NS.D.dinfo or {})[n] or {} end
local function entry(dn) for _, d in ipairs(NS.D.dungeons or {}) do if d.n == dn then return d end end end
R.entry = entry
-- a loot data entry's bosses, in its order (no trash, kinds of mobs or chests)
local function dataBosses(dn)
  local d, out, seen = entry(dn), {}, {}
  if not d then return out end
  for _, b in ipairs(d.b or {}) do
    if isBoss(b.n) and DL.isBoss(dn, b.n) then
      for part in (b.n .. " / "):gmatch("(.-) / ") do
        if isBoss(part) and not seen[part] then seen[part] = true; table.insert(out, part) end
      end
    end
  end
  return out
end
-- the order you killed them in your fullest past run there (wing or instance), to put first
local function learned(dn, list)
  local best
  for _, r in ipairs(store().hist) do
    if (r.wing == dn or r.name == dn) and #r.kills > 0 and (not best or #r.kills > #best.kills) then best = r end
  end
  if not best then return list end
  local inList, out, used = {}, {}, {}
  for _, n in ipairs(list) do inList[plainName(n)] = n end
  for _, k in ipairs(best.kills) do
    local n = inList[plainName(k.n)]
    if n and not used[n] then used[n] = true; table.insert(out, n) end
  end
  for _, n in ipairs(list) do if not used[n] then table.insert(out, n) end end
  return out
end
-- one loot data entry's bosses and optional ones, and where the order came from ("set", "raid" or "data")
function R.orderFor(dn)
  local i = dinfo(dn)
  if i.ko then return i.ko, i.kx or {}, "set" end
  for _, r in ipairs(NS.D.raids or {}) do
    if r.n == dn then
      local l = {}
      for _, w in ipairs(r.wings or {}) do for _, b in ipairs(w.b or {}) do table.insert(l, b.n) end end
      if #l > 0 then return l, {}, "raid" end
    end
  end
  return learned(dn, dataBosses(dn)), {}, "data"
end
function R.bosses(run)
  -- the same lists until the wing is picked or a run is added to the history (drawn every second)
  local key = tostring(run.name) .. "/" .. tostring(run.wing) .. "/" .. #store().hist
  local m = R.bossMemo
  if m and m.key == key and m.run == run then return m[1], m[2], m[3] end
  local a, b, c = R.bossList(run)
  R.bossMemo = {key = key, run = run, a, b, c}
  return a, b, c
end
function R.bossList(run)
  local i = dinfo(run.name)
  local list, opt, seen = {}, {}, {}
  local function add(t, l) for _, n in ipairs(l or {}) do if not seen[n] then seen[n] = true; table.insert(t, n) end end end
  if i.kw then
    for _, w in ipairs(i.kw) do
      if w.n == run.wing then add(list, w.b); add(opt, w.x); add(opt, dinfo(w.n).kx) end
    end
    if not run.wing then add(opt, i.kx) end
    return list, opt, not run.wing
  end
  local wings, whole = R.entries(run.name)
  for _, d in ipairs(wings) do
    if not run.wing or run.wing == d.n or #wings == 1 then
      local l, x = R.orderFor(d.n)
      add(list, l); add(opt, x)
    end
  end
  if whole then add(opt, dataBosses(whole.n)) end
  return list, opt, #wings > 1 and not run.wing
end
-- every boss name of the instance (all wings, optional ones), lower case -> its wing's name, or false when a kill
-- doesn't say which wing (rares of the whole instance)
function R.bossIndex(name)
  local out = {}
  local i = dinfo(name)
  if i.kw then
    for _, w in ipairs(i.kw) do
      for _, n in ipairs(w.b) do out[plainName(n)] = w.n end
      for _, n in ipairs(w.x or {}) do out[plainName(n)] = w.n end
      for _, n in ipairs(dinfo(w.n).kx or {}) do out[plainName(n)] = out[plainName(n)] or false end
    end
    for _, n in ipairs(i.kx or {}) do if out[plainName(n)] == nil then out[plainName(n)] = false end end
    return out
  end
  local wings, whole = R.entries(name)
  for _, d in ipairs(wings) do
    local l, x = R.orderFor(d.n)
    for _, n in ipairs(l) do out[plainName(n)] = d.n end
    for _, n in ipairs(x) do out[plainName(n)] = d.n end
    for _, n in ipairs(dataBosses(d.n)) do out[plainName(n)] = out[plainName(n)] or d.n end
  end
  if whole then for _, n in ipairs(dataBosses(whole.n)) do if out[plainName(n)] == nil then out[plainName(n)] = false end end end
  return out
end
-- the loot data entries a run's bosses drop from: the instance, its wings, and wings that are entries of their own
function R.lootEntries(run)
  local out, seen = {}, {}
  local function add(d) if d and not seen[d.n] then seen[d.n] = true; table.insert(out, d) end end
  local wings, whole = R.entries(run.name)
  for _, d in ipairs(wings) do add(d) end
  add(whole); add(entry(run.name))
  for _, w in ipairs(dinfo(run.name).kw or {}) do add(entry(w.n)) end
  return out
end
-- a boss's loot entry: {dn = entry name, bn = the entry's boss name (can be "A / B"), b = the boss}
function R.lootOf(run, boss)
  local key = plainName(boss)
  for _, d in ipairs(R.lootEntries(run)) do
    for _, b in ipairs(d.b or {}) do
      for part in (b.n .. " / "):gmatch("(.-) / ") do
        if plainName(part) == key then return {dn = d.n, bn = b.n, b = b} end
      end
    end
  end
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
-- (2.12.0) how long you've been in, from coming in (the Dungeon runs page and the history still show it)
function R.inFor(run)
  if not run or not run.enter then return 0 end
  return math.max(0, (run.stop or run.left or now()) - run.enter)
end
function R.elapsed(run)
  if not run or not run.clock then return 0 end
  return (run.stop or (run.left or now())) - run.clock
end
function R.start(name, kind, map, size)
  local run = {name = name, kind = kind, map = map, size = size, enter = now(), kills = {}, xp = 0, money = 0, loot = {}, deaths = 0,
    g = NS.ledger.fresh()}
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
-- (2.21.0) the run's clock starts at the group's first kill (a mob or a boss), not at the first pull or at coming in:
-- walking to the first pack and a pull that drags on used to put the tracker's Time ahead (5:39 against 5:22).
-- Kills come from PARTY_KILL and UNIT_DIED where the client sends them, the kill XP line, a boss's encounter, a dead
-- target, and, when none of those came, the first loot (there's no loot without a kill).
function R.started(run)
  run = run or (R.inside and R.cur())
  if run and not run.clock then run.clock = now(); return true end
  return false
end
-- a unit that died, by its GUID: a creature (not a player or a pet) starts the clock
function R.diedGUID(guid)
  if type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) then return false end
  local kind = guid:match("^(%a+)%-")
  if kind ~= "Creature" and kind ~= "Vehicle" then return false end
  return R.started()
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
-- (2.11.0) the run's gold: the coin you looted and your share of the group's ("You loot 3 Silver", "Your share of the
-- loot is 1 Silver, 27 Copper."), plus quest rewards handed in inside. It used to be every rise in your balance, which
-- missed money that came in while the game still counted a vendor window open, and lost what came in between a
-- zone change and the next money event. The balance stays the count for a client that shows no loot money lines.
local function amountPattern(fmt, def)
  return ((fmt or def):gsub("%%d", "(%%d+)"))
end
function R.coinsIn(s)
  if type(s) ~= "string" then return nil end
  local g = tonumber(s:match(amountPattern(GOLD_AMOUNT, "%d Gold")) or 0)
  local si = tonumber(s:match(amountPattern(SILVER_AMOUNT, "%d Silver")) or 0)
  local c = tonumber(s:match(amountPattern(COPPER_AMOUNT, "%d Copper")) or 0)
  local v = g * 10000 + si * 100 + c
  return v > 0 and v or nil
end
function R.moneyMsg(msg)
  if type(msg) ~= "string" then return nil end
  for _, f in ipairs({{LOOT_MONEY_SPLIT_GUILD, "Your share of the loot is %s. (%s deposited to guild bank)"}, {LOOT_MONEY_SPLIT, "Your share of the loot is %s."},
    {YOU_LOOT_MONEY_GUILD, "You loot %s (%s deposited to guild bank)"}, {YOU_LOOT_MONEY, "You loot %s"}}) do
    local fmt = f[1] or f[2]
    local pre = type(fmt) == "string" and fmt:match("^(.-)%%s")
    if pre and pre ~= "" and msg:sub(1, #pre) == pre then
      -- only the part before a guild deposit: that much went to your bags
      local rest = msg:sub(#pre + 1)
      local cut = fmt:match("%%s(.-)%%s")
      if cut and cut ~= "" then local at = rest:find(cut, 1, true); if at then rest = rest:sub(1, at - 1) end end
      return R.coinsIn(rest)
    end
  end
  return nil
end
-- (2.12.0) the run's gold for the tracker: the money you got plus what the items you looted sell for
-- (2.21.0) from the shared gold counter (NS.ledger, below): coin, quest gold and your loot (3.10.1: not your
-- party's items), valued the same way as the pop-out gold tracker. A run saved before 2.21.0 has no counter and keeps the old sum.
function R.runGold(run)
  if run.g then return NS.ledger.totals(run.g).total end
  return (run.money or 0) + R.lootValue(run)
end
function R.sumMoney(run)
  if run.g then
    local g = run.g
    run.money = ((g.coinSeen and g.coin or g.bal) or 0) + (g.quest or 0)
  elseif run.coin then run.money = run.coin + (run.quest or 0) else run.money = run.bal or 0 end
  return run.money
end
-- (2.12.0) read by the line's start ("You receive loot: "), not the whole line: a client that leaves off the closing
-- full stop, or adds anything after the item, no longer loses every item (the tracker read "Loot 0c" all run)
local function prefixOf(fmt, def)
  fmt = type(fmt) == "string" and fmt or def
  return fmt:match("^(.-)%%s") or ""
end
-- the item link (or a bare [Name]) at the start of s, and the stack count after it ("x2")
local function linkAndCount(rest)
  local link = rest:match("(|c%x+|H.-|h.-|h|r)") or rest:match("(|H.-|h.-|h)") or rest:match("(%[.-%])")
  if not link then return nil end
  local after = rest:sub((rest:find(link, 1, true) or 0) + #link)
  return link, tonumber(after:match("^x(%d+)") or after:match("^ ?x ?(%d+)")) or 1
end
function R.lootItem(msg)
  if type(msg) ~= "string" then return nil end
  for _, f in ipairs({{LOOT_ITEM_SELF_MULTIPLE, "You receive loot: %sx%d."}, {LOOT_ITEM_SELF, "You receive loot: %s."}}) do
    local pre = prefixOf(f[1], f[2])
    if pre ~= "" and msg:sub(1, #pre) == pre then return linkAndCount(msg:sub(#pre + 1)) end
  end
  return nil
end
-- (3.14.2) an item the game put in your bags: "You receive item: [Depleted Eye of Influence]." Quest rewards come this
-- way, and so do items you buy from a vendor or take from mail, which aren't earnings: the trackers count one only
-- from a quest window (NS.extras.gtrack.questReward; 3.14.3: accepting a quest too, not only handing it in).
function R.pushedItem(msg)
  if type(msg) ~= "string" then return nil end
  for _, f in ipairs({{LOOT_ITEM_PUSHED_SELF_MULTIPLE, "You receive item: %sx%d."}, {LOOT_ITEM_PUSHED_SELF, "You receive item: %s."}}) do
    local pre = prefixOf(f[1], f[2])
    if pre ~= "" and msg:sub(1, #pre) == pre then return linkAndCount(msg:sub(#pre + 1)) end
  end
  return nil
end
-- (2.21.0) a party or raid member's loot: "Hito Hitos receives loot: [Mote of Unstable Magic]x2." -> name, link, count.
-- Your own lines ("You receive loot") and pushed items ("receives item") aren't this.
function R.partyLoot(msg)
  if type(msg) ~= "string" then return nil end
  for _, f in ipairs({{LOOT_ITEM_MULTIPLE, "%s receives loot: %sx%d."}, {LOOT_ITEM, "%s receives loot: %s."}}) do
    local fmt = type(f[1]) == "string" and f[1] or f[2]
    local mid = fmt:match("^%%s(.-)%%s")
    if mid and mid ~= "" then
      local at = msg:find(mid, 1, true)
      if at and at > 1 then
        local who = msg:sub(1, at - 1)
        local link, n = linkAndCount(msg:sub(at + #mid))
        if link and not who:find("|", 1, true) then return who, link, n end
      end
    end
  end
  return nil
end
-- a loot line into a run: yours into its loot list (the history shows it) and both into its gold counter
function R.lootMsg(msg)
  local run = R.inside and R.cur()
  if not run then return end
  local link, n = R.lootItem(msg)
  if link then
    table.insert(run.loot, {l = link, c = n})
    if run.g then NS.ledger.add(run.g, link, n) end
    R.started(run)
    return
  end
  -- (3.14.2) a quest reward item counts, like the quest's gold; a vendor buy or mail doesn't. (3.14.3) so does an item
  -- a quest gives you as you accept it, at its real price
  local pl, pn = R.pushedItem(msg)
  if pl then
    local G = NS.extras and NS.extras.gtrack
    if G and G.questReward and G.questReward() then
      table.insert(run.loot, {l = pl, c = pn})
      if run.g then NS.ledger.add(run.g, pl, pn) end
    end
    return
  end
  -- (3.10.1) other players' items aren't yours, so a party loot line counts nothing. Your share of their coin comes
  -- in its own line ("Your share of the loot is ...") and counts once, as cash.
end
-- (2.12.0) XP from kills: "Rattlegore dies, you gain 1,234 experience." (a level 60 gets none, so it reads 0)
function R.killXP(msg)
  if type(msg) ~= "string" then return nil end
  local fmt = type(COMBATLOG_XPGAIN_FIRSTPERSON) == "string" and COMBATLOG_XPGAIN_FIRSTPERSON or "%s dies, you gain %d experience."
  local mid = fmt:match("%%s(.-)%%d")
  if not mid or mid == "" then return nil end
  local at = msg:find(mid, 1, true)
  if not at then return nil end
  local num = msg:sub(at + #mid):match("^([%d,%. ]+)")
  num = num and tonumber((num:gsub("[,%. ]", "")))
  return num
end
-- what the loot is worth (items the game hasn't loaded yet count when it has): (2.21.0) yours from the run's gold
-- counter (3.10.1: your party's items left out); a run saved before 2.21.0, yours at a vendor
function R.lootValue(run)
  if run.g then return NS.ledger.totals(run.g).items end
  local v = 0
  for _, e in ipairs(run.loot or {}) do
    -- (3.1.2) asked for the 11th value, the icon, not the price (the 12th with the call's own result first): now the
    -- shared counter's lookup
    if not e.v or e.v == 0 then NS.ledger.fill(e) end
    v = v + (e.v or 0) * (e.c or 1)
  end
  return v
end
-- ---------------------------------------------------------------- the shared gold counter (2.21.0)
-- One counter for both trackers, so the dungeon tracker's Gold and the pop-out gold tracker always count the same way.
-- A counter is a table: {coin, coinSeen, bal, quest, n, pn, items = {[id] = {l, c, p, t, v, q, i, b, a}}}.
--  * coin: the loot money lines ("You loot 3 Silver", "Your share of the loot is 5 Silver, 58 Copper."), so your share
--    of what the group looted counts. bal: the balance going up from loot or an unknown source, used only when the
--    client shows no money lines (coinSeen stays nil). quest: quest rewards.
--  * items by id: c = how many you looted, p = how many your party or raid looted ("Hito Hitos receives loot: ...");
--    p is kept for the record but isn't counted in any sum (3.10.1: their items aren't yours).
--    v vendor price, q quality, i icon, b bound, a auction price (your last scan; refreshed every 30 seconds).
--  * an item's worth (3.1.0): your last auction scan's price when it has one, for anything above Poor that isn't
--    soulbound; the vendor price for soulbound items, Poor items and items with no scan. cfg.gtValue "vendor" values
--    everything at a vendor (the gold tracker's Items line flips it, for both trackers). Before 3.1.0 it was the
--    higher of the two.
--  * cash (coin and quest gold) is money in your bags; the items are an estimate of what the loot would bring.
-- The dungeon tracker keeps one per run (run.g); the gold tracker one per session (Extras.lua, DB.gtrack.cur).
local LG = {}
NS.ledger = LG
R.ledger = LG
LG.QHEX = {[0] = "9d9d9d", "ffffff", "1eff00", "0070dd", "a335ee", "ff8000"}
local QBYHEX = {}
for q, h in pairs(LG.QHEX) do QBYHEX[h] = q end
function LG.fresh() return {coin = 0, bal = 0, quest = 0, n = 0, pn = 0, items = {}} end
-- (3.1.0) how an item was priced, in short, and the rule in a sentence
LG.HOW = {ah = "auction", bound = "vendor, soulbound", vendor = "vendor"}
function LG.howText(mode)
  if mode == "vendor" then return "Loot is valued at a vendor (click Loot, estimated on the gold tracker for auction prices). It isn't sold yet." end
  return "Loot is valued at your last auction scan where it has a price, and at a vendor for soulbound items, Poor items, items with no scan and items whose scan is under the vendor price. It isn't sold yet."
end
function LG.mode()
  local DB = NS.DB and NS.DB()
  return DB and DB.cfg and DB.cfg.gtValue or nil
end
-- (3.1.2) an item's info from the game: C_Item.GetItemInfo first, then GetItemInfo, by link then by id. Hidden
-- ("secret") values count as missing. Returns quality, vendor price, icon, bind type and which call answered; asks the
-- game to load an item it doesn't have yet. LG.api remembers what answered last, for /lab selftest.
local function plain(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) and v or nil end
function LG.info(link, id)
  local fns = {}
  if C_Item and type(C_Item.GetItemInfo) == "function" then fns[#fns + 1] = {C_Item.GetItemInfo, "C_Item.GetItemInfo"} end
  if type(GetItemInfo) == "function" then fns[#fns + 1] = {GetItemInfo, "GetItemInfo"} end
  for _, f in ipairs(fns) do
    for _, key in ipairs({link, id}) do
      if key ~= nil then
        local ok, name, _, q, _, _, _, _, _, _, icon, price, _, _, bind = pcall(f[1], key)
        if ok and plain(name) then
          LG.api = f[2]
          return plain(q), plain(price), plain(icon), plain(bind), f[2]
        end
      end
    end
  end
  if id and C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then pcall(C_Item.RequestLoadItemDataByID, id) end
  return nil
end
-- (3.1.2) an item's icon without its full info (the game knows icons before it has loaded the item)
function LG.icon(id)
  if not id then return nil end
  if C_Item and type(C_Item.GetItemIconByID) == "function" then
    local ok, ic = pcall(C_Item.GetItemIconByID, id)
    if ok and plain(ic) then return ic end
  end
  local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if type(f) == "function" then
    local ok, _, _, _, _, ic = pcall(f, id)
    if ok and plain(ic) then return ic end
  end
  return nil
end
-- (3.1.2) what an item sells to a vendor for, from the addon's own table (the game's price wins when it has one)
function LG.sellData(id)
  local t = Bulwark_Data and Bulwark_Data.sell
  return t and id and t[id] or nil
end
-- an item's quality, vendor price, icon and whether it's bound, from the game (or the link's colour). (3.1.2) Before,
-- only GetItemInfo by link was asked, so on a client where it gave nothing every item counted 0 at a vendor and showed
-- a question mark: now C_Item.GetItemInfo and the item's id are tried too, the icon comes from the item's id, and the
-- vendor price falls back to the addon's table. A price of 0 from the game is asked again later.
function LG.fill(e)
  local id = type(e.l) == "string" and tonumber(e.l:match("item:(%d+)")) or tonumber(e.l)
  local t = now()
  if (not e.v or e.v == 0 or e.q == nil or e.i == nil) and (not e.ft or t - e.ft >= 2 or t < e.ft) then
    e.ft = t
    local q, price, icon, bind = LG.info(e.l, id)
    if q then e.q = q end
    if type(price) == "number" and price > 0 then e.v, e.vs = price, nil end
    if icon then e.i = icon end
    if bind then e.b = (bind == 1 or bind == 4) or nil end
    if not e.v or e.v == 0 then
      local d = LG.sellData(id)
      if d then e.v, e.vs = d, "data" end
    end
    if e.i == nil then e.i = LG.icon(id) end
    if e.v and e.v > 0 and e.q ~= nil and e.i ~= nil then e.ft = nil end
  end
  if e.q == nil then local h = type(e.l) == "string" and e.l:match("^|cff(%x%x%x%x%x%x)"); e.q = h and QBYHEX[h:lower()] end
  return e
end
-- your last auction scan's price: the auction addon this addon already reads (NS.ahPrice), or a second one's public
-- price call when the first has none
function LG.ahPrice(id)
  if type(id) ~= "number" then return nil end
  if NS.ahPrice then
    local ok, p = pcall(NS.ahPrice, id)
    if ok and type(p) == "number" and p > 0 then return p end
  end
  local api = rawget(_G, "TSM_API")
  if type(api) == "table" and type(api.GetCustomPriceValue) == "function" then
    local ok, p = pcall(api.GetCustomPriceValue, "dbmarket", "i:" .. id)
    if ok and type(p) == "number" and p > 0 then return p end
  end
  return nil
end
-- (3.17.0) an item the tracker kept: Leon's Loot Goblin prices it by its link first (a random-suffix piece gets its
-- suffix's price), then by id as above
function LG.ahPriceOf(e, id)
  if type(e) == "table" and type(e.l) == "string" and NS.goblinPrice then
    local ok, p = pcall(NS.goblinPrice, e.l)
    if ok and type(p) == "number" and p > 0 then return p end
  end
  return LG.ahPrice(id)
end
LG.ahAt = setmetatable({}, {__mode = "k"})
function LG.prices(c, force)
  local t = now()
  local at = LG.ahAt[c]
  if not force and at and t - at < 30 and t >= at then return end
  LG.ahAt[c] = t
  for id, e in pairs(c.items or {}) do e.a = LG.ahPriceOf(e, tonumber(id)) end
end
-- one item's worth, and how it was priced: "ah" (your last auction scan), "bound" (soulbound: vendor), "vendor".
-- (3.14.4) an item never counts under what a vendor pays: a scan price under the vendor price counts the vendor price.
-- The auction addon keeps one price per item id, the cheapest listing of any version of it, so a green's price can be
-- a cheap listing of the same item with another "of the ..." ending, or an old scan.
function LG.each(e, mode)
  local v = e.v or 0
  if e.b then return v, "bound" end
  if mode ~= "vendor" and e.a and (e.q or 1) >= 1 and e.a >= v then return e.a, "ah" end
  return v, "vendor"
end
-- coin from a loot money line
function LG.money(c, v)
  if not c or not v or v <= 0 then return end
  c.coin, c.coinSeen = (c.coin or 0) + v, true
end
-- an item looted: by you (who nil) or by someone in your group (who = their name)
function LG.add(c, link, n, who)
  local id = type(link) == "string" and tonumber(link:match("item:(%d+)"))
  if not c or not id then return nil end
  c.items = c.items or {}
  local e = c.items[id]
  if not e then e = {l = link, c = 0}; c.items[id] = e end
  if type(e.l) == "string" and not e.l:find("|H", 1, true) and link:find("|H", 1, true) then e.l = link end
  n = n or 1
  if who then e.p = (e.p or 0) + n; c.pn = (c.pn or 0) + n
  else e.c = (e.c or 0) + n; c.n = (c.n or 0) + n end
  e.t = now()
  LG.fill(e)
  if e.a == nil then e.a = LG.ahPriceOf(e, id) end
  return e, id
end
-- a change of your balance: quest rewards, and loot money a client shows no line for (selling, mail, trades and the
-- auction house aren't loot)
function LG.moved(c, d, src)
  if not c or not d or d <= 0 then return end
  if src == "quest" then c.quest = (c.quest or 0) + d
  elseif src == "loot" or src == "other" then c.bal = (c.bal or 0) + d end
end
-- the counter's sums: coin (the lines, or the balance without them), quest, your items (items, n, by quality q, list
-- best first), the vendor and auction values of your items, and the total. (3.10.1) party and pn stay 0: other players'
-- items aren't yours; your share of their coin is already in coin
function LG.totals(c, mode)
  if mode == nil then mode = LG.mode() end
  local t = {coin = (c.coinSeen and c.coin or c.bal) or 0, quest = c.quest or 0, vendor = 0, ah = 0, ahN = 0, items = 0, n = 0,
    party = 0, pn = 0, pvendor = 0, q = {}, list = {}, plist = {}, byAH = 0, byBound = 0, byVendor = 0,
    mineAH = 0, mineAHn = 0, mineV = 0, mineVn = 0}
  for _, e in pairs(c.items or {}) do
    LG.fill(e)
    local each, how = LG.each(e, mode)
    local all = e.c or 0
    if how == "ah" then t.byAH = t.byAH + all elseif how == "bound" then t.byBound = t.byBound + all else t.byVendor = t.byVendor + all end
    local n = e.c or 0
    if n > 0 then
      t.n = t.n + n
      t.vendor = t.vendor + (e.v or 0) * n
      if e.a and not e.b and (e.q or 1) >= 1 then t.ah = t.ah + e.a * n; t.ahN = t.ahN + n end
      t.items = t.items + each * n
      -- (3.10.1) your items split by how each was priced; the two add up to t.items
      if how == "ah" then t.mineAH, t.mineAHn = t.mineAH + each * n, t.mineAHn + n
      else t.mineV, t.mineVn = t.mineV + each * n, t.mineVn + n end
      local x = t.q[e.q or 1] or {n = 0, v = 0}
      t.q[e.q or 1] = x
      x.n, x.v = x.n + n, x.v + each * n
      table.insert(t.list, {e = e, v = each * n, how = how})
    end
    -- (3.10.1) p (what others in your group looted, counted from 2.21.0 to 3.5.0) is left out: it isn't yours
  end
  local function best(a, b) if a.v ~= b.v then return a.v > b.v end return ((a.e.c or 0) + (a.e.p or 0)) > ((b.e.c or 0) + (b.e.p or 0)) end
  table.sort(t.list, best)
  table.sort(t.plist, best)
  -- (3.1.0) cash is money in your bags; est is what the loot would bring (not sold yet)
  t.cash = t.coin + t.quest
  t.est = t.items
  t.total = t.cash + t.est
  return t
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
-- (2.21.0) events that come often draw nothing themselves: the window redraws each second, and a kill or a learned
-- portrait draws when it happens
R.QUIET = {UNIT_HEALTH = true, UNIT_FLAGS = true, UPDATE_MOUSEOVER_UNIT = true, NAME_PLATE_UNIT_ADDED = true, PLAYER_TARGET_CHANGED = true,
  PARTY_KILL = true, UNIT_DIED = true}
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
  elseif event == "PLAYER_TARGET_CHANGED" then
    R.learnUnit("target")
  elseif event == "UPDATE_MOUSEOVER_UNIT" then
    R.learnUnit("mouseover")
  elseif event == "NAME_PLATE_UNIT_ADDED" then
    R.learnUnit(a1)
  elseif event == "PARTY_KILL" then
    R.diedGUID(a2)
  elseif event == "UNIT_DIED" then
    R.diedGUID(a1)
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
    R.moneyLast = m
    if run and d > 0 then
      local GT = NS.extras and NS.extras.gold
      local src = GT and GT.source and GT.source() or "other"
      -- (2.11.0) the balance is only a fallback for a client that shows no loot money lines, and quest rewards
      if src ~= "vendor" then run.bal = (run.bal or 0) + d end
      if src == "quest" then run.quest = (run.quest or 0) + d end
      if run.g then NS.ledger.moved(run.g, d, src) end
      R.sumMoney(run)
    end
  elseif event == "CHAT_MSG_MONEY" then
    local run = R.cur()
    local c = run and R.moneyMsg(a1)
    if c then
      run.coin = (run.coin or 0) + c
      if run.g then NS.ledger.money(run.g, c) end
      R.sumMoney(run)
      R.started(run)
    end
  elseif event == "CHAT_MSG_LOOT" then
    R.lootMsg(a1)
  elseif event == "CHAT_MSG_COMBAT_XP_GAIN" then
    local run = R.cur()
    local x = run and R.killXP(a1)
    if x then run.mxp = (run.mxp or 0) + x; R.started(run) end
  elseif event == "PLAYER_DEAD" then
    local run = R.cur()
    if run then run.deaths = run.deaths + 1 end
  elseif event == "CHAT_MSG_SYSTEM" then
    R.systemMsg(a1)
  end
  -- (2.11.0) health and flag changes come many times a second: a kill they find draws by itself, the clock each second
  if R.draw and not R.QUIET[event] then pcall(R.draw) end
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
  -- (2.21.0) any dead enemy you can see starts the clock (the kill events are the first choice)
  if not run.clock and R.inside and UnitCanAttack then
    local okA, foe = pcall(UnitCanAttack, "player", u)
    if okA and foe == true then R.started(run) end
  end
  R.idx = (R.idxFor == run.name and R.idx) or R.bossIndex(run.name)
  R.idxFor = run.name
  if R.idx[plainName(name)] ~= nil then R.kill(name) end
end
do
  local f = CreateFrame("Frame")
  R.frame = f
  for _, e in ipairs({"PLAYER_ENTERING_WORLD", "ZONE_CHANGED_NEW_AREA", "ENCOUNTER_END", "BOSS_KILL", "PARTY_KILL", "UNIT_DIED", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "NAME_PLATE_UNIT_ADDED",
    "PLAYER_XP_UPDATE", "PLAYER_MONEY", "CHAT_MSG_MONEY", "CHAT_MSG_COMBAT_XP_GAIN", "CHAT_MSG_LOOT", "PLAYER_DEAD", "CHAT_MSG_SYSTEM", "PLAYER_REGEN_ENABLED", "UNIT_HEALTH", "UNIT_FLAGS"}) do pcall(f.RegisterEvent, f, e) end
  f:SetScript("OnEvent", function(_, event, ...)
    if not NS.DB or not NS.DB() then return end
    local ok, err = pcall(R.event, event, ...)
    if not ok and NS.report then NS.report("dungeon runs", err) end
  end)
end

-- the small tracker window, in dungeons and raids (Settings on the Dungeon runs page: cfg.runTracker)
-- (2.11.0) a framed panel: header with the instance, collapse, lock and hide; "3 / 13 defeated" with a bar; the bosses
-- in kill order with a portrait (2.21.0: learned from the boss or read from the journal by encounter), a tick and kill time when
-- down, and marks for what each drops for you (in your plan, BiS, an upgrade for your goal); collapsed to the next
-- few bosses (cfg.runOpen opens all, the optional ones last); footer with time, XP, gold and loot value, then deaths,
-- instances this hour and your best time. Click a boss: its loot on the Dungeons page; hover one: every drop as icons
-- (2.21.0). cfg.runLocked stops dragging.
function R.wanted()
  local cfg = NS.DB().cfg
  return R.inside and cfg.runTracker ~= false and not R.hidden and R.cur() ~= nil
end
R.NEXT, R.MAX, R.W, R.ROW, R.HEAD = 5, 24, 250, 26, 34
R.TIPITEMS = 5
local STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12:12|t"
local UP = "|TInterface\\Buttons\\Arrow-Up-Up:13:13:0:0:32:32:0:32:0:32:77:255:115|t"
local SKULL = "Interface\\TargetingFrame\\UI-TargetingFrame-Skull"
-- coins in short: the two biggest (22g 44s, 12s 70c, 9c)
function R.coins(c)
  c = math.floor(c or 0)
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  local G, S, K = "|cffffd35ag|r", "|cffc7c7cfs|r", "|cffeda55fc|r"
  if g > 0 then return g .. G .. " " .. s .. S end
  if s > 0 then return s .. S .. " " .. k .. K end
  return k .. K
end
-- what you'd want from a boss, for your goal: {plan, bis, up (counts), top (the best item), list (items, best first)}.
-- What you have or can't use is left out. Worked out again when your goal, plan or gear changes (every 10 s at most).
function R.wants(run, boss)
  local now1 = GetTime and GetTime() or now()
  if not R.cx or not R.cxAt or now1 - R.cxAt > 10 or now1 < R.cxAt then
    local ok, cx = pcall(NS.dungeonContext)
    R.cx, R.cxAt, R.wantCache = ok and cx or nil, now1, {}
  end
  local cx = R.cx
  if not cx then return nil end
  local key = (run.wing or run.name) .. "/" .. boss
  if R.wantCache[key] ~= nil then return R.wantCache[key] or nil end
  local e = R.lootOf(run, boss)
  local out = {plan = 0, bis = 0, up = 0, list = {}, at = e}
  for _, it in ipairs(e and e.b.i or {}) do
    local x = NS.dungeonItem(it[1], cx)
    if x and x.use and not x.have then
      x.p, x.base = it[2], it[3]
      x.up = upgrade(x)
      x.score = (x.plan and 4 or 0) + (x.bis and 3 or 0) + (x.up and 2 or 0) + (x.rank and (1 - x.rank / 100) or 0)
      if x.plan then out.plan = out.plan + 1 end
      if x.bis then out.bis = out.bis + 1 end
      if x.up then out.up = out.up + 1 end
      if x.score > 0 then table.insert(out.list, x) end
    end
  end
  table.sort(out.list, function(a, b) return a.score > b.score end)
  out.top = out.list[1]
  R.wantCache[key] = (out.top or e) and out or false
  return R.wantCache[key] or nil
end
-- a boss's marks: plan (star), BiS, upgrade (green arrow)
function R.marks(w)
  if not w then return "" end
  local m = {}
  if w.plan > 0 then table.insert(m, STAR) end
  if w.bis > 0 then table.insert(m, "|cffffd35aBiS|r") end
  if w.up > 0 then table.insert(m, UP) end
  return table.concat(m, " ")
end
-- the game's Encounter Journal portraits for an instance, when the client has one: plain boss name -> {icon, disp}
function R.portraits(name)
  R.ej = R.ej or {}
  if R.ej[name] ~= nil then return R.ej[name] end
  local out = false
  if EJ_GetNumTiers and EJ_SelectTier and EJ_GetInstanceByIndex and EJ_GetEncounterInfoByIndex and EJ_GetCreatureInfo then
    local keep = EJ_GetCurrentTier and EJ_GetCurrentTier()
    local ok = pcall(function()
      out = {}
      for t = 1, EJ_GetNumTiers() or 0 do
        EJ_SelectTier(t)
        for _, raid in ipairs({false, true}) do
          for i = 1, 100 do
            local jid, iname = EJ_GetInstanceByIndex(i, raid)
            if not jid then break end
            if iname == name or (type(iname) == "string" and iname:find(name, 1, true) == 1) then
              for e = 1, 40 do
                local en, _, enc = EJ_GetEncounterInfoByIndex(e, jid)
                if not en then break end
                local _, _, _, disp, icon = EJ_GetCreatureInfo(1, enc)
                out[plainName(en)] = {icon = icon, disp = disp}
              end
            end
          end
        end
      end
    end)
    if keep then pcall(EJ_SelectTier, keep) end
    if not ok then out = false end
  end
  R.ej[name] = out
  return out
end
-- (2.21.0) boss portraits from the game. The journal walk above finds nothing in a client whose journal lists no
-- instances (Forever's dungeons came up as skulls), so two more sources come first:
--  1. learned from the boss itself: when you target or mouse over a boss of the run, or its nameplate shows, a hidden
--     model reads its look (BulwarkCheckDB.bossDisp, account-wide, by name; kept once learned)
--  2. the journal by encounter number: EJ_GetEncounterInfo and EJ_GetCreatureInfo for every number up to R.EJMAX,
--     read once per client build in small steps (BulwarkCheckDB.ejp: the build, how far it got, and name -> look)
-- then the journal walk by instance name, and the skull when none of them has the boss.
R.EJMAX, R.EJSTEP = 4000, 200
local function checkDB()
  if type(BulwarkCheckDB) ~= "table" then BulwarkCheckDB = {} end
  return BulwarkCheckDB
end
local function clientBuild()
  if not GetBuildInfo then return "?" end
  local ok, v, b = pcall(GetBuildInfo)
  return ok and tostring(v or "?") .. "." .. tostring(b or "?") or "?"
end
local function okNum(v) return type(v) == "number" and not (issecretvalue and issecretvalue(v)) and v > 0 and v or nil end
-- reads the journal by encounter number, a step at a time; returns the table of looks once it's done
function R.ejProbe()
  if not EJ_GetCreatureInfo then return nil end
  local db = checkDB()
  local p = db.ejp
  local build = clientBuild()
  if type(p) ~= "table" or p.build ~= build or type(p.n) ~= "table" then p = {build = build, n = {}, at = 0}; db.ejp = p end
  if p.done then return p.n end
  if R.ejBusy then return nil end
  R.ejBusy = true
  local function keep(name, disp, icon)
    if type(name) ~= "string" or name == "" or (issecretvalue and issecretvalue(name)) then return end
    local k = plainName(name)
    local d, i = okNum(disp), (type(icon) == "number" or type(icon) == "string") and icon or nil
    if (d or i) and not p.n[k] then p.n[k] = {d = d, i = i} end
  end
  local function step()
    local from, to = (p.at or 0) + 1, math.min(R.EJMAX, (p.at or 0) + R.EJSTEP)
    pcall(function()
      for id = from, to do
        local ename
        if EJ_GetEncounterInfo then local ok, n = pcall(EJ_GetEncounterInfo, id); if ok then ename = n end end
        for i = 1, 6 do
          local ok, cid, cname, _, disp, icon = pcall(EJ_GetCreatureInfo, i, id)
          if not ok or not cid then break end
          keep(cname, disp, icon)
          if i == 1 then keep(ename, disp, icon) end
        end
      end
    end)
    p.at = to
    if to >= R.EJMAX then
      p.done, R.ejBusy = true, nil
      if R.draw then pcall(R.draw) end
    elseif C_Timer and C_Timer.After then C_Timer.After(0.05, step)
    else R.ejBusy = nil end
  end
  step()
  return p.done and p.n or nil
end
-- a boss's look from a unit you can see: target, mouseover or a nameplate
function R.learnUnit(u)
  local run = R.inside and R.cur()
  if not run or type(u) ~= "string" or not (UnitExists and UnitName) then return false end
  local okE, ex = pcall(UnitExists, u)
  if not okE or ex ~= true then return false end
  if UnitIsPlayer then local okP, pl = pcall(UnitIsPlayer, u); if okP and pl == true then return false end end
  local okN, name = pcall(UnitName, u)
  if not okN or type(name) ~= "string" or (issecretvalue and issecretvalue(name)) then return false end
  local key = plainName(name)
  R.idx = (R.idxFor == run.name and R.idx) or R.bossIndex(run.name)
  R.idxFor = run.name
  if R.idx[key] == nil then return false end
  local db = checkDB()
  db.bossDisp = type(db.bossDisp) == "table" and db.bossDisp or {}
  if db.bossDisp[key] then return false end
  local m = R.model
  if not m then
    local ok, f = pcall(CreateFrame, "PlayerModel", nil, UIParent)
    if not ok or not f then return false end
    m = f; R.model = m
    pcall(m.SetSize, m, 1, 1); pcall(m.SetPoint, m, "TOPLEFT", UIParent, "TOPLEFT", -50, 50); pcall(m.SetAlpha, m, 0)
  end
  local function read(left)
    local okS = pcall(m.SetUnit, m, u)
    local okD, disp = pcall(m.GetDisplayInfo, m)
    disp = okS and okD and okNum(disp)
    if disp then
      db.bossDisp[key] = disp
      if R.draw then pcall(R.draw) end
      return true
    end
    if left > 0 and C_Timer and C_Timer.After then C_Timer.After(0.2, function() read(left - 1) end) end
    return false
  end
  return read(5)
end
-- sets a portrait from a creature look; false when the game drew nothing
local function fromDisplay(t, disp)
  if not (disp and SetPortraitTextureFromCreatureDisplayID) then return false end
  pcall(t.SetTexture, t, nil)
  local ok = pcall(SetPortraitTextureFromCreatureDisplayID, t, disp)
  if not ok then return false end
  if t.GetTexture then local okT, tx = pcall(t.GetTexture, t); if okT and tx == nil then return false end end
  t:SetTexCoord(0, 1, 0, 1)
  return true
end
local function fromIcon(t, icon)
  if not icon then return false end
  t:SetTexture(icon); t:SetTexCoord(0.22, 0.78, 0.04, 0.96)
  return true
end
function R.portraitOf(run, boss)
  local key = plainName(boss)
  local db = checkDB()
  local learned = type(db.bossDisp) == "table" and db.bossDisp[key]
  local probe = R.ejProbe()
  local pe = probe and probe[key]
  local p = R.portraits(run.name)
  local e = p and p[key]
  return learned, pe, e
end
local function setPortrait(t, run, boss)
  local learned, pe, e = R.portraitOf(run, boss)
  t.from = nil
  if learned and fromDisplay(t, learned) then t.from = "unit" return true end
  if pe and pe.d and fromDisplay(t, pe.d) then t.from = "journal" return true end
  if pe and pe.i and fromIcon(t, pe.i) then t.from = "journal icon" return true end
  if e and e.icon and fromIcon(t, e.icon) then t.from = "journal icon" return true end
  if e and e.disp and fromDisplay(t, e.disp) then t.from = "journal" return true end
  t:SetTexture(SKULL); t:SetTexCoord(0, 1, 0, 1)
  t.from = "skull"
  return false
end
R.setPortrait = setPortrait
-- the boss's loot on the Dungeons page (Bosses & Loot tab)
function R.openBoss(boss)
  local run = R.cur()
  local e = run and R.lootOf(run, boss)
  if not (NS.ui and e) then return false end
  NS.ui.open("dungeons")
  local P = NS.ui.page and NS.ui.page("dungeons")
  if not (P and P.select) then return false end
  if P.state then P.state.tab = "loot" end
  NS.DB().cfg.dgTab = nil
  P.select(e.dn, e.bn)
  return true
end
function R.wingLabel(r)
  if not r.wing or r.wing == r.name then return nil end
  if r.wing:sub(1, #r.name + 1) == r.name .. " " then return r.wing:sub(#r.name + 2) end
  return r.wing
end
local function savePos(f)
  f:StopMovingOrSizing()
  local p, _, rp, x, y = f:GetPoint()
  NS.DB().cfg.runPos = {p, rp, x, y}
end
function R.build()
  if R.win then return R.win end
  local K = NS.kit
  if not K then return nil end
  local C, text, tex = K.C, K.text, K.tex
  local W = R.W
  local f = CreateFrame("Frame", "LeonsAcademyRunTracker", UIParent)
  f:SetSize(W, 160)
  f:SetFrameStrata("MEDIUM")
  f:SetClampedToScreen(true)
  -- (3.16.1) a rounded card in the theme's colour with the soft outline, like the window's (it was a square panel with
  -- a line in the theme's colour and a gold header)
  K.dress(f, C.card, 0.94, C.edge, 1, 12)
  f:SetMovable(true); f:EnableMouse(true); f:RegisterForDrag("LeftButton")
  local function dragStart() if not NS.DB().cfg.runLocked and not R.locked() then f:StartMoving() end end
  local function dragStop() savePos(f) end
  f:SetScript("OnDragStart", dragStart)
  f:SetScript("OnDragStop", dragStop)
  f.dragStart, f.dragStop = dragStart, dragStop
  local pos = NS.DB().cfg.runPos
  if pos then f:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4]) else f:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 20, -240) end
  -- header (2.12.0): the instance's picture behind the name where the game has one, and four framed buttons:
  -- fold (+/-), lock, settings (Dungeon runs) and hide
  -- (3.16.1) the header is the card itself (f.head stays as the anchor, drawn clear); the instance's picture sits 5 in
  -- from the card's edges so the rounded corners stay clean
  f.head = tex(f, "BORDER", C.card, 0); f.head:SetPoint("TOPLEFT", 1, -1); f.head:SetPoint("TOPRIGHT", -1, -1); f.head:SetHeight(R.HEAD)
  f.art = f:CreateTexture(nil, "ARTWORK", nil, -2); f.art:SetPoint("TOPLEFT", 5, -5); f.art:SetPoint("TOPRIGHT", -5, -5); f.art:SetHeight(R.HEAD - 6)
  f.art:SetAlpha(0.55); f.art:Hide()
  f.shade = tex(f, "ARTWORK", {0, 0, 0}, 0.35); f.shade:SetPoint("BOTTOMLEFT", f.art, "BOTTOMLEFT"); f.shade:SetPoint("BOTTOMRIGHT", f.art, "BOTTOMRIGHT"); f.shade:SetHeight(18)
  f.hline = tex(f, "BORDER", C.line, 0.35); f.hline:SetPoint("TOPLEFT", 8, -(R.HEAD + 1)); f.hline:SetPoint("TOPRIGHT", -8, -(R.HEAD + 1)); f.hline:SetHeight(1)
  f.title = text(f, 14, C.line, "", K.TITLEFONT); f.title:SetPoint("BOTTOMLEFT", f.head, "BOTTOMLEFT", 8, 5); f.title:SetWidth(W - 100); f.title:SetJustifyH("LEFT"); f.title:SetWordWrap(false)
  local function hbtn(x, tip, body)
    local b = CreateFrame("Button", nil, f); b:SetSize(18, 18); b:SetPoint("BOTTOMRIGHT", f.head, "BOTTOMRIGHT", x, 4)
    -- (3.16.1) rounded, the theme's slate and outline (they were square, gold-edged on brown)
    K.dress(b, C.card2, 1, C.edge, 1, 4)
    b.i = b:CreateTexture(nil, "ARTWORK"); b.i:SetPoint("TOPLEFT", 2, -2); b.i:SetPoint("BOTTOMRIGHT", -2, 2)
    b.t = text(b, 12, C.line); b.t:SetPoint("CENTER", 0, 1)
    K.shape(b, "HIGHLIGHT", {1, 1, 1}, 0.1, 4)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(tip(self)); GameTooltip:AddLine(body(self), 1, 1, 1, true); GameTooltip:Show() end)
    b:SetScript("OnLeave", K.hideTip)
    return b
  end
  f.x = hbtn(-5, function() return "Hide until you leave" end, function()
    local G = NS.extras and NS.extras.gtrack
    local k = G and G.keyFor and G.keyFor("runs")
    return "/lab tracker shows it again" .. (k and (", or " .. G.pretty(k)) or "") .. "." end)
  f.x.t:SetText("x")
  f.x:SetScript("OnClick", function() R.hidden, R.hiddenFor = true, R.cur(); pcall(R.draw) end)
  f.gear = hbtn(-26, function() return "Settings" end, function() return "Dungeon runs: turn the tracker off, end a run, your history and best times." end)
  f.gear.i:SetTexture("Interface\\Buttons\\UI-OptionsButton")
  f.gear:SetScript("OnClick", function() if NS.ui then NS.ui.open("druns") end end)
  f.lock = hbtn(-47, function() return NS.DB().cfg.runLocked and "Locked" or "Unlocked" end,
    function() return NS.DB().cfg.runLocked and "Click to unlock and drag the window again." or "Drag to move. Click to lock it in place." end)
  f.lock:SetScript("OnClick", function() local c = NS.DB().cfg; c.runLocked = not c.runLocked or nil; pcall(R.draw) end)
  f.fold = hbtn(-68, function() return NS.DB().cfg.runOpen and "Show the next bosses" or "Show every boss" end,
    function() return NS.DB().cfg.runOpen and "Only the next few bosses still up." or "Every boss in kill order, the ones down ticked with their time, then the optional ones." end)
  f.fold:SetScript("OnClick", function() local c = NS.DB().cfg; c.runOpen = not c.runOpen or nil; pcall(R.draw) end)
  -- progress
  local top = -(R.HEAD + 2)
  -- (2.12.0) the count line folds the boss list away (cfg.runMini); the run's clock from the first pull on its right
  f.subB = CreateFrame("Button", nil, f); f.subB:SetPoint("TOPLEFT", 4, top); f.subB:SetSize(W - 60, 18)
  f.subB:SetScript("OnClick", function() local c = NS.DB().cfg; c.runMini = not c.runMini or nil; pcall(R.draw) end)
  f.subB:RegisterForDrag("LeftButton"); f.subB:SetScript("OnDragStart", dragStart); f.subB:SetScript("OnDragStop", dragStop)
  f.arrow = text(f, 9, C.line); f.arrow:SetPoint("TOPLEFT", 9, top - 5)
  f.sub = text(f, 10, C.mute); f.sub:SetPoint("TOPLEFT", 22, top - 4); f.sub:SetWidth(W - 76); f.sub:SetJustifyH("LEFT"); f.sub:SetWordWrap(false)
  f.fight = text(f, 11, C.green or {0.31, 0.88, 0.63}); f.fight:SetPoint("TOPRIGHT", -9, top - 3); f.fight:SetJustifyH("RIGHT")
  f.barBg = tex(f, "ARTWORK", C.line, 0.25); f.barBg:SetPoint("TOPLEFT", 9, top - 18); f.barBg:SetSize(W - 18, 2)
  f.bar = tex(f, "ARTWORK", C.green or {0.31, 0.88, 0.63}, 0.9); f.bar:SetPoint("TOPLEFT", f.barBg, "TOPLEFT"); f.bar:SetSize(1, 2)
  f.rows = {}
  f.more = CreateFrame("Button", nil, f); f.more:SetSize(W - 12, 16)
  f.more.t = text(f.more, 10, C.mute); f.more.t:SetPoint("LEFT", 4, 0)
  f.more:SetScript("OnClick", function() local c = NS.DB().cfg; c.runOpen = not c.runOpen or nil; pcall(R.draw) end)
  f.more:RegisterForDrag("LeftButton"); f.more:SetScript("OnDragStart", dragStart); f.more:SetScript("OnDragStop", dragStop)
  -- footer: three cells (2.12.0: Time since you came in, XP from kills, Gold with what your loot sells for), then a line
  f.fline = tex(f, "BORDER", C.line, 0.5); f.fline:SetHeight(1)
  f.cells = {}
  for i, lab in ipairs({"Time", "Mobs XP", "Gold"}) do
    local c = CreateFrame("Frame", nil, f); c:SetSize((W - 16) / 3, 32)
    c.l = text(c, 10, C.mute); c.l:SetPoint("TOPLEFT", 0, 0); c.l:SetText(lab)
    c.v = text(c, 14, C.text); c.v:SetPoint("TOPLEFT", 0, -12); c.v:SetWidth((W - 16) / 3 - 4); c.v:SetJustifyH("LEFT"); c.v:SetWordWrap(false)
    if i > 1 then local sep = tex(c, "BORDER", C.line, 0.5); sep:SetPoint("TOPLEFT", -6, 2); sep:SetSize(1, 30) end
    f.cells[i] = c
  end
  local gc = f.cells[3]
  gc:EnableMouse(true)
  gc:SetScript("OnEnter", function(self) R.goldTip(self) end)
  gc:SetScript("OnLeave", K.hideTip)
  gc:SetScript("OnMouseUp", function(_, b) if b == "RightButton" and NS.ui then NS.ui.open("druns") end end)
  f.foot2 = text(f, 10, C.mute); f.foot2:SetJustifyH("LEFT"); f.foot2:SetWidth(W - 18); f.foot2:SetWordWrap(false)
  f:SetScript("OnMouseUp", function(_, b) if b == "RightButton" and NS.ui then NS.ui.open("druns") end end)
  local acc = 0
  f:SetScript("OnUpdate", function(_, e) acc = acc + (e or 0); if acc >= 1 then acc = 0; pcall(R.draw) end end)
  R.win = f
  return f
end
local function row(f, i)
  local r = f.rows[i]
  if r then return r end
  local K = NS.kit
  local C, text, tex = K.C, K.text, K.tex
  -- (2.12.0) a secure button, so a left-click can target the boss (/targetexact); everything else is a hook on the click.
  -- The game won't let a secure button move, show, hide or change its macro in combat: R.draw lays rows out only
  -- out of combat, and in combat only changes their text and icons (a kill shows as a tick; the list moves after).
  r = CreateFrame("Button", nil, f, "SecureActionButtonTemplate"); r:SetSize(R.W - 12, R.ROW)
  r.hl = tex(r, "HIGHLIGHT", {1, 1, 1}, 0.06); r.hl:SetAllPoints()
  r.pic = r:CreateTexture(nil, "ARTWORK"); r.pic:SetSize(R.ROW - 4, R.ROW - 4); r.pic:SetPoint("LEFT", 2, 0)
  r.tick = r:CreateTexture(nil, "OVERLAY"); r.tick:SetSize(13, 13); r.tick:SetPoint("BOTTOMRIGHT", r.pic, "BOTTOMRIGHT", 4, -3)
  r.tick:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")
  r.n = text(r, 12, C.text); r.n:SetPoint("LEFT", r.pic, "RIGHT", 7, 0); r.n:SetJustifyH("LEFT"); r.n:SetWordWrap(false)
  -- (2.12.0) the best item for you from this boss (a loot bag when nothing is for you), at the right
  r.loot = r:CreateTexture(nil, "ARTWORK"); r.loot:SetSize(16, 16); r.loot:SetPoint("RIGHT", -3, 0)
  r.t = text(r, 10, C.mute); r.t:SetPoint("RIGHT", r.loot, "LEFT", -5, 0); r.t:SetJustifyH("RIGHT")
  r.mk = text(r, 10, C.text); r.mk:SetPoint("RIGHT", r.t, "LEFT", -5, 0); r.mk:SetJustifyH("RIGHT")
  r:RegisterForClicks("AnyUp", "AnyDown")
  r:HookScript("OnClick", function(self, b, down) R.rowClick(self, b, down) end)
  r:RegisterForDrag("LeftButton"); r:SetScript("OnDragStart", f.dragStart); r:SetScript("OnDragStop", f.dragStop)
  r:SetScript("OnEnter", function(self) R.tip(self, false); R.showLoot(self) end)
  r:SetScript("OnLeave", K.hideTip)
  f.rows[i] = r
  return r
end
-- (2.12.0) a boss row's mouse actions: left-click targets (the secure macro), shift-click opens it on the Dungeons page,
-- ctrl-click links its best item for you in chat, right-click shows what it drops for you
R.ACTIONS = {{"Hover", "every drop, as icons under the row"}, {"Left-click", "target"}, {"Shift-click", "open on the Dungeons page"},
  {"Ctrl-click", "link its best item for you"}, {"Right-click", "show loot for you"}}
function R.rowClick(r, b, down)
  if down or not r.boss then return end
  if b == "RightButton" then R.tip(r, true) return end
  if IsShiftKeyDown and IsShiftKeyDown() then R.openBoss(r.boss) return end
  if IsControlKeyDown and IsControlKeyDown() then R.linkBest(r.boss) return end
end
-- the macro a row's left-click runs (set out of combat only)
function R.setTarget(r, boss)
  if R.locked() then return false end
  r:SetAttribute("type1", "macro")
  r:SetAttribute("macrotext", "/targetexact " .. boss)
  r:SetAttribute("shift-type1", "none"); r:SetAttribute("ctrl-type1", "none")
  r.macroFor = boss
  return true
end
function R.locked() return InCombatLockdown and InCombatLockdown() or false end
-- a boss row's tooltip. Hover: its level, when you killed it, the best it drops for you and the mouse actions.
-- Right-click (full): everything it drops for you, best first
function R.tip(r, full)
  local run = R.cur()
  if not run or not r.boss then return end
  GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
  GameTooltip:SetText(r.boss)
  local w = R.wants(run, r.boss)
  local line = w and w.at and DL.bossLine(w.at.dn, r.boss) or ""
  if r.tag then line = (line ~= "" and (line .. "  ·  ") or "") .. r.tag end
  if line ~= "" then GameTooltip:AddLine(line, 0.72, 0.68, 0.70) end
  if r.kill then GameTooltip:AddLine("Defeated at " .. R.clock(r.kill.t), 0.31, 0.88, 0.63) end
  local top = w and w.top
  if top and not full then
    local m = top.plan and "in your plan" or (top.bis and "BiS for your goal" or (top.up and "an upgrade" or (top.rank and ("#" .. top.rank .. " for your goal") or "")))
    GameTooltip:AddLine("Best for you: " .. (top.base or top.it.n or "?") .. (m ~= "" and (" (" .. m .. ")") or ""), 1, 0.82, 0.2, true)
    if #w.list > 1 then GameTooltip:AddLine((#w.list - 1) .. " more for you: right-click", 0.72, 0.68, 0.70) end
  elseif w and w.at and not top then
    GameTooltip:AddLine("Nothing here for your goal that you don't already have.", 0.72, 0.68, 0.70, true)
  end
  if full and w and #w.list > 0 then
    GameTooltip:AddLine(" ")
    for k, x in ipairs(w.list) do
      if k > 8 then GameTooltip:AddLine("|cffaaaaaa+" .. (#w.list - 8) .. " more on the Dungeons page|r") break end
      local m = {}
      if x.plan then table.insert(m, "|cfff48cbaPlan|r") end
      if x.bis then table.insert(m, "|cffffd35aBiS|r") elseif x.rank then table.insert(m, "#" .. x.rank) end
      if x.up then table.insert(m, "|cff4fe0a0upgrade|r") end
      local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(x.it.id)) or (GetItemIcon and GetItemIcon(x.it.id))
      local pct = (x.p and x.p > 0) and string.format("|cffaaaaaa%s%%|r", x.p >= 1 and tostring(math.floor(x.p + 0.5)) or string.format("%.1f", x.p)) or ""
      GameTooltip:AddDoubleLine((icon and ("|T" .. icon .. ":14:14|t ") or "") .. (x.base or x.it.n or "?"), table.concat(m, " ") .. (pct ~= "" and ("  " .. pct) or ""), 1, 1, 1, 1, 1, 1)
    end
  end
  if full then GameTooltip:AddLine("Shift-click: everything it drops, on the Dungeons page", 0.31, 0.88, 0.63) end
  if not full then
    GameTooltip:AddLine(" ")
    for _, a in ipairs(R.ACTIONS) do GameTooltip:AddLine(a[1] .. ": " .. a[2], 1, 1, 1) end
  end
  GameTooltip:Show()
end
-- (2.21.0) hover a boss row: every item it drops, as icons in a grid right under the row (a plain frame above the
-- tracker, so it shows in combat too). Each icon has the item's own tooltip, its quality border and marks: a star for
-- your plan, BiS for your goal, a green arrow for an upgrade; what you have or can't use is greyed. Shift-click links
-- one. The grid goes when the mouse leaves both the row and the grid.
R.POP_ICON, R.POP_GAP, R.POP_MAX = 28, 3, 32
function R.dropList(run, boss)
  local e = R.lootOf(run, boss)
  if not e then return {}, nil end
  R.wants(run, boss) -- keeps R.cx (your plan, goal and gear) fresh
  local cx = R.cx
  local out = {}
  for k, it in ipairs(e.b.i or {}) do
    local x = cx and NS.dungeonItem(it[1], cx)
    local d = {id = it[1], p = it[2], base = it[3], k = k, x = x}
    d.q = (x and x.it and x.it.q) or (GetItemInfo and select(3, GetItemInfo(it[1]))) or 1
    if x then
      d.plan, d.bis, d.have, d.use = x.plan, x.bis, x.have, x.use
      d.up = (x.use and not x.have) and upgrade(x) or false
      d.name = it[3] or (x.it and x.it.n)
    end
    d.name = d.name or it[3] or (GetItemInfo and GetItemInfo(it[1])) or ("item " .. it[1])
    d.score = ((d.plan and 4 or 0) + (d.bis and 3 or 0) + (d.up and 2 or 0)) * ((d.have or d.use == false) and 0 or 1)
    table.insert(out, d)
  end
  table.sort(out, function(a, b)
    if a.score ~= b.score then return a.score > b.score end
    if a.q ~= b.q then return a.q > b.q end
    if (a.p or 0) ~= (b.p or 0) then return (a.p or 0) > (b.p or 0) end
    return a.k < b.k
  end)
  return out, e
end
local function popIcon(p, i)
  local b = p.icons[i]
  if b then return b end
  local K = NS.kit
  b = CreateFrame("Button", nil, p); b:SetSize(R.POP_ICON, R.POP_ICON)
  b.ic = K.itemIcon(b, R.POP_ICON); b.ic:SetPoint("TOPLEFT", 0, 0)
  b.mk = K.text(b, 9, K.C.gold, "OUTLINE"); b.mk:SetPoint("TOPLEFT", 1, -1)
  b.up = b:CreateTexture(nil, "OVERLAY"); b.up:SetSize(12, 12); b.up:SetPoint("BOTTOMRIGHT", 1, -1)
  b.up:SetTexture("Interface\\Buttons\\Arrow-Up-Up"); b.up:SetVertexColor(0.3, 1, 0.45)
  b.hl = K.tex(b, "HIGHLIGHT", {1, 1, 1}, 0.15); b.hl:SetAllPoints()
  b:SetScript("OnEnter", function(self) R.dropTip(self) end)
  b:SetScript("OnLeave", K.hideTip)
  b:SetScript("OnClick", function(self)
    if self.d and IsShiftKeyDown and IsShiftKeyDown() then R.linkItem(self.d.id, self.d.name) end
  end)
  p.icons[i] = b
  return b
end
function R.lootPop()
  if R.pop then return R.pop end
  local K = NS.kit
  if not K then return nil end
  local C = K.C
  local p = CreateFrame("Frame", "LeonsAcademyRunLoot", UIParent)
  p:SetFrameStrata("HIGH"); p:SetClampedToScreen(true); p:EnableMouse(true)
  K.dress(p, C.card, 0.97, C.edge, 1, 8) -- (3.16.1) rounded, like the tracker
  p.title = K.text(p, 10, C.line); p.title:SetPoint("TOPLEFT", 7, -5); p.title:SetWidth(R.W - 30); p.title:SetJustifyH("LEFT")
  p.icons = {}
  local acc = 0
  p:SetScript("OnUpdate", function(self, e)
    acc = acc + (e or 0)
    if acc < 0.1 then return end
    acc = 0
    local over = (self.IsMouseOver and self:IsMouseOver()) or (self.row and self.row.IsMouseOver and self.row:IsMouseOver())
    if not over then self:Hide() end
  end)
  p:Hide()
  R.pop = p
  return p
end
function R.showLoot(r)
  local run = R.cur()
  if not run or not r or not r.boss then return false end
  local list = R.dropList(run, r.boss)
  local p = R.lootPop()
  if not p then return false end
  if #list == 0 then p:Hide() return false end
  p.row, p.boss = r, r.boss
  local per = math.max(1, math.floor((R.W - 12 - 10 + R.POP_GAP) / (R.POP_ICON + R.POP_GAP)))
  local n = math.min(#list, R.POP_MAX)
  p.title:SetText(r.boss .. "  |cffaaaaaa" .. #list .. " drop" .. (#list == 1 and "" or "s") .. "|r")
  for i = 1, n do
    local d = list[i]
    local b = popIcon(p, i)
    local col, line = (i - 1) % per, math.floor((i - 1) / per)
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", p, "TOPLEFT", 5 + col * (R.POP_ICON + R.POP_GAP), -18 - line * (R.POP_ICON + R.POP_GAP))
    b.d = d
    local icon = (C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(d.id)) or (GetItemIcon and GetItemIcon(d.id)) or 134400
    b.ic:SetItem(icon, d.q)
    local grey = d.have or d.use == false
    b.ic.icon:SetDesaturated(grey and true or false)
    b.ic.icon:SetAlpha(grey and 0.45 or 1)
    b.mk:SetText((d.plan and STAR or "") .. ((d.bis and not d.have) and "|cffffd35aB|r" or ""))
    b.up:SetShown((d.up and not grey) and true or false)
    b:Show()
  end
  for i = n + 1, #p.icons do p.icons[i]:Hide() end
  local lines = math.ceil(n / per)
  p:SetSize(R.W - 12, 18 + lines * (R.POP_ICON + R.POP_GAP) + 3)
  p:ClearAllPoints(); p:SetPoint("TOPLEFT", r, "BOTTOMLEFT", 0, 1)
  p.n = n
  p:Show()
  return true
end
-- an icon's tooltip: the game's own for the item, then its drop chance and what it is for you
function R.dropTip(b)
  local d = b.d
  if not d then return end
  GameTooltip:SetOwner(b, "ANCHOR_RIGHT")
  local ok = GameTooltip.SetItemByID and pcall(GameTooltip.SetItemByID, GameTooltip, d.id)
  if not ok then pcall(GameTooltip.SetHyperlink, GameTooltip, "item:" .. d.id) end
  if d.base and d.base ~= "" then GameTooltip:AddLine("Comes with a random bonus (\"of the ...\")", 0.72, 0.68, 0.70, true) end
  if d.p and d.p > 0 then GameTooltip:AddLine(string.format("Drop chance: %s%%", d.p >= 1 and tostring(math.floor(d.p + 0.5)) or string.format("%.1f", d.p)), 1, 0.82, 0.2) end
  local m = {}
  if d.plan then table.insert(m, "in your plan") end
  if d.bis then table.insert(m, "BiS for your goal") end
  if d.up then table.insert(m, "an upgrade") end
  if d.have then table.insert(m, "you have it") elseif d.use == false then table.insert(m, "not for your class") end
  if #m > 0 then GameTooltip:AddLine("For you: " .. table.concat(m, ", "), 0.31, 0.88, 0.63, true) end
  GameTooltip:AddLine("Shift-click to link it", 0.72, 0.68, 0.70)
  GameTooltip:Show()
end
-- an item linked in the chat box (or a new chat line when none is open)
function R.linkItem(id, name)
  local link
  if GetItemInfo then local _; _, link = GetItemInfo(id) end
  link = link or ("|cffffffff|Hitem:" .. id .. "|h[" .. (name or "?") .. "]|h|r")
  if ChatEdit_InsertLink and ChatEdit_InsertLink(link) then return true end
  if ChatFrame_OpenChat then ChatFrame_OpenChat(link) return true end
  return false
end
-- (2.12.0) shift-click on a boss: its best item for you, linked in the chat box (or printed when no chat box is open)
function R.linkBest(boss)
  local run = R.cur()
  local w = run and boss and R.wants(run, boss)
  local x = w and w.top
  if not x then return false end
  local link
  if GetItemInfo then local _; _, link = GetItemInfo(x.it.id) end
  link = link or ("|cffffffff|Hitem:" .. x.it.id .. "|h[" .. (x.it.n or x.base or "?") .. "]|h|r")
  if ChatEdit_InsertLink and ChatEdit_InsertLink(link) then return true end
  if ChatFrame_OpenChat then ChatFrame_OpenChat(link) return true end
  return false
end
-- (2.12.0) hover the Gold cell: where the gold came from. (2.21.0) the shared counter's lines, the same as the gold
-- tracker's: coin and shares, quest rewards and your loot (3.10.1: not your party's), at a vendor or your last auction scan
function R.goldTip(owner)
  local run = R.cur()
  if not run then return end
  GameTooltip:SetOwner(owner, "ANCHOR_TOP")
  GameTooltip:SetText("Gold this run")
  local function line(l, v) GameTooltip:AddDoubleLine(l, NS.extras.gold.coins(v), 1, 1, 1, 1, 1, 1) end
  local function count(n) return " (" .. n .. " item" .. (n == 1 and "" or "s") .. ")" end
  if not run.g then
    local items = R.lootValue(run)
    line(run.coin and "Coin you looted, and your shares" or "Money that came in", run.coin or (run.money or 0) - (run.quest or 0))
    if (run.quest or 0) > 0 then line("Quest rewards", run.quest) end
    line("Your loot, at a vendor" .. count(#(run.loot or {})), items)
    GameTooltip:AddLine(" ")
    line("Total", R.runGold(run))
    GameTooltip:AddLine("Selling and repairs don't count.", 0.72, 0.68, 0.70, true)
    GameTooltip:Show()
    return
  end
  local LGx = NS.ledger
  local mode = LGx.mode()
  local t = LGx.totals(run.g, mode)
  -- (3.1.0) cash first (in your bags), then the loot's estimate (what it would bring), with each item's price
  GameTooltip:AddDoubleLine("Cash", NS.extras.gold.coins(t.cash), 1, 0.82, 0.2, 1, 1, 1)
  line("   " .. (run.g.coinSeen and "Coin you looted, and your shares" or "Money from loot"), t.coin)
  if t.quest > 0 then line("   Quest rewards", t.quest) end
  GameTooltip:AddDoubleLine("Loot, estimated", NS.extras.gold.coins(t.est), 1, 0.82, 0.2, 1, 1, 1)
  line("   Your loot" .. count(t.n), t.items)
  for k = 1, math.min(R.TIPITEMS, #t.list) do
    local x = t.list[k]
    local nm = type(x.e.l) == "string" and x.e.l:match("%[(.-)%]") or "?"
    GameTooltip:AddDoubleLine("      |cff" .. (LGx.QHEX[x.e.q or 1] or "ffffff") .. nm .. "|r" .. ((x.e.c or 1) > 1 and ("|cffaaaaaa x" .. x.e.c .. "|r") or ""),
      R.coins(x.v) .. " |cffaaaaaa" .. (LGx.HOW[x.how] or "") .. "|r", 1, 1, 1, 1, 1, 1)
  end
  GameTooltip:AddLine(" ")
  line("Total", t.total)
  GameTooltip:AddLine(LGx.howText(mode) .. " Selling and repairs don't count.", 0.72, 0.68, 0.70, true)
  GameTooltip:Show()
end
-- small gold arrows (the game's own textures; the fonts have no arrow glyphs)
R.ARROW = {down = "|TInterface\\Buttons\\Arrow-Down-Up:12:12:0:-2|t", up = "|TInterface\\Buttons\\Arrow-Up-Up:12:12:0:2|t",
  right = "|TInterface\\ChatFrame\\ChatFrameExpandArrow:12:12|t"}
-- a boss row's look: portrait, tick, name, marks, kill time and loot icon (all safe in combat)
function R.paintRow(r, run, e)
  r.boss, r.kill = e.b, e.k or false
  r.tag = e.opt and "optional: rare, summoned or one of several" or (e.extra and "not in the boss list" or false)
  setPortrait(r.pic, run, e.b)
  r.pic:SetDesaturated(e.k and true or false)
  r.pic:SetAlpha(e.k and 0.55 or 1)
  r.tick:SetShown(e.k and true or false)
  local w = R.wants(run, e.b)
  r.mk:SetText(e.k and "" or R.marks(w))
  r.t:SetText(e.k and R.clock(e.k.t) or (e.opt and "|cffc0c0ffopt.|r" or ""))
  local nameW = R.W - 12 - R.ROW - 30 - (r.t:GetStringWidth() or 30) - (r.mk:GetStringWidth() or 0)
  r.n:SetWidth(math.max(60, nameW))
  r.n:SetText(e.k and ("|cff9a9a9a" .. e.b .. "|r") or e.b)
  local icon = w and w.top and ((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(w.top.it.id)) or (GetItemIcon and GetItemIcon(w.top.it.id)))
  r.lootIcon = icon or (w and w.at and "Interface\\Icons\\INV_Misc_Bag_10") or nil
  r.loot:SetTexture(r.lootIcon)
  r.loot:SetShown((icon or (w and w.at)) and true or false)
  r.loot:SetAlpha(e.k and 0.4 or (icon and 1 or 0.6))
  r.loot:SetDesaturated(e.k and true or false)
end
-- the instance's picture for the header (the game's Encounter Journal), or nil.
-- (3.0.0) The best match wins: the same name, then one that starts with it, then one that has it anywhere, case and a
-- leading "The" aside. Before, only the first two counted, so "Blackrock Spire" missed the journal's "Lower
-- Blackrock Spire" and "Upper Blackrock Spire" and the Theme art page showed a plain backdrop.
function R.artMatch(want, iname)
  if type(iname) ~= "string" or iname == "" then return 0 end
  local function norm(x) return (x:lower():gsub("^the ", "")) end
  local w, n = norm(want), norm(iname)
  if n == w then return 3 end
  local at = n:find(w, 1, true)
  return at == 1 and 2 or at and 1 or 0
end
function R.art(name)
  R.ejArt = R.ejArt or {}
  if R.ejArt[name] ~= nil then return R.ejArt[name] or nil end
  local out, best = false, 0
  if EJ_GetNumTiers and EJ_SelectTier and EJ_GetInstanceByIndex then
    local keep = EJ_GetCurrentTier and EJ_GetCurrentTier()
    pcall(function()
      for t = 1, EJ_GetNumTiers() or 0 do
        EJ_SelectTier(t)
        for _, raid in ipairs({false, true}) do
          for i = 1, 100 do
            local jid, iname, _, bg, btn, lore = EJ_GetInstanceByIndex(i, raid)
            if not jid then break end
            local sc = R.artMatch(name, iname)
            local pic = lore or btn or bg
            if sc > best and pic then out, best = pic, sc; if sc == 3 then return end end
          end
        end
      end
    end)
    if keep then pcall(EJ_SelectTier, keep) end
  end
  R.ejArt[name] = out
  return out or nil
end
function R.draw()
  local lock = R.locked()
  if not R.wanted() then
    if R.pop then R.pop:Hide() end
    if R.win and not lock then R.win:Hide() end
    return
  end
  if lock and not (R.win and R.win.laid) then R.dirty = true return end
  local f = R.build()
  if not f then return end
  local K, run = NS.kit, R.cur()
  local cfg = NS.DB().cfg
  local open, mini = cfg.runOpen, cfg.runMini
  f.title:SetText(run.name or "")
  local art = R.art(run.name or "")
  if art then f.art:SetTexture(art); f.art:SetTexCoord(0, 1, 0.25, 0.75) end
  f.art:SetShown(art and true or false)
  f.lock.i:SetTexture(cfg.runLocked and "Interface\\Buttons\\LockButton-Locked-Up" or "Interface\\Buttons\\LockButton-Unlocked-Up")
  f.fold.t:SetText(open and "-" or "+")
  local list, opt, unsure = R.bosses(run)
  local killed, inList = {}, {}
  for _, k in ipairs(run.kills) do killed[plainName(k.n)] = k end
  for _, b in ipairs(list) do inList[plainName(b)] = true end
  for _, b in ipairs(opt) do inList[plainName(b)] = true end
  local n, nopt = 0, 0
  for _, b in ipairs(list) do if killed[plainName(b)] then n = n + 1 end end
  for _, b in ipairs(opt) do if killed[plainName(b)] then nopt = nopt + 1 end end
  local wing = R.wingLabel(run)
  local subT
  if unsure then subT = string.format("%d killed  ·  the wing shows at the first boss kill", #run.kills)
  elseif #list > 0 then subT = string.format("%d / %d defeated", n, #list) .. (nopt > 0 and ("  ·  +" .. nopt .. " optional") or "") .. (wing and ("  ·  " .. wing) or "")
  else subT = string.format("%d killed", #run.kills) end
  f.sub:SetText(subT)
  f.arrow:SetText(mini and R.ARROW.right or R.ARROW.down)
  -- (2.21.0) one clock: the Time cell, from the first kill (the count line's own clock is gone)
  f.fight:SetText("")
  f.bar:SetWidth(math.max(1, (R.W - 18) * ((#list > 0 and n / #list) or 0)))
  -- every row in order: bosses, optional ones, then kills that aren't in either (an encounter name the data lacks)
  local all, byName = {}, {}
  for _, b in ipairs(list) do table.insert(all, {b = b, k = killed[plainName(b)]}) end
  for _, b in ipairs(opt) do table.insert(all, {b = b, k = killed[plainName(b)], opt = true}) end
  for _, k in ipairs(run.kills) do if not inList[plainName(k.n)] then table.insert(all, {b = k.n, k = k, extra = true}) end end
  for _, e in ipairs(all) do byName[e.b] = e end
  -- footer values
  local mxp = run.mxp or 0
  if run.g then NS.ledger.prices(run.g) end
  local vals = {R.clock(R.elapsed(run)), BreakUpLargeNumbers and BreakUpLargeNumbers(mxp) or tostring(mxp), R.coins(R.runGold(run))}
  for i, c in ipairs(f.cells) do c.v:SetText(vals[i]) end
  local best = R.stats(run.name)
  local ih = instancesThisHour()
  f.foot2:SetText(string.format("Deaths %d  ·  %d instance%s this hour%s", run.deaths, ih, ih == 1 and "" or "s", best and ("  ·  best " .. R.clock(best)) or ""))
  if lock then
    -- in combat: the rows stay where they are; a kill shows as a tick, and the list moves on after the fight
    for _, r in ipairs(f.rows) do if r.shown ~= false and r.boss and byName[r.boss] then R.paintRow(r, run, byName[r.boss]) end end
    R.dirty = true
    return
  end
  R.dirty = nil
  local show = {}
  if mini then
    -- folded: no boss rows
  elseif open then
    for _, e in ipairs(all) do if #show < R.MAX then table.insert(show, e) end end
  else
    -- the next few still up, in order (optional ones only while the bosses are all down)
    for _, e in ipairs(all) do if not e.k and not e.opt and not e.extra and #show < R.NEXT then table.insert(show, e) end end
    if unsure then for _, e in ipairs(all) do if e.k and #show < R.NEXT then table.insert(show, e) end end end
  end
  local y = -(R.HEAD + 26)
  for i, e in ipairs(show) do
    local r = row(f, i)
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 6, y); r:Show()
    R.paintRow(r, run, e)
    if r.macroFor ~= e.b then R.setTarget(r, e.b) end
    y = y - R.ROW
  end
  for i = #show + 1, #f.rows do f.rows[i]:Hide(); f.rows[i].boss = false end
  local hidden = mini and 0 or (#all - #show)
  local done = not unsure and #list > 0 and n == #list
  if mini then f.more.t:SetText("")
  elseif open and #all > R.NEXT then f.more.t:SetText(R.ARROW.up .. "  show only the next bosses")
  elseif not open and hidden > 0 then f.more.t:SetText(string.format(R.ARROW.down .. "  %d more%s", hidden, done and string.format("  ·  all %d bosses defeated", #list) or ""))
  elseif done then f.more.t:SetText(string.format("All %d bosses defeated", #list))
  else f.more.t:SetText("") end
  local moreOn = f.more.t:GetText() ~= ""
  f.more:SetShown(moreOn)
  if moreOn then f.more:ClearAllPoints(); f.more:SetPoint("TOPLEFT", 6, y - 1); y = y - 18 end
  -- footer
  f.fline:ClearAllPoints(); f.fline:SetPoint("TOPLEFT", 1, y - 5); f.fline:SetPoint("TOPRIGHT", -1, y - 5)
  for i, c in ipairs(f.cells) do c:ClearAllPoints(); c:SetPoint("TOPLEFT", 9 + (i - 1) * (R.W - 16) / 3, y - 11) end
  f.foot2:ClearAllPoints(); f.foot2:SetPoint("TOPLEFT", 9, y - 48)
  f:SetHeight(-y + 65)
  f:Show()
  f.laid = true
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
  bTr:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Tracker window"); GameTooltip:AddLine("The small window in dungeons and raids: bosses, time, XP and gold. Click to turn it on or off. Drag the window to move it; right-click it to open this page.", 1, 1, 1, true); GameTooltip:Show() end)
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
  -- (3.4.0) Clear history, as on the Gold page's History tab: click twice within 4 seconds
  local armed
  local bClear = button(right, "Clear history", 96, 20)
  bClear.t:SetFont(K.FONT, 10, "")
  bClear:SetPoint("TOPRIGHT", -12, -6)
  bClear:SetScript("OnClick", function()
    local t = GetTime and GetTime() or 0
    if armed and t - armed <= 4 and t >= armed then
      R.clearHist()
      armed = nil
    else armed = t end
    P:Refresh()
  end)
  bClear:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Clear history")
    GameTooltip:AddLine("Removes every finished run of this character, and with them each dungeon's best and average. The run going on now stays. Click twice.", 1, 1, 1, true); GameTooltip:Show()
  end)
  bClear:SetScript("OnLeave", K.hideTip)
  P.clearBtn = bClear
  local list = K.scroller(right, W0 - RX - 12, H0 - 36)
  list:SetPoint("TOPLEFT", 6, -30)
  local IW = W0 - RX - 22
  local hRows, tRows, open = {}, {}, {}
  function P:Refresh()
    local run = R.cur()
    if run then
      cn:SetText(run.name)
      local where = R.inside and "|cff4fe0a0inside|r" or (run.left and ("|cffaaaaaaleft " .. NS.extras.ago(run.left) .. "|r") or "")
      cs:SetText(string.format("%s  ·  %s  ·  %d bosses\nCash %s  ·  Loot %s  ·  Deaths %d%s", where, run.clock and R.clock(R.elapsed(run)) or "not started",
        #run.kills, NS.extras.gold.coins(run.money), NS.extras.gold.coins(R.lootValue(run)), run.deaths, run.xp > 0 and ("  ·  XP " .. run.xp) or ""))
    else
      cn:SetText("No run")
      local ih = instancesThisHour()
      cs:SetText("A run starts when you go into a dungeon or raid. " .. ih .. (ih == 1 and " instance" or " instances") .. " entered in the last hour.")
    end
    bEnd:SetShown(run ~= nil)
    bTr.t:SetText(cfg().runTracker == false and "Tracker: off" or "Tracker: on")
    -- by dungeon
    local hist = store().hist
    if armed and GetTime and GetTime() - armed > 4 then armed = nil end
    bClear:SetShown(#hist > 0)
    bClear.t:SetText(armed and "Sure?" or "Clear history")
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
      b.n:SetText((open[r] and "- " or "+ ") .. r.name .. (R.wingLabel(r) and ("|cffaaaaaa  " .. R.wingLabel(r) .. "|r") or ""))
      b.d:SetText(((date or os.date)("%b %d, %H:%M", r.enter)) .. "  ·  " .. #r.kills .. " bosses  ·  " .. r.deaths .. " deaths" .. (r.done == "reset" and "  ·  reset" or ""))
      b.v:SetText(r.clock and R.clock(R.elapsed(r)) or "|cffaaaaaa-|r")
      b.w:SetText("Cash " .. NS.extras.gold.coins(r.money) .. "  ·  Loot " .. NS.extras.gold.coins(R.lootValue(r)) .. (r.xp > 0 and ("  ·  XP " .. r.xp) or ""))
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
