"""Smoke tests for the addon, outside the game.

Loads the addon's files into a Lua 5.1 runtime with a mock of the WoW API (mock_wow.lua, mock_ui.lua) and walks
through login, every page, every slash command, the item tooltip, hidden combat values and every theme.
The mock answers unknown methods with nil, so it catches load errors and logic errors, not layout.

    pip install lupa
    python tests/test_addon.py
"""
import os
import sys

from lupa import lua51

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ADDON = os.path.join(ROOT, "addon", "Bulwark")
TESTS = os.path.join(ROOT, "tests")
FILES = ["Live.lua", "Core.lua", "Sheet.lua", "UI.lua", "Integrations.lua"]  # Data.lua is loaded first, as the TOC does


def boot(saved="nil"):
    L = lua51.LuaRuntime(unpack_returned_tuples=True)
    L.execute(open(os.path.join(TESTS, "mock_wow.lua")).read())
    L.execute(open(os.path.join(TESTS, "mock_ui.lua")).read())
    L.execute("__msgs = {}; DEFAULT_CHAT_FRAME = {AddMessage = function(_, m) table.insert(__msgs, m) end}")
    L.execute("GameTooltip.HasScript = function() return true end; TT.bulwarkDivider = false; ReloadUI = function() end")
    L.execute(open(os.path.join(ADDON, "Data.lua")).read())
    L.execute("BulwarkDB = " + saved)
    ns = L.eval("{}")
    for f in FILES:
        L.execute("local src, ns = ...; local f = assert(loadstring(src, '" + f + "')); f('Bulwark', ns)",
                  open(os.path.join(ADDON, f)).read(), ns)
    L.execute('__equipped[1] = {"16727"}; __equipped[2] = {"7888"}; __equipped[17] = {"18696", "463"}')
    for fr in list(L.eval("__frames").values()):
        if fr.scripts and fr.scripts.OnEvent and fr.events and fr.events["PLAYER_LOGIN"]:
            L.execute("local ev = ...; ev.scripts.OnEvent(ev, 'ADDON_LOADED', 'Bulwark'); ev.scripts.OnEvent(ev, 'PLAYER_LOGIN')", fr)
    return L, ns


FAILS = []


def check(name, ok, detail=""):
    print(("ok    " if ok else "FAIL  ") + name + (("  " + detail) if detail and not ok else ""))
    if not ok:
        FAILS.append(name)


def errors_in_chat(L):
    return [m for m in L.eval("__msgs").values() if "error" in m.lower() or "couldn't" in m.lower() or "failed" in m.lower()]


# 1. login, window, pages, commands
L, ns = boot()
check("window builds", ns.uiError is None, str(ns.uiError))
res = L.execute('''local ns = ... local out = {}
for _, t in ipairs({"char", "defense", "runs", "sync", "suggest", "farm"}) do
  local ok, e = pcall(ns.ui.open, t); if not ok then table.insert(out, "open " .. t .. ": " .. tostring(e)) end end
for _, c in ipairs({"", "", "stats", "check", "farm", "mini", "reset", "suggest", "sync", "help"}) do
  local ok, e = pcall(SlashCmdList.BULWARK, c); if not ok then table.insert(out, "/blw " .. c .. ": " .. tostring(e)) end end
local ok, e = pcall(ns.refreshAll); if not ok then table.insert(out, "refresh: " .. tostring(e)) end
return table.concat(out, "; ")''', ns)
check("pages and slash commands", res == "", res)

# 2. every button that has a label: click it
res = L.execute('''local out, n = {}, 0
for _, f in ipairs(__frames) do
  local t, sc = rawget(f, "t"), rawget(f, "scripts")
  if type(t) == "table" and rawget(t, "text") and sc and sc.OnClick and t.text ~= "Reload to apply" and t.text ~= "Reload" then
    n = n + 1
    local ok, e = pcall(sc.OnClick, f, "LeftButton"); if not ok then table.insert(out, t.text .. ": " .. tostring(e)) end
  end
end
return n .. "|" .. table.concat(out, "; ")''')
n, errs = res.split("|", 1)
check("click every labelled button (%s)" % n, errs == "", errs)

# 3. defense comes from UnitDefenseSkill (Forever), not UnitDefense
t = ns.liveStats()
check("defense from UnitDefenseSkill", t["def"] == 318 and t["defMod"] == 18, "got %s" % t["def"])

# 4. tooltip: divider, Bulwark block, comparison with the equipped shield
L.execute("local ns = ...; ns.DB().cfg.tips = true; ns.DB().cfg.cmp = true", ns)  # step 2 flipped the switches
fn = L.eval("GameTooltip.hooks and GameTooltip.hooks.OnTooltipSetItem")
L.execute('__tiplink = "|cff0070dd|Hitem:12602::::::::60:::::|h[Draconian Deflector]|h|r"')
fn(L.eval("TT"))
lines = list((L.eval("TT.lines") or {}).values()) if L.eval("TT.lines") else []
check("tooltip divider", L.eval("TT.bulwarkDivider ~= false"))
check("tooltip compares with the worn shield", any("Instead of" in l for l in lines) and any("+10" in l for l in lines), str(lines))

# 4b. a two-hander replaces both hands: the shield's armor, blocks and block value go too
L.execute('__equipped[16] = {"11784"}; TT.n = 0; TT.lines = {}; __tiplink = "|cff0070dd|Hitem:276397::::::::60:::::|h[Hand of the Zealous]|h|r"')
fn(L.eval("TT"))
lines = list((L.eval("TT.lines") or {}).values()) if L.eval("TT.lines") else []
txt = " ".join(lines)
check("two-hander compared with both hands", "Arbiter" in txt and "Intricately Runed Shield" in txt, txt[:300])
check("two-hander loses the shield's block value", "no shield" in txt, txt[:400])
check("two-hander loses avoidance", any("Avoidance" in l and "-" in l.split("||")[-1] for l in lines), txt[:400])

# 4c. the stat sheet: every tab in every role draws without an error
L.execute("""local NS = ...
__sheetErr = {}
NS.report = function(where, err) table.insert(__sheetErr, tostring(err)) end
NS.ui.sheet()
for _, role in ipairs({"auto", "tank", "melee", "caster", "healer"}) do
  for _, tab in ipairs({"over", "def", "off", "heal", "gear", "tal"}) do
    NS.DB().cfg.sheetRole = role; NS.DB().cfg.sheetTab = tab; NS.ui.refresh()
  end
end
NS.DB().cfg.sheetTab = "over"; NS.DB().cfg.sheetRole = "auto"
""", ns)
errs = list(L.eval("__sheetErr").values())
check("stat sheet: every tab and role draws", not errs, "; ".join(errs)[:600])
check("stat sheet frame exists", bool(L.eval("_G.BulwarkStatSheet")), "")

# 5. hidden combat values keep the last reading, no errors
L.execute("issecretvalue = function(v) return v == 'SECRET' end; GetBlockChance = function() return 'SECRET' end; InCombatLockdown = function() return true end; C_Secrets = {}")
L.execute("local ns = ...; ns.refreshAll()", ns)
t = ns.liveStats()
check("secret values: last reading kept", t["block"] is not None and t["stale"], str(t["stale"]))
check("no errors in chat", not errors_in_chat(L), str(errors_in_chat(L)))

# 6. themes and goals
for theme in ("paladin", "naxxramas", "scourge", "undermine"):
    L2, ns2 = boot("{cfg = {theme = '%s', goal = 'holy'}}" % theme)
    check("theme %s builds" % theme, ns2.uiError is None, str(ns2.uiError))
goals = list(L.eval("Bulwark_Data.goalOrder").values())
check("goals in Data.lua", goals[:4] == ["ehp", "threat", "aggr", "dungeon"], str(goals))

print()
print("%d failed" % len(FAILS) if FAILS else "all passed")
sys.exit(1 if FAILS else 0)
