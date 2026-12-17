-- Leon's Academy: the Raids page. The three WoW: Forever raids (Data.lua's raids, built from tools/raids.json): who can
-- get in and how, every boss by wing with its loot (from raid logs), the Watchers' reputation rings for The Barrow
-- Deeps, what isn't confirmed yet and where it all came from. UI.lua builds the page with its toolkit
-- (NS.makeRaidsPage); a new file, so a full restart of the game loads it.
local ADDON, NS = ...
NS = NS or {}

local GOLD, GREY, WHITE, GREEN = "|cffffd35a", "|cffaaaaaa", "|cffffffff", "|cff4fe0a0"
local KIND = {open = "Open to everyone at 60", partial = "Last three bosses need a key", attune = "Attunement needed"}

-- the player's faction: "Alliance" or "Horde" (Alliance when the game doesn't say)
local function faction()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f == "Horde" and "Horde" or "Alliance"
end

-- a raid's unlock steps for a faction: {{quest or step, who, where}, ...}
function NS.raidSteps(rd, side)
  local u = rd.unlock or {}
  return u.steps or u[side or faction()] or {}
end

-- every boss of a raid with its loot as page rows ({boss, wing, rows, other}), like NS.dungeonLoot; all: every class's
function NS.raidLoot(rd, cx, all)
  local out = {}
  for _, wg in ipairs(rd.wings or {}) do
    for _, b in ipairs(wg.b) do
      local rows = {}
      for _, e in ipairs(b.i or {}) do
        local x = NS.dungeonItem(e[1], cx)
        if x and (all or x.use) then x.p = e[2]; table.insert(rows, x) end
      end
      table.insert(out, {boss = b, wing = wg, rows = rows, other = b.o})
    end
  end
  return out
end

function NS.makeRaidsPage(K, P, W0, H0)
  local C, text, card, label, button, tex, border = K.C, K.text, K.card, K.label, K.button, K.tex, K.border
  local PINK = K.PINK
  local LIST = NS.D.raids or {}
  local LW = 214
  local RX = LW + 12
  local RW = W0 - RX
  -- side: the Onyxia chain shown when you swap it; back to your own faction's when you pick a raid
  local sel, side

  -- left: the three raids, with their size and lockout
  local left = card(P, LW, H0, C.card)
  left:SetPoint("TOPLEFT")
  local lh = label(left, "New raids")
  lh:SetPoint("TOPLEFT", 12, -10)
  local navs = {}
  for i, rd in ipairs(LIST) do
    local b = CreateFrame("Button", nil, left)
    b:SetSize(LW - 8, 40)
    b:SetPoint("TOPLEFT", 4, -34 - (i - 1) * 42)
    b.sel = tex(b, "BACKGROUND", C.line, 0.14); b.sel:SetAllPoints(); b.sel:Hide()
    local hl = tex(b, "HIGHLIGHT", {1, 1, 1}, 0.05); hl:SetAllPoints()
    b.t = text(b, 13, C.text); b.t:SetPoint("TOPLEFT", 12, -5); b.t:SetText(rd.n)
    b.s = text(b, 10, C.mute); b.s:SetPoint("TOPLEFT", 12, -22)
    b.s:SetText(string.format("%d players  ·  %s", rd.size or 0, KIND[rd.unlock and rd.unlock.kind] or ""))
    b.rd = rd
    b:SetScript("OnClick", function() sel, side = rd.n, nil; NS.DB().cfg.raid = rd.n; P:Refresh() end)
    navs[#navs + 1] = b
  end
  local foot = text(left, 10, C.mute)
  foot:SetPoint("BOTTOMLEFT", 12, 12)
  foot:SetWidth(LW - 24)
  foot:SetWordWrap(true)
  foot:SetText("All three opened December 9, 2026, with a weekly lockout. Older raids are on the Dungeons page.")

  -- right: the raid's name and facts, a filter, then the long list
  local head = card(P, RW, 62, C.card2)
  head:SetPoint("TOPLEFT", RX, 0)
  local hn = text(head, 22, C.gold, "", K.TITLEFONT)
  hn:SetPoint("TOPLEFT", 14, -9)
  local hi = text(head, 11, C.mute)
  hi:SetPoint("TOPLEFT", 14, -40)
  hi:SetWidth(RW - 140)
  local fMine = button(head, "Usable by me", 96, 20)
  fMine.t:SetFont(K.FONT, 10, "")
  fMine:SetPoint("TOPRIGHT", -12, -10)
  fMine:SetScript("OnClick", function() local c = NS.DB().cfg; c.rdAll = not c.rdAll or nil; P:Refresh() end)
  fMine:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Usable by me")
    GameTooltip:AddLine("Only loot your class wears: its best armor type (plate for a Paladin) and weapons it can wield. Off: every class's, the rest greyed.", 1, 1, 1, true); GameTooltip:Show()
  end)
  fMine:SetScript("OnLeave", K.hideTip)
  local fSide = button(head, "Horde chain", 96, 20)
  fSide.t:SetFont(K.FONT, 10, "")
  fSide:SetPoint("TOPRIGHT", fMine, "BOTTOMRIGHT", 0, -2)
  fSide:SetScript("OnClick", function() side = (side or faction()) == "Horde" and "Alliance" or "Horde"; P:Refresh() end)

  local list = K.scroller(P, RW, H0 - 70)
  list:SetPoint("TOPLEFT", RX, -70)
  K.backdrop(list) -- (3.8.0) the long list in a card under the raid's name, so it reads over the art
  local IW = RW - 10

  -- pooled rows: section headers, wrapped text and items
  local hPool, tPool, iPool = {}, {}, {}
  local nh, nt, ni, y
  local function headRow(s, right, sub)
    nh = nh + 1
    local r = hPool[nh]
    if not r then
      r = CreateFrame("Frame", nil, list.child)
      r:SetSize(IW, 26)
      r.bg = tex(r, "BACKGROUND", C.card2); r.bg:SetAllPoints()
      border(r, C.line, 0.2)
      r.n = text(r, 13, C.text); r.n:SetPoint("LEFT", 12, 0)
      r.info = text(r, 10, C.mute); r.info:SetPoint("RIGHT", -12, 0); r.info:SetJustifyH("RIGHT")
      hPool[nh] = r
    end
    r:Show()
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
    r.bg:SetAlpha(sub and 0.45 or 1)
    r.n:SetText((sub and "" or GOLD) .. s .. (sub and "" or "|r"))
    r.info:SetText(right or "")
    y = y + 28
    return r
  end
  local function textRow(s, indent, size, col)
    nt = nt + 1
    local r = tPool[nt]
    if not r then
      r = text(list.child, 11, C.text)
      r:SetJustifyH("LEFT"); r:SetWordWrap(true)
      tPool[nt] = r
    end
    r:Show()
    size = size or 11
    r:SetFont(K.FONT, size, "")
    local c = col or C.text
    r:SetTextColor(c[1], c[2], c[3])
    local w = IW - 24 - (indent or 0)
    r:SetWidth(w)
    r:SetText(s or "")
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 12 + (indent or 0), -y - 2)
    local h = r.GetStringHeight and r:GetStringHeight()
    if type(h) ~= "number" or h <= 0 then
      local per = math.max(1, math.floor(w / (size * 0.5)))
      h = math.ceil(#(s or "") / per) * (size + 3)
    end
    y = y + h + 6
    return r
  end
  local function itemRow(x, cx, note)
    ni = ni + 1
    local r = iPool[ni]
    if not r then
      r = CreateFrame("Frame", nil, list.child)
      r:SetSize(IW, 24)
      r.icon = K.itemIcon(r, 20); r.icon:SetPoint("LEFT", 12, 0)
      r.icon:EnableMouse(true)
      r.icon:SetScript("OnEnter", function(self) if self.id then K.showItemTip(self, self.id) end end)
      r.icon:SetScript("OnLeave", K.hideTip)
      r.n = text(r, 12, C.text); r.n:SetPoint("LEFT", r.icon, "RIGHT", 8, 0); r.n:SetWidth(216)
      r.k = text(r, 11, C.mute); r.k:SetPoint("LEFT", 262, 0); r.k:SetWidth(118)
      r.m = text(r, 11, C.text); r.m:SetPoint("LEFT", 384, 0); r.m:SetWidth(IW - 384 - 54)
      r.farm = button(r, "Hunt", 38, 18)
      r.farm.t:SetFont(K.FONT, 10, "")
      r.farm:SetPoint("RIGHT", -8, 0)
      iPool[ni] = r
    end
    r:Show()
    r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
    local it = x.it
    r.icon:SetItem(K.iconOf(it.id), it.q); r.icon.id = it.id
    r.n:SetText((x.use and K.qhex(it.q) or GREY) .. it.n .. "|r")
    r.k:SetText(NS.itemKind(it))
    local m = NS.dungeonMarks(x, cx, PINK)
    if note then m = (m ~= "" and (m .. GREY .. "  ·  |r") or "") .. GREY .. note .. "|r" end
    r.m:SetText(m)
    r.farm:SetOn(x.star)
    r.farm:SetShown(x.use)
    local key = x.key
    r.farm:SetScript("OnClick", function()
      local stars = NS.DB().stars
      if x.star then for _, k in ipairs(x.keys) do stars[k] = nil end else stars[key] = true end
      NS.refreshAll()
    end)
    y = y + 24
    return r
  end

  -- sources: a click puts the address in the box at the bottom, to copy
  local sPool = {}
  local ns
  local copy = CreateFrame("EditBox", nil, list.child)
  copy:SetSize(IW - 24, 20)
  copy:SetAutoFocus(false)
  copy:SetFont(K.FONT, 11, "")
  copy:SetTextColor(C.text[1], C.text[2], C.text[3])
  copy.bg = tex(copy, "BACKGROUND", C.card2); copy.bg:SetAllPoints()
  copy:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  copy:Hide()
  local function sourceRow(s)
    ns = ns + 1
    local b = sPool[ns]
    if not b then
      b = CreateFrame("Button", nil, list.child)
      b:SetSize(IW - 24, 18)
      b.t = text(b, 11, C.line); b.t:SetPoint("LEFT")
      local hl = tex(b, "HIGHLIGHT", {1, 1, 1}, 0.05); hl:SetAllPoints()
      sPool[ns] = b
    end
    b:Show()
    b:ClearAllPoints(); b:SetPoint("TOPLEFT", 12, -y)
    b.t:SetText(s.n)
    b.url = s.u
    b:SetScript("OnClick", function()
      copy:Show(); copy:SetText(s.u); copy:SetFocus(); copy:HighlightText()
      P.copied = s.u
    end)
    b:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(s.n); GameTooltip:AddLine(s.u, 1, 1, 1, true)
      GameTooltip:AddLine("Click to copy the address.", 0.7, 0.7, 0.7); GameTooltip:Show()
    end)
    b:SetScript("OnLeave", K.hideTip)
    y = y + 20
    return b
  end

  function P:Refresh()
    local DB = NS.DB()
    local all = DB.cfg.rdAll
    fMine:SetOn(not all)
    sel = sel or DB.cfg.raid or (LIST[1] and LIST[1].n)
    local cur
    for _, b in ipairs(navs) do
      local on = b.rd.n == sel
      if on then cur = b.rd end
      b.sel:SetShown(on)
      local c = on and C.gold or C.text
      b.t:SetTextColor(c[1], c[2], c[3])
    end
    nh, nt, ni, ns, y = 0, 0, 0, 0, 0
    copy:Hide()
    if not cur then
      hn:SetText("No raid data"); hi:SetText("")
      textRow("This build of Leon's Academy has no raid data.", 0, 12, C.mute)
    else
      local cx = NS.dungeonContext()
      hn:SetText(cur.n)
      hi:SetText(string.format("%d players  ·  level %d  ·  %s lockout  ·  opened %s", cur.size or 0, cur.level or 60,
        (cur.lockout or ""):lower(), cur.opened or ""))
      local u = cur.unlock or {}
      local split = u.Alliance and u.Horde
      local sd = side or faction()
      fSide:SetShown(split and true or false)
      fSide.t:SetText(sd == "Horde" and "Alliance chain" or "Horde chain")

      -- where and how to get in
      headRow("How to get in", KIND[u.kind])
      textRow(WHITE .. "Where:|r " .. (cur.where or ""), 0, 11)
      textRow(u.text or "", 0, 11)
      if split then textRow(GOLD .. sd .. " chain|r", 0, 11) end
      for i, st in ipairs(NS.raidSteps(cur, sd)) do
        local s = GOLD .. i .. ".|r " .. WHITE .. st[1] .. "|r"
        if st[2] and st[2] ~= "" then s = s .. GREY .. "  ·  " .. st[2] .. "|r" end
        textRow(s .. ((st[3] and st[3] ~= "") and ("\n" .. GREY .. st[3] .. "|r") or ""), 10, 11)
      end
      y = y + 6

      -- bosses by wing, with their loot
      local loot = NS.raidLoot(cur, cx, all)
      local count, lastWing = 0, nil
      for _, g in ipairs(loot) do count = count + 1 end
      headRow("Bosses and loot", count .. " boss" .. (count == 1 and "" or "es"))
      -- (2.9.35) who it's from: Wowhead first, then timesaver.gg
      if cur.credit then textRow(GREY .. cur.credit .. "|r", 0, 10) end
      for _, g in ipairs(loot) do
        if g.wing ~= lastWing then
          lastWing = g.wing
          if g.wing.n ~= "" then
            textRow(GOLD .. g.wing.n .. "|r" .. (g.wing.note and (GREY .. "  ·  " .. g.wing.note .. "|r") or ""), 0, 12)
          end
        end
        local nIt = #(g.boss.i or {})
        headRow(g.boss.n, nIt > 0 and (nIt .. " item" .. (nIt == 1 and "" or "s")) or "no loot seen yet", true)
        if g.boss.wh and #g.boss.wh > 0 then
          textRow(GREEN .. "Wowhead:|r " .. table.concat(g.boss.wh, ", ") .. (nIt > #g.boss.wh and (GREY .. "  ·  timesaver.gg: the rest, seen in raid logs|r") or ""), 0, 10)
        end
        for _, x in ipairs(g.rows) do itemRow(x, cx) end
        if g.other and #g.other > 0 then
          textRow(GREY .. "Also drops: " .. table.concat(g.other, ", ") .. "|r", 0, 10)
        end
        if nIt == 0 and not (g.other and #g.other > 0) then
          textRow(GREY .. "Nothing from this boss has shown up in raid logs yet.|r", 0, 10)
        elseif #g.rows == 0 and nIt > 0 then
          textRow(GREY .. "Nothing here your class can use. Turn off Usable by me to see all of it.|r", 0, 10)
        end
        y = y + 4
      end
      if cur.loose and #cur.loose > 0 then
        headRow("Boss not confirmed", #cur.loose .. " item" .. (#cur.loose == 1 and "" or "s"), true)
        for _, id in ipairs(cur.loose) do
          local x = NS.dungeonItem(id, cx)
          if x and (all or x.use) then itemRow(x, cx) end
        end
        y = y + 4
      end

      -- the Watchers: reputation and its rings
      if cur.rep then
        y = y + 6
        headRow(cur.rep.faction .. " reputation", #(cur.rep.i or {}) .. " rings")
        for _, s in ipairs(cur.rep.notes or {}) do textRow("•  " .. s, 0, 11) end
        for _, e in ipairs(cur.rep.i or {}) do
          local x = NS.dungeonItem(e[1], cx)
          if x and (all or x.use) then itemRow(x, cx, e[2]) end
        end
      end

      -- notes, open questions and sources
      if cur.notes and #cur.notes > 0 then
        y = y + 6
        headRow("Notes")
        for _, s in ipairs(cur.notes) do textRow("•  " .. s, 0, 11) end
      end
      if cur.unconfirmed and #cur.unconfirmed > 0 then
        y = y + 6
        headRow("Not confirmed yet", #cur.unconfirmed .. "")
        for _, s in ipairs(cur.unconfirmed) do textRow("•  " .. s, 0, 11, C.mute) end
      end
      if cur.sources and #cur.sources > 0 then
        y = y + 6
        headRow("Sources", "click one to copy its address")
        for _, s in ipairs(cur.sources) do sourceRow(s) end
        copy:ClearAllPoints(); copy:SetPoint("TOPLEFT", 12, -y - 4)
        y = y + 30
      end
    end
    for i = nh + 1, #hPool do hPool[i]:Hide() end
    for i = nt + 1, #tPool do tPool[i]:Hide() end
    for i = ni + 1, #iPool do iPool[i]:Hide() end
    for i = ns + 1, #sPool do sPool[i]:Hide() end
    list:SetContentHeight(y + 8)
  end
  P.sideButton, P.mineButton, P.sourceButtons, P.navs = fSide, fMine, sPool, navs
  P.textPool = tPool -- for tests
  P.select = function(name) sel, side = name, nil; NS.DB().cfg.raid = name; P:Refresh() end
  P.state = function()
    return {sel = sel, items = ni, heads = nh, texts = nt, sources = ns, side = side or faction(), copied = P.copied,
      sideShown = fSide:IsShown()}
  end
  return P
end
