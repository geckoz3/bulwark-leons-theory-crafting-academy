-- Leon's Academy: the main window (/lab). Sidebar: Character (paper doll + suggestions), Talents, Farm, Dungeons; Stat weights, Gear, Settings.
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
  -- (3.3.0) the five theme ideas from the 3.0 design canvas, now themes you can pick
  {"ahnqiraj", "Ahn'Qiraj", {0.95, 0.76, 0.36}, {0.12, 0.09, 0.04}},
  {"zulgurub", "Zul'Gurub", {0.35, 0.85, 0.55}, {0.05, 0.10, 0.07}},
  {"emerald", "Emerald Dream", {0.45, 0.95, 0.65}, {0.04, 0.10, 0.08}},
  {"winterspring", "Winterspring", {0.70, 0.88, 1.00}, {0.06, 0.08, 0.12}},
  {"darkmoon", "Darkmoon Faire", {0.82, 0.48, 0.96}, {0.09, 0.05, 0.12}},
}
-- (3.3.0) the themes in two groups, each A to Z: the nine classes, then places from the world (dungeons, raids,
-- zones). The theme dropdown, the Theme art page and the mouse wheel all go in this order.
NS.THEME_CLASS = {druid = true, hunter = true, mage = true, paladin = true, priest = true, rogue = true, shaman = true,
  warlock = true, warrior = true}
function NS.themeGroups()
  local g = {{name = "Classes", list = {}}, {name = "Places", list = {}}}
  for _, t in ipairs(NS.THEMES) do table.insert(g[NS.THEME_CLASS[t[1]] and 1 or 2].list, t) end
  for _, x in ipairs(g) do table.sort(x.list, function(a, b) return a[2] < b[2] end) end
  return g
end
-- every theme in that order: {theme, group name}
function NS.themeOrder()
  local out = {}
  for _, g in ipairs(NS.themeGroups()) do for _, t in ipairs(g.list) do table.insert(out, {t, g.name}) end end
  return out
end
NS.themeOf = function(key)
  for _, t in ipairs(NS.THEMES) do if t[1] == key then return t end end
  return NS.THEMES[1]
end

-- (2.14.0) Theme art: a test page for 3.0. Flip through the themes, each with a loading screen from the game itself
-- behind a Soft Slate header. The pictures are the game's own files, shown by file ID (and path, where the game has
-- one); nothing is copied into the addon. A theme whose picture this client doesn't have gets a plain backdrop.
local ART = {}
NS.themeArt = ART
local LSP = "Interface\\Glues\\LoadingScreens\\"
-- {file ID, path (nil when the game's name for it isn't known), name, wide (16:9; the old ones are 4:3)}
ART.screens = {
  strat = {131871, LSP .. "LoadScreenStrathome", "Stratholme"},
  scholo = {131868, LSP .. "LoadScreenScholomance", "Scholomance"},
  wsg = {131883, LSP .. "LoadScreenWarsongGulch", "Warsong Gulch"},
  av = {131861, LSP .. "LoadScreenPvPBattleground", "Alterac Valley"},
  ab = {131820, LSP .. "LoadScreenArathiBasin", "Arathi Basin"},
  maraudon = {131850, LSP .. "LoadScreenMaraudon", "Maraudon"},
  kalimdor = {131848, LSP .. "LoadScreenKalimdor", "Kalimdor"},
  ek = {131839, LSP .. "LoadScreenEasternKingdom", "Eastern Kingdoms"},
  wc = {131882, LSP .. "LoadScreenWailingCaverns", "Wailing Caverns"},
  rfk = {131865, LSP .. "LoadScreenRazorfenKraul", "Razorfen Kraul"},
  dm = {131835, LSP .. "LoadScreenDireMaul", "Dire Maul"},
  st = {131872, LSP .. "LoadScreenSunkenTemple", "Sunken Temple"},
  uld = {131876, LSP .. "LoadScreenUldaman", "Uldaman"},
  vc = {131833, LSP .. "LoadScreenDeadmines", "The Deadmines"},
  stocks = {131870, LSP .. "LoadScreenStormwindStockade", "The Stockade"},
  rfc = {131862, LSP .. "LoadScreenRagefireChasm", "Ragefire Chasm"},
  rfd = {131864, LSP .. "LoadScreenRazorfenDowns", "Razorfen Downs"},
  sfk = {131869, LSP .. "LoadScreenShadowfangKeep", "Shadowfang Keep"},
  brs = {131825, LSP .. "LoadScreenBlackrockSpire", "Blackrock Spire"},
  brd = {131824, LSP .. "LoadScreenBlackrockDepths", "Blackrock Depths"},
  mc = {131851, LSP .. "LoadScreenMoltenCore", "Molten Core"},
  bwl = {131827, LSP .. "LoadScreenBlackwingLair", "Blackwing Lair"},
  naxx = {131854, LSP .. "LoadScreenNaxxramas", "Naxxramas"},
  sm = {131852, LSP .. "LoadScreenMonastery", "Scarlet Monastery"},
  gnomer = {131841, LSP .. "LoadScreenGnomeregan", "Gnomeregan"},
  aq40 = {131819, LSP .. "LoadScreenAhnQiraj40man", "Temple of Ahn'Qiraj"},
  aq20 = {131818, LSP .. "LoadScreenAhnQiraj20man", "Ruins of Ahn'Qiraj"},
  zg = {131886, LSP .. "LoadScreenZulGurub", "Zul'Gurub"},
  zf = {131885, LSP .. "LoadScreenZulFarrak", "Zul'Farrak"},
  -- WoW: Forever's own (their file names aren't known, so by file ID)
  hyjal = {7963778, nil, "Hyjal Summit", true},
  barrow = {7963774, nil, "The Barrow Deeps", true},
  alcaz = {7963734, nil, "Alcaz Prison", true},
  drowned = {7963741, nil, "The Drowned City", true},
  kroldok = {7963780, nil, "Krol'dok Stronghold", true},
  shaper = {7963783, nil, "The Shaper's Terrace", true},
  blackmaw = {7963784, nil, "Blackmaw Hold", true},
  darkspear = {8423398, nil, "Darkspear Islands", true},
  fkalimdor = {7963779, nil, "Kalimdor (Forever)", true},
  fek = {7963776, nil, "Eastern Kingdoms (Forever)", true},
  fdalaran = {7963775, nil, "Dalaran (Forever)", true},
  fironforge = {7963781, nil, "Old Ironforge (Forever)", true},
  flordaeron = {7963782, nil, "Ruins of Lordaeron (Forever)", true},
  fexcavation = {7963777, nil, "Excavation Site (Forever)", true},
  fzephras = {7950679, nil, "Zephras Isle (Forever)", true},
  -- newer ones that may or may not be in this client
  lighthope = {1272375, LSP .. "LoadingScreen_LightHopesChapel", "Light's Hope Chapel", true},
  scarletraid = {6422642, LSP .. "LoadScreen_Classic_ScarletRaid", "Scarlet Enclave", true},
  greendragon = {6730949, LSP .. "LoadScreen_Classic_GreenDragonRaid", "Emerald Dream (green dragons)", true},
  crystalvale = {6650900, LSP .. "LoadScreen_Classic_CrystalVale", "Crystal Vale", true},
  demonfall = {6213069, LSP .. "LoadScreen_Classic_Demon_Fall_Canyon", "Demon Fall Canyon", true},
  stormcliffs = {6213070, LSP .. "LoadScreen_Classic_Storm_Cliffs", "Storm Cliffs", true},
  kzcrypts = {6514589, LSP .. "LoadScreen_Classic_KarazhanCrypts", "Karazhan Crypts", true},
  dmf = {2821800, LSP .. "LoadScreenDarkmoonIsland_ClassicLogo", "Darkmoon Island"},
  dmf2 = {534166, LSP .. "LoadScreenDarkmoonIsland", "Darkmoon Island (later)"},
  undermine = {6392587, LSP .. "Expansion10\\Main\\LoadScreen_Zone_Undermine", "Undermine", true},
  casino = {6404488, LSP .. "Expansion10\\Main\\LoadScreen_Raid_Casino", "Liberation of Undermine", true},
}
-- (3.3.0) the five 3.0 ideas are themes now (NS.THEMES); nothing is left here only to try
ART.ideas = {}
-- each theme's pictures, best fit first; "ej:<instance>" is that instance's picture in the Encounter Journal
ART.pick = {
  paladin = {"strat", "lighthope", "scholo", "ej:Stratholme"},
  warrior = {"wsg", "av", "ab", "kroldok"},
  druid = {"hyjal", "maraudon", "greendragon", "kalimdor"},
  hunter = {"fkalimdor", "wc", "rfk", "fzephras", "kalimdor"},
  mage = {"fdalaran", "dm", "crystalvale", "ej:Dire Maul"},
  priest = {"shaper", "fironforge", "st", "ek"},
  rogue = {"alcaz", "vc", "stocks", "ej:The Deadmines"},
  shaman = {"darkspear", "drowned", "rfc", "stormcliffs"},
  warlock = {"scholo", "dm", "demonfall", "kzcrypts"},
  lightshope = {"lighthope", "fek", "ek", "strat"},
  scourge = {"flordaeron", "sfk", "strat", "rfd"},
  blackrock = {"brs", "brd", "mc", "bwl", "ej:Blackrock Spire"},
  naxxramas = {"naxx", "ej:Naxxramas", "flordaeron", "ek"},
  scarlet = {"sm", "scarletraid", "ej:Scarlet Monastery"},
  undermine = {"undermine", "casino", "gnomer", "fexcavation"},
  ahnqiraj = {"aq40", "aq20", "uld", "ej:Ahn'Qiraj"},
  zulgurub = {"zg", "zf", "st", "ej:Zul'Gurub"},
  emerald = {"greendragon", "hyjal", "barrow", "maraudon"},
  winterspring = {"blackmaw", "barrow", "kalimdor"},
  darkmoon = {"dmf", "dmf2", "ek", "kalimdor"},
}
-- every theme in order (3.3.0: classes, then places, each A to Z)
function ART.themes()
  local out = {}
  for _, e in ipairs(NS.themeOrder()) do local t = e[1]; table.insert(out, {key = t[1], name = t[2], accent = t[3], tint = t[4], group = e[2]}) end
  return out
end
-- a theme's pictures: {key, name, id or art, path, wide, ej}
function ART.pictures(key)
  local out = {}
  for _, k in ipairs(ART.pick[key] or {}) do
    local ej = k:match("^ej:(.+)$")
    if ej then table.insert(out, {key = k, name = ej .. " (Encounter Journal)", ej = ej})
    else
      local s = ART.screens[k]
      if s then table.insert(out, {key = k, id = s[1], path = s[2], name = s[3], wide = s[4] and true or false}) end
    end
  end
  return out
end
-- is this picture in the client? "yes" (the game knows the file), "no" (it doesn't) or "maybe" (shown by file ID and
-- the game took it, but nothing can confirm the file is there). tex, when given, gets the picture.
ART.seen = {}
function ART.probe(p, tex)
  local st, val
  if p.ej then
    local a = NS.runs and NS.runs.art and NS.runs.art(p.ej)
    st, val = a and "yes" or "no", a
  else
    val = p.id
    if p.path and GetFileIDFromPath then
      local f = GetFileIDFromPath(p.path) or GetFileIDFromPath(p.path .. ".blp")
      st = f and "yes" or "no"
      if f then val = f end
    end
  end
  if tex and val then
    local ok = tex:SetTexture(val)
    if not st then st = (ok == false and "no") or (ok and "maybe") or "maybe" end
  end
  st = st or "maybe"
  ART.seen[p.key] = st
  return st, val
end
-- every picture's status, for the self-check: {key, name, status}
function ART.report(tex)
  local out, done = {}, {}
  for _, t in ipairs(ART.themes()) do
    for _, p in ipairs(ART.pictures(t.key)) do
      if not done[p.key] then done[p.key] = true; table.insert(out, {p.key, p.name, (ART.probe(p, tex))}) end
    end
  end
  return out
end

-- the page: the picture fills it; a Soft Slate header on top, the theme's pictures in a strip at the bottom
function NS.makeThemeArtPage(K, P, W0, H0)
  local text, tex = K.text, K.tex
  -- Soft Slate: solid slate cards, a thin border, the accent from the theme on show
  local SL = {card = {0.090, 0.125, 0.153}, card2 = {0.114, 0.157, 0.192}, line = {0.149, 0.196, 0.235},
    deep = {0.043, 0.063, 0.078}, text = {0.914, 0.933, 0.949}, mute = {0.62, 0.67, 0.714}}
  local STC = {yes = {0.31, 0.88, 0.63}, no = {1, 0.42, 0.5}, maybe = {1, 0.83, 0.35}}
  local STW = {yes = "in this client", no = "not in this client: plain backdrop", maybe = "shown by file ID; couldn't confirm it's there"}
  local o = {list = ART.themes(), at = 1, pic = 1, fill = true}
  local cur = NS.DB() and NS.DB().cfg.theme or "paladin"
  for i, t in ipairs(o.list) do if t.key == cur then o.at = i end end
  P.o = o

  local function slate(parent, c)
    local f = CreateFrame("Frame", nil, parent)
    f.bg = tex(f, "BACKGROUND", c or SL.card); f.bg:SetAllPoints()
    K.border(f, SL.line, 1)
    return f
  end
  local function sbtn(parent, label, w, h)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, h or 28)
    b.bg = tex(b, "BACKGROUND", SL.card2); b.bg:SetAllPoints()
    K.border(b, SL.line, 1)
    b.hl = tex(b, "HIGHLIGHT", {1, 1, 1}, 0.06); b.hl:SetAllPoints()
    b.t = text(b, 12, SL.text); b.t:SetPoint("CENTER"); b.t:SetText(label)
    function b:Accent(a, on)
      if on then self.bg:SetColorTexture(a[1], a[2], a[3], 1); self.t:SetTextColor(0.06, 0.08, 0.09)
      else self.bg:SetColorTexture(SL.card2[1], SL.card2[2], SL.card2[3], 1); self.t:SetTextColor(SL.text[1], SL.text[2], SL.text[3]) end
      K.setBorder(self, on and a or SL.line, 1)
    end
    return b
  end

  -- the stage: a plain backdrop in the theme's tint, the picture over it, and shades so the cards read
  P:EnableMouse(true)
  local base = tex(P, "BACKGROUND", {0, 0, 0}); base:SetAllPoints()
  local art = P:CreateTexture(nil, "BORDER"); art:SetPoint("CENTER")
  local probeT = P:CreateTexture(nil, "BACKGROUND"); probeT:SetSize(1, 1); probeT:SetPoint("TOPLEFT"); probeT:Hide()
  local shadeT = tex(P, "ARTWORK", {0, 0, 0}, 1); shadeT:SetPoint("TOPLEFT"); shadeT:SetPoint("TOPRIGHT"); shadeT:SetHeight(170)
  local shadeB = tex(P, "ARTWORK", {0, 0, 0}, 1); shadeB:SetPoint("BOTTOMLEFT"); shadeB:SetPoint("BOTTOMRIGHT"); shadeB:SetHeight(130)
  if CreateColor and shadeT.SetGradient then
    pcall(shadeT.SetGradient, shadeT, "VERTICAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, 0.7))
    pcall(shadeB.SetGradient, shadeB, "VERTICAL", CreateColor(0, 0, 0, 0.7), CreateColor(0, 0, 0, 0))
  else shadeT:SetAlpha(0.35); shadeB:SetAlpha(0.35) end
  o.art, o.base = art, base

  -- header card
  local head = slate(P); head:SetPoint("TOPLEFT", 16, -16); head:SetPoint("TOPRIGHT", -16, -16); head:SetHeight(92)
  head:SetFrameLevel((P:GetFrameLevel() or 1) + 5)
  local bar = tex(head, "ARTWORK", {1, 1, 1}); bar:SetPoint("TOPLEFT", 1, -1); bar:SetPoint("TOPRIGHT", -1, -1); bar:SetHeight(3)
  local eyebrow = text(head, 11, SL.mute, "", nil); eyebrow:SetPoint("TOPLEFT", 18, -16)
  local nameT = text(head, 26, SL.text, "", K.TITLEFONT); nameT:SetPoint("TOPLEFT", 18, -32)
  local picT = text(head, 12, SL.mute); picT:SetPoint("TOPLEFT", 18, -66); picT:SetWidth(W0 - 32 - 36 - 290)
  local swA = tex(head, "ARTWORK", {1, 1, 1}); swA:SetSize(14, 14); swA:SetPoint("LEFT", nameT, "RIGHT", 14, 0)
  local swT = tex(head, "ARTWORK", {1, 1, 1}); swT:SetSize(14, 14); swT:SetPoint("LEFT", swA, "RIGHT", 4, 0)
  local bPrev = sbtn(head, "<", 32, 30); local bNext = sbtn(head, ">", 32, 30)
  local bPic = sbtn(head, "Next picture", 120, 30); local bFit = sbtn(head, "Fill", 84, 30)
  bNext:SetPoint("TOPRIGHT", -16, -16); bPrev:SetPoint("RIGHT", bNext, "LEFT", -6, 0)
  bPic:SetPoint("RIGHT", bPrev, "LEFT", -12, 0); bFit:SetPoint("TOPRIGHT", -16, -54)
  -- (3.3.0) the picture on show becomes this theme's background (Settings > General has the same choice)
  o.bUse = sbtn(head, "Use as background", 150, 30); o.bUse:SetPoint("RIGHT", bFit, "LEFT", -6, 0)
  o.head, o.nameT, o.picT, o.eyebrow, o.bPrev, o.bNext, o.bPic, o.bFit = head, nameT, picT, eyebrow, bPrev, bNext, bPic, bFit

  -- the theme's pictures, at the bottom
  local foot = slate(P); foot:SetPoint("BOTTOMLEFT", 16, 16); foot:SetPoint("BOTTOMRIGHT", -16, 16); foot:SetHeight(76)
  foot:SetFrameLevel((P:GetFrameLevel() or 1) + 5)
  local fl = text(foot, 10, SL.mute); fl:SetPoint("TOPLEFT", 16, -10); fl:SetText("PICTURES FOR THIS THEME")
  local sum = text(foot, 11, SL.mute); sum:SetPoint("TOPRIGHT", -16, -10); sum:SetJustifyH("RIGHT")
  o.chips, o.sum = {}, sum
  for i = 1, 5 do
    local c = sbtn(foot, "", 150, 30)
    c:SetPoint("TOPLEFT", 16 + (i - 1) * 156, -32)
    c.dot = tex(c, "ARTWORK", {1, 1, 1}); c.dot:SetSize(8, 8); c.dot:SetPoint("LEFT", 10, 0)
    c.t:ClearAllPoints(); c.t:SetPoint("LEFT", c.dot, "RIGHT", 8, 0); c.t:SetWidth(122); c.t:SetFont(K.FONT, 11, "")
    c.i = i
    c:SetScript("OnClick", function(self) o.pic = self.i; o.draw() end)
    c:SetScript("OnEnter", function(self)
      if not self.p then return end
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:AddLine(self.p.name, 1, 1, 1)
      if self.bgMark then GameTooltip:AddLine("This theme's background", 0.31, 0.88, 0.63) end
      local st = ART.seen[self.p.key] or "maybe"
      GameTooltip:AddLine(STW[st], STC[st][1], STC[st][2], STC[st][3], true)
      GameTooltip:AddLine(self.p.ej and "From the game's Encounter Journal." or ("File " .. self.p.id .. (self.p.path and ("  ·  " .. self.p.path) or "")), 0.7, 0.7, 0.7, true)
      GameTooltip:Show()
    end)
    c:SetScript("OnLeave", K.hideTip)
    c:Hide()
    o.chips[i] = c
  end

  -- fit the picture: Fill crops it to the page, Whole shows all of it with bars
  local function place(p) ART.fit(art, p, W0, H0, o.fill) end

  function o.draw()
    local t = o.list[o.at]
    local A, T0 = t.accent, t.tint
    -- (3.0.0) only the pictures this client has: one it doesn't is left out of the strip (the self-check lists it)
    local all = ART.pictures(t.key)
    local pics = ART.usable(t.key, probeT)
    o.left = #all - #pics
    if o.pic > #pics then o.pic = 1 end
    -- the plain backdrop: the theme's tint, a little lighter at the top
    base:SetColorTexture(T0[1] * 1.6, T0[2] * 1.6, T0[3] * 1.6, 1)
    if CreateColor and base.SetGradient then
      pcall(base.SetGradient, base, "VERTICAL", CreateColor(T0[1] * 0.6, T0[2] * 0.6, T0[3] * 0.6, 1), CreateColor(T0[1] * 2.2, T0[2] * 2.2, T0[3] * 2.2, 1))
    end
    bar:SetColorTexture(A[1], A[2], A[3], 1)
    swA:SetColorTexture(A[1], A[2], A[3], 1); swT:SetColorTexture(T0[1] * 2, T0[2] * 2, T0[3] * 2, 1)
    eyebrow:SetText(string.format("THEME %d OF %d  ·  %s", o.at, #o.list, string.upper(t.group or "")))
    eyebrow:SetTextColor(A[1], A[2], A[3])
    nameT:SetText(t.name)
    -- every picture of this theme is checked as it's listed, so the dots show which are there
    local p = pics[o.pic]
    for i, c in ipairs(o.chips) do
      local q = pics[i]
      c.p = q
      if q then
        local st = ART.probe(q, probeT)
        c.t:SetText(q.name)
        c.dot:SetColorTexture(STC[st][1], STC[st][2], STC[st][3], 1)
        c:Accent(A, i == o.pic)
        c:Show()
      else c:Hide() end
    end
    local st = "no"
    if p then
      local s, val = ART.probe(p, art)
      st = s
      if st == "no" or not val then art:Hide() else art:Show(); place(p) end
    else art:Hide() end
    o.status = st
    local c = STC[st]
    picT:SetText(p and string.format("%s  ·  |cff%02x%02x%02x%s|r", p.name, c[1] * 255, c[2] * 255, c[3] * 255, STW[st])
      or "No loading screen fits this theme yet: plain backdrop")
    local yes = 0
    for _, q in ipairs(pics) do if ART.seen[q.key] == "yes" then yes = yes + 1 end end
    sum:SetText(string.format("%d of %d confirmed in this client%s  ·  scroll to change theme", yes, #pics,
      o.left > 0 and string.format("  ·  %d left out (not in this client)", o.left) or ""))
    bPic:Accent(A, true)
    bPic:SetEnabled(#pics > 1)
    bFit.t:SetText(o.fill and "Fill" or "Whole")
    -- (3.3.0) Use as background: lit when the picture on show is already this theme's background
    local bg = NS.skin.picFor and NS.skin.picFor(t.key, probeT)
    o.inUse = p and bg and bg.key == p.key or false
    o.bUse.t:SetText(o.inUse and "Background" or "Use as background")
    o.bUse:Accent(A, o.inUse)
    o.bUse:SetShown(p and true or false)
    for i, c in ipairs(o.chips) do local q = pics[i]; c.bgMark = (q and bg and q.key == bg.key) and true or false end
  end
  -- a theme opens on its background picture
  local function onBg()
    local t, bg = o.list[o.at], nil
    bg = NS.skin.picFor and NS.skin.picFor(t.key, probeT)
    o.pic = 1
    if bg then for i, q in ipairs(ART.usable(t.key, probeT)) do if q.key == bg.key then o.pic = i end end end
  end
  o.bUse:SetScript("OnClick", function()
    local t = o.list[o.at]
    local q = ART.usable(t.key, probeT)[o.pic]
    if not q then return end
    local cfg = NS.DB().cfg
    cfg.artPick = cfg.artPick or {}
    cfg.artPick[t.key] = q.key
    if NS.skin.theme == t.key and NS.skin.drawArt then NS.skin.drawArt() end
    if NS.__headBar and NS.__headBar.show then NS.__headBar.show() end
    o.draw()
  end)
  local function step(d) o.at = (o.at - 1 + d) % #o.list + 1; onBg(); o.draw() end
  onBg()
  o.step = step
  bPrev:SetScript("OnClick", function() step(-1) end)
  bNext:SetScript("OnClick", function() step(1) end)
  bPic:SetScript("OnClick", function() local n = #ART.usable(o.list[o.at].key, probeT); if n > 0 then o.pic = o.pic % n + 1 end; o.draw() end)
  bFit:SetScript("OnClick", function() o.fill = not o.fill; o.draw() end)
  P:EnableMouseWheel(true)
  P:SetScript("OnMouseWheel", function(_, d) step(d > 0 and -1 or 1) end)
  -- tips
  local function tip(b, t1, t2)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:AddLine(t1, 1, 1, 1); GameTooltip:AddLine(t2, 0.8, 0.8, 0.8, true); GameTooltip:Show() end)
    b:SetScript("OnLeave", K.hideTip)
  end
  tip(bPrev, "Theme", "The theme before this one. Your own theme doesn't change; this page only shows the art.")
  tip(bNext, "Theme", "The next theme: the classes, then places, each A to Z. The mouse wheel steps through them too.")
  tip(o.bUse, "Use as background", "Puts this picture behind the window for this theme. Settings > General has the same choice.")
  tip(bPic, "Next picture", "The next loading screen that could fit this theme. The strip below has them all.")
  tip(bFit, "Fill or Whole", "Fill crops the picture to the page. Whole shows all of it, with bars at the sides.")
  function P:Refresh() o.draw() end
  return o
end

-- (3.0.0) the pictures a theme can use: the ones this client has (or may have), in order; "no" ones are left out
function ART.usable(key, tex)
  local out = {}
  for _, p in ipairs(ART.pictures(key)) do
    local st, val = ART.probe(p, tex)
    if st ~= "no" and val then table.insert(out, p) end
  end
  return out
end
-- (3.0.0) fit a picture to a w x h box: fill crops it, otherwise all of it shows with bars at the sides
function ART.fit(t, p, w, h, fill)
  t:ClearAllPoints(); t:SetPoint("CENTER")
  local sa = p.ej and 2 or (p.wide and 16 / 9 or 4 / 3)
  local pa = w / h
  if fill then
    t:SetSize(w, h)
    if sa > pa then local f = pa / sa; t:SetTexCoord((1 - f) / 2, 1 - (1 - f) / 2, 0, 1)
    else local f = sa / pa; t:SetTexCoord(0, 1, (1 - f) / 2, 1 - (1 - f) / 2) end
  else
    t:SetTexCoord(0, 1, 0, 1)
    if sa > pa then t:SetSize(w, w / sa) else t:SetSize(h * sa, h) end
  end
end

-- (3.0.0) Soft Slate, the look from the 3.0 design canvas: solid slate cards with rounded corners, the Inter font,
-- and the theme's colour as the accent. One white rounded rectangle per corner size (Media\r4, r8, r12, and r4e, r8e,
-- r12e, its 1px outline) is tinted per use and stretched by 9-slice, so six small files cover every card and button.
-- New files in the addon folder need a full game restart: until then SetTexture and SetFont say false, and the window
-- falls back to square cards and the game's own font.
local SK = {media = "Interface\\AddOns\\" .. (ADDON or "Bulwark") .. "\\Media\\", fonts = "Interface\\AddOns\\" .. (ADDON or "Bulwark") .. "\\Fonts\\"}
NS.skin = SK
SK.cards, SK.cardA = {}, 1
SK.slate = {bg = {0.055, 0.075, 0.090}, card = {0.090, 0.125, 0.153}, raised = {0.114, 0.157, 0.192}, inset = {0.043, 0.063, 0.078},
  edge = {0.149, 0.196, 0.235}, text = {0.914, 0.933, 0.949}, mute = {0.620, 0.671, 0.714}}
-- a font from the addon's Fonts folder, or the fallback when the file isn't there yet
function SK.font(file, fallback)
  if SK.probeFS == nil then SK.probeFS = (UIParent and UIParent.CreateFontString) and UIParent:CreateFontString(nil, "OVERLAY") or false end
  local path = SK.fonts .. file
  if SK.probeFS and SK.probeFS:SetFont(path, 12, "") == false then SK.fontMissing = true; return fallback end
  return path
end
-- the corner size for a height: r12 for cards, r8 for buttons and short cards, r4 under 20 high
function SK.radius(r, h)
  if h and h < 20 then return 4 end
  if h and h < 32 and r > 8 then return 8 end
  return r
end
-- anchors: the whole parent, or pad = {left, top, right, bottom} offsets from its corners
function SK.place(t, pad)
  if pad then t:SetPoint("TOPLEFT", pad[1], pad[2]); t:SetPoint("BOTTOMRIGHT", pad[3], pad[4]) else t:SetAllPoints() end
end
function SK.tint(t, r, g, b, a) t:SetVertexColor(r, g, b, a or 1) end
-- a rounded shape on parent, tinted c at alpha a; edge: the outline only. Returns the texture (its SetColorTexture
-- tints it, as callers recolour flat ones), or for a flat fallback a plain colour, or nil for an outline then
function SK.shape(parent, layer, c, a, r, edge, sub, pad)
  r = r or 12
  local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
  local file = SK.media .. "r" .. r .. (edge and "e" or "")
  if SK.flat or t:SetTexture(file) == false then
    SK.flat = true
    if edge then t:Hide(); return nil end
    t:SetColorTexture(c[1], c[2], c[3], a or c[4] or 1)
    SK.place(t, pad)
    return t, true
  end
  local m = r + 2
  if SK.native == nil then SK.native = t.SetTextureSliceMargins and true or false end
  if not SK.native then return SK.nine(parent, layer, file, m, c, a, sub, t, pad) end
  t:SetTextureSliceMargins(m, m, m, m)
  if t.SetTextureSliceMode then t:SetTextureSliceMode(0) end
  SK.place(t, pad)
  t.SetColorTexture = SK.tint
  t:SetColorTexture(c[1], c[2], c[3], a or c[4] or 1)
  return t
end
-- clients without 9-slice: nine pieces of the same file. The middle one stands for all nine (colour, alpha, shown)
function SK.nine(parent, layer, file, m, c, a, sub, mid, pad)
  local o = SK.o
  if not o then o = {vc = mid.SetVertexColor, al = mid.SetAlpha, sh = mid.Show, hi = mid.Hide}; SK.o = o end
  local u = m / 64
  local cut = {{0, u}, {u, 1 - u}, {1 - u, 1}}
  local P = {}
  for row = 1, 3 do
    for col = 1, 3 do
      local t = mid
      if not (row == 2 and col == 2) then t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub); t:SetTexture(file) end
      t:SetTexCoord(cut[col][1], cut[col][2], cut[row][1], cut[row][2])
      P[(row - 1) * 3 + col] = t
    end
  end
  local x1, y1, x2, y2 = 0, 0, 0, 0
  if pad then x1, y1, x2, y2 = pad[1], pad[2], pad[3], pad[4] end
  P[1]:SetPoint("TOPLEFT", x1, y1); P[3]:SetPoint("TOPRIGHT", x2, y1)
  P[7]:SetPoint("BOTTOMLEFT", x1, y2); P[9]:SetPoint("BOTTOMRIGHT", x2, y2)
  for _, i in ipairs({1, 3, 7, 9}) do P[i]:SetSize(m, m) end
  for _, s in ipairs({{2, 1, "TOPRIGHT", 3, "BOTTOMLEFT"}, {4, 1, "BOTTOMLEFT", 7, "TOPRIGHT"}, {5, 1, "BOTTOMRIGHT", 9, "TOPLEFT"},
    {6, 3, "BOTTOMLEFT", 9, "TOPRIGHT"}, {8, 7, "TOPRIGHT", 9, "BOTTOMLEFT"}}) do
    P[s[1]]:SetPoint("TOPLEFT", P[s[2]], s[3]); P[s[1]]:SetPoint("BOTTOMRIGHT", P[s[4]], s[5])
  end
  mid.pieces = P
  mid.SetColorTexture = function(self, r, g, b, al) for _, p in ipairs(self.pieces) do o.vc(p, r, g, b, al or 1) end end
  mid.SetVertexColor = mid.SetColorTexture
  mid.SetAlpha = function(self, al) for _, p in ipairs(self.pieces) do o.al(p, al) end end
  mid.Show = function(self) for _, p in ipairs(self.pieces) do o.sh(p) end end
  mid.Hide = function(self) for _, p in ipairs(self.pieces) do o.hi(p) end end
  mid.SetShown = function(self, on) if on then self:Show() else self:Hide() end end
  mid.SetAllPoints = function() end
  mid:SetColorTexture(c[1], c[2], c[3], a or c[4] or 1)
  return mid
end

local function build()
local D, I = NS.D, NS.I
local PINK, GOLD, RED, GREEN, GREY = "|cfff48cba", "|cffffd35a", "|cffff6b7f", "|cff4fe0a0", "|cffaaaaaa"
-- (3.0.0) Inter for text and titles (Fonts\Inter-*.ttf, SIL Open Font License); the game's fonts until it's there
local FONT = SK.font("Inter-Regular.ttf", STANDARD_TEXT_FONT or "Fonts\\FRIZQT__.TTF")
local TITLEFONT = SK.font("Inter-SemiBold.ttf", "Fonts\\MORPHEUS.TTF")

-- palette, from the theme
local TH = NS.themeOf(NS.DB() and NS.DB().cfg.theme)
local A, T0 = TH[3], TH[4]
local function mul(c, f, a) return {math.min(1, c[1] * f), math.min(1, c[2] * f), math.min(1, c[3] * f), a or 1} end
-- (3.0.0) Soft Slate: slate surfaces for every theme; the theme gives the accent (line) and the art behind the window.
-- edge is the cards' neutral outline, deep the inset wells, ink the text on an accent fill (dark on a light accent)
local S = SK.slate
local C = {
  bg = mul(S.bg, 1), head = mul(S.card, 1), head2 = mul(S.card, 1),
  card = mul(S.card, 1), card2 = mul(S.raised, 1), deep = mul(S.inset, 1), edge = mul(S.edge, 1), line = {A[1], A[2], A[3]},
  ink = (A[1] * 0.299 + A[2] * 0.587 + A[3] * 0.114) > 0.5 and {0.063, 0.086, 0.102} or {1, 1, 1},
  gold = {1, 0.83, 0.35}, text = mul(S.text, 1), mute = mul(S.mute, 1), red = {1, 0.42, 0.5}, green = {0.31, 0.88, 0.63},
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
-- (3.0.0) a rounded slate fill and its outline on f, as f.bg and f.edges like the flat ones (callers recolour them
-- the same way); square ones with a 1px border before the restart that brings the shapes in
local function dress(f, c, a, ec, ea, r)
  f.bg = SK.shape(f, "BACKGROUND", c, a, r)
  local e = SK.shape(f, "BORDER", ec, ea, r, true)
  if e then f.edges = {e} else border(f, ec, ea) end
  return f
end
local function card(parent, w, h, c)
  local f = CreateFrame("Frame", nil, parent)
  if w then f:SetSize(w, h) end
  -- (3.3.0) cards let the art through a little (Settings > General > Game art); SK.applyLevel keeps them in step
  dress(f, c or C.card, SK.cardA, C.edge, 1, SK.radius(12, h))
  if f.bg then SK.cards[#SK.cards + 1] = {f, f.bg, c or C.card} end
  return f
end
local function label(parent, s)
  local t = text(parent, 10, C.mute, "", nil)
  t:SetText(string.upper(s))
  return t
end
-- a button: raised slate, or (primary, or on) the accent with ink-coloured text
local function button(parent, txt, w, h, primary)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(w, h or 24)
  local r = SK.radius(8, h or 24)
  dress(b, primary and C.line or C.card2, nil, primary and C.line or C.edge, 1, r)
  b.hl = SK.shape(b, "HIGHLIGHT", {1, 1, 1}, 0.07, r)
  b.t = text(b, 12, primary and C.ink or C.text, "")
  b.t:SetPoint("CENTER")
  b.t:SetText(txt)
  b:SetScript("OnMouseDown", function(self) if self:IsEnabled() then self.t:SetPoint("CENTER", 1, -1) end end)
  b:SetScript("OnMouseUp", function(self) self.t:SetPoint("CENTER") end)
  function b:SetLabel(s) self.t:SetText(s) end
  function b:SetOn(on)
    self.on = on
    local c = on and C.line or C.card2
    self.bg:SetColorTexture(c[1], c[2], c[3], 1)
    setBorder(self, on and C.line or C.edge, 1)
    local tc = on and C.ink or C.text
    self.t:SetTextColor(tc[1], tc[2], tc[3])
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
    thumb:SetPoint("TOPRIGHT", sf, "TOPRIGHT", sf.tx or -1, -((sf:GetVerticalScroll() or 0) / (ch - vh)) * (vh - th))
  end
  sf:EnableMouseWheel(true)
  sf:SetScript("OnMouseWheel", function(self, delta)
    local max = math.max(0, (child:GetHeight() or 0) - (self:GetHeight() or 0))
    self:SetVerticalScroll(math.max(0, math.min(max, (self:GetVerticalScroll() or 0) - delta * 48)))
    update()
  end)
  function sf:SetContentHeight(v) child:SetHeight(math.max(1, v)); local max = math.max(0, v - (self:GetHeight() or h)); if (self:GetVerticalScroll() or 0) > max then self:SetVerticalScroll(max) end; update() end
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
border(win, C.edge, 1, "OVERLAY")
-- (3.0.0) the theme's art behind the window (SK.drawArt, below): the picture, and a slate shade over the body so the
-- cards stay easy to read; the header shows it brightest, like a banner
SK.art = win:CreateTexture(nil, "BACKGROUND", nil, 1)
SK.shade = tex(win, "BACKGROUND", C.bg, 0.55)
SK.shade:SetDrawLayer("BACKGROUND", 2)
SK.shade:SetPoint("TOPLEFT", 0, -HEAD); SK.shade:SetPoint("BOTTOMRIGHT")
-- (3.3.0) what Themes.lua's dropdowns and the art strength need from the window
SK.C, SK.btn, SK.tex, SK.text, SK.win, SK.FONT, SK.theme, SK.dress = C, button, tex, text, win, FONT, TH[1], dress

-- header
local head = CreateFrame("Frame", nil, win)
head:SetPoint("TOPLEFT"); head:SetPoint("TOPRIGHT")
head:SetHeight(HEAD)
local hbg = tex(head, "BACKGROUND", C.head)
hbg:SetAllPoints()
SK.hbg = hbg
local hline = tex(head, "ARTWORK", C.line, 0.6)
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
local title = text(head, 36, C.text, "", TITLEFONT)
NS.brandFont(title, 36)
title:SetPoint("TOPLEFT", crest, "TOPRIGHT", 14, 6)
title:SetText(NS.BRAND.name)
local sub = text(head, 12, C.mute)
sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 4, -1)
sub:SetText(NS.BRAND.sub)
NS.__titleSub = sub
local close = CreateFrame("Button", nil, head)
close:SetSize(28, 28)
close:SetPoint("TOPRIGHT", -10, -10)
dress(close, C.card2, nil, C.edge, 1, 8)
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
-- (3.0.0) the theme's art: the first of its loading screens this client has (the Theme art page lists them all),
-- brightest behind the header, under a slate shade behind the sidebar and pages. Settings > General turns it off;
-- then the window is plain slate
-- (3.3.0) the picture you chose for the theme (Settings or the Theme art page) comes first; how strongly it shows is
-- Settings > General > Game art (Off, Soft, Medium, Strong)
function SK.drawArt()
  local A0, p = NS.themeArt, nil
  if A0 and SK.level() > 0 then
    p = SK.picFor(TH[1], SK.art)
    if p then A0.probe(p, SK.art) end
  end
  SK.pic = p
  local c, grad = C.head, CreateColor and hbg.SetGradient
  if p then A0.fit(SK.art, p, W, H, true); c = C.bg end
  SK.art:SetShown(p and true or false); SK.shade:SetShown(p and true or false)
  if grad then
    hbg:SetColorTexture(1, 1, 1, 1)
    pcall(hbg.SetGradient, hbg, "HORIZONTAL", CreateColor(c[1], c[2], c[3], p and 0.92 or 1), CreateColor(c[1], c[2], c[3], p and 0.25 or 1))
  else hbg:SetColorTexture(c[1], c[2], c[3], p and 0.7 or 1) end
  SK.applyLevel()
end
SK.drawArt()

-- sidebar
local side = CreateFrame("Frame", nil, win)
side:SetPoint("TOPLEFT", 0, -HEAD)
side:SetPoint("BOTTOMLEFT")
side:SetWidth(SBW)
-- (3.0.0) a slate card down the left, inset from the window's edges so the art shows round it
SK.sbg = SK.shape(side, "BACKGROUND", C.head2, 1, 12, nil, nil, {10, -10, -2, 12})
SK.sline = SK.shape(side, "BORDER", C.edge, 1, 12, true, nil, {10, -10, -2, 12})
SK.cards[#SK.cards + 1] = {side, SK.sbg, C.head2}

-- (3.0.0) a sidebar entry's look: a rounded pill in the accent (14%) when it's the open page, a short accent mark
-- at its left, and a faint pill under the mouse
function SK.navItem(b)
  b.sel = SK.shape(b, "BACKGROUND", C.line, 0.14, 8, nil, nil, {14, -2, -10, 2}); b.sel:Hide()
  b.mark = tex(b, "ARTWORK", C.line); b.mark:SetPoint("LEFT", 14, 0); b.mark:SetSize(3, 16); b.mark:Hide()
  SK.shape(b, "HIGHLIGHT", {1, 1, 1}, 0.05, 8, nil, nil, {14, -2, -10, 2})
end
-- the sidebar's headers, pages and specs scroll inside it (mouse wheel) when they don't fit the window. (3.3.0) The
-- list sits inside the sidebar card, so entries scroll out of sight at its edges, not past them; its thumb too
local navSF, navC = scroller(side, SBW, H - HEAD - 26)
navSF:SetPoint("TOPLEFT", 0, -12)
navSF.tx = -6
local pages, navs = {}, {}
local current
local function showPage(key)
  current = key
  for k, p in pairs(pages) do p:SetShown(k == key) end
  for k, b in pairs(navs) do
    local on = k == key or (k == "sets" and NS.SETPAGE and NS.SETPAGE[key] ~= nil)
    b.mark:SetShown(on); b.sel:SetShown(on)
    local c = on and C.line or C.text
    b.t:SetTextColor(c[1], c[2], c[3])
  end
  NS.DB().cfg.tab = key
  -- (2.9.88) the Sets tabs: over every set page; the last one picked is where Sets opens
  if NS.setStrip then NS.setStrip(key) end
  if NS.SETPAGE and NS.SETPAGE[key] then NS.DB().cfg.setsTab = key end
  if pages[key] and pages[key].Refresh then pages[key]:Refresh() end
  if key ~= "talents" and NS.talentsPage and NS.talentsPage.drawSide then NS.talentsPage.drawSide() end
end
-- the sidebar stacks its headers, pages and sub-entries (Talents' specs) in order; navLayout places them again
-- when a sub-list grows or shrinks
local navOrder = {}
-- a sidebar header: (3.0.0) small and bold in the theme's accent, with a faint line running to the card's edge
local function navHeader(s)
  local l = text(navC, 11, C.line, "", TITLEFONT)
  l:SetText(s)
  local ln = tex(navC, "ARTWORK", C.edge, 1); ln:SetHeight(1)
  ln:SetPoint("LEFT", l, "RIGHT", 8, 0); ln:SetPoint("RIGHT", side, "RIGHT", -16, 0)
  l.line = ln
  table.insert(navOrder, {"header", l})
end
NS.__navHeaders = function()
  local out = {}
  for _, e in ipairs(navOrder) do if e[1] == "header" then table.insert(out, e[2]) end end
  return out
end
NS.pageList = {}
-- (2.9.88) the sidebar's entries by key, so its order can be set once everything is built (navOrder at the end)
local navEntry = {}
local STRIPH = 36
local function addPage(key, name, icon, opts)
  opts = opts or {}
  table.insert(NS.pageList, {key, name, icon, opts.hidden and true or nil})
  if opts.hidden then
    local p = CreateFrame("Frame", nil, win)
    p:SetPoint("TOPLEFT", MX, MY - (opts.strip and STRIPH or 0))
    p:SetSize(MW, MH - (opts.strip and STRIPH or 0))
    p:Hide()
    pages[key] = p
    return p, MH - (opts.strip and STRIPH or 0)
  end
  local b = CreateFrame("Button", nil, navC)
  b:SetSize(SBW - 1, 34)
  table.insert(navOrder, {"page", b})
  SK.navItem(b)
  -- (3.2.0) opts.sub: a sub-entry under the page before it (Librams and Arcanums under Enchanting), set in
  b.icon = itemIcon(b, opts.sub and 18 or 24)
  b.icon:SetPoint("LEFT", opts.sub and 38 or 24, 0)
  b.icon:SetItem(icon, 0)
  b.icon:EnableMouse(false)
  b.t = text(b, opts.sub and 12 or 13, C.text)
  b.t:SetPoint("LEFT", b.icon, "RIGHT", 10, 0)
  b.t:SetText(name)
  -- (3.3.0) a name stays inside the sidebar card: a long one ("Librams and Arcanums") steps down a size, then trims
  SK.fitNav(b.t, SBW - 16 - (opts.sub and 66 or 58), opts.sub and 12 or 13)
  b:SetScript("OnClick", function() showPage(key) end)
  navs[key] = b
  navEntry[key] = navOrder[#navOrder]
  local p = CreateFrame("Frame", nil, win)
  p:SetPoint("TOPLEFT", MX, MY)
  p:SetSize(MW, MH)
  p:Hide()
  pages[key] = p
  return p
end

local function addSub(key)
  local f = CreateFrame("Frame", nil, navC)
  f:SetSize(SBW - 1, 1)
  f.h = 0
  table.insert(navOrder, {"sub", f})
  if key then navEntry[key] = navOrder[#navOrder] end
  return f
end
-- sidebar summary: now and with your plan, for your goal (Defense, hit or healing)
local sum = card(side, SBW - 36, 176, C.deep)
sum:SetPoint("BOTTOMLEFT", 18, 20)
local function navLayout()
  local y = -2
  for _, e in ipairs(navOrder) do
    local f = e[2]
    f:ClearAllPoints()
    if e[1] == "header" then f:SetPoint("TOPLEFT", 26, y - 8); y = y - 28
    elseif e[1] == "page" then f:SetPoint("TOPLEFT", 0, y); y = y - 36
    else f:SetPoint("TOPLEFT", 0, y); f:SetShown((f.h or 0) > 0); y = y - (f.h or 0) end
  end
  local room = H - HEAD - 26
  NS.__navBottom, NS.__navRoom = -y, room
  -- the summary steps aside when a long list of specs needs its room; past the card's bottom, the list scrolls
  sum:SetShown(-y + 190 <= room)
  navSF:SetContentHeight(-y + 4)
  navSF.over = -y + 4 > room
end
NS.__navScroll = function() return navSF end
local sumRows = {}
for i, s in ipairs({"Equipped", "Your plan"}) do
  local y = -12 - (i - 1) * 76
  local l = label(sum, s); l:SetPoint("TOPLEFT", 12, y)
  local v = text(sum, 24, C.text, "OUTLINE"); v:SetPoint("TOPLEFT", 10, y - 14)
  local cap = text(sum, 11, C.mute); cap:SetPoint("BOTTOMLEFT", v, "BOTTOMRIGHT", 4, 3)
  local b = bar(sum, SBW - 60, 5); b:SetPoint("TOPLEFT", 12, y - 46)
  local vd = text(sum, 10, C.mute); vd:SetPoint("TOPLEFT", 12, y - 56)
  sumRows[i] = {v = v, cap = cap, b = b, vd = vd, l = l}
end

-- ---------------------------------------------------------------- stats: what you wear, and your plan projected from it
local CH = {} -- the Character page's parts (filled in below)
local function projected(live, m)
  -- "wear": your live numbers as they are (no swaps), with the same fields filled in
  local wear = m ~= "plan"
  local a, b = {}, {}
  -- with enchants: what you wear has its own (in your live numbers), the plan takes your planned ones
  if not wear then local eq, en = NS.equippedKeys(); a, b = NS.itemTotals(eq, en), NS.itemTotals(NS.DB().plan, NS.DB().ench) end
  -- talents and Kings that scale a stat (Divine Strength, Toughness...): +10 Strength on items is +11 on you.
  -- The plan is the picked spec's: its own talents (a saved spec, or your other game spec) scale your stats in place
  -- of the talents you have now, so the sim's gains and losses count them (W: now, M: the plan's)
  local W = NS.statMult and NS.statMult() or {}
  local M = W
  if not wear and NS.statMult and NS.selectedSpec then
    local sp = NS.selectedSpec()
    if sp and sp.ranks and not (sp.kind == "game" and sp.active) then M = NS.statMult(sp.ranks) end
  end
  local LL = live.live or {}
  local BASE = {sr = LL.str, ag = LL.agi, st = LL.sta, ["in"] = LL.int, sv = LL.spi}
  local function ratio(k) return (M[k] or 1) / (W[k] or 1) end
  local function d(k)
    local v = ((b[k] or 0) - (a[k] or 0)) * (M[k] or 1)
    if M ~= W and BASE[k] then v = v + BASE[k] * (ratio(k) - 1) end
    -- (2.9.63) the spec's flat talents (Anticipation's Defense...) in place of the ones you have now
    if M ~= W then v = v + ((M.add or {})[k] or 0) - ((W.add or {})[k] or 0) end
    return v
  end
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
  t.ex = (live.ex or 0) + d("ex")
  t.hp = live.hp * ratio("hp") + (d("st") * ((UnitHPPerStamina and UnitHPPerStamina("player")) or 15) + d("hp")) * (M.hp or 1)
  -- armor from items (not from Agility) follows the spec's armor talents (Toughness)
  t.armor = live.armor + d("ar") + d("ba") + math.max(0, live.armor - 2 * (LL.agi or 0)) * (ratio("ar") - 1)
  local L = NS.DB().cfg.boss
  t.dr = NS.Live.armorDR(t.armor, L)
  t.ehp = math.floor(t.hp / (1 - t.dr / 100))
  t.holy = live.holy + d("sp") + d("hd")
  local L = live.live or {}
  t.sta, t.str, t.agi, t.int, t.spi = (L.sta or 0) + d("st"), (L.str or 0) + d("sr"), (L.agi or 0) + d("ag"), (L.int or 0) + d("in"), (L.spi or 0) + d("sv")
  t.ap = (L.ap or 0) + d("ap") + 2 * d("sr")
  t.bv = (L.bv or 0) + d("bv") + math.floor(((L.str or 0) + d("sr")) / 20) - math.floor((L.str or 0) / 20)
  t.mp5 = (L.regenIn or 0) * 5 + d("mp")
  t.spellHit = (L.spellHit or live.hit or 0) + d("hi")
  t.heal = (L.heal or 0) + d("hl")
  t.mana = (L.mana or 0) * ratio("mana") + d("in") * 15 * (M.mana or 1)
  t.mcrit = (L.mcrit or 0) + d("cr") + d("ag") / 19.8
  t.scrit = (L.scrit or 0) + d("cr") + d("in") / 59.9
  -- (3.8.2) ranged attack power and ranged haste, so the sheet's ranged tiles show the sim's change: Agility gives
  -- hunters, rogues and warriors 1 ranged attack power; haste rating and attack speed (Arcanum of Rapidity) speed up shots
  local RAGI = {HUNTER = 1, ROGUE = 1, WARRIOR = 1}
  t.rap = (L.rap or 0) + d("rap") + d("ap") + d("ag") * (RAGI[select(2, UnitClass("player")) or ""] or 0)
  t.rhaste = (L.rhaste or 0) + d("hs") + d("mhs")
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

-- ---------------------------------------------------------------- toolkit for the pages Sheet.lua and Talents.lua build
local kit = {tex = tex, border = border, setBorder = setBorder, text = text, card = card, label = label, button = button,
  backdrop = function(...) return SK.backdrop(...) end,
  dress = dress, shape = SK.shape, radius = SK.radius,
  bar = bar, itemIcon = itemIcon, scroller = scroller, iconOf = iconOf, qhex = qhex, num = num, hideTip = hideTip,
  showItemTip = showItemTip, C = C, FONT = FONT, TITLEFONT = TITLEFONT, SWING = SWING, QCOL = QCOL, PINK = PINK}
NS.kit = kit
-- search (Extras.lua): items, pages, goals, dungeons and bosses, from the header
-- the header's tools, right of the search: the theme (< name >, applies on a reload) and Reload UI
do
  local _, sbox = false, nil
  if NS.buildSearch then _, sbox = pcall(NS.buildSearch, head, title, kit) end
  local HB = {}
  NS.__headBar = HB
  local function tip(b, head1, line)
    b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(head1); GameTooltip:AddLine(line(), 0.8, 0.8, 0.8, true); GameTooltip:Show() end)
    b:SetScript("OnLeave", hideTip)
  end
  -- (3.3.0) the theme: a dropdown (classes, then places, each with its colour and picture), not < and > arrows
  local function idx()
    local k, order = NS.DB().cfg.theme or "paladin", NS.themeOrder()
    for i, e in ipairs(order) do if e[1][1] == k then return i, order end end
    for i, e in ipairs(order) do if e[1][1] == "paladin" then return i, order end end
    return 1, order
  end
  HB.name = SK.dropBtn(head, 150, 22)
  if type(sbox) == "table" then HB.name:SetPoint("LEFT", sbox, "RIGHT", 16, 0) else HB.name:SetPoint("LEFT", title, "RIGHT", 28, 0) end
  HB.reload = button(head, "Reload UI", 80, 22); HB.reload:SetPoint("LEFT", HB.name, "RIGHT", 10, 0)
  HB.reload.t:SetFont(FONT, 11, "")
  -- the theme you picked, in its own colour; Reload UI lights up when it differs from the one the window was built in
  function HB.show()
    local i, order = idx()
    local t = order[i][1]
    HB.name:Pick(t)
    -- the button fits the theme's name ("Forsaken (Undead paladin)" ran over the arrows at a fixed 100)
    local tw = HB.name.t.GetStringWidth and HB.name.t:GetStringWidth()
    HB.name:SetWidth(math.max(120, math.min(230, (type(tw) == "number" and tw or #t[2] * 6) + 46)))
    HB.changed = t[1] ~= TH[1]
    HB.reload:SetOn(HB.changed)
    HB.reload:SetLabel(HB.changed and "Reload to apply" or "Reload UI")
    HB.reload:SetWidth(HB.changed and 104 or 80)
    if HB.showArt then HB.showArt() end
    if NS.__themeShow then NS.__themeShow() end
  end
  function HB.step(d)
    local i, order = idx()
    i = (i - 1 + d) % #order + 1
    NS.DB().cfg.theme = order[i][1][1]
    HB.show()
  end
  SK.headArt(HB, head) -- (3.7.0) the art dropdown, under the theme dropdown (Themes.lua)
  HB.name:SetScript("OnClick", function(self) SK.openThemeMenu(self, HB.show) end)
  HB.name:EnableMouseWheel(true)
  HB.name:SetScript("OnMouseWheel", function(_, d) HB.step(d > 0 and -1 or 1) end)
  HB.reload:SetScript("OnClick", function() if ReloadUI then ReloadUI() end end)
  -- (2.9.88) Settings: a cog right of Reload UI (Settings left the sidebar)
  HB.cog = button(head, "", 24, 22); HB.cog:SetPoint("LEFT", HB.reload, "RIGHT", 4, 0)
  HB.cog.ic = HB.cog:CreateTexture(nil, "ARTWORK"); HB.cog.ic:SetSize(16, 16); HB.cog.ic:SetPoint("CENTER")
  HB.cog.ic:SetTexture("Interface\\Icons\\INV_Misc_Gear_01"); HB.cog.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  HB.cog:SetScript("OnClick", function() if NS.ui then NS.ui.open("settings") end end)
  tip(HB.cog, "Settings", function() return "What Leon's Academy shows, ranks and counts. /lab settings opens it too." end)
  tip(HB.name, "Theme", function() return "Click to pick a theme: a class colour, or a place from Forever's world, each with its game art. The mouse wheel steps through them. It applies after a reload." end)
  tip(HB.reload, "Reload UI", function() return HB.changed and "Reloads the interface so the window is built in your new theme." or "Reloads the interface, the same as /reload." end)
  -- (3.8.0) Comment and Report issue: two small buttons under the close button, at the header's right. The game can't
  -- open a web browser, so each opens a small box with the address picked out, ready for Ctrl+C
  NS.LINKS = NS.LINKS or {
    -- the CurseForge project's own address by its id (the TOC's X-Curse-Project-ID); it opens the project page
    comment = "https://www.curseforge.com/projects/1866211",
    issues = "https://github.com/geckoz3/bulwark-leons-theory-crafting-academy/issues",
  }
  HB.LINK = {
    comment = {"Comment on CurseForge", "Leave a comment, a rating or an idea on Leon's Academy's CurseForge page. Its Comments tab is at the top of the page.", "comment"},
    issue = {"Report an issue on GitHub", "Found a bug, or want something added? Open a new issue on Leon's Academy's GitHub page. A screenshot helps.", "issues"},
  }
  function HB.linkBox(kind)
    local L = HB.LINK[kind]
    if not L then return end
    local f = HB.box
    if not f then
      f = CreateFrame("Frame", "LeonsAcademyLink", UIParent)
      f:SetSize(440, 176); f:SetPoint("CENTER", 0, 120); f:SetFrameStrata("FULLSCREEN_DIALOG"); f:EnableMouse(true)
      f:SetClampedToScreen(true); f:Hide()
      dress(f, C.card, 1, C.edge, 1, SK.radius(12, 176))
      if UISpecialFrames then table.insert(UISpecialFrames, "LeonsAcademyLink") end
      f.title = text(f, 15, C.line, "")
      f.title:SetPoint("TOPLEFT", 18, -16)
      f.help = text(f, 11, C.mute)
      f.help:SetPoint("TOPLEFT", 18, -42); f.help:SetWidth(404); f.help:SetWordWrap(true)
      f.edit = CreateFrame("EditBox", nil, f)
      f.edit:SetSize(404, 26); f.edit:SetPoint("TOPLEFT", 18, -84)
      f.edit:SetFont(FONT, 12, ""); f.edit:SetAutoFocus(false); f.edit:SetTextInsets(8, 8, 0, 0)
      f.edit:SetTextColor(C.text[1], C.text[2], C.text[3])
      dress(f.edit, C.card2, 1, C.line, 0.5, 6)
      -- the address can't be typed over: any change puts it back, picked out again
      f.edit:SetScript("OnTextChanged", function(self)
        if f.url and self:GetText() ~= f.url then self:SetText(f.url); self:HighlightText() end
      end)
      f.edit:SetScript("OnEditFocusGained", function(self) self:HighlightText() end)
      f.edit:SetScript("OnMouseUp", function(self) self:HighlightText() end)
      f.edit:SetScript("OnEscapePressed", function() f:Hide() end)
      f.edit:SetScript("OnEnterPressed", function() f:Hide() end)
      f.hint = text(f, 10, C.mute)
      f.hint:SetPoint("TOPLEFT", f.edit, "BOTTOMLEFT", 2, -8)
      f.hint:SetText("Press Ctrl+C to copy it, then paste it into your web browser.")
      f.done = button(f, "Done", 72, 22)
      f.done.t:SetFont(FONT, 11, "")
      f.done:SetPoint("BOTTOMRIGHT", -14, 12)
      f.done:SetScript("OnClick", function() f:Hide() end)
      f:SetScript("OnHide", function() f.edit:ClearFocus() end)
      HB.box = f
    end
    f.kind, f.url = kind, NS.LINKS[L[3]]
    f.title:SetText(L[1]); f.help:SetText(L[2])
    f:Show()
    f.edit:SetText(f.url); f.edit:SetFocus(); f.edit:HighlightText()
    return f
  end
  HB.issue = button(head, "Report issue", 84, 20)
  HB.issue:SetPoint("TOPRIGHT", close, "BOTTOMRIGHT", 0, -6)
  HB.comment = button(head, "Comment", 66, 20)
  HB.comment:SetPoint("RIGHT", HB.issue, "LEFT", -6, 0)
  for _, b in ipairs({HB.comment, HB.issue}) do
    b.t:SetFont(FONT, 10, ""); b:SetFrameLevel((head:GetFrameLevel() or 1) + 5)
  end
  HB.comment:SetScript("OnClick", function() HB.linkBox("comment") end)
  HB.issue:SetScript("OnClick", function() HB.linkBox("issue") end)
  tip(HB.comment, "Comment on CurseForge", function() return "Shows the address of Leon's Academy's CurseForge page, ready to copy. Comments, ratings and ideas go there." end)
  tip(HB.issue, "Report an issue on GitHub", function() return "Shows the address of Leon's Academy's GitHub issues page, ready to copy. Report a bug or ask for a feature there." end)
  HB.show()
end

-- ---------------------------------------------------------------- Character
local P1 = addPage("char", "Character", "Interface\\Icons\\INV_Helmet_03")
-- (2.9.33) Profiles, right under Character (GearSets.lua builds it): your character's profiles and the other classes
if NS.makeProfilesPage then
  local pp = addPage("profiles", "Profiles", "Interface\\Icons\\INV_Misc_GroupNeedMore")
  NS.makeProfilesPage(kit, pp, MW, MH)
end
-- (2.9.40) Sim, under Profiles: every class to sim, yours included
if NS.makeSimPage then
  local psim = addPage("simclasses", "Sim", "Interface\\Icons\\Spell_Holy_MindVision")
  NS.makeSimPage(kit, psim, MW, MH)
end
-- (2.9.25) Enchanting, right under Character (Enchanting.lua builds it; a new file needs a full restart)
if NS.makeEnchantPage then
  local pen = addPage("enchanting", "Enchanting", "Interface\\Icons\\Trade_Engraving")
  NS.makeEnchantPage(kit, pen, MW, MH)
end
-- (3.2.0) Librams and Arcanums, under Enchanting: the Dire Maul arcanums and the lesser ones (Enchanting.lua)
if NS.makeArcanumsPage then
  local parc = addPage("arcanums", "Librams and Arcanums", "Interface\\Icons\\INV_Misc_Book_07", {sub = true})
  local okA, eA = pcall(NS.makeArcanumsPage, kit, parc, MW, MH)
  if not okA and NS.report then NS.report("librams and arcanums page", eA) end
end
-- (2.9.89) Professions: every profession, its recipes and what you know (Enchanting.lua)
if NS.makeProfessionsPage then
  local ppr = addPage("professions", "Professions", "Interface\\Icons\\Trade_BlackSmithing")
  NS.makeProfessionsPage(kit, ppr, MW, MH)
end
local mode = "wear"
local sel = "head"

local doll = card(P1, 452, MH, C.card)
doll:SetPoint("TOPLEFT")
local who = text(doll, 16, C.line, "", TITLEFONT)
who:SetPoint("TOPLEFT", 16, -12)
local who2 = text(doll, 11, C.mute)
who2:SetPoint("TOPLEFT", who, "BOTTOMLEFT", 0, -3)
-- Gear set: the Equipment Manager set you have on, as the character screen's Equipment tab shows it
CH.gs = text(doll, 11, C.text)
CH.gs:SetPoint("TOPLEFT", who2, "BOTTOMLEFT", 0, -3)
CH.gs:SetWidth(360); CH.gs:SetJustifyH("LEFT"); CH.gs:SetWordWrap(false)
CH.gsHit = CreateFrame("Frame", nil, doll)
CH.gsHit:SetAllPoints(CH.gs)
CH.gsHit:EnableMouse(true)
CH.gsHit:SetScript("OnEnter", function(self)
  local sets = NS.Live.gearSets() or {}
  GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
  GameTooltip:SetText("Gear sets")
  if #sets == 0 then GameTooltip:AddLine("No sets saved. Make one on the character screen's Equipment tab.", 1, 1, 1, true) end
  for _, g in ipairs(sets) do
    local st = g.on and (GREEN .. "wearing it|r") or NS.Live.setState(g, RED)
    GameTooltip:AddDoubleLine((g.icon and ("|T" .. g.icon .. ":14|t ") or "") .. g.name, st, 1, 1, 1, 0.8, 0.8, 0.8)
  end
  GameTooltip:AddLine("Read from the game's Equipment Manager. Leon's Academy remembers each set's pieces, so a piece in your bank stays in its set.", 0.6, 0.6, 0.6, true)
  GameTooltip:Show()
end)
CH.gsHit:SetScript("OnLeave", hideTip)
function CH.gearSetLine()
  local sets = NS.Live.gearSets()
  CH.gs:SetShown(sets ~= nil); CH.gsHit:SetShown(sets ~= nil)
  if not sets then return end
  if #sets == 0 then CH.gs:SetText(GREY .. "Gear set: none saved|r"); return end
  local on, other = {}, {}
  for _, g in ipairs(sets) do
    if g.on then table.insert(on, GREEN .. g.name .. "|r")
    else table.insert(other, (g.lost > 0 and RED or GREY) .. g.name .. "|r") end
  end
  CH.gs:SetText("Gear set: " .. (#on > 0 and table.concat(on, " / ") or (GREY .. "none fully on|r"))
    .. (#other > 0 and (GREY .. "  ·  also |r" .. table.concat(other, GREY .. ", |r")) or ""))
end
-- Equipped or Theory (the plan, the gear your sim picks): the old Set view is gone
local bPlan = button(doll, "Theory", 64, 22)
bPlan:SetPoint("TOPRIGHT", -14, -14)
local bWear = button(doll, "Equipped", 70, 22)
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
  local src = DB.plan
  if mode ~= "wear" then for _, s in ipairs(NS.SLOTS) do sig = sig .. (src[s.k] or "-") end
  else for _, s in ipairs(NS.SLOTS) do sig = sig .. (GetInventoryItemLink("player", s.inv) or "-") end end
  if sig == modelSig and not force then return end
  modelSig = sig
  pcall(function()
    model:SetUnit("player")
    if mode ~= "wear" and model.Undress and model.TryOn then
      model:Undress()
      for _, inv in ipairs({4, 19}) do local l = GetInventoryItemLink("player", inv); if l then model:TryOn(l) end end
      for _, s in ipairs(NS.SLOTS) do
        local key = src[s.k]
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
  b.k, b.inv, b.s, b.extra = k, s.inv, s, EXTRA[k] and true or false
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if mode == "wear" or self.extra then
      if not GameTooltip:SetInventoryItem("player", self.inv) then GameTooltip:SetText(self.s.n) end
    elseif self.id then GameTooltip:SetHyperlink("item:" .. self.id)
    else GameTooltip:SetText(self.s.n .. ": nothing planned") end
    if not self.extra then
      GameTooltip:AddLine(self.k == sel and "Click again to see every slot's gear" or "Click to see only this slot's gear", 0.6, 0.6, 0.6)
    end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", hideTip)
  b:SetScript("OnClick", function(self)
    if self.extra then return end
    -- click the selected slot again to see every slot (sel = nil)
    sel = (sel ~= self.k) and self.k or nil
    P1:Refresh()
  end)
  slotBtns[k] = b
  return b
end
for i, k in ipairs({"head", "neck", "shoulder", "back", "chest", "shirt", "tabard", "wrist"}) do slotButton(k, 16, -60 - (i - 1) * STEP) end
for i, k in ipairs({"hands", "waist", "legs", "feet", "finger1", "finger2", "trinket1", "trinket2"}) do slotButton(k, 452 - 16 - SZ, -60 - (i - 1) * STEP) end
for i, k in ipairs({"mh", "oh", "relic"}) do slotButton(k, 226 - 70 + (i - 1) * (SZ + 10), -452) end
local bEquip = button(doll, "Equip theory", 100, 22, true)
bEquip:SetPoint("TOPRIGHT", -14, -461)
bEquip:SetScript("OnClick", function() NS.equipPlan() end)

-- stat strip
local strip = CreateFrame("Frame", nil, doll)
strip:SetPoint("BOTTOMLEFT", 14, 10)
strip:SetSize(424, 40)
local sbg2 = tex(strip, "BACKGROUND", {1, 1, 1}, 0.04); sbg2:SetAllPoints()
border(strip, C.line, 0.15)
-- the strip: your goal's five most valuable stats (weight per point of item budget), now / plan / set
local cells = {}
for i = 1, 5 do
  local x = (i - 1) * (424 / 5)
  local v = text(strip, 14, C.text); v:SetPoint("TOP", strip, "TOPLEFT", x + 424 / 10, -5); v:SetJustifyH("CENTER")
  local l = text(strip, 9, C.mute); l:SetPoint("TOP", v, "BOTTOM", 0, -2); l:SetJustifyH("CENTER")
  v.l = l
  cells[i] = v
end
-- each stat: label, how to read it from a projected sheet (t), and whether it's a percent
NS.STRIP = {
  df = {"Defense", function(t) return t.def end}, st = {"Stamina", function(t) return t.sta end},
  dg = {"Dodge", function(t) return t.dodge end, true}, pa = {"Parry", function(t) return t.parry end, true},
  bl = {"Block", function(t) return t.block end, true}, bv = {"Block value", function(t) return t.bv end},
  hi = {"Hit", function(t) return t.hit end, true}, ex = {"Expertise", function(t) return t.ex end, true},
  cr = {"Crit", function(t) return t.mcrit end, true}, sp = {"Spell power", function(t) return t.holy end},
  hd = {"Spell power", function(t) return t.holy end}, hl = {"Healing", function(t) return t.heal end},
  ["in"] = {"Intellect", function(t) return t.int end}, sv = {"Spirit", function(t) return t.spi end},
  sr = {"Strength", function(t) return t.str end}, ag = {"Agility", function(t) return t.agi end},
  ap = {"Attack power", function(t) return t.ap end}, ar = {"Armor", function(t) return t.armor end},
  ba = {"Armor", function(t) return t.armor end}, mp = {"Mana per 5", function(t) return t.mp5 end},
  hp = {"Health", function(t) return t.hp end},
}
-- what a point of each stat costs on an item (item budget: rating per 1% for percent stats), so stats rank by what the
-- goal gets per point of item budget: a priority list, not "how big is the number"
local BUDGET = {st = 1, sr = 1, ag = 1, ["in"] = 1, sv = 1, df = 1, hi = 10, cr = 14, ex = 10, dg = 12, pa = 15, bl = 5,
  bv = 0.65, sp = 0.86, hd = 0.86, hl = 0.45, ap = 0.5, ar = 0.1, ba = 0.1, mp = 2.5}
local function topStats(goal, t)
  local w = NS.W.get(goal)
  local list, seen = {}, {}
  local order = {}
  for k, wt in pairs(w) do if NS.STRIP[k] and BUDGET[k] and wt > 0 then table.insert(order, {k, wt / BUDGET[k]}) end end
  table.sort(order, function(a, b) if a[2] ~= b[2] then return a[2] > b[2] end return a[1] < b[1] end)
  for _, o in ipairs(order) do
    local S = NS.STRIP[o[1]]
    if not seen[S[1]] then
      seen[S[1]] = true
      table.insert(list, {k = o[1], s = S, v = S[2](t) or 0})
    end
  end
  return list
end

-- suggestions for the selected slot
-- goals come from the shared goal list (tools/goals.json, in Data.lua), shown for your talent spec (NS.W.forSpec);
-- Avoidance is the addon's extra, with Protection
local GD = D.goals or {}
local function gscore(it, g)
  local v = NS.W.score(it, g)
  if g == "avoid" then return math.floor(v * 100 + 0.5) / 100, "% avoid" end
  return math.floor(v + 0.5), "pts"
end

local RX = 452 + 14
local RW = MW - RX
local right = card(P1, RW, MH, C.card)
right:SetPoint("TOPLEFT", RX, 0)
-- the top line: your Equipment Manager sets (the character screen's Equipment tab). Each set is linked to a spec and
-- goal: the one you linked (right-click), or the spec its name starts like (Prot, Holy, Ret). Click wears the set and
-- shows its spec and goal; (2.9.45) a click wears it when it can, else shows the saved copy in Theory; Shift-click only shows it. When a set goes on, the page follows it (cfg.setFollow).
-- the right panel's rows, top down: Sets, Sim (your custom sims on a Custom row under it), Class, Spec (under the
-- class), Weights (the goal), then the slot. Sets, Sim and Custom carry their name at the left; each row from Class on
-- has a small header and a divider over it. TSIM pushes the Sim row down, TY1/TYS/TY2 the class, spec and weights
-- rows, TY everything from the slot on. (2.9.24) The Spec row has a Custom row under it, so Weights moved down 24.
-- (2.9.33) the Class and Characters rows moved to the Profiles page: Spec sits where Class was
-- (2.9.61) every row 24 lower: the Profile row comes first, above the gear sets (GS)
CH.TP = 24
CH.TSIM, CH.TY1, CH.TYS, CH.TY2, CH.TY = 24 + CH.TP, 88 + CH.TP, 88 + CH.TP, 154 + CH.TP, 132 + CH.TP
-- (2.9.29) a dropdown: a button showing what's picked, and a menu of rows under it. rows: {label, on, fn, rfn
-- (right-click), sfn (Shift-right-click), tip, head (a grey label row), sep (a gap)}. One menu, shared.
CH.menu = card(P1, 220, 30, C.card2)
CH.menu:SetFrameStrata("DIALOG"); CH.menu:Hide(); CH.menu.rows = {}
NS.__menu = CH.menu
right:HookScript("OnHide", function() CH.menu:Hide() end)
function CH.openMenu(anchor, rows, w)
  local M = CH.menu
  if M:IsShown() and M.anchor == anchor then M:Hide(); return end
  M.anchor = anchor
  w = w or 220
  M:SetWidth(w)
  for _, b in ipairs(M.rows) do b:Hide() end
  local y = -6
  for i, r in ipairs(rows) do
    if r.sep then y = y - 6 else
      local b = M.rows[i]
      if not b then
        b = button(M, "", w - 12, 20)
        b.t:SetFont(FONT, 11, ""); b.t:ClearAllPoints(); b.t:SetPoint("LEFT", 8, 0); b.t:SetPoint("RIGHT", -6, 0)
        b.t:SetJustifyH("LEFT"); b.t:SetWordWrap(false)
        b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        M.rows[i] = b
      end
      b:SetWidth(w - 12)
      b.row = r
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", 6, y)
      b:SetLabel(r.head and (GREY .. r.label .. "|r") or r.label)
      b:SetOn(r.on and true or false)
      b:SetEnabled(not r.head)
      b:SetScript("OnClick", function(self, mb)
        local row = self.row
        if row.head then return end
        local shift = IsShiftKeyDown and IsShiftKeyDown()
        if mb == "RightButton" and shift and row.sfn then M:Hide(); row.sfn()
        elseif mb == "RightButton" and row.rfn then M:Hide(); row.rfn()
        elseif mb ~= "RightButton" and row.fn then
          if not row.keep then M:Hide() end
          row.fn()
        end
      end)
      b:SetScript("OnEnter", function(self)
        if not self.row.tip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(self.row.label)
        GameTooltip:AddLine(self.row.tip, 1, 1, 1, true); GameTooltip:Show()
      end)
      b:SetScript("OnLeave", hideTip)
      b:Show()
      y = y - 22
    end
  end
  M:SetHeight(-y + 6)
  M:ClearAllPoints(); M:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
  M:SetFrameLevel((anchor:GetFrameLevel() or 1) + 20)
  M:Show()
end
-- the dropdown button: its label and a small arrow at its right
function CH.dropButton(w)
  local b = button(right, "", w, 20)
  b.t:SetFont(FONT, 10, ""); b.t:ClearAllPoints(); b.t:SetPoint("LEFT", 8, 0); b.t:SetPoint("RIGHT", -20, 0)
  b.t:SetJustifyH("LEFT"); b.t:SetWordWrap(false)
  b.arrow = b:CreateTexture(nil, "OVERLAY"); b.arrow:SetSize(14, 14); b.arrow:SetPoint("RIGHT", -4, 0)
  b.arrow:SetTexture("Interface\\Buttons\\UI-ScrollBar-ScrollDownButton-Up"); b.arrow:SetTexCoord(0.2, 0.8, 0.25, 0.75)
  return b
end
CH.setRow = {btns = {}}
NS.__setRow = CH.setRow
do
  local R = CH.setRow
  R.lab = text(right, 10, C.mute); R.lab:SetPoint("TOPLEFT", 14, -17 - CH.TP); R.lab:SetText("GS")
  -- (2.9.61) the Profile row: you, or one of your profiles to sim; New and Manage in its list
  R.plab = text(right, 10, C.mute); R.plab:SetPoint("TOPLEFT", 14, -17); R.plab:SetText("PROFILE")
  R.pdrop = CH.dropButton(196); R.pdrop:SetPoint("TOPLEFT", 72, -12)
  NS.__profDrop = R.pdrop
  function R.profRows()
    local S = NS.sim
    local me = (UnitName and UnitName("player")) or "You"
    local real, act = NS.realClass(), S.active()
    local mine = act and act.char and act.cls == real and act or nil
    local onMe = NS.playerClass() == real and not (act and act.char)
    local rows = {{label = me .. "  |cff999999you, your own theory|r", on = onMe, fn = function()
      if NS.setPlanClass then NS.setPlanClass(real) end
      if S.on() then S.stop() end
    end}}
    for _, r in ipairs(S.chars()) do
      if r.cls == real then
        table.insert(rows, {label = r.name, on = (act == r), fn = function()
          if not S.on() then S.start(true) end
          S.useChar(r.id); CH.mode("plan")
        end, tip = "Sim this profile. Profiles (Manage) copies, exports or deletes it."})
      end
    end
    table.insert(rows, {sep = true})
    table.insert(rows, {label = "+ New profile from my theory", fn = function()
      if NS.playerClass() ~= real then NS.say("pick yourself first: profiles here are " .. me .. "'s."); return end
      local r = S.saveProfile(); NS.say("kept your theory as " .. r.name .. ".")
    end})
    table.insert(rows, {label = "Manage profiles...", fn = function() NS.ui.open("profiles") end})
    return rows, (mine and mine.name) or ((NS.playerClass() ~= real) and ((NS.CLASSLABEL[NS.playerClass()] or "") .. " (sim)") or me)
  end
  R.pdrop:SetScript("OnClick", function(self) CH.openMenu(self, (R.profRows()), 260) end)
  -- (2.9.67) Auto, top right of the Profile row: follow the gear set you have on (its spec and goal), at login and
  -- whenever you change sets
  R.gsAuto = CreateFrame("Button", nil, right)
  R.gsAuto:SetSize(64, 16)
  R.gsAuto:SetPoint("TOPRIGHT", right, "TOPRIGHT", -14, -14)
  R.gsAuto.box = CreateFrame("Frame", nil, R.gsAuto); R.gsAuto.box:SetSize(14, 14); R.gsAuto.box:SetPoint("LEFT", 0, 0)
  R.gsAuto.box.bg = tex(R.gsAuto.box, "BACKGROUND", C.card2); R.gsAuto.box.bg:SetAllPoints()
  border(R.gsAuto.box, C.line, 0.6)
  R.gsAuto.check = R.gsAuto.box:CreateTexture(nil, "OVERLAY"); R.gsAuto.check:SetAllPoints()
  R.gsAuto.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
  R.gsAuto.t = text(R.gsAuto, 10, C.text); R.gsAuto.t:SetPoint("LEFT", R.gsAuto.box, "RIGHT", 4, 0); R.gsAuto.t:SetText("Auto")
  NS.__gsAuto = R.gsAuto
  R.gsAuto:SetScript("OnClick", function()
    local cfg = NS.DB().cfg
    cfg.gsAuto = cfg.gsAuto == false
    R.autoLast = nil -- ticked again: take the set you have on now
    NS.refreshAll()
  end)
  R.gsAuto:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Auto gear set")
    GameTooltip:AddLine("Ticked: the gear set you have on picks the spec and weights (its link, or what its name says), at login and whenever you put on another set.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  R.gsAuto:SetScript("OnLeave", hideTip)
  -- the set you have on, when Auto is ticked and it changed since the last look (nil otherwise)
  function R.autoSet()
    local cfg = NS.DB().cfg
    R.gsAuto.check:SetShown(cfg.gsAuto ~= false)
    if cfg.gsAuto == false or NS.playerClass() ~= NS.realClass() then return nil end
    local on
    for _, g in ipairs(NS.Live.gearSets() or {}) do if g.on then on = g; break end end
    local nm = on and on.name or nil
    if nm == R.autoLast then return nil end
    R.autoLast = nm
    return on
  end
  function R.follow(set)
    local spec, goal = R.link(set)
    spec = spec or R.guess(set.name)
    local cfg = NS.DB().cfg
    if spec then cfg.spec = cfg.spec or {}; cfg.spec[NS.playerClass()] = spec end
    if goal then NS.W.pick(goal) end
  end
  -- the Sim row: the toggle (your theory and Farm follow a sim, Best by your weights or a custom one you made by
  -- picking items), what it sims, and under it the custom sims' row
  R.X = 52
  R.CX, R.CY = 84, -12 - CH.TSIM - 24
  R.slab = text(right, 10, C.mute); R.slab:SetPoint("TOPLEFT", 14, -17 - CH.TSIM); R.slab:SetText("SIM")
  R.sim = button(right, "Sim", 60, 20)
  R.sim.t:SetFont(FONT, 10, "")
  R.sim:SetPoint("TOPLEFT", R.X, -12 - CH.TSIM)
  R.simName = text(right, 11, C.mute); R.simName:SetPoint("TOPLEFT", R.X + 68, -16 - CH.TSIM)
  R.simName:SetPoint("RIGHT", right, "RIGHT", -14, 0); R.simName:SetJustifyH("LEFT"); R.simName:SetWordWrap(false)
  -- (2.9.64) the Sim toggle lives in the header, under Reload UI; the SIM row says what's simming
  local HBr = NS.__headBar and NS.__headBar.reload
  if HBr then
    R.sim:SetParent(head); R.sim:ClearAllPoints(); R.sim:SetPoint("TOPLEFT", HBr, "BOTTOMLEFT", 0, -4)
    R.sim:SetSize(80, 20); R.sim:SetFrameLevel((head:GetFrameLevel() or 1) + 5)
    R.simName:ClearAllPoints(); R.simName:SetPoint("TOPLEFT", R.X, -16 - CH.TSIM); R.simName:SetPoint("RIGHT", right, "RIGHT", -14, 0)
  end
  R.clab = text(right, 10, C.mute); R.clab:SetPoint("TOPLEFT", 28, R.CY - 5); R.clab:SetText("CUSTOM")
  R.noSims = text(right, 11, C.mute); R.noSims:SetPoint("TOPLEFT", R.CX, R.CY - 4); R.noSims:SetPoint("RIGHT", right, "RIGHT", -14, 0)
  R.noSims:SetJustifyH("LEFT"); R.noSims:SetWordWrap(false); R.noSims:SetText("None yet: pick an item for a slot to make one.")
  R.cdrop = CH.dropButton(220); R.cdrop:SetPoint("TOPLEFT", R.CX, R.CY)
  NS.__simDrop = R.cdrop
  -- the custom sims of the spec on screen: use one, rename (right-click), delete (Shift-right-click); clear the unnamed
  function R.simRows()
    local S = NS.sim
    local list, act, rows, unnamed = S.list(S.specNow()), S.active(), {}, 0
    for _, r in ipairs(list) do
      local un = S.unnamed(r)
      if un then unnamed = unnamed + 1 end
      table.insert(rows, {label = r.name .. (un and (GREY .. "  unnamed|r") or ""), on = act == r, fn = function() CH.mode("plan"); S.use(r.id) end,
        rfn = function() S.askRename(r.id) end, sfn = function() S.delete(r.id) end,
        tip = "Click to sim it. Right-click to rename it (a named sim is kept), Shift-right-click to delete it." ..
          (un and " Unnamed: your next change to Best replaces it." or "")})
    end
    table.insert(rows, {sep = true})
    table.insert(rows, {label = string.format("Clear unnamed (%d)", unnamed), fn = function() S.clear(false) end,
      tip = "Deletes this spec's custom sims you haven't named. Named ones and your saved characters stay."})
    R.armed = R.armed and (GetTime and GetTime() or 0) - R.armed < 5 and R.armed or nil
    table.insert(rows, {label = R.armed and (RED .. "Sure? Click again to delete all " .. #list .. "|r") or ("Delete all custom sims (" .. #list .. ")"), keep = not R.armed,
      fn = function()
        if R.armed then R.armed = nil; S.clear(true)
        else R.armed = GetTime and GetTime() or 0; CH.menu:Hide(); CH.openMenu(R.cdrop, R.simRows(), 240) end
      end, tip = "Deletes every custom sim of this spec, named or not. Your saved characters stay."})
    return rows
  end
  R.cdrop:SetScript("OnClick", function(self) R.armed = nil; CH.openMenu(self, R.simRows(), 240) end)
  R.cdrop:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText("Custom sims")
    GameTooltip:AddLine("Your own versions of Best for this spec. Changing Best keeps your change in one unnamed sim; rename it to keep it.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  R.cdrop:SetScript("OnLeave", hideTip)
  R.newSet = button(right, "+ New", 44, 20)
  R.newSet.t:SetFont(FONT, 10, "")
  R.newSet:SetPoint("TOPRIGHT", right, "TOPRIGHT", -14, -12 - CH.TP)
  NS.__newSet = R.newSet
  function R.createSet(name)
    name = (name or ""):gsub("^%s+", ""):gsub("%s+$", ""):gsub("[|\n]", "")
    if name == "" then return false, "a set needs a name." end
    if InCombatLockdown and InCombatLockdown() then return false, "not in combat: save the set after the fight." end
    local E = C_EquipmentSet
    if not (E and E.CreateEquipmentSet) then return false, "this client has no Equipment Manager." end
    for _, g in ipairs(NS.Live.gearSets() or {}) do
      if g.name == name then return false, "you already have a set named " .. name .. ": pick another name, or save over it on the Equipment tab." end
    end
    local ok = pcall(E.CreateEquipmentSet, name:sub(1, 16))
    if not ok then return false, "the game didn't save the set." end
    if NS.refreshAll then NS.refreshAll() end
    return true, "saved what you wear as a new Equipment Manager set: " .. name:sub(1, 16) .. "."
  end
  R.newSet:SetScript("OnClick", function()
    NS.openBox("paste", "Leon's Academy: new gear set", "A name for the new set. It saves what you wear now, in the game's Equipment Manager (the Equipment tab).",
      "", function(t) return R.createSet(t) end, "Save set")
  end)
  R.newSet:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText("New gear set")
    GameTooltip:AddLine("Saves what you wear now as a new set in the game's Equipment Manager. Name it Prot, Holy or Ret and it goes with that spec.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  R.newSet:SetScript("OnLeave", hideTip)
  R.sim:SetScript("OnClick", function() CH.simToggle() end)
  R.sim:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    local on = NS.sim.on()
    GameTooltip:SetText(on and ("Sim: " .. NS.sim.name()) or "Sim: off")
    GameTooltip:AddLine(on and "Click to stop simming. Your theory keeps this sim's gear."
      or "Click to sim the best gear for your goal by your weights. Your theory and Gear Hunter follow the sim.", 1, 1, 1, true)
    GameTooltip:AddLine("Picking an item makes a custom sim on the Custom row under it: right-click one to rename it.", 0.6, 0.85, 1, true)
    GameTooltip:AddLine("The stat sheet shows what the sim gains (green) or loses (red) against what you wear.", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  R.sim:SetScript("OnLeave", hideTip)
  R.none = text(right, 11, C.mute); R.none:SetPoint("TOPLEFT", R.X, -16 - CH.TP); R.none:SetPoint("RIGHT", right, "RIGHT", -14, 0)
  R.none:SetJustifyH("LEFT"); R.none:SetWordWrap(false)
  -- the spec index (1-3) a set's name points to: "Prot" > Protection, "holy" > Holy; nil when none fits
  function R.guess(name)
    local S = NS.spec and NS.spec()
    local n = string.lower(name or ""):gsub("[^%a]", "")
    if not S or n == "" then return nil end
    for i = 1, 3 do
      local tr = S.trees and S.trees[i]
      local t = tr and string.lower(tr[1] or ""):gsub("[^%a]", "")
      if t and t ~= "" and #n >= 3 and (t:sub(1, #n) == n or n:sub(1, #t) == t or n:find(t, 1, true)) then return i end
    end
  end
  -- (2.9.53) once: a set named after a spec (Prot, Holy) that was kept off it with "No set: my own picks" goes back
  -- to its spec, so Talents and tooltips use the set again (it was clicked while sets didn't show right, 2.9.28-2.9.36)
  function R.unlinkFix()
    local cfg = NS.DB().cfg
    if cfg.linkFix253 or not cfg.setLinks then return end
    cfg.linkFix253 = true
    local n = {}
    for name, l in pairs(cfg.setLinks) do
      if type(l) == "table" and l.spec == false and R.guess(name) then
        if l.goal then l.spec = nil else cfg.setLinks[name] = nil end
        table.insert(n, name)
      end
    end
    table.sort(n)
    if #n > 0 then NS.say(table.concat(n, " and ") .. " follow their specs again (Talents and tooltips use them). Talents' Gear set menu changes it.") end
  end
  function R.link(set)
    local L = NS.DB().cfg.setLinks
    local l = L and L[set.name]
    if l then return l.spec or nil, l.goal, true end
    return R.guess(set.name), nil, false
  end
  -- (2.9.28) the Equipment Manager set that goes with a talent tree (1-3): one you linked first, else one whose name
  -- fits. A set linked to no spec ({spec = false}) goes with none.
  function NS.linkedSet(tree)
    if not tree then return nil end
    local sets = NS.Live.gearSets() or {}
    local guessed
    for _, g in ipairs(sets) do
      local sp, _, linked = R.link(g)
      if sp == tree then
        if linked then return g end
        guessed = guessed or g
      end
    end
    return guessed
  end
  -- a set's pieces as item keys by slot (head, finger1...), as Leon's Academy keeps them: pieces in your bank included
  -- (2.9.36) a random-suffix piece ("Emerald Helm of Holy Wrath") is found by its full link (worn, bags, bank, or the
  -- last one seen); returns the keys and how many pieces Leon's Academy doesn't know (not in its item list)
  function NS.setKeys(set)
    local items = NS.Live.setItems(set)
    local out, unknown = {}, 0
    for _, s in ipairs(NS.SLOTS) do
      local id = items[s.inv]
      if type(id) == "number" and id > 1 then
        local key = I[tostring(id)] and tostring(id)
        if not key then
          local link = NS.Live.setLink and NS.Live.setLink(set.name, id, s.inv)
          key = link and NS.keyFromLink(link)
        end
        if key and I[key] then out[s.k] = key else unknown = unknown + 1 end
      end
    end
    return out, unknown
  end
  -- link a set to a talent tree (1-3), or to none (false); one set per tree
  function NS.linkSet(setName, tree)
    local cfg = NS.DB().cfg
    cfg.setLinks = cfg.setLinks or {}
    if tree then
      for _, g in ipairs(NS.Live.gearSets() or {}) do
        local sp = R.link(g)
        if g.name ~= setName and sp == tree then cfg.setLinks[g.name] = {spec = false} end
      end
    end
    local old = cfg.setLinks[setName]
    cfg.setLinks[setName] = {spec = tree or false, goal = old and old.goal}
  end
  function R.goalName(g) local G = GD[g]; return G and G.name or (g == "avoid" and "Avoidance") or tostring(g) end
  -- show the set's spec and goal (back on your own class)
  function R.show(set)
    local real = NS.realClass and NS.realClass()
    if real and NS.playerClass() ~= real then NS.setPlanClass(real) end
    local spec, goal = R.link(set)
    -- (2.9.44) a set kept off Talents ("No set: my own picks") still shows the spec its name points to
    spec = spec or R.guess(set.name)
    local cfg = NS.DB().cfg
    if spec then cfg.spec = cfg.spec or {}; cfg.spec[NS.playerClass()] = spec end
    if goal then NS.W.pick(goal) end
    NS.refreshAll()
  end
  -- put a set's items on one by one (when the game's own swap didn't): each slot whose item isn't worn, from the bags
  -- (2.9.19) the set's pieces come from Leon's Academy's saved copy, so a piece the game dropped while it sat in your
  -- bank is still the set's; only pieces on you go on. Also returns the names of the pieces in your bank and missing.
  function R.itemName(id)
    local it = I[tostring(id)]
    local nm = (it and it.n) or (GetItemInfo and NS.Live.V(GetItemInfo, id))
    -- (2.9.55) not loaded yet: ask the game, so the next look names it
    if not nm and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
    return nm or ("item " .. id)
  end
  function R.equipItems(set)
    local items = NS.Live.setItems(set)
    local todo, bank, gone = {}, {}, {}
    for _, s in ipairs(NS.SLOTS) do
      local id = items[s.inv]
      if type(id) == "number" and id > 1 then
        local w = NS.Live.where(id, s.inv)
        if w == "bags" then table.insert(todo, {inv = s.inv, id = id})
        elseif w == "bank" then table.insert(bank, R.itemName(id))
        elseif w == "missing" then table.insert(gone, R.itemName(id)) end
      end
    end
    local i = 0
    local function step()
      i = i + 1
      local t = todo[i]
      if not t then NS.refreshAll(); return end
      if not (InCombatLockdown and InCombatLockdown()) and EquipItemByName then pcall(EquipItemByName, t.id, t.inv) end
      C_Timer.After(0.25, step)
    end
    if #todo > 0 then step() end
    return #todo, bank, gone
  end
  -- "Holy Shock Wand and Lightforge Helm are in your bank."
  function R.whereNote(bank, gone)
    local function list(t) return #t == 1 and t[1] or (table.concat(t, ", ", 1, #t - 1) .. " and " .. t[#t]) end
    local s = ""
    if #bank > 0 then s = s .. " " .. list(bank) .. (#bank == 1 and " is" or " are") .. " in your bank." end
    if #gone > 0 then s = s .. " " .. list(gone) .. (#gone == 1 and " isn't" or " aren't") .. " on you or in your bank." end
    return s
  end
  -- is the set on now (every slot it has), read fresh from the game
  function R.isOn(set)
    for _, g in ipairs(NS.Live.gearSets() or {}) do if g.id == set.id then return g.on, g end end
    return false
  end
  function R.wear(set)
    R.show(set)
    if set.on then return end
    if InCombatLockdown and InCombatLockdown() then NS.say("in combat: wear " .. set.name .. " after the fight."); return end
    local E = C_EquipmentSet
    -- the game's swap; it returns false (without an error) when it won't do it, so check what it says, not only that
    -- it ran (2.9.17: a false here used to pass as done, and the set never went on)
    local ran, res = false, nil
    if E and E.UseEquipmentSet then ran, res = pcall(E.UseEquipmentSet, set.id) end
    if (not ran or res == false) and UseEquipmentSet then ran, res = pcall(UseEquipmentSet, set.name) end
    local asked = ran and res ~= false
    R.pending = set.id
    -- then make sure: if the set still isn't on a moment later, put its items on ourselves
    C_Timer.After(asked and 1.5 or 0, function()
      if R.pending ~= set.id then return end
      R.pending = nil
      if R.isOn(set) then NS.refreshAll(); return end
      local n, bank, gone = R.equipItems(set)
      local away = #bank + #gone
      local more = away > 0 and (R.whereNote(bank, gone) .. " Click " .. set.name .. " to see its cached version.") or ""
      if n > 0 then
        NS.say(string.format("the game didn't put on all of %s, so Leon's Academy is putting on its %d item%s from your bags.%s",
          set.name, n, n == 1 and "" or "s", more))
      elseif away > 0 then
        NS.say(set.name .. " isn't all on." .. more)
      end
    end)
  end
  -- (2.9.44) click a set: see it, from Leon's Academy's own saved copy, in Theory with its spec and goal: nothing is
  -- equipped and the bank doesn't need to be open (Shift-click wears it through the Equipment Manager)
  function R.view(set, why)
    if NS.sim.on() then NS.sim.stop() end
    R.show(set)
    local keys, unknown = NS.setKeys(set)
    local DB, n = NS.DB(), 0
    for k, key in pairs(keys) do DB.plan[k] = key; n = n + 1 end
    -- a two-handed set leaves no off hand, as on you
    local mh = DB.plan.mh and I[DB.plan.mh]
    if keys.mh and mh and mh.h == 4 and not keys.oh then DB.plan.oh = nil end
    CH.mode("plan")
    -- (2.9.55) named as the set's cached version (not "theory") while the shown gear is still the set's
    CH.viewing, CH.viewSig = set.name, CH.planSig()
    NS.say(string.format("%s: %d slot%s as you saved it, pieces in your bank too. Shift-click %s to put it on.%s",
      why and (set.name .. " can't go on (" .. why .. "), so here's its cached version") or ("showing " .. set.name .. "'s cached version"),
      n, n == 1 and "" or "s", set.name,
      unknown > 0 and string.format(" %d item%s aren't in Leon's Academy's item list.", unknown, unknown == 1 and "" or "s") or ""))
    NS.refreshAll()
  end
  function CH.planSig()
    local t = {}
    for _, sl in ipairs(NS.SLOTS) do table.insert(t, tostring(NS.DB().plan[sl.k])) end
    return table.concat(t, ",")
  end
  -- (2.9.45) click a set: switch to it. The game puts it on when it can (nothing in your bank, or your bank open, and
  -- not in combat); when it can't, Leon's Academy shows its saved copy in Theory and says why
  function R.switch(set)
    local on, g = R.isOn(set)
    g = g or set
    if on then R.show(set); CH.mode("wear"); NS.say("you're wearing " .. set.name .. "."); NS.refreshAll(); return end
    local bankOpen = BankFrame and BankFrame.IsShown and BankFrame:IsShown()
    -- pieces missing everywhere (sold, deleted) don't stop it: the game puts on the rest
    local bank = g.bank or 0
    local combat = InCombatLockdown and InCombatLockdown()
    if not combat and (bank == 0 or bankOpen) then
      CH.mode("wear")
      R.wear(set)
      return
    end
    local why = combat and "you're in combat" or string.format("%d piece%s in your bank", bank, bank == 1 and " is" or "s are")
    R.view(set, why)
  end
  function R.plan(set)
    -- the whole set, as saved: pieces in your bank count too (2.9.19)
    local keys, unknown = NS.setKeys(set)
    local DB, n = NS.DB(), 0
    for k, key in pairs(keys) do DB.plan[k] = key; n = n + 1 end
    NS.sim.touch()
    NS.say(string.format("planned %d slot%s from your %s set.%s", n, n == 1 and "" or "s", set.name,
      unknown > 0 and string.format(" %d item%s aren't in Leon's Academy's item list.", unknown, unknown == 1 and "" or "s") or ""))
    NS.refreshAll()
  end
  -- right-click: link the set to the spec and goal on screen; again on the same link: back to the name's guess
  -- (2.9.55) a set's right-click menu: link it to the spec and goal on screen (or clear the link), and delete it from the
  -- Equipment Manager, which asks for a second click
  function R.setMenu(anchor, set)
    local S = NS.spec()
    local cfg = NS.DB().cfg
    local cur = cfg.setLinks and cfg.setLinks[set.name]
    local spec, goal = S.index, NS.W.current()
    local here = ((S.trees[spec] or {})[1] or "your spec") .. " · " .. R.goalName(goal)
    local armed = R.delArmed == set.name
    local rows = {
      {label = set.name, head = true},
      {label = (cur and cur.spec == spec and cur.goal == goal) and ("Clear its link to " .. here) or ("Link it to " .. here), fn = function() R.setLink(set) end,
        tip = "Talents, tooltips and a click on the set use this spec and goal."},
      {sep = true},
      {label = armed and ("|cffff6b7fClick again to delete " .. set.name .. "|r") or ("Delete " .. set.name), keep = not armed, fn = function()
        if R.delArmed ~= set.name then R.delArmed = set.name; CH.menu:Hide(); R.setMenu(anchor, set); return end
        R.delArmed = nil
        R.deleteSet(set)
      end, tip = "Deletes the set from the game's Equipment Manager. Your items stay where they are."},
    }
    CH.openMenu(anchor, rows, 260)
  end
  function R.deleteSet(set)
    local E = C_EquipmentSet
    if not (E and E.DeleteEquipmentSet and set.id) then NS.say("the game can't delete sets here."); return end
    if InCombatLockdown and InCombatLockdown() then NS.say("not in combat."); return end
    local ok = pcall(E.DeleteEquipmentSet, set.id)
    if not ok then NS.say("the game didn't delete " .. set.name .. "."); return end
    local DB = NS.DB()
    if DB.cfg.setLinks then DB.cfg.setLinks[set.name] = nil end
    if DB.setItems then DB.setItems[set.name] = nil end
    if DB.setLinks then DB.setLinks[set.name] = nil end
    NS.say("deleted the " .. set.name .. " set. Your items stay where they are.")
    pcall(NS.Live.gearSets)
    NS.refreshAll()
  end
  function R.setLink(set)
    local cfg = NS.DB().cfg
    cfg.setLinks = cfg.setLinks or {}
    local S = NS.spec()
    local spec, goal = S.index, NS.W.current()
    local cur = cfg.setLinks[set.name]
    if cur and cur.spec == spec and cur.goal == goal then
      cfg.setLinks[set.name] = nil
      NS.say(set.name .. ": link cleared (follows its name again).")
    else
      cfg.setLinks[set.name] = {spec = spec, goal = goal}
      NS.say(set.name .. " is linked to " .. ((S.trees[spec] or {})[1] or "your spec") .. " · " .. R.goalName(goal) .. ".")
    end
    NS.refreshAll()
  end
  function R.button(i)
    local b = R.btns[i]
    if b then return b end
    b = button(right, "", 100, 20)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetSize(16, 16); b.ic:SetPoint("LEFT", 3, 0); b.ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.t:ClearAllPoints(); b.t:SetPoint("LEFT", b.ic, "RIGHT", 4, 0); b.t:SetPoint("RIGHT", -4, 0)
    b.t:SetFont(FONT, 10, ""); b.t:SetJustifyH("LEFT"); b.t:SetWordWrap(false)
    b:SetScript("OnMouseDown", nil); b:SetScript("OnMouseUp", nil)
    b:SetScript("OnClick", function(self, mb)
      local sim = self.simRec
      if sim then
        if mb == "RightButton" and IsShiftKeyDown and IsShiftKeyDown() then NS.sim.delete(sim.id)
        elseif mb == "RightButton" then NS.sim.askRename(sim.id)
        else CH.mode("plan"); NS.sim.use(sim.id) end
        return
      end
      if not self.set then return end
      -- (2.9.55) click shows it, Shift-click puts it on, right-click: link it to the spec on screen, or delete it
      if mb == "RightButton" then R.setMenu(self, self.set)
      elseif IsShiftKeyDown and IsShiftKeyDown() then CH.mode("wear"); R.wear(self.set)
      else R.view(self.set) end
    end)
    b:SetScript("OnEnter", function(self)
      local sim = self.simRec
      if sim then
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(sim.name)
        local n = 0
        for _ in pairs(sim.gear or {}) do n = n + 1 end
        GameTooltip:AddLine(string.format("A custom sim: %d slots%s.", n, sim.goal and (" · " .. R.goalName(sim.goal)) or ""), 1, 1, 1, true)
        GameTooltip:AddLine((NS.sim.active() == sim) and (GREEN .. "Simming it now|r") or "Not in use", 1, 1, 1)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine("Click: sim it (your theory and Gear Hunter follow it)", 0.6, 0.85, 1)
        GameTooltip:AddLine("Right-click: rename it", 0.6, 0.85, 1)
        GameTooltip:AddLine("Shift-right-click: delete it", 0.6, 0.85, 1)
        GameTooltip:Show()
        return
      end
      local g = self.set
      if not g then return end
      local spec, goal, linked = R.link(g)
      local S = NS.spec()
      GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
      GameTooltip:SetText((g.icon and ("|T" .. g.icon .. ":16|t ") or "") .. g.name)
      GameTooltip:AddLine(g.on and (GREEN .. "Wearing it|r") or NS.Live.setState(g, RED), 1, 1, 1)
      -- the pieces not on you, and where they are (Leon's Academy keeps them in the set even when the game drops them)
      for _, s in ipairs(NS.SLOTS) do
        local id = g.items and g.items[s.inv]
        if id then
          local w = NS.Live.where(id, s.inv)
          if w == "bank" or w == "missing" then
            GameTooltip:AddDoubleLine("  " .. R.itemName(id), w == "bank" and "in your bank" or "missing", 0.85, 0.85, 0.85, 1, 0.45, 0.45)
          end
        end
      end
      local sp = spec and ((S.trees[spec] or {})[1]) or nil
      GameTooltip:AddLine(" ")
      if sp then
        GameTooltip:AddLine((linked and "Linked to " or "Goes with ") .. GOLD .. sp .. (goal and (" · " .. R.goalName(goal)) or "") .. "|r"
          .. (linked and "" or GREY .. " (by its name)|r"), 1, 1, 1, true)
      else
        GameTooltip:AddLine("Not linked to a spec yet.", 0.8, 0.8, 0.8, true)
      end
      GameTooltip:AddLine("Click: show its cached version (bank pieces too)", 0.6, 0.85, 1)
      GameTooltip:AddLine("Shift-click: put it on", 0.6, 0.85, 1)
      GameTooltip:AddLine("Right-click: link it to a spec, or delete it", 0.6, 0.85, 1)
      GameTooltip:Show()
    end)
    b:SetScript("OnLeave", hideTip)
    R.btns[i] = b
    return b
  end
  -- your Equipment Manager sets on the Sets row; your custom sims (this class's) on the Custom row under Sim
  function R.draw()
    pcall(R.unlinkFix)
    local follow = R.autoSet()
    if follow then R.follow(follow); C_Timer.After(0, function() NS.refreshAll() end) end
    local simOn = NS.sim.on()
    -- (2.9.29) Sim turned on, from anywhere (the toggle, a custom sim, a class, a saved character): show Theory
    if simOn and R.wasOn == false then CH.mode("plan") end
    R.wasOn = simOn
    R.sim:SetOn(simOn)
    R.sim:SetLabel(simOn and "Sim on" or "Sim")
    R.simName:SetText(simOn and ("Simming " .. GOLD .. NS.sim.name() .. "|r") or "Off: your theory is your own picks.")
    local sets = NS.Live.gearSets()
    -- the custom sims made under the spec on screen
    local sims = NS.sim.list(NS.sim.specNow())
    for _, b in ipairs(R.btns) do b:Hide() end
    if not sets or #sets == 0 then
      R.none:SetText(sets and "No sets yet: save one on the Equipment tab." or "This client has no Equipment Manager.")
      R.none:Show()
    else
      R.none:Hide()
    end
    if #sims == 0 then R.noSims:Show(); R.cdrop:Hide() else
      R.noSims:Hide(); R.cdrop:Show()
      local a0 = NS.sim.active()
      R.cdrop:SetLabel(a0 and (GOLD .. a0.name .. "|r") or string.format("Pick a custom sim (%d)", #sims))
      R.cdrop:SetOn(a0 ~= nil)
    end
    local mine = NS.playerClass() == (NS.realClass and NS.realClass())
    local S = NS.spec()
    local act = NS.sim.active()
    local k = 0
    local function place(items, x, y, max, isSim)
      local n = math.min(#items, max)
      if n == 0 then return end
      local w = math.min(130, math.floor((RW - x - 14 - 50 - (n - 1) * 3) / n))
      for i = 1, n do
        k = k + 1
        local b = R.button(k)
        local e = items[i]
        b.set, b.simRec = (not isSim) and e or false, isSim and e or false
        b:SetSize(w, 20)
        b:ClearAllPoints(); b:SetPoint("TOPLEFT", x + (i - 1) * (w + 3), y)
        if isSim then
          b.ic:SetTexture("Interface\\Icons\\INV_Misc_Note_02")
          b:SetLabel(e.name)
          b:SetOn(act == e)
          local c = act == e and C.ink or C.line
          b.t:SetTextColor(c[1], c[2], c[3])
        else
          b.ic:SetTexture(e.icon or 134400)
          b:SetLabel(e.name)
          b:SetOn(e.on)
          -- the set that goes with what's on screen reads gold; one with pieces missing, red
          local spec = R.link(e)
          local c = (e.lost > 0 and C.red) or (mine and spec and spec == S.index and C.gold) or C.text
          if e.on then c = C.ink end
          b.t:SetTextColor(c[1], c[2], c[3])
        end
        b:Show()
      end
    end
    place(sets or {}, R.X, -12 - CH.TP, 6, false)
    R.pdrop:SetLabel(select(2, R.profRows()))
  end
  -- follow the sets you put on (the Equipment tab, a macro, another addon)
  R.ev = CreateFrame("Frame")
  R.ev:RegisterEvent("EQUIPMENT_SWAP_FINISHED")
  R.ev:RegisterEvent("EQUIPMENT_SETS_CHANGED")
  R.ev:RegisterEvent("PLAYER_ENTERING_WORLD")
  R.ev:SetScript("OnEvent", function(_, ev, ok, setID)
    -- read the sets now, so Leon's Academy's saved copy of each set is up to date (2.9.19)
    if ev ~= "EQUIPMENT_SWAP_FINISHED" then pcall(NS.Live.gearSets) end
    if ev == "PLAYER_ENTERING_WORLD" then return end
    if ev == "EQUIPMENT_SWAP_FINISHED" and ok and R.pending == setID then R.pending = nil end
    if ev == "EQUIPMENT_SWAP_FINISHED" and ok and NS.DB().cfg.setFollow ~= false then
      for _, g in ipairs(NS.Live.gearSets() or {}) do
        if g.id == setID and NS.playerClass() == NS.realClass() then
          local spec, goal = R.link(g)
          local cfg = NS.DB().cfg
          if spec then cfg.spec = cfg.spec or {}; cfg.spec[NS.playerClass()] = spec end
          if goal then NS.W.pick(goal) end
        end
      end
    end
    if NS.refreshAll then NS.refreshAll() end
  end)
end
-- your spec (auto from talent points, or picked), then that spec's goals
local specBtns = {}
-- (2.9.22) the class row: your own class is its own button at the left, always there; the other eight sit to its
-- right as class icons, locked while Sim is off and yours to pick while it's on (each class keeps its own theory).
-- Under it, the Characters row: your character first, then the characters you saved with Save (a sim of any class,
-- yours too), and Save itself.
CH.CHY = -12 - CH.TY1 - 26
CH.myClass = button(right, "", 92, 20, true)
CH.myClass.t:SetFont(FONT, 10, "")
CH.myClass:SetPoint("TOPLEFT", 14, -12 - CH.TY1)
CH.myClass:SetScript("OnClick", function() NS.sim.useClass(NS.realClass()) end)
CH.myClass:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(NS.CLASSLABEL[NS.realClass()] .. " (your class)")
  GameTooltip:AddLine("Your own class: its specs, goals and the gear it can wear. With Sim on, the icons beside it sim another class.", 1, 1, 1, true)
  GameTooltip:Show()
end)
CH.myClass:SetScript("OnLeave", hideTip)
CH.classIcons = {}
for i, cls in ipairs(NS.CLASSORDER) do
  local b = CreateFrame("Button", nil, right)
  b:SetSize(26, 20)
  b.bg = tex(b, "BACKGROUND", C.card2); b.bg:SetAllPoints()
  border(b, C.line, 0.45)
  b.hl = tex(b, "HIGHLIGHT", {1, 1, 1}, 0.1); b.hl:SetAllPoints()
  b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetSize(16, 16); b.ic:SetPoint("CENTER")
  local tc = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[cls]
  if tc then
    b.ic:SetTexture("Interface\\GLUES\\CHARACTERCREATE\\UI-CHARACTERCREATE-CLASSES"); b.ic:SetTexCoord(tc[1], tc[2], tc[3], tc[4])
  else
    b.ic:Hide()
    b.t = text(b, 10, C.text); b.t:SetPoint("CENTER"); b.t:SetText(NS.CLASSLABEL[cls]:sub(1, 2))
  end
  b.cls = cls
  b:SetScript("OnClick", function(self)
    if not NS.sim.on() then NS.say("turn Sim on to sim another class."); return end
    NS.sim.useClass(self.cls)
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(NS.CLASSLABEL[self.cls])
    if NS.sim.on() then GameTooltip:AddLine("Sim a " .. NS.CLASSLABEL[self.cls] .. ": its specs, goals, the gear it can wear and its BiS. Save keeps it as a character.", 1, 1, 1, true)
    else GameTooltip:AddLine("Locked: turn Sim on to sim another class.", 1, 0.45, 0.45, true) end
    GameTooltip:AddLine("The stat sheet and talent trees stay your character's.", 0.6, 0.6, 0.6, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", hideTip)
  CH.classIcons[i] = b
end
CH.chLab = text(right, 10, C.mute); CH.chLab:SetPoint("TOPLEFT", 28, CH.CHY - 5); CH.chLab:SetText("CHARACTERS")
CH.charBtns = {}
CH.charSave = button(right, "Save", 44, 20)
CH.charSave.t:SetFont(FONT, 10, "")
CH.charSave:SetPoint("TOPRIGHT", right, "TOPRIGHT", -14, CH.CHY)
CH.charSave:SetScript("OnClick", function()
  if not NS.sim.on() then NS.say("turn Sim on, then Save keeps the sim as a character."); return end
  local r = NS.sim.saveChar()
  if r then NS.sim.askRename(r.id) end
end)
CH.charSave:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Save as a character")
  GameTooltip:AddLine(NS.sim.on() and "Keeps the sim on screen as a new character: its class, spec, goal, items and enchants (and your talent spec, for your own class). Name it next."
    or "Turn Sim on first: Save keeps a sim as a character.", 1, 1, 1, true)
  GameTooltip:Show()
end)
CH.charSave:SetScript("OnLeave", hideTip)
function CH.charBtn(i)
  local b = CH.charBtns[i]
  if b then return b end
  b = button(right, "", 60, 20)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.t:SetFont(FONT, 10, ""); b.t:ClearAllPoints(); b.t:SetPoint("LEFT", 4, 0); b.t:SetPoint("RIGHT", -4, 0); b.t:SetWordWrap(false)
  b:SetScript("OnMouseDown", nil); b:SetScript("OnMouseUp", nil)
  b:SetScript("OnClick", function(self, mb)
    local r = self.rec
    if not r then NS.sim.useClass(NS.realClass()); return end
    if mb == "RightButton" and IsShiftKeyDown and IsShiftKeyDown() then NS.sim.delete(r.id)
    elseif mb == "RightButton" then NS.sim.askRename(r.id)
    elseif not NS.sim.on() then NS.say("turn Sim on to use " .. r.name .. ".")
    else NS.sim.useChar(r.id) end
  end)
  b:SetScript("OnEnter", function(self)
    local r = self.rec
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
    if not r then
      GameTooltip:SetText((UnitName and UnitName("player") or "You") .. " (your character)")
      GameTooltip:AddLine("Your own character: your class, specs and gear.", 1, 1, 1, true)
    else
      GameTooltip:SetText(r.name)
      GameTooltip:AddLine(string.format("A saved %s%s.", NS.CLASSLABEL[r.cls] or r.cls or "", r.goal and (" · " .. NS.sim.goalName(r.goal)) or ""), 1, 1, 1, true)
      if not NS.sim.on() then GameTooltip:AddLine("Locked: turn Sim on to use it.", 1, 0.45, 0.45, true) end
      GameTooltip:AddLine(" ")
      GameTooltip:AddLine("Click: sim it. What you change while it's on is kept in it.", 0.6, 0.85, 1, true)
      GameTooltip:AddLine("Right-click: rename it", 0.6, 0.85, 1)
      GameTooltip:AddLine("Shift-right-click: delete it", 0.6, 0.85, 1)
    end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", hideTip)
  CH.charBtns[i] = b
  return b
end
NS.__classIcons, NS.__charBtns, NS.__charSave, NS.__classMine = CH.classIcons, CH.charBtns, CH.charSave, CH.myClass
-- the class row and Characters row, drawn with the rest of the right panel
function CH.drawClassRow()
  -- (2.9.33) on the Profiles page now: keep these hidden on Character
  CH.myClass:Hide(); CH.chLab:Hide(); CH.charSave:Hide()
  for _, b in ipairs(CH.classIcons) do b:Hide() end
  for _, b in ipairs(CH.charBtns) do b:Hide() end
  if true then return end
  local real, pc, on = NS.realClass(), NS.playerClass(), NS.sim.on()
  local act = NS.sim.active()
  CH.myClass:SetLabel((NS.CLASSLABEL[real] or real) .. "  |cff8a8a8a(you)|r")
  CH.myClass:SetOn(pc == real)
  local x = 14 + 92 + 8
  for _, b in ipairs(CH.classIcons) do
    if b.cls == real then b:Hide()
    else
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -12 - CH.TY1); b:Show()
      x = x + 26 + 3
      local sel = pc == b.cls
      b.bg:SetColorTexture(unpack(sel and {0.62, 0.25, 0.45, 1} or C.card2))
      b.locked = not on
      b:SetAlpha(on and 1 or 0.35)
      if b.ic.SetDesaturated then b.ic:SetDesaturated(not on) end
    end
  end
  -- your character, your saved characters, Save
  local chars = NS.sim.chars()
  local n = 1 + math.min(#chars, 4)
  local x0, xr = 104, RW - 14 - 44 - 6
  local w = math.min(90, math.floor((xr - x0 - (n - 1) * 3) / n))
  for _, b in ipairs(CH.charBtns) do b:Hide() end
  for i = 1, n do
    local b = CH.charBtn(i)
    local r = i > 1 and chars[i - 1] or false
    b.rec = r
    b:SetSize(w, 20); b:ClearAllPoints(); b:SetPoint("TOPLEFT", x0 + (i - 1) * (w + 3), CH.CHY)
    if r then
      b:SetLabel(r.name); b:SetOn(act == r)
      b:SetAlpha(on and 1 or 0.45)
    else
      b:SetLabel(UnitName and UnitName("player") or "You")
      b:SetOn(pc == real and not (act and act.char)); b:SetAlpha(1)
    end
    b:Show()
  end
  CH.charSave:SetAlpha(on and 1 or 0.45)
end
-- (2.9.24) the Spec row: the three trees, and Auto as a checkbox on the Spec header's line (ticked: the tree with the
-- most points; a tree you click unticks it). Under it, the Custom row: your saved specs from Talents (New spec 1 and
-- the rest) to switch to, and + New to start one.
local function setSpecPick(v)
  local cfg = NS.DB().cfg
  cfg.spec = cfg.spec or {}
  cfg.spec[NS.playerClass()] = v
  if NS.specsChanged then NS.specsChanged() end
  NS.refreshAll()
end
local sw = (RW - 28 - 4) / 3
for i = 1, 3 do
  local b = button(right, "", sw, 20)
  b.t:SetFont(FONT, 10, "")
  b:SetPoint("TOPLEFT", 14 + (i - 1) * (sw + 2), -12 - CH.TYS)
  b:SetScript("OnClick", function() setSpecPick(i) end)
  b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Use this spec"); GameTooltip:AddLine("Shows this spec's goals and stats, whatever your points say. Tick Auto to go back to your points.", 1, 1, 1, true); GameTooltip:Show() end)
  b:SetScript("OnLeave", hideTip)
  specBtns[i] = b
end
CH.auto = CreateFrame("Button", nil, right)
CH.auto:SetSize(64, 16)
CH.auto:SetPoint("TOPRIGHT", right, "TOPRIGHT", -14, -12 - CH.TYS + 15)
CH.auto.box = CreateFrame("Frame", nil, CH.auto); CH.auto.box:SetSize(14, 14); CH.auto.box:SetPoint("LEFT", 0, 0)
CH.auto.box.bg = tex(CH.auto.box, "BACKGROUND", C.card2); CH.auto.box.bg:SetAllPoints()
border(CH.auto.box, C.line, 0.6)
CH.auto.check = CH.auto.box:CreateTexture(nil, "OVERLAY"); CH.auto.check:SetAllPoints()
CH.auto.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
CH.auto.t = text(CH.auto, 10, C.text); CH.auto.t:SetPoint("LEFT", CH.auto.box, "RIGHT", 4, 0); CH.auto.t:SetText("Auto")
CH.auto.on = false
CH.auto:SetScript("OnClick", function(self)
  -- unticking keeps the tree Auto found, now picked by hand
  if self.on then setSpecPick(NS.spec().index or 1) else setSpecPick(nil) end
end)
CH.auto:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Auto spec")
  GameTooltip:AddLine("Ticked: the tree with the most talent points is your spec (it shows in gold). Click a tree to pick one by hand.", 1, 1, 1, true)
  GameTooltip:Show()
end)
CH.auto:SetScript("OnLeave", hideTip)
CH.CSY = -12 - CH.TYS - 26
CH.csLab = text(right, 10, C.mute); CH.csLab:SetPoint("TOPLEFT", 14, CH.CSY - 4); CH.csLab:SetText("CUSTOM SPEC")
NS.__csLab = CH.csLab
CH.csNone = text(right, 11, C.mute); CH.csNone:SetPoint("TOPLEFT", 104, CH.CSY - 3); CH.csNone:SetPoint("RIGHT", right, "RIGHT", -64, 0)
CH.csNone:SetJustifyH("LEFT"); CH.csNone:SetWordWrap(false)
CH.csNew = button(right, "+ New", 44, 18)
CH.csNew.t:SetFont(FONT, 10, "")
CH.csNew:SetPoint("TOPRIGHT", right, "TOPRIGHT", -14, CH.CSY)
CH.csNew:SetScript("OnClick", function()
  if NS.playerClass() ~= NS.realClass() then NS.say("saved specs are your own class's: pick your class first."); return end
  NS.newSpec(); NS.refreshAll()
end)
CH.csNew:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("New spec")
  GameTooltip:AddLine("Starts a saved spec with no talents and the gear you wear. Spend its points on Talents.", 1, 1, 1, true)
  GameTooltip:Show()
end)
CH.csNew:SetScript("OnLeave", hideTip)
-- (2.9.29) your saved specs from Talents, in a dropdown: pick one (its talents, goals and gear), or go back to the
-- spec the game has active. The same specs as Talents' sub-menu.
CH.csDrop = CH.dropButton(200)
CH.csDrop:SetPoint("TOPLEFT", 104, CH.CSY + 1)
CH.csDrop:SetHeight(18)
function CH.csRows()
  local rows, cur, active = {}, NS.selectedSpecId(), nil
  for _, g in ipairs((NS.specList())) do if g.kind == "game" and g.active then active = g end end
  for _, e in ipairs((NS.specList())) do
    if e.kind == "saved" then
      table.insert(rows, {label = e.name .. GREY .. "  " .. (NS.specLine and NS.specLine(e) or "") .. "|r", on = cur == e.id,
        fn = function() if cur == e.id and active then NS.selectSpec(active.id) else NS.selectSpec(e.id) end end,
        tip = "Your saved spec from Talents: its talents, goals and gear. Click the picked one to go back to your active spec."})
    end
  end
  if active and cur ~= active.id then
    table.insert(rows, {sep = true})
    table.insert(rows, {label = "Back to " .. active.name .. " (active in the game)", fn = function() NS.selectSpec(active.id) end})
  end
  return rows
end
CH.csDrop:SetScript("OnClick", function(self) CH.openMenu(self, CH.csRows(), 260) end)
CH.csDrop:SetScript("OnEnter", function(self)
  GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("Saved specs")
  GameTooltip:AddLine("The specs you saved on Talents. Pick one to plan for it; + New starts another.", 1, 1, 1, true)
  GameTooltip:Show()
end)
CH.csDrop:SetScript("OnLeave", hideTip)
function CH.drawCustomSpecs()
  local mine = NS.playerClass() == NS.realClass()
  local list = {}
  if mine then for _, e in ipairs((NS.specList())) do if e.kind == "saved" then table.insert(list, e) end end end
  CH.csNew:SetAlpha(mine and 1 or 0.45)
  if #list == 0 then
    CH.csNone:SetText(mine and "None yet: + New starts one, or make one on Talents." or "Saved specs are your own class's.")
    CH.csNone:Show(); CH.csDrop:Hide()
    return list
  end
  CH.csNone:Hide(); CH.csDrop:Show()
  local cur, picked = NS.selectedSpecId(), nil
  for _, e in ipairs(list) do if e.id == cur then picked = e end end
  CH.csDrop:SetWidth(RW - 104 - 14 - 44 - 8)
  CH.csDrop:SetLabel(picked and (GOLD .. picked.name .. "|r") or string.format("Pick a saved spec (%d)", #list))
  CH.csDrop:SetOn(picked ~= nil)
  return list
end
-- (2.9.97) the Weights row: a button for every goal your spec has (it was five, so a sixth, like Protection's 440 Defense
-- after Forever gear, was left off). The buttons share the row by the width of their labels (CH.layoutGoals); past
-- CH.GMAX goals the last button opens a menu of the rest.
CH.GMAX, CH.GROW, CH.GGAP = 7, RW - 28, 1
local goalBtns = {}
for i = 1, CH.GMAX do
  local b = button(right, "", 40, 22)
  b:SetPoint("TOPLEFT", 14, -12 - CH.TY2)
  b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  b.t:SetWordWrap(false)
  -- (2.9.57) right-click: make these the spec's preferred weights (a star), or clear that
  b:SetScript("OnClick", function(self, mb)
    if self.more then CH.openMenu(self, CH.moreGoals(), 200); return end
    if mb == "RightButton" then
      local sp = NS.spec and NS.spec()
      local name = sp and sp.trees and sp.trees[sp.index] and sp.trees[sp.index][1] or "this spec"
      local short = GD[self.g] and (GD[self.g].short or GD[self.g].name) or self.g
      if NS.W.preferred() == self.g then
        NS.W.prefer(nil); NS.say(name .. " has no preferred weights now.")
      else
        NS.W.prefer(self.g); NS.W.pick(self.g)
        NS.say(short .. " is " .. name .. "'s preferred weights: it starts on them whenever you come to it.")
      end
    else NS.W.pick(self.g) end
    NS.refreshAll()
  end)
  b:SetScript("OnEnter", function(self)
    if self.more then
      GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText("More weights")
      GameTooltip:AddLine("The rest of this spec's weights. Click for the list; right-click one there to make it the spec's preferred weights.", 1, 1, 1, true)
      GameTooltip:Show(); return
    end
    local G = GD[self.g]
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(G and G.name or "Avoidance")
    GameTooltip:AddLine(G and G.desc or "Miss, dodge, parry and block against a boss: Defense, dodge, parry, block and Agility.", 1, 1, 1, true)
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine(NS.W.preferred() == self.g and "|cffffd35aThis spec's preferred weights.|r Right-click: clear it"
      or "Right-click: make these this spec's preferred weights", 0.6, 0.85, 1, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", hideTip)
  goalBtns[i] = b
end
NS.__goalBtns = goalBtns
CH.STAR = "|TInterface\\TargetingFrame\\UI-RaidTargetingIcon_1:12:12|t "
-- a goal's label on the row: its tab name (shorter, for the long ones), else its short name; the star marks the
-- spec's preferred weights
function CH.goalTab(e)
  local G = GD[e[1]]
  return (NS.W.preferred() == e[1] and CH.STAR or "") .. ((G and G.tab) or e[2])
end
-- how wide a label is at a font size: the game measures it; outside the game (tests) it's estimated
function CH.labelW(fs, s, size)
  fs:SetFont(FONT, size, ""); fs:SetText(s)
  local w = fs.GetStringWidth and fs:GetStringWidth()
  if type(w) == "number" and w > 0 then return w end
  local star = s:find("|T", 1, true) and size + 2 or 0
  return #(s:gsub("|T.-|t ?", "")) * size * 0.55 + star
end
-- the goals past the row's last button, as a menu
function CH.moreGoals()
  local goal, glist = NS.W.current()
  local rows = {}
  for i = CH.GMAX, #glist do
    local e = glist[i]
    local G = GD[e[1]]
    table.insert(rows, {label = CH.goalTab(e), on = e[1] == goal, tip = G and G.desc,
      fn = function() NS.W.pick(e[1]); NS.refreshAll() end,
      rfn = function()
        if NS.W.preferred() == e[1] then NS.W.prefer(nil) else NS.W.prefer(e[1]); NS.W.pick(e[1]) end
        NS.refreshAll()
      end})
  end
  return rows
end
-- lay the row out: each button as wide as its label plus padding, the space left shared out (or all even when every
-- label fits that, as the row was before); the font steps down
-- (12, 11, 10) until every label fits, and a label that still doesn't fit is cut short (the tooltip has its full name)
function CH.layoutGoals(glist, goal)
  local n = #glist
  local over = n > CH.GMAX
  local slots = over and CH.GMAX or n
  local labs, gs = {}, {}
  for i = 1, slots do
    local e = glist[i]
    if over and i == slots then
      -- the last button stands for the rest: it shows the picked one when that's among them
      local pick
      for j = slots, n do if glist[j][1] == goal then pick = glist[j] end end
      labs[i] = pick and (CH.goalTab(pick) .. " +") or string.format("+%d more", n - slots + 1)
      gs[i] = pick and pick[1] or nil
    else labs[i], gs[i] = CH.goalTab(e), e[1] end
  end
  local PAD, room = 12, CH.GROW - (slots - 1) * CH.GGAP
  local size, ws, sum = 12, {}, 0
  for _, sz in ipairs({12, 11, 10}) do
    size, sum = sz, 0
    for i = 1, slots do ws[i] = CH.labelW(goalBtns[i].t, labs[i], sz) + PAD; sum = sum + ws[i] end
    if sum <= room then break end
  end
  -- even buttons when every label fits one: the old width (five to the row) while there are five or fewer, else an
  -- even share of the row; otherwise each as wide as its label
  local widest = 0
  for i = 1, slots do widest = math.max(widest, ws[i]) end
  local five = (CH.GROW - 4 * CH.GGAP) / 5
  local even = (size == 12 and slots <= 5 and widest <= five and five) or (size == 12 and widest <= room / slots and room / slots) or nil
  local x = 14
  for i = 1, CH.GMAX do
    local b = goalBtns[i]
    if i <= slots then
      local w = even or (sum <= room and (ws[i] + (room - sum) / slots)) or (ws[i] * room / sum)
      b.g, b.more = gs[i], over and i == slots
      b:SetWidth(w)
      b:ClearAllPoints(); b:SetPoint("TOPLEFT", x, -12 - CH.TY2)
      b.t:SetFont(FONT, size, ""); b.t:SetWidth(w - 6)
      b:SetLabel(labs[i])
      b:SetOn(b.g ~= nil and b.g == goal)
      b:Show()
      x = x + w + CH.GGAP
    else b.g, b.more = nil, nil; b:Hide() end
  end
  CH.goalFont = size
end
NS.__goalLayout = CH.layoutGoals
NS.__goalRow = function() return CH.GROW end
NS.__goalFontSize = function() return CH.goalFont or 12 end
CH.heads = {}
-- (2.9.71) the Spec header says where its weights come from
for i, h in ipairs({{"Role(Spec) - Based on WoW Forever Sim", -12 - CH.TYS}, {"Weights", -12 - CH.TY2}, {false, -70 - CH.TY}}) do
  local top = h[2]
  local ln = tex(right, "ARTWORK", C.line, 0.9); ln:SetHeight(1)
  ln:SetPoint("TOPLEFT", 14, top + (h[1] and 18 or 6)); ln:SetPoint("TOPRIGHT", right, "TOPRIGHT", -14, top + (h[1] and 18 or 6))
  local hd = h[1] and label(right, h[1])
  if hd then hd:SetPoint("TOPLEFT", 14, top + 12) end
  CH.heads[i] = {line = ln, t = hd or false}
end
local rSlot = text(right, 20, C.text, "", TITLEFONT)
rSlot:SetPoint("TOPLEFT", 14, -70 - CH.TY)
local rLines = {lab = {}}
for i, l in ipairs({"Equipped", "Theory"}) do
  local y = -98 - (i - 1) * 22 - CH.TY
  local lab = text(right, 10, C.mute); lab:SetPoint("TOPLEFT", 14, y - 3); lab:SetText(string.upper(l)); lab:SetWidth(60)
  rLines.lab[i] = lab
  local ic = right:CreateTexture(nil, "ARTWORK"); ic:SetSize(18, 18); ic:SetPoint("TOPLEFT", 74, y); ic:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local t = text(right, 12, C.text); t:SetPoint("LEFT", ic, "RIGHT", 6, 0); t:SetPoint("RIGHT", right, "RIGHT", -14, 0)
  rLines[i] = {ic = ic, t = t}
end
-- the planned enchant for the selected slot: a button on the Plan line, and a list of every enchant that fits,
-- best for your goal first ("Best for every slot" plans the best one everywhere)
CH.enchBtn = button(right, "", 150, 20)
CH.enchBtn:SetPoint("TOPRIGHT", right, "TOPRIGHT", -14, -119 - CH.TY)
CH.enchBtn.t:SetFont(FONT, 10, ""); CH.enchBtn.t:SetWidth(140); CH.enchBtn.t:SetWordWrap(false)
CH.enchMenu = CreateFrame("Frame", nil, right)
CH.enchMenu:SetFrameStrata("DIALOG"); CH.enchMenu:SetSize(300, 330); CH.enchMenu:EnableMouse(true); CH.enchMenu:Hide()
CH.enchMenu:SetPoint("TOPRIGHT", CH.enchBtn, "BOTTOMRIGHT", 0, -2)
do local bg = tex(CH.enchMenu, "BACKGROUND", C.card2); bg:SetAllPoints(); border(CH.enchMenu, C.line, 0.8) end
CH.enchBest = button(CH.enchMenu, "Back to best", 140, 20, true); CH.enchBest:SetPoint("TOPLEFT", 6, -6)
CH.enchNone = button(CH.enchMenu, "No enchant", 80, 20); CH.enchNone:SetPoint("LEFT", CH.enchBest, "RIGHT", 4, 0)
CH.enchList, CH.enchBody = scroller(CH.enchMenu, 288, 292)
CH.enchList:SetPoint("TOPLEFT", 6, -32)
CH.enchRows = {}
local function enchText(e)
  local parts = {}
  for k, v in pairs(e.st or {}) do table.insert(parts, "+" .. NS.f1(v) .. " " .. ((NS.STATNAME and NS.STATNAME[k]) or k)) end
  table.sort(parts)
  return #parts > 0 and table.concat(parts, ", ") or "an effect (no stats to count)"
end
CH.enchText = enchText
-- the enchants that fit, best for the goal first
function CH.enchChoices(k, goal)
  local E = Bulwark_Data.enchants or {}
  local list = {}
  for _, id in ipairs(NS.enchantsFor(k, NS.DB().plan[k])) do
    table.insert(list, {id = id, e = E[id], v = NS.W.score({st = E[id].st, s = k}, goal)})
  end
  table.sort(list, function(x, y) if x.v ~= y.v then return x.v > y.v end return x.e.n < y.e.n end)
  return list
end
function CH.drawEnch()
  local DB, goal = NS.DB(), NS.W.current()
  local list = CH.enchChoices(sel, goal)
  local y = 0
  for i, c in ipairs(list) do
    local r = CH.enchRows[i]
    if not r then
      r = CreateFrame("Button", nil, CH.enchBody); r:SetSize(278, 34)
      r.hl = tex(r, "HIGHLIGHT", {1, 1, 1}, 0.08); r.hl:SetAllPoints()
      r.mark = tex(r, "BACKGROUND", C.line, 0.4); r.mark:SetAllPoints()
      r.n = text(r, 11, C.text); r.n:SetPoint("TOPLEFT", 6, -3); r.n:SetWidth(266); r.n:SetWordWrap(false)
      r.d = text(r, 10, C.mute); r.d:SetPoint("TOPLEFT", 6, -18); r.d:SetWidth(266); r.d:SetWordWrap(false)
      CH.enchRows[i] = r
    end
    r:SetPoint("TOPLEFT", 0, -y); y = y + 36
    r.id = c.id
    r.mark:SetShown(DB.ench[sel] == c.id)
    r.n:SetText((i == 1 and (GOLD .. "Best  |r") or "") .. qhex(c.e.q or 1) .. c.e.n .. "|r")
    r.d:SetText(enchText(c.e) .. (c.e.src and (GREY .. "  ·  " .. c.e.src .. "|r") or ""))
    r:SetScript("OnClick", function() if NS.enchPick then NS.enchPick(sel, c.id) else DB.ench[sel] = c.id end; NS.sim.touch(); CH.enchMenu:Hide(); NS.say("planned " .. c.e.n .. " for " .. NS.SLOTBYKEY[sel].n .. "."); NS.refreshAll() end)
    r:Show()
  end
  for i = #list + 1, #CH.enchRows do CH.enchRows[i]:Hide() end
  CH.enchList:SetContentHeight(y)
  CH.enchList:Top()
end
CH.enchBtn:SetScript("OnClick", function() if CH.enchMenu:IsShown() then CH.enchMenu:Hide() else CH.drawEnch(); CH.enchMenu:Show() end end)
CH.enchNone:SetScript("OnClick", function() if NS.enchPick then NS.enchPick(sel, nil) else NS.DB().ench[sel] = nil end; NS.sim.touch(); CH.enchMenu:Hide(); NS.refreshAll() end)
-- the best enchant for your goal on every planned item
-- (2.9.39) items: the gear to fit the enchants to, by slot (what you wear, on Enchanting's Equipped view); your theory
-- when left out. Only enchants change: never the gear.
function CH.planBestEnchants(items)
  local DB, goal, n = NS.DB(), NS.W.current(), 0
  items = items or DB.plan
  for _, s in ipairs(NS.SLOTS) do
    if items[s.k] then
      local E = Bulwark_Data.enchants or {}
      local best, bv = nil, 0
      for _, id in ipairs(NS.enchantsFor(s.k, items[s.k])) do
        local v = NS.W.score({st = E[id].st, s = s.k}, goal)
        if v > bv then best, bv = id, v end
      end
      if best then DB.ench[s.k] = best; n = n + 1 end
    end
  end
  return n
end
-- (3.2.0) the plan follows the best by itself; Back to best clears the slots you set by hand
CH.enchBest:SetScript("OnClick", function() if NS.enchBackToBest then NS.enchBackToBest() else CH.planBestEnchants() end; NS.sim.touch(); CH.enchMenu:Hide(); NS.say("back to the best enchant for your goal on every slot."); NS.refreshAll() end)
right:HookScript("OnHide", function() CH.enchMenu:Hide() end)
-- shown in place of Wearing and Plan when no slot is selected
CH.hint = text(right, 11, C.mute); CH.hint:SetPoint("TOPLEFT", 14, -101 - CH.TY); CH.hint:SetPoint("RIGHT", right, "RIGHT", -14, 0)
CH.hint:SetText("Every slot's best item. Click a slot to see only its gear.")
local rTopL = label(right, "Top 15")
rTopL:SetPoint("TOPLEFT", 14, -152 - CH.TY)
rTopL:Hide()
-- Top 15: the fifteen best items for the selected slot, or for every slot in sections by slot when none is selected.
-- BiS list: your goal's one best item per slot, the whole set (both rings and trinkets), or just the selected slot's
CH.vTop = button(right, "Top 15", 80, 18); CH.vTop.t:SetFont(FONT, 10, ""); CH.vTop:SetPoint("TOPLEFT", 12, -146 - CH.TY)
CH.vBis = button(right, "BiS list", 70, 18); CH.vBis.t:SetFont(FONT, 10, ""); CH.vBis:SetPoint("LEFT", CH.vTop, "RIGHT", 2, 0)
CH.vTop:SetScript("OnClick", function() NS.DB().cfg.charView = "top"; P1:Refresh() end)
CH.vBis:SetScript("OnClick", function() NS.DB().cfg.charView = "bis"; P1:Refresh() end)
CH.vNote = text(right, 10, C.mute); CH.vNote:SetPoint("LEFT", CH.vBis, "RIGHT", 8, 0); CH.vNote:SetPoint("RIGHT", right, "RIGHT", -14, 0)
local rList = scroller(right, RW - 16, MH - 174 - CH.TY)
rList:SetPoint("TOPLEFT", 8, -168 - CH.TY)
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
  -- Sim: puts this item in your sim (a custom one when you pick), and the Farm page follows the sim
  r.simB = button(r, "Sim", 38, 18)
  r.simB.t:SetFont(FONT, 10, "")
  r.simB:SetPoint("RIGHT", -8, 0)
  r.simB:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText(self.inSim and "In your sim" or "Sim this item")
    GameTooltip:AddLine(self.inSim and "Your sim wears it, so Gear Hunter hunts it."
      or "Puts it in your sim (a custom sim, made now if you were on Best or off). Gear Hunter follows the sim, so it's hunted too.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  r.simB:SetScript("OnLeave", hideTip)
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
      b.icon.icon:SetDesaturated(b.extra and mode ~= "wear")
      local pk = DB.plan[k]
      b.dot:SetShown(mode == "wear" and not b.extra and pk ~= nil and eq[k] ~= pk)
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
        b.icon:SetItem(emptyTex(k)); b.icon.icon:SetAlpha((k == "oh" and CH.ohOff()) and 0.2 or 0.5)
        b.dot:Hide()
      end
    end
  end
end
-- (2.9.42) the off hand is off when your goal's best hands are a two-hander, or your theory's main hand is one:
-- returns why, or nil
function CH.ohOff(goal)
  local DB = NS.DB()
  local mh = DB.plan.mh and I[DB.plan.mh]
  -- short: it shares the line with Top 15 and BiS list
  if mh and mh.h == 4 then return "two-hander in theory" end
  goal = goal or NS.W.current()
  if NS.W.twoHand and NS.W.twoHand(goal) then
    return ((GD[goal] and (GD[goal].short or GD[goal].name)) or "goal") .. " takes a two-hander"
  end
end

-- a row's Sim button: lit when the sim (your theory) has this item in that slot
function CH.simBtn(r, DB, slot, key)
  local on = NS.sim.on() and DB.plan[slot] == key
  r.simB.inSim = on
  r.simB:SetOn(on)
  r.simB:SetLabel(on and "In sim" or "Sim")
  r.simB:SetScript("OnClick", function() CH.pickItem(slot, key) end)
end

-- the BiS list: your goal's best item for each slot (two for rings and trinkets; the hands are a two-hander alone or a
-- one-hander with an off hand, whichever the goal scores higher).
-- only: a slot type ("head", "finger"...) to list just that slot (both rings or trinkets), or nil for every slot
function CH.drawBis(DB, goal, eq, only)
  local gname = (GD[goal] and (GD[goal].short or GD[goal].name)) or "Avoid"
  CH.vNote:SetText("best for " .. gname)
  local y, i = 0, 0
  local bis = NS.W.bis(goal)
  for _, sl in ipairs(NS.SLOTS) do
    local e = (only == nil or only == NS.slotType(sl.k)) and bis[sl.k] or nil
    if e then
      table.insert(CH.listed, sl.k)
      i = i + 1
      local it = I[e.key]
      local r = row(i)
      r:SetPoint("TOPLEFT", 0, -y)
      r.id = it.id
      r.icon:SetItem(iconOf(it.id), it.q)
      r.name:SetText(GREY .. sl.n .. "  |r" .. qhex(it.q) .. it.n .. "|r" .. ((sl.k == "mh" and bis.twoHand) and (GREY .. "  · two-hander, off hand empty|r") or ""))
      local state = eq[sl.k] == e.key and (GREEN .. "Wearing  ·  |r") or DB.owned[e.key] and (GREEN .. "Collected  ·  |r") or ""
      r.src:SetText(state .. it.src)
      r.delta:SetText(DB.plan[sl.k] == e.key and (PINK .. "planned|r") or "")
      r.mark:SetShown(DB.plan[sl.k] == e.key)
      CH.simBtn(r, DB, sl.k, e.key)
      r:SetScript("OnClick", function() CH.pickItem(sl.k, e.key) end)
      y = y + 50
    end
  end
  for j = i + 1, #rows do rows[j]:Hide() end
  rList:SetContentHeight(y)
end

-- Top 15 for a list of slot keys. More than one: each slot type (rings and trinkets once) gets a header over its 15.
-- (3.10.0) 15, the same ranks Gear Hunter uses (#1 to #15); W.top keeps 15.
-- The difference is against your theory's item in that slot (the first ring or trinket for a pair).
CH.secHeads = {}
local TOPN = 15
local SECNAME = {finger = "Rings", trinket = "Trinkets"}
function CH.secHead(i)
  local h = CH.secHeads[i]
  if not h then
    h = text(rList.child, 13, C.gold, "", TITLEFONT)
    h.line = tex(rList.child, "ARTWORK", C.gold, 0.3); h.line:SetHeight(1)
    h.line:SetPoint("LEFT", h, "RIGHT", 8, -1); h.line:SetPoint("RIGHT", rList.child, "LEFT", RW - 30, 0)
    CH.secHeads[i] = h
  end
  h:Show(); h.line:Show()
  return h
end
function CH.drawTop(DB, goal, eq, keys)
  CH.vNote:SetText("top " .. TOPN .. " for " .. ((GD[goal] and (GD[goal].short or GD[goal].name)) or "Avoid"))
  local y, i, nh, seen = 0, 0, 0, {}
  local off = CH.ohOff(goal)
  if off and #keys == 1 and keys[1] == "oh" then
    CH.vNote:SetText("no off hand: " .. off)
  end
  for _, k in ipairs(keys) do
    local st = NS.slotType(k)
    local list = not seen[st] and not (k == "oh" and off) and NS.W.top(goal, st) or {}
    seen[st] = true
    if #list > 0 then
      if #keys > 1 then
        nh = nh + 1
        local h = CH.secHead(nh)
        h:ClearAllPoints(); h:SetPoint("TOPLEFT", 6, -y - 4)
        h:SetText(SECNAME[st] or NS.SLOTBYKEY[k].n)
        y = y + 26
      end
      local pk = DB.plan[k]
      local pit = pk and I[pk]
      local base = gscore(pit, goal)
      for n = 1, math.min(TOPN, #list) do
        local e = list[n]
        i = i + 1
        table.insert(CH.listed, k)
        local it = I[e.key]
        local r = row(i)
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -y)
        r.id = it.id
        r.icon:SetItem(iconOf(it.id), it.q)
        r.name:SetText(GREY .. "#" .. e.n .. "|r  " .. qhex(it.q) .. it.n .. "|r")
        local state = eq[k] == e.key and (GREEN .. "Wearing  ·  |r") or DB.owned[e.key] and (GREEN .. "Collected  ·  |r") or ""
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
        CH.simBtn(r, DB, k, e.key)
        r:SetScript("OnClick", function() CH.pickItem(k, e.key) end)
        y = y + 50
      end
    end
  end
  for j = i + 1, #rows do rows[j]:Hide() end
  for j = nh + 1, #CH.secHeads do CH.secHeads[j]:Hide(); CH.secHeads[j].line:Hide() end
  rList:SetContentHeight(y)
  return i, nh
end

local function drawRight()
  CH.setRow.draw()
  local DB = NS.DB()
  local goal, glist = NS.W.current()
  local S = NS.spec()
  local pc = NS.playerClass()
  CH.drawClassRow()
  CH.auto.on = S.auto and true or false
  CH.auto.check:SetShown(CH.auto.on)
  CH.drawCustomSpecs()
  for i = 1, 3 do
    local b = specBtns[i]
    local tr = S.trees[i]
    -- short labels that fit; the tree Auto found shows in gold
    if tr then
      b:SetLabel(tr[1]); b:SetOn(not S.auto and S.index == i); b:Show()
      local c = (S.auto and S.index == i) and C.gold or (not S.auto and S.index == i) and C.ink or C.text
      b.t:SetTextColor(c[1], c[2], c[3])
    else b:Hide() end
  end
  CH.layoutGoals(glist, goal)
  local s = sel and NS.SLOTBYKEY[sel]
  local eq = NS.equippedKeys()
  local view = DB.cfg.charView or "top"
  CH.vTop:SetOn(view == "top"); CH.vBis:SetOn(view == "bis")
  for _, l in ipairs(rLines) do l.ic:SetShown(s and true or false); l.t:SetShown(s and true or false) end
  for _, l in ipairs(rLines.lab) do l:SetShown(s and true or false) end
  CH.hint:SetShown(not s)
  CH.hint:SetText(view == "bis" and "Your goal's best item for every slot. Click a slot to see only its gear."
    or "Every slot's top 15. Click a slot to see only its gear.")
  CH.listed = {}
  for _, h in ipairs(CH.secHeads) do h:Hide(); h.line:Hide() end
  if not s then
    CH.enchBtn:Hide(); CH.enchMenu:Hide()
    -- no slot selected: every slot, the top 15 of each in sections, or the BiS list
    rSlot:SetText("All slots")
    if view == "bis" then CH.drawBis(DB, goal, eq, nil)
    else
      local keys = {}
      for _, sl in ipairs(NS.SLOTS) do table.insert(keys, sl.k) end
      CH.drawTop(DB, goal, eq, keys)
    end
    return
  end
  rSlot:SetText(s.n)
  local wl = GetInventoryItemLink("player", s.inv)
  rLines[1].ic:SetTexture(wl and GetInventoryItemTexture("player", s.inv) or emptyTex(sel))
  rLines[1].t:SetText(wl or (GREY .. "nothing|r"))
  local pk = DB.plan[sel]
  local pit = pk and I[pk]
  rLines[2].ic:SetTexture(pit and iconOf(pit.id) or emptyTex(sel))
  rLines[2].t:SetText(pit and (qhex(pit.q) .. pit.n .. "|r") or (GREY .. "nothing planned|r"))
  local pe = DB.ench[sel] and Bulwark_Data.enchants and Bulwark_Data.enchants[DB.ench[sel]]
  CH.enchBtn:SetLabel(pe and (GREEN .. pe.n:gsub("^Enchant [%a%s%-]+ %- ", "") .. "|r") or "Plan an enchant")
  CH.enchBtn:SetShown(#NS.enchantsFor(sel, pk) > 0)
  rLines[2].t:SetPoint("RIGHT", right, "RIGHT", -170, 0)
  if CH.enchMenu:IsShown() then CH.drawEnch() end
  if view == "bis" then
    CH.drawBis(DB, goal, eq, NS.slotType(sel))
    return
  end
  CH.drawTop(DB, goal, eq, {sel})
end

function P1:Refresh()
  CH.simTick()
  bWear:SetOn(mode == "wear"); bPlan:SetOn(mode == "plan")
  local name = UnitName("player") or "?"
  who:SetText(name)
  local sp = NS.selectedSpec and NS.selectedSpec()
  local simName = NS.sim.on() and NS.sim.name()
  local cached = mode == "plan" and CH.viewing and CH.viewSig == CH.planSig() and CH.viewing
  local showing = cached and ("showing " .. cached .. ", cached")
    or (mode == "plan" and (simName and ("simming " .. simName) or ("showing the theory for " .. (sp and sp.name or "your spec"))) or "showing what you wear")
  local pc = NS.playerClass()
  NS.__who2 = who2
  who2:SetText(pc ~= NS.realClass() and string.format("Planning a %s  ·  %s", NS.CLASSLABEL[pc] or pc, showing) or string.format("Level %d %s  ·  %s", UnitLevel("player") or 60, UnitClass("player") or "Paladin", showing))
  CH.gearSetLine()
  drawSlots()
  drawRight()
  local live = NS.liveStats()
  local t = projected(live, mode)
  local goal = NS.W.current()
  local top = topStats(goal == "avoid" and "ehp" or goal, t)
  local base = mode ~= "wear" and projected(live, "wear") or nil
  for i = 1, 5 do
    local e = top[i]
    local c = cells[i]
    if e then
      local v = e.v
      local txt = e.s[3] and (NS.f1(v) .. "%") or num(v)
      if e.k == "df" then txt = (t.def >= t.target and GOLD or "") .. t.def .. (t.def >= t.target and "|r" or "") end
      local lab = string.upper(e.s[1])
      if base then
        -- the theory's (or the sim's) gain or loss against what you wear, under the number: its gear and its spec's talents
        local b0 = e.s[2](base) or 0
        if v > b0 + 0.001 then txt = GREEN .. txt .. "|r" elseif v < b0 - 0.001 then txt = RED .. txt .. "|r" end
        lab = lab .. " " .. CH.delta(v - b0, e.s[3])
      end
      c:SetText(txt); c.l:SetText(lab)
    else
      c:SetText(""); c.l:SetText("")
    end
  end
  CH.stripNow, CH.stripPlan = base, base and t or nil
  updateModel()
end
-- a change as "+53", "-0.45%" (green up, red down), or a grey "=" when it's too small to see
function CH.delta(dv, isPct)
  if math.abs(dv) < (isPct and 0.005 or 0.5) then return "|cff8a8a8a=|r" end
  local s = isPct and string.format("%.2f%%", math.abs(dv)) or num(math.floor(math.abs(dv) + 0.5))
  return (dv > 0 and GREEN .. "+" or RED .. "-") .. s .. "|r"
end
-- hover the strip: every number the theory (or the sim) changes against what you wear
CH.STRIPTIP = {{"Health", "hp"}, {"Armor", "armor"}, {"Defense", "def"}, {"Dodge", "dodge", true}, {"Parry", "parry", true},
  {"Block", "block", true}, {"Block value", "bv"}, {"Stamina", "sta"}, {"Strength", "str"}, {"Agility", "agi"},
  {"Attack power", "ap"}, {"Hit", "hit", true}, {"Crit", "mcrit", true}, {"Intellect", "int"}, {"Spirit", "spi"},
  {"Spell power", "holy"}, {"Healing", "heal"}, {"Spell crit", "scrit", true}, {"Mana", "mana"}}
function CH.stripLines()
  local a, b = CH.stripNow, CH.stripPlan
  if not (a and b) then return nil end
  local o = {}
  for _, e in ipairs(CH.STRIPTIP) do
    local x, y = tonumber(a[e[2]]), tonumber(b[e[2]])
    if x and y and math.abs(y - x) >= (e[3] and 0.005 or 0.5) then table.insert(o, {e[1], CH.delta(y - x, e[3])}) end
  end
  return o
end
strip:EnableMouse(true)
strip:SetScript("OnEnter", function(self)
  local lines = CH.stripLines()
  if not lines then return end
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  local sim = NS.sim.on() and NS.sim.name()
  GameTooltip:SetText(sim and ("Simming " .. sim) or "Your theory", 1, 0.82, 0)
  GameTooltip:AddLine("Against what you wear, with its gear and its spec's talents", 0.6, 0.6, 0.6, true)
  if #lines == 0 then GameTooltip:AddLine("No change", 1, 1, 1) end
  for _, l in ipairs(lines) do GameTooltip:AddDoubleLine(l[1], l[2], 1, 1, 1, 1, 1, 1) end
  GameTooltip:Show()
end)
strip:SetScript("OnLeave", hideTip)
-- (2.9.68) Equipped turns Sim off, Theory turns it on: the header's Sim button and these two always agree
bWear:SetScript("OnClick", function()
  if NS.sim.on() then CH.simToggle() else mode = "wear" end
  P1:Refresh(); if NS.sheetRefresh then NS.sheetRefresh() end
end)
-- the view follows the Sim: on shows your theory (what the sim picked), off what you wear
function CH.mode(m) mode = m end
function CH.simTick() NS.sim.tick() end
function CH.simToggle()
  mode = NS.sim.on() and "wear" or "plan"
  NS.sim.toggle()
end
-- you picked an item: it goes into a custom sim (made now if Best or nothing was in use), and Sim turns on
function CH.pickItem(slot, key)
  local it, s = I[key], NS.SLOTBYKEY[slot]
  local r, made = NS.sim.pick(slot, key)
  mode = "plan"
  NS.say(string.format("%s for %s in %s.%s", it and it.n or key, s and s.n or slot, r.name,
    made and " Sim on: a custom sim keeps your picks (right-click it on the sets line to rename it)." or ""))
  NS.refreshAll()
end
bPlan:SetScript("OnClick", function()
  if not NS.sim.on() then CH.simToggle() else mode = "plan" end
  P1:Refresh(); if NS.sheetRefresh then NS.sheetRefresh() end
end)

-- ---------------------------------------------------------------- Defense: what you wear vs your plan
-- the plan's numbers for the stat sheet (what you'd have with the plan's items swapped in)
NS.planStats = function() return projected(NS.liveStats(), "plan") end
-- the same numbers for what you wear, filled in the same way: the sim's gain or loss is planStats minus these
NS.wearStats = function() return projected(NS.liveStats(), "wear") end

-- ---------------------------------------------------------------- Best runs
-- ---------------------------------------------------------------- Talents (Talents.lua builds it)
do
  local pt = addPage("talents", "Talents", "Interface\\Icons\\Ability_Marksmanship")
  -- Talents' sub-entries: your specs (all of them on the Talents page, the picked one elsewhere)
  local tsub = addSub("talentsSub")
  -- the arrow on Talents opens and closes its sub-menu of specs (open by default; Talents.lua's drawSide)
  local fold = CreateFrame("Button", nil, navs.talents)
  fold:SetSize(30, 34); fold:SetPoint("RIGHT", -4, 0)
  fold.t = text(fold, 12, C.mute); fold.t:SetPoint("CENTER"); fold.t:SetText("v")
  local fhl = tex(fold, "HIGHLIGHT", {1, 1, 1}, 0.06); fhl:SetAllPoints()
  fold:SetScript("OnClick", function()
    local cfg = NS.DB().cfg
    cfg.talentsFold = not cfg.talentsFold or nil
    if NS.talentsPage and NS.talentsPage.drawSide then NS.talentsPage.drawSide() end
  end)
  fold:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText(NS.DB().cfg.talentsFold and "Show your specs" or "Hide your specs")
    GameTooltip:AddLine("Closed, it keeps just the spec you picked.", 1, 1, 1, true)
    GameTooltip:Show()
  end)
  fold:SetScript("OnLeave", hideTip)
  NS.talentsFold = fold
  NS.makeTalentsPage(kit, pt, MW, MH, {frame = tsub, w = SBW - 1, relayout = navLayout, show = function() showPage("talents") end,
    isOpen = function() return current == "talents" end, arrow = fold.t})
end
-- Stat weights (2.9.16: up from Tools), between Talents and Gear Hunter. (2.9.83: Gear sets is folded into Profiles.)
do
  local pw = addPage("weights", "Stat weights", "Interface\\Icons\\INV_Misc_Book_11")
  NS.makeWeightsPage(kit, pw, MW, MH)
end
-- (2.9.97) Dungeons.lua builds it: your plan and your goal's picks from every dungeon, sorted by priority
do
  local P3 = addPage("runs", "Gear Hunter", "Interface\\Icons\\INV_Misc_Map_01")
  NS.makeHunterPage(kit, P3, MW, MH)
end

-- ---------------------------------------------------------------- Dungeons (Dungeons.lua builds it)
-- Item database (ItemDB.lua builds it; a new file needs a full restart): every item, searchable and filtered
if NS.makeItemDBPage then
  local pi = addPage("itemdb", "Item database", "Interface\\Icons\\INV_Misc_Book_09")
  NS.makeItemDBPage(kit, pi, MW, MH)
end
do
  local pd = addPage("dungeons", "Dungeons", "Interface\\Icons\\INV_Misc_Key_10")
  NS.makeDungeonsPage(kit, pd, MW, MH)
end

-- ---------------------------------------------------------------- Tiered sets (DungeonSets.lua builds it; a new file needs a full restart)
-- (2.9.18: Tier 0 and 0.5 are "Tiered sets"; the page once called Other dungeon sets is "Dungeon sets")
-- (2.9.88) the seven set lists are one sidebar entry, Sets, with a row of tabs over them
NS.SETPAGE = {}
NS.SETORDER = {}
local function setPage(key, name, short)
  local p, h = addPage(key, name, nil, {hidden = true, strip = true})
  NS.SETPAGE[key] = short
  table.insert(NS.SETORDER, key)
  return p, h
end
if NS.makeDungeonSetsPage then
  local pd, h = setPage("dsets", "Tiered sets", "Tiered")
  NS.makeDungeonSetsPage(kit, pd, MW, h)
end
if NS.makeChainPage then
  local pc, h = setPage("chain", "Pre-Raid .5", "Pre-Raid .5")
  NS.makeChainPage(kit, pc, MW, h)
end
if NS.makeOtherSetsPage then
  local po, h = setPage("osets", "Dungeon sets", "Dungeon")
  NS.makeOtherSetsPage(kit, po, MW, h)
end
-- (2.9.49) raid (2.9.51), PvP, crafted and world sets, after Dungeon sets (DungeonSets.lua builds them)
if NS.makeKindSetsPage then
  for _, k in ipairs({{"raidsets", "raid", "Raid sets", "Interface\\Icons\\INV_Helmet_29", "Raid"},
      {"pvpsets", "pvp", "PvP sets", "Interface\\Icons\\INV_Jewelry_TrinketPVP_02", "PvP"},
      {"craftsets", "craft", "Crafted sets", "Interface\\Icons\\Trade_BlackSmithing", "Crafted"},
      {"worldsets", "world", "World sets", "Interface\\Icons\\INV_Misc_Map_01", "World"}}) do
    local pk, h = setPage(k[1], k[3], k[5])
    NS.makeKindSetsPage(kit, pk, MW, h, k[2])
  end
end
-- Raids (Raids.lua builds it; a new file needs a full restart)
if NS.makeRaidsPage then
  local pr = addPage("raids", "Raids", "Interface\\Icons\\INV_Misc_Head_Dragon_Black")
  NS.makeRaidsPage(kit, pr, MW, MH)
end

-- ---------------------------------------------------------------- Gear & settings
-- WoWSims data: the raw sim numbers and the math to each goal's weights (Sheet.lua's TAB.raw)
do
  local pr = addPage("sims", "WoWSims data", "Interface\\Icons\\INV_Misc_Note_01")
  local rs = NS.makeSheet(kit, pr, MW, MH, {name = "BulwarkSimsData", title = "WoWSims data", raw = true})
  rs.frame:SetPoint("TOPLEFT")
  rs.frame:Show()
  function pr:Refresh() rs.draw() end
  NS.simsData = rs
end
-- (2.9.77) Gold: every character's gold, this session, the last days and where it went (Extras.lua)
if NS.makeGoldPage then
  local pgo = addPage("gold", "Gold", "Interface\\Icons\\INV_Misc_Coin_02")
  local okG, eG = pcall(NS.makeGoldPage, kit, pgo, MW, MH)
  if not okG and NS.report then NS.report("gold page", eG) end
end
-- (2.9.78) Dungeon runs: the run tracker's history and each dungeon's best and average (Dungeons.lua)
if NS.makeRunsPage then
  local pdr = addPage("druns", "Dungeon runs", "Interface\\Icons\\INV_Misc_PocketWatch_01")
  local okR, eR = pcall(NS.makeRunsPage, kit, pdr, MW, MH)
  if not okR and NS.report then NS.report("dungeon runs page", eR) end
end
-- (2.14.0) Theme art: a test page for 3.0, each theme with a loading screen from the game behind it (above, in this file)
if NS.makeThemeArtPage then
  local pta = addPage("themeart", "Theme art", "Interface\\Icons\\INV_Misc_Spyglass_03")
  local okA, eA = pcall(NS.makeThemeArtPage, kit, pta, MW, MH)
  if not okA and NS.report then NS.report("theme art page", eA) end
end
local P5 = addPage("settings", "Settings", "Interface\\Icons\\INV_Misc_Gear_01", {hidden = true})
-- (2.9.70) the Gear page under Settings is gone from the sidebar: Character's Equip theory and Gear set links do its
-- jobs. Its frame stays hidden so /lab set (My sets) keeps working; /lab gear opens Character.
local P4 = CreateFrame("Frame", nil, win)
P4:SetPoint("TOPLEFT", MX, MY); P4:SetSize(MW, MH); P4:Hide()
-- (2.9.88) Sets: a sidebar entry that opens the set page you used last, and the tabs over every set page
do
  local b = CreateFrame("Button", nil, navC)
  b:SetSize(SBW - 1, 34)
  SK.navItem(b)
  b.icon = itemIcon(b, 24); b.icon:SetPoint("LEFT", 24, 0); b.icon:SetItem("Interface\\Icons\\INV_Shoulder_10", 0); b.icon:EnableMouse(false)
  b.t = text(b, 13, C.text); b.t:SetPoint("LEFT", b.icon, "RIGHT", 10, 0); b.t:SetText("Sets")
  b:SetScript("OnClick", function()
    local k = NS.DB().cfg.setsTab
    if not (k and pages[k]) then k = NS.SETORDER[1] end
    if k then showPage(k) end
  end)
  navs.sets = b
  navEntry.sets = {"page", b}
  local strip = CreateFrame("Frame", nil, win)
  strip:SetPoint("TOPLEFT", MX, MY); strip:SetSize(MW, STRIPH - 6); strip:Hide()
  strip.bg = tex(strip, "BACKGROUND", C.card); strip.bg:SetAllPoints()
  border(strip, C.line, 0.22)
  strip.tabs = {}
  local x = 8
  for _, key in ipairs(NS.SETORDER) do
    local name = NS.SETPAGE[key]
    local tb = button(strip, name, math.max(64, #name * 7 + 20), 22)
    tb.t:SetFont(FONT, 11, "")
    tb:SetPoint("LEFT", x, 0); x = x + tb:GetWidth() + 4
    tb:SetScript("OnClick", function() showPage(key) end)
    tb.key = key
    table.insert(strip.tabs, tb)
  end
  NS.setStrip = function(key)
    local on = NS.SETPAGE[key] ~= nil
    strip:SetShown(on)
    for _, tb in ipairs(strip.tabs) do tb:SetOn(tb.key == key) end
  end
  NS.__setStrip = strip
end
-- (2.9.88) the sidebar, top down: My Character, Simulate, Bulwark, Tools (Settings is the cog in the header)
do
  local order = {
    {"My Character", {"char", "talents", "talentsSub", "enchanting", "arcanums", "professions", "weights"}},
    {"Simulate", {"simclasses", "profiles"}},
    {"Bulwark", {"runs", "itemdb", "dungeons", "raids", "sets"}},
    {"Tools", {"druns", "gold", "sims", "themeart"}},
  }
  local placed, list = {}, {}
  for _, grp in ipairs(order) do
    navHeader(grp[1])
    table.insert(list, navOrder[#navOrder])
    for _, k in ipairs(grp[2]) do
      local e = navEntry[k]
      if e then table.insert(list, e); placed[e] = true end
    end
  end
  -- anything built but not named above goes at the end of Tools, so nothing is lost
  for _, e in ipairs(navOrder) do
    if e[1] ~= "header" and not placed[e] then local seen = false; for _, x in ipairs(list) do if x == e then seen = true end end; if not seen then table.insert(list, e) end end
  end
  for i = #navOrder, 1, -1 do navOrder[i] = nil end
  for i, e in ipairs(list) do navOrder[i] = e end
end
NS.navList = function()
  local out = {}
  for _, e in ipairs(navOrder) do
    if e[1] == "header" then table.insert(out, "# " .. (e[2]:GetText() or ""))
    elseif e[1] == "page" then table.insert(out, e[2].t:GetText() or "") end
  end
  return out
end
navLayout()
-- the subtitle names the sidebar's headers, in their order
sub:SetText(NS.brandSub())
local CW = (MW - 28) / 3
local function section(x, ttl, note, page)
  local c = card(page or P4, CW, MH)
  c:SetPoint("TOPLEFT", x, 0)
  local t = text(c, 18, C.text, "", TITLEFONT); t:SetPoint("TOPLEFT", 16, -14); t:SetText(ttl)
  local n = text(c, 11, C.mute); n:SetPoint("TOPLEFT", 16, -42); n:SetWidth(CW - 32); n:SetWordWrap(true); n:SetText(note)
  return c
end
local c2 = section(0, "Gear", "Put on your plan, or make what you wear your plan.")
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
  NS.sim.touch()
  NS.say(string.format("your plan is now what you're wearing (%d slots).", n))
  NS.refreshAll()
end)
-- My sets (Extras.lua): sets you build from items you own, beside the Gear card
if NS.buildMySets then pcall(NS.buildMySets, P4, kit, CW, MH) end
local gearNote = text(c2, 11, C.mute)
gearNote:SetPoint("TOPLEFT", 16, -200); gearNote:SetWidth(CW - 32); gearNote:SetWordWrap(true)

local c3 = section(0, "General", "What shows, and the boss your numbers are measured against.", P5)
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
    local b = button(parent, o[2], o[3] or 34, 22)
    b:SetPoint("TOPRIGHT", -16 - x, y)
    x = x + (o[3] or 34) + 1
    b.v = o[1]
    b:SetScript("OnClick", function() set(o[1]); for _, z in ipairs(bs) do z:SetOn(get() == z.v) end; NS.refreshAll() end)
    table.insert(bs, b)
  end
  return function() for _, z in ipairs(bs) do z:SetOn(get() == z.v) end end
end
local cfg = function() return NS.DB().cfg end
local upd = {
  seg(c3, -96, "Boss level", {{62, "62"}, {63, "63"}}, function() return cfg().boss end, function(v) cfg().boss = v end),
}
local tg = {
  toggle(c3, -140, "Item tooltips", function() return cfg().tips end, function(v) cfg().tips = v end),
  toggle(c3, -168, "Defense panel on screen", function() return cfg().panel end, function(v) cfg().panel = v; NS.refreshPanel() end),
  toggle(c3, -196, "Minimap button", function() return cfg().minimap ~= false end, function(v) cfg().minimap = v; NS.ui.minimap() end),
  toggle(c3, -224, "Tank numbers in tooltips", function() return cfg().cmp end, function(v) cfg().cmp = v end),
  toggle(c3, -252, "Stats on the character screen", function() return cfg().charSheet end, function(v) cfg().charSheet = v; if NS.ui.dock then NS.ui.dock() end end),
  toggle(c3, -280, "Replace the game's stats", function() return cfg().charReplace ~= false end, function(v) cfg().charReplace = v; if NS.ui.dock then NS.ui.dock() end end),
  -- (2.9.85) Ctrl+C opens Leon's Academy, on the last page you had open (only when Ctrl+C isn't bound to anything else)
  toggle(c3, -308, "Ctrl+C opens Leon's Academy", function() return cfg().ctrlC ~= false end, function(v) cfg().ctrlC = v; NS.ui.bindKey(true) end),
}
-- (3.0.0) the "Game art behind the window" toggle moved to the Look card (3.3.0), as Off, Soft, Medium or Strong
-- a second Settings card: what the rankings and marks consider
local c4 = section(CW + 14, "Items", "What gets ranked and marked.", P5)
NS.settingsCard2 = c4
table.insert(tg, toggle(c4, -110, "Rank greens and low-level gear", function() return cfg().rankAll end, function(v) cfg().rankAll = v end))
local rn = text(c4, 10, C.mute); rn:SetPoint("TOPLEFT", 16, -136); rn:SetWidth(CW - 32); rn:SetWordWrap(true)
rn:SetText("Off: rankings skip greens and gear below level 50, so random drops don't crowd out what you can farm.")
-- (2.9.46) raid loot (Hyjal Summit, the Barrow Deeps) in every ranking, list, mark and Best, as OneForAll's Suggested has it
table.insert(tg, toggle(c4, -164, "Rank raid loot", function() return cfg().rankRaid end, function(v) cfg().rankRaid = v; if NS.extras then NS.extras.clearMarks() end end))
-- (2.9.73) PvP gear (your faction's) in every ranking, list, mark and Best
table.insert(tg, toggle(c4, -188, "Rank PvP gear", function() return cfg().rankPvp end, function(v) cfg().rankPvp = v; if NS.extras then NS.extras.clearMarks() end end))
table.insert(tg, toggle(c4, -214, "Upgrade arrows on items", function() return cfg().marks ~= false end, function(v) cfg().marks = v; if NS.extras then NS.extras.clearMarks() end end))
local mn = text(c4, 10, C.mute); mn:SetPoint("TOPLEFT", 16, -240); mn:SetWidth(CW - 32); mn:SetWordWrap(true)
mn:SetText("A star on items in your plan, an arrow on upgrades: in bags, loot rolls and quest rewards.")
-- (2.9.31) the tooltip's verdict: better or worse for your goal, every stat, your other specs
table.insert(tg, toggle(c4, -290, "Upgrade % in tooltips", function() return cfg().tipVerdict ~= false end, function(v) cfg().tipVerdict = v end))
-- (2.9.84) items learned from the game (Live.lua): hotfixed numbers and items the item data doesn't have yet
table.insert(tg, toggle(c4, -312, "Learn items from the game", function() return cfg().learn ~= false end, function(v) cfg().learn = v end))
-- the feature guide (Guide.lua): open it, and whether it and What's new show after updates (account-wide, like each
-- window's own Don't show again box; 3.6.0 adds What's new's)
local gdL = text(c4, 12, C.text); gdL:SetPoint("TOPLEFT", 16, -336); gdL:SetText("Feature guide and What's new")
local gdN = text(c4, 10, C.mute); gdN:SetPoint("TOPLEFT", 16, -354); gdN:SetWidth(CW - 32); gdN:SetWordWrap(true)
gdN:SetText("After an update the guide opens first, then What's new. /lab guide and /lab news open them too.")
local bGuide = button(c4, "Open the feature guide", CW - 32, 26, true); bGuide:SetPoint("TOPLEFT", 16, -388)
bGuide:SetScript("OnClick", function() if NS.guide then NS.guide.show(true) end end)
local tGuide = toggle(c4, -424, "Show the guide after updates",
  function() return not (NS.guide and NS.guide.never()) end, function(v) if NS.guide then NS.guide.setNever(not v) end end)
table.insert(tg, tGuide)
local tNews = toggle(c4, -448, "Show What's new after updates",
  function() return not (NS.extras and NS.extras.newsNever and NS.extras.newsNever()) end,
  function(v) if NS.extras and NS.extras.setNewsNever then NS.extras.setNewsNever(not v) end end)
table.insert(tg, tNews)
-- (3.3.0) the look: your theme, its picture and how strongly the art shows, in a card of their own (Themes.lua)
SK.lookCard(section(2 * (CW + 14), "Look", "Your theme, its game art behind the window, and how strongly it shows.", P5), CW)
local help = text(c3, 10, C.mute)
help:SetPoint("BOTTOMLEFT", 16, 14); help:SetWidth(CW - 32); help:SetWordWrap(true)
help:SetText("/lab or Ctrl+C opens this window.  /lab mini shows the small panel.  /lab talents, /lab hunt, /lab weights, /lab equip also work. /lab help lists them all.")
function P4:Refresh()
  if SK.lookShow then SK.lookShow() end
  for _, f in ipairs(upd) do f() end
  for _, b in ipairs(tg) do b.Update() end
  local DB = NS.DB()
  local eq = NS.equippedKeys()
  local diff, miss = 0, 0
  for _, s in ipairs(NS.SLOTS) do
    local k = DB.plan[s.k]
    if k and eq[s.k] ~= k then diff = diff + 1; if not DB.owned[k] then miss = miss + 1 end end
  end
  if NS.mySetsRefresh then pcall(NS.mySetsRefresh) end
  gearNote:SetText(diff == 0 and (GREEN .. "You're wearing your whole plan.|r") or string.format("%d slot%s differ from your plan; %d of those items you haven't collected yet.", diff, diff == 1 and "" or "s", miss))
end
P5.Refresh = P4.Refresh

-- ---------------------------------------------------------------- header, sidebar summary, refresh
local function drawChrome()
  hwho:SetText(UnitName("player") or "")
  local live = NS.liveStats()
  hwho2:SetText(string.format("LEVEL %d  ·  VS LEVEL %d BOSS", UnitLevel("player") or 60, NS.DB().cfg.boss))
  -- what the summary shows follows your goal: Defense for tanking, hit for damage, healing for Healing
  local goal = NS.W.current()
  local G = D.goals[goal]
  local kind = (G and G.role == "heal") and "heal" or (G and G.hitKind == "spell") and "spell" or (G and G.role == "dps") and "melee" or "tank"
  -- the plan is the picked spec's gear (Talents' sub-entries), so the summary names that spec
  local sp = NS.selectedSpec and NS.selectedSpec()
  sumRows[2].l:SetText(string.upper(sp and ("Plan · " .. sp.name) or "Your plan"))
  for i, t in ipairs({live, projected(live, "plan")}) do
    local r = sumRows[i]
    if kind == "tank" then
      local short = t.target - t.def
      r.v:SetText(tostring(t.def)); r.v:SetTextColor(unpack(short > 0 and C.text or C.gold))
      r.cap:SetText("/ " .. t.target .. " Defense")
      r.b:Set((t.def - 300) / (t.target - 300), short > 0 and C.line or C.gold)
      r.vd:SetText(verdict(t))
    elseif kind == "melee" or kind == "spell" then
      local h, cap = kind == "spell" and (t.spellHit or t.hit) or t.hit, kind == "spell" and 16 or t.hitCap
      r.v:SetText(NS.f1(h) .. "%"); r.v:SetTextColor(unpack(h >= cap and C.gold or C.text))
      r.cap:SetText("/ " .. cap .. "% " .. (kind == "spell" and "spell hit" or "hit"))
      r.b:Set(h / cap, h >= cap and C.gold or C.line)
      r.vd:SetText(kind == "spell" and string.format("spell crit %s%%  ·  spell power %d", NS.f1(t.scrit or 0), t.holy or 0)
        or string.format("expertise %s%% / 6.5%%  ·  crit %s%%", NS.f1(t.ex or 0), NS.f1(t.mcrit or 0)))
    else
      r.v:SetText(num(t.heal or 0)); r.v:SetTextColor(unpack(C.text))
      r.cap:SetText("healing")
      r.b:Set(math.min(1, (t.heal or 0) / 800), C.line)
      r.vd:SetText(string.format("mana %s  ·  spell crit %s%%", num(t.mana or 0), NS.f1(t.scrit or 0)))
    end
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
      GameTooltip:AddLine(PINK .. "Leon's Academy|r")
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


local function makeSheet(parent, w, h, opts) return NS.makeSheet(kit, parent, w, h, opts) end
local SHW = 372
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
-- a second edge tab: the WoWSims data behind your goals
local simsFly = makeSheet(win, SHW, H - 24, {name = "BulwarkSimsSheet", title = "WoWSims", closeText = "<", sims = true, onClose = function() NS.DB().cfg.sims = false; _G.BulwarkSimsSheet:Hide() end})
simsFly.frame:SetPoint("TOPLEFT", win, "TOPRIGHT", -2, -12)
simsFly.frame:SetFrameLevel((win:GetFrameLevel() or 1) + 22)
local stab = CreateFrame("Button", nil, win)
stab:SetSize(22, 92)
stab:SetPoint("TOP", tab, "BOTTOM", 0, -6)
stab.bg = tex(stab, "BACKGROUND", C.head); stab.bg:SetAllPoints()
border(stab, C.line, 0.55)
local stabHl = tex(stab, "HIGHLIGHT", {1, 1, 1}, 0.08); stabHl:SetAllPoints()
stab.t = text(stab, 11, C.gold)
stab.t:SetPoint("CENTER"); stab.t:SetJustifyH("CENTER"); stab.t:SetWordWrap(true); stab.t:SetWidth(14)
stab.t:SetText("S\nI\nM\nS")
stab:SetScript("OnClick", function() local on = not simsFly.frame:IsShown(); NS.DB().cfg.sims = on; if on then sheet:Hide() end; simsFly.frame:SetShown(on) end)
stab:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText("WoWSims"); GameTooltip:AddLine("The simulator data behind your goal's weights: the Protection run, the Retribution presets, the rating table.", 1, 1, 1, true); GameTooltip:Show() end)
stab:SetScript("OnLeave", hideTip)
sheet:HookScript("OnShow", function() tab:Hide(); stab:Hide(); simsFly.frame:Hide() end)
sheet:HookScript("OnHide", function() tab:Show(); stab:Show() end)
simsFly.frame:HookScript("OnShow", function() tab:Hide(); stab:Hide() end)
simsFly.frame:HookScript("OnHide", function() if not sheet:IsShown() then tab:Show(); stab:Show() end end)
NS.simsFly = simsFly
win:HookScript("OnShow", function() if NS.DB().cfg.sheet then sheet:Show() end end)
-- in the character screen: in place of the game's stats, or beside the window
-- Retail-style clients have one stats pane (CharacterStatsPane). WoW: Forever has none: its stats are a list
-- (CharacterStatsPaneScrollBox, or the pet one) in the frame's right pane, shown on the Character tab of that pane and
-- hidden on Equipment and Titles or when the pane is folded away. Ours covers whichever list is showing, and sits
-- beside the window otherwise. The game's list is hidden (alpha) only while ours covers it.
-- The sheet stays parented to UIParent so nothing of ours is ever a child of the game's frame.
local dock, tryDock
do -- a block of its own: build() is close to Lua's 200-local limit
local DK = {hooked = {}, alphaHooked = {}}
local function frameNamed(n) local f = _G[n]; return type(f) == "table" and f or nil end
-- Forever's stats list (CharacterStatsPaneScrollBox in CharacterFrame.RightPaneHost) first, the pet one when that's
-- the one showing, and a retail-style CharacterStatsPane last: a hidden pane of that name must not hide the list.
local function statsPane()
  local box, pet, old = frameNamed("CharacterStatsPaneScrollBox"), frameNamed("CharacterStatsPanePetScrollBox"), frameNamed("CharacterStatsPane")
  for _, p in ipairs({box, pet, old}) do if p and p:IsVisible() then return p end end
  return box or pet or old
end
NS.statsPane = statsPane
local function unhide()
  if DK.hidden then DK.setting = true; DK.hidden:SetAlpha(1); DK.setting = false; DK.hidden = nil end
end
-- the game sets the list's alpha back on some refreshes: while ours covers it, put it back to 0
local function keepHidden(pane)
  if DK.alphaHooked[pane] or not hooksecurefunc then return end
  DK.alphaHooked[pane] = true
  hooksecurefunc(pane, "SetAlpha", function(self, a)
    if DK.hidden == self and a ~= 0 and not DK.setting then DK.setting = true; self:SetAlpha(0); DK.setting = false end
  end)
end
-- Forever's stats column (233 wide in a 631-wide window; 398 with it folded: CharacterFrame:UpdateSize) is narrower
-- than our sheet. While ours covers it, the window and its RightPaneHost are set to Forever's widths plus the difference,
-- the pane's stone art too, and again after each of Forever's own resizes; when ours stops covering it they're set back
-- to Forever's widths. The window is only touched when that extra changes. Not in combat if it's protected.
-- cfg.charWiden = false turns it off. The sheet is also scaled to fit inside the window whatever its width.
local SHEETW = 360
local PANE_ART = {["UI-Character-Info-Stat-BG"] = true, ["UI-Character-Info-Stat-StoneBG"] = true}
DK.want, DK.applied, DK.sizeHooked = 0, 0, {}
local function setWidths(extra, force)
  local cf = CharacterFrame
  local host = cf and cf.RightPaneHost
  if not (host and host.SetWidth and cf.SetWidth) then return end
  local collapsed = cf.IsRightPaneCollapsed and cf:IsRightPaneCollapsed()
  if collapsed then extra = 0 end
  if extra == DK.applied and not force then return end
  if InCombatLockdown and InCombatLockdown() and cf.IsProtected and cf:IsProtected() then DK.sig = nil return end
  local full, folded = CHARACTER_FRAME_WIDTH or 631, CHARACTER_FRAME_COLLAPSED_WIDTH or 398
  local pane = full - folded
  cf:SetWidth((collapsed and folded or full) + extra)
  host:SetWidth(pane + extra)
  for _, r in ipairs({host:GetRegions()}) do
    local atlas = r.GetAtlas and r:GetAtlas()
    if atlas and PANE_ART[atlas] then r:SetWidth(pane + extra) end
  end
  DK.applied = extra
end
local function widen(covering)
  local cf = CharacterFrame
  local host = cf and cf.RightPaneHost
  if not host then return end
  -- after Forever's own resizes the widths are its own again: put ours back on (hook the UpdateSize it has now)
  if type(cf.UpdateSize) == "function" and DK.sizeHooked[cf] ~= cf.UpdateSize and hooksecurefunc then
    hooksecurefunc(cf, "UpdateSize", function() DK.applied = 0; pcall(setWidths, DK.want, true) end)
    DK.sizeHooked[cf] = cf.UpdateSize
  end
  local want = 0
  if covering and NS.DB().cfg.charWiden ~= false then
    -- the sheet's natural scale (its parent's), never its current one: that already holds the last fit, and sizing
    -- from it shrank the sheet a little more on every placement (0.94 seen in game, 2026-12-11)
    local us, hs = (UIParent and UIParent:GetEffectiveScale()) or 1, host:GetEffectiveScale() or 1
    local pane = (CHARACTER_FRAME_WIDTH or 631) - (CHARACTER_FRAME_COLLAPSED_WIDTH or 398)
    -- what fitScale keeps clear, in screen pixels: its 4-pixel border, the list's inset from the pane's left edge and
    -- the window's right edge past the pane's. Measured from the real frames once they're laid out, then kept.
    local cs, list = cf:GetEffectiveScale() or 1, statsPane()
    local hl, hr, l, r = host.GetLeft and host:GetLeft(), host.GetRight and host:GetRight(), list and list:GetLeft(), cf:GetRight()
    if type(hl) == "number" and type(hr) == "number" and type(l) == "number" and type(r) == "number" then
      DK.gap = math.max(0, (l * (list:GetEffectiveScale() or 1) - hl * hs) - (r * cs - hr * hs))
    end
    want = math.max(0, math.ceil((SHEETW * us + (DK.gap or 0) + 4 * cs) / hs - pane))
  end
  DK.want = want
  setWidths(want)
end
NS.__widen = function() return DK.applied or 0 end
-- true when the window or its right pane isn't the width we set (someone else resized it)
function DK.drifted()
  local cf = CharacterFrame
  local host = cf and cf.RightPaneHost
  if not (host and cf.GetWidth) then return false end
  if cf.IsRightPaneCollapsed and cf:IsRightPaneCollapsed() then return false end
  local full, folded = CHARACTER_FRAME_WIDTH or 631, CHARACTER_FRAME_COLLAPSED_WIDTH or 398
  local w, hw = cf:GetWidth() or 0, host:GetWidth() or 0
  return math.abs(w - (full + DK.want)) > 1 or math.abs(hw - (full - folded + DK.want)) > 1
end
NS.__dockDrifted = function() return DK.drifted() end
local function fitScale(pane)
  local cf = CharacterFrame
  local l, r = pane:GetLeft(), cf:GetRight()
  local ps, cs, us = pane:GetEffectiveScale() or 1, cf:GetEffectiveScale() or 1, UIParent:GetEffectiveScale() or 1
  if not (l and r) then return 1 end
  local w = r * cs - l * ps - 4 * cs -- screen pixels from the list's left edge to just inside the window's border
  if w <= 0 then return 1 end
  return math.max(0.5, math.min(1, w / (SHEETW * us)))
end
NS.__dockScale = function() return dock and dock.frame:GetScale() or 1 end
local function placeDock()
  local cfg = NS.DB().cfg
  if not (dock and CharacterFrame and CharacterFrame:IsShown() and cfg.charSheet) then
    if dock then dock.frame:Hide() end
    unhide()
    pcall(widen, false)
    return
  end
  local pane = statsPane()
  local f = dock.frame
  f:ClearAllPoints()
  f:SetFrameStrata("HIGH")
  f:SetFrameLevel((CharacterFrame:GetFrameLevel() or 1) + 40)
  local covering = cfg.charReplace ~= false and pane and pane:IsVisible() and (pane:GetWidth() or 0) > 50
  pcall(widen, covering and pane == frameNamed("CharacterStatsPaneScrollBox"))
  local okS, sc = pcall(fitScale, pane or CharacterFrame)
  f:SetScale(covering and okS and sc or 1)
  if covering then
    if DK.hidden ~= pane then unhide() end
    f:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
    -- down to the window's bottom edge (the frames can be scaled differently from ours), so the sheet stays inside
    -- the character screen and off the Leon's Academy button under it
    local top, bottom = pane:GetTop(), CharacterFrame:GetBottom()
    local h = 420
    if top and bottom then
      local fs = f:GetEffectiveScale() or 1
      h = (top * (pane:GetEffectiveScale() or fs) - bottom * (CharacterFrame:GetEffectiveScale() or fs)) / fs - 6
    end
    f:SetHeight(math.max(300, h))
    keepHidden(pane)
    DK.hidden = pane; DK.setting = true; pane:SetAlpha(0); DK.setting = false
  else
    unhide()
    f:SetPoint("TOPLEFT", CharacterFrame, "TOPRIGHT", 4, 0)
    f:SetHeight(600)
  end
  f:Show()
end
local function hookShowHide(fr)
  if type(fr) ~= "table" or DK.hooked[fr] then return end
  DK.hooked[fr] = true
  fr:HookScript("OnShow", placeDock)
  fr:HookScript("OnHide", placeDock)
end
-- a button on the character screen, under its bottom right corner, that opens the whole window (/lab)
local function charButton()
  if NS.charButton or not CharacterFrame then return end
  local b = button(CharacterFrame, "Leon's Academy", 132, 26, true)
  b:SetPoint("TOPRIGHT", CharacterFrame, "BOTTOMRIGHT", 0, -2)
  b.t:SetFont(TITLEFONT, 13, "")
  b:SetScript("OnClick", function() if win:IsShown() then win:Hide() else win:Show() end end)
  b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText("Leon's Academy"); GameTooltip:AddLine("Open the whole window (/lab).", 1, 1, 1, true); GameTooltip:Show() end)
  b:SetScript("OnLeave", hideTip)
  NS.charButton = b
end
local function dockSheet()
  if not CharacterFrame then return end
  charButton()
  if not dock then
    dock = makeSheet(UIParent, SHEETW, 600, {name = "BulwarkCharacterSheet", title = "Leon's Academy stats", fill = true})
    hookShowHide(CharacterFrame)
    if hooksecurefunc then
      -- Forever's right pane: switching its tabs and folding it away
      if type(_G.PaperDollFrame_UpdateSidebarTabs) == "function" then hooksecurefunc("PaperDollFrame_UpdateSidebarTabs", placeDock) end
      if type(CharacterFrame.UpdateRightPaneToggleButton) == "function" then pcall(hooksecurefunc, CharacterFrame, "UpdateRightPaneToggleButton", placeDock) end
    end
  end
  if not DK.watch then
    DK.watch = CreateFrame("Frame", nil, UIParent)
    DK.watch:SetScript("OnUpdate", function(self, el)
      if not (CharacterFrame and CharacterFrame:IsShown()) then DK.sig = nil return end
      DK.tick = (DK.tick or 0) + (el or 0)
      if DK.tick < 0.25 then return end
      DK.tick = 0
      local cfg, p = NS.DB().cfg, statsPane()
      local sig = tostring(p) .. tostring(p and p:IsVisible()) .. tostring(cfg.charSheet) .. tostring(cfg.charReplace)
      -- self-heal: something (the game, another addon) can set the window back to its own width without going
      -- through UpdateSize, and our sheet then shrinks to fit (seen 2026-12-11). Put our width back when it drifts.
      local drift = (DK.want or 0) > 0 and DK.drifted()
      if drift then DK.applied = -1 end
      if sig ~= DK.sig or drift then DK.sig = sig; placeDock() end
    end)
    NS.__dockWatch = DK.watch
  end
  -- the stats lists can be made after login; hook any that exist now
  hookShowHide(frameNamed("CharacterStatsPane"))
  hookShowHide(frameNamed("CharacterStatsPaneScrollBox"))
  hookShowHide(frameNamed("CharacterStatsPanePetScrollBox"))
  placeDock()
end
-- report a failure once in chat instead of failing silently
tryDock = function()
  local ok, err = pcall(dockSheet)
  if not ok and not DK.warned then
    DK.warned = true
    NS.say("couldn't put the stat sheet in your character screen: " .. tostring(err))
  end
end
tryDock()
-- a character screen made after login: dock when it opens
if hooksecurefunc and type(_G.ToggleCharacter) == "function" then hooksecurefunc("ToggleCharacter", function() if not dock then tryDock() end end) end
do
  local late = CreateFrame("Frame")
  late:RegisterEvent("ADDON_LOADED")
  late:SetScript("OnEvent", function(self) if dock then self:UnregisterEvent("ADDON_LOADED") elseif CharacterFrame then tryDock() end end)
end
end -- character screen

local baseRefresh = refresh
refresh = function()
  baseRefresh()
  if win:IsShown() then flyout.draw(); simsFly.draw() end
  if dock and dock.frame:IsShown() then dock.draw() end
end

-- ---------------------------------------------------------------- public
local ALIAS = {wowsims = "sims", raw = "sims", loadout = "char", suggest = "char", character = "char", farm = "runs", hunt = "runs", hunter = "runs", dungeon = "dungeons", loot = "dungeons", options = "settings", weight = "weights", ep = "weights", talent = "talents", sync = "char", gear = "char", quests = "chain", t05 = "chain", upgrade = "chain", raid = "raids", hyjal = "raids", onyxia = "raids", barrow = "raids", gearset = "profiles", gearsets = "profiles", sets = "profiles", customs = "profiles", items = "itemdb", item = "itemdb", database = "itemdb", db = "itemdb", tiered = "dsets", tier = "dsets", enchant = "enchanting", enchants = "enchanting", ench = "enchanting", arcanum = "arcanums", libram = "arcanums", librams = "arcanums", profession = "professions", prof = "professions", profs = "professions", trades = "professions", tradeskills = "professions", recipes = "professions", recipe = "professions", classes = "simclasses", class = "simclasses", raidsets = "raidsets", pvp = "pvpsets", crafted = "craftsets", craft = "craftsets", world = "worldsets", money = "gold", coins = "gold", history = "druns", tracker = "druns", run = "druns", timer = "druns", art = "themeart", themes = "themeart", loadscreens = "themeart"}
-- (2.9.85) Ctrl+C: a key of our own, as an override binding (not saved into your key bindings, and never in combat).
-- It opens Leon's Academy, or closes it when it's open. (3.4.1) It opens on the page you last had open (kept across
-- /reload and logins in cfg.tab, see the window's OnShow), like /lab and the minimap button, not always on
-- Character. When Ctrl+C is bound to something else in your key bindings, it's left alone.
local keyBtn = CreateFrame("Button", "LeonsAcademyToggleButton", UIParent)
-- (2.9.86) a key binding clicks on key down or key up (the game's "ActionButtonUseKeyDown"): take both, once a press
keyBtn:RegisterForClicks("AnyUp", "AnyDown")
local keyLast
keyBtn:SetScript("OnClick", function()
  local t = GetTime and GetTime() or 0
  if keyLast and t - keyLast < 0.3 and t >= keyLast then return end
  keyLast = t
  if win:IsShown() then win:Hide() else win:Show() end
end)
local keyOwner = CreateFrame("Frame")
-- bind again when the game loads your key bindings (after login), never in combat; our own binding fires this too
pcall(keyOwner.RegisterEvent, keyOwner, "UPDATE_BINDINGS")
keyOwner:SetScript("OnEvent", function(self, e)
  if e == "PLAYER_REGEN_ENABLED" then
    self:UnregisterEvent("PLAYER_REGEN_ENABLED"); if self.pending then self.pending = nil; NS.ui.bindKey() end
  elseif e == "UPDATE_BINDINGS" and not self.busy then
    self.busy = true; pcall(NS.ui.bindKey); self.busy = nil
  end
end)
NS.ui = {
  bindKey = function(loud)
    if InCombatLockdown and InCombatLockdown() then keyOwner.pending = true; pcall(keyOwner.RegisterEvent, keyOwner, "PLAYER_REGEN_ENABLED"); return end
    if ClearOverrideBindings then pcall(ClearOverrideBindings, keyOwner) end
    NS.ui.keyOn, NS.ui.keyTaken = false, nil
    if cfg().ctrlC == false or not SetOverrideBindingClick then return end
    local cur = GetBindingAction and GetBindingAction("CTRL-C") or ""
    if cur ~= nil and cur ~= "" then
      NS.ui.keyTaken = cur
      if loud then NS.say("Ctrl+C is already bound to " .. cur .. " in your key bindings, so Leon's Academy left it alone. /lab still opens it.") end
      return
    end
    keyOwner.busy = true
    NS.ui.keyOn = pcall(SetOverrideBindingClick, keyOwner, true, "CTRL-C", "LeonsAcademyToggleButton")
    keyOwner.busy = nil
  end,
  -- what Ctrl+C does now, with overrides: "CLICK LeonsAcademyToggleButton:LeftButton" when it's ours
  keyState = function()
    local now = GetBindingAction and GetBindingAction("CTRL-C", true) or "?"
    local saved = GetBindingAction and GetBindingAction("CTRL-C") or "?"
    return now, saved, NS.ui.keyOn, NS.ui.keyTaken
  end,
  keyButton = keyBtn,
  toggle = function() if win:IsShown() then win:Hide() else win:Show() end end,
  open = function(tab) win:Show(); if tab == "stats" or tab == "defense" or tab == "sheet" then setSheet(true) return end; tab = ALIAS[tab] or tab; if tab and pages[tab] then showPage(tab) end end,
  suggest = function(slot) if slot and NS.SLOTBYKEY[slot] then sel = slot end; win:Show(); showPage("char") end,
  page = function(key) return pages[key] end,
  has = function(key) key = ALIAS[key] or key; return key ~= nil and pages[key] ~= nil end,
  refresh = refresh,
  minimap = minimapButton,
  shown = function() return win:IsShown() end,
  sheet = function() win:Show(); setSheet(true) end,
  dock = function() tryDock() end,
  planBestEnchants = function(items) return CH.planBestEnchants(items) end,
  setMode = function(m) CH.mode(m) end,
  getMode = function() return mode end,
  strip = function() local o = {} for i = 1, 5 do o[i] = cells[i].l:GetText() end return o end,
  stripLines = function() return CH.stripLines() end,
  bisNote = function() return CH.vNote:GetText() end,
  listed = function() return CH.listed or {}, sel end, -- the Character list's slot for each row, and the selected slot
  mode = function() return mode end, -- the Character view: "wear" or "plan" (Theory)
  setRow = function() return CH.setRow end,
  pickItem = function(slot, key) CH.pickItem(slot, key) end,
  simToggle = function() CH.simToggle() end,
  charRows = function() return rows end,
  heads = function() return CH.heads end,
  topLabel = function() return rawget(CH.vTop.t, "text") end,
  secHeads = function() local o = {} for _, h in ipairs(CH.secHeads) do if h:IsShown() then table.insert(o, rawget(h, "text") or "?") end end return o end,
  ty = function() return CH.TY1, CH.TYS, CH.TY2, CH.TY end,
  specRow = function() return specBtns, CH.auto, CH.csDrop, CH.csNone, CH.csNew, CH.CSY end,
  wearLabel = function() return rawget(bWear.t, "text") or (bWear.t.GetText and bWear.t:GetText()) end,
  modeButtons = function() return bWear, bPlan end,
  guideSetting = function() tGuide.Update() end,
  newsSetting = function() tNews.Update() end,
  guideButton = function() return bGuide end,
  -- the stat sheet's headline tiles (label value) and its subtitle: live numbers only
  sheetSpec = function() return flyout.frame and flyout.frame.spec or {} end,
  sheetTileFrames = function() return flyout.tiles or {} end, -- (3.8.2) each tile's label, value and change (tests)
  sheetTiles = function() local o = {} for i, c in ipairs(flyout.tiles or {}) do
      local d = c.d and c.d:GetText() or ""
      o[i] = (c.l:GetText() or "") .. " " .. (c.v:GetText() or "") .. (d ~= "" and (" " .. d) or "") end
    return o, flyout.st and flyout.st:GetText() or "" end,
}
end -- build

NS.buildUI = function()
  local ok, err = xpcall(build, function(e) return tostring(e) .. (debugstack and ("\n" .. debugstack(2, 3, 0)) or "") end)
  if ok and NS.ui and NS.ui.bindKey then pcall(NS.ui.bindKey) end
  if not ok then
    NS.uiError = err
    DEFAULT_CHAT_FRAME:AddMessage("|cfff48cbaLeon's Academy|r couldn't build its window: " .. tostring(err))
  end
  return ok
end
