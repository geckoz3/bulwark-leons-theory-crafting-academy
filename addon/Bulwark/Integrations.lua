-- Bulwark: working with other addons.
--  * Minimap button, made as the addon loads so minimap skins (EllesmereUI's) collect it with the others.
--  * A LibDataBroker launcher: shows up in EllesmereUI's top bar (Broker plugin block) and OneForAll's info bar.
--  * OneForAll: a Bulwark page and a settings page in its "3rd party plugins" tab (OneForAll_API, version 1).
--  * Auctionator: last scanned prices and auction house searches, through its public API (Auctionator.API.v1) only.
local ADDON, NS = ...
NS = NS or {}
local PINK, GOLD, RED, GREEN, GREY = "|cfff48cba", "|cffffd35a", "|cffff6b7f", "|cff4fe0a0", "|cffaaaaaa"
local ICON = "Interface\\Icons\\INV_Shield_06"

local function loaded(name)
  local f = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  return f and f(name) and true or false
end
-- EllesmereUI's minimap gathers addon buttons itself: then it places ours, not us
NS.minimapSkinned = function() return loaded("EllesmereUIMinimap") end

-- ---------------------------------------------------------------- Auctionator (public API, read only)
local AH_CALLER = "Leon's Academy"
local function ahAPI()
  local a = rawget(_G, "Auctionator")
  local api = type(a) == "table" and type(a.API) == "table" and a.API.v1
  return type(api) == "table" and api or nil
end
-- the last price Auctionator scanned for an item, in copper, and how many days ago; nil when it has none
function NS.ahPrice(id)
  local api = ahAPI()
  if not api or type(id) ~= "number" or type(api.GetAuctionPriceByItemID) ~= "function" then return nil end
  local ok, price = pcall(api.GetAuctionPriceByItemID, AH_CALLER, id)
  if not ok or type(price) ~= "number" then return nil end
  local age
  if type(api.GetAuctionAgeByItemID) == "function" then
    local ok2, a = pcall(api.GetAuctionAgeByItemID, AH_CALLER, id)
    if ok2 and type(a) == "number" then age = a end
  end
  return price, age
end
-- whether a search can run now: Auctionator is there and the auction house is open
function NS.ahCanSearch()
  local api = ahAPI()
  if not api or type(api.MultiSearchExact) ~= "function" then return false, "Auctionator isn't loaded" end
  local f1, f2 = rawget(_G, "AuctionHouseFrame"), rawget(_G, "AuctionFrame")
  if not ((f1 and f1:IsShown()) or (f2 and f2:IsShown())) then return false, "open the auction house first" end
  return true
end
-- searches the auction house for these item names, in Auctionator's shopping tab
function NS.ahSearch(names)
  local ok, why = NS.ahCanSearch()
  if not ok then return false, why end
  local clean = {}
  for _, n in ipairs(names) do
    n = tostring(n):gsub("[;%^\"]", "")
    if n ~= "" then table.insert(clean, n) end
  end
  if #clean == 0 then return false, "nothing to buy" end
  local ok2, e = pcall(ahAPI().MultiSearchExact, AH_CALLER, clean)
  if not ok2 then return false, tostring(e) end
  return true
end
-- copper as "12g 34s 5c" (shortest form)
function NS.money(c)
  c = math.floor((c or 0) + 0.5)
  local g, s, k = math.floor(c / 10000), math.floor(c / 100) % 100, c % 100
  if g > 0 then return s > 0 and string.format("%dg %ds", g, s) or (g .. "g") end
  if s > 0 then return k > 0 and string.format("%ds %dc", s, k) or (s .. "s") end
  return k .. "c"
end

-- ---------------------------------------------------------------- minimap button (visuals now, clicks once Bulwark is up)
if Minimap and not _G.BulwarkMinimapButton then
  local mm = CreateFrame("Button", "BulwarkMinimapButton", Minimap)
  mm:SetSize(30, 30)
  mm:SetFrameStrata("MEDIUM")
  mm:SetFrameLevel(8)
  mm:SetPoint("CENTER", Minimap, "CENTER", -72, -38)
  local bg = mm:CreateTexture(nil, "BACKGROUND")
  bg:SetSize(22, 22); bg:SetPoint("CENTER")
  bg:SetColorTexture(0.1, 0.04, 0.08, 1)
  local ic = mm:CreateTexture(nil, "ARTWORK")
  ic:SetSize(20, 20); ic:SetPoint("CENTER")
  ic:SetTexture(ICON)
  ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  mm.icon = ic
  local ring = mm:CreateTexture(nil, "OVERLAY")
  ring:SetSize(52, 52); ring:SetPoint("TOPLEFT")
  ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  mm:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  mm.blwVisual = true
end

-- ---------------------------------------------------------------- what the launcher and pages show
local function summary()
  if not (NS.DB and NS.DB() and NS.liveStats) then return nil end
  local t = NS.liveStats()
  local short = t.target - t.def
  local best
  local ok, list = pcall(NS.farmGroups)
  for _, g in ipairs(ok and list or {}) do if g.inst and not g.cleared and g.need > 0 then best = g break end end
  return t, short, best
end
local function verdict(t, short)
  if short > 0 then return string.format("%s%d short|r, bosses crit you %s%%", RED, short, NS.f1(t.crit)) end
  return GOLD .. "Crit immune|r"
end
local function fillTooltip(tt)
  tt:AddLine(PINK .. "Leon's Academy|r")
  local t, short, best = summary()
  if t then
    tt:AddDoubleLine("Defense", string.format("%d / %d", t.def, t.target), 1, 1, 1, 1, 1, 1)
    tt:AddLine(verdict(t, short))
    tt:AddDoubleLine("Uncrushable", string.format("%s / 102.4%%", NS.f1(t.avoid)), 1, 1, 1, 1, 1, 1)
    if best then tt:AddDoubleLine("Best run", best.n, 1, 1, 1, 1, 0.83, 0.35) end
  end
  tt:AddLine(" ")
  tt:AddLine(GREY .. "Left-click: Bulwark  ·  Right-click: stat sheet|r")
end
local function onClick(_, button)
  if not NS.ui then return end
  if button == "RightButton" then NS.ui.sheet() else NS.ui.toggle() end
end

-- ---------------------------------------------------------------- LibDataBroker launcher
local ldb
local function makeBroker()
  local LibStub = _G.LibStub
  local LDB = LibStub and LibStub("LibDataBroker-1.1", true)
  if not LDB or ldb then return end
  ldb = LDB:NewDataObject("Bulwark", {
    type = "data source", label = "Leon's Academy", text = "Leon's Academy", icon = ICON,
    OnClick = onClick,
    OnTooltipShow = function(tt) fillTooltip(tt) end,
  })
end
local function updateBroker()
  if not ldb then return end
  local t, short = summary()
  if not t then return end
  ldb.text = string.format("%s%d|r/%d", short > 0 and "|cffffffff" or GOLD, t.def, t.target)
end

-- ---------------------------------------------------------------- OneForAll
local function oneForAll()
  local api = _G.OneForAll_API
  if not (api and (api.version or 0) >= 1 and api.RegisterPanel) then return end
  local page
  pcall(api.RegisterPanel, {
    addon = "Bulwark", key = "bulwark_main", label = "Leon's Academy", icon = ICON,
    desc = "Protection Paladin pre-raid planner: Defense cap, best runs, stat sheet.",
    create = function(panel)
      local function fs(size, r, g, b, font)
        local s = panel:CreateFontString(nil, "OVERLAY")
        s:SetFont(font or STANDARD_TEXT_FONT, size, "")
        s:SetTextColor(r or 1, g or 1, b or 1)
        s:SetJustifyH("LEFT")
        return s
      end
      local title = fs(34, 0.95, 0.92, 0.94, "Fonts\\MORPHEUS.TTF"); NS.brandFont(title, 34); title:SetPoint("TOPLEFT", 20, -14); title:SetText(NS.BRAND.name)
      local sub = fs(11, 0.7, 0.62, 0.68); sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 4, -1); sub:SetText(NS.brandSub and NS.brandSub() or NS.BRAND.sub)
      local big = fs(40, 1, 1, 1); big:SetPoint("TOPLEFT", 20, -84)
      local cap = fs(15, 0.7, 0.62, 0.68); cap:SetPoint("BOTTOMLEFT", big, "BOTTOMRIGHT", 6, 6)
      local vd = fs(13); vd:SetPoint("TOPLEFT", big, "BOTTOMLEFT", 2, -6)
      local un = fs(12); un:SetPoint("TOPLEFT", vd, "BOTTOMLEFT", 0, -6)
      local br = fs(14, 1, 0.83, 0.35); br:SetPoint("TOPLEFT", un, "BOTTOMLEFT", 0, -18)
      local brI = fs(11, 0.7, 0.62, 0.68); brI:SetPoint("TOPLEFT", br, "BOTTOMLEFT", 0, -4)
      local function btn(txt, x, fn)
        local b = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
        b:SetSize(150, 26); b:SetPoint("TOPLEFT", 20 + x, -270)
        b:SetText(txt); b:SetScript("OnClick", fn)
        return b
      end
      btn("Open Bulwark", 0, function() if NS.ui then NS.ui.open("char") end end)
      btn("Stat sheet", 160, function() if NS.ui then NS.ui.sheet() end end)
      btn("Best runs", 320, function() if NS.ui then NS.ui.open("runs") end end)
      local function refresh()
        local t, short, best = summary()
        if not t then return end
        big:SetText(tostring(t.def)); cap:SetText("/ " .. t.target .. " Defense")
        vd:SetText(verdict(t, short))
        un:SetText(string.format("Uncrushable %s / 102.4%%  ·  Health %d  ·  Armor %d", NS.f1(t.avoid), t.hp or 0, t.armor or 0))
        br:SetText(best and ("Best run: " .. best.n) or "Nothing left to hunt")
        brI:SetText(best and string.format("%d high priority  ·  about %s wanted drops per clear", best.high, NS.f1(best.exp)) or "")
      end
      panel:HookScript("OnShow", refresh)
      page = refresh
      refresh()
    end,
  })
  local function cfg() return NS.DB and NS.DB() and NS.DB().cfg or {} end
  local function after() if NS.refreshAll then NS.refreshAll() end end
  pcall(api.RegisterPanel, {
    addon = "Bulwark", key = "bulwark_settings", label = "Leon's Academy settings", icon = "Interface\\Icons\\INV_Misc_Gear_01",
    desc = "How Bulwark works out your numbers, and what it shows.",
    settings = {
      {type = "heading", text = "Numbers"},
      {type = "dropdown", label = "Boss level", desc = "Raid bosses are 63: crit immune at 440 Defense.", values = {{63, "63 (raid boss)"}, {62, "62 (dungeon boss)"}},
        get = function() return cfg().boss or 63 end, set = function(v) cfg().boss = v; after() end},
      {type = "slider", label = "Precision talent", desc = "Only used when the game doesn't report your hit.", min = 0, max = 3, step = 1,
        get = function() return cfg().prec or 3 end, set = function(v) cfg().prec = v; after() end},
      {type = "heading", text = "Tooltips"},
      {type = "toggle", label = "Leon's Academy lines in item tooltips", desc = "Goal ranks, where it drops, your plan.",
        get = function() return cfg().tips end, set = function(v) cfg().tips = v end},
      {type = "toggle", label = "Compare with what you wear", desc = "Defense, avoidance, health and EHP if you wore it.",
        get = function() return cfg().cmp end, set = function(v) cfg().cmp = v end},
      {type = "heading", text = "On screen"},
      {type = "toggle", label = "Stat sheet beside the character screen",
        get = function() return cfg().charSheet end, set = function(v) cfg().charSheet = v; if NS.ui and NS.ui.dock then NS.ui.dock() end end},
      {type = "toggle", label = "Small Defense panel",
        get = function() return cfg().panel end, set = function(v) cfg().panel = v; if NS.refreshPanel then NS.refreshPanel() end end},
      {type = "toggle", label = "Minimap button",
        get = function() return cfg().minimap ~= false end, set = function(v) cfg().minimap = v; if NS.ui then NS.ui.minimap() end end},
      {type = "dropdown", label = "Theme", desc = "Class colours or a Forever theme. Applies after a reload.",
        values = (function() local v = {} for _, t in ipairs(NS.THEMES or {}) do table.insert(v, {t[1], t[2]}) end return v end)(),
        get = function() return cfg().theme or "paladin" end, set = function(v) cfg().theme = v end},
      {type = "button", label = "Apply the theme", text = "Reload", onClick = function() if ReloadUI then ReloadUI() end end},
      {type = "button", label = "Check Bulwark's numbers against the game", text = "Check", onClick = function() if SlashCmdList.BULWARK then SlashCmdList.BULWARK("check") end end},
    },
  })
  NS.ofaRefresh = function()
    if page then pcall(page) end
    if api.RefreshPanel then pcall(api.RefreshPanel, "bulwark_settings") end
  end
end
oneForAll()

-- ---------------------------------------------------------------- after login (every addon is loaded by then)
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
  pcall(makeBroker)
  pcall(updateBroker)
end)
NS.integrationsRefresh = function()
  pcall(updateBroker)
end


