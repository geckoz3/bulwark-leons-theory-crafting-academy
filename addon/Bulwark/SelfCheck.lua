-- Leon's Academy self-check. /lab selftest runs the addon's own checks inside the game and saves the results in
-- BulwarkCheckDB, which the game writes to WTF\Account\<account>\SavedVariables\Bulwark.lua on /reload or logout.
-- tools/read_selfcheck.py finds that file and prints the report.
-- It also keeps the Lua errors Leon's Academy raises (or reports in chat) while you play, so they're in the file too.
-- Each check guards on the feature it tests: a feature this build doesn't have is skipped, not failed.
-- The checks only read, open pages and switch goals or specs for a moment; your settings are put back when it ends.
local ADDON, NS = ...
NS = NS or {}
local PINK, GREEN, RED, GOLD, GREY = "|cfff48cba", "|cff4fe0a0", "|cffff6b7f", "|cffffd35a", "|cffaaaaaa"
local MAXERR, MAXRUNS = 40, 10

local SC = {buf = {}, checks = {}}
NS.selfCheck = SC
local function now() return (GetServerTime and GetServerTime()) or (time and time()) or 0 end
local dateFn = date or (os and os.date)
local function stamp() return dateFn and dateFn("%Y-%m-%d %H:%M:%S") or "" end
SC.session = now() -- errors raised since this load are "this session"
-- In combat the game can hand us chat text as a secret value: reading it is itself an error, so never touch one.
local function issecret(v) return issecretvalue ~= nil and issecretvalue(v) and true or false end
SC.issecret = issecret
local function plain(s)
  if s ~= nil and issecret(s) then return "(hidden by the game)" end
  return (tostring(s or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
end
local function say(msg) -- our own lines aren't errors, whatever words they hold
  if not DEFAULT_CHAT_FRAME then return end
  SC.inChat = true
  pcall(DEFAULT_CHAT_FRAME.AddMessage, DEFAULT_CHAT_FRAME, PINK .. "Leon's Academy|r " .. msg)
  SC.inChat = false
end

-- ---------------------------------------------------------------- saved results
-- BulwarkCheckDB = {v = 1, runs = {newest last}, errors = {newest last}}. Saved variables arrive with ADDON_LOADED,
-- so anything caught before that waits in SC.buf.
local function db()
  if not SC.loaded then return nil end
  if type(BulwarkCheckDB) ~= "table" then BulwarkCheckDB = {} end
  local d = BulwarkCheckDB
  d.v = 1
  d.runs = type(d.runs) == "table" and d.runs or {}
  d.errors = type(d.errors) == "table" and d.errors or {}
  return d
end
local function trim(list, n) while #list > n do table.remove(list, 1) end end

-- ---------------------------------------------------------------- catching errors
local function record(kind, msg)
  msg = plain(msg):sub(1, 700)
  local e = {when = now(), date = stamp(), kind = kind, msg = msg, step = SC.step, session = SC.session, count = 1}
  if SC.run then table.insert(SC.run.errs, e) end
  local d = db()
  local list = d and d.errors or SC.buf
  for _, o in ipairs(list) do
    if o.msg == msg and o.session == SC.session then o.count = (o.count or 1) + 1; o.when, o.date = e.when, e.date; return end
  end
  table.insert(list, e)
  trim(list, MAXERR)
end
SC.record = record

-- errors the addon catches itself and reports in chat ("Leon's Academy error in ...", "couldn't ...")
local function onChat(_, msg)
  if SC.inChat or msg == nil or issecret(msg) or type(msg) ~= "string" then return end
  local p = plain(msg)
  local ours = p:find("^Leon's Academy") or p:find("^Bulwark")
  if ours and (p:find(" error in ", 1, true) or p:find("couldn't", 1, true) or p:find("failed to load", 1, true)
      or p:find("didn't finish loading", 1, true) or p:find("^Leon's Academy stat sheet: ")) then
    SC.inChat = true
    pcall(record, "reported", p)
    SC.inChat = false
  end
end
SC.onChat = onChat
if hooksecurefunc and type(DEFAULT_CHAT_FRAME) == "table" then pcall(hooksecurefunc, DEFAULT_CHAT_FRAME, "AddMessage", onChat) end

-- Lua errors from the addon's own files that nothing caught. The game's handler (or BugSack's) still runs after ours.
if seterrorhandler and geterrorhandler then
  local prev = geterrorhandler()
  pcall(seterrorhandler, function(msg, ...)
    if type(msg) == "string" and msg:find("AddOns[\\/]" .. ADDON .. "[\\/]") then pcall(record, "lua", msg) end
    if prev then return prev(msg, ...) end
  end)
end

local ev = CreateFrame("Frame")
for _, e in ipairs({"ADDON_LOADED", "PLAYER_LOGIN", "ADDON_ACTION_BLOCKED", "ADDON_ACTION_FORBIDDEN"}) do pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, event, a1, a2)
  if (event == "ADDON_LOADED" and a1 == ADDON) or (event == "PLAYER_LOGIN" and not SC.loaded) then
    SC.loaded = true
    local d = db()
    for _, e in ipairs(SC.buf) do table.insert(d.errors, e) end
    SC.buf = {}
    trim(d.errors, MAXERR)
  elseif (event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN") and a1 == ADDON then
    record("blocked", event .. ": " .. tostring(a2))
  end
end)

-- ---------------------------------------------------------------- checks
-- A check returns status, detail ("pass", "warn", "fail" or "skip"), or later(seconds, fn) to finish after a delay.
-- need(cond, why) skips the check when this build or this character doesn't have what it tests.
local SKIP = {}
local function need(cond, why) if not cond then error({[SKIP] = why}, 0) end return cond end
local function later(sec, fn) return {later = sec, fn = fn} end
local function add(id, name, fn) table.insert(SC.checks, {id = id, name = name, fn = fn}) end
local function count(t) local n = 0 for _ in pairs(t or {}) do n = n + 1 end return n end
local function cfg() return NS.DB().cfg end
local function cls() return select(2, UnitClass("player")) end
local function f1(x) return string.format("%.1f", (tonumber(x) or 0) + 0.0) end

add("load", "Addon loaded", function()
  if not (NS.W and NS.DB and NS.DB()) then return "fail", "Core.lua didn't finish loading; type /lab to see why" end
  return "pass", string.format("version %s", SC.version or "?")
end)

add("data", "Item data", function()
  local D = need(Bulwark_Data, "Data.lua didn't load")
  local n = count(D.items)
  if n < 500 then return "fail", n .. " items in Data.lua" end
  local extra = D.classes and (", rules for " .. count(D.classes) .. " classes") or ""
  return "pass", string.format("%d items, %d goals%s", n, #(D.goalOrder or {}), extra)
end)

add("window", "Window builds", function()
  if NS.uiError then return "fail", NS.uiError end
  if not NS.ui then return "fail", "the window wasn't built" end
  return "pass", ""
end)

add("pages", "Every page opens", function()
  need(NS.ui, "no window")
  local n = 0
  for _, t in ipairs({"char", "talents", "weights", "runs", "settings"}) do
    local ok, err = pcall(NS.ui.open, t)
    if not ok then return "fail", t .. ": " .. tostring(err) end
    n = n + 1
  end
  pcall(NS.ui.refresh)
  return "pass", n .. " pages opened"
end)

-- (3.8.0) the header's Comment and Report issue buttons each open the copy box with their address
add("links", "Comment and Report issue", function()
  local HB = NS.__headBar
  need(HB and HB.linkBox and HB.issue and HB.comment, "no Comment or Report issue button in this build")
  local got = {}
  for _, k in ipairs({"comment", "issue"}) do
    local f = HB.linkBox(k)
    if not f then return "fail", k .. ": the box didn't open" end
    local u = f.edit:GetText()
    f:Hide()
    if u ~= NS.LINKS[HB.LINK[k][3]] or not u:find("^https://") then return "fail", k .. ": the box shows " .. tostring(u) end
    got[#got + 1] = u:match("^https://([^/]+)")
  end
  return "pass", table.concat(got, ", ")
end)

add("sheet", "Stat sheet, every tab", function()
  need(NS.ui and NS.ui.sheet, "no stat sheet in this build")
  NS.ui.sheet()
  local tabs = {"over", "def", "off", "heal", "gear", "tal"}
  for _, t in ipairs(tabs) do
    cfg().sheetTab = t
    local ok, err = pcall(NS.ui.refresh)
    if not ok then return "fail", t .. ": " .. tostring(err) end
  end
  local f = _G.BulwarkStatSheet
  if not f then return "fail", "the sheet frame wasn't made" end
  local snap = NS.sheetSnapshot and NS.sheetSnapshot()
  return "pass", #tabs .. " tabs drew" .. (type(snap) == "table" and (", " .. tostring(snap.cls or "")) or "")
end)

-- (3.4.0) every Show as choice your class has shows six headline tiles, each with a name
add("sheetsix", "Stat sheet's six headline tiles for each Show as choice", function()
  need(NS.ui and NS.ui.sheet and NS.ui.sheetTiles and NS.sheetSix, "not in this build")
  NS.ui.sheet()
  local was = cfg().sheetRole
  local f = _G.BulwarkStatSheet
  local done, bad = {}, nil
  for _, rl in ipairs({"auto", "tank", "dps", "healer"}) do
    local b = f and f.roleBtns and f.roleBtns[rl]
    if rl == "auto" or (b and b:IsShown()) then
      cfg().sheetRole = rl
      local ok, err = pcall(NS.ui.refresh)
      if not ok then bad = rl .. ": " .. tostring(err); break end
      local n = 0
      for _, s in ipairs(NS.ui.sheetTiles()) do if s:match("^%u") then n = n + 1 end end
      if n ~= 6 then bad = rl .. " shows " .. n .. " named tiles"; break end
      table.insert(done, rl)
    end
  end
  cfg().sheetRole = was
  pcall(NS.ui.refresh)
  if bad then return "fail", bad end
  return "pass", "six tiles for " .. table.concat(done, ", ")
end)

add("charscreen", "Stat sheet in the character screen", function()
  need(CharacterFrame, "no character screen")
  need(not (InCombatLockdown and InCombatLockdown()), "in combat")
  local open = type(ToggleCharacter) == "function" and function() ToggleCharacter("PaperDollFrame") end
    or (ShowUIPanel and function() ShowUIPanel(CharacterFrame) end)
  local close = HideUIPanel and function() HideUIPanel(CharacterFrame) end or open
  need(open, "can't open the character screen from here")
  local was = CharacterFrame:IsShown()
  if not was then open() end
  return later(0.4, function()
    local ok, st, det = pcall(function()
      if not CharacterFrame:IsShown() then return "fail", "the character screen didn't open" end
      local btn = NS.charButton and "Leon's Academy button there" or "no Leon's Academy button"
      if cfg().charSheet == false then return NS.charButton and "pass" or "fail", btn .. "; the sheet is turned off in settings" end
      local f = _G.BulwarkCharacterSheet
      -- (3.22.2) it shows only over a stats list (beside the window it covered Forever's tabs)
      local list = NS.statsPane and NS.statsPane()
      if f and not f:IsShown() and not (list and list:IsVisible()) then return "warn", "no stats list showing, so the sheet stays hidden; " .. btn end
      if not (f and f:IsShown()) then return "fail", "the sheet didn't show; " .. btn end
      local _, rel = f:GetPoint(1)
      local beside = rel == nil or rel == CharacterFrame
      local where = beside and "beside the character screen" or ("over " .. tostring(rel.GetName and rel:GetName() or "the stats list"))
      if beside and cfg().charReplace ~= false then return "warn", "no stats list found, so it sits " .. where .. "; " .. btn end
      local sc = NS.__dockScale and NS.__dockScale() or 1
      local fits = beside or ((f:GetRight() or 0) * f:GetEffectiveScale() <= (CharacterFrame:GetRight() or 0) * CharacterFrame:GetEffectiveScale() + 1)
      if not fits then return "warn", "shown " .. where .. " but it runs past the window's right edge (scale " .. string.format("%.2f", sc) .. "); " .. btn end
      local wid = NS.__widen and NS.__widen() or 0
      local cw, hw = CharacterFrame:GetWidth() or 0, (CharacterFrame.RightPaneHost and CharacterFrame.RightPaneHost:GetWidth()) or 0
      local sizes = string.format(" window %d wide, pane %d (game's own %s/%s)", cw, hw, tostring(CHARACTER_FRAME_WIDTH), tostring(CHARACTER_FRAME_COLLAPSED_WIDTH))
      -- shrunk to fit: the widening didn't take, so the sheet's text is small
      if not beside and sc < 0.95 then
        return "warn", "shown " .. where .. string.format(" but shrunk to %.2f (widened by %d, drifted: %s);", sc, wid,
          tostring(NS.__dockDrifted and NS.__dockDrifted())) .. sizes .. "; " .. btn
      end
      -- (3.22.7) how it's drawn, to tell "shown" from "seen": the sheet's alpha, layer, size and place, and the pane's
      local function lay(x)
        if type(x) ~= "table" or not x.GetFrameLevel then return "none" end
        return string.format("%s/%d a%.2f%s", tostring(x.GetFrameStrata and x:GetFrameStrata()), x:GetFrameLevel() or 0,
          x.GetEffectiveAlpha and x:GetEffectiveAlpha() or -1, x.IsVisible and (x:IsVisible() and "" or " hidden") or "")
      end
      local diag = string.format("; drawn: sheet %s %dx%d at %d,%d; window %s; host %s; list %s", lay(f), f:GetWidth() or 0,
        f:GetHeight() or 0, f:GetLeft() or -1, f:GetTop() or -1, lay(CharacterFrame), lay(CharacterFrame.RightPaneHost), lay(list))
      -- (3.22.8) the highest frame of the character screen under the sheet's box, which the sheet now sits above
      local o = NS.__dockOver and NS.__dockOver()
      if o then
        local nm = o.name
        if not nm and o.frame.GetParent then local par = o.frame:GetParent(); nm = "child of " .. tostring(par and par.GetName and par:GetName()) end
        diag = diag .. string.format("; highest under it: %s %s/%d", tostring(nm), o.strata, o.level)
      end
      return NS.charButton and "pass" or "fail", "shown " .. where .. (beside and "" or string.format(", inside the window (widened by %d, scale %.2f);", wid, sc) .. sizes) .. "; " .. btn .. diag
    end)
    if not was and CharacterFrame:IsShown() then pcall(close) end
    if not ok then error(st, 0) end
    return st, det
  end)
end)

add("live", "Live stats", function()
  need(NS.liveStats, "no live stats")
  local t = need(NS.liveStats(), "no reading yet")
  local bits = {}
  for _, k in ipairs({"def", "dodge", "parry", "block", "hit", "hp", "armor"}) do
    if type(t[k]) == "number" then table.insert(bits, k .. " " .. f1(t[k])) end
  end
  if #bits == 0 then return "fail", "no numbers read" end
  if UnitDefenseSkill and type(t.def) == "number" then
    local base, mod = UnitDefenseSkill("player")
    if type(base) == "number" and math.abs((base + (mod or 0)) - t.def) > 0.5 then
      return "fail", string.format("Defense %s, the game says %s", f1(t.def), f1(base + (mod or 0)))
    end
  end
  if t.stale then return "warn", "some values hidden in combat; " .. table.concat(bits, ", ") end
  return "pass", table.concat(bits, ", ")
end)

add("accuracy", "Item data matches the game", function()
  need(NS.Live and NS.Live.accuracy, "no accuracy check")
  local a = NS.Live.accuracy()
  if a.ok + a.bad + a.missing == 0 then return "skip", "nothing equipped" end
  local d = string.format("%d match, %d differ, %d not in the list", a.ok, a.bad, a.missing)
  if a.bad + a.missing > 0 then
    local l = {}
    for i = 1, math.min(3, #a.lines) do l[i] = a.lines[i] end
    return "warn", d .. ": " .. table.concat(l, " | ")
  end
  return "pass", d
end)

add("talents", "Talents read", function()
  need(NS.talentTree, "no Talents in this build")
  need((UnitLevel("player") or 0) >= 10, "below level 10")
  local T = NS.talentTree(true)
  if not T.configID then return "fail", "no talent config from the game" end
  if #T.list == 0 then return "fail", "no talents read from the tree" end
  local g = {}
  for _, x in ipairs(T.groups or {}) do table.insert(g, tostring(x.name or "?") .. " " .. tostring(x.points or 0)) end
  if T.budget and T.spent > T.budget then return "fail", string.format("%d points spent of %d", T.spent, T.budget) end
  return "pass", string.format("%d talents, %d of %s points (%s)", #T.list, T.spent, tostring(T.budget), table.concat(g, " / "))
end)

add("specgroups", "Both talent specs read", function()
  local SI = need(C_SpecializationInfo, "no dual spec in this client")
  need(SI.GetCombatConfigIDForSpecGroup and C_Traits, "no dual spec in this client")
  local n = (SI.GetNumSpecGroups and SI.GetNumSpecGroups()) or (GetNumTalentGroups and GetNumTalentGroups())
  need(type(n) == "number" and n >= 2, "one talent spec on this character")
  local active = SI.GetActiveSpecGroup and SI.GetActiveSpecGroup()
  local out = {}
  for g = 1, n do
    local id = SI.GetCombatConfigIDForSpecGroup(g)
    local info = id and C_Traits.GetConfigInfo(id)
    local tree = type(info) == "table" and type(info.treeIDs) == "table" and info.treeIDs[1]
    local nodes = tree and C_Traits.GetTreeNodes(tree)
    if type(nodes) ~= "table" or #nodes == 0 then return "fail", "spec " .. g .. " didn't read" end
    local pts = 0
    for _, nd in ipairs(nodes) do
      local ni = C_Traits.GetNodeInfo(id, nd)
      if type(ni) == "table" then pts = pts + (ni.activeRank or ni.currentRank or ni.ranksPurchased or 0) end
    end
    table.insert(out, string.format("spec %d: %d points%s", g, pts, g == active and " (active)" or ""))
  end
  return "pass", table.concat(out, ", ")
end)

add("spec", "Spec picks follow your trees", function()
  need(NS.spec, "no spec reading")
  local S = NS.spec()
  local c = cls()
  local trees = S.trees or (NS.CLASS_TREES and NS.CLASS_TREES[c]) or {}
  need(#trees > 0, "no trees for " .. tostring(c))
  local sel = NS.selectedSpec and NS.selectedSpec()
  local auto = S.name .. (S.auto and " (from your points)" or " (picked)")
    .. (sel and string.format(", of %s%s", sel.name or "?", sel.kind == "saved" and " (a saved spec)" or "") or "")
  cfg().spec = cfg().spec or {}
  local keep = cfg().spec[c]
  local bad = {}
  for i = 1, #trees do
    cfg().spec[c] = i
    NS.talentsDirty = true
    local s = NS.spec()
    if s.index ~= i then table.insert(bad, "tree " .. i .. " gave " .. tostring(s.index)) end
    if NS.canPlay and not NS.canPlay(s.role, c) then table.insert(bad, s.name .. " role " .. tostring(s.role) .. " not playable") end
  end
  cfg().spec[c] = keep
  NS.talentsDirty = true
  if #bad > 0 then return "fail", table.concat(bad, "; ") end
  return "pass", string.format("%s, role %s; %d trees", auto, tostring(S.role), #trees)
end)

add("goals", "Goals switch weights and gear", function()
  local W = need(NS.W, "no weights engine")
  local g0, list = W.current()
  need(list and #list > 0, "no goals for your spec")
  local slots = {}
  for _, s in ipairs(NS.SLOTS or {}) do
    local t = NS.slotType and NS.slotType(s.k) or s.k
    if not slots[t] then slots[t] = true; table.insert(slots, t) end
  end
  local weightsSeen, gearSeen, bad = {}, {}, {}
  local follow = NS.ui and NS.ui.bisNote and NS.weightsPage -- the goal-driven Stat weights page
  for _, e in ipairs(list) do
    local g = e[1]
    W.pick(g)
    if (W.current()) ~= g then table.insert(bad, "picking " .. g .. " didn't stick") end
    local w = W.get(g) or {}
    local ws = {}
    for k, v in pairs(w) do if type(v) == "number" and v ~= 0 then table.insert(ws, k .. "=" .. v) end end
    table.sort(ws)
    -- (2.9.96) a set you made with New weights may still be empty
    if #ws == 0 and g ~= "avoid" and not (W.isOwn and W.isOwn(g)) then table.insert(bad, g .. " has no weights") end
    weightsSeen[table.concat(ws, ",")] = true
    local keys = {}
    for _, sl in ipairs(slots) do
      local ok, top = pcall(W.top, g, sl)
      if not ok then table.insert(bad, g .. " " .. sl .. ": " .. tostring(top)) break end
      for i = 1, math.min(3, #(top or {})) do table.insert(keys, top[i].key) end
    end
    if #keys == 0 then table.insert(bad, g .. " picks no gear") end
    gearSeen[table.concat(keys, ",")] = true
    if follow then
      NS.ui.open("weights")
      if NS.weightsPage.draw then pcall(NS.weightsPage.draw) end
      if NS.weightsPage.sel ~= g then table.insert(bad, "Stat weights page shows " .. tostring(NS.weightsPage.sel) .. " for " .. g) end
    end
  end
  W.pick(g0)
  if #bad > 0 then return "fail", table.concat(bad, "; ") end
  if #list > 1 and count(gearSeen) == 1 then return "fail", "every goal picks the same gear" end
  return "pass", string.format("%d goals, %d weight sets, %d gear lists%s", #list, count(weightsSeen), count(gearSeen),
    follow and ", Stat weights page follows" or "")
end)

-- (2.9.95) the Weights row on Character has a button for every goal of your spec (440 Defense was left off at six)
add("weightsrow", "Weights row shows every goal of your spec", function()
  local W = need(NS.W, "no weights engine")
  need(NS.__goalLayout and NS.__goalBtns, "this build's Weights row has five buttons")
  local goal, list = W.current()
  NS.__goalLayout(list, goal)
  local on, more, bad, x = {}, nil, {}, nil
  for i, b in ipairs(NS.__goalBtns) do
    if b:IsShown() then
      if b.more then more = b elseif b.g then on[b.g] = true end
      -- the buttons don't overlap and every label fits its button
      local p = select(4, b:GetPoint(1)) or 0
      if x and p < x - 0.5 then table.insert(bad, "button " .. i .. " overlaps the one before") end
      x = p + (b:GetWidth() or 0)
      local tw = b.t.GetStringWidth and b.t:GetStringWidth()
      if type(tw) == "number" and tw > (b:GetWidth() or 0) then table.insert(bad, tostring(b.t:GetText()) .. " is cut short") end
    end
  end
  local missing = {}
  for i, e in ipairs(list) do if not on[e[1]] and not (more and i >= #NS.__goalBtns) then table.insert(missing, e[2]) end end
  if #missing > 0 then table.insert(bad, "not on the row: " .. table.concat(missing, ", ")) end
  if #bad > 0 then return "fail", table.concat(bad, "; ") end
  return "pass", string.format("%d goals on the row%s", #list, more and " (the last button lists the rest)" or "")
end)

-- (2.9.96) built-in weights are locked; a set of your own takes numbers. Makes one with New weights, tries both, and
-- deletes it again
add("ownweights", "Built-in weights locked, your own sets editable", function()
  local W = need(NS.W, "no weights engine")
  need(W.locked and W.newGoal and W.deleteGoal, "not in this build")
  local g = W.current()
  if g == "avoid" or not (NS.D.goals[g]) then g = "threat" end
  local bad = {}
  local base = g
  if W.isOwn(g) then base = NS.D.goals[g].base or g end
  local before = W.get(base).st
  if W.set(base, "st", 12345) ~= false or W.get(base).st ~= before then table.insert(bad, base .. " took an edit") end
  local seq = NS.DB().cfg.goalSeq
  local id = W.newGoal(base, "Self-check set")
  if not id then return "fail", "New weights made nothing from " .. tostring(base) end
  if next(W.get(id)) ~= nil then table.insert(bad, "a new set isn't empty") end
  W.set(id, "st", 2)
  if W.get(id).st ~= 2 then table.insert(bad, "a set of your own didn't take a number") end
  local listed
  for _, e in ipairs(W.forSpec(W.specKey())) do if e[1] == id then listed = true end end
  W.deleteGoal(id)
  NS.DB().cfg.goalSeq = seq -- your settings come back as they were
  if NS.D.goals[id] then table.insert(bad, "deleting the set left it behind") end
  if #bad > 0 then return "fail", table.concat(bad, "; ") end
  return "pass", "built-in " .. tostring(base) .. " locked; a new set took a number" .. (listed and ", showed for your spec" or "") .. " and was deleted"
end)

add("classgear", "Picks fit your class", function()
  need(NS.canUse and NS.W, "item data for one class only in this build")
  local W, I, c = NS.W, NS.I, cls()
  local g = W.current()
  local bad, n = {}, 0
  for _, s in ipairs(NS.SLOTS or {}) do
    for _, e in ipairs(W.top(g, NS.slotType(s.k)) or {}) do
      n = n + 1
      local it = I[e.key]
      if it and not NS.canUse(it, c) then table.insert(bad, tostring(it.n)) end
    end
  end
  if #bad > 0 then return "fail", #bad .. " picks your class can't use: " .. table.concat(bad, ", ", 1, math.min(5, #bad)) end
  return "pass", n .. " picks checked for " .. tostring(c)
end)

add("equipped", "Equipped gear is in the list", function()
  need(NS.equippedKeys, "no gear reading")
  local known, unknown, names = 0, 0, {}
  for _, s in ipairs(NS.SLOTS or {}) do
    local link = GetInventoryItemLink("player", s.inv)
    if link then
      if NS.keyFromLink(link) then known = known + 1
      else unknown = unknown + 1; table.insert(names, (link:match("%[(.-)%]") or "?")) end
    end
  end
  if known + unknown == 0 then return "skip", "nothing equipped" end
  if unknown > 0 then return "warn", string.format("%d known, %d not in the list: %s", known, unknown, table.concat(names, ", ")) end
  return "pass", known .. " items known"
end)

add("gearsets", "Gear sets from the Equipment Manager", function()
  need(NS.Live and NS.Live.gearSets, "the gear set line isn't in this build")
  need(C_EquipmentSet and C_EquipmentSet.GetEquipmentSetIDs, "no Equipment Manager in this client")
  local sets = NS.Live.gearSets()
  if type(sets) ~= "table" then return "fail", "couldn't read the sets" end
  local ids = C_EquipmentSet.GetEquipmentSetIDs()
  if type(ids) == "table" and #ids ~= #sets then return "fail", string.format("%d sets read of %d", #sets, #ids) end
  if #sets == 0 then return "pass", "none saved" end
  local names = {}
  for _, s in ipairs(sets) do
    table.insert(names, s.name .. (s.on and " (worn)" or "") .. ((s.bank or 0) > 0 and (" " .. s.bank .. " in bank") or "")
      .. ((s.missing or s.lost or 0) > 0 and (" " .. (s.missing or s.lost) .. " missing") or "") .. ((s.kept or 0) > 0 and (" (" .. s.kept .. " kept by Leon's Academy)") or ""))
  end
  return "pass", table.concat(names, ", ")
end)

add("profiles", "Profiles page", function()
  local o = need(NS.__profiles, "not in this build")
  local ok, e = pcall(o.draw)
  if not ok then return "fail", tostring(e) end
  local mine, others = 0, 0
  for _, r in ipairs(NS.sim.chars()) do if r.cls == NS.realClass() then mine = mine + 1 else others = others + 1 end end
  local sp = NS.__simPage
  if sp then pcall(sp.draw) end
  return "pass", string.format("%d profiles of yours; Sim page: %s class rows, %d characters of other classes", mine, sp and #sp.cls or "no", others)
end)

add("kindsets", "PvP, crafted and world set pages", function()
  local K = need(NS.setsByKind and NS.__kindSets and NS.setsByKind(), "not in this build")
  local shown = {}
  for _, k in ipairs({"pvp", "craft", "world"}) do
    local o = NS.__kindSets[k]
    if o then local ok, e = pcall(o.draw); if not ok then return "fail", k .. ": " .. tostring(e) end; table.insert(shown, (o.shown or 0)) end
  end
  return "pass", string.format("%d PvP, %d crafted, %d world sets; for your class: %s", #K.pvp, #K.craft, #K.world, table.concat(shown, "/"))
end)

add("simrows", "Sim, custom sims and + New on Character", function()
  need(NS.__simDrop and NS.__newSet and NS.__menu and NS.sim and NS.sim.clear, "not in this build")
  local S = NS.sim
  local list, unnamed = S.list(S.specNow()), 0
  for _, r in ipairs(list) do if S.unnamed(r) then unnamed = unnamed + 1 end end
  local chars = #S.chars()
  local api = C_EquipmentSet and C_EquipmentSet.CreateEquipmentSet
  return api and "pass" or "warn", string.format("%d custom sims for this spec (%d unnamed), %d profiles%s", #list, unnamed, chars,
    api and "" or "; no CreateEquipmentSet: + New can't save sets")
end)

add("setrow", "Sets line on Character (Equipment Manager sets and their specs)", function()
  local R = need(NS.__setRow, "not in this build")
  local sets = need(NS.Live.gearSets(), "no Equipment Manager in this client")
  need(#sets > 0, "no sets saved")
  local ok, e = pcall(R.draw)
  if not ok then return "fail", tostring(e) end
  local shown = 0
  for _, b in ipairs(R.btns) do if b:IsShown() and b.set then shown = shown + 1 end end
  if shown ~= math.min(#sets, 7) then return "fail", string.format("%d buttons for %d sets", shown, #sets) end
  local S, out = NS.spec(), {}
  for _, g in ipairs(sets) do
    local sp, goal, linked = R.link(g)
    table.insert(out, g.name .. " > " .. (sp and (S.trees[sp] or {})[1] or "no spec") .. (linked and " (linked)" or ""))
  end
  local api = C_EquipmentSet and C_EquipmentSet.UseEquipmentSet
  return api and "pass" or "warn", table.concat(out, ", ") .. (api and "" or "; no UseEquipmentSet: clicks can't wear sets")
end)

add("slotfilter", "Gear list follows the selected slot", function()
  need(NS.ui and NS.ui.listed and NS.ui.suggest, "the slot filter isn't in this build")
  local _, prev = NS.ui.listed()
  local bad = {}
  for _, want in ipairs({{"head", {head = true}}, {"finger1", {finger1 = true, finger2 = true}}, {"chest", {chest = true}}}) do
    NS.ui.suggest(want[1]); NS.ui.refresh()
    local l = NS.ui.listed()
    if #l == 0 then table.insert(bad, want[1] .. ": empty")
    else for _, k in ipairs(l) do if not want[2][k] then table.insert(bad, want[1] .. " listed " .. tostring(k)) break end end end
  end
  if prev then NS.ui.suggest(prev) end
  if #bad > 0 then return "fail", table.concat(bad, "; ") end
  return "pass", "head, rings and chest"
end)

add("hit", "Dual-wield and ranged hit", function()
  need(NS.DW_PENALTY, "dual-wield hit isn't in this build")
  local t = need(NS.liveStats and NS.liveStats(), "no reading yet")
  local oh = UnitAttackSpeed and select(2, UnitAttackSpeed("player"))
  local dw = oh ~= nil and oh > 0
  if t.dw ~= nil and (t.dw and true or false) ~= dw then return "fail", "dual wield read as " .. tostring(t.dw) .. ", off hand swings " .. tostring(oh) end
  local d = dw and ("dual wield, white hit cap " .. f1(t.dwCap)) or "one weapon"
  if NS.Live.hasRangedWeapon and NS.Live.hasRangedWeapon() then d = d .. ", ranged hit " .. f1(t.rangedHit) end
  return "pass", d
end)

add("tooltip", "Item tooltips", function()
  need(cfg().tips, "tooltips are turned off (/lab tips)")
  need(GameTooltip and GameTooltip.SetInventoryItem, "no tooltip")
  local inv
  for _, s in ipairs(NS.SLOTS or {}) do
    local link = GetInventoryItemLink("player", s.inv)
    if link and NS.keyFromLink(link) then inv = s.inv break end
  end
  need(inv, "nothing equipped that's in the list")
  GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
  GameTooltip:SetInventoryItem("player", inv)
  local n = GameTooltip:NumLines() or 0
  local found = false
  for i = 1, n do
    local l = _G["GameTooltipTextLeft" .. i]
    if l and plain(l:GetText()):find("Leon's Academy", 1, true) then found = true break end
  end
  GameTooltip:Hide()
  need(n > 0, "the tooltip didn't fill")
  if not found then return "fail", "no Leon's Academy lines on your " .. tostring(inv) .. " slot's tooltip" end
  return "pass", ""
end)

add("brand", "Title font", function()
  need(NS.BRAND and NS.brandFont, "the new title isn't in this build")
  local fs = UIParent:CreateFontString(nil, "OVERLAY")
  local ok = fs:SetFont(NS.BRAND.font, 36, "")
  fs:Hide()
  if ok == false then return "warn", "the script font file didn't load, so the title uses Morpheus (a new font needs a full game restart)" end
  return "pass", "script font loaded"
end)

add("minimap", "Minimap button", function()
  need(cfg().minimap ~= false, "turned off in settings")
  need(Minimap, "no minimap")
  local b = _G.BulwarkMinimapButton
  if not b then return "fail", "the button wasn't made" end
  if not b:IsShown() then return "warn", "made but hidden (a minimap addon may hide it)" end
  return "pass", ""
end)

add("integrations", "Addon suite plugin page", function()
  local loaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  need(loaded and loaded("OneForAll"), "no addon suite with a plugin page is loaded")
  return "pass", "loaded (Leon's Academy has a page in its plugins tab)"
end)

add("enchants", "Enchants: data, fit and planning", function()
  local E = Bulwark_Data and Bulwark_Data.enchants
  need(E and NS.enchantsFor, "no enchant data in this build")
  local n = count(E)
  local fits = #NS.enchantsFor("chest", NS.DB().plan.chest)
  if n < 150 then return "fail", n .. " enchants" end
  return fits > 0 and "pass" or "fail", n .. " enchants, " .. fits .. " fit your chest"
end)

-- (3.2.0) the plan's enchants follow the best for your goal; Librams and Arcanums has its data and builds
add("arcanums", "Enchanting: best enchants by themselves, and Librams and Arcanums", function()
  need(NS.autoEnchants and NS.librams and NS.arcanumsPage, "no auto enchants or Librams and Arcanums in this build")
  local L = NS.librams()
  if #(L.arcanums or {}) < 4 or #((L.lesser or {}).list or {}) < 5 then return "fail", "librams data missing" end
  NS.autoEnchants()
  local DB, eq, goal = NS.DB(), NS.equippedKeys(), NS.W.current()
  local picks, off, slots = NS.enchPicks(), 0, 0
  for _, s in ipairs(NS.SLOTS) do
    local ik = DB.plan[s.k] or eq[s.k]
    local b = ik and NS.enchBestId(s.k, ik, goal)
    if b then slots = slots + 1; if not picks[s.k] and DB.ench[s.k] ~= b then off = off + 1 end end
  end
  local ok = pcall(NS.arcanumsPage.draw)
  if not ok then return "fail", "the page didn't draw" end
  if off > 0 then return "fail", off .. " slots aren't on the best enchant" end
  return "pass", slots .. " slots on the best enchant, " .. NS.enchPickCount() .. " set by hand"
end)

add("professions", "Professions: recipe data, your skills and the game's profession API", function()
  local PD = Bulwark_Data and Bulwark_Data.professions
  local PROF = NS.prof
  need(PD and PROF, "no profession data in this build")
  local n = 0
  for _, list in pairs(PD.recipes or {}) do n = n + #list end
  if #(PD.list or {}) < 12 or n < 1000 then return "fail", #(PD.list or {}) .. " professions, " .. n .. " recipes" end
  PROF.readSkills()
  local mine = {}
  for name, s in pairs(PROF.store().skills) do table.insert(mine, name .. " " .. s.r .. "/" .. s.m) end
  table.sort(mine)
  -- which of the game's profession functions this client has (the Skill-Up Helper and Trainers tabs build on them)
  local api = {}
  if type(GetSkillLineInfo) == "function" then table.insert(api, "skill lines") end
  if type(GetProfessions) == "function" then table.insert(api, "profession list") end
  if type(GetTradeSkillInfo) == "function" then table.insert(api, "trade skill window") end
  if type(GetCraftInfo) == "function" then table.insert(api, "craft window") end
  if C_TradeSkillUI and C_TradeSkillUI.GetRecipeInfo then table.insert(api, "C_TradeSkillUI") end
  local known = 0
  for _, t in pairs(PROF.store().known) do for _ in pairs(t) do known = known + 1 end end
  -- (2.10.0) known recipes per profession you have (from your windows and your spellbook), and why a window read nothing
  local per = {}
  for name in pairs(PROF.store().skills) do
    local k, total, _, inf = PROF.counts(name)
    if total > 0 then table.insert(per, string.format("%s %d of %d (%d from spellbook)", name, k, total, inf or 0)) end
  end
  table.sort(per)
  if C_SpellBook and C_SpellBook.IsSpellKnown then table.insert(api, "spellbook") end
  local extra = ""
  if PROF.lastMiss then extra = extra .. "; a window named " .. PROF.lastMiss .. " matched no profession" end
  if PROF.lastScanWhy then extra = extra .. "; last window skipped: " .. PROF.lastScanWhy end
  return "pass", string.format("%d recipes; yours: %s; %d recipes read from your windows; known: %s; API: %s%s", n,
    #mine > 0 and table.concat(mine, ", ") or "none read", known, #per > 0 and table.concat(per, ", ") or "none",
    #api > 0 and table.concat(api, ", ") or "none", extra)
end)

add("skillup", "Professions: Skill-Up Helper colours and routes", function()
  local PROF = NS.prof
  local SU = need(PROF and PROF.skillup, "not in this build")
  local with, n = 0, 0
  for _, list in pairs(Bulwark_Data.professions.recipes or {}) do
    for _, r in ipairs(list) do n = n + 1; if r.su then with = with + 1 end end
  end
  if with < 1000 then return "fail", with .. " of " .. n .. " recipes have skill-up colours" end
  -- a route for each crafting profession you have, from your skill to its target
  local routes = {}
  for name, s in pairs(PROF.store().skills) do
    local p = PROF.info(name)
    if p and p.kind ~= "gather" then
      local from, to = SU.span(name)
      if from < to then
        local plan = SU.plan(name, from, to)
        table.insert(routes, string.format("%s %d-%d: %d steps, %d crafts%s%s", name, from, to, #plan.steps, plan.crafts,
          (plan.expected and plan.crafts > plan.expected) and (" (" .. plan.expected .. " expected)") or "", plan.gap and (", stops at " .. plan.gap) or ""))
      end
    end
  end
  table.sort(routes)
  -- the game's colours for recipes you know against the data's (open a profession window first)
  local same, total, off = SU.compare()
  -- (2.18.0) the safety buffer: on or off, and a known case worked out (ten points at a half chance: 20 expected)
  local buf = ""
  if SU.covered then
    local half = {}
    for k = 1, 10 do half[k] = 0.5 end
    local n90 = SU.covered(half)
    if n90 < 20 or n90 > 30 then return "fail", "the safety buffer for ten points at a half chance plans " .. n90 .. " crafts (expected 20, about 26 for 9 in 10)" end
    buf = string.format("; extra crafts for misses %s (ten points at a half chance: %d planned, 20 expected)", SU.cfg().buffer and "on" or "off", n90)
  end
  local msg = string.format("%d of %d recipes have colours; routes: %s; colours match the game for %d of %d known recipes%s%s", with, n,
    #routes > 0 and table.concat(routes, "; ") or "none (no crafting skill read)", same, total, #off > 0 and (" (" .. table.concat(off, "; ") .. ")") or "", buf)
  return (total > 0 and same < total) and "warn" or "pass", msg
end)

-- (2.20.0) the kept route: each crafting profession's route as kept, what's left out and whether a Recalculate waits
add("skillkeep", "Professions: Skill-Up kept route and left-out recipes", function()
  local PROF = NS.prof
  need(PROF and PROF.skillup and PROF.skillup.keptPlan, "not in this build")
  local SU = PROF.skillup
  local out = {}
  for name in pairs(PROF.store().skills) do
    local p = PROF.info(name)
    if p and p.kind ~= "gather" then
      local from, to = SU.span(name)
      local nOut = #SU.outList(name)
      if from < to then
        local plan = SU.keptPlan(name, from, to)
        if not (plan.kept and plan.kept.to == to) then return "fail", name .. ": no kept route for target " .. to end
        for _, st in ipairs(plan.steps) do
          if st.crafts < st.expected or st.a < from then return "fail", name .. ": a kept step reads wrong (" .. st.a .. "-" .. st.b .. ")" end
        end
        table.insert(out, string.format("%s %d-%d: %d steps kept, %d left out%s%s%s", name, from, to, #plan.steps, nOut,
          plan.out > 0 and (", " .. plan.out .. " on the route") or "", plan.changed and ", Recalculate waiting" or "",
          (plan.missing or 0) > 0 and (", " .. plan.missing .. " gone from the data") or ""))
      elseif nOut > 0 then
        table.insert(out, string.format("%s: at target, %d left out", name, nOut))
      end
    end
  end
  table.sort(out)
  return "pass", #out > 0 and table.concat(out, "; ") or "no crafting skill read yet"
end)

-- (3.18.0) the window's edges: what's saved and what's drawn
add("edges", "Look: rounded or square edges", function()
  need(NS.skin and NS.skin.lines, "this build has rounded edges only")
  local want = (NS.DB().cfg.edges == "square")
  if want ~= (NS.skin.square and true or false) then return "warn", "Edges changed: reload to apply" end
  return "pass", want and "square" or "rounded"
end)
-- (3.17.0) where auction prices come from: Leon's Loot Goblin first, then the other auction addon
add("pricesource", "Auction prices: Leon's Loot Goblin first", function()
  need(NS.priceSource, "this build reads one auction addon")
  local src = NS.priceSource()
  if not src then return "skip", "no auction addon loaded: loot counts at vendor prices" end
  local p = NS.ahPrice(2589) or NS.ahPrice(14047) or NS.ahPrice(2840) -- linen, runecloth, copper bar
  return "pass", (src == "goblin" and "Leon's Loot Goblin's Goblin value" or "your other auction addon's last scan") ..
    (p and (", e.g. " .. NS.money(p)) or ", no prices yet (scan the auction house)")
end)
-- (2.22.0) the shopping list: what each crafting profession's kept route still needs from the auction house
add("skillshop", "Professions: Skill-Up shopping list for the auction house", function()
  local PROF = NS.prof
  need(PROF and PROF.skillup and PROF.skillup.shopList, "not in this build")
  local SU = PROF.skillup
  local out = {}
  for name in pairs(PROF.store().skills) do
    local p = PROF.info(name)
    if p and p.kind ~= "gather" then
      local from, to = SU.span(name)
      if from < to then
        local plan = SU.keptPlan(name, from, to)
        local L = SU.shopList(plan)
        for _, it in ipairs(L.items) do
          if it.buy <= 0 or it.how == "vendor" then return "fail", name .. ": " .. tostring(it.n) .. " is on the list but isn't to buy at the auction house" end
        end
        table.insert(out, string.format("%s %d-%d: %d to search%s, %d from a vendor, %d covered by bags and bank%s", name, from, to, #L.names,
          L.cost > 0 and (" (" .. NS.money(L.cost) .. ")") or "", #L.vendor, L.covered, L.unnamed > 0 and (", " .. L.unnamed .. " with no name yet") or ""))
      end
    end
  end
  table.sort(out)
  local can, why = false, "no search in this build"
  if NS.ahCanSearch then can, why = NS.ahCanSearch() end
  local now = can and "search ready" or ((tostring(why):find("open the auction house")) and "search ready once the auction house is open" or "no auction house shopping search loaded")
  -- (3.19.0) Leon's Loot Goblin's shopping lists come first when it's loaded
  if NS.goblinCanShop and NS.goblinCanShop() then now = "lists go to Leon's Loot Goblin's Shopping lists" end
  return "pass", (#out > 0 and table.concat(out, "; ") or "no crafting skill read yet") .. "; " .. now
end)

add("skillguide", "Professions: Skill-Up guide window and Craft buttons", function()
  local G = need(NS.skillGuide, "not in this build")
  -- which craft calls this client has (Craft and Craft all use the first one found)
  local api = (C_TradeSkillUI and C_TradeSkillUI.CraftRecipe) and "CraftRecipe" or (DoTradeSkill and "DoTradeSkill") or (DoCraft and "DoCraft") or nil
  if not api then return "warn", "no craft call found (CraftRecipe, DoTradeSkill or DoCraft): Craft and Craft all can't work here" end
  local stop = (C_TradeSkillUI and C_TradeSkillUI.StopRecipeRepeat) and "StopRecipeRepeat" or (StopTradeSkillRepeat and "StopTradeSkillRepeat") or "none"
  local key = GetBindingKey and GetBindingKey("LEONSACADEMY_SKILLUPGUIDE")
  local keyText = key and ("key " .. key) or "no key set"
  local g = G.store()
  if not (g.prof and g.steps) then
    return "pass", string.format("craft with %s, stop with %s, %s; no guide started (Skill-Up Helper, Open guide)", api, stop, keyText)
  end
  local st = G.state()
  if not st then return "fail", "a guide is saved for " .. tostring(g.prof) .. " but it can't be read" end
  local ok, why = G.ready(st)
  local cur = st.cur
  return "pass", string.format("craft with %s, stop with %s, %s; %s %d-%d: %d steps, %d crafts left, %d materials, step now %s; %s",
    api, stop, keyText, g.prof, g.from or 0, g.to or 0, #st.steps, st.crafts or 0, #(st.mats or {}),
    cur and (cur.a .. "-" .. cur.b) or "none", ok and "ready to craft" or tostring(why))
end)

add("profit", "Professions: crafting costs and the Profit tab", function()
  local PROF = NS.prof
  need(PROF and PROF.profit and PROF.profitTab, "not in this build")
  -- your known recipes that make an item: how many have a full price, how many an estimate, and the best one
  local known, priced, est, best, bestPf = 0, 0, 0, nil, nil
  for _, p in ipairs(PROF.list()) do
    for _, rw in ipairs(PROF.recipes(p.n)) do
      if rw.k and rw.i then
        known = known + 1
        local pf, c = PROF.profit(rw)
        if pf and c.sell > 0 then est = est + 1
        elseif pf then
          priced = priced + 1
          if not bestPf or pf > bestPf then best, bestPf = rw.n, pf end
        end
      end
    end
  end
  local scan = NS.ahPrice and (NS.ahPrice(2840) or NS.ahPrice(12359) or NS.ahPrice(2589)) -- copper, thorium, linen
  return "pass", string.format("%d known recipes make an item: %d priced, %d estimated%s; auction house prices %s", known, priced, est,
    best and (", best " .. best .. " " .. NS.money(bestPf)) or "", scan and "found" or "not found (scan the auction house)")
end)

-- (2.16.0) reagents cost the cheaper of a vendor and your scan; a vendor with limited stock only when there's no scan
add("prices", "Professions: reagent prices, the cheaper source", function()
  local PROF = NS.prof
  need(PROF and PROF.priceSource and PROF.stock and PROF.vendorBuy, "not in this build")
  local mats = (Bulwark_Data and Bulwark_Data.professions and Bulwark_Data.professions.mats) or {}
  local both, ahWins, limited, wrong = 0, 0, 0, {}
  for id in pairs(mats) do
    id = tonumber(id) or id
    local vp, lim = PROF.vendorBuy(id)
    local ah = NS.ahPrice and NS.ahPrice(id)
    if vp and type(ah) == "number" and ah > 0 then
      both = both + 1
      local p, how = PROF.price(id)
      local want = lim and ah or math.min(vp, ah)
      if p ~= want then table.insert(wrong, tostring(id)) end
      if how == "ah" then ahWins = ahWins + 1 end
    end
    if vp and lim then limited = limited + 1 end
  end
  local seen = count(PROF.stock())
  if #wrong > 0 then return "fail", "price isn't the cheaper source for item " .. table.concat(wrong, ", ", 1, math.min(5, #wrong)) end
  return "pass", string.format("%d reagents have a vendor and a scan: %d cheaper at the auction house; %d vendor items seen in vendor windows, %d in limited stock",
    both, ahWins, seen, limited)
end)

-- (2.19.0) the Skill-Up Helper counts what you have while it picks the route, and prices in-between materials (bolts,
-- bars) at the cheaper of buying and crafting
add("buycraft", "Professions: Skill-Up routes use your materials, buy or craft", function()
  local PROF = NS.prof
  local SU = need(PROF and PROF.skillup, "not in this build")
  need(SU.unit and SU.makers and SU.spend, "not in this build")
  local routes, wrong = {}, {}
  for name in pairs(PROF.store().skills) do
    local p = PROF.info(name)
    if p and p.kind ~= "gather" then
      local from, to = SU.span(name)
      if from < to then
        local plan = SU.plan(name, from, to)
        local used, craft, buy = 0, 0, 0
        for _, m in ipairs(plan.mats) do
          used = used + (m.used or 0)
          if m.u and m.u.maker then
            if m.u.mode == "craft" then craft = craft + 1 else buy = buy + 1 end
            -- with nothing picked, the route takes the cheaper of the two
            if SU.cfg().make[m.id] == nil and m.how ~= "none" and m.u.buy > 0 and (m.u.mode == "craft") ~= (m.u.craft < m.u.buy) then
              table.insert(wrong, name .. " " .. tostring(m.id))
            end
          end
        end
        table.insert(routes, string.format("%s %d-%d: %d of your materials used, %d crafted, %d bought%s", name, from, to, math.floor(used + 0.5), craft, buy,
          plan.save > 0 and (", crafting saves " .. NS.money(plan.save)) or ""))
      end
    end
  end
  table.sort(routes)
  if #wrong > 0 then return "fail", "not the cheaper of buy and craft: " .. table.concat(wrong, ", ", 1, math.min(5, #wrong)) end
  return "pass", #routes > 0 and table.concat(routes, "; ") or "no crafting skill read (open a profession window)"
end)

-- (2.20.0) the tools recipes need (rods, Blacksmith Hammer, Arclight Spanner): the data, and what each route plans for them
add("tools", "Professions: tools in the Skill-Up route", function()
  local PROF = NS.prof
  local SU = need(PROF and PROF.skillup, "not in this build")
  need(PROF.tools and SU.toolSummary, "not in this build")
  local PD = Bulwark_Data and Bulwark_Data.professions
  local tools, recipes = 0, 0
  for _ in pairs(PD.tools or {}) do tools = tools + 1 end
  for _, list in pairs(PD.recipes or {}) do for _, r in ipairs(list) do if r.tl then recipes = recipes + 1 end end end
  if tools < 5 or recipes < 100 then return "fail", tools .. " tools, " .. recipes .. " recipes need a tool" end
  -- a known case: the Runed Copper Rod is soulbound, so it has no price to buy at
  if not PROF.bound(6218) or SU.unit(SU.ctx("Enchanting"), 6218).how ~= "none" then return "fail", "the Runed Copper Rod reads as one you could buy" end
  -- which tool list this client's profession window gives (the game's list wins over the data's)
  local api = (type(GetTradeSkillTools) == "function" and "trade skill window")
    or (type(GetCraftSpellFocus) == "function" and "craft window")
    or ((C_TradeSkillUI and C_TradeSkillUI.GetRecipeRequirements) and "C_TradeSkillUI") or "none (the data's list is used)"
  local routes = {}
  for name in pairs(PROF.store().skills) do
    local p = PROF.info(name)
    if p and p.kind ~= "gather" then
      local from, to = SU.span(name)
      if from < to then
        local plan = SU.plan(name, from, to)
        local list = {}
        for _, t in ipairs(plan.tools or {}) do table.insert(list, PROF.matName(t.id) .. " " .. t.how) end
        if #list > 0 then table.insert(routes, name .. ": " .. table.concat(list, ", ")) end
      end
    end
  end
  table.sort(routes)
  return "pass", string.format("%d tools, %d recipes need a tool; window tool list: %s; routes: %s", tools, recipes, api,
    #routes > 0 and table.concat(routes, "; ") or "no step needs a tool")
end)

add("needs", "Professions: recipes you can't learn or craft yet", function()
  local PROF = NS.prof
  local SU = need(PROF and PROF.skillup, "not in this build")
  need(SU.needs and SU.blocked, "not in this build")
  local PD = Bulwark_Data and Bulwark_Data.professions
  local n = {rep = 0, spec = 0, st = 0, fav = 0}
  for _, list in pairs(PD.recipes or {}) do
    for _, r in ipairs(list) do
      if r.rep then n.rep = n.rep + 1 end
      if r.spec then n.spec = n.spec + 1 end
      if r.st then n.st = n.st + 1 end
      if r.fav then n.fav = n.fav + 1 end
    end
  end
  if n.rep < 50 or n.spec < 50 or n.st < 10 then
    return "fail", string.format("%d reputation, %d specialization, %d station recipes in the data", n.rep, n.spec, n.st)
  end
  -- which of the game's reputation functions this client has, and your standing with the Thorium Brotherhood
  local api = (C_Reputation and C_Reputation.GetFactionDataByID and "C_Reputation")
    or (type(GetFactionInfoByID) == "function" and "GetFactionInfoByID") or "none (every reputation recipe stays out)"
  local tb = SU.standing(59)
  -- per profession you have: how many recipes on the way to your target the route leaves out, by kind
  local routes = {}
  for name in pairs(PROF.store().skills) do
    local p = PROF.info(name)
    if p and p.kind ~= "gather" then
      local from, to = SU.span(name)
      if from < to then
        local by = SU.blockedList(name, from, to)
        local parts = {}
        for _, kind in ipairs(SU.NEEDS) do
          if by[kind] then table.insert(parts, #by[kind] .. " " .. kind .. (SU.included(name, kind) and " (included)" or "")) end
        end
        table.insert(routes, name .. ": " .. (#parts > 0 and table.concat(parts, ", ") or "none"))
      end
    end
  end
  table.sort(routes)
  return "pass", string.format("%d reputation, %d specialization, %d station, %d Merchant's Favor recipes; reputation from %s"
    .. " (Thorium Brotherhood: %s); left out on your routes: %s", n.rep, n.spec, n.st, n.fav, api,
    tb and SU.standingName(tb) or "not met", #routes > 0 and table.concat(routes, "; ") or "no route to plan")
end)

add("trainers", "Professions: Trainers and Merchant's Favor", function()
  local PROF = NS.prof
  local TR, MF = need(PROF and PROF.trainers, "not in this build"), need(PROF and PROF.favor, "not in this build")
  local TD = Bulwark_Data and Bulwark_Data.trainers
  if not (TD and TD.ranks and #TD.ranks == 4 and TD.camps) then return "fail", "no trainer data in this build" end
  -- which of the game's trainer, vendor, currency and reputation functions this client has
  local api = {}
  if type(GetNumTrainerServices) == "function" and type(GetTrainerServiceCost) == "function" then table.insert(api, "trainer window") end
  if type(GetMerchantNumItems) == "function" and type(GetMerchantItemCostItem) == "function" then table.insert(api, "vendor costs") end
  if C_TooltipInfo and C_TooltipInfo.GetMerchantItem then table.insert(api, "vendor tooltips") end
  if C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo then table.insert(api, "currency") end
  if (C_Reputation and C_Reputation.GetFactionDataByID) or type(GetFactionInfoByID) == "function" then table.insert(api, "reputation") end
  local profs, prices = 0, 0
  for _, t in pairs(TR.store()) do
    profs = profs + 1
    for _ in pairs(t.rec or {}) do prices = prices + 1 end
    for _ in pairs(t.ranks or {}) do prices = prices + 1 end
  end
  local items = 0
  for _ in pairs(MF.store().items) do items = items + 1 end
  local st = MF.standing()
  return "pass", string.format("trainer prices for %d professions (%d prices); %d camp items read; Merchant's Favor %s; standing %s; API: %s",
    profs, prices, items, tostring(MF.balance() or "not read"), st and st.label or "not read", #api > 0 and table.concat(api, ", ") or "none")
end)

-- (3.24.0) the Guide tab: its data, the step you're on in each guide, and whether Lockpicking was read
add("guides", "Professions: leveling guides", function()
  local PROF = NS.prof
  local GD = need(PROF and PROF.guide, "not in this build")
  local n, where = 0, {}
  for _, p in ipairs({"Herbalism", "Mining", "Skinning", "Fishing", "Cooking", "Fishing and Cooking", "Lockpicking"}) do
    local g = GD.of(p)
    if not (g and g.steps and #g.steps > 0) then return "fail", "no " .. p .. " guide in this build" end
    n = n + #g.steps
    for _, s in ipairs(g.steps) do
      if not s.k and (not s.f or s.f == GD.faction()) and GD.state(s, p) == "here" then table.insert(where, p .. " " .. s.r[1] .. "-" .. s.r[2]) end
    end
  end
  return "pass", string.format("7 guides, %d steps for %s; you're at %s; Lockpicking %s", n, GD.faction(),
    #where > 0 and table.concat(where, ", ") or "none of them", PROF.skill("Lockpicking") and "read" or "not on this character")
end)

-- (2.9.98) the Merchant's Favor tab's guide data, its calculator and the map waypoint it sets
add("favor", "Professions: Merchant's Favor recipes, crates and calculator", function()
  local PROF = NS.prof
  local MF = need(PROF and PROF.favor, "not in this build")
  need(MF.FD and MF.plan and MF.list, "the 2.9.98 Merchant's Favor views aren't in this build")
  local FD = MF.FD()
  local nr, np = 0, 0
  for _, l in pairs(FD.recipes or {}) do np = np + 1; nr = nr + #l end
  if np < 7 or #(FD.crates or {}) < 20 or #(FD.ranks or {}) ~= 4 then return "fail", "no Merchant's Favor guide data in this build" end
  local lv = (UnitLevel and UnitLevel("player")) or 60
  local plan = MF.plan(100, {own = true, level = lv})
  local priced = 0
  for _, e in ipairs(plan.cmp) do if e.per then priced = priced + 1 end end
  local map = C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates
  local bag = 0
  for _, n in pairs(MF.crateBag()) do bag = bag + n end
  local msg = string.format("%d recipes for %d professions, %d crate kinds (%d priced now); 100 Favor: %s; %d crates in your bags; map marks %s",
    nr, np, #FD.crates, priced, plan.crates > 0 and (plan.crates .. " crates, " .. NS.money(plan.total)) or "no prices yet",
    bag, map and "work" or "not on this client")
  if not map then return "warn", msg end
  return "pass", msg
end)

add("statmult", "Talent and Kings stat bonuses", function()
  need(NS.statMult, "not in this build")
  local M = NS.statMult()
  local from = M.from and #M.from > 0 and table.concat(M.from, ", ") or "none taken"
  for _, k in ipairs({"sr", "ag", "st", "in", "sv", "ar"}) do if type(M[k]) ~= "number" or M[k] < 0.5 or M[k] > 2 then return "fail", "odd " .. k .. ": " .. tostring(M[k]) end end
  return "pass", "counting: " .. from
end)

add("extras", "Measured swings, session log, marks, search, What's new", function()
  local X = NS.extras
  need(X, "Extras.lua isn't loaded (restart the game once after updating)")
  local m = X.measuredShares and X.measuredShares()
  local bits = {}
  table.insert(bits, m and (m.n .. " swings measured") or "no swings yet")
  table.insert(bits, #(X.log or {}) .. " session changes")
  if not (hooksecurefunc and SetItemButtonDesaturated) then return "warn", "bag marks can't hook this client; " .. table.concat(bits, ", ") end
  if not X.searchBox then return "fail", "the search box wasn't made" end
  local r = X.search("stratholme", 3)
  if #r == 0 then return "fail", "search found nothing for Stratholme" end
  if not (Bulwark_Data.news and #(Bulwark_Data.news.items or {}) > 0) then return "warn", "no What's new in this build; " .. table.concat(bits, ", ") end
  return "pass", table.concat(bits, ", ") .. ", search and What's new ready"
end)

add("guide", "Feature guide", function()
  need(NS.guide and NS.GUIDE, "Guide.lua isn't loaded (restart the game once after updating)")
  local areas, n = {}, 0
  for _, a in ipairs(NS.GUIDE) do areas[a[1]] = true; n = n + #a[3] end
  local missing = {}
  for _, p in ipairs(NS.pageList or {}) do if not areas[p[2]] then table.insert(missing, p[2]) end end
  if #missing > 0 then return "fail", "no guide entries for " .. table.concat(missing, ", ") end
  local ok, err = pcall(NS.guide.build)
  if not ok then return "fail", "the guide window: " .. tostring(err) end
  -- (3.6.0) the guide opens first after an update, then What's new; each has its own Don't show again
  local first = "guide first"
  if NS.extras and NS.extras.newsNever then
    local gOn, nOn = not NS.guide.never(), not NS.extras.newsNever()
    first = gOn and (nOn and "guide, then What's new" or "guide only") or (nOn and "What's new only" or "neither")
  end
  return "pass", string.format("%d areas, %d entries; after updates: %s", #NS.GUIDE, n, first)
end)

add("raids", "Raids page", function()
  need(NS.makeRaidsPage, "Raids.lua isn't loaded (restart the game once after updating)")
  local R = NS.D.raids or {}
  need(#R >= 3, "no raid data in Data.lua")
  local cx = NS.dungeonContext()
  local bosses, items, missing = 0, 0, 0
  for _, rd in ipairs(R) do
    for _, g in ipairs(NS.raidLoot(rd, cx, true)) do
      bosses = bosses + 1
      items = items + #g.rows
      if #g.rows < #(g.boss.i or {}) then missing = missing + #(g.boss.i or {}) - #g.rows end
    end
  end
  if missing > 0 then return "fail", missing .. " raid items aren't in the item data" end
  local P = NS.ui and NS.ui.page and NS.ui.page("raids")
  if P and P.Refresh then
    local ok, err = pcall(P.Refresh, P)
    if not ok then return "fail", "the page: " .. tostring(err) end
  end
  return "pass", string.format("%d raids, %d bosses, %d items", #R, bosses, items)
end)

-- (3.21.0) Vendors: Booty Bay, the PvP quartermasters and the battleground supply officers; every item in the item
-- data, the page draws, Gear Hunter and the tooltip can read who sells what
add("vendors", "Vendors page, Gear Hunter vendor groups and the Sold by line", function()
  need(NS.makeVendorsPage and NS.vendorsOf, "no Vendors page in this build")
  local V = NS.D.vendors or {}
  need(#V >= 3, "no vendor data in Data.lua")
  local items, missing = 0, 0
  for _, v in ipairs(V) do
    for _, e in ipairs(v.i or {}) do
      items = items + 1
      if not NS.I[tostring(e[1])] then missing = missing + 1 end
    end
  end
  if missing > 0 then return "fail", missing .. " vendor items aren't in the item data" end
  local pix = NS.vendorsOf(272404)
  if #pix == 0 then return "fail", "Vindicator's Belt has no Sold by line" end
  local P = NS.ui and NS.ui.page and NS.ui.page("vendors")
  if P and P.Refresh then
    local ok, err = pcall(P.Refresh, P)
    if not ok then return "fail", "the page: " .. tostring(err) end
  end
  local groups = NS.hunt and NS.hunt.groups and NS.hunt.groups(true) or {}
  local vg = 0
  for _, g in ipairs(groups) do if g.v then vg = vg + 1 end end
  return "pass", string.format("%d vendors on your side of %d, %d items; Gear Hunter vendor groups: %d; Pix Xizzix: %s",
    #NS.vendorList(), #V, items, vg, NS.vendorTip(pix[1]))
end)

-- (2.14.0) Theme art: which loading screens this client has (3.11.0: read straight from the list; the page is gone)
add("themeart", "Theme art pictures", function()
  local ART = need(NS.themeArt, "not in this build")
  local probe = UIParent and UIParent.CreateTexture and UIParent:CreateTexture(nil, "BACKGROUND")
  if probe then probe:Hide() end
  local yes, no, maybe = {}, {}, {}
  for _, r in ipairs(ART.report(probe)) do
    table.insert(r[3] == "yes" and yes or (r[3] == "no" and no or maybe), r[2])
  end
  return "pass", string.format("%d pictures: %d in this client, %d not (%s), %d by file ID only (%s)", #yes + #no + #maybe,
    #yes, #no, table.concat(no, ", "), #maybe, table.concat(maybe, ", "))
end)

-- (3.0.0) Soft Slate: Inter and the rounded shapes found (a full game restart brings new files in), and the art
-- behind the window for your theme
add("look", "3.0 look and theme art", function()
  local SK = need(NS.skin, "not in this build")
  local K = NS.kit
  if not K then return "fail", "the window wasn't built" end
  local font = K.FONT and K.FONT:find("Inter") and "Inter" or "the game's font"
  local shapes = SK.flat and "square (shapes not found)" or (SK.native == false and "rounded (nine pieces)" or "rounded")
  local th = NS.themeOf(NS.DB().cfg.theme)
  local lv = SK.level and SK.level() or (NS.DB().cfg.art == false and 0 or 1)
  local art = lv == 0 and "art off in Settings, Look" or (SK.pic and ("art: " .. SK.pic.name .. " (" .. (SK.LEVEL and SK.LEVEL.name[lv] or "on")
    .. ((NS.DB().cfg.artPick or {})[th[1]] and ", your pick" or "") .. ")") or "no art for this theme in this client")
  local msg = string.format("%s theme  ·  %s  ·  %s  ·  %s", th[2], font, shapes, art)
  if SK.flat or SK.fontMissing then return "fail", msg .. "  ·  restart the game (not /reload) to load the new files" end
  return "pass", msg
end)

add("planclass", "Plan for another class", function()
  need(NS.setPlanClass and NS.realClass, "not in this build")
  local real = NS.realClass()
  local other = real == "MAGE" and "WARRIOR" or "MAGE"
  local before = count(NS.DB().plan)
  NS.setPlanClass(other)
  local ok = NS.playerClass() == other and NS.spec().class == other
  local goal = NS.W.current()
  NS.setPlanClass(real)
  local back = NS.playerClass() == real and count(NS.DB().plan) == before
  if not ok then return "fail", "didn't switch to " .. other end
  if not back then return "fail", "your plan didn't come back" end
  return "pass", other .. " goal " .. tostring(goal) .. ", your plan kept"
end)

add("dchain", "Dungeon sets and Pre-Raid .5 checklists", function()
  need(NS.dungeonQuestDone and NS.__dchain and Bulwark_DungeonSets and Bulwark_DungeonSets.extra, "not in this build")
  local S = Bulwark_DungeonSets
  local api = (C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted) or IsQuestFlaggedCompleted
  if not api then return "warn", "the game has no quest-completed check: steps only tick by hand" end
  local done = 0
  for _, p in ipairs(S.parts) do for _, s in ipairs(p.steps) do if NS.dungeonQuestDone(s.ids) then done = done + 1 end end end
  local missing = 0
  for _, e in ipairs(S.extra) do for _, id in ipairs(e.ids) do if not Bulwark_Data.items[tostring(id)] then missing = missing + 1 end end end
  if missing > 0 then return "fail", missing .. " set pieces missing from Data.lua" end
  local ok, e = pcall(NS.__dchain.draw)
  if not ok then return "fail", "Pre-Raid .5: " .. tostring(e) end
  -- one set's bonuses, read from the game's tooltip (Deathbone Guardian)
  local bon = NS.dungeonSetBonuses and NS.dungeonSetBonuses(S.extra[4].ids[1]) or {}
  -- Auctionator's prices for the shopping lists (its public API)
  local mats, priced = 0, 0
  for _, p in ipairs(S.parts) do for _, it in ipairs(p.shop or {}) do
    if it.id then mats = mats + 1; if NS.ahPrice and NS.ahPrice(it.id) then priced = priced + 1 end end
  end end
  local ah = rawget(_G, "Auctionator") and string.format("auction house prices %d of %d materials", priced, mats) or "no auction house scanning addon loaded"
  return "pass", string.format("%d chain steps done by quest; %d other sets; tooltip bonuses read: %d; %s", done, #S.extra, #bon, ah)
end)

add("polish", "Talents sub-menu, WoWSims data picker and headers, finished Tier 0.5 parts", function()
  need(NS.talentsFold and NS.simsData and NS.__dchain and NS.sheetSpec, "not in this build")
  local ok, e = pcall(NS.__dchain.draw)
  if not ok then return "fail", "Pre-Raid .5: " .. tostring(e) end
  local parts, finished = NS.__dchain.parts or {}, 0
  for _, p in pairs(parts) do if p.done then finished = finished + 1; if p.shop < p.shopN then return "fail", "a finished part left boxes empty" end end end
  local ok2, spec = pcall(NS.sheetSpec, "raw")
  if not ok2 then return "fail", "WoWSims data: " .. tostring(spec) end
  local picks, cats = 0, 0
  for _, x in ipairs(spec) do if x[1] == "pick" then picks = picks + 1 elseif x[1] == "cat" then cats = cats + 1 end end
  if picks < 3 or cats < 2 then return "fail", string.format("WoWSims data: %d picker rows, %d headers", picks, cats) end
  local bon, bonEmpty = 0, 0
  local S = Bulwark_DungeonSets
  for _, x in ipairs(S and S.extra or {}) do
    for _, b in ipairs(NS.dungeonSetBonuses(x.ids[1])) do bon = bon + 1; if not b.t:find("%a") then bonEmpty = bonEmpty + 1 end end
  end
  if bonEmpty > 0 then return "fail", bonEmpty .. " set bonus lines without text" end
  return "pass", string.format("Talents sub-menu %s; %d picker rows, %d headers; %d Tier 0.5 parts finished; %d set bonus lines",
    NS.DB().cfg.talentsFold and "closed" or "open", picks, cats, finished, bon)
end)

add("sim", "Sim mode, custom sims and the sidebar's headers", function()
  need(NS.sim and NS.ui and NS.ui.setRow and NS.ui.sheetTiles, "not in this build")
  local R = NS.ui.setRow()
  if not (R and R.sim) then return "fail", "no Sim toggle (header, beside the art dropdown)" end
  if R.CY and R.draw then
    local ok0, e0 = pcall(R.draw)
    if not ok0 then return "fail", "Sim row: " .. tostring(e0) end
    for _, b in ipairs(R.btns) do
      if b:IsShown() and b.simRec then
        local _, _, _, _, by = b:GetPoint(1)
        if by and math.abs(by - R.CY) > 0.5 then return "fail", "a custom sim isn't on the Custom row" end
      end
    end
  end
  -- read-only: Best's gear for your goal, without changing your theory
  local g = NS.W.current()
  local ok, bis = pcall(NS.W.bis, g)
  if not ok then return "fail", "Best: " .. tostring(bis) end
  local n = 0
  for _, s in ipairs(NS.SLOTS) do if bis[s.k] then n = n + 1 end end
  if n == 0 then return "fail", "Best finds no gear for " .. tostring(g) end
  -- the stat sheet: live while Sim is off; while it's on, the sim'd numbers with their change, and the sim's name
  local ok2, d, sub = pcall(NS.ui.sheetTiles)
  if not ok2 then return "fail", "stat sheet: " .. tostring(d) end
  local hasD = table.concat(d, ","):find("|c") ~= nil
  if not NS.sim.on() and (hasD or tostring(sub):lower():find("simming")) then return "fail", "the stat sheet shows sim changes while Sim is off" end
  if NS.sim.on() and #d > 0 and tostring(sub) ~= "" and not tostring(sub):lower():find("simming") then return "fail", "the stat sheet doesn't say it's simming" end
  local pre = false
  for _, p in ipairs(NS.pageList or {}) do if p[2] == "Pre-Raid .5" then pre = true end end
  if not pre then return "fail", "no Pre-Raid .5 page" end
  return "pass", string.format("Sim %s (%s); Best fills %d slots; %d custom sims", NS.sim.on() and "on" or "off",
    NS.sim.name(), n, #NS.sim.list())
end)

add("sidebar", "Sidebar fits the window (scrolls when it's long) and Talents' Sim mode header", function()
  local sf = need(NS.__navScroll and NS.__navScroll(), "not in this build")
  local o = NS.talentsPage
  if o and o.drawSide then
    local ok, e = pcall(o.drawSide)
    if not ok then return "fail", tostring(e) end
  end
  local bottom, room = NS.__navBottom or 0, NS.__navRoom or 0
  if bottom > room and not sf.over then return "fail", string.format("pages run %d past the window and don't scroll", bottom - room) end
  local head = o and o.simHead and o.simHead:IsShown()
  return "pass", string.format("%d of %d tall%s; Sim mode header %s", bottom, room, bottom > room and " (scrolls)" or "",
    head and "shown" or "hidden (sub-menu closed)")
end)

add("hunter", "Gear Hunter: what to farm, by priority, and the page draws", function()
  local H = need(NS.hunt, "no Gear Hunter ranking in this build")
  need(NS.ui and NS.ui.has and NS.ui.has("runs"), "no Gear Hunter page")
  local ok, list = pcall(H.groups, NS.DB().cfg.huntPicks ~= false)
  if not ok then return "fail", tostring(list) end
  local n, bad = 0, nil
  for _, g in ipairs(list) do
    for i, e in ipairs(g.items) do
      n = n + 1
      if i > 1 and g.items[i - 1].score < e.score then bad = g.n .. " isn't sorted by priority" end
      if e.x and e.x.have then bad = e.it.n .. " is hunted but you have it" end
    end
  end
  if bad then return "fail", bad end
  local top = H.top(list, 10)
  local P = NS.ui.page("runs")
  local ok2, e2 = pcall(P.Refresh, P)
  if not ok2 then return "fail", "the page: " .. tostring(e2) end
  return "pass", string.format("%d items in %d places; top: %s", n, #list, top[1] and (top[1].it.n .. " (" .. top[1].why .. ")") or "nothing to hunt")
end)

-- (2.13.0) Mark cleared is gone: nothing you carry, wear or keep in the bank is hunted
add("hunter-owned", "Gear Hunter: nothing you wear or carry (bags or bank) is on the list, and no Mark cleared", function()
  local H = need(NS.hunt, "no Gear Hunter ranking in this build")
  local cx = need(NS.dungeonContext, "no dungeon context in this build")()
  need(cx.owns, "Gear Hunter doesn't read the game's item counts in this build")
  local count = (C_Item and C_Item.GetItemCount) or GetItemCount
  need(count, "no GetItemCount on this client")
  local ok, list = pcall(H.groups, NS.DB().cfg.huntPicks ~= false)
  if not ok then return "fail", tostring(list) end
  local n = 0
  for _, g in ipairs(list) do
    if g.cleared ~= nil then return "fail", g.n .. " still has a cleared mark" end
    for _, e in ipairs(g.items) do
      n = n + 1
      local okC, c = pcall(count, e.it.id, true)
      if okC and type(c) == "number" and c > 0 then return "fail", e.it.n .. " is hunted but you have " .. c end
    end
  end
  if NS.DB().cleared ~= nil then return "fail", "the old daily clears are still saved" end
  return "pass", string.format("%d items to hunt, none of them in your bags, bank or gear", n)
end)

add("dungeons", "Dungeons: every dungeon has levels and a zone, and the list and a dungeon draw", function()
  local DL = need(NS.dlist, "no dungeon list in this build")
  need(NS.ui and NS.ui.has and NS.ui.has("dungeons"), "no Dungeons page")
  local miss = {}
  for _, d in ipairs(NS.D.dungeons or {}) do local i = DL.info(d.n); if not (i.lo and i.z) then table.insert(miss, d.n) end end
  if #miss > 0 then return "fail", "no levels or zone: " .. table.concat(miss, ", ") end
  local P = NS.ui.page("dungeons")
  local st = P.state or {}
  local mode, sel, boss, tab = st.mode, st.sel, st.boss, st.tab
  local c = NS.DB().cfg
  local c1, c2, c3, c4 = c.dungeon, c.dgView, c.dgBoss, c.dgTab
  local list = DL.list("")
  local ok, e = pcall(P.select, list[1].n)
  st.mode, st.sel, st.boss, st.tab = mode, sel, boss, tab
  c.dungeon, c.dgView, c.dgBoss, c.dgTab = c1, c2, c3, c4
  if not ok then return "fail", "a dungeon: " .. tostring(e) end
  local ok2, e2 = pcall(P.Refresh, P)
  if not ok2 then return "fail", "the list: " .. tostring(e2) end
  return "pass", string.format("%d dungeons and raids, first %s (%s)", #list, list[1].n, DL.levels(DL.info(list[1].n)))
end)

add("dungeonquests", "Dungeons: quests and keys are read from the game, and a dungeon's Quests and Key tabs draw", function()
  need(NS.dlist and NS.dlist.quests, "no dungeon quests in this build")
  local DL = NS.dlist
  need(NS.ui and NS.ui.has and NS.ui.has("dungeons"), "no Dungeons page")
  local nq, nk, done = 0, 0, 0
  local log = DL.questLog()
  for _, d in ipairs(NS.D.dungeons or {}) do
    for _, q in ipairs(DL.quests(d.n)) do nq = nq + 1; if DL.questState(q, log) == "done" then done = done + 1 end end
    nk = nk + #DL.keys(d.n)
  end
  if nq == 0 then return "fail", "no dungeon quests in the data" end
  local P = NS.ui.page("dungeons")
  local st = P.state or {}
  local mode, sel, boss, tab = st.mode, st.sel, st.boss, st.tab
  local c = NS.DB().cfg
  local c1, c2, c3, c4 = c.dungeon, c.dgView, c.dgBoss, c.dgTab
  local ok, e = pcall(function() P.select("Scholomance"); P.tab("quests"); P.tab("key") end)
  st.mode, st.sel, st.boss, st.tab = mode, sel, boss, tab
  c.dungeon, c.dgView, c.dgBoss, c.dgTab = c1, c2, c3, c4
  pcall(P.Refresh, P)
  if not ok then return "fail", "tabs: " .. tostring(e) end
  return "pass", string.format("%d quests (%d done), %d keys, Scholomance's key: %s", nq, done, nk, DL.keyState(DL.keys("Scholomance")[1] or {}))
end)

add("gold", "Gold: your gold is read and saved, and the page draws", function()
  local GT = need(NS.extras and NS.extras.gold, "no Gold in this build")
  need(NS.ui and NS.ui.has and NS.ui.has("gold"), "no Gold page")
  local c = GT.touch()
  local real = GetMoney and GetMoney() or 0
  if c.money ~= real then return "fail", "saved " .. tostring(c.money) .. ", the game says " .. tostring(real) end
  local P = NS.ui.page("gold")
  local ok, e = pcall(P.Refresh, P)
  if not ok then return "fail", "page: " .. tostring(e) end
  local n = 0
  for _ in pairs(GT.acct().chars) do n = n + 1 end
  local extra = ""
  if GT.mailTook then
    -- (2.25.0) all time can't count less than the log's last 30 days, and starts no later than the log
    local id = GT.me()
    local a, m = GT.period("all", id), GT.period(30, id)
    if a.i < m.i or a.o < m.o then return "fail", string.format("all time %d in, %d out is less than the last 30 days' %d in, %d out", a.i, a.o, m.i, m.o) end
    local first
    for dk in pairs(GT.acct().days[id] or {}) do if not first or dk < first then first = dk end end
    if first and a.from and a.from > first then return "fail", "all time starts " .. a.from .. " but the log has " .. first end
    extra = string.format("; all time since %s: %d in, %d out, %d from the auction house", a.from or "today", a.i, a.o, (a.s.ah or {0})[1])
  end
  return "pass", string.format("%d characters saved; session %d in, %d out%s", n, GT.sess.i, GT.sess.o, extra)
end)

add("druns", "Dungeon runs: the run, the tracker window and the page", function()
  local R = need(NS.runs, "no Dungeon runs in this build")
  need(NS.ui and NS.ui.has and NS.ui.has("druns"), "no Dungeon runs page")
  local P = NS.ui.page("druns")
  local ok, e = pcall(P.Refresh, P)
  if not ok then return "fail", "page: " .. tostring(e) end
  -- (3.4.0) Clear history on the page
  if not (R.clearHist and P.clearBtn) then return "fail", "no Clear history on the Dungeon runs page" end
  local name = R.where()
  local run = R.cur()
  if name and not (run and run.name == name) then return "fail", "in " .. name .. " but the run is " .. tostring(run and run.name) end
  if name and R.wanted() and not (R.win and R.win:IsShown()) then return "fail", "in " .. name .. " but the tracker window is hidden" end
  return "pass", string.format("%s; %d runs saved; %d instances this hour", name and ("in " .. name) or "not in an instance", #R.store().hist, R.instancesThisHour())
end)

-- (2.11.0) the tracker's bosses in kill order, with what the game's Encounter Journal gives for portraits
add("druntrack", "Dungeon runs: the tracker's bosses in kill order", function()
  local R = need(NS.runs, "no Dungeon runs in this build")
  need(R.bossList and R.portraits, "no boss order in this build")
  local name = need(R.where(), "not in a dungeon or raid")
  local run = need(R.cur(), "no run yet")
  local list, opt, unsure = R.bosses(run)
  if unsure then return "pass", name .. ": the wing shows at the first kill" end
  if #list == 0 then return "warn", name .. ": no bosses in the data for this instance" end
  local n = 0
  for _, b in ipairs(list) do
    if R.portraitOf then
      local learned, pe, e = R.portraitOf(run, b)
      if learned or pe or e then n = n + 1 end
    else
      local ej = R.portraits(name)
      if ej and ej[(b:lower())] then n = n + 1 end
    end
  end
  return "pass", string.format("%s: %d bosses (%s first, %s last), %d optional; portraits for %d", name, #list, list[1], list[#list], #opt, n)
end)

-- (2.21.0) the shared gold counter (on a sample of its own: nothing of yours is counted), the party loot line in this
-- client's words, whether the game sends kill events, and where boss portraits come from
add("rungold", "Dungeon runs: shared gold counter, party loot, kill clock and portraits", function()
  local R = need(NS.runs, "no Dungeon runs in this build")
  need(NS.ledger and R.partyLoot and R.showLoot, "not in this build")
  local LG = NS.ledger
  local link = "|cffffffff|Hitem:14047::::::::60:::::|h[Runecloth]|h|r"
  local c = LG.fresh()
  LG.money(c, R.moneyMsg(string.format(LOOT_MONEY_SPLIT or "Your share of the loot is %s.", string.format(SILVER_AMOUNT or "%d Silver", 5) .. ", " .. string.format(COPPER_AMOUNT or "%d Copper", 58))))
  LG.add(c, link, 2)
  local who, plink, pn = R.partyLoot(string.format(LOOT_ITEM_MULTIPLE or "%s receives loot: %sx%d.", "Hito Hitos", link, 4))
  if who ~= "Hito Hitos" or pn ~= 4 then return "fail", "a party member's loot line wasn't read: " .. tostring(who) .. " x" .. tostring(pn) end
  -- (3.10.1) a party member's items are read but count nothing: only your share of their coin counts, as cash
  local t = LG.totals(c, "vendor")
  if t.coin ~= 558 or t.n ~= 2 or t.total ~= t.coin + t.items or t.items ~= t.mineV + t.mineAH then
    return "fail", string.format("sample counted wrong: coin %s, yours %s, total %s", tostring(t.coin), tostring(t.n), tostring(t.total))
  end
  local f = R.frame
  local kills = {}
  for _, e in ipairs({"PARTY_KILL", "UNIT_DIED"}) do
    if f and f.IsEventRegistered then local ok, on = pcall(f.IsEventRegistered, f, e); if ok and on then table.insert(kills, e) end end
  end
  local db = type(BulwarkCheckDB) == "table" and BulwarkCheckDB or {}
  local learned = 0
  for _ in pairs(type(db.bossDisp) == "table" and db.bossDisp or {}) do learned = learned + 1 end
  local ejp, journal = db.ejp, 0
  for _ in pairs(type(ejp) == "table" and type(ejp.n) == "table" and ejp.n or {}) do journal = journal + 1 end
  local run = R.cur()
  local clock = run and (run.clock and ("clock " .. R.clock(R.elapsed(run))) or "clock waits for the first kill") or "no run"
  return "pass", string.format("sample counted right; kill events: %s; %s; portraits: %d learned from bosses, %d from the journal (%s)",
    #kills > 0 and table.concat(kills, ", ") or "none (the kill line, a dead target or the first loot start the clock)", clock, learned, journal,
    type(ejp) == "table" and (ejp.done and "read" or ("reading, at " .. tostring(ejp.at))) or (EJ_GetCreatureInfo and "not read yet" or "no journal"))
end)

-- (2.15.0) the gold tracker: its session, the window and the keys (reads only; nothing is counted or changed)
add("goldtracker", "Gold tracker: the session, the window and its keys", function()
  local GK = need(NS.extras and NS.extras.gtrack, "no gold tracker in this build")
  local c = GK.cur()
  if not c then return "fail", "no session saved" end
  local ok, t = pcall(GK.totals, c)
  if not ok then return "fail", "totals: " .. tostring(t) end
  local okB, f = pcall(GK.build)
  if not okB or not f then return "fail", "window: " .. tostring(f) end
  if NS.DB().cfg.goldTracker and not f:IsShown() then return "fail", "popped out but the window is hidden" end
  local okL, lines = pcall(GK.lines, c, t)
  if not okL then return "fail", "lines: " .. tostring(lines) end
  local keys = table.concat(GK.keyReport(), "; ")
  local menu = GetBindingKey and GetBindingKey("LEONSACADEMY_GOLDTRACKER")
  local total = (NS.extras.gold.coins(t.total):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
  return "pass", string.format("%s, %s total, %d items, %d last sessions; keys: %s%s", c.started and GK.clock(t.secs) or "not started",
    total, t.n, #GK.store().hist, keys, menu and ("; Key Bindings: " .. menu) or "")
end)

-- (3.1.0) loot prices (auction where scanned, soulbound at a vendor), cash and loot apart, the gold tracker's Start and
-- first-kill clock, and the Gold page's History tab (reads only; the sample is its own)
add("trackerprices", "Trackers: loot prices, Start and the Gold page's History", function()
  local GK = need(NS.extras and NS.extras.gtrack, "no gold tracker in this build")
  local LG = need(NS.ledger, "no shared gold counter in this build")
  need(LG.howText and GK.start and GK.clearHist, "not in this build")
  local a, ha = LG.each({v = 400, a = 500, q = 1})
  local b, hb = LG.each({v = 25000, a = 90000, q = 3, b = true})
  local g, hg = LG.each({v = 125, a = 5000, q = 0})
  local u, hu = LG.each({v = 9800, a = 3000, q = 2})
  if a ~= 500 or ha ~= "ah" or b ~= 25000 or hb ~= "bound" or g ~= 125 or hg ~= "vendor" or u ~= 9800 or hu ~= "vendor" then
    return "fail", string.format("sample priced wrong: %s %s, %s %s, %s %s, %s %s", tostring(a), tostring(ha), tostring(b), tostring(hb), tostring(g), tostring(hg), tostring(u), tostring(hu))
  end
  local c = GK.cur()
  local t = GK.totals(c)
  if t.cash + t.est ~= t.total then return "fail", "cash and loot don't add up to the total" end
  local f = GK.frame
  local kills = {}
  for _, e in ipairs({"PARTY_KILL", "CHAT_MSG_COMBAT_XP_GAIN"}) do
    if f and f.IsEventRegistered then local ok, on = pcall(f.IsEventRegistered, f, e); if ok and on then table.insert(kills, e) end end
  end
  local coins = function(v) return (NS.extras.gold.coins(v):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")) end
  -- (3.2.1) where item info comes from: the game's answer for Runecloth, and how many of this session's items have a
  -- vendor price from the game, from the addon's table, or none
  local info = "item info: not in this build"
  if LG.info then
    local q, price, icon, _, api = LG.info("item:14047", 14047)
    local fromGame, fromData, none = 0, 0, 0
    for _, e in pairs(c.items or {}) do
      if e.vs == "data" then fromData = fromData + 1 elseif (e.v or 0) > 0 then fromGame = fromGame + 1 else none = none + 1 end
    end
    info = string.format("item info: %s (Runecloth %s, %s); vendor prices: %d from the game, %d from the addon's table, %d none",
      api or "the game gave nothing", price and coins(price) or "no price", icon and "icon" or "no icon", fromGame, fromData, none)
    if not api and (Bulwark_Data and Bulwark_Data.sell) == nil then return "warn", info end
    if not icon and not (LG.icon and LG.icon(14047)) then return "warn", info .. "; no icon for Runecloth from the game" end
  end
  return "pass", string.format("sample priced right; this session: %s cash, %s loot estimated (%d at auction, %d soulbound, %d at a vendor), %s; first-kill events: %s; %d past sessions on the History tab; %s",
    coins(t.cash), coins(t.est), t.byAH, t.byBound, t.byVendor, c.started and "clock running" or (c.paused and "paused" or "waiting for Start or the first kill"),
    #kills > 0 and table.concat(kills, ", ") or "none", #GK.store().hist, info)
end)

add("learn", "Items learned from the game: corrections and new items", function()
  local Lr = need(NS.Live and NS.Live.learned, "no learning in this build")
  need(NS.DB().cfg.learn ~= false, "turned off in Settings")
  local f, n, sc = Lr.count()
  -- many of what you wear corrected at once would mean a misread, not hotfixes
  local worn, fixedWorn = 0, 0
  for inv = 1, 19 do
    local link = GetInventoryItemLink and GetInventoryItemLink("player", inv)
    local key = link and NS.keyFromLink(link)
    if key and NS.I[key] then worn = worn + 1; if NS.I[key].fixed then fixedWorn = fixedWorn + 1 end end
  end
  local txt = string.format("%d corrected (%d of %d worn), %d new; look %s", f, fixedWorn, worn, n, sc.done and "done" or ("at " .. tostring(sc.at or "start")))
  if worn > 0 and fixedWorn > 5 then return "warn", txt .. ": more worn items corrected than hotfixes explain" end
  return "pass", txt
end)

add("ctrlc", "Ctrl+C opens Leon's Academy", function()
  need(NS.ui and NS.ui.keyState, "no Ctrl+C in this build")
  need(NS.DB().cfg.ctrlC ~= false, "turned off in Settings")
  need(GetBindingAction and SetOverrideBindingClick, "no key bindings in this client")
  local now, saved, on, taken = NS.ui.keyState()
  if taken then return "warn", "your key bindings have Ctrl+C as " .. tostring(taken) end
  if now ~= "CLICK LeonsAcademyToggleButton:LeftButton" then return "fail", "Ctrl+C does " .. tostring(now) .. " (bound: " .. tostring(on) .. ")" end
  return "pass", "bound"
end)

-- (3.7.1) Gear Hunter lists your goal's BiS and ranks from dungeons (Goal picks off, with another spec's gear that is
-- also BiS, left only BiS rows outside dungeons)
add("hunter", "Gear Hunter hunts dungeons and your goal's picks", function()
  need(NS.hunt and NS.hunt.groups, "no Gear Hunter in this build")
  local picks = NS.DB().cfg.huntPicks ~= false
  local list = NS.hunt.groups(picks)
  local inst, outside, ranked, offGoal = 0, 0, 0, 0
  for _, g in ipairs(list) do
    for _, e in ipairs(g.items) do
      if g.inst then inst = inst + 1 else outside = outside + 1 end
      if (e.why or ""):sub(1, 1) == "#" then ranked = ranked + 1 end
      if not picks and e.why ~= "Plan" and e.why ~= "Hunted" and e.why ~= "Other spec" then offGoal = offGoal + 1 end
    end
  end
  if offGoal > 0 then return "fail", offGoal .. " goal picks listed with Goal picks off" end
  local txt = string.format("%d from dungeons (%d ranked by your goal), %d elsewhere", inst, ranked, outside)
  if not picks then return "warn", "Goal picks is off: " .. txt end
  return "pass", txt
end)

-- (3.22.0) short stat lines in tooltips: the rewriter knows the game's own Equip: wording on this client
add("shorttips", "Short stat lines in tooltips", function()
  need(NS.extras and NS.extras.shortLine, "no short stat lines in this build")
  local got = NS.extras.shortLine("Equip: Increases your chance to dodge an attack by 1%.")
  if got ~= "+1% Dodge" then return "fail", "a dodge line reads " .. tostring(got) end
  return "pass", NS.DB().cfg.shortTips and "on" or "off (Settings, Show)"
end)

add("saved", "Saved data", function()
  local d = NS.DB and NS.DB()
  if type(d) ~= "table" or type(d.plan) ~= "table" or type(d.cfg) ~= "table" then return "fail", "BulwarkDB isn't set up" end
  return "pass", count(d.plan) .. " slots planned"
end)

add("errors", "No Lua errors this session", function()
  local list = {}
  local d = db()
  for _, e in ipairs((d and d.errors) or SC.buf) do if e.session == SC.session then table.insert(list, e) end end
  if #list == 0 then return "pass", "" end
  local l = {}
  for i = math.max(1, #list - 2), #list do l[#l + 1] = (list[i].count or 1) .. "x " .. list[i].msg:sub(1, 200) end
  return "fail", #list .. " errors: " .. table.concat(l, " | ")
end)

-- ---------------------------------------------------------------- the run
local function deep(t)
  if type(t) ~= "table" then return t end
  local o = {}
  for k, v in pairs(t) do o[k] = deep(v) end
  return o
end

local function info(r)
  local v, build, _, toc = nil, nil, nil, nil
  if GetBuildInfo then v, build, _, toc = GetBuildInfo() end
  r.client = v and (tostring(v) .. " (" .. tostring(build) .. ")") or "?"
  r.toc = toc
  r.addon = SC.version or "?"
  r.char = tostring(UnitName and UnitName("player") or "?") .. "-" .. tostring(GetRealmName and GetRealmName() or "?")
  local ok, cn, c = pcall(UnitClass, "player")
  r.className, r.class = ok and cn or "?", ok and c or "?"
  r.level = UnitLevel and UnitLevel("player")
  local sok, S = pcall(function() return NS.spec and NS.spec() end)
  if sok and S then r.spec, r.role = S.name, S.role end
  local gok, g = pcall(function() return NS.W and (NS.W.current()) end)
  if gok then r.goal = g end
end

local function report(r)
  local out = {string.format("Leon's Academy self-check  %s", r.date),
    string.format("%s, %s %s, %s; addon %s, client %s", r.char, tostring(r.spec or ""), tostring(r.className or ""), tostring(r.goal or ""), r.addon, r.client),
    string.format("%d passed, %d failed, %d warnings, %d skipped", r.counts.pass, r.counts.fail, r.counts.warn, r.counts.skip), ""}
  local order = {fail = 1, warn = 2, pass = 3, skip = 4}
  local list = {}
  for i, c in ipairs(r.checks) do list[i] = c end
  table.sort(list, function(a, b) if order[a.status] ~= order[b.status] then return order[a.status] < order[b.status] end return a.n < b.n end)
  for _, c in ipairs(list) do
    table.insert(out, string.format("%-5s %s%s", c.status:upper(), c.name, c.detail ~= "" and ("  " .. c.detail) or ""))
  end
  table.insert(out, "")
  table.insert(out, "/reload saves this to your SavedVariables; tools/read_selfcheck.py prints it on your PC.")
  return table.concat(out, "\n")
end

local function finish(ctx)
  local r = SC.run
  -- put back what the checks touched
  local DB = NS.DB and NS.DB()
  if DB and ctx.cfg then
    for k in pairs(DB.cfg) do DB.cfg[k] = nil end
    for k, v in pairs(ctx.cfg) do DB.cfg[k] = v end
    NS.talentsDirty = true
  end
  if NS.ui then
    local sf = _G.BulwarkStatSheet
    if sf and sf.SetShown then pcall(sf.SetShown, sf, DB and DB.cfg.sheet and true or false) end
    if NS.ui.shown and NS.ui.shown() ~= ctx.shown then pcall(NS.ui.toggle) end
  end
  if NS.refreshAll then pcall(NS.refreshAll) end
  r.counts = {pass = 0, fail = 0, warn = 0, skip = 0}
  for _, c in ipairs(r.checks) do r.counts[c.status] = (r.counts[c.status] or 0) + 1 end
  r.errs = nil
  r.running = nil
  SC.run, SC.step = nil, nil
  local d = db()
  if d then
    table.insert(d.runs, r)
    trim(d.runs, MAXRUNS)
    d.last = r.when
  end
  SC.last = r
  local col = r.counts.fail > 0 and RED or (r.counts.warn > 0 and GOLD or GREEN)
  say(string.format("self-check: %s%d passed, %d failed, %d warnings|r, %d skipped. /reload saves the results to your PC.",
    col, r.counts.pass, r.counts.fail, r.counts.warn, r.counts.skip))
  for _, c in ipairs(r.checks) do
    if c.status == "fail" then say(RED .. "failed|r " .. c.name .. ": " .. c.detail) end
  end
  if NS.openBox then pcall(NS.openBox, "text", "Leon's Academy: self-check", "Ctrl+C to copy. /reload saves it for tools/read_selfcheck.py.", report(r)) end
  if SC.onDone then SC.onDone(r) end
end

local function runOne(ctx, i)
  local c = SC.checks[i]
  if not c then return finish(ctx) end
  local fn = ctx.cont or c.fn
  ctx.cont = nil
  SC.step = c.name
  local n0 = #SC.run.errs
  local ok, st, det = pcall(fn, ctx)
  if ok and type(st) == "table" and st.later then
    ctx.cont = st.fn
    C_Timer.After(st.later, function() runOne(ctx, i) end)
    return
  end
  local status, detail
  if not ok then
    if type(st) == "table" and st[SKIP] then status, detail = "skip", st[SKIP]
    else status, detail = "fail", "error: " .. plain(st) end
  else
    status, detail = st or "pass", det or ""
  end
  if status ~= "fail" and status ~= "skip" and #SC.run.errs > n0 and c.id ~= "errors" then
    status, detail = "fail", "raised: " .. SC.run.errs[#SC.run.errs].msg:sub(1, 300)
  end
  table.insert(SC.run.checks, {id = c.id, name = c.name, status = status, detail = plain(detail):sub(1, 500), n = i})
  return runOne(ctx, i + 1)
end

function SC.start(onDone)
  if SC.run then say("the self-check is already running.") return end
  if InCombatLockdown and InCombatLockdown() then say("run /lab selftest out of combat.") return end
  local r = {when = now(), date = stamp(), session = SC.session, checks = {}, errs = {}, running = true}
  pcall(info, r)
  SC.run, SC.onDone = r, onDone
  local DB = NS.DB and NS.DB()
  local ctx = {cfg = DB and deep(DB.cfg), shown = NS.ui and NS.ui.shown and NS.ui.shown()}
  say("running the self-check...")
  runOne(ctx, 1)
end

do
  local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local ok, v = pcall(function() return meta and meta(ADDON, "Version") end)
  SC.version = ok and v or nil
end

-- /lab selftest (and /lab test); every other command goes to Core.lua's handler
local base = SlashCmdList.BULWARK
SlashCmdList.BULWARK = function(msg)
  local cmd = (msg or ""):lower():match("^%s*(%S*)")
  if cmd == "selftest" or cmd == "test" then
    local ok, err = pcall(SC.start)
    if not ok then say(RED .. "the self-check stopped: " .. tostring(err) .. "|r"); SC.run = nil end
    return
  end
  if base then base(msg) end
  if cmd == "help" then say("/lab selftest  check the addon in game; /reload saves the results for tools/read_selfcheck.py") end
end
