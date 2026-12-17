"""Tests for the in-game self-check (SelfCheck.lua, /lab selftest) and its reader (tools/read_selfcheck.py).

Boots the addon in the same WoW mock as test_addon.py, runs /lab selftest, checks the saved results and that your
settings come back unchanged, then writes BulwarkCheckDB the way the game does and reads it with the reader.

    pip install lupa
    python tests/test_selfcheck.py
"""
import io
import os
import shutil
import sys
import tempfile
from contextlib import redirect_stdout

from lupa import lua51

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = os.path.join(ROOT, "addon", "Bulwark")
TESTS = os.path.join(ROOT, "tests")
sys.path.insert(0, os.path.join(ROOT, "tools"))
import read_selfcheck  # noqa: E402

FAILS = []


def check(name, ok, detail=""):
    print(("ok    " if ok else "FAIL  ") + name + (("  " + detail) if detail and not ok else ""))
    if not ok:
        FAILS.append(name)


def toc_files():
    with open(os.path.join(ADDON, "Bulwark.toc")) as f:
        return [l.strip() for l in f if l.strip() and not l.startswith("#")]


def boot(pre=""):
    L = lua51.LuaRuntime(unpack_returned_tuples=True)
    L.execute(open(os.path.join(TESTS, "mock_wow.lua")).read())
    L.execute(open(os.path.join(TESTS, "mock_ui.lua")).read())
    L.execute("__msgs = {}; DEFAULT_CHAT_FRAME = {AddMessage = function(_, m) table.insert(__msgs, m) end}")
    L.execute("GameTooltip.HasScript = function() return true end; TT.bulwarkDivider = false; ReloadUI = function() end")
    # (3.2.1) the game knows an item's icon by its id before it has the item's details
    L.execute("C_Item.GetItemIconByID = function(id) return 134400 + (id % 7) end")
    # the game's hook and error-handler functions
    L.execute("""
hooksecurefunc = function(t, name, fn)
  if type(t) == "string" then t, name, fn = _G, t, name end
  local old = t[name]
  t[name] = function(...) local r = {old(...)}; fn(...); return unpack(r) end
end
__handler = function(msg) table.insert(__msgs, "LUA ERROR " .. tostring(msg)) end
geterrorhandler = function() return __handler end
seterrorhandler = function(fn) __handler = fn end
GetBuildInfo = function() return "1.16.0", "60001", "Dec 1 2026", 16001 end
GetRealmName = function() return "Forever" end
C_AddOns = {GetAddOnMetadata = function(a, k) return k == "Version" and "9.9.9" or nil end, IsAddOnLoaded = function() return false end}
""" + pre)
    L.execute(open(os.path.join(ADDON, "Data.lua")).read())
    L.execute("BulwarkDB = nil; BulwarkCheckDB = nil")
    ns = L.eval("{}")
    for f in toc_files()[1:]:  # Data.lua is loaded above
        L.execute("local src, ns = ...; local f = assert(loadstring(src, 'Interface/AddOns/Bulwark/" + f + "')); f('Bulwark', ns)",
                  open(os.path.join(ADDON, f)).read(), ns)
    L.execute('__equipped[1] = {"16727"}; __equipped[2] = {"7888"}; __equipped[17] = {"18696", "463"}')
    for fr in list(L.eval("__frames").values()):
        if fr.scripts and fr.scripts.OnEvent and fr.events and (fr.events["PLAYER_LOGIN"] or fr.events["ADDON_LOADED"]):
            L.execute("local ev = ...; ev.scripts.OnEvent(ev, 'ADDON_LOADED', 'Bulwark'); if ev.events.PLAYER_LOGIN then ev.scripts.OnEvent(ev, 'PLAYER_LOGIN') end", fr)
    return L, ns


SER = """
local function key(k) if type(k) == "string" then return string.format("[%q]", k) end return "[" .. tostring(k) .. "]" end
local function val(v, ind)
  if type(v) == "table" then
    local out = {"{"}
    local ks = {}  -- keys in a fixed order, so two equal tables write the same text
    for k in pairs(v) do table.insert(ks, k) end
    table.sort(ks, function(a, b) return key(a) < key(b) end)
    for _, k in ipairs(ks) do table.insert(out, ind .. "\\t" .. key(k) .. " = " .. val(v[k], ind .. "\\t") .. ",") end
    table.insert(out, ind .. "}")
    return table.concat(out, "\\n")
  elseif type(v) == "string" then return string.format("%q", v)
  else return tostring(v) end
end
return "\\nBulwarkCheckDB = " .. val(BulwarkCheckDB, "") .. "\\n"
"""


def runs(L):
    return L.eval("BulwarkCheckDB and BulwarkCheckDB.runs and #BulwarkCheckDB.runs or 0")


def statuses(L):
    out = {}
    for c in L.eval("BulwarkCheckDB.runs[#BulwarkCheckDB.runs].checks").values():
        out[c.id] = (c.status, c.detail)
    return out


# 1. the check runs, saves a run, and puts your settings back
L, ns = boot()
L.execute("local ns = ...; ns.DB().cfg.sheetTab = 'def'; ns.W.pick('threat'); local ob = ns.openBox; ns.openBox = function(m, t, h, body) __box = body; return ob(m, t, h, body) end", ns)
cfg_before = L.execute("local s = ...; BulwarkCheckDB, __keep = BulwarkDB.cfg, BulwarkCheckDB; local r = assert(loadstring(s))(); BulwarkCheckDB = __keep; return r", SER)
shown_before = L.execute("local ns = ...; return ns.ui.shown() and true or false", ns)
L.execute("SlashCmdList.BULWARK('selftest')")
cfg_after = L.execute("local s = ...; BulwarkCheckDB, __keep = BulwarkDB.cfg, BulwarkCheckDB; local r = assert(loadstring(s))(); BulwarkCheckDB = __keep; return r", SER)
st = statuses(L)
check("/lab selftest saves a run", runs(L) == 1, str(runs(L)))
r = L.eval("BulwarkCheckDB.runs[1]")
check("run records addon, client, character, class, spec", r.addon == "9.9.9" and r.client == "1.16.0 (60001)" and r.char == "Armageddon Leon-Forever"
      and r["class"] == "PALADIN" and r.spec == "Protection" and r.counts is not None, "%s %s %s %s" % (r.addon, r.client, r.char, r.spec))
check("every check gives pass, warn, fail or skip", all(s in ("pass", "warn", "fail", "skip") for s, _ in st.values()) and len(st) >= 20, str(st))
check("2.9.98 the Merchant's Favor check runs: guide data, calculator, map marks", st.get("favor", ("",))[0] in ("pass", "warn") and "recipes for 7 professions" in str(st.get("favor")), str(st.get("favor")))
check("2.15.0 the gold tracker check runs: session, window, keys", st.get("goldtracker", ("",))[0] == "pass" and "keys:" in str(st.get("goldtracker")), str(st.get("goldtracker")))
check("2.21.0 the dungeon runs gold check runs: the shared counter on a sample, the party loot line, portraits", st.get("rungold", ("",))[0] == "pass" and "sample counted right" in str(st.get("rungold")), str(st.get("rungold")))
check("3.0.0 the look check runs: theme, Inter, rounded shapes, the art", st.get("look", ("",))[0] == "pass" and "Inter" in str(st.get("look")) and "rounded" in str(st.get("look")), str(st.get("look")))
check("3.1.0 the tracker prices check runs: auction, soulbound and Poor on a sample, cash and loot apart, the History tab", st.get("trackerprices", ("",))[0] == "pass" and "sample priced right" in str(st.get("trackerprices")) and "History tab" in str(st.get("trackerprices")), str(st.get("trackerprices")))
check("3.2.1 the tracker prices check says where item info comes from and counts vendor prices by source", "item info:" in str(st.get("trackerprices")) and "vendor prices:" in str(st.get("trackerprices")), str(st.get("trackerprices")))
check("3.8.0 the Comment and Report issue check runs: both boxes open with their addresses", st.get("links", ("",))[0] == "pass" and "www.curseforge.com, github.com" in str(st.get("links")), str(st.get("links")))
check("no check fails in the mock", not [k for k, (s, _) in st.items() if s == "fail"], str({k: v for k, v in st.items() if v[0] == "fail"}))
for k in ("load", "data", "window", "pages", "sheet", "sheetsix", "live", "talents", "spec", "goals", "weightsrow", "ownweights", "errors", "polish", "sim"):
    check("check %s passes" % k, st.get(k, ("missing",))[0] == "pass", str(st.get(k)))
check("features this build lacks are skipped", st["brand"][0] == "skip" or st["brand"][0] == "pass", str(st["brand"]))
check("your settings come back unchanged (goal, sheet tab, spec)", cfg_before == cfg_after, cfg_after[:300])
check("the window is left as it was", L.execute("local ns = ...; return ns.ui.shown() and true or false", ns) == shown_before)
box = str(L.eval("__box"))
check("results shown in chat and a copyable box", any("self-check:" in m for m in L.eval("__msgs").values()) and "passed" in box and "PASS  Addon loaded" in box, box[:300])
check("other /lab commands still work", L.execute("local ok, e = pcall(SlashCmdList.BULWARK, 'help'); return ok") and
      any("selftest" in m for m in L.eval("__msgs").values()))

# 2. errors: a Lua error from the addon's files and an error the addon reports in chat are kept, and fail the errors check
L.execute("__handler('Interface/AddOns/Bulwark/UI.lua:120: attempt to index a nil value')")
L.execute("__handler('Interface/AddOns/OtherAddon/x.lua:1: not ours')")
L.execute("DEFAULT_CHAT_FRAME:AddMessage('|cfff48cbaLeon\\'s Academy|r error in the Defense panel: boom')")
L.execute("SlashCmdList.BULWARK('selftest')")
st = statuses(L)
errs = [e.msg for e in L.eval("BulwarkCheckDB.errors").values()]
check("Lua errors from the addon are saved, others ignored", any("UI.lua:120" in e for e in errs) and not any("OtherAddon" in e for e in errs), str(errs))
check("errors the addon reports in chat are saved", any("error in the Defense panel" in e for e in errs), str(errs))
check("the game's error handler still runs", any("LUA ERROR" in m and "UI.lua:120" in m for m in L.eval("__msgs").values()))
check("errors fail the errors check", st["errors"][0] == "fail" and "2 errors" in st["errors"][1], str(st["errors"]))
check("our own result lines aren't counted as errors", len(errs) == 2, str(errs))
check("two runs kept", runs(L) == 2)

# 3. a check that raises becomes a fail, the rest still run; a check's own errors fail it
L, ns = boot()
L.execute("local ns = ...; ns.liveStats = function() error('broken reading') end", ns)
L.execute("SlashCmdList.BULWARK('selftest')")
st = statuses(L)
check("a check that raises fails with its error", st["live"][0] == "fail" and "broken reading" in st["live"][1], str(st["live"]))
check("the checks after it still run", st["saved"][0] == "pass", str(st.get("saved")))

# 4. features from other branches: run when present, skip when not
L, ns = boot("""
local O = getmetatable(CreateFrame("Frame"))
local show, hide = O.Show, O.Hide
O.Show = function(self) show(self); if self.hooks and self.hooks.OnShow then self.hooks.OnShow(self) end end
O.Hide = function(self) hide(self); if self.hooks and self.hooks.OnHide then self.hooks.OnHide(self) end end
CharacterFrame = CreateFrame("Frame", "CharacterFrame")
ToggleCharacter = function() if CharacterFrame:IsShown() then CharacterFrame:Hide() else CharacterFrame:Show() end end
C_EquipmentSet = {GetEquipmentSetIDs = function() return {0, 1} end,
  GetEquipmentSetInfo = function(id) if id == 0 then return "Prot", 1, 0, true, 17, 17, 0, 0 end return "Holy", 2, 1, false, 17, 5, 10, 2 end}
UnitAttackSpeed = function() return 2.6, nil end
C_SpecializationInfo = {GetNumSpecGroups = function() return 2 end, GetActiveSpecGroup = function() return 1 end,
  GetCombatConfigIDForSpecGroup = function(g) return 6 + g end}
""")
L.execute("""local ns = ...
ns.Live.gearSets = function()
  local out = {}
  for _, id in ipairs(C_EquipmentSet.GetEquipmentSetIDs()) do
    local name, _, _, on, _, _, _, lost = C_EquipmentSet.GetEquipmentSetInfo(id)
    table.insert(out, {name = name, on = on, lost = lost})
  end
  return out
end
ns.DW_PENALTY = 19
ns.canUse = function(it, cls) return true end
""", ns)
L.execute("SlashCmdList.BULWARK('selftest')")
st = statuses(L)
check("character screen check runs and closes the screen again", st["charscreen"][0] in ("pass", "warn") and not L.eval("CharacterFrame:IsShown()"), str(st["charscreen"]))
check("gear sets read from the Equipment Manager", st["gearsets"][0] == "pass" and "Prot (worn)" in st["gearsets"][1] and "2 missing" in st["gearsets"][1], str(st["gearsets"]))
check("both talent specs read", st["specgroups"][0] == "pass" and "spec 2" in st["specgroups"][1] and "(active)" in st["specgroups"][1], str(st["specgroups"]))
check("dual-wield check runs when the build has it", st["hit"][0] == "pass" and "one weapon" in st["hit"][1], str(st["hit"]))
check("class gear check runs when the build has it", st["classgear"][0] == "pass", str(st["classgear"]))
L.execute("local ns = ...; ns.canUse = function(it) return it.n ~= nil and false end", ns)
L.execute("SlashCmdList.BULWARK('selftest')")
check("class gear check fails a pick your class can't use", statuses(L)["classgear"][0] == "fail", str(statuses(L)["classgear"]))

# 5. the reader finds the file under any account name and prints the newest run
saved = L.execute(SER)
tmp = tempfile.mkdtemp()
try:
    game = os.path.join(tmp, "World of Warcraft")
    sv = os.path.join(game, "_forever_", "WTF", "Account", "SOMEACCOUNT", "SavedVariables")
    os.makedirs(sv)
    os.makedirs(os.path.join(game, "_forever_", "WTF", "Account", "SOMEACCOUNT", "Forever", "Leon", "SavedVariables"))
    with open(os.path.join(sv, "Bulwark.lua"), "w", newline="\r\n") as f:
        f.write(saved)
    addon = os.path.join(game, "_forever_", "Interface", "AddOns", "Bulwark")
    os.makedirs(addon)
    shutil.copy(os.path.join(ADDON, "Bulwark.toc"), addon)
    parsed = read_selfcheck.read_saved(os.path.join(sv, "Bulwark.lua"))["BulwarkCheckDB"]
    check("reader parses the saved table", len(read_selfcheck.as_list(parsed["runs"])) == 2, str(parsed.keys()))
    out = io.StringIO()
    with redirect_stdout(out):
        code = read_selfcheck.main([game])
    txt = out.getvalue()
    check("reader prints the newest run", "SOMEACCOUNT" in txt and "Armageddon Leon-Forever" in txt and "FAIL  Picks fit your class" in txt, txt[:800])
    check("reader warns the installed copy has no SelfCheck.lua", "no SelfCheck.lua" in txt, txt[:400])
    check("reader exits 1 when a check failed", code == 1, str(code))
    out = io.StringIO()
    with redirect_stdout(out):
        code = read_selfcheck.main([os.path.join(tmp, "nothing here")])
    check("reader exits 2 with no results", code == 2 and "No self-check results" in out.getvalue(), out.getvalue())
    p = read_selfcheck.LuaParser('X = {\n["a"] = "q\\"\\\\\\n\\195\\169",\n[1] = 2.5,\n[2] = -3,\n["t"] = true,\n["n"] = nil, -- [3]\n}\n').assignments()
    check("reader parses strings, numbers, booleans", p["X"]["a"] == 'q"\\\n\xc3\xa9' and p["X"][1] == 2.5 and p["X"][2] == -3 and p["X"]["t"] is True, str(p))
finally:
    shutil.rmtree(tmp)

print()
print("%d failed" % len(FAILS) if FAILS else "all passed")
sys.exit(1 if FAILS else 0)
