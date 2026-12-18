-- Leon's Academy (3.3.0): themes. The theme dropdown (classes, then places, each with its colour and game art), the
-- picture behind the window for each theme, and how strongly that art shows (Off, Soft, Medium, Strong).
-- UI.lua builds the window and calls these; they live here because UI.lua's build() is near Lua's 200-local limit.
local ADDON, NS = ...
local SK = NS.skin
if not SK then return end

local function cfg() return NS.DB().cfg end

-- how strongly the art shows: 0 Off, 1 Soft (the 3.0.0 look), 2 Medium (the default), 3 Strong. The slate over the
-- art thins and the cards let a little of it through. Before 3.3.0 there was only on or off (cfg.art).
SK.LEVEL = {
  name = {"Soft", "Medium", "Strong"},
  shade = {0.55, 0.34, 0.16},
  card = {1, 0.9, 0.8},
  note = {
    [0] = "Plain slate, no picture.",
    "A thick slate over the picture, as in 3.0.0.",
    "The picture shows through the slate, and a little through the cards.",
    "The picture at its brightest; the cards let more of it through.",
  },
}
function SK.level()
  local c = NS.DB() and NS.DB().cfg or {}
  local v = tonumber(c.artLevel)
  if v then return math.max(0, math.min(3, math.floor(v))) end
  return c.art == false and 0 or 2
end
-- the slate over the art, and every card's fill, for the level (only while a picture is on show). A card keeps its
-- colour (pages recolour some); only how much it lets through changes. Menus and dialogs stay solid.
function SK.applyLevel()
  local lv = SK.level()
  local on = SK.pic and lv > 0
  SK.cardA = on and SK.LEVEL.card[lv] or 1
  local C = SK.C
  if SK.shade and C then SK.shade:SetColorTexture(C.bg[1], C.bg[2], C.bg[3], on and SK.LEVEL.shade[lv] or 0.55) end
  for _, e in ipairs(SK.cards) do
    local f, t, c = e[1], e[2], e[3]
    local st = f.GetFrameStrata and f:GetFrameStrata()
    local a = (f.solid == true or st == "DIALOG" or st == "FULLSCREEN_DIALOG" or st == "TOOLTIP") and 1 or SK.cardA
    local r, g, b = c[1], c[2], c[3]
    if not SK.flat and t.GetVertexColor then
      local r2, g2, b2 = t:GetVertexColor()
      if type(r2) == "number" then r, g, b = r2, g2, b2 end
    end
    t:SetColorTexture(r, g, b, a)
  end
end

-- a theme's picture: the one you chose (the art dropdown or Settings) when this client has it, else the first it has.
-- tex, when given, ends up showing it. Returns the picture and the texture value, or nil.
function SK.picFor(key, tex)
  local A = NS.themeArt
  if not A then return nil end
  local want = (cfg().artPick or {})[key]
  local first, fval, got, gval
  for _, q in ipairs(A.pictures(key)) do
    local st, val = A.probe(q, tex)
    if st ~= "no" and val then
      if not first then first, fval = q, val end
      if q.key == want then got, gval = q, val end
    end
  end
  local p, v = got or first, got and gval or fval
  if p and tex then A.probe(p, tex) end
  return p, v
end

-- a sidebar name that fits its width: one size smaller when it runs over, then trimmed by the game
function SK.fitNav(fs, w, size)
  local sw = (fs.GetUnboundedStringWidth and fs:GetUnboundedStringWidth()) or (fs.GetStringWidth and fs:GetStringWidth())
  if type(sw) == "number" and sw > w then
    local f, _, fl = fs:GetFont()
    if f then fs:SetFont(f, size - 1, fl or "") end
  end
  fs:SetWidth(w); fs:SetWordWrap(false)
end

-- a small picture in a box (cropped to fill it), or the theme's tint when it has none
local function thumb(t, key, p, w, h, tint)
  t:SetSize(w, h)
  if p then
    NS.themeArt.probe(p, t)
    NS.themeArt.fit(t, p, w, h, true)
    t:SetSize(w, h)
  else
    t:SetTexCoord(0, 1, 0, 1)
    local c = tint or {0.1, 0.1, 0.1}
    t:SetColorTexture(math.min(1, c[1] * 2.5), math.min(1, c[2] * 2.5), math.min(1, c[3] * 2.5), 1)
  end
end

-- a dropdown button: a colour swatch (or the picture), the name, and an arrow
function SK.dropBtn(parent, w, h)
  local b = SK.btn(parent, "", w, h or 22)
  b:SetScript("OnMouseDown", nil); b:SetScript("OnMouseUp", nil)
  b.t:SetFont(SK.FONT, 11, "")
  b.sw = b:CreateTexture(nil, "ARTWORK"); b.sw:SetSize(10, 10); b.sw:SetPoint("LEFT", 8, 0); b.sw:SetColorTexture(1, 1, 1, 1)
  b.thumb = b:CreateTexture(nil, "ARTWORK"); b.thumb:Hide()
  b.arrow = b:CreateTexture(nil, "OVERLAY"); b.arrow:SetSize(14, 14); b.arrow:SetPoint("RIGHT", -4, 0)
  b.arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up"); b.arrow:SetTexCoord(0.2, 0.8, 0.25, 0.75)
  local function at(self, x)
    self.t:ClearAllPoints(); self.t:SetPoint("LEFT", x, 0); self.t:SetPoint("RIGHT", -20, 0)
    self.t:SetJustifyH("LEFT"); self.t:SetWordWrap(false)
  end
  -- a theme: its colour and name
  function b:Pick(t)
    self.thumb:Hide(); self.sw:Show()
    self.sw:SetColorTexture(t[3][1], t[3][2], t[3][3], 1)
    at(self, 24)
    self:SetLabel(t[2])
    self.t:SetTextColor(t[3][1], t[3][2], t[3][3])
    self.key = t[1]
  end
  -- a theme's picture: a small copy of it and its name
  function b:PickArt(key)
    local p = SK.picFor(key, self.thumb)
    self.sw:Hide()
    self.thumb:Show(); self.thumb:ClearAllPoints()
    thumb(self.thumb, key, p, 30, 17, NS.themeOf(key)[4])
    self.thumb:ClearAllPoints(); self.thumb:SetPoint("LEFT", 5, 0)
    at(self, 42)
    self:SetLabel(p and p.name or "No picture in this client")
    local C = SK.C
    self.t:SetTextColor(C.text[1], C.text[2], C.text[3])
    self.pic = p
  end
  at(b, 24)
  return b
end

-- the menu: columns of rows, each with a small picture, a name and (for themes) the theme's colour. One menu, shared;
-- a click anywhere else in the window closes it. cols: {{title, rows = {{label, on, fn, key, pic, accent, tint}}}}
local RW, RH = 236, 34
function SK.menuOpen(anchor, cols)
  local K, C = NS.kit, SK.C
  local M = SK.menu
  if not M then
    M = K.card(SK.win, RW, 100, C.card)
    M.solid = true
    M:SetFrameStrata("DIALOG"); M:EnableMouse(true); M:SetClampedToScreen(true)
    M.rows, M.heads = {}, {}
    M.catch = CreateFrame("Button", nil, SK.win)
    M.catch:SetAllPoints(SK.win); M.catch:SetFrameStrata("DIALOG"); M.catch:Hide()
    M.catch:SetScript("OnClick", function() M:Hide() end)
    M:SetScript("OnHide", function() M.catch:Hide(); if SK.prev then SK.prev:Hide() end end)
    SK.win:HookScript("OnHide", function() M:Hide() end)
    SK.menu = M
  end
  if M:IsShown() and M.anchor == anchor then M:Hide(); return end
  M.anchor = anchor
  for _, b in ipairs(M.rows) do b:Hide() end
  for _, h in ipairs(M.heads) do h:Hide() end
  local n, tall = 0, 0
  for ci, col in ipairs(cols) do
    local x, y = 8 + (ci - 1) * (RW + 6), -10
    local h = M.heads[ci]
    if not h then h = SK.text(M, 10, C.mute); M.heads[ci] = h end
    h:ClearAllPoints(); h:SetPoint("TOPLEFT", x + 4, y); h:SetText(string.upper(col.title or "")); h:Show()
    y = y - 18
    for _, r in ipairs(col.rows) do
      n = n + 1
      local b = M.rows[n]
      if not b then
        b = SK.btn(M, "", RW, RH - 2)
        b:SetScript("OnMouseDown", nil); b:SetScript("OnMouseUp", nil)
        b.t:SetFont(SK.FONT, 12, ""); b.t:ClearAllPoints(); b.t:SetPoint("LEFT", 66, 0); b.t:SetPoint("RIGHT", -24, 0)
        b.t:SetJustifyH("LEFT"); b.t:SetWordWrap(false)
        b.thumb = b:CreateTexture(nil, "ARTWORK")
        b.sw = b:CreateTexture(nil, "ARTWORK"); b.sw:SetSize(10, 10); b.sw:SetPoint("RIGHT", -10, 0)
        b:SetScript("OnClick", function(self) M:Hide(); if self.row.fn then self.row.fn() end end)
        b:SetScript("OnEnter", function(self) SK.preview(M, self) end)
        b:SetScript("OnLeave", function() if SK.prev then SK.prev:Hide() end end)
        M.rows[n] = b
      end
      b.row = r
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, y)
      b:SetLabel(r.label)
      b:SetOn(r.on and true or false)
      local p = r.pic
      if r.key and not p then p = SK.picFor(r.key) end
      b.pic = p
      thumb(b.thumb, r.key, p, 52, 26, r.tint)
      b.thumb:ClearAllPoints(); b.thumb:SetPoint("LEFT", 5, 0)
      if r.accent then
        b.sw:Show(); b.sw:SetColorTexture(r.accent[1], r.accent[2], r.accent[3], 1)
        if not r.on then b.t:SetTextColor(r.accent[1], r.accent[2], r.accent[3]) end
      else b.sw:Hide() end
      b:Show()
      y = y - RH
    end
    tall = math.max(tall, -y)
  end
  M:SetSize(#cols * (RW + 6) + 10, tall + 8)
  M:ClearAllPoints(); M:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
  M:SetFrameLevel((anchor:GetFrameLevel() or 1) + 30)
  M.catch:SetFrameLevel(M:GetFrameLevel() - 1)
  M.catch:Show(); M:Show()
  return M
end

-- (3.11.0) a large copy of a menu row's picture, whole, beside the menu while the mouse is on the row (the Theme art
-- page used to be the only place to see one big before picking it)
local PW = 360
function SK.preview(M, row)
  local p = row.pic
  local V = SK.prev
  if not p then if V then V:Hide() end; return end
  local C = SK.C
  if not V then
    V = NS.kit.card(SK.win, PW + 16, 100, C.card)
    V.solid = true
    V:SetFrameStrata("DIALOG"); V:SetClampedToScreen(true)
    V.pic = V:CreateTexture(nil, "ARTWORK"); V.pic:SetPoint("TOP", 0, -8)
    V.name = SK.text(V, 12, C.text); V.name:SetPoint("BOTTOMLEFT", 10, 8); V.name:SetPoint("BOTTOMRIGHT", -10, 8)
    V.name:SetJustifyH("LEFT"); V.name:SetWordWrap(false)
    SK.prev = V
  end
  local sa = select(5, NS.themeArt.box(p))
  local ph = math.floor(PW / sa + 0.5)
  NS.themeArt.probe(p, V.pic)
  NS.themeArt.fit(V.pic, p, PW, ph, true)
  V.pic:ClearAllPoints(); V.pic:SetPoint("TOP", 0, -8)
  V.name:SetText(p.name)
  V:SetSize(PW + 16, ph + 38)
  V:ClearAllPoints(); V:SetPoint("TOPLEFT", M, "TOPRIGHT", 6, 0)
  V:SetFrameLevel((M:GetFrameLevel() or 1) + 2)
  V:Show()
  return V
end

-- the themes: Classes and Places side by side, each A to Z. Picking one saves it; after(), then a reload applies it
function SK.openThemeMenu(anchor, after)
  local cur, cols = cfg().theme or "paladin", {}
  for _, g in ipairs(NS.themeGroups()) do
    local rows = {}
    for _, t in ipairs(g.list) do
      local k = t[1]
      table.insert(rows, {label = t[2], key = k, accent = t[3], tint = t[4], on = k == cur,
        fn = function() cfg().theme = k; if after then after() end end})
    end
    table.insert(cols, {title = g.name, rows = rows})
  end
  return SK.menuOpen(anchor, cols)
end

-- a theme's pictures (the ones this client has): the one picked goes behind the window for that theme at once
function SK.openPicMenu(anchor, key, after)
  local A = NS.themeArt
  local pick = (cfg().artPick or {})[key]
  local bg = SK.picFor(key)
  local rows = {}
  for _, q in ipairs(A.usable(key)) do
    local k = q.key
    table.insert(rows, {label = q.name, pic = q, tint = NS.themeOf(key)[4], on = bg and bg.key == k,
      fn = function()
        local c = cfg(); c.artPick = c.artPick or {}
        c.artPick[key] = k
        if key == SK.theme and SK.drawArt then SK.drawArt() end
        if after then after() end
      end})
  end
  if #rows == 0 then rows[1] = {label = "No picture in this client", tint = NS.themeOf(key)[4]} end
  return SK.menuOpen(anchor, {{title = "Pictures for " .. NS.themeOf(key)[2], rows = rows}}), pick
end

-- (3.7.0) step through a theme's pictures (the header's art dropdown takes the mouse wheel)
function SK.stepPic(key, d)
  local list = NS.themeArt.usable(key)
  if #list == 0 then return end
  local cur, i = SK.picFor(key), 1
  for j, q in ipairs(list) do if cur and q.key == cur.key then i = j end end
  i = (i - 1 + d) % #list + 1
  local c = cfg(); c.artPick = c.artPick or {}
  c.artPick[key] = list[i].key
  if key == SK.theme and SK.drawArt then SK.drawArt() end
end

-- (3.7.0) the header's art dropdown, under the theme dropdown: the picture behind the window for the theme you picked
function SK.headArt(HB, head)
  local a = SK.dropBtn(head, 150, 22)
  a:SetPoint("TOPLEFT", HB.name, "BOTTOMLEFT", 0, -6)
  local function key() return NS.themeOf(cfg().theme)[1] end
  function HB.showArt()
    a:PickArt(key())
    local tw = a.t.GetStringWidth and a.t:GetStringWidth()
    HB.artW = math.max(140, math.min(230, (type(tw) == "number" and tw or #(a.t:GetText() or "") * 6) + 62))
    a:SetWidth(HB.artW)
    a:SetAlpha(SK.level() > 0 and 1 or 0.6)
    if HB.fit then HB.fit() end
  end
  a:SetScript("OnClick", function(self) SK.openPicMenu(self, key(), HB.show) end)
  a:EnableMouseWheel(true)
  a:SetScript("OnMouseWheel", function(_, d) SK.stepPic(key(), d > 0 and -1 or 1); HB.show() end)
  a:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText("Art")
    local why = SK.level() == 0 and " Game art is Off, so pick Soft, Medium or Strong in Settings > Look to see it."
      or (key() ~= SK.theme and " It shows once you reload into this theme." or " It changes right away.")
    GameTooltip:AddLine("Click to pick the picture behind the window. The mouse wheel steps through them." .. why, 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  a:SetScript("OnLeave", function() GameTooltip:Hide() end)
  HB.art = a
  return a
end

-- (3.14.1) the header's two rows, right of the search box, never run into what's at the header's right. Row 1: the
-- theme dropdown, Reload UI and the cog, left of your name and level. Row 2: the art dropdown with Sim beside it, left
-- of Comment and Report issue. Before, Sim sat under Reload UI, so an art name longer than the theme's ran the art
-- dropdown into it. Each dropdown keeps its full width when there's room, and is trimmed to what fits when there isn't.
local function strW(fs)
  if not fs then return 0 end
  local w = fs.GetStringWidth and fs:GetStringWidth()
  if type(w) == "number" and w > 0 then return w end
  local t = fs.GetText and fs:GetText()
  return type(t) == "string" and #t * 6 or 0
end
local function wOf(f, d) local w = f and f.GetWidth and f:GetWidth(); return type(w) == "number" and w or d end
function SK.headFit(HB)
  local W = wOf(HB.head, 1060)
  -- where the dropdowns start: the crest (16 + 48), the title 14 past it, then the search box (28 past the title, 16
  -- before the theme dropdown)
  local x0 = 16 + 48 + 14 + strW(HB.title) + (HB.sbox and (28 + wOf(HB.sbox, 200) + 16) or 28)
  -- your name and level take at most 180 (a longer line is trimmed), so the rows always keep room
  local who = 0
  for _, fs in ipairs(HB.who or {}) do
    local w = strW(fs)
    if w > 180 then fs:SetWidth(180); fs:SetWordWrap(false); w = 180 elseif fs.SetWidth then fs:SetWidth(0) end
    who = math.max(who, w)
  end
  -- row 1 ends 12 short of your name (the close button is 28 wide, 10 from the edge, your name 16 left of it)
  local r1 = W - 10 - 28 - 16 - who - 12
  -- row 2 ends 12 short of Comment (Report issue sits under the close button, Comment 6 left of it), and since 3.16.0
  -- 12 short of the version number 8 left of Comment
  local vw = HB.ver and strW(HB.ver) or 0
  local r2 = W - 10 - wOf(HB.issue, 84) - 6 - wOf(HB.comment, 66) - (vw > 0 and (8 + vw) or 0) - 12
  local cap1 = r1 - x0 - 10 - wOf(HB.reload, 80) - 4 - wOf(HB.cog, 24)
  local cap2 = r2 - x0 - (HB.sim and (8 + wOf(HB.sim, 60)) or 0)
  if HB.name then HB.name:SetWidth(math.max(90, math.min(HB.nameW or wOf(HB.name, 150), cap1))) end
  if HB.art then HB.art:SetWidth(math.max(90, math.min(HB.artW or wOf(HB.art, 150), cap2))) end
  HB.room = {x0 = x0, r1 = r1, r2 = r2}
  return HB.room
end

-- (3.9.0) a card behind a list that sat straight on the art (Gear Hunter, Dungeons, Raids), like every other page's.
-- sf is a scroller placed by one TOPLEFT point. The card takes its place and size, plus `above` pixels over it for a
-- header strip that sits inside the card; the list moves in by `pad` at the top (when there's no strip) and bottom.
function SK.backdrop(sf, above, pad)
  above, pad = above or 0, pad or 8
  local parent = sf:GetParent()
  local _, rel, _, x, y = sf:GetPoint(1)
  rel, x, y = rel or parent, x or 0, y or 0
  local w, h = sf:GetWidth() or 0, sf:GetHeight() or 0
  local b = CreateFrame("Frame", nil, parent)
  b:SetSize(w, h + above)
  b:SetPoint("TOPLEFT", rel, "TOPLEFT", x, y + above)
  SK.dress(b, SK.C.card, SK.cardA, SK.C.edge, 1, 12) -- (3.14.5) 12: Media has no 10
  if b.bg then SK.cards[#SK.cards + 1] = {b, b.bg, SK.C.card} end
  -- the card sits a level under its list (only the new card moves, so nothing already built changes level)
  b:SetFrameLevel(math.max(0, (sf:GetFrameLevel() or 1) - 1))
  local top = above > 0 and 0 or pad
  sf:ClearAllPoints(); sf:SetPoint("TOPLEFT", rel, "TOPLEFT", x, y - top)
  sf:SetHeight(h - top - pad)
  sf.tx = -4
  sf.backdrop = b
  return b
end

-- Settings > Look: Theme, its picture, and how strongly the art shows
function SK.lookCard(c, CW)
  local C = SK.C
  local L = {}
  SK.look = L
  local W2 = CW - 32
  local function lab(y, s) local t = SK.text(c, 12, C.text); t:SetPoint("TOPLEFT", 16, y); t:SetText(s); return t end
  lab(-96, "Theme")
  L.theme = SK.dropBtn(c, W2, 26); L.theme:SetPoint("TOPLEFT", 16, -114)
  lab(-152, "Picture behind the window")
  L.pic = SK.dropBtn(c, W2, 26); L.pic:SetPoint("TOPLEFT", 16, -170)
  lab(-208, "Game art")
  L.lv = {}
  local bw = (W2 - 12) / 4
  for i, n in ipairs({"Off", "Soft", "Medium", "Strong"}) do
    local b = SK.btn(c, n, bw, 24)
    b:SetPoint("TOPLEFT", 16 + (i - 1) * (bw + 4), -226)
    b.v = i - 1
    b:SetScript("OnClick", function(self)
      local cf = cfg(); cf.artLevel = self.v; cf.art = nil
      SK.drawArt(); SK.lookShow()
    end)
    L.lv[i] = b
  end
  L.lvNote = SK.text(c, 10, C.mute); L.lvNote:SetPoint("TOPLEFT", 16, -258); L.lvNote:SetWidth(W2); L.lvNote:SetWordWrap(true)
  -- (3.18.0) rounded or square corners for the whole window
  lab(-294, "Edges")
  L.edges = {}
  local ew = (W2 - 4) / 2
  for i, o in ipairs({{"round", "Rounded"}, {"square", "Square"}}) do
    local b = SK.btn(c, o[2], ew, 24)
    b:SetPoint("TOPLEFT", 16 + (i - 1) * (ew + 4), -312)
    b.v = o[1]
    b:SetScript("OnClick", function(self) cfg().edges = self.v; SK.lookShow() end)
    L.edges[i] = b
  end
  L.note = SK.text(c, 10, C.mute); L.note:SetPoint("TOPLEFT", 16, -346); L.note:SetWidth(W2); L.note:SetWordWrap(true)
  L.reload = SK.btn(c, "Reload to apply", 120, 22, true); L.reload:SetPoint("TOPLEFT", 16, -382); L.reload:Hide()
  L.reload:SetScript("OnClick", function() if ReloadUI then ReloadUI() end end)
  function SK.lookShow()
    local t = NS.themeOf(cfg().theme)
    L.theme:Pick(t)
    L.pic:PickArt(t[1])
    local lv = SK.level()
    for _, b in ipairs(L.lv) do b:SetOn(b.v == lv) end
    L.lvNote:SetText(lv > 0 and not SK.pic and "Your theme has no picture in this client, so the window is plain slate." or SK.LEVEL.note[lv])
    local sq = cfg().edges == "square"
    for _, b in ipairs(L.edges) do b:SetOn(b.v == (sq and "square" or "round")) end
    local edgesChanged = sq ~= (SK.square and true or false)
    local changed = t[1] ~= SK.theme or edgesChanged
    L.note:SetText((t[1] ~= SK.theme) and "The theme applies after a reload, with its picture." or edgesChanged and "The new edges apply after a reload." or
      "A class colour, or a place from Forever's world. A new picture or strength shows at once.")
    L.reload:SetShown(changed)
    local HB = NS.__headBar
    if HB and not HB.busy then HB.busy = true; HB.show(); HB.busy = nil end
  end
  NS.__themeShow = function() if not (NS.__headBar and NS.__headBar.busy) then SK.lookShow() end end
  L.theme:SetScript("OnClick", function(self) SK.openThemeMenu(self, SK.lookShow) end)
  L.pic:SetScript("OnClick", function(self) SK.openPicMenu(self, NS.themeOf(cfg().theme)[1], SK.lookShow) end)
  -- cards built after the art was drawn take its strength; menus made solid after they were built are put right
  SK.win:HookScript("OnShow", SK.applyLevel)
  return L
end
