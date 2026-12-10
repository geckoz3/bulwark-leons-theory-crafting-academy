-- Bulwark: the main window (/blw). Sidebar pages: Character (paper doll + suggestions), Defense, Best runs, Sync & settings.
-- Drawn only with flat colour textures, game fonts and the game's own item icons.
local ADDON, NS = ...

-- Themes: an accent colour and a dark tint the window is built from. Class colours, then a few from Forever's world.
-- A theme change takes effect after /reload (the window is built once).
NS.THEMES = {
  {"paladin", "Paladin", {0.96, 0.55, 0.73}, {0.13, 0.06, 0.11}},
  {"warrior", "Warrior", {0.78, 0.61, 0.43}, {0.12, 0.09, 0.06}},
  {"druid", "Druid", {1.00, 0.49, 0.04}, {0.12, 0.07, 0.03}},
  {"hunter", "Hunter", {0.67, 0.83, 0.45}, {0.07, 0.10, 0.05}},
  {"mage", "Mage", {0.25, 0.78, 0.92}, {0.04, 0.09, 0.12}},
  {"priest", "Priest", {0.95, 0.95, 0.95}, {0.09, 0.09, 0.10}},
  {"rogue", "Rogue", {1.00, 0.96, 0.41}, {0.10, 0.10, 0.05}},
  {"shaman", "Shaman", {0.00, 0.44, 0.87}, {0.03, 0.06, 0.12}},
  {"warlock", "Warlock", {0.53, 0.53, 0.93}, {0.07, 0.06, 0.13}},
  {"lightshope", "Light's Hope", {1.00, 0.83, 0.35}, {0.12, 0.10, 0.05}},
  {"scourge", "Forsaken (Undead paladin)", {0.55, 0.85, 0.35}, {0.05, 0.08, 0.05}},
  {"blackrock", "Blackrock", {1.00, 0.45, 0.15}, {0.11, 0.06, 0.04}},
  {"naxxramas", "Naxxramas", {0.55, 0.80, 1.00}, {0.04, 0.07, 0.10}},
  {"scarlet", "Scarlet Crusade", {0.90, 0.15, 0.20}, {0.11, 0.03, 0.04}},
  {"undermine", "Undermine", {0.35, 0.90, 0.55}, {0.05, 0.09, 0.06}},
}
NS.themeOf = function(key)
  for _, t in ipairs(NS.THEMES) do if t[1] == key then return t end end
  return NS.THEMES[1]
end

local function build()
local D, I = NS.D, NS.I
local PINK, GOLD, RED, GREEN, GREY = "|cfff48cba", "|cffffd35a", "|cffff6b7f", "|cff4fe0a0", "|cffaaaaaa"
local FONT = STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF"
local TITLEFONT = "Fonts\\MORPHEUS.TTF"

-- palette, from the theme
local TH = NS.themeOf(NS.DB() and NS.DB().cfg.theme)
local A, T0 = TH[3], TH[4]
local function mul(c, f, a) return {math.min(1, c[1] * f), math.min(1, c[2] * f), math.min(1, c[3] * f), a or 1} end
local C = {
  bg = mul(T0, 0.45, 0.97), head = mul(T0, 1), head2 = mul(T0, 0.55),
  card = mul(T0, 0.8, 0.96), card2 = mul(T0, 1.08), line = {A[1], A[2], A[3]},
  gold = {1, 0.83, 0.35}, text = {0.95, 0.93, 0.94}, mute = {0.72, 0.68, 0.70}, red = {1, 0.42, 0.5}, green = {0.31, 0.88, 0.63},
}
PINK = string.format("|cff%02x%02x%02x", A[1] * 255, A[2] * 255, A[3] * 255)
local QCOL = {[0] = {0.62, 0.62, 0.62}, {1, 1, 1}, {0.12, 1, 0}, {0, 0.44, 0.87}, {0.64, 0.21, 0.93}, {1, 0.5, 0}}
local SWING = {
  {"miss", "Miss", {0.62, 0.56, 0.62}}, {"dodge", "Dodge", {0.3, 0.58, 1}}, {"parry", "Parry", {0.32, 0.82, 0.42}},
  {"block", "Block", {0.96, 0.55, 0.73}}, {"crit", "Crit", {0.95, 0.2, 0.3}}, {"crush", "Crush", {1, 0.55, 0.15}},
  {"hit", "Normal hit", {0.85, 0.85, 0.88}},
}

-- ---------------------------------------------------------------- building blocks
local function tex(parent, layer, c, a)
  local t = parent:CreateTexture(nil, layer or "BACKGROUND")
  t:SetColorTexture(c[1], c[2], c[3], a or c[4] or 1)
  return t
end
local function border(f, c, a, layer)
  local t = {}
  for i, p in ipairs({{"TOPLEFT", "TOPRIGHT", nil, 1}, {"BOTTOMLEFT", "BOTTOMRIGHT", nil, 1}, {"TOPLEFT", "BOTTOMLEFT", 1}, {"TOPRIGHT", "BOTTOMRIGHT", 1}}) do
    local x = tex(f, layer or "BORDER", c, a)
    x:SetPoint(p[1]); x:SetPoint(p[2])
    if p[3] then x:SetWidth(1) else x:SetHeight(1) end
    t[i] = x
  end
  f.edges = t
  return t
end
local function setBorder(f, c, a) for _, x in ipairs(f.edges or {}) do x:SetColorTexture(c[1], c[2], c[3], a or 1) end end
local function text(parent, size, c, flags, font, layer)
  local s = parent:CreateFontString(nil, layer or "OVERLAY")
  s:SetFont(font or FONT, size or 12, flags or "")
  local col = c or C.text
  s:SetTextColor(col[1], col[2], col[3], col[4] or 1)
  s:SetJustifyH("LEFT")
  s:SetWordWrap(false)
  return s
end
local function card(parent, w, h, c)
  local f = CreateFrame("Frame", nil, parent)
  if w then f:SetSize(w, h) end
  f.bg = tex(f, "BACKGROUND", c or C.card)
  f.bg:SetAllPoints()
  border(f, C.line, 0.22)
  return f
end
local function label(parent, s)
  local t = text(parent, 10, C.mute, "", nil)
  t:SetText(string.upper(s))
  return t
end
local function button(parent, txt, w, h, primary)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h or 24)
  b.bg = tex(b, "BACKGROUND", primary and {0.62, 0.25, 0.45} or C.card2)
  b.bg:SetAllPoints()
  border(b, C.line, primary and 0.9 or 0.45)
  b.hl = tex(b, "HIGHLIGHT", {1, 1, 1}, 0.07)
  b.hl:SetAllPoints()
  b.t = text(b, 12, C.text, "")
  b.t:SetPoint("CENTER")
  b.t:SetText(txt)
  b:SetScript("OnMouseDown", function(self) if self:IsEnabled() then self.t:SetPoint("CENTER", 1, -1) end end)
  b:SetScript("OnMouseUp", function(self) self.t:SetPoint("CENTER") end)
  function b:SetLabel(s) self.t:SetText(s) end
  function b:SetOn(on)
    self.on = on
    self.bg:SetColorTexture(unpack(on and {0.62, 0.25, 0.45, 1} or C.card2))
    setBorder(self, C.line, on and 0.95 or 0.45)
  end
  return b
end
local function bar(parent, w, h)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(w, h)
  f.track = tex(f, "BACKGROUND", {1, 1, 1}, 0.08)
  f.track:SetAllPoints()
  f.fill = tex(f, "ARTWORK", C.line)
  f.fill:SetPoint("TOPLEFT"); f.fill:SetPoint("BOTTOMLEFT")
  f.w = w
  function f:Set(frac, c)
    frac = math.max(0, math.min(1, frac or 0))
    self.fill:SetWidth(math.max(0.01, self.w * frac))
    if c then self.fill:SetColorTexture(c[1], c[2], c[3], 1) end
  end
  return f
end
local function iconOf(id) return (id and ((C_Item and C_Item.GetItemIconByID and C_Item.GetItemIconByID(id)) or (GetItemIcon and GetItemIcon(id)))) or 134400 end
local function itemIcon(parent, size)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(size, size)
  f.edge = tex(f, "BACKGROUND", {0.3, 0.3, 0.3})
  f.edge:SetAllPoints()
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetPoint("TOPLEFT", 2, -2); f.icon:SetPoint("BOTTOMRIGHT", -2, 2)
  f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  function f:SetItem(icon, q)
    if icon then self.icon:SetTexture(icon); self.icon:SetDesaturated(false); self.icon:SetAlpha(1)
    else self.icon:SetColorTexture(0.12, 0.08, 0.11, 1) end
    local c = QCOL[q or -1] or {0.3, 0.25, 0.3}
    self.edge:SetColorTexture(c[1], c[2], c[3], 1)
  end
  return f
end
local function qhex(q) local c = QCOL[q or 1] or QCOL[1]; return string.format("|cff%02x%02x%02x", c[1] * 255, c[2] * 255, c[3] * 255) end
local function statLine(it, n)
  local out = {}
  for _, k in ipairs(NS.LABORDER) do
    local v = it.st[k]
    if v and v ~= 0 then
      table.insert(out, (k == "df" and GOLD or "|cffd8d0d6") .. "+" .. (NS.PCT[k] and NS.f1(v) .. "%" or tostring(math.floor(v + 0.5))) .. " " .. NS.LAB[k] .. "|r")
      if #out >= (n or 4) then break end
    end
  end
  return table.concat(out, "  ")
end

-- a scrolling list with a slim thumb, driven by the mouse wheel
local function scroller(parent, w, h)
  local sf = CreateFrame("ScrollFrame", nil, parent)
  sf:SetSize(w, h)
  local child = CreateFrame("Frame", nil, sf)
  child:SetSize(w - 10, 1)
  sf:SetScrollChild(child)
  local thumb = tex(sf, "OVERLAY", C.line, 0.55)
  thumb:SetWidth(3)
  local function update()
    local ch, vh = child:GetHeight() or 1, sf:GetHeight() or h
    if ch <= vh + 1 then thumb:Hide() return end
    thumb:Show()
    local th = math.max(24, vh * vh / ch)
    thumb:SetHeight(th)
    thumb:ClearAllPoints()
    thumb:SetPoint("TOPRIGHT", sf, "TOPRIGHT", -1, -((sf:GetVerticalScroll() or 0) / (ch - vh)) * (vh - th))
  end
  sf:EnableMouseWheel(true)
  sf:SetScript("OnMouseWheel", function(self, delta)
    local max = math.max(0, (child:GetHeight() or 0) - (self:GetHeight() or 0))
    self:SetVerticalScroll(math.max(0, math.min(max, (self:GetVerticalScroll() or 0) - delta * 48)))
    update()
  end)
  function sf:SetContentHeight(v) child:SetHeight(math.max(1, v)); local max = math.max(0, v - h); if (self:GetVerticalScroll() or 0) > max then self:SetVerticalScroll(max) end; update() end
  function sf:Top() self:SetVerticalScroll(0); update() end
  sf.child = child
  return sf, child
end

local function showItemTip(owner, id, inv)
  GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
  if inv then GameTooltip:SetInventoryItem("player", inv) elseif id then GameTooltip:SetHyperlink("item:" .. id) end
  GameTooltip:Show()
end
local function hideTip() GameTooltip:Hide() end

-- ---------------------------------------------------------------- the window
local W, H = 1060, 650
local HEAD, SBW = 72, 196
local MX, MY = SBW + 16, -(HEAD + 14)
local MW, MH = W - MX - 16, H - HEAD - 14 - 16
local win = CreateFrame("Frame", "BulwarkWindow", UIParent)
win:SetSize(W, H)
win:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
win:SetFrameStrata("HIGH")
win:SetToplevel(true)
win:SetClampedToScreen(true)
win:SetMovable(true)
win:EnableMouse(true)
win:Hide()
table.insert(UISpecialFrames, "BulwarkWindow")
local shadow = tex(win, "BACKGROUND", {0, 0, 0}, 0.55)
shadow:SetPoint("TOPLEFT", -4, 4); shadow:SetPoint("BOTTOMRIGHT", 4, -4)
local winbg = tex(win, "BACKGROUND", C.bg)
winbg:SetAllPoints()
border(win, C.line, 0.55, "OVERLAY")

-- header
local head = CreateFrame("Frame", nil, win)
head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT")
head:SetHeight(HEAD)
local hbg = tex(head, "BACKGROUND", C.head)
hbg:SetAllPoints()
if hbg.SetGradient and CreateColor then
  pcall(hbg.SetGradient, hbg, "HORIZONTAL", CreateColor(T0[1] * 2, T0[2] * 2, T0[3] * 2, 1), CreateColor(T0[1] * 0.55, T0[2] * 0.55, T0[3] * 0.55, 1))
end
local hline = tex(head, "ARTWORK", C.line, 0.7)
hline:SetPoint("BOTTOMLEFT"); hline:SetPoint("BOTTOMRIGHT"); hline:SetHeight(1)
head:EnableMouse(true)
head:RegisterForDrag("LeftButton")
head:SetScript("OnDragStart", function() win:StartMoving() end)
head:SetScript("OnDragStop", function()
  win:StopMovingOrSizing()
  local p, _, rp, x, y = win:GetPoint()
  NS.DB().cfg.winpos = {p, rp, x, y}
end)
local crest = itemIcon(head, 48)
crest:SetPoint("LEFT", 16, 0)
crest:SetItem("Interface\\Icons\\INV_Shield_06", 5)
local title = text(head, 30, C.text, "", TITLEFONT)
title:SetPoint("TOPLEFT", crest, "TOPRIGHT", 14, 2)
title:SetText("Leon's Academy")
local sub = text(head, 11, C.mute)
sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 1, -2)
sub:SetText("BULWARK  ·  PROTECTION PALADIN THEORYCRAFTING")
local close = CreateFrame("Button", nil, head)
close:SetSize(28, 28)
close:SetPoint("TOPRIGHT", -10, -10)
close.bg = tex(close, "BACKGROUND", C.card2); close.bg:SetAllPoints()
border(close, C.line, 0.45)
close.t = text(close, 14, C.mute)
close.t:SetPoint("CENTER", 0, 1)
close.t:SetText("x")
close:SetScript("OnEnter", function(self) self.t:SetTextColor(1, 1, 1) end)
close:SetScript("OnLeave", function(self) self.t:SetTextColor(C.mute[1], C.mute[2], C.mute[3]) end)
close:SetScript("OnClick", function() win:Hide() end)
local hwho = text(head, 13, C.line)
hwho:SetPoint("RIGHT", close, "LEFT", -16, 7)
hwho:SetJustifyH("RIGHT")
local hwho2 = text(head, 10, C.mute)
hwho2:SetPoint("TOPRIGHT", hwho, "BOTTOMRIGHT", 0, -3)
hwho2:SetJustifyH("RIGHT")

-- sidebar
local side = CreateFrame("Frame", nil, win)
side:SetPoint("TOPLEFT", 0, -HEAD)
side:SetPoint("BOTTOMLEFT")
side:SetWidth(SBW)
local sbg = tex(side, "BACKGROUND", C.head2)
sbg:SetAllPoints()
local sline = tex(side, "ARTWORK", C.line, 0.25)
sline:SetPoint("TOPRIGHT"); sline:SetPoint("BOTTOMRIGHT"); sline:SetWidth(1)

local pages, navs = {}, {}
local current
local function showPage(key)
  current = key
  for k, p in pairs(pages) do p:SetShown(k == key) end
  for k, b in pairs(navs) do
    local on = k == key
    b.mark:SetShown(on); b.sel:SetShown(on)
    local c = on and C.gold or C.text
    b.t:SetTextColor(c[1], c[2], c[3])
  end
  NS.DB().cfg.tab = key
  if pages[key] and pages[key].Refresh then pages[key]:Refresh() end
end
local ny = -14
local function navHeader(s)
  local l = label(side, s)
  l:SetPoint("TOPLEFT", 18, ny - 4)
  ny = ny - 24
end
local function addPage(key, name, icon)
  local b = CreateFrame("Button", nil, side)
  b:SetSize(SBW - 1, 34)
  b:SetPoint("TOPLEFT", 0, ny)
  ny = ny - 36
  b.sel = tex(b, "BACKGROUND", C.line, 0.12); b.sel:SetAllPoints(); b.sel:Hide()
  b.mark = tex(b, "ARTWORK", C.line); b.mark:SetPoint("TOPLEFT"); b.mark:SetPoint("BOTTOMLEFT"); b.mark:SetWidth(3); b.mark:Hide()
  local hl = tex(b, "HIGHLIGHT", {1, 1, 1}, 0.05); hl:SetAllPoints()
  b.icon = itemIcon(b, 24)
  b.icon:SetPoint("LEFT", 16, 0)
  b.icon:SetItem(icon, 0)
  b.icon:EnableMouse(false)
  b.t = text(b, 13, C.text)
  b.t:SetPoint("LEFT", b.icon, "RIGHT", 10, 0)
  b.t:SetText(name)
  b:SetScript("OnClick", function() showPage(key) end)
  navs[key] = b
  local p = CreateFrame("Frame", nil, win)
  p:SetPoint("TOPLEFT", MX, MY)
  p:SetSize(MW, MH)
  p:Hide()
  pages[key] = p
  return p
end

-- sidebar summary: Defense now and with your plan
local sum = card(side, SBW - 24, 176, C.card)
sum:SetPoint("BOTTOMLEFT", 12, 14)
local sumRows = {}
for i, s in ipairs({"Wearing", "Your plan"}) do
  local y = -12 - (i - 1) * 76
  local l = label(sum, s); l:SetPoint("TOPLEFT", 12, y)
  local v = text(sum, 24, C.text, "OUTLINE"); v:SetPoint("TOPLEFT", 10, y - 14)
  local cap = text(sum, 11, C.mute); cap:SetPoint("BOTTOMLEFT", v, "BOTTOMRIGHT", 4, 3)
  local b = bar(sum, SBW - 48, 5); b:SetPoint("TOPLEFT", 12, y - 46)
  local vd = text(sum, 10, C.mute); vd:SetPoint("TOPLEFT", 12, y - 56)
  sumRows[i] = {v = v, cap = cap, b = b, vd = vd}
end

-- ---------------------------------------------------------------- stats: what you wear, and your plan projected from it
local function projected(live, m)
  if m ~= "plan" then return live end
  local eq = NS.equippedKeys()
  local a, b = NS.itemTotals(eq), NS.itemTotals(NS.DB().plan)
  local function d(k) return (b[k] or 0) - (a[k] or 0) end
  local t = {}
  for k, v in pairs(live) do t[k] = v end
  local dd = d("df")
  t.def = live.def + dd
  t.crit = math.max(0, 5 - (t.def - 5 * NS.DB().cfg.boss) * 0.04)
  t.miss = math.max(0, live.miss + dd * 0.04)
  t.dodge = math.max(0, live.dodge + dd * 0.04 + d("dg"))
  t.parry = math.max(0, live.parry + dd * 0.04 + d("pa"))
  t.block = live.block > 0 and math.max(0, live.block + dd * 0.04 + d("bl")) or 0
  t.avoid = t.miss + t.dodge + t.parry + t.block
  t.hit = live.hit + d("hi")
  t.ex = b.ex or 0
  t.hp = live.hp + d("st") * 10 + d("hp")
  t.armor = live.armor + d("ar") + d("ba")
  local L = NS.DB().cfg.boss
  t.dr = NS.Live.armorDR(t.armor, L)
  t.ehp = math.floor(t.hp / (1 - t.dr / 100))
  t.holy = live.holy + d("sp") + d("hd")
  return t
end
local function swingOf(t)
  local s = {miss = t.miss, dodge = t.dodge, parry = t.parry, block = t.block, crit = t.crit}
  local used = t.avoid + t.crit
  s.crush = (NS.DB().cfg.boss >= 63) and math.max(0, math.min(15, 100 - used)) or 0
  s.hit = math.max(0, 100 - used - s.crush)
  return s
end
local function verdict(t)
  local short = t.target - t.def
  if short > 0 then return string.format("%s%d short|r  ·  crit %s%%", RED, short, NS.f1(t.crit)) end
  return GOLD .. "Crit immune|r" .. (short < 0 and string.format("  ·  %d spare", -short) or "")
end
local function num(n) n = math.floor((n or 0) + 0.5); return BreakUpLargeNumbers and BreakUpLargeNumbers(n) or tostring(n) end

-- ---------------------------------------------------------------- Character
navHeader("Planner")
local P1 = addPage("char", "Character", "Interface\\Icons\\INV_Helmet_03")
local mode = "wear"
local sel = "head"

local doll = card(P1, 452, MH, C.card)
doll:SetPoint("TOPLEFT")
local who = text(doll, 16, C.line, "", TITLEFONT)
who:SetPoint("TOPLEFT", 16, -12)
local who2 = text(doll, 11, C.mute)
who2:SetPoint("TOPLEFT", who, "BOTTOMLEFT", 0, -3)
local bPlan = button(doll, "Plan", 62, 22)
bPlan:SetPoint("TOPRIGHT", -14, -14)
local bWear = button(doll, "Wearing", 72, 22)
bWear:SetPoint("RIGHT", bPlan, "LEFT", -1, 0)

-- model stage
local stage = CreateFrame("Frame", nil, doll)
stage:SetPoint("TOPLEFT", 66, -60)
stage:SetSize(320, 382)
local stbg = tex(stage, "BACKGROUND", {0.03, 0.015, 0.03}, 0.9)
stbg:SetAllPoints()
if stbg.SetGradient and CreateColor then
  pcall(stbg.SetGradient, stbg, "VERTICAL", CreateColor(T0[1] * 1.6, T0[2] * 1.6, T0[3] * 1.6, 0.9), CreateColor(T0[1] * 0.25, T0[2] * 0.25, T0[3] * 0.25, 0.9))
end
border(stage, C.line, 0.12)
local okModel, model = pcall(CreateFrame, "DressUpModel", nil, stage)
if not okModel or not model then okModel, model = pcall(CreateFrame, "PlayerModel", nil, stage) end
if not okModel then model = nil end
local modelSig
local function updateModel(force)
  if not model then return end
  local DB = NS.DB()
  local sig = mode
  if mode == "plan" then for _, s in ipairs(NS.SLOTS) do sig = sig .. (DB.plan[s.k] or "-") end
  else for _, s in ipairs(NS.SLOTS) do sig = sig .. (GetInventoryItemLink("player", s.inv) or "-") end end
  if sig == modelSig and not force then return end
  modelSig = sig
  pcall(function()
    model:SetUnit("player")
    if mode == "plan" and model.Undress and model.TryOn then
      model:Undress()
      for _, inv in ipairs({4, 19}) do local l = GetInventoryItemLink("player", inv); if l then model:TryOn(l) end end
      for _, s in ipairs(NS.SLOTS) do
        local key = DB.plan[s.k]
        if key and I[key] then model:TryOn("item:" .. I[key].id) end
      end
    end
  end)
end
if model then
  model:SetAllPoints()
  model:EnableMouse(true)
  model:SetScript("OnMouseDown", function(self) self.dragX = GetCursorPosition() end)
  model:SetScript("OnMouseUp", function(self) self.dragX = nil end)
  model:SetScript("OnUpdate", function(self)
    if self.dragX then
      local x = GetCursorPosition()
      pcall(self.SetFacing, self, (self:GetFacing() or 0) + (x - self.dragX) * 0.012)
      self.dragX = x
    end
  end)
  model:SetScript("OnShow", function() updateModel(true) end)
end
local hint = text(stage, 10, C.mute)
hint:SetPoint("BOTTOM", 0, 8)
hint:SetText("drag to turn")

-- slots, laid out like the character sheet
local SLOTTEX = {head = "HeadSlot", neck = "NeckSlot", shoulder = "ShoulderSlot", back = "BackSlot", chest = "ChestSlot",
  shirt = "ShirtSlot", tabard = "TabardSlot", wrist = "WristSlot", hands = "HandsSlot", waist = "WaistSlot", legs = "LegsSlot",
  feet = "FeetSlot", finger1 = "Finger0Slot", finger2 = "Finger1Slot", trinket1 = "Trinket0Slot", trinket2 = "Trinket1Slot",
  mh = "MainHandSlot", oh = "SecondaryHandSlot", relic = "RangedSlot"}
local EXTRA = {shirt = {k = "shirt", inv = 4, n = "Shirt"}, tabard = {k = "tabard", inv = 19, n = "Tabard"}}
local function emptyTex(k)
  local ok, _, t = pcall(GetInventorySlotInfo, SLOTTEX[k])
  return ok and t or 134400
end
local slotBtns = {}
local SZ, STEP = 40, 48
local function slotButton(k, x, y)
  local s = NS.SLOTBYKEY[k] or EXTRA[k]
  local b = CreateFrame("Button", nil, doll)
  b:SetSize(SZ, SZ)
  b:SetPoint("TOPLEFT", x, y)
  b.glow = tex(b, "BACKGROUND", C.line)
  b.glow:SetPoint("TOPLEFT", -3, 3); b.glow:SetPoint("BOTTOMRIGHT", 3, -3)
  b.glow:Hide()
  b.icon = itemIcon(b, SZ)
  b.icon:SetAllPoints()
  b.icon:EnableMouse(false)
  b.dot = tex(b, "OVERLAY", C.green)
  b.dot:SetSize(8, 8); b.dot:SetPoint("BOTTOMRIGHT", -2, 2)
  local hl = tex(b, "HIGHLIGHT", {1, 1, 1}, 0.15); hl:SetAllPoints()
  b.k, b.inv, b.s, b.extra = k, s.inv, s, EXTRA[k] and true
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if mode == "wear" or self.extra then
      if not GameTooltip:SetInventoryItem("player", self.inv) then GameTooltip:SetText(self.s.n) end
    elseif self.id then GameTooltip:SetHyperlink("item:" .. self.id)
    else GameTooltip:SetText(self.s.n .. ": nothing planned") end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", hideTip)
  b:SetScript("OnClick", function(self)
    if self.extra then return end
    sel = self.k
    P1:Refresh()
  end)
  slotBtns[k] = b
  return b
end
for i, k in ipairs({"head", "neck", "shoulder", "back", "chest", "shirt", "tabard", "wrist"}) do slotButton(k, 16, -60 - (i - 1) * STEP) end
for i, k in ipairs({"hands", "waist", "legs", "feet", "finger1", "finger2", "trinket1", "trinket2"}) do slotButton(k, 452 - 16 - SZ, -60 - (i - 1) * STEP) end
for i, k in ipairs({"mh", "oh", "relic"}) do slotButton(k, 226 - 70 + (i - 1) * (SZ + 10), -452) end
local bEquip = button(doll, "Equip plan", 92, 22, true)
bEquip:SetPoint("TOPRIGHT", -14, -461)
bEquip:SetScript("OnClick", function() NS.equipPlan() end)

-- stat strip
local strip = CreateFrame("Frame", nil, doll)
strip:SetPoint("BOTTOMLEFT", 14, 10)
strip:SetSize(424, 40)
local sbg2 = tex(strip, "BACKGROUND", {1, 1, 1}, 0.04); sbg2:SetAllPoints()
border(strip, C.line, 0.15)
local cells = {}
for i, n in ipairs({"Defense", "Dodge", "Parry", "Block", "Health"}) do
  local x = (i - 1) * (424 / 5)
  local v = text(strip, 14, C.text); v:SetPoint("TOP", strip, "TOPLEFT", x + 424 / 10, -5); v:SetJustifyH("CENTER")
  local l = text(strip, 9, C.mute); l:SetPoint("TOP", v, "BOTTOM", 0, -2); l:SetText(string.upper(n)); l:SetJustifyH("CENTER")
  cells[i] = v
end

-- suggestions for the selected slot
-- goals come from the shared goal list (tools/goals.json, in Data.lua); Avoidance is the addon's extra
local GD = D.goals or {}
local GOALS = {}
for _, k in ipairs(D.goalOrder or {}) do if GD[k] then table.insert(GOALS, {k, GD[k].short or GD[k].name}) end end
table.insert(GOALS, 5, {"avoid", "Avoid"})
local GOALOK = {}
for _, g in ipairs(GOALS) do GOALOK[g[1]] = true end
local OLDGOAL = {def = "ehp", hp = "ehp", holy = "threat", spell = "threat"}
local function gscore(it, g)
  local s = it and it.st or {}
  if g == "avoid" then
    local v = 0.16 * (s.df or 0) + (s.dg or 0) + (s.pa or 0) + (s.bl or 0) + (s.ag or 0) / 20
    return math.floor(v * 100 + 0.5) / 100, "% avoid"
  end
  local G = GD[g]
  if not G then return 0, "" end
  local v = (G.hit or 0) * (s.hi or 0) + (s.df or 0) * (G.keepDef and 1 or (G.defAfter or 0))
  for k, w in pairs(G.w or {}) do v = v + w * (s[k] or 0) end
  return math.floor(v + 0.5), "pts"
end
local TOP = {}
for key, it in pairs(I) do
  if it.r then
    for g, n in pairs(it.r) do
      TOP[g] = TOP[g] or {}
      TOP[g][it.s] = TOP[g][it.s] or {}
      table.insert(TOP[g][it.s], {n = n, key = key})
    end
  end
end
for _, bySlot in pairs(TOP) do for _, l in pairs(bySlot) do table.sort(l, function(a, b) return a.n < b.n end) end end

local RX = 452 + 14
local RW = MW - RX
local right = card(P1, RW, MH, C.card)
right:SetPoint("TOPLEFT", RX, 0)
local goalBtns = {}
local gw = (RW - 28 - 4) / 5
for i, g in ipairs(GOALS) do
  local row, col = math.floor((i - 1) / 5), (i - 1) % 5
  local b = button(right, g[2], gw, 22)
  b:SetPoint("TOPLEFT", 14 + col * (gw + 1), -12 - row * 24)
  b:SetScript("OnClick", function() NS.DB().cfg.goal = g[1]; P1:Refresh() end)
  b:SetScript("OnEnter", function(self)
    local G = GD[g[1]]
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(G and G.name or "Avoidance")
    GameTooltip:AddLine(G and G.desc or "Miss, dodge, parry and block against a boss: Defense, dodge, parry, block and Agility.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", hideTip)
  goalBtns[g[1]] = b
end
local rSlot = text(right, 20, C.text, "", TITLEFONT)
rSlot:SetPoint("TOPLEFT", 14, -70)
local rLines = {}
for i, l in ipairs({"Wearing", "Plan"}) do
  local y = -98 - (i - 1) * 22
  local lab = text(right, 10, C.mute); lab:SetPoint("TOPLEFT", 14, y - 3); lab:SetText(string.upper(l)); lab:SetWidth(60)
  local ic = right:CreateTexture(nil, "ARTWORK"); ic:SetSize(18, 18); ic:SetPoint("TOPLEFT", 74, y); ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local t = text(right, 12, C.text); t:SetPoint("LEFT", ic, "RIGHT", 6, 0); t:SetPoint("RIGHT", right, "RIGHT", -14, 0)
  rLines[i] = {ic = ic, t = t}
end
local rTopL = label(right, "Top picks")
rTopL:SetPoint("TOPLEFT", 14, -152)
local rList = scroller(right, RW - 16, MH - 174)
rList:SetPoint("TOPLEFT", 8, -168)
local rows = {}
local function row(i)
  local r = rows[i]
  if r then r:Show() return r end
  r = CreateFrame("Button", nil, rList.child)
  r:SetSize(RW - 26, 46)
  r.bg = tex(r, "BACKGROUND", C.card2, 0.55); r.bg:SetAllPoints()
  r.mark = tex(r, "ARTWORK", C.line); r.mark:SetPoint("TOPLEFT"); r.mark:SetPoint("BOTTOMLEFT"); r.mark:SetWidth(3)
  local hl = tex(r, "HIGHLIGHT", {1, 1, 1}, 0.06); hl:SetAllPoints()
  r.icon = itemIcon(r, 34)
  r.icon:SetPoint("LEFT", 8, 0)
  r.icon:EnableMouse(false)
  r.name = text(r, 12, C.text)
  r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 8, -2)
  r.name:SetPoint("RIGHT", -96, 0)
  r.src = text(r, 10, C.mute)
  r.src:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 8, 2)
  r.src:SetPoint("RIGHT", -96, 0)
  r.delta = text(r, 12, C.green)
  r.delta:SetPoint("RIGHT", -52, 0)
  r.delta:SetJustifyH("RIGHT")
  r.farm = button(r, "Farm", 38, 18)
  r.farm.t:SetFont(FONT, 10, "")
  r.farm:SetPoint("RIGHT", -8, 0)
  r:SetScript("OnEnter", function(self) if self.id then showItemTip(self, self.id) end end)
  r:SetScript("OnLeave", hideTip)
  rows[i] = r
  return r
end

local function drawSlots()
  local DB = NS.DB()
  local eq = NS.equippedKeys()
  for k, b in pairs(slotBtns) do
    b.glow:SetShown(k == sel)
    b.id = nil
    if mode == "wear" or b.extra then
      local l = GetInventoryItemLink("player", b.inv)
      if l then
        b.icon:SetItem(GetInventoryItemTexture("player", b.inv), GetInventoryItemQuality and GetInventoryItemQuality("player", b.inv) or 1)
      else
        b.icon:SetItem(emptyTex(k)); b.icon.icon:SetAlpha(0.5)
      end
      b.icon.icon:SetDesaturated(b.extra and mode == "plan")
      local pk = DB.plan[k]
      b.dot:SetShown(not b.extra and pk ~= nil and eq[k] ~= pk)
      b.dot:SetColorTexture(C.gold[1], C.gold[2], C.gold[3], 1)
    else
      local key = DB.plan[k]
      local it = key and I[key]
      if it then
        b.icon:SetItem(iconOf(it.id), it.q)
        b.id = it.id
        b.dot:Show()
        local c = (eq[k] == key or DB.owned[key]) and C.green or C.gold
        b.dot:SetColorTexture(c[1], c[2], c[3], 1)
      else
        b.icon:SetItem(emptyTex(k)); b.icon.icon:SetAlpha(0.5)
        b.dot:Hide()
      end
    end
  end
end

local function drawRight()
  local DB = NS.DB()
  local goal = GOALOK[DB.cfg.goal] and DB.cfg.goal or OLDGOAL[DB.cfg.goal or ""] or "ehp"
  for g, b in pairs(goalBtns) do b:SetOn(g == goal) end
  local s = NS.SLOTBYKEY[sel]
  rSlot:SetText(s.n)
  local eq = NS.equippedKeys()
  local wl = GetInventoryItemLink("player", s.inv)
  rLines[1].ic:SetTexture(wl and GetInventoryItemTexture("player", s.inv) or emptyTex(sel))
  rLines[1].t:SetText(wl or (GREY .. "nothing|r"))
  local pk = DB.plan[sel]
  local pit = pk and I[pk]
  rLines[2].ic:SetTexture(pit and iconOf(pit.id) or emptyTex(sel))
  rLines[2].t:SetText(pit and (qhex(pit.q) .. pit.n .. "|r") or (GREY .. "nothing planned|r"))
  local list = (TOP[goal] and TOP[goal][NS.slotType(sel)]) or {}
  local base = gscore(pit, goal)
  local y = 0
  for i, e in ipairs(list) do
    local it = I[e.key]
    local r = row(i)
    r:SetPoint("TOPLEFT", 0, -y)
    r.id = it.id
    r.icon:SetItem(iconOf(it.id), it.q)
    r.name:SetText(GREY .. "#" .. e.n .. "|r  " .. qhex(it.q) .. it.n .. "|r")
    local state = eq[sel] == e.key and (GREEN .. "Wearing  ·  |r") or DB.owned[e.key] and (GREEN .. "Collected  ·  |r") or ""
    r.src:SetText(state .. it.src)
    local v, unit = gscore(it, goal)
    local d = v - base
    if pk == e.key then r.delta:SetText(PINK .. "planned|r")
    elseif not pit then r.delta:SetText(goal == "avoid" and string.format("%s%.2f%%|r", GOLD, v) or string.format("%s%d %s|r", GOLD, v, unit))
    else
      local fmt = goal == "avoid" and "%s%s%.2f%s|r" or "%s%s%d %s|r"
      r.delta:SetText(string.format(fmt, d > 0 and GREEN or d < 0 and RED or GREY, d > 0 and "+" or "", d, goal == "avoid" and "%" or unit))
    end
    r.mark:SetShown(pk == e.key)
    r.farm:SetOn(DB.stars[e.key] and true or false)
    r.farm:SetScript("OnClick", function() DB.stars[e.key] = (not DB.stars[e.key]) and true or nil; NS.refreshAll() end)
    r:SetScript("OnClick", function()
      DB.plan[sel] = e.key
      NS.say(string.format("planned %s for %s.", it.n, s.n))
      NS.refreshAll()
    end)
    y = y + 50
  end
  for i = #list + 1, #rows do rows[i]:Hide() end
  rList:SetContentHeight(y)
end

function P1:Refresh()
  bWear:SetOn(mode == "wear"); bPlan:SetOn(mode == "plan")
  local name = UnitName("player") or "?"
  who:SetText(name)
  who2:SetText(string.format("Level %d %s  ·  %s", UnitLevel("player") or 60, UnitClass("player") or "Paladin", mode == "plan" and "showing your plan" or "showing what you wear"))
  drawSlots()
  drawRight()
  local t = projected(NS.liveStats(), mode)
  cells[1]:SetText((t.def >= t.target and GOLD or "|cffffffff") .. t.def .. "|r")
  cells[2]:SetText(NS.f1(t.dodge) .. "%")
  cells[3]:SetText(NS.f1(t.parry) .. "%")
  cells[4]:SetText(NS.f1(t.block) .. "%")
  cells[5]:SetText(num(t.hp))
  updateModel()
end
bWear:SetScript("OnClick", function() mode = "wear"; P1:Refresh() end)
bPlan:SetScript("OnClick", function() mode = "plan"; P1:Refresh() end)

-- ---------------------------------------------------------------- Defense: what you wear vs your plan
local P2 = addPage("defense", "Defense", "Interface\\Icons\\Spell_Holy_DevotionAura")
local function statPanel(x, ttl)
  local CWD = (MW - 14) / 2
  local SWD = CWD - 32
  local c = card(P2, CWD, MH)
  c:SetPoint("TOPLEFT", x, 0)
  local o = {}
  local t0 = text(c, 18, C.text, "", TITLEFONT); t0:SetPoint("TOPLEFT", 16, -12); t0:SetText(ttl)
  o.def = text(c, 38, C.text, "OUTLINE"); o.def:SetPoint("TOPLEFT", 14, -40)
  o.cap = text(c, 15, C.mute); o.cap:SetPoint("BOTTOMLEFT", o.def, "BOTTOMRIGHT", 6, 6)
  o.vd = text(c, 12, C.gold); o.vd:SetPoint("TOPLEFT", o.def, "BOTTOMLEFT", 2, -4)
  o.bar = bar(c, SWD, 10); o.bar:SetPoint("TOPLEFT", 16, -114)
  o.mark = tex(o.bar, "OVERLAY", C.gold); o.mark:SetSize(2, 18)
  local a = text(c, 9, C.mute); a:SetPoint("TOPLEFT", o.bar, "BOTTOMLEFT", 0, -4); a:SetText("300")
  local b = text(c, 9, C.mute); b:SetPoint("TOPRIGHT", o.bar, "BOTTOMRIGHT", 0, -4); b:SetText("470")
  o.markT = text(c, 9, C.gold)
  o.swL = label(c, "Boss swing table"); o.swL:SetPoint("TOPLEFT", 16, -150)
  o.sw = CreateFrame("Frame", nil, c); o.sw:SetSize(SWD, 14); o.sw:SetPoint("TOPLEFT", 16, -166)
  o.swT, o.leg = {}, {}
  for i, s in ipairs(SWING) do
    o.swT[i] = tex(o.sw, "ARTWORK", s[3])
    local lg = CreateFrame("Frame", nil, c)
    lg:SetSize(SWD / 2, 14)
    lg:SetPoint("TOPLEFT", 16 + ((i - 1) % 2) * (SWD / 2), -190 - math.floor((i - 1) / 2) * 17)
    local dot = tex(lg, "ARTWORK", s[3]); dot:SetSize(8, 8); dot:SetPoint("LEFT")
    lg.t = text(lg, 11, C.text); lg.t:SetPoint("LEFT", 13, 0)
    o.leg[i] = lg
  end
  local cl = label(c, "Caps"); cl:SetPoint("TOPLEFT", 16, -268)
  o.caps = {}
  for i, n in ipairs({"Hit", "Expertise", "Uncrushable"}) do
    local y = -286 - (i - 1) * 32
    local l = text(c, 12, C.text); l:SetPoint("TOPLEFT", 16, y); l:SetText(n)
    local v = text(c, 12, C.text); v:SetPoint("TOPRIGHT", -16, y); v:SetJustifyH("RIGHT")
    local bb = bar(c, SWD, 4); bb:SetPoint("TOPLEFT", 16, y - 18)
    o.caps[i] = {v = v, b = bb}
  end
  local tl = label(c, "Totals"); tl:SetPoint("TOPLEFT", 16, -390)
  o.tot = {}
  for i, n in ipairs({"Health", "Physical EHP", "Armor", "Avoidance (miss, dodge, parry)"}) do
    local tx, ty = 16 + ((i - 1) % 2) * (SWD / 2), -408 - math.floor((i - 1) / 2) * 44
    local v = text(c, 18, C.text); v:SetPoint("TOPLEFT", tx, ty)
    local l = text(c, 10, C.mute); l:SetPoint("TOPLEFT", tx, ty - 22); l:SetText(n)
    o.tot[i] = v
  end
  o.foot = text(c, 10, C.mute); o.foot:SetPoint("BOTTOMLEFT", 16, 12); o.foot:SetPoint("RIGHT", -16, 0)
  function o:Draw(t, foot)
    local short = t.target - t.def
    self.def:SetText(tostring(t.def)); self.def:SetTextColor(unpack(short > 0 and C.text or C.gold))
    self.cap:SetText("/ " .. t.target .. " Defense")
    self.vd:SetText(verdict(t))
    self.bar:Set((t.def - 300) / 170, short > 0 and C.line or C.gold)
    self.mark:ClearAllPoints(); self.mark:SetPoint("CENTER", self.bar, "LEFT", SWD * (t.target - 300) / 170, 0)
    self.markT:ClearAllPoints(); self.markT:SetPoint("TOP", self.mark, "BOTTOM", 0, -1); self.markT:SetText(t.target)
    self.swL:SetText(string.upper("Boss swing table · level " .. NS.DB().cfg.boss))
    local sw, x = swingOf(t), 0
    for i, s in ipairs(SWING) do
      local v = sw[s[1]] or 0
      local w = SWD * v / 100
      self.swT[i]:ClearAllPoints()
      if w >= 0.5 then self.swT[i]:Show(); self.swT[i]:SetPoint("TOPLEFT", self.sw, "TOPLEFT", x, 0); self.swT[i]:SetSize(w, 14) else self.swT[i]:Hide() end
      x = x + w
      self.leg[i].t:SetText(string.format("%s  |cffffffff%s%%|r", s[2], NS.f1(v)))
    end
    local cv = {{t.hit, t.hitCap}, {t.ex, 6.5}, {t.avoid, 102.4}}
    for i, cc in ipairs(self.caps) do
      local v, cap = cv[i][1], cv[i][2]
      cc.v:SetText(string.format("%s%s|r / %s%%", v >= cap and GOLD or "|cffffffff", NS.f1(v), NS.f1(cap)))
      cc.b:Set(v / cap, v >= cap and C.gold or C.line)
    end
    self.tot[1]:SetText(num(t.hp)); self.tot[2]:SetText(num(t.ehp))
    self.tot[3]:SetText(string.format("%s |cff9a8a96%s%%|r", num(t.armor), NS.f1(t.dr)))
    self.tot[4]:SetText(NS.f1(t.miss + t.dodge + t.parry) .. "%")
    self.foot:SetText(foot)
  end
  return o
end
local spWear = statPanel(0, "What you wear")
local spPlan = statPanel((MW - 14) / 2 + 14, "Your plan")
function P2:Refresh()
  local live = NS.liveStats()
  spWear:Draw(live, "Live from your character sheet.")
  spPlan:Draw(projected(live, "plan"), "Your sheet with the plan's items swapped in.")
end

-- ---------------------------------------------------------------- Best runs
local P3 = addPage("runs", "Best runs", "Interface\\Icons\\INV_Misc_Map_01")
local hero = card(P3, MW, 96, C.card2)
hero:SetPoint("TOPLEFT")
local heroGlow = tex(hero, "ARTWORK", C.gold, 0.9)
heroGlow:SetPoint("TOPLEFT"); heroGlow:SetPoint("BOTTOMLEFT"); heroGlow:SetWidth(3)
local heroL = label(hero, "Best run right now")
heroL:SetPoint("TOPLEFT", 18, -12)
local heroN = text(hero, 26, C.gold, "", TITLEFONT)
heroN:SetPoint("TOPLEFT", 18, -28)
local heroI = text(hero, 12, C.text)
heroI:SetPoint("TOPLEFT", 18, -66)
local heroB = button(hero, "Mark cleared", 116, 26, true)
heroB:SetPoint("RIGHT", -18, 0)
local heroIcons = {}
for i = 1, 6 do
  local ic = itemIcon(hero, 34)
  ic:SetPoint("RIGHT", heroB, "LEFT", -16 - (i - 1) * 38, 0)
  ic:EnableMouse(true)
  ic:SetScript("OnEnter", function(self) if self.id then showItemTip(self, self.id) end end)
  ic:SetScript("OnLeave", hideTip)
  heroIcons[i] = ic
end
local runList = scroller(P3, MW, MH - 108)
runList:SetPoint("TOPLEFT", 0, -108)
local gPool, iPool = {}, {}
local function gHead(i)
  local r = gPool[i]
  if r then r:Show() return r end
  r = CreateFrame("Button", nil, runList.child)
  r:SetSize(MW - 10, 30)
  r.bg = tex(r, "BACKGROUND", C.card2); r.bg:SetAllPoints()
  border(r, C.line, 0.2)
  local hl = tex(r, "HIGHLIGHT", {1, 1, 1}, 0.05); hl:SetAllPoints()
  r.n = text(r, 14, C.text); r.n:SetPoint("LEFT", 12, 0)
  r.info = text(r, 11, C.mute); r.info:SetPoint("LEFT", r.n, "RIGHT", 12, 0)
  r.state = text(r, 11, C.mute); r.state:SetPoint("RIGHT", -12, 0); r.state:SetJustifyH("RIGHT")
  r:SetScript("OnClick", function(self) if self.onClick then self.onClick() end end)
  gPool[i] = r
  return r
end
local function iRow(i)
  local r = iPool[i]
  if r then r:Show() return r end
  r = CreateFrame("Frame", nil, runList.child)
  r:SetSize(MW - 10, 24)
  r.icon = itemIcon(r, 20); r.icon:SetPoint("LEFT", 14, 0)
  r.icon:EnableMouse(true)
  r.icon:SetScript("OnEnter", function(self) if self.id then showItemTip(self, self.id) end end)
  r.icon:SetScript("OnLeave", hideTip)
  r.n = text(r, 12, C.text); r.n:SetPoint("LEFT", r.icon, "RIGHT", 8, 0); r.n:SetWidth(300)
  r.w = text(r, 11, C.mute); r.w:SetPoint("LEFT", 350, 0); r.w:SetWidth(340)
  r.p = text(r, 11, C.mute); r.p:SetPoint("RIGHT", -12, 0); r.p:SetJustifyH("RIGHT")
  iPool[i] = r
  return r
end
function P3:Refresh()
  local DB = NS.DB()
  local list = NS.farmGroups()
  local best
  for _, g in ipairs(list) do if g.inst and not g.cleared and g.need > 0 then best = g break end end
  if best then
    heroN:SetText(best.n)
    heroI:SetText(string.format("%d high priority  ·  about %s wanted drops per clear  ·  %d item%s still to get", best.high, NS.f1(best.exp), best.need, best.need == 1 and "" or "s"))
    heroB:Show()
    heroB:SetScript("OnClick", function() DB.cleared[best.n] = NS.now(); NS.refreshAll() end)
    table.sort(best.items, function(a, b) return NS.PRI[a.p][2] > NS.PRI[b.p][2] end)
    local n = 0
    for _, x in ipairs(best.items) do
      if not DB.owned[x.key] and n < 6 then n = n + 1; heroIcons[n]:Show(); heroIcons[n]:SetItem(iconOf(x.it.id), x.it.q); heroIcons[n].id = x.it.id end
    end
    for i = n + 1, 6 do heroIcons[i]:Hide() end
  else
    heroN:SetText("Nothing left to farm")
    heroI:SetText("Every dungeon item in your plan is collected, or every dungeon is cleared for today.")
    heroB:Hide()
    for i = 1, 6 do heroIcons[i]:Hide() end
  end
  local y, ng, ni = 0, 0, 0
  for _, g in ipairs(list) do
    if g.need > 0 or g.inst then
      ng = ng + 1
      local h = gHead(ng)
      h:SetPoint("TOPLEFT", 0, -y)
      h.n:SetText((g.cleared and GREY or (g == best and GOLD or "|cffffffff")) .. g.n .. "|r")
      if g.inst then
        h.info:SetText(g.need == 0 and "all collected" or string.format("%d high  ·  ~%s wanted drops a clear", g.high, NS.f1(g.exp)))
        h.state:SetText(g.cleared and (GREY .. "Cleared today  ·  click to undo|r") or (PINK .. "Click when cleared|r"))
        h.onClick = function() if g.cleared then DB.cleared[g.n] = nil else DB.cleared[g.n] = NS.now() end; NS.refreshAll() end
      else
        h.info:SetText(string.format("%d to get", g.need)); h.state:SetText(""); h.onClick = nil
      end
      y = y + 32
      table.sort(g.items, function(a, b) return NS.PRI[a.p][2] > NS.PRI[b.p][2] end)
      for _, x in ipairs(g.items) do
        if not DB.owned[x.key] then
          ni = ni + 1
          local r = iRow(ni)
          r:SetPoint("TOPLEFT", 0, -y)
          r.icon:SetItem(iconOf(x.it.id), x.it.q); r.icon.id = x.it.id
          r.n:SetText(qhex(x.it.q) .. x.it.n .. "|r")
          r.w:SetText((x.it.src:gsub("^" .. g.n:gsub("%p", "%%%0") .. " · ", "")))
          r.p:SetText(NS.PRI[x.p][3] .. NS.PRI[x.p][1] .. "|r")
          y = y + 24
        end
      end
      y = y + 10
    end
  end
  for i = ng + 1, #gPool do gPool[i]:Hide() end
  for i = ni + 1, #iPool do iPool[i]:Hide() end
  runList:SetContentHeight(y)
end

-- ---------------------------------------------------------------- Sync & settings
navHeader("Tools")
local P4 = addPage("sync", "Sync & settings", "Interface\\Icons\\INV_Misc_Note_01")
local CW = (MW - 28) / 3
local function section(x, ttl, note)
  local c = card(P4, CW, MH)
  c:SetPoint("TOPLEFT", x, 0)
  local t = text(c, 18, C.text, "", TITLEFONT); t:SetPoint("TOPLEFT", 16, -14); t:SetText(ttl)
  local n = text(c, 11, C.mute); n:SetPoint("TOPLEFT", 16, -42); n:SetWidth(CW - 32); n:SetWordWrap(true); n:SetText(note)
  return c
end
local c1 = section(0, "Web planner", "Bulwark on the web plans your gear with the full item list, sims and suggestions. Move plans and gear between it and the game here.")
local bImp = button(c1, "Import a plan from the web", CW - 32, 28, true)
bImp:SetPoint("TOPLEFT", 16, -110)
bImp:SetScript("OnClick", function() NS.openBox("import") end)
local i1 = text(c1, 10, C.mute); i1:SetPoint("TOPLEFT", bImp, "BOTTOMLEFT", 0, -6); i1:SetWidth(CW - 32); i1:SetWordWrap(true)
i1:SetText("On the web: Talents & setup, Addon sync, Copy for the addon. Then paste here.")
local bExp = button(c1, "Copy my gear for the web", CW - 32, 28)
bExp:SetPoint("TOPLEFT", 16, -196)
bExp:SetScript("OnClick", function() NS.openBox("export") end)
local i2 = text(c1, 10, C.mute); i2:SetPoint("TOPLEFT", bExp, "BOTTOMLEFT", 0, -6); i2:SetWidth(CW - 32); i2:SetWordWrap(true)
i2:SetText("Holds what you're wearing and every planned item you've collected.")

local c2 = section(CW + 14, "Gear", "Put your plan on, or make what you're wearing the new plan.")
local bEq = button(c2, "Equip my plan from my bags", CW - 32, 28, true)
bEq:SetPoint("TOPLEFT", 16, -110)
bEq:SetScript("OnClick", function() NS.equipPlan() end)
local bUse = button(c2, "Make what I wear my plan", CW - 32, 28)
bUse:SetPoint("TOPLEFT", 16, -150)
bUse:SetScript("OnClick", function()
  local eq, en = NS.equippedKeys()
  local DB = NS.DB()
  local n = 0
  for k, v in pairs(eq) do DB.plan[k] = v; n = n + 1 end
  for k, v in pairs(en) do DB.ench[k] = v end
  NS.say(string.format("your plan is now what you're wearing (%d slots).", n))
  NS.refreshAll()
end)
local gearNote = text(c2, 11, C.mute)
gearNote:SetPoint("TOPLEFT", 16, -200); gearNote:SetWidth(CW - 32); gearNote:SetWordWrap(true)

local c3 = section(2 * (CW + 14), "Settings", "How Bulwark works out your numbers, and what it shows.")
local function toggle(parent, y, txt, get, set)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(CW - 32, 22)
  b:SetPoint("TOPLEFT", 16, y)
  b.box = CreateFrame("Frame", nil, b)
  b.box:SetSize(16, 16); b.box:SetPoint("LEFT")
  local bg = tex(b.box, "BACKGROUND", C.card2); bg:SetAllPoints()
  border(b.box, C.line, 0.6)
  b.fill = tex(b.box, "ARTWORK", C.line); b.fill:SetPoint("TOPLEFT", 3, -3); b.fill:SetPoint("BOTTOMRIGHT", -3, 3)
  b.t = text(b, 12, C.text); b.t:SetPoint("LEFT", 24, 0); b.t:SetText(txt)
  b.Update = function() b.fill:SetShown(get() and true or false) end
  b:SetScript("OnClick", function() set(not get()); b.Update(); NS.refreshAll() end)
  return b
end
local function seg(parent, y, txt, opts, get, set)
  local l = text(parent, 12, C.text); l:SetPoint("TOPLEFT", 16, y - 4); l:SetText(txt)
  local bs = {}
  local x = 0
  for i = #opts, 1, -1 do
    local o = opts[i]
    local b = button(parent, o[2], 34, 22)
    b:SetPoint("TOPRIGHT", -16 - x, y)
    x = x + 35
    b.v = o[1]
    b:SetScript("OnClick", function() set(o[1]); for _, z in ipairs(bs) do z:SetOn(get() == z.v) end; NS.refreshAll() end)
    table.insert(bs, b)
  end
  return function() for _, z in ipairs(bs) do z:SetOn(get() == z.v) end end
end
local cfg = function() return NS.DB().cfg end
local upd = {
  seg(c3, -96, "Boss level", {{62, "62"}, {63, "63"}}, function() return cfg().boss end, function(v) cfg().boss = v end),
  seg(c3, -128, "Precision", {{0, "0"}, {1, "1"}, {2, "2"}, {3, "3"}}, function() return cfg().prec end, function(v) cfg().prec = v end),
}
local tg = {
  toggle(c3, -172, "Bulwark lines in item tooltips", function() return cfg().tips end, function(v) cfg().tips = v end),
  toggle(c3, -200, "Small Defense panel on screen", function() return cfg().panel end, function(v) cfg().panel = v; NS.refreshPanel() end),
  toggle(c3, -228, "Minimap button", function() return cfg().minimap ~= false end, function(v) cfg().minimap = v; NS.ui.minimap() end),
  toggle(c3, -256, "Compare items with what you wear", function() return cfg().cmp end, function(v) cfg().cmp = v end),
  toggle(c3, -284, "Stat sheet beside the character screen", function() return cfg().charSheet end, function(v) cfg().charSheet = v; if NS.ui.dock then NS.ui.dock() end end),
}
local thL = text(c3, 12, C.text); thL:SetPoint("TOPLEFT", 16, -326); thL:SetText("Theme")
local thPrev = button(c3, "<", 24, 22); thPrev:SetPoint("TOPLEFT", 16, -344)
local thName = text(c3, 12, C.line); thName:SetPoint("LEFT", thPrev, "RIGHT", 8, 0); thName:SetWidth(CW - 32 - 24 - 24 - 16); thName:SetJustifyH("CENTER")
local thNext = button(c3, ">", 24, 22); thNext:SetPoint("TOPRIGHT", -16, -344)
local thNote = text(c3, 10, C.mute); thNote:SetPoint("TOPLEFT", 16, -372); thNote:SetWidth(CW - 32); thNote:SetWordWrap(true)
local thReload = button(c3, "Reload to apply", 120, 22, true); thReload:SetPoint("TOPLEFT", 16, -394); thReload:Hide()
thReload:SetScript("OnClick", function() if ReloadUI then ReloadUI() end end)
local function themeIndex() local k = cfg().theme or "paladin"; for i, t in ipairs(NS.THEMES) do if t[1] == k then return i end end return 1 end
local function showTheme()
  local t = NS.THEMES[themeIndex()]
  thName:SetText(t[2])
  thName:SetTextColor(t[3][1], t[3][2], t[3][3])
  local changed = t[1] ~= TH[1]
  thNote:SetText(changed and "Applies after a reload." or "Class colours, or a theme from Forever's world.")
  thReload:SetShown(changed)
end
thPrev:SetScript("OnClick", function() local i = themeIndex() - 1; if i < 1 then i = #NS.THEMES end; cfg().theme = NS.THEMES[i][1]; showTheme() end)
thNext:SetScript("OnClick", function() local i = themeIndex() + 1; if i > #NS.THEMES then i = 1 end; cfg().theme = NS.THEMES[i][1]; showTheme() end)
local help = text(c3, 10, C.mute)
help:SetPoint("BOTTOMLEFT", 16, 14); help:SetWidth(CW - 32); help:SetWordWrap(true)
help:SetText("/blw opens this window.  /blw mini shows the small panel.  /blw farm, /blw equip, /blw import, /blw export also work.")
function P4:Refresh()
  showTheme()
  for _, f in ipairs(upd) do f() end
  for _, b in ipairs(tg) do b.Update() end
  local DB = NS.DB()
  local eq = NS.equippedKeys()
  local diff, miss = 0, 0
  for _, s in ipairs(NS.SLOTS) do
    local k = DB.plan[s.k]
    if k and eq[s.k] ~= k then diff = diff + 1; if not DB.owned[k] then miss = miss + 1 end end
  end
  gearNote:SetText(diff == 0 and (GREEN .. "You're wearing your whole plan.|r") or string.format("%d slot%s differ from your plan; %d of those items you haven't collected yet.", diff, diff == 1 and "" or "s", miss))
end

-- ---------------------------------------------------------------- header, sidebar summary, refresh
local function drawChrome()
  hwho:SetText(UnitName("player") or "")
  local live = NS.liveStats()
  hwho2:SetText(string.format("LEVEL %d  ·  VS LEVEL %d BOSS", UnitLevel("player") or 60, NS.DB().cfg.boss))
  for i, t in ipairs({live, projected(live, "plan")}) do
    local r = sumRows[i]
    local short = t.target - t.def
    r.v:SetText(tostring(t.def)); r.v:SetTextColor(unpack(short > 0 and C.text or C.gold))
    r.cap:SetText("/ " .. t.target)
    r.b:Set((t.def - 300) / (t.target - 300), short > 0 and C.line or C.gold)
    r.vd:SetText(verdict(t))
  end
end
local function refresh()
  if not win:IsShown() then return end
  drawChrome()
  if pages[current] and pages[current].Refresh then pages[current]:Refresh() end
end
win:SetScript("OnShow", function()
  local DB = NS.DB()
  if DB.cfg.winpos then win:ClearAllPoints(); win:SetPoint(DB.cfg.winpos[1], UIParent, DB.cfg.winpos[2], DB.cfg.winpos[3], DB.cfg.winpos[4]) end
  if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_OPEN then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_OPEN) end
  local t = current or DB.cfg.tab
  if not pages[t] then t = "char" end
  showPage(t)
  drawChrome()
end)
win:SetScript("OnHide", function()
  if PlaySound and SOUNDKIT and SOUNDKIT.IG_CHARACTER_INFO_CLOSE then pcall(PlaySound, SOUNDKIT.IG_CHARACTER_INFO_CLOSE) end
end)

-- ---------------------------------------------------------------- minimap button
local mm
local function placeMM()
  local a = math.rad(NS.DB().cfg.mmAngle or 200)
  local r = ((Minimap:GetWidth() or 140) / 2) + 6
  mm:ClearAllPoints()
  mm:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end
local function minimapButton()
  if not Minimap then return end
  if not mm or not mm.blwInit then
    -- Integrations.lua makes the button as the addon loads, so minimap skins (EllesmereUI) find it in their first scan
    mm = _G.BulwarkMinimapButton or CreateFrame("Button", "BulwarkMinimapButton", Minimap)
    mm.blwInit = true
    if not mm.blwVisual then
      mm:SetSize(30, 30)
      mm:SetFrameStrata("MEDIUM")
      mm:SetFrameLevel(8)
      local bg = mm:CreateTexture(nil, "BACKGROUND")
      bg:SetSize(22, 22); bg:SetPoint("CENTER")
      bg:SetColorTexture(0.1, 0.04, 0.08, 1)
      local ic = mm:CreateTexture(nil, "ARTWORK")
      ic:SetSize(20, 20); ic:SetPoint("CENTER")
      ic:SetTexture("Interface\\Icons\\INV_Shield_06")
      ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      local ring = mm:CreateTexture(nil, "OVERLAY")
      ring:SetSize(52, 52); ring:SetPoint("TOPLEFT")
      ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
      mm:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    end
    mm:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    mm:RegisterForDrag("LeftButton")
    mm:SetScript("OnClick", function(_, btn)
      if btn == "RightButton" then local c = NS.DB().cfg; c.panel = not c.panel; NS.refreshPanel() else NS.ui.toggle() end
    end)
    mm:SetScript("OnDragStart", function(self)
      if NS.minimapSkinned and NS.minimapSkinned() then return end
      self:SetScript("OnUpdate", function()
        local mx, my = Minimap:GetCenter()
        local cx, cy = GetCursorPosition()
        local s = Minimap:GetEffectiveScale()
        NS.DB().cfg.mmAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
        placeMM()
      end)
    end)
    mm:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    mm:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_LEFT")
      GameTooltip:AddLine(PINK .. "Bulwark|r")
      GameTooltip:AddLine("Left-click: open Bulwark", 1, 1, 1)
      GameTooltip:AddLine("Right-click: small Defense panel", 1, 1, 1)
      GameTooltip:AddLine("Drag: move this button", 0.7, 0.7, 0.7)
      GameTooltip:Show()
    end)
    mm:SetScript("OnLeave", hideTip)
  end
  local skinned = NS.minimapSkinned and NS.minimapSkinned()
  if NS.DB().cfg.minimap == false then mm:Hide() else mm:Show(); if not skinned then placeMM() end end
end


-- ---------------------------------------------------------------- stat sheet
-- Talents are read from your own talent tree, with numbers from each talent's in-game description at
-- your rank (Forever's numbers have changed with hotfixes, so nothing here is hard-coded).
local issecret = NS.issecret or function() return false end
local function safe(f, ...)
  if not f then return nil end
  local ok, a, b, c = pcall(f, ...)
  if not ok then return nil end
  if (a ~= nil and issecret(a)) or (b ~= nil and issecret(b)) or (c ~= nil and issecret(c)) then return nil, nil, nil, true end
  return a, b, c
end

local TANK = {
  {n = "Anticipation"}, {n = "Deflection"}, {n = "Toughness"}, {n = "Precision"},
  {n = "Redoubt", aura = "Redoubt", pat = {"block[^%d]-(%d+)%%"}},
  {n = "Holy Shield", aura = "Holy Shield", pat = {"block[^%d]-(%d+)%%"}},
  {n = "Shield Specialization"},
  {n = "Improved Righteous Fury", needs = "Righteous Fury", pat = {"reduced by (%d+)%%", "(%d+)%%"}},
  {n = "Iron Creed", aura = "Iron Creed", pat = {"damage taken by (%d+)%%", "reduces[^%d]-(%d+)%%"}},
  {n = "Reckoning", aura = "Reckoning"},
  {n = "Shieldsworn"},
  {n = "Templar's Bulwark", aura = "Templar's Bulwark"},
  {n = "Sacred Duty"}, {n = "Stoicism"}, {n = "Guardian's Favor"},
}
local WANT = {}
for _, t in ipairs(TANK) do WANT[t.n] = t end

local talentCache
local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then return (safe(C_Spell.GetSpellName, id)) end
  if GetSpellInfo then return (safe(GetSpellInfo, id)) end
end
local function spellIcon(id)
  if C_Spell and C_Spell.GetSpellTexture then return (safe(C_Spell.GetSpellTexture, id)) end
  if GetSpellTexture then return (safe(GetSpellTexture, id)) end
end
local function readTalents()
  if talentCache and not NS.talentsDirty then return talentCache end
  local out = {}
  -- Forever: a talent tree (C_Traits)
  local configID = C_ClassTalents and safe(C_ClassTalents.GetActiveConfigID)
  if not configID and C_SpecializationInfo then
    local g = safe(C_SpecializationInfo.GetActiveSpecGroup)
    configID = g and safe(C_SpecializationInfo.GetCombatConfigIDForSpecGroup, g)
  end
  local config = configID and C_Traits and safe(C_Traits.GetConfigInfo, configID)
  local treeID = type(config) == "table" and type(config.treeIDs) == "table" and config.treeIDs[1]
  local nodes = treeID and safe(C_Traits.GetTreeNodes, treeID)
  for _, nodeID in ipairs(type(nodes) == "table" and nodes or {}) do
    local node = safe(C_Traits.GetNodeInfo, configID, nodeID)
    if type(node) == "table" then
      for _, entryID in ipairs(node.entryIDs or {}) do
        local entry = safe(C_Traits.GetEntryInfo, configID, entryID)
        local def = type(entry) == "table" and entry.definitionID and safe(C_Traits.GetDefinitionInfo, entry.definitionID)
        local sid = type(def) == "table" and def.spellID
        local name = sid and spellName(sid)
        if name and WANT[name] then
          local rank = node.currentRank or node.activeRank or 0
          local active = node.activeEntry and node.activeEntry.entryID
          if active and active ~= entryID then rank = 0 end
          local desc = C_Traits.GetTraitDescription and safe(C_Traits.GetTraitDescription, entryID, math.max(rank, 1))
          if not desc or desc == "" then desc = C_Spell and C_Spell.GetSpellDescription and safe(C_Spell.GetSpellDescription, sid) end
          out[name] = {rank = rank, max = node.maxRanks or 1, spell = sid, desc = desc or "", icon = spellIcon(sid)}
        end
      end
    end
  end
  -- older clients: the classic talent frame
  if not next(out) and GetNumTalentTabs then
    for tab = 1, (safe(GetNumTalentTabs) or 0) do
      for i = 1, (safe(GetNumTalents, tab) or 0) do
        local name, icon, _, _, rank, max = safe(GetTalentInfo, tab, i)
        if name and WANT[name] then out[name] = {rank = rank or 0, max = max or 1, desc = "", icon = icon} end
      end
    end
  end
  talentCache = out
  NS.talentsDirty = nil
  return out
end
local function pctFrom(t, def)
  local info = readTalents()[t.n]
  if not info or info.rank == 0 or not t.pat then return nil end
  for _, p in ipairs(t.pat) do
    local v = tonumber((info.desc or ""):match(p))
    if v then return v end
  end
  return def
end
-- an aura on you: table, false (not there), or "hidden" (the game keeps it from addons in combat)
local function auraOf(name)
  local by = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName
  local a, _, _, hidden
  if by then a, _, _, hidden = safe(by, "player", name, "HELPFUL")
  elseif AuraUtil and AuraUtil.FindAuraByName then
    local n, _, count, _, dur, exp = safe(AuraUtil.FindAuraByName, name, "player", "HELPFUL")
    a = n and {applications = count, duration = dur, expirationTime = exp} or nil
  end
  if hidden then return "hidden" end
  if a then return a end
  if InCombatLockdown() and C_Secrets then return "hidden" end
  return false
end


-- A stat sheet: built for a parent, filled from the game's live numbers on draw().
-- opts.title, opts.onClose: the X button (nil: no button)
local SECTIONS = {
  {"def", "Defense", {{"defskill", "Defense skill"}, {"deftarget", "Needed vs this boss"}, {"critme", "Boss crit chance on you"}}},
  {"avoid", "Avoidance vs the boss", {{"miss", "Miss"}, {"dodge", "Dodge"}, {"parry", "Parry"}, {"block", "Block"},
    {"avoidall", "Miss + dodge + parry"}, {"uncrush", "Uncrushable (102.4%)"}, {"hs", "With Holy Shield up"}, {"rd", "With a Redoubt proc"}}},
  {"mit", "Mitigation", {{"armor", "Armor"}, {"bv", "Block value"}, {"irf", "Improved Righteous Fury"}, {"ic", "Iron Creed"},
    {"taken", "Physical damage taken"}, {"ehp", "Physical EHP"}, {"ehp2", "EHP with Fury and Iron Creed"}}},
  {"off", "Threat and damage", {{"hit", "Melee hit"}, {"exp", "Expertise"}, {"shit", "Spell hit"}, {"mcrit", "Melee crit"},
    {"scrit", "Holy spell crit"}, {"holy", "Holy spell damage"}, {"heal", "Healing"}, {"ap", "Attack power"}}},
  {"attr", "Attributes", {{"str", "Strength"}, {"agi", "Agility"}, {"sta", "Stamina"}, {"int", "Intellect"}, {"spi", "Spirit"}}},
  {"res", "Health, mana and resistances", {{"hp", "Health"}, {"mana", "Mana"}, {"regen", "Mana regen (out / in combat)"},
    {"resist", "Fire / Nature / Frost / Shadow / Arcane"}}},
}
local function makeSheet(parent, W0, H0, opts)
  local o = {}
  local f = CreateFrame("Frame", opts.name, parent)
  f:SetSize(W0, H0)
  f:EnableMouse(true)
  f:Hide()
  o.frame = f
  local bg = tex(f, "BACKGROUND", C.bg); bg:SetAllPoints()
  border(f, C.line, 0.55, "OVERLAY")
  local top = tex(f, "BACKGROUND", C.head, 1)
  top:SetPoint("TOPLEFT"); top:SetPoint("TOPRIGHT"); top:SetHeight(58)
  local tt = text(f, 22, C.text, "", TITLEFONT); tt:SetPoint("TOPLEFT", 16, -10); tt:SetText(opts.title or "Stat sheet")
  local st = text(f, 10, C.mute); st:SetPoint("TOPLEFT", tt, "BOTTOMLEFT", 1, -2)
  if opts.onClose then
    local x = CreateFrame("Button", nil, f)
    x:SetSize(24, 24); x:SetPoint("TOPRIGHT", -10, -10)
    x.t = text(x, 14, C.mute); x.t:SetPoint("CENTER"); x.t:SetText(opts.closeText or "x")
    x:SetScript("OnClick", opts.onClose)
  end
  local list = scroller(f, W0 - 16, H0 - 70)
  list:SetPoint("TOPLEFT", 10, -64)
  local SR = W0 - 30
  local secs, rows, trows = {}, {}, {}
  for _, sec in ipairs(SECTIONS) do
    local h = CreateFrame("Frame", nil, list.child); h:SetSize(SR, 26)
    local l = label(h, sec[2]); l:SetPoint("BOTTOMLEFT", 2, 4)
    local ln = tex(h, "ARTWORK", C.line, 0.35); ln:SetPoint("BOTTOMLEFT"); ln:SetPoint("BOTTOMRIGHT"); ln:SetHeight(1)
    h.l = l
    secs[sec[1]] = h
    for _, r in ipairs(sec[3]) do
      local rf = CreateFrame("Frame", nil, list.child); rf:SetSize(SR, 20)
      rf.l = text(rf, 12, C.text); rf.l:SetPoint("TOPLEFT", 2, -3); rf.l:SetText(r[2])
      rf.v = text(rf, 12, C.text); rf.v:SetPoint("TOPRIGHT", -2, -3); rf.v:SetJustifyH("RIGHT")
      rf.n = text(rf, 10, C.mute); rf.n:SetPoint("TOPLEFT", 2, -19); rf.n:SetWidth(SR - 4); rf.n:SetWordWrap(true)
      rows[r[1]] = rf
    end
  end
  local talH = CreateFrame("Frame", nil, list.child); talH:SetSize(SR, 26)
  do local l = label(talH, "Talents and procs"); l:SetPoint("BOTTOMLEFT", 2, 4)
    local ln = tex(talH, "ARTWORK", C.line, 0.35); ln:SetPoint("BOTTOMLEFT"); ln:SetPoint("BOTTOMRIGHT"); ln:SetHeight(1) end
  for i, t in ipairs(TANK) do
    local r = CreateFrame("Frame", nil, list.child)
    r:SetSize(SR, 52)
    r.icon = itemIcon(r, 26); r.icon:SetPoint("TOPLEFT", 0, -4)
    r.name = text(r, 12, C.text); r.name:SetPoint("TOPLEFT", 34, -4); r.name:SetPoint("RIGHT", -90, 0)
    r.st = text(r, 11, C.mute); r.st:SetPoint("TOPRIGHT", -2, -4); r.st:SetJustifyH("RIGHT")
    r.d = text(r, 10, C.mute); r.d:SetPoint("TOPLEFT", 34, -20); r.d:SetWidth(SR - 36); r.d:SetWordWrap(true)
    if r.d.SetMaxLines then r.d:SetMaxLines(3) end
    r.t = t
    trows[i] = r
  end
  -- accuracy check
  local accH = CreateFrame("Frame", nil, list.child); accH:SetSize(SR, 26)
  do local l = label(accH, "Accuracy check"); l:SetPoint("BOTTOMLEFT", 2, 4)
    local ln = tex(accH, "ARTWORK", C.line, 0.35); ln:SetPoint("BOTTOMLEFT"); ln:SetPoint("BOTTOMRIGHT"); ln:SetHeight(1) end
  local acc = CreateFrame("Frame", nil, list.child); acc:SetSize(SR, 120)
  acc.note = text(acc, 10, C.mute); acc.note:SetPoint("TOPLEFT", 2, -4); acc.note:SetWidth(SR - 4); acc.note:SetWordWrap(true)
  acc.note:SetText("Checks every item you wear: the game's own item data against Bulwark's database, and your character sheet against your gear.")
  acc.run = button(acc, "Check my gear", 118, 22, true)
  acc.run:SetPoint("TOPLEFT", 2, -34)
  acc.copy = button(acc, "Copy report", 96, 22)
  acc.copy:SetPoint("LEFT", acc.run, "RIGHT", 6, 0)
  acc.res = text(acc, 11, C.text); acc.res:SetPoint("TOPLEFT", 2, -64); acc.res:SetWidth(SR - 4); acc.res:SetWordWrap(true)
  acc.run:SetScript("OnClick", function()
    local txt, a = NS.Live.report()
    o.report = txt
    local head = string.format("%s%d match|r  ·  %s%d differ|r  ·  %d not in Bulwark's list", GREEN, a.ok, a.bad > 0 and RED or GREY, a.bad, a.missing)
    local body = {}
    for i, l in ipairs(a.lines) do if i <= 8 then table.insert(body, GREY .. l .. "|r") end end
    if #a.lines > 8 then table.insert(body, GREY .. "... and " .. (#a.lines - 8) .. " more in the report|r") end
    for _, r in ipairs(a.totals) do
      local same = r[2] and r[3] and math.abs(r[2] - r[3]) < 0.5
      table.insert(body, string.format("%s: sheet %s, items %s%s", r[1], r[2] and NS.f1(r[2]) or "?", r[3] and NS.f1(r[3]) or "?", same and (GREEN .. "  ok|r") or ""))
    end
    acc.res:SetText(head .. "\n" .. table.concat(body, "\n"))
    o.draw()
  end)
  acc.copy:SetScript("OnClick", function()
    local txt = o.report or NS.Live.report()
    NS.openBox("text", "Bulwark: accuracy check", "Ctrl+C to copy, then paste it to whoever keeps Bulwark's data.", txt)
  end)
  local foot = text(list.child, 10, C.mute)
  foot:SetWidth(SR - 4); foot:SetWordWrap(true)
  foot:SetText("Every number here is read from the game as you look. The game's character sheet counts your talents and any proc that's active right now (Redoubt or Holy Shield up shows as more block); damage-taken reductions like Improved Righteous Fury and Iron Creed never show on it, so Bulwark lists them. In combat, inside instances, the game can hide some numbers and auras from addons: those keep their last reading.")

  local function set(key, v, note, col)
    local r = rows[key]
    r.v:SetText(v or (GREY .. "-|r"))
    local c = col or C.text
    r.v:SetTextColor(c[1], c[2], c[3])
    r.n:SetText(note or "")
    r.hasNote = note and note ~= ""
  end
  local function pct(v) return v and (NS.f1(v) .. "%") or nil end
  local function buffed(v, b) if not v then return nil end return num(v) .. ((b or 0) > 0 and (GREEN .. "  +" .. num(b) .. "|r") or (b or 0) < 0 and (RED .. "  " .. num(b) .. "|r") or "") end

  function o.draw()
    if not f:IsShown() then return end
    local DB = NS.DB()
    local t = NS.liveStats()
    local raw = t.live or {}
    local L = DB.cfg.boss
    local tal = readTalents()
    st:SetText(string.upper((t.stale and "some numbers hidden in combat: last reading" or "live from the game") .. " · vs level " .. L .. " boss"))
    set("defskill", tostring(t.def), string.format("Base %d, +%d from gear and talents", t.base or 300, t.defMod or 0))
    set("deftarget", tostring(t.target), t.def >= t.target and "Crit immune" or string.format("%d to go", t.target - t.def), t.def >= t.target and C.gold or nil)
    set("critme", pct(t.crit), nil, t.crit > 0 and C.red or C.gold)
    set("miss", pct(t.miss)); set("dodge", pct(t.dodge)); set("parry", pct(t.parry)); set("block", pct(t.block))
    set("avoidall", pct(t.miss + t.dodge + t.parry))
    set("uncrush", pct(t.avoid), t.avoid >= 102.4 and "No crushing blows" or string.format("%s%% short: bosses can still crush you", NS.f1(102.4 - t.avoid)), t.avoid >= 102.4 and C.gold or nil)
    local hsInfo, hsA = tal["Holy Shield"], auraOf("Holy Shield")
    local hsP = pctFrom(WANT["Holy Shield"], 30)
    if hsInfo and hsInfo.rank > 0 then
      local add = (type(hsA) == "table") and 0 or (hsP or 0)
      set("hs", pct(t.avoid + add), (type(hsA) == "table" and "Up now: already in your block chance" or string.format("+%d%% block while it's up", hsP or 0)) .. ((t.avoid + add) >= 102.4 and "  ·  uncrushable" or ""), (t.avoid + add) >= 102.4 and C.gold or nil)
    else set("hs", nil, "Holy Shield not taken") end
    local rdInfo, rdA = tal["Redoubt"], auraOf("Redoubt")
    local rdP = pctFrom(WANT["Redoubt"])
    if rdInfo and rdInfo.rank > 0 and rdP then
      local add = (type(rdA) == "table") and 0 or rdP
      set("rd", pct(t.avoid + add), type(rdA) == "table" and "Proc active: already in your block chance" or string.format("+%d%% block for a short while after it procs", rdP))
    else set("rd", nil, rdInfo and "Couldn't read Redoubt's numbers" or "Redoubt not taken") end
    set("armor", string.format("%s  ·  %s%%", num(t.armor), NS.f1(t.dr)), "Physical damage reduction vs this boss")
    set("bv", raw.bv and num(raw.bv) or nil)
    local irfP = pctFrom(WANT["Improved Righteous Fury"])
    local rf = auraOf("Righteous Fury")
    if irfP then set("irf", "-" .. irfP .. "%", rf == "hidden" and "All damage, while Righteous Fury is on" or (type(rf) == "table" and "Righteous Fury is on" or "Righteous Fury is OFF"), type(rf) == "table" and C.green or (rf == false and C.red or nil))
    else set("irf", nil, tal["Improved Righteous Fury"] and "Couldn't read its numbers" or "Not taken") end
    local icP = pctFrom(WANT["Iron Creed"])
    local ic = auraOf("Iron Creed")
    if icP then set("ic", "-" .. icP .. "%", type(ic) == "table" and "Up now" or "For a few seconds after Holy Strike, in Righteous Fury", type(ic) == "table" and C.green or nil)
    else set("ic", nil, tal["Iron Creed"] and "Couldn't read its numbers" or "Not taken") end
    local mult = (1 - t.dr / 100)
    local mult2 = mult * (1 - (irfP or 0) / 100) * (1 - (icP or 0) / 100)
    set("taken", pct(mult2 * 100), string.format("%s%% from armor alone; the rest with Fury and Iron Creed up", NS.f1(mult * 100)))
    set("ehp", num(t.ehp))
    set("ehp2", num(t.hp / math.max(0.05, mult2)), nil, C.gold)
    set("hit", pct(t.hit) .. " / " .. t.hitCap .. "%", not t.hitLive and "From your gear: the game didn't give a hit number" or nil, t.hit >= t.hitCap and C.gold or nil)
    set("exp", pct(t.ex) .. " / 6.5%", not t.exLive and "From your gear: the game didn't give an expertise number" or nil, t.ex >= 6.5 and C.gold or nil)
    set("shit", pct(raw.spellHit)); set("mcrit", pct(raw.mcrit)); set("scrit", pct(raw.scrit))
    set("holy", raw.holy and num(raw.holy) or nil); set("heal", raw.heal and num(raw.heal) or nil); set("ap", raw.ap and num(raw.ap) or nil)
    set("str", buffed(raw.str, raw.strBuff)); set("agi", buffed(raw.agi, raw.agiBuff)); set("sta", buffed(raw.sta, raw.staBuff))
    set("int", buffed(raw.int, raw.intBuff)); set("spi", buffed(raw.spi, raw.spiBuff))
    set("hp", num(t.hp)); set("mana", raw.mana and num(raw.mana) or nil)
    set("regen", raw.regenOut and string.format("%d / %d mp5", math.floor(raw.regenOut * 5 + 0.5), math.floor((raw.regenIn or 0) * 5 + 0.5)) or nil)
    set("resist", raw.rFire and string.format("%d / %d / %d / %d / %d", raw.rFire, raw.rNature or 0, raw.rFrost or 0, raw.rShadow or 0, raw.rArcane or 0) or nil)
    for _, r in ipairs(trows) do
      local tt2 = r.t
      local info = tal[tt2.n]
      local rank = info and info.rank or 0
      r.icon:SetItem(info and info.icon or 134400, rank > 0 and 5 or 0)
      r.icon.icon:SetDesaturated(rank == 0)
      r.name:SetText((rank > 0 and "|cffffffff" or GREY) .. tt2.n .. "|r  " .. GREY .. (info and (rank .. "/" .. info.max) or "") .. "|r")
      local state, col = "", C.mute
      if rank == 0 then state = "Not taken"
      elseif tt2.aura then
        local a = auraOf(tt2.aura)
        if a == "hidden" then state = "hidden in combat"
        elseif type(a) == "table" then
          local left = a.expirationTime and not issecret(a.expirationTime) and a.expirationTime > 0 and (a.expirationTime - GetTime()) or nil
          local stacks = a.applications and not issecret(a.applications) and a.applications > 1 and a.applications or nil
          state = "ACTIVE" .. (stacks and (" x" .. stacks) or "") .. (left and string.format("  %ds", math.floor(left + 0.5)) or ""); col = C.green
        else state = "ready" end
      elseif tt2.needs then
        local a = auraOf(tt2.needs)
        state = type(a) == "table" and "on" or (a == "hidden" and "" or tt2.needs .. " off"); col = type(a) == "table" and C.green or C.red
      else state = "passive" end
      r.st:SetText(state); r.st:SetTextColor(col[1], col[2], col[3])
      local d = info and info.desc or ""
      r.d:SetText(d ~= "" and d or (rank == 0 and "" or "No description from the game."))
    end
    -- stack everything
    local y = 0
    for _, sec in ipairs(SECTIONS) do
      local h = secs[sec[1]]; h:ClearAllPoints(); h:SetPoint("TOPLEFT", 0, -y); y = y + 30
      for _, r in ipairs(sec[3]) do
        local rf = rows[r[1]]; rf:ClearAllPoints(); rf:SetPoint("TOPLEFT", 0, -y)
        local hh = rf.hasNote and (24 + math.max(12, rf.n:GetStringHeight() or 12)) or 22
        rf:SetHeight(hh); y = y + hh
      end
    end
    talH:ClearAllPoints(); talH:SetPoint("TOPLEFT", 0, -y); y = y + 30
    for _, r in ipairs(trows) do
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
      local dh = r.d:GetStringHeight() or 24
      local hh = math.max(34, 24 + math.min(dh, 40))
      r:SetHeight(hh); y = y + hh + 4
    end
    accH:ClearAllPoints(); accH:SetPoint("TOPLEFT", 0, -y); y = y + 30
    acc:ClearAllPoints(); acc:SetPoint("TOPLEFT", 0, -y)
    local ah = 70 + (acc.res:GetStringHeight() or 0)
    acc:SetHeight(ah); y = y + ah + 6
    foot:ClearAllPoints(); foot:SetPoint("TOPLEFT", 0, -(y + 8))
    y = y + 8 + (foot:GetStringHeight() or 60) + 12
    list:SetContentHeight(y)
  end
  f:HookScript("OnShow", o.draw)
  return o
end

-- the pop-out on Bulwark's window
local SHW = 330
local setSheet
local flyout = makeSheet(win, SHW, H - 24, {name = "BulwarkStatSheet", closeText = "<", onClose = function() setSheet(false) end})
local sheet = flyout.frame
sheet:SetPoint("TOPLEFT", win, "TOPRIGHT", -2, -12)
sheet:SetFrameLevel((win:GetFrameLevel() or 1) + 20)
function setSheet(on) NS.DB().cfg.sheet = on; sheet:SetShown(on) end
-- the tab on the window's edge that opens it
local tab = CreateFrame("Button", nil, win)
tab:SetSize(22, 120)
tab:SetPoint("LEFT", win, "RIGHT", -1, 40)
tab.bg = tex(tab, "BACKGROUND", C.head); tab.bg:SetAllPoints()
border(tab, C.line, 0.55)
local tabHl = tex(tab, "HIGHLIGHT", {1, 1, 1}, 0.08); tabHl:SetAllPoints()
tab.t = text(tab, 11, C.gold)
tab.t:SetPoint("CENTER"); tab.t:SetJustifyH("CENTER"); tab.t:SetWordWrap(true); tab.t:SetWidth(14)
tab.t:SetText("S\nT\nA\nT\nS")
tab:SetScript("OnClick", function() setSheet(not sheet:IsShown()) end)
tab:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText("Stat sheet"); GameTooltip:AddLine("Every tank number live from the game, your talents and what your procs add.", 1, 1, 1, true); GameTooltip:Show() end)
tab:SetScript("OnLeave", hideTip)
sheet:HookScript("OnShow", function() tab:Hide() end)
sheet:HookScript("OnHide", function() tab:Show() end)
local hsb = button(head, "Stat sheet", 92, 24)
hsb:SetPoint("RIGHT", close, "LEFT", -230, 0)
hsb:SetScript("OnClick", function() setSheet(not sheet:IsShown()) end)
win:HookScript("OnShow", function() if NS.DB().cfg.sheet then sheet:Show() end end)
-- beside the character screen, in place of StatSheet
local dock
local function dockSheet()
  if not CharacterFrame then return end
  if not dock then
    dock = makeSheet(UIParent, 320, 560, {name = "BulwarkCharacterSheet", title = "Bulwark stats", onClose = function() NS.DB().cfg.charSheet = false; dock.frame:Hide() end})
    dock.frame:SetFrameStrata("HIGH")
    CharacterFrame:HookScript("OnShow", function() if NS.DB().cfg.charSheet then dock.frame:ClearAllPoints(); dock.frame:SetPoint("TOPLEFT", CharacterFrame, "TOPRIGHT", 4, 0); dock.frame:Show() end end)
    CharacterFrame:HookScript("OnHide", function() dock.frame:Hide() end)
  end
  if CharacterFrame:IsShown() and NS.DB().cfg.charSheet then dock.frame:ClearAllPoints(); dock.frame:SetPoint("TOPLEFT", CharacterFrame, "TOPRIGHT", 4, 0); dock.frame:Show() else dock.frame:Hide() end
end
pcall(dockSheet)

local baseRefresh = refresh
refresh = function()
  baseRefresh()
  if win:IsShown() then flyout.draw() end
  if dock and dock.frame:IsShown() then dock.draw() end
end

-- ---------------------------------------------------------------- public
local ALIAS = {loadout = "char", suggest = "char", character = "char", farm = "runs", settings = "sync", stats = "defense"}
NS.ui = {
  toggle = function() if win:IsShown() then win:Hide() else win:Show() end end,
  open = function(tab) win:Show(); tab = ALIAS[tab] or tab; if tab and pages[tab] then showPage(tab) end end,
  suggest = function(slot) if slot and NS.SLOTBYKEY[slot] then sel = slot end; win:Show(); showPage("char") end,
  refresh = refresh,
  minimap = minimapButton,
  shown = function() return win:IsShown() end,
  sheet = function() win:Show(); setSheet(true) end,
  dock = function() pcall(dockSheet) end,
}
end -- build

NS.buildUI = function()
  local ok, err = xpcall(build, function(e) return tostring(e) .. (debugstack and ("\n" .. debugstack(2, 3, 0)) or "") end)
  if not ok then
    NS.uiError = err
    DEFAULT_CHAT_FRAME:AddMessage("|cfff48cbaBulwark|r couldn't build its window: " .. tostring(err))
  end
  return ok
end
