-- Minimal WoW API mock for smoke-testing Bulwark outside the game.
local log = {}
_G.__log = log
local function noop() end
local Obj = {}
local DATA = {scripts=1, hooks=1, events=1, lines=1, text=1, shown=1, onClick=1, kind=1, name=1, GetItem=1, points=1, scale=1}
Obj.__index = function(t, k)
  local v = rawget(Obj, k); if v then return v end
  if DATA[k] then return nil end
  return function(self, ...) return nil end
end
function Obj:SetScript(name, fn) self.scripts = self.scripts or {}; self.scripts[name] = fn end
function Obj:HookScript(name, fn) self.hooks = self.hooks or {}; self.hooks[name] = fn end
function Obj:GetScript(name) return self.scripts and self.scripts[name] end
function Obj:SetText(t) self.text = t end
function Obj:GetText() return self.text or "" end
function Obj:Show() self.shown = true; if self.scripts and self.scripts.OnShow then self.scripts.OnShow(self) end end
function Obj:Hide() self.shown = false end
function Obj:IsShown() return self.shown end
function Obj:RegisterEvent(e) self.events = self.events or {}; self.events[e] = true end
-- (3.9.0) parents are kept, so a test can tell which card (if any) sits behind a line of text
local fonts = {}
_G.__fonts = fonts
function Obj:CreateFontString() local t = setmetatable({}, Obj); rawset(t, "_p", self); table.insert(fonts, t); return t end
function Obj:GetParent() return rawget(self, "_p") end
function Obj:SetParent(p) rawset(self, "_p", p) end
function Obj:SetPoint(p, rel, rp, x, y)
  self.points = self.points or {}
  if type(rel) ~= "table" then rel, rp, x, y = nil, p, rel, rp end
  table.insert(self.points, {p, rel, rp or p, x or 0, y or 0})
end
function Obj:ClearAllPoints() self.points = nil end
-- sizes and scrolling, for layout checks (the sidebar's scroll)
function Obj:SetSize(w, h) rawset(self, "_w", w); rawset(self, "_h", h) end
function Obj:SetWidth(w) rawset(self, "_w", w) end
function Obj:SetHeight(h) rawset(self, "_h", h) end
function Obj:GetWidth() return rawget(self, "_w") end
function Obj:GetHeight() return rawget(self, "_h") end
function Obj:SetVerticalScroll(v) rawset(self, "_vs", v) end
function Obj:GetVerticalScroll() return rawget(self, "_vs") or 0 end
function Obj:SetAlpha(v) rawset(self, "_a", v) end
function Obj:GetAlpha() return rawget(self, "_a") or 1 end
-- frame levels: unset is 1, so a frame that must sit above another has to say so (a later frame wins a tie in game)
function Obj:SetFrameLevel(v) rawset(self, "_lvl", v) end
-- (3.10.1) remember the font a font string was given (the gold tracker test checks which one draws the total)
function Obj:SetFont(f, size, flags) rawset(self, "_font", f); return true end
function Obj:GetFont() return rawget(self, "_font"), 12, "" end
function Obj:GetFrameLevel() return rawget(self, "_lvl") or 1 end
function Obj:SetScale(v) self.scale = v end
function Obj:GetScale() return self.scale or 1 end
function Obj:GetPoint(i)
  local pt = self.points and self.points[i or 1]
  if not pt then return "CENTER", nil, "CENTER", 0, 0 end
  return pt[1], pt[2], pt[3], pt[4], pt[5]
end
function Obj:AddLine(t) self.lines = self.lines or {}; table.insert(self.lines, t) end
function Obj:AddDoubleLine(a, b) self.lines = self.lines or {}; table.insert(self.lines, a .. " || " .. b) end
local frames = {}
function CreateFrame(kind, name, parent, template) local f = setmetatable({kind = kind, name = name}, Obj); rawset(f, "_p", parent); table.insert(frames, f); if name then _G[name] = f end; return f end
_G.__frames = frames
UIParent = setmetatable({}, Obj); UISpecialFrames = {}; BackdropTemplateMixin = {}
ChatFontNormal = {}
DEFAULT_CHAT_FRAME = {AddMessage = function(_, m) table.insert(log, m) end}
GameTooltip = setmetatable({}, Obj); ItemRefTooltip = setmetatable({}, Obj)
C_Timer = {After = function(_, fn) fn() end}
SlashCmdList = {}
function GetServerTime() return 1797000000 end
function GetQuestResetTime() return 3600 end
function UnitDefense() return 320, 120 end
function GetDodgeChance() return 9.5 end
function GetParryChance() return 15.6 end
function GetBlockChance() return 10.6 end
function UnitRace() return "Human", "Human" end
function UnitArmor() return 6000, 6646 end
function UnitHealthMax() return 5056 end
function GetSpellBonusDamage() return 173 end
function InCombatLockdown() return false end
function ClearCursor() end
function GetInstanceInfo() return "Scholomance" end
_G.__equipped = {}
_G.__bags = {[0] = {}}
local function link(key, ench)
  local it = Bulwark_Data.items[key]; local id = key:match("^(%d+)")
  return string.format("|cff0070dd|Hitem:%s:%s:::::::60:::::|h[%s]|h|r", id, ench or "", it.n)
end
_G.__link = link
function GetInventoryItemLink(_, inv) local e = __equipped[inv]; return e and link(e[1], e[2]) end
function GetInventoryItemID(_, inv) local e = __equipped[inv]; return e and tonumber(e[1]) end
C_Container = {
  GetContainerNumSlots = function(bag) return __bags[bag] and 16 or 0 end,
  GetContainerItemLink = function(bag, slot) local k = __bags[bag] and __bags[bag][slot]; return k and link(k) end,
  PickupContainerItem = function(bag, slot) _G.__cursor = __bags[bag][slot]; __bags[bag][slot] = nil end,
}
-- how many of an item you have: bags, and with includeBank the bank too (__bank: {id = count})
_G.__bank = {}
function GetItemCount(id, bank)
  id = tonumber(id); local n = 0
  for _, bag in pairs(__bags) do for _, k in pairs(bag) do if tonumber(tostring(k):match("^(%d+)")) == id then n = n + 1 end end end
  if bank then n = n + (__bank[id] or 0) end
  return n
end
function EquipCursorItem(inv) __equipped[inv] = {__cursor}; _G.__cursor = nil end
