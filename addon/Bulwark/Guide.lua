-- Leon's Academy: the feature guide. Every feature, grouped by page in the sidebar's order, a line or two each.
-- It shows after an update (after What's new), unless you tick "Don't show this after updates" (saved account-wide in
-- BulwarkCheckDB.guideNever). /lab guide, the Feature guide button on What's new and the one in Settings open it any time.
-- The text lives here, in NS.GUIDE: a pull request that adds or changes a feature updates its entry.
local _, NS = ...
NS = NS or {}

-- {area, note, {{name, what it does}, ...}}
NS.GUIDE = {
  {"The window", "Open and close it with /lab or the minimap button.", {
    {"Sidebar", "My Character, Simulate, Bulwark (loot, dungeons, raids, Sets) and Tools. Settings is the cog by Reload UI."},
    {"Sets", "One entry for all seven set lists, with tabs: Tiered, Pre-Raid .5, Dungeon, Raid, PvP, Crafted, World."},
    {"Search", "The box beside the title finds items, pages, goals, dungeons and bosses. Enter or a click goes there; Shift-click an item to link it in chat."},
    {"Theme", "Right of the search: < and > (or click the name) step through the themes. It applies after a reload."},
    {"Reload UI", "Beside the theme. Reloads the interface; it reads Reload to apply once you pick a new theme."},
    {"Move it", "Drag the header. /lab reset puts the window back in the middle."},
    {"What's new", "After each update a box shows the newest changes, once. /lab news shows it again."},
  }},
  {"Character", "Your gear, your theory and the best items for your goal.", {
    {"Equipped and Theory", "Equipped shows what you have on and turns Sim off. Theory turns Sim on: green you own it, gold you still need it."},
    {"Profile", "Top row: you, or one of your profiles to sim. New keeps your theory; Manage opens Profiles."},
    {"Auto gear set", "Top right. Ticked: the gear set you have on picks the spec and weights, at login and on a swap."},
    {"GS (gear sets)", "Your Equipment Manager sets. Click shows its cached version (bank pieces too), Shift-click puts it on, right-click deletes."},
    {"Sets keep their pieces", "A piece in your bank stays in its set, even when the game drops it. Click wears what you carry and says what's in the bank; hover a set to see where each piece is."},
    {"Sim", "The Sim button is in the header, under Reload UI. On, your theory follows a sim (Best: your goal's best item in every slot); the SIM row says which."},
    {"Custom sims", "A dropdown under Sim. Changing Best keeps your change in one unnamed sim; rename it to keep it. Clear unnamed and Delete all are in the list."},
    {"Class, Spec, Weights", "Weights picks the goal that ranks your gear. Right-click one to make it the spec's preferred weights (a star)."},
    {"Role(Spec)", "Tick Auto for the tree with the most points, or click a tree. Custom Spec: your saved specs; + New starts one."},
    {"Top 10 and BiS list", "Top 10: the ten best for a slot, or every slot's. BiS list: your goal's best per slot. Two-handed weights (Ret) skip off hands."},
    {"Slots", "Click a slot to see what you wear, what you planned and its Top 10, with where each item drops. Click it again for every slot."},
    {"Stat strip", "Under your model: your goal's five most valuable stats. While Sim is on, each shows the sim's gain or loss under it; hover for every number the sim changes."},
    {"Enchants", "Pick a slot, then Plan an enchant. Best for every slot plans them all."},
    {"Equip theory", "Puts on your plan's items from your bags, out of combat. /lab equip does the same."},
  }},
  {"Profiles", "Your profiles, saved characters and custom sims, in one place. /lab profiles", {
    {"Each profile", "Sim, Copy, Rename, Export or Delete (click Delete twice). Yours first, then other classes."},
    {"Custom sims", "Below them, by spec: the sets made when you change a slot while simming. Unnamed ones get reused; rename one to keep it."},
    {"New and Import", "+ New profile keeps your theory. Import takes a profile's text from Export."},
  }},
  {"Sim", "Every class to sim, yours included. /lab classes", {
    {"Class rows", "Sim any class from its row; Save keeps it as a character, listed under its class. Your profiles show under your class."},
  }},
  {"Enchanting", "Your enchants, slot by slot, by their icons, against the best for your goal. /lab enchants", {
    {"On you and Planned", "On you (first) shows the enchants you have; Planned shows your plan, marked on you or still to get."},
    {"Marks", "On you: green best, gold a better one fits, red none. Planned: green on you, gold to get, red nothing planned."},
    {"A slot", "Click one for every enchant that fits it, best first, with its stats and where it comes from. Click one to plan it."},
    {"Every slot", "With no slot picked: each slot's enchant now and planned, and the planned ones still to get, by source."},
    {"Best for every slot", "Plans the best enchant for your goal on every slot; your gear stays as it is."},
  }},
  {"Professions", "Every profession and its recipes, with what you know. /lab professions", {
    {"Overview", "Each profession with your skill, rank, how many recipes you know and your favorites. Click one to open it."},
    {"Profession list", "Crafting, secondary and gathering professions on the left, with your skill beside each one you have."},
    {"All recipes", "Every recipe by skill: what it makes, where you learn it, its reagents (green when you have enough) and Known or Can learn."},
    {"Search and Show", "Search by recipe, reagent or source. Show cycles all, can learn now, known and not known (right-click goes back)."},
    {"Favorites", "Click a recipe's star, or right-click the row, to keep it in Favorites. Shift-click links what it makes in chat."},
    {"Learning from the game", "Open a profession window and Leon's Academy reads what you know, including recipes new to Forever."},
    {"Skill-Up Helper", "The cheapest route from your skill to a target (75, 150, 225, 300 or your cap): which recipe for each stretch, expected crafts, training and the materials still to get."},
    {"Skill-Up choices", "Pick which patterns count (trainer, vendor, the auction house, drops and quests, only known) and whether your bags and bank count. Recalculate reads your skills again."},
    {"Skill-Up costs", "Route totals: auction house, vendors, patterns, training (prices seen at trainers) and resale. Each step shows its cost; each material your bags and bank count."},
    {"Profit", "Every recipe that makes an item: what it costs to craft, what it sells for and the profit, best first. Sort by profit or margin."},
    {"Merchant's Favor", "Your Merchant's Favor, camp standing and crates. Open the camp's recipe vendor once and its recipes show with price, standing and skill; plus rewards and how to earn."},
    {"Trainers", "Each rank, what it needs and where it's trained, the trainers you've visited and their recipes. Open a trainer once and its prices show here and in the Skill-Up Helper."},
    {"Recipe prices", "Hover a recipe for what it costs to craft, what it sells for and the profit."},
  }},
  {"Talents", "Your specs, listed under Talents in the sidebar.", {
    {"Sim mode", "A small header in the sub-menu that groups the specs you sim, your saved specs and New spec, under Primary and Secondary."},
    {"Primary and Secondary", "Read from the game, read-only here. A green dot marks the active one; changing spec in game picks it again. Save a copy makes a spec you can edit."},
    {"Saved specs", "Theory specs: click a talent for a rank, right-click to take one off. The game's point and row rules hold."},
    {"New spec", "Starts a spec with no talents and the gear you wear. Rename, Copy, Clear and Delete sit above the trees."},
    {"Export", "The spec's talents as text."},
  }},
  {"Stat weights", "The weights behind every goal, now in Theory Crafter.", {
    {"Edit", "Change any weight. Hit and expertise stop counting once you're capped (Drop weights at caps)."},
    {"Share", "Export and import weight strings."},
    {"Relics", "Librams, idols and totems rank by their effect: simmed by WoWSims Forever, healers' estimated from the effect text."},
    {"Your copies", "Copy makes your own goal from any goal, listed right after it for the same spec. Your copies can be renamed and deleted."},
    {"Goal list", "Your spec's goals first, then each class under a heading you click to open. The goal you picked is marked."},
    {"Restore all to defaults", "Puts every goal's weights back and turns both switches on again. It asks twice; your copies stay."},
    {"Forever gear", "A set for every spec: the community's hand-built level 60 weights. Pick it on the Weights row."},
  }},
  {"Gear Hunter", "Where to go next (it was Farm).", {
    {"Best dungeon", "The dungeon or wing with the most wanted drops per clear, from your plan, hunt stars and Wowhead drop chances."},
    {"Mark cleared", "Hides a dungeon until the daily reset. /lab cleared inside the dungeon does the same."},
  }},
  {"Item database", "Every item Leon's Academy knows, in one list you can search.", {
    {"Search", "Type part of a name or where it comes from (a dungeon, a vendor, Crafting)."},
    {"Filters", "Slot, Source (click for the next, right-click to go back) and Usable by me. Clear filters undoes them all."},
    {"Sort", "By your goal's score, item level or name. Score uses your weights, like Top 10."},
    {"Sim", "Puts the item in your theory, like Top 10's Sim. Hover a row for the item's tooltip."},
  }},
  {"Dungeons", "Every dungeon and raid with each boss's loot.", {
    {"Loot", "Each item shows its drop chance and marks: BiS for your goal, its rank (#3 DPS), Plan and Have."},
    {"Filters", "Usable by me hides what your class can't use. Goal picks keeps only BiS, ranked and planned items."},
    {"Hunt", "Adds an item to Gear Hunter."},
  }},
  {"Tiered sets", "Your class's Tier 0 and Tier 0.5 sets as a checklist.", {
    {"Checklist", "Every piece with where it drops. Pieces you own tick themselves."},
    {"Upgraded pieces", "A Tier 0 piece ticks itself when you have the Tier 0.5 piece it became."},
  }},
  {"Pre-Raid .5", "Tier 0 to Tier 0.5 in four parts.", {
    {"Steps", "Each part's quests in order. Steps tick themselves as you finish their quests."},
    {"Shopping lists", "What each part needs from the auction house. A finished part ticks its whole list. With Auctionator, prices show and a click searches."},
    {"Clear and sync", "Clears what you ticked by hand and reads your quests, bags, bank, gear and gold again from the game."},
  }},
  {"Dungeon sets", "Every other level 50 to 60 dungeon set.", {
    {"Checklist", "The same checklist as Tiered sets, for the rest."},
  }},
  {"Raid sets", "Tier sets and other raid sets, by class. /lab raidsets", {
    {"Checklist", "The same checklist. A set that is also crafted (Justice) keeps its crafted pieces on Crafted sets."},
  }},
  {"PvP sets", "Your faction's PvP sets, by quality; a button shows the other's. /lab pvp", {
    {"Checklist", "Pieces, where they come from, prices and the game's set bonuses; owned pieces tick themselves."},
  }},
  {"Crafted sets", "Every crafted set, by profession. /lab crafted", {
    {"Checklist", "The same checklist: pieces, who makes them, prices and set bonuses."},
  }},
  {"World sets", "Sets from world drops, quests, vendors and reputation. /lab world", {
    {"Checklist", "The same checklist, for sets outside dungeons and raids."},
  }},
  {"Raids", "Hyjal Summit, The Barrow Deeps and Onyxia's Lair, the three raids that opened December 9.", {
    {"How to get in", "Where each raid is and what unlocks it: open at 60, the Brooch of the Wardens door, or Onyxia's attunement chain for your faction."},
    {"Bosses and loot", "Every boss by wing with the loot seen in raid logs, marked Have and Plan. Hunt adds an item to Gear Hunter."},
    {"The Watchers", "For The Barrow Deeps: how the reputation is earned and the sixteen rings it sells."},
    {"Not confirmed yet", "What no source has settled, kept apart from the rest. Sources lists where it came from; click one to copy its address."},
  }},
  {"WoWSims data", "The raw sim numbers and the math behind each goal.", {
    {"Per goal", "Each stat's raw sim value, how the weight is worked out, what the goal ships and whether they match."},
    {"Raw runs", "Under the class and spec they feed, closed until you click them: the goal's own first. Each with its settings, to sim yourself."},
  }},
  {"Gold", "Every character's gold and where it came from and went. /lab gold", {
    {"This session", "Earned, spent, net and gold an hour since you logged in."},
    {"Earned and spent", "Today, yesterday, 7 and 30 days; this character or all. Click one to see it by source."},
    {"Sources", "Loot, quests, vendors and repairs, auction house, mail, trainers, flights, trades: the window open when the money moved."},
    {"Your characters", "By realm, richest first. Forget removes one you deleted (click twice)."},
  }},
  {"Dungeon runs", "Every dungeon and raid run: time, bosses, gold and loot. /lab history", {
    {"Tracker window", "In a dungeon or raid: the clock, each boss as it dies with its time, gold, loot value, deaths and instances this hour."},
    {"Runs", "A run goes on if you come back within an hour, and ends on a reset, in another instance, or with End run."},
    {"By dungeon", "How many runs, the best and the average time of full runs."},
    {"Every run", "Newest first; click one for its kills with their times and your loot."},
  }},
  {"Settings", "How Leon's Academy works out your numbers and what it shows.", {
    {"Numbers", "Boss level (62 or 63) and Precision, used only when the game gives no hit."},
    {"Show", "Tooltip lines, item comparison, the Defense panel, minimap button, the stats in the character screen, and Ctrl+C."},
    {"Items", "Rank greens, raid loot (and items not obtainable yet) and PvP gear (yours; all off by default), upgrade arrows, upgrade %."},
    {"Theme", "The accent colour, the same as the header's switcher. Reload to apply."},
    {"Feature guide", "Opens this guide, and turns its showing after updates back on."},
  }},
  {"Stat sheet", "Live from the game. With Sim on, or Theory on Character, it shows your theory instead. The STATS tab on the window's edge, /lab stats, or your character screen.", {
    {"Your theory", "Gear, planned enchants and the picked spec's talents count. Each changed number shows its gain (green) or loss (red) against what you wear."},
    {"Show as", "Tank, DPS or Healer picks the three headline tiles. DPS shows melee, ranged or caster for your class, spec and gear; Auto uses your spec."},
    {"Overview", "Your attributes and what each gives, what +10 of each gets you, and your numbers now and with your plan (hidden while Sim is on)."},
    {"Defense", "Armor, the Defense and crit-immune bars, avoidance, resistances, where a boss's swings land and how far from uncrushable."},
    {"Offense", "Attack power, caps (hit, expertise, crit), where your swings go and ranged hit."},
    {"Healing", "Mana and regen, and each heal you know: cast time, mana, heal per second and per mana."},
    {"Gear", "Item level, durability, what your items add up to, your weakest pieces and an accuracy check."},
    {"Talents", "Procs and what they add, and every talent you have at your rank."},
  }},
  {"Everywhere else", "Outside the window.", {
    {"Item tooltips", "BiS places, then UPGRADE or DOWNGRADE: the % it adds to your whole gear for your spec's goal, then your other specs and stat changes."},
    {"Learned from the game", "Hotfixed numbers are scored as the game gives them; items the item data lacks are added. Settings, Items."},
    {"Ctrl+C", "Opens Leon's Academy on Character, or closes it. Left alone if Ctrl+C is bound to something else. Settings, General."},
    {"Rings and trinkets", "The percent in place of each of your two, and If you wear it in two columns, one for each."},
    {"Upgrade marks", "A gold star on items in your plan and a green arrow on upgrades, in your bags, loot rolls and quest rewards."},
    {"Defense panel", "A small on-screen panel with your Defense and how often bosses crit you. /lab mini."},
    {"Self-check", "/lab selftest checks the addon in game and saves the results."},
    {"Commands", "/lab help lists every command."},
  }},
}

local G = {}
NS.guide = G
local W, H = 620, 540

-- the newest version (What's new's), so the guide shows once after each update
local function version() return Bulwark_Data and Bulwark_Data.news and Bulwark_Data.news.version end
local function store()
  if type(BulwarkCheckDB) ~= "table" then BulwarkCheckDB = {} end
  return BulwarkCheckDB
end

function G.build()
  if G.frame then return G.frame end
  local K = NS.kit
  local C = K and K.C or {bg = {0.07, 0.04, 0.07}, text = {1, 1, 1}, mute = {0.7, 0.7, 0.7}, line = {0.96, 0.55, 0.73}, card2 = {0.12, 0.08, 0.11}, gold = {1, 0.82, 0}}
  local FONT, TITLE = (K and K.FONT) or STANDARD_TEXT_FONT, (K and K.TITLEFONT) or STANDARD_TEXT_FONT
  local f = CreateFrame("Frame", "LeonsAcademyGuide", UIParent)
  f:SetSize(W, H); f:SetPoint("CENTER", 0, 30); f:SetFrameStrata("DIALOG"); f:EnableMouse(true); f:SetMovable(true)
  f:RegisterForDrag("LeftButton"); f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
  if UISpecialFrames then table.insert(UISpecialFrames, "LeonsAcademyGuide") end
  local bg = f:CreateTexture(nil, "BACKGROUND"); bg:SetAllPoints(); bg:SetColorTexture(C.bg[1], C.bg[2], C.bg[3], 0.97)
  if K then K.border(f, C.line, 0.7) end
  local function fs(parent, size, col, font)
    local t = parent:CreateFontString(nil, "OVERLAY"); t:SetFont(font or FONT, size, "")
    t:SetTextColor(col[1], col[2], col[3]); t:SetJustifyH("LEFT")
    return t
  end
  f.title = fs(f, 22, C.text, TITLE); f.title:SetPoint("TOPLEFT", 18, -14); f.title:SetText("Leon's Academy feature guide")
  f.sub = fs(f, 11, C.mute); f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 1, -4)
  f.sub:SetText("Every feature, page by page. /lab guide opens it any time.")
  local sc, body
  if K then sc, body = K.scroller(f, W - 36, H - 126)
  else sc = CreateFrame("ScrollFrame", nil, f); sc:SetSize(W - 36, H - 126); body = CreateFrame("Frame", nil, sc); body:SetSize(W - 46, 1); sc:SetScrollChild(body) end
  sc:SetPoint("TOPLEFT", 18, -66)
  f.sc, f.body = sc, body
  -- one header and one block of entries per area
  local gold = C.gold or {1, 0.82, 0}
  local hex = string.format("|cff%02x%02x%02x", math.floor(C.line[1] * 255), math.floor(C.line[2] * 255), math.floor(C.line[3] * 255))
  local y = 0
  f.heads, f.blocks = {}, {}
  for _, area in ipairs(NS.GUIDE) do
    local h = fs(body, 15, gold, TITLE); h:SetPoint("TOPLEFT", 0, -y); h:SetText(area[1])
    local ln = body:CreateTexture(nil, "ARTWORK"); ln:SetColorTexture(gold[1], gold[2], gold[3], 0.35); ln:SetHeight(1)
    ln:SetPoint("TOPLEFT", 0, -y - 20); ln:SetWidth(W - 56)
    local n = fs(body, 10, C.mute); n:SetPoint("TOPLEFT", 0, -y - 25); n:SetWidth(W - 60); n:SetWordWrap(true); n:SetText(area[2] or "")
    local nh = (n.GetStringHeight and n:GetStringHeight()) or 12
    y = y + 25 + math.max(12, nh) + 6
    local lines = {}
    for _, e in ipairs(area[3]) do table.insert(lines, hex .. e[1] .. "|r  " .. e[2]) end
    local t = fs(body, 12, C.text); t:SetPoint("TOPLEFT", 6, -y); t:SetWidth(W - 66); t:SetWordWrap(true); t:SetSpacing(3)
    t:SetText(table.concat(lines, "\n"))
    local th = (t.GetStringHeight and t:GetStringHeight()) or (#lines * 34)
    y = y + math.max(#lines * 16, th) + 16
    table.insert(f.heads, h); table.insert(f.blocks, t)
  end
  body:SetHeight(math.max(1, y))
  if sc.SetContentHeight then sc:SetContentHeight(y) end
  -- Don't show this after updates: saved account-wide
  local cb = CreateFrame("Button", nil, f)
  cb:SetSize(260, 22); cb:SetPoint("BOTTOMLEFT", 18, 16)
  cb.box = CreateFrame("Frame", nil, cb); cb.box:SetSize(16, 16); cb.box:SetPoint("LEFT")
  local cbg = cb.box:CreateTexture(nil, "BACKGROUND"); cbg:SetAllPoints(); cbg:SetColorTexture((C.card2 or C.bg)[1], (C.card2 or C.bg)[2], (C.card2 or C.bg)[3], 1)
  if K then K.border(cb.box, C.line, 0.6) end
  cb.fill = cb.box:CreateTexture(nil, "ARTWORK"); cb.fill:SetColorTexture(C.line[1], C.line[2], C.line[3], 1)
  cb.fill:SetPoint("TOPLEFT", 3, -3); cb.fill:SetPoint("BOTTOMRIGHT", -3, 3)
  cb.t = fs(cb, 12, C.text); cb.t:SetPoint("LEFT", 24, 0); cb.t:SetText("Don't show this after updates")
  cb.Update = function() cb.fill:SetShown(store().guideNever and true or false) end
  cb:SetScript("OnClick", function() G.setNever(not store().guideNever) end)
  f.never = cb
  local ok = K and K.button(f, "Close", 110, 26, true) or CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  if not K then ok:SetSize(110, 26); ok:SetText("Close") end
  ok:SetPoint("BOTTOMRIGHT", -16, 14)
  ok:SetScript("OnClick", function() f:Hide() end)
  f.ok = ok
  f:SetScript("OnHide", function() local v = version(); if v then store().guideSeen = v end end)
  f:Hide()
  G.frame = f
  return f
end

-- show it; without force, only once per update and never after "Don't show this after updates"
function G.show(force)
  if not force then
    local d = store()
    if d.guideNever or (version() and d.guideSeen == version()) then return false end
  end
  local f = G.build()
  f.never.Update()
  if f.sc.Top then f.sc:Top() end
  f:Show()
  return true
end
function G.toggle() local f = G.build(); if f:IsShown() then f:Hide() else G.show(true) end end
function G.setNever(v)
  store().guideNever = v and true or nil
  if G.frame then G.frame.never.Update() end
  if NS.ui and NS.ui.guideSetting then NS.ui.guideSetting() end
end
function G.never() return store().guideNever and true or false end

-- after an update: What's new first, then the guide when it closes
function G.afterUpdate()
  local X = NS.extras
  local shown = X and X.showNews and X.showNews(false)
  if shown and X.newsFrame then
    X.newsFrame.thenGuide = true
    return "after news"
  end
  return G.show(false) and "shown" or "skipped"
end
