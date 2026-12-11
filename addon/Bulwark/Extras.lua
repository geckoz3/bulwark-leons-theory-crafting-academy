-- Leon's Academy extras: what the game shows you while you play.
--  * Measured avoidance: every enemy swing at you (the game's combat feedback, UNIT_COMBAT for your own unit), counted
--    as missed, dodged, parried, blocked, crit, crushing or hit, for the Defense tab's "Measured in your fights".
--    Since Forever 1.60.1 a hit's size is hidden; whether it landed isn't, so the counts still work. While a bleed is
--    on you nothing is counted (its ticks look like swings), so the shares stay fair. Physical only.
--  * Session log: what changed since you logged in (a gear swap, a Defense skill-up, a level), and what each did to
--    your numbers. The snapshot it compares against is refreshed quietly, so a buff coming or going isn't news.
-- Upgrade marks and the What's new box are further down.
local ADDON, NS = ...
NS = NS or {}
local X = {}
NS.extras = X

local function now() return (GetServerTime and GetServerTime()) or (time and time()) or 0 end
local function issecret(v) return NS.Live and NS.Live.issecret and NS.Live.issecret(v) end
local function hasAura(name, filter)
  if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return false end
  local ok, a = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, filter or "HELPFUL")
  return ok and type(a) == "table"
end

-- ---------------------------------------------------------------- measured avoidance
local BLEEDS = {"Rend", "Deep Wound", "Garrote", "Rupture", "Rake", "Rip", "Pounce Bleed"}
local KINDS = {"miss", "dodge", "parry", "block", "crit", "crush", "hit"}
X.KINDS = KINDS
local function measured()
  local DB = NS.DB and NS.DB()
  if not DB then return nil end
  DB.measured = type(DB.measured) == "table" and DB.measured or {}
  for _, k in ipairs(KINDS) do DB.measured[k] = DB.measured[k] or 0 end
  DB.measured.n = DB.measured.n or 0
  return DB.measured
end
X.measured = measured
function X.bleeding()
  for _, n in ipairs(BLEEDS) do if hasAura(n, "HARMFUL") then return true end end
  return false
end
-- one swing at you: event is the combat feedback's action (WOUND, MISS, DODGE, PARRY, BLOCK...), flag its modifier
-- (CRITICAL, CRUSHING, BLOCK_REDUCED), school 1 = physical
function X.onSwing(event, flag, school)
  if issecret(event) or issecret(flag) then return end
  if school and not issecret(school) and school ~= 1 then return end
  local kind
  if event == "MISS" then kind = "miss"
  elseif event == "DODGE" then kind = "dodge"
  elseif event == "PARRY" then kind = "parry"
  elseif event == "BLOCK" then kind = "block"
  elseif event == "WOUND" then
    kind = (flag == "CRITICAL" and "crit") or (flag == "CRUSHING" and "crush") or (flag == "BLOCK_REDUCED" and "block") or "hit"
  end
  if not kind or X.bleeding() then return end
  local m = measured()
  if not m then return end
  m[kind] = m[kind] + 1
  m.n = m.n + 1
end
-- the shares in percent, or nil before any swing
function X.measuredShares()
  local m = measured()
  if not m or m.n == 0 then return nil end
  local s = {n = m.n}
  for _, k in ipairs(KINDS) do s[k] = m[k] / m.n * 100 end
  s.avoid = s.miss + s.dodge + s.parry
  return s
end
function X.resetMeasured()
  local DB = NS.DB and NS.DB()
  if DB then DB.measured = nil end
end

-- ---------------------------------------------------------------- session log
X.log = {}
local SHOW = {
  {"def", "Defense", "%d"}, {"avoid", "Avoidance", "%.2f%%"}, {"hp", "Health", "%d"}, {"armor", "Armor", "%d"},
  {"ehp", "Effective HP", "%d"}, {"hit", "Hit", "%.2f%%"}, {"ex", "Expertise", "%.2f%%"}, {"holy", "Spell power", "%d"},
}
X.SHOW = SHOW
local function snapshot()
  local ok, t = pcall(function() return NS.liveStats and NS.liveStats() end)
  if not ok or type(t) ~= "table" then return nil end
  local s = {}
  for _, f in ipairs(SHOW) do local v = t[f[1]]; if type(v) == "number" and not issecret(v) then s[f[1]] = v end end
  s.level = UnitLevel and UnitLevel("player") or nil
  return s
end
X.snapshot = snapshot
local function deltas(a, b)
  local out = {}
  if not (a and b) then return out end
  for _, f in ipairs(SHOW) do
    local x, y = a[f[1]], b[f[1]]
    if x and y and math.abs(y - x) > (f[3] == "%d" and 0.5 or 0.005) then table.insert(out, {f[2], y - x, f[3]}) end
  end
  return out
end
X.deltas = deltas
function X.addLog(title, icon, d)
  table.insert(X.log, 1, {at = now(), title = title, icon = icon, d = d or {}})
  while #X.log > 40 do table.remove(X.log) end
end
-- a quiet refresh: the stats as they are now, unless a gear swap is being worked out
function X.quiet()
  if X.pending then return end
  local s = snapshot()
  if not s then return end
  -- a level or a Defense skill-up since the last quiet look is news; anything else (a buff) isn't
  local o = X.snap
  if o and s.level and o.level and s.level > o.level then X.addLog("Reached level " .. s.level, nil, deltas(o, s))
  elseif o and s.def and o.def and s.def > o.def and (s.hp == o.hp) then X.addLog("Defense skill +" .. math.floor(s.def - o.def + 0.5), nil, deltas(o, s)) end
  X.snap = s
end
-- gear changed in slot inv: compare in a moment, once the game's numbers have caught up
function X.gearChanged(inv)
  if X.pending then return end
  X.pending = {before = X.snap or snapshot(), inv = inv}
  local function done()
    local p = X.pending
    X.pending = nil
    if not p then return end
    local after = snapshot()
    local link = GetInventoryItemLink and GetInventoryItemLink("player", p.inv)
    local icon = GetInventoryItemTexture and GetInventoryItemTexture("player", p.inv)
    X.addLog(link and ("Equipped " .. link) or "Took off an item", icon, deltas(p.before, after))
    X.snap = after
  end
  if C_Timer and C_Timer.After then C_Timer.After(0.6, done) else done() end
end

local ev = CreateFrame("Frame")
for _, e in ipairs({"UNIT_COMBAT", "PLAYER_EQUIPMENT_CHANGED", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD", "UNIT_STATS", "UNIT_AURA"}) do
  pcall(ev.RegisterEvent, ev, e)
end
ev:SetScript("OnEvent", function(_, event, a1, a2, a3, a4, a5)
  if event == "UNIT_COMBAT" then
    if a1 == "player" then pcall(X.onSwing, a2, a3, a5) end
  elseif event == "PLAYER_EQUIPMENT_CHANGED" then
    if a1 and a1 >= 1 and a1 <= 19 then X.gearChanged(a1) end
  elseif event == "PLAYER_ENTERING_WORLD" then
    X.snap = nil
    if C_Timer and C_Timer.After then C_Timer.After(2, X.quiet) end
  else
    if (a1 == nil or a1 == "player") then pcall(X.quiet) end
  end
end)
X.frame = ev
